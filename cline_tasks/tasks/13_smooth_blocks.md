# Task 13 — Smooth blocks: touching blocks draw as one shape

**This is an instruction to act, not a question. Do it now; do not wait for "go".**
Tasks 01, 02, 02b and 02c must already be applied. Doing task 09 or the combat pack (10A–12) first is fine. Step 3 covers that case.

## What the user wants (read this before anything else)
When two blocks touch, they must look like **one piece**: no square edges, no stair steps, no line between them.
- Example: a block at (0, 0, 1) and the block next to it at (1, 0, 1) must look like one rounded bar, not two squares.

**Open `cline_tasks/smooth_blocks/targets/` and look at every picture.** The right half of each is the exact goal:
- `demo_1.png`: the user's example, two blocks side by side.
- `demo_2.png`: a floating platform and a 2×2.
- `demo_3.png`: grass stairs become a smooth slope.
- `demo_4.png`: dirt meeting stone, plus a rounded cave.
- `demo_5.png`: snow on a dirt slope.
- `world_spawn.png`: the real world at spawn.
- `ingame_terrain_close.png`, `ingame_cave.png`: screenshots of the game itself with this patch applied.

**Do NOT change:**
- the block art,
- the 16×16 grid,
- tile ids,
- collision and physics,
- mining, placing or saving,
- world generation.

Every block is still a full square for gameplay. **Only the drawing changes.**

## The 5 rules (already implemented in the patch)
| # | Situation | What is drawn |
|---|---|---|
| 1 | Same block touching | No line between them |
| 2 | A block corner with open space on both sides | The corner is rounded (radius 8 px) |
| 3 | An open cell with blocks on two sides of one corner (the inside of a step) | That corner of the open cell is filled with a curve of the block below/above it, so steps become slopes |
| 4 | Two different natural blocks touching (dirt/stone, stone/ore, stone/moss stone…) | The softer block reaches 1–4 px into the other along a ragged line. A corner surrounded by the other block is rounded off. Built blocks (bricks, planks, glass) keep crisp joints. |
| 5 | A shape's edge against open space | 1 px outline along the curve, lit rim on top, shaded rim below; grass keeps its green cap along curves |

The definition, in code, is `cline_tasks/smooth_blocks/smooth_ref.py`.

## How it works (so you can fix it later without guessing)
- **Piece sheets.** Every catalog block has a baked **piece sheet**, `assets/tiles/smooth/<block>_pieces.png` (256×240). It holds:
  - 8×8 quarter pieces in 7 states: FULL, V, VF, H, HF, HV, CUT;
  - 8×8 fill pieces (plain and fillet);
  - 16×16 ragged strip pieces.

  The layout is documented in `cline_tasks/smooth_blocks/pieces/layout.json` and `SmoothRules.quarter_rect()` / `fill_rect()` / `strip_rect()`.
- **Atlas.** `WorldRenderer._build_atlas()` adds the sheets below the existing atlas cells (the atlas becomes 2048×1728).
- **Choosing pieces.** `WorldRenderer._push_tile()` reads the cell's 3×3 neighbourhood and asks `SmoothRules.decide()` which pieces to draw:
  - a cell whose 8 neighbours are all the same tile takes the old one-quad path (most cells);
  - an edge block is drawn as 4 quarter quads, then fills, then strips;
  - an open cell (air, water, lava, a torch cell) draws its own content as before, then any fillets.
- **Memo.** Decisions are cached per 3×3 pattern (`_smooth_memo`). The ragged profile of each strip is rehashed from the cell position.
- **Block ids.** `SmoothRules` works on catalog block ids (`"dirt"`, `"stone"`…). `block_id_for_tile()` turns a `Constants.T_*` number into one.
- **Switching off.** Set `WorldRenderer.SMOOTH_BLOCKS := false` and everything draws exactly as before.

## What the patch changes
- `scripts/world/world_renderer.gd`. All other code is untouched.
  - New constants and vars: `SMOOTH_BLOCKS`, `PIECE_DIR`, `PIECE_SHEET`, `PIECE_SHEETS_PER_ROW`, `_piece_origin`, `_smooth_memo`.
  - `_build_atlas()`: makes room for the piece sheets and blits them.
  - New `_load_piece_sheets()` and `_piece_uv()`.
  - `_push_tile()` is split into `_push_plain()` (the old body) and `_push_smooth()`, plus a new `_quarter_rect()`.
  - In `_push_plain()`, a block that has a piece sheet always takes mask 15, the unframed art.
- New `scripts/world/smooth_rules.gd` (`class_name SmoothRules`): all decisions, no drawing.
- New `data/smooth_rules.json`: open/soft/turf sets, creep priorities, families, the T_* → block id table.
- New `data/smooth_cases.json`: 4,975 cells with the expected decision. These come from the 5 demos and the real world at spawn.
- New `assets/tiles/smooth/*.png`: 121 piece sheets.
- New `tests/smooth_probe.gd`. It checks every case cell against the Python reference and checks that every catalog block has a sheet.

