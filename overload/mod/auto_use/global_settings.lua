local _M = {}

local SETTINGS_FILE = "tome.auto_use_tweaks.settings"
local LEGACY_FILE_PREFIX = "tome.auto_use_tweaks."

local cached_target = nil
local cached_disk = nil
local cached_legacy = {}

local function settingsTable()
	config.settings = config.settings or {}
	config.settings.tome = config.settings.tome or {}
	config.settings.tome.auto_use_tweaks = config.settings.tome.auto_use_tweaks or {}
	return config.settings.tome.auto_use_tweaks
end

local function readChunk(path, env)
	local f, err = loadfile(path)
	if not f then
		if fs and fs.exists and fs.exists(path) then
			print("[automatic_transmission] Could not load settings file: " .. tostring(err))
		end
		return nil
	end
	setfenv(f, env)
	local ok, err2 = pcall(f)
	if not ok then
		print("[automatic_transmission] Could not parse settings file: " .. tostring(err2))
		return nil
	end
	return env.tome.auto_use_tweaks
end

local function readLegacy(key)
	if cached_legacy[key] ~= nil then return cached_legacy[key] end
	local path = "/settings/" .. LEGACY_FILE_PREFIX .. key .. ".cfg"
	local parsed = readChunk(path, { tome = { auto_use_tweaks = {} } })
	local value
	if parsed then value = parsed[key] end
	cached_legacy[key] = value
	return value
end

local function readSettingsFile()
	local path = "/settings/" .. SETTINGS_FILE .. ".cfg"
	return readChunk(path, { tome = { auto_use_tweaks = {} } })
end

local function copyValue(v)
	if type(v) ~= "table" then return v end
	local out = {}
	for k, val in pairs(v) do out[k] = copyValue(val) end
	return out
end

--- Read options into config.settings, recovering from a replaced
--- config.settings.tome table. Values from the dedicated settings file take
--- precedence over legacy per-key settings files.
function _M.ensure(keys, defaults)
	local target = settingsTable()
	if target ~= cached_target then
		cached_target = target
		cached_legacy = {}
		cached_disk = readSettingsFile()

		for key in pairs(keys or {}) do
			if target[key] == nil then
				local legacy = readLegacy(key)
				if legacy ~= nil then target[key] = legacy end
			end
		end
		for key, default in pairs(defaults or {}) do
			if target[key] == nil then target[key] = default end
		end
	end
	if cached_disk then
		for key in pairs(keys or {}) do
			local value = cached_disk[key]
			if value ~= nil then target[key] = copyValue(value) end
		end
		cached_disk = nil
	end
	return target
end

local function serializeValue(v)
	local t = type(v)
	if t == "string" then return ("%q"):format(v)
	elseif t == "number" or t == "boolean" then return tostring(v)
	elseif t == "table" then
		local inner = {}
		for k, val in pairs(v) do
			if type(k) == "string" then
				inner[#inner + 1] = ("%s = %s"):format(k, serializeValue(val))
			else
				inner[#inner + 1] = ("[%d] = %s"):format(k, serializeValue(val))
			end
		end
		return "{ " .. table.concat(inner, ", ") .. " }"
	end
	return "nil"
end

local function saveSettingsFile(data)
	if game and game.saveSettings then
		game:saveSettings(SETTINGS_FILE, data)
		return true
	end
	if not (fs and engine and engine.homepath) then return false end

	if core and core.game and core.game.resetLocale then core.game.resetLocale() end
	local restore = fs.getWritePath()
	fs.setWritePath(engine.homepath)
	local f, msg = fs.open("/settings/" .. SETTINGS_FILE .. ".cfg", "w")
	if f then
		f:write(data)
		f:close()
	else
		print("WARNING: could not save settings in ", SETTINGS_FILE, "::", data, "::", msg)
	end
	if restore then fs.setWritePath(restore) end
	return f ~= nil
end

--- Persist all global options in one settings file.
function _M.save(keys, options)
	local parts = {}
	for key in pairs(keys or {}) do
		local value = options and options[key]
		if value ~= nil then
			parts[#parts + 1] = ("tome.auto_use_tweaks.%s = %s\n"):format(key, serializeValue(value))
		end
	end
	table.sort(parts)
	return saveSettingsFile(table.concat(parts))
end

return _M
