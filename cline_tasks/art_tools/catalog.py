"""The Vortex item catalog: ids, names, stats, lore lines and icon recipes.

python3 catalog.py <out_dir>
  -> <out_dir>/icons/<id>.png (32x32), <out_dir>/items_catalog.json,
     <out_dir>/sheets/<category>.png (preview sheets)
"""
import json
import os
import sys
from functools import partial

from PIL import Image

import lib as L
from mats import add, ramp
from pixr import MATS, Mat, sheet

# extra materials used only here
add('apple_green', '#7ac83a', 'liquid')
MATS['fire_blue'] = Mat(['#0a2a7a', '#1a50c4', '#2a8af0', '#5ac4ff', '#a8eaff', '#f0fcff'], emissive=True)
MATS['fire_violet'] = Mat(['#2a0a5a', '#5a1aa8', '#8b5cf6', '#b48aff', '#dcc4ff', '#faf4ff'], emissive=True)
MATS['fire_green'] = Mat(['#0a3a14', '#1a7a2a', '#3ac84a', '#7af07a', '#c4ffb0', '#f4fff0'], emissive=True)
for n, c in (('glass_red', '#e05a6a'), ('glass_blue', '#4a7ae8'), ('glass_violet', '#9a6ae8'), ('glass_green', '#5ac86a')):
    MATS[n] = Mat(ramp(c, light=0.95), spec=1.3, shine=60, ambient=0.45, diffuse=0.55)
add('sandstone', '#d8b880', 'matte', noise=0.12, noise_scale=0.6, stretch=5)
add('cloth_brown', '#8a5a34', 'soft', noise=0.06)

# ------------------------------------------------------------------ tiers
TIERS = [
    # prefix, display, metal, handle, gem, stone of its ore, flavour
    ('wooden', 'Wooden', 'wood', 'wood', 'amber', 'stone', 'Simple and honest. Every descent starts here.'),
    ('copper', 'Copper', 'copper', 'wood', 'topaz', 'stone', 'Warm metal from the topsoil, soft but willing.'),
    ('iron', 'Iron', 'iron', 'darkwood', 'sapphire', 'stone', 'Forged from Stonebeds iron. It rings when struck.'),
    ('gold', 'Gold', 'gold', 'darkwood', 'ruby', 'stone', 'Soft, bright, and tougher than it has any right to be.'),
    ('crystal', 'Crystal', 'crystal', 'darkwood', 'crystal', 'stone', 'Hums faintly, like a voice behind glass.'),
    ('sporesteel', 'Sporesteel', 'sporesteel', 'fungalwood', 'jade', 'spore_soil', 'Grown, not forged, in the Fungal Deeps.'),
    ('obsidian', 'Obsidian', 'obsidian', 'ashwood', 'amethyst', 'basalt', 'Black glass from the edge of the Ash Halls.'),
    ('emberite', 'Emberite', 'emberite', 'ashwood', 'amber', 'basalt', 'Still warm. It has never once cooled.'),
    ('vortexium', 'Vortexium', 'vortexium', 'darkwood', 'voidpearl', 'basalt', 'It pulls gently at the air, toward the deep.'),
]
SWORD_DMG = [5, 8, 11, 14, 18, 22, 26, 31, 38]
TOOL_POWER = [1.6, 2.2, 3.0, 4.0, 5.0, 6.0, 7.2, 8.5, 10.0]
ARMOR_DEF = [1, 2, 3, 4, 5, 6, 7, 8, 10]

ITEMS = []


def item(id_, name, category, draw, desc, **extra):
    entry = {'id': id_, 'name': name, 'category': category, 'desc': desc}
    entry.update(extra)
    entry['_draw'] = draw
    ITEMS.append(entry)


