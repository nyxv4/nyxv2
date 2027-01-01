--//=================================\\--
--||      Early console guards       ||--
--\\=================================//--
--
-- Run these before IsLoaded: the game can spam Clouds, Replicate and
-- MaterialService messages while the map is still streaming in. These
-- guards are build-agnostic, so UE and Yabujin inherit the same fixes.

local likelyRivals = game.GameId == 6035872082 or game.GameId == 0
if likelyRivals and not getgenv().NyxCloudGuardV2 then
	getgenv().NyxCloudGuardV2 = true
	local watched = {}
	local guard
	local function enforceClouds()
		local terrain = workspace:FindFirstChildOfClass('Terrain')
		if not terrain then return end
		local active
		for _, inst in terrain:GetChildren() do
			if inst.ClassName == 'Clouds' and inst.Enabled then
				active = inst
				break
			end
		end
		local ok, descendants = pcall(function() return game:GetDescendants() end)
		if not ok or type(descendants) ~= 'table' then return end
		for _, inst in descendants do
			if inst.ClassName == 'Clouds' then
				if not watched[inst] then guard(inst) end
				if inst.Parent ~= terrain then
					pcall(function() inst.Parent = terrain end)
				end
				if inst.Enabled then
					if not active then
						active = inst
					elseif inst ~= active then
						pcall(function() inst.Enabled = false end)
					end
				end
			end
		end
	end
	guard = function(inst)
		if inst.ClassName ~= 'Clouds' or watched[inst] then return end
		watched[inst] = true
		inst.AncestryChanged:Connect(function() task.defer(enforceClouds) end)
		inst.Destroying:Connect(function() watched[inst] = nil end)
		task.defer(enforceClouds)
	end
	game.DescendantAdded:Connect(guard)
	task.defer(enforceClouds)
	task.delay(5, enforceClouds)
	task.delay(15, enforceClouds)
end

if likelyRivals and not getgenv().NyxReplicateDrain then
	getgenv().NyxReplicateDrain = true
	local drained = setmetatable({}, {__mode = 'k'})
	local function isFighterReplicate(inst)
		local fighter = inst.Parent
		local replication = fighter and fighter.Parent
		local remotes = replication and replication.Parent
		return inst:IsA('RemoteEvent') and inst.Name == 'Replicate'
			and fighter and fighter.Name == 'Fighter'
			and replication and replication.Name == 'Replication'
			and remotes and remotes.Name == 'Remotes'
			and remotes.Parent == game:GetService('ReplicatedStorage')
	end
	local function drain(inst)
		if not isFighterReplicate(inst) or drained[inst] then return end
		drained[inst] = inst.OnClientEvent:Connect(function() end)
	end
	game.DescendantAdded:Connect(function(inst)
		if inst:IsA('RemoteEvent') then drain(inst) end
	end)
	local ok, descendants = pcall(function() return game:GetDescendants() end)
	if ok and type(descendants) == 'table' then
		for _, inst in descendants do
			if inst:IsA('RemoteEvent') then drain(inst) end
		end
	end
end

local nyxLastStatus
local function nyxStatus(msg)
	nyxLastStatus = tostring(msg)
	print('[nyx] ' .. nyxLastStatus)
end

if likelyRivals and not getgenv().NyxConsoleGuard then
	getgenv().NyxConsoleGuard = true
	local logService = game:GetService('LogService')
	local noise = {
		'Cloud instance must exist under Terrain node in workspace to be visible',
		'Remote event invocation queue exhausted for ReplicatedStorage.Remotes.Replication.Fighter.Replicate',
		'Remote event invocation discarded for ReplicatedStorage.Remotes.Replication.Fighter.Replicate',
		'Failed to load MaterialService.',
		'PBR textures may not be visible in game.',
		'Maximum event re-entrancy depth exceeded for ScriptContext.Error',
	}
	local clearing = false
	local function noisy(message)
		message = tostring(message)
		-- our own reprints must never count as noise or clear() loops forever
		if message:sub(1, 6) == '[nyx] ' then return false end
		if message:find('LocalScript3', 1, true)
			and (message:find('LPH:', 1, true) or message:find('ReplicatedFirst', 1, true)) then
			return true
		end
		for _, text in noise do
			if message:find(text, 1, true) then return true end
		end
		return false
	end
	local function clear()
		pcall(function() logService:ClearOutput() end)
		-- ClearOutput wipes everything, including our own status lines -
		-- reprint the last one so the console always shows the latest state
		if nyxLastStatus then print('[nyx] ' .. nyxLastStatus) end
	end
	local function clearSoon()
		if clearing then return end
		clearing = true
		task.defer(function()
			clearing = false
			clear()
		end)
	end
	pcall(function()
		logService.MessageOut:Connect(function(message)
			if noisy(message) then clearSoon() end
		end)
	end)
	-- capture every script error to a file so failures can be diagnosed
	-- after the fact (crash wipes console state)
	local errFile = 'nyxv2/script_errors.txt'
	pcall(function()
		game:GetService('ScriptContext').Error:Connect(function(message, trace)
			if noisy(message) or noisy(trace) then clearSoon() end
			if type(appendfile) == 'function' then
				pcall(appendfile, errFile,
					os.date('%H:%M:%S') .. ' | ' .. tostring(message) .. ' | ' .. tostring(trace) .. '\n')
			end
		end)
	end)
	-- engine-side errors (MaterialService, asset fetch) never fire MessageOut
	-- or ScriptContext.Error, so they can only be removed by periodic clears
	task.spawn(function()
		while true do
			task.wait(2)
			clear()
		end
	end)
	clear()
