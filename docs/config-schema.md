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
| `enemy_presence` | `nil\|"require"\|"forbid"` | `nil` | Enemy visibility requirement |
| `hp` | `nil\|{op, pct}` | `nil` | HP threshold (e.g. `{op="<", pct=80}`) |
| `hp_custom` | `nil\|{op, pct}` | `nil` | Custom HP override. Takes precedence over `hp` when set. Supports any 0-100 value. |
| `effects` | `nil\|"physical"\|"mental"\|"magical"\|"any"` | `nil` | Detrimental effect filter |
| `enemy_rank_max` | `nil\|number` | `nil` | Legacy max enemy rank ceiling (2 = skip elites+). Still honored; migrated by the dialog. |
| `enemy_rank_rules` | `nil\|{tier, op, n}[]` | `nil` | AND-ed count predicates over all visible hostiles. Tier: `any`, `normal`, `elite`, `rare`, `unique`, `boss`, `elite_boss`. Op: `>=`, `<=`, `==`. `n` is 0-20. |
| `distance` | `nil\|{min, max}` | `nil` | Euclidean (rounded) distance band to any foe |
| `range` | `nil\|"talent_max"\|"not_adjacent"\|"two_tiles"\|"melee"` | `nil` | Range mode (uses `core.fov.distance`). `talent_max` includes effective AoE reach (ball = range + live radius). |
| `resting` | `nil\|true\|false` | `nil` | Resting state filter |
| `in_combat` | `nil\|true\|false` | `nil` | Combat state filter (`self.in_combat`) |
| `sustained` | `nil\|"on_when_safe"\|"off_when_enemies"\|"off_when_enemies_on_when_safe"` | `nil` | Sustained behavior |

## Global Options

Stored in `config.settings.tome.auto_use_tweaks` and shared across characters.
Change them from the game menu: **Game Options → Gameplay**.

| Option | Type | Default | Description |
|--------|------|---------|-------------|
| `no_auto_use_during_speed_talents` | boolean | `true` | Refuse auto-use during speed talents/effects that any non-movement action would cancel (movement infusion, Lightning Speed, Step Up, Escape, Hunter). Detection uses the `wild_speed`, `lightning_speed`, and `step_up` temporary values set by those effects. |
| `equilibrium_fail_chance_threshold` | integer (0-100) | `0` | Skip auto-use for talents subject to equilibrium failure when current failure chance is greater than zero and at least this percentage. `0` skips whenever there is any chance of failure; `100` skips only guaranteed failures. |
| `debuff_fail_chance_threshold` | integer (0-100) | `0` | Skip auto-use when combined debuff failure chance is greater than zero and at least this percentage. Combines applicable `talent_fail_chance`, `spell_failure`, `nature_failure`, and `mind_failure` checks; equilibrium is separate. |
| `ignore_doomed_shadows_auto_explore` | boolean | `false` | Auto-explore and rest ignore enemy Doomed shadows with no current AI target. |
| `ignore_doomed_shadows_auto_use` | boolean | `false` | Auto-use enemy detection ignores enemy Doomed shadows with no current AI target. |
| `ignore_doomed_shadows_targeting` | boolean | `false` | Target selection prefers regular hostiles over enemy Doomed shadows with no current AI target. |

## Semantics

- **`trigger = "left_click"`** — talent only fires when player left-clicked a hostile target this tick
- **`enemy_presence = "forbid"`** — requires no enemies visible, not blind, and not `in_combat`
- **`in_combat = true|false`** — requires `self.in_combat` to match; independent of `enemy_presence`
- **`enemy_rank_rules`** — every rule must match. Counts include all visible hostiles (`ctx.spotted`), not just enemies within talent range. Zero visible enemies means all counts are 0, so `==0` rules pass and `>=1` rules fail. Tier thresholds: `any` = rank 1+, `normal` = 2+, `elite` = 3+, `rare` = 3.2+, `unique` = 3.5+, `boss` = 4+, `elite_boss` = 5+. Rank rules decide *when* a talent fires, not which enemy is targeted.
- **`enemy_rank_max`** — legacy ceiling, still honored when present. The rule dialog migrates it to the equivalent zero-count rule (for example `enemy_rank_max = 2` becomes `elite+ == 0`) when possible.
- **`range = "talent_max"`** — enemy must be within the talent's effective reach. The radius is read live via `Actor:getTalentRadius()`, so talent-point/stat scaling is included. Ball AoEs use `range + radius`; self-centred balls use `radius`; cones use their cone length; beams/bolts/hits use `range`.
- **`range = "not_adjacent"`** — enemy must be ≥2 tiles AND within effective talent reach
- **`distance`** — used alongside `range` for fine-grained Euclidean band
- **`sustained = "on_when_safe"`** — activates sustain when safe, won't sustain otherwise
- **`sustained = "off_when_enemies"`** — deactivates sustain when enemies appear
- **`sustained = "off_when_enemies_on_when_safe"`** — activates sustain when safe, deactivates it when enemies appear (combines both options above)
- **Ignored Doomed shadows** — an enemy Doomed shadow (`is_doomed_shadow`) counts as "docile" when it has no current AI actor target (`ai_target.actor`) and no active `shadow_wall`; location/wandering targets do not count. Shadows owned by the player (`summoner == player`) are never ignored. The three `ignore_doomed_shadows_*` options are independent; auto-use only affects enemy-list rules and leaves `self.in_combat` / "when safe" checks unchanged, and target selection falls back to a shadow when no regular hostile is valid.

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
```

## Merging Rules

`Config.get()` merges in order:
1. Hard defaults (`overload/mod/auto_use/config.lua`)
2. Cross-character prefs (`config.settings`)
3. Current character config (`game.player.talents_auto_config`)

Higher-priority wins. `nil` fields cascade to the next level.
