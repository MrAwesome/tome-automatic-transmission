local KeyBind = require 'engine.KeyBind'

class:bindHook('ToME:load', function(self, data)
  KeyBind:defineAction {
    default = { 'sym:_p:false:true:true:false' },
    type = 'TOGGLE_AUTO_USE',
    group = 'miscellaneous',
    name = 'Toggle auto-use ON/OFF',
  }
end)

class:bindHook('ToME:load', function(self, data)
  KeyBind:defineAction {
    default = { 'sym:_o:false:true:true:false' },
    type = 'AUTO_USE_LIST',
    group = 'miscellaneous',
    name = 'Set talent auto-use ordering',
  }
end)

class:bindHook('ToME:runDone', function(self, data)
  game.key:addBinds {
    TOGGLE_AUTO_USE = function()
      local p = game.player
      if p.talents_auto_off then
        p.talents_auto_off = false
        game.log("Auto-use Enabled")
      else
        p.talents_auto_off = true
        game.log("Auto-use Disabled")
      end
    end,
    AUTO_USE_LIST = function()
      local AutoUserOrderListDialog = require('mod.dialogs.AutoUserOrderListDialog')
      game:registerDialog(AutoUserOrderListDialog.new(game))
    end,
  }

  local SpamTimeout = require "mod.auto_use.spam_timeout"
  local old_any_key = game.key.any_key
  game.key.any_key = function(sym, ctrl, shift, alt, meta, unicode, isup, key)
    if not isup and SpamTimeout.isEnterKey(sym) and SpamTimeout.shouldIgnoreAccept(game, false) then
      return
    end
    if not isup and game.player and game.player.markAutoExploreManual then
      game.player:markAutoExploreManual()
    end
    if old_any_key then return old_any_key(sym, ctrl, shift, alt, meta, unicode, isup, key) end
  end
end)

class:bindHook("GameOptions:tabs", function(self, data)
  data.tab("[AT]", function() self.list = { automatic_transmission = true } end)
end)

