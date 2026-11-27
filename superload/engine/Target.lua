local _M = loadPrevious(...)

local Config = require "mod.auto_use.config"
local Shadows = require "mod.auto_use.shadows"

--- Prefer regular hostiles over enemy Doomed shadows that are not pursuing a
--- target. If no regular candidate exists, rerun the normal scan so shadows are
--- still selected as a fallback.
local super_scan = _M.scan
function _M:scan(dir, radius, sx, sy, filter, kind)
	local player = game and game.player
	if not player or self.source_actor ~= player or not Config.ignoreDoomedShadowsTargeting() then
		return super_scan(self, dir, radius, sx, sy, filter, kind)
	end
	if kind and kind ~= engine.Map.ACTOR then
		return super_scan(self, dir, radius, sx, sy, filter, kind)
	end

	local base_filter = filter
	if not base_filter and self.target_type and self.target_type.custom_scan_filter then
		base_filter = self.target_type.custom_scan_filter
	end

	local saw_non_shadow = false
	local shadow_filter = function(a)
		if self.source_actor and self.source_actor.canSee and not self.source_actor:canSee(a) then return false end
		if base_filter and not base_filter(a) then return false end
		if Shadows.isIgnorable(player, a) then return false end
		saw_non_shadow = true
		return true
	end

	super_scan(self, dir, radius, sx, sy, shadow_filter, kind)
	if saw_non_shadow then return end
	return super_scan(self, dir, radius, sx, sy, base_filter, kind)
end

return _M
