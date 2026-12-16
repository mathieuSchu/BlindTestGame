const express = require("express");
const http = require("node:http");
const path = require("node:path");
const { randomUUID } = require("node:crypto");
const WebSocket = require("ws");

function createRelay(godotUrl = process.env.GODOT_URL || "ws://127.0.0.1:8081") {
  const app = express();
  app.use(express.static(path.join(__dirname, "public")));
  const server = http.createServer(app);
  const clients = new WebSocket.Server({ server, maxPayload: 4096 });
  const players = new Map();
  let godot, retry;
  let phase = "lobby";

  function send(ws, message) {
    if (ws?.readyState === WebSocket.OPEN) ws.send(JSON.stringify(message));
  }

  function connect() {
    godot = new WebSocket(godotUrl, { handshakeTimeout: 5000 });
    godot.on("error", err => console.warn("Godot :", err.message));
    godot.on("open", () => {
      console.log("Connecté à Godot");
      for (const ws of clients.clients) send(ws, { type: "needLogin" });
    });
    godot.on("close", () => {
      // Une nouvelle instance de Godot démarre une nouvelle partie.
      for (const p of players.values()) clearTimeout(p.expiry);
      players.clear();
      phase = "lobby";
      for (const ws of clients.clients) ws.close(1012);
      if (server.listening) retry = setTimeout(connect, 2000);
    });
    godot.on("message", raw => {
      const data = JSON.parse(raw.toString());
      if (data.type === "setState") phase = data.state;
      if (!["question", "selection", "wait", "setState"].includes(data.type)) return;
      for (const p of players.values()) {
        const active = data.type === "question" ||
          (data.type === "selection" && data.id === p.id);
        p.info.personal_state = active
          ? { type: data.type, value: data.numChoices }
          : { type: "wait", value: 0 };
        send(p.ws, active ? data : { type: "wait" });
      }
    });
  }

  clients.on("connection", (ws, req) => {
    const ip = req.socket.remoteAddress.replace(/^::ffff:/, "");
    let player;
    ws.on("error", err => console.warn(err.message));

    function attach(p) {
      clearTimeout(p.expiry);
      p.ws?.close(4001, "Session reprise");
      player = p;
      p.ws = ws;
      p.ip = ip;
      send(ws, { type: "restore", clientId: p.token, player: p.info });
    }

    ws.on("message", raw => {
      let data;
      try { data = JSON.parse(raw.toString()); } catch { return; }
      if (!data || ws.readyState !== WebSocket.OPEN) return;
      if (godot?.readyState !== WebSocket.OPEN) return send(ws, { type: "offline" });
      if (!player && data.type === "identify") {
        const known = [...players.values()].find(p => p.token === data.clientId);
        if (known) return attach(known);
        return send(ws, { type: "needLogin", locked: phase !== "lobby" });
      }
      if (!player && data.type === "join") {
        const name = typeof data.player === "string" ? data.player.trim() : "";
        if (!name || !Number.isInteger(data.icone) || data.icone < 0 || data.icone > 7) return;
        const known = [...players.values()].find(p =>
          p.ip === ip && p.info.name.toLowerCase() === name.toLowerCase());
        if (known) {
          if (known.ws) return send(ws, { type: "nameTaken" });

          // L'identifiant Godot reste stable, mais l'ancien navigateur perd son accès.
          known.token = randomUUID();
          return attach(known);
        }
        if (phase !== "lobby") return send(ws, { type: "cantJoin" });
        const p = { id: randomUUID(), token: randomUUID(), info: { name, icone: data.icone,
          personal_state: { type: "wait", value: 0 } } };
        players.set(p.id, p);
        send(godot, { type: "join", id: p.id, player: p.info });
        return attach(p);
      }
      if (data.type !== "answer" || player?.ws !== ws) return;
      const state = player.info.personal_state;
      if (state.type === "wait" || !Number.isInteger(data.answer) ||
          data.answer < 0 || data.answer >= state.value) return;
      state.type = "wait";
      send(godot, { type: "playerAnswer", id: player.id, answer: data.answer, time: 0 });
    });

    ws.on("close", () => {
      if (player?.ws !== ws) return;
      player.ws = null;
      if (phase !== "lobby") return;
      player.expiry = setTimeout(() => {
        if (phase !== "lobby" || player.ws || !players.delete(player.id)) return;
        send(godot, { type: "leave", id: player.id });
      }, 30000);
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
