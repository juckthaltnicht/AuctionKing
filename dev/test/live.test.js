/* The hourly prices of the companion: loaded on demand while the game runs. Run: npm test */
'use strict';
const test = require('node:test'), assert = require('node:assert'), fs = require('fs'), path = require('path');
const { client, Lua, bytes } = require('./wow.js'), { ITEMS } = require('./house.js'), { R } = Lua;
const lua = (w, c) => R.one(w.lua(bytes('local _, ns = ... ' + c)));
const price = (w, id) => { const r = lua(w, `local r = ns.Prices.Get(${id}) return r and r.min .. ":" .. r.count`); return r && r.split(':').map(Number); };
const now = (w) => Math.floor(w.server + w.now);
// slots: how many folders exist. w.file: what they contain at the moment of loading, { at, price }
const up = (slots, before) => {
  const w = client(), used = (w.slotsUsed = new Set()), C = w.G.get('C_AddOns');
  C.set('DoesAddOnExist', (n) => [+(/^AuctionKing_Live(\d+)$/.exec(n) || [])[1] <= slots]); C.set('IsAddOnLoaded', (n) => [used.has(n)]);
  C.set('LoadAddOn', (n) => { used.add(n); if (w.file) lua(w, `AuctionKingData = AuctionKingData or {} AuctionKingData[110] = { at = ${w.file.at}, built = ${w.file.at + 60}, live = true, text = "${ITEMS.map(([id]) => `${id}:${w.file.price}:${w.file.price}:9:777:25:12 `).join('\\n')}\\n" }`); return w.refused ? [false, 'DISABLED'] : [true]; });
  if (before) before(w); w.start(); lua(w, 'WEB = 0 ns.Listen("WEB", function() WEB = WEB + 1 end)'); w.wait(1); return w;
};
test('in the forest the prices of the last hour come in on their own, one slot per hour', () => {
  const w = up(12, (w) => { w.file = { at: now(w) - 600, price: 500 }; }); w.wait(10);
  assert.deepEqual(price(w, 14047), [500, 9]); assert.equal(lua(w, 'return ns.Prices.house.by'), 'Forever AH'); assert.equal(lua(w, 'return WEB'), 1, 'told to the sync'); assert.equal(lua(w, 'return ns.Web.Sold(14047)'), 2.5); assert.equal(w.slotsUsed.size, 1); assert.ok(!w.ah.open);
  w.wait(3000); assert.equal(w.slotsUsed.size, 1, 'nothing newer to expect yet'); w.file = { at: w.file.at + 3600, price: 600 }; w.wait(700); assert.deepEqual(price(w, 14047), [600, 9]); assert.equal(w.slotsUsed.size, 2); assert.equal(lua(w, 'return WEB'), 2);
  assert.equal(lua(w, 'return AuctionKingData[110]'), undefined, 'the text is given back');
});
test('a list that comes a little late is there a few minutes later, not a quarter of an hour', () => {
  // As on 1 January 2027: made 65 minutes after the last one, written six minutes after that. The look at 69 minutes is too early.
  const w = up(12, (w) => { w.file = { at: now(w) - 600, price: 500 }; }), first = w.file.at; w.wait(10); while (now(w) < first + 71 * 60) w.wait(10);
  assert.equal(w.slotsUsed.size, 2, 'looked too early'); assert.deepEqual(price(w, 14047), [500, 9]); w.file = { at: first + 65 * 60, price: 600 }; w.wait(180);
  assert.deepEqual(price(w, 14047), [600, 9]); assert.equal(w.slotsUsed.size, 3);
});
test('the age is shown in minutes for up to two hours', () => { const w = up(0), ago = (m) => lua(w, `return ns.Ago(ns.Now() - ${m * 60})`); assert.match(ago(20), /20/); assert.match(ago(113), /113/); assert.match(ago(121), /\b2\b/); });
test('without the companion hardly a slot is used, and the player is told that the prices are old', () => {
  const w = up(12, (w) => { w.file = { at: now(w) - 7200, price: 500 }; }); w.wait(20); assert.deepEqual(price(w, 14047), [500, 9]); assert.ok(lua(w, 'return ns.Web.Note()')); w.wait(4 * 3600); assert.ok(w.slotsUsed.size <= 5, w.slotsUsed.size + ' slots'); assert.equal(lua(w, 'return WEB'), 1);
});
test('not in combat, not with fresh prices, not when switched off, and all is well without slots', () => {
  let w = up(12, (w) => { w.combat = true; w.file = { at: now(w) - 600, price: 5 }; }); w.wait(60); assert.equal(w.slotsUsed.size, 0); w.combat = false; w.wait(35); assert.equal(w.slotsUsed.size, 1);
  w = up(12, (w) => { w.file = { at: now(w) - 600, price: 5 }; }); lua(w, 'ns.Prices.house.at = ns.Now() ns.Prices.house.web = ns.Now() - 2 * 3600 ns.Prices.house.source = ns.Web.SOURCE'); w.wait(60); assert.equal(w.slotsUsed.size, 0);
  w = up(12, (w) => { w.file = { at: now(w) - 600, price: 5 }; }); lua(w, 'ns.db.web = false'); w.wait(60); assert.equal(w.slotsUsed.size, 0);
  w = up(0); w.wait(60); lua(w, 'ns.Web.Report()'); assert.equal(lua(w, 'return ns.Web.Note()'), undefined);
  w = up(12, (w) => { w.refused = true; }); w.wait(60); assert.equal(price(w, 14047), undefined); lua(w, 'ns.Web.Report()'); assert.ok(w.log.join().includes('DISABLED'));
});
test('an own scan that is newer stays, history and sales of an earlier list too', () => {
  const w = up(12, (w) => { lua(w, `AuctionKingData = { [110] = { live = true, at = ${now(w) - 90000}, text = "14047:100:100:5:2300:40:14 ${Math.floor(now(w) / 86400) - 2},2000,80\\n999:100:100:5:4321:70:14 " } }`); }); w.wait(2); lua(w, 'ns.Prices.house.at = ns.Now() - 4000 ns.Prices.Put(14047, 321, 321, 7, ns.Now() - 100)');
  w.file = { at: now(w) - 900, price: 500 }; w.wait(40); assert.deepEqual(price(w, 14047), [321, 7]); assert.deepEqual(price(w, 2589), [500, 9]); assert.equal(lua(w, 'return ns.Web.Sold(999)'), 7, 'still known'); assert.ok(lua(w, 'return #ns.Prices.Days(14047)') >= 2);
});
test('the houses of the companion are the same as in the add-on, and its files can be read', () => {
  const ps = fs.readFileSync(path.join(__dirname, '../../Companion/AuctionKing-Companion.ps1'), 'utf8'), src = fs.readFileSync(path.join(__dirname, '../../AuctionKing/Core/Web.lua'), 'utf8');
  const known = Object.fromEntries([...ps.matchAll(/'(\d+)([AHN])' = (\d+)/g)].map((m) => [m[1] + m[2], +m[3]])), own = {}; for (const m of src.matchAll(/\[(\d+)\] = \{ A = (\d+), H = (\d+), N = (\d+) \}/g)) Object.assign(own, { [m[1] + 'A']: +m[2], [m[1] + 'H']: +m[3], [m[1] + 'N']: +m[4] }); assert.equal(Object.keys(own).length, 12); assert.deepEqual(known, own);
  assert.equal(/\$Slots = (\d+)/.exec(ps)[1], /SLOTS, SLOT = (\d+)/.exec(src)[1]);
  const line = "if GetCurrentRegion() == $($d.region) then AuctionKingData[$($d.house)] = { at = $($d.at), built = $($d.built), live = true, text = [[`n$($d.text)]] } end`n"; assert.ok(ps.includes(line));
  const w = up(12), at = now(w) - 600; lua(w, 'AuctionKingData = AuctionKingData or {} ' + line.replace('$($d.region)', 3).replace('$($d.house)', 110).replace('$($d.at)', at).replace('$($d.built)', at).replace('$($d.text)', '14047:500:510:9000:2300:1234:14 \n').replace(/`n/g, '\n')); lua(w, 'ns.Web.Load()'); w.wait(1); assert.deepEqual(price(w, 14047), [500, 9000]);
});
test('/ak data test loads at once, the time of an earlier source is forgotten', () => {
  const w = up(12, (w) => { lua(w, 'AuctionKingDB = nil'); w.file = { at: now(w) - 600, price: 5 }; }); lua(w, 'ns.Prices.house.at = ns.Now() ns.Prices.house.web = ns.Now() - 1800 ns.Prices.house.source = nil'); w.wait(8); assert.equal(w.slotsUsed.size, 0);
  lua(w, 'ns.Web.Start()'); assert.equal(lua(w, 'return ns.Prices.house.web'), undefined); R.call(w.G.get('SlashCmdList').get('AUCTIONKING'), ['data test']); w.wait(2); assert.equal(w.slotsUsed.size, 1); assert.ok(lua(w, 'return ns.Prices.house.web') > 0); assert.match(w.log.join('\n'), /prices from/);
});

/* The newest always wins: Forever AH, another player, or the own scan. */
const full = (w) => w.name + ' ' + w.last;
const net = (list, seconds) => { for (let i = 0; i < seconds * 4; i++) { for (const w of list) w.wait(0.25); for (const w of list) for (const m of w.addon.splice(0)) for (const v of list) v.fire('CHAT_MSG_ADDON', m[0], m[1], m[2], bytes(full(w)) + '-Realm', '', 0, 0, m[2] === 'CHANNEL' ? m[3] : ''); } };
const scanned = (w, at, price, by = '') => lua(w, `local f = {} for _, id in ipairs({ ${ITEMS.map(([id]) => id)} }) do f[id] = { ${price}, ${price}, 7 } end ns.Prices.PutAll(f, ${at}, "${by}")`);
const at = (w) => lua(w, 'return ns.Prices.house.at');
test('Forever AH is 40 minutes old, the scan of a player 20: the scan is taken, everywhere', () => {
  const a = up(12, (w) => { w.name = 'Aa'; }), b = up(0, (w) => { w.name = 'Bb'; }), t = now(a); a.file = { at: t - 2400, price: 400 }; scanned(b, t - 1200, 200); net([a, b], 90);
  for (const w of [a, b]) { assert.equal(at(w), t - 1200, w.name); assert.deepEqual(price(w, 14047), [200, 7], w.name); } assert.equal(lua(a, 'return ns.Web.Sold(14047)'), 2.5, 'the sales per day are taken anyway');
});
test('the scan of a player is 50 minutes old, Forever AH 10: the list is taken and reaches players without the companion', () => {
  const a = up(12, (w) => { w.name = 'Aa'; }), b = up(0, (w) => { w.name = 'Bb'; }), t = now(a); scanned(a, t - 3000, 200); scanned(b, t - 3000, 200); a.file = { at: t - 600, price: 400 }; net([a, b], 90);
  for (const w of [a, b]) { assert.equal(at(w), t - 600, w.name); assert.deepEqual(price(w, 14047), [400, 9], w.name); } assert.ok(!a.ah.open && !b.ah.open, 'nobody is at the auction house');
});
test('an own scan after the list replaces it and goes to the others', () => {
  const a = up(12, (w) => { w.name = 'Aa'; w.file = { at: now(w) - 600, price: 400 }; }), b = up(0, (w) => { w.name = 'Bb'; }); net([a, b], 60); const old = at(b); assert.ok(old > 0);
  a.openAH(); net([a, b], 90); assert.ok(at(a) > old); assert.equal(at(b), at(a)); assert.notEqual(price(b, 14047)[0], 400);
});
test('newer than an hour all the time, and no slot for a list that cannot be newer', () => {
  const w = up(12), t0 = now(w); let worst = 0; for (let m = 0; m < 9 * 60; m++) { w.file = { at: t0 - 600 + Math.floor((now(w) - t0 - 420 + 600) / 3600) * 3600, price: 300 + m }; w.wait(60); worst = Math.max(worst, now(w) - at(w)); }
  assert.ok(worst <= 3600 + 660, 'at most ' + Math.round(worst / 60) + ' min'); assert.ok(w.slotsUsed.size <= 11, w.slotsUsed.size + ' slots');
  const v = up(12, (x) => { x.file = { at: now(x) - 600, price: 5 }; }); v.wait(10); assert.equal(v.slotsUsed.size, 1); for (let m = 0; m < 180; m++) { if (m % 10 === 0) scanned(v, now(v), 50); v.wait(60); } assert.equal(v.slotsUsed.size, 1, 'the scans of the players are newer');
});
test('a complete list from another player: what is missing in it is sold out', () => {
  const a = up(0, (w) => { w.name = 'Aa'; }), b = up(0, (w) => { w.name = 'Bb'; }), t = now(a); lua(b, `ns.Prices.PutAll({ [14047] = { 5, 5, 5 }, [999] = { 5, 5, 5 } }, ${t - 9000}, "")`); scanned(a, t - 60, 70);
  lua(a, 'ns.Prices.house.items[999] = nil'); lua(b, 'ns.Prices.house.at = 1'); lua(a, `for id in pairs(ns.Prices.house.items) do local r = ns.Prices.Get(id) r.changed = 1 ns.Prices.house.items[id] = ("%d:%d:%d:%d:%d:%d"):format(r.min, r.market, r.count, r.seen, 1, r.ref) end`);
  lua(b, 'ns.Prices.house.at = 0'); net([a, b], 90); assert.equal(at(b), t - 60); assert.deepEqual(price(b, 999), [5, 0]); assert.deepEqual(price(b, 14047), [70, 7]);
});

/* The question about the hourly prices */
const asks = (w) => !!w.byText(w.G.get('AuctionKingWindow'), Buffer.from(w.get('L', 'H_YES'), 'latin1').toString('utf8'));
const press = (w, key) => { const b = w.byText(w.G.get('AuctionKingWindow'), Buffer.from(w.get('L', key), 'latin1').toString('utf8')); assert.ok(b, key); w.click(b); w.wait(1); };
test('the hourly prices are offered once, after the welcome, never to those who have them', () => {
  let w = client({ greet: true }); w.start(); w.wait(3); assert.equal(lua(w, 'return ns.UI.page'), 'welcome'); assert.ok(!asks(w)); lua(w, 'ns.UI.Show("home")'); w.wait(1); assert.ok(asks(w));
  lua(w, 'ns.UI.window:Hide()'); w.wait(1); lua(w, 'ns.UI.Open("buy")'); w.wait(1); assert.ok(asks(w), 'no answer yet'); press(w, 'H_NO'); assert.ok(!asks(w)); lua(w, 'ns.UI.Show("home")'); w.wait(1); assert.ok(!asks(w)); assert.equal(lua(w, 'return AuctionKingDB.hourlyAsked'), true);
  w = client({ greet: true }); w.start(); w.wait(3); lua(w, 'ns.UI.Show("home")'); w.wait(1); press(w, 'H_YES'); assert.ok(!asks(w)); press(w, 'H_DONE'); lua(w, 'ns.UI.Show("sell")'); w.wait(1); assert.ok(!asks(w));
  w = up(12); lua(w, 'AuctionKingDB.hourlyAsked = nil ns.UI.Open("home")'); w.wait(1); assert.ok(!asks(w), 'has the companion');
});
test('the state of the hourly prices', () => {
  const state = (w) => lua(w, 'return (ns.Web.State())'); assert.equal(state(up(0)), 'none'); let w = up(12, (x) => { x.file = { at: now(x) - 600, price: 5 }; }); assert.equal(state(w), 'wait'); w.wait(10); assert.equal(state(w), 'on');
  w.wait(4 * 3600); assert.equal(state(w), 'old', 'the companion was closed'); lua(w, 'ns.db.web = false'); assert.equal(state(w), 'off'); w = up(12); w.wait(10); assert.equal(state(w), 'wait');
});
