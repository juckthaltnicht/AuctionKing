-- Prices of every auction house (region, rule set, faction). Stored as text, one line per item:
--   items[id] = "cheapest:market:quantity:seen:changed:reference"   (unit prices in copper, times of the server)
--   days[id]  = "day,market,quantity;..."                            (one entry per day, newest last)
local _, ns = ...

local P = { version = 0 }
ns.Prices = P

local house, cache, usual = nil, {}, {}

--------------------------------------------------------------------------------
-- Which auction house
--------------------------------------------------------------------------------

function P.HomeKey(neutral)
	local rules = C_GameRules and C_GameRules.GetCurrentGameModeRecordID and C_GameRules.GetCurrentGameModeRecordID() or 0
	local faction = neutral and "N" or (UnitFactionGroup("player") or "N"):sub(1, 1)
	return ("%d-%d-%s"):format(GetCurrentRegion and GetCurrentRegion() or 0, rules or 0, faction)
end

function P.SetHouse(key)
	if P.key == key then return end
	local h = ns.db.houses[key]
	if type(h) ~= "table" or type(h.items) ~= "table" or type(h.days) ~= "table" then h = { at = 0, by = "", items = {}, days = {} } end
	ns.db.houses[key] = h
	house, P.house, P.key = h, h, key
	cache, usual = {}, {}
	P.Changed()
end

function P.Changed()
	P.version = P.version + 1
	ns.Fire("PRICES")
end

--------------------------------------------------------------------------------
-- Reading
--------------------------------------------------------------------------------

-- { min, market, count, seen, changed, ref } or nil. count 0: none for sale when last seen.
function P.Get(id)
	local r = cache[id]
	if r == nil then
		local s = house and house.items[id]
		r = false
		if s then
			local a, b, c, d, e, f = s:match("^(%d+):(%d+):(%d+):(%d+):(%d+):(%d+)$")
			if a then r = { min = tonumber(a), market = tonumber(b), count = tonumber(c), seen = tonumber(d), changed = tonumber(e), ref = tonumber(f) } end
		end
		cache[id] = r
	end
	return r or nil
end

function P.Seen(r) return math.max(r.seen, house.at) end

