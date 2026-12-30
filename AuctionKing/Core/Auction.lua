-- Talking to the auction house: one question at a time, in the speed the game allows.
-- Buying, selling and cancelling only ever run from a click of the player.
local _, ns = ...

local AH = { open = false }
ns.AH = AH
local A = C_AuctionHouse

--------------------------------------------------------------------------------
-- Queue
--------------------------------------------------------------------------------

local queue, nextAt, hold = {}, 0, 0
function AH.Hold(seconds) hold = math.max(hold, GetTime() + seconds) end
-- Background work waits while the player buys, reads a question, or is on the page for selling. A scan the player
-- started there goes on.
function AH.Held() return GetTime() < hold or ns.UI.Asking() or not ns.Scan.manual and AH.Selling ~= nil and AH.Selling() end
-- The game silently drops what is sent while it is not ready, so nothing is ever sent then.
function AH.IsReady() return A.IsThrottledMessageSystemReady() end
local function background(q) return q.kind == "search-check" or q.kind == "browse" and AH.BrowseMode() ~= "user" end
local pages -- when a page of a search was asked for; the answers do not say which question they belong to
local function pump()
	if not AH.open or #queue == 0 or GetTime() < nextAt or not A.IsThrottledMessageSystemReady() then return end
	local p = AH.posting
	if p and not p.asking and GetTime() - p.at < 10 then return end -- an auction is on its way
	local n = 1
	if AH.Held() then while queue[n] and background(queue[n]) do n = n + 1 end end
	if not queue[n] then return end
	if queue[n].kind == "browse" then
		if pages and GetTime() - pages < 4 then return end
		pages = GetTime()
	end
	nextAt = GetTime() + 0.15
	table.remove(queue, n).fn()
