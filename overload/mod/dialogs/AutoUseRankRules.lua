require "engine.class"
local Dialog = require "engine.ui.Dialog"
local List = require "engine.ui.List"
local Textzone = require "engine.ui.Textzone"
local GetQuantity = require "engine.dialogs.GetQuantity"
local Ranks = require "mod.auto_use.ranks"

module(..., package.seeall, class.inherit(Dialog))

local OPS = {
	{id = ">=", label = "at least"},
	{id = "<=", label = "at most"},
	{id = "==", label = "exactly"},
}

local function opLabel(op)
	for _, entry in ipairs(OPS) do
		if entry.id == op then return entry.label end
	end
	return tostring(op)
end

local function tierChoices()
	local list = {}
	for _, tier in ipairs(Ranks.tiers) do
		list[#list + 1] = {name = tier.label, tier = tier.id}
	end
	return list
end

local function opChoices()
	local list = {}
	for _, entry in ipairs(OPS) do
		list[#list + 1] = {name = entry.label, op = entry.id}
	end
	return list
end

function _M:init(cfg, on_refresh)
	self.cfg = cfg
	self.on_refresh = on_refresh

	self:generateList()

	Dialog.init(self, "Enemy Rank Rules", math.floor(game.w * 0.5), math.floor(game.h * 0.45))

	self.c_help = Textzone.new{
		width = self.iw - 20,
		auto_height = true,
		text = "#WHITE#All rules must match. Counts include all visible hostiles.#LAST#",
	}
	self.c_list = List.new{
		width = self.iw - 20,
		height = self.ih - self.c_help.h - 30,
		scrollbar = true,
		list = self.list,
		fct = function(item) self:activate(item) end,
	}

	self:loadUI{
		{left = 10, top = 10, ui = self.c_help},
		{left = 10, top = self.c_help.h + 20, ui = self.c_list},
	}
	self:setFocus(self.c_list)
	self:setupUI()

	self.key:addBinds{
		EXIT = function()
			game:unregisterDialog(self)
			if self.on_refresh then self.on_refresh() end
		end,
	}
end

function _M:generateList()
	local list = {}
	local rules = self.cfg.enemy_rank_rules
	if type(rules) ~= "table" then
		rules = nil
		self.cfg.enemy_rank_rules = nil
	end

	for index, rule in ipairs(rules or {}) do
		list[#list + 1] = {
			name = ("%s %d %s"):format(opLabel(rule.op), rule.n or 0, Ranks.label(rule.tier)),
			action = "rule",
			index = index,
		}
	end
	list[#list + 1] = {name = "#LIGHT_GREEN#+ Add rule#LAST#", action = "add"}
	if rules and #rules > 0 then
		list[#list + 1] = {name = "#LIGHT_RED#Clear all#LAST#", action = "clear"}
	end

	self.list = list
	if self.c_list then
		self.c_list.list = list
		self.c_list:generate()
	end
end

function _M:activate(item)
	if not item then return end
	if item.action == "add" then
		self:addRule()
	elseif item.action == "clear" then
		self:clearAll()
	elseif item.action == "rule" then
		self:openRuleMenu(item.index)
	end
end

function _M:addRule()
	Dialog:listPopup("Add rule", "Choose enemy tier.", tierChoices(), 400, 400, function(tier)
		if not tier or not tier.tier then return end
		Dialog:listPopup("Add rule", "Choose comparison.", opChoices(), 400, 300, function(op)
			if not op or not op.op then return end
			game:registerDialog(GetQuantity.new("Add rule", "Number of enemies (0-20)", 1, 20, function(qty)
				self.cfg.enemy_rank_rules = self.cfg.enemy_rank_rules or {}
				self.cfg.enemy_rank_rules[#self.cfg.enemy_rank_rules + 1] = {
					tier = tier.tier,
					op = op.op,
					n = util.bound(math.floor(qty), 0, 20),
				}
				self:generateList()
			end, 0))
		end)
	end)
end

function _M:clearAll()
	Dialog:yesnoPopup("Clear all rules", "Remove all enemy rank rules?", function(ok)
		if not ok then return end
		self.cfg.enemy_rank_rules = {}
		self:generateList()
	end)
end

function _M:openRuleMenu(index)
	local rules = self.cfg.enemy_rank_rules
	local rule = rules and rules[index]
	if not rule then return end

	local list = {
		{name = "Change tier", what = "tier"},
		{name = "Change comparison", what = "op"},
		{name = "Change count", what = "count"},
		{name = "#LIGHT_RED#Delete#LAST#", what = "delete"},
	}
	Dialog:listPopup("Rule: " .. Ranks.describe(rule), "Choose an action.", list, 400, 260, function(choice)
		if not choice then return end
		if choice.what == "tier" then
			self:changeTier(rule)
		elseif choice.what == "op" then
			self:changeOp(rule)
		elseif choice.what == "count" then
			self:changeCount(rule)
		elseif choice.what == "delete" then
			for i, entry in ipairs(rules) do
				if entry == rule then table.remove(rules, i) break end
			end
			self:generateList()
		end
	end)
end

function _M:changeTier(rule)
	Dialog:listPopup("Change tier", "Choose enemy tier.", tierChoices(), 400, 400, function(choice)
		if not choice or not choice.tier then return end
		rule.tier = choice.tier
		self:generateList()
	end)
end

function _M:changeOp(rule)
	Dialog:listPopup("Change comparison", "Choose comparison.", opChoices(), 400, 300, function(choice)
		if not choice or not choice.op then return end
		rule.op = choice.op
		self:generateList()
	end)
end

function _M:changeCount(rule)
	game:registerDialog(GetQuantity.new("Change count", "Number of enemies (0-20)", rule.n or 1, 20, function(qty)
		rule.n = util.bound(math.floor(qty), 0, 20)
		self:generateList()
	end, 0))
end

return _M