end

repeat task.wait() until game:IsLoaded()

-- only boot inside Rivals (universe 6035872082) - leaving the game and
-- joining anything else must not inject
if game.GameId ~= 6035872082 then
	return warn('[nyx] not rivals - skipping inject')
end

--//=================================\\--
--||   Variables you can customize    ||--
--\\=================================//--

local Hub = 'nyx'
local Folder = 'nyxv2'
local Repo = 'nyxv4/nyxv2'
local CommitFile = Folder .. '/commit.txt'
local AutoLoad = true -- writes an autoexec stub so the script re-injects on every new Rivals game

--//=================================\\--
--||   Re-execution / build switch   ||--
--\\=================================//--
--
-- The autoexec + teleport stubs set __NyxAuto so their reruns reboot the
-- saved build silently; a manual inject unloads any running build and
-- reopens the picker - that's how you switch UE <-> Yabujin.

local isAuto = getgenv().__NyxAuto == true
getgenv().__NyxAuto = nil

local ueStateKeys = {'Options', 'Toggles', 'UE_LOADED', 'Unnamed Enhancements - discord.gg/enhancements'}
local function clearUeState()
	for _, key in ueStateKeys do
		getgenv()[key] = nil
	end
end

local function unloadBuilds()
	for _, key in {'YabujinRecovered', 'KiciaRebuild', 'NyxRuntime', 'Library', 'SaveManager', 'ThemeManager', 'ObsidianThemeManager'} do
		pcall(function()
			local obj = getgenv()[key]
			if obj and obj.Unload then obj:Unload() end
		end)
		getgenv()[key] = nil
	end
	clearUeState()
	local hui
	pcall(function() hui = (gethui and gethui()) or game:GetService('CoreGui') end)
	if hui then
		for _, gui in hui:GetChildren() do
			if gui.Name == 'nyx-picker' then pcall(function() gui:Destroy() end) end
		end
	end
end

local forcePick = not isAuto
if getgenv().NyxExecuted then
	unloadBuilds()
end
getgenv().NyxExecuted = true
getgenv().NyxGen = (getgenv().NyxGen or 0) + 1
local gen = getgenv().NyxGen

--//=================================\\--
--||      Filesystem helpers         ||--
--\\=================================//--

local isfile = isfile or function(file)
	local suc, res = pcall(function() return readfile(file) end)
	return suc and res ~= nil and res ~= ''
end
local delfile = delfile or function(file) writefile(file, '') end

local function downloadFile(path, func)
	if not isfile(path) then
		local suc, res = pcall(function()
			return game:HttpGet('https://raw.githubusercontent.com/'..Repo..'/'..readfile(CommitFile)..'/'..select(1, path:gsub(Folder..'/', ''))..'?x='..tostring(math.floor(tick() * 1000)), true)
		end)
		if not suc or res == '404: Not Found' then
			error(res)
		end
		if path:find('.lua') then
			res = '--This watermark is used to delete the file if its cached, remove it to make the file persist after nyx updates.\n'..res
		end
		writefile(path, res)
	end
	return (func or readfile)(path)
end

local function wipeFolder(path)
	if not isfolder(path) then return end
	for _, file in listfiles(path) do
		if file:find('loader') then continue end
		if isfile(file) and select(1, readfile(file):find('--This watermark is used to delete the file if its cached, remove it to make the file persist after nyx updates.')) == 1 then
			delfile(file)
		end
	end
end

--//=================================\\--
--||          Update check           ||--
--\\=================================//--

for _, folder in {Folder, Folder..'/src', Folder..'/profiles', Folder..'/configs'} do
	if not isfolder(folder) then makefolder(folder) end
end

if not isfile(CommitFile) then
	writefile(CommitFile, 'main')
