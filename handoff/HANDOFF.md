# Vortex — handoff from the claude.ai review session (2026-12-01)

Read this before working on Vortex. It sums up a full review done by running the game in
Godot 4.7.2 (headless + a virtual display), plus the plan for what is left.

## Already done (apply first)

```
git apply 0001-Remove-leftover-fog-layer-and-fix-startup-script-sha.patch
git apply 0002-Fix-the-freeze-on-every-mined-tile.patch
```

- **0001**: deleted the `WeatherLayer` fog in `scenes/main.tscn` (3 raw noise sprites drawn in
  front of the world) and its 6 noise `.tres` files. Fixed boot errors: `cloud_layer.gd` called
  `set_shader_parameter` on Sprite2D; `weather_fx.gd` set CPUParticles2D properties on
  GPUParticles2D (rain/snow never existed); `cloud_distortion`, `liquid_water`, `liquid_lava`
  shaders used `#` comments and Godot 3 `hint_color`. Boot now has no SCRIPT/SHADER ERROR.
- **0002**: mining freeze. `WorldRenderer.notify_tile_edited` rebuilt 9 terrain + 9 wall meshes
  per tile (~39 ms). Now only blocks whose buffer ring holds the cell (1/2/4), never walls;
  ring copies updated; `_poll_edits` dedupes; renderer listens to `wall_changed`;
  `ChunkManager.notify_tile_changed` emits `column_edited` so Tree/Decor layers re-check one
  column instead of ~450. Measured: 39 ms -> 3.6 ms per tile; frames >16.7 ms 114-121 -> 22-37.

Not deleted on purpose: orphan `.uid`/`.import` files (`player_rig.gd.uid`, `world_map.gd.uid`,
`p13b_hum_rifts.gd.uid`, `heightmap.gd.uid`, `tile_registry.gd.uid`, `vortex.png.import`) —
their sources may exist locally; check before deleting.

## Remaining work, in order

### P3 World gen speed + cave wall materials (`scripts/world/gen/passes/p41_walls.gd`)
- Phase 2 calls `_enclosed()` on every underground air cell (4.8M in a small world): 17.4 s of
  the 18.6 s walls pass, ~85% of world creation AND of every load (loads regenerate from seed).
- Phase 3 then re-walls every cave cell anyway, with soil/stone swapped (below rock line gets
  dirt wall, above gets stone; measured ~11.8k + ~17.1k wrong cells) and ignoring biome walls.
- Fix: cave air (meta cave category != NONE) keeps the Phase 1 column wall (correct + biome
  aware); only non-cave air runs `_enclosed()`. Delete Phase 3.
- `tests/lighting_probe.gd` B3/B4 fail on the original too; B3 should pass after the fix,
  B4 must be updated to the newer rule (cave air has a wall; non-cave unenclosed air has none).
- Walls are not saved/part of edits, so this changes visuals only.

### P4 Structures (gate behind a GEN_VERSION bump, like railways, so old saves keep their world)
- `p27_structures_plan.gd`: `fam.get("layer", "surface")` -> `LAYER_NAMES.find("surface")` is -1,
  so all 14 surface families are skipped (shrines, chapels, cities, watchtowers, bandit camps,
  sky shrine, floating ruins, Ister...). Only cabins/vaults/mineshafts generate.
- `data/structures.json` blueprints with uneven rows (stamp() skips those rows): mineshaft
  (row 2 holds the only chest, so all 10 shafts have no chest), shrine, forge, durn_outskirts,
  city_tower, city_hall, city_vault.
- `tests/structure_probe.gd` does not parse (`String.strip()`), so none of this was caught.
- worldgen_probe W28: Mouth's Keeper arena loses META_ROOM (a later pass rewrites meta);
  W23 cave volume out of band in Stonebeds and Fungal.

### P5 Crafting
- `RecipeRegistry` never loads `data/recipes_accessories.json` (309 recipes): 244 accessories
  have no source at all. `tinkerers_workshop` station has no source: add a recipe.
- `vortexium_pickaxe` has no recipe/drop but `guide_tips.gd` tells players about it.
- `glowberries`, `red_berries`, `heart_of_vael` have no source (9 recipes blocked).
- `recipes.json` index 46 is a nested list of 44 duplicates (skipped by the loader): remove.

