-- The bargain alarm: searches the auction house again and again while it is open, and tells about good offers.
-- It only looks. Buying always needs a click of the player.
local _, ns = ...

local Watch = { hits = {}, checked = 0, rounds = 0 } -- on
ns.Watch = Watch
local AH, P = ns.AH, ns.Prices
local PAUSE, WISHES, CALM = 10, 15, 60 -- seconds between two rounds, two looks at the wishes only, and those while the alarm is off

local by, start, nextAt, wished, asked = {}, 0, 0, nil, nil

local function wide() return Watch.on and (ns.db.alarmVendor or ns.db.alarmDust or ns.db.alarmUsual) end
-- Wish prices are looked up now and then even when the alarm is off.
local function active() return Watch.on or AH.open and ns.db.alarmWishes and next(ns.db.wishes) ~= nil end
local function later() return GetTime() + (Watch.on and WISHES or CALM) end

-- Why an offer is good: reason, what it is worth, profit for one piece. plain: not a version of gear with a suffix
function Watch.Judge(id, plain, min, count)
	local db = ns.db
	local wish = db.wishes[id]
	if wish and min <= wish then return "wish", wish, wish - min end
	local why, value, profit
	local function try(reason, worth, pieces)
		local gain = worth and worth - min
		if gain and gain > 0 and gain * pieces >= db.alarmProfit and (not profit or gain > profit) then why, value, profit = reason, worth, gain end
	end
	if db.alarmVendor then try("vendor", db.sell[id], count) end
	if db.alarmDust then try("dust", ns.Dust(id), 1) end
	if db.alarmUsual and plain then
		local usual, days = P.Usual(id)
		if usual and days >= 3 and min <= usual * db.alarmPercent / 100 then try("usual", usual * (1 - db.cut / 100), 1) end
	end
	return why, value, profit
end

