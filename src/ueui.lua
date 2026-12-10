-- NYX :: UE menu adapter
-- Implements kicia's W.Menu API surface on top of the vendored
-- UELinoriaLib (src/uelib.lua) so kicia's option builders render in the
-- real Unnamed Enhancements UI.

local Library = shared.NYX_UELIB
local ThemeManager = shared.NYX_UETHEME
local SaveManager = shared.NYX_UESAVE
if type(Library) ~= "table" then
	return nil
end

local seq = 0
local function nextIdx(prefix)
	seq = seq + 1
	return ("KH_%04d_%s"):format(seq, tostring(prefix or "o"))
end

local function newSignal()
	local s = { _h = {} }
	function s:Connect(f)
		local c = { _f = f, Connected = true }
		table.insert(self._h, c)
		function c:Disconnect() self.Connected = false end
		return c
	end
	function s:Fire(...)
		for _, c in ipairs(self._h) do
			if c.Connected then task.spawn(c._f, ...) end
		end
	end
	return s
end

local function noopObj()
	return setmetatable({ _noop = true }, { __index = function(t, k)
		if k == "Value" or k == "Enabled" or k == "Visible" then return nil end
		local f = function() return t end
		rawset(t, k, f)
		return f
	end })
end

-- ---------- config store plumbing (kicia ReactiveStoreAdapter) ----------

local function cfgGet(menu, path)
	if not menu._config or not path then return nil end
	local ok, v = pcall(function() return menu._config:Get(path) end)
	if ok then return v end
end

local function dvGet(menu, path, fb)
	local v = cfgGet(menu, path)
	if v == nil then return fb end
	return v
end

local function cfgSet(menu, path, v)
	if not menu._config or not path then return end
	pcall(function() return menu._config:Set(path, v) end)
end

local function cfgWatch(menu, path, fn)
	if not menu._config or not path then return end
	local ok, sig = pcall(function() return menu._config:Changed(path) end)
	if ok and sig and sig.Connect then
		pcall(function() sig:Connect(function(v) fn(v) end) end)
	end
end

-- encode: option -> cfg value ; decode: cfg value -> option:SetValue arg
local function bindOption(menu, opt, path, encode, decode)
	if not path then return end
	local busy = false
	local cur = cfgGet(menu, path)
	if cur ~= nil then
		busy = true
		pcall(function() opt:SetValue(decode(cur)) end)
		busy = false
	end
	pcall(function()
		opt:OnChanged(function()
			if busy then return end
			busy = true
			cfgSet(menu, path, encode(opt))
			busy = false
		end)
	end)
	cfgWatch(menu, path, function(v)
		if busy then return end
		busy = true
		pcall(function() opt:SetValue(decode(v)) end)
		busy = false
	end)
end

local function stepRounding(step)
	if not step or step >= 1 then return 0 end
	local r, s = 0, step
	while s < 1 and r < 8 do s = s * 10; r = r + 1 end
	return r
end

local function toColor3(v, fb)
	if typeof(v) == "Color3" then return v end
	if typeof(v) == "ColorSequence" then return v.Keypoints[1].Value end
	if type(v) == "table" then
		local r = v.Rgb or v
		if type(r) == "table" and r[1] then
			local f = r[1] > 1 and 1 or 255
			return Color3.fromRGB(r[1] * f, r[2] * f, r[3] * f)
		end
		if v.R then return Color3.new(v.R, v.G, v.B) end
	end
	return fb or Color3.fromRGB(162, 205, 255)
end

local function alphaOf(v)
	if type(v) == "table" then return v.Alpha end
end

local function fromColor3(c3, alpha)
	return {
		Rgb = { math.floor(c3.R * 255 + 0.5), math.floor(c3.G * 255 + 0.5), math.floor(c3.B * 255 + 0.5) },
		Alpha = alpha,
	}
end

local function toUDim2(v)
	if typeof(v) == "UDim2" then return v end
	if type(v) == "table" and v[1] then return UDim2.fromOffset(v[1], v[2] or 0) end
end

local function keyName(v)
	if typeof(v) == "EnumItem" then return v.Name end
	if type(v) == "table" and v.Key then return keyName(v.Key) end
	return tostring(v or "None")
end

local function mapMode(m)
	if m == "Tap" then return "Press" end
	return m or "Toggle"
