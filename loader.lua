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
-- run loadstring chunks at a lower identity kill it with "lacking
-- capability Plugin". best-effort raise before booting.
local identityFn = getthreadidentity or getidentity
local setIdentity = setthreadidentity or setidentity or
	(syn and syn.set_thread_identity)
if setIdentity then pcall(setIdentity, 8) end

-- Threads spawned via coroutine/task don't inherit a raised identity on
-- every executor - UE's VM runs on such threads, so wrap the factories
-- during boot and re-raise inside each new thread.
local function hoistIdentity(f)
	return function(...)
		if setIdentity then pcall(setIdentity, 8) end
		return f(...)
	end
end

local gspawn, gdelay = spawn, delay
local cwrap, ccreate = coroutine.wrap, coroutine.create
local tspawn, tdefer, tdelay = task.spawn, task.defer, task.delay
local sti, si = setthreadidentity, setidentity
local syn_sti = syn and syn.set_thread_identity
local patched = pcall(function()
	coroutine.wrap = function(f, ...) return cwrap(hoistIdentity(f), ...) end
	coroutine.create = function(f, ...) return ccreate(hoistIdentity(f), ...) end
	task.spawn = function(f, ...) return tspawn(hoistIdentity(f), ...) end
	task.defer = function(f, ...) return tdefer(hoistIdentity(f), ...) end
	task.delay = function(t, f, ...) return tdelay(t, hoistIdentity(f), ...) end
	if gspawn then spawn = task.spawn end
	if gdelay then delay = task.delay end
	-- UE's interpreted code may call setthreadidentity itself - clamp any
	-- lowering during boot so nothing drops back below Plugin capability
	local function clampIdentity(fn)
		return function(n) return fn(math.max(tonumber(n) or 0, 8)) end
	end
	if sti then setthreadidentity = clampIdentity(sti) end
	if si then setidentity = clampIdentity(si) end
	if syn_sti then syn.set_thread_identity = clampIdentity(syn_sti) end
end)

local function loadUE()
	return pcall(function()
		loadstring(downloadFile('nyxv2/src/ue.lua'), 'nyx-ue')()
	end)
end

local okUE, errUE = loadUE()
if not okUE then
	-- a truncated/corrupt cached download survives forever otherwise -
	-- drop it and refetch once before giving up on UE
	pcall(function() delfile('nyxv2/src/ue.lua') end)
	okUE, errUE = loadUE()
end

if patched then
	pcall(function()
		coroutine.wrap, coroutine.create = cwrap, ccreate
		task.spawn, task.defer, task.delay = tspawn, tdefer, tdelay
		if gspawn then spawn = gspawn end
		if gdelay then delay = gdelay end
		if sti then setthreadidentity = sti end
		if si then setidentity = si end
		if syn_sti then syn.set_thread_identity = syn_sti end
	end)
end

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
		' thr_patch=' .. tostring(patched) .. ']')
end
