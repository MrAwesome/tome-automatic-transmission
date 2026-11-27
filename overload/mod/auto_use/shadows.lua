local _M = {}

--- Enemy Doomed shadows are created with is_doomed_shadow = true and a summoner.
function _M.isDoomedShadow(actor)
	return actor and actor.is_doomed_shadow and not actor.dead
end

--- A shadow counts as aggressive only when it currently has an AI actor target
--- or is actively body-blocking. Location/wandering targets (ai_target.x/y)
--- do not count.
function _M.hasAggro(actor)
	local ai = actor.ai_target
	if ai and ai.actor then return true end

	local state = actor.ai_state
	if state and state.shadow_wall then return true end

	return false
end

--- True when the actor is an enemy Doomed shadow that is not pursuing anyone.
--- Never call player:reactionToward from here: reactionToward is temporarily
--- overridden during auto-explore/rest, so that would recurse.
function _M.isIgnorable(player, actor)
	if not _M.isDoomedShadow(actor) then return false end
	if not actor.summoner or actor.summoner == player then return false end
	if _M.hasAggro(actor) then return false end
	return true
end

return _M
