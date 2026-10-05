# Task 15f — Race traits in gameplay, the starting items, the signature moments

**This is an instruction to act, not a question. Do it now; do not wait for "go".**
Needs 15a and 15c (best after 15e). Uses tasks 11A–12 when they are in. Read **`15_character_creation.md` §1.3–1.4 and §5**, and the task-15 brief §11–§13, first.

## What the user wants (read this before anything else)
Choosing a people has to matter from the first minute:
- every race's numbers **really apply**, recomputed every tick from scratch: a Hollin walks at 132 px/s and digs 30 % faster, a Vessari sees further, a Hushed sees in the dark but suffers on the surface, a Cindrel is quenched by water, a Murrow shrugs off poison;
- **flags beat numbers**: Rooted means no knockback, ever; immunities reject the status;
- each people starts with its own item, once: Hollin 15 Torches, Vessari the Tuning Shard, Murrow 5 Mendcaps, Cindrel the Ember Flask, Hushed the Hum-Stone (Human: nothing);
- each people has **one signature moment**, purely cosmetic: Human — a Well-sigil glows on the palm near a Well; Hollin — ore glints pulse through nearby stone; Vessari — crystal shards orbit during a long idle; Murrow — mushrooms sprout at their feet when they stand still; Cindrel — ember sparks drift off them in water; Hushed — their shadow lags 0.2 s behind.

## What is in the package
Copy `cline_tasks/files/step15f/` into the project root.

