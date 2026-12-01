sandbox-worldgen
Use when building or debugging procedural 2D tile world generation (Terraria-like): seeds, terrain, caves, biomes, ores, structures, liquids, chunks.

128 lines · 8,207 characters
View source
2D Sandbox World Generation
Golden rules (never break these)
Determinism. The world is a pure function of (seed, settings). Never call an unseeded random (Math.random, Random(), randf(), rand()). Derive a sub-seed per pass: passSeed = hash(worldSeed, "caves"), so adding or reordering one pass does not change the others.
Pipeline of passes. Generation is an ordered list of named passes that each do ONE job on a shared tile grid. Every pass can be toggled off, is timed, and reports progress.
Data only. Generation writes to tile arrays. It never touches rendering, scenes, nodes, or GameObjects.
See before you tune. Before writing passes, build a debug exporter that saves the world as a PNG (1 pixel = 1 tile, one color per tile type). Export after every pass while developing. Look at the image and describe it before changing numbers.
No magic numbers. Every constant (frequencies, depths, ore rarity, biome widths) goes in one WorldGenConfig object.
Data layout
Reference sizes (Terraria): small 4200x1200, medium 6400x1800, large 8400x2400. For iteration use ~1000x400 so a full gen takes under a second.
Flat struct-of-arrays, never one object per tile:
tileType: uint16[] (0 = air)
wallType: uint16[]
liquidAmount: uint8[] (0-255), liquidType: uint8[]
flags: uint8[] (bitfield: slope shape, half block, natural/placed, etc.)
index = x + y * width, y grows downward. Write inBounds(x,y), get, set helpers and use them everywhere.
Surround the world with a border of unbreakable tiles or clamp all reads, to kill edge off-by-one bugs.
Finite worlds (Terraria): generate the whole array at once, multi-pass, global passes allowed.
Infinite worlds (Starbound/Minecraft style): every function must be chunk-local: f(worldX, worldY, seed) with no global state. Structures that cross chunks are decided per region (e.g. 256x256 cells) with hash(regionX, regionY, seed) and each chunk stamps the part of the structure it contains.
Standard pass pipeline (finite world)
| # | Pass | Technique | |---|------|-----------| | 1 | Reset | Fill with air, allocate arrays | | 2 | Layer depths | Define surfaceLevel, rockLayer, cavernLayer, underworldLayer as fractions of height | | 3 | Surface heightmap | 1D fBm noise per column: surfaceY[x] = surfaceLevel + fbm(x) * amplitude. Low frequency for hills, one extra octave for detail. Add rare mountains/valleys as separate features | | 4 | Fill | Dirt from surface down to a noisy dirt/stone boundary, stone below, ash/hellstone at the bottom | | 5 | Biome layout | Decide biome columns first (1D partition of x). Enforce min/max widths. Wiggle borders with noise so they are never straight lines. Store biomeAtColumn[x] (plus underground regions if needed) | | 6 | Caves | Mix techniques (see below). Fade cave density near the surface so the ground is not Swiss cheese | | 7 | Ores & gems | TileRunner blobs, only replacing stone/dirt, frequency weighted by depth and rarity | | 8 | Structures | Prefabs with validated placement (see below) | | 9 | Liquids | Put pools on cave floors, lava deep down, then run the liquid settle simulation N iterations | | 10 | Cleanup | Remove floating single tiles, fill 1-tile holes, compute slopes on surface edges | | 11 | Walls | Background walls underground; none behind open surface sky | | 12 | Decoration | Grass on dirt exposed to air, trees with min spacing, plants, pots, chests with loot tables | | 13 | Spawn point | Flat solid surface near the center with 3+ tiles of headroom | | 14 | Validation | Automatic checks (see below) |

