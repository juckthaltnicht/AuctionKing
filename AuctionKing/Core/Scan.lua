-- Reads the whole auction house. The game gives the complete list once every 15 minutes per account;
-- in between, and if it stays silent, all pages of an empty search are read instead ("quick scan"). The complete list
-- has 360 000 rows in WoW Forever and is there after a few seconds. The pages take minutes, because the game answers
-- only about 1.5 questions per second. So the complete list always goes first.
local _, ns = ...

local Scan = {} -- kind: nil, "full" or "quick"; progress 0 to 1; manual: started by the player
ns.Scan = Scan
local A = C_AuctionHouse
local EVERY = 900 + 5

-- What became of each scan, kept in the saved variables to find out why one was slow
local function note(...) ns.Note(ns.db.scans, ...) end

local run -- a table per scan, so late answers of an old one are recognised

-- Another add-on may have asked; the 15 minutes count for all of them.
function Scan.Hook()
	hooksecurefunc(A, "ReplicateItems", function()
		if not Scan.asking then note("full list asked by another add-on, last one", ns.Now() - (ns.db.fullAsked or 0), "s ago") end
		ns.db.fullAsked = ns.Now()
		if Scan.asking or not ns.AH.open or Scan.kind == "full" then return end
		-- Another add-on asked: its answer is read here, too.
		if Scan.kind then Scan.Stop() end
		Scan.Await({ asked = GetTime(), foreign = true })
	end)
end
function Scan.Wait() return math.max(0, (ns.db.fullAsked or 0) + EVERY - ns.Now()) end

local function status(progress)
	Scan.progress = progress
	ns.Fire("SCAN")
end

local function finish(found, items)
	local kind, me, quiet = Scan.kind, run, Scan.quiet
	local at, before = me.at or ns.Now(), ns.Prices.house.at
	Scan.saving = true
	ns.Prices.PutAll(found, at, "", function()
		if run ~= me then return end
		if not quiet then note(kind, "scan done,", items, "rows or items,", me.asked and ("%.1f"):format(GetTime() - me.asked) or "?", "s") end
		run, Scan.kind, Scan.saving, Scan.manual = nil, nil, nil, nil
		Scan.lastEnd = GetTime()
		status(1)
		if ns.db.scanChat and not quiet then ns.Say((kind == "full" and ns.L.SCAN_DONE or ns.L.SCAN_DONE_QUICK):format(ns.Number(items))) end
		ns.Fire("SCANNED", kind)
		if not quiet or GetTime() - (Scan.told or -999) > 300 then
			Scan.told = GetTime()
			ns.Sync.Push(before)
		end
	end, kind == "quick")
end