end

-- resolve a kicia "Row" host to the underlying Linoria object.
-- adapter controls unwrap via ._lin first - their permissive __index
-- would otherwise fake an AddColorPicker and the real element never
-- gets reached
local function resolveRow(r)
	while type(r) == "table" do
		if r._lin then r = r._lin
		elseif r.AddColorPicker or r.AddKeyPicker then return r
		else r = r.Row
		end
	end
	return nil
end

-- ---------- control wrapper ----------

-- proxy that forwards real methods to the Linoria element and no-ops
-- the rest - kicia calls Row:SetTooltip / Popup:SetOpen etc on surfaces
-- Linoria doesn't implement
local function ctlProxy(menu, opt, extra)
	return setmetatable({ _menu = menu, _lin = opt, _noop = true }, { __index = function(t, k)
		if extra and extra[k] then return extra[k] end
		local v = opt[k]
		if v ~= nil then
			if type(v) == "function" then
				return function(_, ...) return v(opt, ...) end
			end
			return v
		end
		return function() return t end
	end })
end

local function wrapCtl(menu, opt)
	local c = {
		_menu = menu, _lin = opt, Visible = true,
		Row = ctlProxy(menu, opt),
		Popup = ctlProxy(menu, opt, {
			SetOpen = function(p, v)
				pcall(function()
					if v == false or v == nil then
						if opt.CloseDropdown then opt:CloseDropdown() end
					elseif opt.OpenDropdown then
						opt:OpenDropdown()
					end
				end)
				return p
			end,
		}),
	}
	function c:Set(v) pcall(function() opt:SetValue(v) end) return self end
	function c:SetValue(v) pcall(function() opt:SetValue(v) end) return self end
	function c:SetVisible(v)
		self.Visible = v
		pcall(function()
			local f = opt.Outer or opt.Container or opt.Holder
			if f then f.Visible = v end
		end)
		return self
	end
	function c:OnChanged(f)
		pcall(function() opt:OnChanged(function() f(opt.Value) end) end)
		return self
	end
	function c:OnClick(f)
		if opt.OnClick then pcall(function() opt:OnClick(f) end) end
		return self
	end
	function c:GetState()
		local ok, r = pcall(function() return opt:GetState() end)
		if ok then return r end
	end
	function c:SetLabel(t)
		pcall(function()
			if opt.SetLabel then opt:SetLabel(t) elseif opt.SetText then opt:SetText(t) end
		end)
		return self
	end
	function c:SetText(t) return self:SetLabel(t) end
	function c:SetOptions(vals)
		pcall(function() if opt.SetValues then opt:SetValues(vals) end end)
		return self
	end
	function c:AddButton(i)
		if opt.AddButton then
			return wrapCtl(self._menu, opt:AddButton({
				Text = i.Label or i.Text or "Button",
				Func = i.OnClick or i.Callback or function() end,
				DoubleClick = i.Confirm == true,
			}))
		end
		return noopObj()
	end
	function c:Destroy() end
	return setmetatable(c, { __index = function(t, k)
		if k == "Value" then return opt.Value end
		if k == "Mode" then return opt.Mode end
		if k == "Transparency" then return opt.Transparency end
		local f
		if type(k) == "string" and (k:sub(1, 1) == "_" or k:sub(1, 3) == "Get"
			or k:sub(1, 2) == "Is" or k:sub(1, 3) == "Has") then
			f = function() return nil end
		else
			f = function() return t end
		end
		rawset(t, k, f)
		return f
	end })
end

-- ---------- classes ----------

-- permissive fallback for methods kicia asks that the adapter doesn't
-- model: Set*/Add*/misc return self (chainable no-op), Get*/Is*/Has*/
-- underscored return nil so conditionals behave
local function permissiveIndex(primary, fallback)
	return function(self, k)
		local v = primary[k]
		if v == nil and fallback then v = fallback[k] end
		if v ~= nil then return v end
		-- underscored fields are data slots - a permissive object keeps
		-- obj._x:Meth() alive instead of indexing nil
		if type(k) == "string" and k:sub(1, 1) == "_" then return noopObj() end
		local isQuery = type(k) == "string" and
			(k:sub(1, 3) == "Get" or k:sub(1, 2) == "Is" or k:sub(1, 3) == "Has")
		local f = isQuery and function() return nil end or function(s) return s, s end
		rawset(primary, k, f)
		return f
	end
