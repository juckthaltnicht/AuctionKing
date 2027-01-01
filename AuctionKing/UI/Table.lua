-- Lists with columns that can be sorted. Only the visible rows exist, so thousands of entries are no problem.
local _, ns = ...

local UI = ns.UI
local C = UI.Colors

-- Name, icon and colour of { id, key, link, name }
function ns.Look(row)
	local name, icon, quality
	if row.link then
		name = row.link:match("%[(.-)%]")
	end
	if row.key and not name then
		local info = C_AuctionHouse.GetItemKeyInfo(row.key)
		if info then name, icon, quality = info.itemName, info.iconFileID, info.quality end
	end
	if row.id then
		local n, i, q = ns.Item(row.id)
		name, icon, quality = name or n, icon or i, quality or q
	end
	return name or row.name or ns.L.LOADING, icon, quality
end

-- The name without asking the game for it, as lists can have thousands of rows
function ns.SortName(row)
	return row.link and row.link:match("%[(.-)%]") or row.id and ns.db.names[row.id] or row.name
end

function UI.ItemTip(owner, row, anchor)
	if not row.id then return end
	GameTooltip:SetOwner(owner, anchor or "ANCHOR_RIGHT")
	if row.link then GameTooltip:SetHyperlink(row.link)
	elseif row.key and (row.key.itemLevel or 0) > 0 and GameTooltip.SetItemKey then GameTooltip:SetItemKey(row.key.itemID, row.key.itemLevel, row.key.itemSuffix or 0)
	else GameTooltip:SetItemByID(row.id) end
	GameTooltip:Show()
end

