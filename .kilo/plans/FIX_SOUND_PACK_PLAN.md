# Fix Plan: Audio System & Sound Pack Installation

**Project:** `/home/cheester/Projects/vortex`
**Plan file:** `.kilo/plans/FIX_SOUND_PACK_PLAN.md`
**Status:** Plan only — no code written yet.

---

## Summary of Findings

### 1. Files Already Copied ✅
All 844+ audio files from the downloaded pack are **already present** in the project:
- `assets/audio/sfx/` — 300+ .wav files (numbered variants: break_stone_1.wav, break_stone_2.wav, etc.)
- `assets/audio/ambience/` — 30+ .ogg/.wav files
- `assets/audio/music/` — 40+ .ogg files (biome themes + combat stems)
- `data/audio_catalog.json` — Complete catalog mapping events to files

**No file copying needed.**

### 2. Audio Catalog Exists ✅
`data/audio_catalog.json` is present and complete with:
- **sfx**: 100+ entries (pick, break, place, step, land, jump, combat, UI, enemies, etc.)
- **ambience**: 25+ biome/weather entries with loop/bus/volume
- **music**: 20+ biome themes with combat stems + menu/victory/death/discovery
- **material_sets**: 14 material types → sfx IDs (stone, ore, crystal, ice, dirt, grass, mud, sand, snow, wood, plant, liquid)
- **block_material**: 100+ tile names → material sets

### 3. Current Audio System — Fragmented & Incomplete ❌

| System | Status | Uses Catalog? |
|--------|--------|---------------|
| `OreSfx` (autoload) | Only ore/gem hit/break | ❌ Hardcoded paths |
| `BossAudio` (autoload) | Boss music/SFX/voice | ❌ Manual paths |
| `AmbienceMixer` (node) | Biome ambience only | ❌ Hardcoded `BIOME_BEDS` |
| `MountRegistry.sfx_files()` | Mount sounds only | ✅ Reads catalog |
| `Bosses.play_sfx()` | Boss sounds | ✅ Uses catalog via MountRegistry |

**Critical gaps — NO code plays:**
- Regular tile break/place sounds (stone, dirt, sand, wood, etc.) → `break_stone`, `place_dirt`, etc. in catalog
- Footsteps → `step_grass`, `step_stone`, etc.
- Jump/land → `jump_male`, `land_hard`, etc.
- UI sounds → `ui_click`, `inventory_open`, etc.
- Combat hit/hurt → `hit_flesh`, `hurt_male`, etc.
- Player voice → `dodge_male`, `death_female`, etc.
- Biome music with combat crossfade → `music` section of catalog

---

## Plan — Exact Changes

### Task 1: Create `AudioManager` Autoload (General SFX System)

**New file:** `scripts/core/audio_manager.gd`
**Register in `project.godot`:** `AudioManager="*res://scripts/core/audio_manager.gd"`

**Responsibilities:**
1. Load `audio_catalog.json` once at startup → cache `sfx` entries
2. Object pool of `AudioStreamPlayer2D` (size: 32) for positional 2D sounds
3. Object pool of `AudioStreamPlayer` (size: 8) for non-positional (UI, Voice) sounds
4. Public API:
   ```gdscript
   # Play by catalog ID at world position (uses SFX bus by default)
   play_sfx(sfx_id: String, position: Vector2, pitch_jitter: float = -1.0) -> void
   
   # Play non-positional (UI, Voice) — uses bus from catalog
   play_sfx_2d(sfx_id: String, pitch_jitter: float = -1.0) -> void
   
   # Play with explicit bus override
   play_sfx_on_bus(sfx_id: String, position: Vector2, bus: String) -> void
   ```
5. Behavior per catalog entry:
   - Pick random file from `files` array
   - Apply `volume_db` + `pitch_jitter` (random ±pitch_jitter if not overridden)
   - Route to `bus` (SFX, UI, Voice, Ambience)
   - Missing file → silent warning, never error

**Implementation details:**
- Use `ResourceLoader.exists()` + `load()` with caching dictionary
- Pool management: round-robin, `max_distance=1500`, `attenuation=1.2` for 2D pool
- For UI/Voice pool: `AudioStreamPlayer` (non-positional)

---

### Task 2: Create `MusicManager` Autoload (Biome Music System)

**New file:** `scripts/core/music_manager.gd`
**Register in `project.godot`:** `MusicManager="*res://scripts/core/music_manager.gd"`

**Responsibilities:**
1. Load `audio_catalog.json` → cache `music` entries
2. Two `AudioStreamPlayer` for crossfade (like `BossAudio`)
3. Track current biome → play matching `music` entry
4. Crossfade between `main` and `combat` stems based on combat state
4. Public API:
   ```gdscript
   set_biome(biome_id: String) -> void      # Starts crossfade to biome's main stem
   set_combat(in_combat: bool) -> void      # Crossfades main ↔ combat stem
   play_stinger(stinger_id: String) -> void # menu_confirm, victory, death, discovery
   stop(fade: float = 1.5) -> void
   ```
