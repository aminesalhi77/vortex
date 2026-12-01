# Vortex agent kit: setup and use

This kit gives every AI coding agent you use on Vortex the same rules and the same skills.

## What's inside

| Path | What it is | Read by |
|---|---|---|
| `AGENTS.md` | Main instructions: required reads, hard rules, which skill for which task | Kilo Code, Codex, Cursor, Gemini CLI, Copilot, Cline |
| `CLAUDE.md` | One line, `@AGENTS.md`, so Claude Code reads the same file | Claude Code |
| `.kilocode/rules/01-agents.md` | Points Kilo Code at `AGENTS.md` (your `00-vortex.md` stays) | Kilo Code |
| `.agents/skills/` | 4 Vortex skills + 34 from awesome-gamedev-agent-skills (router, 13 Godot, 15 disciplines, 4 genres, game-docs) | most agents |
| `tools/sync_agent_skills.sh` / `.ps1` | Copies the skills to `.claude/skills/` | for Claude Code and Cline |
| `handoff/` | HANDOFF.md (the work queue) and the two finished patches | you and the agents |
| `tests/perf_probe.gd`, `tests/vortex_tour.gd` | Timing probe and screenshot tour | agents, for testing |

The 4 Vortex skills: `vortex-worldgen`, `vortex-testing`, `vortex-tiles-and-saves`,
`vortex-art-placeholders`. They hold the decisions made for this game (GEN_VERSION gating, tile id
rules, how to time things, placeholder art). The gamedev skills are general Godot and game-design
advice. When they disagree, the Vortex ones win (`AGENTS.md` says so).

## Install (once)

1. Unzip `vortex-agent-kit.zip` into `~/Projects/vortex` so `AGENTS.md` sits next to `project.godot`.
   Nothing in your project is overwritten: every file in the kit is new.
2. Make the skills visible to Claude Code and Cline:
   ```
   bash tools/sync_agent_skills.sh
   ```
   (Windows: `powershell -ExecutionPolicy Bypass -File tools\sync_agent_skills.ps1`)
3. Restore the docs your last commit deleted. `.clinerules` tells every agent to read them:
   ```
   git checkout b7336971 -- docs/skills cline_tasks/tools/run_tests.sh
   ```
4. Commit:
   ```
   git add AGENTS.md CLAUDE.md AGENT_SETUP.md .agents .claude .kilocode handoff tools tests docs/skills cline_tasks/tools/run_tests.sh
   git commit -m "Add agent instructions and gamedev skills"
   ```
5. Check it works: open your agent and ask *"Which skills would you load to fix the cave wall
   materials in p41_walls.gd?"* It should name `vortex-worldgen` and `procedural-gen` and mention
   the GEN_VERSION gate. In Claude Code, `/skills` lists them; in Cline, the Skills panel does.

## Use

You don't name skills. Describe the task; the agent reads `AGENTS.md`, picks the matching skills
from its table, and opens them. Good prompts say **what** and **how you'll know it's done**:

- "Do P3 from handoff/HANDOFF.md. Show me world creation time before and after."
- "Mining a tile still stutters. Measure with perf_probe dig, fix it, show before/after."
- "Add a bow draw pose. Use placeholder art and add it to docs/ART_TODO.md."
- "Wall edits aren't saved. Fix it with a migration and a save_probe check."

One area per chat/session works best. Start a fresh chat for the next area so the agent re-reads
`AGENTS.md` with a clean context.

If an agent ignores the skills, tell it: *"Read AGENTS.md and the SKILL.md files it lists for
this task before writing code."*

## Updating the gamedev skills later

The kit pins the version in `.agents/skills/GAMEDEV_SKILLS_VERSION`. To update, either:

- **Automatic** (needs Node.js 22.20+): `npx skills add gamedev-skills/awesome-gamedev-agent-skills`
  It asks which agents to install for and can install all 79 skills. Prefer installing
  `router` + the Godot bundle only: too many skills cut off their descriptions in some agents.
- **By hand:** clone https://github.com/gamedev-skills/awesome-gamedev-agent-skills and copy the
  folders you want from `skills/godot/`, `skills/disciplines/`, `skills/genres/` and `router/` into
  `.agents/skills/`, then run the sync script again.

Never overwrite the four `vortex-*` folders when updating; they are yours.

## Licence

The gamedev skills are Apache-2.0 (`.agents/skills/GAMEDEV_SKILLS_LICENSE` and `_NOTICE`).
Keep those two files with them.
