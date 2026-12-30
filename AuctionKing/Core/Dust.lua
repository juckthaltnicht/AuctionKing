-- What weapons and armour bring when they are disenchanted, on average.
local _, ns = ...
local P = ns.Prices

-- One line per five item levels, from 1-15, 16-20 to 61-65:
-- dust, from, to; essence, from, to; shard, its chance from armour and from weapons in percent
local BANDS = {
	{ 10940, 1, 2, 10938, 1, 2, 10978, 0, 0 },
	{ 10940, 2, 3, 10939, 1, 2, 10978, 5, 5 },
	{ 10940, 4, 6, 10998, 1, 2, 10978, 10, 10 },
	{ 11083, 1, 2, 11082, 1, 2, 11084, 5, 5 },
	{ 11083, 2, 5, 11134, 1, 2, 11138, 5, 5 },
	{ 11137, 1, 2, 11135, 1, 2, 11139, 5, 5 },
	{ 11137, 2, 5, 11174, 1, 2, 11177, 5, 5 },
	{ 11176, 1, 2, 11175, 1, 2, 11178, 5, 5 },
	{ 11176, 2, 5, 16202, 1, 2, 14343, 5, 3 },
	{ 16204, 1, 2, 16203, 1, 2, 14344, 5, 3 },
	{ 16204, 2, 5, 16203, 2, 3, 14344, 5, 3 },
}
local CRYSTAL = 20725

-- Item level and quality are only known for items the game has loaded, so they are kept.
local function facts(id)
	local known = ns.db.levels[id]
	if not known then
		local _, _, quality, level = C_Item.GetItemInfo(id)
		if not quality or not level then return nil end
		known = level * 10 + quality
		ns.db.levels[id] = known
	end
	return math.floor(known / 10), known % 10
end

-- A careful price: what it costs now or usually, whichever is lower, without the share of the auction house
local function worth(id)
	local min, usual = P.Min(id), P.Usual(id)
	local price = min and usual and math.min(min, usual) or min or usual
	return price and price * (1 - ns.db.cut / 100)
end

-- What can come out: { { id, chance, pieces on average }, ... }, nil if it cannot be disenchanted
function ns.DustParts(id)
	local _, _, _, slot, _, class = C_Item.GetItemInfoInstant(id)
	if class ~= 2 and class ~= 4 or slot == "INVTYPE_BODY" or slot == "INVTYPE_TABARD" then return nil end
	local level, quality = facts(id)
	if not level or quality < 2 or quality > 4 or level < 5 then return nil end
	local band = level <= 15 and 1 or math.ceil((level - 15) / 5) + 1
	local b = BANDS[band]
	if not b then return nil end
	if quality == 4 then
		if level < 40 then return nil end
		if level > 55 then return { { CRYSTAL, 1, 1 } } end
		return { { b[7], 1, 3 } }
	end
	if quality == 3 then
		if band < 10 then return { { b[7], 1, 1 } } end
		return { { b[7], 0.995, 1 }, { CRYSTAL, 0.005, 1 } }
	end
	local armor = class == 4
	local shard = (armor and b[8] or b[9]) / 100
	local rare = band == 3 and 0.15 or 0.2
	if not armor and band >= 9 then rare = 0.22 end
	local common = 1 - shard - rare
	local out = { { b[1], armor and common or rare, (b[2] + b[3]) / 2 }, { b[4], armor and rare or common, (b[5] + b[6]) / 2 } }
	if shard > 0 then out[3] = { b[7], shard, 1 } end
	return out
end

-- The average value, nil if unknown
function ns.Dust(id)
	local parts = ns.DustParts(id)
	if not parts then return nil end
	local sum, unknown = 0, 0
	for _, p in ipairs(parts) do
		local price = worth(p[1])
		if price then sum = sum + price * p[2] * p[3] else unknown = unknown + p[2] end
	end
	if unknown > 0.1 or sum <= 0 then return nil end
	return math.floor(sum)
end

function ns.CanDisenchant()
	return C_SpellBook and C_SpellBook.ContainsAnyDisenchantSpell and C_SpellBook.ContainsAnyDisenchantSpell() or IsPlayerSpell and IsPlayerSpell(13262) or false
end

--------------------------------------------------------------------------------
-- What merchants pay and the item level are asked for a few items at a time.
--------------------------------------------------------------------------------

local ids, at, house = {}, 0, nil
function ns.Learn()
	if at >= #ids or house ~= P.key then ids, at, house = P.Ids(), 0, P.key end
	local learned, asked, stop = 0, 0, math.min(#ids, at + 1500)
	while at < stop and asked < 60 do
		at = at + 1
		local id = ids[at]
		if not ns.db.sell[id] or not ns.db.levels[id] and ns.IsGear(id) then
			asked = asked + 1
			local price = select(11, C_Item.GetItemInfo(id))
			if price then
				ns.db.sell[id] = price
				if ns.IsGear(id) then facts(id) end
				learned = learned + 1
			end
		end
	end
	return learned
end
function ns.StartLearning() C_Timer.NewTicker(1, function() if ns.AH.open and not InCombatLockdown() then ns.Learn() end end) end
