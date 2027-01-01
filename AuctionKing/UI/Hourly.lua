-- Asks once whether the player wants the hourly prices, explains the companion program and shows whether it works.
-- Add-ons can neither open a browser nor start a program, so the address is there to be copied.
local _, ns = ...

local UI = ns.UI
local C = UI.Colors
local LINK = "https://github.com/juckthaltnicht/AuctionKing/releases/latest"
local WIDE, HIGH = 560, 396

-- One line for the settings and the first page: text, colour
function UI.HourlyState()
	local L, state, at = ns.L, ns.Web.State()
	if state == "on" then return L.H_ON:format(ns.Ago(at)), C.good end
	if state == "old" then return L.H_OLD:format(ns.Ago(at)), C.accent end
	return L["H_" .. state:upper()], C.muted
end

local cover
local function build()
	local L = ns.L
	cover = CreateFrame("Button", nil, UI.window) -- a click beside the box does nothing: the question wants an answer
	cover:SetPoint("TOPLEFT", 1, -1) cover:SetPoint("BOTTOMRIGHT", -1, 1)
	cover:SetFrameLevel(UI.window:GetFrameLevel() + 50)
	UI.Fill(cover, { 0.02, 0.02, 0.05 }, 0.72)
	local box = CreateFrame("Frame", nil, cover)
	box:SetSize(WIDE, HIGH)
	box:SetPoint("CENTER")
	box:EnableMouse(true)
	UI.Shadow(box, 1)
	UI.Sliced(box, "card", C.panel, "BACKGROUND", 0)
	UI.Sliced(box, "cardline", C.line, "BORDER", 0)
	UI.Badge(box, "scan", 44):SetPoint("TOPLEFT", 24, -22)
	local title = UI.Text(box, 17)
	title:SetPoint("TOPLEFT", 82, -34)
	title:SetWidth(WIDE - 106)
	title:SetWordWrap(false)

	local function step() local f = CreateFrame("Frame", nil, box) f:SetAllPoints() return f end
	local function text(parent, size, color, y, value, x)
		local t = UI.Text(parent, size, color)
		t:SetPoint("TOPLEFT", x or 24, y)
		t:SetWidth(WIDE - 24 - (x or 24))
		t:SetText(value)
		return t
	end

	---- The question
	local first = step()
	local intro = text(first, 13, C.text, -84, L.H_TEXT)
	intro:SetMaxLines(5)
	local points = {}
	for i = 1, 3 do
		local icon, t = UI.Icon(first, "check", 13, C.good), text(first, 12, C.muted, 0, L["H_POINT" .. i], 50)
		t:SetMaxLines(2)
		points[i] = { icon, t }
	end
	-- One below the other, however many lines the language needs
	local function flow()
		local y = -84 - math.ceil(intro:GetStringHeight()) - 20
		for _, p in ipairs(points) do
			p[1]:SetPoint("TOPLEFT", 26, y - 1)
			p[2]:SetPoint("TOPLEFT", 50, y)
			y = y - math.ceil(p[2]:GetStringHeight()) - 12
		end
	end
	local function answered() ns.db.hourlyAsked = true cover:Hide() UI.Refresh() end
	UI.Button(first, { text = L.H_NO, width = 250, height = 36, click = answered }):SetPoint("BOTTOMLEFT", 24, 48)
	UI.Button(first, { text = L.H_YES, style = "primary", width = 250, height = 36, click = function() cover:Step(2) end }):SetPoint("BOTTOMRIGHT", -24, 48)
	local later = UI.Text(first, 11, C.muted, "CENTER")
	later:SetPoint("BOTTOM", 0, 20)
	later:SetWidth(WIDE - 48)
	later:SetWordWrap(false)
	later:SetText(L.H_LATER)
	UI.Fit(later, WIDE - 48, 11)

	---- How it works
	local second = step()
	local function number(i, y)
		local n = UI.Text(second, 15, C.accent)
		n:SetPoint("TOPLEFT", 28, y)
		n:SetText(i)
	end
	number(1, -86)
	text(second, 12.5, C.text, -87, L.H_STEP1, 54):SetMaxLines(2)
	local link = UI.Edit(second, WIDE - 78)
	link:SetPoint("TOPLEFT", 54, -122)
	local function keep() if link:GetText() ~= LINK then link:SetText(LINK) end link:HighlightText() end
	link:SetScript("OnTextChanged", function(_, typed) if typed then keep() end end)
	link:HookScript("OnEditFocusGained", keep)
	link:SetScript("OnMouseUp", keep)
	number(2, -168)
	text(second, 12.5, C.text, -169, L.H_STEP2, 54):SetMaxLines(3)
	number(3, -226)
	text(second, 12.5, C.text, -227, L.H_STEP3, 54):SetMaxLines(3)
	text(second, 11, C.muted, -282, L.H_WARN):SetMaxLines(2)
	UI.Button(second, { text = L.BACK, width = 250, height = 36, click = function() cover:Step(1) end }):SetPoint("BOTTOMLEFT", 24, 20)
	UI.Button(second, { text = L.H_DONE, style = "primary", width = 250, height = 36, click = answered }):SetPoint("BOTTOMRIGHT", -24, 20)

	function cover:Step(n)
		first:SetShown(n == 1)
		second:SetShown(n == 2)
		if n == 1 then flow() end
		title:SetText(n == 1 and L.H_TITLE or L.H_HOW)
		UI.Fit(title, WIDE - 106, 17)
		if n == 2 then link:SetText(LINK) link:SetCursorPosition(0) link:SetFocus() keep() else link:ClearFocus() end
	end
	cover:SetScript("OnHide", function() link:ClearFocus() cover:Hide() end)
	cover:Hide()
end

-- step 2: straight to the explanation
function UI.AskHourly(step)
	if not UI.window then return end
	if not cover then build() end
	cover:Step(step or 1)
	cover:Show()
	UI.Move(cover, 0.14, function(p) cover:SetAlpha(p) end)
end

-- Once, as soon as the window shows a real page. Whoever has the program already is not asked.
function UI.OfferHourly()
	if ns.db.hourlyAsked or UI.page == "welcome" or cover and cover:IsShown() then return end
	if ns.Web.State() ~= "none" then
		if ns.Web.State() ~= "off" then ns.db.hourlyAsked = true end
		return
	end
	UI.AskHourly()
end
