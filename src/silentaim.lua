--[=[ NYX silent aim — hooks RemoteEvent.FireServer, rewrites serialized shot packet.
     Rivals sends shots as FireServer(objectId, type, args) where args["\001"] holds
     {["\000"]=originCF, ["\001"]=aimCF, ["\002"]=hitPart, ["\003"]=hitPosCF}
     CFrames serialize as {["\000"]..["\005"]} = pos + orientation. ]=]
local NYX = ...
local Util = NYX.Util
local Targeting = NYX.Targeting

local SilentAim = {
	Installed = false,
	HitCount = 0,
	_lastRewriteTime = 0,
	_lastRewriteTgt = nil,
	_trueOriginal = nil,
	_restore = nil,
}

local KEYS = {'\000', '\001', '\002', '\003', '\004', '\005'}

local function isSerializedCF(t)
	if type(t) ~= 'table' then return false end
	for i = 1, 6 do
		if type(t[KEYS[i]]) ~= 'number' then return false end
	end
	return true
end

local function packCF(cf)
	local rx, ry, rz = cf:ToOrientation()
	return {
		['\000'] = cf.X, ['\001'] = cf.Y, ['\002'] = cf.Z,
		['\003'] = rx, ['\004'] = ry, ['\005'] = rz,
	}
end

local function unpackCF(t)
	return CFrame.new(t['\000'], t['\001'], t['\002']) * CFrame.fromOrientation(t['\003'], t['\004'], t['\005'])
end

local function flag(key, default)
	local v = NYX.Flags[key]
	if v == nil then return default end
	return v
end

local function rewriteShot(args)
	local shot = args['\001']
	if type(shot) ~= 'table' then return end

	local rawA, rawB, hitPart = shot['\000'], shot['\001'], shot['\002']
	if not (isSerializedCF(rawA) and isSerializedCF(rawB)) then return end
	if typeof(hitPart) ~= 'Instance' or not hitPart:IsA('BasePart') then return end

	if not flag('SilentAim', false) then return end
	if flag('LobbyGuard', true) and not Util.IsInGame() then return end

	local lock = Targeting.Lock
	if not lock or not lock.HitboxPart or not lock.HitboxPart.Parent then
		Targeting.Lock = nil
		lock = Targeting.Acquire({FovFlag = 'SilentFOV', HitboxFlag = 'SilentHitbox'})
		if not lock or not lock.HitboxPart then return end
	end

	local chance = flag('HitChance', 100)
	if chance < 100 and math.random() * 100 > chance then return end

	local cfA, cfB = unpackCF(rawA), unpackCF(rawB)
	if not Util.IsValidVector(cfA.Position) then return end

	local targetPart = lock.HitboxPart
	if not targetPart:IsDescendantOf(lock.Character) then
		Targeting.Lock = nil
		lock = Targeting.Acquire({FovFlag = 'SilentFOV', HitboxFlag = 'SilentHitbox'})
		if not lock or not lock.HitboxPart then return end
		targetPart = lock.HitboxPart
	end

	local origin = cfA.Position
	local aimPos = targetPart.Position
	if flag('AimPoint', 'Center') == 'Surface' then
		local obj = Util.GetSurfacePoint(origin, targetPart)
		if obj then aimPos = targetPart.CFrame:PointToWorldSpace(obj) end
	end
	if not Util.IsValidVector(aimPos) then return end

	aimPos = Targeting.Predict(aimPos, targetPart)

	-- dedupe: don't rewrite identical packet twice in 25ms
	local now = os.clock()
	local last = SilentAim._lastRewriteTgt
	if last and now - SilentAim._lastRewriteTime < 0.025
		and math.abs(aimPos.X - last.X) < 0.05
		and math.abs(aimPos.Y - last.Y) < 0.05
		and math.abs(aimPos.Z - last.Z) < 0.05 then
		return
	end
	SilentAim._lastRewriteTime = now
	SilentAim._lastRewriteTgt = aimPos

	shot['\000'] = packCF(CFrame.lookAt(origin, aimPos))
	shot['\001'] = packCF(CFrame.lookAt(cfB.Position, aimPos))
	if targetPart.Parent then
		shot['\002'] = targetPart
	end
	local surf = Util.GetSurfacePoint(origin, targetPart)
	if surf and surf.Magnitude < 50 then
		shot['\003'] = packCF(CFrame.new(targetPart.CFrame:PointToWorldSpace(surf)))
	end

	SilentAim.HitCount += 1