local changed = ns.Soon(0.2, function()
	Watch.hits = {}
	for _, h in pairs(by) do Watch.hits[#Watch.hits + 1] = h end
	table.sort(Watch.hits, function(a, b) if a.at ~= b.at then return a.at > b.at end return a.name < b.name end)
	ns.Fire("WATCH")
end)

local best, quiet
local tell = ns.Soon(0.3, function()
	local h = best
	best = nil
	if not h or not active() or not by[h.name] then return end
	if ns.db.alarmSound and GetTime() > (quiet or 0) then
		quiet = GetTime() + 3
		PlaySound(SOUNDKIT and SOUNDKIT.ALARM_CLOCK_WARNING_3 or 3081, "Master")
	end
	if ns.db.alarmPopup then ns.UI.Toast(h) end
end)
local function alert(h)
	if not best or h.why == "wish" and best.why ~= "wish" or h.why == best.why and h.profit > best.profit then best = h end
	tell()
end

local function mine(id, min)
	for _, a in ipairs(AH.owned) do if a.id == id and a.unit and math.floor(a.unit) == min then return true end end
end

-- One line of the search results
function Watch.See(key, min, count, own)
	if not active() or not min or min <= 0 or count <= 0 then return end
	Watch.checked = Watch.checked + 1
	local id, suffix = key.itemID, key.itemSuffix or 0
	local name = id .. ":" .. (key.itemLevel or 0) .. ":" .. suffix
	local h = by[name]
	local why, value, profit
	if not (own and mine(id, min)) then why, value, profit = Watch.Judge(id, suffix == 0, min, count) end
	if not Watch.on and why ~= "wish" then why = nil end
	if not why then
		if h then by[name] = nil changed() end
		return
	end
	local new = not h or min < h.min * 0.99
	if not h then h = { name = name, id = id, key = key } by[name] = h end
	if new then h.at = ns.Now() end
	h.min, h.count, h.why, h.value, h.profit, h.seen = min, count, why, value, profit, GetTime()
	-- The first round only shows what is there already.
	if new and (why == "wish" or Watch.rounds > 0) then alert(h) end
	changed()
end

local function clean(gone)
	for name, h in pairs(by) do if gone(h) then by[name] = nil end end
	changed()
end

-- The wishes were looked up: list of all their results
function Watch.Answered()
	local from = asked
	if not from then return end
	asked = nil
	clean(function(h) return h.why == "wish" and h.seen < from end)
	if not wide() then nextAt, wished = later(), nil end
end

ns.Listen("SCANNED", function(kind)
	if not Watch.on or kind ~= "quick" or start == 0 then return end
	local from = start
	clean(function(h) return h.seen < from end)
	Watch.rounds = Watch.rounds + 1
	if Watch.rounds == 1 then for _, h in pairs(by) do if h.why ~= "wish" then alert(h) end end end
	nextAt, wished, start = GetTime() + PAUSE, nil, 0
end)

local function wishes()
	local ids = {}
	for id in pairs(ns.db.wishes) do ids[#ids + 1] = id end
	table.sort(ids)
	return ids
end

-- Whether it waits because the player is using the auction house
function Watch.Waiting() return AH.Held() or AH.checking or GetTime() - (AH.lastSearch or -999) < 30 or ns.UI.gameWindow end

local function tick()
	if not AH.open or not active() then return end
	if asked and GetTime() - asked > 12 then
		asked = nil
		if AH.BrowseMode() == "watch" then AH.EndBrowse() end
	end
	if ns.Scan.kind or asked or Watch.Waiting() or GetTime() < nextAt then return end
	if not Watch.on and ns.UI.page == "buy" and #AH.results > 0 and not AH.full then return end -- the player still pages through a list
	local ids = wishes()
	if #ids > 0 and not wished then
		wished, asked = true, GetTime()
		if #ids > 100 then -- the game takes 100 at once
			local from = (Watch.turn or 0) % #ids
			Watch.turn = from + 100
			local part = {}
			for i = 1, 100 do part[i] = ids[(from + i - 1) % #ids + 1] end
			ids = part
		end
		AH.WatchItems(ids)
	elseif wide() then
		start, nextAt = GetTime(), GetTime() + PAUSE
		ns.Scan.Quick(true)
	else nextAt, wished = later(), nil end
end

function Watch.Set(on)
	if on and not AH.open then on = false end
	if (Watch.on or false) == on and AH.open then return end
	Watch.on, Watch.checked, Watch.rounds = on, 0, 0
	by, start, nextAt, wished, asked, best = {}, 0, 0, nil, nil, nil
	if not on then
		if AH.BrowseMode() == "watch" then AH.EndBrowse() end
		if ns.Scan.kind == "quick" and ns.Scan.quiet then ns.Scan.Stop() end
	end
	changed()
end

-- price: nil removes the wish
function Watch.Wish(id, price)
	ns.db.wishes[id] = price and price > 0 and math.floor(price) or nil
	clean(function(h) return h.id == id end)
	wished, nextAt = nil, math.min(nextAt, GetTime() + 2)
end

-- After buying, or when the settings changed, some hits are none any more.
local function again()
	if not active() then return end
	clean(function(h)
		local r = not ns.IsGear(h.id) and P.Get(h.id)
		if not r then return false end
		if r.count == 0 then return true end
		if r.min ~= h.min and P.Seen(r) >= h.at then h.min, h.count = r.min, r.count end
		h.why, h.value, h.profit = Watch.Judge(h.id, true, h.min, h.count)
		return h.why == nil or not Watch.on and h.why ~= "wish"
	end)
end
ns.Listen("PRICES", ns.Soon(1, again))
ns.Listen("SETTING", function(key) if key:match("^alarm") then again() end end)
ns.Listen("OPEN", function() if ns.db.alarmAuto then Watch.Set(true) end end)
ns.Listen("CLOSE", function() Watch.Set(false) end)
function Watch.Start() C_Timer.NewTicker(1, tick) end
