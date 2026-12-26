local _M = loadPrevious(...)

local Config = require "mod.auto_use.config"
local Shadows = require "mod.auto_use.shadows"
local Hunters = require "mod.auto_use.hunters"

--- Prefer regular hostiles over enemy Doomed shadows that are not pursuing a
--- target, and skip The One That Hunts when its ignore option is enabled. If no
--- regular candidate exists, rerun the normal scan so docile shadows are still
--- selected as a fallback.
local super_scan = _M.scan
function _M:scan(dir, radius, sx, sy, filter, kind)
	local player = game and game.player
	local ignore_shadows = Config.ignoreDoomedShadowsTargeting()
	local ignore_hunter = Config.ignoreOneThatHuntsTargeting()
	if not player or self.source_actor ~= player or not (ignore_shadows or ignore_hunter) then
		return super_scan(self, dir, radius, sx, sy, filter, kind)
	end
	if kind and kind ~= engine.Map.ACTOR then
		return super_scan(self, dir, radius, sx, sy, filter, kind)
	end

	local base_filter = filter
	if not base_filter and self.target_type and self.target_type.custom_scan_filter then
		base_filter = self.target_type.custom_scan_filter
	end

	local function isIgnored(a)
		if ignore_shadows and Shadows.isIgnorable(player, a) then return true end
		if ignore_hunter and Hunters.isRingHunter(player, a) then return true end
		return false
	end

	local saw_regular = false
	local preferred_filter = function(a)
		if self.source_actor and self.source_actor.canSee and not self.source_actor:canSee(a) then return false end
		if base_filter and not base_filter(a) then return false end
		if isIgnored(a) then return false end
		saw_regular = true
		return true
	end

	local function clearIgnoredHunterTarget()
		if ignore_hunter and self.target and Hunters.isRingHunter(player, self.target.entity) then
			self.target.entity = nil
			self.target.x = nil
			self.target.y = nil
		end
	end

	super_scan(self, dir, radius, sx, sy, preferred_filter, kind)
	if saw_regular then return end
	if not ignore_shadows then
		clearIgnoredHunterTarget()
		return
	end

	local fallback_filter
	if ignore_hunter then
		fallback_filter = function(a)
			if self.source_actor and self.source_actor.canSee and not self.source_actor:canSee(a) then return false end
			if base_filter and not base_filter(a) then return false end
			if Hunters.isRingHunter(player, a) then return false end
			return true
		end
	else
		fallback_filter = base_filter
	end
	super_scan(self, dir, radius, sx, sy, fallback_filter, kind)
	clearIgnoredHunterTarget()
end

return _M
