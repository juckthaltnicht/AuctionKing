-- All settings with their defaults. The settings page is built from ns.SettingsPage.
local _, ns = ...

ns.DEFAULTS = {
	replace = true, scale = 100, opacity = 100, minimap = true, minimapAngle = 200, theme = "royal", accent = "", animations = true, coinIcons = false, sound = true, startPage = "home", keepPage = false,
	autoScan = true, quickScan = true, quickEvery = 15, rescan = true, speed = 2, scanChat = true,
	web = true,
	sync = "all", syncFriends = true, syncSend = true, syncReceive = true, syncCombat = false, syncChat = false, syncGuard = true,
	tip = true, tipMin = true, tipUsual = true, tipCount = true, tipSold = true, tipVendor = false, tipCraft = true, tipDust = true, tipAge = true, tipStack = true,
	undercut = "copper", undercutPercent = 1, undercutCopper = 1, matchGoods = true, duration = 2, fallback = 110, floorVendor = true, nextItem = true, hideAll = false, fullStack = true, confirmPost = false, warnLow = 50, warnSellVendor = true, warnSellDust = true,
	confirmBuy = true, warnHigh = 150, warnBuyVendor = true,
	dealPercent = 70, dealProfit = 500, dealCount = 1, dealVendor = true,
	alarmAuto = false, alarmWishes = true, alarmVendor = true, alarmDust = true, alarmUsual = true, alarmPercent = 50, alarmProfit = 1000, alarmSound = true, alarmPopup = true,
	history = 30,
	matsCraft = true, cut = 5,
	ledger = true, ledgerDays = 180,
}

ns.ACCENTS = { "", "f5b83d", "40dcaa", "b07dff", "5aa9ff", "ff8a4c", "ff6b8f", "e4e8f0" }

-- { kind, key, ... }: header; themes; toggle; slider low high; menu { value, text key }; accent; button action
ns.SettingsPage = {
	{ "header", "GENERAL" },
	{ "toggle", "replace", desc = true },
	{ "menu", "startPage", { "home", "buy", "sell", "mine", "market", "craft", "lists", "ledger" }, "PAGE_" },
	{ "toggle", "keepPage" },
	{ "slider", "scale", 60, 140 },
	{ "slider", "opacity", 40, 100 },
	{ "themes", "theme" },
	{ "accent", "accent" },
	{ "toggle", "animations" },
	{ "toggle", "coinIcons" },
	{ "toggle", "sound" },
	{ "toggle", "minimap" },
	{ "header", "SCANNING" },
	{ "toggle", "autoScan", desc = true },
	{ "toggle", "rescan" },
	{ "toggle", "quickScan", desc = true },
	{ "slider", "quickEvery", 2, 60, show = "quickScan" },
	{ "menu", "speed", { 1, 2, 3 }, "SPEED_" },
	{ "toggle", "scanChat" },
	{ "toggle", "web", desc = true },
	{ "hourly", "hourly", show = "web" },
	{ "header", "SYNC" },
	{ "menu", "sync", { "all", "guild", "off" }, "SYNC_" },
	{ "toggle", "syncFriends", desc = true, show = "sync=all" },
	{ "toggle", "syncSend", desc = true, show = "sync" },
	{ "toggle", "syncReceive", show = "sync" },
	{ "toggle", "syncGuard", desc = true, show = "sync" },
	{ "toggle", "syncCombat", show = "sync" },
	{ "toggle", "syncChat", show = "sync" },
	{ "header", "TOOLTIPS" },
	{ "toggle", "tip" },
	{ "toggle", "tipMin", show = "tip" },
	{ "toggle", "tipUsual", show = "tip" },
	{ "toggle", "tipCount", show = "tip" },
	{ "toggle", "tipSold", show = "tip" },
	{ "toggle", "tipStack", show = "tip" },
	{ "toggle", "tipVendor", show = "tip" },
	{ "toggle", "tipCraft", show = "tip" },
	{ "toggle", "tipDust", show = "tip" },
	{ "toggle", "tipAge", show = "tip" },
	{ "header", "SELLING" },
	{ "menu", "undercut", { "copper", "percent", "match" }, "UNDERCUT_" },
	{ "slider", "undercutCopper", 1, 500, show = "undercut=copper" },
	{ "slider", "undercutPercent", 1, 30, show = "undercut=percent" },
	{ "toggle", "matchGoods", desc = true },
	{ "menu", "duration", { 1, 2, 3 }, "DURATION_" },
	{ "slider", "fallback", 50, 300, desc = true },
	{ "toggle", "floorVendor" },
	{ "toggle", "warnSellVendor", desc = true },
	{ "toggle", "warnSellDust", desc = true },
	{ "slider", "warnLow", 0, 95 },
	{ "toggle", "fullStack" },
	{ "toggle", "nextItem" },
	{ "toggle", "hideAll" },
	{ "toggle", "confirmPost" },
	{ "header", "BUYING" },
	{ "toggle", "confirmBuy", desc = true },
	{ "toggle", "warnBuyVendor", desc = true },
	{ "slider", "warnHigh", 100, 500 },
	{ "header", "DEALS" },
	{ "slider", "dealPercent", 10, 95 },
	{ "slider", "dealProfit", 0, 10000, step = 100, money = true },
	{ "slider", "dealCount", 1, 50 },
	{ "toggle", "dealVendor" },
	{ "header", "ALARM" },
	{ "toggle", "alarmWishes", desc = true },
	{ "toggle", "alarmAuto" },
	{ "toggle", "alarmVendor" },
	{ "toggle", "alarmDust" },
	{ "toggle", "alarmUsual" },
	{ "slider", "alarmPercent", 10, 95, show = "alarmUsual" },
	{ "slider", "alarmProfit", 0, 50000, step = 100, money = true },
	{ "toggle", "alarmSound" },
	{ "toggle", "alarmPopup" },
	{ "header", "CRAFTING" },
	{ "toggle", "matsCraft", desc = true },
	{ "slider", "cut", 0, 20 },
	{ "header", "DATA" },
	{ "slider", "history", 7, 90 },
	{ "toggle", "ledger" },
	{ "slider", "ledgerDays", 7, 730, show = "ledger" },
}

