# Vortex — instructions for AI coding agents

This file is read by every agent that works on Vortex (Claude Code, Cline, Kilo Code, Codex,
Cursor, Gemini CLI, Copilot...). Read it fully before changing anything.

Vortex is a 2D side-scrolling survival-crafting game (Terraria-like) in **Godot 4.7, GDScript only**.

## 1. Read first, every task

1. `.clinerules`: project rules, invariants, GDScript strictness, test commands.
   It is the source of truth; this file only adds to it.
2. `VISION.md`: art direction, audio, priorities.
3. `PROJECT_BRIEF.md`: gameplay design.
4. `handoff/HANDOFF.md`: the current list of known bugs and the work queue (P3–P12).
5. The matching **Vortex skill** and **gamedev skills** from the table in §3.

If `docs/skills/` is missing (it was deleted in a local cleanup), restore it before working,
because `.clinerules` depends on it:
`git checkout b7336971 -- docs/skills cline_tasks/tools/run_tests.sh`

## 2. Rules that are never broken

- **Never renumber a tile id.** Saves store ids as plain numbers. New tiles take the next free id
  (look it up in `scripts/core/constants.gd`; the number in `.clinerules` is stale).
- **World generation is a pure function of (seed, size, GEN_VERSION).** No `randf()`/`randi()`.
  Any change to generated output is gated behind a `WorldGenConfig.GEN_VERSION` bump, the same way
  the railways change was gated, so existing saves keep their world. See skill `vortex-worldgen`.
- **One tile-edit entry point:** `WorldData.dig()` / `WorldData.place()`. Never write `edits` directly.
- **One damage path:** `Combat.hit()`. No `hp -=` anywhere else.
- **Rendering:** never one node per tile, never rebuild every block, never bake light into meshes.
- **Do not delete** orphan `.uid` / `.import` files without checking that their source is really gone
  (`git log --all -- <path>`), and say what you deleted.
- **Ask the user before** re-enabling the muted swing/jump sounds, before deleting folders,
  and before anything that touches saves on disk.
- GDScript: tabs, everything typed, no `class_name` that collides with a Godot native class.

## 3. Which skills to load

Skills live in `.agents/skills/<name>/SKILL.md` (copies in `.claude/skills/` and `.cline/skills/`
if `tools/sync_agent_skills` was run). Your agent may load them automatically; if not, **open the
SKILL.md files by path** before writing code. Load the 2–4 that match, not all of them.
Unsure? Read `.agents/skills/router/SKILL.md` and follow it (engine = Godot).

| Task in Vortex | Vortex skill | Gamedev skills |
|---|---|---|
| World gen, caves, walls, ores, structures, biomes | `vortex-worldgen` | `procedural-gen`, `performance-optimization` |
| Tile rendering, lighting, sky, backgrounds, trees, weather visuals | `vortex-testing` | `godot-shaders`, `shader-programming`, `performance-optimization` |
| Save/load, world folders, migrations | `vortex-tiles-and-saves` | `save-systems` |
| Crafting, recipes, items, stations | `vortex-tiles-and-saves` | `survival-crafting`, `godot-resources` |
| Combat feel, attacks, hit-stop, screen shake | `vortex-art-placeholders` | `game-feel`, `godot-animation`, `camera-systems` |
| Player movement, physics | — | `godot-2d-movement`, `physics-tuning`, `platformer` |
| Enemies, bosses, NPC AI | — | `game-ai`, `ai-behavior-trees-utility-ai` |
| UI, HUD, menus, inventory | — | `godot-ui-control`, `game-ui-ux` (and `UITheme`, see `.clinerules`) |
| Audio | — | `godot-audio`, `audio-design` |
| New sprites, tiles, poses, placeholder art | `vortex-art-placeholders` | `create-game-assets` |
| Speed problems, stutter, freezes | `vortex-testing` | `performance-optimization` |
| Writing or fixing tests | `vortex-testing` | `godot-gdscript-headless-testing` |
| Any GDScript question | — | `godot-gdscript`, `godot-nodes-scenes`, `godot-signals-groups` |

When a gamedev skill disagrees with `.clinerules` or a Vortex skill, **the Vortex rules win**.
Gamedev skills are general advice; Vortex rules encode decisions already made for this game.

## 4. How to work

- One area per branch / commit. Never commit to `main` directly; use `claude/<topic>` or `ai/<topic>`.
- Before coding: list the files involved and the plan in 3–6 lines.
- After every change: run the boot check and the tests for what you touched (`vortex-testing`).
- Anything about speed: report **before/after numbers** from the same probe on the same machine.
- Where new art is needed, make a clearly named placeholder and list it (`vortex-art-placeholders`).
- Finish each area with a short summary: what changed, test results, what the user must check by playing.
- Do not refactor "while you're at it". Do not add features that weren't asked for.