end

local Menu = {} Menu.__index = permissiveIndex(Menu)
local Tab = {} Tab.__index = permissiveIndex(Tab)
local Sec = {} Sec.__index = permissiveIndex(Sec)
local Grp = setmetatable({}, { __index = Sec }) Grp.__index = permissiveIndex(Grp, Sec)

-- a section whose backing groupbox never materialized still has to be
-- addable - dead opt stand-ins keep builders alive instead of
-- nil-indexing _gb inside every Sec method
local function deadOpt()
	return setmetatable({ Value = nil, Mode = "Toggle", Transparency = 0 }, {
		__index = function() return function() end end,
	})
end
local function deadGb()
	return setmetatable({}, { __index = function() return function() return deadOpt() end end })
end

local function newSec(menu, gb)
	if gb == nil then
		warn("[nyx-ueui] section created without a groupbox - controls will be dead")
		gb = deadGb()
	end
	return setmetatable({ _menu = menu, _gb = gb, _subTabs = {} }, Sec)
end

-- ---------- Menu ----------

function Menu.new(arg)
	arg = arg or {}
	local m = setmetatable({
		_config = arg.Config,
		_state = arg.State,
		_stateData = arg.StateData,
		_tabs = {},
		_trove = noopObj(),
	}, Menu)
	m.VisibilityChanged = newSignal()
	m.Visible = false

	m._win = Library:CreateWindow({
		Title = arg.Title or "unnamed",
		Center = not (arg.StateData and arg.StateData.Position),
		AutoShow = false,
		Resizable = true,
		ShowCustomCursor = true,
		TabPadding = 6,
		MenuFadeTime = 0.1,
		Position = arg.StateData and toUDim2(arg.StateData.Position),
		Size = arg.StateData and toUDim2(arg.StateData.Size),
	})

	local kb = arg.StateData and arg.StateData.Keybind
	if typeof(kb) == "EnumItem" then
		m.Keybind = kb
	else
		m.Keybind = Enum.KeyCode[tostring(kb or "RightShift")] or Enum.KeyCode.RightShift
	end

	if arg.OnUnload then pcall(function() Library:OnUnload(arg.OnUnload) end) end
	return m
end

function Menu:AddTab(info)
	local t = setmetatable({ _menu = self, _label = (info and (info.Label or info.Title)) or "Tab", _subTabs = {} }, Tab)
	table.insert(self._tabs, t)
	return t
end

function Menu:SetVisible(v, _a)
	v = v ~= false
	if Library.Toggled ~= v then pcall(function() Library:Toggle() end) end
	self.Visible = Library.Toggled == true
	pcall(function() self.VisibilityChanged:Fire(self.Visible) end)
	return self
end

function Menu:View() return self._win and self._win.Holder or Library.ScreenGui end
function Menu:GetOverlayLayer() return Library.ScreenGui end
function Menu:GetStateData() return self._stateData end
function Menu:GetConfig() return self._config end
function Menu:SetAccent(c)
	local c3 = toColor3(c)
	if c3 then Library.AccentColor = c3 end
	return self
end
function Menu:ShouldBlockKeybindCapture() return false end
function Menu:CaptureKey() end
function Menu:SetSearchText() end
function Menu:SetTooltip() end
function Menu:SetMenuPillHidden() end
function Menu:EnterMobileButtonDragMode() end
function Menu:Notify(i)
	if type(i) == "table" then
		local txt = ""
		for _, part in ipairs(i) do txt = txt .. tostring(part.Text or "") end
		Library:Notify(txt, 3)
	else
		Library:Notify(tostring(i), 3)
	end
end

function Menu:SetKeybindListEnabled(v) Library.KeybindFrame.Visible = v == true end
function Menu:IsKeybindListEnabled() return Library.KeybindFrame.Visible == true end
function Menu:AddKeybindHudEntry() return noopObj() end

function Menu:SetWatermarkUsername(name)
	Library:SetWatermarkVisibility(true)
	Library:SetWatermark(("unnamed | %s"):format(tostring(name or "")))
end

function Menu:SetSize(sz)
	local u = toUDim2(sz)
	if u and self._win and self._win.Holder then self._win.Holder.Size = u end
