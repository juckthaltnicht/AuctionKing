-- Gear for sale that makes the character better.
local _, ns = ...

local UI, P, U = ns.UI, ns.Prices, ns.Upgrades
local C = UI.Colors

function UI.Builders.upgrades(page)
	local L, PAD, INNER = ns.L, UI.PAD, UI.PW - UI.PAD * 2
	local when, slot, best, line = "now", "", true, 1
	local function fresh() page.fresh = true page:Refresh() end

	local tabs = UI.Tabs(page, { { "now", L.UP_NOW }, { "later", L.UP_LATER } }, function() return when end, function(v) when, slot = v, "" fresh() end)
	tabs:SetPoint("TOPLEFT", PAD, -9)
	local function lines()
		local api, out = U.API(), {}
		for i, l in ipairs(api and api.GetSpecLines() or {}) do out[i] = { i, l.label or l.spec } end
		return out
	end
	local spec = UI.Dropdown(page, 190, lines, function() return line end, function(v) line = v fresh() end)
	spec:SetPoint("TOPRIGHT", -PAD, -9)
	local present = {}
	local slots = UI.Dropdown(page, 160, function()
		local out = { { "", L.ALL_SLOTS } }
		for s in pairs(present) do out[#out + 1] = { s, _G[s] or s } end
		table.sort(out, function(a, b) if a[1] == "" or b[1] == "" then return a[1] == "" and b[1] ~= "" end return a[2] < b[2] end)
		return out
	end, function() return slot end, function(v) slot = v fresh() end)
	slots:SetPoint("RIGHT", spec, "LEFT", -8, 0)
	local toggle = UI.Toggle(page, function() return best end, function(v) best = v fresh() end)
	toggle:SetPoint("TOPRIGHT", -PAD, -46)
	local tt = UI.Text(page, 12, C.muted, "RIGHT")
	tt:SetPoint("RIGHT", toggle, "LEFT", -8, 0)
	tt:SetWordWrap(false)
	tt:SetText(L.UP_BEST)
	local about = UI.Text(page, 11, C.muted)
	about:SetPoint("TOPLEFT", PAD, -51)
	about:SetWidth(INNER - 300)
	about:SetWordWrap(false)

	local busy -- nothing has been rated yet
	local rows = UI.Table(page, INNER, UI.PH - 86, {
		{ title = L.ITEM, item = true, value = ns.SortName, tag = function(r) return r.bis and "BiS" or nil end },
		{ title = L.SLOT, width = 130, text = function(r) return _G[r.slot] or "", C.muted end, value = function(r) return _G[r.slot] end },
		{ title = L.UP_LEVEL, width = 74, align = "RIGHT", text = function(r) return r.level and r.level > 0 and tostring(r.level) or "-", r.later and C.gold or C.muted end, value = function(r) return r.level end },
		{ title = L.UP_GAIN, width = 124, align = "RIGHT", down = true, pill = true, text = function(r) return ("+%.1f"):format(r.gain), C.good end, value = function(r) return r.gain end },
		{ title = L.CHEAPEST, width = 124, align = "RIGHT", text = function(r) return ns.Money(r.min), r.min > GetMoney() and C.danger or nil end, value = function(r) return r.min end },
		{ title = L.UP_PER, width = 110, align = "RIGHT", down = true, text = function(r) return ("%.1f"):format(r.gain * 10000 / math.max(100, r.min)), C.muted end, value = function(r) return r.gain / math.max(100, r.min) end },
	}, {
		sort = 4, down = true, icon = "upgrades",
		click = function(r) UI.ShowItem(r) end,
		empty = function() return not U.API() and L.UP_NEED or P.house.at == 0 and L.NO_DATA or busy and L.UP_WAIT or L.UP_EMPTY end,
	})
	rows:SetPoint("TOPLEFT", PAD, -80)

	function page:Refresh()
		local known = lines()
		if not known[line] then line = 1 end
		spec:SetShown(#known > 1)
		local all, shown = nil, {}
		all, busy = U.Rows(line)
		present = {}
		for _, r in ipairs(all) do
			if r.later == (when == "later") then
				present[U.Slot(r)] = true
				if slot == "" or U.Slot(r) == slot then shown[#shown + 1] = r end
			end
		end
		local top = U.Best(shown)
		for _, r in ipairs(shown) do r.bis = nil end
		for _, r in ipairs(top) do r.bis = true end
		if best then shown = top end
		tabs:Refresh() spec:Refresh() slots:Refresh() toggle:Refresh()
		about:SetText(L.UP_ABOUT)
		UI.Fit(about, INNER - 300, 11)
		rows:SetRows(shown, not self.fresh)
		self.fresh = nil
	end
end