5. Biome → music ID mapping (from catalog `when` field or biome name):
   - verdant, wildwood, dunes, frostreach, mirefen, crag, ocean, sky, stonebeds, crystal, fungal, ash, mouth, boss
6. Combat detection: listen to `Bosses` autoload or `PlayerCombat` signals

---

### Task 3: Wire Tile Break/Place Sounds in `main.gd`

**File:** `scripts/main.gd`

**Current:** `_on_tile_broken()` only calls `ore_sfx.play_break()` (ore-only)

**Changes:**
1. Add `AudioManager` reference (get via `/root/AudioManager`)
2. In `_on_tile_broken()`:
   ```gdscript
   # Determine material set from tile using catalog's block_material
   var material := AudioManager.get_material_for_tile(tile)
   if material != "":
       var break_sfx := AudioManager.get_break_sfx(material)  # e.g. "break_stone"
       AudioManager.play_sfx(break_sfx, center_pos)
   ```
3. In `_place_at()` (after successful place):
   ```gdscript
   var material := AudioManager.get_material_for_tile(tile)
   if material != "":
       var place_sfx := AudioManager.get_place_sfx(material)  # e.g. "place_stone"
       AudioManager.play_sfx(place_sfx, center_pos)
   ```
4. Add helper methods to `AudioManager`:
   ```gdscript
   static func get_material_for_tile(tile_id: int) -> String:
       # Look up tile name from Constants.tile_name(tile_id)
       # Return catalog.block_material[tile_name] or ""
   
   static func get_break_sfx(material: String) -> String:
       return catalog.material_sets[material].break
   
   static func get_place_sfx(material: String) -> String:
       return catalog.material_sets[material].place
   
   static func get_pick_sfx(material: String) -> String:
       return catalog.material_sets[material].pick
   ```

---

### Task 4: Wire Footstep Sounds in Player

**File:** `scripts/entities/player.gd` (or `player_body.gd`)

**Current:** No footstep sounds

**Changes:**
1. In `_physics_process()` or animation callback when moving on ground:
   ```gdscript
   var material := AudioManager.get_material_for_tile(tile_under_feet)
   var step_sfx := AudioManager.get_step_sfx(material)  # e.g. "step_stone"
   AudioManager.play_sfx(step_sfx, global_position)
   ```
2. Add `get_step_sfx(material)` to `AudioManager` using `material_sets[material].step`

---

### Task 5: Wire Jump/Land Sounds in Player

**File:** `scripts/entities/player.gd` / `player_body.gd`

**Current:** No jump/land sounds

**Changes:**
1. On jump (when leaving ground):
   ```gdscript
   var jump_sfx := "jump_male" if male else "jump_female"
   AudioManager.play_sfx_2d(jump_sfx)  # Voice bus
   ```
2. On land (when hitting ground after fall):
   ```gdscript
   var material := AudioManager.get_material_for_tile(tile_under_feet)
   var land_sfx := AudioManager.get_land_sfx(material, fall_distance)
   AudioManager.play_sfx(land_sfx, global_position)
   ```
3. Add `get_land_sfx(material, fall_distance)` to `AudioManager`:
   - fall > 8 tiles → `land_heavy`
   - else → `material_sets[material].land` (land_hard/land_soft/land_wood)

---

### Task 6: Wire UI Sounds

**Files:** `scripts/ui/*.gd` (inventory_ui, crafting_ui, hotbar, etc.)

**Current:** No UI sounds

**Changes:** Call `AudioManager.play_sfx_2d(id)` for:
- `ui_click` — button press
- `ui_hover` — button hover (optional)
- `ui_back` — back/cancel
- `ui_tab` — tab/hotbar change
- `inventory_open` / `inventory_close`
- `item_pickup` / `item_drop`
- `coin` — currency
- `craft_success` / `craft_fail`
- `denied` — not enough mana/resources
- `level_up`
- `achievement`
- `menu_confirm`

---

### Task 7: Wire Combat & Player Voice Sounds

**Files:** `scripts/combat/player_attack.gd`, `scripts/combat/weapon_fx.gd`, `scripts/entities/player_combat.gd`, `scripts/bosses/boss.gd`

**Current:** Some boss sounds via `Bosses.play_sfx()`, no player combat sounds

**Changes:**
1. Player attack swing:
   ```gdscript
   var swing_sfx := "swing_light" or "swing_heavy" (based on weapon)
   AudioManager.play_sfx_2d(swing_sfx)
   ```
2. Hit impact (on enemy):
   ```gdscript
   var hit_sfx := "hit_flesh" or "hit_armor" or "hit_crit"
   AudioManager.play_sfx(hit_sfx, hit_position)
   ```
3. Player hurt:
   ```gdscript
   var hurt_sfx := "hurt_male" or "hurt_female"
   AudioManager.play_sfx_2d(hurt_sfx)  # Voice bus
   ```
