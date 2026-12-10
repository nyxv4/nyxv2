--[=[ NYX // RIVALS — core bootstrap ]=]
if shared.NYX_LOADED then return end

local function download(path)
	if shared.NYX_DOWNLOAD then return shared.NYX_DOWNLOAD('nyxv2/'..path) end
	local base = 'https://raw.githubusercontent.com/nyxv4/nyxv2/'..(shared.NYX_COMMIT or 'main')..'/'
	return game:HttpGet(base..path, true)
end

local NYX = {
	Version = '1.0.0',
	Flags = {},
	Modules = {},
	Connections = {},
	DrawingObjects = {},
	Loaded = false,
}
getgenv().NYX = NYX
shared.NYX = NYX

NYX.Load = function(path)
	local src = download(path)
	local fn, err = loadstring(src, 'nyx-'..path)
	if not fn then warn('[NYX] failed to load '..path..': '..tostring(err)) return nil end
	local ok, res = pcall(fn, NYX)
	if not ok then warn('[NYX] error in '..path..': '..tostring(res)) return nil end
	return res
end

NYX.Clean = function(conn)
	table.insert(NYX.Connections, conn)
	return conn
end

NYX.AddDrawing = function(d)
	table.insert(NYX.DrawingObjects, d)
	return d
end

NYX.Notify = function(_, text, duration)
	if NYX.UI and NYX.UI.Notify then
		NYX.UI:Notify(text, duration or 3)
	else
		print('[NYX] '..tostring(text))
	end
end

shared.NYX_UNLOAD = function()
	for _, conn in NYX.Connections do pcall(function() conn:Disconnect() end) end
	for _, d in NYX.DrawingObjects do pcall(function() d:Remove() end) end
	for _, mod in NYX.Modules do
		if mod.Cleanup then pcall(mod.Cleanup) end
	end
	if NYX.UI and NYX.UI.Unload then pcall(function() NYX.UI:Unload() end) end
	table.clear(NYX.Connections)
	table.clear(NYX.DrawingObjects)
	table.clear(NYX.Flags)
	shared.NYX_LOADED = false
end

-- only boot inside Rivals (main place + sub places use same internals)
local util = NYX.Load('src/util.lua')
NYX.Util = util
NYX.UI = NYX.Load('src/ui.lua')
if not NYX.UI then return end

NYX.Load('src/targeting.lua')
NYX.Load('src/silentaim.lua')
NYX.Load('src/aimassist.lua')
NYX.Load('src/triggerbot.lua')
NYX.Load('src/weapons.lua')
NYX.Load('src/esp.lua')
NYX.Load('src/movement.lua')
NYX.Load('src/settings.lua')

shared.NYX_LOADED = true
NYX.Loaded = true
NYX.Notify(nil, 'NYX loaded — '..tostring(util and util.IsRivals() and 'Rivals detected' or 'running generic'), 4)
