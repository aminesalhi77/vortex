#!/usr/bin/env python3
"""Build data/structure_loot.json for the cline_tasks_structures pack.

Run:  python3 tools/build_structure_loot.py
Then commit both this script and data/structure_loot.json.
"""
import json
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "data", "structure_loot.json")

# Valid item ids (must exist in data/items_catalog.json).
VALID_ITEMS = {
    "wooden_arrow", "torch", "copper_coin", "lesser_healing_potion",
    "iron_arrow", "swiftness_potion", "silver_coin", "copper_bow",
    "expedition_map", "surveyors_compass", "dungeon_key", "loot_bag",
    "iron_dagger", "cooked_meat", "leather", "bomb", "fallen_star",
    "feather", "feather_fall_potion", "mana_star", "feather_charm",
    "gold_coin", "well_crown", "heart_crystal", "aether_bar",
    "golden_key", "void_compass_charm", "tome_of_the_wells",
    "ancient_scroll", "chroniclers_journal", "greater_mana_potion",
    "marble", "sigil_of_ister", "voidpearl", "band_of_the_ninth_well",
    "meteorite_ore", "meteorite_bar", "meteorite_pickaxe",
    "glowing_quartz", "chamber_token",
}

# Pools from data/structures.json families' loot references.
POOLS = {
    "underground_cabin": [
        {"id": "wooden_arrow", "chance": 0.6, "min": 10, "max": 20},
        {"id": "torch", "chance": 0.5, "min": 2, "max": 5},
        {"id": "copper_coin", "chance": 0.7, "min": 10, "max": 30},
        {"id": "lesser_healing_potion", "chance": 0.3, "min": 1, "max": 1},
    ],
    "buried_vault": [
        {"id": "iron_arrow", "chance": 0.5, "min": 10, "max": 20},
        {"id": "silver_coin", "chance": 0.6, "min": 5, "max": 15},
        {"id": "dungeon_key", "chance": 0.3, "min": 1, "max": 1},
        {"id": "lesser_healing_potion", "chance": 0.4, "min": 1, "max": 1},
    ],
    "old_mine_shaft": [
        {"id": "copper_coin", "chance": 0.8, "min": 15, "max": 40},
        {"id": "wooden_arrow", "chance": 0.5, "min": 5, "max": 15},
        {"id": "torch", "chance": 0.4, "min": 2, "max": 6},
    ],
    "ruined_shrine": [
        {"id": "silver_coin", "chance": 0.5, "min": 5, "max": 15},
        {"id": "lesser_healing_potion", "chance": 0.4, "min": 1, "max": 1},
        {"id": "glowing_quartz", "chance": 0.3, "min": 3, "max": 8},
    ],
    "resonance_chapel": [
        {"id": "mana_star", "chance": 0.4, "min": 1, "max": 2},
        {"id": "silver_coin", "chance": 0.6, "min": 5, "max": 15},
        {"id": "ancient_scroll", "chance": 0.2, "min": 1, "max": 1},
    ],
    "mushroom_hermitage": [
        {"id": "cooked_meat", "chance": 0.5, "min": 1, "max": 3},
        {"id": "copper_coin", "chance": 0.7, "min": 10, "max": 30},
        {"id": "lesser_healing_potion", "chance": 0.4, "min": 1, "max": 1},
    ],
    "ash_forge": [
        {"id": "iron_arrow", "chance": 0.5, "min": 10, "max": 20},
        {"id": "bomb", "chance": 0.4, "min": 1, "max": 3},
        {"id": "copper_coin", "chance": 0.7, "min": 15, "max": 40},
    ],
    "last_camp": [
        {"id": "silver_coin", "chance": 0.6, "min": 5, "max": 15},
        {"id": "bomb", "chance": 0.3, "min": 1, "max": 3},
        {"id": "torch", "chance": 0.5, "min": 2, "max": 5},
    ],
    "durn_outskirts": [
        {"id": "copper_coin", "chance": 0.8, "min": 20, "max": 50},
        {"id": "iron_arrow", "chance": 0.5, "min": 10, "max": 20},
        {"id": "lesser_healing_potion", "chance": 0.4, "min": 1, "max": 2},
    ],
    "city_ruin": [
        {"id": "copper_coin", "chance": 0.7, "min": 15, "max": 40},
        {"id": "silver_coin", "chance": 0.5, "min": 5, "max": 15},
        {"id": "wooden_arrow", "chance": 0.6, "min": 10, "max": 30},
        {"id": "lesser_healing_potion", "chance": 0.4, "min": 1, "max": 1},
    ],
    "ruined_watchtower": [
        {"id": "wooden_arrow", "chance": 0.8, "min": 15, "max": 40},
        {"id": "torch", "chance": 0.7, "min": 3, "max": 6},
        {"id": "copper_coin", "chance": 0.8, "min": 15, "max": 50},
        {"id": "lesser_healing_potion", "chance": 0.5, "min": 1, "max": 1},
        {"id": "iron_arrow", "chance": 0.3, "min": 10, "max": 20},
        {"id": "swiftness_potion", "chance": 0.2, "min": 1, "max": 1},
        {"id": "silver_coin", "chance": 0.2, "min": 1, "max": 2},
        {"id": "copper_bow", "chance": 0.12, "min": 1, "max": 1},
        {"id": "expedition_map", "chance": 0.1, "min": 1, "max": 1},
        {"id": "surveyors_compass", "chance": 0.06, "min": 1, "max": 1},
    ],
    "bandit_camp": [
        {"id": "copper_coin", "chance": 1.0, "min": 40, "max": 120},
        {"id": "cooked_meat", "chance": 0.6, "min": 1, "max": 3},
        {"id": "leather", "chance": 0.6, "min": 2, "max": 5},
        {"id": "silver_coin", "chance": 0.5, "min": 1, "max": 5},
        {"id": "bomb", "chance": 0.3, "min": 1, "max": 3},
        {"id": "dungeon_key", "chance": 0.25, "min": 1, "max": 1},
        {"id": "loot_bag", "chance": 0.2, "min": 1, "max": 1},
        {"id": "iron_dagger", "chance": 0.12, "min": 1, "max": 1},
    ],
    "sky_shrine": [
        {"id": "fallen_star", "chance": 1.0, "min": 1, "max": 3},
        {"id": "feather", "chance": 0.8, "min": 2, "max": 6},
        {"id": "feather_fall_potion", "chance": 0.6, "min": 1, "max": 1},
        {"id": "silver_coin", "chance": 0.6, "min": 2, "max": 6},
        {"id": "mana_star", "chance": 0.2, "min": 1, "max": 1},
        {"id": "feather_charm", "chance": 0.12, "min": 1, "max": 1},
    ],
    "floating_ruins": [
        {"id": "fallen_star", "chance": 0.8, "min": 2, "max": 5},
        {"id": "gold_coin", "chance": 0.6, "min": 1, "max": 4},
        {"id": "well_crown", "chance": 0.4, "min": 1, "max": 2},
        {"id": "mana_star", "chance": 0.35, "min": 1, "max": 1},
        {"id": "heart_crystal", "chance": 0.2, "min": 1, "max": 1},
        {"id": "aether_bar", "chance": 0.2, "min": 1, "max": 3},
        {"id": "golden_key", "chance": 0.1, "min": 1, "max": 1},
        {"id": "void_compass_charm", "chance": 0.08, "min": 1, "max": 1},
        {"id": "tome_of_the_wells", "chance": 0.05, "min": 1, "max": 1},
    ],
    "ister_common": [
        {"id": "fallen_star", "chance": 1.0, "min": 1, "max": 3},
        {"id": "gold_coin", "chance": 0.6, "min": 1, "max": 3},
        {"id": "glowing_quartz", "chance": 0.5, "min": 3, "max": 8},
        {"id": "well_crown", "chance": 0.3, "min": 1, "max": 2},
        {"id": "greater_mana_potion", "chance": 0.4, "min": 1, "max": 1},
        {"id": "marble", "chance": 0.4, "min": 6, "max": 12},
    ],
    "ister_library": [
        {"id": "golden_key", "chance": 1.0, "min": 1, "max": 1},
        {"id": "ancient_scroll", "chance": 1.0, "min": 1, "max": 1},
        {"id": "tome_of_the_wells", "chance": 0.4, "min": 1, "max": 1},
        {"id": "chroniclers_journal", "chance": 0.3, "min": 1, "max": 1},
        {"id": "mana_star", "chance": 0.3, "min": 1, "max": 1},
    ],
    "ister_vault": [
        {"id": "sigil_of_ister", "chance": 1.0, "min": 1, "max": 1},
        {"id": "well_crown", "chance": 1.0, "min": 4, "max": 8},
        {"id": "voidpearl", "chance": 0.6, "min": 1, "max": 2},
        {"id": "band_of_the_ninth_well", "chance": 0.5, "min": 1, "max": 1},
        {"id": "void_compass_charm", "chance": 0.3, "min": 1, "max": 1},
    ],
    "fallen_meteorite": [
        {"id": "meteorite_ore", "chance": 1.0, "min": 8, "max": 16},
        {"id": "fallen_star", "chance": 0.8, "min": 1, "max": 3},
        {"id": "meteorite_bar", "chance": 0.4, "min": 2, "max": 4},
        {"id": "meteorite_pickaxe", "chance": 0.08, "min": 1, "max": 1},
    ],
}


def validate(pools):
    for pool_id, rows in pools.items():
        if not rows:
            raise ValueError("empty pool: %s" % pool_id)
        for row in rows:
            item_id = row["id"]
            if item_id not in VALID_ITEMS:
                raise ValueError("unknown item %r in pool %s" % (item_id, pool_id))
            chance = row.get("chance", 1.0)
            if not (0.0 <= chance <= 1.0):
                raise ValueError("bad chance %r for %s in %s" % (chance, item_id, pool_id))
            mn = row.get("min", 1)
            mx = row.get("max", mn)
            if mn < 1 or mx < mn:
                raise ValueError("bad count %d-%d for %s in %s" % (mn, mx, item_id, pool_id))


validate(POOLS)

os.makedirs(os.path.dirname(OUT), exist_ok=True)
with open(OUT, "w") as f:
    json.dump(POOLS, f, indent=2)

print("Wrote %s" % OUT)
print("Pools: %d" % len(POOLS))