4. Player death:
   ```gdscript
   var death_sfx := "death_male" or "death_female"
   AudioManager.play_sfx_2d(death_sfx)
   MusicManager.play_stinger("death")
   ```
5. Dodge roll:
   ```gdscript
   AudioManager.play_sfx("dodge_roll", pos)
   AudioManager.play_sfx_2d("dodge_male" or "dodge_female")
   ```
6. Enemy hurt/death (in enemy scripts):
   Use `slime_hurt`, `brute_hurt`, `beast_hurt`, `caster_hurt`, `enemy_poof`, etc.

---

### Task 8: Update `AmbienceMixer` to Use Catalog

**File:** `scripts/fx/ambience_mixer.gd`

**Current:** Hardcoded `BIOME_BEDS` dictionary

**Changes:**
1. Load ambience entries from `audio_catalog.json` at startup
2. Replace `BIOME_BEDS` with catalog-driven lookup
3. Use `volume_db`, `bus` from catalog entries
4. Keep existing day/night logic but driven by catalog data

---

### Task 9: Fix Bus Volume Alignment

**Issue:** `audio_catalog.json` buses section expects:
```json
"buses": { "Music": -6, "Ambience": -8, "SFX": 0, "Voice": 0, "UI": -4 }
```
But `default_bus_layout.tres` has:
- Master: 0 dB
- SFX: -6 dB
- UI: -6 dB
- Voice: -6 dB
- Ambience: -10 dB
- Music: -10 dB

**Fix options:**
- **Option A (Recommended):** Update `default_bus_layout.tres` to match catalog expectations (set SFX/UI/Voice to 0 dB, Ambience to -8 dB, Music to -6 dB). Individual sound `volume_db` in catalog already accounts for relative levels.
- **Option B:** Keep bus layout, adjust `AudioManager` to subtract bus volume from catalog `volume_db`.

**Choose Option A** — simpler, catalog becomes source of truth.

---

## Validation Steps

### SFX Validation
1. Mine stone → hear `break_stone` (random variant) at break position
2. Mine dirt → hear `break_dirt`
3. Place stone → hear `place_stone`
4. Walk on grass → hear `step_grass` repeatedly
5. Walk on stone → hear `step_stone`
6. Jump → hear `jump_male/female` (Voice bus)
7. Land from height → hear `land_hard`/`land_soft`/`land_wood`
8. Open inventory → hear `inventory_open`
9. Click button → hear `ui_click`
10. Take damage → hear `hurt_male/female`
11. Die → hear `death_male/female` + `death` music stinger

### Music Validation
1. Main menu → `menu_theme` loops
2. Enter verdant biome (day) → `verdant` main stem fades in
3. Enter combat → crossfade to `verdant_combat` stem
4. Exit combat → crossfade back to `verdant` main
5. Change to dunes biome → crossfade to `dunes` main
6. Defeat boss → `victory` stinger plays (non-looping)
7. Die → `death` stinger plays
8. Discover new biome/well → `discovery` stinger

### Ambience Validation
1. Surface verdant day → `verdant_day` loops (Ambience bus)
2. Night → `night_crickets` fades in
3. Rain → `rain` overrides biome
4. Enter cave → `cave_drips` fades in
5. Biome change → crossfade between ambience beds

---

## Open Questions

1. **Bus layout change (Task 9):** Update `default_bus_layout.tres` to match catalog? This affects ALL audio. Recommend **YES** — do it first.

2. **Combat detection for music:** Should `MusicManager` listen to `Bosses` autoload (`Bosses.is_boss_active()`) or `PlayerCombat` (`is_attacking()`)? Recommend **Bosses** — broader "in combat" state.

3. **Footstep timing:** Animation-driven (AnimationPlayer events) vs physics-driven (velocity + timer)? Recommend **animation events** — more precise. Add `AudioManager.play_sfx()` calls to footstep animation tracks.

4. **Player gender for voice sounds:** `player.character.appearance.gender` — already accessible.

5. **Catalog caching:** `AudioManager` and `MusicManager` both load catalog. Share via static cache or single load? Recommend **single load in AudioManager**, `MusicManager` references it.

---

## Rollout Order

1. **Update `default_bus_layout.tres`** — Foundation for all audio levels
2. **Create `AudioManager` autoload** — Core SFX system
3. **Create `MusicManager` autoload** — Biome music
4. **Wire tile break/place** (`main.gd`) — Immediate gameplay feedback
5. **Wire footsteps** (`player.gd`) — Constant feedback
6. **Wire jump/land** (`player.gd`) — Movement feel
7. **Wire UI sounds** — Polish
8. **Wire combat/voice** — Combat feel
9. **Update `AmbienceMixer`** — Use catalog data
10. **Full playtest** — All biomes, combat, UI, menus

---

Plan created in `.kilo/plans/FIX_SOUND_PACK_PLAN.md`. Please review it and tell me to proceed.