Tested on the project as zipped on 2026-10-02, with Godot 4.7.2. Results with the patch:
- `smooth_probe` 4,981/4,981;
- `cave_probe` 161/161, `gameplay_probe` 27/27, `tiles_probe` 7/7, `ui_probe` 26/26;
- `perf_walk` PASS: average frame unchanged (6.9 ms), p99 about 2–3 ms higher while new areas build;
- booting `main.tscn` for 400 frames: 0 SCRIPT ERROR.

## Steps
1. `git apply --check cline_tasks/patches/13_smooth_blocks.patch`
2. If OK: `git apply cline_tasks/patches/13_smooth_blocks.patch`, then go to step 4.
3. If the check FAILS, `world_renderer.gd` has changed since the patch was made (for example by task 09 Part B or the combat pack). Do this instead:
   1. Copy everything under `cline_tasks/files/step13/` into the project, **except** `REFERENCE_world_renderer.gd`.
   2. Port the renderer change by hand. `files/step13/REFERENCE_world_renderer.gd` is the zipped project's renderer with this task applied. Diff it against the original to see the changes (it is the same change as the patch's `world_renderer.gd` hunks). Bring over **only** those changes:
      - the `# --- Smooth blocks (task 13) ---` constants and vars block;
      - the additions in `_build_atlas()`;
      - `_load_piece_sheets()` and `_piece_uv()`;
      - the `_push_tile()` / `_push_plain()` / `_push_smooth()` / `_quarter_rect()` split;
      - the mask-15 rule in `_push_plain()`.

      Keep every other line of the current file as it is. If the current `_push_tile()` has grown new logic (for example combat or 09 changes), keep that logic in `_push_plain()`.
4. **If task 09 Part A is done** (there is a block registry and more than 32 tile types), edit `SmoothRules.block_id_for_tile()`:
   - Look the id up in the registry: tile number → catalog block id, the same strings as in `data/blocks_catalog.json`.
   - Keep the `"tile_%d"` fallback for anything the registry doesn't know.

   Nothing else needs to change: `_load_piece_sheets()` already loads a sheet for every type in `TileGenerator.TYPES`.
5. `GODOT --headless --path . --import`
6. Run the tests in "Done when".
7. Do the VISUAL CHECK from MASTER_PROMPT.
   - Additionally, compare `screenshots_now/terrain_close.png` and `cave.png` with the AFTER half of `cline_tasks/smooth_blocks/targets/ingame_terrain_close.png` and `ingame_cave.png`.
   - Hills must be smooth curves with grass along them, and caves must have rounded walls.
   - **These count as failures:** stair steps, square cave holes, a dark line between two blocks of the same kind, or pieces showing transparent gaps.

## Task 09 Part B (edge framing)
**Skip it.** Task 13 replaces it, because the pieces bring their own outlines.
- If 09 Part B is already in the project, leave its code alone. The mask-15 rule in `_push_plain()` keeps its framing off every block that has a piece sheet.

## Rules
- **Piece sheets:** don't edit them by hand. Regenerate them from `cline_tasks/smooth_blocks/`:
  - `python3 smooth_ref.py bake` writes `pieces/*.png`; copy them to `assets/tiles/smooth/`.
  - `python3 smooth_ref.py cases` writes `rules.json` and `cases.json`; copy them to `data/smooth_rules.json` and `data/smooth_cases.json`.
  - Both need `pip install pillow numpy`.
- **New blocks** (a new catalog entry) need a re-bake and a re-run of `cases`. Without a sheet, a block is still drawn, just square.
- **`smooth_probe`:** don't edit it to make it pass. If it fails after you changed `smooth_rules.gd`, the change is wrong.
- **Out of scope:** don't touch physics, collision, mining, the light shader, world generation or the tile art.

## Done when
- `GODOT --headless --path . -s res://tests/smooth_probe.gd` → `PASS=4981 FAIL=0` (prints `cells checked: 4975`)
- All other suites show the same PASS counts as before this task. `perf_walk` → `PERF PASS`.
- Booting `main.tscn` for 400 frames → no `SCRIPT ERROR`
- Visual check passes (step 7).

## Tell the user (known limits)
- **Drawing only.** The player still stands on square blocks. On a rounded corner the feet can look 2–3 px above the ground; at a filled step they can overlap the curve by a few px. A later task can add Terraria-style auto step-up (walk up 1-block steps without jumping), which makes slopes feel like they look.
- **Built blocks** (bricks, planks, glass) round their outside corners but keep sharp joints where two different built blocks meet. That is on purpose: walls should look built.
- **Turning it off:** `SMOOTH_BLOCKS := false` in `world_renderer.gd`.

## Commit message
`render: smooth blocks - touching blocks draw as one shape (task 13)`
