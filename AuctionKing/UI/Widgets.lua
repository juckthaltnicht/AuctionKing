-- A small widget kit: no templates, no libraries. All pictures are grey and get their colour here.
local _, ns = ...

local UI = {}
ns.UI = UI

local C = {
	bg = { 0.051, 0.051, 0.086 },
	deep = { 0.031, 0.031, 0.059 },
	panel = { 0.098, 0.098, 0.157 },
	card = { 0.165, 0.165, 0.251 },
	hover = { 0.247, 0.247, 0.361 },
	line = { 0.255, 0.255, 0.376 },
	text = { 0.949, 0.949, 0.980 },
	muted = { 0.620, 0.624, 0.745 },
	accent = { 0.961, 0.722, 0.239 },
	ink = { 0.110, 0.071, 0.031 },
	danger = { 1.000, 0.388, 0.427 },
	good = { 0.373, 0.878, 0.545 },
	gold = { 0.949, 0.757, 0.306 },
	violet = { 0.596, 0.494, 0.988 },
	white = { 1, 1, 1 },
}
UI.Colors = C

-- Plain areas have no colour that can be read back, so they are remembered. alpha: 0 to 1
local solids, roots = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
function UI.Solid(t, color, alpha)
	local s = solids[t] or {}
	s[1], s[2], solids[t] = color, alpha or 1, s
	t:SetColorTexture(color[1], color[2], color[3], alpha or 1)
end

--------------------------------------------------------------------------------
-- Themes. The tables in C stay the same and get new values. Everything that is already drawn is found by its
-- old colour, so no part of the window has to know about themes. Frames with .ownColors are left alone.
--------------------------------------------------------------------------------

local KEYS = { "bg", "deep", "panel", "card", "hover", "line", "text", "muted", "accent", "ink", "danger", "good", "gold", "violet" }
local worn

local function dress(frame, new)
	if frame.ownColors then return end
	for _, r in ipairs({ frame:GetRegions() }) do
		local text = r:GetObjectType() == "FontString"
		if not solids[r] and (text or r:GetObjectType() == "Texture") then
			local red, green, blue
			if text then red, green, blue = r:GetTextColor() else red, green, blue = r:GetVertexColor() end
			local color = red and new[ns.Hex(red, green, blue)]
			if color then
				local alpha = r:GetAlpha()
				if text then r:SetTextColor(unpack(color)) else r:SetVertexColor(unpack(color)) end
				r:SetAlpha(alpha)
			end
		end
	end
	if frame:GetObjectType() == "EditBox" then
		local color = new[ns.Hex(frame:GetTextColor())]
		if color then frame:SetTextColor(unpack(color)) end
	end
	for _, child in ipairs({ frame:GetChildren() }) do dress(child, new) end
end

function UI.WearTheme()
	local theme, accent = ns.Theme(), ns.Accent()
	if worn == theme.id .. accent then return end
	worn = theme.id .. accent
	local before, used, new = {}, {}, {}
	for _, key in ipairs(KEYS) do before[key] = ns.Hex(unpack(C[key])) end
	local r, g, b = ns.RGB(accent)
	local ink = r * 0.3 + g * 0.59 + b * 0.11 > 0.42 and { r * 0.11, g * 0.1, b * 0.13 } or { 0.98, 0.98, 1 } -- letters on the main colour
	for _, key in ipairs(KEYS) do
		local red, green, blue
		if key == "ink" then red, green, blue = unpack(ink) else red, green, blue = ns.RGB(key == "accent" and accent or theme[key]) end
		-- Two equal colours could not be told apart the next time.
		while used[ns.Hex(red, green, blue)] do blue = blue > 0.5 and blue - 1 / 255 or blue + 1 / 255 end
		used[ns.Hex(red, green, blue)] = true
		C[key][1], C[key][2], C[key][3] = red, green, blue
		new[before[key]] = C[key]
	end
	for t, s in pairs(solids) do t:SetColorTexture(s[1][1], s[1][2], s[1][3], s[2]) end
	for frame in pairs(roots) do dress(frame, new) end
	ns.Fire("THEME")
