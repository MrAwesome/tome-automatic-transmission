config.settings.tome = config.settings.tome or {}
config.settings.tome.auto_use_tweaks = config.settings.tome.auto_use_tweaks or {}
config.settings.tome.auto_use_tweaks.talent_prefs = config.settings.tome.auto_use_tweaks.talent_prefs or {}
if config.settings.tome.auto_use_tweaks.no_auto_use_during_speed_talents == nil then
	config.settings.tome.auto_use_tweaks.no_auto_use_during_speed_talents = true
end
if config.settings.tome.auto_use_tweaks.equilibrium_fail_chance_threshold == nil then
	config.settings.tome.auto_use_tweaks.equilibrium_fail_chance_threshold = 0
end
if config.settings.tome.auto_use_tweaks.debuff_fail_chance_threshold == nil then
	config.settings.tome.auto_use_tweaks.debuff_fail_chance_threshold = 0
end
if config.settings.tome.auto_use_tweaks.stop_auto_explore_on_lost_enemy_sight == nil then
	config.settings.tome.auto_use_tweaks.stop_auto_explore_on_lost_enemy_sight = true
end
if config.settings.tome.auto_use_tweaks.ignore_doomed_shadows_auto_explore == nil then
	config.settings.tome.auto_use_tweaks.ignore_doomed_shadows_auto_explore = false
end
if config.settings.tome.auto_use_tweaks.ignore_doomed_shadows_auto_use == nil then
	config.settings.tome.auto_use_tweaks.ignore_doomed_shadows_auto_use = false
end
if config.settings.tome.auto_use_tweaks.ignore_doomed_shadows_targeting == nil then
	config.settings.tome.auto_use_tweaks.ignore_doomed_shadows_targeting = false
end
if config.settings.tome.auto_use_tweaks.ignore_one_that_hunts_targeting == nil then
	config.settings.tome.auto_use_tweaks.ignore_one_that_hunts_targeting = false
end
