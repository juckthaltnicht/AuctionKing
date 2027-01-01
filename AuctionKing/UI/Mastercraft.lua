-- The page for the add-on Mastercraft: what its tracker still needs, its price scan, and the way to its own pages.
local _, ns = ...

local UI, AH, MC = ns.UI, ns.AH, ns.Mastercraft
local C = UI.Colors
local PAGES = { "home", "professions", "crafters", "gold", "codex", "suggestions", "cooldowns", "alts" }

function UI.Builders.mastercraft(page)
	local L, PAD, INNER = ns.L, UI.PAD, UI.PW - UI.PAD * 2

	-- Its scan
	local card = UI.Card(page, INNER, 62)
	card:SetPoint("TOPLEFT", PAD, -9)
	UI.Badge(card, "mastercraft", 38):SetPoint("LEFT", 14, 0)
	local title = UI.Text(card, 14)
	title:SetPoint("TOPLEFT", 64, -13)
	title:SetWidth(INNER - 440)
	title:SetWordWrap(false)
	local about = UI.Text(card, 11, C.muted)
	about:SetPoint("TOPLEFT", 64, -35)
	about:SetWidth(INNER - 440)
	about:SetWordWrap(false)
	local done = card:CreateTexture(nil, "ARTWORK")
	UI.Solid(done, C.accent)
	done:SetHeight(2)
	done:SetPoint("BOTTOMLEFT", 14, 4)
	local start = UI.Button(card, { text = L.MC_SCAN, icon = "scan", style = "primary", width = 176, tip = L.MC_SCAN_TIP, click = function() MC.Scan() page:Refresh() end })
	start:SetPoint("RIGHT", -14, 0)
	local track = UI.Button(card, { text = L.MC_TRACKER, icon = "lists", width = 164, tip = L.MC_TRACKER_TIP, click = MC.Tracker })
	track:SetPoint("RIGHT", start, "LEFT", -8, 0)

	-- Its pages
	local wide = math.floor((INNER - 7 * 6) / #PAGES)
	for i, id in ipairs(PAGES) do
		UI.Button(page, { text = L["MC_" .. id], width = wide, height = 28, click = function() MC.Open(id) end }):SetPoint("TOPLEFT", PAD + (i - 1) * (wide + 6), -80)
	end

	local rows = UI.Table(page, INNER, UI.PH - 172, {
		{ title = L.ITEM, item = true, value = ns.SortName },
		{ title = L.MC_FOR, width = 200, text = function(r) return (r.group or "") .. (r.groups > 1 and " +" .. r.groups - 1 or ""), C.muted end, value = function(r) return r.group end },
		{ title = L.HAVE .. " / " .. L.NEED, width = 136, align = "RIGHT", text = function(r) return ns.Number(r.have) .. " / " .. ns.Number(r.want), r.left == 0 and C.good or nil end, value = function(r) return r.have / r.want end },
		{ title = L.CHEAPEST, width = 124, align = "RIGHT", text = function(r) return r.min and ns.Money(r.min) or L.NOT_LISTED, not r.min and C.muted or nil end, value = function(r) return r.min end },
		{ title = L.TOTAL, width = 134, align = "RIGHT", down = true, text = function(r) if r.left == 0 then return "-", C.muted end return r.cost and ns.Money(r.cost) or "-", r.cost and r.cost > GetMoney() and C.danger or nil end, value = function(r) return r.cost end },
	}, {
		icon = "mastercraft",
		click = function(r) UI.ShowItem({ id = r.id }) end,
		empty = function() return MC.Loaded() and L.MC_EMPTY or L.MC_NEED end,
	})
	rows:SetPoint("TOPLEFT", PAD, -118)

	local all = UI.Button(page, { text = L.SEARCH_ALL, icon = "buy", width = 190, click = function()
		local ids = {}
		for _, r in ipairs(MC.Items()) do if r.left > 0 then ids[#ids + 1] = r.id end end
		if #ids == 0 then return end
		AH.results = {}
		AH.FindItems(ids)
		UI.Show("buy")
		UI.PageFrame("buy"):ShowResults()
	end })
	all:SetPoint("BOTTOMLEFT", PAD, 12)
	local total = UI.Text(page, 13, C.text, "RIGHT")
	total:SetPoint("BOTTOMRIGHT", -PAD, 18)

	function page:Refresh()
		local list, sum, missing = MC.Items(), 0, 0
		for _, r in ipairs(list) do
			sum = sum + (r.cost or 0)
			if r.left > 0 then missing = missing + 1 end
		end
		rows:SetRows(list, true)
		total:SetText(missing > 0 and L.MISSING_COST .. ": " .. ns.Money(sum) or "")
		all:SetOn(AH.open and missing > 0)
		local busy, part = MC.Scanning(), MC.Progress()
		title:SetText(busy and MC.Text() or "Mastercraft")
		about:SetText(L.MC_ABOUT)
		UI.Fit(about, INNER - 440, 11)
		done:SetShown(busy)
		done:SetWidth(math.max(1, (INNER - 28) * (part or 0.04)))
		start:SetLabel(busy and L.MC_STOP or L.MC_SCAN)
		start:SetOn(AH.open)
	end
end
