# Kilo Plan — World Generation & Rendering Architectural Comparison

**Repo:** /home/cheester/Projects/vortex
**Mode:** PLAN MODE (analysis only; no source edits)

---

## Current State — What You Have

### World Generation (`scripts/world/`)

**Data layout**
- `WorldGrid` (gen/world_grid.gd): column-major flat arrays. `tiles` is one `PackedByteArray` (1 byte per cell, tile id + 1 encoding, 0 = air). Index = `(x + half_width) * height + z`, so each column is one contiguous run. `meta`, `walls`, `surface`, `biome`, `rock_line`, `layer_lines` are parallel arrays.
- `WorldData` (world_data.gd): wraps `WorldGrid` + sparse player edit overlay (`edits: Dictionary<Vector3i, int>`). `get_tile()` checks `edits` first, then falls back to the grid array. Depth fixed at `WORLD_DEPTH = 4000` for every size; only width scales (small=9000, massive=24000 columns).
- Deterministic: same seed + size + `GEN_VERSION` → same world, always.

**Generation pipeline** (`world_generator.gd`)
- 42 ordered passes (`PASS_SCRIPTS`), each writes only to `WorldGrid` — never touches scenes/nodes/rendering.
- Passes grouped: terrain → surface biomes → ores → caves → structures → rails → finalize → walls.
- Background generation on a worker thread (`cancel_requested`, `passes_done`, `progress` signal).
- Progress bar weighted per pass (`PASS_WEIGHTS` sums to 100).
- Cave-first ordering: ores placed before caves so worms cut through veins (Terraria order).

**Save/load model**
- `user://saves/<folder>/world.json` — metadata, player, inventory, renown, object_state, chest_contents.
- `user://saves/<folder>/edits.bin` — binary tile deltas ("VXED" header + 12-byte records: int32 x,y,int16 z,int16 tile_id).
- World is regenerated from seed on load; only player edits are persisted. Small saves, correct Terraria-like model.

### World Rendering (`scripts/world/world_renderer.gd`)

**Block-based mesh renderer**
- `BLOCK = 16` tiles per block edge. Each block is one `ArrayMesh` (PRIMITIVE_TRIANGLES). Built once, kept until a tile inside changes.
- One-tile ring (`RING = 1`) around each block so autotile neighbor reads cross block borders.
- Blocks stream in as they scroll into view within a per-frame budget (`PREBUILD_BUDGET_MS = 3.0` ms). Evicted at `EVICT_MARGIN = 4` blocks outside screen.
- `_fill_block_tiles()` reads `world.get_tile()` once per block into `PackedInt32Array` buffer; world generator runs once per block, not once per rebuild.
- `_mark_interior()` skips the 8-neighbor + memo lookup for uniform cells (most of the world).
- `_rebuild_around()` rebuilds edited block + 8 neighbors synchronously on edit; dictionary assignment is atomic so old mesh stays until new lands.

**Lighting**
- Per-tile RGB light grid (`PackedFloat32Array`), amortized across `LIGHT_CHUNKS = 10` frames: SCAN → SEED → FORWARD → BACKWARD → FORWARD2 → BACKWARD2.
- AIR_FALLOFF = 0.91, SOLID_FALLOFF = 0.40. LIGHT_MIN = 0.0 (fades to zero at radius edge).
- Uploaded as RGB8 `ImageTexture`, nearest filtered. Fragment shader samples it per tile.
- Player falloff done in shader (`smoothstep`), light grid sampled as max with player light.
- Underground cull band via `band_top`/`band_bottom` shader uniforms (no geometry change when player moves).

**Draw**
- `_draw()`: walls first (backdrop), then blocks, then furniture overlay via `draw_texture_rect()`.
- Throttled to 20 Hz redraw.
- No `z_index` — painter's order is call order.
- Background backdrop owned by `SkyLayer`, not here.

**Mismatch: two spatial systems**
- `ChunkManager` uses 64×64 column chunks spanning full Z (for layer/decor caching).
- `WorldRenderer` uses 16×16 tile blocks spanning full Z (for mesh building).
- Both track "loaded around player" but are independent; `WorldRenderer` does not use `ChunkManager`'s loaded set for culling — it computes its own screen tile rect.

