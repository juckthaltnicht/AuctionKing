-- The looks of the window: colours and a background picture (Media\theme-<id>). UI\Widgets.lua puts them on.
-- violet: the second colour of a theme, for soft light and lines that are not the main thing.
-- art: how strong the picture is.
local _, ns = ...

ns.THEMES = {
	{ id = "royal", art = 0.75, bg = "0d0d16", deep = "08080f", panel = "191928", card = "2a2a40", hover = "3f3f5c", line = "414160", text = "f2f2fa", muted = "9e9fbe", accent = "f5b83d", violet = "987efc" },
	{ id = "emerald", art = 0.6, bg = "08120e", deep = "050c09", panel = "10211a", card = "1b3329", hover = "2a4d3e", line = "2b4d3f", text = "eef8f2", muted = "93b3a4", accent = "5fe3a1", violet = "4fc3d9", good = "a5e65c" },
	{ id = "ember", art = 0.75, bg = "120c0a", deep = "0b0706", panel = "221713", card = "38251e", hover = "55382c", line = "563a2e", text = "faf2ec", muted = "bda192", accent = "ff8a3a", violet = "ffc061", danger = "ff5a76" },
	{ id = "frost", art = 0.6, bg = "0a1119", deep = "060b11", panel = "132130", card = "20364b", hover = "30506d", line = "31506b", text = "f0f7fd", muted = "94b0c8", accent = "6fd0ff", violet = "b9a4ff" },
	{ id = "arcane", art = 0.55, bg = "120a18", deep = "0b0610", panel = "22142d", card = "372048", hover = "53316b", line = "54346b", text = "f8f0fc", muted = "b59cc4", accent = "e07bff", violet = "5fc8ff" },
	{ id = "lion", art = 0.6, bg = "080f20", deep = "050a16", panel = "111e3a", card = "1c3059", hover = "2b4680", line = "2e4a80", text = "eff4ff", muted = "94a8d0", accent = "ffd166", violet = "5b9dff" },
	{ id = "warband", art = 0.5, bg = "140909", deep = "0c0505", panel = "261212", card = "3d1d1d", hover = "5a2c2b", line = "5c2f2d", text = "faefec", muted = "c09c97", accent = "ff6a55", violet = "d9a35b", danger = "ff9d3f" },
	{ id = "tavern", art = 0.7, bg = "14100b", deep = "0c0906", panel = "261e14", card = "3c2f1f", hover = "59462e", line = "5b4830", text = "faf4e8", muted = "bfae91", accent = "e9b872", violet = "8fbf6a" },
}
local SAME = { danger = "ff636d", good = "5fe08b", gold = "f2c14e" }
for _, t in ipairs(ns.THEMES) do
	ns.THEMES[t.id] = t
	for key, hex in pairs(SAME) do t[key] = t[key] or hex end
end

function ns.Theme() return ns.THEMES[ns.db.theme] or ns.THEMES[1] end
-- The main colour as six digits: chosen by the player, else the one of the theme
function ns.Accent() return ns.db.accent ~= "" and ns.db.accent or ns.Theme().accent end
function ns.ThemePicture(id) return "Interface\\AddOns\\AuctionKing\\Media\\theme-" .. id end
