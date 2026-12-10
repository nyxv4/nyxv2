--[=[ NYX weapons — no recoil, no spread, firerate, full auto ]=]
local NYX = ...
local Util = NYX.Util

local Weapons = {}

local function flag(key, default)
	local v = NYX.Flags[key]
	if v == nil then return default end
	return v
end

local function zeroRecoilValues(tool)
	for _, v in tool:GetChildren() do
		local n = v.Name:lower()
		if v:IsA('NumberValue') and (n:find('recoil') or n:find('kick') or n:find('spread') or n:find('shake')) then
			if v.Value ~= 0 then pcall(function() v.Value = 0 end) end
		elseif v:IsA('Vector3Value') and (n:find('recoil') or n:find('kick') or n:find('shake')) then
			if v.Value.Magnitude > 0 then pcall(function() v.Value = Vector3.zero end) end
		end
	end
end

local function patchGunTable(tool)
	-- rivals tools carry NumberValues for stats; boost fire rate + full auto
	if flag('NoRecoil', false) then zeroRecoilValues(tool) end
	local rate = flag('Firerate', 100) / 100
	for _, v in tool:GetChildren() do
		local n = v.Name:lower()
		if v:IsA('NumberValue') then
			if flag('FullAuto', false) and (n:find('semiauto') or n:find('semi') or n == 'auto' and v.Value == 0) then
				pcall(function() v.Value = n == 'auto' and 1 or v.Value end)
			end
			if rate ~= 1 and (n:find('firerate') or n:find('cooldown') or n:find('delay') or n:find('interval')) and v.Value > 0 then
				if v:GetAttribute('nyx_orig') == nil then v:SetAttribute('nyx_orig', v.Value) end
				local orig = v:GetAttribute('nyx_orig')
				pcall(function() v.Value = orig / rate end)
			end
			if flag('NoSpread', false) and (n:find('spread') or n:find('accuracy') or n:find('bloom') or n:find('inaccuracy')) then
				pcall(function() v.Value = 0 end)
			end
		end
	end
end

NYX.Clean(NYX.Util.RunService.Heartbeat:Connect(function()
	local char = Util.LocalPlayer and Util.LocalPlayer.Character
	if not char then return end
	local hum = char:FindFirstChildOfClass('Humanoid')

	if flag('NoRecoil', false) then
		if hum and hum.CameraOffset.Magnitude > 0.001 then
			pcall(function() hum.CameraOffset = Vector3.zero end)
		end
	end

	local tool = char:FindFirstChildOfClass('Tool')
	if not tool then return end
	if flag('NoRecoil', false) or flag('NoSpread', false) or flag('FullAuto', false) or flag('Firerate', 100) ~= 100 then
		pcall(patchGunTable, tool)
	end
end))

Weapons.Cleanup = function() end
table.insert(NYX.Modules, Weapons)
return Weapons
