#!/usr/bin/env bash
# Runs every Vortex test that exists and prints one summary table.
#
#   GODOT=/path/to/godot bash cline_tasks/tools/run_tests.sh          (from the project root)
#   GODOT=godot bash cline_tasks/tools/run_tests.sh --quick           (skips perf_walk)
#
# A test that doesn't exist yet (its task isn't done) is shown as "-" and skipped.
# Exit code 0 = everything that ran passed. Full logs go to .test_logs/ (git-ignored by the
# .gitignore line added in step U; the .gdignore inside it only hides it from Godot).
# Minimums = what each test printed on the October 2 project replay.

set -u
GODOT="${GODOT:-godot}"
QUICK=0
[ "${1:-}" = "--quick" ] && QUICK=1
LOGS=".test_logs"
mkdir -p "$LOGS"
touch "$LOGS/.gdignore"

if [ ! -f project.godot ]; then
	echo "Run this from the project root (the folder with project.godot)."
	exit 2
fi
if ! "$GODOT" --version >/dev/null 2>&1; then
	echo "Godot not found. Set GODOT, e.g.:  GODOT=/opt/godot/Godot_v4.7.2-stable_linux.x86_64 bash $0"
	exit 2
fi

echo "Godot: $("$GODOT" --version)"
echo "Importing..."
"$GODOT" --headless --path . --import >"$LOGS/import.log" 2>&1

# name | min PASS expected (0 = just FAIL=0) | task that added it
TESTS="cave_probe:125:01/14a
worldgen_probe:34:14a/i/e
ore_probe:29:14b
gameplay_probe:28:02/14a
ui_probe:29:02b
tiles_probe:7:02c
weapons_probe:13:10A
combat_probe_a:27:11A
combat_probe_b:12:11B
combat_probe_c:25:11C
weapon_fx_probe:4:12
renown_probe:59:16A
renown_hud_probe:15:16B
renown_screen_probe:16:16C
renown_combat_probe:13:16D
boss_probe:165:14
save_probe:86:07
character_probe:60:15a
rig_probe:40:15b
player_rig_probe:30:15c
creation_v4_probe:45:SB-09
anim_probe:20:15e
race_probe:30:15f
voice_probe:40:15g
speech_probe:40:15h
armor_probe:88:36
armor_equip_probe:47:37
lighting_probe:18:43
enemy_anim_probe:2116:17
enemy_ai_probe:49:18
character_art_probe:33:SB-02
appearance_v4_probe:54:SB-08"

FAILED=0
printf "\n%-18s %-6s %-22s %s\n" "TEST" "TASK" "RESULT" "EXPECTED"
printf "%-18s %-6s %-22s %s\n" "------------------" "------" "----------------------" "--------"
while IFS=: read -r name min task; do
	if [ ! -f "tests/$name.gd" ]; then
		printf "%-18s %-6s %-22s %s\n" "$name" "$task" "-" "(not added yet)"
		continue
	fi
	# boss_probe fights all 16 bosses and takes ~7 min, so it gets its own
	# budget instead of the 600 s every other probe uses.
	budget=600
	[ "$name" = "boss_probe" ] && budget=900
	timeout "$budget" "$GODOT" --headless --path . -s "res://tests/$name.gd" >"$LOGS/$name.log" 2>&1
	rc=$?
	line=$(grep -E "PASS=[0-9]+ FAIL=[0-9]+" "$LOGS/$name.log" | tail -1)
	pass=$(echo "$line" | sed -E 's/.*PASS=([0-9]+).*/\1/')
	fail=$(echo "$line" | sed -E 's/.*FAIL=([0-9]+).*/\1/')
	errs=$(grep -c "SCRIPT ERROR" "$LOGS/$name.log")
	status="ok"
	if [ -z "$line" ]; then
		# a test with its own summary format: trust its exit code
		if [ "$rc" = "0" ] && [ "$errs" = "0" ]; then status="ok (exit 0)"; else status="FAILED (exit $rc)"; FAILED=1; fi
	elif [ "$fail" != "0" ] || [ "$pass" -lt "$min" ]; then
		status="FAILED"; FAILED=1
	elif [ "$errs" != "0" ]; then
		status="SCRIPT ERROR x$errs"; FAILED=1
	fi
	printf "%-18s %-6s %-22s %s\n" "$name" "$task" "PASS=${pass:-?} FAIL=${fail:-?} $status" ">= $min, FAIL=0"
done <<< "$TESTS"

if [ "$QUICK" = "0" ] && [ -f tests/perf_walk.gd ]; then
	# Wall-clock timing: a busy PC can spoil one run with a few slow frames.
	# Up to 3 runs; a real slowdown fails all of them. The table says which run passed.
	note=""
	for run in 1 2 3; do
		timeout 600 "$GODOT" --headless --path . -s res://tests/perf_walk.gd >"$LOGS/perf_walk.log" 2>&1
		perf=$(grep -E "^PERF" "$LOGS/perf_walk.log" | tail -1)
		avg=$(grep -E "^avg" "$LOGS/perf_walk.log" | tail -1 | awk '{print $2}')
		[ "$perf" = "PERF PASS" ] && break
		cp "$LOGS/perf_walk.log" "$LOGS/perf_walk_run$run.log"
	done
	[ "$run" != "1" ] && note=" (run $run of 3)"
	[ "$perf" = "PERF PASS" ] || FAILED=1
	printf "%-18s %-6s %-22s %s\n" "perf_walk" "01" "${perf:-NO RESULT} avg ${avg:-?}ms$note" "PERF PASS"
fi

timeout 300 "$GODOT" --headless --path . res://scenes/main.tscn --quit-after 400 >"$LOGS/boot.log" 2>&1
boot_errs=$(grep -c "SCRIPT ERROR" "$LOGS/boot.log")
if [ "$boot_errs" = "0" ]; then boot="ok"; else boot="SCRIPT ERROR x$boot_errs"; FAILED=1; fi
printf "%-18s %-6s %-22s %s\n" "boot 400 frames" "-" "$boot" "no SCRIPT ERROR"

echo
if [ "$FAILED" = "0" ]; then
	echo "ALL GREEN"
else
	echo "SOMETHING FAILED - open the log in $LOGS/<test>.log (search for FAIL or SCRIPT ERROR)"
fi
exit $FAILED