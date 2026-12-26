local _M = {}

local Config = require "mod.auto_use.config"
local Key = require "engine.Key"

local DECAY_MS = 15 * 1000
local PUNISH_MS = 1000

local state = {
	player = nil,
	last_accept = nil,
	bonus_ms = 0,
	last_spam = nil,
	spam_pending = false,
	tick_pending = false,
	tick_game = nil,
}

local function resetState()
	state.last_accept = nil
	state.bonus_ms = 0
	state.last_spam = nil
	state.spam_pending = false
	state.tick_pending = false
	state.tick_game = nil
end

local function syncPlayer(player)
	if state.player ~= player then
		state.player = player
		resetState()
	end
end

local function now()
	if core and core.game and core.game.getTime then return core.game.getTime() end
	return 0
end

--- Return the remaining punishment bonus in milliseconds, decaying linearly
--- to zero over 15 seconds after the last ignored spam press.
local function currentBonus(t)
	if state.bonus_ms <= 0 then return 0 end
	if not state.last_spam then return 0 end
	local elapsed = t - state.last_spam
	if elapsed <= 0 then return state.bonus_ms end
	if elapsed >= DECAY_MS then
		state.bonus_ms = 0
		state.last_spam = nil
		return 0
	end
	return state.bonus_ms * (1 - elapsed / DECAY_MS)
end

--- Whether the spam timeout applies to the current input. Only active during
--- auto-explore sessions (including the combat that stopped auto-explore and
--- the pending post-combat rest), not while resting and not when Auto-accept
--- target is enabled.
function _M.isActive(game)
	game = game or _G.game
	if not game then return false end
	if not Config.spamTimeoutEnabled() then return false end
	local player = game.player
	if not player or player.dead then return false end
	if player.resting then return false end
	if config.settings and config.settings.auto_accept_target then return false end
	return (player._auto_explore_session or player._auto_explore_combat or player._auto_explore_rest_pending or (player.running and player.running.explore)) and true or false
end

function _M.isEnterKey(sym)
	return sym == Key._RETURN or sym == Key._KP_ENTER
end

--- Poll the active spam lockout. Returns true while the timeout still needs
--- periodic checks, or false when it has ended (logging once if spam was seen).
function _M.update(game)
	game = game or _G.game
	if not game or not state.spam_pending then return false end
	if not state.last_accept then
		state.spam_pending = false
		return false
	end

	local player = game.player
	if not player or player.dead then
		state.last_accept = nil
		state.spam_pending = false
		return false
	end
	if state.player ~= player then
		syncPlayer(player)
		return false
	end
	if not Config.spamTimeoutEnabled() then
		state.last_accept = nil
		state.spam_pending = false
		return false
	end

	local base_ms = Config.spamTimeoutSeconds() * 1000
	local punish = Config.punishSpam()
	if not punish then
		state.bonus_ms = 0
		state.last_spam = nil
	end

	local t = now()
	local timeout_ms = base_ms + (punish and currentBonus(t) or 0)
	if base_ms > 0 and (t - state.last_accept) < timeout_ms then return true end

	state.spam_pending = false
	state.last_accept = nil
	if game.log then
		game.log("#LIGHT_BLUE#[AT]#LAST# #LIGHT_GREEN#Enter spam timeout ended.")
	end
	return false
end

local function ensureTick(game)
	if state.tick_pending then return end
	if not (game and game.onTickEnd) then return end
	state.tick_pending = true
	state.tick_game = game
	game:onTickEnd(function()
		if _M.update(game) then return game.TICK_RESCHEDULE end
		if state.tick_game == game then
			state.tick_pending = false
			state.tick_game = nil
		end
	end)
end

--- Check an Enter/accept input. Returns true when the input should be ignored.
--- `isTargetAccept` is true for ACCEPT while target mode is active, which is
--- allowed to start a fresh cooldown when not currently locked out.
function _M.shouldIgnoreAccept(game, isTargetAccept)
	game = game or _G.game
	if not _M.isActive(game) then return false end

	local player = game.player
	syncPlayer(player)

	-- Log an expiry promptly if this input arrives before the next tick poll.
	_M.update(game)

	local base_ms = Config.spamTimeoutSeconds() * 1000
	if base_ms <= 0 then return false end

	local punish = Config.punishSpam()
	if not punish then
		state.bonus_ms = 0
		state.last_spam = nil
	end

	local t = now()
	local bonus_ms = punish and currentBonus(t) or 0
	local timeout_ms = base_ms + bonus_ms

	if state.last_accept and (t - state.last_accept) < timeout_ms then
		if punish then
			state.bonus_ms = currentBonus(t) + PUNISH_MS
			state.last_spam = t
		end
		state.spam_pending = true
		ensureTick(game)
		game.log("#LIGHT_BLUE#[AT]#LAST# #GOLD#Enter spam detected, ignored! Slow down, cowboy.")
		return true
	end

	if isTargetAccept then
		state.last_accept = t
		state.spam_pending = false
	end
	return false
end

return _M