end

wipeFolder(Folder)
wipeFolder(Folder..'/src')

local commit = readfile(CommitFile)
local _, latestCommit = pcall(function()
	local res = game:HttpGet('https://api.github.com/repos/'..Repo..'/commits/main?x='..tostring(math.floor(tick() * 1000)), true)
	return game:GetService('HttpService'):JSONDecode(res).sha
end)
if type(latestCommit) == 'string' and #latestCommit == 40 then
	commit = latestCommit
	writefile(CommitFile, commit)
end

shared.NYX_COMMIT = commit
shared.NYX_DOWNLOAD = downloadFile

--//=================================\\--
--||           Auto load             ||--
--\\=================================//--

if AutoLoad then
	local boot = 'if game.GameId == 6035872082 then getgenv().__NyxAuto = true; ' ..
		'loadstring(game:HttpGet("https://raw.githubusercontent.com/' .. Repo .. '/main/loader.lua", true))() end'
	-- queue_on_teleport: executor-native API, fires on the next place attach
	-- (in-game teleports); the queued payload re-arms itself through
	-- __NyxQueueStub so the chain survives hops through non-Rivals games
	local queued = 'if getgenv().__NyxQueueStub then getgenv().__NyxQueueStub() end ' .. boot
	getgenv().__NyxQueueStub = function()
		local queue = queue_on_teleport or queueonteleport or
			(syn and syn.queue_on_teleport) or
			(fluxus and fluxus.queue_on_teleport)
		if queue then pcall(queue, queued) end
	end
	getgenv().__NyxQueueStub()
	-- autoexec folder stubs: cover executors watching a workspace folder
	-- (both spellings, both extensions - some only glob *.luau)
	for _, dir in {'autoexec', 'auto-execute'} do
		pcall(function()
			if not isfolder(dir) then makefolder(dir) end
			writefile(dir .. '/nyx.lua', boot)
			writefile(dir .. '/nyx.luau', boot)
		end)
	end
end

--//=================================\\--
--||         Script Loader           ||--
--\\=================================//--

-- Volcano (ex-Electron) hard-crashes inside setthreadidentity - a process
-- fault, so pcall can't guard it. Neuter every alias in each reachable env
-- so neither this loader nor the builds' own identity calls reach the real
-- implementation; Volcano's default thread caps are already elevated enough.
local execName = ''
local function noteExecName(value)
	if type(value) == 'string' and value ~= '' then
		execName = execName ~= '' and execName .. ' ' .. value or value
	end
end
if identifyexecutor then
	local ok, name, version = pcall(identifyexecutor)
	if ok then
		noteExecName(name)
		noteExecName(version)
	end
end
if getexecutorname then
	local ok, name = pcall(getexecutorname)
	if ok then noteExecName(name) end
end
execName = execName:lower()
local identityBlocked = execName:find('volcano', 1, true) ~= nil
	or execName:find('electron', 1, true) ~= nil
	or execName:find('potassium', 1, true) ~= nil