end

local function findProbeRemote()
	local remotes = game:GetService('ReplicatedStorage'):FindFirstChild('Remotes')
	if not remotes then return nil end
	local ap = remotes:FindFirstChild('AnalyticsPipeline')
	local re = ap and ap:FindFirstChild('RemoteEvent')
	if re and re:IsA('RemoteEvent') then return re end
	for _, v in remotes:GetDescendants() do
		if v:IsA('RemoteEvent') then return v end
	end
	return nil
end

local inFlight = false
function SilentAim.Install()
	if SilentAim.Installed then return true end
	if type(hookfunction) ~= 'function' then
		NYX.Notify(nil, 'silent aim: hookfunction missing', 5)
		return false
	end
	local probe = findProbeRemote()
	if not probe then
		NYX.Notify(nil, 'silent aim: no remote found', 5)
		return false
	end
	local orig = probe.FireServer
	if type(orig) ~= 'function' then return false end

	local wrapper = function(self, objectId, ftype, args, ...)
		if inFlight then
			return SilentAim._trueOriginal(self, objectId, ftype, args, ...)
		end
		inFlight = true
		pcall(function()
			if type(args) == 'table' then
				rewriteShot(args)
			end
		end)
		inFlight = false
		return SilentAim._trueOriginal(self, objectId, ftype, args, ...)
	end

	if type(newcclosure) == 'function' then
		local ok, cc = pcall(newcclosure, wrapper)
		if ok and type(cc) == 'function' then wrapper = cc end
	end

	local ok, trueOrig = pcall(hookfunction, orig, wrapper)
	if not ok or type(trueOrig) ~= 'function' then
		NYX.Notify(nil, 'silent aim: hook failed', 5)
		return false
	end
	SilentAim._trueOriginal = trueOrig
	SilentAim._restore = {Probe = probe, Orig = orig, Wrapper = wrapper}
	SilentAim.Installed = true
	return true
end

function SilentAim.Uninstall()
	if not SilentAim._restore then return end
	if type(restorefunction) == 'function' then
		pcall(restorefunction, SilentAim._restore.Orig)
	else
		pcall(hookfunction, SilentAim._restore.Wrapper, SilentAim._restore.Orig)
	end
	SilentAim._restore = nil
	SilentAim._trueOriginal = nil
	SilentAim.Installed = false
end

SilentAim.Cleanup = function()
	SilentAim.Uninstall()
end

-- fov circle
local fovCircle = Drawing.new('Circle')
fovCircle.Thickness = 1
fovCircle.Filled = false
fovCircle.Visible = false
NYX.AddDrawing(fovCircle)

NYX.Clean(NYX.Util.RunService.RenderStepped:Connect(function()
	fovCircle.Position = Util.ViewportCenter()
	fovCircle.Radius = flag('SilentFOV', 120)
	fovCircle.Color = flag('SilentFOVColor', Color3.fromRGB(120, 170, 255))
	fovCircle.Visible = flag('SilentAim', false) and flag('ShowFOV', true)
end))

NYX.Clean(NYX.Util.RunService.Heartbeat:Connect(function()
	if flag('SilentAim', false) then
		if not SilentAim.Installed then SilentAim.Install() end
		if os.clock() - Targeting.LastAcquire > Targeting.AcquireInterval then
			Targeting.LastAcquire = os.clock()
			if not Targeting.StickyValid(Targeting.Lock, (flag('SilentFOV', 120))^2, Util.ViewportCenter().X, Util.ViewportCenter().Y) then
				Targeting.Acquire({FovFlag = 'SilentFOV', HitboxFlag = 'SilentHitbox'})
			end
		end
	elseif SilentAim.Installed then
		SilentAim.Uninstall()
		Targeting.Clear()
	end
end))

table.insert(NYX.Modules, SilentAim)
NYX.SilentAim = SilentAim
return SilentAim
