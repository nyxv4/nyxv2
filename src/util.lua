--[=[ NYX util — services, entity helpers, Rivals internals ]=]
local NYX = ...

local Util = {}

local Players = game:GetService('Players')
local Workspace = game:GetService('Workspace')
local RunService = game:GetService('RunService')

Util.Players = Players
Util.Workspace = Workspace
Util.RunService = RunService
Util.LocalPlayer = Players.LocalPlayer

Util.RIVALS_PLACES = {
	[17625359962] = true,
}
function Util.IsRivals()
	return Util.RIVALS_PLACES[game.PlaceId] == true
end

function Util.Camera()
	return Workspace.CurrentCamera
end

function Util.IsValidVector(v)
	return typeof(v) == 'Vector3' and v.X == v.X and v.Y == v.Y and v.Z == v.Z
end

function Util.WorldToViewport(pos)
	local cam = Workspace.CurrentCamera
	if not cam then return Vector2.zero, false end
	local screen, onScreen = cam:WorldToViewportPoint(pos)
	return Vector2.new(screen.X, screen.Y), onScreen and screen.Z > 0
end

function Util.ViewportCenter()
	local cam = Workspace.CurrentCamera
	local vs = cam and cam.ViewportSize or Vector2.new(1920, 1080)
	return Vector2.new(vs.X * 0.5, vs.Y * 0.5)
end

-- team check: rivals uses Team instances; nil teams = treat as enemy (ffa)
function Util.GetPlayerTeam(plr)
	return plr and plr.Team or nil
end

function Util.IsEnemy(a, b)
	if a == b then return false end
	local ta, tb = Util.GetPlayerTeam(a), Util.GetPlayerTeam(b)
	if ta == nil or tb == nil then return true end
	if typeof(ta) == 'Instance' and typeof(tb) == 'Instance' then
		return ta ~= tb
	end
	return tostring(ta) ~= tostring(tb)
end

local vpCache, vpCacheTick = {}, 0
function Util.GetValidPlayers()
	local now = os.clock()
	if now - vpCacheTick < 0.15 then return vpCache end
	vpCacheTick = now
	table.clear(vpCache)
	local lplr = Players.LocalPlayer
	if not lplr then return vpCache end
	local envId = lplr:GetAttribute('EnvironmentID')
	for _, plr in Players:GetPlayers() do
		if plr ~= lplr and Util.IsEnemy(lplr, plr) then
			local ok = true
			if envId ~= nil then
				local other = plr:GetAttribute('EnvironmentID')
				if other ~= nil and other ~= envId then ok = false end
			end
			if ok then
				local char = plr.Character
				if char and char.Parent then
					local hum = char:FindFirstChildOfClass('Humanoid')
					if hum and hum.Health > 0 then
						local st = hum:GetState()
						if st ~= Enum.HumanoidStateType.Dead and st ~= Enum.HumanoidStateType.Ragdoll and st ~= Enum.HumanoidStateType.Physics then
							if char:FindFirstChild('Head') and char:FindFirstChild('HumanoidRootPart') then
								table.insert(vpCache, {Player = plr, Character = char, Humanoid = hum, UserId = plr.UserId})
							end
						end
					end
				end
			end
		end
	end
	return vpCache
end

-- rivals puts match characters under workspace.Characters; lobby characters sit elsewhere
local lobbyCache, lobbyCacheTime = nil, 0
function Util.IsInGame()
	local now = os.clock()
	if lobbyCache ~= nil and now - lobbyCacheTime < 1 then return lobbyCache end
	local function set(v) lobbyCache, lobbyCacheTime = v, now return v end
	local lplr = Players.LocalPlayer
	if not lplr then return set(true) end
	local chars = Workspace:FindFirstChild('Characters')
	if chars then
		local char = lplr.Character
		if char and char.Parent then
			if char.Parent == chars then return set(true) end
			if char.Parent == Workspace or char.Parent == chars then return set(false) end
		else
			return set(false)
		end
	end
	return set(true)
end

Util.HitboxModes = {
	Head = {'HitboxHeadSmall', 'PhysicalHitboxHead', 'HitboxHead', 'Head'},
	UpperTorso = {'HitboxBodySmall', 'HitboxBody', 'UpperTorso', 'Torso', 'HitboxBody1', 'HumanoidRootPart'},
	LowerTorso = {'HitboxBodySmall', 'HitboxBody', 'LowerTorso', 'Torso', 'HumanoidRootPart'},
	Closest = {'HitboxHeadSmall', 'PhysicalHitboxHead', 'HitboxHead', 'HitboxBodySmall', 'HitboxBody', 'HitboxBody1', 'Head', 'UpperTorso', 'HumanoidRootPart'},
}