| File | What |
|---|---|
| `scripts/entities/player_stats_runtime.gd` | `PlayerStatsRuntime` (child `StatsRuntime`): builds the situational ctx each physics tick, recomputes `player.stats`, pushes the numbers to mining, the light hook and 11A's combat / health; buffs (Mendcap); `accepts_status`, `scale_knockback`, `add_buff` |
| `scripts/entities/race_effects.gd` | `RaceEffects` (child `RaceEffects`): the six signature moments + the held-item visuals (Ember Flask flame, Hum-Stone arrow, Tuning Shard pulses) |
| `scripts/items/race_items.gd` | `RaceItems`: `starting_item`, `grant_once`, `use("mendcap")` |
| `assets/items/tuning_shard.png`, `mendcap.png`, `ember_flask.png`, `hum_stone.png` | the 4 item icons (32×32, the project's pixr renderer) |
| `assets/sprites/race_effects/` | glint, well_sigil, shard, mushroom_0–2, spark, ember_flame, hum_arrow |
| `tests/race_probe.gd` | 117 checks (boots the game once per race) |

## What changes in existing files

### `scripts/entities/player.gd`
1. Under `var crawling: bool = false` (15c):
   ```gdscript
   # Task 15f: live stats (PlayerStats.compute every tick, PlayerStatsRuntime) and the
   # once-only starting item flag (task 07's save keeps it).
   var stats: PlayerStats = PlayerStats.new()
   var starting_items_given: bool = false
   ```
2. `_build()`, right after `add_child(body)` (15c):
   ```gdscript
   	# Task 15f: race traits in gameplay + the cosmetic race moments.
   	add_child(PlayerStatsRuntime.new())
   	add_child(RaceEffects.new())
   ```
3. At the end of `_ready()`:
   ```gdscript
   	# Task 15f: the race's starting item, on the first world load only.
   	RaceItems.grant_once(self)
   ```
   With task 07: save and load `player.starting_items_given` with the player, and load it **before** `_ready` runs (or set it right after loading and before the first frame) so a loaded world never grants twice.

### `scripts/entities/mining_controller.gd`
1. Next to `var tool_power`:
   ```gdscript
   # Task 15f: from PlayerStats every tick (Grainsense +30%: break time / 1.3; reach in tiles).
   var mining_speed: float = 1.0
   var reach_tiles: float = 5.0
   ```
2. The break time divides by `maxf(mining_speed, 0.1)` (both the right-tool and the wrong-tool branch).
3. The reach test uses `reach_tiles * 16.0` px instead of `MAX_MINING_REACH`.

### `scripts/world/world_renderer.gd` — the light hook (doc §1.4, 2 lines + vars)
```gdscript
# Task 15f light hook (doc §1.4): the player's own light radius and dark floor
# (Vessari Inner Light, Hushed Nightsight...). Read-only; the light grid is unchanged.
var player_light_radius: float = LIGHT_RADIUS
var player_light_min: float = LIGHT_MIN
```
and in `_update_uniforms` pass `player_light_radius` / `player_light_min` to the shader's `light_radius` / `light_min` instead of the constants. Without this hook the game still runs; `PlayerStats.light_hook` stays false and the light traits use their doc fallbacks.

### `data/items.json` — append 4 items (keep every existing item)
`tuning_shard` (special, stack 1, race vessari), `mendcap` (special, stack 30, race murrow, `use: {heal: 20, seconds: 5}`), `ember_flask` (special, stack 1, race cindrel, `light: 0.35`), `hum_stone` (special, stack 1, race hushed) — names, colours and descriptions:

| id | name | icon_color | desc |
|---|---|---|---|
| tuning_shard | Tuning Shard | #a8ecff | A sliver of the Crystal Caverns that still hums. Carried, it makes crystal ore within 8 tiles pulse. |
| mendcap | Mendcap | #c8506a | A soft red cap from the Fungal Deeps. Eaten: +20 life over 5 seconds. |
| ember_flask | Ember Flask | #ff7a2a | Forge-fire in thick glass. Held, it lights the way, even underwater. |
| hum_stone | Hum-Stone | #7c68c8 | It hums a little louder toward the nearest Well. Held, it points the way. |

### Item use (Mendcap)
In your item-use code (11A potions, or a hotbar "use" action), call `RaceItems.use(player, item_id)` first; if it returns true, consume one. Without an item-use path the Mendcap can be carried but not eaten (Known limits).

### Combat hooks — only if 11A–12 are in (all optional, all one-liners)
`PlayerStatsRuntime` already pushes `max_life → combat.max_hp`, `max_mana → combat.max_mana`, `life_regen / mana_regen → combat.hp_regen / mana_regen` (× 11A's 1.0/s and 12/s), `defense → health.defense`, and deals Quenched's hazard damage through `health.damage(n)` — whenever those objects/properties exist. To complete the traits, in your combat code:

| Where | Add |
|---|---|
| player's outgoing damage | `× PlayerStats.damage_mult(player.stats.values, "melee" / "ranged" / "magic" / "summon")`; crit chance `player.stats.value("crit")` |
| damage the player takes, by element | `× player.stats.value("fire_taken" / "lava_taken" / "poison_taken", 1.0)` |
| applying a status to the player | skip unless `player.get_node("StatsRuntime").accepts_status("poison" / "burn" / "knockback")`; burn duration `× player.stats.value("burn_duration", 1.0)` |
| knockback on the player | `kb = player.get_node("StatsRuntime").scale_knockback(kb)` (0 for Rooted) |
| enemy notice / aggro range | `× player.stats.value("notice_range", 1.0)` (Quiet Step) |
| minion cap | `player.stats.value("minion_slots")` |

### `cline_tasks/tools/run_tests.sh`
Add `race_probe:30:15f`.

## How it works (debug reference)
- **ctx** every physics tick: `in_water` / `in_lava` from the tiles at 15 % and 60 % of the body height, `underground` from `player.is_underground()`, `crawling` from 15c. `set_crawl` ticks the runtime at once so crawling halves speed the same frame.
- **Pipeline**: `player.stats.update(character, ctx + buffs + held-item finals)` — nothing is ever written permanently, so a buff can't stick. Holding the Ember Flask adds a final ×1.35 on light radius (also underwater).
- **Pushes**: `MiningController.mining_speed / reach_tiles`; `WorldRenderer.player_light_radius = 24 × light_radius`, `player_light_min = dark_floor`; 11A as above.
- **RaceEffects** (cosmetic only — `race_probe` checks stats are unchanged by every moment): Hollin glints = `ore_sense` flag, ore within 3 tiles (rescanned as you move); Vessari shards after 4 s idle; Murrow mushrooms after 3 s still, gone when moving; Cindrel sparks (CPUParticles2D) while in water; Hushed: the player's ground shadow is drawn where the player was 0.2 s ago; Human sigil when within range of the nearest Well — **the spawn stands in for the Well** until Wells exist (`nearest_well()`); the Hum-Stone arrow points there too.

## Known limits
- No Wells yet: the spawn point is "the nearest Well" for the Human sigil and the Hum-Stone.
- Without 11A: life, mana, defense, regen, Quenched's damage and the Mendcap's healing have nowhere to go (the numbers are still computed and shown by the creation screen).
- Without an item-use path the Mendcap can't be eaten.
- Lava doesn't exist as a tile in the snapshot: `in_lava` rules never fire until it does.

## Tested
| Probe | Expected |
|---|---|
| `race_probe` (new) | **PASS=117 FAIL=0**, for each of the 6 races: stats == `PlayerStats.compute`, walk speed (Human 150, Hollin 132, Hushed 165 px/s), mining speed + reach pushed, break time divided, light radius / dark floor reach the renderer (Vessari 28.8, Murrow 21.6, Cindrel 26.4, Hushed floor 0.70), water ctx (Dense 0.58, Quenched 0.70 + 2 dmg/s, others harmless), crawling halves speed, immunities (Murrow poison, Cindrel burn), knockback (Hollin ×0), starting item granted **once**, signature moment present and cosmetic; Sunshy, Nightsight, Quiet Step; Mendcap +20 life over 5 s and expiry; Ember Flask flame + light; Hum-Stone arrow; 4 item icons; every particle sprite |
| `mining` / `gameplay_probe` | unchanged (Human mines exactly as before: mining_speed 1.0, reach 5) |

## Steps
1. Copy `cline_tasks/files/step15f/` into the project root.
2. Edit `player.gd`, `mining_controller.gd`, `world_renderer.gd`, `data/items.json` as above.
3. With 07: save `starting_items_given`. With an item-use path: call `RaceItems.use`. With 11A–12: add the combat hooks you want now.
4. `run_tests.sh`: add `race_probe:30:15f`.
5. Import, run `race_probe` (it boots six times — about a minute), then `run_tests.sh` → **ALL GREEN**.
6. F5 once per race and look for the signature moment.

## Visual failure list (F5)
- Every race walks and digs the same → `StatsRuntime` isn't a child of the player, or `mining_controller` still uses its constants.
- Vessari / Hushed light looks like everyone else's → the renderer hook isn't passing `player_light_radius / player_light_min` to the shader.
- The starting item arrives every time the world loads → `starting_items_given` isn't saved / loaded before `_ready`.
- Mushrooms or shards stay forever → `RaceEffects` isn't processing (check it's added after `body`).
- The Hushed shadow drifts off and never catches up → it must sit at the position of exactly 0.2 s ago (a short position history), not accumulate an offset.
- Sparks show on dry land → `ctx.in_water` stuck true: the water probe points must be at 15 % / 60 % of `body_h`, not of the old 26 px.

## Commit message
```
Task 15f: race traits in gameplay, starting items, signature moments

PlayerStatsRuntime recomputes the stats every tick from race, class and the
situation (water, underground, crawling) and pushes them to mining, the light
hook and combat. Four race items (Tuning Shard, Mendcap, Ember Flask,
Hum-Stone) + Torches for Hollin, granted once. Six cosmetic signature moments.
```