function Scan.Stop(why)
	if not Scan.kind then return end
	local kind = Scan.kind
	if not Scan.quiet then note(kind, "scan stopped after", run and run.asked and ("%.1f"):format(GetTime() - run.asked) or "?", "s,", run and run.reading and "while reading" or "before reading,", why or "") end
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
	if n == 0 then note("full list empty") Scan.Quick() return end
	me.reading = true
	local began = GetTime()
	local levels, names, missing, items, unnamed = {}, ns.db.names, 0, 0, {}
	local wanted, gear, late = ns.Upgrades.API() ~= nil, {}, {} -- links that the game has not loaded yet come late
	local rows, house = {}, ns.Prices.key -- the gear in the list
	local kinds = {}
	-- The versions of gear take the longest and only help the page for upgrades: after the prices, in the background.
	local function valid() return ns.Prices.key == house and A.GetNumReplicateItems() == n end
	local function version(i)
		local _, _, count, _, _, level, _, _, _, buyout, _, _, _, _, _, _, id = A.GetReplicateItemInfo(i)
		if not id or not buyout or not count or buyout <= 0 or count <= 0 then return end
		local link = A.GetReplicateItemLink(i)
		if link then ns.Upgrades.Add(gear, link, math.max(1, math.floor(buyout / count)), level) return end
		late[#late + 1] = i
		ns.Item(id)
	end
	local function versions()
		-- The game loads many names only after the list.
		C_Timer.After(5, function()
			if not valid() then return end
			ns.Work(#unnamed, function(i)
				local name, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, id = A.GetReplicateItemInfo(unnamed[i])
				if id and name and name ~= "" then names[id] = name end
			end, function() end, valid)
		end)
		if not wanted or not valid() then return end
		ns.Work(#rows, function(i) version(rows[i]) end, function()
			ns.Upgrades.Store(gear)
			if #late == 0 then return end
			C_Timer.After(5, function()
				local again = late
				late = {}
				if valid() then ns.Work(#again, function(i) version(again[i]) end, function() ns.Upgrades.Store(gear) end, valid) end
			end)
		end, valid)
	end
	ns.Work(n, function(i)
		local name, _, count, _, _, _, _, _, _, buyout, _, _, _, _, _, _, id = A.GetReplicateItemInfo(i - 1)
		if not id or id == 0 then
			missing = missing + 1
		else
			local l = levels[id]
			if not l then
				l = {}
				levels[id] = l
				items = items + 1
				if not names[id] then
					if name and name ~= "" then names[id] = name else unnamed[#unnamed + 1] = i - 1 end
				end
			end
			if buyout and buyout > 0 and count and count > 0 then
				local unit = math.max(1, math.floor(buyout / count))
				l[unit] = (l[unit] or 0) + count
				if wanted then
					if kinds[id] == nil then kinds[id] = ns.IsGear(id) end
					if kinds[id] then rows[#rows + 1] = i - 1 end
				end
			end
		end
		if i % 5000 == 0 then status(0.1 + 0.7 * i / n) end
	end, function()
		if missing > n * 0.05 then note("full list incomplete:", missing, "of", n, "rows missing") end
		if missing > n * 0.05 then -- an incomplete answer would make items look sold out
			if me.settled then Scan.Quick() return end
			me.reading = nil -- the rest is still coming
			Scan.Settle(me)
			return
		end
		note("full list read:", n, "rows,", missing, "missing, answer after", ("%.1f"):format(me.first - me.asked), "s, read in", ("%.1f"):format(GetTime() - began), "s")
		local ids, found = {}, {}
		for id in pairs(levels) do ids[#ids + 1] = id end
		ns.Work(#ids, function(i)
			local min, market, total = ns.Prices.Summary(levels[ids[i]])
			if min then found[ids[i]] = { min, market, total } end
		end, function() status(0.9) finish(found, n) versions() end, function() return run == me end, 40, true)
	end, function() return run == me end, 100, true)
end

function Scan.Full(manual)
	if Scan.kind or not ns.AH.open then return end
	Scan.manual = manual
	local wait = Scan.Wait()
	if wait > 0 then
		if manual then note("full list not before", wait, "s, quick scan instead") end
		Scan.Quick()
		return
	end
	note("full list asked")
	Scan.Await({ asked = GetTime() })
	ns.db.fullAsked = ns.Now()
	Scan.asking = true
	A.ReplicateItems()
	Scan.asking = nil
end
function Scan.Await(me)
	run, Scan.kind, Scan.quiet = me, "full", nil
	status(0.02)
	C_Timer.After(20, function()
		if run == me and not me.reading then
			me.settled = true
			if not me.last then note("no answer to the full list in 20 s") end
			if me.last then read(me) elseif me.foreign then Scan.Stop() else Scan.kind = nil Scan.Quick() end
		end
	end)
end
-- Prices and quantities are there with the first of these events. Up to a hundred thousand more follow while the game
-- loads names and links; nobody has to wait for them. Only if rows are missing, it is read again when nothing new came
-- for a second.
ns.On("REPLICATE_ITEM_LIST_UPDATE", function()
	local me = run
	if Scan.kind ~= "full" or not me then return end
	me.last = GetTime()
	if me.first then return end
	me.first = me.last
	status(0.08)
	C_Timer.After(0.2, function() if run == me and not me.reading then read(me) end end)
end)
function Scan.Settle(me)
	local function look()
		if run ~= me or me.reading then return end
		if GetTime() - me.last >= 1 then me.settled = true read(me) else C_Timer.After(0.25, look) end
	end
	C_Timer.After(1, look)
end

--------------------------------------------------------------------------------
-- Quick scan
--------------------------------------------------------------------------------

-- quiet: one of the many rounds of the bargain alarm
function Scan.Quick(quiet)
	if not ns.AH.open then Scan.Stop() return end
	local me = { found = {}, items = 0, pages = 0, last = GetTime(), asked = GetTime(), at = ns.Now() }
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
	local new = {}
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
			new[id] = me.found[id]
		end
	end
	-- Every page counts at once, nobody has to wait for the end.
	for id, f in pairs(new) do ns.Prices.Put(id, f[1], nil, f[3], me.at) end
	ns.Prices.Changed()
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
	C_Timer.After(0.3, Scan.Auto)
end)
ns.Listen("CLOSE", function() Scan.Stop() end)
function Scan.Start()
	Scan.Hook()
	C_Timer.NewTicker(5, Scan.Auto)
end