### P6 Saves
- `wall_edits` never saved (player-placed/dug walls reset on reload).
- Boss progress + day + clock saved to `user://vortex_bosses_<seed>.json`: keyed by SEED not
  save folder (same-seed worlds share kills, deleting a world leaves it behind), written
  non-atomically on its own 3 s timer. Move into the save folder with a migration.
- `SaveManager` writes tmp+rename but keeps no `.bak` and has no fallback load (on Windows
  Godot deletes the target before rename) — see the save-systems skill, pattern 2.

### P7 Attacks look static
- `PlayerAttack` never tells `PlayerBody` to pose (`force_action` exists, unused for weapons);
  `main.gd:639` hides the held item while attacking; weapon drawn at `HAND_OFFSET`, not the rig
  hand (`PlayerBody.hand_in_player()`). Map rig kinds via `character_rig.json`
  `action_from_rig_kind`.
- Only 4 attack poses exist (swing 4f, thrust 3f, aim 3f, cast 3f) for 16 rig kinds: whip uses
  sword swing, summon/meteor/tome share one cast pose. Needs new frames (bow draw/hold/release,
  whip windup/crack, slam overhead, summon raise).
- No hit-stop, player hits never shake the camera (only bosses.gd has `shake`). Use the
  game-feel skill tiers (0.04-0.06 s normal, 0.10-0.15 s crit, trauma shake on real time).
- Swing and jump SFX are commented out ("Muted") — confirm with the user before re-enabling.

### P8 Sky / day-night
- `data/time_of_day.json` (12 keyframes: sky_top, sky_horizon, sun colours, light, tint) is
  ignored: `sky_gradient.gd` uses 4 hard-coded flat colours; `lighting_modulate.gd` jumps
  instantly at 6/8/18/20 h and stacks a CanvasModulate on top of the tile-shader light; sun is a
  `draw_circle`.
- Layer order: background painting CanvasLayer -10 is in FRONT of celestial (-15) and sky
  gradient (-20), so an opaque painting hides sun/moon/stars. Backgrounds are one image with
  0.15 parallax (VISION.md says 3 layers).
- Cloud layer: clouds are a scaled 16x16 rain-cloud tile, positioned in screen space but wrapped
  with world camera x.

### P9 Weather
- `data/weather.json` designs a full climate (humidity/storm/wind periods, cold/dry biomes,
  snow line, fog hours, lightning, rainbow, underground fog, audio). `weather.gd` reads 3
  numbers; only the debug menu calls `set_weather`. No wind anywhere. Make one global wind
  value drive rain angle, clouds and tree/grass sway; weather per biome by the player's column.

### P10 Trees
- `tree_layer.gd` draws a rectangle trunk + circle canopy, one texture per biome: every tree in
  a biome is identical, no branches, no height variation, no sway. Target: segmented trunks,
  random height, branches, 2-3 canopy variants per biome, wind sway shader, falling leaves.

### P11 Underground is black right under the grass
- Light falls off fast through solid tiles and the underground background is void; add a dim
  backdrop / per-layer background and a near-surface ambient floor.

### P12 Tests + docs
- 5 of 44 tests do not parse: structure_probe, enemy_ai_probe, enemy_anim_probe,
  enemy_anim_shots, armor_main_probe.
- **Headless sleeps ~6.9 ms per frame**: set `OS.low_processor_usage_mode_sleep_usec = 0` in
  `tests/perf_walk.gd`, or its numbers mostly measure the sleep. It also walks only 39 tiles.
- `.clinerules` facts are stale: WORLD_DEPTH is 4000 (not 1024), surface ~3600 (not ~916), tile
  ids go to 171 (it says "next new tile id: 32" — dangerous given the never-renumber rule).
- ui_probe: minecart icons missing (maybe never generated with `tools/make_rail_art.py`).

## Testing notes
- `godot --headless --path . --import` first; boot check:
  `godot --headless --path . res://scenes/main.tscn --quit-after 400` -> grep SCRIPT ERROR.
- `perf_probe.gd` (attached): `godot --headless --path . -s res://tests/perf_probe.gd -- dig`
  (also `travel`, `torch`; extra args are node names to disable for differential timing).
- Screenshots need a window (`tests/screenshots.gd`, or the attached `vortex_tour.gd`).
- Skills that apply (gamedev-skills/awesome-gamedev-agent-skills): godot-shaders (compile check
  caught the liquid shaders), performance-optimization, save-systems, game-feel,
  survival-crafting, procedural-gen.
