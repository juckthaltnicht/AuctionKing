/* The companion itself, against a stand-in for forever-ah.com on this PC. Windows only. */
'use strict';
const test = require('node:test'), assert = require('node:assert'), fs = require('fs'), path = require('path'), http = require('http'), zlib = require('zlib'), os = require('os'), { spawn } = require('child_process');
const { client, Lua, bytes } = require('./wow.js'), { R } = Lua, o = { skip: process.platform !== 'win32' && 'Windows only', concurrency: true };
const lua = (w, c) => R.one(w.lua(bytes('local _, ns = ... ' + c)));
const iso = (t) => new Date(t * 1000).toISOString().replace('Z', '054Z');
// 450 items: goods from `at`, every tenth a piece of gear three minutes later, every fiftieth gone since the last hour
const list = (at) => Array.from({ length: 450 }, (_, i) => ({ item: { item_id: 2000 + i, name: 'Ä "' + i }, current: { ts: iso(i % 50 === 7 ? at - 3600 : i % 10 === 0 ? at + 180 : at), min_unit: 100 + i, p10_unit: i === 1 ? 50 : 110.4 + i, quantity: 5 + i }, stats: i === 2 ? null : { market_value: 300 + i, sold_per_day: 24.501348, days_seen: 14 } }));
const run = async (bad, more = {}) => {
  const dir = more.dir || fs.mkdtempSync(path.join(os.tmpdir(), 'ak-')), seen = [], at = more.at || Math.floor(Date.now() / 1000) - 1800; let busy = 0;
  const server = http.createServer((q, r) => {
    seen.push(q); const send = (code, x, cut) => { const t = JSON.stringify(x); r.writeHead(code, { 'content-encoding': 'gzip', ...(code === 429 ? { 'retry-after': '1' } : {}) }); r.end(zlib.gzipSync(cut ? t.slice(0, t.length >> 1) : t)); };
    if (q.url === '/v1/houses') return send(200, [{ house_key: 17, region: 'us', house_id: 110, last_snapshot: iso(at) }, { house_key: 18, region: 'eu', house_id: 110, last_snapshot: iso(at + 180) }]);
    const off = +/offset=(\d+)/.exec(q.url)[1]; if (bad === 'gone') return send(404, { error: 'x' }); if (bad === 'busy' && ++busy < 3) return send(busy === 1 ? 429 : 503, {});
    let t = at; if (bad === 'changes' && seen.length <= 3) t = at - 3600; let rows = list(t); if (bad === 'working') rows = rows.map((x, i) => (i % 2 ? { ...x, current: { ...x.current, ts: iso(at - 3600) } } : x));
    send(200, { as_of: iso(t + 180), total: 450, rows: bad === 'short' && off ? [] : rows.slice(off, off + 200) }, bad === 'damaged' && off);
  });
  await new Promise((f) => server.listen(0, '127.0.0.1', f));
  const p = spawn('powershell.exe', ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', path.join(__dirname, '../../Companion/AuctionKing-Companion.ps1'), '-AddOns', dir, '-Houses', 'eu:110', '-Once', '-Test', String(server.address().port)]);
  let out = ''; for (const s of [p.stdout, p.stderr]) s.on('data', (d) => (out += d));
  const code = await new Promise((f) => p.on('close', f)); server.close(); return { code, out, seen, at, dir, file: path.join(dir, 'AuctionKing_Live3', 'prices.lua') };
};
const clean = (r) => fs.rmSync(r.dir, { recursive: true, force: true });
test('the companion', o, async (t) => {
  await Promise.all([
    ...['gone', 'damaged', 'working', 'short'].map((bad) => t.test('never half a list: ' + bad, async () => { const r = await run(bad); try { assert.notEqual(r.code, 0, r.out); assert.ok(!fs.existsSync(r.file)); } finally { clean(r); } })),
    ...['busy', 'changes'].map((bad) => t.test('goes on: ' + bad, async () => { const r = await run(bad); try { assert.equal(r.code, 0, r.out); assert.ok(fs.readFileSync(r.file, 'utf8').includes(`at = ${r.at},`)); } finally { clean(r); } })),
    t.test('what it writes is read by the add-on', async () => {
      const r = await run(); try {
        assert.equal(r.code, 0, r.out); assert.deepEqual(r.seen.map((q) => q.url), ['/v1/houses', ...[0, 200, 400].map((n) => `/v1/houses/18/market?limit=200&offset=${n}`)]); assert.match(r.seen[0].headers['user-agent'], /^AuctionKing-Companion\//); assert.ok(r.seen.every((q) => !q.headers.authorization && !q.headers.cookie));
        const w = client(); w.server = r.at + 1800 - w.now; w.lua(bytes(fs.readFileSync(r.file, 'utf8'))); w.start(); w.wait(4); const get = (id, k) => lua(w, `return ns.Prices.Get(${id}) and ns.Prices.Get(${id}).${k}`);
        assert.equal(lua(w, 'return ns.Prices.house.at'), r.at, 'the older of both times'); assert.equal(lua(w, 'return ns.Prices.house.by'), 'Forever AH'); assert.equal(lua(w, 'return ns.Prices.CountItems()'), 441, 'without the nine that are gone');
        assert.deepEqual([get(2000, 'min'), get(2000, 'market'), get(2000, 'count')], [100, 110, 5]); assert.equal(get(2001, 'market'), 101, 'never below the cheapest'); assert.equal(get(2007, 'min'), undefined); assert.equal(lua(w, 'return ns.Web.Sold(2000)'), 24.5); assert.equal(lua(w, 'return ns.Web.Sold(2002)'), undefined); assert.equal(lua(w, 'return (ns.Prices.Usual(2000))'), 300);
        for (let i = 1; i <= 12; i++) { const toc = fs.readFileSync(path.join(r.dir, `AuctionKing_Live${i}`, `AuctionKing_Live${i}.toc`), 'utf8').split('\n'); for (const line of [`## Title: Auction|cfff5b83dKing|r Live ${i}`, '## LoadOnDemand: 1', '## Dependencies: AuctionKing', '## Interface: 16001, 16002']) assert.ok(toc.includes(line), line); assert.equal(toc.filter((l) => l && l[0] !== '#').join(), 'prices.lua'); }
        fs.writeFileSync(path.join(r.dir, 'AuctionKing_Live5', 'AuctionKing_Live5.toc'), 'broken'); const again = await run('', { dir: r.dir }); assert.equal(again.code, 0, again.out); assert.equal(again.seen.length, 0, 'nothing is asked before an hour is over'); assert.ok(fs.readFileSync(path.join(r.dir, 'AuctionKing_Live5', 'AuctionKing_Live5.toc'), 'utf8').includes('LoadOnDemand'), 'repaired');
      } finally { clean(r); }
    }),
  ]);
});

/* The window, hidden outside the screen. Settings and the shortcut go to a folder of the test, never to the real ones. */
const WINDOW = path.join(__dirname, '../../Companion/AuctionKing-Window.ps1');
const ps = (...args) => new Promise((f) => { const p = spawn('powershell.exe', ['-NoProfile', '-STA', '-ExecutionPolicy', 'Bypass', '-File', ...args]); let out = ''; for (const s of [p.stdout, p.stderr]) s.on('data', (d) => (out += d)); p.on('close', (code) => f({ code, out })); });
test('the window of the companion', o, async (t) => {
  const tmp = () => fs.mkdtempSync(path.join(os.tmpdir(), 'ak-w-')), rm = (d) => fs.rmSync(d, { recursive: true, force: true });
  const show = async (bad, game) => {
    const d = tmp(), at = Math.floor(Date.now() / 1000) - 1800, shot = path.join(d, 'w.png'), dir = path.join(d, '_forever_'), server = http.createServer((q, r) => { const send = (c, x) => { r.writeHead(c); r.end(JSON.stringify(x)); }; if (bad) return send(404, {}); if (q.url === '/v1/houses') return send(200, [{ house_key: 18, region: 'eu', house_id: 111, last_snapshot: iso(at) }]); const off = +/offset=(\d+)/.exec(q.url)[1]; send(200, { as_of: iso(at + 180), total: 450, rows: list(at).slice(off, off + 200) }); });
    await new Promise((f) => server.listen(0, '127.0.0.1', f));
    fs.mkdirSync(path.join(dir, 'Interface/AddOns/AuctionKing'), { recursive: true }); fs.writeFileSync(path.join(dir, 'Interface/AddOns/AuctionKing/AuctionKing.toc'), '');
    if (game) { const s = path.join(dir, 'WTF/Account/1/SavedVariables'); fs.mkdirSync(s, { recursive: true }); fs.writeFileSync(path.join(s, 'AuctionKing.lua'), 'AuctionKingDB = {\n["houses"] = {\n["3-15-A"] = {\n},\n},\n}\n'); }
    const r = await ps(WINDOW, '-Child', '-Shot', shot, '-Game', d, '-Store', path.join(d, 'store'), '-Startup', d, '-Test', String(server.address().port)); server.close();
    const text = fs.existsSync(shot + '.txt') ? fs.readFileSync(shot + '.txt', 'utf8') : ''; if (process.env.AK_SHOTS && fs.existsSync(shot)) fs.copyFileSync(shot, path.join(process.env.AK_SHOTS, `companion-${bad ? 'late' : game ? 'ready' : 'nohouse'}.png`));
    const wrote = fs.existsSync(path.join(dir, 'Interface/AddOns/AuctionKing_Live12/prices.lua')), png = fs.existsSync(shot) && fs.statSync(shot).size; rm(d); return { ...r, text, wrote, png };
  };
  await Promise.all([
    t.test('ready', async () => { const r = await show(false, true); assert.match(r.text, /^(Ready\nPrices from \d\d:\d\d, 441 items for sale\. Next look at \d\d:\d\d|Restart the game once)/, r.out + r.text); assert.ok(r.wrote && r.png > 20000); }),
    t.test('no auction house known', async () => { const r = await show(false, false); assert.match(r.text, /^One step left\n/, r.out + r.text); assert.ok(!r.wrote); }),
    t.test('the site is away', async () => { const r = await show(true, true); assert.match(r.text, /^Trying again soon\n.*Next try at \d\d:\d\d/, r.out + r.text); assert.ok(!r.wrote); }),
    t.test('the start with Windows: only on request, gone when switched off', async () => {
      const d = tmp(), store = path.join(d, 'store'), lnk = path.join(d, 'AuctionKing Companion.lnk'); try {
        let r = await ps(WINDOW, '-Autostart', 'on', '-Store', store, '-Startup', d); assert.equal(r.code, 0, r.out); assert.ok(fs.existsSync(lnk)); for (const f of ['AuctionKing-Companion.cmd', 'AuctionKing-Window.ps1', 'AuctionKing-Companion.ps1', 'logo.png', 'README.txt', 'LIESMICH.txt']) assert.ok(fs.existsSync(path.join(store, 'Companion', f)), f);
        r = await ps(WINDOW, '-Autostart', 'off', '-Store', store, '-Startup', d); assert.equal(r.code, 0, r.out); assert.ok(!fs.existsSync(lnk));
      } finally { rm(d); }
    }),
  ]);
});
test('the companion speaks English only', () => { for (const f of ['AuctionKing-Companion.ps1', 'AuctionKing-Window.ps1', 'AuctionKing-Companion.cmd', 'README.txt']) { const s = fs.readFileSync(path.join(__dirname, '../../Companion', f), 'utf8').replace(/^## Notes-deDE.*$/m, ''); assert.doesNotMatch(s, /[äöüßÄÖÜ„]/, f); } });
