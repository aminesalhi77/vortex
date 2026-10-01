tile-rendering-lighting
Use when rendering large 2D tile worlds: chunks, batching, atlases, autotiling, layers, parallax, pixel-perfect camera, and Terraria-style tile lighting.

138 lines · 7,650 characters
View source
Rendering 2D Tile Worlds + Lighting
Golden rules
Never draw the whole world. Only tiles inside the camera rectangle plus a 1-2 tile margin.
Batch. One texture atlas, a sprite batch or cached chunk meshes. Never one draw call / one node / one GameObject per tile.
Rendering only reads world data. Changes arrive through dirty flags set by World.SetTile.
Compute once, not every frame. Autotile frames and chunk meshes are recomputed only when something changed.
Pixel art: point/nearest filtering, integer zoom, camera snapped to whole pixels.
Coordinates
Typical tile size 16 px (Terraria uses 16). Chunk size 32 or 64 tiles (power of two).
tile = floor(pixel / TILE), chunk = floor(tile / CHUNK), local = tile - chunk * CHUNK.
WARNING: integer division truncates toward zero in C#, C++, Java, JS |0: -1 / 32 == 0. Use Math.floor, or arithmetic shift tile >> 5 for power-of-two chunks. This breaks every infinite world with negative coordinates.
Keep ONE convention (y-down recommended) and write worldToTile, tileToWorld, screenToWorld helpers. Never inline the math.
Choosing a rendering strategy
| Strategy | When | Notes | |---|---|---| | Engine tilemap (Godot TileMapLayer, Unity Tilemap) | Fast start, medium worlds | Stream: only fill cells for chunks near the camera, clear far chunks. Avoid setting millions of cells at load | | Immediate sprite batch | MonoGame/FNA, raylib, LÖVE, custom | Loop visible tiles, draw from atlas each frame. ~8k tiles per layer at 1080p is fine | | Cached chunk meshes | Big screens, zoom out, many layers | Build one vertex buffer per chunk; rebuild only dirty chunks, max N rebuilds per frame | | Chunk render-to-texture | Canvas/JS, simple engines | Pre-render each chunk to an offscreen texture, redraw on change |

Texture atlas
All tiles in one atlas (or a few), each tile type has a frame sheet of autotile variants.
Extrude/pad each frame by 1-2 px (duplicate edge pixels). Fixes the thin lines/seams between tiles.
Seams can also come from sub-pixel camera positions -> snap camera (see Camera).
Autotiling
4-bit (cardinal, 16 variants):

mask = 0
if connects(x, y-1) mask |= 1   // N
if connects(x+1, y) mask |= 2   // E
if connects(x, y+1) mask |= 4   // S
if connects(x-1, y) mask |= 8   // W
frame = LUT16[mask]
8-bit blob (47 variants): add diagonal bits (NE=16, SE=32, SW=64, NW=128) but a diagonal only counts if BOTH adjacent cardinals are set. Precompute a 256 -> 47 lookup table once.

connects() is a merge rule, not just same type: e.g. dirt connects with grass and stone for blending.
Store the frame index per tile (uint8). When a tile changes, recompute it and its 8 neighbors.
Random visual variants: choose with hash(x, y) % variantCount, never with rng, so tiles do not flicker/change on reload.
Draw order (back to front)
Sky gradient (tinted by time of day)
Parallax background layers (scroll factor 0.1-0.5, repeat horizontally)
Walls (background tiles), slightly darkened
Background furniture / tile entities
Solid tiles
Dropped items, NPCs, enemies, player, projectiles
Liquids (semi-transparent)
Foreground particles / effects
Lighting overlay (multiply)
UI on a separate screen-space camera (never lit, never zoomed)
Lighting (Terraria-style tile light)
Light is a grid of RGB values, one per tile, computed for the visible area plus a margin (~ max light radius, e.g. 20-30 tiles) so off-screen torches still light the screen.

Sources:

Sunlight: for each column, from the top down, every tile with sky exposure (no solid tile and no wall above) gets sunColor * dayStrength.
Emissive tiles (torches, lava, glowing mushrooms) with a color per tile type.
Dynamic lights (player held torch, projectiles).
Propagation (flood fill with decay):

clear light buffer; push every source into queue
while queue not empty:
    t = queue.pop()
    for n in 4 neighbors of t (inside buffer):
        decay = isSolid(n) ? SOLID_DECAY : AIR_DECAY    // e.g. 0.56 and 0.91
        cand  = light[t] * decay                         // per channel
        if cand.r > light[n].r + EPS or cand.g > ... or cand.b > ...:
            light[n] = max(light[n], cand)               // per channel
            queue.push(n)
Faster alternative: directional sweeps (left->right, right->left, top->bottom, bottom->top, repeated twice) applying light[i] = max(light[i], light[prev] * decay). Cache friendly and easy to thread.

Performance: reuse one fixed-size buffer (no per-frame allocation); compute on a worker thread or every 2-3 frames; only rerun when the camera moves a tile, a tile changes, or a light moves.

Displaying light:

Best/cheap: upload the grid as a tiny texture (1 texel = 1 tile), draw it stretched over the world with linear filtering and multiply blend -> smooth light for almost no cost.
Alternative: vertex colors per tile corner (average of the 4 touching tiles).
Do NOT create one engine Light2D/PointLight per torch; it does not scale to hundreds of torches.
Camera
Smooth follow, framerate independent: pos += (target - pos) * (1 - exp(-followSpeed * dt)).
Clamp to world bounds.
Pixel perfect: render the world into a low-res target (e.g. 640x360 or 480x270), then scale up by an integer factor; or round camera position to 1 / zoom pixel before drawing.
Zoom in integer steps for pixel art.
Liquids
Draw each liquid tile as a quad with height amount / 255 * TILE, anchored to the tile bottom.
Draw a surface highlight only when the tile above has no liquid. Animate with a scrolling texture or shader offset.
Debug overlay (build it early, toggle with F3)
FPS and frame ms, draw call count, visible tile count, lighting ms, chunk borders, tile coordinate + type + light value under the mouse, collision boxes, dirty chunks highlighted.

Budgets & common problems
60 FPS = 16.6 ms per frame. Aim for tiles + lighting under ~4 ms.
| Symptom | Cause -> Fix | |---|---| | Thin lines between tiles | Atlas bleeding -> extrude frames; sub-pixel camera -> snap | | Slow when zooming out | Draw calls scale with visible tiles -> chunk meshes / render-to-texture | | Stutter every few seconds | Allocations in draw loop -> reuse buffers, no LINQ/closures/new arrays per frame | | Lighting pops when moving | Margin too small or light updated too rarely | | Autotile wrong after mining | Neighbors not re-evaluated -> recompute 3x3 around change | | Flickering sprites | Equal sort depth -> explicit layer order |

Engine notes
Godot 4: TileMapLayer + streaming by chunk, or draw chunks yourself with RenderingServer/MultiMesh for huge worlds. Use a light texture + shader, not a Light2D per torch. Set texture filter to Nearest.
Unity: Tilemap with chunk streaming, or a custom Mesh per chunk. Pixel Perfect Camera component. Light texture shader instead of many Light2D.
MonoGame/FNA: SpriteBatch.Begin(SpriteSortMode.Deferred, BlendState.AlphaBlend, SamplerState.PointClamp, ...), one atlas, render targets for low-res + lightmap.
JS Canvas: imageSmoothingEnabled = false, pre-render chunks to OffscreenCanvas; switch to WebGL (e.g. PixiJS) if it gets slow.
Agent workflow
Get a static world drawing with culling + atlas first. Check the debug overlay numbers.
Add autotiling with dirty neighbor updates.
Add lighting as a separate system with its own timing in the overlay.
Always test: mining a tile, placing a tile, moving fast, zooming out, going deep underground.
