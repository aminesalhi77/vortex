# Task 14d-16 — Ore bias: biomes make some ores richer or rarer

**This is an instruction to act, not a question. Do it now; do not wait for "go".**
**Needs:** 14c, tasks 10 and 11 (the roots and regions must be on the grid before the ore passes). **One Cline chat.** Small task.

---

## CONTEXT

Design: `14_biomes_UPDATED.md` §6.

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

**Do not touch ore logic.** The bands (`data/ore_bands.json`), the host rules, the growth stamper, OR01–OR28: all unchanged. The hook is one place in `OreConfig.build_plan`: after a cluster's position is picked, look up the biome there and its `ore_bias[ore_id]` (1.0 when the biome lists none, or no biome grid exists).

- **bias < 1** — the cluster is kept with probability `bias`.
- **bias > 1** — the cluster is kept, and `bias − 1` extra clusters (the fraction rolled) of the same size are planned within `ORE_BIAS_SPREAD` (60 × 30) of it, **only where the biome is the same** and the band's depth range and "below the surface" still hold. The stamper's host rules then decide, as for any cluster.
- Every extra draw comes from the cluster's own `rng` (seeded `sub_seed(band_seed, ci)`, one per cluster) or its sub-seeds (`GenRng.sub_seed(cluster_seed, 7001 + k)`), so no other cluster moves. The plan stays tile-independent (it reads the biome grid, which a planner may: OR13).
- It covers all three ore planners (`topsoil_pockets`, `ore_bands`, `gems`), because they all call `build_plan`.

### The biases in biomes.json (every key is a real ore id in `data/ore_bands.json`; B2 checks it)

| Biome | Kind | ore_bias |
|---|---|---|
| Dunes | surface | gold 1.5 |
| Frostreach | surface | silver 1.5, iron 1.2 |
| Crag | surface | iron, silver, gold 1.3 |
| Buried Halls | root | gold 2.0 |
| Rime Caverns | root | silver 2.0 |
| Granite Deeps | root | iron, silver, gold 1.5 |
| Old Mines | region | coal 2.0, iron 2.0 |
| Bone Pits | region | bone_block 2.5 |
| Echo Chasms | region | iron, silver 1.3 |
| Amethyst Deeps | region | amethyst 2.5, geode 2.0 |
| Prism Lakes | region | diamond 1.5 |
| Singing Hollows | region | resonance 2.0 |
| Chitin Hive | region | amber 2.0 |
| Magma Sea | region | emberite 1.5 |
| Forge Ruins | region | emberite 2.0 |
| Obsidian Spires | region | obsidian 1.5 |
| Geode Halls, Magma Pockets | pocket | amethyst 3.0 / emberite 1.5 — **inert, see below** |
| Hum Rifts | set piece | vortexium 1.5 — **inert, see below** |

Entries of 1.0 (Rootways, Stoneworks, Shardfields, Mycelial Wastes, Cinder Wastes, Silent Expanse) are documentation: "this biome has its layer's normal ores".

**Known limit (reported, not fixed):** pockets, set pieces and Hum Rifts are planned **after** the ore passes, because they need `cave_plan` (arenas, Wells) to avoid them. At ore-planning time their cells still hold the region underneath, so their `ore_bias` does not apply. Their richness comes from their shell/core blocks instead (Geode Halls' amethyst core, the rifts' void crystal). The entries are kept so a later pack that moves pocket planning ahead of the ores needs no data change. biome_probe does not test them.

---

## STEP 0 — INVESTIGATE

```bash
grep -n "static func build_plan" -A45 scripts/world/ore_config.gd | grep -n "pick_position\|clusters\"\].append\|cluster_seed"
grep -n "ORE_BIAS_SPREAD" scripts/world/gen/worldgen_config.gd
grep -n "func ore_bias" -A4 scripts/world/gen/biome_data.gd
grep -n "p08a_biome_roots\|p10_topsoil_pockets\|p11_ore_bands" scripts/world/gen/world_generator.gd
```
Expected: the roots and regions passes are registered **before** `topsoil_pockets` / `ore_bands` / `gems`.

---

## STEP 1 — `scripts/world/ore_config.gd`

