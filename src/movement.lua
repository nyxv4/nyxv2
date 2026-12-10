--[=[ NYX movement — infinite jump, speed, fly ]=]
local NYX = ...
local Util = NYX.Util

local Movement = { FlyVel = nil, FlyGyro = nil }
local UIS = game:GetService('UserInputService')

local function flag(key, default)
	local v = NYX.Flags[key]
	if v == nil then return default end
	return v
end

NYX.Clean(UIS.JumpRequest:Connect(function()
	if not flag('InfJump', false) then return end
	local char = Util.LocalPlayer and Util.LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass('Humanoid')
	if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
end))

NYX.Clean(Util.RunService.Heartbeat:Connect(function()
	local char = Util.LocalPlayer and Util.LocalPlayer.Character
	if not char then return end
	local hum = char:FindFirstChildOfClass('Humanoid')
	local hrp = char:FindFirstChild('HumanoidRootPart')
	if not hum or not hrp then return end

	if flag('Speed', false) then
		local mult = flag('SpeedValue', 1.5)
		if hum:GetAttribute('nyx_walkspeed') == nil then
			hum:SetAttribute('nyx_walkspeed', hum.WalkSpeed)
		end
		local base = hum:GetAttribute('nyx_walkspeed')
		if math.abs(hum.WalkSpeed - base * mult) > 0.05 then
			hum.WalkSpeed = base * mult
		end
	elseif hum:GetAttribute('nyx_walkspeed') ~= nil then
		local base = hum:GetAttribute('nyx_walkspeed')
		if math.abs(hum.WalkSpeed - base) > 0.05 then
			hum.WalkSpeed = base
		end
		hum:SetAttribute('nyx_walkspeed', nil)
	end

	if flag('Fly', false) then
		if not Movement.FlyVel then
			Movement.FlyVel = Instance.new('BodyVelocity')
			Movement.FlyVel.MaxForce = Vector3.new(1e9, 1e9, 1e9)
			Movement.FlyGyro = Instance.new('BodyGyro')
			Movement.FlyGyro.MaxTorque = Vector3.new(1e9, 1e9, 1e9)
			Movement.FlyGyro.P = 9e4
			Movement.FlyVel.Parent = hrp
			Movement.FlyGyro.Parent = hrp
		end
		local cam = Util.Camera()
		local dir = Vector3.zero
		if UIS:IsKeyDown(Enum.KeyCode.W) then dir += cam.CFrame.LookVector end
		if UIS:IsKeyDown(Enum.KeyCode.S) then dir -= cam.CFrame.LookVector end
		if UIS:IsKeyDown(Enum.KeyCode.A) then dir -= cam.CFrame.RightVector end
		if UIS:IsKeyDown(Enum.KeyCode.D) then dir += cam.CFrame.RightVector end
		if UIS:IsKeyDown(Enum.KeyCode.Space) then dir += Vector3.new(0, 1, 0) end
		if UIS:IsKeyDown(Enum.KeyCode.LeftControl) then dir -= Vector3.new(0, 1, 0) end
		Movement.FlyVel.Velocity = dir.Magnitude > 0 and dir.Unit * flag('FlySpeed', 60) or Vector3.zero
		Movement.FlyGyro.CFrame = cam.CFrame
	else
		if Movement.FlyVel then
			Movement.FlyVel:Destroy()
			Movement.FlyVel = nil
		end
		if Movement.FlyGyro then
			Movement.FlyGyro:Destroy()
			Movement.FlyGyro = nil
		end
	end
end))

Movement.Cleanup = function()
	if Movement.FlyVel then Movement.FlyVel:Destroy() end
	if Movement.FlyGyro then Movement.FlyGyro:Destroy() end
end

table.insert(NYX.Modules, Movement)
return Movement
