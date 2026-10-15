# FIX 07 — boot SCRIPT ERRORs and five missing directories

Self-contained. **Hand this one over first.** Every other fix file's VERIFY
section wants to run a probe, and this is the file that establishes whether the
probes exist on your machine at all.

---

## CONTEXT

The brief (D6) asks for any `SCRIPT ERROR` in the current boot log. Reading
`project.godot` against the tree finds the cause of at least four of them, plus
four more directories whose absence makes the project's own documented
verification impossible.

**All of these are "missing from the tree I reviewed". None is in
`.gitignore`.** They may still exist on your disk and simply not have been
packed into the archive — Step 0 is what settles it, per directory, and the
implementation steps below are conditional on that answer. **Do not delete or
recreate anything before Step 0 has answered.**

### 1 — `addons/` is missing but two autoloads and two editor plugins point into it

```
# project.godot
[autoload]
MCPRuntimeServer="*res://addons/godot_mcp_toolkit/runtime/mcp_runtime_server.gd"
_mcp_game_helper="*res://addons/godot_ai/runtime/game_helper.gd"

[editor_plugins]
enabled=PackedStringArray("res://addons/godot_ai/plugin.cfg", "res://addons/godot_mcp_toolkit/plugin.cfg")
```

`addons/` does not exist. An autoload whose script cannot be loaded produces, at
**every** boot and every headless probe run:

```
ERROR: Failed loading resource: res://addons/godot_mcp_toolkit/runtime/mcp_runtime_server.gd
SCRIPT ERROR: Cannot load autoload script ...
```

Two autoloads, two plugins, four errors before a single line of game code runs.
This is almost certainly the `SCRIPT ERROR` the brief is asking about, and it
matters beyond noise: a failed autoload can abort scene setup, and it buries any
real error in the same log.

Note that these are **development tooling**, not game systems — an MCP runtime
server and an AI game helper. Nothing under `scripts/` references either:

```
grep -rn "MCPRuntimeServer\|_mcp_game_helper" scripts/   # no matches
```

### 2 — `tests/` is missing: every probe the project documents is gone

`.clinerules:128-133` names the suite, and `cline_tasks/tasks/44c_*.md`'s VERIFY
section lists twenty-two probe files. None of `tests/` exists. The documented
baselines, for the record:

| Probe | Documented expectation (`.clinerules:128-133`) |
|---|---|
| `tests/worldgen_probe.gd` | `PASS>=11 FAIL=0` |
| `tests/cave_probe.gd` | `PASS=124 FAIL=0` |
| `tests/gameplay_probe.gd` | `PASS=28 FAIL=0` |
| `tests/ui_probe.gd` | `PASS=26 FAIL=0` |
| `tests/perf_walk.gd` | `PERF PASS` |

44c additionally names `lighting_probe`, `save_probe`, `tiles_probe`,
`smooth_probe`, `boss_probe`, `character_probe`, `creation_probe`, `rig_probe`,
`player_rig_probe`, `anim_probe`, `combat_probe_a/b/c`, `weapons_probe`,
`weapon_fx_probe`, `renown_probe`, `renown_combat_probe`, `renown_hud_probe`,
`renown_screen_probe`, and possibly `armor_probe`, `race_probe`, `boss_shots`.

