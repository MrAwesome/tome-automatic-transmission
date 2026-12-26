# Config Schema

Each talent has a rule table stored in `game.player.talents_auto_config[key]`
(or cross-character in `config.settings.tome.auto_use_tweaks.talent_prefs[key]`).
For normal talents `key` is the talent ID. For usable items the per-character key
is a stable per-object key, because object-use talent IDs are reassigned when
inventory changes. Cross-character item prefs use the item's power identity instead,
so different tiers/prefixes/rare names of the same power share defaults.

## Fields

| Field | Type | Default | Description |
|-------|------|---------|-------------|
| `enabled` | boolean | `true` | Master switch |
| `trigger` | `"auto"\|"left_click"` | `"auto"` | When to fire |
| `enemy_presence` | `nil\|"require"\|"none_visible"\|"no_adjacent"\|"is_safe"` | `nil` | Enemy visibility / spacing / safety requirement. Legacy `"forbid"` is read as `"is_safe"`. |
| `hp` | `nil\|{op, pct}` | `nil` | HP threshold (e.g. `{op="<", pct=80}`) |
| `hp_custom` | `nil\|{op, pct}` | `nil` | Custom HP override. Takes precedence over `hp` when set. Supports any 0-100 value. |
| `effects` | `nil\|"physical"\|"mental"\|"magical"\|"any"` | `nil` | Detrimental effect filter |
| `enemy_rank_max` | `nil\|number` | `nil` | Legacy max enemy rank ceiling (2 = skip elites+). Still honored; migrated by the dialog. |
| `enemy_rank_rules` | `nil\|{tier, op, n}[]` | `nil` | AND-ed count predicates over all visible hostiles. Tier: `any`, `normal`, `elite`, `rare`, `unique`, `boss`, `elite_boss`. Op: `>=`, `<=`, `==`. `n` is 0-20. |
| `distance` | `nil\|{min, max}` | `nil` | Euclidean (rounded) distance band. Overrides `range` when set. `min` applies to every visible foe; `max` needs at least one foe within it. |
| `range` | `nil\|"talent_max"\|"not_adjacent"\|"two_tiles"\|"melee"` | `nil` | Range mode (uses `core.fov.distance`). `talent_max` uses effective reach: ball = range + live radius, cone = cone length, otherwise range. Ignored when `distance` is set. |
| `resting` | `nil\|true\|false` | `nil` | Resting state filter |
| `in_combat` | `nil\|true\|false` | `nil` | Combat state filter (`self.in_combat`) |
| `sustained` | `nil\|"on_when_safe"\|"off_when_enemies"\|"off_when_enemies_on_when_safe"` | `nil` | Sustained behavior |

## Global Options

Stored in `config.settings.tome.auto_use_tweaks` and persisted together in
`settings/tome.auto_use_tweaks.settings.cfg`; shared across characters.
Change them from the game menu: **Game Options → Gameplay** (addon `[AT]` tab).

| Option | Type | Default | Description |
|--------|------|---------|-------------|
| `no_auto_use_during_speed_talents` | boolean | `true` | Refuse auto-use during speed talents/effects that any non-movement action would cancel (movement infusion, Lightning Speed, Step Up, Escape, Hunter). Detection uses the `wild_speed`, `lightning_speed`, and `step_up` temporary values set by those effects. |
| `equilibrium_fail_chance_threshold` | integer (0-100) | `0` | Skip auto-use for talents subject to equilibrium failure when current failure chance is greater than zero and at least this percentage. `0` skips whenever there is any chance of failure; `100` skips only guaranteed failures. |
| `debuff_fail_chance_threshold` | integer (0-100) | `0` | Skip auto-use when combined debuff failure chance is greater than zero and at least this percentage. Combines applicable `talent_fail_chance`, `spell_failure`, `nature_failure`, and `mind_failure` checks; equilibrium is separate. |
| `ignore_doomed_shadows_auto_explore` | boolean | `false` | Auto-explore and rest ignore enemy Doomed shadows with no current AI target. |
| `ignore_doomed_shadows_auto_use` | boolean | `false` | Auto-use enemy detection ignores enemy Doomed shadows with no current AI target. |
| `ignore_doomed_shadows_targeting` | boolean | `false` | Target selection prefers regular hostiles over enemy Doomed shadows with no current AI target. |
| `ignore_one_that_hunts_targeting` | boolean | `false` | Automatic/scan target selection skips The One That Hunts, the invulnerable creature summoned by the Writhing Ring of the Hunter. |
| `rest_to_full_after_combat` | boolean | `true` | After auto-explore combat ends, rest to full and resume auto-explore automatically. Disable for vanilla auto-explore stopping behavior. |
| `rest_waits_auto_cooldowns` | boolean | `true` | Rest waits for cooldowns of auto-use talents whose rules prevent firing during rest. Disable to make rest ignore auto-use talents like vanilla. |
| `left_click_hostile_auto_use` | boolean | `true` | Left-clicking a visible hostile performs a turn and runs left-click auto-use talents. Disable to restore vanilla left-click behavior. |
| `resume_auto_use_after_targeting` | boolean | `true` | Continue auto-use after a manually-targeted auto-use talent resolves if the player still has energy. |
| `hide_auto_explore_rest_dialog` | boolean | `true` | Hide the rest popup while resting automatically after auto-explore combat. Rest still stops normally on Enter. |
| `spam_timeout_enabled` | boolean | `false` | Ignore repeated Enter presses that accept targets during auto-explore combat when they arrive faster than `spam_timeout_seconds`. Each ignored press logs `[AT] Enter spam detected, ignored! Slow down, cowboy.`. Once a lockout with at least one ignored press expires, it logs `[AT] Enter spam timeout ended.`. Never applies while resting or while Auto-accept target is enabled. |
| `spam_timeout_seconds` | number (0-60) | `1.0` | Minimum real-time delay in seconds between accepted Enter presses. Fractional values are supported. |
| `punish_spam` | boolean | `false` | Each ignored Enter spam press adds 1 second to the spam timeout. Extra timeout seconds decay linearly to zero over 15 seconds after the last ignored press. |

