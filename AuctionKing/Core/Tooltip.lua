-- Prices in the tooltip of every item, everywhere in the world.
local _, ns = ...

local function add(tooltip, id)
	local db, L, P = ns.db, ns.L, ns.Prices
	if not db.tip or not P.house then return end
	local r = P.Get(id)
	local usual, days = P.Usual(id)
	local craft = db.tipCraft and ns.Crafts.MakeCost(id)
	local vendor = db.tipVendor and ns.VendorPrice(id)
	local dust = db.tipDust and ns.Dust(id)
	if not (r or craft or vendor or dust) then return end
	local stack = db.tipStack and IsShiftKeyDown() and select(8, C_Item.GetItemInfo(id)) or 1
	local function line(text, price)
		tooltip:AddDoubleLine(text, ns.Money(price * stack), 0.58, 0.62, 0.71, 1, 1, 1)
	end
	local cr, cg, cb = ns.RGB(ns.Accent())
	tooltip:AddLine("AuctionKing" .. (stack > 1 and " |cff949eb5x" .. stack .. "|r" or ""), cr, cg, cb)
	if r then
		if db.tipMin then
			if r.count > 0 then line(L.CHEAPEST, r.min) else tooltip:AddDoubleLine(L.CHEAPEST, L.NOT_LISTED, 0.58, 0.62, 0.71, 0.58, 0.62, 0.71) end
		end
		if db.tipUsual and usual and days > 0 then line(L.USUAL, usual) end
	end
	if craft then line(L.CRAFT_COST, craft) end
	if vendor then line(L.VENDOR, vendor) end
	if dust then line(L.DUST, dust) end
	if r then
		if db.tipCount and r.count > 0 then tooltip:AddDoubleLine(L.FOR_SALE, ns.Number(r.count), 0.58, 0.62, 0.71, 1, 1, 1) end
		local sold = db.tipSold and ns.Web.Sold(id)
		if sold then tooltip:AddDoubleLine(L.SOLD_DAY, ns.Web.Text(sold), 0.58, 0.62, 0.71, 1, 1, 1) end
		if db.tipAge then
			local by = P.house.by ~= "" and r.seen <= P.house.at and " (" .. P.house.by .. ")" or ""
			tooltip:AddDoubleLine(L.UPDATED, ns.Ago(P.Seen(r)) .. by, 0.58, 0.62, 0.71, 0.58, 0.62, 0.71)
		end
	end
end

function ns.StartTooltips()
	if not (TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall) then return end
	TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
		if tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip then return end
		local id = data and data.id
		if issecretvalue and issecretvalue(id) or not id then return end
		add(tooltip, id)
	end)
end
