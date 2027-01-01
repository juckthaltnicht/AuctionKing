-- Takes over the hourly prices of Blizzard's official Battle.net API. A price list from there counts like a complete
-- scan: newer prices from the player or from others stay, and the live sync only has to carry what changed after it.

local _, ns = ...
local Web = {}
ns.Web = Web
local P = ns.Prices
Web.SOURCE = "Blizzard"

-- The numbers Blizzard gives the auction houses, by rule set (game mode of the realm) and faction
local HOUSES = {
	[14] = { A = 110, H = 113, N = 116 }, -- PvP
	[15] = { A = 111, H = 114, N = 117 }, -- normal
	[16] = { A = 119, H = 120, N = 121 }, -- role play
	[18] = { A = 123, H = 124, N = 125 }, -- role play PvP
}

function Web.House()
	local rules, faction = (P.key or ""):match("^%d+%-(%d+)%-(%a)$")
	local h = rules and HOUSES[tonumber(rules)]
	return h and h[faction]
end

-- Line: id:min:market:count:usual:sold:known days,market,count;...   sold: ten times the pieces sold per day
-- usual, sold, known and the days are 0 or missing, Blizzard does not name them.
-- live = true: prices of Blizzard. Anything else is not taken: AuctionKing_Data of older versions had another source.
function Web.Load()
	local id = Web.House()
	local all = ns.db.web and type(AuctionKingData) == "table" and AuctionKingData
	local data = all and id and all[id]
	local house = P.house
	if type(data) ~= "table" or not data.live or type(data.text) ~= "string" or type(data.at) ~= "number" or data.at > ns.Now() + 3600 then return end
	-- The same prices can come again with more history: built says when the file was written.
	local built = tonumber(data.built) or data.at
	if house.built and house.built >= built then return end
	if Web.busy then Web.again = true return end
	Web.busy = house
	local lines = {}
	for line in data.text:gmatch("[^\n]+") do lines[#lines + 1] = line end
	all[id] = nil -- the text is large
	local found = {}
	local usuals, solds = house.usual or {}, house.sold or {}
	local function free()
		Web.busy = nil
		if Web.again then Web.again = nil Web.Load() end
	end
	ns.Work(#lines, function(i)
		local item, min, market, count, usual, sold, known, days = lines[i]:match("^(%d+):(%d+):(%d+):(%d+):(%d+):(%d+):(%d+) (.*)$")
		item, min, count = tonumber(item), tonumber(min), tonumber(count)
		if not item then return end
		if min > 0 and count > 0 then found[item] = { min, tonumber(market), count } end
		if tonumber(usual) > 0 then usuals[item] = usual .. ":" .. known end
		if tonumber(sold) > 0 then solds[item] = tonumber(sold) end
		P.Merge(item, days)
	end, function()
		if not next(found) then free() return end
		house.usual, house.sold = usuals, solds
		local newer = data.at > house.at
		local function done()
			house.source, house.web, house.built = Web.SOURCE, math.max(house.web or 0, data.at), built
			P.Changed()
			free()
			if newer and house.at == data.at and P.key == P.HomeKey() then ns.Fire("WEB") end
		end
		if newer then P.PutAll(found, data.at, Web.SOURCE, done) else done() end
	end, function()
		if P.house == house then return true end
		if Web.busy == house then Web.busy = nil end -- another auction house was opened meanwhile
	end)
end

local HOUR = 3600

-- Older than an hour, although a scan or other players could have brought something newer
function Web.Old() return P.house ~= nil and P.house.at > 0 and ns.Now() - P.house.at > HOUR end

-- A line for the player if the prices are old, otherwise nil
function Web.Note()
	if Web.Old() then return ns.L.WEB_OLD end
end

-- Pieces sold per day, nil if unknown
function Web.Sold(id)
	local s = P.house and P.house.sold and P.house.sold[id]
	return s and s / 10
end

function Web.Text(sold) return sold >= 10 and ns.Number(math.floor(sold + 0.5)) or tostring(sold) end

function Web.Start()
	-- Versions before 1.4.0 had another source. Its time says nothing about the prices of Blizzard.
	for _, h in pairs(ns.db.houses) do if type(h) == "table" and h.source ~= Web.SOURCE then h.web, h.built = nil, nil end end
	Web.Load()
end
