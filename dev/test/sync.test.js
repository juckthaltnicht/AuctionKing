/* The live sync under the conditions of WoW Forever: many players, full channels, several servers. */
'use strict';
const test = require('node:test'), assert = require('node:assert');
const { client, Lua, bytes } = require('./wow.js'), { R } = Lua;
const lua = (w, c) => R.one(w.lua(bytes('local _, ns = ... ' + c)));
const up = (o = {}) => { const w = client(o); if (o.setup) o.setup(w); w.start(); w.wait(1); return w; };
const full = (w) => w.name + ' ' + w.last;
const NAME = (i) => 'P' + String.fromCharCode(97 + (i % 26), 97 + Math.floor(i / 26)) + 'x';
const crowd = (n, o = {}) => Array.from({ length: n }, (_, i) => up({ name: NAME(i), last: 'Same', ...o }));
const at = (w) => lua(w, 'return ns.Prices.house.at'), peers = (w) => lua(w, 'return ns.Sync.Peers()'), state = (w) => lua(w, 'return ns.Sync.State()');
// room: how many players a channel takes
const world = (list, room = 1e9) => {
  const rooms = new Map(); // server:name -> set of clients
  const run = (seconds, lose = () => false) => { for (let i = 0; i < seconds * 4; i++) {
    for (const w of list) {
      for (const [k, s] of rooms) if (s.has(w) && !w.joined.has(k.slice(k.indexOf(':') + 1))) s.delete(w);
      w.full.clear(); for (const [k, s] of rooms) if (k.startsWith(w.sid + ':') && s.size >= room && !s.has(w)) w.full.add(k.slice(k.indexOf(':') + 1));
      w.wait(0.25);
      for (const n of w.joined.keys()) if (!w.full.has(n)) { const k = w.sid + ':' + n; if (!rooms.has(k)) rooms.set(k, new Set()); rooms.get(k).add(w); }
    }
    for (const w of list) for (const m of w.addon.splice(0)) {
      run.sent = (run.sent || 0) + 1; run.kinds[m[1].slice(0, 2)] = (run.kinds[m[1].slice(0, 2)] || 0) + 1;
      let to; if (m[2] === 'CHANNEL') to = [...(rooms.get(w.sid + ':' + m[3]) || [])]; else if (m[2] === 'WHISPER') to = list.filter((v) => bytes(full(v)) === m[3].replace(/-.*/, '')); else if (m[2] === 'BN') to = list.filter((v) => v.bn === m[3]); else to = list.filter((v) => v !== w && v.members.length && w.members.length);
      for (const v of to) if (!lose(m, v, w)) { if (m[2] === 'BN') v.fire('BN_CHAT_MSG_ADDON', m[0], m[1], 'WHISPER', w.bn); else v.fire('CHAT_MSG_ADDON', m[0], m[1], m[2], bytes(full(w)) + '-Realm', '', 0, 0, m[2] === 'CHANNEL' ? m[3] : ''); }
    }
  } };
  run.kinds = {}; run.rooms = rooms; return run;
};

test('two players see each other shortly after the login, also without any prices', () => {
  const p = crowd(2), run = world(p); run(20); for (const w of p) { assert.equal(peers(w), 1); assert.equal(state(w), 'on'); }
  const late = up({ name: 'Late' }); p.push(late); run(25); assert.equal(peers(late), 2); assert.equal(peers(p[0]), 2);
});
test('own messages are not another player, names have two parts', () => { const p = [up({ name: 'Machenwa', last: 'Nhbolodrauß' })], run = world(p); run(40); assert.equal(peers(p[0]), 0); assert.equal(state(p[0]), 'alone'); });
test('a scan at the auction house reaches somebody in the forest within a minute', () => {
  const p = crowd(2), run = world(p); run(20); p[0].openAH(); let s = 0; while (!(at(p[1]) > 0 && at(p[1]) === at(p[0])) && s < 200) { run(1); s++; } assert.ok(s <= 60, s + ' s'); assert.ok(!p[1].ah.open);
});
test('friends connect servers, by whisper and by Battle.net', () => {
  for (const way of ['friends', 'bnet']) {
    const p = [up({ name: 'Aa', server: 1 }), up({ name: 'Ab', server: 1 }), up({ name: 'Ba', server: 2 }), up({ name: 'Bb', server: 2 })]; for (const w of p) w.sid = 'AB'.indexOf(w.name[0]) + 1;
    p[1].bn = 71; p[2].bn = 72; if (way === 'friends') { p[1].friends = ['Ba Storm']; p[2].friends = ['Ab Storm']; } else { p[1].bnet = [72]; p[2].bnet = [71]; }
    const run = world(p); run(20); p[0].openAH(); run(150); for (const w of p) assert.equal(at(w), at(p[0]), way + ' ' + w.name); assert.ok(at(p[0]) > 0);
  }
});
test('a full channel: the next one is used, and news gets there', () => {
  const p = crowd(8), run = world(p, 5); run(240); const used = [...run.rooms].filter(([, s]) => s.size).map(([k, s]) => [k, s.size]); assert.equal(used.length, 2, JSON.stringify(used)); for (const w of p) assert.equal(state(w), 'on', w.name);
});
test('a crowd: everybody gets the scans, nobody is throttled, the channel stays quiet', { timeout: 120000 }, () => {
  const p = crowd(60), run = world(p); run(40); for (const w of p) assert.ok(peers(w) > 5, w.name + ' sees ' + peers(w));
  const hello = run.sent; p[0].openAH(); p[1].openAH(); p[2].openAH(); run(150);
  const newest = Math.max(...p.map(at)); assert.ok(newest > 0); for (const w of p) assert.ok(newest - at(w) <= 120, w.name + ' ' + (newest - at(w)));
  assert.equal(p.reduce((a, w) => a + (w.throttled || 0), 0), 0); assert.ok(run.sent < 400, run.sent + ' messages, ' + hello + ' for the start: ' + JSON.stringify(run.kinds));
});
test('lost parts are asked for again in a crowd', () => { const p = crowd(6), run = world(p); run(20); let n = 0; p[0].openAH(); run(240, (m, v) => /^D1/.test(m[1]) && v === p[3] && ++n < 3); assert.equal(at(p[3]) >= at(p[0]) - 120 && at(p[3]) > 0, true); });
test('the sync tells what it does', () => { const p = crowd(2), run = world(p); run(20); p[0].log.length = 0; R.call(p[0].G.get('SlashCmdList').get('AUCTIONKING'), ['sync']); assert.match(p[0].log.join('\n'), /CHANNEL:AuctionKing14A/); });
