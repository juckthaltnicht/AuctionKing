/* Pictures for the project pages: every theme on another page, how the prices get in, and the Mastercraft page.
   node dev/test/promo.js <folder>   All data is made up. */
'use strict';
const fs = require('fs'), path = require('path'), { bytes } = require('./wow.js'), paint = require('./paint.js'), demo = require('./demo.js');
const out = path.resolve(process.argv[2]), tmp = fs.mkdtempSync(path.join(require('os').tmpdir(), 'ak-promo-'));
const THEMES = [['royal', 'Royal Gold', 'home'], ['emerald', 'Emerald Forest', 'sell'], ['ember', 'Heart of Fire', 'craft'], ['frost', 'Frozen Peaks', 'market'], ['arcane', 'Arcane Circle', 'upgrades'], ['lion', 'Lion Castle', 'buy'], ['warband', 'War Camp', 'ledger'], ['tavern', 'Old Tavern', 'lists']];
const OPEN = { buy: 'ns.UI.SearchFor("")' }, PICK = { sell: 'Dreamfoil', craft: 'Runecloth Bag', lists: 'Runecloth' };
const shoot = (w, page, file) => { const win = w.G.get('AuctionKingWindow'); if (PICK[page]) { const b = w.byText(win, PICK[page]); if (b) { w.click(b); w.wait(1); } } return { file, ops: w.scene(), x: 113, y: 14, w: 1140, h: 740 }; };
// A small invented stand-in for Mastercraft with a few tracked things
const MASTERCRAFT = `MastercraftDB = { settings = {}, goals = { ["Player-1-AAAA"] = { { id = 14047, want = 120, group = "Runecloth Bag" }, { id = 4306, want = 80, group = "Bolt of Silk Cloth" }, { id = 2589, want = 5, group = "Bandages" }, { id = 3820, want = 12, group = "Potions" }, { id = 13463, want = 20, group = "Flasks" } } } } SlashCmdList.MASTERCRAFT = function() end`;
const CSS = `<style>*{box-sizing:border-box}body{background:radial-gradient(circle at 50% 0,#241f3d,#0c0b15 70%);color:#f2f2fa;font-family:"Segoe UI",sans-serif}h1{font-size:54px;margin:0;font-weight:600}h1 b,.g{color:#f5b83d;font-weight:600}.sub{color:#a9aac6;font-size:25px;margin:8px 0 0}#c{position:absolute;left:-9px}</style>`;
const image = (f) => `data:image/png;base64,${fs.readFileSync(f).toString('base64')}`;
const sheet = (file, w, h, body) => ({ file, ops: [], x: 0, y: 0, w: 1, h: 1, page: [w, h], html: CSS + `<div style="width:${w}px;height:${h}px;padding:48px 56px">${body}</div>{{canvas}}` });
(async () => {
  fs.mkdirSync(out, { recursive: true });
  const shots = THEMES.map(([id, , page]) => { const w = demo({ locale: 'enUS', bis: true }); w.lua(bytes(`local _, ns = ... ns.Set("theme", "${id}") ${OPEN[page] || `ns.UI.Open("${page}")`}`)); w.wait(2); return shoot(w, page, path.join(tmp, id + '.png')); });
  const m = demo({ locale: 'enUS', bis: true, before: MASTERCRAFT }); m.lua(bytes('local _, ns = ... ns.UI.Open("mastercraft")')); m.wait(2); shots.push(shoot(m, 'mastercraft', path.join(out, 'mastercraft.png')));
  await paint(shots);
  const tiles = THEMES.map(([id, name]) => `<div><img src="${image(path.join(tmp, id + '.png'))}" style="width:730px;height:474px;object-fit:cover;border-radius:14px;display:block"><div style="font-size:26px;margin:12px 4px 0">${name}</div></div>`).join('');
  const card = (n, title, text) => `<div style="background:#191928;border:2px solid #414160;border-radius:20px;padding:26px 28px"><div class=g style="font-size:30px">${n}</div><div style="font-size:31px;font-weight:600;margin:4px 0 10px">${title}</div><div style="color:#b9bad3;font-size:23px;line-height:1.42">${text}</div></div>`;
  const grid = (c, x) => `<div style="display:grid;grid-template-columns:repeat(${c},1fr);gap:26px;margin-top:30px">${x}</div>`;
  const arrow = (t) => `<div style="text-align:center;margin-top:26px;font-size:27px"><span class=g style="font-size:34px">&#9660;</span>&nbsp; ${t} &nbsp;<span class=g style="font-size:34px">&#9660;</span></div>`;
  await paint([
    sheet(path.join(out, 'themes.png'), 1600, 2400, `<h1>Eight <b>themes</b>, one auction house</h1><p class=sub>Each with its own picture and colors. Change it with one click in the settings.</p>${grid(2, tiles)}`),
    sheet(path.join(out, 'how-it-works.png'), 1600, 816, `<h1>How Auction<b>King</b> gets its prices</h1><p class=sub>Three sources. The newest prices always win.</p>${grid(3,
      card('1', 'Your own scan', 'Starts by itself when you talk to an auctioneer. The complete list once every 15 minutes, quick scans in between.') +
      card('2', 'Other players', 'Players of your auction house who also use AuctionKing share their scans with you, wherever you are.') +
      card('3', 'Hourly list, optional', 'The list of Forever AH, once an hour, also far away from the auctioneer. Needs a small free program for Windows.'))}${arrow('AuctionKing keeps the newest price and builds the history')}${grid(4,
      card('Buy', 'Is it cheap?', 'Every offer next to its usual price.') + card('Sell', 'What to ask?', 'A suggested price for every item.') + card('Craft', 'Does it pay?', 'Cost and profit of your recipes.') + card('Alarm', 'Found one!', 'A message when your wish price is met.'))}`),
  ]);
  fs.rmSync(tmp, { recursive: true, force: true });
  console.log('done');
})();
