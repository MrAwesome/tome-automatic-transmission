local _M = {}

--- Ordered enemy rank tiers. `min_rank` matches Actor:textRank values.
_M.tiers = {
	{id = "any",        label = "enemies",     min_rank = 1},
	{id = "normal",     label = "normal+",     min_rank = 2},
	{id = "elite",      label = "elite+",      min_rank = 3},
	{id = "rare",       label = "rare+",       min_rank = 3.2},
	{id = "unique",     label = "unique+",     min_rank = 3.5},
	{id = "boss",       label = "boss+",       min_rank = 4},
	{id = "elite_boss", label = "elite boss+", min_rank = 5},
}

local tiers_by_id = {}
for _, tier in ipairs(_M.tiers) do
	tiers_by_id[tier.id] = tier
end

function _M.label(tier_id)
	local tier = tiers_by_id[tier_id]
	return tier and tier.label or tostring(tier_id)
end

function _M.threshold(tier_id)
	local tier = tiers_by_id[tier_id]
	return tier and tier.min_rank or nil
end

function _M.count(ctx, tier_id)
	if ctx and ctx.rank_counts then
		return ctx.rank_counts[tier_id] or 0
	end
	local min_rank = _M.threshold(tier_id)
	if not min_rank then return 0 end
	local n = 0
	for _, foe in ipairs(ctx and ctx.spotted or {}) do
		if (foe.actor.rank or 1) >= min_rank then n = n + 1 end
	end
	return n
end

function _M.matches(ctx, rule)
	if not rule or not rule.tier or not rule.op then return false end
	local n = _M.count(ctx, rule.tier)
	local target = rule.n or 0
	if rule.op == ">=" then return n >= target
	elseif rule.op == "<=" then return n <= target
	elseif rule.op == "==" then return n == target
	end
	return false
end

function _M.describe(rule)
	if not rule or not rule.tier then return "?" end
	return ("%s%s%d"):format(_M.label(rule.tier), rule.op or "==", rule.n or 0)
end

--- Convert a legacy enemy_rank_max ceiling into an equivalent zero-count rule.
--- Returns nil when no tier can express the ceiling.
function _M.legacyRule(enemy_rank_max)
	if type(enemy_rank_max) ~= "number" then return nil end
	for _, tier in ipairs(_M.tiers) do
		if tier.min_rank > enemy_rank_max then
			return {tier = tier.id, op = "==", n = 0}
		end
	end
	return nil
end

return _M
