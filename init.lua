long_name = "Automatic Transmission"
short_name = "automatic_transmission"
for_module = "tome"
version = {1,7,6}
addon_version = {1,2,0}
weight = 100
author = { "Gleesus", "admin@gleesus.net" }
homepage = "https://github.com/MrAwesome/tome-automatic-transmission"
description = [[
[b]Greatly improved auto-use, giving you fine-grained control over when talents are used.[/b]

[i][color=#FFCC66](Not recommended for new players. Come back after your first win!)[/color][/i]

[b][color=#FFD700]Features:[/color][/b]
[list]
[*]Auto-use for all talents, even ones with 0 cooldown (like Shoot!)
[*]Smarter sustain re-enables
[*]Precise range and HP thresholds
[*]Support for ranges over 10
[*]Rest will wait for cooldown on auto-use talents too (in any case where it wouldn't cause a loop)
[*]Auto-explore can stop when an enemy leaves sight
[*]Rest fully before continuing auto-explore after combat
[*]Option to ignore docile Doomed shadows (options for rest, auto-use, and targeting)
[*]Option to ignore The One That Hunts (Writhing Ring of the Hunter) when targeting
[*]Optional Enter spam timeout during auto-explore targeting, with optional escalating punishment
[*]Talent priority list you can edit live
[/list]

[b][color=#FFD700]Per-talent rules[/color][/b] (right-click a talent to configure):
[list]
[*][b]Trigger:[/b] auto each turn or only on left-click
[*][b]Enemies:[/b] require hostiles, require none visible, require none adjacent, safe only, or ignore
[*][b]HP:[/b] fire when health is above/below a threshold
[*][b]Debuff:[/b] require specific detrimental effect type (physical/mental/magical/any)
[*][b]Enemy ranks:[/b] count conditions over all visible hostiles (e.g. 3+ rare, no elite+)
[*][b]Range:[/b] talent_max, not_adjacent, two_tiles, or melee
[*][b]Distance band:[/b] overrides Range with custom min/max (min applies to all enemies, max needs one within)
[*][b]Resting:[/b] only while resting or only while not resting
[*][b]Sustained:[/b] turn on when safe or off when enemies appear ("when safe" means no visible hostiles, not blind, and out of combat)
[/list]

[b][color=#FFD700]Default hotkeys:[/color][/b]
[list]
[*]Toggle auto-accept-target: [font=monospace]ALT+F1[/font]
[*]Toggle auto-use on/off: [font=monospace]CTRL+P[/font] (or [font=monospace]ALT+SHIFT+P[/font] for a separate additional disable)
[*]Edit priority order list: [font=monospace]ALT+SHIFT+O[/font]
[/list]

[b][color=#FFD700]Adds game options:[/color][/b]
[list]
[*][b]"No auto-use during speed talents"[/b] - enabled by default, prevents auto-use during movement infusions, Lightning Speed, Step Up, Escape, etc.
[*][b]"Skip auto-use when EQ fail chance >= threshold"[/b] - threshold from 0-100%, defaults to 0% (skip whenever any failure chance exists)
[*][b]"Skip auto-use when debuff fail chance >= threshold"[/b] - threshold from 0-100%, defaults to 0% (skip whenever any applicable debuff failure chance exists)
[*][b]"Ignore docile shadows"[/b] toggles for auto-explore/rest, auto-use, and targeting - all disabled by default
[*][b]"Ignore The One That Hunts when targeting"[/b] toggle - disabled by default
[*][b]"Rest to full and resume auto-explore after combat"[/b] - enabled by default
[*][b]"Hide rest dialog during auto-explore rest"[/b] - enabled by default
[*][b]"Rest waits for constrained auto-use cooldowns"[/b] - enabled by default
[*][b]"Left-click hostile triggers auto-use"[/b] - enabled by default
[*][b]"Resume auto-use after manual targeting"[/b] - enabled by default
[*][b]"Spam timeout for Enter during auto-explore targeting"[/b] - disabled by default; timeout seconds supports floats (default 1.0)
[*][b]"Punish Enter spam"[/b] - disabled by default; each ignored press adds 1 second to the timeout, fading over 15 seconds
[/list]

Based originally on this very sweet addon:
[url=https://te4.org/games/addons/tome/auto_use_tweaks]https://te4.org/games/addons/tome/auto_use_tweaks[/url]

[b]NOTE:[/b] the author is a software engineer, but as an experiment this was heavily vibecoded, so do not be surprised if your character turns into a pumpkin
[b]NOTE 2:[/b] the author has beaten Insane/RL twice with this addon enabled. maybe the robots are good at coding now
]]
tags = {'auto-use', 'tweaks', 'auto', 'talent', 'use', 'custom'}
overload = true
superload = true
hooks = true
data = true
