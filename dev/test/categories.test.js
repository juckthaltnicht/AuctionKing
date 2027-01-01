/* The categories on the left of the buy page. node --test dev/test/categories.test.js */
'use strict';
const test = require('node:test'), assert = require('node:assert');
const { client, Lua, utf8, bytes } = require('./wow.js'), { ITEMS } = require('./house.js'), { R } = Lua;
const lua = (w, c) => R.one(w.lua(bytes('local _, ns = ... ' + c)));
const at = () => { const w = client(); w.start(); w.wait(1); w.openAH(); w.wait(12); lua(w, 'ns.UI.Open("buy")'); w.wait(0.5); return w; };
const page = (w) => lua(w, 'return ns.UI.PageFrame("buy")'), L = (w, k) => utf8(w.get('L', k));
const has = (w, t) => !!w.byText(page(w), t);
const pick = (w, t, s = 5) => { const b = w.byText(page(w), t); assert.ok(b, 'no ' + t); w.click(b); w.wait(s); };
const filters = (w) => { const f = w.ah.query.get('itemClassFilters'), out = []; for (let i = 1; i <= f.n; i++) out.push([f.get(i).get('classID'), f.get(i).get('subClassID'), f.get(i).get('inventoryType')]); return out; };

test('class, kind and place of armour are searched with one click each', () => {
  const w = at(); assert.ok(has(w, L(w, 'ALL_CLASSES'))); assert.ok(!has(w, 'Type 1'));
  pick(w, 'Container'); assert.deepEqual(filters(w), [[1, undefined, undefined]]); assert.equal(w.ah.query.get('searchString'), ''); assert.ok(has(w, 'Runecloth Bag')); assert.ok(!has(w, 'Runecloth'));
  pick(w, 'Armor'); assert.ok(has(w, 'Type 1')); pick(w, 'Type 1'); assert.deepEqual(filters(w), [[4, 1, undefined]]); assert.ok(has(w, 'Colorful Kilt')); assert.ok(!has(w, 'Earthborn Kilt'));
  const legs = () => { let hit; w.each(page(w), (r) => { if (r.kind === 'FontString' && r.text === 'Legs' && r.parent.get('label') === r && w.visible(r)) hit = r.parent; }); return hit; };
  assert.ok(legs()); w.click(legs()); w.wait(5); assert.deepEqual(filters(w), [[4, 1, 7]]); assert.ok(has(w, 'Colorful Kilt'));
  pick(w, L(w, 'ALL_CLASSES')); assert.deepEqual(filters(w), []); assert.ok(!has(w, 'Type 1'), 'the branch closes');
});
test('a branch opens and closes softly, a second click only closes it', () => {
  const w = at(); const n = () => w.ah.calls.filter((c) => c === 'SendBrowseQuery').length;
  pick(w, 'Trade Goods'); assert.ok(has(w, 'Type 7')); const before = n(); w.click(w.byText(page(w), 'Trade Goods')); w.wait(0.1); assert.ok(has(w, 'Type 7'), 'still moving'); w.wait(1); assert.ok(!has(w, 'Type 7')); assert.equal(n(), before);
});
test('known prices are there at once, paler, and the answer replaces them', () => {
  const w = at(); w.ah.mute = true; w.click(w.byText(page(w), 'Trade Goods')); w.wait(0.05);
  const row = (t) => w.byText(page(w), t); assert.ok(row('Linen Cloth') || row('Coarse Thread')); assert.ok(row('Coarse Thread').alpha < 1); assert.ok(has(w, L(w, 'STORED_NOW')));
  w.ah.mute = false; w.wait(5); press(w); assert.equal(row('Coarse Thread').alpha, 1); assert.ok(!has(w, L(w, 'STORED_NOW')));
  function press(w) { w.click(w.byText(page(w), L(w, 'SEARCH'))); w.wait(5); }
});
test('page by page: sold out items go, the rest keeps its place', () => {
  const w = at(); w.ah.offers = w.ah.offers.filter((o) => o.id !== 2320); pick(w, 'Trade Goods', 60);
  assert.ok(!has(w, 'Coarse Thread')); const goods = ITEMS.filter((i) => i[3] === 7 && i[0] !== 2320).length;
  lua(w, 'for i = 1, 20 do ns.AH.More() end'); w.wait(60); assert.equal(lua(w, 'return #ns.AH.results'), goods); assert.ok(has(w, L(w, 'RESULTS').replace('%s', goods)));
});
test('the category stays for the next page, the next visit and without an auctioneer', () => {
  const w = at(); pick(w, 'Container'); lua(w, 'ns.UI.Open("home")'); w.wait(0.5); lua(w, 'ns.UI.Open("buy")'); w.wait(0.5); assert.ok(has(w, 'Runecloth Bag')); assert.ok(!has(w, 'Runecloth'));
  w.closeAH(); w.wait(1); lua(w, 'ns.UI.Open("buy")'); w.wait(0.5); assert.ok(has(w, 'Runecloth Bag')); assert.ok(!has(w, 'Linen Cloth'));
  pick(w, 'Armor'); pick(w, 'Type 2'); assert.ok(has(w, 'Earthborn Kilt')); assert.ok(!has(w, 'Colorful Kilt'));
  w.openAH(); w.wait(1); lua(w, 'ns.UI.Open("buy")'); w.wait(10); assert.deepEqual(filters(w), [[4, 2, undefined]]); assert.ok(has(w, 'Earthborn Kilt'));
  lua(w, 'ns.UI.SearchFor("ore")'); w.wait(5); assert.deepEqual(filters(w), [], 'a search from elsewhere looks everywhere');
});
