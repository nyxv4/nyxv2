--[=[ NYX targeting — shared target acquisition + prediction ]=]
local NYX = ...
local Util = NYX.Util

local Targeting = {
	Lock = nil,
	LastAcquire = 0,
	AcquireInterval = 0.05,
}

local function flag(key, default)
	local v = NYX.Flags[key]
	if v == nil then return default end
	return v
end

function Targeting.Predict(pos, part, bulletSpeed)
	if not flag('Prediction', false) then return pos end
	local hrp = part and part.Parent and part.Parent:FindFirstChild('HumanoidRootPart')
	if not hrp then return pos end
	local vel = hrp.AssemblyLinearVelocity or hrp.Velocity
	if not Util.IsValidVector(vel) or vel.Magnitude < 4 then return pos end
	local origin = Util.Camera() and Util.Camera().CFrame.Position
	if not origin then return pos end
	local dist = (pos - origin).Magnitude
	local t = math.min(dist / math.max(bulletSpeed or flag('BulletSpeed', 800), 200) + Util.PingEstimate() * 0.5, 0.15)
	local lead = Vector3.new(vel.X, 0, vel.Z) * t
	local maxLead = dist * 0.15
	if lead.Magnitude > maxLead and lead.Magnitude > 0 then
		lead = lead.Unit * maxLead
	end
	return pos + lead
end

function Targeting.StickyValid(lock, radiusSqr, halfX, halfY)
	if not lock or not lock.Character or not lock.Character.Parent then return false end
	if not lock.HitboxPart or not lock.HitboxPart.Parent then return false end
	local hum = lock.Character:FindFirstChildOfClass('Humanoid')
	if not hum or hum.Health <= 0 then return false end
	local screen, onScreen = Util.WorldToViewport(lock.HitboxPart.Position)
	if not onScreen then return false end
	local dx, dy = screen.X - halfX, screen.Y - halfY
	return dx * dx + dy * dy <= radiusSqr * 1.44
end

function Targeting.Acquire(opts)
	opts = opts or {}
	local cam = Util.Camera()
	if not cam or not cam.Parent then return nil end

	local fovRadius = flag(opts.FovFlag or 'AimbotFOV', 120)
	local hitboxMode = flag(opts.HitboxFlag or 'TargetPart', 'Head')
	local priority = flag('TargetPriority', 'Cursor')
	local visibleOnly = flag('VisibleOnly', false)
	local ignoreDeflect = flag('IgnoreDeflecting', true)

	local vs = cam.ViewportSize
	local halfX, halfY = vs.X * 0.5, vs.Y * 0.5
	local radiusSqr = fovRadius * fovRadius
	local myChar = Util.LocalPlayer and Util.LocalPlayer.Character
	local myRoot = myChar and myChar:FindFirstChild('HumanoidRootPart')
	local origin = cam.CFrame.Position

	-- keep sticky lock if still inside fov
	if Targeting.Lock and Targeting.StickyValid(Targeting.Lock, radiusSqr, halfX, halfY) then
		if not (ignoreDeflect and Util.IsTargetDeflecting(Targeting.Lock.Player)) then
			return Targeting.Lock
		end
	end
	Targeting.Lock = nil

	local best, bestPart, bestScore = nil, nil, math.huge
	for _, ent in Util.GetValidPlayers() do
		local char = ent.Character
		if ignoreDeflect and Util.IsTargetDeflecting(ent.Player) then continue end
		local pos, part = Util.GetHitboxPosition(char, hitboxMode)
		if not pos then pos, part = Util.GetHitboxPosition(char, 'Head') end
		if pos and part then
			local screen, onScreen = Util.WorldToViewport(pos)
			if onScreen then
				local dx, dy = screen.X - halfX, screen.Y - halfY
				local distSqr = dx * dx + dy * dy
				if distSqr <= radiusSqr then
					local visible = true
					if visibleOnly then
						visible = Util.IsVisible(origin, part, {char})
					end
					if visible then
						local score
						if priority == 'Distance' and myRoot then
							score = (pos - myRoot.Position).Magnitude ^ 2
						elseif priority == 'Health' then
							local hum = char:FindFirstChildOfClass('Humanoid')
							score = (hum and hum.Health or 100) * 1000000 + distSqr
						else
							score = distSqr
						end
						if score < bestScore then
							bestScore = score
							best = ent
							bestPart = part
						end
					end
				end
			end
		end
	end

	if best then
		Targeting.Lock = {
			Player = best.Player,
			Character = best.Character,
			HitboxPart = bestPart,
			HitboxName = hitboxMode,
		}
		return Targeting.Lock
	end
	return nil
end

function Targeting.Clear()
	Targeting.Lock = nil
end

NYX.Targeting = Targeting
return Targeting
