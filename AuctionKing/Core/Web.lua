-- Takes over the hourly prices of Forever AH (forever-ah.com, data: Blizzard Battle.net API). A list from there counts
-- like a complete scan made at that time, so the newest always wins: an own scan, one of another player, or this list.
--
-- Add-ons cannot reach the internet. The small program in the folder Companion of the project writes the new prices of
-- every hour into the add-ons AuctionKing_Live1, 2, ... They are loaded on demand, one after the other, because the
-- game runs the files of an add-on only once until the next /reload. Whoever has them passes the prices on (Sync).
local _, ns = ...

local Web = {}
ns.Web = Web
local P = ns.Prices
Web.SOURCE = "Forever AH"

-- The numbers Blizzard gives the auction houses, by rule set (game mode of the realm) and faction
local HOUSES = {
	[14] = { A = 110, H = 113, N = 116 }, -- PvP
	[15] = { A = 111, H = 114, N = 117 }, -- normal
	[16] = { A = 119, H = 120, N = 121 }, -- role play
	[18] = { A = 123, H = 124, N = 125 }, -- role play PvP
}

function Web.House()
	local rules, faction = (P.key or ""):match("^%d+%-(%d+)%-(%a)$")
	local h = rules and HOUSES[tonumber(rules)]
	return h and h[faction]
end

