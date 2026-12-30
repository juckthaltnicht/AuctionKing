-- Reads the whole auction house. The game gives the complete list once every 15 minutes per account;
-- in between, and if it stays silent, all pages of an empty search are read instead ("quick scan").
local _, ns = ...

local Scan = {} -- kind: nil, "full" or "quick"; progress 0 to 1; manual: started by the player
ns.Scan = Scan
local A = C_AuctionHouse
local EVERY = 900 + 5

local run -- a table per scan, so late answers of an old one are recognised

-- Another add-on may have asked; the 15 minutes count for all of them.
function Scan.Hook()
	hooksecurefunc(A, "ReplicateItems", function() ns.db.fullAsked = ns.Now() end)
end
function Scan.Wait() return math.max(0, (ns.db.fullAsked or 0) + EVERY - ns.Now()) end

local function status(progress)
	Scan.progress = progress
	ns.Fire("SCAN")
end

local function finish(found, items)
	local at, kind, me, quiet = ns.Now(), Scan.kind, run, Scan.quiet
	Scan.saving = true
	ns.Prices.PutAll(found, at, "", function()
		if run ~= me then return end
		run, Scan.kind, Scan.saving, Scan.manual = nil, nil, nil, nil
		Scan.lastEnd = GetTime()
		status(1)
		if ns.db.scanChat and not quiet then ns.Say((kind == "full" and ns.L.SCAN_DONE or ns.L.SCAN_DONE_QUICK):format(ns.Number(items))) end
		ns.Fire("SCANNED", kind)
		if not quiet or GetTime() - (Scan.told or -999) > 300 then
			Scan.told = GetTime()
			ns.Sync.Announce()
		end
	end)
end

function Scan.Stop(why)
	if not Scan.kind then return end
	local kind = Scan.kind
	run, Scan.kind, Scan.saving, Scan.manual = nil, nil, nil, nil
	Scan.lastEnd = GetTime()
	if kind == "quick" and ns.AH.BrowseMode() == "scan" then ns.AH.EndBrowse() end
	status(0)
	if why then ns.Fire("STATUS", why) end
end

--------------------------------------------------------------------------------
-- Full scan
--------------------------------------------------------------------------------

