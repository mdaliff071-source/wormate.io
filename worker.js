const REGIONS = new Set(["asia", "usa"]);
const DEFAULT_CONFIG = Object.freeze({
  speed: 205,
  maxPlayers: 30,
  worldWidth: 2600,
  worldHeight: 1800,
  foodRate: 1,
  boostMultiplier: 1.45
});
const RULES = {
  speed: [50, 500],
  maxPlayers: [2, 100],
  worldWidth: [500, 10000],
  worldHeight: [500, 10000],
  foodRate: [0.1, 10],
  boostMultiplier: [1, 3]
};

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (url.pathname === "/health") {
      return Response.json({ ok: true, game: "wormate.io", regions: [...REGIONS] });
    }

    const parts = url.pathname.split("/").filter(Boolean);
    const region = parts[1] || "";
    if (parts[0] === "admin") {
      if (request.method !== "POST" || !REGIONS.has(region)) {
        return Response.json({ error: "Use POST /admin/asia or /admin/usa" }, { status: 404 });
      }
      if (!env.ADMIN_TOKEN) {
        return Response.json({ error: "ADMIN_TOKEN secret is not configured" }, { status: 503 });
      }
      const supplied = request.headers.get("Authorization") || "";
      if (supplied !== "Bearer " + env.ADMIN_TOKEN) {
        return Response.json({ error: "Unauthorized: invalid admin token" }, { status: 401 });
      }
      const room = url.searchParams.get("room") || "public";
      if (!/^[a-zA-Z0-9_-]{1,32}$/.test(room)) {
        return Response.json({ error: "Invalid room name" }, { status: 400 });
      }
      const id = env.GAME_ROOMS.idFromName(region + ":" + room);
      const target = new URL("https://room.internal/_admin");
      return env.GAME_ROOMS.get(id).fetch(new Request(target, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: await request.text()
      }));
    }

    if (parts.length !== 1 || !REGIONS.has(parts[0])) {
      return env.ASSETS.fetch(request);
    }
    if (request.headers.get("Upgrade")?.toLowerCase() !== "websocket") {
      return Response.json({ error: "WebSocket upgrade required", region: parts[0] }, { status: 426 });
    }
    const room = url.searchParams.get("room") || "public";
    if (!/^[a-zA-Z0-9_-]{1,32}$/.test(room)) {
      return Response.json({ error: "Invalid room" }, { status: 400 });
    }
    const id = env.GAME_ROOMS.idFromName(parts[0] + ":" + room);
    return env.GAME_ROOMS.get(id).fetch(request);
  }
};

export class GameRoom {
  constructor(state) {
    this.state = state;
  }

  async fetch(request) {
    const url = new URL(request.url);
    if (url.pathname === "/_admin" && request.method === "POST") {
      let payload;
      try { payload = await request.json(); }
      catch { return Response.json({ error: "Invalid JSON body" }, { status: 400 }); }
      if (typeof payload.code !== "string" || payload.code.length > 4000) {
        return Response.json({ error: "Script must be text under 4000 characters" }, { status: 400 });
      }
      const result = this.parseRoomScript(payload.code);
      if (!result.ok) return Response.json({ error: result.error }, { status: 400 });
      const current = await this.state.storage.get("config") || { ...DEFAULT_CONFIG };
      Object.assign(current, result.values);
      await this.state.storage.put("config", current);
      this.broadcast({ type: "room_config", config: current });
      return Response.json({
        ok: true,
        config: current,
        applied: result.applied
      });
    }

    const sockets = this.state.getWebSockets();
    const joined = sockets.filter(socket => {
      const meta = socket.deserializeAttachment() || {};
      return meta.joined;
    }).length;
    const config = await this.state.storage.get("config") || { ...DEFAULT_CONFIG };
    if (joined >= config.maxPlayers) {
      return Response.json({ error: "Room is full", maxPlayers: config.maxPlayers }, { status: 409 });
    }
    const pair = new WebSocketPair();
    const client = pair[0];
    const server = pair[1];
    this.state.acceptWebSocket(server);
    server.serializeAttachment({
      id: crypto.randomUUID(),
      name: "Worm",
      color: "#25df7b",
      joined: false,
      lastMessageAt: 0
    });
    server.send(JSON.stringify({ type: "connected", protocol: 1, config }));
    return new Response(null, { status: 101, webSocket: client });
  }