-- The history as a list of { day, price, count }
function P.Days(id)
	local out = {}
	for d, p, c in (house and house.days[id] or ""):gmatch("(%d+),(%d+),(%d+)") do
		out[#out + 1] = { day = tonumber(d), price = tonumber(p), count = tonumber(c) }
	end
	return out
end

-- The usual price: the middle one of all days, so a single odd day does not count. Second value: number of days.
function P.Usual(id)
	local u = usual[id]
	if not u then
		local list = {}
		for _, d in ipairs(P.Days(id)) do list[#list + 1] = d.price end
		table.sort(list)
		local n = #list
		local mid = n > 0 and (n % 2 == 1 and list[(n + 1) / 2] or math.floor((list[n / 2] + list[n / 2 + 1]) / 2))
		if not mid then
			local r = P.Get(id)
			mid = r and r.market or false
		end
		-- With few days of its own, an average of the last weeks that came with the prices is better.
		local web = house and house.usual and house.usual[id]
		if web and n < 7 then
			local price, known = web:match("^(%d+):(%d+)$")
			if price then mid, n = tonumber(price), math.max(n, tonumber(known)) end
		end
		u = { mid, n }
		usual[id] = u
	end
	return u[1] or nil, u[2]
end

-- Cheapest price if any is for sale
function P.Min(id)
	local r = P.Get(id)
	return r and r.count > 0 and r.min or nil
end

function P.Each(fn)
	for id in pairs(house and house.items or {}) do
		local r = P.Get(id)
		if r then fn(id, r) end
	end
end

-- The numbers of all known items
function P.Ids()
	local out = {}
	for id in pairs(house and house.items or {}) do out[#out + 1] = id end
	return out
end

function P.CountItems()
	local all, listed = 0, 0
	P.Each(function(_, r) all = all + 1 if r.count > 0 then listed = listed + 1 end end)
	return all, listed
end

--------------------------------------------------------------------------------
-- Writing
--------------------------------------------------------------------------------

local function store(id, r)
	cache[id] = r
	house.items[id] = ("%d:%d:%d:%d:%d:%d"):format(r.min, r.market, r.count, r.seen, r.changed, r.ref)
end

local function history(id, day, price, count)
	local s = house.days[id]
	local last, rest
	if s then rest, last = s:match("^(.-);?([^;]+)$") end
	if last then
		local d, p, c = last:match("^(%d+),(%d+),(%d+)$")
		d = tonumber(d)
		if d and d > day then return end -- older than what is known
		if d == day then
			price, count = math.floor((tonumber(p) + price) / 2 + 0.5), math.max(tonumber(c), count)
			s = rest
		end
	end
	s = (s and s ~= "" and s .. ";" or "") .. ("%d,%d,%d"):format(day, price, count)
	local first = tonumber(s:match("^(%d+)"))
	while first and first <= day - ns.db.history do
		s = s:match("^[^;]*;(.+)$")
		first = s and tonumber(s:match("^(%d+)"))
	end
	house.days[id] = s
	usual[id] = nil
end

-- Adds days that are missing in the history. days: "day,market,quantity;..."
function P.Merge(id, days)
	if days == "" then return end
	local by, list, oldest = {}, {}, ns.Day() - ns.db.history
	for d, rest in days:gmatch("(%d+),(%d+,%d+)") do by[tonumber(d)] = rest end
	for d, rest in (house.days[id] or ""):gmatch("(%d+),(%d+,%d+)") do by[tonumber(d)] = rest end
	for d in pairs(by) do if d > oldest then list[#list + 1] = d end end
	table.sort(list)
	for i, d in ipairs(list) do list[i] = d .. "," .. by[d] end
	house.days[id] = #list > 0 and table.concat(list, ";") or nil
	usual[id] = nil
end

-- One item. count 0 means: none for sale. Older data than what is stored is ignored. Returns true if it was taken.
function P.Put(id, min, market, count, at)
	local r = P.Get(id)
	if r and r.seen > at then return false end
	if count == 0 then
		if not r then return false end
		if r.count > 0 then r.changed = at end
		r.count, r.seen = 0, at
		store(id, r)
		return true
	end
	-- The quick scan knows only the cheapest price: the market price keeps its distance to it.
	market = market or min * (r and math.max(1, math.min(2, r.market / r.min)) or 1)
	min, market, count = math.max(1, math.floor(min)), math.max(1, math.floor(market)), math.floor(count)
	local n = r or { ref = 0, count = 0, changed = at }
	-- Only a real change is worth sending to others: more than one percent, or sold out before.
	if n.count == 0 or math.abs(min - n.ref) > n.ref * 0.01 then n.changed, n.ref = at, min end
	n.min, n.market, n.count, n.seen = min, market, count, at
	store(id, n)
	history(id, ns.Day(at), n.market, count)
	return true
end

-- A complete picture of the house. found[id] = { min, market, count }
-- stored: the prices are in already, only what is sold out is missing
function P.PutAll(found, at, by, done, stored)
	local ids, mine = {}, house
	if not stored then for id in pairs(found) do ids[#ids + 1] = id end end
	for id in pairs(house.items) do if not found[id] then ids[#ids + 1] = id end end
	ns.Work(#ids, function(i)
		local id = ids[i]
		local f = found[id]
		if f then P.Put(id, f[1], f[2], f[3], at) else
			local r = P.Get(id)
			if r and r.count > 0 then P.Put(id, 0, 0, 0, at) end
		end
	end, function()
		if at > house.at then house.at, house.by = at, by end
		P.Changed()
		if done then done() end
	end, function() return house == mine end, 40, true)
end

-- Cheapest price, market price and quantity from { [unit price] = quantity }.
-- The market price is the average of the cheapest fifth, without prices that jump far up.
function P.Summary(levels)
	local list, total = {}, 0
	for price, n in pairs(levels) do
		list[#list + 1] = price
		total = total + n
	end
	table.sort(list)
	local want, sum, n = math.max(1, total * 0.2), 0, 0
	for i, price in ipairs(list) do
		if n >= want or (i > 1 and price > list[i - 1] * 2) then break end
		local take = math.min(levels[price], want - n)
		sum, n = sum + price * take, n + take
	end
	return list[1], sum / n, total
end

function P.DeleteHouse()
	ns.db.houses[P.key] = nil
	local key = P.key
	P.key = nil
	P.SetHouse(key)
end

-- Old entries of items nobody sells any more
function P.Clean()
	local oldest = ns.Day() - ns.db.history
	for id in pairs(house.items) do
		local r = P.Get(id)
		if not r or ns.Day(r.seen) < oldest then house.items[id], house.days[id], cache[id], usual[id] = nil, nil, nil, nil end
	end
	for id in pairs(house.days) do if not house.items[id] then house.days[id] = nil end end
end
