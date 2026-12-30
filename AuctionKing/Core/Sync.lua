-- Shares prices with other players of the same auction house who use this add-on, through the add-on channel of
-- the game. Nothing is shown in the chat, and nothing but prices is sent. Whoever has the newest scan sends only
-- what changed since the data of the player who asks, one short message at a time, and everybody listens.
--
--   H1|house|time|items              "my newest scan is from ..."
--   R1|house|time|player             "please send what changed since ..."
--   D1|house|time|since|part|of|...  prices
--   L1|house|time|...                single prices somebody just looked at
-- Times are hexadecimal seconds. The packed prices are described at pack().
local _, ns = ...

local Sync = { peers = {}, got = 0, sent = 0 }
ns.Sync = Sync
local PREFIX, GAP = "AuctionKing", 1.15
local P = ns.Prices

--------------------------------------------------------------------------------
-- Packing: six bits per letter
--------------------------------------------------------------------------------

local LETTERS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
local TO, FROM = {}, {}
for i = 1, 64 do
	local c = LETTERS:sub(i, i)
	TO[i - 1], FROM[c] = c, i - 1
end

local function floating(v, bits) -- a number as steps * 2^e with e up to 15
	local e, limit = 0, 2 ^ bits
	while v >= limit do v, e = v / 2, e + 1 end
	return math.floor(v), e
end

