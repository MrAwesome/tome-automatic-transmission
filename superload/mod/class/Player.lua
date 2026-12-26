local _M = loadPrevious(...)

local Config = require "mod.auto_use.config"
local Evaluate = require "mod.auto_use.evaluate"
local Shadows = require "mod.auto_use.shadows"

local left_click_trigger = false
local lc_target = nil
local talents_ran_check = false
local trackAutoExploreCombat

--- Run fn with the temporary reactionToward override enabled. The flag is
--- always restored, including when fn raises an error.
local function withIgnoredDoomedShadows(self, enabled, fn, ...)
	if not enabled or self._at_ignore_doomed_shadows then return fn(...) end
	self._at_ignore_doomed_shadows = true
	local ok, a, b = pcall(fn, ...)
	self._at_ignore_doomed_shadows = nil
	if not ok then error(a, 0) end
	return a, b
end

function _M:markAutoExploreManual()
	if not self._auto_explore_session and not self._auto_explore_combat and not self._auto_explore_rest_pending then return end
	self._auto_explore_manual = true
	self._auto_explore_combat = nil
	self._auto_explore_session = nil
	self._auto_explore_rest_pending = nil
	if self.running and self.running.explore then self:runStop() end
end

function _M:iclicked(a)
	self:markAutoExploreManual()
	left_click_trigger = true
	lc_target = a
	talents_ran_check = false
end

function _M:checktal()
	return talents_ran_check
end

local function useTalentOrItem(self, tid, inventory, item_name, forcedtarget)
	if inventory then
		game.player:hotkeyInventory(item_name)
	else
		if forcedtarget then
			game.player:useTalent(tid, nil, nil, nil, forcedtarget)
		else
			game.player:useTalent(tid)
		end
	end
end

local function resolveTalent(self, tid)
	local inventory = false
	local item_name = ""
	local t = self.talents_def[tid]
	local range
	if t then return t, tid, inventory, item_name, range end

	local o = game.player:findInAllInventories(tid, {no_add_name=true, force_id=true, no_count=true})
	if o and o.use_talent and o.use_talent.id then
		t = self.talents_def[o.use_talent.id]
		inventory = true
		item_name = tid
		tid = o.use_talent.id
	elseif o and o.use_power then
		t = {name=tid, id=tid, mode="activated", auto_use_check=false, no_energy=false, requires_target=false}
		range = 1
		inventory = true
		item_name = tid
	else
		return nil
	end
	return t, tid, inventory, item_name, range
end

