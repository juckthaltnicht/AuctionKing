-- Helpers used everywhere: events, work spread over frames, money, time, items.
local ADDON, ns = ...

ns.VERSION = C_AddOns.GetAddOnMetadata(ADDON, "Version") or "?"
ns.TEX = "Interface\\AddOns\\AuctionKing\\Media\\ui\\"
ns.LOGO = "Interface\\AddOns\\AuctionKing\\Media\\logo"
ns.HERO = "Interface\\AddOns\\AuctionKing\\Media\\hero"

-- The three durations of an auction. The game names them, so its own texts count.
ns.HOURS = { 2, 8, 24 }
for i, text in pairs({ AUCTION_DURATION_ONE or false, AUCTION_DURATION_TWO or false, AUCTION_DURATION_THREE or false }) do
	local hours = text and tonumber(text:match("%d+"))
	if hours then ns.HOURS[i], ns.L["DURATION_" .. i] = hours, text end
end

function ns.Say(text) print("|cfff5b83dAuctionKing:|r " .. text) end

--------------------------------------------------------------------------------
-- Events of the game (On) and of the add-on (Listen, Fire)
--------------------------------------------------------------------------------

local frame, handlers, listeners = CreateFrame("Frame"), {}, {}
frame:SetScript("OnEvent", function(_, event, ...)
	for _, fn in ipairs(handlers[event]) do fn(...) end
end)
function ns.On(event, fn)
	if not handlers[event] then
		handlers[event] = {}
		pcall(frame.RegisterEvent, frame, event) -- not every client has every event
	end
	table.insert(handlers[event], fn)
end
function ns.Listen(message, fn)
	listeners[message] = listeners[message] or {}
	table.insert(listeners[message], fn)
end
function ns.Fire(message, ...)
	for _, fn in ipairs(listeners[message] or {}) do fn(...) end
end

--------------------------------------------------------------------------------
-- Long work, a few milliseconds per frame, so the game stays smooth
--------------------------------------------------------------------------------

local BUDGET = { 4, 10, 25 }
-- Calls step(1) to step(n), then done(). Stops when alive() is false. every: how often the time is checked
-- fast: the player waits for it, so it may take more of each frame
function ns.Work(n, step, done, alive, every, fast)
	every = every or 40
	local i = 0
	local function go()
		if alive and not alive() then return end
		local stop = debugprofilestop() + (fast and math.max(20, BUDGET[ns.db.speed]) or BUDGET[ns.db.speed])
		while i < n do
			i = i + 1
			step(i)
			if i % every == 0 and debugprofilestop() > stop then C_Timer.After(0, go) return end
		end
		done()
	end
	go()
end

-- The last steps of posting, kept in the saved variables to find out why an auction was not created.
function ns.Trace(...) ns.Note(ns.db.trace, ...) end
function ns.Note(t, ...)
	local parts = {}
	for i = 1, select("#", ...) do parts[i] = tostring((select(i, ...))) end
	t[#t + 1] = date("%d.%m. %H:%M:%S ") .. table.concat(parts, " ")
	while #t > 80 do table.remove(t, 1) end
end

-- Calls fn once, a moment after the last of many calls of the returned function.
function ns.Soon(delay, fn)
	local waiting
	return function()
		if waiting then return end
		waiting = true
		C_Timer.After(delay, function() waiting = nil fn() end)
	end
end

--------------------------------------------------------------------------------
-- Colours, numbers, money, time
--------------------------------------------------------------------------------

function ns.RGB(hex) return tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255 end
function ns.Hex(r, g, b) return ("%02x%02x%02x"):format(math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5)) end

function ns.Number(n) return BreakUpLargeNumbers and BreakUpLargeNumbers(n) or tostring(n) end

