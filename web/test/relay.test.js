const test = require("node:test");
const assert = require("node:assert/strict");
const { once } = require("node:events");
const WebSocket = require("ws");
const createRelay = require("../server");

const send = (ws, data) => ws.send(JSON.stringify(data));
const receive = async ws => JSON.parse((await once(ws, "message"))[0].toString());

test("sessions distinctes, reprise IP + pseudo et réponse unique", { timeout: 5000 }, async t => {
  const game = new WebSocket.Server({ port: 0, host: "127.0.0.1" });
  await once(game, "listening");
  const server = createRelay("ws://127.0.0.1:" + game.address().port);
  const phones = [];
  t.after(() => {
    for (const phone of phones) phone.terminate();
    server.close();
    game.close();
  });
  server.listen(0, "127.0.0.1");
  const [godot] = await once(game, "connection");
  async function phone(clientId, localAddress = "127.0.0.1") {
    const ws = new WebSocket("ws://127.0.0.1:" + server.address().port, { localAddress });
    phones.push(ws);
    await once(ws, "open");
    send(ws, { type: "identify", clientId });
    const result = await receive(ws);
    assert.equal(result.type, clientId ? "restore" : "needLogin");
    return ws;
  }
  const join = (ws, player) => send(ws, { type: "join", player, icone: 2 });
  const a = await phone();
  const first = receive(godot);
  join(a, "Alice");
  const token = (await receive(a)).clientId;
  const id = (await first).id;
  const b = await phone();
  join(b, "Alice");
  assert.equal((await receive(b)).type, "nameTaken");
  const second = receive(godot);
  join(b, "Bob");
  await receive(b);
  const bob = (await second).id;
  assert.notEqual(id, bob);
  const replacement = await phone(token);
  send(godot, { type: "setState", state: "manche" });
  await receive(replacement);
  send(godot, { type: "question", numChoices: 4 });
  await receive(replacement);
  replacement.close();
  await once(replacement, "close");
  const other = await phone(null, "127.0.0.2");
  join(other, "Alice");
  assert.equal((await receive(other)).type, "cantJoin");
  const c = await phone();
  join(c, "alice");
  const restored = await receive(c);
  assert.equal(restored.player.personal_state.type, "question");
  assert.notEqual(restored.clientId, token);
  const answer = receive(godot);
  send(c, { type: "answer", answer: 1, clientId: bob });
  assert.equal((await answer).id, id);
  const next = receive(godot);
  send(c, { type: "answer", answer: 2 });
  send(b, { type: "answer", answer: 3 });
  assert.equal((await next).id, bob);
});