-- Item: distance to the item before (five bits per letter, the sixth: more follows), price (3 letters, 14 bits and
-- exponent; 0: sold out, then nothing follows), market price as a multiple (1), quantity (2, 8 bits and exponent).
local function pack(id, before, r)
	local out, d = {}, id - before
	repeat
		local low = d % 32
		d = math.floor(d / 32)
		out[#out + 1] = TO[low + (d > 0 and 32 or 0)]
	until d == 0
	local m, e = 0, 0
	if r.count > 0 then m, e = floating(r.min, 14) end
	if e > 15 then return nil end
	local v = m + e * 16384
	out[#out + 1] = TO[v % 64] .. TO[math.floor(v / 64) % 64] .. TO[math.floor(v / 4096)]
	if m > 0 then
		out[#out + 1] = TO[math.max(0, math.min(63, math.floor(math.log(math.max(1, r.market / r.min)) / math.log(2) * 16 + 0.5)))]
		local c, ce = floating(math.min(r.count, 8000000), 8)
		v = c + ce * 256
		out[#out + 1] = TO[v % 64] .. TO[math.floor(v / 64)]
	end
	return table.concat(out)
end

-- Calls take(id, min, market, count) for every item. false if the text is damaged.
local function unpackPrices(s, take)
	local i, id = 1, 0
	local function letter()
		local v = FROM[s:sub(i, i)]
		i = i + 1
		return v
	end
	while i <= #s do
		local d, f = 0, 1
		while true do
			local v = letter()
			if not v or f > 2 ^ 25 then return false end
			d, f = d + (v % 32) * f, f * 32
			if v < 32 then break end
		end
		id = id + d
		local a, b, c = letter(), letter(), letter()
		if not c then return false end
		local v = a + b * 64 + c * 4096
		local min = (v % 16384) * 2 ^ math.floor(v / 16384)
		if min == 0 then take(id, 0, 0, 0) else
			local k, x, y = letter(), letter(), letter()
			if not y then return false end
			local n = x + y * 64
			take(id, min, min * 2 ^ (k / 16), (n % 256) * 2 ^ math.floor(n / 256))
		end
	end
	return true
end
Sync.Pack, Sync.Unpack = pack, unpackPrices

--------------------------------------------------------------------------------
-- Sending
--------------------------------------------------------------------------------

local channel, outbox, pauseUntil = nil, {}, 0

local function me() return (UnitName("player")) end
local function short(name) return name:match("^[^-]+") end
local function neutral() return ns.AH.neutral end

function Sync.ChannelName()
	local _, rules, faction = P.HomeKey():match("^(%d+)-(%d+)-(%a)$")
	return "AuctionKing" .. rules .. faction
end

local function carriers()
	local out = {}
	if ns.db.sync == "all" and channel then out[1] = "CHANNEL" end
	if ns.db.sync ~= "off" and IsInGuild and IsInGuild() then out[#out + 1] = "GUILD" end
	return out
end

-- The game forbids or slows down add-on messages at times. Then nothing is sent.
local function held()
	if GetTime() < pauseUntil or IsInInstance() then return true end
	if InCombatLockdown() and not ns.db.syncCombat then return true end
	local C = C_ChatInfo
	return C.InChatMessagingLockdown and C.InChatMessagingLockdown() or C.AreOutgoingAddonChatMessagesRestricted and C.AreOutgoingAddonChatMessagesRestricted() or false
end

local function post(text, carrier) outbox[#outbox + 1] = { text, carrier } end

local function pumpOut()
	local m = outbox[1]
	if not m or held() then return end
	table.remove(outbox, 1)
	local result
	if m[2] == "CHANNEL" then
		channel = GetChannelName(Sync.ChannelName())
		if not channel or channel == 0 then channel = nil return end
		result = C_ChatInfo.SendAddonMessage(PREFIX, m[1], "CHANNEL", channel)
	else
		result = C_ChatInfo.SendAddonMessage(PREFIX, m[1], m[2])
	end
	if result == 3 or result == 8 then -- too fast: the same message again later
		table.insert(outbox, 1, m)
		pauseUntil = GetTime() + 10
	else
		Sync.sent = Sync.sent + 1
	end
	if #outbox == 0 and Sync.sending then Sync.sending = nil ns.Fire("SYNC") end
end

function Sync.Peers()
	local n, now = 0, GetTime()
	for name, t in pairs(Sync.peers) do if now - t > 3600 then Sync.peers[name] = nil else n = n + 1 end end
	return n
end
-- With many players around, everybody waits a random time, so only one of them answers.
local function wait(least) return least + math.random() * math.min(40, 3 + Sync.Peers() * 0.2) end

local function hello(carrier) post(("H1|%s|%x|%d"):format(P.key, P.house.at, 0), carrier) end
function Sync.Announce()
	if ns.db.sync == "off" or not ns.db.syncSend or neutral() then return end
	for _, c in ipairs(carriers()) do hello(c) end
end

-- since: only what changed after this time
local function sendData(since, carrier)
	if Sync.sending then return end
	local ids, at = {}, P.house.at
	P.Each(function(id, r) if r.changed > since and (r.count > 0 or since > 0) and r.seen <= at then ids[#ids + 1] = id end end)
	table.sort(ids)
	local parts, part, before = {}, "", 0
	for _, id in ipairs(ids) do
		local r = P.Get(id)
		local s = pack(id, before, r)
		if s and #part + #s > 195 then
			parts[#parts + 1] = part
			part, before = "", 0
			s = pack(id, before, r)
		end
		if s then part, before = part .. s, id end
	end
	parts[#parts + 1] = part
	Sync.sending = true
	for i, s in ipairs(parts) do post(("D1|%s|%x|%x|%d|%d|%s"):format(P.key, at, since, i, #parts, s), carrier) end
	ns.Fire("SYNC")
end

-- Prices of single items the player just looked at, together every 30 seconds
local fresh = {}
local flush = ns.Soon(30, function()
	local ids = {}
	for id in pairs(fresh) do ids[#ids + 1] = id end
	fresh = {}
	table.sort(ids)
	local s, before = "", 0
	for _, id in ipairs(ids) do
		local r = P.Get(id)
		local p = r and pack(id, before, r)
		if p and #s + #p < 200 then s, before = s .. p, id end
	end
	if s == "" or neutral() then return end
	for _, c in ipairs(carriers()) do post(("L1|%s|%x|%s"):format(P.key, ns.Now(), s), c) end
end)
function Sync.Live(id)
	if ns.db.sync == "off" or not ns.db.syncSend or neutral() or Sync.Peers() == 0 then return end
	fresh[id] = true
	flush()
end

--------------------------------------------------------------------------------
-- Receiving
--------------------------------------------------------------------------------

local MARGIN = 120 -- two scans this close count as equally new
local newest, asks, coming, heardAsk = {}, nil, nil, {}
local changed = ns.Soon(1.5, function() P.Changed() ns.Fire("SYNC") end)

-- Prices that are far away from everything seen on several days are not believed.
local function believable(id, min)
	if min == 0 or not ns.db.syncGuard then return true end
	local usual, days = P.Usual(id)
	return not usual or days < 3 or (min < usual * 20 and min > usual / 20)
end
local function take(at)
	return function(id, min, market, count)
		if id > 0 and id < 1000000 and believable(id, min) then
			P.Put(id, min, market, count, at)
			Sync.got = Sync.got + 1
		end
	end
end

local function request(carrier, name)
	post(("R1|%s|%x|%s"):format(P.key, P.house.at, name), carrier)
end

local receive = {}

function receive.H1(carrier, sender, at)
	newest[carrier] = math.max(newest[carrier] or 0, at)
	local mine = P.house.at
	if at < mine - MARGIN and ns.db.syncSend then
		-- He has older data: say so, unless somebody else is faster.
		newest[carrier] = 0
		C_Timer.After(wait(2), function() if (newest[carrier] or 0) < P.house.at - MARGIN and #outbox < 5 then newest[carrier] = P.house.at hello(carrier) end end)
	elseif at > mine + MARGIN and ns.db.syncReceive then
		heardAsk[carrier] = nil
		C_Timer.After(wait(1), function()
			if P.house.at >= at - MARGIN or (coming and GetTime() - coming.last < 15) then return end
			if heardAsk[carrier] and heardAsk[carrier] <= P.house.at then return end -- somebody asked for all we need
			request(carrier, short(sender))
		end)
	end
end

function receive.R1(carrier, _, since, name)
	heardAsk[carrier] = math.min(heardAsk[carrier] or since, since)
	if name ~= me() or not ns.db.syncSend then return end
	if asks then asks = math.min(asks, since) return end
	asks = since
	C_Timer.After(4, function()
		local from = asks
		asks = nil
		if P.house.at > from then sendData(from, carrier) end
	end)
end

function receive.D1(carrier, sender, at, rest)
	if not ns.db.syncReceive then return end
	local since, part, of, data = rest:match("^(%x+)|(%d+)|(%d+)|(.*)$")
	since, part, of = tonumber(since or "", 16), tonumber(part), tonumber(of)
	if not of or part < 1 or part > of or of > 2000 then return end
	if at <= P.house.at then return end
	if not coming or coming.sender ~= sender or coming.at ~= at then
		coming = { sender = sender, at = at, since = since, of = of, parts = {}, n = 0 }
		Sync.receiving = 0
	end
	local c = coming
	c.last = GetTime()
	if c.parts[part] or not unpackPrices(data, take(at)) then return end
	c.parts[part], c.n = true, c.n + 1
	Sync.receiving = c.n / c.of
	changed()
	local last = c.last
	if c.n == c.of then
		-- Complete: the picture of the house is now as new as the one of the sender, if nothing in between is missing.
		if P.house.at >= c.since then P.house.at, P.house.by = at, short(sender) end
		coming, Sync.receiving = nil, nil
		Sync.last = { at = at, name = short(sender) }
		if ns.db.syncChat then ns.Say(ns.L.SYNC_GOT:format(short(sender), ns.Ago(at))) end
		ns.Fire("SYNC")
	else
		C_Timer.After(30, function()
			if coming ~= c or c.last ~= last then return end
			coming, Sync.receiving = nil, nil
			if P.house.at < at - MARGIN then request(carrier, short(sender)) end -- parts got lost: once more
		end)
	end
end

function receive.L1(_, sender, at, data)
	if not ns.db.syncReceive then return end
	unpackPrices(data, take(at))
	Sync.last = { at = at, name = short(sender) }
	changed()
end

ns.On("CHAT_MSG_ADDON", function(prefix, text, carrier, sender)
	if issecretvalue and (issecretvalue(prefix) or issecretvalue(text) or issecretvalue(sender) or issecretvalue(carrier)) then return end
	if prefix ~= PREFIX or ns.db.sync == "off" or type(sender) ~= "string" or not short(sender) or short(sender) == me() then return end
	if carrier == "CHANNEL" and ns.db.sync ~= "all" or carrier ~= "CHANNEL" and carrier ~= "GUILD" then return end
	local kind, key, time, rest = text:match("^(%w+)|([%d%a-]+)|(%x+)|(.*)$")
	local at = time and tonumber(time, 16)
	if not at or not receive[kind] or key ~= P.key or neutral() then return end
	if at > ns.Now() + 60 or (at < ns.Now() - 14 * 86400 and kind ~= "H1" and kind ~= "R1") then return end -- impossible or useless
	if not Sync.peers[sender] then Sync.peers[sender] = 0 ns.Fire("SYNC") end
	Sync.peers[sender] = GetTime()
	receive[kind](carrier, sender, at, rest)
end)

--------------------------------------------------------------------------------
-- The channel
--------------------------------------------------------------------------------

local function join()
	local name = Sync.ChannelName()
	if ns.db.sync ~= "all" then
		if channel then LeaveChannelByName(name) channel = nil end
		return
	end
	local id = GetChannelName(name)
	if id and id > 0 then
		if not channel then channel = id Sync.Announce() ns.Fire("SYNC") end
		return
	end
	channel = nil
	JoinTemporaryChannel(name)
	C_Timer.After(3, function()
		id = GetChannelName(name)
		if ns.db.sync == "all" and id and id > 0 and not channel then channel = id hello("CHANNEL") ns.Fire("SYNC") end
	end)
end

function Sync.State()
	if ns.db.sync == "off" then return "off" end
	if #carriers() == 0 then return "wait" end
	return Sync.Peers() > 0 and "on" or "alone"
end

ns.Listen("SETTING", function(key) if key == "sync" then outbox, Sync.sending = {}, nil join() ns.Fire("SYNC") end end)

function Sync.Start()
	if not (C_ChatInfo and C_ChatInfo.SendAddonMessage and JoinTemporaryChannel) then ns.db.sync = "off" return end
	C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
	-- Later than the channels of the game, so their numbers stay the same.
	C_Timer.After(12, function()
		join()
		if ns.db.sync ~= "off" and IsInGuild and IsInGuild() then hello("GUILD") end
	end)
	C_Timer.NewTicker(GAP, pumpOut)
	C_Timer.NewTicker(60, function() if ns.db.sync == "all" and not channel then join() end end)
	-- From time to time, in case somebody missed the news
	C_Timer.NewTicker(1200, function() if P.house.at > 0 and Sync.Peers() > 0 then C_Timer.After(math.random() * 300, Sync.Announce) end end)
end
