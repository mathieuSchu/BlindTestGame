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

test("échelle : consignes privées, reprise et exclusion de l’auteur", {timeout:5000}, async t => {
  const game = new WebSocket.Server({port:0,host:"127.0.0.1"});
  await once(game,"listening");
  const server = createRelay("ws://127.0.0.1:" + game.address().port);
  server.listen(0,"127.0.0.1");
  const [godot] = await once(game,"connection");
  const phones = [];
  t.after(()=>{
    phones.forEach(ws=>ws.terminate());
    server.close();
    game.close();
  });
  send(godot,{type:"sync",phase:"lobby",sessions:{},answered:{},prompt:{type:"wait"}});
  async function connect(clientId) {
    const ws = new WebSocket("ws://127.0.0.1:" + server.address().port);
    phones.push(ws);
    await once(ws,"open");
    send(ws,{type:"identify",clientId});
    return [ws,await receive(ws)];
  }
  async function join(player) {
    const [ws] = await connect();
    const registration = receive(godot);
    send(ws,{type:"join",player,icone:0});
    return [ws,(await registration).id,(await receive(ws)).clientId];
  }
  const [a,idA] = await join("Alice");
  const [b,idB,token] = await join("Bob");
  const first = receive(a), second = receive(b);
  send(godot,{type:"question",mode:"write",questionId:1,numChoices:0,
    private:{[idA]:{target:6},[idB]:{target:2}}});
  const alice = await first;
  assert.deepEqual(alice.detail,{target:6});
  assert.equal(alice.private,undefined);
  assert.deepEqual((await second).detail,{target:2});
  const [c,restore] = await connect(token);
  assert.deepEqual(restore.player.personal_state.detail,{target:2});
  const clue = receive(godot);
  send(a,{type:"answer",questionId:1,answer:" "});
  send(a,{type:"answer",questionId:1,answer:"Un chat"});
  assert.equal((await clue).answer,"Un chat");
  const wait = receive(a), guess = receive(c);
  send(godot,{type:"question",mode:"slider",questionId:2,numChoices:11,exclude:idA,detail:{clue:"Un chat"}});
  assert.equal((await wait).type,"wait");
  assert.deepEqual((await guess).detail,{clue:"Un chat"});
  const answer = receive(godot);
  send(a,{type:"answer",questionId:2,answer:6});
  send(c,{type:"answer",questionId:2,answer:11});
  send(c,{type:"answer",questionId:2,answer:10});
  assert.deepEqual(await answer,{type:"playerAnswer",id:idB,questionId:2,answer:10});
  const range = receive(c);
  send(godot,{type:"question",mode:"slider",questionId:3,min:1885,numChoices:10});
  assert.equal((await range).min,1885);
  const [, resumed] = await connect(token);
  assert.equal(resumed.player.personal_state.min,1885);
  assert.equal(resumed.player.personal_state.numChoices,10);
  const year = receive(godot);
  for (const value of [1884,1885.5,1895,1894]) {
    send(phones.at(-1),{type:"answer",questionId:3,answer:value});
  }
  assert.deepEqual(await year,{type:"playerAnswer",id:idB,questionId:3,answer:1894});
  const plain = receive(a), reduced = receive(phones.at(-1));
  send(godot,{type:"question",mode:"qcm",questionId:4,numChoices:4,private:{[idB]:{allowed:[1,3]}}});
  assert.equal((await plain).detail,undefined);
  assert.deepEqual((await reduced).detail.allowed,[1,3]);
  const [phone, restored] = await connect(token);
  assert.deepEqual(restored.player.personal_state.detail.allowed,[1,3]);
  const selected = receive(godot);
  for (const value of [0,2,3]) send(phone,{type:"answer",questionId:4,answer:value});
  assert.equal((await selected).answer,3);
  const skipped = receive(a), available = receive(phone);
  send(godot,{type:"question",mode:"bonus",questionId:5,numChoices:3,
    private:{[idA]:{allowed:[0]},[idB]:{allowed:[0,2]}}});
  assert.equal((await skipped).type,"wait");
  assert.deepEqual((await available).detail.allowed,[0,2]);
  const bonus = receive(godot);
  for (const value of [1,2]) send(phone,{type:"answer",questionId:5,answer:value});
  assert.equal((await bonus).answer,2);
  const [, locked] = await connect(token);
  assert.equal(locked.player.personal_state.type,"wait");
  const writing = receive(a), spectator = receive(phones.at(-1));
  send(godot,{type:"question",mode:"write",questionId:6,numChoices:0,
    private:{[idA]:{number:3,total:3,target:8}}});
  assert.deepEqual((await writing).detail,{number:3,total:3,target:8});
  assert.equal((await spectator).type,"wait");
  const [, waiting] = await connect(token);
  assert.equal(waiting.player.personal_state.type,"wait");
});
