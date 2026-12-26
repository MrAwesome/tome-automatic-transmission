local _M = {}

--- The One That Hunts is summoned by the Writhing Ring of the Hunter and has
--- ring_actor set to the wearer. It is invulnerable and counts as hostile, so
--- target selection should not pick it automatically.
function _M.isRingHunter(player, actor)
	if not actor or actor.dead then return false end
	if not actor.ring_actor then return false end
	if player and actor.ring_actor ~= player then return false end
	return true
end

return _M