end
function Menu:SetPosition(p)
	local u = toUDim2(p)
	if u and self._win and self._win.Holder then self._win.Holder.Position = u end
end

function Menu:Destroy() pcall(function() Library:Unload() end) end

function Menu:AddSettingsTab()
	local t = self._win:AddTab("Settings")

	local menuBox = t:AddLeftGroupbox("Menu")
	menuBox:AddToggle("KHMenuKeybindUI", {
		Text = "Open Keybind Menu",
		Default = false,
		Callback = function(v) Library.KeybindFrame.Visible = v end,
	})
	menuBox:AddToggle("KHMenuCursor", {
		Text = "Custom Cursor",
		Default = true,
		Callback = function(v) Library.ShowCustomCursor = v end,
	})
	menuBox:AddDivider()
	local selfRef = self
	menuBox:AddLabel("Menu bind"):AddKeyPicker("KHMenuKeybind", {
		Default = self.Keybind.Name,
		NoUI = true,
		Text = "Menu keybind",
		ChangedCallback = function(newKey)
			local kn = typeof(newKey) == "EnumItem" and newKey.Name or tostring(newKey)
			local kc = Enum.KeyCode[kn]
			if kc then
				selfRef.Keybind = kc
				pcall(function()
					if selfRef._state and selfRef._state.Set then selfRef._state:Set("Keybind", kn) end
				end)
			end
		end,
	})
	menuBox:AddButton({ Text = "Unload Menu", Func = function() selfRef:Destroy() end })

	if ThemeManager and SaveManager then
		pcall(function()
			ThemeManager:SetLibrary(Library)
			SaveManager:SetLibrary(Library)
			SaveManager:IgnoreThemeSettings()
			SaveManager:SetIgnoreIndexes({ "KHMenuKeybind", "KHMenuKeybindUI", "KHMenuCursor" })
			ThemeManager:SetFolder("kiciarebuild")
			SaveManager:SetFolder("kiciarebuild/rivals")
			SaveManager:BuildConfigSection(t)
			ThemeManager:ApplyToTab(t)
			SaveManager:LoadAutoloadConfig()
		end)
	end
	return t
end

function Menu:Dialog(info, buildFn)
	local lin = self._win:AddTab(info and info.Title or "Dialog")
	local host = setmetatable({ _menu = self, _lin = lin, _label = info and info.Title or "Dialog", _subTabs = {} }, Tab)
	if buildFn then pcall(buildFn, host) end
	return host
end

-- ---------- Tab ----------

function Tab:_linTab()
	if not self._lin then
		self._lin = self._menu._win:AddTab(self._label)
		local orig = self._lin.ShowTab
		if orig then
			local tab = self
			self._lin.ShowTab = function(s)
				orig(s)
				pcall(function() tab:_fireFirstOpen() end)
			end
		end
	end
	return self._lin
end

function Tab:OnFirstOpen(fn)
	self._firstOpen = self._firstOpen or {}
	table.insert(self._firstOpen, fn)
end

function Tab:_fireFirstOpen()
	if self._opened then return end
	self._opened = true
	for _, f in ipairs(self._firstOpen or {}) do pcall(f) end
end

function Tab:AddSection(info)
	info = info or {}
	local title = info.Title or info.Label or " "
	local ok, gb = pcall(function()
		local lin = self:_linTab()
		return (info.Side == "right") and lin:AddRightGroupbox(title) or lin:AddLeftGroupbox(title)
	end)
	if not ok then gb = nil end
	return newSec(self._menu, gb)
end

function Tab:AddMultiSection(info)
	info = info or {}
	local l = self:AddSection({ Title = info.Title or info.LeftTitle or " ", Side = "left" })
	local r = self:AddSection({ Title = info.RightTitle or info.Title or " ", Side = "right" })
	return l, r
end

local function pairShow(a, b)
	local syncing = false
	local oa = a.Show
	function a:Show()
		oa(self)
		if not syncing then
			syncing = true
			pcall(function() b:Show() end)
			syncing = false
		end
	end
end

