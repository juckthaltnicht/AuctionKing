-- Selling from the bags, and the player's own auctions.
local _, ns = ...

local UI, AH, P = ns.UI, ns.AH, ns.Prices
local C = UI.Colors

--------------------------------------------------------------------------------
-- What is in the bags and can be sold
--------------------------------------------------------------------------------

-- all: also what the player has hidden
local function sellable(all)
	local out, by = {}, {}
	for bag = 0, (NUM_TOTAL_EQUIPPED_BAG_SLOTS or 5) do
		for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
			local i = C_Container.GetContainerItemInfo(bag, slot)
			if i and i.itemID and not i.isBound and not i.isLocked and (all or not ns.Hide.Has(i.itemID)) then
				local location = ItemLocation:CreateFromBagAndSlot(bag, slot)
				if not AH.open or C_AuctionHouse.IsSellItemValid(location, false) then
					local key = ns.IsGear(i.itemID) and i.hyperlink or i.itemID
					local e = by[key]
					if e then e.count = e.count + i.stackCount else
						e = { id = i.itemID, link = i.hyperlink, count = i.stackCount, stack = i.stackCount, location = location, bagKey = key }
						by[key], out[#out + 1] = e, e
					end
				end
			end
		end
	end
	return out
end

-- The price the settings ask for, and why. offers: what others want right now (nil while asking)
function ns.Suggest(id, offers)
	local db, L = ns.db, ns.L
	local price, why
	local other, own = offers and offers.other, nil
	for _, r in ipairs(offers and offers.rows or {}) do if r.own and r.unit and (not own or r.unit < own) then own = r.unit end end
	if not offers then other = not ns.IsGear(id) and P.Min(id) or nil end
	if own and (not other or own <= other) then price, why = own, L.WHY_OWN
	elseif other then
		if db.undercut == "match" or offers and offers.goods and db.matchGoods then price, why = other, L.WHY_MATCH
		elseif db.undercut == "percent" then price, why = other * (1 - db.undercutPercent / 100), L.WHY_UNDER
		else price, why = other - db.undercutCopper, L.WHY_UNDER end
	else
		local usual = P.Usual(id)
		if usual then price, why = usual * db.fallback / 100, L.WHY_USUAL end
	end
	local vendor = ns.VendorPrice(id)
	if db.floorVendor and vendor then
		local floor = math.ceil(vendor / (1 - db.cut / 100)) + 1
		if not price or price < floor then price, why = floor, L.WHY_VENDOR end
	end
	if not price then return nil, L.WHY_NONE end
	return AH.Round(price), why
end

-- What is left of a price after the share of the auction house
local function net(price) return price * (1 - ns.db.cut / 100) end

-- What everything in the bags would bring
function UI.BagWorth()
	local sum = 0
	for _, r in ipairs(sellable()) do sum = sum + (P.Min(r.id) or P.Usual(r.id) or 0) * r.count end
	return sum
end

function UI.Builders.sell(page)
	local L, PAD, INNER = ns.L, UI.PAD, UI.PW - UI.PAD * 2
	local LEFT, RIGHT = 500, INNER - 514
	local chosen, offers, touched, reason
	local pick, hide
	local away = false -- shows the hidden items
	-- Selling many: marked[bagKey] = true; run = { n, total, done, sum}
	local marked, run = {}, nil
	local asked = 0 -- when the offers of the chosen item were asked for
	local function count_() local n = 0 for _ in pairs(marked) do n = n + 1 end return n end

	local bags = UI.Table(page, LEFT, UI.PH - 60, {
		{ title = "", width = 32, mark = function(r) return marked[r.bagKey] == true end, toggle = function(r)
			marked[r.bagKey] = not marked[r.bagKey] or nil
			if run then run.total = run.done + count_() end
			page:Refresh()
		end },
		{ title = L.IN_BAGS, item = true, value = ns.SortName },
		{ title = L.AMOUNT, width = 60, align = "RIGHT", down = true, text = function(r) return ns.Number(r.count) end, value = function(r) return r.count end },
		{ title = L.MERCHANT, width = 96, align = "RIGHT", down = true, text = function(r) return r.vendor and ns.Money(r.vendor) or "-", (not r.vendor or r.vendor <= net(r.worth or 0)) and C.muted or C.good end, value = function(r) return r.vendor end },
		{ title = L.WORTH, width = 104, align = "RIGHT", down = true, text = function(r) return r.worth and ns.Money(r.worth) or "-", not r.worth and C.muted or nil end, value = function(r) return r.worth end },
	}, {
		sort = 5, down = true, icon = "bag",
		click = function(r, mouse) if mouse == "RightButton" then hide(r) else pick(r) end end,
		chosen = function(r) return chosen ~= nil and r.bagKey == chosen.bagKey end,
		empty = function() return L.NOTHING_TO_SELL end,
	})
	bags:SetPoint("TOPLEFT", PAD, -8)

	local side = UI.Card(page, RIGHT, UI.PH - 18)
	side:SetPoint("TOPRIGHT", -PAD, -8)
	local hint = UI.Text(side, 13, C.muted, "CENTER")
	hint:SetPoint("CENTER")
	hint:SetWidth(RIGHT - 60)
	local form = CreateFrame("Frame", nil, side)
	form:SetAllPoints()
	local WIDE = RIGHT - 32
	local icon = UI.ItemIcon(form, 40)
	icon:SetPoint("TOPLEFT", 16, -16)
	local hover = CreateFrame("Frame", nil, form)
	hover:SetPoint("TOPLEFT", 10, -10)
	hover:SetSize(WIDE - 36, 50)
	hover:EnableMouse(true)
	hover:SetScript("OnEnter", function(self) if chosen then UI.ItemTip(self, chosen, "ANCHOR_LEFT") end end)
	hover:SetScript("OnLeave", function() GameTooltip:Hide() end)
	local name = UI.Text(form, 15)
	name:SetPoint("TOPLEFT", 66, -18)
	name:SetWidth(WIDE - 86)
	name:SetWordWrap(false)
	local usualText = UI.Text(form, 11, C.muted)
	usualText:SetPoint("TOPLEFT", 66, -39)
	usualText:SetWidth(WIDE - 86)
	usualText:SetWordWrap(false)
	local off = UI.Button(form, { icon = "close", width = 28, height = 28, tip = L.HIDE_TIP, click = function() hide(chosen) end })
	off:SetPoint("TOPRIGHT", -16, -18)

	local function label(text, y, other)
		local t = UI.Text(form, 12, C.muted)
		t:SetPoint("TOPLEFT", 16, y - 8)
		t:SetText(text)
		t:SetWordWrap(false)
		UI.Fit(t, WIDE - other - 8)
		return t
	end
	label(L.PRICE_EACH, -72, 238)
	local price = UI.MoneyField(form, function() touched = true page:Refresh() end)
	price:SetPoint("TOPRIGHT", -16, -72)
	local why = UI.Text(form, 11, C.muted, "RIGHT")
	why:SetPoint("TOPRIGHT", -16, -106)
	why:SetWidth(WIDE)
	why:SetWordWrap(false)
	label(L.AMOUNT, -126, 168)
	local amount = UI.NumberField(form, 96, function() page:Refresh() end)
	amount:SetPoint("TOPRIGHT", -88, -126)
	local all = UI.Button(form, { text = L.ALL, width = 66, click = function() amount:SetText(tostring(chosen.max)) page:Refresh() end })
	all:SetPoint("TOPRIGHT", -16, -126)
	local spans = {}
	for i, hours in ipairs(ns.HOURS) do spans[i] = { i, L.T_HOUR:format(hours), L["DURATION_" .. i] } end
	local duration = UI.Tabs(form, spans, function() return ns.db.duration end, function(v) ns.Set("duration", v) end)
	label(L.DURATION, -164, duration:GetWidth())
	duration:SetPoint("TOPRIGHT", -16, -165)

	local lines = {}
	for i, key in ipairs({ "TOTAL", "DEPOSIT", "YOU_GET" }) do
		local a, b = UI.Text(form, 12, C.muted), UI.Text(form, i == 3 and 14 or 12, C.text, "RIGHT")
		a:SetPoint("TOPLEFT", 16, -184 - i * 19)
		a:SetWordWrap(false)
		a:SetText(L[key])
		b:SetPoint("TOPRIGHT", -16, -184 - i * 19)
		lines[key] = b
	end
	local compare = UI.Compare(form, WIDE)
	compare:SetPoint("TOPLEFT", 16, -262)
	local alarm = UI.Text(form, 11, C.danger, "CENTER")
	alarm:SetPoint("TOPLEFT", 16, -328)
	alarm:SetWidth(WIDE)
	alarm:SetWordWrap(false)
	local post
	local sell = UI.Button(form, { text = L.POST, icon = "sell", style = "primary", width = WIDE, height = 36, click = function() post() end })
	sell:SetPoint("TOPLEFT", 16, -345)
	sell:HookScript("OnEnter", function() AH.Hold(10) end) -- a click is likely
	AH.Selling = function() return page:IsVisible() end

	local others = UI.Table(form, WIDE, UI.PH - 18 - 396, {
		{ title = L.OTHERS, text = function(r) return r.unit and ns.Money(r.unit, true) or L.ONLY_BID, r.own and C.accent or nil end },
		{ title = L.AMOUNT, width = 80, align = "RIGHT", text = function(r) return ns.Number(r.count) end },
		{ title = "", width = 90, align = "RIGHT", text = function(r) return r.own and L.YOURS or "", C.accent end },
	}, {
		row = 26,
		click = function(r) if r.unit then price:SetValue(r.unit) touched = true page:Refresh() end end,
		empty = function() return offers and L.NO_OTHERS or AH.open and L.SEARCHING or "" end,
	})
	others:SetPoint("TOPLEFT", 16, -390)

	-- One auction needs one click. The next marked item is chosen on its own.
	local following
	local skip = UI.Button(form, { text = L.SKIP, width = 96, height = 36, click = function()
		marked[chosen.bagKey] = nil
		run.total = run.total - 1
		following()
	end })
	skip:SetPoint("TOPRIGHT", -16, -345)
	local function upcoming()
		for _, r in ipairs(bags.rows) do if marked[r.bagKey] then return r end end
	end
	local function finished()
		if run and run.done > 0 then UI.Status(L.RUN_DONE:format(run.done, ns.Money(run.sum))) end
		run = nil
	end
	following = function()
		local r = upcoming()
		if not r then finished() chosen, offers = nil, nil end
		pick(r)
	end
	local start = UI.Button(page, { text = L.SELL_MARKED, icon = "sell", style = "primary", width = 176, tip = L.SELL_MARKED_TIP, click = function()
		run = { done = 0, sum = 0, total = count_() }
		following()
	end })
	start:SetPoint("BOTTOMLEFT", PAD + LEFT - 176, 9)
	local finish = UI.Button(page, { text = L.RUN_END, icon = "close", width = 176, click = function() finished() page:Refresh() end })
	finish:SetPoint("BOTTOMLEFT", PAD + LEFT - 176, 9)
	local good = UI.Button(page, { text = L.MARK_GOOD, width = 166, tip = L.MARK_GOOD_TIP, click = function()
		if next(marked) then marked = {} else
			for _, r in ipairs(bags.rows) do
				local here = net(r.worth or 0)
				if here > (r.vendor or 0) and here > (r.dust or 0) then marked[r.bagKey] = true end
			end
		end
		page:Refresh()
	end })
	good:SetPoint("BOTTOMLEFT", PAD, 9)

	-- What the player never wants to sell
	hide = function(r)
		ns.Hide.Set(r.id, true)
		UI.Status(L.HIDDEN_DONE:format((ns.Look(r))))
		local was = chosen and chosen.id == r.id
		for _, row in ipairs(bags.rows) do
			if row.id == r.id and marked[row.bagKey] then
				marked[row.bagKey] = nil
				if run then run.total = run.total - 1 end
			end
		end
		if was and run then following() return end
		if was then chosen, offers = nil, nil end
		page:Refresh()
	end
	local function turn(r) if r.hidden then ns.Hide.Set(r.id) page:Refresh() else hide(r) end end
	local gone = UI.Table(page, LEFT, UI.PH - 60, {
		{ title = "", width = 32, mark = function(r) return r.hidden end, toggle = function(r) turn(r) end },
		{ title = L.IN_BAGS, item = true, value = ns.SortName },
		{ title = L.AMOUNT, width = 70, align = "RIGHT", text = function(r) return r.count > 0 and ns.Number(r.count) or "-", C.muted end, value = function(r) return r.count end },
		{ title = "", width = 150, align = "RIGHT", pill = true, text = function(r) return r.hidden and L.HIDDEN_ITEMS or L.VISIBLE, r.hidden and C.accent or C.good end, value = function(r) return r.hidden and 0 or 1 end },
	}, {
		sort = 2, icon = "bag",
		click = function(r) turn(r) end,
		empty = function() return L.NOTHING_TO_SELL end,
	})
	gone:SetPoint("TOPLEFT", PAD, -8)
	local add
	add = UI.Field(page, 316, L.LIST_ADD, function(text)
		local id, want = ns.FindId(text), ns.Lower(text):match("^%s*(.-)%s*$")
		if want ~= "" then
			for _, r in ipairs(sellable(true)) do if ns.Lower((ns.Look(r))):find(want, 1, true) then id = r.id break end end
		end
		if not id then UI.Status(L.NOTHING_FOUND) return end
		add:SetText("")
		hide({ id = id })
	end)
	add:SetPoint("BOTTOMLEFT", PAD, 9)
	local eye = UI.Button(page, { text = L.HIDE_PICK, width = 142, tip = L.HIDE_PICK_TIP, click = function() away = true page:Refresh() end })
	eye:SetPoint("BOTTOMLEFT", PAD + 174, 9)
	local back = UI.Button(page, { text = L.BACK, icon = "back", width = 176, click = function() away = false page:Refresh() end })
	back:SetPoint("BOTTOMLEFT", PAD + LEFT - 176, 9)

	local function suggest()
		if touched or not chosen then return end
		local p
		p, reason = ns.Suggest(chosen.id, offers)
		price:SetValue(p or 0)
	end

	pick = function(r)
		chosen, offers, touched = r, nil, nil
		if not r then page:Refresh() return end
		r.max = r.count
		if AH.open and C_Item.DoesItemExist(r.location) then
			r.goods = AH.IsGoods(r.location)
			r.key = C_AuctionHouse.GetItemKeyFromItem(r.location)
			local n = C_AuctionHouse.GetAvailablePostCount(r.location)
			if n and n > 0 then r.max = n end
			if r.goods == nil then
				local info = C_AuctionHouse.GetItemKeyInfo(r.key)
				r.goods = info and info.isCommodity or false
			end
			local function take(o)
				offers = o
				r.goods = o.goods
				suggest()
				page:Refresh()
			end
			asked = GetTime()
			C_Timer.After(4.1, function() if chosen == r and not offers then page:Refresh() end end) -- no answer
			AH.Search("sell", r.key, function(o) if chosen == r then take(o) end end)
		end
		amount:SetText(tostring(ns.db.fullStack and r.max or 1))
		suggest()
		page:Refresh()
	end

	-- Merchant, disenchanting or auction house: a sentence, whether the auction house is the worse choice, and whether
	-- disenchanting is the best
	local function versus()
		local vendor, unit, n = ns.VendorPrice(chosen.id), price:Value(), math.max(1, amount:Value())
		local dust = ns.Dust(chosen.id)
		if dust and unit > 0 and dust > net(unit) and dust > (vendor or 0) then return L.DUST_MORE:format(ns.Money(math.floor((dust - net(unit)) * n + 0.5))), true, true end
		if not vendor or unit <= 0 then return "" end
		local more = math.floor((vendor - net(unit)) * n + 0.5)
		if more > 0 then return L.VENDOR_MORE:format(ns.Money(more)), true end
		-- nobody buys above the cheapest offer
		local other = offers and offers.other
		if other and other < unit and net(other) < vendor then return L.OTHERS_BELOW, true end
		if more == 0 then return L.SAME end
		return L.AH_MORE:format(ns.Money(-more)), false
	end

	local function problem()
		local unit, n = price:Value(), amount:Value()
		if unit <= 0 or n <= 0 or n > chosen.max then return n > chosen.max and L.TOO_MANY:format(chosen.max) or "", true end
		local usual, days = P.Usual(chosen.id)
		if usual and days > 0 and unit < usual * ns.db.warnLow / 100 then return L.WARN_LOW:format(math.floor(unit / usual * 100)) end
	end

	post = function()
		local r = chosen
		if not r or not AH.open then return end
		if not C_Item.DoesItemExist(r.location) or C_Item.GetItemID(r.location) ~= r.id then pick(nil) return end
		local p = { location = r.location, id = r.id, goods = r.goods, duration = ns.db.duration, count = amount:Value(), unit = AH.Round(price:Value()) }
		local b = page.blocked
		page.blocked = nil
		if b and b.id == p.id and b.count == p.count and b.unit == p.unit and b.duration == p.duration then -- already agreed to
			if b.step == "ConfirmPost" then AH.ConfirmPost(b) else AH.Post(p) end
			return
		end
		local note, button = problem(), L.POST
		local text, better, dust = versus()
		local merchant = better and not dust
		if merchant and ns.db.warnSellVendor or dust and ns.db.warnSellDust and ns.CanDisenchant() then note, button = text .. "\n" .. L.REALLY_SELL, L.SELL_ANYWAY end
		if note or ns.db.confirmPost then
			UI.Ask({ row = r, sub = L.POST_ASK:format(ns.Number(p.count), ns.Money(p.unit, true)), big = ns.Money(p.unit * p.count, true), note = note, button = button, wait = true, ok = function() AH.Post(p) end })
		else AH.Post(p) end
	end

	function page:Refresh()
		local rows, here = sellable(), {}
		for _, r in ipairs(rows) do
			here[r.bagKey] = true
			r.dust = ns.Dust(r.id)
			if r.dust then r.dust = r.dust * r.count end
			local unit = P.Min(r.id) or P.Usual(r.id)
			local vendor = ns.VendorPrice(r.id)
			r.worth, r.vendor = unit and unit * r.count, vendor and vendor * r.count
		end
		for key in pairs(marked) do if not here[key] then marked[key] = nil end end
		bags:SetRows(rows, true)
		local many = count_()
		start:SetShown(not run and not away) finish:SetShown(run ~= nil and not away)
		bags:SetShown(not away) good:SetShown(not away) eye:SetShown(not away)
		gone:SetShown(away) add:SetShown(away) back:SetShown(away)
		local hidden = ns.Hide.All()
		eye:SetLabel(#hidden > 0 and L.HIDE_PICK .. " (" .. #hidden .. ")" or L.HIDE_PICK)
		if away then
			-- everything in the bags, and what is hidden but not with the player
			local by, list = {}, {}
			for _, r in ipairs(sellable(true)) do
				local e = by[r.id]
				if e then e.count = e.count + r.count else
					e = { id = r.id, count = r.count, hidden = ns.Hide.Has(r.id) }
					by[r.id], list[#list + 1] = e, e
				end
			end
			for _, id in ipairs(hidden) do if not by[id] then list[#list + 1] = { id = id, count = 0, hidden = true } end end
			gone:SetRows(list, true)
		end
		start:SetOn(AH.open and many > 0)
		start:SetLabel(many > 0 and L.SELL_MARKED .. " (" .. many .. ")" or L.SELL_MARKED)
		good:SetOn(#rows > 0 and not run)
		good:SetLabel(next(marked) and L.UNMARK or L.MARK_GOOD)
		if chosen then
			local still
			for _, r in ipairs(rows) do if r.bagKey == chosen.bagKey then still = r end end
			if not still then chosen, offers = nil, nil
				if self.next then
					self.next = nil
					if rows[1] then pick(rows[1]) return end
				end
			end
		end
		form:SetShown(chosen ~= nil and not away)
		hint:SetText(away and L.HIDE_PICK_TIP or chosen and "" or AH.open and L.CHOOSE_ITEM .. "\n\n" .. L.HIDE_HINT or L.SELL_AWAY)
		if not chosen or away then return end
		local n, i, q = ns.Look(chosen)
		icon:SetItem(i, q)
		name:SetText(n)
		name:SetTextColor(ns.QualityColor(q))
		local usual = P.Usual(chosen.id)
		usualText:SetText(L.USUAL .. ": " .. ns.Money(usual))
		why:SetText(touched and "" or reason or "")
		duration:Refresh()
		local unit, count = price:Value(), amount:Value()
		local fee = AH.open and count > 0 and count <= chosen.max and chosen.goods ~= nil and C_Item.DoesItemExist(chosen.location) and AH.Deposit(chosen.location, chosen.id, chosen.goods, ns.db.duration, count) or 0
		lines.TOTAL:SetText(ns.Money(unit * count, true))
		lines.DEPOSIT:SetText(ns.Money(fee, true))
		lines.YOU_GET:SetText(ns.Money(net(unit * count), true))
		local vendor = ns.VendorPrice(chosen.id)
		local dust, sentence, better = ns.Dust(chosen.id), versus()
		compare:Set(L.VENDOR, vendor and ns.Money(vendor * math.max(1, count)) or "-", sentence, better, dust and dust * math.max(1, count))
		local text, stop = problem()
		alarm:SetText(text or "")
		UI.Fit(alarm, WIDE, 11)
		local busy = AH.posting ~= nil and not AH.posting.asking
		local going = run ~= nil and marked[chosen.bagKey] == true
		skip:SetShown(going)
		sell:SetLabel(going and L.RUN_POST:format(run.done + 1, run.total) or L.POST, going and WIDE - 104 or WIDE)
		sell:SetOn(AH.open and not stop and not busy and (offers ~= nil or GetTime() - asked > 4))
		others:SetRows(offers and offers.rows or {}, true)
	end

	ns.Listen("POST_ASK", function(p)
		UI.Ask({ row = { id = p.id }, sub = L.POST_ASK:format(ns.Number(p.count), ns.Money(p.unit, true)), big = ns.Money(p.unit * p.count, true), note = L.POST_WARNING, button = L.SELL_ANYWAY, ok = function() AH.ConfirmPost(p) end, cancel = function() AH.CancelPost() page:Refresh() end })
	end)
	ns.Listen("POSTED", function(p)
		UI.Status(L.POSTED:format((ns.Look({ id = p.id }))))
		if not chosen or chosen.id ~= p.id then return end
		if run and marked[chosen.bagKey] then
			run.done, run.sum = run.done + 1, run.sum + p.unit * p.count
			marked[chosen.bagKey] = nil
			following()
			return
		end
		if p.count >= chosen.count then
			if ns.db.nextItem then page.next = true else chosen = nil end
		else touched = nil end
		UI.Refresh()
	end)
	ns.Listen("POST_BLOCKED", function(p) page.blocked = p C_Timer.After(0, function() page:Refresh() end) end)
	ns.Listen("POST_FAILED", function(text) UI.Status(text or L.POST_FAILED) UI.Refresh() end)
	ns.Listen("CLOSE", function() chosen, offers, run, marked = nil, nil, nil, {} end)
end

--------------------------------------------------------------------------------
-- Own auctions and bids
--------------------------------------------------------------------------------

function UI.Builders.mine(page)
	local L, PAD, INNER = ns.L, UI.PAD, UI.PW - UI.PAD * 2
	local view, chosen = "auctions", nil

	local tabs = UI.Tabs(page, { { "auctions", L.MY_AUCTIONS }, { "bids", L.MY_BIDS } }, function() return view end, function(v) view, chosen = v, nil page:Refresh() end)
	tabs:SetPoint("TOPLEFT", PAD, -9)
	local info = UI.Text(page, 12, C.muted, "RIGHT")
	info:SetPoint("TOPRIGHT", -PAD, -16)
	info:SetWidth(INNER - 330)
	info:SetWordWrap(false)

	local function status(a)
		if a.sold then return L.SOLD, C.good end
		if a.bidder then return L.HAS_BID, C.gold end
		local u = AH.Undercut(a)
		if u then return L.UNDERCUT, C.danger end
		if u == false then return L.CHEAPEST_IS_YOU, C.good end
		return a.checked == nil and "-" or "", C.muted
	end
	local auctions = UI.Table(page, INNER, UI.PH - 100, {
		{ title = L.ITEM, item = true, value = ns.SortName },
		{ title = L.AMOUNT, width = 80, align = "RIGHT", text = function(r) return ns.Number(r.count) end, value = function(r) return r.count end },
		{ title = L.PRICE_EACH, width = 130, align = "RIGHT", text = function(r) return ns.Money(r.unit or r.bid) end, value = function(r) return r.unit or r.bid end },
		{ title = L.OTHERS, width = 130, align = "RIGHT", text = function(r) local m = r.checked and r.other or not r.checked and not ns.IsGear(r.id) and P.Min(r.id) or nil return ns.Money(m), C.muted end },
		{ title = L.TIME_LEFT, width = 100, align = "RIGHT", text = function(r) return r.sold and "" or UI.TimeLeft(r), C.muted end, value = function(r) return r.left end },
		{ title = L.STATE, width = 130, align = "RIGHT", pill = true, text = status, value = function(r) return (status(r)) end },
	}, {
		click = function(r) chosen = r page:Refresh() end,
		chosen = function(r) return chosen ~= nil and r.auctionID == chosen.auctionID end,
		icon = "mine", empty = function() return AH.open and L.NO_AUCTIONS or L.NEED_AH end,
	})
	auctions:SetPoint("TOPLEFT", PAD, -46)
	local bids = UI.Table(page, INNER, UI.PH - 100, {
		{ title = L.ITEM, item = true, value = ns.SortName },
		{ title = L.CURRENT_BID, width = 140, align = "RIGHT", text = function(r) return ns.Money(r.bid) end, value = function(r) return r.bid end },
		{ title = L.BUYOUT, width = 140, align = "RIGHT", text = function(r) return ns.Money(r.buyout) end, value = function(r) return r.buyout end },
		{ title = L.TIME_LEFT, width = 110, align = "RIGHT", text = function(r) return UI.TimeLeft(r), C.muted end },
		{ title = L.STATE, width = 130, align = "RIGHT", pill = true, text = function(r) if r.high then return L.HIGHEST, C.good end return L.OUTBID, C.danger end },
	}, { click = function(r) UI.ShowItem(r) end, icon = "mine", empty = function() return AH.open and L.NO_BIDS or L.NEED_AH end })
	bids:SetPoint("TOPLEFT", PAD, -46)

	local bar = CreateFrame("Frame", nil, page)
	bar:SetPoint("BOTTOMLEFT", PAD, 10)
	bar:SetSize(INNER, 32)
	local function cancel(a)
		local cost = C_AuctionHouse.GetCancelCost and C_AuctionHouse.GetCancelCost(a.auctionID) or 0
		local function go() if AH.Cancel(a.auctionID) then chosen = nil end end
		UI.Ask({ row = a, sub = L.CANCEL_ASK, big = ("%s x %s"):format(ns.Number(a.count), ns.Money(a.unit or a.bid)), note = cost > 0 and L.CANCEL_COST:format(ns.Money(cost, true)) or nil, button = L.TAKE_BACK, wait = true, ok = go })
	end
	local check = UI.Button(bar, { text = L.CHECK, icon = "scan", style = "primary", width = 206, tip = L.CHECK_TIP, click = function() AH.CheckOwned() end })
	check:SetPoint("LEFT")
	local next_ = UI.Button(bar, { text = L.NEXT_UNDERCUT, width = 262, tip = L.NEXT_UNDERCUT_TIP, click = function()
		for _, a in ipairs(auctions.rows) do if AH.Undercut(a) and not a.bidder then chosen = a cancel(a) return end end
	end })
	next_:SetPoint("LEFT", check, "RIGHT", 8, 0)
	local take = UI.Button(bar, { text = L.TAKE_BACK, style = "danger", width = 180, click = function() cancel(chosen) end })
	take:SetPoint("RIGHT")
	local look = UI.Button(bar, { text = L.SHOW_OFFERS, width = 180, click = function() UI.ShowItem(chosen) end })
	look:SetPoint("RIGHT", take, "LEFT", -8, 0)

	function page:Open() if AH.open then AH.LoadOwned() end end
	ns.Listen("CLOSE", function() chosen = nil end)
	function page:Refresh()
		tabs:Refresh()
		auctions:SetShown(view == "auctions") bids:SetShown(view == "bids") bar:SetShown(view == "auctions")
		if view == "bids" then bids:SetRows(AH.bids, true) info:SetText("") return end
		auctions:SetRows(AH.owned, true)
		local worth, sold, under = 0, 0, 0
		for _, a in ipairs(AH.owned) do
			local v = (a.unit or a.bid or 0) * a.count
			if a.sold then sold = sold + v else worth = worth + v end
			if AH.Undercut(a) then under = under + 1 end
		end
		info:SetText(#AH.owned > 0 and L.MINE_INFO:format(ns.Money(worth), ns.Money(sold), under) or "")
		check.label:SetText(AH.checking and L.CHECKING:format(math.floor(AH.checking * 100)) or L.CHECK)
		check:SetOn(AH.open and #AH.owned > 0 and not AH.checking)
		next_:SetOn(under > 0)
		take:SetOn(chosen ~= nil and not chosen.sold)
		look:SetOn(chosen ~= nil)
	end
	ns.Listen("POSTED", function() if AH.open and UI.page == "mine" then AH.LoadOwned() end end)
end
