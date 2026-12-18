const express = require("express");
const http = require("node:http");
const path = require("node:path");
const { randomUUID, createHash } = require("node:crypto");
const WebSocket = require("ws");

const digest = token => createHash("sha256").update(token).digest("hex");

function createRelay(godotUrl = process.env.GODOT_URL || "ws://127.0.0.1:8081") {
  const app = express();
  app.use(express.static(path.join(__dirname, "public")));
  const server = http.createServer(app);
  const clients = new WebSocket.Server({ server, maxPayload: 4096 });
  const players = new Map();
  let godot, retry, phase;
  let ready = false;

  function send(ws, message) {
    if (ws?.readyState === WebSocket.OPEN) ws.send(JSON.stringify(message));
  }

  function watch(ws) {
    ws.alive = true;
    ws.on("pong", () => { ws.alive = true; });
    const timer = setInterval(() => {
      if (ws.readyState !== WebSocket.OPEN) return;
      if (!ws.alive) return ws.terminate();
      ws.alive = false;
      ws.ping();
    }, 5000);
    ws.once("close", () => clearInterval(timer));
  }

  function reserve(p) {
    if (phase !== "lobby") return;
    p.expiry = setTimeout(() => {
      if (!ready || phase !== "lobby" || p.ws || players.get(p.id) !== p) return;
      players.delete(p.id);
      send(godot, { type: "leave", id: p.id });
    }, 30000);
  }

  function update(p, data, answered = false) {
    const exhausted = data.mode === "bonus" && data.private?.[p.id]?.allowed.length === 1;
    const unassigned = data.mode === "write" && !data.private?.[p.id];
    const active = !answered && !exhausted && !unassigned && data.exclude !== p.id && (data.type === "question" ||
      (data.type === "selection" && data.id === p.id));
    // Never forward the full map of private assignments to a browser.
    const { type, numChoices, questionId, mode, detail } = data;
    const state = active
      ? { type, numChoices, value: numChoices, questionId, mode, min: data.min ?? 0, detail: data.private?.[p.id] ?? detail }
      : { type: "wait", value: 0 };
    if (unassigned) state.message = "Les autres écrivent leurs indices. Tu participeras aux devinettes !";
    p.info.personal_state = state;
    send(p.ws, state);
  }

  function connect() {
    godot = new WebSocket(godotUrl, { handshakeTimeout: 5000 });
    watch(godot);
    const deadline = setTimeout(() => godot.terminate(), 10000);
    godot.on("error", err => console.warn("Godot :", err.message));
    godot.on("close", () => {
      clearTimeout(deadline);
      ready = false;
      for (const p of players.values()) clearTimeout(p.expiry);
      for (const ws of clients.clients) {
        ws.player = null;
        send(ws, { type: "offline" });
      }
      if (server.listening) retry = setTimeout(connect, 2000);
    });
    godot.on("message", raw => {
      let data;
      try { data = JSON.parse(raw.toString()); } catch { return; }
      if (!data?.type) return;
      if (!ready && data.type === "sync") {
        clearTimeout(deadline);
        phase = data.phase;
        players.clear();
        for (const [id, session] of Object.entries(data.sessions)) {
          const { name, icone, digest, ip } = session;
          const p = { id, digest, ip, info: { name, icone } };
          players.set(id, p);
          update(p, data.prompt, data.answered[id]);
          reserve(p);
        }
        ready = true;
        for (const ws of clients.clients) if (ws.identified) ws.identify();
        return;
      }
      if (!ready || !["question", "selection", "wait", "setState"].includes(data.type)) return;
      if (data.type === "setState") phase = data.state;
      for (const p of players.values()) update(p, data);
    });
  }

  clients.on("connection", (ws, req) => {
    const ip = req.socket.remoteAddress.replace(/^::ffff:/, "");
    watch(ws);
    ws.on("error", err => console.warn(err.message));

    function attach(p, token) {
      clearTimeout(p.expiry);
      p.ws?.close(4001, "Session reprise");
      ws.player = p;
      ws.token = token;
      p.ws = ws;
      if (p.ip !== ip || p.digest !== digest(token)) {
        p.ip = ip;
        p.digest = digest(token);
        send(godot, { type: "identity", id: p.id, ip, digest: p.digest });
      }
      send(ws, { type: "restore", clientId: token, player: p.info });
    }

    ws.identify = () => {
      if (ws.readyState !== WebSocket.OPEN) return;
      const hash = digest(ws.token);
      const known = [...players.values()].find(p => p.digest === hash);
      if (known) return attach(known, ws.token);
      send(ws, { type: "needLogin", locked: phase !== "lobby" });
    };

    ws.on("message", raw => {
      let data;
      try { data = JSON.parse(raw.toString()); } catch { return; }
      if (!data || ws.readyState !== WebSocket.OPEN) return;
      const player = ws.player;
      if (!player && data.type === "identify") {
        ws.identified = true;
        ws.token = typeof data.clientId === "string" ? data.clientId : "";
        if (ready) return ws.identify();
      }
      if (!ready) return send(ws, { type: "offline" });
      if (!player && ws.identified && data.type === "join") {
        const name = typeof data.player === "string" ? data.player.trim() : "";
        if (!name || !Number.isInteger(data.icone) || data.icone < 0 || data.icone > 7) return;
        const known = [...players.values()].find(p =>
          p.ip === ip && p.info.name.toLowerCase() === name.toLowerCase());
        if (known) {
          if (known.ws) return send(ws, { type: "nameTaken" });
          return attach(known, randomUUID());
        }
        if (phase !== "lobby") return send(ws, { type: "cantJoin" });
        const token = randomUUID();
        const p = { id: randomUUID(), digest: digest(token), ip, info: { name, icone: data.icone,
          personal_state: { type: "wait", value: 0 } } };
        players.set(p.id, p);
        send(godot, { type: "join", id: p.id, player: p.info, ip, digest: p.digest });
        return attach(p, token);
      }
      if (data.type !== "answer" || player?.ws !== ws) return;
      const state = player.info.personal_state;
      if (state.type === "wait" || data.questionId !== state.questionId) return;
      if (state.mode === "write") {
        if (typeof data.answer !== "string") return;
        data.answer = data.answer.trim().replace(/\s+/gu, " ");
        if (!data.answer || data.answer.length > 80) return;
      } else if (!Number.isInteger(data.answer) || data.answer < state.min || data.answer >= state.min + state.value) return;
      if (state.detail?.allowed && !state.detail.allowed.includes(data.answer)) return;
      state.type = "wait";
      send(godot, { type: "playerAnswer", id: player.id, answer: data.answer, questionId: state.questionId });
    });

    ws.on("close", () => {
      const player = ws.player;
      if (player?.ws !== ws) return;
      player.ws = null;
      reserve(player);
    });
  });

  server.once("listening", connect);
  server.once("close", () => {
    clearTimeout(retry);
    godot?.terminate();
  });
  return server;
}

module.exports = createRelay;
if (require.main === module) createRelay().listen(3000, () => console.log("Relais :3000"));
