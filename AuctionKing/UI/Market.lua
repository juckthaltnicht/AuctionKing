-- The market at a glance, crafting, shopping lists and the ledger.
local _, ns = ...

local UI, AH, P = ns.UI, ns.AH, ns.Prices
local C = UI.Colors

local function colored(v) return v and v > 0 and C.good or v and v < 0 and C.danger or C.muted end
local function signed(v) return v and (v > 0 and "+" or "") .. math.floor(v + 0.5) .. "%" or "-" end

--------------------------------------------------------------------------------
-- Market
--------------------------------------------------------------------------------

-- Each view looks at one item and adds it if it belongs there. add(id, r, usual, profit, change)
local VIEWS = {}
local function forMerchant(id, r, add)
	local price = r.count > 0 and ns.db.sell and ns.db.sell[id]
	if price and price > r.min and add then add(id, r, (P.Usual(id)), price - r.min) end
	return price and price - r.min or 0
end
VIEWS.vendor = forMerchant -- offers a merchant pays more for
-- Gear that is worth more in parts
function VIEWS.dust(id, r, add)
	local value = r.count > 0 and ns.Dust(id)
	if value and value > r.min then add(id, r, (P.Usual(id)), value - r.min) end
end
-- Offers well below the usual price
function VIEWS.deals(id, r, add)
	local db = ns.db
	if r.count < math.max(1, db.dealCount) then return end
	local usual, days = P.Usual(id)
	if usual and days > 0 and r.min <= usual * db.dealPercent / 100 then
		local profit = usual * (1 - db.cut / 100) - r.min
		if profit >= db.dealProfit then add(id, r, usual, profit) return end
	end
	if db.dealVendor and forMerchant(id, r) > 0 and forMerchant(id, r) * r.count >= db.dealProfit then forMerchant(id, r, add) end
end
local function mover(up)
	return function(id, r, add)
		if r.count == 0 then return end
		local usual, days = P.Usual(id)
		if not usual or days < 3 then return end
		local change = (r.market / usual - 1) * 100
		if up and change >= 15 or not up and change <= -15 then add(id, r, usual, r.market - usual, change) end
	end
end
VIEWS.up, VIEWS.down = mover(true), mover(false)
function VIEWS.all(id, r, add) if r.count > 0 then add(id, r, (P.Usual(id))) end end