if identityBlocked then
	local noop = function() end
	local envs = {_G, getgenv and getgenv()}
	local okEnv, fenv0 = pcall(getfenv, 0)
	if okEnv then envs[#envs + 1] = fenv0 end
	for _, env in envs do
		if type(env) == 'table' then
			env.setthreadidentity = noop
			env.setidentity = noop
			env.setthreadcontext = noop
			env.set_thread_identity = noop
		end
	end
	if type(syn) == 'table' then syn.set_thread_identity = noop end
end

local setIdentity = not identityBlocked and (setthreadidentity or setidentity or
	setthreadcontext or set_thread_identity or
	(syn and syn.set_thread_identity))
if setIdentity then pcall(setIdentity, 8) end

-- build picker: manual injects always choose UE or Yabujin; autoexec and
-- teleport reruns reuse the saved choice in nyxv2/build.txt. Defaults to
-- UE when no gui container exists.
local BuildFile = Folder .. '/build.txt'
local build = (not forcePick and isfile(BuildFile)) and readfile(BuildFile) or nil
if build ~= 'UE' and build ~= 'Yabujin' then build = nil end

if not build then
	local gui = Instance.new('ScreenGui')
	gui.Name = 'nyx-picker'
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 1e6
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	pcall(function()
		(protectgui or (syn and syn.protect_gui) or function() end)(gui)
	end)
	local parented = pcall(function()
		gui.Parent = (gethui and gethui()) or game:GetService('CoreGui')
	end)
	if not (parented and gui.Parent) then
		parented = pcall(function()
			gui.Parent = game:GetService('Players').LocalPlayer:WaitForChild('PlayerGui')
		end)
	end

	if parented and gui.Parent then
		local accent = Color3.fromRGB(139, 92, 246)
		local accent2 = Color3.fromRGB(56, 189, 248)

		local frame = Instance.new('Frame')
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Position = UDim2.fromScale(0.5, 0.5)
		frame.Size = UDim2.fromOffset(380, 210)
		frame.BackgroundColor3 = Color3.fromRGB(13, 13, 18)
		frame.BorderSizePixel = 0
		frame.ClipsDescendants = true
		frame.Parent = gui
		Instance.new('UICorner', frame).CornerRadius = UDim.new(0, 10)
		local frameStroke = Instance.new('UIStroke')
		frameStroke.Color = Color3.fromRGB(46, 46, 58)
		frameStroke.Thickness = 1
		frameStroke.Parent = frame
		local bg = Instance.new('UIGradient')
		bg.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(22, 22, 30)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(11, 11, 16)),
		})
		bg.Rotation = 90
		bg.Parent = frame

		local bar = Instance.new('Frame')
		bar.Size = UDim2.new(1, 0, 0, 3)
		bar.BorderSizePixel = 0
		bar.BackgroundColor3 = Color3.new(1, 1, 1)
		bar.Parent = frame
		local barGrad = Instance.new('UIGradient')
		barGrad.Color = ColorSequence.new(accent, accent2)
		barGrad.Parent = bar

		local title = Instance.new('TextLabel')
		title.Size = UDim2.new(1, 0, 0, 30)
		title.Position = UDim2.fromOffset(0, 22)
		title.BackgroundTransparency = 1
		title.RichText = true
		title.Text = '<font color="#8B5CF6">N</font><font color="#38BDF8">Y</font><font color="#FFFFFF">X</font>'
		title.TextColor3 = Color3.fromRGB(255, 255, 255)
		title.Font = Enum.Font.GothamBold
		title.TextSize = 24
		title.Parent = frame

		local sub = Instance.new('TextLabel')
		sub.Size = UDim2.new(1, 0, 0, 16)
		sub.Position = UDim2.fromOffset(0, 56)
		sub.BackgroundTransparency = 1
		sub.Text = 'select a build to load'
		sub.TextColor3 = Color3.fromRGB(120, 120, 135)
		sub.Font = Enum.Font.Gotham
		sub.TextSize = 12
		sub.Parent = frame

		local picked
		local function addButton(text, desc, xScale, btnAccent)
			local b = Instance.new('TextButton')
			b.AnchorPoint = Vector2.new(0.5, 0)
			b.Position = UDim2.new(xScale, 0, 0, 90)
			b.Size = UDim2.fromOffset(160, 76)
			b.BackgroundColor3 = Color3.fromRGB(24, 24, 32)
			b.Text = ''
			b.BorderSizePixel = 0
			b.AutoButtonColor = false
			local bCorner = Instance.new('UICorner', b)
			bCorner.CornerRadius = UDim.new(0, 8)
			local bStroke = Instance.new('UIStroke')
			bStroke.Color = Color3.fromRGB(48, 48, 62)
			bStroke.Thickness = 1
			bStroke.Parent = b

			local bTitle = Instance.new('TextLabel')
			bTitle.Size = UDim2.new(1, 0, 0, 26)
			bTitle.Position = UDim2.fromOffset(0, 14)
			bTitle.BackgroundTransparency = 1
			bTitle.Text = text
			bTitle.TextColor3 = btnAccent
			bTitle.Font = Enum.Font.GothamBold
			bTitle.TextSize = 17
			bTitle.Parent = b

			local bDesc = Instance.new('TextLabel')
			bDesc.Size = UDim2.new(1, -16, 0, 26)
			bDesc.Position = UDim2.fromOffset(8, 42)
			bDesc.BackgroundTransparency = 1
			bDesc.Text = desc
			bDesc.TextColor3 = Color3.fromRGB(110, 110, 125)
			bDesc.Font = Enum.Font.Gotham
			bDesc.TextSize = 11
			bDesc.TextWrapped = true
			bDesc.Parent = b

			b.MouseEnter:Connect(function()
				b.BackgroundColor3 = Color3.fromRGB(32, 32, 44)
				bStroke.Color = btnAccent
			end)
			b.MouseLeave:Connect(function()
				b.BackgroundColor3 = Color3.fromRGB(24, 24, 32)
				bStroke.Color = Color3.fromRGB(48, 48, 62)
			end)

			local function pick()
				picked = text
			end
			b.Activated:Connect(pick)
			b.MouseButton1Click:Connect(pick)
			b.Parent = frame
		end
		addButton('UE', 'unnamed enhancements', 0.27, accent)
		addButton('Yabujin', 'kicia build', 0.73, accent2)

		local footer = Instance.new('TextLabel')
		footer.Size = UDim2.new(1, 0, 0, 14)
		footer.Position = UDim2.new(0, 0, 1, -20)
		footer.BackgroundTransparency = 1
		footer.Text = 'nyx'
		footer.TextColor3 = Color3.fromRGB(70, 70, 84)
		footer.Font = Enum.Font.Gotham
		footer.TextSize = 10
		footer.Parent = frame

		repeat task.wait() until picked or getgenv().NyxGen ~= gen
		build = picked
	end
	gui:Destroy()
	if getgenv().NyxGen ~= gen then return end -- superseded by a newer inject
	if build ~= 'UE' and build ~= 'Yabujin' then build = 'UE' end
	writefile(BuildFile, build)
