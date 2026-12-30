-- The window: navigation, scan button, status line, questions, and the switch between it and the window of the game.
local _, ns = ...

local UI = ns.UI
local C = UI.Colors
local L
local W, H, NAV, TOP, FOOT = 1100, 700, 190, 54, 30
UI.PW, UI.PH, UI.PAD = W - NAV, H - TOP - FOOT, 20
local MAIN = { "home", false, "buy", "upgrades", "watch", "sell", "mine", false, "market", "craft", "lists", "ledger" } -- false: a line
local EXTRA = { "gear", "news" }

local window
local pages, nav = {}, {}
UI.Builders = {}

function UI.IsOpen() return window ~= nil and window:IsShown() end

local refresh = ns.Soon(0.05, function()
	if not UI.IsOpen() then return end
	window:Update()
	pages[UI.page]:Refresh()
end)
UI.Refresh = refresh

function UI.Status(text)
	if not window then return end
	window.status:SetText(text or "")
	UI.statusAt = GetTime()
	C_Timer.After(8, function() if GetTime() - UI.statusAt >= 7.9 then window.status:SetText("") end end)
end
ns.Listen("STATUS", UI.Status)

--------------------------------------------------------------------------------
-- A question over the window. ok runs inside the click, which buying and selling need.
--------------------------------------------------------------------------------

local ask
local function buildAsk()
	ask = CreateFrame("Button", nil, window)
	ask:SetPoint("TOPLEFT", 1, -1) ask:SetPoint("BOTTOMRIGHT", -1, 1)
	ask:SetFrameLevel(window:GetFrameLevel() + 60)
	UI.Fill(ask, { 0.02, 0.02, 0.05 }, 0.72)
	local box = CreateFrame("Frame", nil, ask)
	box:SetSize(460, 250)
	box:SetPoint("CENTER")
	box:EnableMouse(true)
	UI.Shadow(box, 1)
	UI.Sliced(box, "card", C.panel, "BACKGROUND", 0)
	UI.Sliced(box, "cardline", C.line, "BORDER", 0)
	local strip = CreateFrame("Frame", nil, box)
	strip:SetPoint("TOPLEFT", 20, -76) strip:SetPoint("TOPRIGHT", -20, -76)
	strip:SetHeight(42)
	UI.Fill(strip, C.deep, 0.8)
	ask.strip = strip
	ask.icon = UI.ItemIcon(box, 40)
	ask.icon:SetPoint("TOPLEFT", 22, -22)
	ask.title = UI.Text(box, 15)
	ask.title:SetPoint("TOPLEFT", 74, -24)
	ask.title:SetWidth(344)
	ask.title:SetWordWrap(false)
	ask.sub = UI.Text(box, 12, C.muted)
	ask.sub:SetPoint("TOPLEFT", 74, -46)
	ask.sub:SetWidth(344)
	ask.sub:SetWordWrap(false)
	ask.big = UI.Text(strip, 20, C.text, "CENTER")
	ask.big:SetPoint("CENTER")
	ask.price = UI.MoneyField(strip, function() ask:State() end)
	ask.price:SetPoint("CENTER")
	ask.note = UI.Text(box, 12, C.danger, "CENTER")
	ask.note:SetPoint("TOP", 0, -130)
	ask.note:SetWidth(396)
	ask.note:SetMaxLines(3)
	ask.ok = UI.Button(box, { text = L.OK, style = "primary", width = 196, height = 34, click = function()
		if ask.wait and not ns.AH.IsReady() then return end
		-- First the action, then hide: the game blocks buying and selling once a frame was hidden in the same click.
		local fn, serial = ask.fn, ask.serial
		ask.fn = nil
		if fn then fn(ask.price:Value()) end
		if ask.serial == serial then ask:Hide() end -- else the action asked the next question
	end })
	ask.ok:SetPoint("BOTTOMRIGHT", -20, 20)
	local no = UI.Button(box, { text = L.CANCEL, width = 196, height = 34, click = function() UI.CloseAsk() end })
	no:SetPoint("BOTTOMLEFT", 20, 20)
	-- The button only works when the auction house takes the answer.
	function ask:State()
		local on = not self.wait or ns.AH.IsReady()
		self.ok:SetOn(on and (not self.asksPrice or self.price:Value() > 0))
		self.ok.label:SetText(on and self.button or L.WAIT)
		UI.Fit(self.ok.label, 176, 12)
	end
	C_Timer.NewTicker(0.2, function() if ask:IsShown() and ask.wait then ask:State() end end)
	ask:SetScript("OnClick", function() UI.CloseAsk() end)
	ask:SetScript("OnHide", function() ask:Hide() end)
	ask:Hide()
