repeat task.wait() until game:IsLoaded()

local isfile = isfile or function(file)
	local suc, res = pcall(function() return readfile(file) end)
	return suc and res ~= nil and res ~= ''
end
local delfile = delfile or function(file) writefile(file, '') end

local function downloadFile(path, func)
	if not isfile(path) then
		local suc, res = pcall(function()
			return game:HttpGet('https://raw.githubusercontent.com/nyxv4/nyxv2/'..readfile('nyxv2/commit.txt')..'/'..select(1, path:gsub('nyxv2/', ''))..'?x='..tostring(math.floor(tick() * 1000)), true)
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

for _, folder in {'nyxv2', 'nyxv2/src', 'nyxv2/profiles'} do
	if not isfolder(folder) then makefolder(folder) end
end

if not isfile('nyxv2/commit.txt') then
	writefile('nyxv2/commit.txt', 'main')
end

wipeFolder('nyxv2')
wipeFolder('nyxv2/src')

local commit = readfile('nyxv2/commit.txt')
local _, latestCommit = pcall(function()
	local res = game:HttpGet('https://api.github.com/repos/nyxv4/nyxv2/commits/main?x='..tostring(math.floor(tick() * 1000)), true)
	return game:GetService('HttpService'):JSONDecode(res).sha
end)
if type(latestCommit) == 'string' and #latestCommit == 40 then
	commit = latestCommit
	writefile('nyxv2/commit.txt', commit)
end

shared.NYX_COMMIT = commit
shared.NYX_DOWNLOAD = downloadFile

-- UE's VM touches Instance with Plugin-level capability - executors that
-- run threads at a lower identity kill it with "lacking capability
-- Plugin". Raise through every setter the executor exposes.
local identityFn = getthreadidentity or getidentity
local setters = {}
for _, f in {setthreadidentity, setidentity, setthreadcontext,
	set_thread_identity, syn and syn.set_thread_identity} do
	if type(f) == 'function' then setters[#setters + 1] = f end
end
local function setIdentity(n)
	for _, f in setters do pcall(f, n) end
end

-- Find an identity level that actually has Instance access - some
-- executors report a level without granting the caps behind it.
local function probeInstance()
	return pcall(function()
		local f = Instance.new('Folder')
		f:Destroy()
	end)
end
local bestIdent
for lvl = 8, 1, -1 do
	setIdentity(lvl)
	if probeInstance() then bestIdent = lvl break end
end
setIdentity(bestIdent or 8)

-- Threads spawned via coroutine/task don't inherit a raised identity on
-- every executor - UE's VM runs on such threads, so wrap the factories
-- during boot and re-raise inside each new thread.
local function hoistIdentity(f)
	local pin = setters[1]
	return function(...)
		if pin then pcall(pin, bestIdent or 8) end
		return f(...)
	end
end

local function trySet(t, k, v)
	if type(t) ~= 'table' then return false end
	if pcall(function() t[k] = v end) and t[k] == v then return true end
	local ok = pcall(rawset, t, k, v)
	return ok and rawget(t, k) == v
end

local gspawn, gdelay = spawn, delay
local cwrap, ccreate = coroutine.wrap, coroutine.create
local tspawn, tdefer, tdelay = task.spawn, task.defer, task.delay
local sti, si = setthreadidentity, setidentity
local syn_sti = syn and syn.set_thread_identity
local env0 = getfenv and getfenv(0) or _G
local patched = 0
patched = patched + (trySet(coroutine, 'wrap', function(f, ...) return cwrap(hoistIdentity(f), ...) end) and 1 or 0)
patched = patched + (trySet(coroutine, 'create', function(f, ...) return ccreate(hoistIdentity(f), ...) end) and 1 or 0)
patched = patched + (trySet(task, 'spawn', function(f, ...) return tspawn(hoistIdentity(f), ...) end) and 1 or 0)
patched = patched + (trySet(task, 'defer', function(f, ...) return tdefer(hoistIdentity(f), ...) end) and 1 or 0)
patched = patched + (trySet(task, 'delay', function(t, f, ...) return tdelay(t, hoistIdentity(f), ...) end) and 1 or 0)
if gspawn then patched = patched + (trySet(env0, 'spawn', task.spawn) and 1 or 0) end
if gdelay then patched = patched + (trySet(env0, 'delay', task.delay) and 1 or 0) end
-- UE's interpreted code may call setthreadidentity itself - clamp any
-- lowering during boot so nothing drops back below the working level
local function clampIdentity(fn)
	return function(n) return fn(math.max(tonumber(n) or 0, bestIdent or 8)) end
end
if sti then patched = patched + (trySet(env0, 'setthreadidentity', clampIdentity(sti)) and 1 or 0) end
if si then patched = patched + (trySet(env0, 'setidentity', clampIdentity(si)) and 1 or 0) end
if syn_sti then patched = patched + (trySet(syn, 'set_thread_identity', clampIdentity(syn_sti)) and 1 or 0) end

-- 'Instance' is a PluginSecurity-tagged class userdata: once a game's
-- sandboxed function strips executor caps mid-boot, EVERY later index on
-- it dies with "lacking capability Plugin". Replace it with a plain
-- table whose members were bound while caps were still good - indexing a
-- table runs no capability check at all.
local function installInstanceProxy()
	local real = Instance
	if real == nil then return false, 0 end
	local bound = {}
	for _, m in {'new', 'fromExisting', 'fromExistingAsync'} do
		local ok, v = pcall(function() return real[m] end)
		if ok then bound[m] = v end
	end
	if bound.new == nil then return false, 0 end
	local proxy = setmetatable({}, {
		__index = function(_, k)
			local ok, v = pcall(function() return real[k] end)
			return ok and v or bound[k]
		end,
		__newindex = function() end,
		__metatable = false,
	})
	for k, v in pairs(bound) do proxy[k] = v end
	local touched = 0
	for _, env in {getrenv and getrenv(), getgenv and getgenv(), env0, _G} do
		if type(env) == 'table' and pcall(rawset, env, 'Instance', proxy)
			and rawget(env, 'Instance') == proxy then
			touched = touched + 1
		end
	end
	return touched > 0, touched
end

local proxyOk, proxyEnvs = installInstanceProxy()

local function loadUE()
	return pcall(function()
		local fn = assert(loadstring(downloadFile('nyxv2/src/ue.lua'), 'nyx-ue'))
		fn()
	end)
end

local okUE, errUE = loadUE()
if not okUE then
	-- a truncated/corrupt cached download survives forever otherwise -
	-- drop it and refetch once before giving up on UE
	pcall(function() delfile('nyxv2/src/ue.lua') end)
	okUE, errUE = loadUE()
end

pcall(function()
	coroutine.wrap, coroutine.create = cwrap, ccreate
	task.spawn, task.defer, task.delay = tspawn, tdefer, tdelay
	if gspawn then spawn = gspawn end
	if gdelay then delay = gdelay end
	if sti then setthreadidentity = sti end
	if si then setidentity = si end
	if syn_sti then syn.set_thread_identity = syn_sti end
end)

local env = getgenv and getgenv() or _G
local ctl = env and env['Unnamed Enhancements - discord.gg/enhancements']
local ueFailed = (not okUE)
	or (type(ctl) ~= 'table')
	or ctl.error ~= nil
	or ctl.stopped == true

if ueFailed then
	local reason
	if not okUE then
		reason = tostring(errUE)
	elseif type(ctl) ~= 'table' then
		reason = 'no control table'
	else
		reason = tostring(ctl.error or 'stopped')
	end
	warn('[nyx] UE failed to boot (' .. reason .. ') [buffer=' ..
		type(buffer) .. ' bit32=' .. type(bit32) ..
		' loadstring=' .. type(loadstring) ..
		' ident=' .. tostring(identityFn and select(2, pcall(identityFn)) or '?') ..
		' probe=' .. tostring(bestIdent) ..
		' iproxy=' .. tostring(proxyEnvs) ..
		' thr_patch=' .. tostring(patched) .. ']')
end
