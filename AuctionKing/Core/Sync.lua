-- Shares prices with other players of the same auction house who use this add-on, through hidden add-on messages.
-- Nothing is shown in the chat, and nothing but prices is sent. Whoever has the newest scan sends only what changed
-- since the data of the player who asks, and everybody listens.
--
--   H1|house|time|new                "I am here, my newest scan is from ..."; new = 1: I just came, who else is there?
--   R1|house|time|player             "please send what changed since ..."
--   D1|house|time|since|part|of|...  prices
--   L1|house|time|...                single prices somebody just looked at
--   B1|house|time|                   "I am leaving"
-- Times are hexadecimal seconds. The packed prices are described at pack().
--
-- Ways to others ("carriers"): rooms (chat channels, about 250 players each, one server only), the guild, the group,
-- and friends directly, who may play on another server with the same auction house. What arrives on one way is
-- announced on the others, so news also gets from room to room and from server to server.
local _, ns = ...

local Sync = { peers = {}, got = 0, sent = 0 }
ns.Sync = Sync
-- The game counts messages per prefix. Three of them carry a price list three times as fast, and together they stay
-- below 800 bytes per second, which has always been safe.
local PREFIXES = { "AuctionKing", "AuctionKing2", "AuctionKing3" }
local KNOWN = {}
for i, p in ipairs(PREFIXES) do KNOWN[p] = i end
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
-- Who is who
--------------------------------------------------------------------------------

local function plain(v) if issecretvalue and issecretvalue(v) then return nil end return v end
local function short(name) return name:match("^[^-]+") end
local heardMyself -- my name as the game writes it for others, learned from my own messages in a channel
local function me() return heardMyself or ns.FullName() end
local function isMe(name) return name == me() or name == ns.FullName() end
local function neutral() return ns.AH.neutral end

--------------------------------------------------------------------------------
-- Rooms
--------------------------------------------------------------------------------

local ROOMS = { "", "b", "c", "d", "e", "f" } -- a full room refuses, then the next one is tried
local BUSY, BRIDGE = 150, 0.06 -- from so many players on, this part of them also joins the next room and passes news on
local rooms, home, refused, bridge = {}, 1, {}, nil
local dice = math.random() -- drawn once, so the part of bridging players stays the same

function Sync.ChannelName(n)
	local _, rules, faction = P.HomeKey():match("^(%d+)-(%d+)-(%a)$")
	return "AuctionKing" .. rules .. faction .. ROOMS[n or home]
end
local function roomId(name)
	local id = GetChannelName(name)
	return type(id) == "number" and id > 0 and id or nil
end

-- Friends who are online: they can be on another server, where no channel reaches
local direct = {} -- carrier -> when a friend with this add-on was last heard there
local function friends()
	local out = {}
	if ns.db.sync ~= "all" or not ns.db.syncFriends then return out end
	local F, B = C_FriendList, C_BattleNet
	if F and F.GetNumFriends and F.GetFriendInfoByIndex then
		for i = 1, plain(F.GetNumFriends()) or 0 do
			local f = F.GetFriendInfoByIndex(i)
			local name = f and plain(f.connected) and plain(f.name)
			if name and #out < 20 then out[#out + 1] = "WHISPER:" .. name end
		end
	end
	if BNGetNumFriends and B and B.GetFriendAccountInfo and (BNSendGameData or B.SendGameData) then
		for i = 1, plain((BNGetNumFriends())) or 0 do
			local a = B.GetFriendAccountInfo(i)
			local g = a and a.gameAccountInfo
			local id = g and plain(g.isOnline) and plain(g.clientProgram) == (BNET_CLIENT_WOW or "WoW") and plain(g.gameAccountID)
			if id and (not WOW_PROJECT_ID or not plain(g.wowProjectID) or g.wowProjectID == WOW_PROJECT_ID) and #out < 40 then out[#out + 1] = "BN:" .. id end
		end
	end
	return out
end