end
-- o: row (item), title, sub, big, note, button, ok(), cancel(), wait: the answer goes to the auction house,
-- price: asks for a price and starts with this one, ok(price)
function UI.Ask(o)
	if not ask then buildAsk() end
	UI.Status("")
	local name, icon, quality
	if o.row then name, icon, quality = ns.Look(o.row) end
	ask.icon:SetItem(icon or ns.LOGO, quality)
	ask.strip:SetShown(o.big ~= nil or o.price ~= nil)
	ask.asksPrice = o.price ~= nil
	ask.price:SetShown(ask.asksPrice)
	if o.price then ask.price:SetValue(o.price) end
	ask.title:SetText(o.title or name)
	if quality and not o.title then ask.title:SetTextColor(ns.QualityColor(quality)) else ask.title:SetTextColor(unpack(C.text)) end
	ask.sub:SetText(o.sub or "")
	ask.big:SetText(o.big or "")
	ask.note:SetText(o.note or "")
	ask.note:SetTextColor(unpack(o.price and C.muted or C.danger))
	ask.button, ask.wait = o.button or L.OK, o.wait
	ask:State()
	ask.fn, ask.no, ask.serial = o.ok, o.cancel, (ask.serial or 0) + 1
	ask:Show()
	UI.Move(ask, 0.14, function(p) ask:SetAlpha(p) end)
end
function UI.CloseAsk()
	if not ask or not ask:IsShown() then return end
	local no = ask.no
	ask.fn, ask.no = nil, nil
	ask:Hide()
	if no then no() end
end
function UI.Asking() return ask ~= nil and ask:IsShown() end

--------------------------------------------------------------------------------
-- Pages
--------------------------------------------------------------------------------

local function page(id)
	if pages[id] then return pages[id] end
	local p = CreateFrame("Frame", nil, window)
	p:SetSize(UI.PW, UI.PH)
	p:SetPoint("TOPRIGHT", 0, -TOP)
	p:Hide()
	p.Refresh = function() end
	pages[id] = p
	UI.Builders[id](p)
	return p
end

-- A small headline with a line behind it
function UI.Head(parent, text, x, y, width)
	local t = UI.Text(parent, 11, C.accent)
	t:SetPoint("TOPLEFT", x, y)
	t:SetWordWrap(false)
	t:SetText(text)
	local line = parent:CreateTexture(nil, "ARTWORK")
	line:SetColorTexture(C.line[1], C.line[2], C.line[3])
	line:SetSize(math.max(1, width - t:GetUnboundedStringWidth() - 10), 1)
	line:SetPoint("LEFT", t, "RIGHT", 10, 0)
	return t
end

function UI.Card(parent, width, height)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(width, height)
	UI.Sliced(f, "card", C.panel, "BACKGROUND", 0)
	UI.Sliced(f, "cardline", C.line, "BORDER", 0)
	return f
end

