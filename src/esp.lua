--[=[ NYX esp — drawing-based box/name/health/distance ]=]
local NYX = ...
local Util = NYX.Util

local ESP = { Objects = {} }

local function flag(key, default)
	local v = NYX.Flags[key]
	if v == nil then return default end
	return v
end

local function getEntry(plr)
	local e = ESP.Objects[plr]
	if e then return e end
	e = {
		Box = NYX.AddDrawing(Drawing.new('Square')),
		Name = NYX.AddDrawing(Drawing.new('Text')),
		HealthBar = NYX.AddDrawing(Drawing.new('Square')),
		HealthFill = NYX.AddDrawing(Drawing.new('Square')),
		Distance = NYX.AddDrawing(Drawing.new('Text')),
	}
	e.Box.Thickness = 1
	e.Box.Filled = false
	e.Name.Center = true
	e.Name.Outline = true
	e.Name.Size = 13
	e.HealthBar.Filled = true
	e.HealthFill.Filled = true
	e.Distance.Center = true
	e.Distance.Outline = true
	e.Distance.Size = 12
	ESP.Objects[plr] = e
	return e
end

local function hide(e)
	e.Box.Visible = false
	e.Name.Visible = false
	e.HealthBar.Visible = false
	e.HealthFill.Visible = false
	e.Distance.Visible = false
end

NYX.Clean(Util.Players.PlayerRemoving:Connect(function(plr)
	local e = ESP.Objects[plr]
	if e then
		for _, d in e do pcall(function() d:Remove() end) end
		ESP.Objects[plr] = nil
	end
end))

NYX.Clean(Util.RunService.RenderStepped:Connect(function()
	local on = flag('ESP', false)
	local cam = Util.Camera()
	local myRoot = Util.LocalPlayer and Util.LocalPlayer.Character and Util.LocalPlayer.Character:FindFirstChild('HumanoidRootPart')

	for _, plr in Util.Players:GetPlayers() do
		if plr == Util.LocalPlayer then continue end
		local e = getEntry(plr)
		if not on or not Util.IsEnemy(Util.LocalPlayer, plr) then
			hide(e)
			continue
		end
		local char = plr.Character
		local hum = char and char:FindFirstChildOfClass('Humanoid')
		local hrp = char and char:FindFirstChild('HumanoidRootPart')
		if not (char and hum and hrp and hum.Health > 0 and char.Parent) then
			hide(e)
			continue
		end

		local topPos = hrp.Position + Vector3.new(0, 3.2, 0)
		local botPos = hrp.Position - Vector3.new(0, 3.4, 0)
		local top, topOn = Util.WorldToViewport(topPos)
		local bot, botOn = Util.WorldToViewport(botPos)
		if not (topOn or botOn) then
			hide(e)
			continue
		end

		local h = math.abs(bot.Y - top.Y)
		local w = h * 0.55
		local x = top.X - w * 0.5
		local color = flag('ESPColor', Color3.fromRGB(255, 80, 80))

		e.Box.Visible = flag('ESPBox', true)
		if e.Box.Visible then
			e.Box.Position = Vector2.new(x, top.Y)
			e.Box.Size = Vector2.new(w, h)
			e.Box.Color = color
		end

		e.Name.Visible = flag('ESPName', true)
		if e.Name.Visible then
			e.Name.Text = plr.DisplayName ~= plr.Name and (plr.DisplayName..' (@'..plr.Name..')') or plr.Name
			e.Name.Position = Vector2.new(top.X, top.Y - 16)
			e.Name.Color = color
		end

		local showHp = flag('ESPHealth', true)
		e.HealthBar.Visible = showHp
		e.HealthFill.Visible = showHp
		if showHp then
			local pct = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)
			e.HealthBar.Position = Vector2.new(x - 5, top.Y)
			e.HealthBar.Size = Vector2.new(3, h)
			e.HealthBar.Color = Color3.new(0, 0, 0)
			e.HealthFill.Position = Vector2.new(x - 5, top.Y + h * (1 - pct))
			e.HealthFill.Size = Vector2.new(3, h * pct)
			e.HealthFill.Color = Color3.fromRGB(255 - 155 * pct, 100 + 155 * pct, 60)
		end

		e.Distance.Visible = flag('ESPDistance', false) and myRoot ~= nil
		if e.Distance.Visible then
			e.Distance.Text = string.format('%dm', math.floor((hrp.Position - myRoot.Position).Magnitude))
			e.Distance.Position = Vector2.new(bot.X, bot.Y + 4)
			e.Distance.Color = color
		end
	end
end))

ESP.Cleanup = function()
	for _, e in ESP.Objects do
		for _, d in e do pcall(function() d:Remove() end) end
	end
	table.clear(ESP.Objects)
end

table.insert(NYX.Modules, ESP)
return ESP