# ------------------------------------------------------------------ tiered gear
for t, (pre, disp, metal, handle, gem, _, flav) in enumerate(TIERS):
    tier = t + 1
    guard = 'gold' if metal not in ('gold',) else 'iron'
    wrap = 'leather'
    head = metal
    item(f'{pre}_pickaxe', f'{disp} Pickaxe', 'tool', partial(L.pickaxe, head, handle, wrap), flav,
         stack_size=1, tool_kind='pickaxe', tool_power=TOOL_POWER[t], tool_tier=tier, tier=tier)
    item(f'{pre}_axe', f'{disp} Axe', 'tool', partial(L.axe, head if metal != 'wood' else 'iron', handle, wrap), flav,
         stack_size=1, tool_kind='axe', tool_power=round(TOOL_POWER[t] * 1.1, 2), tool_tier=tier, tier=tier)
    item(f'{pre}_hammer', f'{disp} Hammer', 'tool', partial(L.hammer, head, handle, wrap), flav + ' Knocks down walls.',
         stack_size=1, tool_kind='hammer', tool_power=TOOL_POWER[t], tool_tier=tier, tier=tier)
    item(f'{pre}_sword', f'{disp} Sword', 'weapon', partial(L.sword, head, guard if metal != 'wood' else 'wood'), flav,
         stack_size=1, tool_kind='sword', damage=SWORD_DMG[t], tier=tier)
    item(f'{pre}_dagger', f'{disp} Dagger', 'weapon', partial(L.dagger, head, 'leather' if tier < 4 else guard), 'Quick and close. ' + flav,
         stack_size=1, tool_kind='sword', damage=round(SWORD_DMG[t] * 0.7), attack_speed=1.6, tier=tier)
    item(f'{pre}_spear', f'{disp} Spear', 'weapon', partial(L.spear, head, handle), 'Keeps the dark at arm\'s length. ' + flav,
         stack_size=1, tool_kind='spear', damage=round(SWORD_DMG[t] * 0.95), reach=3, tier=tier)
    item(f'{pre}_mace', f'{disp} Mace', 'weapon', partial(L.mace, head, handle), 'Heavy, slow, final. ' + flav,
         stack_size=1, tool_kind='sword', damage=round(SWORD_DMG[t] * 1.3), attack_speed=0.7, tier=tier)
    item(f'{pre}_bow', f'{disp} Bow', 'weapon',
         partial(L.bow, 'wood' if metal == 'wood' else head, 'string', 'leather', None if metal == 'wood' else guard),
         'Fires arrows. ' + flav, stack_size=1, tool_kind='bow', damage=round(SWORD_DMG[t] * 0.85), tier=tier)
    item(f'{pre}_staff', f'{disp} Staff', 'weapon', partial(L.staff, gem, 'darkwood' if handle == 'wood' else handle, guard if metal == 'wood' else metal),
         'Channels the Well\'s hum into force. ' + flav, stack_size=1, tool_kind='staff', damage=round(SWORD_DMG[t] * 1.1), mana_cost=4 + tier, tier=tier)
    item(f'{pre}_wand', f'{disp} Wand', 'weapon', partial(L.wand, gem, handle, guard if metal == 'wood' else metal),
         'A small spark of something older. ' + flav, stack_size=1, tool_kind='wand', damage=round(SWORD_DMG[t] * 0.8), mana_cost=2 + tier // 2, tier=tier)
    item(f'{pre}_arrow', f'{disp} Arrow', 'ammo', partial(L.arrows, head if metal != 'wood' else 'stone', 'wood'), 'Arrows for any bow. ' + flav,
         stack_size=999, damage=2 + tier, tier=tier)
    item(f'{pre}_throwing_knife', f'{disp} Throwing Knife', 'weapon', partial(L.throwing_knives, head if metal != 'wood' else 'stone'), 'Thrown, then picked up again. ' + flav,
         stack_size=99, tool_kind='thrown', damage=round(SWORD_DMG[t] * 0.6), tier=tier)
    armor_mat = 'leather' if metal == 'wood' else metal
    set_name = 'Leather' if metal == 'wood' else disp
    set_id = 'leather' if metal == 'wood' else pre
    crest = [None, 'cloth_red', 'cloth_red', 'cloth_purple', 'cloth_teal', 'cloth_green', 'cloth_black', None, 'cloth_purple'][t]
    horns = 'basalt' if pre == 'emberite' else ('bone_m' if pre == 'obsidian' else None)
    trim = 'gold' if metal not in ('gold', 'wood') else ('iron' if metal == 'gold' else 'leather')
    item(f'{set_id}_helmet', f'{set_name} Helmet', 'armor', partial(L.helmet, armor_mat, crest, horns, 'slot' if t % 2 else 'bar'), flav,
         stack_size=1, slot='head', defense=ARMOR_DEF[t], tier=tier)
    item(f'{set_id}_chestplate', f'{set_name} Chestplate' if metal != 'wood' else 'Leather Tunic', 'armor', partial(L.chestplate, armor_mat, trim), flav,
         stack_size=1, slot='body', defense=round(ARMOR_DEF[t] * 1.6), tier=tier)
    item(f'{set_id}_leggings', f'{set_name} Leggings', 'armor', partial(L.leggings, armor_mat, 'leather' if metal != 'wood' else 'cloth_brown', trim), flav,
         stack_size=1, slot='legs', defense=round(ARMOR_DEF[t] * 1.2), tier=tier)
    item(f'{set_id}_boots', f'{set_name} Boots', 'armor', partial(L.boots, armor_mat, 'leather' if metal != 'wood' else 'darkwood', trim if metal != 'wood' else None), flav,
         stack_size=1, slot='feet', defense=max(1, round(ARMOR_DEF[t] * 0.6)), tier=tier)
    item(f'{pre}_shield', f'{disp} Shield', 'armor',
         partial(L.shield, 'wood' if metal == 'wood' else metal, 'iron' if metal in ('wood', 'copper') else guard, guard if metal != 'wood' else 'iron', None if t < 3 else gem),
         'Blocks part of every hit taken from the front. ' + flav, stack_size=1, slot='offhand', defense=ARMOR_DEF[t], tier=tier)

# ------------------------------------------------------------------ ores, bars, coins
ORES = [
    ('copper_ore', 'Copper Ore', 'copper', 'stone', 1, 'Copper flecks in topsoil rock.'),
    ('iron_ore', 'Iron Ore', 'iron', 'stone', 1, 'Heavy grey veins from the Stonebeds.'),
    ('silver_ore', 'Silver Ore', 'silver', 'stone', 2, 'Bright as moonlight, cold as a cave pool.'),
    ('gold_ore', 'Gold Ore', 'gold', 'stone', 2, 'The old cities paved roads with this.'),
    ('crystal_ore', 'Crystal Ore', 'crystal', 'stone', 3, 'The Chronicler says these are frozen voices.'),
    ('sporesteel_ore', 'Sporesteel Ore', 'sporesteel', 'spore_soil', 4, 'Metal threaded through living fungus.'),
    ('emberite_ore', 'Emberite Ore', 'emberite', 'basalt', 6, 'Glows in the dark. Warm to the touch.'),
    ('vortexium_ore', 'Vortexium Ore', 'vortexium', 'basalt', 8, 'Found only near the Mouth. It hums.'),
]
for id_, name, m, stone, need, desc in ORES:
    item(id_, name, 'ore', partial(L.ore_chunk, m, stone), desc, stack_size=999, min_tier=need)
item('coal', 'Coal', 'material', partial(L.ore_chunk, 'coal', 'basalt'), 'Fuel for furnaces and torches.', stack_size=999)
for id_, name, m, desc in [
    ('copper_bar', 'Copper Bar', 'copper', 'Smelted from 3 copper ore.'),
    ('iron_bar', 'Iron Bar', 'iron', 'Smelted from 3 iron ore.'),
    ('silver_bar', 'Silver Bar', 'silver', 'Smelted from 3 silver ore.'),
    ('gold_bar', 'Gold Bar', 'gold', 'Smelted from 3 gold ore.'),
    ('sporesteel_bar', 'Sporesteel Bar', 'sporesteel', 'It still grows, very slowly.'),
    ('obsidian_bar', 'Obsidian Ingot', 'obsidian', 'Obsidian fused with iron in a hot forge.'),
    ('emberite_bar', 'Emberite Bar', 'emberite', 'Smelted in lava. Do not hold it long.'),
    ('vortexium_bar', 'Vortexium Bar', 'vortexium', 'The last metal. It wants to go down.'),
]:
    item(id_, name, 'material', partial(L.ingot, m), desc, stack_size=999)
item('gold_bar_stack', 'Stack of Gold Bars', 'material', partial(L.ingot_stack, 'gold'), 'A merchant\'s dream. Worth a small fortune.', stack_size=99)
for id_, name, m, emb, desc in [
    ('copper_coin', 'Copper Coin', 'copper', None, 'Small change. 100 make a silver.'),
    ('silver_coin', 'Silver Coin', 'silver', None, 'Common coin of the surface towns.'),
    ('gold_coin', 'Gold Coin', 'gold', None, 'Stamped with a city that no longer exists.'),
    ('well_crown', 'Well Crown', 'gold', 'vortexium', 'Coin of the nine cities. Merchants whisper when they see one.'),
]:
    item(id_, name, 'coin', partial(L.coin, m, emb), desc, stack_size=999)

# ------------------------------------------------------------------ gems & jewellery
GEMS = [('ruby', 'Ruby', 0), ('emerald', 'Emerald', 2), ('sapphire', 'Sapphire', 1), ('amethyst', 'Amethyst', 0),
        ('topaz', 'Topaz', 2), ('diamond', 'Diamond', 1), ('onyx', 'Onyx', 2), ('jade', 'Jade', 1),
        ('aquamarine', 'Aquamarine', 0), ('amber', 'Amber', 1), ('voidpearl', 'Void Pearl', 1)]
for g, name, cut in GEMS:
    item(g, name, 'gem', partial(L.gem, g, cut), 'A cut gem. Used in jewellery, staffs and trade.', stack_size=99)
item('crystal_shard', 'Crystal Shard', 'material', partial(L.gem, 'crystal', 3), 'A splinter of a frozen voice.', stack_size=999)
RINGS = [('ruby_ring', 'Ruby Ring', 'gold', 'ruby', '+20 max health.'),
         ('sapphire_ring', 'Sapphire Ring', 'silver', 'sapphire', '+20 max mana.'),
         ('emerald_ring', 'Emerald Ring', 'gold', 'emerald', 'Slowly regenerate health.'),
         ('topaz_ring', 'Topaz Ring', 'gold', 'topaz', '+10% mining speed.'),
         ('amethyst_ring', 'Amethyst Ring', 'silver', 'amethyst', 'Stress builds 15% slower underground.'),
         ('diamond_ring', 'Diamond Ring', 'silver', 'diamond', '+4 defense.'),
         ('onyx_ring', 'Onyx Ring', 'iron', 'onyx', '+8% damage at night.'),
         ('band_of_the_ninth_well', 'Band of the Ninth Well', 'vortexium', 'voidpearl', 'Hear the Vortex. Reveals nearby Wells.')]
for id_, name, band, g, desc in RINGS:
    item(id_, name, 'accessory', partial(L.ring, band, g), desc, stack_size=1, slot='accessory')
AMULETS = [('amulet_of_warmth', 'Amulet of Warmth', 'gold', 'amber', 'Keeps the cold of the deep away.'),
           ('amulet_of_breath', 'Amulet of Breath', 'silver', 'aquamarine', 'Breathe longer under water.'),
           ('amulet_of_the_lantern', 'Amulet of the Lantern', 'gold', 'topaz', 'Gives off a soft light.'),
           ('amulet_of_iron_skin', 'Amulet of Iron Skin', 'iron', 'onyx', '+3 defense.'),
           ('chroniclers_locket', 'Chronicler\'s Locket', 'gold', 'crystal', 'Holds a voice that is not yours.'),
           ('heart_of_vael', 'Heart of Vael', 'vortexium', 'ruby', 'Legendary. The first city\'s last ember.')]
for id_, name, chain, g, desc in AMULETS:
    item(id_, name, 'accessory', partial(L.amulet, chain, g), desc, stack_size=1, slot='accessory')
CHARMS = [('miners_charm', 'Miner\'s Charm', 'stone', 'topaz', '+1 mining reach.'),
          ('climbers_charm', 'Climber\'s Charm', 'wood', 'jade', 'Cling to walls briefly.'),
          ('feather_charm', 'Feather Charm', 'feather', 'diamond', 'Fall slowly. No fall damage.'),
          ('spore_ward', 'Spore Ward', 'sporesteel', 'emerald', 'Immune to spore poison.'),
          ('ember_ward', 'Ember Ward', 'emberite', 'amber', 'Lava burns less.'),
          ('void_compass_charm', 'Void Charm', 'obsidian', 'voidpearl', 'Points toward the nearest Well.')]
for id_, name, m, g, desc in CHARMS:
    item(id_, name, 'accessory', partial(L.charm, m, g), desc, stack_size=1, slot='accessory')

# ------------------------------------------------------------------ potions
POTIONS = [
    ('lesser_healing_potion', 'Lesser Healing Potion', L.vial, 'liq_red', 'Restores 40 health.', dict(heal=40)),
    ('healing_potion', 'Healing Potion', L.flask, 'redliquid', 'Restores 80 health.', dict(heal=80)),
    ('greater_healing_potion', 'Greater Healing Potion', L.big_flask, 'liq_red', 'Restores 160 health.', dict(heal=160)),
    ('mana_potion', 'Mana Potion', L.flask, 'liq_blue', 'Restores 60 mana.', dict(mana=60)),
    ('greater_mana_potion', 'Greater Mana Potion', L.big_flask, 'liq_blue', 'Restores 150 mana.', dict(mana=150)),
    ('crystal_tonic', 'Crystal Tonic', L.vial, 'liq_cyan', 'Restores health and mana a little.', dict(heal=30, mana=30)),
    ('swiftness_potion', 'Swiftness Potion', L.bottle, 'liq_lime', '+25% movement speed for 4 minutes.', dict(effect='swift', duration=240)),
    ('ironskin_potion', 'Ironskin Potion', L.bottle, 'liq_silver', '+8 defense for 5 minutes.', dict(effect='ironskin', duration=300)),
    ('regeneration_potion', 'Regeneration Potion', L.flask, 'liq_pink', 'Regenerate health for 5 minutes.', dict(effect='regen', duration=300)),
    ('night_sight_potion', 'Night Sight Potion', L.vial, 'liq_teal', 'See in the dark for 4 minutes.', dict(effect='night_sight', duration=240)),
    ('mining_potion', 'Mining Potion', L.bottle, 'liq_orange', '+25% mining speed for 5 minutes.', dict(effect='mining', duration=300)),
    ('fire_ward_potion', 'Fire Ward Potion', L.flask, 'liq_orange', 'Immune to burning for 3 minutes.', dict(effect='fire_ward', duration=180)),
    ('antidote', 'Antidote', L.vial, 'liq_green', 'Cures poison and spores.', dict(effect='cure_poison')),
    ('warmth_potion', 'Warmth Potion', L.bottle, 'liq_red', 'Ignore the cold for 6 minutes.', dict(effect='warmth', duration=360)),
    ('calm_draught', 'Calm Draught', L.flask, 'liq_violet', 'Lowers Stress by 50.', dict(stress=-50)),
    ('feather_fall_potion', 'Feather Fall Potion', L.vial, 'liq_white', 'Fall slowly for 5 minutes.', dict(effect='feather_fall', duration=300)),
    ('spelunker_potion', 'Spelunker Potion', L.bottle, 'liq_gold', 'Ores glow through rock for 5 minutes.', dict(effect='spelunker', duration=300)),
    ('strength_potion', 'Strength Potion', L.big_flask, 'liq_brown', '+15% melee damage for 4 minutes.', dict(effect='strength', duration=240)),
    ('hunter_potion', 'Hunter Potion', L.vial, 'liq_yellow', 'See enemies through walls for 4 minutes.', dict(effect='hunter', duration=240)),
    ('gills_potion', 'Gills Potion', L.bottle, 'liq_cyan', 'Breathe under water for 4 minutes.', dict(effect='gills', duration=240)),
    ('shine_potion', 'Shine Potion', L.flask, 'liq_yellow', 'You glow softly for 5 minutes.', dict(effect='shine', duration=300)),
    ('recall_potion', 'Recall Potion', L.big_flask, 'liq_violet', 'Return to your spawn point.', dict(effect='recall')),
    ('well_water', 'Well Water', L.vial, 'liq_black', 'Drawn from a Well. Something moves inside.', dict(effect='vision', duration=60)),
]
for id_, name, shape, liq, desc, extra in POTIONS:
    item(id_, name, 'potion', partial(shape, liq), desc, stack_size=30, **extra)

# ------------------------------------------------------------------ food
FOOD = [
    ('apple', 'Apple', partial(L.apple, 'apple'), 'Crisp. Restores 15 hunger.', 15),
    ('green_apple', 'Green Apple', partial(L.apple, 'apple_green'), 'Sour. Restores 15 hunger.', 15),
    ('golden_apple', 'Golden Apple', partial(L.apple, 'gold'), 'Grown on a tree that once stood at a Well.', 40),
    ('red_berries', 'Red Berries', partial(L.berries, 'berry_red'), 'Sweet surface berries.', 8),
    ('blue_berries', 'Blue Berries', partial(L.berries, 'berry_blue'), 'Grow in shade at the forest edge.', 8),
    ('glowberries', 'Glowberries', partial(L.berries, 'berry_glow'), 'Faintly light the way. Restore 10 hunger.', 10),
    ('bread', 'Bread', L.bread, 'Simple and filling.', 30),
    ('raw_meat', 'Raw Meat', partial(L.meat, False), 'Cook it first. Really.', 10),
    ('cooked_meat', 'Cooked Meat', partial(L.meat, True), 'Hearty. Restores 40 hunger.', 40),
    ('raw_fish', 'Raw Fish', partial(L.fish, 'fish_blue'), 'Fresh from a cave pool.', 10),
    ('cooked_fish', 'Cooked Fish', partial(L.fish, 'meat_cooked', 'bread'), 'Flaky and warm.', 35),
    ('golden_carp', 'Golden Carp', partial(L.fish, 'fish_gold'), 'Rare. Merchants pay well.', 20),
    ('cave_fish', 'Blind Cavefish', partial(L.fish, 'fish_cave'), 'Lives where no light reaches.', 12),
    ('glowfin', 'Glowfin', partial(L.fish, 'fish_glow'), 'Glows. Eat it to see in the dark briefly.', 15),
    ('carrot', 'Carrot', L.carrot, 'Crunchy. Restores 12 hunger.', 12),
    ('potato', 'Potato', L.potato, 'Plant it, or eat it raw if desperate.', 8),
    ('baked_potato', 'Baked Potato', L.baked_potato, 'Warm and soft.', 25),
    ('purple_mushroom', 'Purple Mushroom', partial(L.mushroom, 'mush_purple'), 'From the Fungal Deeps. Mildly toxic.', 5),
    ('brown_mushroom', 'Brown Mushroom', partial(L.mushroom, 'mush_brown', 'mush_stem', 'crumb'), 'Earthy. Good in stew.', 6),
    ('glow_mushroom', 'Glow Mushroom', partial(L.mushroom, 'mush_glow', 'mush_stem', 'crumb'), 'Lights caves. Placeable.', 4),
    ('mushroom_stew', 'Mushroom Stew', partial(L.bowl, 'stew'), 'Restores 50 hunger and some health.', 50),
    ('vegetable_soup', 'Vegetable Soup', partial(L.bowl, 'liq_orange'), 'Restores 45 hunger.', 45),
    ('cheese', 'Cheese', L.cheese, 'From the surface farms. Keeps well.', 20),
    ('egg', 'Egg', partial(L.egg, 'shell', 'cloth_brown', ((12, 13, 0.8), (19, 18, 0.7))), 'Cook it, or bake with it.', 6),
    ('honey_jar', 'Honey Jar', partial(L.jar, 'honey'), 'Sweet. Heals a little over time.', 20),
    ('melon_slice', 'Cave Melon Slice', L.melon_slice, 'Grows near underground water.', 12),
    ('berry_pie', 'Berry Pie', L.pie, 'Restores 60 hunger.', 60),
    ('water_canteen', 'Water Canteen', L.canteen, 'Restores 40 thirst. Refill at water.', 0),
]
for id_, name, draw, desc, food in FOOD:
    extra = {'hunger': food} if food else {'thirst': 40}
    item(id_, name, 'food', draw, desc, stack_size=30 if id_ != 'water_canteen' else 1, **extra)
for id_ in ('baked_potato',):
    pass

# ------------------------------------------------------------------ blocks
BLOCKS = [
    ('grass', 'Grass Block', partial(L.cube, 'grass_top', 'dirt', None, None, 'grass_top')),
    ('dirt', 'Dirt', partial(L.cube, 'dirt')),
    ('stone', 'Stone', partial(L.cube, 'stone')),
    ('sand', 'Sand', partial(L.cube, 'sand_m')),
    ('snow', 'Snow', partial(L.cube, 'snow')),
    ('ice', 'Ice', partial(L.cube, 'ice', None, None, 'frame')),
    ('gravel', 'Gravel', partial(L.cube, 'stone', 'stone', None, None, None, 'mud')),
    ('road', 'Road', partial(L.cube, 'basalt', 'stone', None, 'tiles')),
    ('clay', 'Clay', partial(L.cube, 'clay')),
    ('mud', 'Mud', partial(L.cube, 'mud')),
    ('moss_stone', 'Moss Stone', partial(L.cube, 'moss', 'stone', None, None, 'moss')),
    ('dark_stone', 'Dark Stone', partial(L.cube, 'basalt', 'stone')),
    ('deep_stone', 'Deep Stone', partial(L.cube, 'coal', 'coal', None, None, None, 'crystal')),
    ('cave_gravel', 'Cave Gravel', partial(L.cube, 'mud', 'mud', None, None, None, 'stone')),
    ('bedrock', 'Bedrock', partial(L.cube, 'coal')),
    ('obsidian', 'Obsidian', partial(L.cube, 'obsidian')),
    ('basalt', 'Basalt', partial(L.cube, 'basalt')),
    ('ash_block', 'Ash', partial(L.cube, 'ash')),
    ('spore_soil', 'Spore Soil', partial(L.cube, 'spore_soil', None, None, None, 'fungus_cap')),
    ('fungus_block', 'Fungus Cap Block', partial(L.cube, 'fungus_cap', None, None, None, None, 'berry_glow')),
    ('marble', 'Marble', partial(L.cube, 'marble')),
    ('sandstone', 'Sandstone', partial(L.cube, 'sandstone')),
    ('stone_brick', 'Stone Brick', partial(L.cube, 'stone', None, None, 'bricks')),
    ('red_brick', 'Red Brick', partial(L.cube, 'brick_red', None, None, 'bricks')),
    ('marble_brick', 'Marble Brick', partial(L.cube, 'marble', None, None, 'bricks')),
    ('sandstone_brick', 'Sandstone Brick', partial(L.cube, 'sandstone', None, None, 'bricks')),
    ('obsidian_brick', 'Obsidian Brick', partial(L.cube, 'obsidian', None, None, 'bricks')),
    ('stone_tiles', 'Stone Tiles', partial(L.cube, 'stone', None, None, 'tiles')),
    ('planks', 'Planks', partial(L.cube, 'wood', None, None, 'planks')),
    ('darkwood_planks', 'Darkwood Planks', partial(L.cube, 'darkwood', None, None, 'planks')),
    ('fungal_planks', 'Fungal Planks', partial(L.cube, 'fungalwood', None, None, 'planks')),
    ('ash_planks', 'Ash Planks', partial(L.cube, 'ashwood', None, None, 'planks')),
    ('living_planks', 'Livingwood Planks', partial(L.cube, 'livingwood', None, None, 'planks')),
    ('crate', 'Crate', partial(L.cube, 'wood', None, None, 'crate')),
    ('hay_bale', 'Hay Bale', partial(L.cube, 'hay')),
    ('glass', 'Glass', partial(L.cube, 'glass', None, None, 'frame')),
    ('red_stained_glass', 'Red Stained Glass', partial(L.cube, 'glass_red', None, None, 'frame')),
    ('blue_stained_glass', 'Blue Stained Glass', partial(L.cube, 'glass_blue', None, None, 'frame')),
    ('violet_stained_glass', 'Violet Stained Glass', partial(L.cube, 'glass_violet', None, None, 'frame')),
    ('green_stained_glass', 'Green Stained Glass', partial(L.cube, 'glass_green', None, None, 'frame')),
    ('copper_block', 'Copper Block', partial(L.cube, 'copper', None, None, 'tiles')),
    ('iron_block', 'Iron Block', partial(L.cube, 'iron', None, None, 'tiles')),
    ('gold_block', 'Gold Block', partial(L.cube, 'gold', None, None, 'tiles')),
    ('crystal_block', 'Crystal Block', partial(L.cube, 'crystal', None, None, 'frame')),
    ('sporesteel_block', 'Sporesteel Block', partial(L.cube, 'sporesteel', None, None, 'tiles')),
    ('emberite_block', 'Emberite Block', partial(L.cube, 'emberite', None, None, 'tiles')),
    ('vortexium_block', 'Vortexium Block', partial(L.cube, 'vortexium', None, None, 'tiles')),
    ('lava', 'Lava', partial(L.cube, 'lava_l')),
    ('wood', 'Wood', L.log_item),
    ('darkwood_log', 'Darkwood Log', partial(L.log_item, 'coal', 'darkwood')),
    ('fungal_log', 'Fungal Stalk', partial(L.log_item, 'fungalwood', 'mush_stem')),
    ('leaves', 'Leaves', L.leaf_clump),
    ('fungal_leaves', 'Fungal Fronds', partial(L.leaf_clump, 'fungus_cap')),
    ('crystal_formation', 'Crystal Formation', partial(L.gem, 'crystal', 3)),
    ('ladder', 'Ladder', L.ladder_item),
    ('glass_pane', 'Glass Pane', partial(L.cube, 'glass', None, None, 'frame')),
    # World layer blocks (task 14a)
    ('granite', 'Granite', partial(L.cube, 'granite')),
    ('slate', 'Slate', partial(L.cube, 'slate', None, None, 'tiles')),
    ('limestone', 'Limestone', partial(L.cube, 'limestone')),
    ('crystal_rock', 'Crystal Rock', partial(L.cube, 'crystal_rock', None, None, None, None, 'crystal')),
    ('fungal_rock', 'Fungal Rock', partial(L.cube, 'fungal_rock', None, None, None, None, 'spore_soil')),
    ('ash_stone', 'Ash Stone', partial(L.cube, 'ash_stone', None, None, None, None, 'emberite')),
    ('magma_rock', 'Magma Rock', partial(L.cube, 'magma_rock', None, None, None, None, 'lava_l')),
    ('voidstone', 'Voidstone', partial(L.cube, 'voidstone', None, None, None, None, 'voidpearl')),
    ('dune_sand', 'Dune Sand', partial(L.cube, 'dune_sand')),
    ('hardened_sand', 'Hardened Sand', partial(L.cube, 'hardened_sand', None, None, 'tiles')),
    ('ice_stone', 'Ice Stone', partial(L.cube, 'ice_stone', None, None, None, 'ice')),
    ('glowing_quartz', 'Glowing Quartz', partial(L.gem, 'glowing_quartz', 3)),
    ('void_crystal', 'Void Crystal', partial(L.gem, 'void_crystal', 3)),
    ('impossible_geometry', 'Impossible Geometry', partial(L.cube, 'impossible', None, None, 'frame')),
    ('spore_block', 'Spore Block', partial(L.cube, 'spore_soil', None, None, None, None, 'fungus_cap')),
]
for id_, name, draw in BLOCKS:
    item(id_, name, 'block', draw, 'A placeable block.', stack_size=999)
for id_, name, draw, desc in [
    ('sapling', 'Sapling', L.sapling, 'Plant on grass. Grows into a tree.'),
    ('fungal_sapling', 'Fungal Sapling', partial(L.sapling, 'fungus_cap', 'fungalwood'), 'Plant on spore soil.'),
    ('potato_seeds', 'Potato Seeds', partial(L.seeds, 'potato'), 'Plant on dirt. Water nearby helps.'),
    ('carrot_seeds', 'Carrot Seeds', partial(L.seeds, 'carrot'), 'Plant on dirt.'),
    ('berry_seeds', 'Berry Seeds', partial(L.seeds, 'berry_red'), 'Grows a berry bush.'),
    ('glowberry_seeds', 'Glowberry Seeds', partial(L.seeds, 'berry_glow'), 'Grows underground.'),
]:
    item(id_, name, 'plant', draw, desc, stack_size=99)

# ------------------------------------------------------------------ furniture & stations
FURN = [
    ('workbench', 'Workbench', L.workbench, 'station', 'Basic crafting station.'),
    ('furnace', 'Furnace', L.furnace, 'station', 'Smelts ore into bars.'),
    ('anvil', 'Anvil', L.anvil, 'station', 'Forges tools, weapons and armour.'),
    ('alchemy_table', 'Alchemy Table', L.alchemy_table, 'station', 'Brews potions.'),
    ('emberite_anvil', 'Emberite Forge Anvil', partial(L.anvil, 'emberite'), 'station', 'Forges late-tier gear.'),
    ('loom', 'Loom', L.loom, 'station', 'Weaves cloth and banners.'),
    ('sawmill', 'Sawmill', L.sawmill, 'station', 'Advanced woodworking.'),
    ('cauldron', 'Cauldron', L.cauldron, 'station', 'Cooks stews and soups.'),
    ('chest', 'Chest', L.chest, 'storage', 'Stores 40 items.'),
    ('gold_chest', 'Gold Chest', partial(L.chest, 'darkwood', 'gold'), 'storage', 'Found in treasure chambers.'),
    ('crystal_chest', 'Crystal Chest', partial(L.chest, 'crystal', 'silver'), 'storage', 'Found deep in the Crystal Caverns.'),
    ('barrel', 'Barrel', L.barrel, 'storage', 'Stores 30 items.'),
    ('torch', 'Torch', L.torch_item, 'light', 'Light. Keeps Stress down.'),
    ('crystal_torch', 'Crystal Torch', partial(L.torch_item, 'fire_blue'), 'light', 'Cold blue light. Works under water.'),
    ('spore_torch', 'Spore Torch', partial(L.torch_item, 'fire_green', 'fungalwood'), 'light', 'Green light from the Fungal Deeps.'),
    ('void_torch', 'Void Torch', partial(L.torch_item, 'fire_violet', 'ashwood'), 'light', 'Burns with the Vortex\'s colour.'),
    ('candle', 'Candle', L.candle, 'light', 'A small, steady light.'),
    ('lantern', 'Lantern', L.lantern, 'light', 'Bright, safe light.'),
    ('crystal_lantern', 'Crystal Lantern', partial(L.lantern, 'silver', 'fire_blue'), 'light', 'Cold light that never flickers.'),
    ('campfire', 'Campfire', L.campfire, 'light', 'Rest here. Cooks food. Lowers Stress.'),
    ('door', 'Wooden Door', L.door, 'furniture', 'Keeps things out. Mostly.'),
    ('iron_door', 'Iron Door', partial(L.door, 'iron', 'darkwood'), 'furniture', 'Keeps more things out.'),
    ('bed', 'Bed', L.bed, 'furniture', 'Sleep to skip the night. Sets your spawn.'),
    ('bedroll', 'Bedroll', L.bed_roll, 'furniture', 'Sleep anywhere. Sets your spawn.'),
    ('chair', 'Chair', L.chair, 'furniture', 'Counts as comfort for NPC housing.'),
    ('table', 'Table', L.table, 'furniture', 'Counts as a surface for NPC housing.'),
    ('bookshelf', 'Bookshelf', L.bookshelf, 'furniture', 'Holds the Chronicler\'s books.'),
    ('sign', 'Sign', L.sign, 'furniture', 'Write a message.'),
    ('rope', 'Rope', L.rope_coil, 'tool', 'Climbable. Place downward from a ledge.'),
    ('bucket', 'Bucket', L.bucket, 'tool', 'Carries water or lava.'),
    ('water_bucket', 'Water Bucket', partial(L.bucket, 'water'), 'tool', 'Pour to place water.'),
    ('lava_bucket', 'Lava Bucket', partial(L.bucket, 'lava_l'), 'tool', 'Pour to place lava. Careful.'),
]
for id_, name, draw, cat, desc in FURN:
    item(id_, name, cat, draw, desc, stack_size=1 if cat in ('tool',) and id_ != 'rope' else 99)

# ------------------------------------------------------------------ lore & quest
CITIES = [('aldren', 'Aldren', 'ruby'), ('brisk', 'Brisk', 'sapphire'), ('corvel', 'Corvel', 'emerald'),
          ('durn', 'Durn', 'topaz'), ('esmer', 'Esmer', 'amethyst'), ('fenn', 'Fenn', 'aquamarine'),
          ('galt', 'Galt', 'amber'), ('hesk', 'Hesk', 'onyx'), ('ister', 'Ister', 'voidpearl')]
for cid, cname, g in CITIES:
    item(f'sigil_of_{cid}', f'Sigil of {cname}', 'quest', partial(L.sigil, 'gold' if g != 'voidpearl' else 'vortexium', g),
         f'The seal of {cname}, one of the nine Well-cities. Needed to reseal its Well.', stack_size=1)
for id_, name, draw, desc in [
    ('carved_tablet', 'Carved Tablet', L.tablet, 'Words you can almost read. The Chronicler can.'),
    ('chroniclers_journal', 'Chronicler\'s Journal', partial(L.book, 'cloth_brown', 'gold'), 'Notes on the Silence, in a careful hand.'),
    ('expedition_journal', 'Expedition Journal', partial(L.book, 'leather', 'iron'), 'The last pages are hard to read.'),
    ('tome_of_the_wells', 'Tome of the Wells', partial(L.book, 'cloth_purple', 'gold', 'vortexium'), 'Everything the nine cities knew about the Wells.'),
    ('ancient_scroll', 'Ancient Scroll', L.scroll, 'A map of a city that sank.'),
    ('expedition_map', 'Expedition Map', L.map_item, 'Marks a treasure chamber nearby.'),
    ('well_key', 'Well Key', partial(L.key, 'vortexium', 'voidpearl'), 'Opens the Wellgate at the bottom of the world.'),
    ('dungeon_key', 'Dungeon Key', partial(L.key, 'iron'), 'Opens one locked dungeon chest.'),
    ('golden_key', 'Golden Key', partial(L.key, 'gold', 'ruby'), 'Opens a gold chest.'),
    ('chroniclers_lens', 'Chronicler\'s Lens', L.lens, 'Reveals carved writing on stone.'),
    ('well_bell', 'Well Bell', L.bell, 'Ring it at a Well to call the Keeper.'),
    ('surveyors_compass', 'Surveyor\'s Compass', L.compass, 'Shows depth and direction.'),
    ('quill_and_ink', 'Quill and Ink', L.quill, 'Write in your own journal.'),
    ('heart_crystal', 'Heart Crystal', L.heart_crystal, 'Use to permanently raise max health by 20.'),
    ('mana_star', 'Mana Star', partial(L.star, 'topaz'), 'Use to permanently raise max mana by 20.'),
    ('fallen_star', 'Fallen Star', partial(L.star, 'diamond'), 'Falls at night. Crafting material.'),
]:
    item(id_, name, 'quest', draw, desc, stack_size=1 if 'key' not in id_ and 'star' not in id_ and 'crystal' not in id_ else 99)

# ------------------------------------------------------------------ pets & mounts
PETS = [('moss_hatchling', 'Moss Hatchling', 'leaf', 'moss', 0), ('ember_newt', 'Ember Newt', 'emberite', 'basalt', 1),
        ('crystal_moth', 'Crystal Moth', 'crystal', 'diamond', 2), ('spore_sprite', 'Spore Sprite', 'mush_purple', 'berry_glow', 1),
        ('ash_pup', 'Ash Pup', 'ash', 'coal', 0), ('well_wisp', 'Well Wisp', 'vortexium', 'diamond', 1),
        ('cave_bat', 'Cave Bat', 'basalt', 'ruby', 0), ('lantern_beetle', 'Lantern Beetle', 'topaz', 'coal', 2),
        ('glow_slug', 'Glow Slug', 'slime', 'berry_glow', 1), ('stone_tortoise', 'Stone Tortoise', 'stone', 'moss', 2),
        ('frost_fox', 'Frost Fox', 'snow', 'sapphire', 0), ('sand_skink', 'Sand Skink', 'sand_m', 'clay', 1),
        ('thorn_hare', 'Thorn Hare', 'cloth_brown', 'cloth_white', 0), ('void_kitten', 'Void Kitten', 'onyx', 'vortexium', 1),
        ('echo_owl', 'Echo Owl', 'feather', 'cloth_brown', 0), ('tide_crab', 'Tide Crab', 'clay', 'shell', 2)]
for id_, name, shell, spot, pat in PETS:
    item(f'{id_}_egg', f'{name} Egg', 'pet', partial(L.egg_pet, shell, spot, pat),
         f'Hatches a {name} that follows you. Pets give small bonuses and never fight.', stack_size=1)
MOUNTS = [('ridgeback_saddle', 'Ridgeback Saddle', partial(L.saddle, 'leather', 'gold', 'cloth_red'), 'Summons a Ridgeback: fast on the surface.'),
          ('dune_strider_saddle', 'Dune Strider Saddle', partial(L.saddle, 'cloth_brown', 'iron', 'cloth_yellow'), 'Summons a Dune Strider: crosses sand quickly.'),
          ('frost_elk_saddle', 'Frost Elk Saddle', partial(L.saddle, 'leather', 'silver', 'cloth_blue'), 'Summons a Frost Elk: great jumps.'),
          ('deepwyrm_whistle', 'Deepwyrm Whistle', partial(L.whistle, 'silver'), 'Summons a Deepwyrm: burrows through soft rock.'),
          ('glider_moth_whistle', 'Glider Moth Whistle', partial(L.whistle, 'gold'), 'Summons a Glider Moth: slow flight.'),
          ('ash_strider_horn', 'Ash Strider Horn', partial(L.horn, 'basalt', 'emberite'), 'Summons an Ash Strider: walks on lava.'),
          ('spore_beetle_horn', 'Spore Beetle Horn', partial(L.horn, 'fungalwood', 'sporesteel'), 'Summons a Spore Beetle: climbs walls.'),
          ('war_ram_horn', 'War Ram Horn', partial(L.horn, 'bone_m', 'gold'), 'Summons a War Ram: charges through enemies.')]
for id_, name, draw, desc in MOUNTS:
    item(id_, name, 'mount', draw, desc, stack_size=1)

# ------------------------------------------------------------------ drops & misc
for id_, name, draw, desc, st in [
    ('sticks', 'Sticks', L.sticks, 'For handles, torches and arrows.', 999),
    ('bomb', 'Bomb', L.bomb, 'Blows up blocks. Throw it, then run.', 99),
    ('bone', 'Bone', L.bone, 'Crafting material. Dogs love it.', 999),
    ('skull', 'Skull', L.skull, 'Belonged to an earlier expedition.', 99),
    ('feather', 'Feather', L.feather_item, 'For arrows and quills.', 999),
    ('gel', 'Gel', L.gel, 'Sticky. Burns well.', 999),
    ('spore_pod', 'Spore Pod', L.spore_pod, 'Bursts when thrown.', 99),
    ('ember_core', 'Ember Core', L.ember, 'The heart of a fire elemental.', 99),
    ('grub_chitin', 'Grub Chitin', L.chitin, 'Shell plate from a Hollow Grub.', 999),
    ('chamber_token', 'Chamber Token', partial(L.coin, 'gold', 'vortexium'), 'Proof you reached a treasure chamber.', 99),
    ('loot_bag', 'Loot Bag', L.bag, 'Open it to see what you found.', 99),
    ('cloth', 'Cloth', partial(L.bed_roll, 'cloth_white'), 'Woven on a loom.', 999),
    ('leather', 'Leather', partial(L.chitin, 'leather'), 'Tanned hide.', 999),
    ('silk', 'Silk', partial(L.bed_roll, 'cloth_purple'), 'From crystal moths.', 999),
]:
    item(id_, name, 'material', draw, desc, stack_size=st)


# ------------------------------------------------------------------ build
def icon_color(img):
    px = [p for p in img.get_flattened_data() if p[3] > 0] if hasattr(img, 'get_flattened_data') else [p for p in img.getdata() if p[3] > 0]
    if not px:
        return '#ffffff'
    px.sort(key=lambda p: p[0] * 0.3 + p[1] * 0.59 + p[2] * 0.11)
    mid = px[len(px) // 2]
    return '#%02x%02x%02x' % mid[:3]


def build(out):
    os.makedirs(os.path.join(out, 'icons'), exist_ok=True)
    os.makedirs(os.path.join(out, 'sheets'), exist_ok=True)
    seen = set()
    by_cat = {}
    data = []
    for e in ITEMS:
        assert e['id'] not in seen, 'duplicate id ' + e['id']
        seen.add(e['id'])
        img = e['_draw']()
        img.save(os.path.join(out, 'icons', e['id'] + '.png'))
        rec = {k: v for k, v in e.items() if k != '_draw'}
        rec['icon'] = 'res://assets/items/%s.png' % e['id']
        rec['icon_color'] = icon_color(img)
        rec.setdefault('stack_size', 99)
        data.append(rec)
        by_cat.setdefault(e['category'], []).append((e['id'], img))
    with open(os.path.join(out, 'items_catalog.json'), 'w') as f:
        json.dump({'version': 1, 'icon_size': 32, 'items': data}, f, indent=1)
    for cat, lst in by_cat.items():
        sheet([im for _, im in lst], cols=10, scale=3, pad=6).save(os.path.join(out, 'sheets', cat + '.png'))
    return data, by_cat


if __name__ == '__main__':
    out = sys.argv[1] if len(sys.argv) > 1 else 'out'
    data, by_cat = build(out)
    print(len(data), 'items')
    for k, v in sorted(by_cat.items()):
        print('  %-10s %d' % (k, len(v)))
