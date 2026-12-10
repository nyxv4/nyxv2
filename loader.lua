repeat task.wait() until game:IsLoaded()

--//=================================\\--
--||   Variables you can customize    ||--
--\\=================================//--

local Hub = 'nyx'
local Folder = 'nyxv2'
local Repo = 'nyxv4/nyxv2'
local CommitFile = Folder .. '/commit.txt'
local AutoLoad = true -- writes an autoexec stub so the script re-injects on every new game

--//=================================\\--
--||      Re-execution guard         ||--
--\\=================================//--

if getgenv().NyxExecuted then
	return warn('[nyx] already executed')
end
getgenv().NyxExecuted = true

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

for _, folder in {Folder, Folder..'/src', Folder..'/profiles'} do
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
	local stub = 'loadstring(game:HttpGet("https://raw.githubusercontent.com/' .. Repo .. '/main/loader.lua", true))()'
	-- queue_on_teleport: executor-native API, fires the stub on the next
	-- place attach (in-game teleports); the rerun loader re-queues itself
	local queue = queue_on_teleport or queueonteleport or
		(syn and syn.queue_on_teleport) or
		(fluxus and fluxus.queue_on_teleport)
	if queue then pcall(queue, stub) end
	-- autoexec folder stubs: cover executors watching a workspace folder
	-- (both spellings, both extensions - some only glob *.luau)
	for _, dir in {'autoexec', 'auto-execute'} do
		pcall(function()
			if not isfolder(dir) then makefolder(dir) end
			writefile(dir .. '/nyx.lua', stub)
			writefile(dir .. '/nyx.luau', stub)
		end)
	end
end

--//=================================\\--
--||         Script Loader           ||--
--\\=================================//--

local setIdentity = setthreadidentity or setidentity or
	setthreadcontext or set_thread_identity or
	(syn and syn.set_thread_identity)
if setIdentity then pcall(setIdentity, 8) end

local function loadUE()
	return pcall(function()
		loadstring(downloadFile(Folder..'/src/ue.lua'), 'nyx-ue')()
	end)
end

local okUE, errUE = loadUE()
if not okUE then
	-- a truncated/corrupt cached download survives forever otherwise -
	-- drop it and refetch once before giving up
	pcall(function() delfile(Folder..'/src/ue.lua') end)
	okUE, errUE = loadUE()
end

if not okUE then
	warn('[nyx] failed to boot: ' .. tostring(errUE))
end
