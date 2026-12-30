-- The page of the bargain alarm, and the message that appears when something was found.
local _, ns = ...

local UI, AH, P, Watch = ns.UI, ns.AH, ns.Prices, ns.Watch
local C = UI.Colors
local COLOR = { wish = C.accent, vendor = C.good, dust = C.violet, usual = C.good }

local function reason(r) return ns.L["WHY_HIT_" .. r.why], COLOR[r.why] end

local toast
-- Shows a hit above everything for a few seconds. A click opens the offers.
function UI.Toast(h)
	if not toast then
		toast = CreateFrame("Button", nil, UIParent)
		toast:SetSize(340, 62)
		toast:SetPoint("TOP", 0, -90)
		toast:SetFrameStrata("DIALOG")
		toast:SetFrameLevel(200)
		UI.Shadow(toast, 0.8)
		UI.Sliced(toast, "card", C.panel, "BACKGROUND", 0)
		UI.Sliced(toast, "cardline", C.accent, "BORDER", 0, 0.8)
		toast.icon = UI.ItemIcon(toast, 38)
		toast.icon:SetPoint("LEFT", 14, 0)
		toast.name = UI.Text(toast, 13)
		toast.name:SetPoint("TOPLEFT", 64, -13)
		toast.name:SetWidth(262)
		toast.name:SetWordWrap(false)
		toast.text = UI.Text(toast, 11, C.muted)
		toast.text:SetPoint("TOPLEFT", 64, -34)
		toast.text:SetWidth(262)
		toast.text:SetWordWrap(false)
		toast:SetScript("OnClick", function()
			toast:Hide()
			if UI.gameWindow then UI.ShowOurs() end
			UI.ShowItem(toast.hit)
		end)
	end
	local name, icon, quality = ns.Look(h)
	toast.hit = h
	toast.icon:SetItem(icon, quality)
	toast.name:SetText(name)
	toast.name:SetTextColor(ns.QualityColor(quality))
	toast.text:SetText((reason(h)) .. ": " .. ns.Money(h.min, true) .. (h.profit > 0 and "  |cff40dcaa+" .. ns.Money(h.profit) .. "|r" or ""))
	UI.Fit(toast.text, 262, 11)
	toast:Show()
	UI.Move(toast, 0.2, function(p) toast:SetAlpha(p) end)
	local at = GetTime()
	toast.at = at
	C_Timer.After(8, function() if toast.at == at then toast:Hide() end end)
end
ns.Listen("CLOSE", function() if toast then toast:Hide() end end)

-- Asks for the price at which the alarm goes off for an item. It starts a little below the usual price.
function UI.AskWish(row)
	local L, id = ns.L, row.id
	local usual, min = P.Usual(id), P.Min(id)
	UI.Ask({
		row = row, sub = L.CHEAPEST .. ": " .. (min and ns.Money(min) or L.NOT_LISTED) .. "   " .. L.USUAL .. ": " .. ns.Money(usual),
		price = ns.db.wishes[id] or usual and AH.Round(usual * 0.8) or min or 0, note = L.WISH_ASK, button = L.WISH_SET,
		ok = function(price)
			Watch.Wish(id, price)
			UI.Status(L.WISH_SAVED:format((ns.Look(row)), ns.Money(price)))
			UI.Refresh()
		end,
	})
end

