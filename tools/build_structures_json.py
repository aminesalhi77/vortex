#!/usr/bin/env python3
"""Build data/structures.json for the cline_tasks_structures pack.

Run:  python3 tools/build_structures_json.py
Then commit both this script and data/structures.json.
"""
import json
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "data", "structures.json")

# Block id aliases -> Constants names used by StructureLib.tile_of().
# These must match data/blocks_catalog.json ids.
ALIASES = {
    "obsidian": "T_OBSIDIAN_BLOCK",
    "amethyst_cluster": "T_AMETHYST",
    "coal_ore": "T_COAL",
    "copper_ore": "T_COPPER",
    "iron_ore": "T_IRON",
    "silver_ore": "T_SILVER",
    "gold_ore": "T_GOLD",
    "meteorite_ore": "T_METEORITE",
    "impossible_geometry": "T_IMPOSSIBLE",
    "fossil_deposit": "T_FOSSIL",
    "leaf": "T_LEAVES",
}

# Blueprint legend characters that are not palette materials.
CH_KEEP = " "
CH_AIR = "."
CH_BACK = "^"
CH_DOOR = "D"
CH_CHEST = "C"
CH_LOCKED = "L"
CH_RAIL = "r"

PROP_CHARS = {
    "S": "statue",
    "c": "candle",
    "w": "workbench",
    "a": "anvil",
    "f": "firepit",
    "b": "bedroll",
    "k": "bookshelf",
    "e": "emblem",
    "g": "rune_glyph",
}


def bp(rows):
    """Blueprint helper: rows as list of strings."""
    return rows


def family(where, frequency=None, count=None, styles=None, layer="surface",
           min_w=6, max_w=24, min_h=4, max_h=12, fit_window=4,
           blueprint_id=None, palettes=None, aged=None, enemies=None,
           loot=None, lock=None, sky_min=None, sky_max=None, trigger_boss=None,
           radius=None, spawn_guard=None, edge_margin=None, decay=None,
           decayable=None, holes=None, extra=None):
    f = {"where": where}
    if frequency is not None:
        f["frequency"] = frequency
    if count is not None:
        f["count"] = count
    if styles is not None:
        f["styles"] = styles
    f["layer"] = layer
    f["min_w"] = min_w
    f["max_w"] = max_w
    f["min_h"] = min_h
    f["max_h"] = max_h
    f["fit_window"] = fit_window
    if blueprint_id is not None:
        f["blueprint"] = blueprint_id
    if palettes is not None:
        f["palettes"] = palettes
    if aged is not None:
        f["aged"] = aged
    if enemies is not None:
        f["enemies"] = enemies
    if loot is not None:
        f["loot"] = loot
    if lock is not None:
        f["lock"] = lock
    if sky_min is not None:
        f["sky_min"] = sky_min
    if sky_max is not None:
        f["sky_max"] = sky_max
    if trigger_boss is not None:
        f["trigger_boss"] = trigger_boss
    if radius is not None:
        f["radius"] = radius
    if spawn_guard is not None:
        f["spawn_guard"] = spawn_guard
    if edge_margin is not None:
        f["edge_margin"] = edge_margin
    if decay is not None:
        f["decay"] = decay
    if decayable is not None:
        f["decayable"] = decayable
    if holes is not None:
        f["holes"] = holes
    if extra is not None:
        f["extra"] = extra
    return f


def palette(name, entries, extends=None, aged=None):
    p = dict(entries)
    if extends is not None:
        p["extends"] = extends
    if aged is not None:
        p["aged"] = aged
    return {name: p}


# ============================================================
#	Blueprints (ASCII art, row 0 = top)
# ============================================================

