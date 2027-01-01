/* The page and the helpers for the add-on Mastercraft, with a small invented stand-in for it. node --test dev/test/mastercraft.test.js */
'use strict';
const test = require('node:test'), assert = require('node:assert');
const { client, Lua, utf8, bytes } = require('./wow.js'), { R } = Lua;
const lua = (w, c) => R.one(w.lua(bytes('local _, ns = ... ' + c)));
const L = (w, k) => utf8(w.get('L', k));
const press = (w, t) => { const b = w.byText(w.G.get('AuctionKingWindow'), t); assert.ok(b, 'no button ' + t); w.click(b); w.wait(0.6); };
const has = (w, t) => !!w.byText(w.G.get('AuctionKingWindow'), t);

// goals: Lua text of the tracker. The tab hangs on the window of the game and appears with it, the windows are made at the login.
const FAKE = (goals) => `
MastercraftDB = { settings = {}, goals = { ["Player-1-AAAA"] = ${goals}, ["Player-1-BBBB"] = { { id = 118, want = 9 } } } }
MCRAN, MCSCANS = {}, 0
MastercraftFrame = CreateFrame("Frame", "MastercraftFrame", UIParent) MastercraftFrame:SetSize(400, 300) MastercraftFrame:SetPoint("CENTER") MastercraftFrame:Hide()
MastercraftGoals = CreateFrame("Frame", "MastercraftGoals", UIParent) MastercraftGoals:SetSize(200, 200) MastercraftGoals:SetFrameStrata("DIALOG") MastercraftGoals:Hide()
function MastercraftGoals:Place() PLACED = (PLACED or 0) + 1 self:ClearAllPoints() self:SetPoint("RIGHT", UIParent, "RIGHT", -60, 60) end
MastercraftGoals:Place()
SlashCmdList.MASTERCRAFT = function(text) MCRAN[#MCRAN + 1] = text if text == "track" then MastercraftGoals:SetShown(not MastercraftGoals:IsShown()) elseif text ~= "scan" then MastercraftFrame:Show() end end
function MCTAB()
  if TAB then return end
  TAB = CreateFrame("Button", nil, AuctionHouseFrame) TAB.isMastercraft = true TAB:SetText("Mastercraft")
  AuctionHouseFrame.SearchBar = CreateFrame("Frame", nil, AuctionHouseFrame) AuctionHouseFrame.SearchBar.SetSearchText = function(_, t) TYPED = t end
  TAB:SetScript("OnClick", function() if TAB:GetText() == "Mastercraft" then MCSCANS = MCSCANS + 1 TAB:SetText("Lese...") else TAB:SetText("Mastercraft") end end)
end`;
const GOALS = '{ { id = 4306, want = 1008, per = 4, group = "252x Bolt of Silk Cloth" }, { id = 14047, want = 60 }, { id = 14047, want = 10, group = "Bag" }, { id = 2589, want = 5 } }';
const up = (goals = GOALS, before = () => {}) => { const w = client(); w.lua(bytes(FAKE(goals)), 'mastercraft'); before(w); w.start(); w.wait(1); return w; };
const visit = (w) => { w.openAH(); w.lua('MCTAB()'); w.wait(10); return w; };

