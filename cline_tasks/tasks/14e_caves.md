# Task 14e — World gen, part 3: caves (tunnels, canals, ravines, rooms, boss arenas, Wells, entrances)

**This is an instruction to act, not a question. Do it now; do not wait for "go".**
Tasks 14a and 14i must already be applied. Read `cline_tasks/WORLDGEN_PIPELINE.md` sections 1, 1.1 and 1.2.

## What the user wants
Caves like Terraria's, but better:
- **Small caves:** little pockets everywhere underground.
- **Tunnels:** long winding tunnels that branch into networks, narrow near the top and wider deeper down. Some regions are full of caves, others are quieter solid rock.
- **Canals:** long, mostly flat tunnels (300–1,500 wide) for travelling sideways. Some are tagged as underground rivers or lava rivers (filled with water/lava in task 14f).
- **Ravines:** rare deep cracks from the surface, 300–900 down, so you can see several layers at once.
- **Large caves, one kind per layer:** Stonebeds chambers, Crystal geodes, huge Fungal caverns, very long Ash halls, The Mouth's voids.
- **Cave entrances** from the grass, about one every 400 tiles, never near spawn; shallow surface tunnels and arches.
- **11 boss arenas** at their depths, including The Mouth's final chamber right under spawn and the Forgotten King's sealed secret room.
- **The nine Wells of Vael:** shafts from ruined well-stone rings on the surface down to the floor of the Stonebeds.

## Everything is already written and tested
Files are in `cline_tasks/files/step14e/` (built and run with Godot 4.7.2 on the Oct 2 snapshot + 14a + 14i: ALL GREEN). `14e_changes.patch` is the same change as a diff.

## Steps
1. **Copy** every file from `cline_tasks/files/step14e/` into the project root, keeping paths (this includes `cline_tasks/tools/run_tests.sh`). Do not copy the `.patch`.
2. `godot --headless --path . --import`
3. `GODOT=<your godot> bash cline_tasks/tools/run_tests.sh` → **ALL GREEN**: **cave_probe 125**, **worldgen_probe 28**, gameplay_probe 28, ui_probe 26, tiles_probe 7, weapons_probe 13, perf_walk PERF PASS, boot clean.
4. **Look at it** (report numbers):
   - `godot --headless -s res://tests/worldgen_map.gd -- --seed vael --size small` and open `vael_small.png`. Cave air is tinted by cave system: tunnels near-black, pockets brown-grey, chambers/geodes/arenas plum, caverns/halls/voids dark blue.
   - On the World Creation screen the map preview now shows the caves.
   - In the game: walk ~200 tiles from spawn to find a cave entrance; find a Well (glowing purple well-stone posts on the surface) and drop down its shaft.
   - Boot log: `world ready in …` for Medium. Measured here on a 2-core VM: 4.3–5.8 s. Through the creation screen it is ~0 ms (the preview already made it).

## How it works
- **Plan, then carve.** Pass 13 `cave_plan` decides every feature from the seed and the frame (surface, layer lines) only, never from tiles, and stores it in `grid.plans["cave_plan"]`. The stamper passes carve it. Each feature has its own sub-seed, so changing a count never moves other features (W29e checks the plan does not change when stampers are switched off).
- **`scripts/world/gen/cave_carver.gd` (`CaveCarver`)** does all carving: `span()` (one column, written 8 bytes at a time), `disc()`, `worm()` (Terraria's TileRunner: wandering, radius following the layer, branching), `room()` (one span per column, jagged rim, `superness` for long flat halls), `fill()` (solid rock back in: sealed rooms, arena floors). Every carve keeps `CAVE_COVER_MIN` (8) tiles of rock under the surface except entrances, breaching surface tunnels, ravines and wells, and never enters the spawn safe zone (60 columns either side of spawn, 40 deep).
- **Cave category** of every opened cell goes in `grid.meta`, so `WorldData.cave_size_at()` answers again: pockets = POCKET, tunnels/canals/ravines/entrances/wells = TUNNEL, chambers/geodes/arenas = CHAMBER, Fungal caverns/Ash halls/voids = CAVERN. Boss arenas also carry `META_ROOM`.
- **Threads.** Worms and small holes are walked first (one thread), then carved in 32 vertical strips on `WorkerThreadPool`. Each strip is copied out, carved privately and joined back, so there are no shared writes. W29f proves threaded and single-threaded give the same world. `WorldGenConfig.CAVE_THREADS` / `CaveCarver.threads_enabled` turn it off.
- **Numbers** live in `WorldGenConfig` (cave section): worm area/length/branching, density field, radius per layer, rooms per layer, canals, ravines, boss arenas, wells, entrances, surface tunnels, `CAVE_VOLUME` bands per layer.

## Passes added (pipeline order)
| Pass | Name | Does |
|---|---|---|
| 13 | `cave_plan` | Plans everything below |
| 14 | `small_holes` | Pockets r 1–2.6 everywhere below 20 deep |
| 15 | `topsoil_caves` | Shorter worms in the first 120 tiles |
| 16 | `rock_caves` | The main network: long branching worms, density-thinned |
| 16a | `canals` | Long flat tunnels; `river` / `lava` tags for 14f |
| 16b | `ravines` | Deep cracks from the surface |
| 17 | `big_rooms` | Chambers, geodes, Fungal caverns, Ash halls, voids → `grid.rooms` |
| 18 | `boss_rooms` | 11 arenas on solid floors; secret room sealed in crystal rock; Mouth's Keeper hall with a pit for its bridge; The Mouth on well_stone |
| 19 | `wells` | 9 shafts with well_stone rings and posts, bottom chamber |
| 20 | `entrances` | Winding worms from the grass down 60–180 |
| 09 | `surface_tunnels` | Shallow tunnels; a quarter break through as arches (runs after the plan) |

## Tests changed
- `worldgen_probe`: W23 volume per layer, W24 entrances, W25 categories, W26 chamber, W27 room sizes, W28 arenas, W29 Mouth + sealed room, W29a canals, W29b ravines, W29c wells, W29d safe zone, W29e plan independence, W29f threads.
- `cave_probe`: "every cave air tile reports a cave category" (125 checks).

## Do NOT change
- Pass names (they are seeds). If you change a cave number on purpose, bump `WorldGenConfig.GEN_VERSION`.
- Never read `grid.tiles` in `cave_plan`.
- Never call `CaveCarver.disc()`/`span()` from more than one thread on the shared grid; use `CaveCarver.carve_discs()` / `worms()`, which give each thread its own copy.

## If something fails
- W23 out of band after a tuning change: adjust the cave numbers, not `CAVE_VOLUME`, unless the new look is what the user wants.
- W29f fails: something in a threaded path reads or writes the shared grid. Carve only through `CaveCarver._carve_strip`.
- Deep caves look almost black in game: expected. That's the existing depth lighting; light sources arrive with decoration (14g).

## Done when
ALL GREEN with the numbers above, and the map shows tunnels, canals, ravines, rooms and wells.
