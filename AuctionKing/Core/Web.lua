-- Takes over the prices of the add-on AuctionKing_Data, if it is installed. Its data comes from Forever AH
-- (forever-ah.com) and the Battle.net API of Blizzard. A price list from there counts like a complete scan: newer
-- prices from the player or from others stay, and the live sync only has to carry what changed after it.
local _, ns = ...

local Web = {}
ns.Web = Web
local P = ns.Prices
Web.SOURCE = "Forever AH"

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
function Web.Load()
	local id = Web.House()
	local data = ns.db.web and type(AuctionKingData) == "table" and AuctionKingData[id]
	local house = P.house
	if type(data) ~= "table" or type(data.text) ~= "string" or type(data.at) ~= "number" or data.at > ns.Now() + 3600 then return end
	-- The same prices can come again with more history: built says when the file was written.
	local built = tonumber(data.built) or data.at
	if house.built and house.built >= built then return end
	local lines = {}
	for line in data.text:gmatch("[^\n]+") do lines[#lines + 1] = line end
	local found = {}
	house.usual, house.sold = {}, {}
	ns.Work(#lines, function(i)
		local item, min, market, count, usual, sold, known, days = lines[i]:match("^(%d+):(%d+):(%d+):(%d+):(%d+):(%d+):(%d+) (.*)$")
		item, min, count = tonumber(item), tonumber(min), tonumber(count)
		if not item then return end
		if min > 0 and count > 0 then found[item] = { min, tonumber(market), count } end
		if tonumber(usual) > 0 then house.usual[item] = usual .. ":" .. known end
		if tonumber(sold) > 0 then house.sold[item] = tonumber(sold) end
		P.Merge(item, days)
	end, function()
		if not next(found) then return end
		local function done()
			house.web, house.built = data.at, built
			P.Changed()
		end
		if data.at > house.at then P.PutAll(found, data.at, Web.SOURCE, done) else done() end
	end, function() return P.house == house end)
end

-- Pieces sold per day, nil if unknown
function Web.Sold(id)
	local s = P.house and P.house.sold and P.house.sold[id]
	return s and s / 10
end

function Web.Text(sold) return sold >= 10 and ns.Number(math.floor(sold + 0.5)) or tostring(sold) end

function Web.Start()
	Web.Load()
	ns.Listen("SETTING", function(key, value) if key == "web" and value then Web.Load() end end)
end
