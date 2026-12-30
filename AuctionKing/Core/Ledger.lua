-- Shopping lists, and the book of everything earned and spent at the auction house.
local _, ns = ...

local Lists = {}
ns.Lists = Lists

function Lists.All()
	local lists = ns.db.lists
	if #lists == 0 then lists[1] = { name = ns.L.LIST_FIRST, items = {} } end
	ns.db.list = math.max(1, math.min(#lists, type(ns.db.list) == "number" and ns.db.list or 1))
	return lists
end
function Lists.Current() return Lists.All()[ns.db.list] end
function Lists.New(name)
	table.insert(Lists.All(), { name = name, items = {} })
	ns.db.list = #ns.db.lists
	ns.Fire("LISTS")
end
function Lists.Delete()
	table.remove(Lists.All(), ns.db.list)
	Lists.All()
	ns.Fire("LISTS")
end
-- Adds to the amount if the item is already on the list.
function Lists.Add(id, count)
	local items = Lists.Current().items
	for _, e in ipairs(items) do if e.id == id then e.count = e.count + count ns.Fire("LISTS") return end end
	items[#items + 1] = { id = id, count = count }
	ns.Fire("LISTS")
end
-- Items the player does not want to see when selling: hidden[character][id] = true
local Hide = {}
ns.Hide = Hide
local function own()
	local me = UnitName("player") .. "-" .. (GetRealmName and GetRealmName() or "")
	ns.db.hidden[me] = ns.db.hidden[me] or {}
	return ns.db.hidden[me]
end
function Hide.Has(id)
	if own()[id] then return true end
	if ns.db.hideAll then for _, list in pairs(ns.db.hidden) do if list[id] then return true end end end
	return false
end
function Hide.Set(id, on)
	own()[id] = on or nil
	if not on and ns.db.hideAll then for _, list in pairs(ns.db.hidden) do list[id] = nil end end
end
function Hide.All()
	local seen, out = {}, {}
	for _, list in pairs(ns.db.hideAll and ns.db.hidden or { own() }) do for id in pairs(list) do seen[id] = true end end
	for id in pairs(seen) do out[#out + 1] = id end
	table.sort(out)
	return out
end

function Lists.Remove(id)
	local items = Lists.Current().items
	for i, e in ipairs(items) do if e.id == id then table.remove(items, i) break end end
	ns.Fire("LISTS")
end
function Lists.Have(id) return C_Item.GetItemCount(id, true) end

--------------------------------------------------------------------------------

local Ledger = {}
ns.Ledger = Ledger

-- kind: "sale", "buy" or "fee"; amount in copper, negative when spent. One line of text per entry.
function Ledger.Add(kind, id, count, amount, name)
	if not ns.db.ledger then return end
	table.insert(ns.db.money, table.concat({ ns.Now(), kind, id or 0, count or 1, math.floor(amount), UnitName("player"), (name or ""):gsub("|", "") .. "" }, "|"))
	ns.Fire("LEDGER")
end

-- Entries since a time, newest first
function Ledger.Entries(since)
	local out = {}
	for i = #ns.db.money, 1, -1 do
		local t, kind, id, count, amount, who, name = tostring(ns.db.money[i]):match("^(%d+)|(%a+)|(%d+)|(%d+)|(-?%d+)|([^|]*)|(.*)$")
		if t then
			t = tonumber(t)
			if t < since then break end
			out[#out + 1] = { at = t, kind = kind, id = tonumber(id) > 0 and tonumber(id) or nil, count = tonumber(count), amount = tonumber(amount), who = who, name = name }
		end
	end
	return out
end

function Ledger.Clean()
	local oldest, keep = ns.Now() - ns.db.ledgerDays * 86400, {}
	for _, s in ipairs(ns.db.money) do
		local t = tonumber(tostring(s):match("^(%d+)|"))
		if t and t >= oldest then keep[#keep + 1] = s end
	end
	ns.db.money = keep
end

-- Sales are read from the letters of the auction house. A letter has no number, so it is recognised by item, price
-- and the time it expires. The same letter is never counted twice.
local function idOf(name)
	for id, n in pairs(ns.db.names) do if n == name then return id end end
end
local function mail()
	if not ns.db.ledger or not GetInboxNumItems then return end
	local char = UnitName("player")
	ns.db.mail = type(ns.db.mail) == "table" and ns.db.mail or {}
	local known = ns.db.mail[char] or {}
	ns.db.mail[char] = known
	local now, matched = ns.Now(), {}
	for i = #known, 1, -1 do if known[i].ends < now - 86400 then table.remove(known, i) end end
	for i = 1, (GetInboxNumItems()) do
		local kind, item, _, bid, _, deposit, cut, _, _, _, count = GetInboxInvoiceInfo(i)
		if kind == "seller" and item and bid then
			local days = select(7, GetInboxHeaderInfo(i)) or 0
			local ends, hit = math.floor(now + days * 86400), nil
			for k, m in ipairs(known) do
				if not matched[k] and m.item == item and m.bid == bid and math.abs(m.ends - ends) < 120 then hit = k break end
			end
			if not hit then
				known[#known + 1] = { item = item, bid = bid, ends = ends }
				hit = #known
				Ledger.Add("sale", idOf(item), count or 1, bid + (deposit or 0) - (cut or 0), item)
			end
			matched[hit] = true
		end
	end
end
ns.On("MAIL_INBOX_UPDATE", ns.Soon(0.3, mail))