  parseRoomScript(code) {
    const command = /room\.set\(\s*("(?:[a-zA-Z]+)")\s*,\s*(true|false|null|-?(?:\d+(?:\.\d*)?|\.\d+)|"(?:[^"\\\\]|\\\\.)*")\s*\)\s*;?/gy;
    let cursor = 0;
    const values = {};
    const applied = [];
    while (cursor < code.length) {
      while (/\s/.test(code[cursor] || "")) cursor++;
      if (cursor >= code.length) break;
      command.lastIndex = cursor;
      const match = command.exec(code);
      if (!match) return { ok: false, error: "Unsupported JavaScript at character " + (cursor + 1) + ". Use only room.set(\"key\", value); commands." };
      let key, value;
      try {
        key = JSON.parse(match[1]);
        value = JSON.parse(match[2]);
      } catch (_) {
        return { ok: false, error: "Invalid string or value in room.set command." };
      }
      const rule = RULES[key];
      if (!rule) return { ok: false, error: "Setting not allowed: " + key };
      if (typeof value !== "number" || !Number.isFinite(value) || value < rule[0] || value > rule[1]) {
        return { ok: false, error: key + " must be a number between " + rule[0] + " and " + rule[1] };
      }
      values[key] = value;
      applied.push({ key, value });
      cursor = command.lastIndex;
    }
    if (applied.length === 0) return { ok: false, error: "No room.set commands found." };
    return { ok: true, values, applied };
  }

  webSocketMessage(socket, message) {
    if (typeof message !== "string" || message.length > 12000) {
      socket.close(1009, "Message too large");
      return;
    }
    let packet;
    try { packet = JSON.parse(message); }
    catch { socket.close(1007, "Invalid JSON"); return; }
    const meta = socket.deserializeAttachment() || {};
    const now = Date.now();
    if (now - (meta.lastMessageAt || 0) < 35) return;
    meta.lastMessageAt = now;

    if (packet.type === "join") {
      meta.name = String(packet.name || "Worm").replace(/[^a-zA-Z0-9 _-]/g, "").slice(0, 16) || "Worm";
      meta.color = /^#[0-9a-fA-F]{6}$/.test(packet.color) ? packet.color : "#25df7b";
      meta.joined = true;
      socket.serializeAttachment(meta);
      const config = this.state.storage.get("config");
      const roster = this.state.getWebSockets().filter(peer => peer !== socket).map(peer => {
        const a = peer.deserializeAttachment() || {};
        return { id: a.id, name: a.name, color: a.color };
      }).filter(p => p.id && p.joined);
      socket.send(JSON.stringify({ type: "roster", players: roster }));
      Promise.resolve(config).then(value => {
        socket.send(JSON.stringify({ type: "room_config", config: value || { ...DEFAULT_CONFIG } }));
      });
      this.broadcast({ type: "player_joined", player: { id: meta.id, name: meta.name, color: meta.color } }, socket);
      return;
    }
    if (!meta.joined) return;
    if (packet.type === "state") {
      const p = packet.player || {};
      const x = Number(p.x), y = Number(p.y), angle = Number(p.angle);
      if (![x, y, angle].every(Number.isFinite) || Math.abs(x) > 30000 || Math.abs(y) > 30000) return;
      const body = Array.isArray(p.body) ? p.body.slice(0, 80).map(v => ({
        x: Number(v.x), y: Number(v.y)
      })).filter(v => Number.isFinite(v.x) && Number.isFinite(v.y) && Math.abs(v.x) < 30000 && Math.abs(v.y) < 30000) : [];
      this.broadcast({
        type: "state",
        player: {
          id: meta.id, name: meta.name, color: meta.color,
          x, y, angle, score: Math.max(0, Math.min(100000000, Number(p.score) || 0)),
          length: Math.max(1, Math.min(100000, Number(p.length) || 1)),
          body
        }
      }, socket);
      return;
    }
    if (packet.type === "ping") socket.send(JSON.stringify({ type: "pong", t: Number(packet.t) || 0 }));
  }

  webSocketClose(socket) {
    const meta = socket.deserializeAttachment() || {};
    if (meta.joined) this.broadcast({ type: "player_left", id: meta.id }, socket);
  }

  webSocketError(socket) {
    try { socket.close(1011, "Socket error"); } catch (_) {}
  }

  broadcast(packet, except = null) {
    const data = JSON.stringify(packet);
    for (const socket of this.state.getWebSockets()) {
      if (socket === except) continue;
      try { socket.send(data); } catch (_) {}
    }
  }
}