Without them: `.clinerules:157` ("Tests: `run_tests.sh` must end with
ALL GREEN") is unenforceable, and no fix in this pack can be regression-checked
the way its VERIFY section asks.

### 3 — `cline_tasks/tools/` is missing: `run_tests.sh`

`.clinerules:133` and every task file's VERIFY section call
`GODOT=godot bash cline_tasks/tools/run_tests.sh`. `cline_tasks/` contains only
`tasks/`.

### 4 — `cline_tasks/art_tools/` is missing

`.clinerules:151` ends "New item art comes from `cline_tasks/art_tools/`, never
hand-edited", and 44c §3B.1 and its CONSTRAINTS require
`cline_tasks/art_tools/make_wall_tiles.py` as the only legitimate source of the
21 wall PNGs. The 21 files are present in `assets/tiles/vortex/`; the generator
that made them is not. So the rule "never commit a wall PNG the script did not
produce" cannot be honoured.

### 5 — `assets/reference/backgrounds/` is missing: all ten biome plates

`SkyLayer.BIOME_FILES` (`sky_layer.gd:52-63`) names ten `.jpeg` files under
`res://assets/reference/backgrounds/`. `assets/` has no `reference/` directory,
so `_load_backgrounds()` logs ten MISSING lines at every boot and the painterly
backdrop never appears. (`03_sky_seed.md` in this pack handles the rendering
consequence; this file only records the absence and the log noise.)

### 6 — `.mcp.json` is not valid JSON

```json
			"env": {
				"GODOT_MCP_CONFIG_VERSION": ",
				"GODOT_MCP_PROJECT_PATH": "/home/cheester/Projects/vortex"
			}
```

The value of `GODOT_MCP_CONFIG_VERSION` is an unterminated string: `",`. The
file cannot be parsed, so any MCP client reading it fails. The
`GODOT_MCP_PROJECT_PATH` is also an absolute path to one developer's machine.

**Why it all matters.** Four boot errors hide real ones; a missing test suite
means every fix in this pack ships unverified against regression; and a broken
`.mcp.json` means the tooling that was supposed to run the project headless does
not start.

---

## STEP 0 — INVESTIGATE (no code yet)

**This step is the whole decision.** Paste every line of output.

```bash
# What project.godot asks for
sed -n '/^\[autoload\]/,/^\[display\]/p' project.godot
sed -n '/^\[editor_plugins\]/,/^\[input\]/p' project.godot

# What is actually on disk
for d in addons tests cline_tasks/tools cline_tasks/art_tools assets/reference/backgrounds; do
  if [ -d "$d" ]; then echo "PRESENT  $d"; ls "$d" | head -5; else echo "MISSING  $d"; fi
done

# Are they ignored, or genuinely gone?
cat .gitignore
git check-ignore -v addons tests cline_tasks/tools cline_tasks/art_tools assets/reference 2>&1
git status --porcelain --ignored 2>/dev/null | grep -E "addons|tests|art_tools|reference" | head

# Were they ever committed?
git log --oneline -5 2>/dev/null
git log --diff-filter=D --name-only --oneline 2>/dev/null | grep -E "^(tests|addons|cline_tasks/tools|cline_tasks/art_tools|assets/reference)/" | head -30
git ls-tree -r --name-only HEAD 2>/dev/null | grep -cE "^tests/"
git ls-tree -r --name-only HEAD 2>/dev/null | grep -E "^(addons|cline_tasks/tools|cline_tasks/art_tools)/" | head -20

# Does anything in the game reference the autoloads?
grep -rn "MCPRuntimeServer\|_mcp_game_helper\|godot_mcp_toolkit\|godot_ai" scripts/ scenes/ data/ || echo "NO GAME CODE REFERENCES THE ADDONS"

# The JSON
cat .mcp.json
python3 -c "import json; json.load(open('.mcp.json')); print('mcp.json parses')" 2>&1 | tail -3

# The actual boot log, unfiltered. This is the list the brief asked for.
godot --headless --path . res://scenes/main.tscn --quit-after 400 2>&1 | tee /tmp/vortex_boot.log | head -60
echo "---- errors only ----"
grep -niE "script error|error:|failed|cannot load|missing" /tmp/vortex_boot.log | head -40
```

### DECISION

For each of the five directories, one of:

- **PRESENT** — nothing to do for that item. Say so and move on.
- **MISSING but in git history** — `git checkout HEAD -- <dir>` restores it.
  Do that, re-run the boot log, and skip that item's step below.
- **MISSING and never committed / not recoverable** — apply the step below.

**Do not write a replacement test suite, a replacement `run_tests.sh`, a
replacement art generator, replacement background art, or a replacement addon.**
Recreating a 124-check probe from scratch is a task of its own and inventing
assertions is worse than having none. The steps below make the project boot
clean and record what is gone; they do not fake it.

---

## STEP 1 — IMPLEMENT: the boot must be error-free

Only if Step 0 says `addons/` is MISSING and unrecoverable.

**File:** `project.godot`.

Remove the two autoloads and the two enabled plugins. Nothing under `scripts/`,
`scenes/` or `data/` references either (Step 0 proves it), and both are
development tooling rather than game systems.

Replace the `[autoload]` section:

```
[autoload]

GameSession="*res://scripts/core/game_session.gd"
InputBindings="*res://scripts/core/input_bindings.gd"
Renown="*res://scripts/core/renown.gd"
Combat="*res://scripts/combat/combat.gd"
Bosses="*res://scripts/bosses/bosses.gd"
```

and delete the whole `[editor_plugins]` section:

```
[editor_plugins]

enabled=PackedStringArray("res://addons/godot_ai/plugin.cfg", "res://addons/godot_mcp_toolkit/plugin.cfg")
```

**Keep the order of the five remaining autoloads exactly as it is** —
`GameSession` must come before `Combat` and `Bosses`, which read it.

If `addons/` is later restored, the two lines go back. Record that in the commit
message so it is obvious how to undo.

---

## STEP 2 — IMPLEMENT: `.mcp.json` parses

**File:** `.mcp.json`.

Fix the unterminated string and drop the machine-specific absolute path. The
project path should come from the environment, not be baked in for one
developer.

```json
{
	"mcpServers": {
		"godot-mcp-toolkit": {
			"args": [
				"-y",
				"@npgamedev/godot-mcp-server"
			],
			"command": "npx",
			"env": {
				"GODOT_MCP_CONFIG_VERSION": "1",
				"GODOT_MCP_PROJECT_PATH": "."
			}
		}
	}
}
```

Tabs, matching the file's existing indentation. If your MCP client needs an
absolute path, set `GODOT_MCP_PROJECT_PATH` in your own environment rather than
committing a path under `/home/<someone>/`.

If STEP 1 removed the addon that this server drives, consider whether the file
should exist at all — but fixing the syntax is strictly better than leaving an
unparseable file, so do STEP 2 either way.

---

## STEP 3 — IMPLEMENT: record what is missing, so the next person is not misled

Only for the directories Step 0 reports as MISSING and unrecoverable.

The project's own rules point at four directories that are not there.
`.clinerules` is the file every agent is told to read first, so it is where the
truth belongs.

**File:** `.clinerules`.

Add a block immediately before the test-command list at line 128:

```
## MISSING FROM THIS TREE — read before you run a VERIFY step

The following are referenced by this file and by cline_tasks/tasks/*.md but are
NOT present in the repository. Until they are restored, a task's VERIFY section
cannot be run as written: verify with a throwaway `godot --headless -s` script
plus a manual in-game check, and say so in REPORT BACK. Do NOT invent
replacement assertions, and do NOT lower a documented baseline to make
something pass.

- tests/                     every probe below. Documented baselines:
                             worldgen_probe PASS>=11 · cave_probe PASS=124
                             gameplay_probe PASS=28 · ui_probe PASS=26
                             perf_walk PERF PASS
- cline_tasks/tools/         run_tests.sh
- cline_tasks/art_tools/     make_wall_tiles.py and the item-art generators.
                             The 21 wall PNGs in assets/tiles/vortex/ are
                             present; the generator that produced them is not.
- assets/reference/backgrounds/   the 10 SkyLayer biome plates named in
                             sky_layer.gd BIOME_FILES.
- addons/                    godot_mcp_toolkit and godot_ai. The autoloads and
                             editor_plugins entries that pointed at them have
                             been removed from project.godot; restore both if
                             the addons come back.
```

Delete from that block any line Step 0 found PRESENT or restored. If all five
are present, make no change to `.clinerules` at all and say so.

---

## CONSTRAINTS

- **Do not write a test suite.** No new file under `tests/`, no
  `run_tests.sh`, no probe. Inventing assertions produces a green suite that
  proves nothing, and `.clinerules:157`'s baselines are meaningless against
  checks nobody wrote.
- **Do not generate, download, paint or commit replacement background images or
  wall PNGs.**
- **Do not vendor, download or stub the two addons.** Remove the references or
  restore the real directory; do not create an empty
  `addons/godot_ai/runtime/game_helper.gd` to silence the error.
- **Do not reorder or remove the five game autoloads.**
- **Do not touch** any file under `scripts/`, `scenes/`, `data/` or `assets/`.
  This fix is `project.godot`, `.mcp.json` and `.clinerules` only.
- **Do not touch** `GEN_VERSION` — this fix changes no generated output.
- **Do not lower any documented baseline** in `.clinerules`. STEP 3 records
  them; it does not change them.
- Tabs where the surrounding file uses tabs (`.mcp.json`); `project.godot`'s own
  key=value style otherwise.

---

## VERIFY

### V1 — the boot log, before and after

```bash
godot --headless --path . res://scenes/main.tscn --quit-after 400 2>&1 | tee /tmp/vortex_boot_after.log | grep -niE "script error|error:|failed|cannot load" | head -40
diff <(grep -ciE "script error|error:|failed|cannot load" /tmp/vortex_boot.log) \
     <(grep -ciE "script error|error:|failed|cannot load" /tmp/vortex_boot_after.log)
```

Paste both counts. Required: the after count is **lower**, and contains no
`addons/` line. Ten `[SkyLayer] MISSING background` lines may remain — those are
`03_sky_seed.md`'s to quiet, and they are prints, not errors.

### V2 — the five game autoloads still load

```bash
godot --headless --path . res://scenes/main.tscn --quit-after 400 2>&1 | grep -iE "autoload|GameSession|Renown|Combat|Bosses" | head
```

No autoload error. Then launch for real: main menu → New World → character →
world → Create. The game reaches gameplay. `GameSession`, `Renown`, `Combat` and
`Bosses` are all used on that path, so if any failed to load it will not
complete.

### V3 — the JSON parses

```bash
python3 -c "import json; print(json.load(open('.mcp.json')))"
```

No exception.

### V4 — the probes, if Step 0 restored them

```bash
godot --headless --import
GODOT=godot bash cline_tasks/tools/run_tests.sh 2>&1 | tail -40
```

Paste the whole table. This becomes the **baseline for every other fix file in
this pack** — record it somewhere you can find again. If `tests/` is still
absent, say so explicitly and state that subsequent fixes will be verified with
throwaway scripts.

### V5 — manual

Launch the game, play through to gameplay, dig a block, open the inventory, open
the pause menu, and quit. No error dialog, nothing in the log that was not there
before this fix.

---

## COMMIT

One commit:

```
Fix boot errors: drop references to the absent addons/, repair .mcp.json

project.godot autoloaded res://addons/godot_mcp_toolkit/runtime/mcp_runtime_server.gd
and res://addons/godot_ai/runtime/game_helper.gd and enabled both as editor
plugins, but addons/ is not in the repository — four load errors before any game
code ran, at every boot and every headless probe. Nothing under scripts/,
scenes/ or data/ references either; both are development tooling. The entries
are removed; restore them if addons/ comes back.

.mcp.json had an unterminated string for GODOT_MCP_CONFIG_VERSION, so the file
could not be parsed at all, and baked in an absolute path to one developer's
machine.

.clinerules records the five directories it and the task files reference that
are not present — tests/, cline_tasks/tools/, cline_tasks/art_tools/,
assets/reference/backgrounds/, addons/ — with their documented probe baselines,
so the next reader knows a VERIFY step cannot be run as written and does not
invent replacement assertions.

No test suite, art or addon was recreated or stubbed.

GEN_VERSION unchanged (4).
```

Drop whichever paragraph does not apply after Step 0.

---

## REPORT BACK

1. **Step 0's full output**, unedited. It is the most useful thing in this fix.
2. **The DECISION, per directory**: PRESENT / restored from git / missing and
   unrecoverable. Five answers.
3. **The complete before boot log** (`/tmp/vortex_boot.log`), and the error-only
   grep. This is the `SCRIPT ERROR` list the brief asked for.
4. V1's two counts and the after error list.
5. V2's autoload check and confirmation that the game reaches gameplay.
6. V3's parse result.
7. **V4's full probe table if `tests/` exists — this is the baseline every other
   fix file in this pack needs.** If it does not exist, say so in one plain
   sentence.
8. `git diff --stat`. Expect at most three files: `project.godot`, `.mcp.json`,
   `.clinerules`. **Nothing under `scripts/`, `scenes/`, `data/` or `assets/`.**
9. Anything you could not do, and the exact blocker.
