-- NYX UE UI — Unnamed Enhancements-style menu implementing the KiciaHook Menu API
local Players = cloneref and cloneref(game:GetService("Players")) or game:GetService("Players")
local UserInputService = cloneref and cloneref(game:GetService("UserInputService")) or game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local LocalPlayer = Players.LocalPlayer

local gethui = gethui or function() return nil end
local protectgui = protectgui or function() end
local setthreadidentity = setthreadidentity or function() end

local function guiParent()
	local ok, hui = pcall(gethui)
	if ok and typeof(hui) == "Instance" then return hui end
	local ok2, core = pcall(function() return game:GetService("CoreGui") end)
	if ok2 then return core end
	return LocalPlayer:WaitForChild("PlayerGui")
end

local function decodeSequence(seq, transp)
	if typeof(seq) ~= "ColorSequence" then return nil end
	local pts = {}
	for _, kp in seq.Keypoints do pts[#pts+1] = { Time = kp.Time, Value = kp.Value } end
	if #pts == 0 then return nil end
	local alpha = type(transp) == "number" and (1 - transp) or 1
	local solid = true
	for i = 2, #pts do if pts[i].Value ~= pts[1].Value then solid = false break end end
	return { Rgb = pts[1].Value, Alpha = alpha, Stops = solid and {} or pts }
end
local function encodeSequence(v)
	if v.Stops ~= nil and #v.Stops >= 2 then
		local pts = {}
		for _, s in v.Stops do pts[#pts+1] = ColorSequenceKeypoint.new(s.Time, s.Value) end
		return ColorSequence.new(pts), 1 - v.Alpha
	end
	return ColorSequence.new(v.Rgb), 1 - v.Alpha
end
local function decodeSolid(col, transp)
	if typeof(col) ~= "Color3" then return nil end
	return { Rgb = col, Alpha = type(transp) == "number" and (1 - transp) or 1, Stops = {} }
end
local function encodeSolid(v) return v.Rgb, 1 - v.Alpha end

local Signal = {}
Signal.__index = Signal
function Signal.new() return setmetatable({ _fns = {} }, Signal) end
function Signal:Connect(fn)
	local c = { fn = fn, _s = self }
	function c:Disconnect()
		for i, x in self._s._fns do if x == self then table.remove(self._s._fns, i) break end end
	end
	self._fns[#self._fns+1] = c
	return c
end
function Signal:Fire(...) for _, c in self._fns do task.spawn(c.fn, ...) end end

local function C(className, props)
	local inst = Instance.new(className)
	for k, v in props do
		local ok = pcall(function() inst[k] = v end)
		if not ok then inst[k] = v end
	end
	return inst
end

local Theme = {
	Font = Enum.Font.Code,
	FontColor = Color3.fromRGB(255, 255, 255),
	MainColor = Color3.fromRGB(19, 19, 19),
	AccentColor = Color3.fromRGB(162, 205, 255),
	BackgroundColor = Color3.fromRGB(21, 21, 21),
	OutlineColor = Color3.fromRGB(33, 33, 33),
	RiskColor = Color3.fromRGB(255, 116, 37),
	AccentColorDark = nil,
}
local function GetDarkerColor(c) return Color3.new(c.R * 0.6, c.G * 0.6, c.B * 0.6) end
Theme.AccentColorDark = GetDarkerColor(Theme.AccentColor)

local MousePos = { X = 0, Y = 0 }
RunService.RenderStepped:Connect(function()
	local m = UserInputService:GetMouseLocation()
	MousePos.X = m.X
	MousePos.Y = m.Y
end)

local function makeDraggable(dragHandle, target)
	dragHandle.Active = true
	dragHandle.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
		local off = Vector2.new(input.Position.X - target.AbsolutePosition.X, input.Position.Y - target.AbsolutePosition.Y)
		local conn
		conn = RunService.RenderStepped:Connect(function()
			if not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) and input.UserInputType ~= Enum.UserInputType.Touch then
				conn:Disconnect() return
			end
			target.Position = UDim2.new(0, MousePos.X - off.X + (target.Size.X.Offset * target.AnchorPoint.X), 0, MousePos.Y - off.Y + (target.Size.Y.Offset * target.AnchorPoint.Y))
		end)
		input.Changed:Connect(function() if input.UserInputState == Enum.UserInputState.End then conn:Disconnect() end end)
	end)
end

local function label(parent, text, size, color)
	return C("TextLabel", { BackgroundTransparency = 1, Font = Theme.Font, TextColor3 = color or Theme.FontColor, TextSize = size or 13, Text = text or "", TextXAlignment = Enum.TextXAlignment.Left, Parent = parent })
end

local UEUI = {}
UEUI.Theme = Theme

local Menu = {}
Menu.__index = Menu

local Tab = {}
Tab.__index = Tab

local Section = {}
Section.__index = Section

local Control = {}
Control.__index = Control

function Control.new(section, info, type_)
	local c = setmetatable({
		Menu = section.Window,
		Section = section,
		Value = info.Default,
		Type = type_,
		Idx = info.Idx or info.Label,
		Label = info.Label or "",
		Risky = info.Risky,
		Tooltip = info.Tooltip,
		Addons = {},
		ChangedFuncs = {},
		Signals = {},
		Visible = true,
		Changed = Signal.new(),
	}, Control)
	if info.Callback then c.Callback = info.Callback end
	if info.OnChanged then table.insert(c.ChangedFuncs, info.OnChanged) end
	return c
end
function Control:_fire(v)
	if self.Callback then task.spawn(self.Callback, v) end
	for _, fn in self.ChangedFuncs do task.spawn(fn, v) end
	self.Changed:Fire(v)
end
function Control:SetValue(v) self:Set(v) end
function Control:OnChanged(fn)
	table.insert(self.ChangedFuncs, fn)
	if self.Value ~= nil then task.spawn(fn, self.Value) end
	return self
end
function Control:Connect(sig, fn)
	local conn = sig and sig.Connect and sig:Connect(fn)
	self.Signals[#self.Signals+1] = conn
	return conn
end
function Control:SetVisible(v)
	self.Visible = v
	if self._frame then self._frame.Visible = v end
end
function Control:Display() end
function Control:Remove()
	if self._frame then self._frame:Destroy() end
	table.clear(self)
end
function Control:Set(v, silent)
	self.Value = v
	if not silent then self:_fire(v) end
end
function Control:_bindPath(path, read, write)
	local cfg = self.Menu._config
	if cfg == nil or path == nil then return end
	local ok, v = pcall(function() return cfg.GetBase and cfg:GetBase(path) or cfg:Get(path) end)
	if ok and v ~= nil then self:Set(read and read(v) or v, true) end
	pcall(function()
		self.Menu._trove[#self.Menu._trove+1] = cfg:Changed(path):Connect(function(nv)
			self:Set(read and read(nv) or nv, true)
		end)
	end)
	self:OnChanged(function(nv)
		pcall(function()
			if write then write(cfg, path, nv) else cfg:Set(path, nv) end
		end)
	end)
end
function Control:_bind(info)
	if info.Config ~= nil then
		self:_bindPath(info.Config)
	end
end

-- ============ TOGGLE ============
function Section:AddToggle(info)
	info = info or {}
	local c = Control.new(self, info, "Toggle")
	c.Value = info.Default == true
	c.Callback = info.Callback
	local grouped = self._grouped == true
	local row = C("Frame", { BackgroundTransparency = 1, Size = grouped and UDim2.new(0, 0, 0, 16) or UDim2.new(1, -8, 0, 18), AutomaticSize = grouped and Enum.AutomaticSize.X or Enum.AutomaticSize.None, Parent = self._items })
	local box = C("TextButton", { Text = "", Size = UDim2.new(0, 13, 0, 13), Position = grouped and UDim2.new(0, 0, 0, 1) or UDim2.new(0, 0, 0.5, -6), BackgroundColor3 = Theme.MainColor, BorderColor3 = Theme.OutlineColor, BorderSizePixel = 1, AutoButtonColor = false, Parent = row })
	local text = label(row, info.Label or "", grouped and 11 or 13, info.Risky and Theme.RiskColor or Theme.FontColor)
	text.Position = UDim2.new(0, 20, 0, 0)
	text.Size = UDim2.new(0, 0, 1, 0)
	text.AutomaticSize = grouped and Enum.AutomaticSize.X or Enum.AutomaticSize.None
	if not grouped then text.Size = UDim2.new(1, -20, 1, 0) end
	c._frame = row
	c.Row = row
	c._box = box
	c._right = C("Frame", { Name = "_right", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, Parent = row })
	C("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder, Parent = c._right })
	function c:Display()
		box.BackgroundColor3 = self.Value and Theme.AccentColor or Theme.MainColor
		box.BorderColor3 = self.Value and Theme.AccentColorDark or Theme.OutlineColor
	end
	function c:SetValue(v) self:Set(v) end
	function c:Set(v, silent)
		self.Value = not not v
		self:Display()
		if not silent then self:_fire(self.Value) end
	end
	box.MouseButton1Click:Connect(function()
		c:Set(not c.Value)
		self.Window:_attemptSave()
	end)
	c:Display()
	c:_bind(info)
	return c
end

-- ============ SLIDER ============
local function sliderBar(parent, h)
	local bar = C("Frame", { BackgroundColor3 = Theme.BackgroundColor, BorderColor3 = Theme.OutlineColor, BorderSizePixel = 1, Size = UDim2.new(1, 0, 0, h or 14), Parent = parent })
	local fill = C("Frame", { BackgroundColor3 = Theme.AccentColor, BorderSizePixel = 0, Size = UDim2.new(0, 0, 1, 0), Parent = bar })
	local txt = C("TextLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 0), Font = Theme.Font, TextSize = 11, TextColor3 = Theme.FontColor, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 3, Parent = bar })
	return bar, fill, txt
end

function Section:AddSlider(info)
	info = info or {}
	local c = Control.new(self, info, "Slider")
	c.Value = tonumber(info.Default) or info.Min or 0
	c.Callback = info.Callback
	local grouped = self._grouped == true
	local compact = info.Compact or grouped
	local holder = C("Frame", { BackgroundTransparency = 1, Size = grouped and UDim2.new(0, 110, 0, 14) or UDim2.new(1, -8, 0, compact and 16 or 30), AutomaticSize = (not grouped and not compact) and Enum.AutomaticSize.Y or Enum.AutomaticSize.None, Parent = self._items })
	if not compact then
		local t = label(holder, info.Label or "", 13)
		t.Size = UDim2.new(1, 0, 0, 14)
	end
	local barY = compact and 0 or 15
	local bar, fill, txt = sliderBar(holder)
	bar.Position = UDim2.new(0, 0, 0, barY)
	bar.Size = grouped and UDim2.new(0, 110, 0, 13) or UDim2.new(1, 0, 0, 13)
	c._frame = holder
	c.Row = holder
	c._right = C("Frame", { Name = "_right", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.new(0, 0, 0, 14), AutomaticSize = Enum.AutomaticSize.X, Parent = holder })
	C("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder, Parent = c._right })
	local min, max = info.Min or 0, info.Max or 100
	local suffix = info.Suffix or ""
	local rounding = info.Rounding or info.Decimals or 0
	local function fmt(v)
		local s = rounding > 0 and string.format("%." .. rounding .. "f", v) or tostring(math.floor(v + 0.5))
		if info.HideMax then return s .. suffix end
		return s .. suffix
	end
	function c:Display()
		local pct = math.clamp((self.Value - min) / math.max(max - min, 1e-9), 0, 1)
		fill.Size = UDim2.new(pct, 0, 1, 0)
		txt.Text = fmt(self.Value)
	end
	function c:SetValue(v) self:Set(v) end
	function c:Set(v, silent)
		v = tonumber(v) or min
		v = math.clamp(v, min, max)
		if rounding == 0 then v = math.floor(v + 0.5) else v = tonumber(string.format("%." .. rounding .. "f", v)) end
		self.Value = v
		self:Display()
		if not silent then self:_fire(v) end
	end
	local dragging = false
	bar.InputBegan:Connect(function(i)
		if i.UserInputType ~= Enum.UserInputType.MouseButton1 and i.UserInputType ~= Enum.UserInputType.Touch then return end
		dragging = true
		local conn
		conn = RunService.RenderStepped:Connect(function()
			if not dragging then conn:Disconnect() return end
			local rel = math.clamp((MousePos.X - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1)
			c:Set(min + (max - min) * rel)
		end)
		i.Changed:Connect(function()
			if i.UserInputState == Enum.UserInputState.End then
				dragging = false conn:Disconnect()
				self.Window:_attemptSave()
			end
		end)
	end)
	c:Display()
	c:_bind(info)
	return c
end

-- ============ RANGE SLIDER ============
function Section:AddRangeSlider(info)
	info = info or {}
	local c = Control.new(self, info, "RangeSlider")
	c.Value = info.Default or { Min = info.Min or 0, Max = info.Max or 0 }
	local holder = C("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -8, 0, 46), AutomaticSize = Enum.AutomaticSize.Y, Parent = self._items })
	local t = label(holder, info.Label or "", 13)
	t.Size = UDim2.new(1, 0, 0, 14)
	local bars = {}
	for _, which in { "Min", "Max" } do
		local bar, fill, txt = sliderBar(holder)
		bar.Position = UDim2.new(0, 0, 0, which == "Min" and 15 or 30)
		bars[which] = { bar = bar, fill = fill, txt = txt }
	end
	c._frame = holder
	c.Row = holder
	local min, max, step = info.Min or 0, info.Max or 100, info.Step or 1
	local function round(v)
		if step >= 1 then return math.floor(v / step + 0.5) * step end
		return math.floor(v / step + 0.5) * step
	end
	function c:Display()
		for _, which in { "Min", "Max" } do
			local v = self.Value[which] or min
			local pct = math.clamp((v - min) / math.max(max - min, 1e-9), 0, 1)
			local b = bars[which]
			b.fill.Size = UDim2.new(pct, 0, 1, 0)
			b.txt.Text = string.format("%s: %g", which, v)
		end
	end
	function c:Set(v, silent)
		if type(v) == "table" then
			self.Value = { Min = math.clamp(round(tonumber(v.Min) or min), min, max), Max = math.clamp(round(tonumber(v.Max) or max), min, max) }
			if self.Value.Min > self.Value.Max then self.Value.Min, self.Value.Max = self.Value.Max, self.Value.Min end
		end
		self:Display()
		if not silent then self:_fire(self.Value) end
	end
	for _, which in { "Min", "Max" } do
		local b = bars[which]
		b.bar.InputBegan:Connect(function(i)
			if i.UserInputType ~= Enum.UserInputType.MouseButton1 and i.UserInputType ~= Enum.UserInputType.Touch then return end
			local conn
			conn = RunService.RenderStepped:Connect(function()
				if not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then conn:Disconnect() return end
				local rel = math.clamp((MousePos.X - b.bar.AbsolutePosition.X) / b.bar.AbsoluteSize.X, 0, 1)
				local v = { Min = self.Value.Min, Max = self.Value.Max }
				v[which] = min + (max - min) * rel
				self:Set(v)
			end)
			i.Changed:Connect(function() if i.UserInputState == Enum.UserInputState.End then if conn then conn:Disconnect() end self.Window:_attemptSave() end end)
		end)
	end
	c:Display()
	c:_bind(info)
	return c
end

-- ============ DROPDOWN ============
function Section:_dropdown(info, multi)
	local c = Control.new(self, info, multi and "MultiDropdown" or "Dropdown")
	c.Value = info.Default or (multi and {} or nil)
	c.Callback = info.Callback
	local grouped = self._grouped == true
	local holder = C("Frame", { BackgroundTransparency = 1, Size = grouped and UDim2.new(0, 100, 0, 16) or UDim2.new(1, -8, 0, 36), AutomaticSize = grouped and Enum.AutomaticSize.None or Enum.AutomaticSize.Y, Parent = self._items })
	local t = label(holder, grouped and "" or (info.Label or ""), 13)
	t.Size = UDim2.new(1, 0, 0, grouped and 0 or 14)
	t.Visible = not grouped
	local box = C("TextButton", { Text = "", BackgroundColor3 = Theme.BackgroundColor, BorderColor3 = Theme.OutlineColor, BorderSizePixel = 1, Position = UDim2.new(0, 0, 0, grouped and 0 or 16), Size = UDim2.new(1, 0, 0, grouped and 15 or 17), AutoButtonColor = false, Parent = holder })
	local arrow = label(box, ">", 13, Theme.FontColor)
	arrow.TextXAlignment = Enum.TextXAlignment.Right
	arrow.Size = UDim2.new(0, 16, 1, 0)
	arrow.Position = UDim2.new(1, -18, 0, 0)
	local valText = label(box, "", 12, Theme.FontColor)
	valText.Position = UDim2.new(0, 6, 0, 0)
	valText.Size = UDim2.new(1, -24, 1, 0)
	local popup = C("Frame", { BackgroundColor3 = Theme.MainColor, BorderColor3 = Theme.OutlineColor, BorderSizePixel = 1, Position = UDim2.new(0, 0, 0, 35), Size = UDim2.new(1, 0, 0, 0), ClipsDescendants = true, Visible = false, ZIndex = 50, Parent = holder })
	local plist = C("ScrollingFrame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 0), ScrollBarThickness = 3, ScrollBarImageColor3 = Theme.OutlineColor, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, BorderSizePixel = 0, ZIndex = 51, Parent = popup })
	C("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Parent = plist })
	local open = false
	local optionButtons = {}
	local function displayValue()
		if multi then
			local sel = {}
			for k, v in c.Value do if v then sel[#sel+1] = tostring(k) end end
			table.sort(sel)
			valText.Text = #sel > 0 and table.concat(sel, ", ") or "..."
		else
			valText.Text = c.Value ~= nil and tostring(c.Value) or "..."
		end
	end
	local function refreshOptions()
		for _, b in optionButtons do b:Destroy() end
		optionButtons = {}
		local opts = info.GetOptions and info.GetOptions() or info.Options or {}
		for _, opt in opts do
			local name = typeof(opt) == "table" and (opt.Name or opt[1] or tostring(opt)) or tostring(opt)
			local b = C("TextButton", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 16), Font = Theme.Font, TextSize = 12, TextColor3 = Theme.FontColor, Text = "  " .. name, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 52, Parent = plist })
			b.MouseButton1Click:Connect(function()
				if multi then
					c.Value[name] = not c.Value[name]
					if not c.Value[name] then c.Value[name] = nil end
					c:Display()
					c:_fire(c.Value)
					if info.CloseOnSelect then popup.Visible = false open = false holder.Size = UDim2.new(1, -8, 0, 36) end
				else
					c:Set(opt ~= name and opt or name)
					popup.Visible = false open = false holder.Size = UDim2.new(1, -8, 0, 36)
					self.Window:_attemptSave()
				end
				for _, ob in optionButtons do ob.TextColor3 = Theme.FontColor end
				if not multi then b.TextColor3 = Theme.AccentColor end
			end)
			optionButtons[#optionButtons+1] = b
		end
	end
	function c:Display()
		displayValue()
	end
	function c:SetOptions(opts)
		info.Options = opts
		refreshOptions()
		self:Display()
	end
	function c:Set(v, silent)
		if multi then
			if type(v) == "table" then
				local n = {}
				for k, x in v do if x then n[tostring(k)] = true end end
				self.Value = n
			end
		else
			if v ~= nil then self.Value = v end
		end
		self:Display()
		if not silent then self:_fire(self.Value) end
	end
	box.MouseButton1Click:Connect(function()
		open = not open
		if open then refreshOptions() end
		local opts = info.GetOptions and info.GetOptions() or info.Options or {}
		popup.Size = UDim2.new(1, 0, 0, math.clamp(#opts * 16, 16, 160))
		popup.Visible = open
		holder.Size = open and UDim2.new(1, -8, 0, 36 + math.clamp(#opts * 16, 16, 160)) or UDim2.new(1, -8, 0, 36)
	end)
	c:Display()
	c:_bind(info)
	return c
end
function Section:AddDropdown(info) return self:_dropdown(info, false) end
function Section:AddMultiDropdown(info) return self:_dropdown(info, true) end

-- ============ COLOR ============
local function hsvBox(size)
	return C("Frame", { Size = UDim2.new(0, size, 0, size), BorderSizePixel = 1, BorderColor3 = Theme.OutlineColor })
end

function Section:_colorPickerWindow(anchorRow, c)
	local menu = self.Window
	local frame = C("Frame", { BackgroundColor3 = Theme.MainColor, BorderColor3 = Theme.OutlineColor, BorderSizePixel = 1, Size = UDim2.new(0, 190, 0, 168), Position = UDim2.new(0, anchorRow.AbsolutePosition.X + anchorRow.AbsoluteSize.X - 190, 0, anchorRow.AbsolutePosition.Y + anchorRow.AbsoluteSize.Y + 4), ZIndex = 100, Parent = menu._popLayer })
	local title = label(frame, "Color Picker", 12)
	title.Size = UDim2.new(1, -8, 0, 16)
	title.Position = UDim2.new(0, 6, 0, 2)
	local hueBar = C("TextButton", { Text = "", Position = UDim2.new(0, 8, 0, 22), Size = UDim2.new(1, -16, 0, 14), BorderSizePixel = 1, BorderColor3 = Theme.OutlineColor, AutoButtonColor = false, ZIndex = 101, Parent = frame })
	local grad = C("UIGradient", { Parent = hueBar, Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromHSV(0, 1, 1)), ColorSequenceKeypoint.new(0.17, Color3.fromHSV(0.17, 1, 1)),
		ColorSequenceKeypoint.new(0.33, Color3.fromHSV(0.33, 1, 1)), ColorSequenceKeypoint.new(0.5, Color3.fromHSV(0.5, 1, 1)),
		ColorSequenceKeypoint.new(0.67, Color3.fromHSV(0.67, 1, 1)), ColorSequenceKeypoint.new(0.83, Color3.fromHSV(0.83, 1, 1)),
		ColorSequenceKeypoint.new(1, Color3.fromHSV(1, 1, 1)) }) })
	local svBox = C("TextButton", { Text = "", Position = UDim2.new(0, 8, 0, 42), Size = UDim2.new(1, -16, 0, 80), BorderSizePixel = 1, BorderColor3 = Theme.OutlineColor, AutoButtonColor = false, ZIndex = 101, Parent = frame })
	local svMark = C("Frame", { Size = UDim2.new(0, 5, 0, 5), AnchorPoint = Vector2.new(0.5, 0.5), BorderSizePixel = 1, BorderColor3 = Color3.new(1, 1, 1), BackgroundColor3 = Color3.new(0, 0, 0), ZIndex = 103, Parent = svBox })
	local alphaBar = C("TextButton", { Text = "", Position = UDim2.new(0, 8, 0, 128), Size = UDim2.new(1, -16, 0, 12), BorderSizePixel = 1, BorderColor3 = Theme.OutlineColor, AutoButtonColor = false, ZIndex = 101, Visible = c._alpha ~= nil, Parent = frame })
	local alphaMark = C("Frame", { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 0.5, BorderSizePixel = 0, ZIndex = 102, Parent = alphaBar })
	local h, s, v = c.Value.Rgb:ToHSV()
	local function refresh()
		svBox.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
		svMark.Position = UDim2.new(s, 0, 1 - v, 0)
		alphaMark.BackgroundColor3 = Color3.fromHSV(h, s, v)
		alphaMark.BackgroundTransparency = 1 - (c.Value.Alpha or 1)
	end
	local function upd()
		c.Value = { Rgb = Color3.fromHSV(h, s, v), Alpha = c.Value.Alpha or 1, Stops = c.Value.Stops or {} }
		c:Display()
		c:_fire(c.Value)
	end
	refresh()
	hueBar.InputBegan:Connect(function(i)
		if i.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
		local conn
		conn = RunService.RenderStepped:Connect(function()
			if not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then conn:Disconnect() return end
			h = math.clamp((MousePos.X - hueBar.AbsolutePosition.X) / hueBar.AbsoluteSize.X, 0, 1)
			refresh() upd()
		end)
		i.Changed:Connect(function() if i.UserInputState == Enum.UserInputState.End then conn:Disconnect() end end)
	end)
	svBox.InputBegan:Connect(function(i)
		if i.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
		local conn
		conn = RunService.RenderStepped:Connect(function()
			if not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then conn:Disconnect() return end
			s = math.clamp((MousePos.X - svBox.AbsolutePosition.X) / svBox.AbsoluteSize.X, 0, 1)
			v = 1 - math.clamp((MousePos.Y - svBox.AbsolutePosition.Y) / svBox.AbsoluteSize.Y, 0, 1)
			refresh() upd()
		end)
		i.Changed:Connect(function() if i.UserInputState == Enum.UserInputState.End then conn:Disconnect() end end)
	end)
	alphaBar.InputBegan:Connect(function(i)
		if i.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
		local conn
		conn = RunService.RenderStepped:Connect(function()
			if not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then conn:Disconnect() return end
			c.Value.Alpha = 1 - math.clamp((MousePos.X - alphaBar.AbsolutePosition.X) / alphaBar.AbsoluteSize.X, 0, 1)
			refresh() upd()
		end)
		i.Changed:Connect(function() if i.UserInputState == Enum.UserInputState.End then conn:Disconnect() end end)
	end)
	local close = C("TextButton", { Text = "close", Font = Theme.Font, TextSize = 11, TextColor3 = Theme.FontColor, BackgroundColor3 = Theme.BackgroundColor, BorderColor3 = Theme.OutlineColor, BorderSizePixel = 1, Position = UDim2.new(0, 8, 1, -20), Size = UDim2.new(1, -16, 0, 16), AutoButtonColor = false, ZIndex = 101, Parent = frame })
	close.MouseButton1Click:Connect(function() frame:Destroy() end)
	menu._openPopups[#menu._openPopups+1] = frame
	return frame
end

function Section:AddColor(info)
	info = info or {}
	local c = Control.new(self, info, "Color")
	c.Value = { Rgb = Color3.new(1, 1, 1), Alpha = 1, Stops = {} }
	c._alpha = (info.Alpha == true) and true or (info.Transparency ~= nil and true) or nil
	local row = info.Row
	local swatch
	if row then
		local host = row:FindFirstChild("_right") or row
		swatch = C("TextButton", { Text = "", Size = UDim2.new(0, 14, 0, 14), BorderSizePixel = 1, BorderColor3 = Theme.OutlineColor, AutoButtonColor = false, LayoutOrder = 90, Parent = host })
		c._right = host
	else
		local r = C("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -8, 0, 18), Parent = self._items })
		local t = label(r, info.Label or "Color", 13)
		t.Size = UDim2.new(1, -24, 1, 0)
		swatch = C("TextButton", { Text = "", Size = UDim2.new(0, 14, 0, 14), Position = UDim2.new(1, -14, 0.5, -7), BorderSizePixel = 1, BorderColor3 = Theme.OutlineColor, AutoButtonColor = false, Parent = r })
		c._frame = r
		c.Row = r
		c._right = r
	end
	c.Row = c.Row or (info.Row)
	local srcRow = info.Row
	function c:Display()
		swatch.BackgroundColor3 = self.Value.Rgb
		swatch.BackgroundTransparency = 1 - (self.Value.Alpha or 1)
	end
	function c:Set(v, silent)
		if type(v) == "table" and v.Rgb then
			self.Value = { Rgb = v.Rgb, Alpha = v.Alpha or 1, Stops = v.Stops or {} }
		elseif typeof(v) == "Color3" then
			self.Value = { Rgb = v, Alpha = self.Value.Alpha or 1, Stops = self.Value.Stops or {} }
		end
		self:Display()
		if not silent then self:_fire(self.Value) end
	end
	swatch.MouseButton1Click:Connect(function()
		self:_colorPickerWindow(srcRow and srcRow:IsA("GuiObject") and srcRow or swatch, c)
	end)
	c:Display()
	if info.Config ~= nil then
		local cfg = self.Window._config
		local transpPath = info.Transparency
		local gradMode = info.Gradient == "editable" or info.Gradient == "only"
		local ok, raw, traw = pcall(function()
			local a = cfg.GetBase and cfg:GetBase(info.Config) or cfg:Get(info.Config)
			local b = transpPath ~= nil and (cfg.GetBase and cfg:GetBase(transpPath) or cfg:Get(transpPath)) or nil
			return a, b
		end)
		if ok and raw ~= nil then
			local dec = gradMode and decodeSequence(raw, traw) or decodeSolid(raw, traw)
			if dec == nil then dec = decodeSequence(raw, traw) or decodeSolid(raw, traw) end
			if dec then c:Set(dec, true) end
		end
		pcall(function()
			self.Window._trove[#self.Window._trove+1] = cfg:Changed(info.Config):Connect(function(nv)
				local tr = transpPath ~= nil and cfg:Get(transpPath) or nil
				local dec = gradMode and decodeSequence(nv, tr) or decodeSolid(nv, tr)
				if dec == nil then dec = decodeSequence(nv, tr) or decodeSolid(nv, tr) end
				if dec then c:Set(dec, true) end
			end)
			if transpPath ~= nil then
				self.Window._trove[#self.Window._trove+1] = cfg:Changed(transpPath):Connect(function(tr)
					local nv = cfg:Get(info.Config)
					local dec = gradMode and decodeSequence(nv, tr) or decodeSolid(nv, tr)
					if dec == nil then dec = decodeSequence(nv, tr) or decodeSolid(nv, tr) end
					if dec then c:Set(dec, true) end
				end)
			end
		end)
		c:OnChanged(function(v)
			pcall(function()
				if gradMode then
					local seq, tr = encodeSequence(v)
					cfg:Set(info.Config, seq)
					if transpPath ~= nil then cfg:Set(transpPath, tr) end
				else
					local col, tr = encodeSolid(v)
					cfg:Set(info.Config, col)
					if transpPath ~= nil then cfg:Set(transpPath, tr) end
				end
			end)
		end)
	end
	return c
end

-- ============ KEYBIND ============
function Section:AddKeybind(info)
	info = info or {}
	local c = Control.new(self, info, "KeyPicker")
	c.Value = { Key = nil, Mode = "Toggle" }
	c.Modes = info.Modes or { "Toggle" }
	c.Toggled = false
	c.ShowInListChanged = Signal.new()
	c.Clicked = Signal.new()
	c.Callback = info.Callback
	c.SyncToggleState = info.SyncToggleState
	c.Parent = info.Parent
	local row = info.Row
	local trigger
	if row then
		local host = row:FindFirstChild("_right") or row
		trigger = C("TextButton", { Text = "[None]", Font = Theme.Font, TextSize = 11, TextColor3 = Theme.FontColor, BackgroundColor3 = Theme.BackgroundColor, BorderColor3 = Theme.OutlineColor, BorderSizePixel = 1, Size = UDim2.new(0, 44, 0, 14), AutoButtonColor = false, LayoutOrder = 80, Parent = host })
		c._frame = row
		c.Row = row
		c._right = host
	else
		local r = C("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -8, 0, 18), Parent = self._items })
		local t = label(r, info.Label or info.ListLabel or "Keybind", 13)
		t.Size = UDim2.new(1, -60, 1, 0)
		trigger = C("TextButton", { Text = "[None]", Font = Theme.Font, TextSize = 11, TextColor3 = Theme.FontColor, BackgroundColor3 = Theme.BackgroundColor, BorderColor3 = Theme.OutlineColor, BorderSizePixel = 1, Size = UDim2.new(0, 44, 0, 14), Position = UDim2.new(1, -44, 0.5, -7), AutoButtonColor = false, Parent = r })
		c._frame = r
		c.Row = r
		c._right = r
	end
	local picking = false
	local function shortName(k)
		if k == nil then return "None" end
		local n = tostring(k):gsub("Enum%.KeyCode%.", ""):gsub("Enum%.UserInputType%.", "M")
		return n
	end
	function c:Update()
		trigger.Text = "[" .. shortName(self.Value.Key) .. "]"
	end
	function c:Set(v, silent)
		if type(v) == "table" then
			self.Value = { Key = v.Key, Mode = v.Mode or self.Value.Mode }
		end
		self:Update()
		if not silent then self:_fire(self.Value) end
	end
	function c:SetFeatureEnabled(v) self._featureEnabled = v end
	function c:SetShowInList(v, silent)
		self._showInList = v
		if not silent then self.ShowInListChanged:Fire(v) end
		self.Menu:_refreshKeybindList()
	end
	function c:OnChanged(fn) table.insert(self.ChangedFuncs, fn) return self end
	function c:DoClick()
		self.Toggled = not self.Toggled
		if self.Callback then pcall(self.Callback, self.Toggled) end
		self.Clicked:Fire(self.Toggled)
	end
	trigger.MouseButton1Click:Connect(function()
		picking = true
		trigger.Text = "[...]"
	end)
	self.Window._trove[#self.Window._trove+1] = UserInputService.InputBegan:Connect(function(input, gpe)
		if picking then
			if input.UserInputType == Enum.UserInputType.Keyboard then
				if input.KeyCode == Enum.KeyCode.Escape then self.Value.Key = nil else self.Value.Key = input.KeyCode end
				picking = false
				c:Update()
				c:_fire(c.Value)
				self.Window:_attemptSave()
			elseif input.UserInputType.Name:find("MouseButton") then
				self.Value.Key = input.UserInputType
				picking = false
				c:Update()
				c:_fire(c.Value)
			end
			return
		end
		if gpe or c._featureEnabled == false then return end
		local match = (input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == c.Value.Key) or (input.UserInputType == c.Value.Key)
		if match then
			local mode = c.Value.Mode
			if mode == "Toggle" or mode == "Always" then c:DoClick()
			else c.Toggled = true if c.Callback then pcall(c.Callback, true) end c.Clicked:Fire(true) end
		end
	end)
	self.Window._trove[#self.Window._trove+1] = UserInputService.InputEnded:Connect(function(input)
		local mode = c.Value.Mode
		if mode ~= "Hold" and mode ~= "Tap" then return end
		local match = (input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == c.Value.Key) or (input.UserInputType == c.Value.Key)
		if match and c.Toggled then
			c.Toggled = false
			if c.Callback then pcall(c.Callback, false) end
			c.Clicked:Fire(false)
		end
	end)
	c:Update()
	-- ConfigMap binding: { Key = path, Mode = path, ... }
	if info.ConfigMap ~= nil then
		local cfg = self.Window._config
		for field, path in info.ConfigMap do
			pcall(function()
				local v = cfg:Get(path)
				if v ~= nil then
					if field == "Key" and typeof(v) ~= "EnumItem" then v = nil end
					c.Value[field] = v
				end
				self.Window._trove[#self.Window._trove+1] = cfg:Changed(path):Connect(function(nv) c.Value[field] = nv c:Update() end)
			end)
		end
		c:OnChanged(function(v)
			for field, path in info.ConfigMap do
				pcall(function() cfg:Set(path, v[field]) end)
			end
		end)
	end
	if info.Config ~= nil then c:_bind(info) end
	return c
end

-- ============ BUTTON ============
function Section:AddButton(info)
	info = info or {}
	local c = Control.new(self, info, "Button")
	local armed = false
	local b = C("TextButton", { Text = info.Label or "Button", Font = Theme.Font, TextSize = 12, TextColor3 = Theme.FontColor, BackgroundColor3 = Theme.BackgroundColor, BorderColor3 = Theme.OutlineColor, BorderSizePixel = 1, Size = UDim2.new(1, -8, 0, 18), AutoButtonColor = false, Parent = self._items })
	c._frame = b
	c.Row = b
	b.MouseButton1Click:Connect(function()
		if info.Confirm and not armed then
			armed = true
			b.Text = "Confirm: " .. (info.Label or "")
			task.delay(2, function() armed = false b.Text = info.Label or "Button" end)
			return
		end
		armed = false
		b.Text = info.Label or "Button"
		if info.OnClick then pcall(info.OnClick) end
	end)
	return c
end

-- ============ TEXTBOX ============
function Section:AddTextBox(info)
	info = info or {}
	local c = Control.new(self, info, "TextBox")
	c.Value = info.Default or ""
	local grouped = self._grouped == true
	local holder = C("Frame", { BackgroundTransparency = 1, Size = grouped and UDim2.new(0, 95, 0, 15) or UDim2.new(1, -8, 0, 36), AutomaticSize = grouped and Enum.AutomaticSize.None or Enum.AutomaticSize.Y, Parent = self._items })
	local t = label(holder, grouped and "" or (info.Label or ""), 13)
	t.Size = UDim2.new(1, 0, 0, grouped and 0 or 14)
	t.Visible = not grouped
	local box = C("TextBox", { Text = tostring(c.Value), PlaceholderText = info.Placeholder or info.Label or "", Font = Theme.Font, TextSize = 12, TextColor3 = Theme.FontColor, PlaceholderColor3 = Color3.fromRGB(110, 110, 110), BackgroundColor3 = Theme.BackgroundColor, BorderColor3 = Theme.OutlineColor, BorderSizePixel = 1, Position = UDim2.new(0, 0, 0, grouped and 0 or 16), Size = UDim2.new(1, 0, 0, grouped and 15 or 17), ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left, Parent = holder })
	c._frame = holder
	c.Row = holder
	function c:Set(v, silent)
		self.Value = tostring(v or "")
		box.Text = self.Value
		if not silent then self:_fire(self.Value) end
	end
	box.FocusLost:Connect(function(enter)
		if info.FocusLostOnly == false then return end
		c:Set(box.Text, info.NoCallbackOnSet == true)
		if enter and info.OnChanged then pcall(info.OnChanged, c.Value) end
		self.Window:_attemptSave()
	end)
	if not info.FocusLostOnly then
		box:GetPropertyChangedSignal("Text"):Connect(function() c.Value = box.Text end)
	end
	c:_bind(info)
	return c
end

-- ============ LABEL / DIVIDER / BLANK ============
function Section:AddLabel(info)
	info = info or {}
	local c = Control.new(self, info, "Label")
	local t = label(self._items, info.Label or info.Text or "", info.TextSize or 12, info.TextColor)
	t.Size = UDim2.new(1, -8, 0, 16)
	c._frame = t
	c.Row = t
	function c:SetText(v) t.Text = tostring(v) end
	return c
end
function Section:AddDivider(info)
	info = info or {}
	local c = Control.new(self, info, "Divider")
	local holder = C("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -8, 0, 16), Parent = self._items })
	local t = label(holder, info.Label or "", 11, Theme.AccentColor)
	t.Position = UDim2.new(0, 0, 0, 2)
	local line = C("Frame", { BackgroundColor3 = Theme.OutlineColor, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 1), Position = UDim2.new(0, 0, 1, -2), Parent = holder })
	c._frame = holder
	c.Row = holder
	return c
end
function Section:AddBlank(size)
	local c = Control.new(self, { Label = "" }, "Blank")
	c._frame = C("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -8, 0, size or 8), Parent = self._items })
	c.Row = c._frame
	return c
end

-- ============ GROUP (controls nested on a toggle's row) ============
function Section:AddGroup(info)
	info = info or {}
	local src = info.Source
	local host = src and src._right or (src and src.Row and src.Row:FindFirstChild("_right")) or nil
	local group = setmetatable({ Window = self.Window, Tab = self.Tab, _items = host or self._items, _grouped = true }, { __index = Section })
	return group
end

-- ============ LIST ============
function Section:AddList(info)
	info = info or {}
	local c = Control.new(self, info, "List")
	c.Value = nil
	local holder = C("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -8, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = self._items })
	if info.Label then local t = label(holder, info.Label, 12) t.Size = UDim2.new(1, 0, 0, 14) end
	local frame = C("ScrollingFrame", { BackgroundColor3 = Theme.BackgroundColor, BorderColor3 = Theme.OutlineColor, BorderSizePixel = 1, Position = UDim2.new(0, 0, 0, info.Label and 16 or 0), Size = UDim2.new(1, 0, 0, info.Height or 120), ScrollBarThickness = 3, ScrollBarImageColor3 = Theme.OutlineColor, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Parent = holder })
	C("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Parent = frame })
	local rows = {}
	local function refresh()
		for _, r in rows do r:Destroy() end
		rows = {}
		for _, opt in info.Options or {} do
			local b = C("TextButton", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 16), Font = Theme.Font, TextSize = 12, TextColor3 = Theme.FontColor, Text = "  " .. tostring(opt), TextXAlignment = Enum.TextXAlignment.Left, Parent = frame })
			b.MouseButton1Click:Connect(function()
				c.Value = opt
				for _, r in rows do r.TextColor3 = Theme.FontColor end
				b.TextColor3 = Theme.AccentColor
				c:_fire(opt)
			end)
			rows[#rows+1] = b
		end
		if info.SelectFirst and info.Options and info.Options[1] then c.Value = info.Options[1] end
	end
	function c:SetOptions(opts) info.Options = opts refresh() end
	function c:Set(v, silent) self.Value = v if not silent then self:_fire(v) end end
	function c:Refresh() refresh() end
	refresh()
	c._frame = holder
	c.Row = holder
	return c
end

-- ============ ORDERED LIST ============
function Section:AddOrderedList(info)
	info = info or {}
	local c = Control.new(self, info, "OrderedList")
	c.Value = info.Default or info.Items or {}
	local holder = C("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -8, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = self._items })
	local t = label(holder, info.Label or "", 12)
	t.Size = UDim2.new(1, 0, 0, 14)
	local frame = C("Frame", { BackgroundColor3 = Theme.BackgroundColor, BorderColor3 = Theme.OutlineColor, BorderSizePixel = 1, Position = UDim2.new(0, 0, 0, 16), Size = UDim2.new(1, 0, 0, math.clamp(#c.Value * 18, 18, 150)), AutomaticSize = Enum.AutomaticSize.Y, Parent = holder })
	C("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Parent = frame })
	local hint = label(holder, "click item to move up", 10, Theme.OutlineColor)
	hint.Position = UDim2.new(0, 0, 0, 14)
	hint.Size = UDim2.new(1, 0, 0, 10)
	local rows = {}
	local function refresh()
		for _, r in rows do r:Destroy() end
		rows = {}
		for i, item in c.Value do
			local b = C("TextButton", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 17), Font = Theme.Font, TextSize = 12, TextColor3 = i == 1 and Theme.AccentColor or Theme.FontColor, Text = string.format("  %d. %s", i, tostring(item)), TextXAlignment = Enum.TextXAlignment.Left, Parent = frame })
			b.MouseButton1Click:Connect(function()
				if i > 1 then c.Value[i], c.Value[i-1] = c.Value[i-1], c.Value[i] refresh() c:_fire(c.Value) end
			end)
			rows[i] = b
		end
	end
	function c:Set(v, silent) if type(v) == "table" then self.Value = v end refresh() if not silent then self:_fire(self.Value) end end
	refresh()
	c._frame = holder
	c.Row = holder
	c:_bind(info)
	return c
end

-- ============ PAGE (mini action form) ============
function Section:AddPage(info)
	info = info or {}
	local c = Control.new(self, info, "Page")
	local holder = C("Frame", { BackgroundColor3 = Theme.BackgroundColor, BorderColor3 = Theme.OutlineColor, BorderSizePixel = 1, Size = UDim2.new(1, -8, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = self._items })
	C("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4), PaddingLeft = UDim.new(0, 5), PaddingRight = UDim.new(0, 5), Parent = holder })
	local t = label(holder, (info.Glyph or "") .. " " .. (info.Title or ""), 12, Theme.FontColor)
	t.Size = UDim2.new(1, -10, 0, 14)
	if info.Description then
		local d = label(holder, info.Description, 11, Color3.fromRGB(160, 160, 160))
		d.Position = UDim2.new(0, 0, 0, 16)
		d.Size = UDim2.new(1, -10, 0, 24)
		d.TextWrapped = true
	end
	local btn = C("TextButton", { Text = info.ActionText or "Apply", Font = Theme.Font, TextSize = 12, TextColor3 = Theme.FontColor, BackgroundColor3 = info.Variant == "danger" and Color3.fromRGB(80, 30, 30) or Theme.MainColor, BorderColor3 = Theme.OutlineColor, BorderSizePixel = 1, Position = UDim2.new(0, 0, 0, info.Description and 44 or 20), Size = UDim2.new(1, -10, 0, 18), AutoButtonColor = false, Enabled = info.ActionEnabled ~= false, Parent = holder })
	btn.MouseButton1Click:Connect(function()
		if info.Confirmation then
			local desc = typeof(info.Confirmation.Description) == "function" and info.Confirmation.Description() or info.Confirmation.Description or "Are you sure?"
			self.Window:_confirmDialog(info.Confirmation.Title or "Confirm", desc, info.Confirmation.ActionText or "Confirm", function()
				if info.OnAction then pcall(info.OnAction) end
			end)
			return
		end
		if info.OnAction then pcall(info.OnAction) end
	end)
	c._frame = holder
	c.Row = holder
	c._inner = holder
	function c:SetActionEnabled(v) btn.Enabled = v btn.TextTransparency = v and 0 or 0.5 end
	return c
end

-- ============ GENERIC STUBS ============
local function stubControl(section, info, type_)
	local c = Control.new(section, info or {}, type_)
	c._frame = C("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -8, 0, 16), Parent = section._items })
	local t = label(c._frame, (info and (info.Label or info.Title)) or type_, 12, Color3.fromRGB(150, 150, 150))
	t.Size = UDim2.new(1, 0, 1, 0)
	c.Row = c._frame
	return c
end
function Section:AddSkinChanger(info)
	local c = stubControl(self, info or {}, "SkinChanger")
	c._frame.Size = UDim2.new(1, -8, 0, 60)
	local t = label(c._frame, "Skin changer (requires cosmetics backend)", 11, Color3.fromRGB(150, 150, 150))
	t.Size = UDim2.new(1, 0, 0, 16)
	function c:SetState() end
	return c
end
function Section:AddMultiSection(info)
	info = info or {}
	local titles = info.Titles or {}
	local frame = C("Frame", { BackgroundColor3 = Theme.MainColor, BorderColor3 = Theme.OutlineColor, BorderSizePixel = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = self._items })
	local cols = C("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = frame })
	C("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 0), Parent = cols })
	local out = {}
	for i = 1, math.max(#titles, 2) do
		local col = C("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1 / math.max(#titles, 2), 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = cols })
		local header = C("Frame", { BackgroundColor3 = Theme.BackgroundColor, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 18), Parent = col })
		local ht = label(header, titles[i] or "", 11)
		ht.Position = UDim2.new(0, 5, 0, 0)
		ht.Size = UDim2.new(1, -5, 1, 0)
		local items = C("Frame", { BackgroundTransparency = 1, Position = UDim2.new(0, 0, 0, 20), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = col })
		C("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 1), Parent = items })
		C("UIPadding", { PaddingBottom = UDim.new(0, 4), Parent = items })
		out[i] = setmetatable({ Window = self.Window, Tab = self.Tab, _items = items, _frame = frame, Container = col }, { __index = Section })
	end
	return out[1], out[2]
end
function Section:AddPromise(info) return stubControl(self, info, "Promise") end
function Section:AddVertex(info) return stubControl(self, info, "Vertex") end
function Section:AddTriangle(info) return stubControl(self, info, "Triangle") end
function Section:AddItem(info) return stubControl(self, info, "Item") end
function Section:AddBolt(info) return stubControl(self, info, "Bolt") end
function Section:AddEntry(info) return stubControl(self, info, "Entry") end
function Section:AddKeybindHudEntry(info) return stubControl(self, info, "KeybindHudEntry") end
function Section:AddCustom(info) return stubControl(self, info, "Custom") end

-- ============ SECTION ============
function Section:Resize() end
function Section:UpdateDependencyBoxes() end

local function newSection(tab, side, title)
	local col = (side == "right") and tab._rightCol or tab._leftCol
	if side == "full" then col = tab._leftCol end
	local s = setmetatable({ Window = tab.Window, Tab = tab }, Section)
	local frame = C("Frame", { BackgroundColor3 = Theme.MainColor, BorderColor3 = Theme.OutlineColor, BorderSizePixel = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = col })
	local header = C("Frame", { BackgroundColor3 = Theme.BackgroundColor, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 20), Parent = frame })
	local ht = label(header, title or "", 12)
	ht.Position = UDim2.new(0, 6, 0, 0)
	ht.Size = UDim2.new(1, -6, 1, 0)
	local items = C("Frame", { BackgroundTransparency = 1, Position = UDim2.new(0, 0, 0, 22), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = frame })
	C("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 1), Parent = items })
	C("UIPadding", { PaddingBottom = UDim.new(0, 4), Parent = items })
	s._frame = frame
	s._items = items
	s.Container = frame
	frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() end)
	return s
end

-- ============ TAB ============
function Tab:AddSection(info)
	info = info or {}
	return newSection(self, info.Side or "left", info.Title)
end
function Tab:AddTab(info)
	return self.Window:_newSubTab(self, info or {})
end
function Tab:AddPage(info)
	return self.Window:_newSubTab(self, info or {})
end
function Tab:Show()
	for _, t in self.Window._tabs do t:_hide() end
	self._page.Visible = true
	if self._subBar then self._subBar.Visible = true end
	if self._subTabs and #self._subTabs > 0 and not self._activeSub then
		self._subTabs[1]:Select()
	end
end
function Tab:_hide()
	self._page.Visible = false
	if self._subBar then self._subBar.Visible = false end
end

-- ============ WINDOW ============
function Menu.new(opts)
	opts = opts or {}
	local self = setmetatable({
		Title = opts.Title or "unnamed",
		Icon = opts.Icon,
		Keybind = Enum.KeyCode.RightShift,
		Visible = false,
		_config = opts.Config,
		_persistence = opts.Persistence,
		_state = opts.State,
		_stateData = opts.StateData or {},
		_onUnload = opts.OnUnload,
		_tabs = {},
		_trove = {},
		_openPopups = {},
		_keybindEntries = {},
		Signals = {},
		VisibilityChanged = Signal.new(),
		_overlays = { SetBeforeOpen = function() end },
		_capturing = false,
	}, Menu)
	if self._stateData and type(self._stateData.Keybind) == "string" then
		pcall(function() self.Keybind = Enum.KeyCode[self._stateData.Keybind] end)
	end
	if self._stateData and type(self._stateData.Position) == "table" then
		self._pendingPos = self._stateData.Position
	end
	if self._stateData and type(self._stateData.Size) == "table" then
		self._pendingSize = self._stateData.Size
	end

	local gui = C("ScreenGui", { Name = "ueui_" .. math.random(1e6, 1e7), ResetOnSpawn = false, DisplayOrder = 100, IgnoreGuiInset = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	pcall(protectgui, gui)
	gui.Parent = guiParent()
	self._gui = gui

	local popLayer = C("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 0), ZIndex = 90, Parent = gui })
	self._popLayer = popLayer

	-- watermark
	local wm = C("Frame", { BackgroundColor3 = Theme.MainColor, BorderColor3 = Theme.OutlineColor, BorderSizePixel = 1, Position = UDim2.new(0, 8, 0, 8), Size = UDim2.new(0, 10, 0, 18), AutomaticSize = Enum.AutomaticSize.X, Parent = gui })
	C("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), Parent = wm })
	local wmText = label(wm, self.Title, 12)
	wmText.Size = UDim2.new(0, 0, 1, 0)
	wmText.AutomaticSize = Enum.AutomaticSize.X
	self._watermark = wm
	self._watermarkText = wmText
	self._watermarkEnabled = true

	-- main frame
	local W, H = 720, 480
	if self._pendingSize then W, H = self._pendingSize[1] or W, self._pendingSize[2] or H end
	local pos = self._pendingPos and UDim2.fromOffset(self._pendingPos[1], self._pendingPos[2]) or UDim2.new(0.5, -W / 2, 0.5, -H / 2)
	local main = C("Frame", { BackgroundColor3 = Theme.BackgroundColor, BorderColor3 = Theme.OutlineColor, BorderSizePixel = 1, Position = pos, Size = UDim2.new(0, W, 0, H), Visible = false, ClipsDescendants = true, Parent = gui })
	self._main = main
	main:GetPropertyChangedSignal("Position"):Connect(function()
		if self._stateData then
			self._stateData.Position = { main.AbsolutePosition.X, main.AbsolutePosition.Y }
		end
	end)

	-- title bar
	local titleBar = C("Frame", { BackgroundColor3 = Theme.MainColor, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 26), Parent = main })
	local titleTxt = label(titleBar, " " .. self.Title, 13, Theme.FontColor)
	titleTxt.Size = UDim2.new(1, 0, 1, 0)
	local tunderline = C("Frame", { BackgroundColor3 = Theme.OutlineColor, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 1), Position = UDim2.new(0, 0, 1, -1), Parent = titleBar })
	makeDraggable(titleBar, main)

	-- tab bar (UE-style text tabs)
	local tabBar = C("Frame", { BackgroundColor3 = Theme.BackgroundColor, BorderSizePixel = 0, Position = UDim2.new(0, 0, 0, 27), Size = UDim2.new(1, 0, 0, 24), Parent = main })
	local tabLayout = C("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 0), Parent = tabBar })
	C("UIPadding", { PaddingLeft = UDim.new(0, 6), Parent = tabBar })
	local tabUnderline = C("Frame", { BackgroundColor3 = Theme.OutlineColor, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 1), Position = UDim2.new(0, 0, 1, 0), Parent = tabBar })
	self._tabBar = tabBar

	-- content area (two columns)
	local content = C("Frame", { BackgroundTransparency = 1, Position = UDim2.new(0, 0, 0, 52), Size = UDim2.new(1, 0, 1, -52), Parent = main })
	self._content = content

	-- notification holder
	local notif = C("Frame", { BackgroundTransparency = 1, Position = UDim2.new(0, 8, 0, 30), Size = UDim2.new(0, 260, 1, -40), Parent = gui })
	C("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4), VerticalAlignment = Enum.VerticalAlignment.Top, Parent = notif })
	self._notif = notif

	-- keybind list (bottom-left)
	local kblist = C("Frame", { BackgroundColor3 = Theme.MainColor, BorderColor3 = Theme.OutlineColor, BorderSizePixel = 1, Position = UDim2.new(0, 8, 1, -120), Size = UDim2.new(0, 170, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Visible = false, Parent = gui })
	C("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4), PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), Parent = kblist })
	C("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2), Parent = kblist })
	self._keybindList = kblist
	self._keybindListEnabled = false

	-- menu toggle input
	table.insert(self._trove, UserInputService.InputBegan:Connect(function(input, gpe)
		if gpe then return end
		if self:ShouldBlockKeybindCapture(input) then return end
		local it = input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode or input.UserInputType
		if it == self.Keybind then self:SetVisible(not self.Visible) end
	end))
	table.insert(self._trove, UserInputService.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			for _, p in self._openPopups do if p.Destroy then pcall(function() p:Destroy() end) end end
			table.clear(self._openPopups)
		end
	end))

	return self
end

function Menu:View() return self end
function Menu:GetStateData() return self._stateData end
function Menu:GetOverlayLayer() return self._popLayer end
function Menu:CaptureKey(callback)
	self._capturing = true
	local conn
	conn = UserInputService.InputBegan:Connect(function(input)
		conn:Disconnect()
		self._capturing = false
		local k = input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode or input.UserInputType
		pcall(callback, k ~= Enum.KeyCode.Escape and k or nil)
	end)
end
function Menu:AttachTooltip() end
function Menu:RegisterSearchSection() end
function Menu:AddKeybindHudEntry()
	local entry = label(self._keybindList, "", 11)
	entry.Size = UDim2.new(1, 0, 0, 14)
	return {
		SetText = function(_, t) entry.Text = tostring(t) end,
		SetVisible = function(_, v) entry.Visible = v end,
		Destroy = function() entry:Destroy() end,
	}
end
function Menu:SaveState()
	pcall(function() if self._state then self._state:Save(self._stateData) end end)
end
function Menu:_attemptSave()
	local sd = self._stateData
	if sd and sd.AutoSave and sd.AutoSaveConfigName ~= nil and self._config then
		pcall(function() self._config:SaveToFile(sd.AutoSaveConfigName) end)
	end
end
function Menu:ShouldBlockKeybindCapture() return false end
function Menu:IsKeybindListEnabled() return self._keybindListEnabled end
function Menu:SetKeybindListEnabled(v)
	self._keybindListEnabled = v
	self._keybindList.Visible = v
end
function Menu:_refreshKeybindList()
	for _, e in self._keybindEntries do if e and e.Destroy then e:Destroy() end end
	self._keybindEntries = {}
end
function Menu:IsWatermarkEnabled() return self._watermarkEnabled end
function Menu:SetWatermarkEnabled(v)
	self._watermarkEnabled = v
	self._watermark.Visible = v
end
function Menu:SetWatermarkUsername(name)
	self._watermarkText.Text = string.format("%s | %s", self.Title, tostring(name))
end
function Menu:SetMenuPillHidden() end
function Menu:EnterMobileButtonDragMode() end
function Menu:RegisterMobileButton() return nil end
function Menu:Notify(payload, duration)
	local holder = C("Frame", { BackgroundColor3 = Theme.MainColor, BorderColor3 = Theme.OutlineColor, BorderSizePixel = 1, AutomaticSize = Enum.AutomaticSize.XY, Parent = self._notif })
	C("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4), PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), Parent = holder })
	local items = typeof(payload) == "table" and payload or { { Text = tostring(payload) } }
	local y = 0
	for _, part in items do
		local t = label(holder, part.Text or "", 12, part.Color)
		t.Position = UDim2.new(0, 0, 0, y)
		y = y + 14
	end
	task.delay(duration or 4, function() pcall(function() holder:Destroy() end) end)
end
function Menu:_confirmDialog(title, desc, actionText, onConfirm)
	local frame = C("Frame", { BackgroundColor3 = Theme.MainColor, BorderColor3 = Theme.OutlineColor, BorderSizePixel = 1, Size = UDim2.new(0, 220, 0, 90), Position = UDim2.new(0.5, -110, 0.5, -45), ZIndex = 200, Parent = self._gui })
	local t = label(frame, title, 13, Theme.AccentColor)
	t.Size = UDim2.new(1, -12, 0, 16)
	t.Position = UDim2.new(0, 6, 0, 4)
	local d = label(frame, desc, 11)
	d.Size = UDim2.new(1, -12, 0, 30)
	d.Position = UDim2.new(0, 6, 0, 22)
	d.TextWrapped = true
	local yes = C("TextButton", { Text = actionText, Font = Theme.Font, TextSize = 12, TextColor3 = Theme.FontColor, BackgroundColor3 = Theme.BackgroundColor, BorderColor3 = Theme.OutlineColor, BorderSizePixel = 1, Position = UDim2.new(0, 6, 1, -24), Size = UDim2.new(0.5, -9, 0, 18), ZIndex = 201, Parent = frame })
	local no = C("TextButton", { Text = "Cancel", Font = Theme.Font, TextSize = 12, TextColor3 = Theme.FontColor, BackgroundColor3 = Theme.BackgroundColor, BorderColor3 = Theme.OutlineColor, BorderSizePixel = 1, Position = UDim2.new(0.5, 3, 1, -24), Size = UDim2.new(0.5, -9, 0, 18), ZIndex = 201, Parent = frame })
	yes.MouseButton1Click:Connect(function() frame:Destroy() pcall(onConfirm) end)
	no.MouseButton1Click:Connect(function() frame:Destroy() end)
end

function Menu:_newSubTab(parentTab, info)
	local sub = setmetatable({ Window = self, _parentTab = parentTab }, { __index = Tab })
	if not parentTab._subBar then
		local sb = C("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 20), Parent = parentTab._page })
		C("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder, Parent = sb })
		parentTab._subBar = sb
	end
	local btn = C("TextButton", { Text = info.Label or info.Title or "tab", Font = Theme.Font, TextSize = 12, TextColor3 = Theme.FontColor, BackgroundTransparency = 1, Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, Parent = parentTab._subBar })
	C("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), Parent = btn })
	local page = C("Frame", { BackgroundTransparency = 1, Position = UDim2.new(0, 0, 0, 22), Size = UDim2.new(1, 0, 1, -22), Visible = false, Parent = parentTab._page })
	local left = C("ScrollingFrame", { BackgroundTransparency = 1, Position = UDim2.new(0, 4, 0, 0), Size = UDim2.new(0.5, -7, 1, -4), ScrollBarThickness = 3, ScrollBarImageColor3 = Theme.OutlineColor, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, BorderSizePixel = 0, Parent = page })
	local right = C("ScrollingFrame", { BackgroundTransparency = 1, Position = UDim2.new(0.5, 3, 0, 0), Size = UDim2.new(0.5, -7, 1, -4), ScrollBarThickness = 3, ScrollBarImageColor3 = Theme.OutlineColor, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, BorderSizePixel = 0, Parent = page })
	C("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4), Parent = left })
	C("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4), Parent = right })
	sub._page = page
	sub._leftCol = left
	sub._rightCol = right
	sub._button = btn
	parentTab._subTabs = parentTab._subTabs or {}
	parentTab._subTabs[#parentTab._subTabs+1] = sub
	function sub:Select()
		for _, s2 in parentTab._subTabs do
			s2._page.Visible = false
			s2._button.TextColor3 = Theme.FontColor
		end
		page.Visible = true
		btn.TextColor3 = Theme.AccentColor
		parentTab._activeSub = sub
	end
	btn.MouseButton1Click:Connect(function() sub:Select() end)
	if #parentTab._subTabs == 1 then sub:Select() end
	return sub
end

function Menu:AddTab(info)
	info = info or {}
	local tab = setmetatable({ Window = self, Label = info.Label or "tab" }, Tab)
	local btn = C("TextButton", { Text = info.Label or "tab", Font = Theme.Font, TextSize = 13, TextColor3 = Theme.FontColor, BackgroundTransparency = 1, Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, Parent = self._tabBar })
	C("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), Parent = btn })
	local sel = C("Frame", { BackgroundColor3 = Theme.AccentColor, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 2), Position = UDim2.new(0, 0, 1, -1), Visible = false, Parent = btn })

	local page = C("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 0), Visible = false, Parent = self._content })
	local left = C("ScrollingFrame", { BackgroundTransparency = 1, Position = UDim2.new(0, 4, 0, 0), Size = UDim2.new(0.5, -7, 1, -4), ScrollBarThickness = 3, ScrollBarImageColor3 = Theme.OutlineColor, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, BorderSizePixel = 0, Parent = page })
	local right = C("ScrollingFrame", { BackgroundTransparency = 1, Position = UDim2.new(0.5, 3, 0, 0), Size = UDim2.new(0.5, -7, 1, -4), ScrollBarThickness = 3, ScrollBarImageColor3 = Theme.OutlineColor, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, BorderSizePixel = 0, Parent = page })
	C("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4), Parent = left })
	C("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4), Parent = right })
	tab._page = page
	tab._leftCol = left
	tab._rightCol = right
	tab._button = btn
	tab._selIndicator = sel
	self._tabs[#self._tabs+1] = tab

	local function select()
		for _, t2 in self._tabs do
			t2._page.Visible = false
			t2._selIndicator.Visible = false
			t2._button.TextColor3 = Theme.FontColor
			if t2._subBar then t2._subBar.Visible = false end
			if t2._subTabs then for _, s2 in t2._subTabs do s2._page.Visible = false end end
		end
		page.Visible = true
		sel.Visible = true
		btn.TextColor3 = Theme.AccentColor
		if tab._subBar then tab._subBar.Visible = true end
		if tab._subTabs and #tab._subTabs > 0 then tab._subTabs[1]:Select() end
	end
	btn.MouseButton1Click:Connect(select)
	if #self._tabs == 1 then select() end
	return tab
end

function Menu:SetVisible(v, instant)
	self.Visible = v
	self._main.Visible = v
	self.VisibilityChanged:Fire(v)
end

function Menu:AddSettingsTab()
	local self2 = self
	local stateData = self._stateData
	local settings = self:AddTab({ Label = "settings" })

	local menuSec = settings:AddSection({ Title = "Menu", Side = "left" })
	local kb = menuSec:AddKeybind({ Label = "Menu", Modes = { "Toggle", "Hold" }, InKeybindList = true, ListLabel = "Menu" })
	kb:SetFeatureEnabled(true)
	kb:SetShowInList(stateData == nil or stateData.MenuKeybindInList ~= false, true)
	kb:Set({ Key = self.Keybind, Mode = "Toggle" }, true)
	kb.ShowInListChanged:Connect(function(v)
		if stateData ~= nil then stateData.MenuKeybindInList = v self2:SaveState() end
	end)
	kb:OnChanged(function(v)
		local key = v.Key
		if typeof(key) ~= "EnumItem" then return end
		self2.Keybind = key
		if stateData ~= nil then stateData.Keybind = key.Name self2:SaveState() end
	end)
	menuSec:AddToggle({ Label = "Show Keybinds", Default = self:IsKeybindListEnabled(), OnChanged = function(v) self2:SetKeybindListEnabled(v) end })
	menuSec:AddToggle({ Label = "Show Watermark", Default = self:IsWatermarkEnabled(), OnChanged = function(v) self2:SetWatermarkEnabled(v) end })

	local profilesSec = settings:AddSection({ Title = "Whole-Menu Profiles", Side = "right" })
	local nameBox = profilesSec:AddTextBox({ Label = "Config Name" })
	local listbox = profilesSec:AddList({ Label = "Configs", Options = {}, Height = 120, Search = true })
	local function listConfigs()
		local out = {}
		local ok, files = pcall(function()
			local dir = "kiciahook/rivals_v3/configs"
			if isfolder and listfiles and isfolder(dir) then return listfiles(dir) end
			return {}
		end)
		if ok then
			for _, f in files or {} do
				local n = tostring(f):match("([^/\\]+)%.json$") or tostring(f):match("([^/\\]+)$")
				if n then out[#out+1] = n end
			end
		end
		return out
	end
	listbox:SetOptions(listConfigs())
	profilesSec:AddButton({ Label = "Refresh List", OnClick = function() listbox:SetOptions(listConfigs()) end })
	profilesSec:AddButton({ Label = "Load Selected Config", OnClick = function()
		local v = listbox.Value
		if v == nil then return end
		pcall(function()
			local r = self2._config:LoadFromFile(v)
			if r and r.Ok == false then self2:Notify({ { Text = "Load failed" } }) end
		end)
	end })
	profilesSec:AddButton({ Label = "Save To Selected / New", OnClick = function()
		local name = nameBox.Value ~= "" and nameBox.Value or listbox.Value
		if name == nil or name == "" then return end
		pcall(function() self2._config:SaveToFile(name) end)
		listbox:SetOptions(listConfigs())
	end })
	profilesSec:AddButton({ Label = "Delete Selected Config", Confirm = true, OnClick = function()
		local v = listbox.Value
		if v == nil then return end
		pcall(function()
			delfile("kiciahook/rivals_v3/configs/" .. v .. ".json")
		end)
		listbox:SetOptions(listConfigs())
	end })

	local themeSec = settings:AddSection({ Title = "Theme", Side = "right" })
	for _, entry in { { "Accent", "AccentColor" }, { "Main", "MainColor" }, { "Background", "BackgroundColor" }, { "Outline", "OutlineColor" } } do
		local lbl, key = entry[1], entry[2]
		local row = C("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -8, 0, 18), Parent = themeSec._items })
		local t = label(row, lbl, 13)
		t.Size = UDim2.new(1, -24, 1, 0)
		local sw = C("TextButton", { Text = "", Size = UDim2.new(0, 14, 0, 14), Position = UDim2.new(1, -14, 0.5, -7), BorderSizePixel = 1, BorderColor3 = Theme.OutlineColor, BackgroundColor3 = Theme[key], AutoButtonColor = false, Parent = row })
		sw.MouseButton1Click:Connect(function()
			local fake = { Value = { Rgb = Theme[key], Alpha = 1, Stops = {} }, Display = function() sw.BackgroundColor3 = Theme[key] end, _fire = function(_, v) Theme[key] = v.Rgb Theme.AccentColorDark = GetDarkerColor(Theme.AccentColor) sw.BackgroundColor3 = v.Rgb end, _alpha = false }
			Section._colorPickerWindow(themeSec, sw, fake)
		end)
	end

	local unloadSec = settings:AddSection({ Title = "Danger", Side = "right" })
	unloadSec:AddButton({ Label = "Unload", Confirm = true, OnClick = function()
		if self._onUnload then pcall(self._onUnload) end
		self:Destroy()
	end })

	return settings
end

function Menu:Unload()
	if self._onUnload then pcall(self._onUnload) end
	self:Destroy()
end
function Menu:Destroy()
	for _, conn in self._trove do
		if conn and conn.Disconnect then pcall(function() conn:Disconnect() end) end
	end
	if self._gui then pcall(function() self._gui:Destroy() end) end
end

-- expose pieces the tails/kicia may reference
UEUI.Menu = Menu
UEUI.Tab = Tab
UEUI.Section = Section
UEUI.ForceMobileLayout = function() end
UEUI.WantsMobileButtons = function() return false end
UEUI.IsMobile = function() return false end

getgenv = getgenv or function() return _G end
pcall(function() getgenv().NYX_UEUI = UEUI end)
shared.NYX_UEUI = UEUI

return UEUI