-- What a merchant pays or asks, and below it who is the better choice. dust: what disenchanting brings, if it has a line
function UI.Compare(parent, width)
	local f = UI.Card(parent, width, 46)
	local title, price, verdict = UI.Text(f, 12, C.muted), UI.Text(f, 12, C.text, "RIGHT"), UI.Text(f, 12, C.text)
	title:SetPoint("TOPLEFT", 12, -7)
	title:SetWordWrap(false)
	price:SetPoint("TOPRIGHT", -12, -7)
	verdict:SetPoint("TOPLEFT", 12, -25)
	verdict:SetWidth(width - 24)
	verdict:SetWordWrap(false)
	local second, parts = UI.Text(f, 12, C.muted), UI.Text(f, 12, C.text, "RIGHT")
	second:SetPoint("TOPLEFT", 12, -24)
	second:SetWordWrap(false)
	second:SetText(L.DUST)
	parts:SetPoint("TOPRIGHT", -12, -24)
	function f:Set(name, amount, text, merchantWins, dust)
		f:SetHeight(dust and 62 or 46)
		verdict:SetPoint("TOPLEFT", 12, dust and -42 or -25)
		second:SetShown(dust ~= nil) parts:SetShown(dust ~= nil)
		parts:SetText(dust and ns.Money(dust) or "")
		title:SetText(name)
		price:SetText(amount)
		verdict:SetText(text)
		verdict:SetTextColor(unpack(merchantWins and C.danger or merchantWins == false and C.good or C.muted))
		UI.Fit(verdict, width - 24, 12)
	end
	return f
end

-- An icon in a tinted circle
function UI.Badge(parent, icon, size, color)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(size, size)
	color = color or C.accent
	local t = f:CreateTexture(nil, "BACKGROUND")
	t:SetTexture(ns.TEX .. "circle")
	t:SetVertexColor(color[1], color[2], color[3], 0.16)
	t:SetAllPoints()
	UI.Icon(f, icon, math.floor(size * 0.48), color):SetPoint("CENTER")
	return f
end

function UI.PageFrame(id) return page(id) end

function UI.Show(id)
	UI.CloseMenu()
	UI.CloseAsk()
	if UI.page and pages[UI.page] then pages[UI.page]:Hide() end
	UI.page = id
	local p = page(id)
	p:Show()
	UI.Move("page", 0.18, function(k) p:SetAlpha(k) p:SetPoint("TOPRIGHT", 0, -TOP - 8 * (1 - k)) end)
	if p.Open then p:Open() end
	window:Update()
	p:Refresh()
end

function UI.Open(id)
	if not window then UI.Build() end
	window:Show()
	UI.Show(id or UI.page or ns.db.startPage)
end
function UI.ToggleWindow()
	if UI.IsOpen() then window:Hide() else UI.Open(ns.db.keepPage and UI.page or ns.db.startPage) end
end

--------------------------------------------------------------------------------
-- The window of the game. It stays open outside the screen: closing it would end the visit.
-- It keeps its size, as the game measures its tabs and lists while it is open.
--------------------------------------------------------------------------------

local switching, button
local hidden, hooked, moving
local function away()
	if not hidden or moving then return end
	moving = true
	AuctionHouseFrame:ClearAllPoints()
	AuctionHouseFrame:SetPoint("BOTTOMRIGHT", UIParent, "TOPLEFT", -2000, 2000)
	moving = nil
end
local function floating()
	if not button then
		button = UI.Button(UIParent, { text = "AuctionKing", icon = "buy", style = "primary", click = function() UI.ShowOurs() end })
		button:SetFrameStrata("HIGH")
	end
	button:ClearAllPoints()
	if AuctionHouseFrame then button:SetPoint("BOTTOMRIGHT", AuctionHouseFrame, "TOPRIGHT", 0, 6) else button:SetPoint("TOP", 0, -20) end
	button:Show()
end
function UI.HideGameWindow()
	if not AuctionHouseFrame or not ns.db.replace or UI.gameWindow then return end
	hidden = true
	if not hooked then
		hooked = true
		hooksecurefunc(AuctionHouseFrame, "SetPoint", away) -- the game places it again whenever another window opens
	end
	AuctionHouseFrame:SetAlpha(0)
	away()