```diff
--- a/scripts/world/ore_config.gd
+++ b/scripts/world/ore_config.gd
@@ -262,10 +262,43 @@
 			var pos := pick_position(grid, band, rng)
 			if pos.is_empty():
 				continue
+			# Task 14d: biome ore bias (data/biomes.json "ore_bias", 1.0 when the
+			# biome lists none or no biome grid exists). Below 1 the cluster is
+			# kept with that chance; above 1 extra clusters of the same size are
+			# planned close by, in the same biome. Every extra draw comes from the
+			# cluster's own rng or sub-seeds, so no other cluster moves.
+			var bnum := grid.biome_at(int(pos[0]), int(pos[1]))
+			var bias := 1.0 if bnum == C.BIOME_NONE else BiomeData.ore_bias(bnum, ore_id)
+			if bias < 1.0 and rng.randf() >= bias:
+				continue
 			plan["clusters"].append([bi, int(pos[0]), int(pos[1]), size, cluster_seed])
+			if bias > 1.0:
+				_biased_extras(grid, band, plan, bi, pos, size, cluster_seed, bias, bnum, rng)
 	return plan
 
 
+# Task 14d: the extra clusters a biome's ore_bias > 1 asks for, each within
+# C.ORE_BIAS_SPREAD of the first one, inside the same biome and the band's depth.
+static func _biased_extras(grid: WorldGrid, band: Dictionary, plan: Dictionary, bi: int, pos: Array, size: int,
+		cluster_seed: int, bias: float, bnum: int, rng: RandomNumberGenerator) -> void:
+	var extra := int(floor(bias - 1.0))
+	if rng.randf() < bias - 1.0 - float(extra):
+		extra += 1
+	var depth_min := int(band.get("depth_min", 0))
+	var depth_max := int(band.get("depth_max", 0))
+	for k in extra:
+		var er := RandomNumberGenerator.new()
+		er.seed = GEN_RNG.sub_seed(cluster_seed, 7001 + k)
+		var ex := clampi(int(pos[0]) + er.randi_range(-C.ORE_BIAS_SPREAD.x, C.ORE_BIAS_SPREAD.x), grid.min_x + 2, grid.max_x - 2)
+		var ez := clampi(int(pos[1]) + er.randi_range(-C.ORE_BIAS_SPREAD.y, C.ORE_BIAS_SPREAD.y), 5, grid.height - 2)
+		if grid.biome_at(ex, ez) != bnum:
+			continue
+		var dd := grid.layer_depth(ex, ez)
+		if dd < depth_min or dd > depth_max or ez > grid.surface_at(ex):
+			continue
+		plan["clusters"].append([bi, ex, ez, size, GEN_RNG.sub_seed(cluster_seed, 7101 + k)])
+
+
 # ---- Stamper (tile-dependent) ----
 # Apply a plan to the grid, recording stats. Deferred from build_plan so the
 # plan hash never depends on tiles (W13 / OR13).
```

(`C` is `WorldGenConfig` and `GEN_RNG` is `GenRng` in this file already; check with `grep -n "^const" scripts/world/ore_config.gd`.)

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

```bash
godot --headless --path . --import
GODOT=godot bash cline_tasks_biomes/run_tests_biomes.sh biome_probe ore_probe worldgen_probe
```
- biome_probe **B29** ("coal + iron per cell in Old Mines is ~1.8× Stoneworks (≥ 1.4)"); with everything in: **30 / 0**.
- ore_probe 28 / 1 (OR26 pre-existing): OR01 (every ore inside its band), OR03 (each ore within ±40% of its target tile count: the biases are local, the world total stays in range), OR04 (gems in their layer), OR11 (same seed → same ore layout and plan hashes), OR13 (plans tile-independent), OR29 (four ore passes < 1,500 ms) all ok.
- worldgen 34 / 0.

## COMMIT

```
Biomes 14d-16: biome ore bias hook in OreConfig.build_plan
```

## REPORT BACK

1. STEP 0 output, raw.
2. Every file created or changed, one line each.
3. Every verification command and its raw last 30 lines.
4. The probe table, baseline → now.
5. `git log -1 --format="%H %s"` and `git status --porcelain`.
6. Anything you could not do, with the exact error. If a STEP 0 check disagrees with this file, stop there and report it instead of improvising.