end
getgenv().NyxBuild = build

-- memory heartbeat: native crashes leave no lua trace, so log heap usage
-- every 20s - the last entries before a crash show the leak rate
task.spawn(function()
	local memFile = Folder .. '/memlog.txt'
	pcall(function() writefile(memFile, '') end)
	while true do
		task.wait(20)
		if getgenv().NyxGen ~= gen then break end
		pcall(function()
			local heap = math.floor(collectgarbage('count') / 1024)
			local total = '?'
			pcall(function()
				total = math.floor(game:GetService('Stats'):GetTotalMemoryUsageMb())
			end)
			if type(appendfile) == 'function' then
				appendfile(memFile, os.date('%H:%M:%S') .. ' luaheap=' .. heap .. 'MB total=' .. total .. 'MB\n')
			end
		end)
	end
end)

local target, chunk = Folder..'/src/ue.lua', 'nyx-ue'
if build == 'Yabujin' then
	target, chunk = Folder..'/src/yabujin.lua', 'nyx-yabujin'
else
	clearUeState()
end

local StatusFile = Folder .. '/status.txt'
local function stage(msg)
	nyxStatus(msg)
	pcall(function() writefile(StatusFile, tostring(msg) .. '\n') end)
end

local function loadTarget()
	return pcall(function()
		stage(build .. ': downloading')
		local src = downloadFile(target)
		-- native-compiling a ~500k-line chunk can exceed the executor's script
		-- budget or fault its compiler; the VM works identically without it
		src = src:gsub('%-%-!native', '--', 1)
		stage(build .. ': compiling')
		local fn, cerr = loadstring(src, chunk)
		if not fn then error(cerr or 'loadstring returned nil') end
		stage(build .. ': running')
		getgenv().NyxRuntime = fn()
	end)
end

-- spawn the boot: executor main threads can be non-resumable for task.wait,
-- and a spawned thread also isolates the build's 15s-timeout from the loader
task.spawn(function()
	local okBoot, errBoot = loadTarget()
	if not okBoot then
		-- a truncated/corrupt cached download survives forever otherwise -
		-- drop it and refetch once before giving up
		pcall(function() delfile(target) end)
		okBoot, errBoot = loadTarget()
	end

	if okBoot and build == 'UE' then
		local runtime = getgenv().NyxRuntime
		if type(runtime) == 'table' and (runtime.error ~= nil or runtime.status == 'error' or runtime.stopped == true) then
			okBoot = false
			errBoot = runtime.error or runtime.status or 'UE stopped during boot'
		end
	end

	if not okBoot then
		nyxLastStatus = 'failed to boot: ' .. tostring(errBoot)
		pcall(function() writefile(StatusFile, 'FAILED: ' .. tostring(errBoot)) end)
		warn('[nyx] failed to boot: ' .. tostring(errBoot))
	else
		stage(build .. ' booted')
	end
end)

--//=================================\\--
--||     Configs folder + import     ||--
--\\=================================//--
--
-- nyxv2/configs is a drop-in folder: UE/Elevate-style configs
-- ({objects=[{type,idx,value}]}) placed there show up in UE's config
-- list and load natively; vape savedata ({Modules/Legit/Categories})
-- is converted into UE objects on load. Saving a config mirrors it
-- here too, and deleting one removes both copies.

local ConfigFolder = Folder .. '/configs'
pcall(function()
	if not isfolder(ConfigFolder) then makefolder(ConfigFolder) end
end)

