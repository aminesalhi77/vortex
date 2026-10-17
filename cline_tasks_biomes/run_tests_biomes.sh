#!/usr/bin/env bash
# Biome pack test runner: every probe the pack touches, one table, ALL GREEN or not.
#
#	GODOT=/path/to/godot bash cline_tasks_biomes/run_tests_biomes.sh
#	GODOT=godot bash cline_tasks_biomes/run_tests_biomes.sh worldgen_probe biome_probe   # a subset
#	BIOME_MIN=20 GODOT=godot bash cline_tasks_biomes/run_tests_biomes.sh ...           # mid-pack: biome_probe's
#	                                     expected PASS for the phase (24_phases.md); the default 30 is the finished pack
#
# The project's own cline_tasks/tools/run_tests.sh is not in this snapshot; when
# it exists, add the two new probes (biome_probe 30, biome_effects_probe 13) to
# it with the same minimums.
#
# Minimum PASS and allowed FAIL per probe. The allowed FAILs are the ones the
# tree already had before this pack (missing audio / icon files), measured on
# the Oct 14 snapshot with Godot 4.7.2:
#	ore_probe OR26 (42 ore sfx .wav files missing)
#	ui_probe (8 weapon icons missing; "every recipe output has real art")
#	weapons_probe (special weapon icons and sheets missing)
# A probe whose PASS falls below its minimum, or whose FAIL rises above its
# allowance, is RED.

set -u
GODOT="${GODOT:-godot}"
cd "$(dirname "$0")/.." || exit 2

declare -A MIN_PASS=(
	[biome_probe]=${BIOME_MIN:-30} [biome_effects_probe]=13 [worldgen_probe]=34 [ore_probe]=28
	[cave_probe]=125 [tiles_probe]=7 [lighting_probe]=18 [gameplay_probe]=82
	[save_probe]=86 [smooth_probe]=4981 [ui_probe]=27 [weapons_probe]=11
)
declare -A MAX_FAIL=(
	[ore_probe]=1 [ui_probe]=2 [weapons_probe]=2
)
ORDER=(biome_probe biome_effects_probe worldgen_probe ore_probe cave_probe tiles_probe
	lighting_probe gameplay_probe save_probe smooth_probe ui_probe weapons_probe)
if [ $# -gt 0 ]; then ORDER=("$@"); fi

mkdir -p .test_logs
green=1
printf "%-22s %8s %8s %8s %8s  %s\n" probe PASS min FAIL allowed result
for p in "${ORDER[@]}"; do
	log=".test_logs/run_${p}.log"
	if [ ! -f "tests/${p}.gd" ]; then
		printf "%-22s %35s  %s\n" "$p" "" "RED (tests/${p}.gd absent: not built yet?)"
		green=0
		continue
	fi
	"$GODOT" --headless -s "res://tests/${p}.gd" > "$log" 2>&1
	line=$(grep -E "^PASS=[0-9]+ FAIL=[0-9]+" "$log" | tail -1)
	pass=$(echo "$line" | sed -E 's/PASS=([0-9]+).*/\1/')
	fail=$(echo "$line" | sed -E 's/.*FAIL=([0-9]+).*/\1/')
	errs=$(grep -c "SCRIPT ERROR" "$log")
	min=${MIN_PASS[$p]:-0}
	allow=${MAX_FAIL[$p]:-0}
	res="ok"
	if [ -z "$line" ] || [ "${pass:-0}" -lt "$min" ] || [ "${fail:-99}" -gt "$allow" ]; then res="RED"; green=0; fi
	if [ "$errs" -gt 0 ]; then res="RED (script errors: $errs)"; green=0; fi
	printf "%-22s %8s %8s %8s %8s  %s\n" "$p" "${pass:--}" "$min" "${fail:--}" "$allow" "$res"
done

# Boot: the game scene runs 400 frames with no script error.
"$GODOT" --headless --path . res://scenes/main.tscn --quit-after 400 > .test_logs/run_boot.log 2>&1
boot=$(grep -c "SCRIPT ERROR" .test_logs/run_boot.log)
printf "%-22s %35s  %s\n" boot "" "$([ "$boot" -eq 0 ] && echo ok || echo "RED ($boot script errors)")"
[ "$boot" -eq 0 ] || green=0

if [ $green -eq 1 ]; then echo "ALL GREEN"; exit 0; fi
echo "NOT GREEN (logs in .test_logs/run_*.log)"
exit 1
