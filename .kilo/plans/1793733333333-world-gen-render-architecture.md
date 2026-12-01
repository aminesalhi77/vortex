# Kilo Plan — Remove Hum Rifts, Enhance Water & Lava, Add Real Clouds

**Repo:** /home/cheester/Projects/vortex
**Mode:** PLAN MODE (analysis complete; no source edits yet)
**Plan file:** `.kilo/plans/1793733333333-world-gen-render-architecture.md`

---

## Goal

Three changes:

1. **Delete Hum Rifts completely** — remove the pass file, its registration, and all references so no rifts carve from Wells to the Mouth.
2. **Enhance Water & Lava** — single autoload `LiquidSystem` node with GPU particles + shaders: waves, splashes when player falls into water/lava, splashes when items hit liquid, items fall on ground with gravity, water falls faster than lava.
3. **Add real clouds** — layered cloud system with depth layers, wind-driven motion, weather integration, cloud shadows.

---

## File formats

The project uses **GDScript** (`.gd` files only — no C#). GDScript has full access to Godot's GPU particles (`GPUParticles2D`), custom shaders (`ShaderMaterial`), animated tiles (`AnimatedSprite2D`/`Texture2DArray`), and `Tween`. GDScript is not a limitation.

**New file formats introduced (user confirmed):**

| Format | Purpose |
|--------|---------|
| `.gdshader` | Liquid surface waves/refraction shader (water + lava), cloud distortion shader |
| `.wav` / `.ogg` | Splash, drip, bubble, and ember sound effects |
| `.gd` | GDScript logic for LiquidSystem, cloud layer, dropped item fix |

---

## Current State (verified by reading code)

### Hum Rifts — present and must be removed
- `scripts/world/gen/passes/p13b_hum_rifts.gd` — the pass file
- `scripts/world/gen/world_generator.gd:138` — `preload("res://scripts/world/gen/passes/p13b_hum_rifts.gd")`
- `scripts/world/gen/passes/p13c_layer_pockets.gd:75` — `n == BiomeData.num_of("hum_rifts")` in `_clear()`
- `scripts/world/gen/passes/p13c_layer_pockets.gd:84` — `var rift := BiomeData.num_of("hum_rifts")` in `_paint()`
- `scripts/world/gen/passes/p22_biome_convert.gd:22-26` — stub `rift_noise()`/`rift_x()` functions
- `scripts/world/gen/worldgen_config.gd:302-305` — `RIFT_START_GAP := 6`, `RIFT_EASE := 150.0`

### Water/Lava — static tiles
- `scripts/world/tile_generator.gd:821-846` — `_water()` and `_lava()` paint static tile art
- `scripts/core/constants.gd:43` — `T_WATER := 6`; `:60` — `T_LAVA := 23`
- `scripts/core/constants.gd:880-882` — `is_solid()` returns false for water (swimmable)
- `scripts/core/constants.gd:910-917` — `is_breakable()` returns false for water/lava (unbreakable)
- `scripts/entities/player_stats_runtime.gd:113-125` — tracks `in_water`, `in_lava` context
- `scripts/entities/player_stats_runtime.gd:295-308` — lava DPS (25/s)
- Art: `assets/tiles/vortex/water_16x16.png`, `lava_16x16.png`

### Dropped items — currently float/embed in floor
- `scripts/entities/dropped_item.gd:85-119` — `_fall()` uses `_support_z()` which returns `floor(tile_z)` for open columns, causing items to snap at floor level or stick mid-air
- Items rest at same level as solid floor tile (embedded), not on top of it

### Clouds — simple sprite system
- `scripts/world/cloud_layer.gd` — 15 Sprite2D clouds, linear x-motion, basic weather tinting
- `scripts/main.gd:228` — `add_child(CloudLayer.new())`
- `scripts/world/weather.gd` — tracks `cloud_cover()`, `sky_dim()`

---

## Decisions (all resolved)

| Question | Decision |
|----------|----------|
| Delete Hum Rifts entirely? | **Yes** |
| Remove RIFT_START_GAP/RIFT_EASE constants? | **Yes** |
| Remove hum_rifts references from p13c_layer_pockets.gd? | **Yes** |
| Remove stubs from p22_biome_convert.gd? | **Yes** |
| Liquid system architecture? | **Single autoload `LiquidSystem` node** scanning around player |
| Liquid particles? | **GPUParticles2D** — one for water (splashes/drips), one for lava (embers/drips) |
| Water vs lava gravity? | **Water falls faster** (higher gravity scale) |
| Liquid shaders? | **Yes** — `.gdshader` files for water waves/refraction + lava glow/distortion |
| Liquid sounds? | **Yes** — `.wav`/`.ogg` splash/drip/bubble/ember sounds |
| Splash on player fall? | **Yes** — when player enters liquid |
| Splash on item throw? | **Yes** — when DroppedItem lands in liquid |
| Items fall on ground with gravity? | **Yes** — fix `_fall()`/`_support_z()` in dropped_item.gd |
| Cloud layers? | **Two layers** — cirrus (high, fast, thin) + cumulus (low, slow, puffy) |
| Cloud shaders? | **Yes** — `.gdshader` for cloud distortion/animation |
| Cloud shadows? | **Yes** — darkening quads on terrain below low clouds |
| Weather integration? | **Yes** — cloud density tied to `Weather.current_type` |

---

## Implementation Tasks

### Task 1: Remove Hum Rifts
**Delete:** `scripts/world/gen/passes/p13b_hum_rifts.gd`

**Modify:**
- `scripts/world/gen/world_generator.gd` — remove line 138 preload
- `scripts/world/gen/passes/p13c_layer_pockets.gd:75` — remove `or n == BiomeData.num_of("hum_rifts")`
- `scripts/world/gen/passes/p13c_layer_pockets.gd:84` — remove `var rift := BiomeData.num_of("hum_rifts")`
- `scripts/world/gen/passes/p22_biome_convert.gd:22-26` — remove stub functions and rift comment
- `scripts/world/gen/worldgen_config.gd:302-305` — remove `RIFT_START_GAP` and `RIFT_EASE`

### Task 2: LiquidSystem — enhanced water & lava
**New files:**
- `scripts/fx/liquid_system.gd` — autoload node (GDScript logic)
- `assets/shaders/liquid_water.gdshader` — water surface wave/refraction shader
- `assets/shaders/liquid_lava.gdshader` — lava glow/distortion shader
- `assets/sfx/water_splash.wav`, `assets/sfx/water_drip.wav` — water sounds
- `assets/sfx/lava_bubble.wav`, `assets/sfx/lava_drip.wav` — lava sounds

**Architecture:** Single `Node` autoload that scans a radius around the player each frame, emits `GPUParticles2D` at liquid-air boundaries, applies shaders to liquid tiles via `ShaderMaterial`.

| Property | Water | Lava |
|----------|-------|------|
| Gravity scale | 1.5 (faster fall) | 1.0 (slower, viscous) |
| Particle color | blue/cyan gradient | orange/red gradient |
| Emission | surface edges + drips from overhangs | surface edges + drips + ember sparks upward |
| Particle life | 0.6–1.2s | 1.0–2.0s |
| Waves | animated via `liquid_water.gdshader` | animated via `liquid_lava.gdshader` |

**Behaviors:**
- Particles spawn at liquid-air boundary tiles
- Water particles fall faster than lava particles (gravity difference)
- Lava embers float upward slowly (heat)
- Player splash: when player enters water/lava → burst of splash particles + splash sound
- Item splash: when DroppedItem lands in water/lava → small splash + sound at impact
- Existing lava DPS logic preserved in `player_stats_runtime.gd`

**Modified files:**
- `scripts/entities/dropped_item.gd` — fix `_fall()`/`_support_z()` so items rest **on top of** floor tile (resting = support - 1), open columns keep falling; add liquid splash on impact
- `scripts/entities/player_stats_runtime.gd` — add water splash trigger on entry (in addition to existing lava DPS)
- `Project.godot` — register `LiquidSystem` as autoload (singleton)

### Task 3: Real Clouds
**New files:**
- `assets/shaders/cloud_distortion.gdshader` — cloud animation/distortion shader

**Modified files:**
- `scripts/world/cloud_layer.gd` — full rewrite

**Design:**
- **Two layers:** cirrus (high, thin, fast) + cumulus (low, puffy, slower)
- **Wind:** per-layer wind speed/direction; clouds wrap horizontally
- **Weather integration:** density/opacity tied to `Weather.current_type` and `Weather.cloud_cover()`
- **Cloud shadows:** darkening quads projected on terrain below low cumulus clouds
- **Day/night:** tint darker at night, golden at dawn/dusk (read from `DayNight`)

| Property | Cirrus (high) | Cumulus (low) |
|----------|---------------|---------------|
| Count | 20–30 | 8–12 |
| Speed | 30–60 px/s | 10–25 px/s |
| Altitude | near top of screen | mid-upper screen |
| Opacity | 0.3–0.6 | 0.7–0.9 |

---

## Validation Plan

1. **Compile check:** `godot --headless --path . --import` then `--quit-after-verbosity` — no parse errors
2. **Boot check:** `godot --headless --path . --scene res://scenes/main.tscn --quit-after 400` — 0 SCRIPT ERROR
3. **Hum Rifts gone:** Generate a world; confirm no rift biome cells; confirm `p13b_hum_rifts.gd` deleted and unreferenced
4. **Items fall on ground:** Drop items in cave and on surface; each lands on ground surface with no floating or embedment
5. **Water/Lava particles:** Enter water → splash particles + splash sound; enter lava → slower ember particles + bubble sound; confirm water falls visibly faster than lava
6. **Item splash:** Throw/drop item into liquid → splash at impact
7. **Clouds:** Layered clouds at different speeds; weather change → clouds darken/thicken; cloud shadows visible on terrain
8. **Save/load:** Unaffected (visual-only changes)

---

## Known Compile Errors (to fix before validation)

**cloud_layer.gd:170** — `delta` not declared in `_update_clouds()`.
- `_update_clouds()` signature (line 160) has no `delta` parameter, but line 170 uses `delta` for horizontal cloud motion.
- **Fix:** Add `delta: float` to `_update_clouds()` signature; pass `delta` from both call sites in `_process()` (lines 152, 155).

**cloud_layer.gd:181** — `TIME` and `delta` not declared in `_update_clouds()`.
- `delta` same root cause as line 170.
- `TIME` is a GDScript global but the line fails because `delta` is missing first.
- **Fix:** Same fix as line 170 — add `delta` parameter; `TIME` will then resolve.

---

**Plan file:** `.kilo/plans/1793733333333-world-gen-render-architecture.md`
