/* A client with a price history, a scan, own auctions, a shopping list and a ledger. */
'use strict';
const { client, bytes } = require('./wow.js'), { ITEMS } = require('./house.js');
module.exports = (o = {}) => {
  const w = client(o), lua = (c) => w.lua(bytes('local _, ns = ... ' + c));
  if (o.before) w.lua(bytes(o.before));
  w.start(); w.wait(1);
  let seed = 7; const rnd = () => ((seed = (seed * 16807) % 2147483647) / 2147483647);
  const day = Math.floor((w.server + w.now) / 86400);
  for (const [id, , , , , , , price, n] of ITEMS) {
    let k = 1, s = []; for (let d = 29; d > 0; d--) { if (rnd() < 0.12) continue; k = Math.max(0.6, Math.min(1.5, k * (0.93 + rnd() * 0.15))); s.push(`${day - d},${Math.round(price * k)},${Math.max(1, Math.round(n * (0.6 + rnd() * 0.8)))}`); }
    lua(`ns.Prices.house.days[${id}] = "${s.join(';')}"`);
  }
  // A few deals and movers
  const cheap = { 13463: 0.45, 14046: 0.55, 2592: 0.4, 12363: 0.6, 9402: 0.5, 4338: 0.65, 1206: 0.12, 13446: 1.5, 3858: 1.4 };
  for (const x of w.ah.offers) if (cheap[x.id]) x.unit = Math.max(1, Math.round(x.unit * cheap[x.id]));
  w.ah.owned = [[14047, 2100, 40], [929, 700, 5], [6660, 379000, 1], [10620, 3500, 20], [4306, 650, 60]].map(([id, unit, n], i) => ({ a: 1 + i, id, unit, n, own: true, sold: i === 3 }));
  w.ah.offers.push(...w.ah.owned.filter((x) => !x.sold));
  lua(`local h = ns.Prices.house h.sold = {} for id in pairs(h.days) do h.sold[id] = id % 977 * 7 + 3 end`);
  w.fire('MERCHANT_SHOW'); w.fire('TRADE_SKILL_SHOW'); w.wait(1);
  const now = Math.floor(w.server + w.now);
  lua(`ns.db.lists = { { name = "${o.locale === 'deDE' ? 'Für den Raid' : 'For the raid'}", items = { { id = 13446, count = 20 }, { id = 14047, count = 60 }, { id = 7078, count = 3 }, { id = 2581, count = 10 } } } }`);
  const book = []; for (let d = 12; d >= 0; d--) { const at = now - d * 86400 - 3000; book.push(`${at}|sale|14047|40|${60000 + Math.round(rnd() * 160000)}|Alva|Runecloth`); if (d % 2) book.push(`${at + 100}|buy|13463|10|-${20000 + Math.round(rnd() * 90000)}|Alva|`); if (d % 3 === 0) book.push(`${at + 200}|fee|6660|1|-4350|Alva|`, `${at + 300}|sale|929|5|2600|Mirko|Healing Potion`); }
  lua(`ns.db.money = { ${book.map((x) => JSON.stringify(x)).join(',')} }`);
  if (!o.away) { w.openAH(); w.wait(8); }
  return w;
};
