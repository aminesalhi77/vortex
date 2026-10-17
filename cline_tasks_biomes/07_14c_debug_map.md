# Task 14c-07 — The biome debug map (`tools/biome_map.gd`)

**This is an instruction to act, not a question. Do it now; do not wait for "go".**
**Phase 1 of 14c.** **Needs:** 09, 04, 01, 06.
**One Cline chat.**

---

## CONTEXT

Worldgen skill rule: **see before you tune.** This tool generates one world and writes the biome grid as a picture, the same kind of picture the design's prototype produced (`14_world_vael_medium.png`, `14_world_vael_top.png`, `14_world_12345_small.png`, made by `cline_tasks/art_tools/proto/biome_layout_proto.py`).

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

**The prototype script and its three PNGs are not in this snapshot** (no `cline_tasks/art_tools/` at all). So "matches the prototype" is checked against the prototype's **rules**, which `biome_probe` B5–B8 and B18 assert on every run, and by eye against the design's description; the exact widths cannot match because the prototype used Python's RNG, not `GenRng`. If you still have the prototype PNGs, put them next to the new maps and compare: order of biomes, Frostreach/Mirefen on opposite sides, Verdant fillers, oceans, roots under their parents (after 14d), staggered upper/lower regions, gold set pieces, violet rifts.