function Tab:AddTab(info)
	info = info or {}
	local lin = self:_linTab()
	if not self._lbox then
		self._lbox = lin:AddLeftTabbox()
		self._rbox = lin:AddRightTabbox()
	end
	local label = info.Label or info.Title or "Sub"
	local sub = setmetatable({ _menu = self._menu, _label = label, _subTabs = {} }, Tab)
	-- a failed tabbox AddTab leaves _linL/_linR nil - sections on this sub
	-- then degrade to dead groupboxes instead of killing the builder
	local okL, l = pcall(function() return self._lbox:AddTab(label) end)
	local okR, r = pcall(function() return self._rbox:AddTab(label) end)
	sub._linL = okL and l or nil
	sub._linR = okR and r or nil
	if sub._linL and sub._linR then
		pairShow(sub._linL, sub._linR)
		pairShow(sub._linR, sub._linL)
		local origL = sub._linL.Show
		function sub._linL:Show()
			origL(self)
			pcall(function() sub:_fireFirstOpen() end)
		end
	end
	table.insert(self._subTabs, sub)
	return sub
end

-- sub-tab section: routes into the paired tabbox tabs
local function subSec(sub, info)
	info = info or {}
	local gb = (info.Side == "right") and sub._linR or sub._linL
	local s = newSec(sub._menu, gb)
	if gb and info.Title then pcall(function() gb:AddLabel(tostring(info.Title)) end) end
	return s
end

function Tab:AddPage(info, buildFn)
	info = info or {}
	local ok, gb = pcall(function()
		return self:_linTab():AddLeftGroupbox(info.Title or "Page")
	end)
	if not ok then gb = nil end
	local sec = newSec(self._menu, gb)
	if buildFn then pcall(buildFn, sec) end
	if info.ActionText and gb then
		gb:AddButton({
			Text = info.ActionText,
			Func = function() if info.OnAction then info.OnAction() end end,
		})
	end
	return sec
end

-- ---------- Section ----------

function Sec:AddToggle(info)
	info = info or {}
	local menu = self._menu
	local opt = self._gb:AddToggle(nextIdx(info.Label), {
		Text = info.Label or info.Text or "Toggle",
		Default = dvGet(menu, info.Config, info.Default or info.Value or false),
		Risky = info.Risky,
		Disabled = info.Disabled,
		Visible = info.Visible,
		Tooltip = info.Description or info.Tooltip,
		Callback = function(v)
			if info.Callback then pcall(info.Callback, v) end
			if info.OnChanged then pcall(info.OnChanged, v) end
		end,
	})
	bindOption(menu, opt, info.Config, function(o) return o.Value end, function(v) return v end)
	return wrapCtl(menu, opt)
end

function Sec:AddSlider(info)
	info = info or {}
	local menu = self._menu
	local opt = self._gb:AddSlider(nextIdx(info.Label), {
		Text = info.Label or "Slider",
		Default = dvGet(menu, info.Config, info.Default or info.Value or info.Min or 0),
		Min = info.Min or 0,
		Max = info.Max or 100,
		Rounding = stepRounding(info.Step),
		Suffix = info.Suffix,
		Compact = info.Compact,
		Disabled = info.Disabled,
		Visible = info.Visible,
		Tooltip = info.Description or info.Tooltip,
		Callback = function(v)
			if info.Callback then pcall(info.Callback, v) end
			if info.OnChanged then pcall(info.OnChanged, v) end
		end,
	})
	bindOption(menu, opt, info.Config, function(o) return o.Value end, function(v) return v end)
	return wrapCtl(menu, opt)
end

local function hookGetOptions(menu, opt, info)
	if type(info.GetOptions) ~= "function" then return end
	local orig = opt.OpenDropdown
	if type(orig) == "function" then
		function opt:OpenDropdown(...)
			pcall(function()
				local vals = info.GetOptions()
				if type(vals) == "table" then self:SetValues(vals) end
			end)
			return orig(self, ...)
		end
	end
	pcall(function()
		local vals = info.GetOptions()
		if type(vals) == "table" then opt:SetValues(vals) end
	end)
end

