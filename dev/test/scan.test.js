/* How soon the auction house can be used after it opens. */
'use strict';
const test = require('node:test'), assert = require('node:assert');
const { client, Lua, bytes } = require('./wow.js'), { ITEMS } = require('./house.js'), { R } = Lua;
const lua = (w, c) => R.one(w.lua(bytes('local _, ns = ... ' + c)));
const up = (o = {}, before) => { const w = client(o); if (before) before(w); w.start(); w.wait(1); return w; };
const known = (w) => lua(w, 'return #ns.Prices.Ids()'), price = (w, id) => lua(w, `local r = ns.Prices.Get(${id}) return r and r.min`);
const cheapest = (w, id) => Math.min(...w.ah.offers.filter((o) => o.id === id).map((o) => o.unit));

// The complete list was asked for a moment ago, so only the pages of the search are left.
const used = (w) => lua(w, 'ns.db.fullAsked = ns.Now()');
test('the complete list goes first and is read at once, whatever the game still loads', () => {
  const w = up({}, (w) => { w.ah.slow = 0.7; }); w.openAH(); let s = 0; while (known(w) < ITEMS.length && s < 60) { w.wait(0.1); s += 0.1; w.fire('REPLICATE_ITEM_LIST_UPDATE'); }
  assert.ok(s < 2.5, s.toFixed(1) + ' s'); assert.ok(!w.ah.calls.includes('SendBrowseQuery'), 'no slow pages'); for (const [id] of ITEMS) assert.equal(price(w, id), cheapest(w, id));
});
test('a big auction house: 100 000 rows', () => {
  const w = up({}, (w) => { const o = w.ah.offers; for (let i = o.length; i < 100000; i++) o.push({ ...o[i % 300], a: i + 1e6 }); }); w.openAH(); w.wait(4); assert.equal(known(w), ITEMS.length); assert.ok(lua(w, 'return ns.Prices.house.at') > 0);
});
test('rows that are missing at first are waited for', () => {
  const w = up({}, (w) => { w.ah.holes = 3; }); w.openAH(); w.wait(1.5); assert.equal(lua(w, 'return ns.Prices.house.at'), 0); w.ah.holes = 0; w.wait(4); assert.ok(lua(w, 'return ns.Prices.house.at') > 0); assert.ok(!w.ah.calls.includes('SendBrowseQuery'));
});
test('the complete list another add-on asked for is read too', () => {
  const w = up(); lua(w, 'ns.db.autoScan = false'); w.openAH(); w.wait(2); assert.equal(known(w), 0); lua(w, 'C_AuctionHouse.ReplicateItems()'); w.wait(4); assert.equal(known(w), ITEMS.length); assert.equal(w.ah.full, 1);
});
test('names that come late are kept', () => {
  const w = up({}, (w) => { w.loaded.delete(14047); }); w.openAH(); w.wait(2.5); w.loaded.add(14047); w.wait(8); assert.equal(lua(w, 'return ns.db.names[14047]'), 'Runecloth');
});
test('pages of the search: every page counts at once', () => {
  const w = up(); used(w); w.openAH(); w.wait(1); assert.ok(known(w) > 0); assert.ok(known(w) < ITEMS.length); w.wait(5); assert.equal(known(w), ITEMS.length); for (const [id] of ITEMS) assert.equal(price(w, id), cheapest(w, id));
});
test('prices do not wait for the versions of gear', () => {
  const w = up({ bis: true }); lua(w, 'ns.db.quickScan = false'); let before; const A = w.G.get('C_AuctionHouse'), link = A.get('GetReplicateItemLink'); A.set('GetReplicateItemLink', (i) => { if (before === undefined) before = known(w); return R.call(link, [i], 'link'); });
  w.openAH(); w.wait(10); assert.ok(before > 0 || lua(w, 'return ns.Prices.house.at') > 0); assert.ok(lua(w, 'return ns.Prices.house.gear.text').includes('of the Bear'));
});
test('a search of the player stops the quick scan, what was read stays, the complete list follows', () => {
  const w = up(); used(w); w.openAH(); w.wait(0.8); const n = known(w); assert.ok(n > 0); lua(w, 'ns.UI.SearchFor("cloth")'); w.wait(1); assert.ok(lua(w, 'return #ns.AH.results') > 0); assert.ok(known(w) >= n); lua(w, 'ns.db.fullAsked = 0'); w.wait(20); assert.equal(w.ah.full, 1); assert.equal(known(w), ITEMS.length);
});
test('what is sold out at the end of the quick scan is known as sold out', () => {
  const w = up(); used(w); w.openAH(); w.wait(8); w.closeAH(); w.ah.offers = w.ah.offers.filter((o) => o.id !== 13468); w.wait(120); used(w); lua(w, 'ns.db.quickEvery = 1'); w.openAH(); w.wait(8); assert.equal(lua(w, 'return ns.Prices.Get(13468).count'), 0); assert.ok(lua(w, 'return ns.Prices.Get(2589).count') > 0);
});
test('every scan leaves a note of what became of it', () => {
  const { client, bytes, Lua } = require('./wow.js'), w = client(); w.start(); w.wait(1); w.openAH(); w.wait(40);
  const notes = Lua.R.one(w.lua(bytes('return table.concat(AuctionKingDB.scans, "\\n")'))); assert.match(notes, /full list asked\n.*full list read: \d+ rows.*\n.*full scan done/);
});
