local _M = {}

local Config = require "mod.auto_use.config"
local Ranks = require "mod.auto_use.ranks"
local Shadows = require "mod.auto_use.shadows"
local Hunters = require "mod.auto_use.hunters"
local fail_log_cache = setmetatable({}, {__mode="k"})

local function shouldLogFailSkip(self, talent)
	local turn = game and game.turn or 0
	local cache = fail_log_cache[self]
	if not cache or cache.turn ~= turn then
		cache = {turn=turn, talents={}}
		fail_log_cache[self] = cache
	end
	local talent_key = talent.id or talent.name or tostring(talent)
	if cache.talents[talent_key] then return false end
	cache.talents[talent_key] = true
	return true
end

local function logEquilibriumSkip(self, talent, chance, threshold)
	if not shouldLogFailSkip(self, talent) then return end
	game.log("#LIGHT_BLUE#[AT]#LAST# EQ fail chance #RED#%0.1f%%#LAST# >= #ORANGE#%d%%#LAST#, not using: #GOLD#%s#LAST#",
		chance, threshold, talent.name)
end

local function logDebuffSkip(self, talent, chance, threshold, sources)
	if not shouldLogFailSkip(self, talent) then return end
	local source_text = {}
	for _, source in ipairs(sources) do
		source_text[#source_text + 1] = ("%s %0.1f%%"):format(source.label, source.chance)
	end
	game.log("#LIGHT_BLUE#[AT]#LAST# Debuff fail chance #RED#%0.1f%%#LAST# (%s) >= #ORANGE#%d%%#LAST#, not using: #GOLD#%s#LAST#",
		chance, table.concat(source_text, ", "), threshold, talent.name)
end

--- Speed effects that cancel on any non-movement action set one of these
--- temporary values: WILD_SPEED (movement infusion, Escape, Hunter),
--- LIGHTNING_SPEED, and STEP_UP. This mirrors the check in tome/class/Actor.lua
--- that uses them for motion blur.
function _M.hasActiveSpeedEffect(self)
	return self:attr("wild_speed") or self:attr("lightning_speed") or self:attr("step_up")
end

local function hpMatches(self, hp, hp_custom)
	local check = hp_custom or hp
	if not check or not check.op or not check.pct then return true end
	local threshold = self.max_life * check.pct / 100
	if check.op == "<" then return self.life < threshold
	elseif check.op == "<=" then return self.life <= threshold
	elseif check.op == ">" then return self.life > threshold
	elseif check.op == ">=" then return self.life >= threshold
	end
	return true
end

local function effectMatches(cfg, ctx)
	if not cfg then return true end
	if cfg == "physical" then return ctx.physical == 1
	elseif cfg == "mental" then return ctx.mental == 1
	elseif cfg == "magical" then return ctx.magical == 1
	elseif cfg == "any" then return ctx.physical == 1 or ctx.mental == 1 or ctx.magical == 1
	end
	return true
end

local function hasAdjacentFoe(self, ctx)
	for _, foe in pairs(ctx.spotted) do
		if core.fov.distance(self.x, self.y, foe.x, foe.y) <= 1 then
			return true
		end
	end
	return false
end

local function rankRulesMatch(ctx, cfg)
	for _, rule in ipairs(cfg.enemy_rank_rules or {}) do
		if not Ranks.matches(ctx, rule) then return false end
	end
	if cfg.enemy_rank_max and #ctx.spotted > 0 then
		for _, foe in ipairs(ctx.spotted) do
			if (foe.actor.rank or 1) > cfg.enemy_rank_max then return false end
		end
	end
	return true
end

--- Effective reach for a talent, including its AoE radius where the targeting
--- geometry allows it. getTalentRadius() evaluates radius functions live, so
--- talent-point/stat scaling is reflected without caching anything.
---
--- Ball AoEs can hit (range + radius) away: the player only needs to target a
--- grid within range, and the explosion reaches the rest. Balls without a
--- target range are self-centred, so their radius is the whole reach. Cones
--- are drawn from the caster with length = radius, while beams/bolts/hits use
--- range alone.
function _M.talentReach(self, t)
	if not t then return 1 end

	local range = self:getTalentRange(t)
	local radius = self:getTalentRadius(t)

	local ok, tg = pcall(self.getTalentTarget, self, t)
	if ok and type(tg) == "table" and type(tg.type) == "string" then
		local tg_range = tonumber(tg.range)
		local tg_radius = tonumber(tg.radius) or radius
		if tg.type:find("ball", 1, true) then
			return tg_range and (tg_range + tg_radius) or tg_radius
		elseif tg.type:find("cone", 1, true) then
			return tg_radius > 0 and tg_radius or (tg_range or range)
		else
			return tg_range or range
		end
	end

	-- No usable target table: keep the old conservative estimate.
	return math.max(range, radius)
end

local function foeMatchesRange(self, foe, range_mode, talent_range)
	local dist_euclid = core.fov.distance(self.x, self.y, foe.x, foe.y)
	if range_mode == "melee" then return dist_euclid <= 1
	elseif range_mode == "two_tiles" then return dist_euclid <= 2
	elseif range_mode == "not_adjacent" then return dist_euclid >= 2 and dist_euclid <= talent_range
	elseif range_mode == "talent_max" then return dist_euclid <= talent_range
	end
	return true
end

--- Pick a target for an auto-used talent that needs one. Without a forced
--- target the talent's getTarget() opens the targeting UI and yields, so the
--- queue moves on to the next talent and the targeted talent never resolves.
--- Callers should only force a target when the Auto-accept target setting is
--- enabled. Self-centred talents (range 0 ball) get the player; other targeted
--- talents get the nearest visible hostile in range.
function _M.autoTarget(self, ctx, talent)
	local ok, tg = pcall(self.getTalentTarget, self, talent)
	if not ok or type(tg) ~= "table" then tg = nil end

	local range = self:getTalentRange(talent) or 0
	local tg_range = tg and tonumber(tg.range)
	if tg_range and tg_range <= 0 and tg.type == "ball" then
		return self
	end

	-- Cones are drawn from the caster with length = radius, not range.
	local reach = _M.talentReach(self, talent)
	local max_distance = range > 0 and range or reach
	if tg and type(tg.type) == "string" and tg.type:find("cone", 1, true) then
		max_distance = reach
	end

	local ignore_hunter = Config.ignoreOneThatHuntsTargeting()
	local best, best_distance
	for _, foe in ipairs(ctx.spotted or {}) do
		local actor = foe.actor
		if actor and not (ignore_hunter and Hunters.isRingHunter(self, actor)) then
			local distance = core.fov.distance(self.x, self.y, foe.x, foe.y)
			if distance <= max_distance and (not best_distance or distance < best_distance) then
				best, best_distance = actor, distance
			end
		end
	end
	return best
end

function _M.buildContext(self, left_click, lc_target)
	local spotted = {}
	local ignore_shadows = Config.ignoreDoomedShadowsAutoUse()
	local real_hostile_visible = false
	local ignored_shadow_visible = false
	if self.x then
		core.fov.calc_circle(self.x, self.y, game.level.map.w, game.level.map.h, self.sight or 10, function(_, x, y) return game.level.map:opaque(x, y) end, function(_, x, y)
			local actor = game.level.map(x, y, game.level.map.ACTOR)
			if actor and self:reactionToward(actor) < 0 and self:canSee(actor) and game.level.map.seens(x, y) then
				if ignore_shadows and Shadows.isIgnorable(self, actor) then
					ignored_shadow_visible = true
				else
					real_hostile_visible = true
					spotted[#spotted + 1] = {x=x, y=y, actor=actor}
				end
			end
		end, nil)
	end

	-- self.in_combat is a game-wide timestamp with no source. If the only
	-- visible hostile is an ignored docile shadow, do not let it keep "safe"
	-- false. An unseen enemy still keeps the normal combat check in force.
	local in_combat = self.in_combat
	if in_combat and ignore_shadows and ignored_shadow_visible and not real_hostile_visible then
		in_combat = nil
	end

	local physical, mental, magical = 0, 0, 0
	for eff_id, p in pairs(self.tmp) do
		local e = self.tempeffect_def[eff_id]
		if e and e.status == "detrimental" then
			if e.type == "physical" then physical = 1
			elseif e.type == "mental" then mental = 1
			elseif e.type == "magical" then magical = 1
			end
		end
	end

	local max_rank = 0
	local counts = {any=0, normal=0, elite=0, rare=0, unique=0, boss=0, elite_boss=0}
	for _, foe in pairs(spotted) do
		local rank = foe.actor.rank or 1
		if rank > max_rank then max_rank = rank end
		for _, tier in ipairs(Ranks.tiers) do
			if rank >= tier.min_rank then counts[tier.id] = counts[tier.id] + 1 end
		end
	end

	return {
		spotted = spotted,
		hp80 = self.max_life / 1.2,
		hp60 = self.max_life / 1.65,
		physical = physical,
		mental = mental,
		magical = magical,
		max_rank = max_rank,
		rank_counts = counts,
		in_combat = in_combat,
		left_click = left_click,
		lc_target = lc_target,
	}
end

local function debuffFailureChance(self, talent)
	if talent.never_fail then return 0, {} end

	local active = self:isTalentActive(talent.id)
	local survival = 1
	local sources = {}
	local function addChance(label, chance)
		chance = util.bound(chance, 0, 100)
		if chance <= 0 then return end
		survival = survival * (1 - chance / 100)
		sources[#sources + 1] = {label=label, chance=chance}
	end

	if not active then
		if talent.is_spell then addChance("#ORCHID#spell#LAST#", self:attr("spell_failure") or 0) end
		if talent.is_nature then addChance("#LIGHT_GREEN#nature#LAST#", self:attr("nature_failure") or 0) end
		if talent.is_mind then addChance("#LIGHT_BLUE#mind#LAST#", self:attr("mind_failure") or 0) end
	end

	if (talent.mode ~= "sustained" or not active)
		and util.getval(talent.no_energy, self, talent) ~= true
		and not self:attr("force_talent_ignore_ressources")
		and not talent.innate
	then
		addChance("#GOLD#talent#LAST#", self:attr("talent_fail_chance") or 0)
	end

	return (1 - survival) * 100, sources
end

--- Called immediately before an auto-use action, after all rule, cooldown,
--- pre-use, target, and ordering checks have passed.
function _M.skipForFailureChance(self, talent)
	if not talent then return false end

	local active = self:isTalentActive(talent.id)
	local checks_equilibrium = talent.equilibrium or
		(talent.sustain_equilibrium and not active)
	if checks_equilibrium and not talent.never_fail
		and not self:attr("force_talent_ignore_ressources")
		and not self:attr("no_equilibrium_fail")
		and (not self:attr("no_equilibrium_summon_fail") or not talent.is_summon)
	then
		local eq_chance = math.min(1, math.max(0,
			math.sqrt(math.max(0, self:getEquilibrium() - self:getWil())) / 60
		)) * 100
		local threshold = Config.equilibriumFailChanceThreshold()
		if eq_chance > 0 and eq_chance >= threshold then
			logEquilibriumSkip(self, talent, eq_chance, threshold)
			return true
		end
	end

	local debuff_chance, debuff_sources = debuffFailureChance(self, talent)
	local threshold = Config.debuffFailChanceThreshold()
	if debuff_chance > 0 and debuff_chance >= threshold then
		logDebuffSkip(self, talent, debuff_chance, threshold, debuff_sources)
		return true
	end
	return false
end

function _M.isSafe(self, ctx)
	if #ctx.spotted > 0 or self:attr("blind") then return false end
	if ctx.in_combat then return false end
	return true
end

function _M.evaluate(self, cfg, ctx, talent, talent_range)
	if not cfg or not cfg.enabled then return false end

	if Config.noAutoUseDuringSpeedTalents() and _M.hasActiveSpeedEffect(self) then return false end

	if cfg.trigger == "left_click" then
		if not ctx.left_click then return false end
	elseif cfg.trigger == "auto" then
		if ctx.left_click then return false end
	end

	if cfg.resting == true and not self.resting then return false end
	if cfg.resting == false and self.resting then return false end

	if cfg.in_combat == true and not self.in_combat then return false end
	if cfg.in_combat == false and self.in_combat then return false end

	if cfg.enemy_presence == "require" and #ctx.spotted == 0 then return false end
	if cfg.enemy_presence == "none_visible" and #ctx.spotted > 0 then return false end
	if cfg.enemy_presence == "no_adjacent" and hasAdjacentFoe(self, ctx) then return false end
	if (cfg.enemy_presence == "is_safe" or cfg.enemy_presence == "forbid") and not _M.isSafe(self, ctx) then return false end

	if not hpMatches(self, cfg.hp, cfg.hp_custom) then return false end
	if not effectMatches(cfg.effects, ctx) then return false end

	if not rankRulesMatch(ctx, cfg) then return false end

	if talent.mode == "sustained" then
		if cfg.sustained == "on_when_safe" then
			if self.sustain_talents[talent.id] then return false end
			if not _M.isSafe(self, ctx) then return false end
			return true
		elseif cfg.sustained == "off_when_enemies" then
			if not self.sustain_talents[talent.id] then return false end
			if #ctx.spotted > 0 then return true end
			return false
		elseif cfg.sustained == "off_when_enemies_on_when_safe" then
			if self.sustain_talents[talent.id] then
				if #ctx.spotted > 0 then return true end
				return false
			end
			if not _M.isSafe(self, ctx) then return false end
			return true
		end
	end

	-- Distance band overrides Range completely. Min is a universal floor
	-- (any visible foe closer than min blocks), while max only needs one foe
	-- within it.
	if cfg.distance then
		if #ctx.spotted == 0 then return false end
		if cfg.distance.min then
			for _, foe in pairs(ctx.spotted) do
				if core.fov.distance(self.x, self.y, foe.x, foe.y) < cfg.distance.min then
					return false
				end
			end
		end
		if cfg.distance.max then
			local matched = false
			for _, foe in pairs(ctx.spotted) do
				if core.fov.distance(self.x, self.y, foe.x, foe.y) <= cfg.distance.max then
					matched = true
					break
				end
			end
			if not matched then return false end
		end
		return true
	end

	if cfg.range and cfg.range ~= "none" then
		if #ctx.spotted == 0 then return false end
		if cfg.range == "not_adjacent" and hasAdjacentFoe(self, ctx) then
			return false
		end
		local matched = false
		for _, foe in pairs(ctx.spotted) do
			if foeMatchesRange(self, foe, cfg.range, talent_range) then
				matched = true
				break
			end
		end
		if not matched then return false end
	end

	return true
end

return _M
