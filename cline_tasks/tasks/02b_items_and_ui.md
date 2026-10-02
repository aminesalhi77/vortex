> **✅ DONE — verified on your October 2 project snapshot. Don't run this task again.** Kept for reference. Next steps: `cline_tasks/START_HERE.md`.

# Task 02b — Item icons (415 items) and the "Deep Well" UI

**This is an instruction to act, not a question. Do it now; do not wait for "go".**
Tasks 01 and 02 must already be applied. Run this before task 03.

## Why
Items were drawn as flat coloured squares, and every menu used default flat boxes. This patch adds:
- **415 pixel-art item icons** (32×32) in `assets/items/<id>.png`, plus `data/items_catalog.json` with each item's name, category, tier, stats and a one-line lore description. All 49 existing item ids keep their ids.
- **The "Deep Well" UI kit**: pixel-art 9-slice frames in `assets/ui/` (panel, slots, buttons, tabs, tooltip, title plate, bars, scrollbar). Dark indigo, gold trim, violet glow on the selected slot.
- **Pixel font** Pixelify Sans in `assets/fonts/` (SIL Open Font License; the license file is included and the Credits screen mentions it).

The code is already written and tested. Apply it exactly.

## What the patch changes
- `scripts/ui/ui_theme.gd` (new, `class_name UITheme`): the single source for colors, font, frames, tier colors and a shared `Theme`. `UITheme.box("slot_selected")`, `UITheme.style_button(b)`, `UITheme.make_icon(id)`, `UITheme.make_title("Inventory")`.
- `scripts/items/item_registry.gd` and `item_def.gd`:
  - Loads `items_catalog.json` after `items.json`; `items.json` wins for any id in both.
  - `ItemRegistry.icon(id)` returns the 32×32 texture, or a fallback square if a PNG is missing.
  - `ItemDef` gains `desc`, `tier`, `defense`, `slot`, `icon_path` and `raw` (every JSON field).
- **Hotbar**: real icons, new slots, key numbers, and the selected item's name above the bar (colored by tier).
- **Inventory**:
  - Icons and new slots: hover shows gold, the selected slot glows violet.
  - Faint equipment silhouettes, the title plate, and a tooltip with name (tier color), category, stats and lore.
  - **Bug fix**: the background blur was added on top of the panel and blurred the panel itself; it is now behind it.
- **Crafting**: icons in the recipe list, inputs and output (64 px), tabbed stations and quantities, a big Craft button.
- **Main menu**: animated backdrop (gradient, drifting motes, slow violet vortex), gold pixel title, new buttons, a row of item icons. **Pause menu**: same kit.
- **Dropped items** show their icon (at 0.75 scale). **The player holds the selected item** in their hand, and it swings while mining or chopping (`VortexPlayer.set_held`).
- **New test** `tests/ui_probe.gd` (26 checks): every item has a 32×32 icon, every frame loads, the font loads, every recipe output has art.

## Steps
1. `git apply --check cline_tasks/patches/02b_items_and_ui.patch`. "trailing whitespace" warnings are harmless (they come from the font license text).
2. If OK: `git apply cline_tasks/patches/02b_items_and_ui.patch`
3. If the check FAILS, do NOT hand-merge. Copy everything under `cline_tasks/files/step2b/` over the project (452 files: 13 code/data files and 439 art and font files), then tell the user you used the copy method.
4. `godot --headless --import`. This imports the 415 icons, the UI frames and the font, and may take a minute.
5. Run the tests below.

## Rules
- Touch only what the patch touches.
- Don't edit the PNGs by hand. To change or add icons, use `cline_tasks/art_tools/` (see its README).
- From now on, every new UI must use `UITheme`: no `StyleBoxFlat`, no hard-coded colors. Add this rule to `.clinerules` in task 03.

## Done when
- `godot --headless -s res://tests/ui_probe.gd` → `PASS=26 FAIL=0`
- `godot --headless -s res://tests/gameplay_probe.gd` → `PASS=19 FAIL=0`
- `godot --headless -s res://tests/cave_probe.gd` → `PASS=161 FAIL=0`
- `godot --headless -s res://tests/perf_walk.gd` → `PERF PASS`
- Booting `main.tscn` for 400 frames → no `SCRIPT ERROR`

Then tell the user to press F5 and check:
1. The main menu (vortex, gold title).
2. In game, the hotbar icons and the held item in hand while mining.
3. Esc opens the inventory: hover an item to see the tooltip.
4. C opens crafting.
5. Mined tiles drop real icons.

## Commit message
`art+ui: 415 pixel-art item icons + catalog, Deep Well UI kit, pixel font, held item`