function Sec:AddDropdown(info)
	info = info or {}
	local menu = self._menu
	local def = cfgGet(menu, info.Config)
	local opt = self._gb:AddDropdown(nextIdx(info.Label), {
		Text = info.Label or "Dropdown",
		Values = info.Options or info.Values or {},
		Default = def or info.Default,
		AllowNull = true,
		Multi = info.Multi == true,
		Searchable = info.Search == true or info.Searchable == true,
		Disabled = info.Disabled,
		Visible = info.Visible,
		Tooltip = info.Description or info.Tooltip,
		Callback = function(v)
			if info.Callback then pcall(info.Callback, v) end
			if info.OnChanged then pcall(info.OnChanged, v) end
		end,
	})
	hookGetOptions(menu, opt, info)
	bindOption(menu, opt, info.Config, function(o) return o.Value end, function(v) return v end)
	return wrapCtl(menu, opt)
end

local function toMap(v)
	if type(v) ~= "table" then return v end
	local hasIndex = false
	for k in pairs(v) do if type(k) == "number" then hasIndex = true break end end
	if not hasIndex then return v end
	local m = {}
	for _, name in ipairs(v) do m[name] = true end
	return m
end

function Sec:AddMultiDropdown(info)
	info = info or {}
	local menu = self._menu
	local def = cfgGet(menu, info.Config)
	local opt = self._gb:AddDropdown(nextIdx(info.Label), {
		Text = info.Label or "Dropdown",
		Values = info.Options or info.Values or {},
		Default = toMap(def) or toMap(info.Default),
		AllowNull = true,
		Multi = true,
		Searchable = info.Search == true or info.Searchable == true,
		Tooltip = info.Description or info.Tooltip,
		Callback = function(v)
			if info.Callback then pcall(info.Callback, v) end
			if info.OnChanged then pcall(info.OnChanged, v) end
		end,
	})
	hookGetOptions(menu, opt, info)
	bindOption(menu, opt, info.Config,
		function(o) return o.Value end,
		function(v) return toMap(v) end)
	return wrapCtl(menu, opt)
end

function Sec:AddLabel(info)
	local text = type(info) == "table" and (info.Label or info.Text) or tostring(info)
	local lbl = self._gb:AddLabel(text or " ")
	local c = wrapCtl(self._menu, lbl)
	return c
end

function Sec:AddDivider(info)
	if info and info.Label then self._gb:AddLabel(tostring(info.Label)) end
	self._gb:AddDivider()
	return noopObj()
end

function Sec:AddButton(info)
	info = info or {}
	local btn = self._gb:AddButton({
		Text = info.Label or info.Text or "Button",
		Func = function()
			if info.OnClick then pcall(info.OnClick) end
			if info.Callback then pcall(info.Callback) end
		end,
		DoubleClick = info.Confirm == true or info.DoubleClick == true,
		Disabled = info.Disabled,
		Visible = info.Visible,
		Tooltip = info.Description or info.Tooltip,
	})
	return wrapCtl(self._menu, btn)
end

function Sec:AddTextBox(info)
	info = info or {}
	local menu = self._menu
	local opt = self._gb:AddInput(nextIdx(info.Label), {
		Text = info.Label or "Text",
		Default = dvGet(menu, info.Config, info.Default or info.Value or ""),
		Placeholder = info.Placeholder,
		Numeric = info.Numeric == true,
		Finished = info.Finished ~= false,
		ClearTextOnFocus = info.ClearTextOnFocus,
		MaxLength = info.MaxLength,
		Callback = function(v)
			if info.Callback then pcall(info.Callback, v) end
			if info.OnChanged then pcall(info.OnChanged, v) end
		end,
	})
	bindOption(menu, opt, info.Config, function(o) return o.Value end, function(v) return v end)
	return wrapCtl(menu, opt)
end

function Sec:AddColor(info)
	info = info or {}
	local menu = self._menu
	local host = resolveRow(info.Row) or self._gb:AddLabel(info.Label or " ")
	local stored = cfgGet(menu, info.Config)
	local alpha = alphaOf(stored) or alphaOf(info.Default)
	local opt = host:AddColorPicker(nextIdx("color"), {
		Default = toColor3(stored or info.Default),
		Title = info.Label or info.Title or "Color",
		Transparency = (info.Alpha or info.Transparency) and (alpha or 0) or nil,
		Callback = function(v, tr)
			if info.Callback then pcall(info.Callback, fromColor3(v, tr)) end
		end,
	})
	local busy = false
	if info.Config then
		pcall(function()
			opt:OnChanged(function()
				if busy then return end
				busy = true
				cfgSet(menu, info.Config, fromColor3(opt.Value, opt.Transparency))
				busy = false
			end)
		end)
		cfgWatch(menu, info.Config, function(v)
			if busy then return end
			busy = true
			pcall(function() opt:SetValueRGB(toColor3(v), alphaOf(v)) end)
			busy = false
		end)
		if stored then pcall(function() opt:SetValueRGB(toColor3(stored), alphaOf(stored)) end) end
	end
	local tPath = info.Transparency
	if type(tPath) == "table" then
		local tv = cfgGet(menu, tPath)
		if tv then pcall(function() opt.Transparency = tv end) end
		cfgWatch(menu, tPath, function(v) pcall(function() opt.Transparency = v end) end)
	end
	return wrapCtl(menu, opt)
