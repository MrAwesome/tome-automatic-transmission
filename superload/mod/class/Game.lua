local _M = loadPrevious(...)

local Player = require "mod.class.Player"
local Actor = require "mod.class.Actor"
local Map = require "engine.Map"
local Config = require "mod.auto_use.config"
local SpamTimeout = require "mod.auto_use.spam_timeout"

local super_targetSetupKey = _M.targetSetupKey
function _M:targetSetupKey(...)
	local ret = super_targetSetupKey(self, ...)
	local key = self.targetmode_key
	if not key then return ret end

	local function guard(fct)
		if not fct then return fct end
		return function(...)
			if SpamTimeout.shouldIgnoreAccept(self, true) then return end
			return fct(...)
		end
	end

	if key.virtuals and key.virtuals.ACCEPT then
		key:addBind("ACCEPT", guard(key.virtuals.ACCEPT))
	end
	if key.commands then
		local Key = require "engine.Key"
		for _, sym in ipairs{Key._RETURN, Key._KP_ENTER} do
			local cmd = key.commands[sym]
			if cmd and cmd.ctrl then cmd.ctrl = guard(cmd.ctrl) end
		end
	end
	return ret
end

local super_mouseLeftClick = _M.mouseLeftClick
function _M:mouseLeftClick(mx, my)
	if not self.level then return end
	local p = self.player
	if p and p.markAutoExploreManual then p:markAutoExploreManual() end
	if not Config.leftClickHostileAutoUse() then
		return super_mouseLeftClick(self, mx, my)
	end

	local tmx, tmy = self.level.map:getMouseTile(mx, my)
	local a = self.level.map(tmx, tmy, Map.ACTOR)
	if not a or not p:canSee(a) then return end
	if p:enoughEnergy() and p:reactionToward(a) < 0 then
		p:iclicked(a)
		p:act()
	end
	return p:checktal()

end

return _M
