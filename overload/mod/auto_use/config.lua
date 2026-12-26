local _M = {}

local GLOBAL_SETTINGS_KEY = "no_auto_use_during_speed_talents"
local EQUILIBRIUM_FAIL_CHANCE_KEY = "equilibrium_fail_chance_threshold"
local DEBUFF_FAIL_CHANCE_KEY = "debuff_fail_chance_threshold"
local AUTO_EXPLORE_LOST_SIGHT_KEY = "stop_auto_explore_on_lost_enemy_sight"
local IGNORE_DOOMED_SHADOWS_AUTO_EXPLORE_KEY = "ignore_doomed_shadows_auto_explore"
local IGNORE_DOOMED_SHADOWS_AUTO_USE_KEY = "ignore_doomed_shadows_auto_use"
local IGNORE_DOOMED_SHADOWS_TARGETING_KEY = "ignore_doomed_shadows_targeting"
local IGNORE_ONE_THAT_HUNTS_TARGETING_KEY = "ignore_one_that_hunts_targeting"
local REST_WAITS_AUTO_COOLDOWNS_KEY = "rest_waits_auto_cooldowns"
local REST_TO_FULL_AFTER_COMBAT_KEY = "rest_to_full_after_combat"
local LEFT_CLICK_HOSTILE_AUTO_USE_KEY = "left_click_hostile_auto_use"
local RESUME_AUTO_USE_AFTER_TARGETING_KEY = "resume_auto_use_after_targeting"
local HIDE_AUTO_EXPLORE_REST_DIALOG_KEY = "hide_auto_explore_rest_dialog"
local SPAM_TIMEOUT_ENABLED_KEY = "spam_timeout_enabled"
local SPAM_TIMEOUT_SECONDS_KEY = "spam_timeout_seconds"
local PUNISH_SPAM_KEY = "punish_spam"

local GlobalSettings = require "mod.auto_use.global_settings"

local GLOBAL_OPTION_KEYS = {
	[GLOBAL_SETTINGS_KEY] = true,
	[EQUILIBRIUM_FAIL_CHANCE_KEY] = true,
	[DEBUFF_FAIL_CHANCE_KEY] = true,
	[AUTO_EXPLORE_LOST_SIGHT_KEY] = true,
	[IGNORE_DOOMED_SHADOWS_AUTO_EXPLORE_KEY] = true,
	[IGNORE_DOOMED_SHADOWS_AUTO_USE_KEY] = true,
	[IGNORE_DOOMED_SHADOWS_TARGETING_KEY] = true,
	[IGNORE_ONE_THAT_HUNTS_TARGETING_KEY] = true,
	[REST_WAITS_AUTO_COOLDOWNS_KEY] = true,
	[REST_TO_FULL_AFTER_COMBAT_KEY] = true,
	[LEFT_CLICK_HOSTILE_AUTO_USE_KEY] = true,
	[RESUME_AUTO_USE_AFTER_TARGETING_KEY] = true,
	[HIDE_AUTO_EXPLORE_REST_DIALOG_KEY] = true,
	[SPAM_TIMEOUT_ENABLED_KEY] = true,
	[SPAM_TIMEOUT_SECONDS_KEY] = true,
	[PUNISH_SPAM_KEY] = true,
}

local GLOBAL_OPTION_DEFAULTS = {
	[GLOBAL_SETTINGS_KEY] = true,
	[EQUILIBRIUM_FAIL_CHANCE_KEY] = 0,
	[DEBUFF_FAIL_CHANCE_KEY] = 0,
	[AUTO_EXPLORE_LOST_SIGHT_KEY] = true,
	[IGNORE_DOOMED_SHADOWS_AUTO_EXPLORE_KEY] = false,
	[IGNORE_DOOMED_SHADOWS_AUTO_USE_KEY] = false,
	[IGNORE_DOOMED_SHADOWS_TARGETING_KEY] = false,
	[IGNORE_ONE_THAT_HUNTS_TARGETING_KEY] = false,
	[REST_WAITS_AUTO_COOLDOWNS_KEY] = true,
	[REST_TO_FULL_AFTER_COMBAT_KEY] = true,
	[LEFT_CLICK_HOSTILE_AUTO_USE_KEY] = true,
	[RESUME_AUTO_USE_AFTER_TARGETING_KEY] = true,
	[HIDE_AUTO_EXPLORE_REST_DIALOG_KEY] = true,
	[SPAM_TIMEOUT_ENABLED_KEY] = false,
	[SPAM_TIMEOUT_SECONDS_KEY] = 1.0,
	[PUNISH_SPAM_KEY] = false,
}