end

function Sec:AddKeybind(info)
	info = info or {}
	local menu = self._menu
	local host = resolveRow(info.Row) or self._gb:AddLabel(info.ListLabel or info.Label or " ")
	local cm = info.ConfigMap or {}
	local dKey = info.Default and (info.Default.Key or info.Default[1]) or "None"
	local dMode = info.Default and (info.Default.Mode or info.Default[2]) or "Toggle"
	local opt = host:AddKeyPicker(nextIdx("keybind"), {
		Default = dKey,
		Mode = mapMode(dMode),
		Text = info.ListLabel or info.Label or "Keybind",
		NoUI = info.InKeybindList == false,
		Tooltip = info.Description,
		Callback = function(v)
			if info.Callback then pcall(info.Callback, v) end
			if info.OnChanged then pcall(info.OnChanged, v) end
		end,
	})
	if type(cm.Key) == "table" then
		local busy = false
		local kv = cfgGet(menu, cm.Key)
		if kv then pcall(function() opt:SetValue({ keyName(kv), opt.Mode }) end) end
		pcall(function()
			opt:OnChanged(function()
				if busy then return end
				busy = true
				cfgSet(menu, cm.Key, opt.Value)
				if type(cm.Mode) == "table" then cfgSet(menu, cm.Mode, opt.Mode) end
				busy = false
			end)
		end)
		cfgWatch(menu, cm.Key, function(v)
			if busy then return end
			busy = true
			pcall(function() opt:SetValue({ keyName(v), opt.Mode }) end)
			busy = false
		end)
	end
	if type(cm.ShowInList) == "table" then
		local sv = cfgGet(menu, cm.ShowInList)
		if sv ~= nil then pcall(function() opt.NoUI = not sv end) end
		cfgWatch(menu, cm.ShowInList, function(v) pcall(function() opt.NoUI = not v end) end)
	end
	return wrapCtl(menu, opt)
end

function Sec:AddGroup(info)
	info = info or {}
	local host = resolveRow(info.Source)
	return setmetatable({ _menu = self._menu, _gb = self._gb, _host = host }, Grp)
end

function Sec:AddList(info)
	info = info or {}
	return self:AddDropdown({
		Label = info.Label,
		Options = info.Options,
		GetOptions = info.GetOptions,
		Search = info.Search,
		Config = info.Config,
		Callback = info.Callback,
		OnChanged = info.OnChanged,
	})
end

function Sec:AddOrderedList(info)
	info = info or {}
	local menu = self._menu
	local items = info.Items or info.Options or {}
	local cur = cfgGet(menu, info.Config)
	if type(cur) ~= "table" then cur = info.Default or items end
	local opt = self._gb:AddInput(nextIdx(info.Label), {
		Text = (info.Label or "Order") .. "  (use >)",
		Default = table.concat(cur, " > "),
		Finished = true,
		Callback = function() end,
	})
	local busy = false
	pcall(function()
		opt:OnChanged(function()
			if busy then return end
			busy = true
			local out = {}
			for piece in tostring(opt.Value):gmatch("[^>]+") do
				local s = piece:gsub("^%s+", ""):gsub("%s+$", "")
				if #s > 0 then table.insert(out, s) end
			end
			cfgSet(menu, info.Config, out)
			busy = false
		end)
	end)
	cfgWatch(menu, info.Config, function(v)
		if busy or type(v) ~= "table" then return end
		busy = true
		pcall(function() opt:SetValue(table.concat(v, " > ")) end)
		busy = false
	end)
	return wrapCtl(menu, opt)
end