function UI.Builders.watch(page)
	local L, PAD, INNER = ns.L, UI.PAD, UI.PW - UI.PAD * 2
	local view, chosen = "hits", nil

	local tabs = UI.Tabs(page, { { "hits", L.HITS }, { "wishes", L.WISHES } }, function() return view end, function(v) view = v page:Refresh() end)
	tabs:SetPoint("TOPLEFT", PAD, -9)
	local go = UI.Button(page, { text = L.WATCH_START, icon = "watch", style = "primary", width = 190, click = function() Watch.Set(true) page:Refresh() end })
	go:SetPoint("TOPRIGHT", -PAD, -8)
	local stop = UI.Button(page, { text = L.WATCH_STOP, icon = "close", width = 190, click = function() Watch.Set(false) page:Refresh() end })
	stop:SetPoint("TOPRIGHT", -PAD, -8)
	local gear = UI.Button(page, { icon = "gear", width = 30, tip = L.PAGE_gear, click = function() UI.Show("gear") UI.PageFrame("gear"):Jump("ALARM") end })
	gear:SetPoint("RIGHT", go, "LEFT", -8, 0)
	local found, look -- ids that match the search
	look = UI.Field(page, 230, L.WATCH_SEARCH, function() if found and found[1] then page:Wish(found[1]) end end)
	look:SetPoint("RIGHT", gear, "LEFT", -8, 0)
	local typed = ns.Soon(0.2, function()
		local text = look:GetText()
		found = #text >= 2 and ns.FindItems(text, 100) or nil
		if found then view = "wishes" end
		page:Refresh()
	end)
	look:HookScript("OnTextChanged", function(_, user) if user then typed() end end)
	local about = UI.Text(page, 11, C.muted)
	about:SetPoint("TOPLEFT", PAD, -48)
	about:SetWidth(INNER)
	about:SetWordWrap(false)

	local hits = UI.Table(page, INNER, UI.PH - 78, {
		{ title = L.ITEM, item = true, value = ns.SortName },
		{ title = L.REASON, width = 130, align = "RIGHT", pill = true, text = reason, value = function(r) return r.why end },
		{ title = L.CHEAPEST, width = 116, align = "RIGHT", text = function(r) return ns.Money(r.min) end, value = function(r) return r.min end },
		{ title = L.WORTH, width = 116, align = "RIGHT", text = function(r) return ns.Money(r.value), C.muted end, value = function(r) return r.value end },
		{ title = L.PROFIT, width = 116, align = "RIGHT", down = true, text = function(r) return r.profit > 0 and "+" .. ns.Money(r.profit) or "-", r.profit > 0 and C.good or C.muted end, value = function(r) return r.profit end },
		{ title = L.FOUND, width = 120, align = "RIGHT", down = true, text = function(r) return ns.Ago(r.at), C.muted end, value = function(r) return r.at end },
	}, {
		sort = 6, down = true, icon = "watch",
		click = function(r) UI.ShowItem(r) end,
		empty = function() return not AH.open and L.NEED_AH or Watch.on and L.HITS_NONE or L.HITS_OFF end,
	})
	hits:SetPoint("TOPLEFT", PAD, -72)

	local wishes = CreateFrame("Frame", nil, page)
	wishes:SetPoint("TOPLEFT", 0, 0)
	wishes:SetSize(UI.PW, UI.PH)
	local rows = UI.Table(wishes, INNER, UI.PH - 126, {
		{ title = L.ITEM, item = true, value = ns.SortName },
		{ title = L.WISH, width = 150, align = "RIGHT", text = function(r) return r.wish and ns.Money(r.wish, true) or "-", r.wish and C.accent or C.muted end, value = function(r) return r.wish end },
		{ title = L.CHEAPEST, width = 150, align = "RIGHT", text = function(r) return r.min and ns.Money(r.min, true) or L.NOT_LISTED, r.min and r.wish and r.min <= r.wish and C.good or not r.min and C.muted or nil end, value = function(r) return r.min end },
		{ title = L.USUAL, width = 150, align = "RIGHT", text = function(r) return ns.Money((P.Usual(r.id))), C.muted end, value = function(r) return (P.Usual(r.id)) end },
	}, {
		icon = "watch",
		click = function(r, mouse) if chosen == r.id and mouse ~= "RightButton" then UI.ShowItem(r) else page:Wish(r.id) end end,
		chosen = function(r) return r.id == chosen end,
		empty = function() return found and L.NOTHING_FOUND or L.WISHES_EMPTY end,
	})
	rows:SetPoint("TOPLEFT", PAD, -72)

	local price, save
	local icon = UI.ItemIcon(wishes, 28)
	icon:SetPoint("BOTTOMLEFT", PAD, 11)
	local name = UI.Text(wishes, 13)
	name:SetPoint("BOTTOMLEFT", PAD + 38, 18)
	name:SetWidth(212)
	name:SetWordWrap(false)
	price = UI.MoneyField(wishes, function() page:Refresh() end)
	price:SetPoint("BOTTOMLEFT", PAD + 260, 10)
	save = UI.Button(wishes, { text = L.WISH_SET, icon = "check", style = "primary", width = 190, click = function()
		Watch.Wish(chosen, price:Value())
		UI.Status(L.WISH_SAVED:format((ns.Look({ id = chosen })), ns.Money(price:Value())))
		found = nil
		look:SetText("")
		page:Refresh()
	end })
	save:SetPoint("LEFT", price, "RIGHT", 10, 0)
	local remove = UI.Button(wishes, { text = L.REMOVE, style = "danger", width = 130, click = function()
		Watch.Wish(chosen)
		chosen = nil
		page:Refresh()
	end })
	remove:SetPoint("BOTTOMRIGHT", -PAD, 10)

	-- Prepares the wish for an item; the price starts a little below the usual one.
	function page:Wish(id)
		view, chosen = "wishes", id
		local usual = P.Usual(id)
		price:SetValue(ns.db.wishes[id] or usual and AH.Round(usual * 0.8) or P.Min(id) or 0)
		self:Refresh()
	end

	function page:Refresh()
		tabs:Refresh()
		hits:SetShown(view == "hits") wishes:SetShown(view == "wishes")
		go:SetShown(not Watch.on) stop:SetShown(Watch.on == true)
		go:SetOn(AH.open)
		about:SetText(view == "wishes" and L.ABOUT_wishes or Watch.on and (Watch.Waiting() and L.WATCH_WAITS or L.WATCH_ON:format(Watch.rounds + 1, ns.Number(Watch.checked))) or L.ABOUT_watch)
		UI.Fit(about, INNER, 11)
		if view == "hits" then hits:SetRows(Watch.hits, true) return end
		local out = {}
		if found then for i, id in ipairs(found) do out[i] = { id = id, wish = ns.db.wishes[id], min = P.Min(id) } end else
			for id, wish in pairs(ns.db.wishes) do out[#out + 1] = { id = id, wish = wish, min = P.Min(id) } end
			table.sort(out, function(a, b) return a.id < b.id end)
		end
		icon:SetShown(chosen ~= nil) price:SetShown(chosen ~= nil) save:SetShown(chosen ~= nil) remove:SetShown(chosen ~= nil)
		name:SetWidth(chosen and 212 or INNER)
		name:SetPoint("BOTTOMLEFT", chosen and PAD + 38 or PAD, 18)
		if chosen then
			local n, i, quality = ns.Look({ id = chosen })
			icon:SetItem(i, quality)
			name:SetText(n)
			name:SetTextColor(ns.QualityColor(quality))
		else
			name:SetText(L.WISH_PICK)
			name:SetTextColor(unpack(C.muted))
		end
		rows:SetRows(out, true)
		save:SetOn(chosen ~= nil and price:Value() > 0)
		remove:SetOn(chosen ~= nil and ns.db.wishes[chosen] ~= nil)
	end
	C_Timer.NewTicker(1, function() if Watch.on and page:IsVisible() then page:Refresh() end end)
end