BLUEPRINTS = {
    # Underground cabin (6x9)
    "cabin": bp([
        "#..#.#",
        "#....#",
        "#.....",
        "#C...#",
        "#==..#",
        "D....#",
        "D....#",
        "D..%.#",
        "######",
    ]),

    # Buried vault (8x7)
    "vault": bp([
        "#######",
        "#.....#",
        "#..C..#",
        "#.....#",
        "D..D..#",
        "#.....#",
        "#######",
    ]),

    # Old mine shaft (10x8)
    "mineshaft": bp([
        "  ########  ",
        "  #......#  ",
        "  #..C..#  ",
        "  #......#  ",
        "D##########D",
        "  #......#  ",
        "  #......#  ",
        "  ########  ",
    ]),

    # Ruined shrine (12x9)
    "shrine": bp([
        "  #########  ",
        "  #......#  ",
        "  #...C..#  ",
        "  #......#  ",
        "  #......#  ",
        "D##########D",
        "  #......#  ",
        "  #......#  ",
        "  #########  ",
    ]),

    # Resonance chapel (10x8)
    "chapel": bp([
        "  ########  ",
        "  #......#  ",
        "  #...C..#  ",
        "  #......#  ",
        "  #......#  ",
        "D##########D",
        "  #......#  ",
        "  ########  ",
    ]),

    # Mushroom hermitage (10x8)
    "hermitage": bp([
        "  ########  ",
        "  #......#  ",
        "  #..C...#  ",
        "  #......#  ",
        "  #......#  ",
        "D##########D",
        "  #......#  ",
        "  ########  ",
    ]),

    # Ash forge (12x9)
    "forge": bp([
        "  #########  ",
        "  #......#  ",
        "  #...C..#  ",
        "  #......#  ",
        "  #..f....#  ",
        "D##########D",
        "  #......#  ",
        "  #......#  ",
        "  #########  ",
    ]),

    # Last camp (10x6)
    "last_camp": bp([
        "  ########  ",
        "  #......#  ",
        "  #..C...#  ",
        "  #......#  ",
        "D##########D",
        "  ########  ",
    ]),

    # Durn outskirts (14x10) - city modules handled by CityBuilder
    "durn_outskirts": bp([
        "  ##############  ",
        "  #..........#  ",
        "  #..........#  ",
        "  #....C....#  ",
        "  #..........#  ",
        "D##############D",
        "  #..........#  ",
        "  #..........#  ",
        "  #..........#  ",
        "  ##############  ",
    ]),

    # City ruin - first module (city_tower, 12x9)
    "city_tower": bp([
        "  #########  ",
        "  #......#  ",
        "  #...C..#  ",
        "  #......#  ",
        "  #......#  ",
        "D##########D",
        "  #......#  ",
        "  #......#  ",
        "  #########  ",
    ]),

    # City house module (city_house, 10x8)
    "city_house": bp([
        "  ########  ",
        "  #......#  ",
        "  #..C...#  ",
        "  #......#  ",
        "  #......#  ",
        "D##########D",
        "  #......#  ",
        "  ########  ",
    ]),

    # City hall module (city_hall, 14x10)
    "city_hall": bp([
        "  ##############  ",
        "  #..........#  ",
        "  #..........#  ",
        "  #....C....#  ",
        "  #..........#  ",
        "D##############D",
        "  #..........#  ",
        "  #..........#  ",
        "  #..........#  ",
        "  ##############  ",
    ]),

    # City vault module (city_vault, 12x9)
    "city_vault": bp([
        "  #########  ",
        "  #......#  ",
        "  #...L..#  ",
        "  #......#  ",
        "  #......#  ",
        "D##########D",
        "  #......#  ",
        "  #......#  ",
        "  #########  ",
    ]),

    # Ruined watchtower (6x9)
    "watchtower": bp([
        "#..#.#",
        "#....#",
        "#.....",
        "#C...#",
        "#==..#",
        "D....#",
        "D....#",
        "D..%.#",
        "######",
    ]),

    # Standing stones - procedural, no blueprint
    # (handled by p38a_structures_stones.gd build())

    # Bandit camp (10x5)
    "bandit_camp": bp([
        "  ------  ",
        "  ^....^  ",
        "  ^....^  ",
        "f.^.C..^.%",
        "uuu====uuu",
    ]),

    # Sky shrine (7x5)
    "sky_shrine": bp([
        "%%%%%%%",
        "^..*..^",
        "^.....^",
        "^c.C.c^",
        "%=====%",
    ]),

    # Floating ruins (16x10)
    "floating_ruin": bp([
        "   %%%%%%%%%%   ",
        "  %..........%  ",
        " %............% ",
        "%..............%",
        "%......C.......%",
        "%....=====.....%",
        "D..............D",
        "D..............D",
        "D.C.%........C.D",
        "================",
    ]),

    # Ister modules are procedural (city_builder), not blueprint-based
}

# ============================================================
#	Palettes (block id names from data/blocks_catalog.json)
# ============================================================

