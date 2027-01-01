-- Searching and buying. Away from the auctioneer the same page shows the stored prices.
local _, ns = ...

local UI, AH, P = ns.UI, ns.AH, ns.Prices
local C = UI.Colors
local CLASSES = { 2, 4, 1, 0, 7, 9, 3, 5, 6, 11, 12, 15 }

-- Places of armour: numbers of the game for the question, names of the game for the text and the stored prices
local PLACES = {
	{ "INVTYPE_HEAD", 1 }, { "INVTYPE_SHOULDER", 3 }, { "INVTYPE_CHEST", 5, 20, also = "INVTYPE_ROBE" }, { "INVTYPE_WAIST", 6 }, { "INVTYPE_LEGS", 7 },
	{ "INVTYPE_FEET", 8 }, { "INVTYPE_WRIST", 9 }, { "INVTYPE_HAND", 10 }, { "INVTYPE_CLOAK", 16, only = 1 },
}
local OTHERS = { { "INVTYPE_NECK", 2 }, { "INVTYPE_FINGER", 11 }, { "INVTYPE_TRINKET", 12 }, { "INVTYPE_HOLDABLE", 23 }, { "INVTYPE_HEAD", 1 }, { "INVTYPE_BODY", 4 } }

-- slot: one entry of the lists above, or nil
local buy = { text = "", class = -1, sub = -1, quality = 0, usable = false, low = 0, high = 0 }
local current, offers, chosen -- the item whose offers are shown
local openItem, search

local function percent(min, usual)
	if not min or not usual then return "", C.muted end
	local v = math.floor(min / usual * 100 + 0.5)
	return v .. "%", v <= ns.db.dealPercent and C.good or v >= ns.db.warnHigh and C.danger or C.text
end
UI.Percent = percent

local BAND = { [0] = "BAND_SHORT", "BAND_MEDIUM", "BAND_LONG", "BAND_VERYLONG" }
function UI.TimeLeft(row)
	if row.left then return ns.Span(row.left) end
	return row.band and ns.L[BAND[row.band]] or ""
end