local function globalOptions()
	return GlobalSettings.ensure(GLOBAL_OPTION_KEYS, GLOBAL_OPTION_DEFAULTS)
end

local function saveGlobalOptions()
	GlobalSettings.save(GLOBAL_OPTION_KEYS, globalOptions())
end

_M.defaults = {
	enabled = true,
	trigger = "auto",
	enemy_presence = nil,
	hp = nil,
	hp_custom = nil,
	effects = nil,
	enemy_rank_max = nil,
	enemy_rank_rules = nil,
	distance = nil,
	range = nil,
	resting = nil,
	in_combat = nil,
	sustained = nil,
}

--- Global option: refuse auto-use while speed talents/effects that any
--- non-movement action would cancel are active. Defaults to true.
function _M.noAutoUseDuringSpeedTalents()
	local settings = globalOptions()
	if settings[GLOBAL_SETTINGS_KEY] == nil then return true end
	return settings[GLOBAL_SETTINGS_KEY] and true or false
end

function _M.setNoAutoUseDuringSpeedTalents(enabled)
	if not config then return end
	globalOptions()[GLOBAL_SETTINGS_KEY] = enabled and true or false
	saveGlobalOptions()
end

--- Minimum equilibrium failure chance at which auto-use is skipped. Defaults
--- to 0%, which skips whenever any chance of failure exists.
function _M.equilibriumFailChanceThreshold()
	local threshold = globalOptions()[EQUILIBRIUM_FAIL_CHANCE_KEY]
	if type(threshold) ~= "number" then return 0 end
	return math.floor(util.bound(threshold, 0, 100))
end

function _M.setEquilibriumFailChanceThreshold(threshold)
	if not config then return end
	threshold = math.floor(util.bound(tonumber(threshold) or 0, 0, 100))
	globalOptions()[EQUILIBRIUM_FAIL_CHANCE_KEY] = threshold
	saveGlobalOptions()
end

--- Minimum total debuff failure chance at which auto-use is skipped.
function _M.debuffFailChanceThreshold()
	local threshold = globalOptions()[DEBUFF_FAIL_CHANCE_KEY]
	if type(threshold) ~= "number" then return 0 end
	return math.floor(util.bound(threshold, 0, 100))
end

function _M.setDebuffFailChanceThreshold(threshold)
	if not config then return end
	threshold = math.floor(util.bound(tonumber(threshold) or 0, 0, 100))
	globalOptions()[DEBUFF_FAIL_CHANCE_KEY] = threshold
	saveGlobalOptions()
end

--- Whether a living enemy leaving sight stops auto-explore. Defaults to true.
function _M.stopAutoExploreOnLostEnemySight()
	local enabled = globalOptions()[AUTO_EXPLORE_LOST_SIGHT_KEY]
	if enabled == nil then return true end
	return enabled and true or false
end

function _M.setStopAutoExploreOnLostEnemySight(enabled)
	if not config then return end
	globalOptions()[AUTO_EXPLORE_LOST_SIGHT_KEY] = enabled and true or false
	saveGlobalOptions()
end

local function settingEnabled(key, default)
	local settings = globalOptions()
	if settings[key] == nil then return default end
	return settings[key] and true or false
end

local function saveSetting(key, value)
	if not config then return end
	globalOptions()[key] = value
	saveGlobalOptions()
end

--- Ignore enemy Doomed shadows with no current AI target in auto-explore and
--- rest. Defaults to false.
function _M.ignoreDoomedShadowsAutoExplore()
	return settingEnabled(IGNORE_DOOMED_SHADOWS_AUTO_EXPLORE_KEY, false)
end

function _M.setIgnoreDoomedShadowsAutoExplore(enabled)
	saveSetting(IGNORE_DOOMED_SHADOWS_AUTO_EXPLORE_KEY, enabled and true or false)
end