-- vape option path -> UE idx (inverse of the nyx1 foreignMap)
local importMap = {
	ragebot_enabled = {Module = 'Killaura', Kind = 'module'},
	silent_toggle = {Module = 'SilentAim', Kind = 'module'},
	aimbot_toggle = {Module = 'AimAssist', Kind = 'module'},
	triggerbot_enabled = {Module = 'TriggerBot', Kind = 'module'},
	exploits_full_auto = {Module = 'AutoClicker', Kind = 'module'},
	movement_fly = {Module = 'Fly', Kind = 'module'},
	movement_velocity = {Module = 'Speed', Kind = 'module'},
	movement_noclip = {Module = 'Phase', Kind = 'module'},
	movement_double_jump_height = {Module = 'HighJump', Kind = 'module'},
	esp_name = {Module = 'NameTags', Kind = 'module'},
	esp_healthbar = {Module = 'Health', Kind = 'module'},
	esp_chams = {Module = 'Chams', Kind = 'module'},
	target_tracer = {Module = 'Tracers', Kind = 'module'},
	target_highlight = {Module = 'Killaura', Option = 'Show target', Kind = 'toggle'},
	anti_aim_enabled = {Module = 'SpinBot', Kind = 'module'},
	animation_player_enabled = {Module = 'AnimationPlayer', Kind = 'module'},
	chat_spam_enabled = {Module = 'ChatSpammer', Kind = 'module'},
	camera_fov_changer = {Module = 'FOV', Kind = 'module', Legit = true},
	atmosphere_enabled = {Module = 'Atmosphere', Kind = 'module', Legit = true},
	name_spoofer = {Module = 'Disguise', Kind = 'module', Legit = true},
	esp_box = {Module = 'ESP', Option = 'Bounding Box', Kind = 'toggle'},
	esp_fill = {Module = 'ESP', Option = 'Filled', Kind = 'toggle'},
	esp_skeleton = {Module = 'ESP', Option = 'Mode', Kind = 'const', Const = 'Skeleton'},
	esp_show_team = {Module = 'ESP', Option = 'Priority Only', Kind = 'invtoggle'},
	esp_distance = {Module = 'NameTags', Option = 'Distance', Kind = 'toggle'},
	silent_showfov = {Module = 'SilentAim', Option = 'Range Circle', Kind = 'toggle'},
	silent_fov_fill = {Module = 'SilentAim', Option = 'Circle Filled', Kind = 'toggle'},
	aimbot_showfov = {Module = 'AimAssist', Option = 'Range Circle', Kind = 'toggle'},
	aimbot_fov_fill = {Module = 'AimAssist', Option = 'Circle Filled', Kind = 'toggle'},
	silent_hitchance = {Module = 'SilentAim', Option = 'Hit Chance', Kind = 'slider'},
	silent_radius = {Module = 'SilentAim', Option = 'Range', Kind = 'slider'},
	aimbot_radius = {Module = 'AimAssist', Option = 'FOV', Kind = 'slider'},
	aimbot_smoothing = {Module = 'AimAssist', Option = 'Speed', Kind = 'slider'},
	movement_flyvalue = {Module = 'Fly', Option = 'Speed', Kind = 'slider'},
	movement_velocityvalue = {Module = 'Speed', Option = 'Speed', Kind = 'slider'},
	movement_double_jump_height_multiplier = {Module = 'HighJump', Option = 'Velocity', Kind = 'slider'},
	triggerbot_max_distance = {Module = 'TriggerBot', Option = 'Distance', Kind = 'slider'},
	triggerbot_shoot_delay = {Module = 'TriggerBot', Option = 'Next Shot Delay', Kind = 'slider'},
	exploits_firerate = {Module = 'AutoClicker', Option = 'CPS', Kind = 'slider'},
	lighting_number_ClockTime = {Module = 'TimeChanger', Option = 'Time', Kind = 'slider', Legit = true},
	camera_fov_changer_amount = {Module = 'FOV', Option = 'FOV', Kind = 'slider', Legit = true},
	animation_player_speed = {Module = 'AnimationPlayer', Option = 'Speed', Kind = 'slider'},
	targeting_part = {Module = 'AimAssist', Option = 'Part', Kind = 'dropdown'},
	targeting_visibleonly = {Module = 'SilentAim', Option = 'Targets', Kind = 'targets'},
	animation_player_value = {Module = 'AnimationPlayer', Option = 'Animation', Kind = 'dropdown'},
	ragebot_keybind = {Module = 'Killaura', Kind = 'bind'},
	silent_keybind = {Module = 'SilentAim', Kind = 'bind'},
	aimbot_keybind = {Module = 'AimAssist', Kind = 'bind'},
	triggerbot_keybind = {Module = 'TriggerBot', Kind = 'bind'},
	movement_flykeybind = {Module = 'Fly', Kind = 'bind'},
	movement_velocitykeybind = {Module = 'Speed', Kind = 'bind'},
	movement_noclipkeybind = {Module = 'Phase', Kind = 'bind'},
	animation_player_keybind = {Module = 'AnimationPlayer', Kind = 'bind'},
	MenuKeybind = {Kind = 'guibind'},
	esp_box_color1 = {Module = 'ESP', Option = 'Player Color', Kind = 'color'},
	esp_name_color1 = {Module = 'NameTags', Option = 'Player Color', Kind = 'color'},
	esp_chams_color = {Module = 'Chams', Option = 'Color', Kind = 'color'},
	esp_chams_color2 = {Module = 'Chams', Option = 'Outline Color', Kind = 'color'},
	silent_fill_color1 = {Module = 'SilentAim', Option = 'Circle Color', Kind = 'color'},
	aimbot_fill_color1 = {Module = 'AimAssist', Option = 'Circle Color', Kind = 'color'},
	target_tracer_customization = {Module = 'Tracers', Option = 'Player Color', Kind = 'color'},
	name_spoofer_name = {Module = 'Disguise', Option = 'Disguise', Kind = 'text', Legit = true},
	chat_spam_text = {Module = 'ChatSpammer', Option = 'Lines', Kind = 'textlist'},
}

