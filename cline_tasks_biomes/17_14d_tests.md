# Task 14d-17 — Close 14d: every check on, the full suite, the look

**This is an instruction to act, not a question. Do it now; do not wait for "go".**
**Needs:** 10–16. **One Cline chat.** No new code unless a check fails: this task proves 14d is done.

---

## CONTEXT

**Facts about the tree this pack was written against** (Oct 14 snapshot, Godot 4.7.2, verified by running it):

| Item | Value in the real tree |
|---|---|
| World | 4,000 tall, `SEA_LEVEL` 3600, widths test 2,400 / small 9,000 / medium 13,000 / large 17,000 / massive 24,000 |
| Surface range | `WorldGenConfig.SURFACE_MIN` 3555 … `SURFACE_MAX` 3770 (= `Constants.MIN_SURFACE_Z` / `MAX_SURFACE_Z`) |
| Deep layer lines | depth below 3600: Stonebeds 120–600, Crystal 600–1,400, Fungal 1,400–2,400, Ash 2,400–3,200, The Mouth 3,200–bedrock (`WorldGenConfig.LAYER_DEPTHS`) |
| Pipeline | `scripts/world/gen/world_generator.gd` `PASS_SCRIPTS`; pass names are seeds (frozen); `GenRng.pass_seed(world_seed, pass_name)` per pass |
| `GEN_VERSION` | 5 before this pack, 6 after (bumped once, in task 09) |
| Tile ids | 0–96 used (walls 90–96). Block ids must stay ≤ 126: `WorldRenderer` packs 9 block ids × 7 bits into one int (`SMOOTH_KEY_BITS`), so 127 aliases air. Walls never enter that path. |
| Walls | 7 exist (90–96: dirt, stone, dark_stone, crystal, fungal, ash, void). The "arena walls 97–106" mentioned in the brief do **not** exist. |
| Missing paths | `cline_tasks/tools/run_tests.sh`, `cline_tasks/art_tools/` (incl. `make_wall_tiles.py`, `proto/biome_layout_proto.py`), the three layout prototype PNGs, `addons/` (MCP editor plugins). This pack ships its own runner (`cline_tasks_biomes/run_tests_biomes.sh`) and art script. |

`tests/biome_probe.gd` (task 08) already holds B21–B30; each switched on when its pass landed. This task runs everything together on the finished 14d, applies nothing new, and records the numbers the user reviews.

### 14d's checks

| Id | Pass | What it proves | Measured (Small seed 20260227 / Medium "vael") |
|---|---|---|---|
| B21 | biome_roots | every surface biome but Verdant has its root, reaching its bottom ± 10%, ≥ 60% signature blocks | all 6 roots |
| B22 | biome_roots | root tunnels ≥ 3 tall in ≥ 97% of crossings | 99.6% of 4,634 |
| B23 | underground_regions | 10 bands covered, every kind per band (Medium), widths, no repeats | 0 unpainted cells |
| B24 | underground_regions | default region 25–60% of each band | all 10 bands |
| B25 | layer_pockets | every pocket kind present, apart, in its layer, never painted over | 24 pockets, 8 kinds |
| B26 | set_pieces | 10 set pieces + 9 Wells, once each, no overlaps, inside their host | ok |
| B27 | hum_rifts | count per size, Well bottom → Mouth, continuous | 2 on Small, 3 on Medium |
| B28 | biome_convert | 0 ore cells converted | 0 of 6,987 |
| B29 | ore_bias | coal + iron per cell in Old Mines ≥ 1.4 × Stoneworks | 1.83× |
| B30 | set_pieces | set-piece tiles identical with `biome_convert` on/off | 0 of 109,863 |
| B19 | (all) | every biome pass < 2,500 ms on Medium | ~1,970 ms |

B19's breakdown on a 2-core VM: biome_layout 3, heightmap 42, biome_grid 24, biome_strata ~640, sky_islands 10, biome_roots ~330, underground_regions ~260, set_pieces 28, layer_pockets 10, hum_rifts 6, biome_convert ~610 ms. If B19 fails on a slower machine, report the breakdown; do **not** raise `BUDGET_MS` (2,500 is the brief's number).

### Existing probe lines 14d touched (each in its own task, listed here for review)

| Probe line | Change | Task | Why |
|---|---|---|---|
| lighting_probe B3 `_expected_wall` | calls `_biome_wall()` first, which mirrors p41's biome walls | 10 | root/region/pocket walls change the band's wall on purpose |
| worldgen_probe W7, ore_probe OR25 | count `BiomeData.is_signature(biome, tile)` as host; 70% unchanged | 10 (**user decision**) | roots convert the very rock W7/OR25 count |

