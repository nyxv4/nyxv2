--[=[ NYX ui — custom menu library. dark theme, top tab bar, two-column sections.
     pure Instance.new, no asset dependencies. ]=]
local NYX = ...

local Players = game:GetService('Players')
local UIS = game:GetService('UserInputService')
local TweenService = game:GetService('TweenService')
local RunService = game:GetService('RunService')

local UI = {}

local THEME = {
	Bg = Color3.fromRGB(16, 16, 20),
	Panel = Color3.fromRGB(22, 22, 28),
	Section = Color3.fromRGB(26, 26, 34),
	Header = Color3.fromRGB(30, 30, 40),
	Stroke = Color3.fromRGB(45, 45, 58),
	Text = Color3.fromRGB(205, 205, 215),
	TextDim = Color3.fromRGB(130, 130, 145),
	Accent = Color3.fromRGB(90, 145, 255),
	AccentDim = Color3.fromRGB(60, 95, 170),
	Good = Color3.fromRGB(90, 200, 120),
}

local FONT = Enum.Font.Code
local FONT_BOLD = Enum.Font.Code

local function create(class, props, parent)
	local inst = Instance.new(class)
	for k, v in props do
		if k ~= 'Parent' then
			local ok = pcall(function() inst[k] = v end)
			if not ok then end
		end
	end
	inst.Parent = parent
	return inst
end

local function tween(obj, info, props)
	TweenService:Create(obj, info, props):Play()
end

local guiParent
pcall(function()
	if type(gethui) == 'function' then guiParent = gethui() end
end)
if not guiParent then
	pcall(function() guiParent = game:GetService('CoreGui') end)
end
if not guiParent then
	guiParent = Players.LocalPlayer and Players.LocalPlayer:FindFirstChildOfClass('PlayerGui')
end

UI.ScreenGui = create('ScreenGui', {
	Name = 'NYX_UI',
	ResetOnSpawn = false,
	DisplayOrder = 999,
	IgnoreGuiInset = true,
}, guiParent)

-- notifications
local notifHolder = create('Frame', {
	Name = 'Notifs',
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -16, 1, -16),
	Size = UDim2.new(0, 260, 1, -32),
}, UI.ScreenGui)
create('UIListLayout', {
	VerticalAlignment = Enum.VerticalAlignment.Bottom,
	Padding = UDim.new(0, 6),
}, notifHolder)