-- niche widgets with no Linoria equivalent -> safe stubs
for _, name in ipairs({
	"AddSkinChanger", "AddPromise", "AddVertex", "AddTriangle", "AddBolt",
	"AddEntry", "AddItem", "AddCustom", "AddRangeSlider", "AddMultiSectionList",
}) do
	Sec[name] = function() return noopObj(), noopObj() end
end

function Sec:AddSection(info)
	if info and info.Title then self._gb:AddLabel(tostring(info.Title)) end
	return self
end

function Sec:AddMultiSection()
	return self, self
end

function Sec:Dialog(info, b) return self._menu:Dialog(info, b) end
function Sec:OnFirstOpen(fn) if type(fn) == "function" then task.spawn(pcall, fn) end end

-- ---------- Group (controls nested in a toggle row) ----------

function Grp:AddColor(info)
	local i2 = info or {}
	if self._host and i2.Row == nil then i2.Row = self._host end
	return Sec.AddColor(self, i2)
end

function Grp:AddKeybind(info)
	local i2 = info or {}
	if self._host and i2.Row == nil then i2.Row = self._host end
	return Sec.AddKeybind(self, i2)
end

-- ---------- Tab method fixes for sub-tabs ----------

-- A sub-tab (created by Tab:AddTab) has _linL/_linR tabbox tabs; its
-- AddSection/AddMultiSection/AddTab are patched onto the same Tab class by
-- checking for _linL inside the methods.

local realAddSection = Tab.AddSection
function Tab:AddSection(info)
	if self._linL then return subSec(self, info) end
	return realAddSection(self, info)
end

local realMulti = Tab.AddMultiSection
function Tab:AddMultiSection(info)
	if self._linL then
		return subSec(self, { Title = info and info.Title, Side = "left" }),
			subSec(self, { Title = info and info.Title, Side = "right" })
	end
	return realMulti(self, info)
end

local realSubTab = Tab.AddTab
function Tab:AddTab(info)
	if self._linL then
		-- sub-sub tab: flatten to a real top-level tab
		return self._menu:AddTab(info)
	end
	return realSubTab(self, info)
end

function Tab:Dialog(info, b) return self._menu:Dialog(info, b) end

-- ---------- Grid (kicia tab content container) ----------

local Grid = setmetatable({}, { __index = function(_, k)
	if k == "Value" then return nil end
	return function() return noopObj(), noopObj() end
end })
Grid.__index = Grid

function Tab:Grid(info)
	if self._grid then return self._grid end
	local g = setmetatable({
		_menu = self._menu,
		_tab = self,
		_cols = (info and info.Columns) or 2,
	}, Grid)
	self._grid = g
	return g
end

function Grid:AddSection(info)
	info = info or {}
	local side = info.Side or "left"
	if self._cols == 1 and side ~= "right" then side = "left" end
	local tab = self._tab
	if tab._linL then
		local gb = (side == "right") and tab._linR or tab._linL
		local s = newSec(self._menu, gb)
		if info.Title then gb:AddLabel(tostring(info.Title)) end
		return s
	end
	local ok, gb = pcall(function()
		local lin = tab:_linTab()
		return (side == "right")
			and lin:AddRightGroupbox(info.Title or " ")
			or lin:AddLeftGroupbox(info.Title or " ")
	end)
	if not ok then gb = nil end
	return newSec(self._menu, gb)
end

function Grid:AddMultiSection(info)
	info = info or {}
	local titles = info.Titles or {}
	local side = info.Side or "left"
	return self:AddSection({ Title = titles[1], Side = side }),
		self:AddSection({ Title = titles[2], Side = side })
end

function Grid:AddPage(info, b) return self._tab:AddPage(info, b) end
function Grid:Dialog(info, b) return self._menu:Dialog(info, b) end
function Grid:OnFirstOpen(fn) return self._tab:OnFirstOpen(fn) end
function Grid:AddTab() return noopObj(), noopObj() end
function Grid:Realize() end
function Grid:Open() end

function Tab:Show()
	if self._linL then
		pcall(function() self._linL:Show() end)
		return
	end
	local lin = self:_linTab()
	if lin.ShowTab then pcall(function() lin:ShowTab() end) end
end

function Tab:Select() return self:Show() end

-- ---------- export ----------

return { Menu = Menu }
