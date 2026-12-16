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
  send(godot, { type: "sync", phase: "lobby", sessions: {}, answered: {}, prompt: { type: "wait" } });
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
  send(godot, { type: "question", numChoices: 4, questionId: 1 });
  await receive(replacement);
  replacement.close();
  await once(replacement, "close");
  const other = await phone(null, "127.0.0.2");
  join(other, "Alice");
  assert.equal((await receive(other)).type, "cantJoin");
  const c = await phone();
  const identity = receive(godot);
  join(c, "alice");
  assert.equal((await identity).type, "identity");
  const restored = await receive(c);
  assert.equal(restored.player.personal_state.type, "question");
  assert.notEqual(restored.clientId, token);
  const answer = receive(godot);
  send(c, { type: "answer", questionId: 1, answer: 1, clientId: bob });
  assert.equal((await answer).id, id);
  const next = receive(godot);
  send(c, { type: "answer", questionId: 1, answer: 2 });
  send(b, { type: "answer", questionId: 1, answer: 3 });
  assert.equal((await next).id, bob);
});

test("coupure Godot : restauration sans réinscription ni réponse tardive", { timeout: 8000 }, async t => {
  const game = new WebSocket.Server({ port: 0, host: "127.0.0.1" });
  await once(game, "listening");
  const server = createRelay("ws://127.0.0.1:" + game.address().port);
  server.listen(0, "127.0.0.1");
  const [first] = await once(game, "connection");
  const phone = new WebSocket("ws://127.0.0.1:" + server.address().port);
  t.after(() => {
    phone.terminate();
    server.close();
    game.close();
  });
  send(first, { type: "sync", phase: "lobby", sessions: {}, answered: {}, prompt: { type: "wait" } });
  await once(phone, "open");
  send(phone, { type: "identify" });
  assert.equal((await receive(phone)).type, "needLogin");
  const join = receive(first);
  send(phone, { type: "join", player: "Élodie", icone: 1 });
  const token = (await receive(phone)).clientId;
  const { id, ip, digest, player } = await join;
  const reconnect = once(game, "connection");
  first.terminate();
  assert.equal((await receive(phone)).type, "offline");
  const [second] = await reconnect;
  const sessions = { [id]: { ...player, ip, digest } };
  send(second, { type: "sync", phase: "manche", sessions, answered: { [id]: true },
    prompt: { type: "question", questionId: 2, numChoices: 4 } });
  const restored = await receive(phone);
  assert.equal(restored.clientId, token);
  assert.equal(restored.player.personal_state.type, "wait");
  send(second, { type: "question", questionId: 3, numChoices: 4 });
  await receive(phone);
  send(phone, { type: "answer", answer: 0, questionId: 2 });
  send(phone, { type: "answer", answer: 1, questionId: 3 });
  assert.deepEqual(await receive(second), { type: "playerAnswer", id, answer: 1, questionId: 3 });
});