--- Ignore enemy Doomed shadows with no current AI target in auto-use enemy
--- detection. Defaults to false.
function _M.ignoreDoomedShadowsAutoUse()
	return settingEnabled(IGNORE_DOOMED_SHADOWS_AUTO_USE_KEY, false)
end

function _M.setIgnoreDoomedShadowsAutoUse(enabled)
	saveSetting(IGNORE_DOOMED_SHADOWS_AUTO_USE_KEY, enabled and true or false)
end

--- Prefer regular hostiles over enemy Doomed shadows with no current AI target
--- in target selection. Defaults to false.
function _M.ignoreDoomedShadowsTargeting()
	return settingEnabled(IGNORE_DOOMED_SHADOWS_TARGETING_KEY, false)
end

function _M.setIgnoreDoomedShadowsTargeting(enabled)
	saveSetting(IGNORE_DOOMED_SHADOWS_TARGETING_KEY, enabled and true or false)
end

--- Ignore The One That Hunts (Writhing Ring of the Hunter) in automatic and
--- scan target selection. Defaults to false.
function _M.ignoreOneThatHuntsTargeting()
	return settingEnabled(IGNORE_ONE_THAT_HUNTS_TARGETING_KEY, false)
end

function _M.setIgnoreOneThatHuntsTargeting(enabled)
	saveSetting(IGNORE_ONE_THAT_HUNTS_TARGETING_KEY, enabled and true or false)
end

--- Rest should wait for cooldowns of auto-use talents whose rules prevent
--- them from firing during rest. Defaults to true.
function _M.restWaitsAutoCooldowns()
	return settingEnabled(REST_WAITS_AUTO_COOLDOWNS_KEY, true)
end

function _M.setRestWaitsAutoCooldowns(enabled)
	saveSetting(REST_WAITS_AUTO_COOLDOWNS_KEY, enabled and true or false)
end

--- Auto-explore rests to full after combat and resumes automatically.
--- Defaults to true.
function _M.restToFullAfterCombat()
	return settingEnabled(REST_TO_FULL_AFTER_COMBAT_KEY, true)
end

function _M.setRestToFullAfterCombat(enabled)
	saveSetting(REST_TO_FULL_AFTER_COMBAT_KEY, enabled and true or false)
end

--- Left-clicking a hostile performs a turn and runs left-click auto-use
--- talents. Defaults to true.
function _M.leftClickHostileAutoUse()
	return settingEnabled(LEFT_CLICK_HOSTILE_AUTO_USE_KEY, true)
end

function _M.setLeftClickHostileAutoUse(enabled)
	saveSetting(LEFT_CLICK_HOSTILE_AUTO_USE_KEY, enabled and true or false)
end

--- Continue auto-use after a manually-targeted auto-use talent resolves if
--- the player still has energy. Defaults to true.
function _M.resumeAutoUseAfterTargeting()
	return settingEnabled(RESUME_AUTO_USE_AFTER_TARGETING_KEY, true)
end

function _M.setResumeAutoUseAfterTargeting(enabled)
	saveSetting(RESUME_AUTO_USE_AFTER_TARGETING_KEY, enabled and true or false)
end

--- Hide the rest dialog during automatic rest after auto-explore combat.
--- Defaults to true.
function _M.hideAutoExploreRestDialog()
	return settingEnabled(HIDE_AUTO_EXPLORE_REST_DIALOG_KEY, true)
end

function _M.setHideAutoExploreRestDialog(enabled)
	saveSetting(HIDE_AUTO_EXPLORE_REST_DIALOG_KEY, enabled and true or false)
end

--- Ignore repeated Enter presses that accept targets during auto-explore
--- combat when they occur faster than the spam timeout. Defaults to false.
function _M.spamTimeoutEnabled()
	return settingEnabled(SPAM_TIMEOUT_ENABLED_KEY, false)
end

function _M.setSpamTimeoutEnabled(enabled)
	saveSetting(SPAM_TIMEOUT_ENABLED_KEY, enabled and true or false)
end

--- Minimum real-time delay in seconds between accepted Enter presses during
--- auto-explore targeting. Supports fractional seconds. Defaults to 1.0.
function _M.spamTimeoutSeconds()
	local value = globalOptions()[SPAM_TIMEOUT_SECONDS_KEY]
	if type(value) ~= "number" then return 1.0 end
	return util.bound(value, 0, 60)
