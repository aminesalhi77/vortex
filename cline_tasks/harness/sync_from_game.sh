#!/usr/bin/env bash
# Refresh the harness copies from the real game (run from anywhere).
# Copies only files the harness uses. If a later task makes these files depend
# on more of the game, the harness may stop compiling; it's optional, so just
# tell the user instead of chasing it.
cd "$(dirname "$0")" || exit 2
G=../..
for f in scripts/core/constants.gd scripts/world/world_data.gd scripts/items/item_def.gd \
		scripts/items/item_registry.gd scripts/ui/ui_theme.gd data/items.json data/items_catalog.json; do
	[ -f "$G/$f" ] && cp "$G/$f" "$f" && echo "synced $f"
done
for f in "$G"/scripts/combat/*.gd; do
	[ -f "$f" ] && cp "$f" scripts/combat/ && echo "synced scripts/combat/$(basename "$f")"
done
