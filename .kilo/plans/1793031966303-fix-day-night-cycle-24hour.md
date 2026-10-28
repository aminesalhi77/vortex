# FIX DAY/NIGHT CYCLE TO REAL 24-HOUR TIMES

Project: /home/cheester/Projects/vortex
Goal: Align DayNight.gd and visual scripts (Sky, Sun, Moon, Lighting) to a real 24-hour cycle with buckets Dawn 06:00-08:00, Day 08:00-18:00, Dusk 18:00-20:00, Night 20:00-06:00. Keep the clock in Bosses.gd (do not move it). Set DAY_SECONDS = 1440.0 so Bosses.hour() returns a 0-24 scale matching DayNight's buckets.

## Constraints
- Clock stays in Bosses.gd; do not relocate it.
- DAY_SECONDS := 1440.0 (24-hour real-time day).
- DayNight.gd is the single source of truth for visual time buckets; Bosses keeps its own buckets for spawn logic (may diverge, that's acceptable).
- Fix lighting: terrain bright during Day, dark during Night.
- Fix sun/moon visibility: sun shows during Day, moon shows during Night.
- Dawn (06:00-08:00) must be a distinct bucket, not folded into Night.

## Background / current state (verified by reading code)
- `Bosses` (`scripts/bosses/bosses.gd:18`): `DAY_SECONDS := 1200.0` (20-hour scale). `hour() = clock/60.0` → 0-20. `time_name()`: 0-6 Dawn, 6-18 Day, 18-20 Dusk, 20-0 Night. `is_dawn()` = hour 0-6.
- `DayNight` (`scripts/core/day_night.gd`): read-mostly view over Bosses clock. `is_night()` = h>=20 or h<6; `is_day()` = h>=6 and h<18; `is_dusk()` = h>=18 and h<20; `is_dawn()` = always false (bug). `period()`: day 6-18, dusk 18-20, night otherwise (no dawn). `day_hours: 20.0` in `time_of_day.json`.
- Visuals read from DayNight: `sky_gradient.gd`, `celestial_drawer.gd`, `lighting_modulate.gd`, `sky_layer.gd` (via `sample()`), `sky_clock.gd`.

## Files to modify

### 1. scripts/bosses/bosses.gd — set DAY_SECONDS to 1440.0
Line 18: change `const DAY_SECONDS := 1200.0` → `const DAY_SECONDS := 1440.0`.
This makes `Bosses.hour()` return 0-24, matching DayNight's 24-hour buckets.
Do not change anything else in Bosses.gd.

### 2. data/time_of_day.json — 24-hour day_hours and sun/moon positions
- `"day_hours": 20.0` → `"day_hours": 24.0`
- `"sunrise": 18.8` → `6.0` (dawn starts)
- `"sunset": 9.2` → `18.0` (day ends, dusk starts)
- `"noon": 4.0` → `13.0` (middle of Day 8-18)
- `"moonrise": 9.6` → `18.0` (moon up at dusk/night)
- `"moonset": 18.4` → `6.0` (moon down at dawn)
- `"midnight": 14.0` → `0.0` (or 24.0)
- Keep keys array and color/light values as-is (they are indexed by h in 0-day_hours range; day_hours change re-scales them to 24h).

### 3. scripts/core/day_night.gd — 24-hour time buckets
- `day_hours` default: 20.0 → 24.0 (line 109, 163, 196).
- `is_night()` (line 260-262): `h >= 20.0 or h < 6.0` → keep as-is (matches Night 20:00-06:00).
- `is_day()` (line 265-267): `h >= 6.0 and h < 18.0` → `h >= 8.0 and h < 18.0` (Day 08:00-18:00).
- `is_dusk()` (line 270-272): `h >= 18.0 and h < 20.0` → keep as-is (matches Dusk 18:00-20:00).
- `is_dawn()` (line 275-276): `return false` → `return h >= 6.0 and h < 8.0` (Dawn 06:00-08:00).
- `period()` (line 81-89): add Dawn bucket before Night; order: Dawn 6-8, Day 8-18, Dusk 18-20, Night otherwise.
- `sun_arc()` / `moon_arc()` (lines 161-213): use new sunrise/sunset/moonrise/moonset from JSON (6.0/18.0/18.0/6.0).
- `surface_light()` (line 236-249): bright (>=1.0) during Day, dark during Night. Already mostly correct once buckets fixed.
- `surface_tint()` (line 251-259): night tint only during Night. Already mostly correct once buckets fixed.

### 4. scripts/world/sky_gradient.gd — day/night colors
Line 21-31: buckets are already Day 6-18, Dusk 18-20, Night 20-0/6, Dawn else. Update Day to 8-18, add Dawn 6-8:
- `h >= 8.0 and h < 18.0`: Day (blue sky)
- `h >= 6.0 and h < 8.0`: Dawn (soft colors)
- `h >= 18.0 and h < 20.0`: Dusk (orange)
- `h >= 20.0 or h < 6.0`: Night (dark)

### 5. scripts/world/celestial_drawer.gd — sun/moon visibility
Line 18-41: `is_day()` draws sun, `is_night()` draws moon, else dusk/dawn.
- Update `is_day()` bucket to 8-18 (handled by DayNight.is_day()).
- Night branch (line 24-41): `night_progress` calculation uses `(h - 18.0) / 12.0` — update for 24h scale: night is 20-6 (10 hours), so `night_progress = (h - 20.0) / 10.0` for h>=20, and `(h + 4.0) / 10.0` for h<6.
- Dusk branch (line 44-47): `h >= 18.0 and h < 20.0` — keep.
- Dawn branch (line 56-59): `h / 6.0` early morning — update for 6-8 dawn: `(h - 6.0) / 2.0`.

### 6. scripts/fx/lighting_modulate.gd — day/night lighting
Line 13-25: `is_day()` → white, `is_night()` → dark, dusk/dawn → warm.
- Buckets handled by DayNight.is_day()/is_night(). No logic changes needed beyond bucket fixes in DayNight.
- Dawn branch (line 22-23): `h >= 4.0 and h < 6.0` → `h >= 6.0 and h < 8.0`.

## Steps
1. Edit `scripts/bosses/bosses.gd` line 18: DAY_SECONDS 1200.0 → 1440.0.
2. Edit `data/time_of_day.json`: day_hours 20.0 → 24.0; sunrise 6.0; sunset 18.0; noon 13.0; moonrise 18.0; moonset 6.0; midnight 0.0.
3. Edit `scripts/core/day_night.gd`: fix is_day/is_dawn/period/day_hours defaults; sun_arc/moon_arc use new JSON values.
4. Edit `scripts/world/sky_gradient.gd`: add Dawn 6-8 bucket; Day 8-18.
5. Edit `scripts/world/celestial_drawer.gd`: fix night/dusk/dawn progress math for 24h scale.
6. Edit `scripts/fx/lighting_modulate.gd`: fix dawn hour range 6-8.

## Validation
- Run Godot headless import to catch GDScript parse errors.
- Verify `DayNight.is_day()` true at hour 12, false at hour 4 and hour 22.
- Verify `DayNight.is_dawn()` true at hour 7, false at hour 5 and hour 9.
- Verify `DayNight.is_night()` true at hour 22 and hour 4, false at hour 12.
- Verify `DayNight.is_dusk()` true at hour 19, false at hour 17 and hour 21.
- Verify sun draws during Day hours, moon draws during Night hours (visual check via celestial_drawer).
- Verify terrain bright during Day, dark during Night (lighting_modulate / surface_light).
- Check no regressions in Bosses-spawn conditions that use Bosses.is_night()/is_day() (these keep 0-24 scale now; bucket boundaries shifted but logic still valid).

## Open questions
- Bosses.gd's own time_name()/is_dawn()/is_day()/is_dusk()/is_night() buckets (0-6 Dawn, 6-18 Day, 18-20 Dusk, 20-0 Night) now diverge from DayNight's (6-8 Dawn, 8-18 Day, 18-20 Dusk, 20-6 Night) because DAY_SECONDS changed to 1440. Bosses' buckets are used for natural spawn conditions. Leave as-is unless user wants them aligned; flag for follow-up.
- `time_of_day.json` keys array is indexed 0-20 currently; changing day_hours to 24.0 re-scales interpolation but key h-values (0, 2, 4, 6.5, 8, 9, 10, 12, 14, 17, 18.2, 19.2) remain valid within 0-24.