end

function _M.setSpamTimeoutSeconds(value)
	if not config then return end
	value = util.bound(tonumber(value) or 1.0, 0, 60)
	value = math.floor(value * 100 + 0.5) / 100
	globalOptions()[SPAM_TIMEOUT_SECONDS_KEY] = value
	saveGlobalOptions()
end

--- Add one second to the spam timeout for each ignored Enter press, with the
--- extra timeout decaying over 15 seconds after the last ignored press.
--- Defaults to false.
function _M.punishSpam()
	return settingEnabled(PUNISH_SPAM_KEY, false)
end

function _M.setPunishSpam(enabled)
	saveSetting(PUNISH_SPAM_KEY, enabled and true or false)
end

--- Map legacy presence names to the current schema.
function _M.normalize(cfg)
	if cfg and cfg.enemy_presence == "forbid" then
		cfg.enemy_presence = "is_safe"
	end
	return cfg
end

function _M.copy(t)
	local u = {}
	for k, v in pairs(t) do
		if type(v) == "table" then
			u[k] = _M.copy(v)
		else
			u[k] = v
		end
	end
	return u
end

function _M.merge(base, overrides)
	local out = _M.copy(base)
	if not overrides then return out end
	for k, v in pairs(overrides) do
		if v == false or v == nil then
			out[k] = v
		elseif type(v) == "table" and type(out[k]) == "table" then
			out[k] = _M.merge(out[k], v)
		else
			out[k] = v
		end
	end
	return out
end

local OBJECT_KEY_PREFIX = "object:"
local ITEM_PREF_PREFIX = "item:"

--- Object-use talents (T_ACTIVATE_OBJECT_N) are temporary IDs that get
--- reassigned when inventory changes. Resolve them to a stable key per object
--- so rules do not leak between items.
local function objectFor(player, talent_id)
	if type(talent_id) ~= "string" or not player or not player.talents_def then return nil end
	local t = player.talents_def[talent_id]
	if not (t and t.is_object_use and t.getObject) then return nil end
	local ok, o = pcall(t.getObject, player, t)
	if ok then return o end
	return nil
end

local function objectConfigKey(o)
	if not o then return nil end
	return OBJECT_KEY_PREFIX .. tostring(o.uid or o.name or "unknown")
end

