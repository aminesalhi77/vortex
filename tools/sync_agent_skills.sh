#!/usr/bin/env bash
# Copies the shared skills in .agents/skills/ to .claude/skills/, which Claude Code and Cline read.
# (Kilo Code, Codex, Cursor, Gemini CLI and Copilot read .agents/skills/ or AGENTS.md directly.)
# Run from the project root after updating .agents/skills/.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .claude/skills
for d in .agents/skills/*/; do
	name="$(basename "$d")"
	rm -rf ".claude/skills/$name"
	cp -R "$d" ".claude/skills/$name"
done
echo "Synced $(ls -d .agents/skills/*/ | wc -l) skills to .claude/skills/"