Noise cookbook
Use a proven library: FastNoiseLite (C#, C++, GDScript via Godot's built-in FastNoiseLite, JS, Rust, Java...) or OpenSimplex2. Do not write Perlin from scratch unless asked.

float fbm(x, y, octaves, freq, lacunarity = 2.0, gain = 0.5):
    sum = 0; amp = 1; norm = 0
    for i in 0..octaves-1:
        sum  += amp * noise(x * freq, y * freq)   // returns -1..1
        norm += amp
        freq *= lacunarity
        amp  *= gain
    return sum / norm                           // -1..1
Ridged noise 1 - abs(noise) makes long thin tunnels when thresholded (abs(noise) < 0.08 = tunnel).
Domain warp noise(x + k*noiseA(x,y), y + k*noiseB(x,y)) makes organic, twisted shapes.
Frequencies in tiles (starting points): surface hills 1/300 to 1/150, surface detail 1/40, caves 1/80 to 1/40, ore veins via TileRunner not noise.
Big shapes first, detail after. Too many octaves or high frequency = unreadable noise soup.
Cave techniques
TileRunner / worm (Terraria's workhorse) - a moving brush that carves or places a blob:

void tileRunner(x, y, strength, steps, type, rng):
    vx = rng.range(-1, 1); vy = rng.range(-1, 1)
    for s in 0..steps-1:
        r = strength * (1 - s / steps)            // shrinks over time
        for each tile (tx,ty) in circle(x, y, r * rng.range(0.8, 1.2)):
            if canReplace(tx, ty, type): set(tx, ty, type)
        x += vx; y += vy
        vx = clamp(vx + rng.range(-0.5, 0.5), -1, 1)
        vy = clamp(vy + rng.range(-0.5, 0.5), -1, 1)
Use type = air to carve caves, type = ore for ore veins, type = dirt for dirt pockets in stone.

Noise caves - 2D ridged noise threshold for tunnel networks, plain fBm threshold for big caverns. Multiply threshold by a depth factor.

Cellular automata - for natural rounded chambers inside a region: fill ~45% solid randomly, then 4-5 iterations of: tile becomes solid if 5+ of its 8 neighbors are solid, else air.

Structures / prefabs
Author prefabs as small images or data files (color = tile id) so they are easy to edit.
Placement loop: pick candidate position -> validate (solid ground under it, enough empty space, not overlapping reserved rectangles, correct biome/depth) -> stamp -> record its bounding rectangle. Retry up to N times, then log a warning instead of looping forever.
Fill chests from loot tables using the pass rng.
Randomness
Use a small seeded PRNG (PCG, xorshift128+, SplitMix64). One rng instance per pass, never shared across threads.
For position-based randomness (tile variants, infinite worlds) use a hash: hash(x, y, seed) (e.g. Squirrel3 / murmur-style bit mixing). Same input always gives the same output.
Hidden non-determinism sources: iterating hash maps/dictionaries, multithreaded passes writing the same tiles, time-based seeds, float differences between platforms.
Performance
Target: medium world in under ~15 s. Run generation on a background thread; main thread shows a progress bar with the current pass name.
No allocations per tile, no virtual/interface calls in the innermost loops.
Flood fills and region labelling are always iterative with an explicit stack/queue. Recursive flood fill WILL stack overflow on real world sizes.
Validation (write as automated checks)
Same seed twice -> identical hash of all tile arrays. (Write this test FIRST.)
Spawn point exists, standing on solid ground, with headroom.
Every required biome exists and respects min width.
Ore counts per type within expected ranges.
Liquids settled (no liquid above air after settling).
Optional: BFS reachability from spawn to key structures.
Common problems -> fixes
| Symptom | Fix | |---|---| | Straight vertical biome borders | Offset border by 1D noise of y | | Surface full of holes | Fade cave probability by depth, skip first N tiles below surface | | Everything looks random and flat | Lower frequency, fewer octaves, add large deliberate features (mountains, chasms) | | Same seed gives different worlds | Find the unseeded random / dictionary iteration / threading issue | | Structures overlap or float | Validate placement and keep reserved rectangles | | Gen is slow | Profile per pass; replace recursive fills; stop allocating in loops |

Agent workflow
Build tile arrays + PNG export + determinism test.
Add ONE pass, export the PNG, inspect, tune config values.
Commit when the pass looks right, then move to the next.
Never rewrite a working pass while adding a new one.