class:bindHook("GameOptions:generateList", function(self, data)
  if not data.list.automatic_transmission then return end

  local Textzone = require "engine.ui.Textzone"
  local GetQuantitySlider = require "engine.dialogs.GetQuantitySlider"
  local GetQuantity = require "engine.dialogs.GetQuantity"
  local Config = require "mod.auto_use.config"

  local zone = Textzone.new{
    width = self.c_desc.w,
    height = self.c_desc.h,
    text = string.toTString [[When enabled, automatic talents are not used while a movement effect that any non-movement action would cancel is active. This covers movement infusions, Lightning Speed, Step Up, Escape, and similar effects.

Movement and other actions you perform manually are unaffected. Disable this if you want auto-use to keep firing during those effects.]]
  }
  data.list[#data.list+1] = {
    zone = zone,
    name = string.toTString"#GOLD##{bold}#Disable auto-use during speed talents#WHITE##{normal}#",
    status = function(item) return Config.noAutoUseDuringSpeedTalents() and "enabled" or "disabled" end,
    fct = function(item)
      Config.setNoAutoUseDuringSpeedTalents(not Config.noAutoUseDuringSpeedTalents())
      self.c_list:drawItem(item)
    end,
  }

  local eq_zone = Textzone.new{
    width = self.c_desc.w,
    height = self.c_desc.h,
    text = string.toTString [[Automatic use skips talents subject to equilibrium failure when the current fail chance is at least this threshold. Set to 0 to skip whenever there is any chance of failure; set to 100 to skip only guaranteed failures.]]
  }
  data.list[#data.list+1] = {
    zone = eq_zone,
    name = string.toTString"#GOLD##{bold}#Skip auto-use when EQ fail chance >= threshold#WHITE##{normal}#",
    status = function(item) return ("%d%%"):format(Config.equilibriumFailChanceThreshold()) end,
    fct = function(item)
      game:registerDialog(GetQuantitySlider.new(_t"Equilibrium fail chance threshold", _t"From 0 to 100", Config.equilibriumFailChanceThreshold(), 0, 100, 1, function(value)
        Config.setEquilibriumFailChanceThreshold(value)
        self.c_list:drawItem(item)
      end))
    end,
  }

  local debuff_zone = Textzone.new{
    width = self.c_desc.w,
    height = self.c_desc.h,
    text = string.toTString [[Automatic use skips talents when combined debuff failure chance meets this threshold. This combines generic talent failure chance with applicable spell, nature, and mind failure chances. Equilibrium failure has its own setting. Set to 0 to skip whenever any debuff failure chance exists.]]
  }
  data.list[#data.list+1] = {
    zone = debuff_zone,
    name = string.toTString"#GOLD##{bold}#Skip auto-use when debuff fail chance >= threshold#WHITE##{normal}#",
    status = function(item) return ("%d%%"):format(Config.debuffFailChanceThreshold()) end,
    fct = function(item)
      game:registerDialog(GetQuantitySlider.new(_t"Debuff fail chance threshold", _t"From 0 to 100", Config.debuffFailChanceThreshold(), 0, 100, 1, function(value)
        Config.setDebuffFailChanceThreshold(value)
        self.c_list:drawItem(item)
      end))
    end,
  }

  local sight_zone = Textzone.new{
    width = self.c_desc.w,
    height = self.c_desc.h,
    text = string.toTString [[When enabled, auto-explore stops if an enemy seen during combat is still alive but no longer visible. This covers enemies that flee, turn invisible, or become stealthed. Blindness also stops auto-explore while a tracked enemy is alive.]]
  }
  data.list[#data.list+1] = {
    zone = sight_zone,
    name = string.toTString"#GOLD##{bold}#Stop auto-explore if enemy leaves sight#WHITE##{normal}#",
    status = function(item) return Config.stopAutoExploreOnLostEnemySight() and "enabled" or "disabled" end,
    fct = function(item)
      Config.setStopAutoExploreOnLostEnemySight(not Config.stopAutoExploreOnLostEnemySight())
      self.c_list:drawItem(item)
    end,
  }

  local rest_to_full_zone = Textzone.new{
    width = self.c_desc.w,
    height = self.c_desc.h,
    text = string.toTString [[When enabled, after auto-explore combat ends the player rests to full and then resumes auto-explore automatically. Disable this to keep vanilla auto-explore behavior of stopping instead.]]
  }
  data.list[#data.list+1] = {
    zone = rest_to_full_zone,
    name = string.toTString"#GOLD##{bold}#Rest to full and resume auto-explore after combat#WHITE##{normal}#",
    status = function(item) return Config.restToFullAfterCombat() and "enabled" or "disabled" end,
    fct = function(item)
      Config.setRestToFullAfterCombat(not Config.restToFullAfterCombat())
      self.c_list:drawItem(item)
    end,
  }

  local rest_dialog_zone = Textzone.new{
    width = self.c_desc.w,
    height = self.c_desc.h,
    text = string.toTString [[When enabled, the rest popup is hidden while resting automatically after auto-explore combat. The rest still stops normally on Enter; disable this to show the normal resting dialog.]]
  }
  data.list[#data.list+1] = {
    zone = rest_dialog_zone,
    name = string.toTString"#GOLD##{bold}#Hide rest dialog during auto-explore rest#WHITE##{normal}#",
    status = function(item) return Config.hideAutoExploreRestDialog() and "enabled" or "disabled" end,
    fct = function(item)
      Config.setHideAutoExploreRestDialog(not Config.hideAutoExploreRestDialog())
      self.c_list:drawItem(item)
    end,
  }

  local spam_timeout_zone = Textzone.new{
    width = self.c_desc.w,
    height = self.c_desc.h,
    text = string.toTString [[When enabled, repeated Enter presses used to accept targets during auto-explore combat are ignored if they arrive faster than the spam timeout. Each ignored press logs a message. This never applies while resting or when Auto-accept target mode is enabled.]]
  }
  data.list[#data.list+1] = {
    zone = spam_timeout_zone,
    name = string.toTString"#GOLD##{bold}#Spam timeout for Enter during auto-explore targeting#WHITE##{normal}#",
    status = function(item) return Config.spamTimeoutEnabled() and "enabled" or "disabled" end,
    fct = function(item)
      Config.setSpamTimeoutEnabled(not Config.spamTimeoutEnabled())
      self.c_list:drawItem(item)
    end,
  }

  local spam_timeout_seconds_zone = Textzone.new{
    width = self.c_desc.w,
    height = self.c_desc.h,
    text = string.toTString [[Minimum real-time delay in seconds between accepted Enter presses during auto-explore targeting. Fractional values such as 0.5 are supported.]]
  }
  data.list[#data.list+1] = {
    zone = spam_timeout_seconds_zone,
    name = string.toTString"#GOLD##{bold}#Spam timeout (seconds)#WHITE##{normal}#",
    status = function(item) return ("%g s"):format(Config.spamTimeoutSeconds()) end,
    fct = function(item)
      game:registerDialog(GetQuantity.new(_t"Spam timeout", _t"Seconds (0.1-10)", Config.spamTimeoutSeconds(), 10, function(value)
        Config.setSpamTimeoutSeconds(value)
        self.c_list:drawItem(item)
      end, 0.1))
    end,
  }

  local punish_spam_zone = Textzone.new{
    width = self.c_desc.w,
    height = self.c_desc.h,
    text = string.toTString [[When enabled, each ignored Enter spam press adds one second to the spam timeout. Extra timeout seconds gradually fade away over the following 15 seconds while no more spam is detected.]]
  }
  data.list[#data.list+1] = {
    zone = punish_spam_zone,
    name = string.toTString"#GOLD##{bold}#Punish Enter spam (+1s timeout per ignored press)#WHITE##{normal}#",
    status = function(item) return Config.punishSpam() and "enabled" or "disabled" end,
    fct = function(item)
      Config.setPunishSpam(not Config.punishSpam())
      self.c_list:drawItem(item)
    end,
  }

  local rest_wait_zone = Textzone.new{
    width = self.c_desc.w,
    height = self.c_desc.h,
    text = string.toTString [[When enabled, resting waits for cooldowns of auto-use talents whose rules stop them from firing while resting (for example enemy-required or range-limited talents). Disable this to make rest ignore auto-use talents completely like vanilla.]]
  }
  data.list[#data.list+1] = {
    zone = rest_wait_zone,
    name = string.toTString"#GOLD##{bold}#Rest waits for constrained auto-use cooldowns#WHITE##{normal}#",
    status = function(item) return Config.restWaitsAutoCooldowns() and "enabled" or "disabled" end,
    fct = function(item)
      Config.setRestWaitsAutoCooldowns(not Config.restWaitsAutoCooldowns())
      self.c_list:drawItem(item)
    end,
  }

  local left_click_zone = Textzone.new{
    width = self.c_desc.w,
    height = self.c_desc.h,
    text = string.toTString [[When enabled, left-clicking a visible hostile triggers a turn and left-click auto-use talents (instead of requiring a configured left-click attack talent). Disable this to restore vanilla left-click behavior.]]
  }
  data.list[#data.list+1] = {
    zone = left_click_zone,
    name = string.toTString"#GOLD##{bold}#Left-click hostile triggers auto-use#WHITE##{normal}#",
    status = function(item) return Config.leftClickHostileAutoUse() and "enabled" or "disabled" end,
    fct = function(item)
      Config.setLeftClickHostileAutoUse(not Config.leftClickHostileAutoUse())
      self.c_list:drawItem(item)
    end,
  }

  local resume_auto_use_zone = Textzone.new{
    width = self.c_desc.w,
    height = self.c_desc.h,
    text = string.toTString [[When enabled, auto-use continues after a manually-targeted auto-use talent resolves if you still have energy (for example after an instant no-energy talent). Disable this to make auto-use stop after manual targeting.]]
  }
  data.list[#data.list+1] = {
    zone = resume_auto_use_zone,
    name = string.toTString"#GOLD##{bold}#Resume auto-use after manual targeting#WHITE##{normal}#",
    status = function(item) return Config.resumeAutoUseAfterTargeting() and "enabled" or "disabled" end,
    fct = function(item)
      Config.setResumeAutoUseAfterTargeting(not Config.resumeAutoUseAfterTargeting())
      self.c_list:drawItem(item)
    end,
  }

  local shadow_explore_zone = Textzone.new{
    width = self.c_desc.w,
    height = self.c_desc.h,
    text = string.toTString [[When enabled, auto-explore and rest ignore enemy Doomed shadows that are not currently pursuing a target. A shadow that targets you or an ally, or that is body-blocking with Shadow Wall, counts as hostile again immediately. Your own Doomed shadows are never ignored.]]
  }
  data.list[#data.list+1] = {
    zone = shadow_explore_zone,
    name = string.toTString"#GOLD##{bold}#Ignore docile shadows in auto-explore/rest#WHITE##{normal}#",
    status = function(item) return Config.ignoreDoomedShadowsAutoExplore() and "enabled" or "disabled" end,
    fct = function(item)
      Config.setIgnoreDoomedShadowsAutoExplore(not Config.ignoreDoomedShadowsAutoExplore())
      self.c_list:drawItem(item)
    end,
  }

  local shadow_auto_use_zone = Textzone.new{
    width = self.c_desc.w,
    height = self.c_desc.h,
    text = string.toTString [[When enabled, auto-use enemy detection and "safe" checks ignore enemy Doomed shadows that are not currently pursuing a target. The separate Combat rule still uses normal game combat state. Your own Doomed shadows are never ignored.]]
  }
  data.list[#data.list+1] = {
    zone = shadow_auto_use_zone,
    name = string.toTString"#GOLD##{bold}#Ignore docile shadows in auto-use#WHITE##{normal}#",
    status = function(item) return Config.ignoreDoomedShadowsAutoUse() and "enabled" or "disabled" end,
    fct = function(item)
      Config.setIgnoreDoomedShadowsAutoUse(not Config.ignoreDoomedShadowsAutoUse())
      self.c_list:drawItem(item)
    end,
  }

  local shadow_targeting_zone = Textzone.new{
    width = self.c_desc.w,
    height = self.c_desc.h,
    text = string.toTString [[When enabled, target selection prefers any regular hostile over an enemy Doomed shadow that is not currently pursuing a target. Shadows are still selected when they are the only valid targets. Your own Doomed shadows are never ignored.]]
  }
  data.list[#data.list+1] = {
    zone = shadow_targeting_zone,
    name = string.toTString"#GOLD##{bold}#Ignore docile shadows when targeting#WHITE##{normal}#",
    status = function(item) return Config.ignoreDoomedShadowsTargeting() and "enabled" or "disabled" end,
    fct = function(item)
      Config.setIgnoreDoomedShadowsTargeting(not Config.ignoreDoomedShadowsTargeting())
      self.c_list:drawItem(item)
    end,
  }

  local hunter_targeting_zone = Textzone.new{
    width = self.c_desc.w,
    height = self.c_desc.h,
    text = string.toTString [[When enabled, automatic and scan target selection skip The One That Hunts, the invulnerable creature summoned by the Writhing Ring of the Hunter. Other hostiles are targeted instead; the Hunter can still be selected manually.]]
  }
  data.list[#data.list+1] = {
    zone = hunter_targeting_zone,
    name = string.toTString"#GOLD##{bold}#Ignore The One That Hunts when targeting#WHITE##{normal}#",
    status = function(item) return Config.ignoreOneThatHuntsTargeting() and "enabled" or "disabled" end,
    fct = function(item)
      Config.setIgnoreOneThatHuntsTargeting(not Config.ignoreOneThatHuntsTargeting())
      self.c_list:drawItem(item)
    end,
  }
end)

class:bindHook("ToME:run", function(self, data)
	KeyBind:load("toggle-autotarget")
	game.key:addBinds {
		TOGGLE_AUTOTARGET = function()
			config.settings.auto_accept_target  = not config.settings.auto_accept_target
			game.log("#GOLD#Auto-accept target mode: %s", config.settings.auto_accept_target and "#LIGHT_GREEN#enabled" or "#LIGHT_RED#disabled")
			end
		}
end)
