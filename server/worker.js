const REGIONS = new Set(["asia", "usa"]);

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (url.pathname === "/health") {
      return Response.json({ ok: true, game: "wormate.io", regions: ["asia", "usa"] });
    }

    const region = url.pathname.split("/").filter(Boolean)[0];
    if (!REGIONS.has(region)) {
      return Response.json({ error: "Use /asia or /usa" }, { status: 404 });
    }
    if (request.headers.get("Upgrade")?.toLowerCase() !== "websocket") {
      return Response.json({ error: "WebSocket upgrade required", region }, { status: 426 });
    }

    const room = (url.searchParams.get("room") || "public").slice(0, 32);
    if (!/^[a-zA-Z0-9_-]+$/.test(room)) {
      return Response.json({ error: "Invalid room" }, { status: 400 });
    }
    const id = env.GAME_ROOMS.idFromName(region + ":" + room);
    return env.GAME_ROOMS.get(id).fetch(request);
  }
};

export class GameRoom {
  constructor(state) {
    this.state = state;
  }

  async fetch(request) {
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
    server.send(JSON.stringify({ type: "connected", protocol: 1 }));
    return new Response(null, { status: 101, webSocket: client });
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
      const roster = this.state.getWebSockets().filter(peer => peer !== socket).map(peer => {
        const a = peer.deserializeAttachment() || {};
        return { id: a.id, name: a.name, color: a.color };
      }).filter(p => p.id);
      socket.send(JSON.stringify({ type: "roster", players: roster }));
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
    if (packet.type === "death") {
      const score = Math.max(0, Math.min(100000000, Number(packet.score) || 0));
      const foods = Array.isArray(packet.foods) ? packet.foods.slice(0, 60).map(item => ({
        x: Number(item.x), y: Number(item.y),
        value: Math.max(1, Math.min(100000000, Math.floor(Number(item.value) || 1)))
      })).filter(item => Number.isFinite(item.x) && Number.isFinite(item.y) &&
        Math.abs(item.x) < 30000 && Math.abs(item.y) < 30000) : [];
      this.broadcast({ type: "player_dead", id: meta.id, name: meta.name,
        color: meta.color, score, foods }, socket);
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