function _M:automaticTalents()
	if trackAutoExploreCombat then trackAutoExploreCombat(self) end
	if self.no_automatic_talents or self.talents_auto_off then return end

	self:attr("_forbid_sounds", 1)
	local uses = {}
	local ctx = Evaluate.buildContext(self, left_click_trigger, lc_target)

	for bind_id, _ in pairs(self.talents_auto or {}) do
		local t, tid, inventory, item_name, range = resolveTalent(self, bind_id)
		if not t then
			self.talents_auto[bind_id] = nil
		else
			range = range or Evaluate.talentReach(self, t)
			local cfg = Config.get(self, bind_id)

			if Evaluate.evaluate(self, cfg, ctx, t, range) then
				local can_use = true
				if t.mode == "sustained" then
					local turn_on = cfg.sustained == "on_when_safe" or cfg.sustained == "off_when_enemies_on_when_safe"
					local turn_off = cfg.sustained == "off_when_enemies" or cfg.sustained == "off_when_enemies_on_when_safe"
					if turn_on and not self.sustain_talents[tid] and not self.talents_cd[tid] then
						if not Evaluate.skipForFailureChance(self, t) then
							useTalentOrItem(self, inventory and bind_id or tid, inventory, item_name)
							talents_ran_check = true
						end
						can_use = false
					elseif turn_off and self.sustain_talents[tid] then
						if not Evaluate.skipForFailureChance(self, t) then
							useTalentOrItem(self, inventory and bind_id or tid, inventory, item_name)
							talents_ran_check = true
						end
						can_use = false
					end
				end
				if can_use
					and (t.mode ~= "sustained" or not self.sustain_talents[tid])
					and not self.talents_cd[tid]
					and self:preUseTalent(t, true, true)
					and (not t.auto_use_check or t.auto_use_check(self, t))
				then
					uses[#uses + 1] = {
						name = t.name,
						no_energy = t.no_energy == true and 0 or 1,
						cd = self:getTalentCooldown(t) or 0,
						tid = tid,
						bind_id = bind_id,
						key = Config.key(self, bind_id),
						is_item = inventory,
						is_object = t.is_object_use == true,
						item_name = item_name,
						ftarget = lc_target,
					}
				end
			end
		end
	end

	if self.talents_auto_order then
		local uses_by_key = {}
		local uses_by_bind = {}
		local uses_by_tid = {}
		local uses_by_name = {}
		for _, use in ipairs(uses) do
			uses_by_key[use.key] = use
			uses_by_bind[use.bind_id] = use
			uses_by_tid[use.tid] = use
			-- Object-use talents all share the name "Activate Object"; keep them
			-- out of the name fallback so ordering cannot match the wrong item.
			if not use.is_object then uses_by_name[use.name] = use end
		end
		local sorted_uses = {}
		local seen = {}
		for index, key in ipairs(self.talents_auto_order) do
			local resolved_key = Config.key(self, key)
			-- Migrate legacy tid-based order entries to stable object keys as we go.
			self.talents_auto_order[index] = resolved_key
			local use = uses_by_key[resolved_key] or uses_by_key[key] or uses_by_bind[key] or uses_by_tid[key]
			if not use then
				local tt = self.talents_def[key]
				if tt then
					if not tt.is_object_use then use = uses_by_name[tt.name] end
				else
					use = uses_by_name[key]
				end
			end
			if use and not seen[use.bind_id] then
				table.insert(sorted_uses, use)
				seen[use.bind_id] = true
			end
		end
		for _, use in ipairs(uses) do
			if not seen[use.bind_id] then
				table.insert(sorted_uses, use)
				seen[use.bind_id] = true
			end
		end
		uses = sorted_uses
	else
		for i, use in ipairs(uses) do
			use._order = i
		end
		table.sort(uses, function(a, b)
			if a.no_energy ~= b.no_energy then return a.no_energy < b.no_energy end
			return a._order < b._order
		end)
	end

	for _, use in ipairs(uses) do
		local used = false
		if left_click_trigger and use.ftarget then
			local click_t = self.talents_def[use.tid]
			if click_t then
				local click_range = Evaluate.talentReach(self, click_t)
				if core.fov.distance(self.x, self.y, use.ftarget.x, use.ftarget.y) <= click_range
					and not Evaluate.skipForFailureChance(self, click_t)
				then
					useTalentOrItem(self, use.is_item and use.bind_id or use.tid, use.is_item, use.item_name, use.ftarget)
					talents_ran_check = true
					used = true
				end
			end
		else
			local use_t = self.talents_def[use.tid]
			local target
			local missing_target = false
			local manual_target = false
			if use_t and use_t.requires_target and not use.is_item then
				-- Forced targeting bypasses the targeting UI, so only pick a
				-- target when the game's Auto-accept target setting is enabled.
				-- Otherwise use the normal targeting flow and let the player
				-- choose; the queue stops below while that targeting is pending.
				if config.settings.auto_accept_target then
					target = Evaluate.autoTarget(self, ctx, use_t)
					missing_target = target == nil
				else
					manual_target = true
				end
			end
			if not missing_target and not Evaluate.skipForFailureChance(self, use_t) then
				useTalentOrItem(self, use.is_item and use.bind_id or use.tid, use.is_item, use.item_name, target)
				talents_ran_check = true
				used = true
				-- The talent opened normal targeting and yielded. Do not run
				-- later queued talents that could consume the turn and abandon it.
				if manual_target and game.target_co then
					if Config.resumeAutoUseAfterTargeting() then
						self._at_resume_auto_use = true
					end
					break
				end
			end
		end
		if used and use.no_energy == 1 then break end
	end

	lc_target = nil
	left_click_trigger = false
	self:attr("_forbid_sounds", -1)
	if trackAutoExploreCombat then trackAutoExploreCombat(self) end
end

--- Once a manually-targeted auto-use talent resolves, continue auto-use if the
--- player still has energy (for example after a no-energy instant rune).
local super_postUseTalent = _M.postUseTalent
function _M:postUseTalent(ab, ret, silent)
	local ok = super_postUseTalent(self, ab, ret, silent)
	if self._at_resume_auto_use then
		self._at_resume_auto_use = nil
		if ret and not self.dead and self.player then
			game:onTickEnd(function()
				if self.dead or game.player ~= self then return end
				if self.resting or self.talents_auto_off or self.no_automatic_talents then return end
				if game.target_mode or game.target_co then return end
				if not self:enoughEnergy() then return end
				self:automaticTalents()
			end, "at_resume_auto_use")
		end
	end
	return ok
end

--- Override restCheck so rest waits for cooldowns of talents whose auto-use
--- has meaningful constraints (e.g. enemy_presence=require, range set).
--- These talents won't fire during safe rest anyway, so rest should still
--- wait for their cooldowns like non-auto talents.
local super_restCheck = _M.restCheck
function _M:restCheck(...)
	-- Ignored Doomed shadows must not interrupt manual rest or the automatic
	-- rest that follows auto-explore combat.
	local function check(...)
		local hidden = {}
		if Config.restWaitsAutoCooldowns() then
			for tid, _ in pairs(self.talents_auto or {}) do
				local cfg = Config.get(self, tid)
				if Config.hasMeaningfulConstraints(cfg) or Config.hpConditionBlocksRest(self, cfg) then
					hidden[tid] = true
				end
			end
		end
		for tid, _ in pairs(hidden) do
			self.talents_auto[tid] = nil
		end
		local ok, msg = super_restCheck(self, ...)
		for tid, _ in pairs(hidden) do
			self.talents_auto[tid] = true
		end
		return ok, msg
	end
	return withIgnoredDoomedShadows(self, Config.ignoreDoomedShadowsAutoExplore(), check, ...)
