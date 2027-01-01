# Enhancement Plan — Post-Fog-Removal Improvements

## Goal
Build on the fog/weather layer removal patch (0001) with a series of improvements, optimizations, and new features for the Vortex game.

## Already-Completed (via patch 0001)
1. **Shader comment modernization**: `#` → `//` in cloud_distortion, liquid_lava, liquid_water shaders
2. **hint_color → source_color**: Replaced `hint_color` with `source_color` in all three shaders
3. **Cloud material batching**: Per-frame shared material params instead of per-sprite `set_shader_parameter` calls
4. **GPUParticles2D → CPUParticles2D**: Changed `_rain`/`_snow` in weather_fx.gd
5. **Unused texture cleanup**: Deleted 5 cloud texture `.tres` files no longer referenced after WeatherLayer removal

## Affected Components (remaining)
- `tests/` — test suite additions and performance probes
- `tools/` — boot check enhancement
- `scripts/main.gd` / `scripts/core/WorldData.gd` — save migration guard
- `godot/resources/` — consolidated cloud atlas creation

## Remaining Enhancements

### 6. Performance Probes for Modified Shaders
- **Decision:** Create `perf_probe.gd` scenarios for `travel`, `dig`, and `torch` with modified shaders enabled. Measure avg/p50/p95/p99 ms, spikes over 16.7/8.3 ms, renderer block-build and light time. Set `OS.low_processor_usage_mode_sleep_usec = 0` in all probes.
- **Rationale:** Establish baseline after shader comment/keyword changes; ensure no performance regression.
- **Action:** Copy `tests/perf_probe.gd`, add scenarios, run `GODOT=godot bash cline_tasks/tools/run_tests.sh` before/after. Use `vortex-testing` skill probe framework.
- **Skill:** `vortex-testing` — headless probe runs, `OS.low_processor_usage_mode_sleep_usec = 0` setup.

### 7. Consolidated Cloud Atlas
- **Decision:** Create a single `cloud_atlas.tres` containing all cloud variants instead of the deleted individual `.tres` files. Update any remaining GDScript references to use the atlas.
- **Rationale:** Reduce file count, simplify asset management, enable mipmapped atlas rendering. Verify no broken references.
- **Action:** 
  - Search: `git grep -n "cloud_big\|cloud_medium\|cloud_small\|cloud_noise" -- "*.gd" "*.tscn"` 
  - Create new `cloud_atlas.tres` via godot resource API or editor
  - Update any shader uniform references to use atlas texture
- **Risks:** Ensure no broken references; test in-game cloud rendering.
- **Skill:** `godot-resources` — create .tres atlas; `vortex-tiles-and-saves` — verify no save references.

### 8. Weather System Expansion
- **Decision:** Add new weather types (thunderstorms, sandstorms) using the CPUParticles2D framework in `weather_fx.gd`. Tie weather to biome system for regional patterns.
- **Rationale:** Extends the refactored weather system; adds gameplay variety.
- **Dependencies:** Biome system structure; new particle textures (placeholders acceptable for now).
- **Action:** 
  - Add weather enum/constant to `WorldData.gd` or `main.gd`
  - Extend `weather_fx.gd` to support thunder/snow variants
  - Add simple shader-based effects
  - Use placeholder sprites for now
- **Skill:** `vortex-tiles-and-saves` for weather data structure; placeholder art acceptable.

### 9. Boot Check Enhancement
- **Decision:** Augment the boot check grep pattern to also catch `Invalid call` and `Invalid assignment` patterns.
- **Rationale:** Catch more scripting issues early; current check misses `direction` assignment error type until runtime.
- **Action:** Update the boot check command in `vortex-testing` SKILL.md to include `| Invalid call|Invalid assignment` in the grep pattern.
- **Skill:** `vortex-testing` — update boot check command.

### 10. Save/Load Migration Guard
- **Decision:** Add a migration step that gracefully handles missing cloud texture references from older saves. If a save references deleted cloud textures, log a warning and substitute a placeholder.
- **Rationale:** Patches that delete resources should not corrupt existing saves.
- **Action:** In `scripts/main.gd` or `scripts/core/WorldData.gd`, add `_migration_check()` that:
  - Loads the save file
  - Checks for references to deleted texture paths
  - If found, logs a warning and substitutes a placeholder texture
  - Persists the migrated save
- **Skill:** `vortex-tiles-and-saves` — save migration logic; `godot-resources` — create placeholder Texture2D resource.

## Risks & Open Questions
- **7**: Consolidated cloud atlas — verify no other nodes reference deleted texture paths. Run git grep to check.
- **8**: Weather expansion — requires new art assets; can use placeholder sprites for now. Scope carefully.
- **9**: Boot check enhancement — must not produce false positives; careful regex needed.
- **10**: Save migration — need to test on saved worlds from before the patch; must not overwrite user data unintentionally.

## Validation Plan
1. Run boot check: `godot --headless --path . res://scenes/main.tscn --quit-after 400 2>&1 | grep -E "SCRIPT ERROR|SHADER ERROR|Parse Error"` — must print nothing. Then run enhanced check with `Invalid call|Invalid assignment` — should also print nothing.
2. Run test suite: `GODOT=godot bash cline_tasks/tools/run_tests.sh` — all tests pass.
3. Run performance probes: compare before/after numbers for `travel`, `dig`, `torch` scenarios using `vortex-testing` skill's perf_probe.gd. Record median ms for each.
4. Load an existing save and verify it still loads without errors (migration guard).
5. Verify cloud animation works in-game (shared material approach).
6. Search for remaining texture references; ensure no broken references after atlas creation.

## Rollback Plan
- All changes are non-destructive; textures deleted via git can be restored with `git restore assets/textures/`.
- Shader changes: revert `#`→`//` and `hint_color`→`source_color`.
- Particle system: revert `CPUParticles2D` → `GPUParticles2D`.
- Cloud material batching: restore per-sprite `set_shader_parameter` calls (re-introduces the bug where clouds don't move).
- Save migration: remove the migration check if needed.

## Prioritized Next Steps (with skill assignments)
1. **Performance probes** — `vortex-testing` skill — quick validation, ~30 min
2. **Boot check enhancement** — `vortex-testing` skill — update grep pattern, ~10 min
3. **Save migration guard** — `vortex-tiles-and-saves` + `godot-resources` — data safety, ~45 min
4. **Consolidated cloud atlas** — `godot-resources` — asset cleanup, ~30 min
5. **Weather system expansion** — `vortex-tiles-and-saves` — feature, scope as needed