-- The picture of an item with round corners and a frame in the colour of its quality
function UI.ItemIcon(parent, size)
	local t = parent:CreateTexture(nil, "ARTWORK")
	t:SetSize(size, size)
	t:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	local mask = parent:CreateMaskTexture()
	mask:SetTexture(ns.TEX .. "slotmask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	mask:SetAllPoints(t)
	t:AddMaskTexture(mask)
	t.ring = parent:CreateTexture(nil, "OVERLAY")
	t.ring:SetTexture(ns.TEX .. "slot")
	t.ring:SetPoint("TOPLEFT", t, -1, 1) t.ring:SetPoint("BOTTOMRIGHT", t, 1, -1)
	t.ring:SetVertexColor(unpack(C.line))
	function t:SetItem(icon, quality)
		self:SetTexture(icon or 134400)
		if quality and quality ~= 1 then self.ring:SetVertexColor(ns.QualityColor(quality)) else self.ring:SetVertexColor(unpack(C.line)) end
	end
	return t
end

-- A small price curve in a cell
local function spark(parent, width, height)
	local f, lines = CreateFrame("Frame", nil, parent), {}
	f:SetSize(width, height)
	function f:Draw(list)
		local n = math.min(#list, 12)
		local skip, min, max = #list - n, math.huge, 0
		for i = 1, n do local v = list[skip + i].price min, max = math.min(min, v), math.max(max, v) end
		local up = n > 1 and list[#list].price > list[skip + 1].price
		local function at(i) return (i - 1) / (n - 1) * width, max > min and 2 + (list[skip + i].price - min) / (max - min) * (height - 4) or height / 2 end
		for i = 1, math.max(n - 1, #lines) do
			local l = lines[i]
			if i < n then
				if not l then
					l = f:CreateLine(nil, "ARTWORK")
					l:SetThickness(1.6)
					lines[i] = l
				end
				local c = up and C.good or C.violet
				UI.Solid(l, c, 0.35 + 0.65 * i / n)
				l:SetStartPoint("BOTTOMLEFT", f, at(i))
				l:SetEndPoint("BOTTOMLEFT", f, at(i + 1))
				l:Show()
			else l:Hide() end
		end
	end
	return f
end

-- columns: { title, width (none: the rest), align, text(row) -> text, r, g, b; value(row) for sorting; item = true; mark(row), toggle(row): a box to tick; tag(row): a small mark behind the name;
--   pill = true: the text in a coloured shape; days(row): a price curve }
-- o: click(row), empty() -> text, bottom() at the end of the list, chosen(row), old(row): shown paler, known() -> how many rows are final (the end of the list for bottom), row (height), sort, down, reset(row) for a button
function UI.Table(parent, width, height, columns, o)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(width, height)
	local ROW, HEAD = o.row or 38, o.plain and 0 or 30
	if not o.plain then
		UI.Sliced(f, "round", C.panel, "BACKGROUND", 0, 0.45)
		UI.Border(f, C.line, 0.7)
	end
	local fit = math.floor((height - HEAD - 4) / ROW)
	local rest = width - 14
	for _, c in ipairs(columns) do rest = rest - (c.width or 0) end
	local x = 0
	f.rows, f.offset, f.sort, f.down = {}, 0, o.sort, o.down

	local bar = CreateFrame("Slider", nil, f)
	bar:SetOrientation("VERTICAL")
	bar:SetPoint("TOPRIGHT", -3, -HEAD - 4) bar:SetPoint("BOTTOMRIGHT", -3, 5)
	bar:SetWidth(6)
	bar:SetMinMaxValues(0, 0)
	bar:SetValue(0)
	bar:SetValueStep(1)
	local thumb = bar:CreateTexture(nil, "OVERLAY")
	UI.Solid(thumb, C.hover)
	thumb:SetSize(4, 40)
	bar:SetThumbTexture(thumb)

	local empty = UI.Text(f, 12, C.muted, "CENTER")
	local big = height > 180
	empty:SetPoint("TOP", 0, -(big and height * 0.4 + 40 or height / 2 - 6))
	empty:SetWidth(width - 60)
	local picture = UI.Icon(f, o.icon or "bag", 40, C.hover)
	picture:SetPoint("BOTTOM", empty, "TOP", 0, 14)
	picture:Hide()

	local lines, heads = {}, {}
	local draw

	local function sorted()
		local c = f.sort and columns[f.sort]
		if not c or not c.value then return end
		local value, down, keys = c.value, f.down, {}
		for i, row in ipairs(f.rows) do keys[row] = { value(row), i } end
		table.sort(f.rows, function(a, b)
			local ka, kb = keys[a], keys[b]
			local va, vb = ka[1], kb[1]
			if va == vb then return ka[2] < kb[2] end
			if va == nil or vb == nil then return vb == nil end -- unknown at the end
			if down then return va > vb end
			return va < vb
		end)
	end

	for i, c in ipairs(columns) do
		c.w, c.x = c.width or rest, x
		x = x + c.w
		local b = CreateFrame("Button", nil, f)
		b:SetPoint("TOPLEFT", c.x, 0)
		b:SetSize(c.w, HEAD)
		local t = UI.Text(b, 11, C.muted, c.align)
		t:SetPoint("LEFT", 11, 0) t:SetPoint("RIGHT", -5, 0)
		t:SetWordWrap(false)
		t:SetText(c.title or "")
		UI.Fit(t, c.w - 16)
		local arrow = UI.Icon(b, "up", 7, C.accent)
		if c.align == "RIGHT" then arrow:SetPoint("RIGHT", 3, 0) else arrow:SetPoint("LEFT", 15 + math.min(t:GetUnboundedStringWidth(), c.w - 26), 0) end
		arrow:Hide()
		heads[i] = { t, arrow }
		b:SetShown(not o.plain)
		if c.value then
			b:SetScript("OnClick", function()
				UI.Click()
				if f.sort == i then f.down = not f.down else f.sort, f.down = i, c.down or false end
				sorted()
				f:Top()
			end)
			b:SetScript("OnEnter", function() t:SetTextColor(unpack(C.text)) end)
			b:SetScript("OnLeave", function() t:SetTextColor(unpack(f.sort == i and C.accent or C.muted)) end)
		end
	end
	local rule = f:CreateTexture(nil, "ARTWORK")
	UI.Solid(rule, C.line)
	rule:SetHeight(1)
	rule:SetPoint("TOPLEFT", 1, -HEAD) rule:SetPoint("TOPRIGHT", -1, -HEAD)
	rule:SetShown(not o.plain)

	local function line(n)
		local b = CreateFrame("Button", nil, f)
		b:SetSize(width - 12, ROW - 2)
		b:SetPoint("TOPLEFT", 3, -HEAD - 3 - (n - 1) * ROW)
		b.stripe = UI.Fill(b, C.card, 0.22)
		b.fill = UI.Fill(b, C.hover, 0.55)
		b.fill:SetAlpha(0)
		b.mark = UI.Sliced(b, "round", C.accent, "BORDER", 0, 0.16)
		b.edge = b:CreateTexture(nil, "ARTWORK")
		UI.Solid(b.edge, C.accent)
		b.edge:SetSize(3, ROW - 16)
		b.edge:SetPoint("LEFT", 0, 0)
		b.cells, b.pills, b.sparks = {}, {}, {}
		for i, c in ipairs(columns) do
			local t = UI.Text(b, 12, C.text, c.align)
			local left = c.x + 8
			if c.item then
				b.icon = UI.ItemIcon(b, ROW - 10)
				b.icon:SetPoint("LEFT", left - 2, 0)
				left = left + ROW - 2
				if ROW >= 36 then
					b.sub = UI.Text(b, 10, C.muted)
					b.sub:SetPoint("LEFT", left, -8)
					b.sub:SetWidth(c.x + c.w - left - 8)
					b.sub:SetWordWrap(false)
				end
			end
			if c.mark then
				local m = CreateFrame("Button", nil, b)
				m:SetSize(c.w, ROW - 2)
				m:SetPoint("LEFT", c.x, 0)
				local box = CreateFrame("Frame", nil, m)
				box:SetSize(18, 18)
				box:SetPoint("CENTER", 2, 0)
				UI.Fill(box, C.deep)
				UI.Border(box, C.line)
				m.on = UI.Sliced(box, "round", C.accent, "ARTWORK", 0)
				m.tick = UI.Icon(box, "check", 12, C.ink)
				m.tick:SetDrawLayer("OVERLAY")
				m.tick:SetPoint("CENTER")
				m:SetScript("OnClick", function() UI.Click() c.toggle(b.row) end)
				b.box = m
			end
			if c.tag then
				b.tag = UI.Text(b, 10, C.ink, "CENTER")
				b.tagShape = UI.Pill(b, C.accent)
				b.tagShape:SetHeight(16)
				b.tagShape:SetPoint("LEFT", t, "RIGHT", 6, 0)
				b.tag:SetPoint("CENTER", b.tagShape)
			end
			if c.pill then
				local p = UI.Pill(b, C.text, 0.16)
				p:SetHeight(20)
				p:SetPoint("RIGHT", b, "LEFT", c.x + c.w, 0)
				b.pills[i] = p
			end
			if c.days then
				b.sparks[i] = spark(b, c.w - 24, ROW - 16)
				b.sparks[i]:SetPoint("LEFT", c.x + 12, 0)
			end
			t:SetPoint("LEFT", left, c.item and ROW >= 36 and 6 or 0)
			t:SetWidth(c.x + c.w - left - 8)
			t:SetWordWrap(false)
			b.cells[i] = t
		end
		b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		b:SetScript("OnEnter", function(self)
			self.over = true
			UI.Fade(self.fill, 1, 0.1)
			if self.row then UI.ItemTip(self, self.row) end
		end)
		b:SetScript("OnLeave", function(self) self.over = nil UI.Fade(self.fill, 0, 0.2) GameTooltip:Hide() end)
		b:SetScript("OnClick", function(self, mouse)
			if IsShiftKeyDown() and self.row.id and ChatEdit_InsertLink and ChatEdit_InsertLink(self.row.link or (select(2, C_Item.GetItemInfo(self.row.id)))) then return end
			UI.Click()
			if o.click then o.click(self.row, mouse) end
		end)
		lines[n] = b
		return b
	end

	draw = function()
		for i, h in ipairs(heads) do
			h[1]:SetTextColor(unpack(f.sort == i and C.accent or C.muted))
			h[2]:SetShown(f.sort == i)
			h[2]:SetTexture(ns.TEX .. "icon-" .. (f.down and "down" or "up"))
		end
		for n = 1, fit do
			local row = f.rows[f.offset + n]
			local b = lines[n] or row and line(n)
			if b then
				b:SetShown(row ~= nil)
				b.row = row
				if row then
					b:SetAlpha(o.old and o.old(row) and 0.6 or 1)
					b.chosen = o.chosen and o.chosen(row) or false
					b.mark:SetShown(b.chosen)
					b.edge:SetShown(b.chosen)
					b.stripe:SetShown((f.offset + n) % 2 == 0)
					for i, c in ipairs(columns) do
						local t = b.cells[i]
						if c.item then
							local name, icon, quality = ns.Look(row)
							b.icon:SetItem(icon, quality)
							t:SetText(name)
							t:SetTextColor(ns.QualityColor(quality))
							if c.tag then
								local tag = c.tag(row)
								local room = c.w - 16 - (ROW - 2)
								b.tag:SetText(tag or "")
								b.tag:SetShown(tag ~= nil) b.tagShape:SetShown(tag ~= nil)
								if tag then
									local wide = math.ceil(b.tag:GetUnboundedStringWidth()) + 12
									b.tagShape:SetWidth(wide)
									room = math.min(room - wide - 6, math.ceil(t:GetUnboundedStringWidth()) + 1)
								end
								t:SetWidth(room)
							end
							if b.sub then
								local _, class, kind = C_Item.GetItemInfoInstant(row.id or 0)
								b.sub:SetText(kind and kind ~= "" and kind or class or "")
							end
						elseif c.mark then
							local on = c.mark(row)
							b.box.on:SetShown(on) b.box.tick:SetShown(on)
						elseif c.days then b.sparks[i]:Draw(c.days(row))
						else
							local text, color = c.text(row)
							t:SetText(text or "")
							t:SetTextColor(unpack(color or C.text))
							local p = b.pills[i]
							if p then
								color = color or C.text
								p:SetShown(text ~= nil and text ~= "" and text ~= "-")
								p:SetWidth(math.min(c.w - 4, t:GetUnboundedStringWidth() + 16))
								p:SetVertexColor(color[1], color[2], color[3], 0.16)
							end
						end
					end
				end
			end
		end
		local text = #f.rows == 0 and o.empty and o.empty() or ""
		empty:SetText(text)
		picture:SetShown(big and text ~= "")
	end

	bar:SetScript("OnValueChanged", function(_, v)
		local n = math.floor(v + 0.5)
		if n == f.offset then return end
		f.offset = n
		draw()
		if o.bottom and n >= (o.known and o.known() or #f.rows) - fit then o.bottom() end
	end)
	function f:Last() return self.offset + fit end -- number of the lowest row on the screen
	f:EnableMouseWheel(true)
	f:SetScript("OnMouseWheel", function(_, delta) bar:SetValue(bar:GetValue() - delta * 3) end)

	function f:Top() bar:SetValue(0) f.offset = 0 draw() end
	-- keep: stay where the player scrolled to
	function f:SetRows(rows, keep)
		self.rows = rows
		sorted()
		local range = math.max(0, #rows - fit)
		if not keep then self.offset = 0 end
		self.offset = math.min(self.offset, range)
		bar:SetMinMaxValues(0, range)
		bar:SetValue(self.offset)
		thumb:SetHeight(math.max(24, (height - HEAD - 9) * fit / math.max(#rows, fit)))
		bar:SetShown(range > 0)
		draw()
	end
	function f:Redraw() draw() end
	f.lines = lines
	return f
end

--------------------------------------------------------------------------------
-- A curve over the days with a soft area below it, and one bar per day for the quantity
--------------------------------------------------------------------------------

function UI.Graph(parent, width, height, plain)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(width, height)
	if not plain then
		UI.Fill(f, C.deep, 0.75)
		UI.Border(f, C.line, 0.6)
	end
	local PAD, FOOT, STRIP = 12, 22, 3
	local bars, hits, links, area = {}, {}, {}, {}
	local top, low = UI.Text(f, 10, C.muted), UI.Text(f, 10, C.muted)
	top:SetPoint("TOPLEFT", PAD, -7)
	low:SetPoint("BOTTOMLEFT", PAD, 6)
	local right = UI.Text(f, 10, C.muted, "RIGHT")
	right:SetPoint("BOTTOMRIGHT", -PAD, 6)
	local none = UI.Text(f, 11, C.muted, "CENTER")
	none:SetPoint("CENTER")
	none:SetWidth(width - 30)
	local wide, tall = width - PAD * 2 - 8, height - FOOT - 28
	local grid = {}
	for i = 0, 3 do
		local t = f:CreateTexture(nil, "BACKGROUND", nil, 2)
		UI.Solid(t, C.line, i == 0 and 0.9 or 0.35)
		t:SetHeight(1)
		t:SetPoint("BOTTOMLEFT", PAD, FOOT + i / 3 * tall) t:SetPoint("BOTTOMRIGHT", -PAD, FOOT + i / 3 * tall)
		grid[i] = t
	end
	local usualLine = f:CreateTexture(nil, "ARTWORK", nil, 1)
	UI.Solid(usualLine, C.violet, 0.8)
	usualLine:SetHeight(1)
	local function circle(size, color, level, alpha)
		local t = f:CreateTexture(nil, "OVERLAY", nil, level)
		t:SetTexture(ns.TEX .. "circle")
		t:SetSize(size, size)
		t:SetVertexColor(color[1], color[2], color[3], alpha or 1)
		return t
	end
	local halo, dot, core = circle(20, C.accent, 1, 0.22), circle(10, C.accent, 2), circle(5, C.deep, 3)
	dot:SetPoint("CENTER", halo) core:SetPoint("CENTER", halo)
	local pole = f:CreateTexture(nil, "ARTWORK")
	UI.Solid(pole, C.accent, 0.35)
	pole:SetWidth(1)
	local last
	local function mark(p, over)
		for _, t in ipairs({ halo, dot, core }) do t:SetShown(p ~= nil) end
		pole:SetShown(over and p ~= nil or false)
		if not p then return end
		halo:ClearAllPoints()
		halo:SetPoint("CENTER", f, "BOTTOMLEFT", p[1], p[2])
		pole:ClearAllPoints()
		pole:SetPoint("BOTTOM", f, "BOTTOMLEFT", p[1], FOOT)
		pole:SetHeight(math.max(1, p[2] - FOOT))
	end

	-- days: { { day, price, count }, ... } oldest first; format(price); end_: the last day of the axis
	function f:SetDays(days, usual, format, end_)
		for _, list in ipairs({ bars, hits, links, area }) do for _, t in ipairs(list) do t:Hide() end end
		usualLine:Hide()
		last = nil
		mark()
		local n = #days
		none:SetText(n == 0 and ns.L.NO_HISTORY or "")
		top:SetText("") low:SetText("") right:SetText("")
		for i = 0, 3 do grid[i]:SetShown(n > 0) end
		if n == 0 then return end
		local min, max, most = math.huge, -math.huge, 1
		for _, d in ipairs(days) do min, max, most = math.min(min, d.price), math.max(max, d.price), math.max(most, d.count or 0) end
		if usual then min, max = math.min(min, usual), math.max(max, usual) end
		local from, to = min - (max - min) * 0.15, max
		if to <= from then from, to = min - math.abs(min) * 0.5 - 1, max + math.abs(max) * 0.5 + 1 end
		local first, final = days[1].day, end_ or days[n].day
		local span = math.max(1, final - first)
		local step = math.min(26, wide / (span + 1))
		local points = {}
		for i, d in ipairs(days) do points[i] = { PAD + 4 + (n == 1 and 0.5 or (d.day - first) / span) * wide, FOOT + (d.price - from) / (to - from) * tall } end
		for i, d in ipairs(days) do
			local p = points[i]
			local b, h = bars[i], hits[i]
			if not b then
				b = f:CreateTexture(nil, "BORDER")
				UI.Solid(b, C.violet, 0.3)
				bars[i] = b
				h = CreateFrame("Frame", nil, f)
				h:EnableMouse(true)
				h:SetScript("OnEnter", function(self)
					mark(self.point, true)
					GameTooltip:SetOwner(self, "ANCHOR_TOP")
					GameTooltip:SetText(self.title, 1, 1, 1)
					GameTooltip:AddLine(self.price, 1, 1, 1)
					if self.count then GameTooltip:AddLine(self.count, unpack(C.muted)) end
					GameTooltip:Show()
				end)
				h:SetScript("OnLeave", function() mark(last) GameTooltip:Hide() end)
				hits[i] = h
			end
			b:ClearAllPoints()
			b:SetPoint("BOTTOM", f, "BOTTOMLEFT", p[1], FOOT)
			b:SetSize(math.max(2, step * 0.55), math.max(1, (d.count or 0) / most * tall * 0.4))
			b:SetShown((d.count or 0) > 0)
			h:ClearAllPoints()
			h:SetPoint("BOTTOM", f, "BOTTOMLEFT", p[1], FOOT)
			h:SetSize(math.max(4, step), tall + 8)
			h.point, h.title = p, date("%d.%m.%Y", d.day * 86400 + 43200)
			h.price, h.count = format(d.price), d.count and ns.L.FOR_SALE .. ": " .. ns.Number(d.count)
			h:Show()
			if i > 1 then
				local t = links[i - 1]
				if not t then
					t = f:CreateLine(nil, "ARTWORK", nil, 2)
					t:SetThickness(2)
					UI.Solid(t, C.accent)
					links[i - 1] = t
				end
				t:SetStartPoint("BOTTOMLEFT", f, points[i - 1][1], points[i - 1][2])
				t:SetEndPoint("BOTTOMLEFT", f, p[1], p[2])
				t:Show()
			end
		end
		-- The area: narrow strips, each showing its part of one picture that fades downwards
		local k, i = 1, 0
		for x = points[1][1], points[n][1] - STRIP, STRIP do
			local mid = x + STRIP / 2
			while k < n - 1 and points[k + 1][1] < mid do k = k + 1 end
			local a, b = points[k], points[k + 1]
			local h = a[2] + (b[2] - a[2]) * (mid - a[1]) / (b[1] - a[1]) - FOOT
			if h > 1 then
				i = i + 1
				local t = area[i]
				if not t then
					t = f:CreateTexture(nil, "BORDER", nil, 1)
					t:SetTexture(ns.TEX .. "rise")
					t:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 0.4)
					area[i] = t
				end
				t:ClearAllPoints()
				t:SetPoint("BOTTOMLEFT", x, FOOT)
				t:SetSize(STRIP, h)
				t:SetTexCoord(0, 1, math.max(0, 1 - h / tall), 1)
				t:Show()
			end
		end
		if usual then
			usualLine:ClearAllPoints()
			local y = FOOT + (usual - from) / (to - from) * tall
			usualLine:SetPoint("BOTTOMLEFT", PAD, y) usualLine:SetPoint("BOTTOMRIGHT", -PAD, y)
			usualLine:Show()
		end
		last = points[n]
		mark(last)
		top:SetText(format(max))
		low:SetText(date("%d.%m.", first * 86400 + 43200))
		right:SetText(date("%d.%m.", final * 86400 + 43200))
	end
	return f
end