-- Ways to many players at once
local function carriers()
	local out = {}
	if ns.db.sync == "off" then return out end
	if ns.db.sync == "all" then for name in pairs(rooms) do out[#out + 1] = "CHANNEL:" .. name end end
	table.sort(out)
	if IsInGuild and IsInGuild() then out[#out + 1] = "GUILD" end
	if ns.db.sync == "all" and IsInGroup and IsInGroup() then out[#out + 1] = IsInRaid and IsInRaid() and "RAID" or "PARTY" end
	return out
end
-- All ways, with the friends who use this add-on
local function everywhere()
	local out = carriers()
	for c, t in pairs(direct) do if GetTime() - t < 1800 then out[#out + 1] = c else direct[c] = nil end end
	return out
end

--------------------------------------------------------------------------------
-- Sending: per prefix the game allows ten messages at once and then one per second.
--------------------------------------------------------------------------------

local urgent, bulk, sending = {}, {}, {} -- sending: carrier -> { at, since } of the prices that wait in bulk
local tokens, pauseUntil = { 4, 4, 4 }, 0
local BURST, RATE, TICK = 8, 0.9, 0.2
local join

-- In the open world of WoW Forever, AreOutgoingAddonChatMessagesRestricted is always true although messages arrive.
-- It must not be asked here: until 1.3.5 that kept every message from being sent.
local function held()
	if GetTime() < pauseUntil or IsInInstance() then return true end
	if InCombatLockdown() and not ns.db.syncCombat then return true end
	local C = C_ChatInfo
	return C.InChatMessagingLockdown and plain(C.InChatMessagingLockdown()) ~= false or false
end

local own = {} -- what I sent lately, to know my own messages when the channel returns them
local function transmit(text, carrier, prefix)
	local kind, target = carrier:match("^(%u+):?(.*)$")
	if kind == "BN" then
		local send = C_BattleNet and C_BattleNet.SendGameData or BNSendGameData
		local ok = pcall(send, tonumber(target), prefix, text)
		return ok and 0 or 9
	elseif kind == "CHANNEL" then
		local id = roomId(target)
		if not id or not rooms[target] then return 7 end
		own[text] = GetTime()
		return C_ChatInfo.SendAddonMessage(prefix, text, "CHANNEL", id)
	elseif kind == "WHISPER" then return C_ChatInfo.SendAddonMessage(prefix, text, "WHISPER", target) end
	if kind == "GUILD" and not IsInGuild() or kind == "RAID" and not IsInRaid() or kind == "PARTY" and not IsInGroup() then return 5 end
	return C_ChatInfo.SendAddonMessage(prefix, text, kind)
end

local function drop(carrier) -- the prices that still wait there
	for i = #bulk, 1, -1 do if bulk[i][2] == carrier then table.remove(bulk, i) end end
	sending[carrier] = nil
	Sync.sending = next(sending) ~= nil or nil
	ns.Fire("SYNC")
end

local function pumpOut()
	local b = 1 -- the prefix with the most room
	for i in ipairs(PREFIXES) do
		tokens[i] = math.min(BURST, tokens[i] + TICK * RATE)
		if tokens[i] > tokens[b] then b = i end
	end
	-- Prices leave room for short messages, which go first.
	local list = #urgent > 0 and tokens[b] >= 1 and urgent or #bulk > 0 and tokens[b] >= 3 and bulk or nil
	if not list or held() then return end
	local m = table.remove(list, 1)
	local result = transmit(m[1], m[2], PREFIXES[b])
	tokens[b] = tokens[b] - 1
	if type(result) == "number" and result ~= 0 then
		Sync.failed, Sync.failedAt = result, ns.Now()
		if result == 3 or result == 8 or result == 11 then -- too fast, or a lock: the same message again later
			table.insert(list, 1, m)
			tokens[b] = result == 3 and -2 or 0
			if result ~= 3 then pauseUntil = GetTime() + (result == 11 and 10 or 3) end
			return
		elseif result == 7 then -- not really in this room
			local name = m[2]:match("^CHANNEL:(.+)$")
			if name and rooms[name] then
				rooms[name] = nil
				LeaveChannelByName(name)
				C_Timer.After(20, function() join() end)
			end
			drop(m[2])
			return
		elseif result == 12 then direct[m[2]] = nil end
	else
		Sync.sent = Sync.sent + 1
	end
	if list == bulk then
		local s = sending[m[2]]
		if s then s.left = s.left - 1 if s.left <= 0 then drop(m[2]) end end
	end
end

local function post(text, carrier) urgent[#urgent + 1] = { text, carrier } end

function Sync.Peers()
	local n, now = 0, GetTime()
	for name, t in pairs(Sync.peers) do if now - t > 1200 then Sync.peers[name] = nil else n = n + 1 end end
	return n
end
-- With many players around, everybody waits a random time, so only a few of them answer.
local function wait(least) return least + math.random() * math.min(15, 2 + Sync.Peers() * 0.05) end

local said = {} -- carrier -> when I last said hello there
local function hello(carrier, new)
	for i = #urgent, 1, -1 do if urgent[i][2] == carrier and urgent[i][1]:sub(1, 2) == "H1" then table.remove(urgent, i) end end
	said[carrier] = GetTime()
	post(("H1|%s|%x|%s"):format(P.key, P.house.at, new and "1" or "0"), carrier)
end
function Sync.Announce()
	if ns.db.sync == "off" or not ns.db.syncSend or neutral() then return end
	for _, c in ipairs(everywhere()) do hello(c) end
end

-- since: only what changed after this time
local function sendData(since, carrier)
	if sending[carrier] then return end
	local ids, at = {}, P.house.at
	P.Each(function(id, r) if r.changed > since and (r.count > 0 or since > 0) and r.seen <= at then ids[#ids + 1] = id end end)
	table.sort(ids)
	local parts, part, before = {}, "", 0
	for _, id in ipairs(ids) do
		local r = P.Get(id)
		local s = pack(id, before, r)
		if s and #part + #s > 200 then
			parts[#parts + 1] = part
			part, before = "", 0
			s = pack(id, before, r)
		end
		if s then part, before = part .. s, id end
	end
	parts[#parts + 1] = part
	sending[carrier] = { at = at, since = since, left = #parts }
	Sync.sending = true
	for i, s in ipairs(parts) do bulk[#bulk + 1] = { ("D1|%s|%x|%x|%d|%d|%s"):format(P.key, at, since, i, #parts, s), carrier } end
	ns.Fire("SYNC")
end

-- After an own scan: the changes go straight into the room, nobody has to ask first.
function Sync.Push(since)
	if ns.db.sync == "off" or not ns.db.syncSend or neutral() then return end
	Sync.Announce()
	local room = "CHANNEL:" .. Sync.ChannelName()
	if Sync.Peers() > 0 and rooms[Sync.ChannelName()] and since > 0 and P.house.at - since < 7200 then sendData(since, room) end
end

-- Prices of single items the player just looked at, together every 10 seconds
local fresh = {}
local flush = ns.Soon(10, function()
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
	for _, c in ipairs(everywhere()) do post(("L1|%s|%x|%s"):format(P.key, ns.Now(), s), c) end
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
local newest, asks, coming, heardAsk, wanted = {}, {}, {}, {}, {}
local changed = ns.Soon(1, function() P.Changed() ns.Fire("SYNC") end)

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

local function asked(carrier) -- somebody lately asked for all that we need
	local h = heardAsk[carrier]
	return h and GetTime() - h.t < 20 and h.since <= P.house.at
end
local function request(carrier, name)
	heardAsk[carrier] = { since = P.house.at, t = GetTime() }
	post(("R1|%s|%x|%s"):format(P.key, P.house.at, name), carrier)
end
local function single(carrier) return carrier:find("^WHISPER") ~= nil or carrier:find("^BN") ~= nil end
local function receivingNow() for _, c in pairs(coming) do if GetTime() - c.last < 15 then return true end end end

-- What came on one way is told on the others, by whoever is first.
local function passOn(from)
	if not ns.db.syncSend then return end
	for _, c in ipairs(everywhere()) do
		if c ~= from then
			C_Timer.After(wait(1), function() if (newest[c] or 0) < P.house.at - MARGIN and not neutral() then newest[c] = P.house.at hello(c) end end)
		end
	end
end
ns.Listen("WEB", function() passOn() end) -- a new list of Forever AH came in

local receive = {}

function receive.H1(carrier, sender, at, rest)
	newest[carrier] = single(carrier) and at or math.max(newest[carrier] or 0, at)
	local mine = P.house.at
	if at < mine - MARGIN and ns.db.syncSend then
		-- He has older data: say so, unless somebody else is faster.
		newest[carrier] = 0
		C_Timer.After(wait(1), function() if (newest[carrier] or 0) < P.house.at - MARGIN and #urgent < 12 then newest[carrier] = P.house.at hello(carrier) end end)
	elseif at > mine + MARGIN and ns.db.syncReceive then
		-- Ask, and look again: the request or the answer can get lost.
		local tries = 0
		local function want()
			if P.house.at >= at - MARGIN then return end
			if not receivingNow() and not asked(carrier) then
				request(carrier, short(sender))
				tries = tries + 1
			end
			if tries < 3 and Sync.peers[sender] then C_Timer.After(20 + wait(1), want) end
		end
		local k = carrier .. sender
		if not wanted[k] or GetTime() - wanted[k] > 60 then
			wanted[k] = GetTime()
			C_Timer.After(wait(1), want)
		end
	end
	-- Somebody new wants to know who is there. In a crowd only some answer.
	if rest:sub(1, 1) == "1" and math.random() < 12 / math.max(1, Sync.Peers()) then
		local heard = GetTime()
		C_Timer.After(wait(1.5), function() if (said[carrier] or 0) < heard and #urgent < 12 then hello(carrier) end end)
	end
end

function receive.B1(_, sender)
	Sync.peers[sender] = nil
	ns.Fire("SYNC")
end

function receive.R1(carrier, _, since, name)
	local h = heardAsk[carrier]
	heardAsk[carrier] = { since = h and GetTime() - h.t < 20 and math.min(h.since, since) or since, t = GetTime() }
	if not (single(carrier) or isMe(name)) or not ns.db.syncSend then return end
	if asks[carrier] then asks[carrier] = math.min(asks[carrier], since) return end
	asks[carrier] = since
	C_Timer.After(single(carrier) and 0.5 or 3, function()
		local from = asks[carrier]
		asks[carrier] = nil
		if P.house.at > from then sendData(from, carrier) end
	end)
end

local function progress()
	local best
	for key, c in pairs(coming) do
		if GetTime() - c.last > 60 then coming[key] = nil else best = math.max(best or 0, c.n / c.of) end
	end
	Sync.receiving = best
end

function receive.D1(carrier, sender, at, rest)
	local since, part, of, data = rest:match("^(%x+)|(%d+)|(%d+)|(.*)$")
	since, part, of = tonumber(since or "", 16), tonumber(part), tonumber(of)
	if not of or part < 1 or part > of or of > 2000 then return end
	-- Somebody else already sends the same or more: mine is not needed.
	local s = sending[carrier]
	if s and at >= s.at and since <= s.since and (at > s.at or since < s.since or short(sender) < me()) then drop(carrier) end
	if not ns.db.syncReceive or at <= P.house.at then return end
	local key = ("%s|%x|%x|%d"):format(sender, at, since, of)
	local c = coming[key]
	if not c then
		c = { parts = {}, n = 0, of = of, ids = {} }
		coming[key] = c
	end
	c.last = GetTime()
	local put = take(at)
	if c.parts[part] or not unpackPrices(data, function(id, ...) c.ids[id] = true put(id, ...) end) then return end
	c.parts[part], c.n = true, c.n + 1
	progress()
	changed()
	if c.n == c.of then
		coming[key] = nil
		progress()
		-- Complete: the picture of the house is now as new as the one of the sender, if nothing in between is missing.
		if P.house.at >= since - MARGIN then
			-- The whole list names only what is for sale. Everything else I still had as offered is sold out.
			if since == 0 then P.Each(function(id, r) if r.count > 0 and not c.ids[id] then P.Put(id, 0, 0, 0, at) end end) end
			P.house.at, P.house.by = at, short(sender)
			Sync.last = { at = at, name = short(sender) }
			if ns.db.syncChat then ns.Say(ns.L.SYNC_GOT:format(short(sender), ns.Ago(at))) end
			ns.Fire("SYNC")
			passOn(carrier)
		else
			heardAsk[carrier] = nil
			C_Timer.After(wait(0.5), function()
				if P.house.at < at - MARGIN and not asked(carrier) then request(carrier, short(sender)) end
			end)
		end
	elseif not c.watched then
		c.watched = true
		local function look()
			if coming[key] ~= c then return end
			if GetTime() - c.last < 25 then C_Timer.After(5, look) return end
			coming[key] = nil
			progress()
			ns.Fire("SYNC")
			if P.house.at < at - MARGIN then request(carrier, short(sender)) end -- parts got lost: once more
		end
		C_Timer.After(25, look)
	end
end

function receive.L1(_, sender, at, data)
	if not ns.db.syncReceive then return end
	unpackPrices(data, take(at))
	Sync.last = { at = at, name = short(sender) }
	changed()
end

local function arrived(text, carrier, sender)
	local kind, key, time, rest = text:match("^(%w+)|([%d%a-]+)|(%x+)|(.*)$")
	local at = time and tonumber(time, 16)
	if not at or not receive[kind] or key ~= P.HomeKey() then return end
	if at > ns.Now() + 60 or (at < ns.Now() - 14 * 86400 and kind ~= "H1" and kind ~= "R1" and kind ~= "B1") then return end -- impossible or useless
	-- Whoever says anything is online, also while I am at the neutral auction house.
	local new = not Sync.peers[sender]
	Sync.peers[sender] = GetTime()
	if single(carrier) then direct[carrier] = GetTime() end
	if new then ns.Fire("SYNC") end
	if key ~= P.key or neutral() then return end
	receive[kind](carrier, sender, at, rest)
end

ns.On("CHAT_MSG_ADDON", function(prefix, text, way, sender, _, _, _, room)
	if issecretvalue and (issecretvalue(prefix) or issecretvalue(text) or issecretvalue(sender) or issecretvalue(way) or issecretvalue(room)) then return end
	if not KNOWN[prefix] or ns.db.sync == "off" or type(sender) ~= "string" or type(text) ~= "string" or not short(sender) then return end
	if own[text] and GetTime() - own[text] < 30 and short(sender):match("^%S+") == (UnitName("player")) then heardMyself = short(sender) end
	if isMe(short(sender)) then return end
	local carrier = way
	if way == "CHANNEL" then
		if ns.db.sync ~= "all" then return end
		if type(room) ~= "string" or not rooms[room] then room = Sync.ChannelName() end
		carrier = "CHANNEL:" .. room
	elseif way == "WHISPER" then
		if ns.db.sync ~= "all" or not ns.db.syncFriends then return end
		carrier = "WHISPER:" .. sender
	elseif way == "PARTY" or way == "RAID" then
		if ns.db.sync ~= "all" then return end
	elseif way ~= "GUILD" then return end
	arrived(text, carrier, sender)
end)
ns.On("BN_CHAT_MSG_ADDON", function(prefix, text, _, id)
	if issecretvalue and (issecretvalue(prefix) or issecretvalue(text) or issecretvalue(id)) then return end
	if not KNOWN[prefix] or ns.db.sync ~= "all" or not ns.db.syncFriends or type(text) ~= "string" or not tonumber(id) then return end
	local g = C_BattleNet and C_BattleNet.GetGameAccountInfoByID and C_BattleNet.GetGameAccountInfoByID(id)
	arrived(text, "BN:" .. id, g and plain(g.characterName) or "Battle.net")
end)

--------------------------------------------------------------------------------
-- Coming and going
--------------------------------------------------------------------------------

local function entered(name)
	if rooms[name] then return end
	rooms[name], refused[name] = true, refused[name]
	hello("CHANNEL:" .. name, true)
	ns.Fire("SYNC")
end
local function enter(name)
	if rooms[name] and roomId(name) then return end
	rooms[name] = nil
	if refused[name] and GetTime() < refused[name].till then return end
	if roomId(name) then entered(name) return end
	JoinTemporaryChannel(name)
	C_Timer.After(3, function() if ns.db.sync == "all" and roomId(name) and not (refused[name] and GetTime() < refused[name].till) then entered(name) end end)
end
function join()
	if ns.db.sync ~= "all" then
		for n = 1, #ROOMS do
			local name = Sync.ChannelName(n)
			if rooms[name] or roomId(name) then LeaveChannelByName(name) end
		end
		rooms, home, bridge = {}, 1, nil
		return
	end
	enter(Sync.ChannelName())
	-- In a crowd a few also join the next room, so that news reaches it.
	if not bridge and home < #ROOMS and Sync.Peers() > BUSY and dice < BRIDGE then bridge = home + 1 end
	if bridge then enter(Sync.ChannelName(bridge)) end
end
-- A room can refuse although it stands in the list of channels: right after the login, or when it is full.
ns.On("CHAT_MSG_CHANNEL_NOTICE", function(notice, _, _, _, _, _, _, _, name)
	if type(plain(notice)) ~= "string" or type(plain(name)) ~= "string" then return end
	if notice ~= "NOT_ALLOWED_IN_CHANNEL" and notice ~= "BANNED" and notice ~= "WRONG_PASSWORD" and notice ~= "NOT_IN_CHANNEL" then return end
	for n = 1, #ROOMS do
		if name == Sync.ChannelName(n) and (n == home or n == bridge) then
			local r = refused[name] or { n = 0 }
			r.n, r.till = r.n + 1, GetTime() + 60
			refused[name], rooms[name] = r, nil
			LeaveChannelByName(name)
			if n == bridge then bridge = nil
			elseif r.n >= 2 then home, r.n, r.till = home % #ROOMS + 1, 0, GetTime() + 1800 end
			C_Timer.After(r.n == 0 and 2 or 61, join)
			ns.Fire("SYNC")
			return
		end
	end
end)

function Sync.State()
	if ns.db.sync == "off" then return "off" end
	if Sync.Peers() > 0 then return "on" end
	return #carriers() == 0 and "wait" or "alone"
end

-- For questions about the sync: /ak sync
function Sync.Report()
	local names, now = {}, GetTime()
	for name, t in pairs(Sync.peers) do names[#names + 1] = ("%s (%ds)"):format(short(name) or name, now - t) end
	table.sort(names)
	while #names > 12 do table.remove(names) end
	ns.Say(("Sync: %s, me: %s, house: %s, prices: %s"):format(Sync.State(), me(), P.key, ns.Ago(P.house.at)))
	print("  ways: " .. (#everywhere() > 0 and table.concat(everywhere(), ", ") or "none") .. "; friends online: " .. #friends())
	print(("  sent %d, waiting %d + %d, prices received %d, last refusal %s, held: %s"):format(Sync.sent, #urgent, #bulk, Sync.got, tostring(Sync.failed or "none"), tostring(held())))
	print("  players: " .. Sync.Peers() .. (#names > 0 and ": " .. table.concat(names, ", ") or ""))
	for _, c in ipairs(everywhere()) do hello(c, true) end
end

local function greetAll()
	if ns.db.sync == "off" then return end
	for _, c in ipairs(carriers()) do if not c:find("^CHANNEL") then hello(c, true) end end
	for _, c in ipairs(friends()) do hello(c, true) end
end
ns.Listen("SETTING", function(key)
	if key ~= "sync" and key ~= "syncFriends" then return end
	urgent, bulk, sending, direct, Sync.sending = {}, {}, {}, {}, nil
	join()
	greetAll()
	ns.Fire("SYNC")
end)

function Sync.Start()
	if not (C_ChatInfo and C_ChatInfo.SendAddonMessage and JoinTemporaryChannel) then ns.db.sync = "off" return end
	for _, p in ipairs(PREFIXES) do C_ChatInfo.RegisterAddonMessagePrefix(p) end
	-- After a reload the rooms are still there.
	C_Timer.After(2, function() if ns.db.sync == "all" and roomId(Sync.ChannelName()) then join() end greetAll() end)
	-- After a login later than the channels of the game, so their numbers stay the same.
	C_Timer.After(12, join)
	C_Timer.NewTicker(TICK, pumpOut)
	C_Timer.NewTicker(30, function()
		if ns.db.sync == "all" then join() end
		for text, t in pairs(own) do if GetTime() - t > 30 then own[text] = nil end end
	end)
	-- From time to time everybody says that he is still there, less often in a crowd.
	local function beat()
		if ns.db.sync ~= "off" and not neutral() then for _, c in ipairs(everywhere()) do hello(c) end end
		C_Timer.After(200 + math.random() * 100 + math.min(500, Sync.Peers() * 2), beat)
	end
	C_Timer.After(240 + math.random() * 60, beat)
	local group = ns.Soon(3, function() if ns.db.sync == "all" and IsInGroup and IsInGroup() then hello(IsInRaid and IsInRaid() and "RAID" or "PARTY", true) end end)
	ns.On("GROUP_JOINED", group)
	ns.On("GROUP_ROSTER_UPDATE", function() if not Sync.grouped and IsInGroup() then group() end Sync.grouped = IsInGroup() end)
	ns.On("PLAYER_LOGOUT", function()
		if ns.db.sync == "off" or held() then return end
		for _, c in ipairs(everywhere()) do pcall(transmit, ("B1|%s|%x|"):format(P.HomeKey(), 0), c, PREFIXES[1]) end
	end)
end