-- The rows of a view. They are worked out in the background, until then the last ones are returned.
local memo, learned = {}, 0
function UI.MarketRows(view)
	local m, db = memo[view] or { rows = {} }, ns.db
	memo[view] = m
	local key = table.concat({ P.version, P.key, (view == "vendor" or view == "dust") and learned or 0, db.dealPercent, db.dealProfit, db.dealCount, db.cut, tostring(db.dealVendor) }, ":")
	if m.key == key or m.want == key then return m.rows end
	m.want = key
	local ids, rows = P.Ids(), {}
	local function add(id, r, usual, profit, change)
		rows[#rows + 1] = { id = id, min = r.min, count = r.count, usual = usual, profit = profit, change = change or usual and (r.min / usual - 1) * 100 }
	end
	ns.Work(#ids, function(i)
		local r = P.Get(ids[i])
		if r then VIEWS[view](ids[i], r, add) end
	end, function()
		m.key, m.want, m.rows = key, nil, rows
		UI.Refresh()
	end, function() return m.want == key end)
	return m.rows
end

function UI.Builders.market(page)
	local L, PAD, INNER = ns.L, UI.PAD, UI.PW - UI.PAD * 2
	local view, text = "deals", ""
	local tabs = UI.Tabs(page, { { "deals", L.VIEW_deals }, { "vendor", L.VIEW_vendor }, { "dust", L.VIEW_dust }, { "up", L.VIEW_up }, { "down", L.VIEW_down }, { "all", L.VIEW_all } }, function() return view end, function(v) view = v page.fresh = true page:Refresh() end)
	tabs:SetPoint("TOPLEFT", PAD, -9)
	local filter = UI.Field(page, 150, L.FILTER)
	filter:SetPoint("TOPRIGHT", -PAD, -8)
	filter:HookScript("OnTextChanged", function(self, user) if user then text = self:GetText():lower() page.fresh = true UI.Refresh() end end)
	local about = UI.Text(page, 11, C.muted)
	about:SetPoint("TOPLEFT", PAD, -46)
	about:SetWidth(INNER)
	about:SetWordWrap(false)
	local rows = UI.Table(page, INNER, UI.PH - 74, {
		{ title = L.ITEM, item = true, value = ns.SortName },
		{ title = L.TREND, width = 104, text = function() end, days = function(r) return P.Days(r.id) end },
		{ title = L.CHEAPEST, width = 124, align = "RIGHT", text = function(r) return ns.Money(r.min) end, value = function(r) return r.min end },
		{ title = L.USUAL, width = 130, align = "RIGHT", text = function(r) return ns.Money(r.usual), C.muted end, value = function(r) return r.usual end },
		{ title = L.CHANGE, width = 90, align = "RIGHT", down = true, pill = true, text = function(r) return signed(r.change), view == "all" and C.muted or view == "up" and C.danger or C.good end, value = function(r) return r.change end },
		{ title = L.PROFIT, width = 130, align = "RIGHT", down = true, text = function(r) return r.profit and ns.Money(r.profit) or "-", colored(r.profit) end, value = function(r) return r.profit end },
		{ title = L.FOR_SALE, width = 90, align = "RIGHT", down = true, text = function(r) return ns.Number(r.count) end, value = function(r) return r.count end },
	}, {
		sort = 6, down = true, icon = "market",
		click = function(r) UI.ShowItem(r) end,
		empty = function() return P.house.at == 0 and L.NO_DATA or (view == "up" or view == "down") and L.NEED_DAYS or L.NOTHING_FOUND end,
	})
	rows:SetPoint("TOPLEFT", PAD, -68)

	local learning
	local function learn()
		if learning or not page:IsVisible() or view ~= "vendor" and view ~= "dust" then return end
		learning = true
		local n = ns.Learn()
		C_Timer.After(1, function()
			learning = nil
			if n > 0 then learned = learned + 1 UI.Refresh() end
		end)
	end

	function page:SetView(v)
		view, self.fresh = v, true
		self:Refresh()
	end
	function page:Refresh()
		tabs:Refresh()
		about:SetText(L["ABOUT_" .. view])
		if view == "vendor" or view == "dust" then learn() end
		local all = UI.MarketRows(view)
		local shown = all
		if text ~= "" then
			shown = {}
			for _, r in ipairs(all) do
				local n = ns.db.names[r.id]
				if n and n:lower():find(text, 1, true) then shown[#shown + 1] = r end
			end
		end
		rows:SetRows(shown, not self.fresh)
		self.fresh = nil
	end
end

--------------------------------------------------------------------------------
-- Crafting
--------------------------------------------------------------------------------

function UI.Builders.craft(page)
	local L, PAD, INNER = ns.L, UI.PAD, UI.PW - UI.PAD * 2
	local LEFT = 574
	local RIGHT = INNER - LEFT - 18
	local prof, skill, gain, text, chosen = "", false, false, "", nil
	local LEVEL = { [0] = { 1, 0.5, 0.25 }, { 1, 0.9, 0.3 }, { 0.4, 0.85, 0.4 }, C.muted }

	local which = UI.Dropdown(page, 180, function()
		local items = { { "", L.ALL_PROFESSIONS } }
		for _, p in ipairs(ns.Crafts.Professions()) do items[#items + 1] = { p, p } end
		return items
	end, function() return prof end, function(v) prof = v page.fresh = true page:Refresh() end)
	which:SetPoint("TOPLEFT", PAD, -9)
	local filter = UI.Field(page, 180, L.FILTER)
	filter:SetPoint("LEFT", which, "RIGHT", 8, 0)
	filter:HookScript("OnTextChanged", function(self, user) if user then text = self:GetText():lower() page.fresh = true UI.Refresh() end end)
	local x = filter
	for _, o in ipairs({ { L.WITH_SKILL, function() return skill end, function(v) skill = v end }, { L.WITH_PROFIT, function() return gain end, function(v) gain = v end } }) do
		local t = UI.Toggle(page, o[2], function(v) o[3](v) page.fresh = true page:Refresh() end)
		t:SetPoint("LEFT", x, "RIGHT", 16, 0)
		local s = UI.Text(page, 12, C.muted)
		s:SetPoint("LEFT", t, "RIGHT", 8, 0)
		s:SetWordWrap(false)
		s:SetText(o[1])
		UI.Fit(s, 170)
		x = s
	end

	local rows = UI.Table(page, LEFT, UI.PH - 56, {
		{ title = L.RECIPE, item = true, value = ns.SortName },
		{ title = L.CRAFT_COST, width = 112, align = "RIGHT", text = function(r) return ns.Money(r.cost), C.muted end, value = function(r) return r.cost end },
		{ title = L.PROFIT, width = 112, align = "RIGHT", down = true, text = function(r) return r.profit and ns.Money(r.profit) or "-", colored(r.profit) end, value = function(r) return r.profit end },
		{ title = L.MARGIN, width = 80, align = "RIGHT", down = true, pill = true, text = function(r) return signed(r.margin), colored(r.margin) end, value = function(r) return r.margin end },
	}, {
		sort = 3, down = true, icon = "craft",
		click = function(r) chosen = r.rid page:Refresh() end,
		chosen = function(r) return r.rid == chosen end,
		empty = function() return next(ns.db.recipes) and L.NOTHING_FOUND or L.NO_RECIPES end,
	})
	rows:SetPoint("TOPLEFT", PAD, -46)

	local side = UI.Card(page, RIGHT, UI.PH - 56)
	side:SetPoint("TOPRIGHT", -PAD, -46)
	local hint = UI.Text(side, 12, C.muted, "CENTER")
	hint:SetPoint("CENTER")
	hint:SetWidth(RIGHT - 40)
	hint:SetText(L.CHOOSE_RECIPE)
	local box = CreateFrame("Frame", nil, side)
	box:SetAllPoints()
	local WIDE = RIGHT - 32
	local name = UI.Text(box, 14)
	name:SetPoint("TOPLEFT", 16, -16)
	name:SetWidth(WIDE)
	name:SetWordWrap(false)
	local level = UI.Text(box, 11, C.muted)
	level:SetPoint("TOPLEFT", 16, -36)
	level:SetWidth(WIDE)
	level:SetWordWrap(false)
	local amountText = UI.Text(box, 12, C.muted)
	amountText:SetPoint("TOPLEFT", 16, -68)
	amountText:SetText(L.HOW_OFTEN)
	local amount = UI.NumberField(box, 80, function() page:Refresh() end)
	amount:SetPoint("TOPRIGHT", -16, -60)
	amount:SetText("1")
	local mats = UI.Table(box, WIDE, 282, {
		{ title = L.MATERIAL, item = true },
		{ title = L.HAVE_NEED, width = 72, align = "RIGHT", text = function(r) return r.have .. "/" .. r.need, r.have >= r.need and C.good or C.text end },
	}, { row = 28, click = function(r) UI.ShowItem(r) end })
	mats:SetPoint("TOPLEFT", 16, -100)
	local facts = {}
	for i, key in ipairs({ "CRAFT_COST", "SALE_PRICE", "PROFIT" }) do
		local a, b = UI.Text(box, 12, C.muted), UI.Text(box, 12, C.text, "RIGHT")
		a:SetPoint("BOTTOMLEFT", 16, 166 - i * 21)
		a:SetWordWrap(false)
		a:SetText(L[key])
		b:SetPoint("BOTTOMRIGHT", -16, 166 - i * 21)
		facts[key] = b
	end
	local detail
	local add = UI.Button(box, { text = L.MATS_TO_LIST, icon = "plus", style = "primary", width = WIDE, click = function()
		local n = 0
		for _, m in ipairs(mats.rows) do if m.need > m.have then ns.Lists.Add(m.id, m.need - m.have) n = n + 1 end end
		UI.Status(n > 0 and L.ADDED:format(n .. " " .. L.MATERIAL, ns.Lists.Current().name) or L.HAVE_ALL)
	end })
	add:SetPoint("BOTTOMLEFT", 16, 52)
	local show = UI.Button(box, { text = L.SHOW_OFFERS, width = WIDE, click = function() UI.ShowItem(detail) end })
	show:SetPoint("BOTTOMLEFT", 16, 14)

	function page:Refresh()
		which:Refresh()
		local out = {}
		detail = nil
		for key, r in pairs(ns.db.recipes) do
			if (prof == "" or r.prof == prof) then
				local row = ns.Crafts.Row(key, r)
				if (not skill or row.level and row.level < 3) and (not gain or row.profit and row.profit > 0) and (text == "" or (r.name or ""):lower():find(text, 1, true)) then out[#out + 1] = row end
				if key == chosen then detail = row end
			end
		end
		table.sort(out, function(a, b) return a.rid < b.rid end)
		rows:SetRows(out, not self.fresh)
		self.fresh = nil
		box:SetShown(detail ~= nil) hint:SetShown(detail == nil)
		if not detail then return end
		local d, times = detail, math.max(1, amount:Value())
		local n, _, q = ns.Look(d)
		name:SetText(n .. (d.recipe.count > 1 and " x" .. d.recipe.count or ""))
		name:SetTextColor(ns.QualityColor(q))
		level:SetText(d.prof .. (d.level and "  ·  " .. L["LEVEL_" .. d.level] or ""))
		level:SetTextColor(unpack(d.level and LEVEL[d.level] or C.muted))
		local list = {}
		for i, m in ipairs(d.recipe.mats) do list[i] = { id = m[1], need = m[2] * times, have = ns.Lists.Have(m[1]) } end
		mats:SetRows(list, true)
		facts.CRAFT_COST:SetText(ns.Money(d.cost and d.cost * times))
		facts.SALE_PRICE:SetText(ns.Money(d.sale and d.sale * times))
		facts.PROFIT:SetText(ns.Money(d.profit and d.profit * times))
		facts.PROFIT:SetTextColor(unpack(colored(d.profit)))
		show:SetOn(d.id ~= nil)
	end
end

--------------------------------------------------------------------------------
-- Shopping lists
--------------------------------------------------------------------------------

function UI.Builders.lists(page)
	local L, PAD, INNER = ns.L, UI.PAD, UI.PW - UI.PAD * 2
	local Lists, chosen = ns.Lists, nil
	local which = UI.Dropdown(page, 230, function()
		local items = {}
		for i, l in ipairs(Lists.All()) do items[i] = { i, l.name } end
		return items
	end, function() Lists.All() return ns.db.list end, function(v) ns.db.list, chosen = v, nil page:Refresh() end)
	which:SetPoint("TOPLEFT", PAD, -9)
	local fresh = UI.Field(page, 200, L.LIST_NEW, nil)
	fresh:SetPoint("LEFT", which, "RIGHT", 8, 0)
	fresh:SetMaxLetters(30)
	local function create()
		local n = fresh:GetText():match("^%s*(.-)%s*$")
		if n == "" then UI.Status(L.LIST_NAME) return end
		Lists.New(n)
		fresh:SetText("")
		chosen = nil
	end
	fresh.enter = create
	local plus = UI.Button(page, { icon = "plus", width = 30, tip = L.LIST_NEW, click = create })
	plus:SetPoint("LEFT", fresh, "RIGHT", 6, 0)
	local delete = UI.Button(page, { icon = "trash", width = 30, style = "danger", tip = L.LIST_DELETE, click = function()
		UI.Ask({ title = L.LIST_DELETE, sub = Lists.Current().name, button = L.DELETE, ok = function() Lists.Delete() chosen = nil end })
	end })
	delete:SetPoint("LEFT", plus, "RIGHT", 6, 0)
	local find = UI.Button(page, { text = L.SEARCH_ALL, icon = "buy", style = "primary", width = 190, click = function()
		local ids = {}
		for _, e in ipairs(Lists.Current().items) do ids[#ids + 1] = e.id end
		AH.results = {}
		AH.FindItems(ids)
		UI.Show("buy")
		UI.PageFrame("buy"):ShowResults()
	end })
	find:SetPoint("TOPRIGHT", -PAD, -8)

	local function missing(r) return math.max(0, r.count - r.have) end
	local rows = UI.Table(page, INNER, UI.PH - 100, {
		{ title = L.ITEM, item = true, value = ns.SortName },
		{ title = L.NEED, width = 90, align = "RIGHT", text = function(r) return ns.Number(r.count) end, value = function(r) return r.count end },
		{ title = L.HAVE, width = 90, align = "RIGHT", text = function(r) return ns.Number(r.have), r.have >= r.count and C.good or nil end, value = function(r) return r.have end },
		{ title = L.CHEAPEST, width = 130, align = "RIGHT", text = function(r) return r.min and ns.Money(r.min) or L.NOT_LISTED, not r.min and C.muted or nil end, value = function(r) return r.min end },
		{ title = L.OF_USUAL, width = 90, pill = true, align = "RIGHT", text = function(r) return UI.Percent(r.min, (P.Usual(r.id))) end },
		{ title = L.MISSING_COST, width = 150, align = "RIGHT", text = function(r) return r.cost and ns.Money(r.cost) or "-" end, value = function(r) return r.cost end },
	}, {
		click = function(r, mouse) if chosen == r.id and mouse ~= "RightButton" then UI.ShowItem(r) else chosen = r.id page:Refresh() end end,
		chosen = function(r) return r.id == chosen end, icon = "lists",
		empty = function() return L.LIST_EMPTY end,
	})
	rows:SetPoint("TOPLEFT", PAD, -46)

	local entry
	local add = UI.Field(page, 270, L.LIST_ADD, function(text)
		local id = ns.FindId(text)
		if id then Lists.Add(id, 1) chosen = id page.add:SetText("") else UI.Status(L.NOTHING_FOUND) end
	end)
	add:SetPoint("BOTTOMLEFT", PAD, 10)
	entry = UI.NumberField(page, 74, function(v)
		for _, e in ipairs(Lists.Current().items) do if e.id == chosen then e.count = math.max(1, v) end end
		UI.Refresh()
	end)
	entry:SetPoint("BOTTOMLEFT", PAD + 280, 10)
	local remove = UI.Button(page, { text = L.REMOVE, style = "danger", width = 130, click = function() Lists.Remove(chosen) chosen = nil end })
	remove:SetPoint("LEFT", entry, "RIGHT", 8, 0)
	local show = UI.Button(page, { text = L.SHOW_OFFERS, width = 170, click = function() UI.ShowItem({ id = chosen }) end })
	show:SetPoint("LEFT", remove, "RIGHT", 8, 0)
	local total = UI.Text(page, 13, C.text, "RIGHT")
	total:SetPoint("BOTTOMRIGHT", -PAD, 18)
	page.add = add

	function page:Refresh()
		which:Refresh()
		local out, sum = {}, 0
		for _, e in ipairs(Lists.Current().items) do
			local r = { id = e.id, count = e.count, have = Lists.Have(e.id), min = P.Min(e.id) }
			r.cost = r.min and r.min * missing(r)
			sum = sum + (r.cost or 0)
			out[#out + 1] = r
			if e.id == chosen and not entry:HasFocus() then entry:SetText(tostring(e.count)) end
		end
		rows:SetRows(out, true)
		total:SetText(#out > 0 and L.TOTAL .. ": " .. ns.Money(sum) or "")
		for _, w in ipairs({ entry, remove, show }) do w:SetShown(chosen ~= nil) end
		find:SetOn(AH.open and #out > 0)
	end
end

--------------------------------------------------------------------------------
-- Ledger
--------------------------------------------------------------------------------

function UI.Builders.ledger(page)
	local L, PAD, INNER = ns.L, UI.PAD, UI.PW - UI.PAD * 2
	local days = 7
	local tabs = UI.Tabs(page, { { 1, L.DAYS_1 }, { 7, L.DAYS_7 }, { 30, L.DAYS_30 }, { 9999, L.DAYS_ALL } }, function() return days end, function(v) days = v page.fresh = true page:Refresh() end)
	tabs:SetPoint("TOPLEFT", PAD, -9)
	local cards, wide = {}, (INNER - 30) / 4
	for i, key in ipairs({ "EARNED", "SPENT", "FEES", "BALANCE" }) do
		local c = UI.Card(page, wide, 62)
		c:SetPoint("TOPLEFT", PAD + (i - 1) * (wide + 10), -48)
		local a = UI.Text(c, 11, C.muted)
		a:SetPoint("TOPLEFT", 14, -12)
		a:SetWordWrap(false)
		a:SetText(L[key])
		c.value = UI.Text(c, 17)
		c.value:SetPoint("TOPLEFT", 14, -30)
		cards[key] = c.value
	end
	local graph = UI.Graph(page, INNER, 130)
	graph:SetPoint("TOPLEFT", PAD, -120)
	local KIND = { sale = "KIND_SALE", buy = "KIND_BUY", fee = "KIND_FEE" }
	local rows = UI.Table(page, INNER, UI.PH - 268, {
		{ title = L.ITEM, item = true, value = ns.SortName },
		{ title = L.STATE, width = 110, align = "RIGHT", pill = true, text = function(r) return L[KIND[r.kind] or "KIND_BUY"], r.kind == "sale" and C.good or r.kind == "buy" and C.violet or C.muted end, value = function(r) return r.kind end },
		{ title = L.AMOUNT, width = 80, align = "RIGHT", text = function(r) return ns.Number(r.count) end, value = function(r) return r.count end },
		{ title = L.MONEY, width = 150, align = "RIGHT", down = true, text = function(r) return ns.Money(r.amount), colored(r.amount) end, value = function(r) return r.amount end },
		{ title = L.CHARACTER, width = 120, align = "RIGHT", text = function(r) return r.who, C.muted end, value = function(r) return r.who end },
		{ title = L.WHEN, width = 130, align = "RIGHT", down = true, text = function(r) return ns.Ago(r.at), C.muted end, value = function(r) return r.at end },
	}, { sort = 6, down = true, icon = "ledger", click = function(r) UI.ShowItem(r) end, empty = function() return ns.db.ledger and L.LEDGER_EMPTY or L.LEDGER_OFF end })
	rows:SetPoint("TOPLEFT", PAD, -260)

	function page:Refresh()
		tabs:Refresh()
		local list = ns.Ledger.Entries(days == 1 and ns.Now() - 86400 or ns.Now() - days * 86400)
		local sum, by = { sale = 0, buy = 0, fee = 0 }, {}
		for _, e in ipairs(list) do
			sum[e.kind] = (sum[e.kind] or 0) + e.amount
			local d = ns.Day(e.at)
			by[d] = (by[d] or 0) + e.amount
		end
		local balance = sum.sale + sum.buy + sum.fee
		cards.EARNED:SetText(ns.Money(sum.sale)) cards.SPENT:SetText(ns.Money(-sum.buy)) cards.FEES:SetText(ns.Money(-sum.fee)) cards.BALANCE:SetText(ns.Money(balance))
		for _, v in pairs(cards) do UI.Fit(v, wide - 28, 17) end
		cards.BALANCE:SetTextColor(unpack(colored(balance)))
		local line = {}
		for d, v in pairs(by) do line[#line + 1] = { day = d, price = v } end
		table.sort(line, function(a, b) return a.day < b.day end)
		while #line > 60 do table.remove(line, 1) end
		graph:SetDays(line, nil, ns.Money)
		rows:SetRows(list, not self.fresh)
		self.fresh = nil
	end
end
