# Fix Plan: Day/Night Debug Menu, Weather Visuals/Audio, Biome Ambience

**Project:** `/home/cheester/Projects/vortex`
**Plan file:** `.kilo/plans/FIX_AUDIO_WEATHER_PLAN.md`
**Status:** Plan only — no code written yet.

---

## Summary of findings (verified against code)

### 1. Debug menu time buttons use the OLD 20-hour scale

`scripts/main.gd:641-645` passes these values to `DayNight.skip_to()`:

| Button | Current (old 20-hr) | Correct (new 24-hr) | `period()` result |
|--------|---------------------|---------------------|-------------------|
| Dawn   | `18.8`              | `6.0`               | dawn (6–8)        |
| Noon   | `4.0`               | `12.0`              | day (8–18)        |
| Dusk   | `9.0`               | `18.0`              | dusk (18–20)      |
| Midnight | `14.0`            | `0.0`               | night (0–6 / 20–24)|

The clock math (`day_night.gd`) and `time_of_day.json` (`day_hours: 24.0`) confirm the new 24-hour scale. `period()` (`day_night.gd:81-89`) defines dawn 6–8, day 8–18, dusk 18–20, night otherwise. Only Dawn "looked right" before because 18.8 on the new scale happens to fall in `first_light`/dawn-ish tint; the other three land in wrong periods. **All four need updating.**

### 2. Weather particles are not visible / don't cover the screen

`scripts/fx/weather_fx.gd`:
- `WeatherFX` extends `CanvasLayer`, `layer = 100` (line 8). Particles `z_index = 200` (lines 29, 50).
- `_build_rain`/`_build_snow`: `emission_rect_extents = Vector2(800, 400)` (lines 31, 52) — smaller than the 1280×720 viewport (`project.godot:32-33`), so particles never cover the full screen.
- Particles positioned at `camera.global_position + Vector2(0, -200)` (lines 83, 84) — they follow the camera, which is correct, but the emission box is too small and sits above the camera.
- `_process` (lines 56-84) correctly gates emission on `Weather.current_type` ("rain"/"storm"/"snow"/"blizzard"), so visuals work once weather is set — but nothing covers the viewport.

Likely fix: enlarge `emission_rect_extents` to cover the viewport (e.g. 1400×900) and/or reposition the emission box so particles fall through the visible area. Confirm `layer = 100` keeps particles above world (`WorldRenderer.z_index = -10`, `main.gd:190`) and below/above HUD as intended.

### 3. Weather audio is way too loud

`scripts/fx/ambience_mixer.gd`:
- Line 16: every player starts at `volume_db = -80.0` (silent).
- `_fade` (`ambience_mixer.gd:20-38`): when `on == true`, `target_linear = 1.0` → `target_db = linear_to_db(1.0) = 0 dB` (full, unattenuated volume). The lerp (`line 31`) ramps each player up to 0 dB. That is "way too loud."
- Weather loops (`rain_light_loop`, `rain_heavy_loop`, `wind_*`, `thunder_*`) all fade to 0 dB when active.

Likely fix: lower the `on` target volume in `_fade` (or per-weather target), e.g. `target_linear = 0.25` (≈ −12 dB) or a dedicated weather volume constant, so rain/storm ambience is audible but not overwhelming.

### 4. Biome ambience is missing

`scripts/fx/ambience_mixer.gd` (`_process`, lines 40-62) only fades:
- `birds_day_loop` when `period == "day" and weather == "clear"`
- `crickets_night_loop` when `period == "night" and weather == "clear"`
- weather loops (rain/wind/thunder) by type

It never reads `player.current_biome` and never plays biome-specific beds. Available biome audio files in `assets/audio/ambience/` include: `verdant_day.ogg`, `wildwood.ogg`, `dunes_wind.ogg`, `frost_wind.ogg`, `cave_drips.ogg`, `cave_wind_loop.wav`, `crystal_hum_loop.wav`, `lava_rumble_loop.wav`, `spore_drift_loop.wav`, `void_hum_loop.wav`, `night_crickets.ogg`, `rain.ogg`, etc.

`player.current_biome` exists (`scripts/entities/player.gd:82`) with a `biome_changed` signal (`player.gd:63`, emitted at `player.gd:308`). `DayNight.period()` gives the time of day.

Likely fix: build a biome→audio-file map, add players for biome beds, and in `_process` fade the matching biome bed based on `player.current_biome` (and optionally `DayNight.period()` for day/night variants), fading out the previous biome when it changes.

---

## Plan — exact changes

### Task A: Debug menu time buttons (`scripts/main.gd`)

Location: `main.gd:641-645` inside `_toggle_debug_menu()`.

Change the four `dn.skip_to(...)` calls:

```
"Time: Dawn",    func(): dn.skip_to(18.8))  →  dn.skip_to(6.0)
"Time: Noon",    func(): dn.skip_to(4.0))   →  dn.skip_to(12.0)
"Time: Dusk",    func(): dn.skip_to(9.0))   →  dn.skip_to(18.0)
"Time: Midnight",func(): dn.skip_to(14.0))  →  dn.skip_to(0.0)
```

