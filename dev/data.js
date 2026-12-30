/* Builds the add-on AuctionKing_Data from the prices of Forever AH (https://forever-ah.com/api/, data: Blizzard Battle.net API).
   node dev/data.js [seconds] [region:house,house ...]   e.g. node dev/data.js 600 eu:110,113
   One request after the other with a pause, as the site asks for. Everything is kept in dev/data, so the next run goes on
   where this one stopped, and the history grows by one day per day. */
'use strict';
const fs = require('fs'), path = require('path');
const SITE = 'https://forever-ah.com', KEEP = 30, PAUSE = 1100, REGION = { us: 1, kr: 2, eu: 3, tw: 4 };
const cache = path.join(__dirname, 'data'), out = path.join(__dirname, '..', 'AuctionKing_Data');
const until = Date.now() + (+process.argv[2] || 600) * 1000, want = process.argv.slice(3);
const left = () => until - Date.now(), sleep = (ms) => new Promise((r) => setTimeout(r, ms)), day = (t) => Math.floor(new Date(t) / 864e5);
async function get(p) {
  for (let i = 0; left() > 0; i++) {
    const r = await fetch(SITE + p, { signal: AbortSignal.timeout(45000), headers: { 'User-Agent': 'AuctionKing data builder' } }).catch(() => null), body = r && await r.text().catch(() => null);
    if (r && r.ok && body) { await sleep(PAUSE); return JSON.parse(body); }
    if (r && r.status !== 429 && r.status < 500) throw new Error(r.status + ' ' + p);
    await sleep(Math.min(20000, Math.max((+r?.headers.get('retry-after') || 0) * 1000, 2000) + i * 700));
  }
  return null;
}
const int = (v) => (Number.isFinite(v) && v > 0 ? Math.round(v) : 0);

/* One house: its current market, then the history of the items sold most that have none yet */
async function house(h) {
  const file = path.join(cache, h.house_key + '.json'), s = fs.existsSync(file) ? JSON.parse(fs.readFileSync(file, 'utf8')) : { items: {} };
  Object.assign(s, { region: h.region, house: h.house_id });
  const save = () => fs.writeFileSync(file, JSON.stringify(s));
  if (s.at !== h.last_snapshot) {
    if (!s.next || s.next.at !== h.last_snapshot) s.next = { at: h.last_snapshot, page: 0, rows: {} };
    for (const n = s.next; ;) {
      const m = await get(`/v1/houses/${h.house_key}/market?limit=200&offset=${n.page * 200}`); if (!m) break;
      if (m.as_of !== n.at) { s.next = { at: m.as_of, page: 0, rows: {} }; save(); return house({ ...h, last_snapshot: m.as_of }); } // a new snapshot came in between
      if (m.rows.length && n.rows[m.rows[0].item.item_id] && n.rows[m.rows[m.rows.length - 1].item.item_id]) throw new Error('the same page twice');
      for (const { item, current: c, stats: t } of m.rows) if (c && c.min_unit > 0) n.rows[item.item_id] = [int(c.min_unit), Math.max(int(c.p10_unit), int(c.min_unit)), int(c.quantity), int(t?.market_value), Math.round((t?.sold_per_day || 0) * 10), t?.days_seen || 0];
      if (m.rows.length < 200 || (n.page + 1) * 200 >= m.total) {
        const d = day(n.at); for (const i of Object.values(s.items)) i.now = null;
        for (const id in n.rows) { const i = (s.items[id] = s.items[id] || { days: {} }), r = n.rows[id]; i.now = r; i.days[d] = [r[1], r[2]]; }
        s.at = n.at; delete s.next; save(); console.log(h.house_key, 'market', Object.keys(s.items).length, 'items'); break;
      }
      n.page++; if (n.page % 5 === 0) save();
    }
    save();
  }
  return { h, s, save };
}
async function past({ h, s, save }) {
  let n = 0; const list = Object.entries(s.items).filter(([, i]) => i.now && !i.past).sort((a, b) => b[1].now[4] * b[1].now[0] - a[1].now[4] * a[1].now[0]);
  for (const [id, i] of list) {
    const j = await get(`/v1/houses/${h.house_key}/items/${id}/history?resolution=day&from=${encodeURIComponent(new Date(Date.now() - KEEP * 864e5).toISOString())}`).catch(() => ({ points: [] })); if (!j) break;
    for (const p of j.points || []) { const d = day(p.ts); if (!i.days[d]) i.days[d] = [Math.max(int(p.p10_unit), int(p.min_unit)), int(p.quantity)]; }
    i.past = 1; if (++n % 20 === 0) save();
  }
  save(); console.log(h.house_key, 'history of', n, 'more items,', list.length - n, 'open');
}

/* id:min:market:count:usual:sold*10:days  day,market,count;...   (min 0: only the history is known) */
function write() {
  fs.mkdirSync(out, { recursive: true }); for (const f of fs.readdirSync(out)) if (/^\w\w\d+\.lua$/.test(f)) fs.unlinkSync(path.join(out, f));
  const files = []; let newest = 0;
  for (const f of fs.readdirSync(cache).filter((x) => /^\d+\.json$/.test(x))) {
    const s = JSON.parse(fs.readFileSync(path.join(cache, f), 'utf8')); if (!s.at) continue;
    const at = Math.floor(new Date(s.at) / 1000), first = day(s.at) - KEEP; newest = Math.max(newest, at);
    const lines = Object.entries(s.items).map(([id, i]) => { const d = Object.entries(i.days).filter(([k]) => +k > first).sort((a, b) => a[0] - b[0]).map(([k, v]) => [k, ...v].join()).join(';'), n = i.now || [0, 0, 0, 0, 0, 0]; return d || i.now ? [id, ...n].join(':') + ' ' + d : ''; }).filter(Boolean);
    const name = s.region + s.house + '.lua'; files.push(name);
    fs.writeFileSync(path.join(out, name), `if GetCurrentRegion() ~= ${REGION[s.region]} then return end\nAuctionKingData = AuctionKingData or {}\nAuctionKingData[${s.house}] = { at = ${at}, built = ${Math.floor(Date.now() / 1000)}, text = [[\n${lines.join('\n')}\n]] }\n`);
  }
  const v = new Date(newest * 1000).toISOString().replace(/[-T:]/g, '').replace(/^(\d{4})(\d\d)(\d\d)(\d{4}).*/, '$1.$2.$3.$4');
  fs.writeFileSync(path.join(out, 'AuctionKing_Data.toc'), `## Interface: 16001, 16002\n## Title: Auction|cfff5b83dKing|r Data\n## Notes: Prices and history for AuctionKing. Source: Forever AH (forever-ah.com), Blizzard Battle.net API.\n## Notes-deDE: Preise und Verlauf für AuctionKing. Quelle: Forever AH (forever-ah.com), Blizzard Battle.net API.\n## Version: ${v}\n## IconTexture: Interface\\AddOns\\AuctionKing\\Media\\logo\n## Dependencies: AuctionKing\n\n${files.join('\n')}\n`);
  console.log('written', files.join(' '), v);
}

(async () => {
  fs.mkdirSync(cache, { recursive: true });
  if (left() > 0 && want[0] !== 'write') {
    const all = await get('/v1/houses') || [], mine = want.map((x) => x.split(':')).flatMap(([r, l]) => l.split(',').map((n) => all.find((h) => h.region === r && h.house_id === +n))).filter(Boolean);
    const done = []; for (const h of mine) if (left() > 0) done.push(await house(h));
    for (const d of done) if (d.s.at && left() > 0) await past(d);
  }
  write();
})();
module.exports = {};