local function convertVapeConfig(data)
	if type(data.Modules) ~= 'table' and type(data.Legit) ~= 'table' and type(data.Categories) ~= 'table' then
		return nil, 0
	end

	local objects, applied = {}, 0
	local function moduleTab(map)
		local tab = map.Legit and data.Legit or data.Modules
		return type(tab) == 'table' and tab[map.Module] or nil
	end

	for idx, map in importMap do
		local kind = map.Kind
		local object

		if kind == 'guibind' then
			local key = type(data.Keybind) == 'table' and data.Keybind[1] or nil
			if type(key) == 'string' and key ~= '' then
				object = {type = 'KeyPicker', idx = idx, key = key, mode = 'Toggle'}
			end
		else
			local m = moduleTab(map)
			if type(m) == 'table' then
				local opt = map.Option and type(m.Options) == 'table' and m.Options[map.Option] or nil

				if kind == 'module' then
					object = {type = 'Toggle', idx = idx, value = m.Enabled == true}
				elseif kind == 'bind' then
					local key = type(m.Bind) == 'table' and m.Bind[1] or nil
					if type(key) == 'string' and key ~= '' then
						object = {type = 'KeyPicker', idx = idx, key = key, mode = 'Toggle'}
					end
				elseif kind == 'toggle' and type(opt) == 'table' then
					object = {type = 'Toggle', idx = idx, value = opt.Enabled == true}
				elseif kind == 'invtoggle' and type(opt) == 'table' then
					object = {type = 'Toggle', idx = idx, value = opt.Enabled ~= true}
				elseif kind == 'const' and type(opt) == 'table' then
					object = {type = 'Toggle', idx = idx, value = opt.Value == map.Const}
				elseif kind == 'slider' and type(opt) == 'table' and tonumber(opt.Value) then
					object = {type = 'Slider', idx = idx, value = tostring(opt.Value)}
				elseif kind == 'dropdown' and type(opt) == 'table' then
					object = {type = 'Dropdown', idx = idx, mutli = false, value = opt.Value}
				elseif kind == 'text' and type(opt) == 'table' then
					object = {type = 'Input', idx = idx, text = tostring(opt.Value or '')}
				elseif kind == 'textlist' and type(opt) == 'table' and type(opt.List) == 'table' then
					local lines = {}
					for _, line in opt.List do
						lines[tostring(line)] = true
					end
					object = {type = 'Dropdown', idx = idx, mutli = true, value = lines}
				elseif kind == 'targets' and type(opt) == 'table' then
					object = {type = 'Toggle', idx = idx, value = opt.Walls == true}
				elseif kind == 'color' and type(opt) == 'table' then
					object = {type = 'ColorPicker', idx = idx,
						value = Color3.fromHSV(opt.Hue or 0, opt.Sat or 0, opt.Value or 0):ToHex(),
						transparency = 1 - (opt.Opacity or 1)}
				end
			end
		end

		if object then
			table.insert(objects, object)
			applied += 1
		end
	end

	return {objects = objects}, applied
end