Nothing else in an existing probe changed for 14d. (14c's probe edits: cave_probe tile count and dry-land spots, worldgen W29c post column — tasks 09, 03, 02.)

---

## STEP 0 — INVESTIGATE

```bash
git log --oneline | head -12
grep -c 'preload("res://scripts/world/gen/passes/' scripts/world/gen/world_generator.gd
grep -n "is_signature" tests/worldgen_probe.gd tests/ore_probe.gd
```
Expected: commits for 14d-10 … 14d-16; 33 pass preloads (23 before the pack + 10: p06, p07, p08, p08a, p13a, p13b, p13c, p21, p22, p36); `is_signature` in both probes only if the user approved option A.

---

## STEP 1 — The whole suite

```bash
godot --headless --path . --import
GODOT=godot bash cline_tasks_biomes/run_tests_biomes.sh
```
## VERIFY

```bash
godot --headless --path . --import
GODOT=godot bash cline_tasks_biomes/run_tests_biomes.sh
```

Expected at the end of the whole pack (measured on a 2-core Linux VM, Godot 4.7.2):

| Probe | PASS / FAIL | Note |
|---|---|---|
| biome_probe | 30 / 0 | new (B1–B30) |
| biome_effects_probe | 13 / 0 | new (task 19) |
| worldgen_probe | 34 / 0 | baseline 34 |
| ore_probe | 28 / 1 | baseline 28 / 1 (OR26: 42 sfx .wav files missing, pre-existing) |
| cave_probe | 125 / 0 | baseline 125 |
| tiles_probe | 7 / 0 | baseline 7 |
| lighting_probe | 18 / 0 | baseline 18 |
| gameplay_probe | 82 / 0 | baseline 82 |
| save_probe | 86 / 0 | baseline 86 |
| smooth_probe | 4981 / 0 | baseline 4981 |
| ui_probe | 27 / 2 | baseline 27 / 2 (missing weapon icons, pre-existing) |
| weapons_probe | 11 / 2 | baseline 11 / 2 (missing weapon art, pre-existing) |
| boot (`main.tscn --quit-after 400`) | no SCRIPT ERROR | |

A task in the middle of the pack checks only its own lines (each file's VERIFY says which); probes for passes that do not exist yet print `SKIP`.

`biome_effects_probe` is 14l's (tasks 18–19). If 14l is not in yet, its row reads `RED (tests/biome_effects_probe.gd absent …)` — expected here; every other row must be ok.

## STEP 2 — Three seeds, three sizes, by eye

```bash
for s in vael 20260227 ashfall; do
	godot --headless -s res://tools/biome_map.gd -- --seed $s --size small --tiles
done
godot --headless -s res://tools/biome_map.gd -- --seed vael --size large
```
Open the PNGs in `.test_logs/`. Look for: a root under every special surface biome; two staggered rows of regions per deep layer; pockets as small ovals; a halo of the host colour around each arena; violet rift lines from Wells down to The Mouth; nothing painted inside arenas. Attach the four `biomes_*.png` to the report.

## STEP 3 — The game boots and a world of each size generates

```bash
godot --headless --path . res://scenes/main.tscn --quit-after 400 2>&1 | grep -c "SCRIPT ERROR"
```
Expected `0`. (`save_probe` 86 / 0 already proves old saves load: the biome grid is rebuilt from the seed, nothing new is saved.)

## CONSTRAINTS

- Tabs, not spaces, in GDScript and Python. Type every GDScript variable; `absf()` / `absi()`; warnings are errors.
- World generation: no `randf()` / `randi()`. Each pass uses its own `rng` / `GenRng.sub_seed(seed, k)` / `GenRng.hash3`. Pass names are frozen once shipped (they are seeds).
- A planner never reads `grid.tiles`. Stampers may.
- Never renumber a tile id, wall id, item id or biome `num`. Append only.
- Block (non-wall) tile ids stay ≤ `Constants.MAX_BLOCK_ID` (126).
- Biomes convert only `data/biomes.json` → `"convertible"` tiles (host rocks, plain soil, 14b pocket rocks). Ores, gems, deposits, liquids, well stone, bedrock and air are never replaced; boss arenas and Wells are never touched.
- Save format unchanged: the biome grid is rebuilt with the world from the seed; nothing new is saved.
- Do not touch combat, armor, bosses, renown, weapons, character creation, enemy animations, the wall-mining code, the cave carver's algorithm, ore logic, boss rooms, wells, entrances or the enemy spawner beyond the hooks named in this file.
- Do not lower any probe threshold. Where a probe line changes, this file says exactly which line and why.
- Never `sleep` in a command. Never edit `.godot/`.
- After adding a file with a new `class_name`, run `godot --headless --path . --import` once, or every script that uses the class fails to parse.
- Do not name a GDScript method `_set`, `_get`, `_init` (with arguments), `_notification` or any other `Object` virtual: `_set(a, b, c...)` fails with "function signature doesn't match the parent".

## VERIFY

The STEP 1 table, rows biome_effects_probe excepted. Report every row.

## COMMIT

Only if a fix was needed (then name it). Otherwise no commit; report "14d verified".

## REPORT BACK

1. STEP 0 output, raw.
2. Every file created or changed, one line each.
3. Every verification command and its raw last 30 lines.
4. The probe table, baseline → now.
5. `git log -1 --format="%H %s"` and `git status --porcelain`.
6. Anything you could not do, with the exact error. If a STEP 0 check disagrees with this file, stop there and report it instead of improvising.
