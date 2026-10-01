# Vortex art tools

These Python scripts made the 415 item icons and the UI frames. Use them to change icons or add new ones, so every item stays in the same style.

Requirements: Python 3 with `pip install pillow numpy`.

## Files
| File | What it is |
|---|---|
| `pixr.py` | The renderer. Shapes (capsule, beveled polygon, dome, gem facet) are lit from the top-left and reduced to 32×32 pixel art with color ramps and a dark outline. |
| `mats.py` | Materials: metals, woods, gems, liquids, food, block surfaces. `add(name, '#hex', 'metal')` makes a new one from one color. |
| `lib.py` | Item families: `pickaxe(metal)`, `sword(metal)`, `helmet(metal)`, `flask(liquid)`, `cube(top, side, pattern)`, `chest()`, `egg_pet()`, and about 80 more. |
| `catalog.py` | The item list: ids, names, stats, lore lines, and which family/material draws each one. |
| `ui_make.py` | The Deep Well UI frames (panel, slots, buttons, ...). |
| `samples.py` | The first 12 test items. |

## Add an item
1. In `catalog.py`, add one line, for example:
   ```python
   item('moonsteel_sword', 'Moonsteel Sword', 'weapon', partial(L.sword, 'moonsteel', 'gold'),
        'Forged under a sky nobody has seen.', stack_size=1, tool_kind='sword', damage=44, tier=9)
   ```
   with a new material in `mats.py`: `add('moonsteel', '#9ad8ff', 'metal')`.
2. Run `python3 catalog.py out`. It writes `out/icons/*.png`, `out/items_catalog.json` and preview sheets in `out/sheets/`.
3. Check the sheet for that category, then copy the new PNG into `assets/items/` and the JSON into `data/items_catalog.json`.
4. Run `godot --headless -s res://tests/ui_probe.gd`.

## Change the UI colors
Edit the colors at the top of `ui_make.py`, run `python3 ui_make.py ../../assets/ui`, then update the matching constants in `scripts/ui/ui_theme.gd`.

## Blocks (world tiles)
| File | What it is |
|---|---|
| `blockr.py` | Seamless tile renderer: the same lit shapes as the items, but wrapping around so blocks tile. Includes pixel cleanup. |
| `blocks.py` | Base block designs and ramps (dirt, grass, stone, bricks, planks...). |
| `library.py` | All 121 blocks: design + metadata (layer, hardness, tier, family, light, drop). Every design adapts its detail to 16 or 32 px. |
| `build_all.py` | `python3 build_all.py out` → `out/tiles_16/` (3 variants each), `out/tiles_32/`, `out/blocks_catalog.json` and posters. |
| `tiler.py` | Reference code for Terraria-style edge framing (`frame()`), to port in task 09. |

Add a block: one `add(...)` line in `library.py`. For example, a new brick:
```python
add('moonstone_brick', 'Moonstone Brick', 'building', lambda S, n: bricks(S, n, 'b_ice', 'b_mortar'), 1.2, 2)
```
Then run `build_all.py` and copy the `_16x16*.png` files to `assets/tiles/vortex/`. Output is deterministic: the same code always gives the same pixels.