test('without Mastercraft there is no page and nothing happens', () => { const w = client(); w.start(); w.openAH(); w.wait(8); assert.ok(!has(w, 'Mastercraft')); assert.equal(lua(w, 'return #ns.Mastercraft.Items()'), 0); lua(w, 'ns.Mastercraft.Open("home") ns.Mastercraft.Scan() ns.UI.Open("mastercraft")'); assert.ok(has(w, L(w, 'MC_NEED'))); });
test('the tracker is shown with live prices, a click leads to our offers', () => {
  const w = visit(up()); press(w, 'Mastercraft'); assert.equal(lua(w, 'return ns.UI.page'), 'mastercraft'); assert.ok(has(w, 'Silk Cloth') && has(w, 'Runecloth')); assert.ok(!has(w, 'Minor Healing Potion'), 'only this character');
  assert.equal(lua(w, 'for _, r in ipairs(ns.Mastercraft.Items()) do if r.id == 14047 then return table.concat({ r.want, r.have, r.left, r.cost / r.min }, ":") end end'), '70:47:23:23');
  assert.equal(lua(w, 'for _, r in ipairs(ns.Mastercraft.Items()) do if r.id == 2589 then return r.left end end'), 0); assert.ok(has(w, '47 / 70'));
  lua(w, 'table.insert(MastercraftDB.goals["Player-1-AAAA"], { id = 3820, want = 4 })'); w.wait(1); assert.ok(has(w, 'Stranglekelp'), 'new entries appear on their own');
  press(w, 'Silk Cloth'); assert.equal(lua(w, 'return ns.UI.page'), 'buy'); w.wait(1); assert.ok(w.ah.calls.includes('SendSearchQuery'));
  lua(w, 'ns.UI.Open("mastercraft")'); press(w, L(w, 'SEARCH_ALL')); assert.ok(w.ah.calls.includes('SearchForItemKeys')); w.wait(1); assert.ok(has(w, 'Stranglekelp')); assert.ok(!has(w, 'Linen Cloth'), 'enough of it');
});
test('its scan: started, shown and stopped from here, ours gives way', () => {
  const w = visit(up()); lua(w, 'ns.UI.Open("mastercraft") ns.Scan.Stop() ns.Scan.Quick()'); assert.equal(lua(w, 'return ns.Scan.kind'), 'quick');
  press(w, L(w, 'MC_SCAN')); assert.equal(w.G.get('MCSCANS'), 1); assert.equal(lua(w, 'return ns.Scan.kind'), undefined); assert.ok(has(w, 'Lese...') && has(w, L(w, 'MC_STOP'))); assert.equal(lua(w, 'return ns.AH.Held()'), true);
  w.lua('TAB:SetText("Mastercraft 12/48")'); w.wait(0.2); assert.equal(lua(w, 'return ns.Mastercraft.Progress()'), 0.25); assert.ok(has(w, 'Mastercraft 12/48'));
  const n = w.ah.calls.filter((c) => /Browse/.test(c)).length; w.wait(70); assert.equal(w.ah.calls.filter((c) => /Browse/.test(c)).length, n, 'no pages asked for meanwhile');
  press(w, L(w, 'MC_STOP')); assert.equal(w.G.get('MCSCANS'), 1); w.wait(5); assert.equal(lua(w, 'return ns.Mastercraft.Scanning()'), false); assert.equal(lua(w, 'return ns.AH.Held()'), false);
});
test('a scan that Mastercraft starts on its own stops ours before the first question', () => { const w = visit(up()); lua(w, 'ns.Scan.Stop() ns.Scan.Quick() TAB:SetText("Reading...")'); assert.equal(lua(w, 'return ns.Scan.kind'), undefined); });
test('a scan that hangs does not hold ours for ever', () => { const w = visit(up()); lua(w, 'TAB:SetText("Reading...")'); w.wait(130); assert.equal(lua(w, 'return ns.Mastercraft.Scanning()'), false); assert.equal(lua(w, 'return ns.AH.Held()'), false); });
test('its windows are in front of ours while ours is open, and get their layer back', () => {
  const w = visit(up()), layer = () => w.G.get('MastercraftFrame').strata; lua(w, 'MastercraftFrame:SetFrameStrata("MEDIUM") ns.UI.Open("mastercraft")'); press(w, L(w, 'MC_gold')); assert.equal(lua(w, 'return MCRAN[#MCRAN]'), 'gold'); assert.equal(layer(), 'HIGH'); assert.ok(w.G.get('MastercraftFrame').raised);
  w.combat = true; w.closeAH(); w.wait(1); assert.equal(layer(), 'HIGH', 'not in combat'); w.combat = false; w.wait(1); assert.equal(layer(), 'MEDIUM');
});
test('the tracker sits beside our window and is given back; where the player put it, it stays', () => {
  const w = visit(up()), goals = w.G.get('MastercraftGoals'), win = w.G.get('AuctionKingWindow'), beside = () => [...goals.pts.values()].some((p) => p[1] === win);
  lua(w, 'ns.UI.Open("mastercraft")'); press(w, L(w, 'MC_TRACKER')); w.wait(1); assert.ok(beside()); const r = w.rect(goals); assert.ok(r.r <= 1366 && r.l >= 0, 'on the screen'); w.lua('MastercraftGoals:Place()'); assert.ok(beside(), 'also after it placed itself');
  lua(w, 'ns.UI.ShowGame()'); assert.ok(!beside()); lua(w, 'ns.UI.ShowOurs()'); w.wait(1); assert.ok(beside()); w.closeAH(); w.wait(1); assert.ok(!beside());
  lua(w, 'MastercraftDB.settings.goalsDetached = true'); w.openAH(); w.wait(1); assert.ok(!beside());
});
test('a click on a tracked item searches in our window', () => { const w = visit(up()); w.wait(1); const type = (t) => { w.lua(`AuctionHouseFrame.SearchBar:SetSearchText("${t}")`); w.wait(1); }; lua(w, 'ns.UI.Open("home")'); w.shift = true; type('Runecloth'); assert.equal(lua(w, 'return ns.UI.page'), 'home', 'the game itself writes with shift'); w.shift = false; type(''); assert.equal(lua(w, 'return ns.UI.page'), 'home'); type('Runecloth'); assert.equal(lua(w, 'return ns.UI.page'), 'buy'); assert.equal(utf8(w.ah.query.get('searchString')), 'Runecloth'); });
test('one list for all characters of the faction', () => { const w = up(GOALS, (w) => w.lua('MastercraftDB.settings.sharedGoals = true MastercraftDB.goalsShared = { ["Alliance|x"] = { { id = 118, want = 3 } }, ["Horde|x"] = { { id = 929, want = 3 } } }')); assert.equal(lua(w, 'local l = ns.Mastercraft.Items() return #l .. ":" .. l[1].id'), '1:118'); });
test('a changed or broken Mastercraft causes no error', () => {
  for (const code of ['MastercraftDB = nil', 'MastercraftDB = { goals = 5, settings = "x" }', 'MastercraftDB.goals["Player-1-AAAA"] = { 1, "x", {}, { id = "y" }, { id = 14047, want = "z" }, { id = 999999, want = 2 } }', 'MastercraftGoals = 7 MastercraftFrame = "x"', 'MastercraftGoals.Place = nil', 'MCTAB = function() end', 'SlashCmdList.MASTERCRAFT = function() error("broken") end']) {
    const w = up(GOALS, (w) => w.lua(code)); visit(w); lua(w, 'ns.UI.Open("mastercraft")'); w.wait(1); press(w, L(w, 'MC_SCAN')); press(w, L(w, 'MC_home')); press(w, L(w, 'MC_TRACKER')); w.closeAH(); w.wait(2); lua(w, 'ns.UI.Open("mastercraft")'); w.wait(1);
  }
});
for (const locale of ['enUS', 'deDE', 'frFR', 'esES', 'itIT', 'ptBR', 'ruRU', 'koKR', 'zhCN', 'zhTW']) test(locale + ': all texts of the page fit', () => { const w = client({ locale }); w.lua(bytes(FAKE(GOALS))); w.start(); visit(w); lua(w, 'ns.UI.Open("mastercraft")'); w.wait(1); assert.deepEqual(w.overflow(w.G.get('AuctionKingWindow')), []); });