---

## Target State — What "Best" Looks Like

For a Terraria-like 2D side-scroller with caves, ores, structures, and player digging, the industry-standard architecture is:

| Concern | Best practice | Your current | Gap |
|---------|--------------|--------------|-----|
| World size | Potentially infinite, generated in chunks as player approaches | Finite 9000–24000 columns, all generated upfront | Finite world; generate-on-demand would scale better |
| Depth scaling | Depth scales with world size (bigger world = deeper) | Fixed 4000 depth for all sizes | Larger worlds feel shallow |
| Generation threading | Fully async chunk generation, main thread never blocks | Background thread for full world, but still one big generate | Per-chunk async would feel smoother |
| Save model | Seed + sparse edit deltas | Already correct (world.json + edits.bin) | — |
| Rendering | Texture atlas + instanced/batch rendering | Atlas + per-block ArrayMesh | — |
| Lighting | Signed distance field or multi-pass blur for smooth falloff | Propagation sweep + nearest-filtered texture | Nearest filtering causes blocky light (you fixed this) |
| LOD | Distant chunks lower detail / culled | All blocks full detail | No LOD |
| Edit invalidation | Per-chunk dirty flags | Dictionary watermark polling (`_edits_seen`) | Works but dictionary polling is O(edits) per frame |
| Spatial partition | Single chunk system shared by gen + render | Two systems (ChunkManager 64×64, WorldRenderer 16×16) | Redundant, can desync |

### Specific architectural recommendations

**1. Unify the spatial partition**
`ChunkManager` (64×64 columns) and `WorldRenderer` (16×16 blocks) both partition the same world for the same purpose (culling around player). Either make `WorldRenderer` consume `ChunkManager`'s loaded set, or fold `WorldRenderer`'s blocks into `ChunkManager` chunks. Having two independent "what's near the player" systems is a source of bugs.

**2. Per-chunk async generation instead of one big generate**
Currently `WorldGenerator.generate()` runs all 42 passes synchronously on a worker thread for the entire world (up to 24000×4000). A "best" system generates chunks on demand as the player approaches, so starting a world is near-instant and memory scales with explored area, not world size. This is a large change; mark as future work.

**3. Smooth lighting (already addressed)**
Your fix to `filter_nearest` → linear and `smoothstep()` falloff in `_shade_for()` directly addresses the "squared shadows" complaint. Verify: torch light at night, lava pools, cave boundaries.

**4. Dirty-chunk invalidation instead of dictionary-size polling**
`_poll_edits()` compares `world.edits.size()` to `_edits_seen` every frame and rebuilds all new edits. A "best" system has per-chunk dirty flags so only edited chunks rebuild. Your current approach is fine for light edit loads but O(edits) per frame when many edits accumulate.

**5. No LOD / occlusion culling for underground**
Underground caves are drawn at full detail even when far from player. A "best" system culls distant cave blocks or renders them at lower detail. Mark as future work.

---

## Validation Plan

- Start a world, walk to edge: confirm world ends at boundary (finite world behavior).
- Dig/place tiles: confirm only the edited block + neighbors rebuild (no hitch).
- Place torch/lava at night: confirm smooth light falloff, no squared bands.
- Save world, quit, reload: confirm edits + chest contents persist.
- Open debug overlay: confirm block build times stay within `PREBUILD_BUDGET_MS`.

---

## Open Questions (for implementation agent)

1. **Infinite vs. finite world:** Keep the finite 9000–24000 column model, or move to chunk-on-demand generation? (Recommendation: keep finite for now; infinite is a large architectural change.)
2. **Single spatial partition:** Merge `ChunkManager` and `WorldRenderer` block systems, or keep them separate? (Recommendation: unify — have `WorldRenderer` cull via `ChunkManager.loaded`.)
3. **Depth scaling:** Should larger world sizes also get deeper worlds (depth > 4000)? (Recommendation: keep depth fixed; deeper worlds need more generation passes and memory.)
4. **Dirty-chunk invalidation:** Replace `_edits_seen` watermark polling with per-chunk dirty flags? (Recommendation: do this if edit-heavy play shows hitches; otherwise leave as-is.)
