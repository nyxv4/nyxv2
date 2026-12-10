--[=[ NYX settings — builds the menu ]=]
local NYX = ...
local UI = NYX.UI

local win = UI:Window({Title = 'NYX', Subtitle = 'rivals // v'..NYX.Version})

local combat = win:Tab('combat')
local targeting = win:Tab('targeting')
local visuals = win:Tab('visuals')
local movement = win:Tab('movement')
local misc = win:Tab('misc')

-- combat
local sa = combat:Section('silent aim')
sa:Toggle({Name = 'enabled', Flag = 'SilentAim', Default = false})
sa:Toggle({Name = 'show fov', Flag = 'ShowFOV', Default = true})
sa:Slider({Name = 'fov', Flag = 'SilentFOV', Min = 10, Max = 400, Default = 120, Suffix = 'px'})
sa:Slider({Name = 'hit chance', Flag = 'HitChance', Min = 1, Max = 100, Default = 100, Suffix = '%'})
sa:Dropdown({Name = 'hitbox', Flag = 'SilentHitbox', Options = {'Head', 'UpperTorso', 'LowerTorso', 'Closest'}, Default = 'Head'})
sa:Dropdown({Name = 'aim point', Flag = 'AimPoint', Options = {'Center', 'Surface'}, Default = 'Center'})

local ab = combat:Section('aim assist')
ab:Toggle({Name = 'enabled', Flag = 'Aimbot', Default = false})
ab:Toggle({Name = 'always on', Flag = 'AimbotAlwaysOn', Default = false})
ab:Toggle({Name = 'show fov', Flag = 'ShowAimbotFOV', Default = true})
ab:Slider({Name = 'fov', Flag = 'AimbotFOV', Min = 10, Max = 300, Default = 120, Suffix = 'px'})
ab:Slider({Name = 'smoothing', Flag = 'AimbotSmooth', Min = 0, Max = 20, Default = 8})
ab:Toggle({Name = 'disable in air', Flag = 'DisableInAir', Default = false})
ab:Keybind({Name = 'aim key', Flag = 'AimbotKey', Default = Enum.KeyCode.E})

local tb = combat:Section('triggerbot')
tb:Toggle({Name = 'enabled', Flag = 'Triggerbot', Default = false})
tb:Slider({Name = 'delay', Flag = 'TriggerDelay', Min = 0, Max = 0.5, Default = 0.05, Format = '%.2f', Suffix = 's'})

local wp = combat:Section('weapons')
wp:Toggle({Name = 'no recoil', Flag = 'NoRecoil', Default = false})
wp:Toggle({Name = 'no spread', Flag = 'NoSpread', Default = false})
wp:Toggle({Name = 'full auto', Flag = 'FullAuto', Default = false})
wp:Slider({Name = 'firerate', Flag = 'Firerate', Min = 25, Max = 400, Default = 100, Suffix = '%'})

-- targeting
local tg = targeting:Section('targeting')
tg:Dropdown({Name = 'target part', Flag = 'TargetPart', Options = {'Head', 'UpperTorso', 'LowerTorso', 'Closest'}, Default = 'Head'})
tg:Dropdown({Name = 'priority', Flag = 'TargetPriority', Options = {'Cursor', 'Distance', 'Health'}, Default = 'Cursor'})
tg:Toggle({Name = 'visible only', Flag = 'VisibleOnly', Default = false})
tg:Toggle({Name = 'ignore deflecting', Flag = 'IgnoreDeflecting', Default = true})
tg:Toggle({Name = 'prediction', Flag = 'Prediction', Default = true})
tg:Slider({Name = 'bullet speed', Flag = 'BulletSpeed', Min = 200, Max = 3000, Default = 800})
tg:Toggle({Name = 'lobby guard', Flag = 'LobbyGuard', Default = true})

-- visuals
local es = visuals:Section('esp')
es:Toggle({Name = 'enabled', Flag = 'ESP', Default = false})
es:Toggle({Name = 'box', Flag = 'ESPBox', Default = true})
es:Toggle({Name = 'name', Flag = 'ESPName', Default = true})
es:Toggle({Name = 'health bar', Flag = 'ESPHealth', Default = true})
es:Toggle({Name = 'distance', Flag = 'ESPDistance', Default = false})

-- movement
local mv = movement:Section('movement')
mv:Toggle({Name = 'infinite jump', Flag = 'InfJump', Default = false})
mv:Toggle({Name = 'speed', Flag = 'Speed', Default = false})
mv:Slider({Name = 'speed amount', Flag = 'SpeedValue', Min = 1, Max = 4, Default = 1.5, Format = '%.1f', Suffix = 'x'})
mv:Toggle({Name = 'fly', Flag = 'Fly', Default = false})
mv:Slider({Name = 'fly speed', Flag = 'FlySpeed', Min = 20, Max = 200, Default = 60})

-- misc
local ms = misc:Section('misc')
ms:Toggle({Name = 'anti afk', Flag = 'AntiAFK', Default = false, Callback = function(v)
	if v then
		local vu = game:GetService('VirtualUser')
		NYX._afkConn = NYX.Clean(game:GetService('Players').LocalPlayer.Idled:Connect(function()
			vu:Button2Down(Vector2.new(0, 0), workspace.CurrentCamera.CFrame)
			task.wait(1)
			vu:Button2Up(Vector2.new(0, 0), workspace.CurrentCamera.CFrame)
		end))
	end
end})

local dg = misc:Section('danger')
dg:Toggle({Name = 'unload script', Flag = '_unload', Default = false, Callback = function(v)
	if v and shared.NYX_UNLOAD then task.delay(0.1, shared.NYX_UNLOAD) end
end})

NYX.Notify(nil, 'menu ready — RightShift to toggle', 4)
return win