end
ns.Listen("SETTING", function(key) if key == "theme" or key == "accent" then UI.WearTheme() end end)

function UI.Text(parent, size, color, justify)
	local fs = parent:CreateFontString(nil, "OVERLAY")
	fs:SetFontObject(GameFontNormal)
	-- The client's own font, so every language has its letters.
	fs:SetFont(fs:GetFont() or STANDARD_TEXT_FONT, size, "")
	fs:SetShadowOffset(0, 0)
	fs:SetTextColor(unpack(color or C.text))
	fs:SetJustifyH(justify or "LEFT")
	return fs
end

-- Fonts differ between languages and players: a text that is too wide gets smaller.
function UI.Fit(fs, width, size)
	local font, now = fs:GetFont()
	if size then fs:SetFont(font, size, "") else size = now end
	while size > 8 and fs:GetUnboundedStringWidth() > width do
		size = size - 1
		fs:SetFont(font, size, "")
	end
end

-- A picture whose corners keep their size. out: how far it reaches beyond the frame
local MARGIN = { round = 10, border = 10, button = 10, card = 14, cardline = 14, shadow = 30 }
local function sliced(frame, file, color, layer, level, alpha, out)
	local t, m, root = frame:CreateTexture(nil, layer, nil, level), MARGIN[file], frame
	while root:GetParent() and root:GetParent() ~= UIParent do root = root:GetParent() end
	roots[root] = true
	t:SetTexture(ns.TEX .. file)
	t:SetTextureSliceMargins(m, m, m, m)
	t:SetVertexColor(color[1], color[2], color[3], alpha or 1)
	t.full = alpha or 1
	if out then
		t:SetPoint("TOPLEFT", -out, out) t:SetPoint("BOTTOMRIGHT", out, -out)
	else t:SetAllPoints() end
	return t
end
UI.Sliced = sliced

function UI.Fill(frame, color, alpha) return sliced(frame, "round", color, "BACKGROUND", 0, alpha) end
function UI.Border(frame, color, alpha) return sliced(frame, "border", color, "BORDER", 0, alpha) end
function UI.Shadow(frame, alpha) return sliced(frame, "shadow", { 0, 0, 0 }, "BACKGROUND", -8, alpha or 0.75, 22) end

-- A small coloured shape: width and height of a pill are free
function UI.Pill(parent, color, alpha, layer)
	local t = parent:CreateTexture(nil, layer or "BORDER")
	t:SetTexture(ns.TEX .. "pill")
	t:SetTextureSliceMargins(7, 7, 7, 7)
	t:SetVertexColor(color[1], color[2], color[3], alpha or 1)
	return t
end

--------------------------------------------------------------------------------
-- Short movements. fn gets 0 to 1; a new one with the same key replaces the old one.
--------------------------------------------------------------------------------

local running, driver = {}, CreateFrame("Frame")
driver:Hide()
driver:SetScript("OnUpdate", function(self, passed)
	local busy = false
	for key, m in pairs(running) do
		m.at = math.min(1, m.at + passed / m.time)
		if m.at >= 1 then running[key] = nil else busy = true end
		m.fn(1 - (1 - m.at) ^ 3)
	end
	if not busy and not next(running) then self:Hide() end
end)
function UI.Move(key, time, fn)
	if not ns.db.animations then running[key] = nil fn(1) return end
	running[key] = { at = 0, time = time, fn = fn }
	fn(0)
	driver:Show()
end
-- Shows (1) or hides (0) a picture softly. The game has one alpha per picture, so its own strength is kept in full.
function UI.Fade(t, to, time)
	local from = t.is or 0
	if (t.goal or 0) == to then return end
	t.goal = to
	UI.Move(t, time or 0.14, function(p) t.is = from + (to - from) * p t:SetAlpha(t.is * (t.full or 1)) end)
