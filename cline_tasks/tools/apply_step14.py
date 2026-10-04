#!/usr/bin/env python3
"""Task 14 (bosses): applies the edits to EXISTING project files.

Run from the project root (the folder with project.godot):
    python3 cline_tasks/tools/apply_step14.py            # apply
    python3 cline_tasks/tools/apply_step14.py --check    # only report, change nothing

What it does:
  1. project.godot: adds the autoload line  Bosses="*res://scripts/bosses/bosses.gd"  right after Combat.
  2. data/recipes.json: appends the 17 boss recipes (16 summon items + Altar of Calling) that are not there yet.
  3. Every block in cline_tasks/files/step14/edits.json: the "old" text must be found exactly once in its
     file; it is replaced by "new". A block whose "new" text is already there is skipped (ALREADY).
Prints one line per edit: OK / ALREADY / FAIL. Exit code 1 if anything FAILED (then nothing was written
for that file; port that edit by hand using files/step14/reference/<file>, the finished file).
"""
import json, os, sys

CHECK = "--check" in sys.argv
STEP = "cline_tasks/files/step14"
fails = 0


def say(status, what):
	print("%-8s %s" % (status, what))


if not os.path.isfile("project.godot"):
	print("Run this from the project root (the folder with project.godot).")
	sys.exit(2)

# 1. autoload
p = open("project.godot", encoding="utf-8").read()
line = 'Bosses="*res://scripts/bosses/bosses.gd"'
if line in p:
	say("ALREADY", "project.godot autoload Bosses")
else:
	anchor = 'Combat="*res://scripts/combat/combat.gd"\n'
	if p.count(anchor) != 1:
		say("FAIL", "project.godot: no Combat autoload line (do the combat pack 11A-12 first)")
		fails += 1
	else:
		if not CHECK:
			open("project.godot", "w", encoding="utf-8").write(p.replace(anchor, anchor + line + "\n"))
		say("OK", "project.godot autoload Bosses (after Combat)")

# 2. recipes
r = json.load(open("data/recipes.json", encoding="utf-8"))
have = {x["id"] for x in r["recipes"]}
new = [x for x in json.load(open(STEP + "/boss_recipes.json", encoding="utf-8"))["recipes"] if x["id"] not in have]
if not new:
	say("ALREADY", "data/recipes.json boss recipes")
else:
	text = open("data/recipes.json", encoding="utf-8").read().rstrip()
	end = text.rfind("]")
	lines = []
	for x in new:
		ins = ", ".join('{ "item_id": "%s", "count": %d }' % (i["item_id"], i["count"]) for i in x["inputs"])
		lines.append('\t\t{ "id": "%s", "output": { "item_id": "%s", "count": %d }, "inputs": [ %s ], "station": "%s", "unlocked_by_default": true }'
				% (x["id"], x["output"]["item_id"], x["output"]["count"], ins, x["station"]))
	out = text[:end].rstrip() + ",\n" + ",\n".join(lines) + "\n\t" + text[end:] + "\n"
	json.loads(out)
	if not CHECK:
		open("data/recipes.json", "w", encoding="utf-8").write(out)
	say("OK", "data/recipes.json +%d boss recipes" % len(new))

# 3. code edits
edits = json.load(open(STEP + "/edits.json", encoding="utf-8"))["edits"]
by_file = {}
for e in edits:
	by_file.setdefault(e["file"], []).append(e)
for f, es in by_file.items():
	if not os.path.isfile(f):
		say("FAIL", "%s does not exist" % f)
		fails += 1
		continue
	text = open(f, encoding="utf-8").read()
	ok = True
	for n, e in enumerate(es, 1):
		label = "%s edit %d/%d" % (f, n, len(es))
		if e["new"] in text:
			say("ALREADY", label)
			continue
		c = text.count(e["old"])
		if c != 1:
			say("FAIL", "%s: the original text was found %d times (expected 1). First line: %r" % (label, c, e["old"].strip().splitlines()[0] if e["old"].strip() else ""))
			ok = False
			continue
		text = text.replace(e["old"], e["new"])
		say("OK", label)
	if ok:
		if not CHECK:
			open(f, "w", encoding="utf-8").write(text)
	else:
		fails += 1
		say("SKIPPED", "%s was NOT written (fix the FAIL above by hand, see %s/reference/%s)" % (f, STEP, f))

print()
print("ALL EDITS APPLIED" if fails == 0 else "%d FILE(S) FAILED - nothing was written to them" % fails)
sys.exit(1 if fails else 0)