--- Return the stable storage key for a talent or object-use talent. This is a
--- no-op for normal talents and for keys already in stable form.
function _M.key(player, talent_id)
	if type(talent_id) == "string" and talent_id:sub(1, #OBJECT_KEY_PREFIX) == OBJECT_KEY_PREFIX then
		return talent_id
	end
	local o = objectFor(player, talent_id)
	return objectConfigKey(o) or talent_id
end

local function itemName(o)
	if not o then return nil end
	local ok, name = pcall(o.getName, o, {no_add_name=true, force_id=true, no_count=true})
	if ok and name then return name end
	return o.name
end

--- Cross-character item prefs key by what the item does, not what it is
--- called. This lets different tiers/prefixes/rare names of the same power
--- share defaults, while per-character config stays per object uid.
local function powerPrefKey(o)
	if not o then return nil end

	if o.inscription_talent then
		return "inscription:" .. tostring(o.inscription_talent)
	end

	if o.use_talent and o.use_talent.id then
		return "talent:" .. tostring(o.use_talent.id)
	end

	local keywords = {}
	for _, entry in ipairs(o.ego_list or {}) do
		local ego = entry[1]
		if ego then
			local activates = (ego.use_power and ego.use_power.use) or
				(ego.use_talent and ego.use_talent.id) or
				ego.inscription_talent
			if activates then
				if ego.inscription_talent then
					return "inscription:" .. tostring(ego.inscription_talent)
				end
				if ego.use_talent and ego.use_talent.id then
					return "talent:" .. tostring(ego.use_talent.id)
				end
				if ego.keywords then
					for k in pairs(ego.keywords) do keywords[#keywords + 1] = tostring(k) end
				end
			end
		end
	end

	if #keywords > 0 then
		table.sort(keywords)
		return ("power:%s/%s:%s"):format(tostring(o.type or "?"), tostring(o.subtype or "?"), table.concat(keywords, "+"))
	end

	return nil
end

local function objectPrefKey(o)
	return powerPrefKey(o) or (ITEM_PREF_PREFIX .. tostring(itemName(o) or "unknown"))
end

local function prefKey(player, talent_id)
	if type(talent_id) == "string" and talent_id:sub(1, #ITEM_PREF_PREFIX) == ITEM_PREF_PREFIX then
		return talent_id
	end
	local o = objectFor(player, talent_id)
	if o then return objectPrefKey(o) end
	local t = player.talents_def[talent_id]
	if t and t.name then return t.name end
	o = player:findInAllInventories(talent_id, {no_add_name=true, force_id=true, no_count=true})
	if o and o.use_talent and o.use_talent.id then
		local tt = player.talents_def[o.use_talent.id]
		if tt and tt.name then return tt.name end
		return o.use_talent.id
	end
	return talent_id
end

--- Old releases stored item prefs by item name. Read those once if no power
--- pref exists yet, then migrate to the power key.
local function legacyPrefKey(player, talent_id)
	local o = objectFor(player, talent_id)
	if o then return ITEM_PREF_PREFIX .. tostring(itemName(o) or "unknown") end
	return nil
end

function _M.defaultsFor(player, talent_id)
	local Prefs = require "mod.auto_use.prefs"
	local key = prefKey(player, talent_id)
	local pref = Prefs.get(key)
	if not pref then
		local legacy = legacyPrefKey(player, talent_id)
		if legacy and legacy ~= key then
			pref = Prefs.get(legacy)
			if pref then Prefs.set(key, pref) end
		end
	end
	if pref then
		local merged = _M.normalize(_M.merge(_M.defaults, pref))
		merged.enabled = true
		return merged
	end
	return _M.normalize(_M.copy(_M.defaults))
end

function _M.get(player, talent_id)
	player.talents_auto_config = player.talents_auto_config or {}
	local cfg = player.talents_auto_config[_M.key(player, talent_id)]
	if cfg then
		local merged = _M.normalize(_M.merge(_M.defaults, cfg))
		merged.enabled = true
		return merged
	end
	return _M.defaultsFor(player, talent_id)
end

function _M.set(player, talent_id, cfg)
	player.talents_auto_config = player.talents_auto_config or {}
	player.talents_auto_config[_M.key(player, talent_id)] = _M.copy(cfg)
	local Prefs = require "mod.auto_use.prefs"
	Prefs.set(prefKey(player, talent_id), cfg)
end

function _M.isEnabled(player, talent_id)
	return player.talents_auto and player.talents_auto[talent_id] ~= nil
end

function _M.enable(player, talent_id, cfg)
	player.talents_auto = player.talents_auto or {}
	player.talents_auto[talent_id] = true
	if cfg then
		_M.set(player, talent_id, cfg)
	else
		local existing = player.talents_auto_config and player.talents_auto_config[talent_id]
		if not existing then
			_M.set(player, talent_id, _M.defaultsFor(player, talent_id))
		end
	end
end

function _M.disable(player, talent_id)
	if player.talents_auto then player.talents_auto[talent_id] = nil end
end

--- Return true if cfg has constraints that prevent firing during rest/safety.
--- Rest should still wait for cooldowns of such talents.
function _M.hasMeaningfulConstraints(cfg)
	if not cfg or not cfg.enabled then return false end
	if cfg.trigger == "left_click" then return true end
	if cfg.enemy_presence == "require" then return true end
	if cfg.in_combat == true then return true end
	if cfg.range and cfg.range ~= "none" then return true end
	if cfg.distance then return true end
	for _, rule in ipairs(cfg.enemy_rank_rules or {}) do
		if (rule.op == ">=" or rule.op == "==") and (rule.n or 0) >= 1 then
			return true
		end
	end
	return false
end

--- Return true if the talent's HP condition (if any) is currently unmet,
--- meaning it won't fire during rest even though it's auto-enabled.
function _M.hpConditionBlocksRest(self, cfg)
	local hp = cfg.hp_custom or cfg.hp
	if not hp or not hp.op or not hp.pct then return false end
	if hp.op == "<" or hp.op == "<=" then
		local threshold = self.max_life * hp.pct / 100
		return self.life >= threshold
	end
	return false
end

return _M