end

function UI.Icon(parent, name, size, color)
	local t = parent:CreateTexture(nil, "ARTWORK")
	t:SetTexture(ns.TEX .. "icon-" .. name)
	t:SetSize(size, size)
	t:SetVertexColor(unpack(color or C.text))
	return t
end

-- Every click goes through here: a text field that is being edited is saved first.
function UI.Click()
	if UI.focus then UI.focus:ClearFocus() end
	if ns.db.sound then PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856) end
end

function UI.Tip(frame, text)
	frame:HookScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(type(text) == "function" and text() or text, 1, 1, 1, 1, true)
		GameTooltip:Show()
	end)
	frame:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

-- o: text, icon, width, height, style ("primary", "danger" or plain), click
function UI.Button(parent, o)
	local b = CreateFrame("Button", nil, parent)
	local h = o.height or 30
	local base = o.style == "primary" and C.accent or C.card
	local ink = o.style == "primary" and C.ink or o.style == "danger" and C.danger or C.text
	local glow
	if o.style == "primary" then
		glow = sliced(b, "shadow", C.accent, "BACKGROUND", -1, 0.55, 14)
		glow:SetAlpha(0)
	end
	local fill = sliced(b, "button", base, "BACKGROUND", 1)
	if o.style ~= "primary" then UI.Border(b, o.style == "danger" and C.danger or C.line, o.style == "danger" and 0.45 or 1) end
	local over = sliced(b, "round", C.white, "BORDER", 1, 0.12)
	over:SetAlpha(0)
	local x = 0
	if o.icon then
		b.icon = UI.Icon(b, o.icon, 14, ink)
		if o.text then b.icon:SetPoint("LEFT", 12, 0) x = 32 else b.icon:SetPoint("CENTER") end
	end
	if o.text then
		b.label = UI.Text(b, 12, ink, o.icon and "LEFT" or "CENTER")
		b.label:SetWordWrap(false)
		b.label:SetPoint("LEFT", x > 0 and x or 10, 0)
		b.label:SetPoint("RIGHT", -10, 0)
		b.label:SetText(o.text)
	end
	local width = o.width
	if not width then
		width = o.text and math.ceil(b.label:GetStringWidth()) + (x > 0 and x + 14 or 28) or h
		if o.max then width = math.min(width, o.max) end
	end
	-- Another text, and another width if the button has a fixed one
	function b:SetLabel(text, wide)
		wide = wide or width
		self:SetWidth(wide)
		self.label:SetText(text)
		UI.Fit(self.label, wide - (x > 0 and x or 10) - 10, 12)
		if o.icon and o.width then -- icon and text together in the middle
			local left = math.max(10, (wide - 20 - math.ceil(self.label:GetUnboundedStringWidth())) / 2)
			self.icon:SetPoint("LEFT", left, 0)
			self.label:SetPoint("LEFT", left + 20, 0)
		end
	end
	b:SetSize(width, h)
	if o.text then b:SetLabel(o.text) end
	b:SetScript("OnEnter", function() UI.Fade(over, 1) if glow then UI.Fade(glow, 1) end end)
	b:SetScript("OnLeave", function() UI.Fade(over, 0) if glow then UI.Fade(glow, 0) end fill:SetVertexColor(unpack(base)) end)
	b:SetScript("OnMouseDown", function() fill:SetVertexColor(base[1] * 0.75, base[2] * 0.75, base[3] * 0.75) end)
	b:SetScript("OnMouseUp", function() fill:SetVertexColor(unpack(base)) end)
	b:SetScript("OnClick", function(...) UI.Click() o.click(...) end)
	function b:SetOn(on)
		if self.on == on then return end
		self.on = on
		self:EnableMouse(on)
		self:SetAlpha(on and 1 or 0.4)
	end
	if o.tip then UI.Tip(b, o.tip) end
	return b
