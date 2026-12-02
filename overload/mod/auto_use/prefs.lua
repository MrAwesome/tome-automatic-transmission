local Config = require "mod.auto_use.config"

local _M = {}

local SETTINGS_KEY = "talent_prefs"
local SETTINGS_FILE = "tome.auto_use_tweaks.talent_prefs"
local disk_loaded = false

-- List fields are authoritative in memory: never copy stale extra entries back
-- from disk during mergeMissing.
local REPLACE_KEYS = {enemy_rank_rules = true}

local function mergeMissing(dst, src)
	for k, v in pairs(src) do
		if dst[k] == nil then
			dst[k] = type(v) == "table" and Config.copy(v) or v
		elseif type(dst[k]) == "table" and type(v) == "table" then
			if not REPLACE_KEYS[k] then mergeMissing(dst[k], v) end
		end
	end
end

--- Read the persisted pref file independently of config.settings. ToME's boot
--- module can replace config.settings.tome (notably during an old-settings
--- upgrade), and an empty in-memory table must not wipe older prefs on save.
local function readPrefsFile()
	local path = "/settings/" .. SETTINGS_FILE .. ".cfg"
	local f, err = loadfile(path)
	if not f then
		if fs and fs.exists and fs.exists(path) then
			print("[automatic_transmission] Could not load prefs file: " .. tostring(err))
		end
		return nil
	end
	local env = { tome = { auto_use_tweaks = { talent_prefs = {} } } }
	setfenv(f, env)
	local ok, err2 = pcall(f)
	if not ok then
		print("[automatic_transmission] Could not parse prefs file: " .. tostring(err2))
		return nil
	end
	return env.tome.auto_use_tweaks.talent_prefs
end

local function ensure()
	config.settings.tome = config.settings.tome or {}
	config.settings.tome.auto_use_tweaks = config.settings.tome.auto_use_tweaks or {}
	config.settings.tome.auto_use_tweaks[SETTINGS_KEY] = config.settings.tome.auto_use_tweaks[SETTINGS_KEY] or {}
	local prefs = config.settings.tome.auto_use_tweaks[SETTINGS_KEY]
	if not disk_loaded then
		disk_loaded = true
		local disk = readPrefsFile()
		if disk then mergeMissing(prefs, disk) end
	end
	return prefs
end

function _M.get(talent_id)
	return ensure()[talent_id]
end

function _M.set(talent_id, cfg)
	ensure()[talent_id] = Config.copy(cfg)
	_M.save()
end

local function serializeValue(v)
	local t = type(v)
	if t == "string" then return ("%q"):format(v)
	elseif t == "number" then return tostring(v)
	elseif t == "boolean" then return v and "true" or "false"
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

function _M.save()
	if not game then return end
	local prefs = ensure()
	-- Never drop persisted keys just because this process started with an empty
	-- or replaced config.settings table.
	local disk = readPrefsFile()
	if disk then mergeMissing(prefs, disk) end

	local parts = { "tome.auto_use_tweaks.talent_prefs = {\n" }
	for tid, cfg in pairs(prefs) do
		local inner = {}
		for k, v in pairs(cfg) do
			if k ~= "enabled" then
				inner[#inner + 1] = ("%s = %s"):format(k, serializeValue(v))
			end
		end
		parts[#parts + 1] = ("\t[%q] = { %s },\n"):format(tid, table.concat(inner, ", "))
	end
	parts[#parts + 1] = "}\n"
	game:saveSettings(SETTINGS_FILE, table.concat(parts))
end

return _M