## Semantics

- **`trigger = "left_click"`** — talent only fires when player left-clicked a hostile target this tick
- **`enemy_presence = "none_visible"`** — requires no visible hostiles; blind and combat state are irrelevant
- **`enemy_presence = "no_adjacent"`** — requires no adjacent visible hostiles; zero visible enemies passes. Combine with `in_combat = true` for "in combat with no adjacent enemy".
- **`enemy_presence = "is_safe"`** — requires no visible hostiles, not blind, and not in combat. Respects the auto-use Doomed shadow setting.
- **`in_combat = true|false`** — requires `self.in_combat` to match; independent of `enemy_presence`
- **`enemy_rank_rules`** — every rule must match. Counts include all visible hostiles (`ctx.spotted`), not just enemies within talent range. Zero visible enemies means all counts are 0, so `==0` rules pass and `>=1` rules fail. Tier thresholds: `any` = rank 1+, `normal` = 2+, `elite` = 3+, `rare` = 3.2+, `unique` = 3.5+, `boss` = 4+, `elite_boss` = 5+. Rank rules decide *when* a talent fires, not which enemy is targeted.
- **`enemy_rank_max`** — legacy ceiling, still honored when present. The rule dialog migrates it to the equivalent zero-count rule (for example `enemy_rank_max = 2` becomes `elite+ == 0`) when possible.
- **`range = "talent_max"`** — enemy must be within the talent's effective reach. The radius is read live via `Actor:getTalentRadius()`, so talent-point/stat scaling is included. Ball AoEs use `range + radius`; self-centred balls use `radius`; cones use their cone length; beams/bolts/hits use `range`.
- **`range = "not_adjacent"`** — no visible enemy may be adjacent, and at least one enemy must be ≥2 tiles AND within effective talent reach
- **`distance`** — overrides `range` when set. Any visible enemy closer than `min` blocks; at least one visible enemy must be within `max`. Also requires at least one visible enemy.
- **`sustained = "on_when_safe"`** — activates sustain when safe, won't sustain otherwise
- **`sustained = "off_when_enemies"`** — deactivates sustain when enemies appear
- **`sustained = "off_when_enemies_on_when_safe"`** — activates sustain when safe, deactivates it when enemies appear (combines both options above)
- **Ignored Doomed shadows** — an enemy Doomed shadow (`is_doomed_shadow`) counts as "docile" when it has no current AI actor target (`ai_target.actor`) and no active `shadow_wall`; location/wandering targets do not count. Shadows owned by the player (`summoner == player`) are never ignored. The three `ignore_doomed_shadows_*` options are independent. Auto-use shadow ignoring affects enemy-list rules and `is_safe`; the separate `in_combat` rule still uses normal game combat state. Target selection falls back to a shadow when no regular hostile is valid.
- **Ignored ring hunter** — The One That Hunts is identified by `ring_actor` matching the player. With `ignore_one_that_hunts_targeting` enabled, target scan and auto-use target selection skip it; it remains selectable manually.

## Examples

```lua
-- "Shoot when enemies in range, not adjacent"
cfg = {
  trigger = "auto",
  enemy_presence = "require",
  range = "not_adjacent",
}

-- "Heal when HP < 60% and enemies visible"
cfg = {
  enemy_presence = "require",
  hp = {op = "<", pct = 60},
}

-- "Toggle shield on when entering town (safe)"
cfg = {
  sustained = "on_when_safe",
}

-- "Fire only with 3+ rares visible and no uniques+"
cfg = {
  enemy_rank_rules = {
    {tier = "rare", op = ">=", n = 3},
    {tier = "unique", op = "==", n = 0},
  },
}

-- "Any 2+ enemies, but none rare+"
cfg = {
  enemy_rank_rules = {
    {tier = "any", op = ">=", n = 2},
    {tier = "rare", op = "==", n = 0},
  },
}

-- "In combat with no adjacent enemy (zero visible is fine)"
cfg = {
  in_combat = true,
  enemy_presence = "no_adjacent",
}
```

## Merging Rules

`Config.get()` merges in order:
1. Hard defaults (`overload/mod/auto_use/config.lua`)
2. Cross-character prefs (`config.settings`)
3. Current character config (`game.player.talents_auto_config`)

Higher-priority wins. `nil` fields cascade to the next level.
