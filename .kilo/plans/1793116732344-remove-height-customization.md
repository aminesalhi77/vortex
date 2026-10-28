# Plan: Remove Height Customization and Force Average Height

## Goal
Remove the height option from character creation entirely. All characters will use "average" height regardless of race/gender. This fixes armor stretching bugs caused by height variations.

## Files to Modify

### 1. `data/character_options.json`
- Remove the "height" type_category (lines 50-80)
- Remove "height" from the "body" tab categories array (line 1551)
- Remove "height" from the fields mapping (line 1508)

### 2. `scripts/core/character_data.gd`
- Remove "height" from the `FIELDS` array (line 42)
- Modify `height_px()` to always return race's `avg_height` (ignore height parameter)
- Modify `height_delta()` to always return `0`
- Remove "height" handling from `normalize()` (the loop at lines 305-318 will skip it once removed from FIELDS)
- Ensure `default_appearance()` doesn't include "height" (or defaults to "average" if kept for compat)
- The `randomize()` function will automatically skip "height" once removed from FIELDS

### 3. `scripts/ui/character_select.gd`
- No code changes needed — the UI builds tabs dynamically from `character_options.json`. Once "height" is removed from the JSON, it won't appear in the Body tab.

### 4. `scripts/core/game_session.gd` (or character loading path)
- In `begin_load()` (line 61-67), when loading saved character, strip "height" from appearance or force it to "average"
- In `character_or_default()` (line 166), the new default character won't have height anyway

## Validation Steps
1. Run `godot --headless --import` to verify no parse errors
2. Verify character creation UI no longer shows Height option in Body tab
3. Verify characters spawn at standard height (no armor stretching)
4. Verify existing saves with "tall"/"short" load correctly with average height

## Rollback
If issues arise, revert the four files listed above.