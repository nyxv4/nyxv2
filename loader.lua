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

local identityFn = getthreadidentity or getidentity
local setIdentity = setthreadidentity or setidentity or
	setthreadcontext or set_thread_identity or
	(syn and syn.set_thread_identity)
if setIdentity then pcall(setIdentity, 8) end

-- 'Instance' is a PluginSecurity-tagged class userdata: once a game's
-- sandboxed function strips executor caps mid-boot, EVERY later index on
-- it dies with "lacking capability Plugin". Replace it with a plain
-- table whose members were bound while caps were still good - indexing a
-- table runs no capability check at all.
local function installInstanceProxy()
	local real = Instance
	if real == nil then return 0 end
	local bound = {}
	for _, m in {'new', 'fromExisting', 'fromExistingAsync'} do
		local ok, v = pcall(function() return real[m] end)
		if ok then bound[m] = v end
	end
	if bound.new == nil then return 0 end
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
	for _, env in {getrenv and getrenv(), getgenv and getgenv(),
		getfenv and getfenv(0), _G} do
		if type(env) == 'table' and pcall(rawset, env, 'Instance', proxy)
			and rawget(env, 'Instance') == proxy then
			touched = touched + 1
		end
	end
	return touched
end

local proxyEnvs = installInstanceProxy()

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
		' iproxy=' .. tostring(proxyEnvs) .. ']')
end
