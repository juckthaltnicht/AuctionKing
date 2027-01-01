/* The auction house, bags, items, recipes and add-on messages of the stand-in client. */
'use strict';
const ITEMS = [ // id, name, quality, class, subclass, stack, merchant pays, usual price, quantity
  [2589, 'Linen Cloth', 1, 7, 5, 20, 13, 120, 2400], [2592, 'Wool Cloth', 1, 7, 5, 20, 33, 410, 1800], [4306, 'Silk Cloth', 1, 7, 5, 20, 150, 690, 3100], [4338, 'Mageweave Cloth', 1, 7, 5, 20, 250, 1450, 2700], [14047, 'Runecloth', 1, 7, 5, 20, 400, 2300, 8200],
  [2770, 'Copper Ore', 1, 7, 7, 20, 5, 210, 940], [2771, 'Tin Ore', 1, 7, 7, 20, 25, 480, 620], [2772, 'Iron Ore', 1, 7, 7, 20, 150, 1100, 890], [3858, 'Mithril Ore', 1, 7, 7, 20, 250, 1900, 1300], [10620, 'Thorium Ore', 1, 7, 7, 20, 250, 3900, 2100],
  [765, 'Silverleaf', 1, 7, 9, 20, 10, 160, 700], [2447, 'Peacebloom', 1, 7, 9, 20, 10, 140, 850], [3820, 'Stranglekelp', 1, 7, 9, 20, 100, 1650, 300], [13463, 'Dreamfoil', 1, 7, 9, 20, 200, 8800, 460], [13468, 'Black Lotus', 1, 7, 9, 20, 1000, 1250000, 7],
  [118, 'Minor Healing Potion', 1, 0, 1, 5, 5, 90, 210], [929, 'Healing Potion', 1, 0, 1, 5, 75, 520, 340], [13446, 'Major Healing Potion', 1, 0, 1, 5, 250, 14500, 520], [2581, 'Heavy Linen Bandage', 1, 0, 7, 20, 20, 260, 480],
  [14046, 'Runecloth Bag', 1, 1, 0, 1, 5000, 98000, 64], [4500, "Traveler's Backpack", 2, 1, 0, 1, 8750, 210000, 12], [1206, 'Moss Agate', 2, 3, 0, 20, 400, 2100, 160], [7078, 'Essence of Fire', 2, 7, 10, 10, 400, 61000, 90], [12363, 'Arcane Crystal', 2, 3, 0, 20, 5000, 480000, 21],
  [2100, 'Precisely Calibrated Boomstick', 4, 2, 3, 1, 31000, 2900000, 3], [6660, "Julie's Dagger", 3, 2, 15, 1, 14500, 380000, 5], [9402, 'Earthborn Kilt', 3, 4, 2, 1, 17000, 640000, 4], [12034, 'Marbled Necklace', 2, 4, 0, 1, 7750, 18500, 9], [2320, 'Coarse Thread', 1, 7, 11, 20, 2, 25, 60], [14341, 'Rune Thread', 1, 7, 11, 20, 1250, 6000, 40],
  [11137, 'Vision Dust', 1, 7, 12, 20, 0, 3000, 300], [11135, 'Greater Mystic Essence', 2, 7, 12, 10, 0, 9000, 60], [11139, 'Large Glowing Shard', 3, 7, 12, 20, 0, 40000, 30], [11083, 'Soul Dust', 1, 7, 12, 20, 0, 1000, 300], [11082, 'Greater Astral Essence', 2, 7, 12, 10, 0, 5000, 60], [11084, 'Large Glimmering Shard', 3, 7, 12, 20, 0, 20000, 30], [11177, 'Small Radiant Shard', 3, 7, 12, 20, 0, 60000, 20],
  [2575, 'Red Linen Shirt', 1, 4, 0, 1, 25, 900, 30], [10048, 'Colorful Kilt', 2, 4, 1, 1, 4000, 9000, 6], [2996, 'Bolt of Linen Cloth', 1, 7, 5, 20, 40, 300, 420], [14048, 'Bolt of Runecloth', 1, 7, 5, 20, 2000, 12800, 380],
];
module.exports = ({ w, G, g, T, R, Lua, Table, region, UIParent, bad, bytes, isnum }) => {
  const by = new Map(ITEMS.map((i) => [i[0], i])), list = (a) => { const t = new Table(); a.forEach((v, n) => t.set(n + 1, v)); return t; };
  const link = (id) => `|cffffffff|Hitem:${id}::::::::60:::::|h[${by.get(id)[1]}]|h|r`;
  const icon = (id) => 130000 + id;
  w.items = by; w.loaded = new Set(by.keys()); w.link = link; w.list = list;
  const fire = (s, e, ...a) => w.timers.push([w.now + s, () => { w.fire(e, ...a); return []; }]);
  const key = (id, level = 0, suffix = 0) => T({ itemID: id, itemLevel: level, itemSuffix: suffix, battlePetSpeciesID: 0 });
  const goods = (id) => by.get(id)[5] > 1;
  // Offers: { a: auction, id, unit, n, own, bid }
  const ah = (w.ah = { open: false, offers: [], next: 1000, owned: [], bids: [], ready: true, full: 0, silent: false, lastFull: -1e9, posted: [], calls: [], page: 12, browse: null, copper: true });
  w.stock = (factor = 1) => { ah.offers = []; for (const [id, , , , , , , price, n] of ITEMS) { const k = Math.min(8, n); for (let i = 0; i < k; i++) ah.offers.push({ a: ah.next++, id, unit: Math.max(1, Math.round(price * factor * (0.92 + i * 0.05 + (id % 7) * 0.01))), n: goods(id) ? Math.ceil(n / k) : 1 }); } };
  w.stock();
  const restricted = (n) => { ah.calls.push(n); if (!w.canClick) bad(`${n} needs a click of the player`); if (w.hid || ah.block) { ah.blocked = (ah.blocked || 0) + 1; w.fire('ADDON_ACTION_BLOCKED', 'AuctionKing', 'UNKNOWN()'); return true; } };
  const open = (n) => { ah.calls.push(n); if (!ah.open) bad(n + ' without an auctioneer'); if (ah.slow) { ah.ready = false; const t = ah.busy = {}; w.timers.push([w.now + ah.slow, () => { if (ah.busy === t) { ah.ready = true; w.fire('AUCTION_HOUSE_THROTTLED_SYSTEM_READY'); } }]); } };
  const num = (v, n) => { if (typeof v !== 'number' || v !== Math.floor(v) || v < 0) bad(n + ': bad number ' + v); return v; };
  const min = (l) => Math.min(...l.map((o) => o.unit));
  const rows = (id) => ah.offers.filter((o) => o.id === id).sort((a, b) => a.unit - b.unit);
  const browseRow = (id) => T({ itemKey: key(id, by.get(id)[3] === 2 ? 30 : 0), totalQuantity: rows(id).reduce((a, o) => a + o.n, 0), minPrice: min(rows(id)), containsOwnerItem: rows(id).some((o) => o.own) });
  const loc = (l) => { if (!(l instanceof Table) || !l.bag) bad('bad item location'); return l; };
  const inBag = (l) => (w.bags[l.bag[0]] || [])[l.bag[1] - 1];
  const sortsOk = (s) => { if (!(s instanceof Table)) bad('sorts missing'); };
  const isKey = (k) => { if (!(k instanceof Table) || !by.has(k.get('itemID'))) bad('bad item key'); return k.get('itemID'); };
  const page = (first) => { const b = ah.browse, part = b.ids.slice(b.at, b.at + ah.page); b.at += part.length; const l = list(part.map(browseRow)); if (first) { b.shown = part; fire(0.2, 'AUCTION_HOUSE_BROWSE_RESULTS_UPDATED'); } else { b.shown.push(...part); fire(0.2, 'AUCTION_HOUSE_BROWSE_RESULTS_ADDED', l); } };
  const post = (l, d, n, unit, needs) => { if (!ah.ready) { ah.dropped = (ah.dropped || 0) + 1; return; } const it = inBag(loc(l)); if (!it || it.n < 1) bad('nothing there'); num(n, 'quantity'); num(unit, 'price'); if (![1, 2, 3].includes(d)) bad('bad duration'); if (unit < 1 || n < 1) bad('bad post'); ah.posted.push({ id: it.id, n, unit, d }); let left = n; for (const s of Object.values(w.bags)) for (const x of s) if (x && x.id === it.id && left > 0) { const t = Math.min(left, x.n); x.n -= t; left -= t; } for (const k in w.bags) w.bags[k] = w.bags[k].map((x) => (x && x.n > 0 ? x : null)); const o = { a: ah.next++, id: it.id, unit, n, own: true }; ah.offers.push(o); ah.owned.push(o); fire(0.3, 'BAG_UPDATE_DELAYED'); fire(0.3, 'AUCTION_HOUSE_AUCTION_CREATED', o.a); };
  const A = {
    IsThrottledMessageSystemReady: () => [ah.ready],
    ReplicateItems() { open('ReplicateItems'); ah.full++; if (ah.silent || w.now - ah.lastFull < 900) return; ah.lastFull = w.now; ah.copy = ah.offers.map((o) => ({ ...o })); fire(1, 'REPLICATE_ITEM_LIST_UPDATE'); fire(1.4, 'REPLICATE_ITEM_LIST_UPDATE'); },
    GetNumReplicateItems: () => [(ah.copy || []).length],
    GetReplicateItemLink(i) { const o = ah.copy[i]; if (w.now < (ah.linksAt || 0)) return []; return [o.id === 9402 ? `|cff0070dd|Hitem:9402::::::::60::::1:1234|h[Earthborn Kilt of the Bear]|h|r` : link(o.id)]; }, GetReplicateItemInfo(i) { const o = ah.copy[i], it = by.get(o.id); if (ah.holes && i % ah.holes === 0) return []; return [w.loaded.has(o.id) ? bytes(it[1]) : '', icon(o.id), o.n, it[2], true, 1, '', 0, 0, o.unit * o.n, 0, undefined, undefined, undefined, undefined, 0, o.id, true]; },
    SendBrowseQuery(q) { open('SendBrowseQuery'); if (typeof q.get('searchString') !== 'string') bad('searchString'); sortsOk(q.get('sorts')); const cf = q.get('itemClassFilters'), c = cf && cf.get(1), fits = (id) => { for (let i = 1; i <= cf.n; i++) { const f = cf.get(i), t = f.get('inventoryType'); if (by.get(id)[3] === f.get('classID') && (f.get('subClassID') === undefined || by.get(id)[4] === f.get('subClassID')) && (t === undefined || t === { INVTYPE_NECK: 2, INVTYPE_BODY: 4, INVTYPE_LEGS: 7 }[SLOT[id]])) return true; } return false; }, s = q.get('searchString').toLowerCase(); ah.query = q; ah.browse = { at: 0, shown: [], ids: [...new Set(ah.offers.map((o) => o.id))].filter((id) => bytes(by.get(id)[1]).toLowerCase().includes(s) && (!c || fits(id))).sort((a, b) => a - b) }; if (!ah.mute) page(true); },
    SearchForItemKeys(k, s) { open('SearchForItemKeys'); sortsOk(s); const ids = []; for (let i = 1; i <= k.n; i++) ids.push(isKey(k.get(i))); ah.browse = { at: 0, shown: [], ids: ids.filter((id) => rows(id).length) }; page(true); },
    GetBrowseResults: () => [list(ah.browse.shown.map(browseRow))], HasFullBrowseResults: () => [ah.browse.at >= ah.browse.ids.length], RequestMoreBrowseResults() { open('RequestMoreBrowseResults'); page(false); },
    SendSearchQuery(k, s) { open('SendSearchQuery'); sortsOk(s); const id = isKey(k); if (goods(id)) fire(0.2, 'COMMODITY_SEARCH_RESULTS_UPDATED', id); else fire(0.2, 'ITEM_SEARCH_RESULTS_UPDATED', k); },
    GetNumCommoditySearchResults: (id) => [rows(id).length], GetCommoditySearchResultsQuantity: (id) => [rows(id).reduce((a, o) => a + o.n, 0)],
    GetCommoditySearchResultInfo(id, i) { const o = rows(id)[i - 1]; return [T({ itemID: id, quantity: o.n, unitPrice: o.unit, auctionID: o.a, containsOwnerItem: !!o.own, timeLeftSeconds: 40000, numOwnerItems: 0 })]; },
    GetNumItemSearchResults: (k) => [rows(isKey(k)).length], GetItemSearchResultInfo(k, i) { const o = rows(isKey(k))[i - 1]; return [T({ itemKey: k, auctionID: o.a, quantity: o.n, itemLink: link(o.id), containsOwnerItem: !!o.own, timeLeft: 2, minBid: Math.round(o.unit * 0.7), buyoutAmount: o.unit })]; },
    StartCommoditiesPurchase(id, n) { if (restricted('StartCommoditiesPurchase')) return []; num(n, 'quantity'); let left = n, total = 0; for (const o of rows(id)) { if (o.own) continue; const t = Math.min(left, o.n); total += t * o.unit; left -= t; } if (left) { fire(0.2, 'COMMODITY_PRICE_UNAVAILABLE'); return; } ah.quote = [id, n, total]; fire(0.2, 'COMMODITY_PRICE_UPDATED', total / n, total); },
    ConfirmCommoditiesPurchase(id, n) { if (restricted('ConfirmCommoditiesPurchase')) return []; if (!ah.quote || ah.quote[0] !== id || ah.quote[1] !== n) bad('no quote'); w.money -= ah.quote[2]; let left = n; for (const o of rows(id)) { if (o.own) continue; const t = Math.min(left, o.n); o.n -= t; left -= t; } ah.offers = ah.offers.filter((o) => o.n > 0); ah.quote = null; fire(0.3, 'COMMODITY_PURCHASE_SUCCEEDED'); },
    CancelCommoditiesPurchase() { ah.calls.push('CancelCommoditiesPurchase'); ah.quote = null; },
    PlaceBid(a, n) { if (restricted('PlaceBid')) return []; num(n, 'bid'); const o = ah.offers.find((x) => x.a === a); if (!o) { fire(0.2, 'AUCTION_HOUSE_SHOW_ERROR', 4); return; } w.money -= n; if (n === o.unit) { ah.offers = ah.offers.filter((x) => x !== o); fire(0.3, 'AUCTION_HOUSE_PURCHASE_COMPLETED', a); } else { ah.bids.push({ ...o, bid: n }); fire(0.3, 'BID_ADDED', 1); } },
    PostCommodity(l, d, n, u) { if (restricted('PostCommodity')) return []; if (!goods(inBag(loc(l)).id)) bad('not a commodity'); if (ah.confirm === 'late') { fire(0.3, 'AUCTION_HOUSE_SHOW_ERROR', 7); fire(0.4, 'AUCTION_HOUSE_POST_WARNING'); return [false]; } if (ah.confirm) { w.fire('AUCTION_HOUSE_POST_WARNING'); return [true]; } post(l, d, n, u); return [false]; },
    PostItem(l, d, n, b, u) { if (restricted('PostItem')) return []; if (goods(inBag(loc(l)).id)) bad('a commodity'); if (ah.confirm) return [true]; post(l, d, n, u); return [false]; },
    ConfirmPostCommodity(l, d, n, u) { if (restricted('ConfirmPostCommodity')) return []; post(l, d, n, u); }, ConfirmPostItem(l, d, n, b, u) { if (restricted('ConfirmPostItem')) return []; post(l, d, n, u); },
    CalculateCommodityDeposit: (id, d, n) => [Math.max(1, Math.round(by.get(id)[6] * 0.15 * d * num(n, 'n')))], CalculateItemDeposit: (l, d, n) => [Math.max(1, Math.round(by.get(inBag(loc(l)).id)[6] * 0.15 * d * n))],
    GetItemCommodityStatus: (l) => [goods(inBag(loc(l)).id) ? 2 : 1], IsSellItemValid: (l) => [!!inBag(loc(l))], GetAvailablePostCount: (l) => [Object.values(w.bags).flat().filter((x) => x && x.id === inBag(loc(l)).id).reduce((a, x) => a + x.n, 0)],
    GetItemKeyFromItem: (l) => [key(inBag(loc(l)).id)], GetItemKeyInfo(k) { const it = by.get(isKey(k)); return [T({ itemID: it[0], itemName: bytes(it[1]), quality: it[2], iconFileID: icon(it[0]), isCommodity: goods(it[0]) })]; }, MakeItemKey: (id, l, s) => { if (!by.has(id)) bad('MakeItemKey: ' + id); return [key(id, l, s)]; },
    SupportsCopperValues: () => [ah.copper], QueryOwnedAuctions(s) { open('QueryOwnedAuctions'); sortsOk(s); fire(0.2, 'OWNED_AUCTIONS_UPDATED'); }, QueryBids(s, i) { open('QueryBids'); sortsOk(s); sortsOk(i); fire(0.2, 'BIDS_UPDATED'); },
    GetOwnedAuctions: () => [list(ah.owned.map((o) => T({ auctionID: o.a, itemKey: key(o.id), itemLink: link(o.id), status: o.sold ? 1 : 0, quantity: o.n, timeLeftSeconds: 86000, buyoutAmount: ah.totals ? o.unit * o.n : o.unit })))],
    GetBids: () => [list(ah.bids.map((o) => T({ auctionID: o.a, itemKey: key(o.id), itemLink: link(o.id), timeLeft: 2, minBid: o.bid, bidAmount: o.bid, buyoutAmount: o.unit, bidder: 'Player-1-AAAA' })))],
    CanCancelAuction: () => [true], GetCancelCost: () => [0], CancelAuction(a) { if (restricted('CancelAuction')) return []; ah.offers = ah.offers.filter((o) => o.a !== a); ah.owned = ah.owned.filter((o) => o.a !== a); fire(0.2, 'AUCTION_CANCELED', a); },
    GetAuctionItemSubClasses: (c) => [list([...new Set(ITEMS.filter((i) => i[3] === c).map((i) => i[4]))])],
    CloseAuctionHouse() { ah.calls.push('CloseAuctionHouse'); if (ah.open) w.closeAH(); },
  };
  const en = (o) => T(o), sortOrder = en({ Price: 0, Name: 1, Level: 2, Bid: 3, Buyout: 4, TimeRemaining: 5 });
  g({ C_AuctionHouse: T(A), Enum: T({ AuctionHouseSortOrder: sortOrder, AuctionStatus: en({ Active: 0, Sold: 1 }), ItemCommodityStatus: en({ Unknown: 0, Item: 1, Commodity: 2 }), TooltipDataType: en({ Item: 0 }), AuctionHouseFilter: en({ None: 0, UncollectedOnly: 1, UsableOnly: 2, ExactMatch: 5, PoorQuality: 6, CommonQuality: 7, UncommonQuality: 8, RareQuality: 9, EpicQuality: 10, LegendaryQuality: 11 }) }),
    ItemLocation: T({ CreateFromBagAndSlot(s, b, sl) { const t = new Table(); t.bag = [b, sl]; return [t]; } }) });
  // The window of the game
  const gw = region('Frame', UIParent); gw.shown = false; gw.w = 800; gw.h = 540; gw.pts.set('TOPLEFT', ['TOPLEFT', UIParent, 'TOPLEFT', 16, -116]); w.gameWindow = gw;
  const place = () => { const s = gw.scale || 1; R.call(R.index(gw, 'ClearAllPoints', 'game'), [gw], 'game'); R.call(R.index(gw, 'SetPoint', 'game'), [gw, 'TOPLEFT', UIParent, 'TOPLEFT', 20 / s, -116 / s], 'game'); }; // as the game does
  g({ UpdateUIPanelPositions() { place(); return []; } });
  w.openAH = (npc = 'Alliance') => { w.npc = npc; ah.open = true; if (!G.get('AuctionHouseFrame')) { G.set('AuctionHouseFrame', gw); w.fire('ADDON_LOADED', 'Blizzard_AuctionHouseUI'); } gw.shown = true; place(); w.fire('AUCTION_HOUSE_SHOW'); };
  w.closeAH = () => { ah.open = false; gw.shown = false; w.fire('AUCTION_HOUSE_CLOSED'); };

  // Items and bags
  w.bags = { 0: [{ id: 14047, n: 20 }, { id: 14047, n: 20 }, { id: 14047, n: 7 }, { id: 2770, n: 12 }, null, { id: 6660, n: 1 }], 1: [{ id: 929, n: 5 }, { id: 13463, n: 9 }, { id: 9402, n: 1, bound: true }, { id: 12034, n: 1 }, { id: 2589, n: 14 }] };
  const known = (id) => (typeof id === 'string' ? +(/item:(\d+)/.exec(id) || [])[1] : id);
  const SLOT = { 2100: 'INVTYPE_RANGED', 6660: 'INVTYPE_WEAPON', 9402: 'INVTYPE_LEGS', 12034: 'INVTYPE_NECK', 2575: 'INVTYPE_BODY', 10048: 'INVTYPE_LEGS' };
  g({ INVTYPE_RANGED: 'Ranged', INVTYPE_WEAPON: 'One-Hand', INVTYPE_LEGS: 'Legs', INVTYPE_NECK: 'Neck', INVTYPE_BODY: 'Shirt' });
  // Forever Leveling BiS: what gear is worth. w.bis = { id: gain } now, { id: -gain } later
  if (w.o.bis) { w.bis = { 6660: 41.5, 9402: 18.2, 10048: 12.4, 12034: 7.7, 2100: -63 }; w.asked = []; const label = (t, i) => T({ spec: t, label: bytes(t), icon: i }); g({ ForeverLevelingBiS_API: T({ version: 9, UPGRADE_GAIN: 0.05, OnChanged(f) { w.bisChanged = () => R.call(f, [], 'bis'); }, GetSpecLines: () => [list([label('Frost', 1), label('Fire', 2)])],
    GetGain(item, line, o) { w.asked.push(item); const id = known(item), v = w.bis[id], later = !!(o && o.get('later')); if (v === undefined) return [0]; return v < 0 === later ? [Math.abs(v) / line] : [undefined, false]; } }) }); }
  const CLASS = { 0: 'Consumable', 1: 'Container', 2: 'Weapon', 3: 'Gem', 4: 'Armor', 5: 'Reagent', 6: 'Projectile', 7: 'Trade Goods', 9: 'Recipe', 11: 'Quiver', 12: 'Quest', 15: 'Miscellaneous' };
  g({
    C_Item: T({
      GetItemNameByID: (i) => [w.loaded.has(known(i)) ? bytes(by.get(known(i))[1]) : undefined], GetItemIconByID: (i) => [icon(known(i))], GetItemQualityByID: (i) => [w.loaded.has(known(i)) ? by.get(known(i))[2] : undefined],
      RequestLoadItemDataByID(i) { const ok = by.has(i); w.timers.push([w.now + 0.2, () => { if (ok) w.loaded.add(i); w.fire('ITEM_DATA_LOAD_RESULT', i, ok); return []; }]); },
      GetItemInfo(i) { const it = by.get(known(i)); if (!it || !w.loaded.has(it[0])) return []; return [bytes(it[1]), link(it[0]), it[2], { 6660: 38, 9402: 40, 2100: 43, 12034: 36, 10048: 28 }[it[0]] || 30, it[0] === 2100 ? 32 : 24, '', '', it[5], '', icon(it[0]), it[6], it[3], it[4]]; },
      GetItemInfoInstant(i) { const it = by.get(known(i)); return it ? [it[0], CLASS[it[3]], CLASS[it[3]] || '', SLOT[it[0]] || '', icon(it[0]), it[3], it[4]] : []; }, GetItemClassInfo: (c) => [CLASS[c]], GetItemSubClassInfo: (c, s) => ['Type ' + s],
      GetItemCount: (i) => [Object.values(w.bags).flat().filter((x) => x && x.id === i).reduce((a, x) => a + x.n, 0)], DoesItemExist: (l) => [!!inBag(loc(l))], GetItemID: (l) => [inBag(l).id],
    }),
    C_Container: T({ GetContainerNumSlots: (b) => [(w.bags[b] || []).length], GetContainerItemInfo(b, s) { const x = (w.bags[b] || [])[s - 1]; return x ? [T({ itemID: x.id, stackCount: x.n, hyperlink: link(x.id), isBound: !!x.bound, isLocked: false, quality: 1 })] : [undefined]; } }),
    TooltipDataProcessor: T({ AddTooltipPostCall(t, f) { w.tip = (id) => { const tt = G.get('GameTooltip'); tt.lines_ = []; R.call(f, [tt, T({ id })], 'tip'); return tt.lines_.map((x) => String(x)); }; } }),
  });

  // Mail
  w.mail = [];
  g({ GetInboxNumItems: () => [w.mail.length, w.mail.length], GetInboxHeaderInfo: (i) => [1, 1, 'AH', 'Sold', 0, 0, w.mail[i - 1].days - (w.now - w.mail[i - 1].at) / 86400], GetInboxInvoiceInfo(i) { const m = w.mail[i - 1]; return [m.kind || 'seller', m.item, 'Buyer', m.bid, m.bid, m.deposit, m.cut, 0, 0, 0, m.n]; } });

  // Professions
  const RECIPES = [[1, 'Bolt of Linen Cloth', 2996, 1, [[2589, 2]], 3], [2, 'Bolt of Runecloth', 14048, 1, [[14047, 5]], 0], [3, 'Runecloth Bag', 14046, 1, [[14048, 5], [14341, 1]], 1], [4, 'Red Linen Shirt', 2575, 1, [[2996, 2], [2320, 1]], 3], [5, 'Colorful Kilt', 10048, 1, [[14048, 2], [1206, 1]], 2], [6, 'Enchant Bracer', undefined, 1, [[7078, 1]], 1]];
  g({ C_TradeSkillUI: T({ IsTradeSkillReady: () => [true], IsTradeSkillLinked: () => [false], GetBaseProfessionInfo: () => [T({ professionName: 'Tailoring' })], GetAllRecipeIDs: () => [list(RECIPES.map((r) => r[0]))],
    GetRecipeInfo(id) { const r = RECIPES.find((x) => x[0] === id); return [T({ recipeID: id, name: r[1], learned: true, relativeDifficulty: r[5], isDummyRecipe: false, isGatheringRecipe: false })]; },
    GetRecipeSchematic(id) { const r = RECIPES.find((x) => x[0] === id); return [T({ recipeID: id, name: r[1], outputItemID: r[2], quantityMin: r[3], quantityMax: r[3], reagentSlotSchematics: list(r[4].map(([i, n]) => T({ required: true, quantityRequired: n, reagents: list([T({ itemID: i })]) }))) })]; } }) });
  w.merchant = [[2320, 10, 1], [14341, 5000, 1]];
  g({ GetMerchantNumItems: () => [w.merchant.length], GetMerchantItemID: (i) => [w.merchant[i - 1][0]], C_MerchantFrame: T({ GetItemInfo: (i) => [T({ price: w.merchant[i - 1][1], stackCount: w.merchant[i - 1][2], numAvailable: -1, hasExtendedCost: false })] }) });

  // Add-on messages as in WoW Forever: AreOutgoingAddonChatMessagesRestricted is always true, and it means nothing.
  // w.addon collects what is sent; w.full: names of channels that refuse; w.friends / w.bnet: who can be reached directly.
  w.joined = new Map(); w.full = new Set(); w.friends = []; w.bnet = [];
  const sentAt = {}, budget = (p) => { const l = (sentAt[p] = (sentAt[p] || []).filter((t) => w.now - t < 10)); if (l.length >= 10 + 9) { w.throttled = (w.throttled || 0) + 1; return false; } l.push(w.now); return true; }; w.prefixes = new Set();
  const check = (p, text) => { if (!w.prefixes.has(p)) bad('unknown prefix ' + p); if (text.length > 255) bad('message too long: ' + text.length); if (!/^[\x20-\x7e]*$/.test(text)) bad('odd letters in a message'); };
  g({ JoinTemporaryChannel(n) { if (w.noChannels) return; w.joins = (w.joins || 0) + 1; w.joined.set(n, 5 + Math.max(0, ...[...w.joined.values()].map((x) => x - 4))); if (w.full.has(n)) fire(0.3, 'CHAT_MSG_CHANNEL_NOTICE', 'NOT_ALLOWED_IN_CHANNEL', '', '', n, '', '', 0, w.joined.get(n), n); }, LeaveChannelByName(n) { w.joined.delete(n); }, GetChannelName: (n) => [w.joined.get(n) || 0],
    IsInRaid: () => [!!w.raid], BNGetNumFriends: () => [w.bnet.length], BNSendGameData(id, p, text) { check(p, text); w.addon.push([p, text, 'BN', id]); },
    C_FriendList: T({ GetNumFriends: () => [w.friends.length], GetFriendInfoByIndex: (i) => [T({ name: bytes(w.friends[i - 1]), connected: true })] }),
    C_BattleNet: T({ GetFriendAccountInfo: (i) => [T({ gameAccountInfo: T({ isOnline: true, clientProgram: 'WoW', gameAccountID: w.bnet[i - 1] }) })], GetGameAccountInfoByID: (id) => [T({ characterName: 'Friend' + id })] }),
    C_ChatInfo: T({ RegisterAddonMessagePrefix(p) { if (p.length > 16) bad('prefix too long'); w.prefixes.add(p); }, InChatMessagingLockdown: () => [!!w.lockdown], AreOutgoingAddonChatMessagesRestricted: () => [true],
      SendAddonMessage(p, text, type, target) {
        check(p, text); if (w.lockdown) return [11];
        if (type !== 'WHISPER' && !budget(p)) return [3];
        let to; if (type === 'CHANNEL') { to = [...w.joined].find(([, id]) => id === target); if (!to || w.full.has(to[0])) return [7]; to = to[0]; } else if (type === 'WHISPER') to = target; else if (!['GUILD', 'PARTY', 'RAID'].includes(type)) bad('unexpected type ' + type);
        w.addon.push([p, text, type, to]); return [0];
      } }) });
};
module.exports.ITEMS = ITEMS;