function UI:Notify(text, duration)
	duration = duration or 3
	local card = create('Frame', {
		BackgroundColor3 = THEME.Panel,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 34),
		BackgroundTransparency = 0.05,
	}, notifHolder)
	create('UICorner', {CornerRadius = UDim.new(0, 5)}, card)
	create('UIStroke', {Color = THEME.Stroke, Thickness = 1}, card)
	create('Frame', {
		BackgroundColor3 = THEME.Accent,
		BorderSizePixel = 0,
		Size = UDim2.new(0, 3, 1, 0),
	}, card)
	create('TextLabel', {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 10, 0, 0),
		Size = UDim2.new(1, -14, 1, 0),
		Text = tostring(text),
		TextColor3 = THEME.Text,
		TextSize = 12,
		Font = FONT,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, card)
	card.Position = UDim2.new(1, 40, 0, 0)
	tween(card, TweenInfo.new(0.25, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {Position = UDim2.new(0, 0, 0, 0)})
	task.delay(duration, function()
		tween(card, TweenInfo.new(0.25, Enum.EasingStyle.Quart, Enum.EasingDirection.In), {Position = UDim2.new(1, 40, 0, 0), BackgroundTransparency = 1})
		task.wait(0.3)
		pcall(function() card:Destroy() end)
	end)
end

function UI:Window(opts)
	opts = opts or {}
	local win = {Tabs = {}, ActiveTab = nil}

	local main = create('Frame', {
		Name = 'NYXWindow',
		BackgroundColor3 = THEME.Bg,
		BorderSizePixel = 0,
		Position = UDim2.new(0.5, -310, 0.5, -215),
		Size = UDim2.new(0, 620, 0, 430),
		Active = true,
	}, self.ScreenGui)
	create('UICorner', {CornerRadius = UDim.new(0, 7)}, main)
	create('UIStroke', {Color = THEME.Stroke, Thickness = 1}, main)
	win.Frame = main

	-- title bar
	local titlebar = create('Frame', {
		BackgroundColor3 = THEME.Header,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 34),
	}, main)
	create('UICorner', {CornerRadius = UDim.new(0, 7)}, titlebar)
	create('Frame', {
		BackgroundColor3 = THEME.Header,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 0, 1, -8),
		Size = UDim2.new(1, 0, 0, 8),
	}, titlebar)
	create('TextLabel', {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 12, 0, 0),
		Size = UDim2.new(0, 400, 1, 0),
		Text = opts.Title or 'NYX',
		TextColor3 = THEME.Text,
		TextSize = 13,
		Font = FONT_BOLD,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, titlebar)
	if opts.Subtitle then
		create('TextLabel', {
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 12, 0, 14),
			Size = UDim2.new(0, 400, 0, 18),
			Text = opts.Subtitle,
			TextColor3 = THEME.Accent,
			TextSize = 11,
			Font = FONT,
			TextXAlignment = Enum.TextXAlignment.Left,
		}, titlebar)
	end

	local closeBtn = create('TextButton', {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.new(0, 22, 0, 22),
		Text = 'x',
		TextColor3 = THEME.TextDim,
		TextSize = 14,
		Font = FONT,
	}, titlebar)
	closeBtn.MouseButton1Click:Connect(function()
		main.Visible = false
	end)

	-- drag
	do
		local dragging, dragStart, startPos
		titlebar.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 then
				dragging = true
				dragStart = input.Position
				startPos = main.Position
			end
		end)
		UIS.InputChanged:Connect(function(input)
			if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
				local d = input.Position - dragStart
				main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
			end
		end)
		UIS.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 then dragging = false end
		end)
	end

	-- tab bar (top, under title)
	local tabBar = create('Frame', {
		BackgroundColor3 = THEME.Panel,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 0, 0, 34),
		Size = UDim2.new(1, 0, 0, 32),
	}, main)
	create('Frame', {
		BackgroundColor3 = THEME.Stroke,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 0, 1, -1),
		Size = UDim2.new(1, 0, 0, 1),
	}, tabBar)
	local tabLayout = create('UIListLayout', {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 2),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, tabBar)
	create('UIPadding', {PaddingLeft = UDim.new(0, 8), PaddingTop = UDim.new(0, 4)}, tabBar)

	local content = create('Frame', {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 0, 0, 66),
		Size = UDim2.new(1, 0, 1, -66),
	}, main)

	function win:Tab(name)
		local tab = {Sections = {}}
		local btn = create('TextButton', {
			BackgroundColor3 = THEME.Section,
			BorderSizePixel = 0,
			Size = UDim2.new(0, 90, 0, 24),
			Text = name,
			TextColor3 = THEME.TextDim,
			TextSize = 12,
			Font = FONT,
			AutoButtonColor = false,
		}, tabBar)
		create('UICorner', {CornerRadius = UDim.new(0, 5)}, btn)
		local underline = create('Frame', {
			BackgroundColor3 = THEME.Accent,
			BorderSizePixel = 0,
			Position = UDim2.new(0, 6, 1, -2),
			Size = UDim2.new(1, -12, 0, 2),
			Visible = false,
		}, btn)

		local page = create('Frame', {
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 1, 0),
			Visible = false,
		}, content)
		local leftCol = create('ScrollingFrame', {
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 10, 0, 8),
			Size = UDim2.new(0.5, -15, 1, -16),
			ScrollBarThickness = 2,
			ScrollBarImageColor3 = THEME.Accent,
			CanvasSize = UDim2.new(0, 0, 0, 0),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
		}, page)
		local rightCol = create('ScrollingFrame', {
			BackgroundTransparency = 1,
			Position = UDim2.new(0.5, 5, 0, 8),
			Size = UDim2.new(0.5, -15, 1, -16),
			ScrollBarThickness = 2,
			ScrollBarImageColor3 = THEME.Accent,
			CanvasSize = UDim2.new(0, 0, 0, 0),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
		}, page)
		create('UIListLayout', {Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder}, leftCol)
		create('UIListLayout', {Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder}, rightCol)

		btn.MouseButton1Click:Connect(function()
			for _, t in self.Tabs do
				t.Page.Visible = false
				t.Underline.Visible = false
				t.Button.TextColor3 = THEME.TextDim
			end
			page.Visible = true
			underline.Visible = true
			btn.TextColor3 = THEME.Text
			self.ActiveTab = tab
		end)

		tab.Page = page
		tab.Button = btn
		tab.Underline = underline
		tab._col = 0

		function tab:Section(name)
			self._col = self._col + 1
			local parent = (self._col % 2 == 1) and leftCol or rightCol
			local sec = create('Frame', {
				BackgroundColor3 = THEME.Section,
				BorderSizePixel = 0,
				Size = UDim2.new(1, 0, 0, 30),
				AutomaticSize = Enum.AutomaticSize.Y,
			}, parent)
			create('UICorner', {CornerRadius = UDim.new(0, 6)}, sec)
			create('UIStroke', {Color = THEME.Stroke, Thickness = 1}, sec)
			local header = create('TextLabel', {
				BackgroundColor3 = THEME.Header,
				BorderSizePixel = 0,
				Size = UDim2.new(1, 0, 0, 24),
				Text = '  '..name,
				TextColor3 = THEME.TextDim,
				TextSize = 12,
				Font = FONT,
				TextXAlignment = Enum.TextXAlignment.Left,
			}, sec)
			create('UICorner', {CornerRadius = UDim.new(0, 6)}, header)
			create('Frame', {
				BackgroundColor3 = THEME.Header,
				BorderSizePixel = 0,
				Position = UDim2.new(0, 0, 1, -6),
				Size = UDim2.new(1, 0, 0, 6),
			}, header)
			local body = create('Frame', {
				BackgroundTransparency = 1,
				Position = UDim2.new(0, 0, 0, 26),
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
			}, sec)
			create('UIListLayout', {Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder}, body)
			create('UIPadding', {PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8)}, body)

			local section = {}

			local function row(h)
				return create('Frame', {
					BackgroundTransparency = 1,
					Size = UDim2.new(1, 0, 0, h or 24),
				}, body)
			end

			function section:Toggle(o)
				o = o or {}
				local r = row(24)
				local box = create('Frame', {
					BackgroundColor3 = THEME.Header,
					BorderSizePixel = 0,
					Position = UDim2.new(0, 2, 0.5, -8),
					Size = UDim2.new(0, 16, 0, 16),
				}, r)
				create('UICorner', {CornerRadius = UDim.new(0, 3)}, box)
				create('UIStroke', {Color = THEME.Stroke, Thickness = 1}, box)
				local fill = create('Frame', {
					BackgroundColor3 = THEME.Accent,
					BorderSizePixel = 0,
					Position = UDim2.new(0, 2, 0, 2),
					Size = UDim2.new(1, -4, 1, -4),
					Visible = false,
				}, box)
				create('UICorner', {CornerRadius = UDim.new(0, 2)}, fill)
				create('TextLabel', {
					BackgroundTransparency = 1,
					Position = UDim2.new(0, 26, 0, 0),
					Size = UDim2.new(1, -26, 1, 0),
					Text = o.Name or 'toggle',
					TextColor3 = THEME.Text,
					TextSize = 12,
					Font = FONT,
					TextXAlignment = Enum.TextXAlignment.Left,
				}, r)
				local state = o.Default or false
				if o.Flag then NYX.Flags[o.Flag] = state end
				local function set(v)
					state = v
					fill.Visible = v
					if o.Flag then NYX.Flags[o.Flag] = v end
					if o.Callback then o.Callback(v) end
				end
				local btn = create('TextButton', {
					BackgroundTransparency = 1,
					Size = UDim2.new(1, 0, 1, 0),
					Text = '',
				}, r)
				btn.MouseButton1Click:Connect(function() set(not state) end)
				set(state)
				return {Set = set}
			end

			function section:Slider(o)
				o = o or {}
				local r = row(38)
				local lbl = create('TextLabel', {
					BackgroundTransparency = 1,
					Size = UDim2.new(1, 0, 0, 16),
					Text = (o.Name or 'slider')..': '..tostring(o.Default or o.Min or 0)..(o.Suffix or ''),
					TextColor3 = THEME.TextDim,
					TextSize = 12,
					Font = FONT,
					TextXAlignment = Enum.TextXAlignment.Left,
				}, r)
				local bar = create('Frame', {
					BackgroundColor3 = THEME.Header,
					BorderSizePixel = 0,
					Position = UDim2.new(0, 0, 0, 20),
					Size = UDim2.new(1, 0, 0, 8),
				}, r)
				create('UICorner', {CornerRadius = UDim.new(0, 4)}, bar)
				local fillbar = create('Frame', {
					BackgroundColor3 = THEME.Accent,
					BorderSizePixel = 0,
					Size = UDim2.new(0, 0, 1, 0),
				}, bar)
				create('UICorner', {CornerRadius = UDim.new(0, 4)}, fillbar)
				local min, max = o.Min or 0, o.Max or 100
				local val = o.Default or min
				local function set(v)
					val = math.clamp(v, min, max)
					local pct = (val - min) / math.max(max - min, 0.0001)
					fillbar.Size = UDim2.new(pct, 0, 1, 0)
					lbl.Text = (o.Name or 'slider')..': '..(o.Format and string.format(o.Format, val) or (math.floor(val * 100 + 0.5) / 100))..(o.Suffix or '')
					if o.Flag then NYX.Flags[o.Flag] = val end
					if o.Callback then o.Callback(val) end
				end
				local sliding = false
				bar.InputBegan:Connect(function(input)
					if input.UserInputType == Enum.UserInputType.MouseButton1 then
						sliding = true
						set(min + (input.Position.X - bar.AbsolutePosition.X) / bar.AbsoluteSize.X * (max - min))
					end
				end)
				UIS.InputChanged:Connect(function(input)
					if sliding and input.UserInputType == Enum.UserInputType.MouseMovement then
						set(min + (input.Position.X - bar.AbsolutePosition.X) / bar.AbsoluteSize.X * (max - min))
					end
				end)
				UIS.InputEnded:Connect(function(input)
					if input.UserInputType == Enum.UserInputType.MouseButton1 then sliding = false end
				end)
				set(val)
				return {Set = set}
			end

			function section:Dropdown(o)
				o = o or {}
				local r = row(24)
				create('TextLabel', {
					BackgroundTransparency = 1,
					Size = UDim2.new(0.5, 0, 1, 0),
					Text = o.Name or 'dropdown',
					TextColor3 = THEME.Text,
					TextSize = 12,
					Font = FONT,
					TextXAlignment = Enum.TextXAlignment.Left,
				}, r)
				local btn = create('TextButton', {
					BackgroundColor3 = THEME.Header,
					BorderSizePixel = 0,
					Position = UDim2.new(0.5, 0, 0, 1),
					Size = UDim2.new(0.5, 0, 1, -4),
					Text = '',
					TextColor3 = THEME.Text,
					TextSize = 12,
					Font = FONT,
					AutoButtonColor = false,
				}, r)
				create('UICorner', {CornerRadius = UDim.new(0, 4)}, btn)
				create('UIStroke', {Color = THEME.Stroke, Thickness = 1}, btn)
				local options = o.Options or {}
				local val = o.Default or options[1]
				local listFrame
				local function set(v)
					val = v
					btn.Text = '  '..tostring(v)
					if o.Flag then NYX.Flags[o.Flag] = v end
					if o.Callback then o.Callback(v) end
				end
				btn.MouseButton1Click:Connect(function()
					if listFrame then listFrame:Destroy() listFrame = nil return end
					listFrame = create('Frame', {
						BackgroundColor3 = THEME.Panel,
						BorderSizePixel = 0,
						Position = UDim2.new(0.5, 0, 0, 28),
						Size = UDim2.new(0.5, 0, 0, #options * 20 + 4),
						ZIndex = 10,
					}, r)
					create('UICorner', {CornerRadius = UDim.new(0, 4)}, listFrame)
					create('UIStroke', {Color = THEME.Stroke, Thickness = 1}, listFrame)
					create('UIListLayout', {Padding = UDim.new(0, 1)}, listFrame)
					create('UIPadding', {PaddingTop = UDim.new(0, 2), PaddingLeft = UDim.new(0, 2), PaddingRight = UDim.new(0, 2)}, listFrame)
					for _, opt in options do
						local ob = create('TextButton', {
							BackgroundColor3 = opt == val and THEME.AccentDim or THEME.Header,
							BorderSizePixel = 0,
							Size = UDim2.new(1, 0, 0, 18),
							Text = '  '..tostring(opt),
							TextColor3 = THEME.Text,
							TextSize = 11,
							Font = FONT,
							TextXAlignment = Enum.TextXAlignment.Left,
							ZIndex = 11,
						}, listFrame)
						create('UICorner', {CornerRadius = UDim.new(0, 3)}, ob)
						ob.MouseButton1Click:Connect(function()
							set(opt)
							if listFrame then listFrame:Destroy() listFrame = nil end
						end)
					end
				end)
				set(val)
				return {Set = set}
			end

			function section:Keybind(o)
				o = o or {}
				local r = row(24)
				create('TextLabel', {
					BackgroundTransparency = 1,
					Size = UDim2.new(0.6, 0, 1, 0),
					Text = o.Name or 'keybind',
					TextColor3 = THEME.Text,
					TextSize = 12,
					Font = FONT,
					TextXAlignment = Enum.TextXAlignment.Left,
				}, r)
				local btn = create('TextButton', {
					BackgroundColor3 = THEME.Header,
					BorderSizePixel = 0,
					Position = UDim2.new(0.65, 0, 0, 1),
					Size = UDim2.new(0.35, 0, 1, -4),
					Text = '',
					TextColor3 = THEME.Accent,
					TextSize = 12,
					Font = FONT,
					AutoButtonColor = false,
				}, r)
				create('UICorner', {CornerRadius = UDim.new(0, 4)}, btn)
				create('UIStroke', {Color = THEME.Stroke, Thickness = 1}, btn)
				local binding = false
				local key = o.Default or Enum.KeyCode.E
				local function set(k)
					key = k
					btn.Text = '['..k.Name..']'
					if o.Flag then NYX.Flags[o.Flag] = k end
					if o.Callback then o.Callback(k) end
				end
				btn.MouseButton1Click:Connect(function()
					binding = true
					btn.Text = '[...]'
				end)
				UIS.InputBegan:Connect(function(input, gpe)
					if binding and input.UserInputType == Enum.UserInputType.Keyboard then
						binding = false
						set(input.KeyCode)
					end
				end)
				set(key)
				return {Set = set}
			end

			table.insert(self.Sections, section)
			return section
		end

		table.insert(self.Tabs, tab)
		if #self.Tabs == 1 then
			page.Visible = true
			underline.Visible = true
			btn.TextColor3 = THEME.Text
			self.ActiveTab = tab
		end
		return tab
	end

	-- toggle key
	UIS.InputBegan:Connect(function(input, gpe)
		if gpe then return end
		if input.KeyCode == Enum.KeyCode.RightShift or input.KeyCode == Enum.KeyCode.Insert then
			main.Visible = not main.Visible
		end
	end)

	self.Window = win
	return win
end

function UI:Unload()
	pcall(function() self.ScreenGui:Destroy() end)
end

NYX.UI = UI
return UI
