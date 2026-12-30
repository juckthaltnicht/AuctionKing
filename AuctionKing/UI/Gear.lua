-- Settings, news and the first page after the installation.
local _, ns = ...

local UI = ns.UI
local C = UI.Colors

-- A scrolling column of rows that can hide themselves
local function column(page, top)
	local INNER = UI.PW - UI.PAD * 2 - 14
	local area = UI.Scroll(page, UI.PW - UI.PAD - 6, UI.PH - 14 - (top or 0))
	area:SetPoint("TOPLEFT", UI.PAD, -8 - (top or 0))
	local rows = {}
	local col = { area = area, width = INNER }
	function col:Row(height, visible)
		local r = CreateFrame("Frame", nil, area.child)
		r:SetSize(INNER, height)
		r.h, r.visible, r.parts = height, visible, {}
		rows[#rows + 1] = r
		return r
	end
	function col:Head(text)
		local r = self:Row(40)
		UI.Head(r, text, 0, -18, INNER)
		return r
	end
	function col:Layout()
		local y = 0
		for _, r in ipairs(rows) do
			local show = not r.visible or r.visible()
			r:SetShown(show and true or false)
			if show then
				r:ClearAllPoints()
				r:SetPoint("TOPLEFT", 0, -y)
				r.y = y
				y = y + r.h
				for _, p in ipairs(r.parts) do p:Refresh() end
			end
		end
		area:SetContentHeight(y + 16)
	end
	return col
end

function UI.Builders.gear(page)
	local L, db = ns.L, ns.db
	local col = column(page)
	local INNER, heads = col.width, {}
	local function condition(show)
		if not show then return nil end
		local key, value = show:match("^(%w+)=(%w+)$")
		key = key or show
		return function()
			if value then return db[key] == value end
			return db[key] and db[key] ~= "off"
		end
	end
	for _, s in ipairs(ns.SettingsPage) do
		local kind, key = s[1], s[2]
		if kind == "header" then heads[key] = col:Head(L["HEAD_" .. key]) else
			local desc = s.desc and L["D_" .. key]
			local r = col:Row(desc and 46 or 34, condition(s.show))
			local t = UI.Text(r, 12)
			t:SetPoint("LEFT", 0, desc and 8 or 0)
			t:SetWordWrap(false)
			t:SetText(L["S_" .. key])
			local room = INNER - (kind == "toggle" and 60 or kind == "slider" and 380 or kind == "accent" and 330 or 270)
			t:SetWidth(room)
			UI.Fit(t, room)
			if desc then
				local d = UI.Text(r, 10.5, C.muted)
				d:SetPoint("LEFT", 0, -9)
				d:SetWidth(room)
				d:SetWordWrap(false)
				d:SetText(desc)
				UI.Fit(d, room)
			end
			local function get() return db[key] end
			local function set(v) ns.Set(key, v) UI.Refresh() end
			local w
			if kind == "toggle" then
				w = UI.Toggle(r, get, set)
				w:SetPoint("RIGHT")
			elseif kind == "slider" then
				local PERCENT = { scale = true, opacity = true, undercutPercent = true, fallback = true, warnLow = true, warnHigh = true, dealPercent = true, cut = true }
				w = UI.Slider(r, 270, s[3], s[4], get, set, { step = s.step or 1, format = function(v)
					if s.money then return ns.Money(v) end
					if key == "undercutCopper" then return ns.Money(v, true) end
					if key == "quickEvery" then return L.T_MIN:format(v) end
					if key == "history" or key == "ledgerDays" then return L.DAYS:format(v) end
					return PERCENT[key] and v .. "%" or tostring(v)
				end })
				w:SetPoint("RIGHT", -78, 0)
			elseif kind == "menu" then
				w = UI.Dropdown(r, 310, function()
					local items = {}
					for i, v in ipairs(s[3]) do items[i] = { v, L[s[4] .. v] } end
					return items
				end, get, set)
				w:SetPoint("RIGHT")
			elseif kind == "accent" then
				local x = 0
				w = { Refresh = function() end }
				local marks = {}
				local own = UI.Button(r, { text = L.OWN_COLOR, height = 24, width = 104, click = function() UI.PickColor(db.accent, function(hex) set(hex) end) end })
				own:SetPoint("RIGHT")
				for i = #ns.ACCENTS, 1, -1 do
					local hex = ns.ACCENTS[i]
					local b = CreateFrame("Button", nil, r)
					b:SetSize(22, 22)
					b:SetPoint("RIGHT", -112 - x, 0)
					x = x + 28
					local c = b:CreateTexture(nil, "ARTWORK")
					c:SetTexture(ns.TEX .. "circle")
					c:SetSize(18, 18)
					c:SetPoint("CENTER")
					c:SetVertexColor(ns.RGB(hex))
					local m = UI.Icon(b, "check", 11, C.ink)
					m:SetPoint("CENTER")
					marks[hex] = m
					b:SetScript("OnClick", function() UI.Click() set(hex) end)
				end
				function w:Refresh() for hex, m in pairs(marks) do m:SetShown(hex == db.accent) end end
				local start = db.accent
				local n = col:Row(40, function() return db.accent ~= start end)
				local nt = UI.Text(n, 12, C.muted)
				nt:SetPoint("LEFT")
				nt:SetText(L.RELOAD_NOTE)
				UI.Button(n, { text = L.RELOAD, style = "primary", width = 200, click = function() ReloadUI() end }):SetPoint("RIGHT")
			end
			r.parts[1] = w
		end
	end
	local info = col:Row(34)
	local it = UI.Text(info, 12, C.muted)
	it:SetPoint("LEFT")
	it:SetWidth(INNER)
	it:SetWordWrap(false)
	info.parts[1] = { Refresh = function()
		local all, listed = ns.Prices.CountItems()
		local web = ns.Prices.house.web
		it:SetText(L.DATA_INFO:format(ns.Number(all), ns.Number(listed), ns.Ago(ns.Prices.house.at)) .. (web and "  ·  " .. ns.Web.SOURCE .. ": " .. ns.Ago(web) or ""))
		UI.Fit(it, INNER, 12)
	end }
	local r = col:Row(50)
	local del = UI.Button(r, { text = L.DELETE_DATA, icon = "trash", style = "danger", max = 420, click = function()
		UI.Ask({ title = L.DELETE_DATA, sub = L.DELETE_DATA_SUB, button = L.DELETE, ok = function() ns.Prices.DeleteHouse() end })
	end })
	del:SetPoint("LEFT")
	local reset = UI.Button(r, { text = L.RESET, max = 420, click = function()
		UI.Ask({ title = L.RESET, sub = L.RESET_SUB, button = L.RESET, ok = function() ns.ResetSettings() UI.Refresh() end })
	end })
	reset:SetPoint("LEFT", del, "RIGHT", 8, 0)
	function page:Refresh() col:Layout() end
	-- Scrolls to a headline
	function page:Jump(head)
		col:Layout()
		col.area:ScrollTo(heads[head].y)
	end
end

function UI.Builders.news(page)
	local L = ns.L
	local col = column(page)
	for i, entry in ipairs(ns.News) do
		local r = col:Head(L.VERSION:format(entry.version) .. (i == 1 and "  ·  " .. L.NEW or ""))
		for _, line in ipairs(ns.NewsLines(entry)) do
			r = col:Row(20)
			local dot = r:CreateTexture(nil, "ARTWORK")
			dot:SetTexture(ns.TEX .. "circle")
			dot:SetSize(5, 5)
			dot:SetPoint("TOPLEFT", 4, -9)
			dot:SetVertexColor(unpack(C.accent))
			local t = UI.Text(r, 13)
			t:SetPoint("TOPLEFT", 18, -3)
			t:SetWidth(col.width - 24)
			t:SetText(line)
			r.h = math.ceil(t:GetStringHeight()) + 10
		end
	end
	function page:Refresh() col:Layout() end
end

function UI.Builders.welcome(page)
	local L, PAD, INNER = ns.L, UI.PAD, UI.PW - UI.PAD * 2
	local logo = page:CreateTexture(nil, "ARTWORK")
	logo:SetTexture(ns.LOGO)
	logo:SetSize(72, 72)
	logo:SetPoint("TOP", 0, -14)
	local t = UI.Text(page, 22, C.text, "CENTER")
	t:SetPoint("TOP", 0, -98)
	t:SetText("Auction|cff" .. ns.Hex(unpack(C.accent)) .. "King|r")
	local s = UI.Text(page, 13, C.muted, "CENTER")
	s:SetPoint("TOP", 0, -130)
	s:SetWidth(INNER - 120)
	s:SetText(L.WELCOME)
	local wide = (INNER - 24) / 3
	for i, o in ipairs({ { "scan", "SCAN" }, { "sync", "SYNC" }, { "buy", "BUY" }, { "sell", "SELL" }, { "craft", "CRAFT" }, { "ledger", "LEDGER" } }) do
		local c = UI.Card(page, wide, 142)
		c:SetPoint("TOPLEFT", PAD + ((i - 1) % 3) * (wide + 12), -182 - math.floor((i - 1) / 3) * 154)
		UI.Badge(c, o[1], 34):SetPoint("TOPLEFT", 14, -12)
		local h = UI.Text(c, 14)
		h:SetPoint("TOPLEFT", 58, -21)
		h:SetWidth(wide - 72)
		h:SetWordWrap(false)
		h:SetText(L["W_" .. o[2]])
		UI.Fit(h, wide - 72)
		local d = UI.Text(c, 12, C.muted)
		d:SetPoint("TOPLEFT", 18, -50)
		d:SetWidth(wide - 36)
		d:SetText(L["W_" .. o[2] .. "_TEXT"])
	end
	local note = UI.Text(page, 12, C.muted, "CENTER")
	note:SetPoint("TOP", 0, -500)
	note:SetWidth(INNER - 80)
	note:SetText(L.W_OTHERS)
	local go = UI.Button(page, { text = L.W_START, style = "primary", width = 230, height = 36, click = function() UI.Show("home") end })
	go:SetPoint("BOTTOM", -122, 26)
	local gear = UI.Button(page, { text = L.PAGE_gear, icon = "gear", width = 230, height = 36, click = function() UI.Show("gear") end })
	gear:SetPoint("BOTTOM", 122, 26)
end