end
local function restore()
	hidden = nil
	if AuctionHouseFrame then
		AuctionHouseFrame:SetAlpha(1)
		if not AuctionHouseFrame:IsShown() and ShowUIPanel then ShowUIPanel(AuctionHouseFrame) end
		if UpdateUIPanelPositions then UpdateUIPanelPositions(AuctionHouseFrame) end
		local x, y = AuctionHouseFrame:GetLeft(), AuctionHouseFrame:GetTop()
		if not x or x < 0 or x > UIParent:GetWidth() - 200 or y < 200 or y > UIParent:GetHeight() + 1 then
			AuctionHouseFrame:ClearAllPoints()
			AuctionHouseFrame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 20, -116)
		end
	end
end
function UI.ShowGame()
	UI.gameWindow, switching = true, true
	restore()
	if window then window:Hide() end
	switching = nil
	floating()
end
function UI.ShowOurs()
	UI.gameWindow = nil
	if button then button:Hide() end
	if ns.db.replace then UI.HideGameWindow() end
	UI.Open(ns.db.keepPage and UI.page ~= "news" and UI.page ~= "welcome" and UI.page or ns.db.startPage)
end

ns.Listen("OPEN", function()
	if ns.db.replace then
		UI.gameWindow = nil
		UI.HideGameWindow()
		C_Timer.After(0, UI.HideGameWindow) -- it may be created a moment later
		UI.ShowOurs()
	else
		UI.gameWindow = true
		C_Timer.After(0, function() if ns.AH.open and UI.gameWindow then floating() end end)
	end
end)
ns.Listen("CLOSE", function()
	if button then button:Hide() end
	UI.CloseAsk()
	switching = true
	if window then window:Hide() end
	switching = nil
	UI.gameWindow = nil
end)

--------------------------------------------------------------------------------
-- Building
--------------------------------------------------------------------------------

-- What the number behind a page says
local BADGE = {
	mine = function()
		local n = 0
		for _, a in ipairs(ns.AH.owned) do if ns.AH.Undercut(a) then n = n + 1 end end
		return n, C.danger
	end,
	watch = function() return #ns.Watch.hits, C.accent end,
	market = function() return #UI.MarketRows("deals"), C.accent end,
}