-- Stored prices that match the search. listed: only what was for sale, cheapest first, as the auction house answers
local function offline(listed)
	local out, text = {}, ns.Lower(buy.text)
	local level = listed and (buy.low > 0 or buy.high > 0)
	P.Each(function(id, r)
		if listed and r.count == 0 then return end
		local name = ns.db.names[id]
		if text ~= "" and not (name and ns.Lower(name):find(text, 1, true)) then return end
		if buy.class >= 0 then
			local _, _, _, place, _, class, sub = C_Item.GetItemInfoInstant(id)
			if class ~= buy.class or buy.sub >= 0 and sub ~= buy.sub then return end
			if buy.slot and place ~= buy.slot[1] and place ~= buy.slot.also then return end
		end
		if buy.quality > 0 and (C_Item.GetItemQualityByID(id) or 1) < buy.quality then return end
		if level then
			local need = select(5, C_Item.GetItemInfo(id))
			if not need or need < buy.low or buy.high > 0 and need > buy.high then return end
		end
		out[#out + 1] = { id = id, min = r.count > 0 and r.min or nil, count = r.count, name = name, old = listed }
	end)
	if listed then table.sort(out, function(a, b) if a.min ~= b.min then return a.min < b.min end return a.id < b.id end) end
	return out
end

--------------------------------------------------------------------------------
-- The categories: class > kind > place of armour. One branch is open at a time.
--------------------------------------------------------------------------------

local ROW, open = 27, {} -- open[depth] = the open node, kept while the page is away
local function nodes(list, parent)
	local out = {}
	local function add(name, class, sub, slot)
		if name and name ~= "" then out[#out + 1] = { name = name, class = class, sub = sub, slot = slot, depth = parent and parent.depth + 1 or 1, parent = parent, at = 0 } end
	end
	if not parent then
		for _, id in ipairs(CLASSES) do add(C_Item.GetItemClassInfo(id), id, -1) end
	elseif parent.depth == 1 then
		for _, id in ipairs(C_AuctionHouse.GetAuctionItemSubClasses(parent.class) or {}) do add(C_Item.GetItemSubClassInfo(parent.class, id), parent.class, id) end
	elseif parent.depth == 2 and parent.class == 4 and parent.sub <= 4 then
		for _, s in ipairs(parent.sub == 0 and OTHERS or PLACES) do if not s.only or s.only == parent.sub then add(_G[s[1]], parent.class, parent.sub, s) end end
	end
	return #out > (parent and parent.depth == 1 and 1 or 0) and out or {}
end

local function tree(parent, width, height, pick)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(width, height)
	UI.Sliced(f, "round", C.panel, "BACKGROUND", 0, 0.45)
	UI.Border(f, C.line, 0.7)
	local area = UI.Scroll(f, width - 8, height - 10)
	area:SetPoint("TOPLEFT", 5, -5)
	local all = { name = ns.L.ALL_CLASSES, class = -1, sub = -1, depth = 1, at = 0, kids = {} }
	local top

	local function chosen(n) return n.class == buy.class and n.sub == buy.sub and n.slot == buy.slot end
	local function kids(n)
		if not n.kids or #n.kids == 0 and n ~= all then n.kids = nodes(nil, n) end
		return n.kids
	end
	local layout
	local function toggle(n, on)
		open[n.depth] = on and n or nil
		for d = n.depth + 1, 3 do open[d] = nil end
		local moves = {}
		local function look(list)
			for _, k in ipairs(list) do
				local to = open[k.depth] == k and 1 or 0
				if k.at ~= to then moves[#moves + 1] = { k, k.at, to } end
				if k.kids then look(k.kids) end
			end
		end
		look(top)
		UI.Move(f, 0.22, function(p)
			for _, m in ipairs(moves) do m[1].at = m[2] + (m[3] - m[2]) * p end
			layout()
		end)
	end

	local function button(n)
		local b = CreateFrame("Button", nil, area.child)
		b:SetSize(width - 20, ROW - 2)
		b.mark = UI.Fill(b, C.accent, 0.18)
		b.edge = b:CreateTexture(nil, "ARTWORK")
		UI.Solid(b.edge, C.accent)
		b.edge:SetSize(3, ROW - 12)
		b.edge:SetPoint("LEFT", 0, 0)
		local over = UI.Fill(b, C.hover, 0.55)
		over:SetAlpha(0)
		local left = n.depth == 1 and 30 or n.depth == 2 and 30 or 42
		if n.depth == 1 then
			b.icon = UI.Icon(b, n == all and "buy" or "bag", 16, C.muted)
			if n ~= all then pcall(b.icon.SetTexture, b.icon, ns.TEX .. "icon-cat" .. n.class) end
			b.icon:SetPoint("LEFT", 8, 0)
		else
			local rail = b:CreateTexture(nil, "ARTWORK") -- the line of the branch
			UI.Solid(rail, C.line)
			rail:SetSize(1, ROW)
			rail:SetPoint("LEFT", n.depth == 2 and 15 or 31, 0)
		end
		local more = #kids(n) > 0
		b.label = UI.Text(b, n.depth == 1 and 12 or 11)
		b.label:SetWordWrap(false)
		b.label:SetPoint("LEFT", left, 0)
		b.label:SetWidth(width - 20 - left - (more and 22 or 6))
		b.label:SetText(n.name)
		UI.Fit(b.label, b.label:GetWidth())
		if more then
			b.arrow = UI.Icon(b, "chevron", 10, C.muted)
			b.arrow:SetPoint("RIGHT", -7, 0)
		end
		b:SetScript("OnEnter", function() UI.Fade(over, 1, 0.1) end)
		b:SetScript("OnLeave", function() UI.Fade(over, 0, 0.2) end)
		b:SetScript("OnClick", function()
			UI.Click()
			local was = chosen(n)
			toggle(n, more and not (was and open[n.depth] == n))
			if not was or n == all then
				buy.class, buy.sub, buy.slot = n.class, n.sub, n.slot
				pick()
			end
		end)
		n.button = b
		return b
	end

	layout = function()
		local y = 0
		local function place(list, part)
			for _, n in ipairs(list) do
				local b = n.button
				if part > 0.01 then
					b = b or button(n)
					b:SetPoint("TOPLEFT", 2, -y)
					b:SetAlpha(part)
					b:Show()
					if b.arrow then b.arrow:SetRotation((1 - n.at) * math.pi / 2) end
					y = y + ROW * part
				elseif b then b:Hide() end
				if n.kids then place(n.kids, part * n.at) end
			end
		end
		place(top, 1)
		area:SetContentHeight(y + 2)
	end

	function f:Refresh()
		if not top then
			top = nodes()
			table.insert(top, 1, all)
			layout()
		end
		local function look(list)
			for _, n in ipairs(list) do
				local b = n.button
				if b then
					local on = chosen(n)
					local path = on or n.class >= 0 and n.class == buy.class and (n.depth == 1 or n.depth == 2 and n.sub == buy.sub)
					b.mark:SetShown(on) b.edge:SetShown(on)
					b.label:SetTextColor(unpack(path and C.text or C.muted))
					if b.icon then b.icon:SetVertexColor(unpack(path and C.accent or C.muted)) end
				end
				if n.kids then look(n.kids) end
			end
		end
		look(top)
	end
	return f
end

function UI.Builders.buy(page)
	local L, PAD, INNER = ns.L, UI.PAD, UI.PW - UI.PAD * 2
	local list = CreateFrame("Frame", nil, page)
	list:SetAllPoints()

	---- Search
	local TREE = 182
	local X, WIDE = PAD + TREE + 12, INNER - TREE - 12
	local groups = tree(list, TREE, UI.PH - 18, function() search() end)
	groups:SetPoint("TOPLEFT", PAD, -8)
	local go = UI.Button(list, { text = L.SEARCH, icon = "buy", style = "primary", width = 150, click = function() search() end })
	go:SetPoint("TOPRIGHT", -PAD, -8)
	local field = UI.Field(list, WIDE - 158, L.SEARCH_HINT, function() search() end)
	field:SetPoint("TOPLEFT", X, -8)
	local quality = UI.Dropdown(list, 150, function()
		local items = { { 0, L.ALL_QUALITIES } }
		for q = 1, 5 do items[#items + 1] = { q, _G["ITEM_QUALITY" .. q .. "_DESC"] or tostring(q) } end
		return items
	end, function() return buy.quality end, function(v) buy.quality = v search() end)
	quality:SetPoint("TOPLEFT", X, -46)
	local lv = UI.Text(list, 12, C.muted)
	lv:SetPoint("LEFT", quality, "RIGHT", 12, 0)
	lv:SetText(L.LEVEL)
	local low = UI.NumberField(list, 48, function(v) buy.low = v end)
	low:SetPoint("LEFT", lv, "RIGHT", 8, 0)
	low:SetMaxLetters(2)
	local dash = UI.Text(list, 12, C.muted)
	dash:SetPoint("LEFT", low, "RIGHT", 5, 0)
	dash:SetText("-")
	local high = UI.NumberField(list, 48, function(v) buy.high = v end)
	high:SetPoint("LEFT", dash, "RIGHT", 5, 0)
	high:SetMaxLetters(2)
	for _, e in ipairs({ low, high }) do e:SetScript("OnEnterPressed", function(self) self:ClearFocus() search() end) end
	local usable = UI.Toggle(list, function() return buy.usable end, function(v) buy.usable = v search() end)
	usable:SetPoint("LEFT", high, "RIGHT", 12, 0)
	local ut = UI.Text(list, 12, C.muted)
	ut:SetPoint("LEFT", usable, "RIGHT", 8, 0)
	ut:SetText(L.USABLE)
	local info = UI.Text(list, 12, C.muted, "RIGHT")
	info:SetPoint("TOPRIGHT", -PAD, -53)
	info:SetWordWrap(false)
	local function tell(text, room)
		info:SetWidth(room)
		info:SetText(text)
		UI.Fit(info, room, 12)
	end
	-- Turns while stored prices are shown and the auction house has not answered yet
	local wheel = CreateFrame("Frame", nil, list)
	wheel:SetSize(14, 14)
	wheel:SetPoint("TOPRIGHT", -PAD, -54)
	wheel:Hide()
	local turn = UI.Icon(wheel, "scan", 14, C.accent)
	turn:SetPoint("CENTER")
	wheel:SetScript("OnUpdate", function() if not ns.db.animations then return end turn:SetRotation(-GetTime() * 4 % (math.pi * 2)) end)

	local rows = UI.Table(list, WIDE, UI.PH - 96, {
		{ title = L.ITEM, item = true, value = ns.SortName },
		{ title = L.TREND, width = 66, text = function() end, days = function(r) return P.Days(r.id) end },
		{ title = L.CHEAPEST, width = 110, align = "RIGHT", text = function(r) return r.min and ns.Money(r.min) or L.NOT_LISTED, not r.min and C.muted or nil end, value = function(r) return r.min end },
		{ title = L.USUAL, width = 106, align = "RIGHT", text = function(r) local u = P.Usual(r.id) return u and ns.Money(u) or "-", C.muted end, value = function(r) return (P.Usual(r.id)) end },
		{ title = L.OF_USUAL, width = 76, pill = true, align = "RIGHT", text = function(r) return percent(r.min, (P.Usual(r.id))) end, value = function(r) local u = P.Usual(r.id) return r.min and u and r.min / u or nil end },
		{ title = L.FOR_SALE, width = 74, align = "RIGHT", down = true, text = function(r) return ns.Number(r.count), r.own and C.accent or nil end, value = function(r) return r.count end },
	}, {
		icon = "buy", click = function(r) openItem(r) end,
		old = function(r) return r.old end,
		known = function() return AH.open and #AH.results or nil end,
		bottom = function() if AH.open and not AH.full then AH.More() end end,
		empty = function()
			if AH.open then return AH.searching and L.SEARCHING or buy.done and L.NO_RESULTS or L.SEARCH_START end
			return P.house.at == 0 and L.NO_DATA or L.NO_RESULTS
		end,
	})
	rows:SetPoint("TOPLEFT", X, -86)

	-- known: stored prices for the running search. The answer comes page by page, cheapest first, and takes the place
	-- of the stored rows up to its last price; the rest stays until its page is there.
	local stored, storedAt, known
	local function mixed()
		local live = AH.results
		if not known or AH.full and not AH.searching then known = nil return live end
		local out, have, last = {}, {}, 0
		for i, r in ipairs(live) do out[i], have[r.id], last = r, true, math.max(last, r.min or 0) end
		for _, r in ipairs(known) do if not have[r.id] and r.min >= last then out[#out + 1] = r end end
		return out
	end
	search = function()
		buy.text = field:GetText():match("^%s*(.-)%s*$")
		stored, known, buy.want = nil, nil, nil
		current = nil
		if AH.open then
			local q = { searchString = buy.text, filters = {} }
			local E = Enum.AuctionHouseFilter
			if not buy.exact and not buy.usable then known = offline(true) end
			if buy.exact then q.filters[1] = E.ExactMatch buy.exact = nil end
			if buy.usable then q.filters[#q.filters + 1] = E.UsableOnly end
			if buy.quality > 0 then
				for i, name in ipairs({ "CommonQuality", "UncommonQuality", "RareQuality", "EpicQuality", "LegendaryQuality" }) do if i >= buy.quality then q.filters[#q.filters + 1] = E[name] end end
			end
			if buy.low > 0 then q.minLevel = buy.low end
			if buy.high > 0 then q.maxLevel = buy.high end
			if buy.class >= 0 then 
				local sub = buy.sub >= 0 and buy.sub or nil
				q.itemClassFilters = { { classID = buy.class, subClassID = sub, inventoryType = buy.slot and buy.slot[2] } }
				if buy.slot and buy.slot[3] then q.itemClassFilters[2] = { classID = buy.class, subClassID = sub, inventoryType = buy.slot[3] } end
			end
			buy.done = true
			AH.results = {}
			AH.Browse("user", q)
		end
		page.fresh = true
		page:Refresh()
	end

	---- Offers of one item
	local item = CreateFrame("Frame", nil, page)
	item:SetAllPoints()
	local LEFT = 520
	local back = UI.Button(item, { text = L.BACK, icon = "back", click = function() AH.CancelGoods() current = nil page:Refresh() end })
	back:SetPoint("TOPLEFT", PAD, -8)
	local count = UI.Text(item, 12, C.muted, "RIGHT")
	count:SetPoint("TOPLEFT", PAD + 160, -16)
	count:SetWidth(LEFT - 160)
	local offersTable = UI.Table(item, LEFT, UI.PH - 58, {
		{ title = L.PRICE, text = function(r) return r.unit and ns.Money(r.unit, true) or L.ONLY_BID .. " " .. ns.Money(r.minBid or r.bid, true) end, value = function(r) return r.unit end },
		{ title = L.AMOUNT, width = 90, align = "RIGHT", text = function(r) return ns.Number(r.count) end, value = function(r) return r.count end },
		{ title = L.OF_USUAL, width = 90, pill = true, align = "RIGHT", text = function(r) return percent(r.unit, current and P.Usual(current.id)) end },
		{ title = L.TIME_LEFT, width = 110, align = "RIGHT", text = function(r) if r.own then return L.YOURS, C.accent end return UI.TimeLeft(r), C.muted end },
	}, {
		row = 32, icon = "buy",
		click = function(r)
			if offers and offers.goods then
				-- up to and including this price
				local n = 0
				for _, o in ipairs(offers.rows) do if o.unit <= r.unit then n = n + o.count - o.mine end end
				item.amount:SetText(tostring(n))
			else chosen = r end
			page:Refresh()
		end,
		chosen = function(r) return r == chosen end,
		empty = function()
			if not AH.open then return L.OFFERS_AWAY end
			return offers and L.NO_OFFERS or L.SEARCHING
		end,
	})
	offersTable:SetPoint("TOPLEFT", PAD, -46)

	local RIGHT = INNER - LEFT - 20
	local side = UI.Card(item, RIGHT, UI.PH - 18)
	side:SetPoint("TOPRIGHT", -PAD, -8)
	local icon = UI.ItemIcon(side, 40)
	icon:SetPoint("TOPLEFT", 16, -16)
	local hover = CreateFrame("Frame", nil, side)
	hover:SetPoint("TOPLEFT", 10, -10)
	hover:SetSize(RIGHT - 20, 52)
	hover:EnableMouse(true)
	hover:SetScript("OnEnter", function(self) if current then UI.ItemTip(self, current, "ANCHOR_LEFT") end end)
	hover:SetScript("OnLeave", function() GameTooltip:Hide() end)
	local name = UI.Text(side, 16)
	name:SetPoint("TOPLEFT", 66, -18)
	name:SetWidth(RIGHT - 82)
	name:SetWordWrap(false)
	local age = UI.Text(side, 11, C.muted)
	age:SetPoint("TOPLEFT", 66, -39)
	age:SetWidth(RIGHT - 82)
	age:SetWordWrap(false)
	local facts = {}
	for i, key in ipairs({ "CHEAPEST", "USUAL", "FOR_SALE", "SOLD_DAY", "VENDOR", "CRAFT_COST" }) do
		local a, b = UI.Text(side, 12, C.muted), UI.Text(side, 12, C.text, "RIGHT")
		a:SetPoint("TOPLEFT", 16, -52 - i * 20)
		a:SetWordWrap(false)
		a:SetText(L[key])
		b:SetPoint("TOPRIGHT", -16, -52 - i * 20)
		facts[key] = b
	end
	local graph, small = UI.Graph(side, RIGHT - 32, 128), UI.Graph(side, RIGHT - 32, 78)
	graph:SetPoint("TOPLEFT", 16, -198)
	small:SetPoint("TOPLEFT", 16, -250)
	local compare = UI.Compare(side, RIGHT - 32) -- only for what merchants sell
	compare:SetPoint("TOPLEFT", 16, -198)

	-- Buying goods: any amount
	local goods = CreateFrame("Frame", nil, side)
	goods:SetPoint("TOPLEFT", 16, -334)
	goods:SetSize(RIGHT - 32, 130)
	local at = UI.Text(goods, 12, C.muted)
	at:SetPoint("TOPLEFT", 0, -8)
	at:SetText(L.AMOUNT)
	item.amount = UI.NumberField(goods, 96, function() page:Refresh() end)
	item.amount:SetPoint("TOPRIGHT", 0, 0)
	local quick, x = {}, 0
	for i, n in ipairs({ 1, 5, 20, 100 }) do
		local b = UI.Button(goods, { text = tostring(n), width = 52, height = 24, click = function() item.amount:SetText(tostring(n)) page:Refresh() end })
		b:SetPoint("TOPLEFT", x, -40)
		x = x + 58
		quick[i] = b
	end
	local total = UI.Text(goods, 13, C.text, "LEFT")
	total:SetPoint("TOPLEFT", 0, -76)
	total:SetWidth(RIGHT - 32)
	total:SetWordWrap(false)
	local buyGoods = UI.Button(goods, { text = L.BUY, icon = "check", style = "primary", width = RIGHT - 32, height = 34, click = function()
		if AH.BuyGoods(current.id, item.amount:Value()) then UI.Status(L.ASKING_PRICE) end
	end })
	buyGoods:SetPoint("TOPLEFT", 0, -98)

	-- Buying one auction
	local single = CreateFrame("Frame", nil, side)
	single:SetPoint("TOPLEFT", 16, -334)
	single:SetSize(RIGHT - 32, 130)
	local pick = UI.Text(single, 12, C.muted)
	pick:SetPoint("TOPLEFT", 0, -4)
	pick:SetWidth(RIGHT - 32)
	local function warn(unit, count)
		local text = UI.MerchantCheaper(current.id, unit / count, count)
		if text then return text, true end
		local usual, days = P.Usual(current.id)
		if usual and days > 0 and unit > usual * ns.db.warnHigh / 100 then return L.WARN_HIGH:format(math.floor(unit / usual * 100), ns.Money(usual)) end
	end
	local function takeIt(amount)
		local row, id = chosen, current.id
		if amount > GetMoney() then UI.Status(L.NO_MONEY) return end
		local isBuy = amount == row.buyout
		local note, merchant = warn(amount, math.max(1, row.count))
		if not isBuy and not merchant then note = nil end
		if ns.db.confirmBuy or note then
			UI.Ask({ row = { id = id, key = current.key, link = row.link }, sub = isBuy and L.BUY_ONE or L.BID_ONE, big = ns.Money(amount, true), note = note, wait = true, button = isBuy and (merchant and L.BUY_ANYWAY or L.BUY) or L.BID, ok = function() AH.Bid(row, id, amount) end })
		else AH.Bid(row, id, amount) end
	end
	local buyOne = UI.Button(single, { text = L.BUY, icon = "check", style = "primary", width = RIGHT - 32, height = 34, click = function() takeIt(chosen.buyout) end })
	buyOne:SetPoint("TOPLEFT", 0, -52)
	local bidOne = UI.Button(single, { text = L.BID, width = RIGHT - 32, click = function() takeIt(item.nextBid) end })
	bidOne:SetPoint("TOPLEFT", 0, -92)

	local wish = UI.Button(side, { text = L.TO_ALARM, icon = "watch", width = RIGHT - 32, click = function() UI.AskWish(current) end })
	wish:SetPoint("BOTTOMLEFT", 16, 54)
	local addList = UI.Button(side, { text = L.ADD_TO_LIST, icon = "plus", width = RIGHT - 72, click = function()
		ns.Lists.Add(current.id, offers and offers.goods and math.max(1, item.amount:Value()) or 1)
		UI.Status(L.ADDED:format((ns.Look(current)), ns.Lists.Current().name))
	end })
	addList:SetPoint("BOTTOMLEFT", 16, 16)
	local again = UI.Button(side, { icon = "scan", width = 34, tip = L.REFRESH, click = function() openItem(current) end })
	again:SetPoint("BOTTOMRIGHT", -16, 16)

	-- Price of the first n pieces
	local function sum(n)
		local cost, left = 0, n
		for _, r in ipairs(offers.rows) do
			local take = math.min(left, r.count - r.mine)
			cost, left = cost + take * r.unit, left - take
			if left == 0 then break end
		end
		return cost, n - left
	end

	openItem = function(row)
		-- Weapons and armour known only by their number: look for the versions that are for sale.
		if AH.open and not row.key and ns.IsGear(row.id) then
			local n, link = ns.Look(row), row.link
			if link then n = C_Item.GetItemNameByID(row.id) or n end
			current, offers, chosen = nil, nil, nil
			buy.class, buy.sub, buy.slot, buy.quality, buy.usable, buy.low, buy.high = -1, -1, nil, 0, false, 0, 0
			low:SetText("") high:SetText("")
			buy.exact = not link
			field:SetText(n)
			search()
			buy.want = { id = row.id, name = link and link:match("%[(.-)%]") }
			return
		end
		current, offers, chosen = { id = row.id, key = row.key, link = row.link, name = row.name }, nil, nil
		if AH.open then
			current.key = current.key or C_AuctionHouse.MakeItemKey(row.id)
			local mine = current
			AH.Search("buy", current.key, function(o)
				if current ~= mine then return end
				offers = o
				if o.goods then
					if item.amount:GetText() == "" then item.amount:SetText("1") end
				else
					chosen = nil
					for _, r in ipairs(o.rows) do if r.buyout and not r.own and (not chosen or r.buyout < chosen.buyout) then chosen = r end end
				end
				page:Refresh()
			end)
		end
		page:Refresh()
	end

	-- The version that was clicked in another list, or the only one there is, opens by itself.
	local function wanted()
		local w = buy.want
		if not w or current or #AH.results == 0 then return end
		local hit, only, n = nil, nil, 0
		for _, r in ipairs(AH.results) do
			if r.id == w.id then
				only, n = r, n + 1
				if w.name and ns.Look(r) == w.name and (not hit or r.min < hit.min) then hit = r end
			end
		end
		hit = hit or n == 1 and only
		if hit then buy.want = nil openItem(hit) end
	end
	ns.Listen("RESULTS", wanted)
	ns.On("ITEM_KEY_ITEM_INFO_RECEIVED", wanted)

	function page:Open()
		if not AH.open then stored = nil return end
		-- A category chosen before this visit is searched again, unless something else is opened right now.
		if buy.class >= 0 and not buy.done then
			C_Timer.After(0, function() if AH.open and not buy.done and not current and list:IsVisible() then search() end end)
		end
	end

	function page:Refresh()
		list:SetShown(current == nil)
		item:SetShown(current ~= nil)
		if not current then
			for _, d in ipairs({ groups, quality, usable }) do d:Refresh() end
			low:SetShown(AH.open) high:SetShown(AH.open) lv:SetShown(AH.open) dash:SetShown(AH.open) usable:SetShown(AH.open) ut:SetShown(AH.open)
			if AH.open then
				local list_, n = mixed(), #AH.results
				rows:SetRows(list_, not self.fresh)
				if n > 0 and not AH.full and (n < 20 or known and rows:Last() > n) then AH.More() end
				local wait = known ~= nil and AH.searching and #list_ > 0
				wheel:SetShown(wait)
				info:SetPoint("TOPRIGHT", -PAD - (wait and 20 or 0), -53)
				tell(wait and L.STORED_NOW or n > 0 and L.RESULTS:format(ns.Number(n) .. (AH.full and "" or "+")) or "", math.max(60, WIDE - 150 - 12 - 8 - 48 - 5 - 5 - 48 - 12 - 40 - 8 - 24 - 20 - math.ceil(lv:GetUnboundedStringWidth() + dash:GetUnboundedStringWidth() + ut:GetUnboundedStringWidth())))
			else
				if not stored or storedAt ~= P.version then stored, storedAt = offline(), P.version end
				rows:SetRows(stored, not self.fresh)
				wheel:Hide()
				info:SetPoint("TOPRIGHT", -PAD, -53)
				tell(L.STORED:format(ns.Number(#stored)), WIDE - 170)
			end
			self.fresh = nil
			return
		end
		local id = current.id
		local n, i, q = ns.Look(current)
		icon:SetItem(i, q)
		name:SetText(n)
		name:SetTextColor(ns.QualityColor(q))
		local r, usual, craft, vendor = P.Get(id), P.Usual(id), ns.Crafts.MakeCost(id), ns.VendorPrice(id)
		age:SetText(r and L.UPDATED .. ": " .. ns.Ago(P.Seen(r)) or L.NOT_SEEN)
		local min = offers and offers.min or r and r.count > 0 and r.min
		facts.CHEAPEST:SetText(min and ns.Money(min) or L.NOT_LISTED)
		facts.USUAL:SetText(ns.Money(usual))
		facts.FOR_SALE:SetText(offers and ns.Number(offers.count) or r and ns.Number(r.count) or "-")
		local sold = ns.Web.Sold(id)
		facts.SOLD_DAY:SetText(sold and ns.Web.Text(sold) or "-")
		facts.VENDOR:SetText(ns.Money(vendor))
		facts.CRAFT_COST:SetText(ns.Money(craft))
		local asks = ns.MerchantAsks(id)
		compare:SetShown(asks ~= nil) small:SetShown(asks ~= nil) graph:SetShown(asks == nil)
		;(asks and small or graph):SetDays(P.Days(id), usual, ns.Money)
		if asks then
			-- the chosen amount, else one piece
			local n, here = 1, min
			if offers and offers.goods and #offers.rows > 0 then
				local cost, got = sum(item.amount:Value())
				if got > 0 then n, here = got, cost end
			elseif chosen and chosen.buyout then n, here = math.max(1, chosen.count), chosen.buyout end
			local more = here and math.floor(here - asks * n + 0.5)
			if not more then compare:Set(L.MERCHANT_SELLS, ns.Money(asks), L.NOT_LISTED)
			elseif more == 0 then compare:Set(L.MERCHANT_SELLS, ns.Money(asks * n), L.SAME)
			else compare:Set(L.MERCHANT_SELLS, ns.Money(asks * n), (more > 0 and L.VENDOR_SAVES or L.AH_SAVES):format(ns.Money(math.abs(more))), more > 0) end
		end
		offersTable:SetRows(offers and offers.rows or {}, true)
		count:SetText(offers and L.OFFERS:format(#offers.rows) or "")
		goods:SetShown(offers ~= nil and offers.goods and #offers.rows > 0)
		single:SetShown(offers ~= nil and not offers.goods and #offers.rows > 0)
		again:SetShown(AH.open)
		wish:SetLabel(ns.db.wishes[id] and L.ALARM_AT:format(ns.Money(ns.db.wishes[id])) or L.TO_ALARM)
		if goods:IsShown() then
			local want = item.amount:Value()
			local cost, got = sum(want)
			local enough = got == want and want > 0
			local poor = cost > GetMoney()
			total:SetText(not enough and want > 0 and L.ONLY_LEFT:format(ns.Number(got)) or want > 0 and L.TOTAL .. ": " .. ns.Money(cost, true) or "")
			total:SetTextColor(unpack((not enough or poor) and C.danger or C.text))
			buyGoods:SetOn(enough and not poor)
		elseif single:IsShown() then
			local c = chosen
			pick:SetText(c and not c.own and L.CHOSEN:format(ns.Number(c.count), c.buyout and ns.Money(c.buyout, true) or "-") or L.CHOOSE_OFFER)
			buyOne:SetOn(c ~= nil and c.buyout ~= nil and not c.own)
			item.nextBid = c and not c.own and not c.high and c.minBid and c.minBid > 0 and (not c.buyout or c.minBid < c.buyout) and c.minBid or nil
			bidOne:SetShown(item.nextBid ~= nil)
			if item.nextBid then bidOne.label:SetText(L.BID .. ": " .. ns.Money(item.nextBid, true)) end
		end
	end

	-- The game has named the final price.
	ns.Listen("QUOTE", function(d)
		if not UI.IsOpen() then AH.CancelGoods() return end
		local usual, days = P.Usual(d.id)
		local high_ = usual and days > 0 and d.unit > usual * ns.db.warnHigh / 100
		local merchant = UI.MerchantCheaper(d.id, d.total / d.count, d.count)
		UI.Ask({
			row = { id = d.id }, sub = L.QUOTE:format(ns.Number(d.count), ns.Money(d.unit, true)), big = ns.Money(d.total, true),
			note = d.total > GetMoney() and L.NO_MONEY or merchant or high_ and L.WARN_HIGH:format(math.floor(d.unit / usual * 100), ns.Money(usual)),
			button = merchant and L.BUY_ANYWAY or L.BUY_NOW, ok = AH.ConfirmGoods, cancel = AH.CancelGoods,
		})
	end)
	ns.Listen("BOUGHT", function(ok)
		AH.Hold(2)
		UI.Status(ok and L.BOUGHT or L.BUY_FAILED)
		if current and AH.open then local c = current C_Timer.After(0.4, function() if current == c and AH.open then openItem(c) end end) end
	end)
	ns.Listen("CLOSE", function() offers, chosen, current, known, buy.done, buy.want = nil, nil, nil, nil, nil, nil end)

	page.SetSearch = function(_, text)
		buy.class, buy.sub, buy.slot, buy.quality, buy.usable, buy.low, buy.high = -1, -1, nil, 0, false, 0, 0
		low:SetText("") high:SetText("")
		field:SetText(text)
		search()
	end
	page.ShowItem = function(_, row) openItem(row) end
	page.ShowResults = function() current, known, buy.done = nil, nil, true buy.class, buy.sub, buy.slot = -1, -1, nil page.fresh = true page:Refresh() end
end

-- The question whether to buy here what a merchant sells for less, nil if there is nothing to ask
function UI.MerchantCheaper(id, unit, count)
	local asks = ns.db.warnBuyVendor and ns.MerchantAsks(id)
	if asks and unit > asks then return ns.L.VENDOR_SAVES:format(ns.Money(math.max(1, math.floor((unit - asks) * count + 0.5)))) .. "\n" .. ns.L.REALLY_BUY end
end

function UI.SearchFor(text)
	UI.Open("buy")
	UI.PageFrame("buy"):SetSearch(text)
end
function UI.ShowItem(row)
	if not row.id then return end
	UI.Open("buy")
	UI.PageFrame("buy"):ShowItem(row)
end
