# Hacking Guide

## Adding a new rule condition

1. Add field to `_M.defaults` in `config.lua`
2. Add check in `evaluate.lua` `evaluate()` function
3. Add UI toggle in `AutoUseOptions:generateList()`
4. Add description mapping in `summary.lua` `describe()`

Count-style rank conditions live in `ranks.lua` so tier labels and thresholds are shared
by `evaluate.lua`, `summary.lua`, and the dialogs.

## The evaluation pipeline

```
Evaluate.buildContext(self, left_click, lc_target)
  → spotted[] (hostile actors in LOS)
  → physical/mental/magical (detrimental effect flags)
  → max_rank (highest enemy rank)
  → rank_counts (visible foes per rank tier)
  → left_click (boolean)
  → lc_target

Evaluate.evaluate(self, cfg, ctx, talent, talent_range)
  → true/false (can this talent fire?)
  → handles sustained toggle logic internally
```

### Context is computed once per tick in `Player:automaticTalents()`.
Rules loop over the cached context — no redundant FOV calls.

## Order of evaluation

1. `enabled` flag
2. `trigger` (auto vs left-click)
3. `resting` state
4. `in_combat` state
5. `enemy_presence` (require/none_visible/no_adjacent/is_safe)
6. `hp` threshold
7. `effects` filter
8. `enemy_rank_rules` + legacy `enemy_rank_max` filter
9. `sustained` mode (return early for sustain toggles)
10. `distance` band (overrides `range`) or `range` checks against spotted foes

## Cross-character prefs

`prefs.lua` serializes to a `game:saveSettings()` chunk.
Format is Lua code written to the settings file:

```lua
tome.auto_use_tweaks.talent_prefs = {
  ["T_SHOOT"] = { trigger = "auto", enemy_presence = "require", range = "not_adjacent" },
  ["power:charm/torque:mindblast"] = { enemy_presence = "require", range = "talent_max" },
  ["inscription:INFUSION:_HEALING"] = { hp = {op="<", pct=60} },
}
```

Item prefs use power identity, not item name: inscriptions use `inscription:*`,
talent-granting items use `talent:*`, and `use_power` charms use the power ego's
keywords (`power:<type>/<subtype>:<keywords>`). Per-character config remains
per item object, so individual items can still override these defaults.

To reset a talent's global pref: `Prefs.set(tid, nil)`.
To reset all: clear `config.settings.tome.auto_use_tweaks.talent_prefs`.

## Key modules reference

| File | Purpose |
|------|---------|
| `auto_use/config.lua` | Schema, `get()`, `set()`, `enable()`, `disable()` |
| `auto_use/evaluate.lua` | `buildContext()`, `evaluate()`, `isSafe()` |
| `auto_use/ranks.lua` | Rank tiers, count/match/describe/legacy helpers |
| `auto_use/prefs.lua` | `get()`, `set()`, `save()` (cross-char) |
| `auto_use/summary.lua` | `describe(cfg)` → human string |
| `auto_use/spam_timeout.lua` | Enter spam timeout guard for auto-explore targeting (real-time cooldown + decay) |
| `dialogs/AutoUseOptions.lua` | Rule builder dialog |
| `dialogs/AutoUseRankRules.lua` | Enemy rank count-rule sub-dialog |
| `dialogs/AutoUserOrderListDialog.lua` | Ordering + rule summary column |

## Common pitfalls

- `AutoUseOptions:init()` receives `item` with `{name=tid, display_name=...}` — NOT `(player, tid)`
- `talents_auto[tid]` is boolean `true` when enabled — do NOT store mode numbers there
- `evaluate()` does NOT call `preUseTalent` or check cooldowns — the caller (`Player:automaticTalents()`) handles those
- Item talents (`use_power`) create a fake `t = {name=tid, mode="activated", ...}` with no real talent def