local hbpCache, hbpStamp = {}, {}
function Util.GetHitbox(char, mode)
	if not char or not char.Parent then return nil end
	local list = Util.HitboxModes[mode] or Util.HitboxModes.Head
	local now = os.clock()
	local c = hbpCache[char]
	if c and c.mode == mode and c.part and c.part.Parent and now - (hbpStamp[char] or 0) < 0.5 then
		return c.part
	end
	for _, name in list do
		local part = char:FindFirstChild(name)
		if part and part:IsA('BasePart') and part.Parent then
			hbpCache[char] = {mode = mode, part = part}
			hbpStamp[char] = now
			return part
		end
	end
	return nil
end

function Util.GetHitboxPosition(char, mode)
	local part = Util.GetHitbox(char, mode)
	if not part then return nil, nil end
	local offset = 0
	if part.Name == 'HitboxHead' then offset = part.Size.Y * 0.2 end
	return part.Position + Vector3.new(0, offset, 0), part
end

function Util.GetSurfacePoint(origin, part)
	if not part or not part.Parent or not origin then return nil end
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = {part}
	rp.IgnoreWater = true
	local res = Workspace:Raycast(origin, part.Position - origin, rp)
	if not res then return nil end
	local obj = part.CFrame:PointToObjectSpace(res.Position)
	if obj == Vector3.zero then return nil end
	return obj
end

-- katana / riot shield users deflect shots — skip them
local deflectCache, deflectCacheTime = {}, {}
function Util.IsTargetDeflecting(plr)
	if not plr then return false end
	local now = os.clock()
	local t = deflectCacheTime[plr]
	if t and now - t < 0.5 then
		if not plr.Parent then
			deflectCache[plr], deflectCacheTime[plr] = nil, nil
		else
			return deflectCache[plr]
		end
	end
	local res = false
	local char = plr.Character
	if char and char.Parent then
		local tool = char:FindFirstChildOfClass('Tool')
		if tool then
			local tn = tool.Name:lower()
			if tn:find('katana') or tn:find('sword') or tn:find('blade') or tn:find('saber') or tn:find('shield') then
				for _, v in tool:GetChildren() do
					if v:IsA('BoolValue') and v.Value then
						local n = v.Name:lower()
						if n:find('block') or n:find('parry') or n:find('guard') or n:find('deflect') or n:find('hold') then
							res = true break
						end
					elseif v:IsA('NumberValue') and v.Value > 0 then
						local n = v.Name:lower()
						if n:find('block') or n:find('parry') or n:find('guard') or n:find('deflect') then
							res = true break
						end
					end
				end
			end
		end
	end
	deflectCache[plr] = res
	deflectCacheTime[plr] = now
	return res
end

function Util.IsVisible(origin, part, ignore)
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.IgnoreWater = true
	local filter = {Util.LocalPlayer and Util.LocalPlayer.Character}
	if ignore then for _, v in ignore do table.insert(filter, v) end end
	rp.FilterDescendantsInstances = filter
	local res = Workspace:Raycast(origin, part.Position - origin, rp)
	return res ~= nil and res.Instance:IsDescendantOf(part.Parent)
end

function Util.IsLocalAirborne()
	local char = Util.LocalPlayer and Util.LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass('Humanoid')
	if not hum then return false end
	local st = hum:GetState()
	return st == Enum.HumanoidStateType.Freefall or st == Enum.HumanoidStateType.Jumping
end

function Util.IsReloading()
	local char = Util.LocalPlayer and Util.LocalPlayer.Character
	if not char then return false end
	local tool = char:FindFirstChildOfClass('Tool')
	if not tool then return false end
	for _, v in tool:GetChildren() do
		if v:IsA('BoolValue') and v.Name:lower():find('reload') and v.Value then
			return true
		end
	end
	return false
end

function Util.EquippedTool()
	local char = Util.LocalPlayer and Util.LocalPlayer.Character
	return char and char:FindFirstChildOfClass('Tool') or nil
end

-- fightercontroller holds equipped item / weapon state in rivals
local fighterController
function Util.GetFighterController()
	if fighterController then return fighterController end
	local ok, res = pcall(function()
		local ps = Util.LocalPlayer:FindFirstChild('PlayerScripts')
		local fc = ps and ps:FindFirstChild('Controllers') and ps.Controllers:FindFirstChild('FighterController')
		return fc and require(fc)
	end)
	if ok and res then fighterController = res end
	return fighterController
end

function Util.GetEquippedItem()
	local fc = Util.GetFighterController()
	if not fc then return nil end
	local ok, item = pcall(function() return fc.EquippedItem end)
	return ok and item or nil
end

function Util.PingEstimate()
	local ok, ping = pcall(function()
		return game:GetService('Stats').Network.ServerStatsItem['Data Ping']:GetValue() / 1000
	end)
	return ok and math.clamp(ping, 0.02, 0.2) or 0.06
end

NYX.Util = Util
return Util
