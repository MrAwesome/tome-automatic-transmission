# Targeted Look Alerts — Plan

Status: draft (2026-11-29). No implementation started.

## Goal

During auto-explore, when a hostile that matches a filter is seen for the first
time on the current level, stop auto-explore and open the Look UI centered on
that actor. Lock keyboard and mouse for a configurable real-time duration so the
alert cannot be dismissed accidentally. Ignore any existing/recent target: the
alert is driven by actor identity, not by `getTarget` or `auto_shoot_talent`.

Primary use case: a Unique or stronger enemy appears during auto-explore and the
player wants a guaranteed pause plus a look at its tile before continuing.

## Non-goals

- Not a talent. Look is a keybind action (`Game.lua:2474`), not a `talents_def`
  entry, so it does not belong in `talents_auto` or the per-talent rule schema.
- No general target-priority system for auto-use talents. This alert layer only
  chooses the actor to look at.
- No save migration. In-memory tracking resets on load; acceptable for first
  version.
- No changes to vanilla Look behavior or its keybind.

## Current State

| Concern | Existing code | Notes |
|---|---|---|
| Look action | `game/modules/tome/class/Game.lua:2474` `LOOK_AROUND` | Calls `player:getTarget`, then `MapMenu.new(tmx, tmy, x, y)`. |
| Look UI | `game/modules/tome/dialogs/MapMenu.lua` | Modal dialog; takes key focus. `unload()` clears target mode. |
| Auto-explore stop | `engine/interface/PlayerRun.lua:368` `runStop` → `Player:runStopped` | `runStopped` is called while `self.running` is still set and after FOV refresh. |
| Enemy scan | `Player:spotHostiles`; `Evaluate.buildContext` builds `ctx.spotted` once per tick | No seen-history today. |
| Rank tiers | `overload/mod/auto_use/ranks.lua` | `unique` = rank 3.5, `boss` = 4, `elite_boss` = 5. |
| Input lock primitive | `engine/Key.lua:33`, `engine/Mouse.lua:39` `disable_until` | Used by `Player:act` life-lost warning at `Player.lua:393`. |
| Target filtering | `superload/engine/Target.lua` | Only shadow preference; no actor filter list. |
| Persistence | `config.settings.tome.auto_use_tweaks` | Same pattern as other global options. |

## Architecture

New module `overload/mod/auto_use/look_alerts.lua` owns four concerns:

1. **Seen tracking** — per-level set of hostile actor UIDs.
2. **Filtering** — rank, actor type/subtype, auto-explore-only.
3. **Alert queue** — one Look dialog at a time, ordered by priority.
4. **Presentation** — direct `MapMenu` at the actor tile plus input lock.

`Player` superload calls into it at the auto-explore stop point. Nothing else in
the auto-use pipeline changes.

### Trigger points

Primary: override `Player:runStopped` in `superload/mod/class/Player.lua`.

```lua
local super_runStopped = _M.runStopped
function _M:runStopped(...)
    local was_exploring = self.running and self.running.explore
    local ret = super_runStopped(self, ...)
    if was_exploring and not self.dead then
        require("mod.auto_use.look_alerts").check(self)
    end
    return ret
end
```

Why this point:

- `runStop` unregisters the run dialog before `runStopped`, so the dialog stack
  is clear when the alert opens.
- `runStopped` refreshes FOV (`Player.lua:1312`), so `spotHostiles` sees the
  enemy that caused the stop.
- `self.running` is still set during `runStopped` (`PlayerRun.lua:380-381`), so
  the `explore` gate is reliable.
- Manual Shift-movement stops also call `runStopped`; the `explore` gate keeps
  the alert auto-explore-only.

Fallback: `Player:act` after `super_act` when `self._auto_explore_session` is
set. Covers the case where a matching enemy is already visible when auto-explore
starts and the engine refuses to begin a run. Guard with the same seen/alerted
sets so this cannot double-fire.

