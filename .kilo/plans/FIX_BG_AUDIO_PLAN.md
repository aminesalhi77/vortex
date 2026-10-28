# Fix Plan: Background Darkening & Audio Installation

**Project:** `/home/cheester/Projects/vortex`
**Plan file:** `.kilo/plans/FIX_BG_AUDIO_PLAN.md`
**Status:** Plan only — no code written yet.

---

## Summary of Findings

### 1. Background Darkening (SkyLayer)

**Root Cause:** `time_of_day.json` keys use the **old 20-hour Bosses scale** (midnight at h=14, night at h=10-18), but `DayNight.hour()` now returns **new 24-hour scale** (midnight at h=0/24, night at h=20-24 and 0-6).

- `DayNight.sample()` interpolates between JSON keys. At new-scale hour 22 (night), `sample_at(22)` finds the latest key at h=19.2 (`first_light`, plate `#f0b898` — bright orange) and returns it.
- Actual night hours (20-24, 0-6) on the new scale have NO corresponding dark keys in the JSON — the dark keys (h=10-17) map to OLD scale night.
- SkyLayer.gd:192-203 correctly applies `DayNight.sample()["plate"]` tint, but the `plate` color is wrong for night.

**Evidence:**
- `time_of_day.json` keys: h=12 (`night`, plate `#3e4878` dark), h=14 (`midnight`, `#323c68`), h=17 (`late_night`, `#3a4472`)
- `DayNight.period()`: night = h>=20 or h<6 (24-hr scale)
- `DayNight.hour()` returns `Bosses.hour()` (now 0-24 scale per day-night plan)

### 2. Audio Installation (AmbienceMixer)

**Issues Found:**

1. **`_on_biome_changed` handler is `pass` (line 51-52)** — biome_changed signal connected but does nothing. While `_process` polls `player.current_biome` each frame, immediate signal response is missing.

2. **Volume balance broken** — Global loops (`birds_day_loop`, `crickets_night_loop`) fade to **0 dB (full volume)** when clear, while biome beds fade to **-6 dB (0.5 linear)**. Birds/crickets drown out biome ambience.

3. **Weather loops too loud** — `_fade` defaults `target_linear=1.0` (0 dB) for rain/wind/thunder. Existing plan FIX_AUDIO_WEATHER_PLAN.md recommends -12 dB (0.25 linear).

4. **Biome bed only plays when `clear`** — `want_bed = clear and not bed_file.is_empty()`. This is intentional design but worth confirming.

5. **Slow fade-in** — `lerpf(..., 0.05)` per frame means ~1.4s to fade from -80 to -6 dB at 60fps. Functional but slow.

---

## Plan — Exact Changes

### Task 1: Fix Background Darkening — Update `time_of_day.json`

**File:** `/home/cheester/Projects/vortex/data/time_of_day.json`

**Change:** Remap JSON key hours from old 20-hour scale to new 24-hour scale so `DayNight.sample()` returns correct `plate` colors at actual night hours.

**Mapping (old → new):**
| Old key (Bosses 0-20) | New 24-hr hour | Period (new) |
|----------------------|----------------|--------------|
| 0.0 early_morning    | 6.0            | dawn         |
| 2.0 morning          | 8.0            | day          |
| 4.0 noon             | 12.0           | day          |
| 6.5 afternoon        | 14.0           | day          |
| 8.0 golden_hour      | 17.5           | day          |
| 9.0 sunset           | 18.0           | dusk         |
| 10.0 dusk            | 19.0           | dusk         |
| 12.0 night           | 21.0           | night        |
| 14.0 midnight        | 0.0 (or 24.0)  | night        |
| 17.0 late_night      | 3.0            | night        |
| 18.2 first_light     | 5.5            | dawn         |
| 19.2 sunrise         | 6.5            | dawn         |

**Implementation:**
- Update each key's `"h"` value to the new hour.
- Keep all color values (`plate`, `sky_top`, `tint`, `light`, etc.) — they're correct for their visual period.
- Add a key at h=24.0 (same as h=0.0) for clean wrap, or rely on wrap logic.
- Verify `day_hours` stays 24.0 (already correct).