end

function UI.Toggle(parent, get, set)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(40, 22)
	local track, rim = UI.Pill(b, C.deep, 1, "BACKGROUND"), UI.Pill(b, C.line, 1, "BACKGROUND")
	rim:SetAllPoints()
	track:SetDrawLayer("BORDER")
	track:SetPoint("TOPLEFT", 1, -1) track:SetPoint("BOTTOMRIGHT", -1, 1)
	local knob = b:CreateTexture(nil, "ARTWORK")
	knob:SetTexture(ns.TEX .. "circle")
	knob:SetSize(14, 14)
	local at
	local function place(p)
		at = p
		local function mix(a, z) return a[1] + (z[1] - a[1]) * p, a[2] + (z[2] - a[2]) * p, a[3] + (z[3] - a[3]) * p end
		track:SetVertexColor(mix(C.deep, C.accent))
		rim:SetVertexColor(mix(C.line, C.accent))
		knob:SetVertexColor(mix(C.muted, C.ink))
		knob:SetPoint("LEFT", 4 + 18 * p, 0)
	end
	function b:Refresh()
		local to, from = get() and 1 or 0, at
		if to == self.to then return end
		self.to = to
		if from then UI.Move(b, 0.16, function(p) place(from + (to - from) * p) end) else place(to) end
	end
	b:SetScript("OnClick", function(self) UI.Click() set(not get()) self:Refresh() end)
	b:Refresh()
	return b
end

function UI.Edit(parent, width, height)
	local e = CreateFrame("EditBox", nil, parent)
	e:SetSize(width, height or 30)
	e:SetAutoFocus(false)
	e:SetFontObject(GameFontNormal)
	e:SetFont(e:GetFont() or STANDARD_TEXT_FONT, 12, "")
	e:SetTextColor(unpack(C.text))
	e:SetTextInsets(10, 10, 0, 0)
	UI.Fill(e, C.deep)
	local border = UI.Border(e, C.line)
	local glow = sliced(e, "shadow", C.accent, "BACKGROUND", -1, 0.3, 14)
	glow:SetAlpha(0)
	e:SetScript("OnEditFocusGained", function(self) UI.focus = self border:SetVertexColor(unpack(C.accent)) UI.Fade(glow, 1) end)
	e:SetScript("OnEditFocusLost", function(self)
		if UI.focus == self then UI.focus = nil end
		border:SetVertexColor(unpack(C.line))
		UI.Fade(glow, 0)
		self:HighlightText(0, 0)
		if self.commit then self.commit(self:GetText()) end
	end)
	e:SetScript("OnEnterPressed", e.ClearFocus)
	e:SetScript("OnEscapePressed", e.ClearFocus)
	return e
end

-- A scroll area with a slim bar. area.child is where content goes; call area:SetContentHeight().
function UI.Scroll(parent, width, height)
	local area = CreateFrame("ScrollFrame", nil, parent)
	area:SetSize(width, height)
	area.child = CreateFrame("Frame", nil, area)
	area.child:SetSize(width - 10, 10)
	area:SetScrollChild(area.child)
	local bar = CreateFrame("Slider", nil, area)
	bar:SetOrientation("VERTICAL")
	bar:SetPoint("TOPRIGHT", 0, 0) bar:SetPoint("BOTTOMRIGHT", 0, 0)
	bar:SetWidth(6)
	bar:SetMinMaxValues(0, 0)
	bar:SetValue(0)
	local thumb = bar:CreateTexture(nil, "OVERLAY")
	UI.Solid(thumb, C.hover)
	thumb:SetSize(4, 40)
	bar:SetThumbTexture(thumb)
	bar:SetScript("OnValueChanged", function(_, v) area:SetVerticalScroll(v) end)
	area:EnableMouseWheel(true)
	area:SetScript("OnMouseWheel", function(_, delta) bar:SetValue(bar:GetValue() - delta * 48) end)
	function area:SetContentHeight(h)
		self.child:SetHeight(math.max(h, 1))
		local range = math.max(0, h - height)
		bar:SetMinMaxValues(0, range)
		if bar:GetValue() > range then bar:SetValue(range) end
		thumb:SetHeight(math.max(24, height * height / math.max(h, height)))
		bar:SetShown(range > 0)
	end
	function area:ScrollTo(y) bar:SetValue(y) end
	return area
