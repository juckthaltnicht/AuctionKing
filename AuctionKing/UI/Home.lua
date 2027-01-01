-- The first page: search, money, the best deals, what is rising.
local _, ns = ...

local UI, AH, P = ns.UI, ns.AH, ns.Prices
local C = UI.Colors

function UI.Builders.home(page)
	local L, PAD, INNER, GAP = ns.L, UI.PAD, UI.PW - UI.PAD * 2, 12

	---- Greeting and search
	local top = UI.Card(page, INNER, 150)
	top:SetPoint("TOPLEFT", PAD, -8)
	local hero = top:CreateTexture(nil, "ARTWORK")
	hero:SetTexture(ns.HERO)
	hero:SetSize(352, 146)
	hero:SetTexCoord(0, 1, 0.06, 0.89)
	hero:SetPoint("RIGHT", -10, 0)
	local hello = UI.Text(top, 22)
	hello:SetPoint("TOPLEFT", 24, -22)
	hello:SetWidth(480)
	hello:SetWordWrap(false)
	local state = UI.Text(top, 12, C.muted)
	state:SetPoint("TOPLEFT", 24, -54)
	state:SetWidth(500)
	state:SetMaxLines(2)
	local hourly = UI.Text(top, 11, C.muted)
	hourly:SetPoint("TOPLEFT", state, "BOTTOMLEFT", 0, -3)
	hourly:SetWidth(500)
	hourly:SetWordWrap(false)
	local field = UI.Field(top, 330, L.SEARCH_HINT, function(text) UI.SearchFor(text) end)
	field:SetPoint("BOTTOMLEFT", 24, 20)
	local go = UI.Button(top, { text = L.SEARCH, icon = "buy", style = "primary", width = 130, click = function() UI.SearchFor(field:GetText()) end })
	go:SetPoint("LEFT", field, "RIGHT", 8, 0)

	---- Four numbers
	local tiles, wide = {}, (INNER - GAP * 3) / 4
	for i, o in ipairs({ { "gold", L.MY_GOLD, "coin", "ledger", C.accent }, { "today", L.DAYS_1 .. ": " .. L.BALANCE, "ledger", "ledger", C.good }, { "mine", L.PAGE_mine, "mine", "mine", C.violet }, { "bags", L.IN_BAGS, "bag", "sell", { 0.36, 0.72, 1 } } }) do
		local b = CreateFrame("Button", nil, page)
		b:SetSize(wide, 72)
		b:SetPoint("TOPLEFT", PAD + (i - 1) * (wide + GAP), -170)
		UI.Sliced(b, "card", C.panel, "BACKGROUND", 0, UI.GLASS)
		UI.Sliced(b, "cardline", C.line, "BORDER", 0)
		local over = UI.Sliced(b, "card", C.white, "BORDER", 1, 0.07)
		over:SetAlpha(0)
		local rim = UI.Sliced(b, "cardline", o[5], "BORDER", 2, 0.6)
		rim:SetAlpha(0)
		UI.Badge(b, o[3], 40, o[5]):SetPoint("LEFT", 14, 0)
		local t = UI.Text(b, 11, C.muted)
		t:SetPoint("TOPLEFT", 66, -17)
		t:SetWidth(wide - 78)
		t:SetWordWrap(false)
		t:SetText(o[2])
		UI.Fit(t, wide - 78)
		local v = UI.Text(b, 16)
		v:SetPoint("TOPLEFT", 66, -35)
		v:SetWidth(wide - 78)
		v:SetWordWrap(false)
		b:SetScript("OnEnter", function() UI.Fade(over, 1) UI.Fade(rim, 1) end)
		b:SetScript("OnLeave", function() UI.Fade(over, 0) UI.Fade(rim, 0) end)
		b:SetScript("OnClick", function() UI.Click() UI.Show(o[4]) end)
		tiles[o[1]] = function(text, color)
			v:SetText(text)
			v:SetTextColor(unpack(color or C.text))
			UI.Fit(v, wide - 78, 16)
		end
	end

	---- A card with a headline and a small link
	local LOW = UI.PH - 254 - 12
	local function section(width, height, x, y, title, icon, click)
		local c = UI.Card(page, width, height)
		c:SetPoint("TOPLEFT", PAD + x, y)
		UI.Icon(c, icon, 14, C.accent):SetPoint("TOPLEFT", 16, -15)
		local t = UI.Text(c, 13)
		t:SetPoint("TOPLEFT", 38, -15)
		t:SetWidth(width - 170)
		t:SetWordWrap(false)
		t:SetText(title)
		UI.Fit(t, width - 170)
		local b = CreateFrame("Button", nil, c)
		b:SetSize(110, 24)
		b:SetPoint("TOPRIGHT", -8, -10)
		local s = UI.Text(b, 11, C.muted, "RIGHT")
		s:SetPoint("RIGHT", -8, 0)
		s:SetWidth(100)
		s:SetWordWrap(false)
		s:SetText(L.SEE_ALL)
		UI.Fit(s, 100)
		b:SetScript("OnEnter", function() s:SetTextColor(unpack(C.accent)) end)
		b:SetScript("OnLeave", function() s:SetTextColor(unpack(C.muted)) end)
		b:SetScript("OnClick", function() UI.Click() click() end)
		return c
	end
	local function market(view) return function() UI.Show("market") UI.PageFrame("market"):SetView(view) end end
	local LEFT = math.floor(INNER * 0.56)
	local RIGHT = INNER - LEFT - GAP
	local HALF = math.floor((LOW - GAP) / 2)

	local best = section(LEFT, LOW, 0, -254, L.VIEW_deals, "market", market("deals"))
	local deals = UI.Table(best, LEFT - 12, LOW - 48, {
		{ item = true, value = ns.SortName },
		{ width = 118, align = "RIGHT", text = function(r) return ns.Money(r.min) end },
		{ width = 62, align = "RIGHT", pill = true, text = function(r) return UI.Percent(r.min, r.usual) end },
		{ width = 118, align = "RIGHT", text = function(r) return "+" .. ns.Money(r.profit), C.good end, value = function(r) return r.profit end },
	}, { plain = true, row = 38, sort = 4, down = true, icon = "market", click = function(r) UI.ShowItem(r) end, empty = function() return P.house.at == 0 and L.NO_DATA or L.NOTHING_FOUND end })
	deals:SetPoint("TOPLEFT", 6, -42)

	local money = section(RIGHT, HALF, LEFT + GAP, -254, L.LAST_DAYS, "ledger", function() UI.Show("ledger") end)
	local graph = UI.Graph(money, RIGHT - 12, HALF - 42, true)
	graph:SetPoint("TOPLEFT", 6, -38)

	local rising = section(RIGHT, LOW - HALF - GAP, LEFT + GAP, -254 - HALF - GAP, L.VIEW_up, "up", market("up"))
	local movers = UI.Table(rising, RIGHT - 12, LOW - HALF - GAP - 44, {
		{ item = true, value = ns.SortName },
		{ width = 112, align = "RIGHT", text = function(r) return ns.Money(r.min) end },
		{ width = 70, align = "RIGHT", pill = true, text = function(r) return ("+%d%%"):format(r.change + 0.5), C.danger end, value = function(r) return r.change end },
	}, { plain = true, row = 32, sort = 3, down = true, click = function(r) UI.ShowItem(r) end, empty = function() return P.house.at == 0 and L.NO_DATA or L.NOTHING_FOUND end })
	movers:SetPoint("TOPLEFT", 6, -40)

	local function few(rows, column)
		local out = {}
		for i, r in ipairs(rows) do out[i] = r end
		table.sort(out, function(a, b) return a[column] > b[column] end)
		for i = #out, 11, -1 do out[i] = nil end
		return out
	end

	function page:Open() if AH.open then AH.LoadOwned() end end
	function page:Refresh()
		hello:SetText(L.HELLO:format(UnitName("player")))
		UI.Fit(hello, 480, 22)
		local all, listed = P.CountItems()
		state:SetText(P.house.at == 0 and L.NO_DATA or L.DATA_INFO:format(ns.Number(all), ns.Number(listed), ns.Ago(P.house.at)))
		local words, color = UI.HourlyState()
		hourly:SetText(words)
		hourly:SetTextColor(unpack(color))
		UI.Fit(hourly, 500, 11)
		tiles.gold(ns.Money(GetMoney()))
		local start, today, by = ns.Now() - 86400, 0, {}
		for _, e in ipairs(ns.Ledger.Entries(ns.Now() - 14 * 86400)) do
			if e.at >= start then today = today + e.amount end
			local d = ns.Day(e.at)
			by[d] = (by[d] or 0) + e.amount
		end
		tiles.today((today > 0 and "+" or "") .. ns.Money(today), today > 0 and C.good or today < 0 and C.danger or C.text)
		local worth = 0
		for _, a in ipairs(AH.owned) do if not a.sold then worth = worth + (a.unit or a.bid or 0) * a.count end end
		tiles.mine(ns.Money(worth))
		tiles.bags(ns.Money(UI.BagWorth()))
		-- What was earned day by day, added up
		local line, sum, now = {}, 0, ns.Day()
		if next(by) then for d = now - 13, now do sum = sum + (by[d] or 0) line[#line + 1] = { day = d, price = sum } end end
		graph:SetDays(line, nil, ns.Money)
		deals:SetRows(few(UI.MarketRows("deals"), "profit"), true)
		movers:SetRows(few(UI.MarketRows("up"), "change"), true)
	end
end