PALETTES = {
    # Underground
    "cabin_coal": palette("cabin_coal", {
        "#": "coal_ore",
        "%": "planks",
        "=": "planks",
        "-": "planks",
        "|": "wood",
        "t": "torch",
        "*": "glowing_quartz",
        "u": "gravel",
        "x": "bone_block",
        "o": "coal_ore",
        "~": "dirt",
        "aged": ["mossy_brick", "cracked_brick"],
    }),
    "vault_coal": palette("vault_coal", {
        "#": "stone_brick",
        "%": "planks",
        "=": "planks",
        "-": "planks",
        "|": "wood",
        "t": "torch",
        "*": "glowing_quartz",
        "u": "gravel",
        "x": "bone_block",
        "o": "coal_ore",
        "~": "dirt",
        "aged": ["mossy_brick", "cracked_brick"],
    }),
    "mineshaft_coal": palette("mineshaft_coal", {
        "#": "planks",
        "%": "wood",
        "=": "planks",
        "-": "planks",
        "|": "wood",
        "t": "torch",
        "*": "glowing_quartz",
        "u": "gravel",
        "x": "bone_block",
        "o": "coal_ore",
        "~": "dirt",
    }),
    "shrine_coal": palette("shrine_coal", {
        "#": "stone_brick",
        "%": "planks",
        "=": "planks",
        "-": "planks",
        "|": "wood",
        "t": "torch",
        "*": "glowing_quartz",
        "u": "gravel",
        "x": "bone_block",
        "o": "coal_ore",
        "~": "dirt",
        "aged": ["mossy_brick", "cracked_brick"],
    }),
    "chapel_coal": palette("chapel_coal", {
        "#": "marble",
        "%": "planks",
        "=": "planks",
        "-": "planks",
        "|": "wood",
        "t": "torch",
        "*": "glowing_quartz",
        "u": "gravel",
        "x": "bone_block",
        "o": "coal_ore",
        "~": "dirt",
        "aged": ["cracked_brick", "limestone"],
    }),
    "hermitage_coal": palette("hermitage_coal", {
        "#": "planks",
        "%": "wood",
        "=": "planks",
        "-": "planks",
        "|": "wood",
        "t": "torch",
        "*": "glowing_quartz",
        "u": "gravel",
        "x": "bone_block",
        "o": "coal_ore",
        "~": "dirt",
    }),
    "forge_coal": palette("forge_coal", {
        "#": "stone_brick",
        "%": "wood",
        "=": "planks",
        "-": "planks",
        "|": "wood",
        "t": "torch",
        "*": "glowing_quartz",
        "u": "gravel",
        "x": "bone_block",
        "o": "coal_ore",
        "~": "dirt",
        "aged": ["cracked_brick"],
    }),
    "last_camp_coal": palette("last_camp_coal", {
        "#": "planks",
        "%": "wood",
        "=": "planks",
        "-": "planks",
        "|": "wood",
        "t": "torch",
        "*": "glowing_quartz",
        "u": "gravel",
        "x": "bone_block",
        "o": "coal_ore",
        "~": "dirt",
    }),

    # Durn outskirts
    "durn_stone_brick": palette("durn_stone_brick", {
        "#": "stone_brick",
        "%": "planks",
        "=": "planks",
        "-": "planks",
        "|": "wood",
        "t": "torch",
        "*": "glowing_quartz",
        "u": "gravel",
        "x": "bone_block",
        "o": "coal_ore",
        "~": "dirt",
        "aged": ["mossy_brick", "cracked_brick"],
    }),

    # City styles (city_ister for Ister, others for city ruin)
    "city_aldren": palette("city_aldren", {
        "#": "stone_brick",
        "%": "planks",
        "=": "planks",
        "-": "planks",
        "|": "wood",
        "t": "torch",
        "*": "glowing_quartz",
        "u": "gravel",
        "x": "bone_block",
        "o": "coal_ore",
        "~": "dirt",
        "aged": ["mossy_brick", "cracked_brick"],
    }),
    "city_brisk": palette("city_brisk", {
        "#": "granite",
        "%": "slate",
        "=": "slate",
        "-": "planks",
        "|": "wood",
        "t": "torch",
        "*": "glowing_quartz",
        "u": "gravel",
        "x": "bone_block",
        "o": "coal_ore",
        "~": "dirt",
        "aged": ["cracked_brick", "slate"],
    }),
    "city_corvel": palette("city_corvel", {
        "#": "limestone",
        "%": "planks",
        "=": "planks",
        "-": "planks",
        "|": "wood",
        "t": "torch",
        "*": "glowing_quartz",
        "u": "gravel",
        "x": "bone_block",
        "o": "coal_ore",
        "~": "dirt",
        "aged": ["mossy_brick"],
    }),
    "city_esmer": palette("city_esmer", {
        "#": "planks",
        "%": "wood",
        "=": "planks",
        "-": "planks",
        "|": "wood",
        "t": "torch",
        "*": "glowing_quartz",
        "u": "gravel",
        "x": "bone_block",
        "o": "coal_ore",
        "~": "dirt",
    }),
    "city_fenn": palette("city_fenn", {
        "#": "sandstone",
        "%": "planks",
        "=": "planks",
        "-": "planks",
        "|": "wood",
        "t": "torch",
        "*": "glowing_quartz",
        "u": "gravel",
        "x": "bone_block",
        "o": "coal_ore",
        "~": "dirt",
        "aged": ["hardened_sand"],
    }),
    "city_galt": palette("city_galt", {
        "#": "ice_stone",
        "%": "planks",
        "=": "planks",
        "-": "planks",
        "|": "wood",
        "t": "torch",
        "*": "glowing_quartz",
        "u": "gravel",
        "x": "bone_block",
        "o": "coal_ore",
        "~": "dirt",
        "aged": ["ice", "cracked_brick"],
    }),
    "city_hesk": palette("city_hesk", {
        "#": "stone_brick",
        "%": "planks",
        "=": "planks",
        "-": "planks",
        "|": "wood",
        "t": "torch",
        "*": "glowing_quartz",
        "u": "gravel",
        "x": "bone_block",
        "o": "coal_ore",
        "~": "dirt",
        "aged": ["mossy_brick", "cracked_brick"],
    }),
    "city_ister": palette("city_ister", {
        "#": ["skystone_brick", "marble"],
        "%": "voidstone",
        "=": ["marble", "skystone"],
        "-": "planks",
        "|": "wood",
        "t": "torch",
        "*": ["sunglass", "torch"],
        "u": "marble",
        "x": "bone_block",
        "o": "coal_ore",
        "~": ["skystone", "stone"],
        "aged": ["cracked_brick", "limestone"],
    }),

    # Surface
    "tower_coast": palette("tower_coast", {
        "#": "limestone",
        "%": "planks",
        "=": "planks",
        "-": "planks",
        "|": "wood",
        "t": "torch",
        "*": "glowing_quartz",
        "u": "gravel",
        "x": "bone_block",
        "o": "coal_ore",
        "~": "dirt",
        "aged": ["moss_stone"],
    }),
    "tower_crags": palette("tower_crags", {
        "#": "granite",
        "%": "slate",
        "=": "slate",
        "-": "planks",
        "|": "wood",
        "t": "torch",
        "*": "glowing_quartz",
        "u": "gravel",
        "x": "bone_block",
        "o": "coal_ore",
        "~": "dirt",
        "aged": ["cracked_brick", "slate"],
    }),
    "tower_dunes": palette("tower_dunes", {
        "#": "sandstone",
        "%": "planks",
        "=": "planks",
        "-": "planks",
        "|": "wood",
        "t": "torch",
        "*": "glowing_quartz",
        "u": "gravel",
        "x": "bone_block",
        "o": "coal_ore",
        "~": "dirt",
        "aged": ["hardened_sand"],
    }),
    "tower_frost": palette("tower_frost", {
        "#": "ice_stone",
        "%": "planks",
        "=": "planks",
        "-": "planks",
        "|": "wood",
        "t": "torch",
        "*": "glowing_quartz",
        "u": "gravel",
        "x": "bone_block",
        "o": "coal_ore",
        "~": "dirt",
        "aged": ["ice", "cracked_brick"],
    }),
    "tower_mire": palette("tower_mire", {
        "#": "planks",
        "%": "wood",
        "=": "planks",
        "-": "planks",
        "|": "wood",
        "t": "torch",
        "*": "glowing_quartz",
        "u": "gravel",
        "x": "bone_block",
        "o": "coal_ore",
        "~": "dirt",
        "aged": ["mud"],
    }),
    "tower_verdant": palette("tower_verdant", {
        "#": "stone_brick",
        "%": "planks",
        "=": "planks",
        "-": "planks",
        "|": "wood",
        "t": "torch",
        "*": "glowing_quartz",
        "u": "gravel",
        "x": "bone_block",
        "o": "coal_ore",
        "~": "dirt",
        "aged": ["mossy_brick", "cracked_brick"],
    }),
    "tower_wildwood": palette("tower_wildwood", {
        "#": "planks",
        "%": "wood",
        "=": "planks",
        "-": "planks",
        "|": "wood",
        "t": "torch",
        "*": "glowing_quartz",
        "u": "gravel",
        "x": "bone_block",
        "o": "coal_ore",
        "~": "dirt",
        "aged": ["moss_stone"],
    }),

    # Stones
    "stones_granite": palette("stones_granite", {
        "#": "granite",
        "%": "slate",
        "=": "planks",
        "-": "planks",
        "|": "wood",
        "t": "torch",
        "*": "glowing_quartz",
        "u": "gravel",
        "x": "bone_block",
        "o": "coal_ore",
        "~": "dirt",
    }),
    "stones_limestone": palette("stones_limestone", {
        "#": "limestone",
        "%": "marble",
        "=": "planks",
        "-": "planks",
        "|": "wood",
        "t": "torch",
        "*": "glowing_quartz",
        "u": "gravel",
        "x": "bone_block",
        "o": "coal_ore",
        "~": "dirt",
    }),

    # Sky
    "sky": palette("sky", {
        "#": ["skystone_brick", "marble"],
        "%": ["skystone_brick", "marble"],
        "=": ["skystone", "marble"],
        "-": "planks",
        "|": "wood",
        "t": "torch",
        "*": ["sunglass", "torch"],
        "u": "gravel",
        "x": "bone_block",
        "o": "coal_ore",
        "~": "dirt",
        "aged": ["limestone"],
    }),

    # Floating ruins
    "city_ister_ruin": palette("city_ister_ruin", {
        "#": ["skystone_brick", "marble"],
        "%": "voidstone",
        "=": "marble",
        "-": "planks",
        "|": "wood",
        "t": "torch",
        "*": ["sunglass", "voidstone"],
        "u": "marble",
        "x": "bone_block",
        "o": "coal_ore",
        "~": ["skystone", "stone"],
        "aged": ["cracked_brick", "limestone"],
    }),
}