-- Line: id:min:market:count:usual:sold:known days,market,count;...   sold: ten times the pieces sold per day
-- min 0: not for sale at the moment.   live = true: from the companion, without days
function Web.Load()
	local id = Web.House()
	local all = ns.db.web and type(AuctionKingData) == "table" and AuctionKingData
	local data = all and id and all[id]
	local house = P.house
	if type(data) ~= "table" or type(data.text) ~= "string" or type(data.at) ~= "number" or data.at > ns.Now() + 300 then return end
	-- The same prices can come again with more history: built says when the file was written.
	local built = tonumber(data.built) or data.at
	if house.built and house.built >= built then return end
	if Web.busy then Web.again = true return end
	Web.busy = house
	local lines = {}
	for line in data.text:gmatch("[^\n]+") do lines[#lines + 1] = line end
	if data.live then all[id] = nil end -- the text is large
	local found = {}
	local usuals, solds = data.live and house.usual or {}, data.live and house.sold or {}
	local function free()
		Web.busy = nil
		if Web.again then Web.again = nil Web.Load() end
	end
	ns.Work(#lines, function(i)
		local item, min, market, count, usual, sold, known, days = lines[i]:match("^(%d+):(%d+):(%d+):(%d+):(%d+):(%d+):(%d+) (.*)$")
		item, min, count = tonumber(item), tonumber(min), tonumber(count)
		if not item then return end
		if min > 0 and count > 0 then found[item] = { min, tonumber(market), count } end
		if tonumber(usual) > 0 then usuals[item] = usual .. ":" .. known end
		if tonumber(sold) > 0 then solds[item] = tonumber(sold) end
		P.Merge(item, days)
	end, function()
		if not next(found) then free() return end
		house.usual, house.sold = usuals, solds
		local newer = data.at > house.at
		local function done()
			house.source, house.web, house.built = Web.SOURCE, math.max(house.web or 0, data.at), built
			P.Changed()
			free()
			if newer and house.at == data.at and P.key == P.HomeKey() then ns.Fire("WEB") end
		end
		if newer then P.PutAll(found, data.at, Web.SOURCE, done) else done() end
	end, function()
		if P.house == house then return true end
		if Web.busy == house then Web.busy = nil end -- another auction house was opened meanwhile
	end)
end

--------------------------------------------------------------------------------
-- New prices while the game runs
--------------------------------------------------------------------------------

local SLOTS, SLOT = 12, "AuctionKing_Live"
local HOUR, DELAY = 3600, 540 -- a new list every hour, some minutes later the companion has written it
-- The lists are not exactly an hour apart, so a look can come a few minutes too early: then again soon. After that
-- the companion is probably not running, and every look costs a slot.
local AGAIN = { 180, 720, 2700 }
local nextTry, misses = 0, 0

local function slot()
	local C = C_AddOns
	if not (C and C.LoadAddOn and C.DoesAddOnExist and C.IsAddOnLoaded) then return end
	for i = 1, SLOTS do
		local name = SLOT .. i
		if C.DoesAddOnExist(name) and not C.IsAddOnLoaded(name) then return name end
	end
end

-- "none": no companion, "off": not wanted, "wait": nothing came yet, "on", "old": it seems not to run. Second value: the time of the last list
function Web.State()
	local C, at = C_AddOns, P.house and P.house.web
	if not ns.db.web then return "off" end
	if not (C and C.DoesAddOnExist and C.DoesAddOnExist(SLOT .. 1)) then return "none" end
	local t = Web.tried
	if t and not t.fresh and (not at or ns.Now() - at > 2 * HOUR) then return at and "old" or "wait", at end
	return at and "on" or "wait", at
end

-- Older than an hour, although the companion or other players could have brought something newer
function Web.Old() return P.house ~= nil and P.house.at > 0 and ns.Now() - P.house.at > HOUR end

-- Is there probably a list that is newer than what I have? One try costs one of the slots.
local function due(now, house)
	local web = house.web
	if not web then return true end
	local hours = math.floor((now - DELAY - web) / HOUR) -- lists made since then
	if hours < 1 then return false end
	-- Now and then also without need: the usual prices and the sales per day only come from there.
	return house.at < web + hours * HOUR or hours >= 6
end
-- test: the player wants to see whether it works
function Web.Look(test)
	if not ns.db.web or InCombatLockdown() or Web.busy or ns.Scan.kind or P.key ~= P.HomeKey() or not Web.House() then return end
	local now, house = ns.Now(), P.house
	if test ~= true and (GetTime() < nextTry or not due(now, house)) then return end
	local name = slot()
	if not name then return end
	local id, before = Web.House(), type(AuctionKingData) == "table" and AuctionKingData[Web.House()] or nil
	local ok, loaded, reason = pcall(C_AddOns.LoadAddOn, name)
	Web.tried = { name = name, at = now, reason = not ok and "error" or not loaded and tostring(reason) or nil }
	local data = type(AuctionKingData) == "table" and AuctionKingData[id]
	if type(data) == "table" and data ~= before then Web.tried.data = data.at end
	if ok and loaded and type(data) == "table" and data ~= before and type(data.at) == "number" and data.at > (house.web or 0) then
		misses, nextTry, Web.tried.fresh = 0, GetTime() + 300, true
		Web.Load()
	else
		misses = misses + 1
		nextTry = GetTime() + (AGAIN[misses] or 4 * HOUR)
	end
end

-- A line for the player if the prices are old, otherwise nil
function Web.Note()
	if Web.Old() then return ns.L.WEB_OLD end
end

-- For questions: /ak data
function Web.Report()
	local C, there, used = C_AddOns, 0, 0
	for i = 1, SLOTS do
		if C.DoesAddOnExist and C.DoesAddOnExist(SLOT .. i) then
			there = there + 1
			if C.IsAddOnLoaded(SLOT .. i) then used = used + 1 end
		end
	end
	ns.Say(("%s: %s (house %s), all prices: %s"):format(Web.SOURCE, ns.Ago(P.house.web), tostring(Web.House()), ns.Ago(P.house.at)))
	if not due(ns.Now(), P.house) then print("  nothing newer to expect yet. /ak data test loads anyway") end
	print(("  live slots: %d, used until the next /reload: %d"):format(there, used))
	local t = Web.tried
	if t then print(("  last try: %s, %s, %s"):format(t.name, ns.Ago(t.at), t.data and "prices from " .. ns.Ago(t.data) or t.reason or "nothing new in it")) end
end

-- Pieces sold per day, nil if unknown
function Web.Sold(id)
	local s = P.house and P.house.sold and P.house.sold[id]
	return s and s / 10
end

function Web.Text(sold) return sold >= 10 and ns.Number(math.floor(sold + 0.5)) or tostring(sold) end

function Web.Start()
	-- The time of another source says nothing about this one.
	for _, h in pairs(ns.db.houses) do if type(h) == "table" and h.source ~= Web.SOURCE then h.web, h.built = nil, nil end end
	Web.Load()
	ns.Listen("SETTING", function(key, value) if key == "web" and value then Web.Load() end end)
	C_Timer.After(6, Web.Look)
	C_Timer.NewTicker(30, Web.Look)
end
