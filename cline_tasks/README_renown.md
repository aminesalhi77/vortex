# Renown — the Vortex ranking system (tasks 16A–16D)

Renown is the "renown" already promised in VISION.md ("Level up (renown shield ding)", "renown levels to max") and reserved in `.clinerules` (`scripts/core/… renown`). Everything you do earns it; it climbs **15 ranks × 3 stars = 45 levels**, shown with the badge sheet you chose.

## The 15 ranks
| # | Badge | Title | Levels | Perk at this rank | Unlocks (hook for later) |
|---|---|---|---|---|---|
| 1 | Wood | Wanderer | 1–3 | — | the Guide |
| 2 | Bronze | Delver | 4–6 | +5% mining speed | the Merchant |
| 3 | Silver | Pathfinder | 7–9 | +10 max life | |
| 4 | Gold | Prospector | 10–12 | +10 max mana | the Blacksmith |
| — | | **Seal: The Buried King** | cap 12 | | |
| 5 | Crystal | Lightbearer | 13–15 | +1 tile reach | |
| 6 | Diamond | Gemwright | 16–18 | +5% mining speed | the Alchemist |
| 7 | Emerald | Deepwarden | 19–21 | +10 max life | |
| — | | **Seal: The Choir** | cap 21 | | |
| 8 | Ruby | Emberborn | 22–24 | +3% damage | the Chronicler |
| 9 | Sapphire | Tidecaller | 25–27 | +10 max mana | |
| 10 | Obsidian | Obsidian Vanguard | 28–30 | +2 defense | |
| — | | **Seal: The Rotmother** | cap 30 | | |
| 11 | Void | Voidtouched | 31–33 | +5% mining speed | |
| 12 | Iron | Ironclad Sentinel | 34–36 | +10 max life, +2 defense | |
| — | | **Seal: The Mouth's Keeper** | cap 36 | | |
| 13 | Gilded Wings | Ascendant | 37–39 | +5% move speed | |
| 14 | Star | Starbound | 40–42 | +3% damage, +10 max mana | |
| — | | **Seal: The Mouth** | cap 42 | | |
| 15 | Crown | Keeper of the Wells | 43–45 | +10 max life | Wellkeeper's Crown (cosmetic) |

**Total at the top:** +15% mining, +40 life, +30 mana, +4 defense, +6% damage, +5% move, +1 reach. Small on purpose: gear stays the main source of power (progression doc: development is 25–30% of power at most). Every level also banks **1 talent point** for the class talent trees (progression doc), so nothing is wasted before those exist.

## How Renown is earned (all in `data/renown.json`)
| Source | Renown | Notes |
|---|---|---|
| Mining a natural tile | 1 + ore bonus (coal/copper 2, iron 3, silver 4, gold 5, crystal 7, diamond 9, sporesteel/obsidian 10, emberite 14, vortexium 20) | × depth |
| Felling a tree | 6 | |
| Building | 0.5 per block **above your best count of standing placed blocks** | anti-farm |
| Opening a treasure chest | 30 | × depth |
| Crafting a recipe for the first time | 15 | once per recipe |
| A new depth record | 10 every 25 tiles deeper than ever | × depth |
| Killing an enemy (16D) | ¼ of its max life | × depth |
| Discovering a biome / sky island / structure / Well (14l, 14j, Wells) | 60 / 120 / 40 / 400 | once each |
| Boss, first kill | Buried King 1,500 · Choir 4,000 · Rotmother 8,000 · Keeper 15,000 · The Mouth 30,000 · optional bosses 3,000 | repeats 10% |

**Depth multiplier:** × (1 + depth ÷ 600), capped at ×4. Digging deeper is the fastest way up, which is the game's pitch.
**Anti-farm:** mining a block you placed gives nothing; placing pays only above your record; recipes, discoveries, depth records and boss firsts pay once.
**Curve:** level L → L+1 costs `round(30 × L^1.6)` (30 at level 1, ~1,400 at 11, ~12,000 at 44). Simulated with a normal play mix: ~2 minutes per level at first, ~14 by levels 5–12, 20–30 later; about **16 hours of play** to the top, plus the boss seals.

## Where it fits in your queue
| Task | Needs | Adds | Expected test |
|---|---|---|---|
| **16A** core | nothing (before or after combat) | Renown autoload, data, badges, earning hooks, seals, mining perks, debug menu entries | `renown_probe` 59 |
| **16B** HUD | 16A | badge + bar + popups + rank-up banner | `renown_hud_probe` 15 |
| **16C** screen | 16B | the Renown screen on **N** | `renown_screen_probe` 16 |
| **16D** combat | 16C **and 11A + 11B** | kill Renown, life/mana/defense/damage/speed perks | `renown_combat_probe` 13 |

Suggested: 16A–16C any time after 12 (they're independent of world gen); 16D right after them. Save/load (07) should store `Renown.to_dict()`; biomes (14l) call `Renown.discover(...)`; every boss calls `Renown.boss_defeated(id)`. Details in 16A's "Later hooks".

## What was tested
Everything was compiled and run with Godot 4.7.2 on a copy of your October 2 project: 16A–16C first, then 11A + 11B applied exactly as their task files say, then 16D. Final table on that copy: renown 59/59, renown_hud 15/15, renown_screen 16/16, renown_combat 13/13, cave 161/161, gameplay 27/27, combat_probe_a 27/27, perf_walk 6.90 ms (unchanged), boot clean. The tests that fail on that copy (ui, tiles, weapons) fail only because the snapshot had no art files; they are unrelated to Renown.

Reference pictures from the game at 1920×1080: `reference/renown/hud.png`, `banner.png`, `screen.png`.

## The badge art
The 45 badge files (32/64/96 px) were cut from the sheet you sent by `cline_tasks/art_tools/renown_badges.py`, which also removes the orange crayon watermark in its corner. That sheet looks AI-generated (the crayon is a generator's mark): **check that site's license allows commercial use before you ship**, or redraw the 15 badges (Nano Banana / Pixelorama) on a black background in the same 5 × 3 layout and run
`python3 cline_tasks/art_tools/renown_badges.py <new_sheet.png>` — the files are replaced in place; no code changes.
