(() => {
  const byId = id => document.getElementById(id);
  const run = byId("run");
  const output = byId("output");
  const status = byId("connection");

  function show(message, kind) {
    output.textContent = message;
    output.className = kind || "";
  }

  async function checkServer() {
    try {
      const response = await fetch("/health", { cache: "no-store" });
      if (!response.ok) throw new Error("HTTP " + response.status);
      const data = await response.json();
      status.textContent = data.ok ? "SERVER ONLINE" : "SERVER ERROR";
      status.style.color = data.ok ? "#61e3b4" : "#ff9292";
    } catch (_) {
      status.textContent = "SERVER UNAVAILABLE";
      status.style.color = "#ff9292";
    }
  }

  run.addEventListener("click", async () => {
    const region = byId("region").value;
    const room = byId("room").value.trim();
    const token = byId("token").value.trim();
    const code = byId("script").value;
    if (!/^[a-zA-Z0-9_-]{1,32}$/.test(room)) {
      show("Room name must use 1–32 letters, numbers, _ or -.", "error");
      return;
    }
    if (!token) {
      show("Enter the ADMIN_TOKEN configured in Cloudflare Worker secrets.", "error");
      return;
    }
    run.disabled = true;
    run.textContent = "APPLYING...";
    show("Sending validated room script…");
    try {
      const response = await fetch("/admin/" + region + "?room=" + encodeURIComponent(room), {
        method: "POST",
        headers: { "Content-Type": "application/json", "Authorization": "Bearer " + token },
        body: JSON.stringify({ code })
      });
      const data = await response.json().catch(() => ({}));
      if (!response.ok) throw new Error(data.error || ("HTTP " + response.status));
      show("SUCCESS — " + data.applied.length + " room setting(s) applied.\n" +
        data.applied.map(item => item.key + " = " + JSON.stringify(item.value)).join("\n"), "ok");
    } catch (error) {
      show("FAILED — " + error.message, "error");
    } finally {
      run.disabled = false;
      run.innerHTML = 'RUN SCRIPT <span>↗</span>';
    }
  });

  checkServer();
})();