Do not trigger when:

- `self.dead`, `self.resting`, or `game.paused`.
- `#game.dialogs > 0` (queue instead of stealing focus).
- no enemy in `spotHostiles` passes the filter.

### First-seen tracking

Per player, reset whenever the level changes:

```lua
self._at_look_level = game.level
self._at_look_seen = {}      -- uid -> game.turn first seen
self._at_look_alerted = {}   -- uid -> true, alert already shown
```

On each observation:

1. Iterate `self:spotHostiles(true)` (same hostile definition used by auto-use).
2. For every hostile: if uid absent from `_at_look_seen`, record it.
3. A candidate is `new` when it was absent before this observation.
4. Skip candidates already in `_at_look_alerted`.
5. Apply filters. If matched, enqueue; mark `_at_look_alerted[uid] = true` when
   the alert is actually shown (or when enqueued, to avoid duplicate queue
   entries).

Mark all hostiles seen, not only filtered ones. Changing filters later then does
not retroactively alert for enemies the player already saw. This matches "first
seen" semantics.

Level reset check:

```lua
if self._at_look_level ~= game.level then
    self._at_look_level = game.level
    self._at_look_seen = {}
    self._at_look_alerted = {}
end
```

The sets are not persisted. Reloading a save resets them; acceptable for v1 and
avoids save-file bloat. Document this.

### Filters

Defaults target the stated use case:

| Field | Default | Semantics |
|---|---|---|
| `min_rank` | `"unique"` | `(actor.rank or 1) >= Ranks.threshold(min_rank)` |
| `include_types` | `{}` | Empty = any. Match `actor.type`. |
| `exclude_types` | `{}` | Checked before includes. Match `actor.type`. |
| `include_subtypes` | `{}` | Empty = any. Match `actor.subtype`. |
| `exclude_subtypes` | `{}` | Checked before includes. Match `actor.subtype`. |
| `auto_explore_only` | `true` | Only when the stop came from `running.explore`. |
| `once_per_uid` | `true` | `_at_look_alerted` prevents repeats. |

ToME actor taxonomy: `actor.type` is the broad type (`humanoid`, `undead`,
`dragon`, `elemental`, `construct`, `demon`, `animal`, `giant`, ...);
`actor.subtype` is the narrower race (`orc`, `elf`, `skeleton`, `ghoul`,
`dragon`, ...). See `Actor.lua:2029` for the character-sheet rendering.

The filter dialog should offer known values from a curated constant list plus a
free-text entry, rather than scanning all NPC definitions at runtime. Curated
list lives in `look_alerts.lua` next to `Ranks` usage.

Order of checks: hostiles only → rank → excludes → includes → alerted set.

### Presentation

Do not call `player:getTarget`. That would reintroduce cursor targeting and
interact with the player's current target. Use the same end state as
`LOOK_AROUND` after target selection:

```lua
local tmx, tmy = game.level.map:getTileToScreen(actor.x, actor.y)
local menu = MapMenu.new(tmx, tmy, actor.x, actor.y)
game:registerDialog(menu)
```

Then lock input using the engine primitive:

```lua
local until_ms = core.game.getTime() + lock_seconds * 1000
game.key.disable_until = math.max(game.key.disable_until or 0, until_ms)
game.mouse.disable_until = math.max(game.mouse.disable_until or 0, until_ms)
```

`Key:isEnabled` / `Mouse:isEnabled` reject input until the deadline and print
"Keyboard input temporarily disabled." This is exactly the engine-supported
mechanism already used for the life-lost warning, so no new input-swallowing
dialog is needed.

Because `MapMenu` is already a modal dialog, it takes keyboard focus. The
`disable_until` lock prevents closing it during the lock window. After expiry,
the player dismisses the menu with the normal EXIT key or a mouse click.

Open question: whether the menu should auto-close at expiry and whether
auto-explore should resume automatically. See "Decisions needed".

### Queue and priority