local function read(me)
	local n = A.GetNumReplicateItems()
	if n == 0 then Scan.Quick() return end
	me.reading = true
	local levels, names, missing, items = {}, ns.db.names, 0, 0
	local wanted, gear, late = ns.Upgrades.API() ~= nil, {}, {} -- links that the game has not loaded yet come late
	local kinds = {}
	local function version(i, id, unit, level)
		local link = A.GetReplicateItemLink(i)
		if link then ns.Upgrades.Add(gear, link, unit, level) return true end
	end
	ns.Work(n, function(i)
		local name, _, count, _, _, level, _, _, _, buyout, _, _, _, _, _, _, id = A.GetReplicateItemInfo(i - 1)
		if not id or id == 0 then
			missing = missing + 1
		else
			local l = levels[id]
			if not l then l = {} levels[id] = l items = items + 1 end
			if name and name ~= "" and not names[id] then names[id] = name end
			if buyout and buyout > 0 and count and count > 0 then
				local unit = math.max(1, math.floor(buyout / count))
				l[unit] = (l[unit] or 0) + count
				if wanted then
					if kinds[id] == nil then kinds[id] = ns.IsGear(id) end
					if kinds[id] and not version(i - 1, id, unit, level) then
						late[#late + 1] = { i - 1, id, unit, level }
						ns.Item(id)
					end
				end
			end
		end
		if i % 5000 == 0 then status(0.1 + 0.7 * i / n) end
	end, function()
		if missing > n * 0.05 then Scan.Quick() return end -- an incomplete answer would make items look sold out
		if wanted then
			local key = ns.Prices.key
			ns.Upgrades.Store(gear)
			if #late > 0 then
				C_Timer.After(5, function()
					if ns.Prices.key ~= key or A.GetNumReplicateItems() ~= n then return end
					ns.Work(#late, function(i)
						local e = late[i]
						if select(17, A.GetReplicateItemInfo(e[1])) == e[2] then version(unpack(e)) end
					end, function() if ns.Prices.key == key then ns.Upgrades.Store(gear) end end)
				end)
			end
		end
		local ids, found = {}, {}
		for id in pairs(levels) do ids[#ids + 1] = id end
		ns.Work(#ids, function(i)
			local min, market, total = ns.Prices.Summary(levels[ids[i]])
			if min then found[ids[i]] = { min, market, total } end
		end, function() status(0.9) finish(found, n) end, function() return run == me end)
	end, function() return run == me end)
end

function Scan.Full(manual)
	if Scan.kind or not ns.AH.open then return end
	Scan.manual = manual
	local wait = Scan.Wait()
	if wait > 0 then Scan.Quick() return end
	local me = { asked = GetTime() }
	run, Scan.kind, Scan.quiet = me, "full", nil
	status(0.02)
	ns.db.fullAsked = ns.Now()
	A.ReplicateItems()
	C_Timer.After(20, function()
		if run == me and not me.reading then
			if me.last then read(me) else Scan.kind = nil Scan.Quick() end
		end
	end)
end
-- The list arrives in parts, with up to a hundred thousand of these events. It is read when nothing new came for a second.
ns.On("REPLICATE_ITEM_LIST_UPDATE", function()
	local me = run
	if Scan.kind ~= "full" or not me or me.reading then return end
	local first = not me.last
	me.last = GetTime()
	if not first then return end
	status(0.08)
	local function look()
		if run ~= me or me.reading then return end
		if GetTime() - me.last >= 1 then read(me) else C_Timer.After(0.25, look) end
	end
	C_Timer.After(1, look)
end)

--------------------------------------------------------------------------------
-- Quick scan
--------------------------------------------------------------------------------

-- quiet: one of the many rounds of the bargain alarm
function Scan.Quick(quiet)
	if not ns.AH.open then Scan.Stop() return end
	local me = { found = {}, items = 0, pages = 0, last = GetTime() }
	run, Scan.kind, Scan.quiet = me, "quick", quiet
	status(0.05)
	ns.AH.Browse("scan", { searchString = "" })
	local function watch()
		if run ~= me or Scan.saving then return end
		if ns.AH.Held() then
			me.last, me.held = GetTime(), (me.held or 0) + 5
			if me.held > 60 then Scan.Stop() return end -- its prices would be old, it starts again later
		else me.held = nil end
		if GetTime() - me.last > 25 then Scan.Stop(ns.L.SCAN_FAILED) return end
		C_Timer.After(5, watch)
	end
	C_Timer.After(5, watch)
end

function Scan.Page(list, full)
	local me = run
	if Scan.kind ~= "quick" or not me or Scan.saving then return end
	me.last, me.pages = GetTime(), me.pages + 1
	for _, r in ipairs(list) do
		if r.itemKey and r.minPrice and r.minPrice > 0 and r.totalQuantity > 0 then
			local id = r.itemKey.itemID
			ns.Watch.See(r.itemKey, r.minPrice, r.totalQuantity, r.containsOwnerItem)
			local f = me.found[id]
			if not f then
				me.items = me.items + 1
				me.found[id] = { r.minPrice, nil, r.totalQuantity }
			else
				f[1] = math.min(f[1], r.minPrice)
				f[3] = f[3] + r.totalQuantity
			end
		end
	end
	status(math.min(0.95, me.pages / (me.pages + 6)))
	if full then
		ns.AH.EndBrowse()
		if me.items == 0 then Scan.Stop(ns.L.SCAN_FAILED) else finish(me.found, me.items) end
	end
end

--------------------------------------------------------------------------------
-- On its own while the auction house is open
--------------------------------------------------------------------------------

function Scan.Auto()
	if not ns.AH.open or Scan.kind or not ns.db.autoScan or ns.AH.checking or ns.AH.Held() then return end
	if Scan.Wait() == 0 then
		if Scan.visit and not ns.db.rescan then return end
		Scan.visit = true
		Scan.Full()
	elseif ns.db.quickScan and ns.Now() - ns.Prices.house.at > ns.db.quickEvery * 60 and GetTime() - (ns.AH.lastSearch or -999) > 60 and GetTime() - (Scan.lastEnd or -999) > 60 then
		if Scan.visitQuick and not ns.db.rescan then return end
		Scan.visitQuick = true
		Scan.Quick()
	end
end
ns.Listen("OPEN", function()
	Scan.visit, Scan.visitQuick, Scan.lastEnd = nil, nil, nil
	C_Timer.After(1.5, Scan.Auto)
end)
ns.Listen("CLOSE", function() Scan.Stop() end)
function Scan.Start()
	Scan.Hook()
	C_Timer.NewTicker(5, Scan.Auto)
end
