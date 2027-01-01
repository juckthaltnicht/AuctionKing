-- Start-up, minimap button, slash commands.
local ADDON, ns = ...

local button
local function tooltip(owner, anchor)
	local L, P = ns.L, ns.Prices
	GameTooltip:SetOwner(owner, anchor)
	GameTooltip:SetText("AuctionKing", 1, 1, 1)
	GameTooltip:AddDoubleLine(L.UPDATED, ns.Ago(P.house and P.house.at), 0.58, 0.62, 0.71, 1, 1, 1)
	local old = ns.Web.Note()
	if old then GameTooltip:AddLine(old, 0.96, 0.72, 0.24, true) end
	GameTooltip:AddDoubleLine(L.PLAYERS, tostring(ns.Sync.Peers()), 0.58, 0.62, 0.71, 1, 1, 1)
	GameTooltip:AddLine(L.MINIMAP_CLICK, ns.RGB(ns.Accent()))
	GameTooltip:AddLine(L.MINIMAP_RIGHT, ns.RGB(ns.Accent()))
	GameTooltip:Show()
end
local function click(mouse)
	if mouse == "RightButton" then ns.UI.Open("gear") else ns.UI.ToggleWindow() end
end

function ns.UpdateMinimap()
	if not Minimap then return end
	local function set()
		local a, r = math.rad(ns.db.minimapAngle), Minimap:GetWidth() / 2 + 8
		button:ClearAllPoints()
		button:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
	end
	if not button then
		if not ns.db.minimap then return end
		button = CreateFrame("Button", "AuctionKingMinimapButton", Minimap)
		button:SetSize(28, 28)
		button:SetFrameStrata("MEDIUM")
		button:SetFrameLevel(8)
		button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		button:RegisterForDrag("LeftButton")
		local icon = button:CreateTexture(nil, "ARTWORK")
		icon:SetTexture(ns.LOGO)
		icon:SetAllPoints()
		button:SetScript("OnClick", function(_, mouse) click(mouse) end)
		button:SetScript("OnEnter", function(self) tooltip(self, "ANCHOR_LEFT") end)
		button:SetScript("OnLeave", function() GameTooltip:Hide() end)
		button:SetScript("OnDragStart", function(self)
			self:SetScript("OnUpdate", function()
				local s, x, y = Minimap:GetEffectiveScale(), GetCursorPosition()
				local mx, my = Minimap:GetCenter()
				ns.db.minimapAngle = math.deg(math.atan2(y / s - my, x / s - mx)) % 360
				set()
			end)
		end)
		button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
	end
	button:SetShown(ns.db.minimap)
	set()
end
ns.Listen("SETTING", function(key) if key == "minimap" then ns.UpdateMinimap() end end)

function AuctionKing_OnCompartmentClick(_, mouse) click(mouse) end
function AuctionKing_OnCompartmentEnter(_, owner) tooltip(owner, "ANCHOR_LEFT") end
function AuctionKing_OnCompartmentLeave() GameTooltip:Hide() end

SLASH_AUCTIONKING1, SLASH_AUCTIONKING2 = "/ak", "/auctionking"
SlashCmdList.AUCTIONKING = function(input)
	local command, rest = (input or ""):match("^%s*(%S*)%s*(.-)%s*$")
	command = command:lower()
	if command == "" then
		ns.UI.ToggleWindow()
	elseif command == "scan" then
		if ns.AH.open then ns.Scan.Full(true) else ns.Say(ns.L.NEED_AH) end
	elseif command == "sync" then
		ns.Sync.Report()
	elseif command == "data" then
		if rest == "test" then ns.Web.Look(true) end
		ns.Web.Report()
	elseif command == "news" then
		ns.UI.Open("news")
	elseif command == "help" then
		ns.Say(ns.L.SLASH_HELP)
		for _, c in ipairs({ { "/ak", ns.L.SLASH_OPEN }, { "/ak scan", ns.L.SLASH_SCAN }, { "/ak " .. ns.L.SLASH_WORD, ns.L.SLASH_SEARCH } }) do print("  |cfff5b83d" .. c[1] .. "|r " .. c[2]) end
	else
		ns.UI.SearchFor(command .. (rest ~= "" and " " .. rest or ""))
	end
end

-- Opens the window once after the installation, and the news once after each update. Never in combat.
local function welcome()
	if ns.db.seen == ns.VERSION then return end
	if InCombatLockdown() or ns.AH.open then C_Timer.After(5, welcome) return end
	ns.db.seen = ns.VERSION
	ns.UI.Open(ns.firstRun and "welcome" or "news")
end

local loaded, started
ns.On("ADDON_LOADED", function(name)
	if name == "Blizzard_AuctionHouseUI" then ns.UI.HideGameWindow() end
	if name ~= ADDON or loaded then return end
	loaded = true
	ns.LoadSettings()
end)
ns.On("PLAYER_ENTERING_WORLD", function()
	if started then return end
	started = true
	ns.Prices.SetHouse(ns.Prices.HomeKey())
	ns.Prices.Clean()
	ns.Web.Start()
	ns.Ledger.Clean()
	ns.Upgrades.Start()
	ns.AH.Start()
	ns.Scan.Start()
	ns.StartLearning()
	ns.Watch.Start()
	ns.Sync.Start()
	ns.StartTooltips()
	ns.UpdateMinimap()
	C_Timer.After(2, welcome)
end)