`skip_to` (`day_night.gd:279-291`) wraps `hour_val` mod `day_hours` (24.0) and sets `Bosses.set_clock(seconds)`, so `0.0`, `6.0`, `12.0`, `18.0` all map cleanly. No other changes needed.

Validation: open debug menu (*), press each button, check `SkyClock` (`scripts/ui/sky_clock.gd`) shows the matching period and hour.

### Task B: Weather particle visibility (`scripts/fx/weather_fx.gd`)

Location: `weather_fx.gd:14-54` (`_build_rain`, `_build_snow`).

Changes:
1. Increase `emission_rect_extents` from `Vector2(800, 400)` to cover the 1280×720 viewport, e.g. `Vector2(1400, 900)` for both rain and snow.
2. Reposition emission box so particles fall through the visible area (currently `position = Vector2(640, -200)` / `global_position = cam + Vector2(0, -200)` — emission sits just above camera; with a taller rect, particles will spawn above and within view and fall down).
3. Keep `layer = 100` and `z_index = 200` (already above world renderer at `z_index = -10`).

If particles still don't show, verify `Weather.current_type` is being set (debug menu weather buttons call `Weather.set_weather`, `weather.gd:37-41`) and that `CPUParticles2D` `emitting` toggles correctly in `_process`.

Validation: set weather to rain/snow via debug menu, confirm particles fill the screen and move with the camera.

### Task C: Weather audio volume drop (`scripts/fx/ambience_mixer.gd`)

Location: `ambience_mixer.gd:16` and `_fade` (`ambience_mixer.gd:20-38`).

Changes:
1. Lower the initial `volume_db` (optional, since `_fade` overrides it each frame).
2. In `_fade`, change the `on` target from `target_linear = 1.0` (0 dB) to a quieter value, e.g. `target_linear = 0.25` (−12 dB) for weather loops. Keep birds/crickets at 1.0 or tune separately.
3. Optionally add a `WEATHER_VOLUME_LINEAR` constant and apply it to rain/wind/thunder targets only.

Validation: trigger rain/storm, confirm ambience is audible but not overwhelming; birds/crickets remain clear.

### Task D: Biome ambience (`scripts/fx/ambience_mixer.gd`)

Location: `ambience_mixer.gd` (`_setup_players`, `_fade`, `_process`).

Changes:
1. Add a biome→audio-file map, e.g.:
   - `"verdant"` → `verdant_day.ogg` (day), `night_crickets.ogg` (night)
   - `"wildwood"` → `wildwood.ogg`
   - `"dunes"` → `dunes_wind.ogg`
   - `"frostreach"` → `frost_wind.ogg`
   - `"cave"` / underground → `cave_drips.ogg` / `cave_wind_loop.wav`
   - `"magma_sea"` / forge → `lava_rumble_loop.wav`
   - `"void_reefs"` → `void_hum_loop.wav`
   - `"crystal_*"` → `crystal_hum_loop.wav`
   - fallback → `verdant_day.ogg` / `night_crickets.ogg`
2. In `_setup_players`, create an `AudioStreamPlayer` per biome bed (lazy-load streams to avoid loading unused files).
3. In `_process`, read `player.current_biome` (find player via `/root/Main`/`Main` scene or cache reference) and `DayNight.period()`; fade in the matching biome bed, fade out the previous one when biome changes. Use `biome_changed` signal (`player.gd:63`) to trigger immediate re-evaluation.
4. Biome beds should be lower priority than weather: when weather != "clear", fade biome bed down (or duck it) so weather loops dominate; restore biome bed when weather clears.

Note: the mixer currently has no reference to the player. Need to obtain `player` (e.g. `get_node("/root/Main/Entities/Player")` or via `main.gd` reference) and connect `biome_changed`.

Validation: walk into different biomes, confirm the matching ambience fades in/out; day vs night variants differ where applicable; weather still overrides biome when raining.

---

## Rollout / validation

1. Run the project, open debug menu (*), verify Dawn/Noon/Dusk/Midnight each produce the expected `SkyClock` period and sky tint.
2. Set weather to rain/snow/storm; verify particles fill screen and follow camera; verify weather ambience is quieter.
3. Travel across biomes; verify biome ambience fades in/out and day/night variants swap.

---

## Open questions (to resolve before implementation)

1. Should biome ambience use day/night variants (e.g. `verdant_day.ogg` vs `night_crickets.ogg`) per biome, or a single bed per biome regardless of period? The file set suggests some biomes have explicit `_day`/night files.
2. What volume target (linear/dB) for weather loops? Proposed 0.25 (−12 dB), tunable.
3. How should the mixer acquire the player reference — node path lookup, or a reference passed from `main.gd`?

---

Plan created in `.kilo/plans/FIX_AUDIO_WEATHER_PLAN.md`. Please review it and tell me to proceed.
