#!/usr/bin/env python3
"""SB pack task SB-01b: rename the races everywhere.

    hollin -> dwarf, vessari -> elf, murrow -> orc, cindrel -> demon, hushed -> alien

Run from the project root:
    python cline_tasks/starbound_pack/tools/rename_races.py            dry run: prints what would change
    python cline_tasks/starbound_pack/tools/rename_races.py --apply    does it

What it does:
  1. ids (lowercase) in every text file under data/, scripts/, scenes/, tests/,
     assets/ (.json, .import, .tres, .tscn) and project.godot:
     skin_hollin_granite -> skin_dwarf_granite, "murrow" -> "orc", .../cindrel_male_hurt.ogg -> .../demon_male_hurt.ogg
     ("hushed" is only replaced where it is clearly an id: next to _ / " ' . or a path separator,
     never in English prose like "a hushed voice");
  2. file and folder names under assets/, data/, scripts/, scenes/, tests/ that contain an old id
     (voice files, v2 character art ...), together with their .import / .uid files;
  3. display names in strings: Hollin -> Dwarf, Vessari -> Elf, Murrow -> Orc, Cindrel -> Demon,
     Hushed -> Alien (every changed line is listed in .test_logs/rename_review.txt: read it and fix
     grammar such as plurals by hand);
  4. data/races.json texts (name, plural, tagline, lore, fear, wants, silhouette, signature,
     trait names and texts, name lists) from cline_tasks/starbound_pack/data/races_v2.json, plus the
     one Orc mechanics change (Soft Hands -10% damage -> Thick Skull -40 max mana, same budget);
  5. data/player_speech.json race lines from races_v2.json.
It never touches .godot/, saves/, docs/ (history) or cline_tasks/ (except reading races_v2.json).
Old SAVES are migrated in code (task SB-01b step 3), not by this script.
"""
import argparse
import json
import os
import re
import sys

V2 = "cline_tasks/starbound_pack/data/races_v2.json"
TEXT_EXT = (".json", ".gd", ".tscn", ".tres", ".import", ".cfg", ".txt", ".md", ".csv")
ROOTS = ["data", "scripts", "scenes", "tests", "assets"]
SKIP_DIRS = {".godot", "saves", ".git", "__pycache__"}


def load_v2():
    with open(V2, encoding="utf-8") as f:
        return json.load(f)


def id_patterns(rename):
    pats = []
    for old, new in rename.items():
        if old == "hushed":
            # only where it is clearly an identifier
            pats.append((re.compile(r'(?<=[_"\'/.])hushed|hushed(?=[_"\'/.])'), new))
        else:
            pats.append((re.compile(old), new))
    return pats


def display_patterns(display):
    return [(re.compile(r"\b%s\b" % old), new) for old, new in display.items()]


def walk_files():
    for root in ROOTS:
        if not os.path.isdir(root):
            continue
        for dp, dns, fns in os.walk(root):
            dns[:] = [d for d in dns if d not in SKIP_DIRS]
            for fn in fns:
                yield os.path.join(dp, fn)
    if os.path.exists("project.godot"):
        yield "project.godot"


def rewrite_text(path, idp, dsp, review):
    if not path.endswith(TEXT_EXT) and path != "project.godot":
        return None
    try:
        with open(path, encoding="utf-8") as f:
            src = f.read()
    except (UnicodeDecodeError, OSError):
        return None
    out_lines = []
    changed = False
    for ln, line in enumerate(src.split("\n"), 1):
        new = line
        for p, r in idp:
            new = p.sub(r, new)
        before_disp = new
        if not path.endswith(".import"):
            for p, r in dsp:
                new = p.sub(r, new)
        if new != before_disp:
            review.append("%s:%d: %s" % (path, ln, new.strip()[:200]))
        if new != line:
            changed = True
        out_lines.append(new)
    return "\n".join(out_lines) if changed else None