### Output (`res://.test_logs/`, already git-ignored per `cline_tasks/PROMPTS.md`)
| File | What |
|---|---|
| `biomes_<seed>_<size>.png` | Whole world, **1 px = one 4 × 4 biome cell** (Medium 3,250 × 1,000). Colours = biomes.json `map_color`; unpainted cells show their layer in grey; cave air darkened so caves read through; water tinted blue; a yellow post at spawn |
| `biomes_<seed>_<size>_top.png` | The top 1,300 tiles (Z 2,700–4,000) at the same scale (the design's "top" view) |
| `tiles_<seed>_<size>_top.png` | with `--tiles`: the real tiles of that band, 1 px = 4 tiles (`WorldgenDebug.render`) |

It also prints the surface span list and every biome pass's time. The walls pass is switched off in this tool (it changes no biome and is 44 s of a Medium world on a 2-core machine).

The 14i world-creation preview (`WorldgenDebug.preview`) is unchanged: it draws tiles, which now carry the biome blocks. `map_color` is available to it through `BiomeData.map_color(num)` if a later task wants a biome overlay.

---

## STEP 0 — INVESTIGATE

```bash
ls tools/
grep -n "static func render\|static func export_png" scripts/world/gen/worldgen_debug.gd
grep -n "test_logs" .gitignore cline_tasks/PROMPTS.md 2>/dev/null | head -3
```

---

## STEP 1 — Create `tools/biome_map.gd`

```gdscript
extends SceneTree

# Biome debug map (task 14c, "see before you tune").
#
#	godot --headless -s res://tools/biome_map.gd -- --seed vael --size medium
#	godot --headless -s res://tools/biome_map.gd -- --seed 12345 --size small --tiles
#
# Writes into .test_logs/ (res://.test_logs, git-ignored):
#	biomes_<seed>_<size>.png       whole world, 1 px = one 4 x 4 biome cell,
#	                               colours from biomes.json map_color; unpainted
#	                               cells show their layer in grey; cave air is
#	                               darkened so the caves read through the biomes;
#	                               a yellow post marks spawn
#	biomes_<seed>_<size>_top.png   the top 1,300 tiles (Z 2,700-4,000), same scale
#	tiles_<seed>_<size>_top.png    (--tiles) the real tiles of that band, 1 px = 4 tiles
# and prints the surface span list and the time of every biome pass.
#
# The walls pass (p41) is switched off here: it does not change any biome and
# is most of the generation time on big worlds.

const OUT_DIR := "res://.test_logs"
const TOP_Z := 2700
const LAYER_GREY := [
	Color8(150, 190, 235), Color8(96, 80, 64), Color8(84, 84, 92), Color8(52, 56, 92),
	Color8(48, 64, 48), Color8(92, 48, 40), Color8(40, 24, 64),
]
const SPAWN_MARK := Color8(255, 214, 64)


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var seed_text := "vael"
	var size := "medium"
	var tiles := false
	var i := 0
	while i < args.size():
		match args[i]:
			"--seed":
				seed_text = args[i + 1]
				i += 1
			"--size":
				size = args[i + 1]
				i += 1
			"--tiles":
				tiles = true
		i += 1
	var gen := WorldGenerator.new()
	gen.disabled = {"walls": true}
	var grid := gen.generate(GenRng.seed_from_text(seed_text), size)
	print("[BiomeMap] %s %s: %d ms" % [seed_text, size, grid.gen_ms])
	for p: String in grid.pass_order:
		if p.begins_with("biome") or p in ["heightmap", "sky_islands", "underground_regions", "layer_pockets", "set_pieces", "hum_rifts"]:
			print("[BiomeMap]   %-22s %5d ms" % [p, int(grid.pass_times_ms.get(p, 0))])
	var parts: Array[String] = []
	for s: Array in grid.plans.get("biome_layout", {}).get("spans", []):
		parts.append("%s %d" % [BiomeData.id_of(int(s[0])), int(s[2]) - int(s[1]) + 1])
	print("[BiomeMap] surface: %s" % " · ".join(parts))

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var tag := "%s_%s" % [seed_text, size]
	var img := render(grid)
	var path := OUT_DIR.path_join("biomes_%s.png" % tag)
	img.save_png(path)
	print("[BiomeMap] wrote %s (%d x %d)" % [ProjectSettings.globalize_path(path), img.get_width(), img.get_height()])
	var top_rows := (grid.height - TOP_Z) / WorldGenConfig.BIOME_CELL
	var top := img.get_region(Rect2i(0, 0, img.get_width(), top_rows))
	var tpath := OUT_DIR.path_join("biomes_%s_top.png" % tag)
	top.save_png(tpath)
	print("[BiomeMap] wrote %s" % ProjectSettings.globalize_path(tpath))
	if tiles:
		var t := WorldgenDebug.render(grid, WorldGenConfig.BIOME_CELL, true)
		var tt := t.get_region(Rect2i(0, 0, t.get_width(), top_rows))
		var p2 := OUT_DIR.path_join("tiles_%s_top.png" % tag)
		tt.save_png(p2)
		print("[BiomeMap] wrote %s" % ProjectSettings.globalize_path(p2))
	quit(0)


# 1 px per biome cell. Row 0 is the top of the sky.
static func render(grid: WorldGrid) -> Image:
	var cell := WorldGenConfig.BIOME_CELL
	var w := grid.cell_w
	var h := grid.cell_h
	var lut := PackedByteArray()
	lut.resize(256 * 3)
	for n in 256:
		var c: Color = BiomeData.map_color(n) if not BiomeData.by_num(n).is_empty() else Color(1, 0, 1)
		lut[n * 3] = c.r8
		lut[n * 3 + 1] = c.g8
		lut[n * 3 + 2] = c.b8
	var rgb := PackedByteArray()
	rgb.resize(w * h * 3)
	for ccx in w:
		var cx := mini(ccx * cell + cell / 2, grid.width - 1)
		var x := cx - grid.half_width
		var base := cx * grid.height
		for ccz in h:
			var z := mini(ccz * cell + cell / 2, grid.height - 1)
			var py := h - 1 - ccz
			var o := (py * w + ccx) * 3
			var num := 255
			if not grid.biome_cells.is_empty():
				num = grid.biome_cells[ccx * grid.cell_h + ccz]
			var c := Color8(lut[num * 3], lut[num * 3 + 1], lut[num * 3 + 2])
			if num == WorldGenConfig.BIOME_NONE:
				c = LAYER_GREY[grid.layer_at(x, z)]
			# Cave air under the ground reads through as a darker shade.
			if grid.tiles[base + z] == 0 and z <= grid.surface[cx]:
				c = c.darkened(0.55)
			elif grid.tiles[base + z] - 1 == Constants.T_WATER:
				c = c.lerp(Color8(40, 90, 200), 0.6)
			rgb[o] = c.r8
			rgb[o + 1] = c.g8
			rgb[o + 2] = c.b8
	var img := Image.create_from_data(w, h, false, Image.FORMAT_RGB8, rgb)
	var sx := grid.half_width / cell
	var sy := h - 1 - grid.surface[grid.half_width] / cell
	for dy in range(1, 8):
		for dx in range(-1, 2):
			if sx + dx >= 0 and sx + dx < w and sy - dy >= 0:
				img.set_pixel(sx + dx, sy - dy, SPAWN_MARK)
	return img
```

`render()` is `static`, so `tests/biome_probe.gd` (task 08) can preload this script and call it.

## STEP 2 — Run it

```bash
godot --headless --path . --import
godot --headless -s res://tools/biome_map.gd -- --seed vael --size medium --tiles
godot --headless -s res://tools/biome_map.gd -- --seed 12345 --size small
```
Measured (2-core VM, whole pack in): `[BiomeMap] vael medium: ~7,000 ms` without walls, then one line per biome pass, the span list, and three `wrote …` lines. Open the PNGs and look.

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

- The three files exist; `biomes_vael_medium.png` is 3,250 × 1,000.
- biome_probe **B20** ok at the phase-1 check (task 08).
- Phase 1 eyes-on: surface stripe of biome colours, oceans at both edges, a spawn post in a Verdant stretch, grey layers below (until 14d).

## COMMIT

```
Biomes 14c-07: tools/biome_map.gd debug map
```

## REPORT BACK

1. STEP 0 output, raw.
2. Every file created or changed, one line each.
3. Every verification command and its raw last 30 lines.
4. The probe table, baseline → now.
5. `git log -1 --format="%H %s"` and `git status --porcelain`.
6. Anything you could not do, with the exact error. If a STEP 0 check disagrees with this file, stop there and report it instead of improvising.