end
-- A new question replaces a waiting one of the same kind. first: before all others
local function ask(kind, fn, first)
	for i = #queue, 1, -1 do if queue[i].kind == kind then table.remove(queue, i) end end
	table.insert(queue, first and 1 or #queue + 1, { kind = kind, fn = fn })
	pump()
end
AH.Ask = ask
function AH.Drop(kind)
	for i = #queue, 1, -1 do if queue[i].kind == kind then table.remove(queue, i) end end
end
ns.On("AUCTION_HOUSE_THROTTLED_SYSTEM_READY", pump)

local function sorts(...)
	local out = {}
	for i = 1, select("#", ...) do out[i] = { sortOrder = Enum.AuctionHouseSortOrder[select(i, ...)], reverseSort = false } end
	return out
end

--------------------------------------------------------------------------------
-- Browsing: a search of the player, or all pages for the quick scan
--------------------------------------------------------------------------------

AH.results = {}
local browse -- { mode, query, more }

local function page(list, fresh)
	pages = nil
	if not browse or not browse.sent then return end
	browse.sent, browse.last = nil, GetTime()
	browse.full = A.HasFullBrowseResults()
	if browse.mode == "scan" then
		ns.Scan.Page(list, browse.full)
		if browse and not browse.full then AH.More() end
		return
	end
	if browse.mode == "watch" then
		for _, r in ipairs(list) do if r.itemKey then ns.Watch.See(r.itemKey, r.minPrice, r.totalQuantity, r.containsOwnerItem) end end
		if browse.full then
			AH.EndBrowse()
			ns.Watch.Answered()
		else AH.More() end
		return
	end
	if fresh then AH.results = {} end
	for _, r in ipairs(list) do
		if r.itemKey then AH.results[#AH.results + 1] = { id = r.itemKey.itemID, key = r.itemKey, min = r.minPrice, count = r.totalQuantity, own = r.containsOwnerItem } end
	end
	AH.full, AH.searching = browse.full, false
	ns.Fire("RESULTS")
end
ns.On("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", function() page(A.GetBrowseResults(), true) end)
ns.On("AUCTION_HOUSE_BROWSE_RESULTS_ADDED", function(added) page(added or {}, false) end)

-- mode: "user" or "scan"
function AH.Browse(mode, query)
	query.sorts = sorts("Price", "Name")
	query.filters, query.itemClassFilters = query.filters or {}, query.itemClassFilters or {}
	local b = { mode = mode, query = query }
	browse = b
	if mode == "user" then
		AH.searching, AH.lastSearch = true, GetTime()
		if ns.Scan.kind == "quick" then ns.Scan.Stop() end
		browse = b
	end
	ask("browse", function()
		b.sent = true
		A.SendBrowseQuery(query)
	end, mode == "user")
end
function AH.More()
	local b = browse
	if not b or b.sent or b.full then return end
	ask("browse", function()
		b.sent = true
		A.RequestMoreBrowseResults()
	end, b.mode == "user")
end
function AH.BrowseMode() return browse and browse.mode end
function AH.EndBrowse() AH.Drop("browse") browse = nil end

-- A list of items at once, for the shopping lists
function AH.FindItems(ids)
	local keys = {}
	for i = 1, math.min(#ids, 100) do keys[i] = A.MakeItemKey(ids[i]) end
	if #keys == 0 then return end
	if ns.Scan.kind == "quick" then ns.Scan.Stop() end
	local b = { mode = "user" }
	browse, AH.searching, AH.lastSearch = b, true, GetTime()
	ask("browse", function()
		b.sent = true
		A.SearchForItemKeys(keys, sorts("Price", "Name"))
	end, true)
end

-- The items with a wish price, in the background
function AH.WatchItems(ids)
	local keys = {}
	for i, id in ipairs(ids) do keys[i] = A.MakeItemKey(id) end
	local b = { mode = "watch" }
	browse = b
	ask("browse", function()
		b.sent = true
		A.SearchForItemKeys(keys, sorts("Price", "Name"))
	end)
end

--------------------------------------------------------------------------------
-- All offers of one item
--------------------------------------------------------------------------------

local function same(a, b)
	return a.itemID == b.itemID and (a.itemLevel or 0) == (b.itemLevel or 0) and (a.itemSuffix or 0) == (b.itemSuffix or 0)
end

local waiting = {} -- searches in the background: { key, done }

-- rows: unit (price of one), count, own, mine (pieces of the player). other: cheapest price of somebody else.
-- { key, id, goods (true: sold by the piece at one price each), rows, min, count }
local function offers(key, goods)
	local o = { key = key, id = key.itemID, goods = goods, rows = {}, count = 0 }
	if goods then
		for i = 1, A.GetNumCommoditySearchResults(key.itemID) do
			local r = A.GetCommoditySearchResultInfo(key.itemID, i)
			if r then
				local own = r.containsOwnerItem
				local mine = own and ((r.numOwnerItems or 0) > 0 and r.numOwnerItems or r.quantity) or 0
				o.rows[#o.rows + 1] = { unit = r.unitPrice, count = r.quantity, own = own, mine = mine, auctionID = r.auctionID, left = r.timeLeftSeconds }
				if r.quantity > mine and not o.other then o.other = r.unitPrice end
			end
		end
		o.count = A.GetCommoditySearchResultsQuantity(key.itemID)
	else
		for i = 1, A.GetNumItemSearchResults(key) do
			local r = A.GetItemSearchResultInfo(key, i)
			if r then
				local n = math.max(1, r.quantity or 1)
				local row = { count = n, own = r.containsOwnerItem, auctionID = r.auctionID, link = r.itemLink, band = r.timeLeft, left = r.timeLeftSeconds, buyout = r.buyoutAmount, minBid = r.minBid, bid = r.bidAmount, high = r.bidder ~= nil and r.bidder == UnitGUID("player") }
				row.unit = r.buyoutAmount -- the game names the price of one
				o.rows[#o.rows + 1] = row
				if row.unit and not row.own and (not o.other or row.unit < o.other) then o.other = row.unit end
				o.count = o.count + n
			end
		end
	end
	for _, r in ipairs(o.rows) do if r.unit and (not o.min or r.unit < o.min) then o.min = r.unit end end
	return o
end

local function arrived(key, goods, id)
	for i = #waiting, 1, -1 do
		local w = waiting[i]
		if goods and w.key.itemID == id or not goods and same(w.key, key) then
			table.remove(waiting, i)
			local o = offers(w.key, goods)
			-- What was just seen is the newest price there is. Versions of gear are not mixed.
			if not ns.IsGear(o.id) then
				local levels = {}
				for _, r in ipairs(o.rows) do if r.unit then levels[r.unit] = (levels[r.unit] or 0) + r.count end end
				local min, market = ns.Prices.Summary(levels)
				if min and ns.Prices.Put(o.id, min, market, math.max(1, o.count), ns.Now()) or not min and ns.Prices.Put(o.id, 0, 0, 0, ns.Now()) then
					ns.Sync.Live(o.id)
					ns.Prices.Changed()
				end
			end
			w.done(o)
		end
	end
end
ns.On("COMMODITY_SEARCH_RESULTS_UPDATED", function(id) arrived(nil, true, id) end)
ns.On("ITEM_SEARCH_RESULTS_UPDATED", function(key) if key then arrived(key, false) end end)

-- kind: only one search per kind waits. done(offers) is called when the answer is there.
function AH.Search(kind, key, done)
	for i = #waiting, 1, -1 do if waiting[i].kind == kind then table.remove(waiting, i) end end
	local w = { kind = kind, key = key, done = done }
	if kind ~= "check" then AH.Hold(8) end
	ask("search-" .. kind, function()
		waiting[#waiting + 1] = w
		A.SendSearchQuery(key, sorts("Price", "Buyout"), true)
	end, kind ~= "check")
end

--------------------------------------------------------------------------------
-- Buying. Every function here is called from a click.
--------------------------------------------------------------------------------

local deal -- the purchase that is running

function AH.Ready()
	if AH.IsReady() then return true end
	AH.Hold(10) -- so the next click gets through
	ns.Fire("STATUS", ns.L.BUSY)
	return false
end

-- Step 1: the game answers with the exact price. Step 2: AH.ConfirmGoods with a second click.
function AH.BuyGoods(id, count)
	if not AH.Ready() then return end
	deal = { id = id, count = count }
	AH.Hold(30)
	A.StartCommoditiesPurchase(id, count)
	return true
end
ns.On("COMMODITY_PRICE_UPDATED", function(unit, total)
	if not deal or deal.auctionID then return end
	deal.unit, deal.total = unit, total
	ns.Fire("QUOTE", deal)
end)
ns.On("COMMODITY_PRICE_UNAVAILABLE", function() if deal and not deal.auctionID then deal = nil ns.Fire("BOUGHT", false) end end)
function AH.ConfirmGoods()
	if deal and deal.total then A.ConfirmCommoditiesPurchase(deal.id, deal.count) deal.sent = true end
end
function AH.CancelGoods()
	if deal and not deal.auctionID and not deal.sent then A.CancelCommoditiesPurchase() deal = nil end
end
local function bought(ok)
	if ok then ns.Ledger.Add(deal.bid and "bid" or "buy", deal.id, deal.count, -deal.total) end
	deal = nil
	ns.Fire("BOUGHT", ok)
end
ns.On("COMMODITY_PURCHASE_SUCCEEDED", function() if deal and deal.total and not deal.auctionID then bought(true) end end)
ns.On("COMMODITY_PURCHASE_FAILED", function() if deal and not deal.auctionID then bought(false) end end)

-- One auction: amount is the buyout price or a bid
function AH.Bid(row, id, amount)
	if not AH.Ready() then return end
	deal = { id = id, count = row.count, total = amount, auctionID = row.auctionID, bid = amount ~= row.buyout }
	AH.Hold(8)
	A.PlaceBid(row.auctionID, amount)
	return true
end
ns.On("AUCTION_HOUSE_PURCHASE_COMPLETED", function(auctionID) if deal and deal.auctionID == auctionID then bought(true) end end)
ns.On("BID_ADDED", function() if deal and deal.auctionID and deal.bid then deal = nil ns.Fire("BOUGHT", true) end end)

--------------------------------------------------------------------------------
-- Selling
--------------------------------------------------------------------------------

-- Whole silver only, if this auction house takes no copper
function AH.Round(price)
	price = math.max(1, math.floor(price))
	if A.SupportsCopperValues and not A.SupportsCopperValues() then price = math.max(100, math.floor(price / 100) * 100) end
	return price
end

function AH.IsGoods(location)
	local s = A.GetItemCommodityStatus(location)
	if s == Enum.ItemCommodityStatus.Unknown then return nil end
	return s == Enum.ItemCommodityStatus.Commodity
end

function AH.Deposit(location, id, goods, duration, count)
	if goods then return A.CalculateCommodityDeposit(id, duration, count) end
	return A.CalculateItemDeposit(location, duration, count)
end

local last -- the newest auction; the game's question about it may come after an error message
local function current() return AH.posting or last and GetTime() - last.at < 30 and last or nil end
-- No answer to an auction: let the player try again.
local function expire(p)
	p.at = GetTime()
	C_Timer.After(10, function()
		if AH.posting ~= p or p.asking or GetTime() - p.at < 9.5 then return end
		AH.posting = nil
		ns.Trace("no answer")
		ns.Fire("POST_FAILED", ns.L.NO_ANSWER)
	end)
end
-- The game wants a second click, for example for a very low price.
local function again(p)
	if p.asking then return end
	p.asking = true
	ns.Fire("POST_ASK", p)
end

-- Post or ConfirmPost
local function send(p, what)
	AH.posting, last, p.step = p, p, what
	expire(p)
	AH.Hold(6)
	what = what .. (p.goods and "Commodity" or "Item")
	ns.Trace(what, p.id, "x", p.count, "at", p.unit, "duration", p.duration, "ready", A.IsThrottledMessageSystemReady())
	local ok, asks
	if p.goods then ok, asks = pcall(A[what], p.location, p.duration, p.count, p.unit)
	else ok, asks = pcall(A[what], p.location, p.duration, p.count, p.bid, p.unit) end
	ns.Trace("answer", ok, asks)
	if not ok then
		AH.posting, last = nil, nil
		ns.Fire("POST_FAILED")
		return
	end
	if asks then again(p) end
	return true
end

-- post: { location, id, goods, duration, count, unit, bid }. unit is the price of one.
function AH.Post(p)
	if not AH.Ready() then return end
	p.fee = AH.Deposit(p.location, p.id, p.goods, p.duration, p.count) or 0
	return send(p, "Post")
end
-- p: what POST_ASK named
function AH.ConfirmPost(p)
	p.asking = nil
	return send(p, "ConfirmPost")
end
function AH.CancelPost() AH.posting, last = nil, nil end
ns.On("AUCTION_HOUSE_AUCTION_CREATED", function()
	local p = current()
	AH.posting, last = nil, nil
	ns.Trace("created", p and p.id)
	if not p then return end
	if p.fee > 0 then ns.Ledger.Add("fee", p.id, p.count, -p.fee) end
	ns.Fire("POSTED", p)
end)
ns.On("AUCTION_HOUSE_POST_WARNING", function()
	local p = current()
	ns.Trace("warning", p and p.id)
	if not p then return end
	AH.posting = p
	again(p)
	-- The question of the standard window knows nothing of this auction, its button would do nothing.
	C_Timer.After(0, function() if StaticPopup_Hide then StaticPopup_Hide("AUCTION_HOUSE_POST_WARNING") end end)
end)
ns.On("AUCTION_HOUSE_POST_ERROR", function() ns.Trace("post error") AH.posting = nil ns.Fire("POST_FAILED") end)
ns.On("AUCTION_HOUSE_SHOW_ERROR", function(code)
	ns.Trace("error", code)
	if deal then deal = nil ns.Fire("BOUGHT", false) end
	AH.posting = nil
	local text = AuctionHouseUtil and AuctionHouseUtil.GetErrorText and AuctionHouseUtil.GetErrorText(code)
	ns.Fire("POST_FAILED", text ~= "" and text or nil)
end)
ns.On("AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED", function()
	local p = AH.posting
	if not p or p.asking then return end
	ns.Trace("dropped")
	AH.posting = nil
	ns.Fire("POST_FAILED", ns.L.BUSY)
end)
-- The game did not accept the click. After an auction the next click on the normal button sends it without a question.
ns.On("ADDON_ACTION_BLOCKED", function(addon, what)
	if addon ~= "AuctionKing" then return end
	ns.Trace("blocked", what)
	local p = AH.posting
	if p and not p.asking then
		AH.posting = nil
		ns.Fire("POST_BLOCKED", p)
	elseif deal then
		deal = nil
		ns.Fire("BOUGHT", false)
	end
	ns.Fire("STATUS", ns.L.BLOCKED)
end)

--------------------------------------------------------------------------------
-- The player's own auctions and bids
--------------------------------------------------------------------------------

AH.owned, AH.bids = {}, {}
function AH.LoadOwned()
	ask("owned", function() A.QueryOwnedAuctions(sorts("Name")) end)
	ask("bids", function() A.QueryBids(sorts("Name"), {}) end)
end
ns.On("OWNED_AUCTIONS_UPDATED", function()
	AH.owned = {}
	for _, a in ipairs(A.GetOwnedAuctions()) do
		if a.itemKey then
			local n = math.max(1, a.quantity)
			AH.owned[#AH.owned + 1] = { auctionID = a.auctionID, id = a.itemKey.itemID, key = a.itemKey, link = a.itemLink, count = n, sold = a.status == Enum.AuctionStatus.Sold, unit = a.buyoutAmount and (ns.db.ownTotal and a.buyoutAmount / n or a.buyoutAmount), bid = a.bidAmount, left = a.timeLeftSeconds, bidder = a.bidder ~= nil }
		end
	end
	ns.Fire("OWNED")
end)
ns.On("BIDS_UPDATED", function()
	AH.bids = {}
	for _, b in ipairs(A.GetBids()) do
		AH.bids[#AH.bids + 1] = { auctionID = b.auctionID, id = b.itemKey.itemID, key = b.itemKey, link = b.itemLink, count = 1, band = b.timeLeft, minBid = b.minBid, bid = b.bidAmount, buyout = b.buyoutAmount, high = b.bidder ~= nil and b.bidder == UnitGUID("player") }
	end
	ns.Fire("OWNED")
end)

function AH.Cancel(auctionID)
	if not AH.Ready() then return end
	if not A.CanCancelAuction(auctionID) then ns.Fire("STATUS", ns.L.CANT_CANCEL) return end
	A.CancelAuction(auctionID)
	return true
end
ns.On("AUCTION_CANCELED", function(auctionID)
	for i = #AH.owned, 1, -1 do if AH.owned[i].auctionID == auctionID then table.remove(AH.owned, i) end end
	ns.Fire("STATUS", ns.L.CANCELED)
	ns.Fire("OWNED")
end)

-- It is not documented whether the game names the price of one or of all pieces in the list of own auctions. The
-- offers of the item tell.
local function clearUnits(o)
	if ns.db.ownTotal ~= nil or not o.goods then return end
	local own = {}
	for _, r in ipairs(o.rows) do if r.own then own[r.unit] = true end end
	for _, a in ipairs(AH.owned) do
		if a.id == o.id and a.unit and a.count > 1 then
			if own[a.unit] then ns.db.ownTotal = false elseif own[a.unit / a.count] then ns.db.ownTotal = true end
		end
	end
	if ns.db.ownTotal then for _, a in ipairs(AH.owned) do if a.unit then a.unit = a.unit / a.count end end end
end

-- Compares every own auction with the cheapest offer of the others.
function AH.CheckOwned()
	local keys, seen = {}, {}
	for _, a in ipairs(AH.owned) do
		local k = a.key.itemID .. ":" .. (a.key.itemLevel or 0) .. ":" .. (a.key.itemSuffix or 0)
		if not a.sold and not seen[k] then seen[k] = true keys[#keys + 1] = a.key end
	end
	local function step(i)
		local key = keys[i]
		AH.checking = key and i / #keys or nil
		if not key then ns.Fire("OWNED") return end
		local going = true
		local function on()
			if not going then return end
			going = nil
			if AH.open then step(i + 1) else AH.checking = nil end
		end
		AH.Search("check", key, function(o)
			clearUnits(o)
			for _, a in ipairs(AH.owned) do if same(a.key, key) and a.unit then a.other, a.checked = o.other, true end end
			ns.Fire("OWNED")
			on()
		end)
		local function late() if going and AH.Held() then C_Timer.After(2, late) else on() end end
		C_Timer.After(6, late) -- no answer
	end
	step(1)
end

-- true: somebody is cheaper; nil: not known
function AH.Undercut(a)
	if a.sold or not a.unit then return nil end
	if a.checked then return a.other ~= nil and a.other < a.unit end
	if ns.IsGear(a.id) then return nil end
	local min = ns.Prices.Min(a.id)
	return min ~= nil and min < math.floor(a.unit) or nil
end

--------------------------------------------------------------------------------
-- Opening and closing
--------------------------------------------------------------------------------

ns.On("AUCTION_HOUSE_SHOW", function()
	if AH.open then return end
	AH.open = true
	local faction = UnitExists("npc") and UnitFactionGroup("npc")
	AH.neutral = UnitExists("npc") and faction ~= "Alliance" and faction ~= "Horde" or false
	ns.Prices.SetHouse(ns.Prices.HomeKey(AH.neutral))
	ns.Fire("OPEN")
end)
ns.On("AUCTION_HOUSE_CLOSED", function()
	if not AH.open then return end
	AH.open, AH.neutral, AH.searching, AH.checking, AH.posting = false, false, false, nil, nil
	queue, waiting, browse, deal, pages, hold = {}, {}, nil, nil, nil, 0
	AH.results, AH.owned, AH.bids = {}, {}, {}
	ns.Fire("CLOSE")
	ns.Prices.SetHouse(ns.Prices.HomeKey())
end)
function AH.Start() C_Timer.NewTicker(0.2, pump) end