local function check(key, value)
	local d = ns.DEFAULTS[key]
	if type(value) ~= type(d) or value ~= value then return false end
	for _, s in ipairs(ns.SettingsPage) do
		if s[2] == key then
			if s[1] == "slider" then return value >= s[3] and value <= s[4] end
			if s[1] == "menu" then
				for _, v in ipairs(s[3]) do if v == value then return true end end
				return false
			end
			if s[1] == "accent" then return value == "" or value:match("^%x%x%x%x%x%x$") ~= nil end -- empty: the one of the theme
			if s[1] == "themes" then return ns.THEMES[value] ~= nil end
		end
	end
	return true
end

function ns.LoadSettings()
	ns.firstRun = type(AuctionKingDB) ~= "table"
	if ns.firstRun then AuctionKingDB = {} end
	local db = AuctionKingDB
	ns.db = db
	if not db.calm then -- before 1.3.3 it scanned every 5 minutes
		if db.quickEvery == 5 then db.quickEvery = nil end
		db.calm = true
	end
	if not db.theme and db.accent == "f5b83d" then db.accent = nil end -- the default before there were themes
	for key, value in pairs(ns.DEFAULTS) do if not check(key, db[key]) then db[key] = value end end
	for _, key in ipairs({ "houses", "names", "lists", "money", "vendor", "recipes", "sell", "levels", "wishes", "hidden", "trace", "scans" }) do if type(db[key]) ~= "table" then db[key] = {} end end
	if db.locale ~= GetLocale() then db.names, db.locale = {}, GetLocale() end -- names are stored in the language of the game
end

function ns.Set(key, value)
	ns.db[key] = value
	ns.Fire("SETTING", key, value)
end

function ns.ResetSettings()
	for key, value in pairs(ns.DEFAULTS) do ns.Set(key, value) end
end