end

--- Only apply the shadow override to auto-explore, not to manual directional
--- running (Shift+move), which should keep stopping on any hostile.
local super_runCheck = _M.runCheck
function _M:runCheck(...)
	local enabled = Config.ignoreDoomedShadowsAutoExplore()
		and self.running and self.running.explore
	local function check(...) return super_runCheck(self, ...) end
	return withIgnoredDoomedShadows(self, enabled, check, ...)
end

local function newAutoExploreCombat()
	return {level=game.level, enemies={}, blind=false, had_enemy=false, last_seen=game.turn}
end

trackAutoExploreCombat = function(self, no_stop)
	if not game or not game.level or self.dead or self.resting then return end
	if self.running and self.running.explore then self._auto_explore_session = true end
	if not self._auto_explore_session then return end

	local combat = self._auto_explore_combat
	if combat and combat.level ~= game.level then
		combat = nil
		self._auto_explore_combat = nil
		self._auto_explore_rest_pending = nil
		self._auto_explore_session = nil
		return
	end
	if not combat then
		combat = newAutoExploreCombat()
		self._auto_explore_combat = combat
	end

	local ignore_shadows = Config.ignoreDoomedShadowsAutoExplore()

	-- A shadow that was aggressive and has since lost its target should not
	-- cause a false "lost sight" stop.
	if ignore_shadows then
		for enemy in pairs(combat.enemies) do
			if Shadows.isIgnorable(self, enemy) then combat.enemies[enemy] = nil end
		end
	end

	local visible = {}
	if self.spotHostiles then
		for _, hostile in ipairs(self:spotHostiles(true)) do
			local enemy = hostile.actor
			if enemy then
				if ignore_shadows and Shadows.isIgnorable(self, enemy) then
					combat.enemies[enemy] = nil
				else
					combat.enemies[enemy] = true
					if not enemy.dead then
						combat.had_enemy = true
						combat.last_seen = game.turn
						visible[enemy] = true
					end
				end
			end
		end
	end

	if self:attr("blind") and (combat.had_enemy or next(visible)) then combat.blind = true end
	if not combat.had_enemy then return end

	local lost_sight = false
	local all_dead = true
	for enemy in pairs(combat.enemies) do
		if not enemy.dead then
			all_dead = false
			if not visible[enemy] then lost_sight = true end
		end
	end

	if lost_sight and not no_stop and Config.stopAutoExploreOnLostEnemySight() and self.running and self.running.explore then
		self._auto_explore_combat = nil
		self._auto_explore_session = nil
		self:runStop(_t"lost sight of enemy")
		return
	end

	if all_dead and not next(visible) then
		if Config.restToFullAfterCombat() and not combat.blind then
			self._auto_explore_rest_pending = true
		end
		self._auto_explore_combat = nil
		self._auto_explore_session = nil
		return
	end

	-- Give up on unresolved combat after 5 turns without hostiles
	if not next(visible) and game.turn - (combat.last_seen or game.turn) > 50 then
		self._auto_explore_combat = nil
		self._auto_explore_session = nil
	end
end

local function startAutoExploreRest(self)
	if self.running then self:runStop(_t"resting after combat") end

	local fully_rested = false
	self:restInit(nil, nil, nil,
		function() fully_rested = self.resting and self.resting.rested_fully end,
		function()
			if not fully_rested or self._auto_explore_manual then return end
			game:onTickEnd(function()
				if self.resting or self._auto_explore_manual or self ~= game.player then return end
				if self.running then self:runStop() end
				game.key:triggerVirtual("RUN_AUTO")
			end)
			game.tick_loopback = true
		end)

	-- Auto-rest is unattended; keep the dialog registered so Enter still stops
	-- it, but optionally do not draw the popup.
	if Config.hideAutoExploreRestDialog() and self.resting and self.resting.dialog then
		self.resting.dialog.__showup = nil
		self.resting.dialog.__hidden = true
	end
end

local super_act = _M.act
function _M:act(...)
	trackAutoExploreCombat(self)
	local ret = super_act(self, ...)
	trackAutoExploreCombat(self)
	return ret
end

local super_runStop = _M.runStop
function _M:runStop(...)
	if self._auto_explore_session and self.running then
		trackAutoExploreCombat(self, true)
	end
	local combat = self._auto_explore_combat
	if combat and not combat.had_enemy then
		self._auto_explore_combat = nil
		self._auto_explore_session = nil
	end
	return super_runStop(self, ...)
end

local super_autoExplore = _M.autoExplore
function _M:autoExplore(...)
	local was_running = self.running and self.running.explore
	local ret = super_autoExplore(self, ...)
	if ret then
		if not was_running then self._auto_explore_manual = nil end
		self._auto_explore_session = true
	else
		self._auto_explore_session = nil
	end
	return ret
end

local super_restStep = _M.restStep
function _M:restStep(...)
	if self._auto_explore_rest_pending then
		self._auto_explore_rest_pending = nil
		if Config.restToFullAfterCombat() and not self.resting then
			startAutoExploreRest(self)
			if self.resting then return true end
		end
	end
	return super_restStep(self, ...)
end

return _M
