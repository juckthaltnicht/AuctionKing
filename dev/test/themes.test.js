/* The themes: colours, pictures, live change. */
'use strict';
const test = require('node:test'), assert = require('node:assert'), fs = require('fs'), path = require('path');
const { client, Lua, utf8, bytes, ADDON } = require('./wow.js'), demo = require('./demo.js'), { R } = Lua;
const lua = (w, c) => R.one(w.lua(bytes('local _, ns = ... ' + c)));
const win = (w) => w.G.get('AuctionKingWindow');
const hex = (c) => c.slice(0, 3).map((v) => Math.round(v * 255).toString(16).padStart(2, '0')).join('');
const IDS = ['royal', 'emerald', 'ember', 'frost', 'arcane', 'lion', 'warband', 'tavern'];
const KEYS = ['bg', 'deep', 'panel', 'card', 'hover', 'line', 'text', 'muted', 'accent', 'ink', 'danger', 'good', 'gold', 'violet'];
const colors = (w) => Object.fromEntries(KEYS.map((k) => [k, lua(w, `return ns.Hex(unpack(ns.UI.Colors.${k}))`)]));
/* the colours on every visible part of the window that belongs to the theme */
const seen = (w) => { const out = new Set(), walk = (f) => { if (f.get && f.get('ownColors')) return; for (const r of f.regions) if (r.color) out.add(hex(r.color)); f.kids.forEach(walk); }; walk(win(w)); return out; };
const PAGES = ['home', 'buy', 'watch', 'sell', 'mine', 'market', 'craft', 'lists', 'ledger', 'gear', 'news', 'welcome'];

test('eight themes with a picture, a name and readable colours', () => {
  const w = demo(); assert.equal(lua(w, 'return #ns.THEMES'), 8);
  const light = (h) => [1, 3, 5].map((i) => parseInt(('#' + h).slice(i, i + 2), 16) / 255).map((v) => (v <= 0.04 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4)).reduce((a, v, i) => a + v * [0.2126, 0.7152, 0.0722][i], 0), contrast = (a, b) => { const [x, y] = [light(a), light(b)].sort((p, q) => q - p); return (x + 0.05) / (y + 0.05); };
  for (const id of IDS) {
    assert.ok(fs.existsSync(path.join(ADDON, 'Media', `theme-${id}.tga`))); assert.ok(lua(w, `return ns.L.THEME_${id}`)); lua(w, `ns.Set("theme", "${id}")`); const c = colors(w);
    assert.equal(new Set(Object.values(c)).size, KEYS.length, id + ': all colours differ');
    for (const b of ['bg', 'panel', 'card']) assert.ok(contrast(c.text, c[b]) > 7, id + ' text on ' + b); for (const k of ['muted', 'accent', 'danger', 'good']) assert.ok(contrast(c[k], c.panel) > 4.5, `${id} ${k} ${contrast(c[k], c.panel)}`); assert.ok(contrast(c.ink, c.accent) > 4.5, id + ' ink');
  }
});
test('a theme changes everything at once, on every page, without a reload', () => {
  const w = demo(); for (const p of PAGES) { lua(w, `ns.UI.Open("${p}")`); w.wait(0.5); } let before = colors(w);
  for (const id of [...IDS.slice(1), 'royal']) {
    lua(w, `ns.Set("theme", "${id}")`); w.wait(1); const now = colors(w), all = seen(w), fresh = new Set(Object.values(now));
    for (const k of KEYS) if (!fresh.has(before[k])) assert.ok(!all.has(before[k]), `${id}: ${k} ${before[k]} is left`);
    before = now; assert.equal(w.reloads, undefined);
  }
  const again = seen(w), v = demo(); for (const p of PAGES) { lua(v, `ns.UI.Open("${p}")`); v.wait(0.5); } for (const c of seen(v)) assert.ok(again.has(c) || !KEYS.some((k) => colors(v)[k] === c), 'back where it was: ' + c);
});
test('the own colour wins over the theme, an empty one follows it', () => {
  const w = demo(); lua(w, 'ns.Set("theme", "frost")'); assert.equal(colors(w).accent, '6fd0ff'); lua(w, 'ns.Set("accent", "ff6b8f")'); assert.equal(colors(w).accent, 'ff6b8f'); lua(w, 'ns.Set("theme", "tavern")'); assert.equal(colors(w).accent, 'ff6b8f'); lua(w, 'ns.Set("accent", "")'); assert.equal(colors(w).accent, 'e9b872');
  lua(w, 'ns.Set("accent", "f2c14e")'); assert.notEqual(colors(w).accent, colors(w).gold, 'can still be told apart'); lua(w, 'ns.Set("accent", "202060")'); assert.equal(colors(w).ink > 'f0', true, 'light letters on a dark colour'); lua(w, 'ns.ResetSettings()'); assert.equal(colors(w).accent, 'f5b83d'); assert.equal(colors(w).bg, '0d0d16');
});
test('settings: old colours are kept, unknown themes are not', () => {
  const s = (saved, k) => { const w = client({ saved }); w.start(); w.wait(0.5); return lua(w, 'return ns.db.' + k); };
  assert.equal(s('{ accent = "f5b83d" }', 'accent'), ''); assert.equal(s('{ accent = "40dcaa" }', 'accent'), '40dcaa'); assert.equal(s('{ theme = "royal", accent = "f5b83d" }', 'accent'), 'f5b83d'); assert.equal(s('{ theme = "nope" }', 'theme'), 'royal'); assert.equal(s('{ theme = "lion" }', 'theme'), 'lion');
});
test('the tiles in the settings: a click puts the theme on', () => {
  const w = demo(); lua(w, 'ns.UI.Open("gear")'); w.wait(0.5); const b = w.byText(win(w), utf8(lua(w, 'return ns.L.THEME_arcane'))); assert.ok(b); w.click(b); w.wait(1); assert.equal(lua(w, 'return ns.db.theme'), 'arcane'); assert.equal(colors(w).bg, '120a18');
});
test('without animations everything is in its place at once; at rest nothing runs', () => {
  const w = demo(); lua(w, 'ns.Set("animations", false) ns.UI.ToggleWindow() ns.UI.Open("sell")'); assert.equal(win(w).alpha, 1); assert.equal(lua(w, 'return ns.UI.PageFrame("sell"):GetAlpha()'), 1);
  const v = demo(); lua(v, 'ns.UI.Open("home")'); v.wait(5); assert.equal(v.frames.filter((f) => (f.scripts.OnUpdate || []).length && v.visible(f)).length, 0, 'no frame script is left running');
});
test('the footer names the number of players and pulses for a new one', () => {
  const w = demo(); lua(w, 'ns.UI.Open("home")'); w.wait(3); const texts = () => { const t = []; w.each(win(w), (r) => { if (r.kind === 'FontString' && w.visible(r)) t.push(utf8(r.text)); }); return t; };
  lua(w, 'ns.Sync.peers["Mira Sol-Realm"] = GetTime() ns.Sync.peers["Tom-Realm"] = GetTime() ns.Fire("SYNC")'); w.wait(0.3); assert.ok(texts().includes('Players online: 2'), texts().join('|')); assert.ok(w.frames.some((f) => (f.scripts.OnUpdate || []).length && w.visible(f)), 'pulse');
  w.wait(3); assert.ok(!w.frames.some((f) => (f.scripts.OnUpdate || []).length && w.visible(f)));
});
