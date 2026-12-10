--[=[ NYX aim assist — camera lock toward acquired target ]=]
local NYX = ...
local Util = NYX.Util

local Assist = {
	Lock = nil,
	LastAcquire = 0,
	KeyHeld = false,
}

local UIS = game:GetService('UserInputService')

local function flag(key, default)
	local v = NYX.Flags[key]
	if v == nil then return default end
	return v
end

local function acquire()
	local cam = Util.Camera()
	if not cam then return nil end
	local fov = flag('AimbotFOV', 120)
	local mode = flag('TargetPart', 'Head')
	local vs = cam.ViewportSize
	local halfX, halfY = vs.X * 0.5, vs.Y * 0.5
	local best, bestScore = nil, math.huge
	local origin = cam.CFrame.Position
	local visibleOnly = flag('VisibleOnly', false)

	for _, ent in Util.GetValidPlayers() do
		if flag('IgnoreDeflecting', true) and Util.IsTargetDeflecting(ent.Player) then continue end
		local pos, part = Util.GetHitboxPosition(ent.Character, mode)
		if not pos then pos, part = Util.GetHitboxPosition(ent.Character, 'Head') end
		if pos and part then
			local screen, onScreen = Util.WorldToViewport(pos)
			if onScreen then
				local dx, dy = screen.X - halfX, screen.Y - halfY
				local d = dx * dx + dy * dy
				if d <= fov * fov then
					if not visibleOnly or Util.IsVisible(origin, part, {ent.Character}) then
						if d < bestScore then
							bestScore = d
							best = {Player = ent.Player, Character = ent.Character, Part = part}
						end
					end
				end
			end
		end
	end
	return best
end

local function valid(lock)
	if not lock or not lock.Character or not lock.Character.Parent then return false end
	if not lock.Part or not lock.Part.Parent or not lock.Part:IsDescendantOf(lock.Character) then return false end
	local hum = lock.Character:FindFirstChildOfClass('Humanoid')
	return hum and hum.Health > 0
end

NYX.Clean(UIS.InputBegan:Connect(function(input, gpe)
	if gpe then return end
	if input.UserInputType == Enum.UserInputType.MouseButton2 or input.KeyCode == flag('AimbotKey', Enum.KeyCode.E) then
		Assist.KeyHeld = true
	end
end))
NYX.Clean(UIS.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton2 or input.KeyCode == flag('AimbotKey', Enum.KeyCode.E) then
		Assist.KeyHeld = false
	end
end))

local fovCircle = Drawing.new('Circle')
fovCircle.Thickness = 1
fovCircle.Filled = false
fovCircle.Visible = false
NYX.AddDrawing(fovCircle)

local airborneUntil = 0
NYX.Clean(NYX.Util.RunService.RenderStepped:Connect(function(dt)
	fovCircle.Position = Util.ViewportCenter()
	fovCircle.Radius = flag('AimbotFOV', 120)
	fovCircle.Color = flag('AimbotFOVColor', Color3.fromRGB(120, 170, 255))
	fovCircle.Visible = flag('Aimbot', false) and flag('ShowAimbotFOV', true)

	if not flag('Aimbot', false) then
		Assist.Lock = nil
		return
	end
	if flag('LobbyGuard', true) and not Util.IsInGame() then
		Assist.Lock = nil
		return
	end
	if UIS:GetFocusedTextBox() then return end
	if Util.IsLocalAirborne() then airborneUntil = os.clock() + 0.35 end
	local airborne = os.clock() < airborneUntil
	if airborne and flag('DisableInAir', false) then
		Assist.Lock = nil
		return
	end

	local active = flag('AimbotAlwaysOn', false) or Assist.KeyHeld
	if not active then
		Assist.Lock = nil
		return
	end
	if Util.IsReloading() then
		Assist.Lock = nil
		return
	end

	if not valid(Assist.Lock) then
		if os.clock() - Assist.LastAcquire > 0.05 then
			Assist.LastAcquire = os.clock()
			Assist.Lock = acquire()
		end
	end
	if not valid(Assist.Lock) then return end

	local cam = Util.Camera()
	local pos = Assist.Lock.Part.Position
	pos = NYX.Targeting and NYX.Targeting.Predict(pos, Assist.Lock.Part) or pos

	local current = cam.CFrame
	local goal = CFrame.lookAt(current.Position, pos)
	local smooth = math.clamp(flag('AimbotSmooth', 8), 0, 20) / 20
	local maxStep = math.max(dt * (1 - smooth) * 12, 0.001)

	local curPitch, curYaw = current:ToOrientation()
	local goalPitch, goalYaw = goal:ToOrientation()
	local function angDelta(a, b)
		local d = b - a
		while d > math.pi do d -= math.pi * 2 end
		while d < -math.pi do d += math.pi * 2 end
		return d
	end
	local dYaw = math.clamp(angDelta(curYaw, goalYaw), -maxStep, maxStep)
	local dPitch = math.clamp(angDelta(curPitch, goalPitch), -maxStep, maxStep)
	if math.abs(dYaw) < 0.0008 and math.abs(dPitch) < 0.0008 then return end

	cam.CFrame = CFrame.new(current.Position) * CFrame.fromOrientation(curPitch + dPitch, curYaw + dYaw, 0)
end))

Assist.Cleanup = function()
	Assist.Lock = nil
end

table.insert(NYX.Modules, Assist)
NYX.AimAssist = Assist
return Assist
