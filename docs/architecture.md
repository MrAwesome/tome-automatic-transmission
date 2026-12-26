# Auto Use Tweaks — Architecture

## Overview

Replaces ToME's preset-mode auto-use system with composable per-talent rules.
No presets. No save migration (new addon, new games only).
Player-defined rules persist across characters via `config.settings`.

## Module Layout

```
overload/mod/auto_use/
  config.lua    — Schema, defaults, player/global state merge
  evaluate.lua  — Per-tick context + rule evaluation
  ranks.lua     — Enemy rank tiers, count predicates, legacy migration
  prefs.lua     — Cross-character preference persistence
  summary.lua   — Human-readable rule descriptions
  spam_timeout.lua — Real-time Enter-spam guard for auto-explore targeting
```

## Data Flow

```
Right-click talent → UseTalents menu
  → Enable (defaults)
  → Configure (AutoUseOptions dialog → writes Config + Prefs)
  → Disable

Each tick:
  Player:automaticTalents()
    → Evaluate.buildContext(self) → ctx (spotted, HP, effects, click)
    → for each enabled talent:
        → Config.get(player, tid) → merged rule
        → Evaluate.evaluate(self, cfg, ctx, talent, range)
        → if pass: queue for use
    → sort by cooldown/energy
    → execute
```

## Rule Schema

See `docs/config-schema.md`.

## Persistence

| Scope | Storage | When |
|-------|---------|------|
| Per-character active rules | `game.player.talents_auto_config[key]` | In-memory, saved to character file |
| Cross-character defaults | `config.settings.tome.auto_use_tweaks.talent_prefs[key]` | `game:saveSettings()` on every change |
| Global addon options | `config.settings.tome.auto_use_tweaks` mirrored in `settings/tome.auto_use_tweaks.settings.cfg` | `global_settings.lua` saves all options on every change (Game Options → [AT] tab) |

`Config.set()` writes to both. `Config.get()` merges: player config > global prefs > hard defaults.

`Prefs` also reads the persisted pref file directly on first use and merges existing
entries before every save. ToME's boot module can replace `config.settings.tome`
when updating old settings (`upgrades.v1_0_5`), and an empty in-memory table must
not erase cross-character prefs. List fields such as `enemy_rank_rules` are
authoritative in memory and are never merged entry-by-entry from disk.

`global_settings.lua` gives the same treatment to global addon options. It loads
the dedicated `settings/tome.auto_use_tweaks.settings.cfg` file directly, recovers
legacy per-key `tome.auto_use_tweaks.<key>.cfg` files when needed, reapplies values
if `config.settings.tome` is replaced, and writes all global keys together on each
change.

Normal talents use their talent ID as `key`. Object-use talents (`T_ACTIVATE_OBJECT_N`)
use a stable `object:<uid>` key because those IDs are reassigned as inventory changes.
Cross-character item prefs use a power key instead, so different tiers, prefixes, and
rare names of the same item power share defaults:

- `inscription:<talent>` for inscriptions/runes
- `talent:<talent>` for items granting a real talent
- `power:<type>/<subtype>:<keywords>` for `use_power` items (e.g. `power:charm/torque:mindblast`)
- `item:<name>` fallback when no power identity is available

## Key Design Decisions

- `talents_auto[tid]` = boolean enabled flag (vanilla-compatible)
- No mode integers (1–156) — all conditions defined declaratively
- "When safe" = no visible enemies + not blind + not `in_combat`; respects the auto-use Doomed shadow setting
- Global prefs keyed by talent ID (e.g. `"T_SHOOT"`)
- Every major non-rule behavior has an `[AT]` Game Options toggle (auto-explore rest/resume and hidden rest dialog, rest cooldown waits, left-click auto-use, failure skips, shadow/hunter ignores, post-targeting resume), so optional behaviors can be disabled independently of core per-talent rules
