-- Gear for sale that would be an upgrade for this character. The verdict comes from the add-on Forever Leveling BiS,
-- through the interface it offers to other add-ons (ForeverLevelingBiS_API). Without it there is no such page.
local _, ns = ...

local U = { epoch = 0 }
ns.Upgrades = U
local P = ns.Prices
local SOON = 5 -- levels ahead for "wearable soon"
local OLD = 2 * 86400

function U.API()
	local a = ForeverLevelingBiS_API
	return type(a) == "table" and (a.version or 1) >= 4 and type(a.GetGain) == "function" and type(a.GetSpecLines) == "function" and a or nil
end

--------------------------------------------------------------------------------
-- Versions of gear ("of the Bear") from the last full scan: house.gear = { at, text }, a line each:
-- item string, name, required level, cheapest price
--------------------------------------------------------------------------------

-- The part of a link that says which version it is, nil for an item without versions
function U.Version(link)
	local body, name = link:match("|H(item:[^|]+)|h%[(.-)%]")
	if not body then return nil end
	local f = {}
	for part in (body .. ":"):gmatch("([^:]*):") do f[#f + 1] = part end
	local suffix = tonumber(f[8]) or 0
	if suffix == 0 and (tonumber(f[14]) or 0) == 0 then return nil end
	if suffix >= 0 then f[9] = "" end
	f[10], f[11] = "", "" -- level and class of who looks
	return (table.concat(f, ":"):gsub(":+$", "")), name
end

function U.Add(found, link, price, level)
	local item, name = U.Version(link)
	if not item then return end
	local v = found[item]
	if not v then found[item] = { name, level or 0, price } elseif price < v[3] then v[3] = price end
end

function U.Store(found)
	local out = {}
	for item, v in pairs(found) do out[#out + 1] = ("%s\t%s\t%d\t%d\n"):format(item, v[1], v[2], v[3]) end
	P.house.gear = { at = ns.Now(), text = table.concat(out) }
	U.stamp = (U.stamp or 0) + 1
	ns.Fire("UPGRADES")
end

-- Everything that can be judged: { id, link (versions only), min, level }
local function candidates()
	local out, has, gear = {}, {}, P.house.gear
	if gear and ns.Now() - gear.at < OLD then
		for item, name, level, price in gear.text:gmatch("([^\t\n]+)\t([^\t\n]*)\t(%d+)\t(%d+)\n") do
			local id = tonumber(item:match("item:(%d+)"))
			local r = id and P.Get(id)
			if id then has[id] = true end
			if r and r.count > 0 then -- newer prices of the item count, too
				out[#out + 1] = { id = id, link = "|cffffffff|H" .. item .. "|h[" .. name .. "]|h|r", min = math.max(r.min, tonumber(price)), level = tonumber(level) }
			end
		end
	end
	for _, id in ipairs(P.Ids()) do if not has[id] then out[#out + 1] = { id = id } end end
	return out
end

--------------------------------------------------------------------------------
-- Judging
--------------------------------------------------------------------------------

local gains = {} -- [line][link or id] = { now, later, epoch }
local memo = {}
local PAUSE = 5 -- seconds between two ratings: prices change all the time while scanning

-- now, later, true if the game still loads something
local function judge(api, c, line, level)
	local what = c.link or c.id
	local known = gains[line][what]
	if known and known[3] == U.epoch then return known[1], known[2] end
	local ok, now, loading = pcall(api.GetGain, what, line)
	local later
	if ok and not loading and not now and (not c.level or c.level > level) then
		ok, later, loading = pcall(api.GetGain, what, line, { later = true })
	end
	if not ok or loading then -- the last verdict stays until there is a new one
		if known then return known[1], known[2], true end
		return nil, nil, true
	end
	gains[line][what] = { now, later, U.epoch }
	return now, later
end

local function byId(a, b)
	if a.id ~= b.id then return a.id < b.id end
	return (a.link or "") < (b.link or "")
end

-- All upgrades of a spec line, and true as long as nothing has been rated. New prices and new gear are worked in
-- in the background, the last rows stay until that is done.
-- { id, link, min, gain, later (true: not wearable yet), level, slot }
function U.Rows(line)
	local api = U.API()
	if not api or not P.house then return {}, false end
	local house = P.key
	local name = line .. ":" .. house
	local m = memo[name] or { rows = {} }
	memo[name] = m
	local level = UnitLevel("player")
	local key = table.concat({ P.version, U.stamp or 0, U.epoch, level }, ":")
	if m.busy or m.key == key then return m.rows, not m.at end
	local wait = m.at and m.at + PAUSE - GetTime() or 0
	if wait > 0 then
		if not m.timer then
			m.timer = true
			C_Timer.After(wait, function() m.timer = nil ns.UI.Refresh() end)
		end
		return m.rows, false
	end
	m.busy = true
	gains[line] = gains[line] or {}
	local list, rows, least, loading = candidates(), {}, api.UPGRADE_GAIN or 0.05, false
	ns.Work(#list, function(i)
		local c = list[i]
		if not c.link then
			local r = P.Get(c.id)
			if not r or r.count == 0 or not ns.IsGear(c.id) then return end
			c.min = r.min
		elseif c.level > level + SOON then return end
		local now, later, open = judge(api, c, line, level)
		loading = loading or open
		local gain = now or later
		if gain and gain >= least then
			c.gain, c.later = gain, now == nil
			c.level = c.level or select(5, C_Item.GetItemInfo(c.id))
			if not c.level then loading = true ns.Item(c.id) end
			if not c.later or c.level and c.level <= level + SOON then
				c.slot = select(4, C_Item.GetItemInfoInstant(c.id)) or ""
				rows[#rows + 1] = c
			end
		end
	end, function()
		table.sort(rows, byId)
		m.key, m.busy, m.rows, m.at, m.loading = key, nil, rows, GetTime(), loading
		ns.UI.Refresh()
	end, function()
		if P.key ~= house then m.busy = nil end
		return P.key == house
	end, 4)
	return m.rows, not m.at
end

-- The best of every slot, the cheaper one if two are equally good
local SAME = { INVTYPE_ROBE = "INVTYPE_CHEST", INVTYPE_2HWEAPON = "INVTYPE_WEAPON", INVTYPE_WEAPONMAINHAND = "INVTYPE_WEAPON", INVTYPE_SHIELD = "INVTYPE_HOLDABLE", INVTYPE_WEAPONOFFHAND = "INVTYPE_HOLDABLE", INVTYPE_RANGEDRIGHT = "INVTYPE_RANGED", INVTYPE_THROWN = "INVTYPE_RANGED" }
function U.Slot(row) return SAME[row.slot] or row.slot end
function U.Best(rows)
	local by, out = {}, {}
	for _, r in ipairs(rows) do
		local s = U.Slot(r)
		local b = by[s]
		if not b or r.gain > b.gain or r.gain == b.gain and r.min < b.min then by[s] = r end
	end
	for _, r in pairs(by) do out[#out + 1] = r end
	table.sort(out, byId)
	return out
end

function U.Start()
	local api = U.API()
	if not api then return end
	-- gear, level, talents or weights changed
	local changed = ns.Soon(1, function()
		U.epoch = U.epoch + 1
		ns.Fire("UPGRADES")
	end)
	if api.OnChanged then api.OnChanged(changed) end
	ns.Listen("ITEMS", function() for _, m in pairs(memo) do if m.loading then m.key = nil end end end)
end