- Enqueue all newly matched actors from one observation.
- Sort by rank descending, then Euclidean distance ascending, then uid.
- Show one `MapMenu`; keep the rest queued.
- When that menu unregisters, show the next queued alert (hook
  `Game:onUnregisterDialog` or wrap the menu's `unload`).
- If a dialog is already open for an unrelated reason, leave alerts queued.
- Drop queued actor if it died before its turn? Look at the tile anyway is
  harmless; prefer still showing it with its last known coordinates.
- Cap queue length (for example 10) to avoid a pathological level with many
  uniques.

"Even if we recently targeted another enemy": because the alert never enters
target mode or consults `auto_shoot_talent`, there is no interaction with the
current target. The actor is chosen from `spotHostiles`, not from the target
cursor.

## Settings

Global block in `config.settings.tome.auto_use_tweaks`:

```lua
look_alerts = {
    enabled = false,
    min_rank = "unique",
    include_types = {},
    exclude_types = {},
    include_subtypes = {},
    exclude_subtypes = {},
    auto_explore_only = true,
    lock_seconds = 3,
    once_per_uid = true,
    queue = true,
}
```

Initialize defaults in `overload/data/settings.lua` (same style as existing
keys). Add accessors in `config.lua`:

- `lookAlertsEnabled()` / `setLookAlertsEnabled(bool)`
- `lookAlertLockSeconds()` / `setLookAlertLockSeconds(n)`
- `lookAlertMinRank()` / `setLookAlertMinRank(tier_id)`
- `lookAlertFilters()` / `setLookAlertFilters(table)`

Persist individual keys like existing options (`game:saveSettings`), or persist
the whole nested table through a dedicated writer. Prefer individual keys to
match current style.

Per-character override is out of scope for v1. The feature is a play-style
preference, like the existing global toggles.

## UI

Add to the existing `[AT]` Game Options tab in `hooks/load.lua`:

1. `Enable targeted look alerts` (toggle).
2. `Look alert minimum rank` (list popup using `Ranks.tiers`).
3. `Look alert input lock` (quantity slider, 0-10 seconds; 0 = no lock).
4. `Look alert filters...` (opens `LookAlertOptions` dialog).
5. Optional: `Look alert only during auto-explore` (toggle).

`overload/mod/dialogs/LookAlertOptions.lua`:

- Rank tier row.
- Type include/exclude rows (multi-select or comma-separated text entry).
- Subtype include/exclude rows.
- Lock seconds row.
- Reset-to-defaults row.

Follow the `AutoUseRankRules.lua` dialog pattern (`Dialog`, `List`, `Textzone`,
`listPopup`, `GetQuantity`).

## Edge Cases

- **Multiple uniques in one step** — queue sorted by rank/distance; one dialog
  at a time.
- **Enemy dies or teleports before its queued alert** — show last known tile;
  no target resolution needed.
- **Level change while an alert is open** — close the menu and clear the queue
  in the level-reset path.
- **Save/load while a menu is open** — menus are transient; on load the seen
  sets are empty, so the same unique may alert once more. Documented.
- **Auto-explore starts with an enemy already visible** — fallback `act` check
  alerts once; engine normally refuses to auto-explore in that state.
- **Player is blind or enemy invisible** — `spotHostiles` already applies
  sight rules; no special handling.
- **Friendly or neutral actors** — excluded by `spotHostiles` / reaction check.
- **Summoned uniques** — rank filter applies; if unwanted, subtype filter can
  exclude them.
- **Existing dialogs** — never steal focus; queue until stack is empty.
- **Life-lost warning lock** — take `math.max` with the existing
  `disable_until` so the alert never shortens another lock.
- **Auto-explore restart** — decide whether dismissing the alert resumes
  auto-explore. If yes, set `_auto_explore_manual = nil` and trigger
  `RUN_AUTO`; if no, set `_auto_explore_manual = true` to preserve the addon's
  existing manual-stop semantics.
- **Manual Shift-run** — `running.explore` is nil, so no alerts.

## Decisions Needed

1. **Lock semantics**
   - A (recommended): lock input for N seconds, then leave the Look menu open;
     player dismisses it manually. Uses engine `disable_until`; no timer.
   - B: auto-close after N seconds and resume auto-explore.
   - C: lock for N seconds, auto-close, and resume auto-explore.
   - D: no lock; just stop and show the menu.
2. **After dismissal** — stay stopped (recommended for first version) or
   automatically resume auto-explore.
3. **Filter scope** — actor `type` only, or `type` + `subtype` (recommended:
   both, since race filters are the stated use case).
4. **Config scope** — global only (recommended) or per-character override.

## Task List

1. `overload/mod/auto_use/look_alerts.lua` (new)
   - Seen/alerted sets, level reset, filters, queue, priority.
   - `check(self)` and `present(actor)`.
   - Curated actor type/subtype lists.
2. `overload/mod/auto_use/config.lua`
   - Defaults block and accessors for the settings above.
3. `overload/data/settings.lua`
   - Initialize `look_alerts` fields.
4. `superload/mod/class/Player.lua`
   - Override `runStopped`; fallback check in `act`.
   - Queue advance on dialog unregister.
   - Level-change cleanup.
5. `overload/mod/dialogs/LookAlertOptions.lua` (new)
   - Rank, type/subtype filters, lock seconds, reset.
6. `hooks/load.lua`
   - `[AT]` Game Options entries and dialog opener.
7. `docs/architecture.md`
   - Add alert layer and trigger flow.
8. `docs/config-schema.md`
   - Document `look_alerts` fields and semantics.
9. `docs/hacking.md`
   - Add module reference, trigger points, input-lock primitive.
10. `init.lua`
    - Version bump.

## Test Plan

Manual, in-game:

1. **Basic unique** — auto-explore until a Unique appears; auto-explore stops,
   Look opens centered on it, input rejected for N seconds, menu dismissible
   afterwards. No second alert for the same actor.
2. **Rank filter** — Normal/Elite/Rare do not alert; Unique/Boss/Elite boss do.
3. **Basetype filter** — include only `humanoid`; or exclude `undead`; verify
   exact `actor.type`/`subtype` matching.
4. **Already seen** — leave and re-enter sight of the same unique; no re-alert.
5. **Level reset** — descend; same actor pattern alerts again on the new level.
6. **Two uniques** — both queue, ordered by rank then distance.
7. **Existing dialog** — open inventory, trigger; no focus steal; alert appears
   after closing.
8. **Manual run** — Shift-run past a unique; no alert.
9. **Lock interaction** — mash keys and click during lock; nothing closes;
   after expiry EXIT/click works.
10. **Target independence** — set `auto_shoot_talent`, left-click another
    enemy, trigger alert; Look still uses the new unique's tile.
11. **Disabled** — toggle off; no behavior change from current addon.
12. **Life-lost overlap** — trigger life warning and alert together; lock
    duration is the longer of the two, not shortened.
13. **Save/load** — save during/after alert, reload; no crash, seen sets reset.
14. **Level change while open** — use stairs/debug level change; menu closes.

## Risks

- `MapMenu` expects viewport screen coordinates; `getTileToScreen` is the same
  call used by vanilla Look, so this should be stable. Recompute if the map
  viewport can move while the dialog is open.
- `runStopped` fires for both explore and manual running; the `running.explore`
  gate is essential.
- `_auto_explore_session` is addon-owned state with existing stop/rest logic in
  `superload/mod/class/Player.lua`; do not clear it inside the alert path
  without checking `trackAutoExploreCombat` side effects.
- `game.key.disable_until` logs on every rejected keypress; acceptable, but
  could be noisy during a long lock.
- Alerting on an actor that was already visible when auto-explore began depends
  on the `act` fallback; without it, that case is silent.