**Validation:** At game hour 22 (midnight), `DayNight.sample()["plate"]` should return dark blue (`#323c68` or similar), not orange.

---

### Task 2: Fix Audio Volume Balance — AmbienceMixer

**File:** `/home/cheester/Projects/vortex/scripts/fx/ambience_mixer.gd`

#### 2a: Fix `_on_biome_changed` to immediately re-evaluate biome bed

**Lines 51-52:**
```gdscript
func _on_biome_changed(_new_biome: String) -> void:
	pass
```

**Change:** Force immediate biome bed re-evaluation in `_process` by clearing `_current_bed`:
```gdscript
func _on_biome_changed(_new_biome: String) -> void:
	_current_bed = ""
```

#### 2b: Lower global day/night loop volume (birds/crickets)

**Lines 129-130** (in `_process`):
```gdscript
_fade("birds_day_loop", is_day and clear)
_fade("crickets_night_loop", is_night and clear)
```

**Change:** Add target volume constant and apply:
```gdscript
const GLOBAL_VOLUME_LINEAR := 0.35  # ~ -9 dB
...
_fade("birds_day_loop", is_day and clear, GLOBAL_VOLUME_LINEAR)
_fade("crickets_night_loop", is_night and clear, GLOBAL_VOLUME_LINEAR)
```

#### 2c: Lower weather loop volume

**Lines 131-146:** Weather `_fade` calls already use `WEATHER_VOLUME_LINEAR = 0.25` (-12 dB) for rain/wind. **This is already correct** per existing plan. Verify no calls use default 1.0.

Check lines:
- `_fade("rain_light_loop", true, WEATHER_VOLUME_LINEAR)` ✓
- `_fade("rain_heavy_loop", true, WEATHER_VOLUME_LINEAR)` ✓
- `_fade("wind_strong_loop", true, WEATHER_VOLUME_LINEAR)` ✓
- `_fade("wind_soft_loop", true, WEATHER_VOLUME_LINEAR)` ✓

**No change needed** for weather — already using constant.

#### 2d: Optionally speed up biome bed fade-in

**Lines 98-107 (`_apply_bed`)** and **lines 68-83 (`_fade`)** use `lerpf(..., 0.05)`.

**Change:** Increase lerp weight to `0.15` (~0.5s fade at 60fps) or add per-type constants:
```gdscript
const FADE_SPEED_BED := 0.15
const FADE_SPEED_WEATHER := 0.1
const FADE_SPEED_GLOBAL := 0.1
```

Apply in respective functions.

---

### Task 3: Verify Biome Bed File Mapping

**File:** `ambience_mixer.gd` lines 8-40 (`BIOME_BEDS`)

**Current map covers many biomes.** Verify all referenced files exist in `assets/audio/ambience/`:

| Biome | Day File | Night File | Exists? |
|-------|----------|------------|---------|
| verdant | verdant_day.ogg | night_crickets.ogg | ✓ |
| wildwood | wildwood.ogg | wildwood.ogg | ✓ |
| dunes | dunes_wind.ogg | dunes_wind.ogg | ✓ |
| frostreach | frost_wind.ogg | frost_wind.ogg | ✓ |
| crag | crag_wind.ogg | crag_wind.ogg | ✓ |
| mirefen | mirefen.ogg | mirefen.ogg | ✓ |
| old_mines | old_mines.ogg | old_mines.ogg | ✓ |
| magma_sea | lava_rumble_loop.wav | lava_rumble_loop.wav | ✓ |
| forge_ruins | ash_rumble.ogg | ash_rumble.ogg | ✓ |
| charred_forest | ash_rumble.ogg | ash_rumble.ogg | ✓ |
| void_reefs | void_hum_loop.wav | space.ogg | ✓ |
| glowcap_forest | glowcap.ogg | spore_drift_loop.wav | ✓ |
| silkveil_nests | silkveil.ogg | silkveil.ogg | ✓ |
| basalt_colonnade | ash_rumble.ogg | ash_rumble.ogg | ✓ |
| obsidian_spires | ash_rumble.ogg | ash_rumble.ogg | ✓ |
| amethyst_deeps | crystal_hum_loop.wav | crystal_hum_loop.wav | ✓ |
| prism_lakes | ocean_waves.ogg | ocean_waves.ogg | ✓ |
| singing_hollows | hum_rift.ogg | hum_rift.ogg | ✓ |
| the_mouth | mouth_note.ogg | mouth_note.ogg | ✓ |
| bone_pits | cave_drips.ogg | cave_drips.ogg | ✓ |
| echo_chasms | cave_drips.ogg | cave_drips.ogg | ✓ |
| drowned_hollows | ocean_waves.ogg | ocean_waves.ogg | ✓ |
| tidecaves | cave_drips.ogg | cave_drips.ogg | ✓ |
| rime_caverns | frost_wind.ogg | frost_wind.ogg | ✓ |
| granite_deeps | stonebeds_pulse.ogg | stonebeds_pulse.ogg | ✓ |
| buried_halls | stonebeds_pulse.ogg | stonebeds_pulse.ogg | ✓ |
| hollow_roots | stonebeds_pulse.ogg | stonebeds_pulse.ogg | ✓ |
| impossible_gardens | spore_drift_loop.wav | glowcap.ogg | ✓ |
| sky_islands | sky_wind.ogg | sky_wind.ogg | ✓ |
| rot_marsh | fungal_wet.ogg | fungal_wet.ogg | ✓ |
| chitin_hive | spore_drift_loop.wav | spore_drift_loop.wav | ✓ |

**Fallback (line 119):** `"night_crickets.ogg"` / `"verdant_day.ogg"` — both exist.

**Action:** No changes needed — map is complete and files exist.

---

### Task 4: Verify `ambience_mixer.setup(player)` is Called

**File:** `main.gd` line 286:
```gdscript
if ambience_mixer != null:
	ambience_mixer.setup(player)
```

This is already present and called after player creation. **No change needed.**

---

## Validation Steps

### Background Darkening
1. Run project, open debug menu (*), press **Midnight** → `dn.skip_to(0.0)`
2. Observe biome backgrounds (SkyLayer) — should be tinted dark blue (`#323c68` plate), NOT bright orange.
3. Press **Noon** → `dn.skip_to(12.0)` → backgrounds bright white (`#ffffff` plate).
4. Press **Dusk** → `dn.skip_to(18.0)` → warm orange tint (`#ffe2b8` / `#e8a088`).
5. Press **Dawn** → `dn.skip_to(6.0)` → cool morning tint.

### Audio
1. Start in verdant biome, clear weather, day → hear `verdant_day.ogg` at ~-6 dB, `birds_day_loop` at ~-9 dB (biome audible under birds).
2. Wait for night → `night_crickets.ogg` fades in, `crickets_night_loop` at ~-9 dB.
3. Change weather to **Rain** → biome bed ducks/fades out, rain loops at ~-12 dB dominate.
4. Weather **Clear** → biome bed fades back in.
5. Walk to different biome (e.g., dunes) → old biome fades out, `dunes_wind.ogg` fades in within ~0.5s (signal-triggered).

---

## Open Questions

1. **`time_of_day.json` hour mapping:** The proposed mapping shifts some keys (e.g., noon from 4→12, midnight from 14→0/24). Confirm the visual intent: should "noon" be at 12:00 (new scale) with plate `#ffffff`? Yes per 24-hr clock design.

2. **Global loop volume:** Proposed `GLOBAL_VOLUME_LINEAR = 0.35` (-9 dB). Tunable — test and adjust if biome still masked.

3. **Fade speeds:** Proposed `FADE_SPEED_BED = 0.15` (~0.5s). Confirm acceptable.

4. **Biome bed during weather:** Current design ducks biome bed when weather != clear. Keep as-is or crossfade? Keep as-is (weather overrides).

---

## Rollout Order

1. **Fix `time_of_day.json` first** — background darkening is independent and high-visibility.
2. **Fix ambience_mixer.gd** — audio balance and biome signal response.
3. **Test together** — verify night biome backgrounds darken AND biome ambience plays audibly.

---

Plan created in `.kilo/plans/FIX_BG_AUDIO_PLAN.md`. Please review it and tell me to proceed.