local function navButton(id, y)
	local b = CreateFrame("Button", nil, window)
	b:SetSize(NAV - 20, 36)
	b:SetPoint("TOPLEFT", 10, y)
	local over = UI.Fill(b, C.card, 0.6)
	over:SetAlpha(0)
	local fill = UI.Sliced(b, "button", C.card, "BACKGROUND", 1)
	local shine = b:CreateTexture(nil, "BORDER")
	shine:SetTexture(ns.TEX .. "fade")
	shine:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 0.22)
	shine:SetPoint("TOPLEFT", 4, -1) shine:SetPoint("BOTTOMRIGHT", -4, 1)
	local edge = b:CreateTexture(nil, "ARTWORK")
	edge:SetColorTexture(unpack(C.accent))
	edge:SetSize(3, 20)
	edge:SetPoint("LEFT", 0, 0)
	local icon = UI.Icon(b, id, 16, C.muted)
	icon:SetPoint("LEFT", 14, 0)
	local t = UI.Text(b, 13, C.muted)
	t:SetPoint("LEFT", 42, 0)
	t:SetWordWrap(false)
	t:SetText(L["PAGE_" .. id])
	UI.Fit(t, NAV - 66 - (BADGE[id] and 30 or 0))
	local pill, number
	if BADGE[id] then
		pill = UI.Pill(b, C.danger, 0.2, "ARTWORK")
		pill:SetSize(26, 18)
		pill:SetPoint("RIGHT", -8, 0)
		number = UI.Text(b, 11, C.danger, "CENTER")
		number:SetPoint("CENTER", pill)
	end
	function b:Refresh()
		local on = UI.page == id
		fill:SetShown(on) shine:SetShown(on) edge:SetShown(on)
		icon:SetVertexColor(unpack(on and C.accent or C.muted))
		t:SetTextColor(unpack(on and C.text or C.muted))
		if not pill then return end
		local n, color = BADGE[id]()
		pill:SetShown(n > 0)
		number:SetText(n > 99 and "99+" or n > 0 and tostring(n) or "")
		number:SetTextColor(unpack(color))
		pill:SetVertexColor(color[1], color[2], color[3], 0.2)
	end
	b:SetScript("OnEnter", function() UI.Fade(over, 1) end)
	b:SetScript("OnLeave", function() UI.Fade(over, 0) end)
	b:SetScript("OnClick", function() UI.Click() UI.Show(id) end)
	nav[#nav + 1] = b
end

-- Soft light behind everything
local function backdrop()
	local clip = CreateFrame("Frame", nil, window)
	clip:SetPoint("TOPLEFT", 2, -2) clip:SetPoint("BOTTOMRIGHT", -2, 2)
	clip:SetFrameLevel(window:GetFrameLevel())
	clip:SetClipsChildren(true)
	local f = CreateFrame("Frame", nil, clip)
	f:SetAllPoints()
	f:SetFrameLevel(window:GetFrameLevel())
	local function light(color, alpha, w, h, x, y)
		local t = f:CreateTexture(nil, "BACKGROUND", nil, 1)
		t:SetTexture(ns.TEX .. "glow")
		t:SetVertexColor(color[1], color[2], color[3], alpha)
		t:SetSize(w, h)
		t:SetPoint("CENTER", f, "TOPLEFT", x, y)
	end
	light(C.violet, 0.2, 1100, 760, 900, -40)
	light(C.accent, 0.13, 820, 520, 260, -20)
	light(C.violet, 0.1, 900, 500, 300, -700)
	local side = f:CreateTexture(nil, "BACKGROUND", nil, 2)
	side:SetColorTexture(0, 0, 0, 0.22)
	side:SetPoint("TOPLEFT", 0, -TOP + 2) side:SetPoint("BOTTOMLEFT", 0, FOOT - 2)
	side:SetWidth(NAV - 2)
end

function UI.Build()
	L = ns.L
	local r, g, b = ns.RGB(ns.db.accent)
	C.accent[1], C.accent[2], C.accent[3] = r, g, b
	window = CreateFrame("Frame", "AuctionKingWindow", UIParent)
	UI.window = window
	window:Hide() -- before its scripts are set: hiding it later closes the auction house
	window:SetSize(W, H)
	window:SetFrameStrata("HIGH")
	window:SetToplevel(true)
	window:EnableMouse(true)
	window:SetMovable(true)
	window:SetClampedToScreen(true)
	window:RegisterForDrag("LeftButton")
	window:SetScale(ns.db.scale / 100)
	local pos = type(ns.db.pos) == "table" and ns.db.pos or {}
	window:SetPoint("CENTER", UIParent, "CENTER", tonumber(pos.x) or 0, tonumber(pos.y) or 0)
	local fill = UI.Fill(window, C.bg, ns.db.opacity / 100)
	UI.Shadow(window, 0.9)
	UI.Border(window, C.line)
	backdrop()
	table.insert(UISpecialFrames, "AuctionKingWindow") -- closes with Escape
	window:SetScript("OnDragStart", function(self) UI.CloseMenu() self:StartMoving() end)
	window:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local s = self:GetScale()
		local x, y = self:GetCenter()
		local cx, cy = UIParent:GetCenter()
		ns.db.pos = { x = x - cx / s, y = y - cy / s }
	end)
	window:SetScript("OnHide", function()
		UI.CloseMenu()
		UI.CloseAsk()
		if UI.focus then UI.focus:ClearFocus() end
		if ns.AH.open and not switching and not UI.gameWindow then C_AuctionHouse.CloseAuctionHouse() end
	end)
	ns.Listen("SETTING", function(key, value)
		if key == "scale" then
			window:SetScale(value / 100)
			window:ClearAllPoints()
			window:SetPoint("CENTER")
			ns.db.pos = nil
		elseif key == "opacity" then fill:SetVertexColor(C.bg[1], C.bg[2], C.bg[3], value / 100) end
		refresh()
	end)

	local logo = window:CreateTexture(nil, "ARTWORK")
	logo:SetTexture(ns.LOGO)
	logo:SetSize(36, 36)
	logo:SetPoint("TOPLEFT", 14, -9)
	local name = UI.Text(window, 16)
	name:SetPoint("TOPLEFT", 58, -19)
	name:SetText("Auction|cff" .. ns.Hex(unpack(C.accent)) .. "King|r")
	local title = UI.Text(window, 17)
	title:SetPoint("TOPLEFT", NAV + UI.PAD, -18)
	title:SetWordWrap(false)

	local close = UI.Button(window, { icon = "close", width = 30, tip = L.CLOSE, click = function() window:Hide() end })
	close:SetPoint("TOPRIGHT", -12, -12)
	local game = UI.Button(window, { text = L.GAME_WINDOW, max = 170, tip = L.GAME_WINDOW_TIP, click = function() UI.ShowGame() end })
	game:SetPoint("RIGHT", close, "LEFT", -8, 0)

	-- Scan button with progress
	local scan = CreateFrame("Button", nil, window)
	scan:SetSize(196, 30)
	UI.Sliced(scan, "button", C.card, "BACKGROUND", 0)
	UI.Border(scan, C.accent, 0.55)
	local back = UI.Sliced(scan, "round", C.white, "BORDER", 2, 0.1)
	back:SetAlpha(0)
	local done = scan:CreateTexture(nil, "BORDER", nil, 1)
	done:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 0.4)
	done:SetPoint("LEFT", 3, 0)
	done:SetHeight(24)
	local icon = UI.Icon(scan, "scan", 14)
	icon:SetPoint("LEFT", 12, 0)
	local text = UI.Text(scan, 12)
	text:SetPoint("LEFT", 34, 0)
	text:SetWordWrap(false)
	scan:SetScript("OnEnter", function(self)
		UI.Fade(back, 1)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:SetText(L.SCAN, 1, 1, 1)
		GameTooltip:AddLine(L.SCAN_TIP, 0.75, 0.78, 0.85, true)
		local wait = ns.Scan.Wait()
		if wait > 0 then GameTooltip:AddLine(L.SCAN_WAIT:format(ns.Span(wait + 59)), unpack(C.accent)) end
		GameTooltip:Show()
	end)
	scan:SetScript("OnLeave", function() UI.Fade(back, 0) GameTooltip:Hide() end)
	scan:SetScript("OnClick", function()
		UI.Click()
		if ns.Scan.kind then ns.Scan.Stop(L.SCAN_STOPPED) elseif ns.AH.open then ns.Scan.Full(true) else UI.Status(L.NEED_AH) end
	end)
	window.scan = scan

	local line = window:CreateTexture(nil, "ARTWORK")
	line:SetColorTexture(C.line[1], C.line[2], C.line[3])
	line:SetWidth(1)
	line:SetPoint("TOPLEFT", NAV, -TOP) line:SetPoint("BOTTOMLEFT", NAV, FOOT)
	local foot = window:CreateTexture(nil, "ARTWORK")
	foot:SetColorTexture(C.line[1], C.line[2], C.line[3])
	foot:SetHeight(1)
	foot:SetPoint("BOTTOMLEFT", 1, FOOT) foot:SetPoint("BOTTOMRIGHT", -1, FOOT)

	local y = -TOP - 10
	for _, id in ipairs(MAIN) do
		if id == "upgrades" and not ns.Upgrades.API() then -- needs Forever Leveling BiS
		elseif id then navButton(id, y) y = y - 39 else
			local t = window:CreateTexture(nil, "ARTWORK")
			t:SetColorTexture(C.line[1], C.line[2], C.line[3], 0.6)
			t:SetSize(NAV - 44, 1)
			t:SetPoint("TOPLEFT", 22, y - 5)
			y = y - 14
		end
	end
	for i, id in ipairs(EXTRA) do navButton(id, -H + FOOT + 84 - (i - 1) * 39) end

	-- Status line
	local dot = window:CreateTexture(nil, "ARTWORK")
	dot:SetTexture(ns.TEX .. "circle")
	dot:SetSize(8, 8)
	dot:SetPoint("BOTTOMLEFT", 16, 11)
	local sync = CreateFrame("Button", nil, window)
	sync:SetPoint("BOTTOMLEFT", 8, 3)
	sync:SetSize(420, 24)
	local st = UI.Text(sync, 11, C.muted)
	st:SetPoint("LEFT", 24, 0) st:SetPoint("RIGHT", 0, 0)
	st:SetWordWrap(false)
	sync:SetScript("OnEnter", function(self)
		local S = ns.Sync
		GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
		GameTooltip:SetText(L.SYNC, 1, 1, 1)
		GameTooltip:AddLine(L["SYNC_STATE_" .. S.State()], 0.75, 0.78, 0.85, true)
		GameTooltip:AddDoubleLine(L.PLAYERS, tostring(S.Peers()), 0.58, 0.62, 0.71, 1, 1, 1)
		if S.last then GameTooltip:AddDoubleLine(L.SYNC_LAST, S.last.name .. ", " .. ns.Ago(S.last.at), 0.58, 0.62, 0.71, 1, 1, 1) end
		GameTooltip:AddDoubleLine(L.SYNC_COUNT, ns.Number(S.got), 0.58, 0.62, 0.71, 1, 1, 1)
		GameTooltip:Show()
	end)
	sync:SetScript("OnLeave", function() GameTooltip:Hide() end)
	sync:SetScript("OnClick", function() UI.Click() UI.Show("gear") pages.gear:Jump("SYNC") end)
	window.status = UI.Text(window, 12, C.accent, "CENTER")
	window.status:SetPoint("BOTTOMLEFT", 436, 9)
	window.status:SetWidth(440)
	window.status:SetWordWrap(false)
	local money = UI.Text(window, 12, C.text, "RIGHT")
	money:SetPoint("BOTTOMRIGHT", -16, 9)

	function window:Update()
		for _, n in ipairs(nav) do n:Refresh() end
		title:SetText(L["PAGE_" .. UI.page])
		game:SetShown(ns.AH.open)
		scan:ClearAllPoints()
		scan:SetPoint("RIGHT", ns.AH.open and game or close, "LEFT", -8, 0)
		local S, p = ns.Sync, ns.Prices
		local kind, wait = ns.Scan.kind, ns.Scan.Wait()
		done:SetShown(kind ~= nil)
		done:SetWidth(math.max(1, 190 * (ns.Scan.progress or 0)))
		text:SetText(kind == "quick" and ns.AH.Held() and L.SCAN_PAUSED or kind == "full" and L.SCANNING_FULL or kind and L.SCANNING_QUICK or L.SCAN)
		UI.Fit(text, 152, 12)
		scan:SetAlpha(ns.AH.open and 1 or 0.5)
		icon:SetVertexColor(unpack(kind and C.accent or ns.AH.open and wait == 0 and C.accent or C.text))
		local state = S.State()
		dot:SetVertexColor(unpack(state == "on" and C.good or state == "off" and C.danger or C.gold))
		local age = L.DATA_AGE:format(ns.Ago(p.house.at))
		if S.receiving then age = L.SYNC_RECEIVING:format(math.floor(S.receiving * 100))
		elseif S.sending then age = age .. "  ·  " .. L.SYNC_SENDING
		elseif state == "on" then age = age .. "  ·  " .. L.SYNC_ON:format(S.Peers())
		elseif state == "alone" then age = age .. "  ·  " .. L.SYNC_ALONE end
		st:SetText(age)
		UI.Fit(st, 392, 11)
		money:SetText(ns.Money(GetMoney(), true))
	end

	for _, m in ipairs({ "PRICES", "RESULTS", "OWNED", "SCAN", "SYNC", "CRAFTS", "LISTS", "LEDGER", "ITEMS", "BAGS", "OPEN", "UPGRADES", "WATCH" }) do ns.Listen(m, refresh) end
	ns.On("PLAYER_MONEY", refresh)
	ns.On("ITEM_KEY_ITEM_INFO_RECEIVED", refresh)
	C_Timer.NewTicker(15, refresh)
end
ns.On("BAG_UPDATE_DELAYED", function() ns.Fire("BAGS") end)
