--[=[ NYX triggerbot — fires when crosshair sits on an enemy ]=]
local NYX = ...
local Util = NYX.Util

local Trigger = { LastFire = 0 }

local VIM
pcall(function() VIM = game:GetService('VirtualInputManager') end)

local function flag(key, default)
	local v = NYX.Flags[key]
	if v == nil then return default end
	return v
end

local function click()
	if type(mouse1click) == 'function' then
		pcall(mouse1click)
		return true
	end
	if VIM then
		local cam = Util.Camera()
		local vs = cam and cam.ViewportSize or Vector2.new(1920, 1080)
		pcall(function()
			VIM:SendMouseButtonEvent(vs.X * 0.5, vs.Y * 0.5, 0, true, game, 0)
			VIM:SendMouseButtonEvent(vs.X * 0.5, vs.Y * 0.5, 0, false, game, 0)
		end)
		return true
	end
	return false
end

local mouse = Util.LocalPlayer and Util.LocalPlayer:GetMouse()

local rp = RaycastParams.new()
rp.FilterType = Enum.RaycastFilterType.Exclude
rp.IgnoreWater = true

local function enemyUnderCrosshair()
	local cam = Util.Camera()
	if not cam then return false end
	local unit = cam:ViewportPointToRay(cam.ViewportSize.X * 0.5, cam.ViewportSize.Y * 0.5)
	rp.FilterDescendantsInstances = {Util.LocalPlayer and Util.LocalPlayer.Character}
	local res = Util.Workspace:Raycast(unit.Origin, unit.Direction * 1000, rp)
	if not res then return false end
	local hit = res.Instance
	local char = hit and (hit.Parent and hit.Parent:FindFirstChildOfClass('Humanoid') and hit.Parent or hit:FindFirstAncestorOfClass('Model'))
	if not char then return false end
	for _, ent in Util.GetValidPlayers() do
		if ent.Character == char then
			if flag('IgnoreDeflecting', true) and Util.IsTargetDeflecting(ent.Player) then
				return false
			end
			return true
		end
	end
	return false
end

NYX.Clean(NYX.Util.RunService.Heartbeat:Connect(function()
	if not flag('Triggerbot', false) then return end
	if flag('LobbyGuard', true) and not Util.IsInGame() then return end
	if Util.IsReloading() then return end
	if not Util.EquippedTool() then return end
	local delay = flag('TriggerDelay', 0.05)
	if os.clock() - Trigger.LastFire < delay then return end
	if enemyUnderCrosshair() then
		if click() then Trigger.LastFire = os.clock() end
	end
end))

Trigger.Cleanup = function() end
table.insert(NYX.Modules, Trigger)
return Trigger
