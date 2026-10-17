#!/usr/bin/env python3
# Merges the biome pack's data additions into the project's JSON files.
#
#	python3 cline_tasks_biomes/20_data_files/merge_biome_data.py            # merge
#	python3 cline_tasks_biomes/20_data_files/merge_biome_data.py --check    # exit 1 if anything is missing
#
# Idempotent: an entry whose id is already present is left alone, so running it
# twice changes nothing. Each file is written back with the indent it already
# uses (items/recipes 2, smooth_rules 1), so the diff is only the new entries.
# Also copies data/biomes.json into place.

import argparse
import json
import os
import shutil
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))


def load(path):
	with open(path, "r", encoding="utf-8") as f:
		return json.load(f)


def save(path, data, indent):
	text = json.dumps(data, indent=indent, ensure_ascii=False)
	with open(path, "r", encoding="utf-8") as f:
		old = f.read()
	if old.endswith("\n"):
		text += "\n"
	with open(path, "w", encoding="utf-8") as f:
		f.write(text)


def merge_list(target, key, additions, check):
	# Only top-level objects count. (data/recipes.json holds one nested list of
	# 44 recipes from 14b at index 46; RecipeRegistry skips it, so it is left
	# exactly as it is. See 00_SUMMARY.md, "found in the tree".)
	have = {str(e.get("id", "")) for e in target[key] if isinstance(e, dict)}
	added = []
	for e in additions:
		if str(e["id"]) not in have:
			added.append(e["id"])
			if not check:
				target[key].append(e)
	return added


def main():
	ap = argparse.ArgumentParser()
	ap.add_argument("--check", action="store_true")
	args = ap.parse_args()
	todo = []

	items_path = os.path.join(ROOT, "data", "items_catalog.json")
	items = load(items_path)
	add = load(os.path.join(HERE, "additions", "items_catalog_additions.json"))["items"]
	got = merge_list(items, "items", add, args.check)
	todo += ["item %s" % i for i in got]
	if got and not args.check:
		save(items_path, items, 2)

	rec_path = os.path.join(ROOT, "data", "recipes.json")
	rec = load(rec_path)
	add = load(os.path.join(HERE, "additions", "recipes_additions.json"))["recipes"]
	got = merge_list(rec, "recipes", add, args.check)
	todo += ["recipe %s" % i for i in got]
	if got and not args.check:
		save(rec_path, rec, 2)

	sm_path = os.path.join(ROOT, "data", "smooth_rules.json")
	sm = load(sm_path)
	add = load(os.path.join(HERE, "additions", "smooth_rules_additions.json"))["constants_tile_ids"]
	ids = sm["constants_tile_ids"]
	missing = [k for k in add if ids.get(k) != add[k]]
	todo += ["smooth id %s" % k for k in missing]
	if missing and not args.check:
		for k in missing:
			ids[k] = add[k]
		save(sm_path, sm, 1)

	src = os.path.join(HERE, "data", "biomes.json")
	dst = os.path.join(ROOT, "data", "biomes.json")
	if not os.path.isfile(dst) or open(src, "rb").read() != open(dst, "rb").read():
		todo.append("data/biomes.json")
		if not args.check:
			shutil.copyfile(src, dst)

	for t in todo:
		print(("MISSING  " if args.check else "added    ") + t)
	print("%d %s" % (len(todo), "missing" if args.check else "changes"))
	return 1 if (args.check and todo) else 0


if __name__ == "__main__":
	sys.exit(main())
