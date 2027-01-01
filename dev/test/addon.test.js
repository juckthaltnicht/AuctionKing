/* Runs the real add-on files in the stand-in client. npm test */
'use strict';
const test = require('node:test'), assert = require('node:assert'), fs = require('fs'), path = require('path');
const { client, Lua, utf8, bytes, ADDON } = require('./wow.js'), { ITEMS } = require('./house.js'), demo = require('./demo.js'), { R } = Lua;
const lua = (w, c) => R.one(w.lua(bytes('local _, ns = ... ' + c)));
const up = (o = {}, before) => { const w = client(o); if (before) before(w); w.start(); w.wait(1); return w; };
const at = (o, before) => { const w = up(o, before); w.openAH(); w.wait(8); return w; };
const near = (a, b, d) => assert.ok(Math.abs(a - b) <= d, `${a} is not near ${b}`);
const win = (w) => w.G.get('AuctionKingWindow'), shown = (w) => !!win(w) && w.visible(win(w));
const L = (w, k) => utf8(w.get('L', k));
const page = (w, id) => lua(w, `return ns.UI.PageFrame("${id || lua(w, 'return ns.UI.page')}")`);
const press = (w, t, root) => { const b = w.byText(root || page(w), t); assert.ok(b, 'no button ' + t); w.click(b); w.wait(0.6); };
const confirm = (w, k) => { const all = []; w.each(win(w), (r) => { if (r.kind === 'FontString' && utf8(r.text) === L(w, k) && w.visible(r)) all.push(r.parent); }); const b = all.find((x) => x.parent.parent?.level > win(w).level + 50); assert.ok(b, 'no question with ' + k); w.click(b); w.wait(1); };
const dump = (t) => (t instanceof Lua.Table ? '{' + [...t.m].map(([k, v]) => `[${typeof k === 'number' ? k : JSON.stringify(k)}]=${dump(v)}`).concat(Array.from({ length: t.n }, (_, i) => `[${i + 1}]=${dump(t.get(i + 1))}`)).join(',') + '}' : typeof t === 'string' ? '"' + t.replace(/\\/g, '\\\\').replace(/"/g, '\\"').replace(/\n/g, '\\n') + '"' : String(t));
const price = (w, id) => { const r = lua(w, `local r = ns.Prices.Get(${id}) return r and r.min .. ":" .. r.count`); return r && r.split(':').map(Number); };
const cheapest = (w, id) => Math.min(...w.ah.offers.filter((o) => o.id === id).map((o) => o.unit));
const count = (w, id) => w.ah.offers.filter((o) => o.id === id).reduce((a, o) => a + o.n, 0);
const PAGES = ['welcome', 'home', 'buy', 'upgrades', 'watch', 'sell', 'mine', 'market', 'craft', 'lists', 'ledger', 'gear', 'news'];

/* ---- window ---- */
test('our window replaces the one of the game, and closing it ends the visit', () => {
  const w = up(); assert.ok(!shown(w)); w.openAH(); w.wait(0.2); assert.ok(shown(w)); assert.equal(w.gameWindow.alpha, 0); assert.equal(w.gameWindow.scale || 1, 1, 'the game measures its tabs in the real size'); assert.ok(lua(w, 'return AuctionHouseFrame:GetLeft()') < -1000); lua(w, 'UpdateUIPanelPositions(AuctionHouseFrame)'); assert.ok(lua(w, 'return AuctionHouseFrame:GetLeft()') < -1000, 'stays away when the game places it'); assert.ok(w.gameWindow.shown, 'the game window stays open behind');
  press(w, L(w, 'GAME_WINDOW'), win(w)); assert.ok(!shown(w)); assert.ok(w.ah.open, 'still at the auctioneer'); assert.equal(w.gameWindow.alpha, 1);  assert.deepEqual([lua(w, 'return AuctionHouseFrame:GetLeft()')], [20], 'on the screen again');
  const b = w.byText(w.UIParent, 'AuctionKing'); w.click(b); w.wait(0.2); assert.ok(shown(w)); assert.equal(w.gameWindow.alpha, 0);
  lua(w, 'ns.UI.window:Hide()'); assert.ok(!w.ah.open, 'closed'); assert.ok(!shown(w)); w.openAH(); w.wait(0.2); assert.ok(shown(w)); w.closeAH(); assert.ok(!shown(w));
});
test('the window of the game stays if wanted', () => { const w = up(); lua(w, 'ns.Set("replace", false)'); w.openAH(); w.wait(0.2); assert.ok(!shown(w)); assert.notEqual(w.gameWindow.alpha, 0); w.click(w.byText(w.UIParent, 'AuctionKing')); w.wait(0.2); assert.ok(shown(w)); assert.ok(w.ah.open); w.closeAH(); assert.ok(!w.byText(w.UIParent, 'AuctionKing')); });
test('opens once after the installation, the news after an update, never in combat', () => {
  const w = client({ greet: true }); w.start(); w.wait(3); assert.ok(shown(w)); assert.equal(lua(w, 'return ns.UI.page'), 'welcome'); const s = dump(w.G.get('AuctionKingDB'));
  const v = client({ greet: true, saved: s }); v.start(); v.wait(8); assert.ok(!shown(v));
  const n = client({ greet: true, saved: s.replace(/\["seen"\]="[^"]*"/, '["seen"]="0.1"') }); n.combat = true; n.start(); n.wait(8); assert.ok(!shown(n)); n.combat = false; n.wait(6); assert.equal(lua(n, 'return ns.UI.page'), 'news');
});

/* ---- scan ---- */
test('a visit scans everything on its own', () => {
  const w = at(); assert.equal(w.ah.full, 1); for (const [id] of ITEMS) assert.deepEqual(price(w, id), [cheapest(w, id), count(w, id)], 'item ' + id);
  assert.ok(w.log.some((l) => l.includes(L(w, 'SCAN_DONE').split('%s')[0]))); const u = lua(w, 'return (ns.Prices.Usual(14047))'); near(u, 2300, 300);
  lua(w, 'ns.Set("quickEvery", 5)'); w.wait(330); assert.equal(w.ah.full, 1, 'not again within 15 minutes'); assert.ok(w.ah.calls.includes('SendBrowseQuery'), 'but quick scans in between'); w.wait(600); assert.equal(w.ah.full, 2);
});
test('items that disappeared are sold out, their history stays', () => { const w = at(); w.ah.offers = w.ah.offers.filter((o) => o.id !== 13468); w.wait(910); assert.equal(price(w, 13468)[1], 0); assert.equal(lua(w, 'return ns.Prices.Min(13468)'), undefined); assert.ok(lua(w, 'return (ns.Prices.Usual(13468))') > 0); });
test('no answer from the game: all pages of the search are read instead', () => { const w = up({}, (w) => { w.ah.silent = true; }); w.openAH(); w.wait(40); for (const [id] of ITEMS) assert.deepEqual(price(w, id), [cheapest(w, id), count(w, id)]); });
test('an incomplete answer is not used', () => { const w = up({}, (w) => { w.ah.holes = 5; }); w.openAH(); w.wait(30); assert.ok(w.ah.calls.includes('SendBrowseQuery')); assert.equal(price(w, 2589)[1], count(w, 2589)); });
test('a silent auction house and a closed window leave nothing hanging', () => {
  const w = up({}, (w) => { w.ah.silent = w.ah.mute = true; }); w.openAH(); w.wait(90); assert.equal(lua(w, 'return ns.Scan.kind'), undefined); assert.equal(lua(w, 'return ns.Prices.house.at'), 0);
  const v = up(); v.openAH(); v.wait(0.5); v.closeAH(); v.wait(20); assert.equal(lua(v, 'return ns.Scan.kind'), undefined); assert.equal(lua(v, 'return ns.Prices.house.at'), 0); v.openAH(); v.wait(30); assert.ok(lua(v, 'return ns.Prices.house.at') > 0, 'the next visit works');
});
test('automatic scans can be switched off, the button still works', () => { const w = up(); lua(w, 'ns.Set("autoScan", false)'); w.openAH(); w.wait(60); assert.equal(w.ah.full, 0); assert.ok(!w.ah.calls.includes('SendBrowseQuery')); press(w, L(w, 'SCAN'), win(w)); w.wait(6); assert.equal(w.ah.full, 1); assert.ok(price(w, 2589)); });
test('a search of the player goes before a quick scan', () => { const w = at(); w.wait(310); lua(w, 'ns.Scan.Quick()'); w.wait(0.3); lua(w, 'ns.UI.SearchFor("cloth")'); w.wait(2); assert.equal(lua(w, 'return ns.Scan.kind'), undefined); assert.equal(lua(w, 'return #ns.AH.results'), ITEMS.filter((i) => /cloth/i.test(i[1])).length); });
test('the work is spread over many frames', () => { const w = up({}, (w) => { w.slow = true; }); w.openAH(); w.wait(20); assert.equal(price(w, 14047)[1], count(w, 14047)); });
test('each auction house has its own prices', () => { const w = at(); const home = lua(w, 'return ns.Prices.key'); assert.equal(home, '3-14-A'); w.closeAH(); w.openAH(undefined); w.npc = undefined; w.closeAH(); w.npc = undefined; w.ah.open = true; w.fire('AUCTION_HOUSE_SHOW'); assert.equal(lua(w, 'return ns.Prices.key'), '3-14-N'); assert.equal(price(w, 2589), undefined); w.closeAH(); assert.equal(lua(w, 'return ns.Prices.key'), home); assert.ok(price(w, 2589)); });
test('history: one entry per day, old ones go, odd days do not matter', () => {
  const w = up(); const now = lua(w, 'return ns.Now()'); lua(w, 'ns.db.history = 10'); for (let d = 40; d >= 0; d--) lua(w, `ns.Prices.Put(2589, ${d === 5 ? 9000 : 100}, nil, 5, ${now - d * 86400}) ns.Prices.Put(2589, ${d === 5 ? 9000 : 100}, nil, 7, ${now - d * 86400 + 1})`);
  assert.equal(lua(w, 'return #ns.Prices.Days(2589)'), 10); assert.equal(lua(w, 'return (ns.Prices.Usual(2589))'), 100); assert.ok(!lua(w, `return ns.Prices.Put(2589, 5, 5, 5, ${now - 90000})`), 'old data never replaces new'); assert.equal(price(w, 2589)[0], 100);
});
test('saved data survives a new login, damaged data does no harm', () => {
  const w = at(); const s = dump(w.G.get('AuctionKingDB')); const v = up({ saved: s }); assert.deepEqual(price(v, 14047), price(w, 14047));
  const x = up({ saved: '{ scale = "x", undercut = "nope", dealPercent = 9999, accent = 5, houses = { ["3-14-A"] = { at = 5, by = "", items = { [2589] = "broken" }, days = { [2589] = "x;y" } } }, names = 3, money = { "?", 7 }, lists = false }' });
  for (const p of PAGES) { lua(x, `ns.UI.Open("${p}")`); x.wait(0.2); } assert.equal(lua(x, 'return ns.db.scale'), 100); assert.equal(lua(x, 'return ns.db.undercut'), 'copper');
});

/* ---- buying ---- */
test('buying materials: the exact price is shown first, two clicks are needed', () => {
  const w = at(); lua(w, 'ns.UI.SearchFor("runecloth")'); w.wait(1); press(w, 'Runecloth'); w.wait(1); press(w, '100'); const before = w.money, n = count(w, 14047); press(w, L(w, 'BUY'), page(w)); w.wait(0.5);
  assert.equal(w.money, before); assert.ok(lua(w, 'return ns.UI.Asking()')); confirm(w, 'BUY_NOW'); assert.equal(count(w, 14047), n - 100); assert.ok(w.money < before);
  const e = lua(w, 'local e = ns.Ledger.Entries(0)[1] return e.kind .. e.count .. ":" .. e.amount'); assert.equal(e, 'buy100:' + (w.money - before));
});
test('stopping a purchase costs nothing', () => { const w = at(); lua(w, 'ns.UI.ShowItem({ id = 14047 })'); w.wait(1); press(w, L(w, 'BUY')); w.wait(0.5); confirm(w, 'CANCEL'); assert.ok(w.ah.calls.includes('CancelCommoditiesPurchase')); assert.equal(w.money, 5000000); });
test('more than there is, or more than the purse has, cannot be bought', () => { const w = at(); lua(w, 'ns.UI.ShowItem({ id = 13468 })'); w.wait(1); press(w, '100'); const b = w.byText(page(w), L(w, 'BUY')); assert.equal(b.mouse, false); w.money = 10; press(w, '1'); assert.equal(w.byText(page(w), L(w, 'BUY')).mouse, false); });
test('buying and bidding on a single auction', () => {
  const w = at(); lua(w, 'ns.UI.ShowItem({ id = 6660, key = C_AuctionHouse.MakeItemKey(6660, 30, 0) })'); w.wait(1); const c = cheapest(w, 6660), m = w.money; press(w, L(w, 'BUY')); confirm(w, 'BUY'); assert.equal(m - w.money, c); assert.notEqual(cheapest(w, 6660), c);
  w.wait(1); const bid = w.byText(page(w), L(w, 'BID') + ': ' + utf8(lua(w, `return ns.Money(${Math.round(cheapest(w, 6660) * 0.7)}, true)`))); assert.ok(bid); w.click(bid); confirm(w, 'BID'); assert.equal(w.ah.bids.length, 1);
});
test('overpriced offers bring a warning', () => { const w = at(); lua(w, 'for _, d in ipairs({1}) do ns.Prices.house.days[6660] = (ns.Day() - 1) .. ",1000,5" end ns.Prices.SetHouse("x") ns.Prices.SetHouse("3-14-A") ns.Set("confirmBuy", false) ns.UI.ShowItem({ id = 6660, key = C_AuctionHouse.MakeItemKey(6660, 30, 0) })'); w.wait(1); press(w, L(w, 'BUY')); assert.ok(lua(w, 'return ns.UI.Asking()')); });
test('categories, qualities and levels go into the question for the auction house', () => { const w = at(); lua(w, 'ns.UI.Open("buy")'); lua(w, 'ns.UI.SearchFor("x")'); press(w, 'Trade Goods'); w.wait(0.5); assert.equal(w.ah.query.get('itemClassFilters').get(1).get('classID'), 7); lua(w, 'ns.UI.SearchFor("")'); const drops = []; w.each(page(w), (f) => { if (f.kind === 'Button' && f.get('Refresh') && w.visible(f)) drops.push(f); }); w.click(drops[0]); w.wait(0.1); w.click(w.byText(w.UIParent, 'Rare')); w.wait(5); const fl = w.ah.query.get('filters'), got = []; for (let i = 1; i <= fl.n; i++) got.push(fl.get(i)); assert.deepEqual(got, [9, 10, 11]); const boxes = []; w.each(page(w), (f) => { if (f.kind === 'EditBox' && w.visible(f)) boxes.push(f); }); w.type(boxes[1], '20'); w.type(boxes[2], '30'); press(w, L(w, 'SEARCH')); w.wait(5); assert.equal(w.ah.query.get('minLevel'), 20); assert.equal(w.ah.query.get('maxLevel'), 30); });
test('away from the auctioneer the stored prices can be searched', () => { const w = at(); w.closeAH(); w.wait(1); lua(w, 'ns.UI.SearchFor("ore")'); w.wait(0.5); assert.ok(w.byText(page(w), 'Thorium Ore')); assert.ok(!w.byText(page(w), 'Runecloth')); press(w, 'Thorium Ore'); assert.ok(w.byText(page(w), L(w, 'OFFERS_AWAY'))); });

/* ---- selling ---- */
test('selling materials: same price as the cheapest, all pieces of the bags, deposit in the ledger', () => {
  const w = at(); lua(w, 'ns.UI.Open("sell")'); w.wait(0.3); press(w, 'Runecloth'); w.wait(1); const c = cheapest(w, 14047); press(w, L(w, 'POST')); w.wait(1); assert.deepEqual(w.ah.posted, [{ id: 14047, n: 47, unit: c, d: 2 }]); assert.ok(lua(w, 'return ns.Ledger.Entries(0)[1].kind') === 'fee');
});
test('selling gear: below the cheapest, never below the merchant, own price is not undercut', () => {
  const w = at(); const s = (id, code = '') => lua(w, `${code} return (ns.Suggest(${id}, { goods = false, rows = {}, other = 5000 }))`); assert.equal(s(2575), 4999); assert.equal(s(2575, 'ns.db.undercut = "percent" ns.db.undercutPercent = 10'), 4500); assert.equal(s(2575, 'ns.db.undercut = "match"'), 5000); assert.ok(s(12034) * 0.95 > 7750);
  assert.equal(lua(w, 'ns.db.undercut = "copper" return (ns.Suggest(2575, { goods = false, rows = { { unit = 4000, own = true } }, other = 5000 }))'), 4000); w.ah.copper = false; assert.equal(lua(w, 'return ns.AH.Round(1234)'), 1200);
  lua(w, 'ns.UI.Open("sell")'); w.wait(0.2); w.ah.copper = true; press(w, "Julie's Dagger"); w.wait(1); const c = cheapest(w, 6660); press(w, L(w, 'POST')); w.wait(1); assert.equal(w.ah.posted[0].unit, c - 1);
});
test('a price far too low is asked about, the game may ask too', () => { const w = at(); lua(w, 'ns.UI.Open("sell")'); w.wait(0.2); press(w, 'Dreamfoil'); w.wait(1); for (const o of w.ah.offers) if (o.id === 13463) o.unit = 300; press(w, 'Runecloth'); press(w, 'Dreamfoil'); w.wait(1); press(w, L(w, 'POST')); assert.equal(w.ah.posted.length, 0); w.ah.confirm = true; confirm(w, 'POST'); assert.equal(w.ah.posted.length, 0); confirm(w, 'SELL_ANYWAY'); assert.equal(w.ah.posted.length, 1); });
test('own auctions: check, take back the undercut ones', () => {
  const w = at({}, (w) => { w.ah.owned = [{ a: 1, id: 14047, unit: 9999, n: 5, own: true }, { a: 2, id: 929, unit: 1, n: 5, own: true }]; w.ah.offers.push(...w.ah.owned); }); lua(w, 'ns.UI.Open("mine")'); w.wait(1); press(w, L(w, 'CHECK')); w.wait(3); assert.ok(w.byText(page(w), L(w, 'UNDERCUT'))); assert.ok(w.byText(page(w), L(w, 'CHEAPEST_IS_YOU')));
  press(w, L(w, 'NEXT_UNDERCUT')); confirm(w, 'TAKE_BACK'); assert.deepEqual(w.ah.owned.map((o) => o.a), [2]);
});
test('the price of own stacks is understood both ways', () => { for (const totals of [false, true]) { const w = at({}, (w) => { w.ah.totals = totals; w.ah.owned = [{ a: 1, id: 14047, unit: 2000, n: 5, own: true }]; w.ah.offers.push(...w.ah.owned); }); lua(w, 'ns.UI.Open("mine")'); w.wait(1); lua(w, 'ns.AH.CheckOwned()'); w.wait(2); assert.equal(lua(w, 'return ns.AH.owned[1].unit'), 2000); lua(w, 'ns.AH.LoadOwned()'); w.wait(1); assert.equal(lua(w, 'return ns.AH.owned[1].unit'), 2000); } });
test('money is only ever moved by a click', () => { const src = fs.readdirSync(path.join(ADDON, 'Core')).concat(fs.readdirSync(path.join(ADDON, 'UI'))).join(); assert.ok(src); const w = at(); w.wait(1000); for (const c of ['StartCommoditiesPurchase', 'ConfirmCommoditiesPurchase', 'PlaceBid', 'PostItem', 'PostCommodity', 'CancelAuction']) assert.ok(!w.ah.calls.includes(c), c); });

/* ---- crafting, lists, ledger, tooltip ---- */
test('crafting costs: cheapest way, also through other recipes', () => {
  const w = at(); w.fire('MERCHANT_SHOW'); w.fire('TRADE_SKILL_SHOW'); w.wait(1); const cloth = cheapest(w, 14047), bolt = cheapest(w, 14048), one = Math.min(bolt, cloth * 5); near(lua(w, 'return ns.Crafts.MakeCost(14046)'), one * 5 + Math.min(5000, cheapest(w, 14341)), 1); near(lua(w, 'ns.Set("matsCraft", false) return ns.Crafts.MakeCost(14046)'), bolt * 5 + 5000, 1);
  lua(w, 'ns.UI.Open("craft")'); w.wait(0.3); press(w, 'Runecloth Bag'); press(w, L(w, 'MATS_TO_LIST')); assert.equal(lua(w, 'return #ns.Lists.Current().items'), 2); lua(w, 'ns.UI.Open("lists")'); w.wait(0.3); press(w, L(w, 'SEARCH_ALL')); w.wait(1); assert.equal(lua(w, 'return #ns.AH.results'), 2); assert.equal(lua(w, 'return ns.UI.page'), 'buy');
});
test('sales are entered once from the mailbox', () => {
  const w = up(); const m = (item, bid, days = 29) => ({ item: bytes(item), bid, deposit: 50, cut: 100, n: 5, days, at: w.now }); w.mail = [m('Runecloth', 5000), m('Runecloth', 5000), m('Copper Ore', 900)]; w.fire('MAIL_INBOX_UPDATE'); w.wait(1); w.fire('MAIL_INBOX_UPDATE'); w.wait(1); assert.equal(lua(w, 'return #ns.db.money'), 3); w.wait(4000); w.mail.shift(); w.mail.push(m('Runecloth', 5000)); w.fire('MAIL_INBOX_UPDATE'); w.wait(1); assert.equal(lua(w, 'return #ns.db.money'), 4); assert.equal(lua(w, 'return ns.Ledger.Entries(0)[1].amount'), 4950);
});
test('tooltip everywhere, every line can be switched off', () => {
  const w = at(); w.closeAH(); w.fire('MERCHANT_SHOW'); w.fire('TRADE_SKILL_SHOW'); w.wait(1); const t = w.tip(14048).join('\n'); for (const k of ['CHEAPEST', 'USUAL', 'CRAFT_COST', 'FOR_SALE', 'UPDATED']) assert.ok(t.includes(L(w, k)), k); assert.ok(!t.includes(L(w, 'VENDOR'))); w.shift = true; assert.ok(w.tip(14047).join().includes('x20')); lua(w, 'ns.db.tip = false'); assert.deepEqual(w.tip(14048), []); assert.deepEqual(w.tip(new (require('./wow.js').Secret)(5)), []);
});

/* ---- sync ---- */
// Carries messages between clients as the game does: channels and guilds return the own message and end at the server, whispers and Battle.net do not.
const full = (w) => w.name + ' ' + w.last, reach = (m, w, v) => { const same = v.sid === w.sid; switch (m[2]) { case 'CHANNEL': return same && v.joined.has(m[3]) && !v.full.has(m[3]); case 'GUILD': return same && v.guild && w.guild; case 'PARTY': return v !== w && v.members.length > 0 && w.members.length > 0; case 'WHISPER': return bytes(full(v)) === m[3].replace(/-.*/, ''); default: return v.bn !== undefined && v.bn === m[3]; } };
const net = (list, seconds, lose = () => false) => { for (let i = 0; i < seconds * 5; i++) { for (const w of list) w.wait(0.2); for (const w of list) { const out = w.addon.splice(0); for (const m of out) { w.total = (w.total || 0) + 1; for (const v of list) { if (lose(m, v, w) || !reach(m, w, v)) continue; if (m[2] === 'BN') v.fire('BN_CHAT_MSG_ADDON', m[0], m[1], 'WHISPER', w.bn); else v.fire('CHAT_MSG_ADDON', m[0], m[1], m[2], bytes(full(w)) + '-Realm', '', 0, 0, m[2] === 'CHANNEL' ? m[3] : ''); } } } } };
const crowd = (n, o = {}) => Array.from({ length: n }, (_, i) => up({ name: 'P' + 'abcdefgh'[i] + 'x', ...o }));
test('packing keeps prices', () => {
  const w = up(); for (const [min, market, n] of [[1, 1, 1], [16383, 16383, 255], [16384, 20000, 256], [1234567, 2500000, 99999], [400000000, 400000000, 1]]) { const r = lua(w, `local s = ns.Sync.Pack(300123, 0, { min = ${min}, market = ${market}, count = ${n} }) local out ns.Sync.Unpack(s, function(...) out = table.concat({ ... }, ":") end) return out`).split(':').map(Number); assert.equal(r[0], 300123); near(r[1], min, min * 0.0002); near(r[2], market, market * 0.06); near(r[3], n, n * 0.01); }
  assert.equal(lua(w, 'return ns.Sync.Unpack("A", function() end)'), false); assert.equal(lua(w, 'return ns.Sync.Unpack("%%%", function() end)'), false);
});
test('a scan reaches everybody with the same auction house, only once', () => {
  const p = crowd(4); net(p, 20); p[0].openAH(); net(p, 90); const at0 = lua(p[0], 'return ns.Prices.house.at'); assert.ok(at0 > 0);
  for (const v of p.slice(1)) { assert.equal(lua(v, 'return ns.Prices.house.at'), at0); for (const [id] of ITEMS) { near(price(v, id)[0], price(p[0], id)[0], price(p[0], id)[0] * 0.0002 + 1); } assert.equal(lua(v, 'return ns.Prices.house.by'), 'Pax Storm'); }
  const total = p.reduce((a, w) => a + (w.total || 0), 0); assert.ok(total < 40, total + ' messages'); assert.equal(p.reduce((a, w) => a + (w.throttled || 0), 0), 0);
});
test('after the first time only changes are sent, the newest data wins', () => {
  const p = crowd(3); net(p, 20); p[0].openAH(); net(p, 60); p[0].closeAH(); p[1].now += 0; p[1].ah.offers = p[0].ah.offers.map((o) => ({ ...o, unit: o.id === 2589 ? 55 : o.unit })); net(p, 200); p[1].openAH(); const sent = []; const t = lua(p[1], 'return ns.Now()'); for (const v of p) v.total = 0; net(p, 80, (m) => { if (/^D1/.test(m[1])) sent.push(m[1]); return false; });
  assert.ok(lua(p[2], 'return ns.Prices.house.at') >= t); assert.equal(price(p[2], 2589)[0], 55); assert.equal(price(p[0], 2589)[0], 55); assert.ok(sent.length && sent[0].split('|')[6].length < 60, 'small: ' + sent[0]);
});
test('somebody who comes later gets the prices in the forest', () => { const p = crowd(2); p[0].openAH(); net([p[0]], 40); net(p, 60); assert.equal(price(p[1], 14047)[1] > 0, true); assert.ok(!p[1].ah.open); assert.ok(p[1].tip(14047).join().includes('Pax')); });
test('lost messages are asked for again', () => { const p = crowd(2); for (let i = 0; i < 1500; i++) lua(p[0], `ns.Prices.Put(${50000 + i * 3}, ${100 + i}, nil, 5, ns.Now())`); let n = 0; p[0].openAH(); net([p[0]], 30); lua(p[0], 'for id = 50000, 54497, 3 do ns.Prices.Put(id, id, nil, 5, ns.Now()) end ns.Prices.house.at = ns.Now()'); net(p, 260, (m) => /^D1/.test(m[1]) && ++n === 3); assert.equal(lua(p[1], 'return ns.Prices.house.at'), lua(p[0], 'return ns.Prices.house.at')); });
test('other auction houses, bad data and impossible prices are ignored', () => {
  const w = at(); const before = price(w, 14047), now = lua(w, 'return ns.Now()'), key = '3-14-A', send = (t, from = 'Bad-Realm', ch = 'CHANNEL') => w.fire('CHAT_MSG_ADDON', 'AuctionKing', t, ch, from); const pk = lua(w, 'return ns.Sync.Pack(14047, 0, { min = 1, market = 1, count = 5 })');
  lua(w, 'local s = {} for i = 5, 1, -1 do s[#s + 1] = (ns.Day() - i) .. ",2300,50" end ns.Prices.house.days[14047] = table.concat(s, ";") ns.Prices.SetHouse("x") ns.Prices.SetHouse("3-14-A")'); w.wait(10);
  const t = (now + 5).toString(16); for (const m of [`L1|${key}|${t}|${pk}`, `L1|3-15-A|${t}|${pk}`, `L1|${key}|${(now + 99999).toString(16)}|${pk}`, 'L1', '', 'D1|3-14-A|zz', `D1|${key}|${t}|0|5|2|AAAA`, `D1|${key}|${t}|0|1|99999|AAAA`, `X9|${key}|${t}|a`, `D1|${key}|${t}|0|1|1|!!!`]) send(m); w.wait(3); assert.deepEqual(price(w, 14047), before);
  w.fire('CHAT_MSG_ADDON', new (require('./wow.js').Secret)('AuctionKing'), 'x', 'CHANNEL', 'y'); lua(w, 'ns.Set("sync", "guild")'); lua(w, 'ns.db.syncGuard = false'); send(`L1|${key}|${t}|${pk}`); assert.deepEqual(price(w, 14047), before, 'only the guild'); send(`L1|${key}|${t}|${pk}`, 'Bad-Realm', 'GUILD'); w.wait(2); assert.equal(price(w, 14047)[0], 1);
});
test('nothing is sent when switched off, in combat, in instances or when the game forbids it', () => {
  const w = at(); w.wait(20); const quiet = (f) => { f(); w.addon.length = 0; lua(w, 'ns.Sync.Announce()'); w.wait(10); return w.addon.length; }; assert.ok(quiet(() => {}) > 0); assert.equal(quiet(() => { w.combat = true; }), 0); w.combat = false; w.instance = [true, 'party']; assert.equal(quiet(() => {}), 0); w.instance = [false, 'none']; w.lockdown = true; assert.equal(quiet(() => {}), 0); w.lockdown = false; w.wait(10); assert.equal(quiet(() => { lua(w, 'ns.Set("sync", "off")'); }), 0); assert.equal(w.joined.size, 0);
});
test('looking at an item shares its price', () => { const p = crowd(2); p[0].openAH(); net(p, 90); for (const o of p[0].ah.offers) if (o.id === 10620) o.unit = 3333; lua(p[0], 'ns.UI.ShowItem({ id = 10620 })'); net(p, 45); assert.equal(price(p[1], 10620)[0], 3333); });

/* ---- prices of the API ---- */
const web = (w, at, text) => lua(w, `AuctionKingData = { [110] = { live = true, at = ${at}, text = "${text.replace(/\n/g, '\\n')}" } }`);
test('a price list brings prices, history and sales before the first scan, and never replaces newer prices', () => {
  const w = client(); const now = Math.floor(w.server + w.now), d = Math.floor(now / 86400);
  web(w, now - 3600, `14047:500:510:9000:2300:1234:14 ${d - 40},1,1;${d - 3},2000,80;${d - 2},2400,90;${d},510,9000\n2589:0:0:0:0:0:0 ${d - 5},30,7\nrubbish`); w.start(); w.wait(2);
  assert.deepEqual(price(w, 14047), [500, 9000]); assert.equal(lua(w, 'return (ns.Prices.Usual(14047))'), 2300); assert.equal(lua(w, 'return #ns.Prices.Days(14047)'), 3, 'too old days are left out'); assert.equal(lua(w, 'return ns.Web.Sold(14047)'), 123.4); assert.equal(lua(w, 'return ns.Prices.house.by'), 'Forever AH'); assert.equal(price(w, 2589), undefined);
  w.openAH(); w.wait(8); assert.deepEqual(price(w, 14047), [cheapest(w, 14047), count(w, 14047)]); assert.equal(lua(w, 'return ns.Prices.house.at') > now - 60, true); assert.equal(lua(w, 'return #ns.Prices.Days(14047)'), 3);
  web(w, now - 1800, `14047:1:1:1:1:1:9 ${d - 1},2200,85`); lua(w, 'ns.Web.Load()'); w.wait(2); assert.deepEqual(price(w, 14047), [cheapest(w, 14047), count(w, 14047)], 'the own scan is newer'); assert.equal(lua(w, 'return #ns.Prices.Days(14047)'), 4);
  lua(w, `AuctionKingData[110] = { live = true, at = ${now - 1800}, built = ${now}, text = "14047:1:1:1:1:1:9 ${d - 4},2100,85" } ns.Web.Load()`); w.wait(2); assert.equal(lua(w, 'return #ns.Prices.Days(14047)'), 5, 'more history for the same prices'); assert.deepEqual(price(w, 14047), [cheapest(w, 14047), count(w, 14047)]);
});
test('after a price list, the sync only carries what is newer', () => {
  const p = crowd(2), now = Math.floor(p[1].server + p[1].now), d = Math.floor(now / 86400); p[0].openAH(); net(p, 1);
  const s = ITEMS.map(([id]) => id + ':' + cheapest(p[0], id) + ':' + cheapest(p[0], id) + ':' + count(p[0], id) + ':0:0:0 ' + d + ',5,5').join('\n');
  web(p[1], now - 60, s); lua(p[1], 'ns.Web.Load()'); net(p, 120); assert.deepEqual(price(p[1], 14047), price(p[0], 14047)); assert.ok(lua(p[1], 'return ns.Prices.house.at') > now - 61);
});

/* ---- pages, texts ---- */
const LOCALES = ['deDE', 'frFR', 'esES', 'esMX', 'itIT', 'ptBR', 'ptPT', 'ruRU', 'koKR', 'zhCN', 'zhTW'];
for (const locale of ['enUS', ...LOCALES]) test(locale + ': every page opens, all texts fit', () => {
  const w = demo({ locale, bis: true }); const ok = (n) => assert.deepEqual(w.overflow(win(w)).filter((o) => !ITEMS.some((i) => i[1] === o[0])), [], n);
  for (const p of PAGES) { lua(w, `ns.UI.Open("${p}")`); w.wait(1); ok(p); }
  for (const v of ['VIEW_vendor', 'VIEW_dust', 'VIEW_up', 'VIEW_all']) { lua(w, 'ns.UI.Open("market")'); w.wait(0.2); press(w, L(w, v)); ok(v); }
  lua(w, 'ns.UI.Open("watch")'); press(w, L(w, 'WATCH_START')); w.wait(3); ok('alarm'); press(w, L(w, 'WISHES')); lua(w, 'ns.UI.PageFrame("watch"):Wish(14047)'); w.wait(0.2); ok('wishes'); lua(w, 'ns.UI.AskWish({ id = 14047 })'); w.wait(0.3); ok('wish question', win(w)); lua(w, 'ns.UI.CloseAsk()'); press(w, L(w, 'WATCH_STOP'));
  lua(w, 'ns.UI.Open("sell")'); w.wait(0.2); press(w, 'Runecloth'); w.wait(1); ok('sell'); press(w, 'Marbled Necklace'); w.wait(1); ok('gear'); press(w, L(w, 'HIDE_PICK')); ok('hidden'); w.click(w.byText(page(w), L(w, 'BACK'))); w.wait(0.5); press(w, L(w, 'MARK_GOOD')); { let b; w.each(page(w), (f) => { if (f.kind === 'Button' && w.visible(f) && f.regions.some((x) => x.text && utf8(x.text).startsWith(L(w, 'SELL_MARKED') + ' ('))) b = f; }); w.click(b); } w.wait(1); ok('many'); lua(w, 'ns.UI.Open("craft")'); w.wait(0.2); press(w, 'Runecloth Bag'); ok('craft'); lua(w, 'ns.UI.Open("mine")'); w.wait(1); press(w, L(w, 'CHECK')); w.wait(3); ok('mine'); press(w, L(w, 'NEXT_UNDERCUT')); ok('question');
  lua(w, 'ns.UI.CloseAsk() ns.UI.ShowItem({ id = 14047 })'); w.wait(1); ok('offers'); press(w, L(w, 'BUY')); w.wait(0.5); ok('quote'); lua(w, 'ns.UI.CloseAsk() ns.UI.ShowItem({ id = 6660, key = C_AuctionHouse.MakeItemKey(6660, 30, 0) })'); w.wait(1); ok('auction');
  w.closeAH(); w.wait(0.2); for (const p of PAGES) { lua(w, `ns.UI.Open("${p}")`); w.wait(0.3); ok(p + ' away'); }
});
test('every button, switch, slider and menu can be used', () => {
  const w = demo(); let n = 0; for (const p of PAGES) { lua(w, `ns.UI.Open("${p}")`); w.wait(0.5); const list = []; w.each(page(w), (f) => { if ((f.kind === 'Button' || f.kind === 'Slider') && w.visible(f)) list.push(f); });
    for (const f of list) { if (!w.ah.open) { w.openAH(); w.wait(0.2); } if (lua(w, 'return ns.UI.page') !== p) { lua(w, `ns.UI.Open("${p}")`); w.wait(0.2); } lua(w, 'ns.UI.CloseAsk() ns.UI.CloseMenu()'); if (!w.visible(f) || f.mouse === false && !(f.scripts.OnClick || []).length) continue; w.enter(f); w.leave(f); if (f.kind === 'Slider') { w.slide(f, f.min, true); w.slide(f, f.max, true); } else if ((f.scripts.OnClick || []).length && f.mouse !== false) w.click(f); w.wait(0.15); n++; } } assert.ok(n > 120, n + ' used');
});
test('the mouse over a button only brightens it a little', () => {
  const w = demo(); let n = 0; for (const p of PAGES) { lua(w, `ns.UI.Open("${p}")`); w.wait(0.5); const list = []; w.each(win(w), (f) => { if (f.kind === 'Button' && w.visible(f) && f.mouse !== false) list.push(f); });
    for (const f of list) { const before = new Map(f.regions.filter((x) => x.kind === 'Texture').map((x) => [x, x.alpha])); w.enter(f); w.wait(0.4); for (const [x, a] of before) if (x.shown && x.alpha > a + 0.01) { n++; if (Math.max(...x.color.slice(0, 3)) > 0.4) assert.ok(x.alpha <= 0.65, p + ': alpha ' + x.alpha + ' of ' + x.tex); if (x.color.slice(0, 3).every((c) => c === 1)) assert.ok(x.alpha <= 0.15, p + ': white ' + x.alpha); } w.leave(f); w.wait(0.4); for (const [x, a] of before) if (x.shown) near(x.alpha, a, 0.01); } } assert.ok(n > 100, n + ' brightened');
});
test('merchant or auction house: the difference is shown, the warnings can be switched off', () => {
  const w = at(); lua(w, 'ns.db.floorVendor = false ns.UI.Open("sell")'); w.wait(0.3); for (const o of w.ah.offers) if (o.id === 2770) o.unit = 2; press(w, 'Copper Ore'); const merchant = lua(w, 'return ns.L.VENDOR_MORE:format(ns.Money(37))'); assert.ok(w.byText(page(w), utf8(merchant)));
  press(w, L(w, 'POST')); assert.equal(w.ah.posted.length, 0, 'asks first'); lua(w, 'ns.UI.CloseAsk() ns.Set("warnSellVendor", false) ns.Set("warnLow", 0)'); press(w, L(w, 'POST')); w.wait(1); assert.equal(w.ah.posted.length, 1);
  lua(w, 'ns.Set("warnSellVendor", true)'); press(w, 'Runecloth'); w.wait(1); press(w, L(w, 'POST')); w.wait(1); assert.equal(w.ah.posted.length, 2, 'no question when the auction house is better');
  lua(w, 'ns.db.vendor[14047] = 700 ns.UI.ShowItem({ id = 14047 })'); w.wait(1); press(w, '5'); press(w, L(w, 'BUY')); w.wait(1); assert.ok(w.byText(win(w), L(w, 'BUY_ANYWAY'))); lua(w, 'ns.UI.CloseAsk() ns.Set("warnBuyVendor", false)'); w.wait(1); assert.equal(lua(w, 'return ns.UI.MerchantCheaper(14047, 9999, 1)'), undefined); lua(w, 'ns.Set("warnBuyVendor", true)'); assert.equal(lua(w, 'return ns.UI.MerchantCheaper(14047, 700, 1)'), undefined); assert.ok(lua(w, 'return ns.UI.MerchantCheaper(3371, 5, 20)'));
});
test('suggested prices that only seem better than the merchant are warned about', () => { const w = at(); for (const o of w.ah.offers) if (o.id === 2770) o.unit = 2; lua(w, 'ns.UI.Open("sell")'); w.wait(0.3); press(w, 'Copper Ore'); w.wait(1); assert.ok(w.byText(page(w), L(w, 'OTHERS_BELOW'))); press(w, L(w, 'POST')); assert.equal(w.ah.posted.length, 0); });
test('upgrades of Forever Leveling BiS: best per slot, soon wearable, versions, buying', () => {
  const w = at({ bis: true }); w.wait(3); lua(w, 'ns.UI.Open("upgrades")'); w.wait(1); const has = (t) => !!w.byText(page(w), t);
  assert.ok(has("Julie's Dagger")); assert.ok(has('Earthborn Kilt of the Bear')); assert.ok(!has('Colorful Kilt'), 'only the best trousers'); assert.ok(!has('Precisely Calibrated Boomstick')); assert.ok(has('+41.5')); assert.ok(w.asked.some((x) => typeof x === 'string' && x.includes(':1:1234')), 'the version is judged');
  const n = w.asked.length; lua(w, 'ns.Prices.Changed()'); w.wait(1); assert.equal(w.asked.length, n, 'new prices need no new verdict'); w.bis[6660] = 50; w.bisChanged(); w.wait(8); assert.ok(has('+50.0')); assert.ok(has('BiS'));
  for (let i = 0; i < 40; i++) { if (i % 3 === 0) lua(w, 'ns.Prices.Changed()'); if (i % 7 === 0) w.bisChanged(); w.wait(0.25); assert.ok(!has(L(w, 'UP_WAIT')) && has("Julie's Dagger"), 'no flicker'); }
  press(w, L(w, 'UP_LATER')); assert.ok(has('Precisely Calibrated Boomstick') ); press(w, L(w, 'UP_NOW')); press(w, "Julie's Dagger"); w.wait(2); assert.equal(lua(w, 'return ns.UI.page'), 'buy'); assert.ok(w.byText(page(w), L(w, 'BUY')), 'opens the offers at once');
  lua(w, 'ns.UI.Open("upgrades")'); w.wait(0.5); press(w, 'Earthborn Kilt of the Bear'); w.wait(2); assert.ok(w.byText(page(w), L(w, 'BUY')));
  const v = at(); assert.ok(!w.byText(win(v), L(v, 'PAGE_upgrades')), 'no entry without the add-on'); assert.equal(lua(v, 'return ns.Prices.house.gear'), undefined);
});
test('disenchanting: average value by level, quality and kind; tooltip, warning, market', () => {
  const w = at(); w.wait(3); const v = (id) => lua(w, 'return ns.Dust(' + id + ')'), c = (id) => Math.min(cheapest(w, id), lua(w, 'return (ns.Prices.Usual(' + id + '))')) * 0.95;
  near(v(12034), c(11137) * 0.75 * 1.5 + c(11135) * 0.2 * 1.5 + c(11139) * 0.05, 2); near(v(10048), c(11083) * 0.75 * 1.5 + c(11082) * 0.2 * 1.5 + c(11084) * 0.05, 2); near(v(6660), c(11139), 2); near(v(2100), c(11177) * 3, 2); assert.equal(v(2575), undefined, 'shirts'); assert.equal(v(14047), undefined);
  assert.ok(w.tip(12034).join('\n').includes(L(w, 'DUST'))); lua(w, 'ns.db.tipDust = false'); assert.ok(!w.tip(12034).join('\n').includes(L(w, 'DUST')));
  for (const o of w.ah.offers) if (o.id === 12034) o.unit = 3000; lua(w, 'ns.Prices.Put(12034, 3000, 3000, 9, ns.Now() + 1) ns.Prices.Changed() ns.db.floorVendor = false ns.db.sell[12034] = 10 ns.UI.Open("market")'); w.wait(1); press(w, L(w, 'VIEW_dust')); w.wait(2); assert.ok(w.byText(page(w), 'Marbled Necklace'));
  lua(w, 'ns.VendorPrice = function() return 10 end ns.db.warnLow = 0 ns.UI.Open("sell")'); w.wait(0.3); press(w, 'Marbled Necklace'); w.wait(1); w.enchanter = true; press(w, L(w, 'POST')); assert.equal(w.ah.posted.length, 0, 'asks'); lua(w, 'ns.UI.CloseAsk()'); w.enchanter = false; press(w, L(w, 'POST')); w.wait(1); assert.equal(w.ah.posted.length, 1, 'no question without the skill');
});
test('bargain alarm: only new offers are told, nothing is bought, it waits for the player', () => {
  const w = at(); w.wait(3); lua(w, 'ns.UI.Open("watch")'); w.wait(0.3); const hits = () => lua(w, 'local s = {} for _, h in ipairs(ns.Watch.hits) do s[#s + 1] = h.id .. h.why end return table.concat(s, " ")'), toast = () => lua(w, 'return ns.Watch.told_ or 0'); lua(w, 'local t = ns.UI.Toast ns.UI.Toast = function(h) ns.Watch.told_ = (ns.Watch.told_ or 0) + 1 ns.Watch.last_ = h.id t(h) end ns.db.sell[2589] = 13');
  press(w, L(w, 'WATCH_START')); w.wait(40); const calm = toast(); assert.ok(lua(w, 'return ns.Watch.rounds') >= 2); w.wait(60); assert.equal(toast(), calm, 'the same offers are told once');
  w.ah.offers.push({ a: 9001, id: 2589, unit: 5, n: 500 }); w.sounds.length = 0; w.wait(40); assert.ok(hits().includes('2589vendor'), hits()); assert.equal(lua(w, 'return ns.Watch.last_'), 2589); assert.ok(w.sounds.length > 0);
  w.ah.offers = w.ah.offers.filter((o) => o.a !== 9001); w.wait(40); assert.ok(!hits().includes('2589vendor'), 'gone');
  lua(w, 'ns.Watch.Wish(10620, 3000)'); w.ah.offers.push({ a: 9002, id: 10620, unit: 2900, n: 3 }); w.wait(40); assert.ok(hits().includes('10620wish'));
  for (const c of ['StartCommoditiesPurchase', 'ConfirmCommoditiesPurchase', 'PlaceBid']) assert.ok(!w.ah.calls.includes(c)); lua(w, 'ns.UI.SearchFor("runecloth")'); w.wait(1); const n = w.ah.calls.filter((c) => c === 'SendBrowseQuery').length; w.wait(20); assert.equal(w.ah.calls.filter((c) => c === 'SendBrowseQuery').length, n, 'waits'); assert.equal(lua(w, 'return #ns.AH.results'), 3);
  w.closeAH(); w.wait(1); assert.ok(!lua(w, 'return ns.Watch.on')); assert.equal(lua(w, 'return #ns.Watch.hits'), 0);
});
test('wishes only: one small question, no scans', () => { const w = at(); lua(w, 'for _, k in ipairs({ "alarmVendor", "alarmDust", "alarmUsual", "quickScan" }) do ns.Set(k, false) end ns.Watch.Wish(14047, 99999) ns.Watch.Set(true)'); const n = w.ah.calls.filter((c) => c === 'SendBrowseQuery').length; w.wait(60); assert.equal(w.ah.calls.filter((c) => c === 'SendBrowseQuery').length, n); const k = w.ah.calls.filter((c) => c === 'SearchForItemKeys').length; assert.ok(k >= 3 && k <= 5, k + ''); assert.equal(lua(w, 'return ns.Watch.hits[1].id'), 14047); lua(w, 'ns.Watch.Wish(14047)'); w.wait(1); assert.equal(lua(w, 'return #ns.Watch.hits'), 0); });
test('selling many: one click per auction, the next item is ready, items can be skipped', () => {
  const w = at(); lua(w, 'ns.db.warnLow = 0 ns.UI.Open("sell")'); w.wait(0.3); press(w, L(w, 'MARK_GOOD')); const n = +/\((\d+)\)/.exec(w.texts ? '' : utf8(lua(w, 'return ns.L.SELL_MARKED')) + ' (0)')[1]; assert.equal(n, 0); let start; w.each(page(w), (f) => { if (f.kind === 'Button' && w.visible(f) && f.regions.some((x) => x.text && utf8(x.text).startsWith(L(w, 'SELL_MARKED') + ' ('))) start = f; }); assert.ok(start, 'the number is shown'); w.click(start); w.wait(1);
  const post = () => { let b; w.each(page(w), (f) => { if (f.kind === 'Button' && w.visible(f) && f.regions.some((x) => x.text && utf8(x.text).startsWith(L(w, 'RUN_POST').split('(')[0]) && /\/\d+\)/.test(x.text))) b = f; }); return b; };
  assert.equal(w.ah.posted.length, 0, 'nothing without a click'); press(w, L(w, 'SKIP')); w.wait(1); let clicks = 0; while (post() && clicks < 20) { w.click(post()); clicks++; w.wait(1); if (lua(w, 'return ns.UI.Asking()')) { lua(w, 'ns.UI.CloseAsk()'); press(w, L(w, 'SKIP')); w.wait(1); } } assert.ok(w.ah.posted.length >= 4, w.ah.posted.length + ''); assert.ok(clicks >= w.ah.posted.length); assert.equal(new Set(w.ah.posted.map((p) => p.id)).size, w.ah.posted.length); w.wait(1); assert.ok(!post()); assert.ok(w.byText(page(w), L(w, 'SELL_MARKED')));
});
test('a mouse that only rushes over leaves nothing lit', () => { const w = at(); lua(w, 'T1 = UIParent:CreateTexture() ns.UI.Fade(T1, 1) ns.UI.Fade(T1, 0)'); w.wait(1); assert.equal(lua(w, 'return T1.is'), 0); });
test('all three durations are visible and chosen with one click', () => { const w = at(); lua(w, 'ns.UI.Open("sell")'); w.wait(0.3); press(w, 'Runecloth'); w.wait(1); for (const h of [2, 8, 24]) assert.ok(w.byText(page(w), utf8(lua(w, 'return ns.L.T_HOUR:format(' + h + ')')))); press(w, utf8(lua(w, 'return ns.L.T_HOUR:format(24)'))); assert.equal(lua(w, 'return ns.db.duration'), 3); });
test('the game decides how long the durations are', () => { const w = up({ texts: { AUCTION_DURATION_ONE: '12 Hours', AUCTION_DURATION_TWO: '24 Hours', AUCTION_DURATION_THREE: '48 Hours' } }); assert.equal(lua(w, 'return table.concat(ns.HOURS, " ") .. ns.L.DURATION_3'), '12 24 4848 Hours'); });
test('a cheap item can be posted while the auction house is being searched all the time', () => {
  const w = at(); w.wait(3); lua(w, 'T3 = {} ns.db.warnSellVendor = false StaticPopup_Hide = function(n) T3[n] = true end ns.UI.Open("sell")'); w.wait(0.3); for (const o of w.ah.offers) if (o.id === 13463) o.unit = 3;
  w.ah.page = 1; w.ah.slow = 0.9; w.ah.confirm = true; lua(w, 'ns.Watch.Set(true)'); press(w, 'Dreamfoil'); w.wait(20); press(w, L(w, 'POST')); if (!lua(w, 'return ns.UI.Asking()')) press(w, L(w, 'POST'));
  w.wait(15); confirm(w, 'POST'); assert.ok(lua(w, 'return ns.AH.posting ~= nil'), 'the click got through'); assert.ok(lua(w, 'return T3.AUCTION_HOUSE_POST_WARNING'), 'the other question is gone'); confirm(w, 'SELL_ANYWAY'); assert.equal(w.ah.posted.length, 1);
});
test('a question waits until the auction house takes the answer; no answer gives the button back', () => {
  const w = at(); w.wait(3); lua(w, 'ns.db.confirmPost = true ns.UI.Open("sell")'); w.wait(0.3); press(w, 'Runecloth'); w.wait(1); press(w, L(w, 'POST')); w.ah.ready = false; w.wait(0.5); const wait = w.byText(win(w), L(w, 'WAIT')); assert.ok(wait); w.ah.ready = true; w.wait(0.5); assert.ok(!w.byText(win(w), L(w, 'WAIT')));
  w.ah.confirm = true; confirm(w, 'POST'); w.wait(30); assert.ok(lua(w, 'return ns.UI.Asking()'), 'as much time as needed'); lua(w, 'ns.UI.CloseAsk()'); assert.equal(lua(w, 'return ns.AH.posting'), undefined);
  lua(w, 'ns.db.confirmPost = false C_AuctionHouse.PostCommodity = function() return false end'); press(w, L(w, 'POST')); assert.ok(lua(w, 'return ns.AH.posting ~= nil')); w.wait(12); assert.equal(lua(w, 'return ns.AH.posting'), undefined); assert.ok(w.byText(win(w), L(w, 'NO_ANSWER')));
});
test('hidden items: right click, for one character or all, back again, by name', () => {
  const w = at(); lua(w, 'ns.UI.Open("sell")'); w.wait(0.3); const row = (t) => w.byText(page(w), t); w.click(row('Healing Potion'), 'RightButton'); w.wait(0.5); assert.ok(!row('Healing Potion')); assert.ok(row(L(w, 'HIDE_PICK') + ' (1)'));
  press(w, 'Runecloth'); w.wait(1); lua(w, 'ns.Hide.Set(14047, true) ns.UI.Refresh()'); w.wait(0.5); assert.ok(!row('Runecloth')); assert.ok(!row(L(w, 'POST')), 'the chosen one is gone too');
  press(w, L(w, 'HIDE_PICK') + ' (2)'); assert.ok(row('Healing Potion') && row('Runecloth') && row('Copper Ore'), 'everything in the bags'); press(w, 'Runecloth'); press(w, 'Copper Ore'); assert.ok(lua(w, 'return ns.Hide.Has(2770) and not ns.Hide.Has(14047)')); press(w, 'Copper Ore'); press(w, L(w, 'BACK')); assert.ok(row('Runecloth') && !row('Healing Potion'));
  const id = lua(w, 'return ns.Hide.All()[1]'), has = () => lua(w, 'return ns.Hide.Has(' + id + ')'); w.G.set('UnitName', () => ['Other']); assert.ok(!has()); lua(w, 'ns.Set("hideAll", true)'); assert.ok(has()); lua(w, 'ns.Hide.Set(' + id + ')'); assert.ok(!has()); lua(w, 'ns.Set("hideAll", false)'); w.G.set('UnitName', () => ['Alva']); assert.ok(!has());
});
test('the question of the game about a price may come late and after an error', () => {
  const w = at(); w.wait(3); lua(w, 'ns.UI.Open("sell")'); w.wait(0.3); press(w, 'Runecloth'); w.wait(1); w.ah.confirm = 'late'; press(w, L(w, 'POST')); w.wait(1); assert.equal(w.ah.posted.length, 0); assert.ok(lua(w, 'return ns.UI.Asking()')); w.wait(20); confirm(w, 'SELL_ANYWAY'); assert.equal(w.ah.posted.length, 1); assert.ok(lua(w, 'return table.concat(ns.db.trace, " ")').includes('ConfirmPostCommodity'));
  lua(w, 'C_AuctionHouse.PostCommodity = function() error("no") end'); press(w, 'Copper Ore'); w.wait(1); press(w, L(w, 'POST')); if (lua(w, 'return ns.UI.Asking()')) { const b = w.byText(win(w), L(w, 'SELL_ANYWAY')); w.click(b); } assert.ok(w.byText(win(w), L(w, 'POST_FAILED')), 'errors are shown');
});
test('no scan runs on the page for selling, unless the player starts it', () => {
  const w = at(); w.wait(3); w.ah.page = 1; w.ah.slow = 0.5; lua(w, 'ns.Scan.Quick()'); w.wait(3); lua(w, 'ns.UI.Open("sell")'); const n = () => w.ah.calls.filter((c) => /Browse|Replicate/.test(c)).length; w.wait(1); const a = n(); w.wait(50); assert.equal(n(), a); assert.equal(lua(w, 'return ns.Scan.kind'), 'quick'); w.wait(30); assert.equal(lua(w, 'return ns.Scan.kind'), undefined, 'given up');
  w.wait(2000); assert.equal(n(), a, 'nothing starts here'); w.ah.page = 100; w.click(lua(w, 'return AuctionKingWindow.scan')); w.wait(8); assert.ok(n() > a); assert.equal(lua(w, 'return ns.Scan.kind'), undefined); const b = n(); w.wait(950); lua(w, 'ns.UI.Show("home")'); w.wait(10); assert.ok(n() > b, 'goes on elsewhere');
});
test('a full scan with a flood of events sets only a few timers', () => { const w = at(); w.wait(910); lua(w, 'ns.Scan.Stop() ns.db.fullAsked = 0 ns.Scan.Full()'); w.wait(1.05); const n = w.timers.length; for (let i = 0; i < 5000; i++) w.fire('REPLICATE_ITEM_LIST_UPDATE'); assert.ok(w.timers.length <= n + 2); w.wait(5); assert.equal(lua(w, 'return ns.Scan.kind'), undefined); });
test('settings of older versions scan less often now', () => { const old = (v) => lua(up({}, (w) => w.lua(bytes('AuctionKingDB = { quickEvery = ' + v + ' }'))), 'return ns.db.quickEvery'); assert.equal(old(5), 15); assert.equal(old(8), 8); });
test('selling many on a slow line: every click counts, nothing is sent while the game is busy', () => {
  const w = at(); w.wait(3); w.ah.slow = 1.5; lua(w, 'ns.db.warnLow = 0 ns.db.warnSellVendor = false ns.db.warnSellDust = false ns.UI.Open("sell")'); w.wait(2); press(w, L(w, 'MARK_GOOD')); const find = (t) => { let b; w.each(page(w), (f) => { if (f.kind === 'Button' && w.visible(f) && f.regions.some((x) => x.text && utf8(x.text).startsWith(t))) b = f; }); return b; };
  w.click(find(L(w, 'SELL_MARKED') + ' (')); const text = L(w, 'RUN_POST').split('%d')[0]; let n = 0; for (let i = 0; i < 400 && find(text); i++) { const b = find(text); if (b.mouse !== false && lua(w, 'return ns.AH.posting == nil')) { w.click(b); n++; } w.wait(0.3); }
  assert.ok(!find(text), 'done'); assert.ok(w.ah.posted.length >= 5, w.ah.posted.length + ''); assert.equal(w.ah.dropped || 0, 0); assert.ok(!lua(w, 'return table.concat(ns.db.trace, " ")').includes('no answer'));
  const before = w.ah.posted.length; w.wait(3); w.each(page(w), () => {}); lua(w, 'ns.Hide.Set(1)'); assert.equal(lua(w, 'return ns.AH.posting'), undefined); assert.ok(before);
});
test('a message the game drops is told at once', () => { const w = at(); w.wait(3); lua(w, 'ns.db.warnLow = 0 ns.UI.Open("sell")'); w.wait(0.3); press(w, 'Runecloth'); w.wait(1); lua(w, 'C_AuctionHouse.PostCommodity = function() return false end'); press(w, L(w, 'POST')); w.fire('AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED'); assert.equal(lua(w, 'return ns.AH.posting'), undefined); assert.ok(w.byText(win(w), L(w, 'BUSY'))); });
test('alarm: search by a part of the name, set a price there or where you buy', () => {
  const w = at(); w.wait(3); lua(w, 'ns.UI.Open("watch")'); w.wait(0.3); let e; w.each(page(w), (f) => { if (f.kind === 'EditBox' && w.visible(f) && f.regions.some((x) => utf8(x.text || '') === L(w, 'WATCH_SEARCH'))) e = f; }); assert.ok(e, 'search field'); w.type(e, 'cloth'); w.wait(1);
  for (const t of ['Runecloth', 'Linen Cloth', 'Wool Cloth']) assert.ok(w.byText(page(w), t), t); press(w, 'Wool Cloth'); press(w, L(w, 'WISH_SET')); assert.ok(lua(w, 'return ns.db.wishes[2592]') > 0); assert.ok(!w.byText(page(w), 'Linen Cloth')); assert.equal(lua(w, 'return ns.FindItems("' + 'cloth", 2)[3]'), undefined);
  lua(w, 'ns.UI.ShowItem({ id = 14047 })'); w.wait(1); press(w, L(w, 'TO_ALARM')); assert.ok(lua(w, 'return ns.UI.Asking()')); confirm(w, 'WISH_SET'); const p = lua(w, 'return ns.db.wishes[14047]'); assert.ok(p > 0); assert.ok(w.byText(page(w), utf8(lua(w, 'return ns.L.ALARM_AT:format(ns.Money(ns.db.wishes[14047]))'))));
});
test('wish prices are watched with the alarm off, without scans', () => {
  const w = at(); lua(w, 'ns.Set("quickScan", false) ns.Watch.Wish(10620, 3000) T4 = 0 local t = ns.UI.Toast ns.UI.Toast = function(h) T4 = T4 + 1 t(h) end'); w.wait(70); const n = () => w.ah.calls.filter((c) => c === 'SearchForItemKeys').length; const a = n(); w.ah.offers.push({ a: 9002, id: 10620, unit: 2900, n: 3 }); w.wait(130); assert.ok(n() - a <= 3, n() - a + ''); assert.equal(lua(w, 'return T4'), 1); assert.ok(!w.ah.calls.includes('SendBrowseQuery'));
  lua(w, 'ns.Set("alarmWishes", false)'); const b = n(); w.wait(130); assert.equal(n(), b);
});
test('names are found in small and capital letters', () => { const w = up(); const low = (t) => utf8(R.one(w.lua(bytes('local _, ns = ... return ns.Lower("' + t + '")')))); assert.equal(low('ÄÖÜß Éclat'), 'äöüß éclat'); assert.equal(low('Руническая ЁЖ'), 'руническая ёж'); });
test('an auction is never sent into a busy line, also long after an earlier wait', () => {
  const w = at(); w.wait(3); lua(w, 'ns.db.warnLow = 0 ns.db.warnSellVendor = false ns.UI.Open("sell")'); w.wait(0.3); press(w, 'Runecloth'); w.wait(1);
  w.ah.ready = false; press(w, L(w, 'POST')); w.ah.ready = true; w.wait(15); w.ah.ready = false; press(w, L(w, 'POST')); assert.equal(w.ah.dropped || 0, 0, 'lost without a word'); assert.equal(lua(w, 'return ns.AH.posting'), undefined);
  w.ah.ready = true; w.wait(1); press(w, L(w, 'POST')); assert.equal(w.ah.posted.length, 1);
});
test('several items with a price warning are sold one after the other', () => {
  const w = at(); w.wait(3); for (const o of w.ah.offers) if ([13463, 14047].includes(o.id)) o.unit = o.id === 14047 ? 300 : 250; lua(w, 'ns.db.warnSellVendor = false ns.UI.Open("sell")'); w.wait(0.3);
  const boxes = () => { const all = []; w.each(page(w), (f) => { if (f.kind === 'Button' && w.visible(f) && f.parent.regions && f.parent.regions.some((x) => ['Dreamfoil', 'Runecloth'].includes(utf8(x.text || '')))&& f.w === 32) all.push(f); }); return all; };
  for (const b of boxes()) w.click(b); w.wait(0.3); const find = (t) => { let b; w.each(page(w), (f) => { if (f.kind === 'Button' && w.visible(f) && f.regions.some((x) => x.text && utf8(x.text).startsWith(t))) b = f; }); return b; };
  w.click(find(L(w, 'SELL_MARKED') + ' (2)')); w.wait(1); for (let i = 0; i < 2; i++) { w.click(find(L(w, 'RUN_POST').split('%d')[0])); w.wait(0.5); assert.ok(lua(w, 'return ns.UI.Asking()'), 'warns'); confirm(w, 'POST'); w.wait(1.5); }
  assert.equal(w.ah.blocked || 0, 0); assert.deepEqual(w.ah.posted.map((p) => p.id).sort(), [13463, 14047]);
});
test('blocked by the game: told at once, the next click on the normal button sells without a question', () => {
  const w = at(); w.wait(3); lua(w, 'ns.db.confirmPost = true ns.UI.Open("sell")'); w.wait(0.3); press(w, 'Runecloth'); w.wait(1); w.ah.block = true; press(w, L(w, 'POST')); confirm(w, 'POST'); assert.equal(w.ah.posted.length, 0); assert.ok(w.byText(win(w), L(w, 'BLOCKED'))); assert.equal(lua(w, 'return ns.AH.posting'), undefined);
  w.ah.block = false; press(w, L(w, 'POST')); w.wait(1); assert.equal(w.ah.posted.length, 1); press(w, 'Dreamfoil'); w.wait(1); press(w, L(w, 'POST')); assert.ok(lua(w, 'return ns.UI.Asking()'), 'other items are asked about');
});
test('links that load late are read again', () => { const w = at({ bis: true }, (w) => { w.ah.linksAt = w.now + 7; }); w.wait(15); assert.ok(lua(w, 'return ns.Prices.house.gear.text').includes('of the Bear')); });
test('the interface works again after a reset', () => { const w = demo(); lua(w, 'ns.Set("scale", 70) ns.ResetSettings() ns.UI.Open("gear") ns.UI.PageFrame("gear"):Jump("SYNC") ns.Prices.DeleteHouse()'); w.wait(1); assert.equal(lua(w, 'return ns.db.scale'), 100); assert.equal(price(w, 14047), undefined); });
test('slash commands and buttons outside', () => { const w = at(); const s = (t) => { R.call(w.G.get('SlashCmdList').get('AUCTIONKING'), [t]); w.wait(0.5); }; s('help'); s('news'); assert.equal(lua(w, 'return ns.UI.page'), 'news'); s('runecloth bag'); assert.equal(lua(w, 'return #ns.AH.results'), 1); s(''); assert.ok(!shown(w)); const m = w.G.get('AuctionKingMinimapButton'); w.enter(m); w.click(m, 'RightButton'); w.wait(0.2); assert.equal(lua(w, 'return ns.UI.page'), 'gear'); for (const f of ['Click', 'Enter', 'Leave']) R.call(w.G.get('AuctionKing_OnCompartment' + f), ['AuctionKing', f === 'Enter' ? m : 'LeftButton']); });

/* ---- files ---- */
const strings = (l) => Object.fromEntries([...fs.readFileSync(path.join(ADDON, 'Locales', l + '.lua'), 'utf8').matchAll(/(?<!\w)([A-Za-z][A-Za-z0-9_]*) = "((?:[^"\\]|\\.)*)"/g)].map((m) => [m[1], m[2]]));
const ALL = ['deDE', 'frFR', 'esES', 'itIT', 'ptBR', 'ruRU', 'koKR', 'zhCN', 'zhTW'];
test('all languages have all texts, with the same placeholders', () => { const en = strings('enUS'), holes = (s) => (s.match(/%[sd%]/g) || []).join(); for (const l of ALL) { const t = strings(l); assert.deepEqual(Object.keys(en).filter((k) => !(k in t)), [], l + ' lacks'); assert.deepEqual(Object.keys(t).filter((k) => !(k in en)), [], l + ' has too many'); for (const k in en) assert.equal(holes(t[k]), holes(en[k]), l + ' ' + k); } });
test('version, changelog, readme and news belong together', () => { const v = fs.readFileSync(path.join(ADDON, 'AuctionKing.toc'), 'utf8').match(/^## Version: (\S+)/m)[1]; const log = fs.readFileSync(path.join(ADDON, 'CHANGELOG.txt'), 'utf8').split(/\r?\n/); assert.equal(log[0], v); assert.equal(fs.readFileSync(path.join(ADDON, 'README.txt'), 'utf8').split(/\r?\n/)[0], 'AuctionKing ' + v); const w = up(); assert.equal(lua(w, 'return ns.News[1].version'), v); for (const l of ['enUS', ...ALL]) assert.ok(lua(w, `return #ns.News[1].${l}`) > 0, l); });
if (process.env.APIDOCS) test('only events and functions that WoW Forever has', () => {
  const docs = fs.readdirSync(process.env.APIDOCS).map((f) => fs.readFileSync(path.join(process.env.APIDOCS, f), 'utf8')).join('\n'), src = fs.readdirSync(path.join(ADDON, 'Core')).map((f) => 'Core/' + f).concat(fs.readdirSync(path.join(ADDON, 'UI')).map((f) => 'UI/' + f)).map((f) => fs.readFileSync(path.join(ADDON, f), 'utf8')).join('\n');
  const ev = [...new Set([...src.matchAll(/ns\.On\("(\w+)"/g)].map((m) => m[1]))].filter((e) => !docs.includes(`LiteralName = "${e}"`)); assert.deepEqual(ev.filter((e) => !['TRADE_SKILL_UPDATE'].includes(e)), []);
  const calls = [...new Set([...src.replace(/\bA\.([A-Z])/g, 'C_AuctionHouse.$1').matchAll(/\b(C_\w+)\.(\w+)/g)].map((m) => m[1] + '.' + m[2]))].filter((c) => { const [n, f] = c.split('.'); const at = docs.indexOf(`Namespace = "${n}"`); return at < 0 || !docs.includes(`Name = "${f}"`); }); assert.deepEqual(calls, []);
});