end

--------------------------------------------------------------------------------
-- Dropdown (one shared menu)
--------------------------------------------------------------------------------

local menu
local function buildMenu()
	local blocker = CreateFrame("Button", nil, UI.window)
	blocker:SetAllPoints(UIParent)
	blocker:SetFrameStrata("FULLSCREEN_DIALOG")
	blocker:RegisterForClicks("AnyUp")
	menu = CreateFrame("Frame", nil, blocker)
	menu:EnableMouse(true)
	menu:SetClampedToScreen(true)
	menu:SetFrameLevel(blocker:GetFrameLevel() + 5)
	UI.Shadow(menu)
	UI.Fill(menu, C.panel)
	UI.Border(menu, C.line)
	menu.blocker, menu.rows = blocker, {}
	blocker:SetScript("OnClick", function() blocker:Hide() end)
	blocker:Hide()
end

local ROW, MAX_ROWS = 26, 11
local function drawMenu(m)
	for i = 1, MAX_ROWS do
		local row, item = m.rows[i], m.items[i + m.offset]
		if not row and item then
			row = CreateFrame("Button", nil, m)
			row:SetHeight(ROW)
			row:SetPoint("TOPLEFT", 5, -5 - (i - 1) * ROW)
			row:SetPoint("TOPRIGHT", -5, -5 - (i - 1) * ROW)
			row.bg = UI.Fill(row, C.hover)
			row.bg:Hide()
			row.check = UI.Icon(row, "check", 12, C.accent)
			row.check:SetPoint("LEFT", 7, 0)
			row.label = UI.Text(row, 12)
			row.label:SetWordWrap(false)
			row.label:SetPoint("LEFT", 26, 0) row.label:SetPoint("RIGHT", -8, 0)
			row:SetScript("OnEnter", function() row.bg:Show() end)
			row:SetScript("OnLeave", function() row.bg:Hide() end)
			row:SetScript("OnClick", function() UI.Click() m.blocker:Hide() m.pick(row.value) end)
			m.rows[i] = row
		end
		if row then
			row:SetShown(item ~= nil)
			if item then
				row.value = item[1]
				row.label:SetText(item[2])
				row.check:SetShown(item[1] == m.current)
			end
		end
	end
end