local ICON = "|TInterface\\MoneyFrame\\UI-%sIcon:0:0:2:0|t"
-- 12g 34s 56c; from 100 gold on without copper, unless all of it is wanted.
function ns.Money(copper, all)
	if not copper then return "-" end
	local sign = copper < 0 and "-" or ""
	copper = math.floor(math.abs(copper) + 0.5)
	local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
	local L, icons, out = ns.L, ns.db.coinIcons, {}
	if g > 0 then out[1] = ns.Number(g) .. (icons and ICON:format("Gold") or "|cfff2c14e" .. L.GOLD .. "|r") end
	if s > 0 then out[#out + 1] = s .. (icons and ICON:format("Silver") or "|cffb9c2d0" .. L.SILVER .. "|r") end
	if (c > 0 and (all or g < 100)) or copper == 0 then out[#out + 1] = c .. (icons and ICON:format("Copper") or "|cffd08a5b" .. L.COPPER .. "|r") end
	return sign .. table.concat(out, " ")
end

-- The own name as others see it. WoW Forever has first and last names, elsewhere the second value is the realm.
function ns.FullName()
	local name, second = UnitName("player")
	if second and second ~= "" and second ~= GetRealmName() and second ~= (GetNormalizedRealmName and GetNormalizedRealmName()) then
		local C = Constants and Constants.CharacterNameSeparatorConsts
		return name .. (C and C.CHARACTERNAME_SURNAME_SEPARATOR or " ") .. second
	end
	return name
end

function ns.Now() return GetServerTime() end
function ns.Day(t) return math.floor((t or ns.Now()) / 86400) end

function ns.Span(seconds)
	local L, m = ns.L, math.floor(seconds / 60)
	if m < 1 then return L.T_NOW end
	if m < 120 then return L.T_MIN:format(m) end -- "1 h" could mean almost two
	if m < 2880 then return L.T_HOUR:format(math.floor(m / 60)) end
	return L.T_DAY:format(math.floor(m / 1440))
end
function ns.Ago(t)
	if not t or t == 0 then return ns.L.NEVER end
	local s = ns.Now() - t
	return s < 60 and ns.L.JUST_NOW or ns.L.AGO:format(ns.Span(s))
end

--------------------------------------------------------------------------------
-- Items. Names arrive from the server later, then ITEMS is fired.
--------------------------------------------------------------------------------

local arrived = ns.Soon(0.3, function() ns.Fire("ITEMS") end)
local asked = {}
ns.On("ITEM_DATA_LOAD_RESULT", function(id, ok)
	if not asked[id] then return end
	asked[id] = nil
	if ok then
		ns.db.names[id] = C_Item.GetItemNameByID(id) or ns.db.names[id]
		arrived()
	end
end)

-- name (nil while loading), icon, quality
function ns.Item(id)
	local name = C_Item.GetItemNameByID(id)
	if name and name ~= "" then
		ns.db.names[id] = name
	else
		name = ns.db.names[id]
		if not asked[id] then
			asked[id] = true
			C_Item.RequestLoadItemDataByID(id)
		end
	end
	return name, C_Item.GetItemIconByID(id), C_Item.GetItemQualityByID(id)
end

function ns.QualityColor(quality)
	local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality or 1]
	if c then return c.r * 0.82 + 0.18, c.g * 0.82 + 0.18, c.b * 0.82 + 0.18 end -- a little lighter, for the dark background
	return 1, 1, 1
end

-- Small letters, also for umlauts, accents and Cyrillic
function ns.Lower(text)
	return (text:lower():gsub("\195([\128-\150\152-\158])", function(c) return "\195" .. string.char(c:byte() + 32) end)
		:gsub("\208([\129\144-\175])", function(c)
			local b = c:byte()
			if b == 129 then return "\209\145" end
			return b < 160 and "\208" .. string.char(b + 32) or "\209" .. string.char(b - 32)
		end))
end

-- The number of an item from a link or (a part of) its name
function ns.FindId(text)
	local id = tonumber(text:match("item:(%d+)"))
	local want = ns.Lower(text):match("^%s*(.-)%s*$")
	if id or want == "" then return id end
	local best
	for i, n in pairs(ns.db.names) do
		local low = ns.Lower(n)
		if low == want then return i end
		if low:find(want, 1, true) and (not best or #n < #ns.db.names[best]) then best = i end
	end
	return best
end

-- Items with this text in their name, the best matches first
function ns.FindItems(text, max)
	local id = tonumber(text:match("item:(%d+)"))
	if id then return { id } end
	local want, out = ns.Lower(text):match("^%s*(.-)%s*$"), {}
	if want == "" then return out end
	for i, n in pairs(ns.db.names) do
		local at = ns.Lower(n):find(want, 1, true)
		if at then out[#out + 1] = { i, at == 1 and 0 or 1, #n, n } end
	end
	table.sort(out, function(a, b)
		for k = 2, 4 do if a[k] ~= b[k] then return a[k] < b[k] end end
		return a[1] < b[1]
	end)
	for i = 1, #out do out[i] = i <= max and out[i][1] or nil end
	return out
end

-- What a merchant pays for one
function ns.VendorPrice(id)
	local price = select(11, C_Item.GetItemInfo(id))
	return price and price > 0 and price or nil
end

-- Weapons and armour come in many versions under one number.
function ns.IsGear(id)
	local class = select(6, C_Item.GetItemInfoInstant(id))
	return class == 2 or class == 4
end
