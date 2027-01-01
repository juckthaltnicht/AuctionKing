-- Works together with the add-on Mastercraft, if it is installed: its item tracker, its price scan and its windows
-- can be used without the auction house window of the game. Mastercraft offers nothing for other add-ons, so all of this
-- looks from outside at what is there. Whatever is missing or has changed is left out, and never causes an error.
local _, ns = ...

local MC = {}
ns.Mastercraft = MC
MC.IDLE = "Mastercraft" -- the text of its button while no scan is running

-- One call into something that belongs to another add-on
local function try(object, method, ...)
	local fn = type(object) == "table" and object[method]
	if type(fn) ~= "function" then return nil end
	local ok, a, b = pcall(fn, object, ...)
	if ok then return a, b end
end

local function command() return type(SlashCmdList) == "table" and SlashCmdList.MASTERCRAFT end
function MC.Loaded() return type(command()) == "function" end
function MC.Run(text)
	if MC.Loaded() then return (pcall(command(), text)) end
end

--------------------------------------------------------------------------------
-- The item tracker
--------------------------------------------------------------------------------

local function saved(name)
	local db = MastercraftDB
	return type(db) == "table" and type(db[name]) == "table" and db[name] or {}
end

local function list()
	if saved("settings").sharedGoals == true then
		-- One list for all characters of a faction and server. Which one is mine is only clear if there is just one.
		local mine, faction = nil, UnitFactionGroup("player") or ""
		local n = 0
		for side, goals in pairs(saved("goalsShared")) do
			if type(side) == "string" and side:sub(1, #faction + 1) == faction .. "|" and type(goals) == "table" then mine, n = goals, n + 1 end
		end
		if n == 1 then return mine end
	end
	local own = saved("goals")[UnitGUID("player") or ""]
	return type(own) == "table" and own or {}
end

-- { id, want, have, left, group, min, cost }, one per item: several recipes can need the same.
function MC.Items()
	local by, out = {}, {}
	if not MC.Loaded() then return out end
	for _, g in ipairs(list()) do
		local id = type(g) == "table" and tonumber(g.id)
		local want = id and tonumber(g.want) or 0
		if id and want > 0 then
			local r = by[id]
			if not r then
				r = { id = id, want = 0, groups = 0 }
				by[id], out[#out + 1] = r, r
			end
			r.want = r.want + want
			if type(g.group) == "string" and g.group ~= "" and g.group ~= r.group then r.group, r.groups = r.group or g.group, r.groups + 1 end
		end
	end
	for _, r in ipairs(out) do
		r.have = ns.Lists.Have(r.id) or 0
		r.left = math.max(0, r.want - r.have)
		r.min = ns.Prices.Min(r.id)
		r.cost = r.min and r.min * r.left
	end
	return out
end

-- Changes when something was added, removed or counted anew
function MC.Mark()
	local n, sum = 0, 0
	for _, g in ipairs(list()) do
		if type(g) == "table" then n, sum = n + 1, sum + (tonumber(g.id) or 0) * 7 + (tonumber(g.want) or 0) end
	end
	return n .. ":" .. sum
end

--------------------------------------------------------------------------------
-- Its price scan. The button for it hangs on the window of the game, which is out of sight while ours is open.
--------------------------------------------------------------------------------

local hooked = setmetatable({}, { __mode = "k" })
local button, textAt = nil, 0

local function textOf(b)
	local t = try(b, "GetText")
	return type(t) == "string" and t or ""
end
-- Its texts are in the language chosen there, so only the resting text is known.
function MC.Text() return button and textOf(button) or "" end
-- After two minutes without any change it is stuck.
function MC.Scanning()
	local t = MC.Text()
	return ns.AH.open and t ~= "" and t ~= MC.IDLE and GetTime() - textAt < 120
end
-- 0 to 1 if its text tells ("12/134" or "40%"), else nil
function MC.Progress()
	local t = MC.Text()
	local a, b = t:match("(%d+)%s*/%s*(%d+)")
	if a and tonumber(b) > 0 then return math.min(1, tonumber(a) / tonumber(b)) end
	local p = t:match("(%d+)%s*%%")
	return p and math.min(1, tonumber(p) / 100) or nil
end

-- Both scans ask for the pages of the same search and would take each other's answers. Ours gives way.
local function giveWay()
	if not MC.Scanning() then return end
	if ns.Scan.kind == "quick" then ns.Scan.Stop() end
	ns.AH.Hold(3)
end

local function find()
	if button and try(button, "GetParent") ~= nil and textOf(button) ~= "" then return end
	button = nil
	if not MC.Loaded() or type(AuctionHouseFrame) ~= "table" or type(AuctionHouseFrame.GetChildren) ~= "function" then return end
	local ok, kids = pcall(function() return { AuctionHouseFrame:GetChildren() } end)
	for _, b in ipairs(ok and kids or {}) do
		local ours, t = pcall(function() return b:GetObjectType() == "Button" and b:GetText() end)
		if ours and type(t) == "string" and t ~= "" and (b.isMastercraft or t:find("^Mastercraft")) then button = b break end
	end
	if not button then return end
	textAt = GetTime()
	if not hooked[button] and type(button.SetText) == "function" then
		hooked[button] = true
		local b = button
		-- It changes its text before its first question goes out, just in time to stop ours.
		pcall(hooksecurefunc, b, "SetText", function()
			if b ~= button then return end
			textAt = GetTime()
			giveWay()
			if ns.UI.IsOpen() then ns.UI.Refresh() end
		end)
	end
end

-- Starts its scan, or stops it. Only from a click.
function MC.Scan()
	if not ns.AH.open then ns.Fire("STATUS", ns.L.NEED_AH) return end
	find()
	if not MC.Scanning() and ns.Scan.kind == "quick" then ns.Scan.Stop() end
	if button and type(button.Click) == "function" and pcall(button.Click, button) then return end
	MC.Run("scan")
end

--------------------------------------------------------------------------------
-- Its windows, while ours is open
--------------------------------------------------------------------------------

local raised, docked = {}, nil -- raised: frame -> the layer it had before
local ours -- our window

local function open() return ours ~= nil and ours:IsShown() end

-- Its windows are one layer below ours and could not be seen. Layers are left alone in combat, as they can hold protected buttons.
local function raise(front)
	if InCombatLockdown() then return end
	for _, name in ipairs({ "MastercraftFrame", "MastercraftCompact" }) do
		local f = _G[name]
		if type(f) == "table" and try(f, "IsShown") then
			if raised[f] == nil then
				local layer = try(f, "GetFrameStrata")
				if layer == "BACKGROUND" or layer == "LOW" or layer == "MEDIUM" then
					raised[f], front = layer, true
					try(f, "SetFrameStrata", "HIGH")
				end
			end
			if front then try(f, "Raise") end
		end
	end
end
local function lower()
	if InCombatLockdown() then return end -- later, by the ticker
	for f, layer in pairs(raised) do
		try(f, "SetFrameStrata", layer)
		raised[f] = nil
	end
end

-- The tracker sticks to the window of the game, which is out of sight. If the player has put it somewhere, it stays there.
local function dock(again)
	local f = MastercraftGoals
	if type(f) ~= "table" or type(f.SetPoint) ~= "function" then return end
	if not hooked[f] and type(f.Place) == "function" then
		hooked[f] = true
		pcall(hooksecurefunc, f, "Place", function() if docked then docked = nil dock() end end)
	end
	local want = open() and ns.AH.open and ns.db.replace and not ns.UI.gameWindow and saved("settings").goalsDetached ~= true and try(f, "IsShown")
	if not want then
		if docked then
			docked = nil
			try(f, "Place")
		end
		return
	end
	if f.mcMoving then return end
	pcall(function()
		local screen = UIParent:GetWidth()
		local base = UIParent:GetEffectiveScale()
		local mine, its = ours:GetEffectiveScale() / base, f:GetEffectiveScale() / base
		local left, right, wide = ours:GetLeft() * mine, ours:GetRight() * mine, f:GetWidth() * its + 10
		local side = right + wide <= screen and "right" or left - wide >= 0 and "left" or "over"
		if side == docked and not again then return end
		docked = side
		f:ClearAllPoints()
		if side == "right" then f:SetPoint("TOPLEFT", ours, "TOPRIGHT", 10, 0)
		elseif side == "left" then f:SetPoint("TOPRIGHT", ours, "TOPLEFT", -10, 0)
		else f:SetPoint("TOPRIGHT", ours, "TOPRIGHT", math.max(0, screen - right - 4) / its, -62) end -- no room: over the edge, below our buttons
	end)
end

-- A click on a tracked item writes its name into the search field of the game, where nobody would see it.
local function watchSearch()
	local bar = type(AuctionHouseFrame) == "table" and AuctionHouseFrame.SearchBar
	if type(bar) ~= "table" or hooked[bar] or type(bar.SetSearchText) ~= "function" then return end
	hooked[bar] = true
	pcall(hooksecurefunc, bar, "SetSearchText", function(_, name)
		-- With the shift key the game itself writes there.
		if type(name) ~= "string" or name == "" or IsShiftKeyDown() or not open() or not ns.AH.open or ns.UI.gameWindow or ns.UI.Asking() then return end
		ns.UI.SearchFor(name)
	end)
end

-- page: one of its own words for its pages, nil opens where it was
function MC.Open(page)
	MC.Run(page or "")
	raise(true)
	C_Timer.After(0, function() if open() then raise(true) end end)
end
function MC.Tracker()
	MC.Run("track")
	dock()
end

local mark
local function look()
	if not MC.Loaded() then return end
	if ns.AH.open then
		find()
		giveWay()
		watchSearch()
	end
	if open() then raise() elseif next(raised) then lower() end
	dock()
	if open() and ns.UI.page == "mastercraft" then
		local now = MC.Mark()
		if now ~= mark then mark = now ns.UI.Refresh() end
	end
end

-- Called when our window has been built
function MC.Attach(window)
	if ours or not MC.Loaded() then return end
	ours = window
	window:HookScript("OnShow", function() C_Timer.After(0, look) end)
	window:HookScript("OnHide", function() lower() dock() end)
end
hooksecurefunc(ns.UI, "Build", function() MC.Attach(ns.UI.window) end)
ns.Listen("OPEN", function() C_Timer.After(0, look) end)
ns.On("PLAYER_LOGIN", function() C_Timer.NewTicker(0.5, look) end)
