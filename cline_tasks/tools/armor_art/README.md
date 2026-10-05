# Armor art and data tools (task 36 pack)

Everything in the class armor pack is generated from the files here. Change the
design, re-run, copy the outputs into `cline_tasks/files/step36..39`.

Requirements: Python 3 with `pip install pillow numpy`. Output is deterministic.

| File | What it is |
|---|---|
| `core.py` | Bands, tiers, defense splits, recipe spine, per-piece class stats, the `Set` record |
| `sets_warrior.py` ... `sets_summoner.py` | The 120 sets: names, colours, bonus text, trigger/effect/hook/test, lore, 4 piece descs |
| `mechanics.py` | The same 120 bonuses as executable data for ArmorEffects, plus an independent evaluator that writes the probe steps |
| `build_data.py` | Validates everything (counts, ids vs the project, defense totals, unique bonuses, recipes, mechanics) and writes the JSON |
| `class_armor.py` | Icon art: 4 classes x 4 slots x 5 designs, drawn with the project's pixr renderer |
| `make_icons_pixr.py` | Renders the 480 icons + 6 reagent icons and checks they are all different |
| `overlays.py` | Worn overlays in profile, palette-index format; also a Python twin of the shader for previews |
| `make_docs.py` | Writes the six task files from the data |
| `art/` | Copies of `art_tools/pixr.py`, `mats.py`, `lib.py` so the pack runs on its own |

## Rebuild everything

```bash
cd cline_tasks/tools/armor_art
python3 build_data.py out ../../..                      # JSON + design.json; fails loudly on any problem
python3 make_icons_pixr.py out/design.json out/icons     # ~1 min
python3 overlays.py out/design.json out/overlays
python3 make_docs.py out ../../tasks
cp out/armor_catalog.json out/armor_recipes.json out/armor_sets.json ../../files/step36/data/
cp out/icons/*.png ../../files/step36/assets/items/
cp out/overlays/*.png ../../files/step38/assets/armor/overlays/
```

## Change a set
Edit its `S(...)` line in `sets_<class>.py` (and its record in `mechanics.py` if the bonus changes), then rebuild.
`build_data.py` refuses to write anything if a bonus is no longer unique, a total defense is off, an id
collides with an existing item, or a set's mechanics disagree with its category, ability or cooldown.