# ============================================================
#	Families
# ============================================================

FAMILIES = {
    # --- Underground families ---

    "underground_cabin": family(
        where="underground", layer="stonebeds",
        frequency=0.8, min_w=6, max_w=12, min_h=6, max_h=10,
        palettes=["cabin_coal"], loot="underground_cabin",
        enemies=[{"id": "slimeling", "chance": 0.6, "min": 1, "max": 2}],
    ),

    "buried_vault": family(
        where="underground", layer="stonebeds",
        frequency=0.5, min_w=8, max_w=16, min_h=6, max_h=10,
        palettes=["vault_coal"], loot="buried_vault", lock="dungeon_key",
        enemies=[{"id": "pale_echo", "chance": 0.4, "min": 1, "max": 2}],
    ),

    "old_mine_shaft": family(
        where="underground", layer="stonebeds",
        frequency=1.2, min_w=10, max_w=20, min_h=6, max_h=12,
        palettes=["mineshaft_coal"], loot="old_mine_shaft",
        enemies=[{"id": "slimeling", "chance": 0.5, "min": 1, "max": 3}],
    ),

    "ruined_shrine": family(
        where="every_layer", frequency=0.6, min_w=12, max_w=20, min_h=8, max_h=12,
        palettes=["shrine_coal"], loot="ruined_shrine",
        enemies=[{"id": "pale_echo", "chance": 0.3, "min": 1, "max": 1}],
    ),

    "resonance_chapel": family(
        where="crystal_caverns", frequency=0.4, min_w=10, max_w=16, min_h=8, max_h=10,
        palettes=["chapel_coal"], loot="resonance_chapel",
        enemies=[{"id": "void_wisp", "chance": 0.5, "min": 1, "max": 2}],
    ),

    "mushroom_hermitage": family(
        where="fungal_deeps", frequency=0.5, min_w=10, max_w=16, min_h=6, max_h=10,
        palettes=["hermitage_coal"], loot="mushroom_hermitage",
        enemies=[{"id": "fungal_sprout", "chance": 0.4, "min": 1, "max": 2}],
    ),

    "ash_forge": family(
        where="ash_halls", frequency=0.5, min_w=12, max_w=18, min_h=8, max_h=10,
        palettes=["forge_coal"], loot="ash_forge",
        enemies=[{"id": "ash_guardian", "chance": 0.6, "min": 1, "max": 2}],
    ),

    "last_camp": family(
        where="the_mouth", frequency=0.3, min_w=10, max_w=14, min_h=5, max_h=7,
        palettes=["last_camp_coal"], loot="last_camp",
        enemies=[{"id": "void_stalker", "chance": 0.7, "min": 1, "max": 2}],
    ),

    "durn_outskirts": family(
        where="stonebeds", frequency=1.0, count={"small": 2, "medium": 3, "large": 4},
        min_w=14, max_w=24, min_h=8, max_h=12,
        palettes=["durn_stone_brick"], loot="durn_outskirts",
        enemies=[{"id": "durn_guard", "chance": 0.8, "min": 1, "max": 2}],
    ),

    # --- Surface families ---

    "city_ruin": family(
        where="surface", frequency=0.15, count={"small": 7, "medium": 7, "large": 7},
        min_w=10, max_w=14, min_h=6, max_h=10,
        styles=["city_aldren", "city_brisk", "city_corvel", "city_esmer", "city_fenn", "city_galt", "city_hesk"],
        palettes=["city_aldren", "city_brisk", "city_corvel", "city_esmer", "city_fenn", "city_galt", "city_hesk"],
        loot="city_ruin",
        enemies=[{"id": "pale_echo", "chance": 0.5, "min": 1, "max": 2}],
    ),

    "ruined_watchtower": family(
        where="surface", frequency=0.6,
        min_w=6, max_w=6, min_h=9, max_h=9,
        palettes=["tower_coast", "tower_crags", "tower_dunes", "tower_frost", "tower_mire", "tower_verdant", "tower_wildwood"],
        loot="ruined_watchtower",
        enemies=[{"id": "bramble_archer", "chance": 0.4, "min": 1, "max": 1}],
    ),

    "standing_stones": family(
        where="surface", frequency=0.35,
        min_w=20, max_w=28, min_h=1, max_h=1,
        palettes=["stones_granite", "stones_limestone"],
        enemies=[],
    ),

    "bandit_camp": family(
        where="surface", frequency=0.45, spawn_guard=400,
        min_w=10, max_w=10, min_h=5, max_h=5,
        palettes=["bandit"], loot="bandit_camp",
        enemies=[{"id": "roadside_bandit", "chance": 1.0, "min": 1, "max": 2},
                 {"id": "bandit_chief", "chance": 0.2, "min": 1, "max": 1}],
    ),

    # --- Sky families ---

    "sky_shrine": family(
        where="sky", frequency=0.35, spawn_guard=300,
        sky_min=55, sky_max=110,
        min_w=7, max_w=7, min_h=5, max_h=5,
        palettes=["sky"], loot="sky_shrine",
        enemies=[],
    ),

    "floating_ruins": family(
        where="sky", frequency=0.12, spawn_guard=500, edge_margin=500,
        sky_min=70, sky_max=130,
        min_w=16, max_w=16, min_h=10, max_h=10,
        palettes=["city_ister_ruin"], loot="floating_ruins",
        enemies=[{"id": "afterimage", "chance": 0.7, "min": 1, "max": 2}],
    ),

    "ister_ascendant": family(
        where="sky", frequency=0.0,  # once per world, not frequency-based
        count={"small": 1, "medium": 1, "large": 1},
        spawn_guard=1200, edge_margin=1200,
        sky_min=80, sky_max=110,
        min_w=60, max_w=72, min_h=24, max_h=30,
        palettes=["city_ister"], loot="ister_common", lock="golden_key",
        enemies=[{"id": "afterimage", "chance": 1.0, "min": 1, "max": 2},
                 {"id": "pale_echo", "chance": 0.5, "min": 1, "max": 1}],
        trigger_boss="buried_king",
    ),

    # --- Runtime (not worldgen) ---
    "fallen_meteorite": family(
        where="surface", frequency=0.0,  # runtime only
        trigger_boss="buried_king",
        radius=[3, 5], spawn_guard=400, edge_margin=300,
        loot="fallen_meteorite",
    ),
}

# ============================================================
#	Loot pools
# ============================================================

LOOT_POOLS = {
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

# ============================================================
#	Build the JSON
# ============================================================

data = {
    "families": FAMILIES,
    "blueprints": BLUEPRINTS,
    "palettes": PALETTES,
    "loot": LOOT_POOLS,
}

os.makedirs(os.path.dirname(OUT), exist_ok=True)
with open(OUT, "w") as f:
    json.dump(data, f, indent=2)

print("Wrote %s" % OUT)
print("Families: %d" % len(FAMILIES))
print("Blueprints: %d" % len(BLUEPRINTS))
print("Palettes: %d" % len(PALETTES))
print("Loot pools: %d" % len(LOOT_POOLS))
