local _M = loadPrevious(...)

local Player = require "mod.class.Player"
local Actor = require "mod.class.Actor"
local Map = require "engine.Map"
local Config = require "mod.auto_use.config"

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