function UI.OpenMenu(anchor, items, current, pick)
	if not menu then buildMenu() end
	menu.items, menu.current, menu.pick, menu.offset = items, current, pick, 0
	for i, item in ipairs(items) do
		if item[1] == current then menu.offset = math.max(0, math.min(#items - MAX_ROWS, i - 6)) end
	end
	menu:SetSize(anchor:GetWidth(), math.min(#items, MAX_ROWS) * ROW + 10)
	menu:ClearAllPoints()
	menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -4)
	menu:EnableMouseWheel(#items > MAX_ROWS)
	menu:SetScript("OnMouseWheel", function(self, delta)
		self.offset = math.max(0, math.min(#self.items - MAX_ROWS, self.offset - delta * 2))
		drawMenu(self)
	end)
	drawMenu(menu)
	menu.blocker:Show()
end

function UI.CloseMenu()
	if menu then menu.blocker:Hide() end
end

-- items: function returning { { value, text }, ... }
function UI.Dropdown(parent, width, items, get, set)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(width, 30)
	sliced(b, "button", C.panel, "BACKGROUND", 0)
	UI.Border(b, C.line)
	local over = sliced(b, "round", C.white, "BORDER", 1, 0.08)
	over:SetAlpha(0)
	local label = UI.Text(b, 12)
	label:SetWordWrap(false)
	label:SetPoint("LEFT", 10, 0) label:SetPoint("RIGHT", -26, 0)
	UI.Icon(b, "chevron", 12, C.muted):SetPoint("RIGHT", -9, 0)
	function b:Refresh()
		local v = get()
		label:SetText("")
		for _, item in ipairs(items()) do
			if item[1] == v then label:SetText(item[2]) break end
		end
	end
	b:SetScript("OnEnter", function() UI.Fade(over, 1) end)
	b:SetScript("OnLeave", function() UI.Fade(over, 0) end)
	b:SetScript("OnClick", function(self)
		UI.Click()
		UI.OpenMenu(self, items(), get(), function(v) set(v) self:Refresh() end)
	end)
	return b
end

--------------------------------------------------------------------------------
-- Slider and colour field
--------------------------------------------------------------------------------

-- o: step, format(value)
function UI.Slider(parent, width, low, high, get, set, o)
	local step, show = o and o.step or 1, o and o.format or tostring
	local s = CreateFrame("Slider", nil, parent)
	s:SetOrientation("HORIZONTAL")
	s:SetSize(width, 18)
	s:EnableMouse(true)
	s:SetMinMaxValues(low, high)
	s:SetValueStep(step)
	s:SetObeyStepOnDrag(true)
	local function line(color)
		local t = s:CreateTexture(nil, "ARTWORK")
		UI.Solid(t, color)
		t:SetHeight(4)
		t:SetPoint("LEFT", 2, 0)
		return t
	end
	local rail, done = line(C.line), line(C.accent)
	rail:SetPoint("RIGHT", -2, 0)
	local thumb = s:CreateTexture(nil, "OVERLAY")
	thumb:SetTexture(ns.TEX .. "circle")
	thumb:SetSize(16, 16)
	thumb:SetVertexColor(unpack(C.accent))
	s:SetThumbTexture(thumb)
	local core = s:CreateTexture(nil, "OVERLAY", nil, 1)
	core:SetTexture(ns.TEX .. "circle")
	core:SetSize(8, 8)
	core:SetPoint("CENTER", thumb)
	core:SetVertexColor(unpack(C.bg))
	s.value = UI.Text(parent, 12, C.muted, "RIGHT")
	s.value:SetPoint("LEFT", s, "RIGHT", 6, 0)
	s.value:SetWidth(o and o.format and 70 or 38)
	s:SetScript("OnValueChanged", function(_, v, user)
		v = math.floor(v / step + 0.5) * step
		s.value:SetText(show(v))
		done:SetWidth(math.max(0.01, (v - low) / (high - low) * (width - 4)))
		if user then set(v) end
	end)
	-- The wheel would change values by accident while scrolling, so it is not used here.
	function s:Refresh()
		local v = get()
		self:SetValue(v)
		self.value:SetText(show(v))
		done:SetWidth(math.max(0.01, (v - low) / (high - low) * (width - 4)))
	end
	return s
end

-- Opens the colour window of the game. hex: six digits
function UI.PickColor(hex, set)
	local r, g, b = ns.RGB(hex)
	local function take() set(ns.Hex(ColorPickerFrame:GetColorRGB())) end
	ColorPickerFrame:SetupColorPickerAndShow({ r = r, g = g, b = b, hasOpacity = false, swatchFunc = take, cancelFunc = function() set(hex) end })
	ColorPickerFrame:SetFrameStrata("FULLSCREEN_DIALOG") -- above our window
end

-- A field with a grey hint while it is empty
function UI.Field(parent, width, hint, enter)
	local e = UI.Edit(parent, width)
	local t = UI.Text(e, 12, C.muted)
	t:SetPoint("LEFT", 10, 0) t:SetPoint("RIGHT", -8, 0)
	t:SetWordWrap(false)
	t:SetText(hint)
	local function show() t:SetShown(e:GetText() == "") end
	e:HookScript("OnTextChanged", show)
	e.enter = enter
	e:SetScript("OnEnterPressed", function(self) self:ClearFocus() if self.enter then self.enter(self:GetText()) end end)
	return e
end

-- A whole number
function UI.NumberField(parent, width, changed)
	local e = UI.Edit(parent, width)
	e:SetJustifyH("RIGHT")
	e:SetMaxLetters(7)
	e:SetScript("OnTextChanged", function(self, user)
		if not user then return end
		local clean = self:GetText():gsub("%D", "")
		if clean ~= self:GetText() then self:SetText(clean) end
		if changed then changed(tonumber(clean) or 0) end
	end)
	function e:Value() return tonumber(self:GetText()) or 0 end
	return e
end

-- Gold, silver and copper
function UI.MoneyField(parent, changed)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(238, 30)
	local fields, x = {}, 0
	local function value() return fields[1]:Value() * 10000 + fields[2]:Value() * 100 + fields[3]:Value() end
	for i, o in ipairs({ { 96, C.gold, ns.L.GOLD }, { 66, { 0.72, 0.76, 0.81 }, ns.L.SILVER }, { 66, { 0.82, 0.54, 0.36 }, ns.L.COPPER } }) do
		local e = UI.NumberField(f, o[1], function() changed(value()) end)
		e:SetPoint("LEFT", x, 0)
		e:SetTextInsets(8, 24, 0, 0)
		e:SetMaxLetters(i == 1 and 6 or 2)
		local t = UI.Text(e, 12, o[2], "CENTER")
		t:SetPoint("RIGHT", -5, 0)
		t:SetWidth(16)
		t:SetText(o[3])
		UI.Fit(t, 16)
		fields[i], x = e, x + o[1] + 5
	end
	function f:SetValue(copper)
		copper = math.max(0, math.floor(copper or 0))
		fields[1]:SetText(tostring(math.floor(copper / 10000)))
		fields[2]:SetText(tostring(math.floor(copper / 100) % 100))
		fields[3]:SetText(tostring(copper % 100))
	end
	f.Value = value
	return f
end

-- A row of choices in one bar. items: { { value, text, tooltip }, ... }
function UI.Tabs(parent, items, get, set)
	local f, x = CreateFrame("Frame", nil, parent), 3
	UI.Fill(f, C.deep)
	UI.Border(f, C.line)
	f.tabs = {}
	for _, item in ipairs(items) do
		local b = CreateFrame("Button", nil, f)
		local on = sliced(b, "button", C.accent, "BACKGROUND", 0)
		local over = UI.Fill(b, C.card)
		over:SetAlpha(0)
		local t = UI.Text(b, 12, C.muted, "CENTER")
		t:SetPoint("LEFT", 6, 0) t:SetPoint("RIGHT", -6, 0)
		t:SetWordWrap(false)
		t:SetText(item[2])
		b:SetSize(math.ceil(t:GetUnboundedStringWidth()) + 28, 24)
		b:SetPoint("LEFT", x, 0)
		x = x + b:GetWidth() + 2
		if item[3] then UI.Tip(b, item[3]) end
		function b:Refresh()
			local chosen = get() == item[1]
			on:SetShown(chosen)
			t:SetTextColor(unpack(chosen and C.ink or C.muted))
		end
		b:SetScript("OnEnter", function() if get() ~= item[1] then UI.Fade(over, 1) end end)
		b:SetScript("OnLeave", function() UI.Fade(over, 0) end)
		b:SetScript("OnClick", function() UI.Click() UI.Fade(over, 0) set(item[1]) f:Refresh() end)
		f.tabs[#f.tabs + 1] = b
	end
	f:SetSize(x + 1, 30)
	function f:Refresh() for _, b in ipairs(self.tabs) do b:Refresh() end end
	f:Refresh()
	return f
end