task.spawn(function()
	if build ~= 'UE' then return end
	-- SaveManager is assigned inside the VM once the UI builds
	local elapsed = 0
	repeat
		task.wait(0.25)
		elapsed += 0.25
	until getgenv().SaveManager or elapsed > 60 or getgenv().NyxGen ~= gen
	if getgenv().NyxGen ~= gen then return end -- stale run, build was switched

	local saveManager = getgenv().SaveManager
	if not saveManager then return end

	local function notify(msg)
		pcall(function()
			if saveManager.Library and saveManager.Library.Notify then
				saveManager.Library:Notify(msg)
			end
		end)
	end
	local function configPath(name)
		return ConfigFolder .. '/' .. name .. '.json'
	end
	local function decode(path)
		local ok, data = pcall(function()
			return game:GetService('HttpService'):JSONDecode(readfile(path))
		end)
		return ok and type(data) == 'table' and data or nil
	end

	local rawLoad = saveManager.Load
	function saveManager:Load(configOrName)
		if type(configOrName) == 'string' then
			local path = configPath(configOrName)
			if isfile(path) then
				local data = decode(path)
				if not data then
					return false, 'decode error'
				end
				if type(data.objects) == 'table' then
					return rawLoad(self, data)
				end
				local converted, applied = convertVapeConfig(data)
				if converted then
					notify(string.format('Imported %d settings from %q', applied, configOrName))
					return rawLoad(self, converted)
				end
				return false, 'unsupported config format'
			end
		end
		return rawLoad(self, configOrName)
	end

	local rawSave = saveManager.Save
	function saveManager:Save(configName, noWrite)
		local ok, result = rawSave(self, configName, noWrite)
		if ok and not noWrite and type(result) == 'string' and type(configName) == 'string' then
			pcall(writefile, configPath(configName), result)
		end
		return ok, result
	end

	local rawDelete = saveManager.Delete
	function saveManager:Delete(configName)
		if type(configName) == 'string' and isfile(configPath(configName)) then
			pcall(delfile, configPath(configName))
		end
		return rawDelete(self, configName)
	end

	local rawRefresh = saveManager.RefreshConfigList
	function saveManager:RefreshConfigList()
		local list = rawRefresh(self) or {}
		local seen = {}
		for _, name in list do
			seen[name] = true
		end
		if listfiles then
			local ok, files = pcall(listfiles, ConfigFolder)
			if ok and type(files) == 'table' then
				for _, path in files do
					local name = tostring(path):gsub('\\', '/'):match('/([^/]+)%.json$')
					if name and not seen[name] then
						seen[name] = true
						table.insert(list, name)
					end
				end
				table.sort(list)
			end
		end
		return list
	end
end)

--//=================================\--
--||      Uninject button (UI)      ||--
--\=================================//--
--
-- The settings tab is built inside the VM, so its tab/groupbox
-- objects can't be reached. Instead we clone the config groupbox's
-- existing 'Save' button row (keeps the exact styling), retext it
-- to 'Uninject' and wire the click to Library:Unload().

task.spawn(function()
	if build ~= 'UE' then return end
	local elapsed = 0
	repeat
		task.wait(0.25)
		elapsed += 0.25
	until (getgenv().Library and getgenv().Library.ScreenGui) or elapsed > 60 or getgenv().NyxGen ~= gen
	if getgenv().NyxGen ~= gen then return end -- stale run, build was switched

	local library = getgenv().Library
	if not (library and library.ScreenGui) then return end
	local gui = library.ScreenGui

	local function isText(inst)
		return inst:IsA('TextLabel') or inst:IsA('TextButton')
	end
	local function findByText(root, text)
		for _, d in root:GetDescendants() do
			if isText(d) and d.Text == text then return d end
		end
	end
	-- returns the row element sitting directly inside a UIListLayout container, plus that container
	local function listItem(inst)
		local node = inst
		while node and node ~= gui do
			local parent = node.Parent
			if parent and parent:FindFirstChildOfClass('UIListLayout') then
				return node, parent
			end
			node = parent
		end
	end

	if findByText(gui, 'Uninject') then return end

	local anchor = findByText(gui, 'Config list') or findByText(gui, 'Config name') or findByText(gui, 'AutoloadLabel')
	if not anchor then return end

	local _, container = listItem(anchor)
	if not container then return end

	local buttonRow
	for _, child in container:GetChildren() do
		if findByText(child, 'Save') then
			buttonRow = child
			break
		end
	end
	if not buttonRow then return end

	local clone = buttonRow:Clone()
	for _, d in clone:GetDescendants() do
		if isText(d) and d.Text == 'Save' then
			d.Text = 'Uninject'
		end
	end
	clone.LayoutOrder = 1e6

	local done = false
	local function unload()
		if done then return end
		done = true
		getgenv().NyxExecuted = nil
		pcall(function() library:Unload() end)
	end
	local function wire(inst)
		if inst:IsA('TextButton') or inst:IsA('ImageButton') then
			inst.Activated:Connect(unload)
			inst.MouseButton1Click:Connect(unload)
		end
	end
	wire(clone)
	for _, d in clone:GetDescendants() do
		wire(d)
	end

	clone.Parent = container
end)