def apply_races_json(v2, apply, log):
    path = "data/races.json"
    if not os.path.exists(path):
        log.append("races.json not found")
        return
    with open(path, encoding="utf-8") as f:
        d = json.load(f)
    races = d.get("races", {})
    for rid, nv in v2["races"].items():
        r = races.get(rid)
        if r is None:
            log.append("races.json: no race '%s' (run the id rename first)" % rid)
            continue
        for k in ("name", "plural", "tagline", "lore_short", "lore", "fear", "wants", "silhouette", "names"):
            if k in nv:
                r[k] = nv[k]
        if "face" in nv:
            r["face"] = nv["face"]
        if "signature" in nv:
            r.setdefault("signature", {}).update(nv["signature"])
        for t in r.get("traits", []):
            tv = nv.get("traits", {}).get(t.get("id"))
            if tv:
                t.update(tv)
        mc = nv.get("mechanics_change")
        if mc:
            for k, v in mc.get("remove_pct", {}).items():
                if abs(float(r.get("pct", {}).get(k, 0.0)) - float(v)) < 1e-6:
                    del r["pct"][k]
            for k, v in mc.get("add_add", {}).items():
                r.setdefault("add", {})[k] = r.get("add", {}).get(k, 0) + v
        if "lines" in nv:
            r["lines"] = nv["lines"]
        log.append("races.json: %s texts updated" % rid)
    if apply:
        with open(path, "w", encoding="utf-8") as f:
            json.dump(d, f, indent=1, ensure_ascii=False)


def apply_speech(v2, apply, log):
    path = "data/player_speech.json"
    if not os.path.exists(path):
        return
    with open(path, encoding="utf-8") as f:
        d = json.load(f)
    rl = d.get("race_lines", {})
    for rid, nv in v2["races"].items():
        if "lines" not in nv or rid not in rl:
            continue
        rl[rid] = [{"id": "race.%s.%s" % (rid, re.sub(r"[^a-z0-9]+", "_", t.lower()).strip("_")[:28]), "text": t}
                   for t in nv["lines"]]
        log.append("player_speech.json: %s lines replaced" % rid)
    if apply:
        with open(path, "w", encoding="utf-8") as f:
            json.dump(d, f, indent=1, ensure_ascii=False)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--apply", action="store_true")
    a = ap.parse_args()
    if not os.path.exists("project.godot"):
        sys.exit("run from the project root (project.godot not found)")
    v2 = load_v2()
    idp = id_patterns(v2["rename"])
    dsp = display_patterns(v2["display"])
    review, log = [], []
    files = list(walk_files())
    n_text = 0
    for path in files:
        new = rewrite_text(path, idp, dsp, review)
        if new is not None:
            n_text += 1
            if a.apply:
                with open(path, "w", encoding="utf-8") as f:
                    f.write(new)
    # renames, deepest paths first so folders rename after their files
    moves = []
    for root in ROOTS:
        if not os.path.isdir(root):
            continue
        for dp, dns, fns in os.walk(root, topdown=False):
            if any(s in dp.split(os.sep) for s in SKIP_DIRS):
                continue
            for name in fns + dns:
                new = name
                for p, r in idp:
                    new = p.sub(r, new)
                if new != name:
                    moves.append((os.path.join(dp, name), os.path.join(dp, new)))
    for src, dst in moves:
        if a.apply:
            if os.path.exists(dst):
                log.append("SKIP rename (target exists): %s" % dst)
                continue
            os.rename(src, dst)
    apply_races_json(v2, a.apply, log)
    apply_speech(v2, a.apply, log)
    pairs = v2.get("text_fixes", {}).get("pairs", [])
    if a.apply and pairs:
        for path in walk_files():
            if not path.endswith((".json", ".gd")):
                continue
            try:
                s = open(path, encoding="utf-8").read()
            except (UnicodeDecodeError, OSError):
                continue
            t = s
            for old, new in pairs:
                t = t.replace(old, new)
            if t != s:
                with open(path, "w", encoding="utf-8") as f:
                    f.write(t)
                log.append("plural fixes: %s" % path)
    leftovers = []
    if a.apply:
        for path in walk_files():
            if not path.endswith(TEXT_EXT):
                continue
            try:
                s = open(path, encoding="utf-8").read()
            except (UnicodeDecodeError, OSError):
                continue
            for old in v2["rename"]:
                for m in re.finditer(r"[A-Za-z_]*%s[A-Za-z_]*" % old, s, re.I):
                    leftovers.append("%s: %s" % (path, m.group(0)))
    os.makedirs(".test_logs", exist_ok=True)
    with open(".test_logs/rename_review.txt", "w", encoding="utf-8") as f:
        f.write("# Display-name changes to review (grammar, plurals):\n")
        f.write("\n".join(review))
        f.write("\n\n# Old names still present after --apply (check each one: prose or a missed id):\n")
        f.write("\n".join(leftovers))
        f.write("\n\n# Log:\n" + "\n".join(log) + "\n")
    print("%s: %d text files, %d renames, %d display-name lines to review, %d leftovers -> .test_logs/rename_review.txt"
          % ("APPLIED" if a.apply else "DRY RUN", n_text, len(moves), len(review), len(leftovers)))
    for l in log:
        print("  " + l)


if __name__ == "__main__":
    main()
