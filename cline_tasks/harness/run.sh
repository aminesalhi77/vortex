#!/usr/bin/env bash
# Vortex combat test environment (optional). Runs the combat code on the REAL
# world generator (scripts/world/world_data.gd, seed 20260227) with a stand-in
# player and a stand-in main.gd that contains the exact 11A-12 wiring.
#   GODOT=/path/to/godot bash cline_tasks/harness/run.sh            tests only
#   GODOT=/path/to/godot bash cline_tasks/harness/run.sh --shots    + screenshots (needs a window)
cd "$(dirname "$0")" || exit 2
GODOT="${GODOT:-godot}"
"$GODOT" --headless --path . --import >/dev/null 2>&1
FAILED=0
for t in harness/combat_harness harness/fx_harness combat_probe_a combat_probe_b combat_probe_c weapon_fx_probe; do
	VORTEX_HARNESS=1 "$GODOT" --headless --path . -s "res://tests/$t.gd" > .last_run.log 2>&1 || FAILED=1
	grep -E "  FAIL|[A-Z_]+ PASS=|SCRIPT ERROR" .last_run.log
done
rm -f .last_run.log
if [ "${1:-}" = "--shots" ]; then
	"$GODOT" --path . -s res://tests/harness/shots.gd >/dev/null 2>&1
	echo "screenshots in cline_tasks/harness/shots/"
fi
[ "$FAILED" = "0" ] && echo "HARNESS ALL GREEN" || echo "HARNESS: SOMETHING FAILED"
exit $FAILED
