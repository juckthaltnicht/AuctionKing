-- Recipes of the player's characters, learned when a profession window is open, and what they cost and earn.
local _, ns = ...

local Crafts = {}
ns.Crafts = Crafts
local P = ns.Prices

local function character() return UnitName("player") .. "-" .. (GetRealmName and GetRealmName() or "") end

local function itemOf(link) return link and tonumber(link:match("item:(%d+)")) end

-- db.recipes[key] = { id, name, count, mats = { { item, count }, ... }, prof, chars = { [character] = difficulty 0 to 3 } }
local function learn(key, r, difficulty)
	local old = ns.db.recipes[key]
	r.chars = old and old.chars or {}
	r.chars[character()] = difficulty
	ns.db.recipes[key] = r
end

local function readNew(T)
	if T.IsTradeSkillReady and not T.IsTradeSkillReady() or T.IsTradeSkillLinked and T.IsTradeSkillLinked() or T.IsTradeSkillGuild and T.IsTradeSkillGuild() then return end
	local info = T.GetBaseProfessionInfo and T.GetBaseProfessionInfo()
	local prof = info and info.professionName
	if not prof or prof == "" then return end
	for _, id in ipairs(T.GetAllRecipeIDs() or {}) do
		local r = T.GetRecipeInfo(id)
		if r and r.learned and not r.isDummyRecipe and not r.isGatheringRecipe then
			local s = T.GetRecipeSchematic(id, false)
			local mats = {}
			for _, slot in ipairs(s and s.reagentSlotSchematics or {}) do
				local item = slot.required and slot.reagents[1] and slot.reagents[1].itemID
				if item then mats[#mats + 1] = { item, slot.quantityRequired } end
			end
			if #mats > 0 then
				learn("s" .. id, { id = s.outputItemID, name = r.name, count = math.max(1, (s.quantityMin + s.quantityMax) / 2), mats = mats, prof = prof }, r.relativeDifficulty or 3)
			end
		end
	end
end

local LEVELS = { optimal = 0, medium = 1, easy = 2, trivial = 3 }
local function readOld()
	if IsTradeSkillLinked and IsTradeSkillLinked() then return end
	local prof = GetTradeSkillLine()
	if not prof or prof == "UNKNOWN" then return end
	for i = 1, GetNumTradeSkills() do
		local name, kind = GetTradeSkillInfo(i)
		if name and LEVELS[kind] then
			local mats, complete = {}, true
			for j = 1, GetTradeSkillNumReagents(i) do
				local _, _, count = GetTradeSkillReagentInfo(i, j)
				local item = itemOf(GetTradeSkillReagentItemLink(i, j))
				if item and count then mats[#mats + 1] = { item, count } else complete = false end
			end
			if complete and #mats > 0 then
				local low, high = GetTradeSkillNumMade(i)
				learn(prof .. ":" .. name, { id = itemOf(GetTradeSkillItemLink(i)), name = name, count = math.max(1, ((low or 1) + (high or 1)) / 2), mats = mats, prof = prof }, LEVELS[kind])
			end
		end
	end
end

local scan = ns.Soon(0.6, function()
	local T = C_TradeSkillUI
	if T and T.GetAllRecipeIDs and T.GetRecipeSchematic then readNew(T) elseif GetNumTradeSkills then readOld() end
	Crafts.version = nil
	ns.Fire("CRAFTS")
end)
for _, e in ipairs({ "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_UPDATE" }) do ns.On(e, scan) end

-- Goods a merchant always has
local function merchant()
	for i = 1, GetMerchantNumItems() do
		local id, price, stack, left, extra = GetMerchantItemID and GetMerchantItemID(i)
		if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
			local m = C_MerchantFrame.GetItemInfo(i)
			if m then price, stack, left, extra = m.price, m.stackCount, m.numAvailable, m.hasExtendedCost end
		elseif GetMerchantItemInfo then
			local _
			_, _, price, stack, left, _, _, extra = GetMerchantItemInfo(i)
		end
		id = id or itemOf(GetMerchantItemLink(i))
		if id and price and price > 0 and left == -1 and not extra then ns.db.vendor[id] = math.ceil(price / math.max(1, stack or 1)) end
	end
	Crafts.version = nil
end
ns.On("MERCHANT_SHOW", merchant)
ns.On("MERCHANT_UPDATE", merchant)

--------------------------------------------------------------------------------
-- Costs
--------------------------------------------------------------------------------

local byItem, memo

local function prepare()
	if Crafts.version == P.version then return end
	Crafts.version, byItem, memo = P.version, {}, {}
	for _, r in pairs(ns.db.recipes) do
		if r.id then
			byItem[r.id] = byItem[r.id] or {}
			table.insert(byItem[r.id], r)
		end
	end
end
ns.Listen("SETTING", function() Crafts.version = nil end)

-- Cheapest way to get one of an item: price and way ("vendor", "auction", "craft", "usual": nobody sells it now)
local cost
local function recipeCost(r, depth)
	local sum, sure = 0, true
	for _, m in ipairs(r.mats) do
		local c, way = cost(m[1], depth + 1)
		if not c then return nil end
		if way == "usual" then sure = false end
		sum = sum + c * m[2]
	end
	return sum, sure
end
cost = function(id, depth)
	local known = memo[id]
	if known then return known[1], known[2] end
	local best, way = ns.MerchantAsks(id), "vendor"
	local min = P.Min(id)
	if min and (not best or min < best) then best, way = min, "auction" end
	if ns.db.matsCraft and depth < 5 then
		for _, r in ipairs(byItem[id] or {}) do
			memo[id] = {} -- not through itself
			local c, sure = recipeCost(r, depth)
			memo[id] = nil
			if c and sure and (not best or c / r.count < best) then best, way = c / r.count, "craft" end
		end
	end
	if not best then best, way = P.Usual(id), "usual" end
	if depth == 0 then memo[id] = { best, way } end
	return best, way
end
function Crafts.Cost(id) prepare() return cost(id, 0) end

-- What crafting one item costs, nil without a recipe
function Crafts.MakeCost(id)
	prepare()
	local best
	for _, r in ipairs(byItem[id] or {}) do
		local c = recipeCost(r, 0)
		if c and (not best or c / r.count < best) then best = c / r.count end
	end
	return best
end

-- { recipe, rid, id, name, cost, sale, profit, margin, level (difficulty for this character) }
function Crafts.Row(key, r)
	prepare()
	local row = { recipe = r, rid = key, id = r.id, name = r.name, prof = r.prof, level = r.chars[character()] }
	row.cost = recipeCost(r, 0)
	local price = r.id and (P.Min(r.id) or P.Usual(r.id))
	if price then
		row.price = price
		row.sale = price * r.count * (1 - ns.db.cut / 100)
		if row.cost then
			row.profit = row.sale - row.cost
			row.margin = row.cost > 0 and row.profit / row.cost * 100 or nil
		end
	end
	return row
end

function Crafts.Professions()
	local seen, out = {}, {}
	for _, r in pairs(ns.db.recipes) do if not seen[r.prof] then seen[r.prof] = true out[#out + 1] = r.prof end end
	table.sort(out)
	return out
end
