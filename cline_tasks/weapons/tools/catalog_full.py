import hashlib
import palettes
import icons_full as I

E = palettes.ELEMENTS
PREFIX = {
    'fire': ['Ember', 'Cinder', 'Blaze', 'Pyre', 'Scorch', 'Magma'],
    'frost': ['Frost', 'Rime', 'Glacial', 'Hoarfrost', 'Winter', 'Icebound'],
    'storm': ['Storm', 'Thunder', 'Volt', 'Tempest', 'Galvanic', 'Skybreak'],
    'void': ['Void', 'Abyss', 'Null', 'Rift', 'Starless', 'Hollow'],
    'nature': ['Verdant', 'Thorn', 'Bramble', 'Grove', 'Wildwood', 'Mossy'],
    'spore': ['Spore', 'Mycel', 'Fungal', 'Puffcap', 'Mold', 'Sporebloom'],
    'crystal': ['Crystal', 'Prism', 'Geode', 'Shard', 'Quartz', 'Lumen'],
    'honey': ['Hive', 'Amber', 'Honeyed', 'Waxen', 'Royal', 'Buzzing'],
    'bone': ['Bone', 'Grave', 'Ossuary', 'Marrow', 'Wight', 'Crypt'],
    'light': ['Dawn', 'Radiant', 'Sun', 'Halo', 'Solar', 'Gilded'],
    'blood': ['Crimson', 'Sanguine', 'Blood', 'Vein', 'Scarlet', 'Vampiric'],
    'tide': ['Tide', 'Coral', 'Brine', 'Reef', 'Undertow', 'Kraken'],
}
LORE = {
    'fire': ["Still warm from a forge nobody remembers lighting.", "Smells of ash and old coal.", "The Ash Halls made it. The Ash Halls want it back.",
             "Leaves scorch marks on everything, including you.", "Burns brighter the deeper you go.", "It hums like a furnace when held."],
    'frost': ["Cold enough to stick to the hand.", "Frost forms on it even in the Ash Halls.", "Every strike leaves a splinter of winter.",
              "It was found frozen inside a cave wall.", "Breath fogs near it.", "Quiet as falling snow."],
    'storm': ["The air crackles when it moves.", "Static lifts your hair when you hold it.", "Forged on a mountain during a week-long storm.",
              "Smells of rain and hot metal.", "Strike, and the sky answers.", "Nobody touches it twice without gloves."],
    'void': ["Its edges are hard to look at.", "It is heavier when no one is watching.", "Taken from the bottom of the Mouth.",
             "Light bends around it.", "The dark leans closer when it is drawn.", "Some say it whispers. It does."],
    'nature': ["A living vine still grows along it.", "Leaves sprout from it every spring.", "Grown, not forged.",
               "The forest lent it. The forest keeps count.", "Smells of rain on moss.", "Birds land on it when you stand still."],
    'spore': ["Spores drift from it with every move.", "Grown in the Fungal Deeps under a cap the size of a house.", "Do not breathe in near it.",
              "It glows faintly in total darkness.", "Soft to the touch, and that is unsettling.", "Mushrooms grow where it lands."],
    'crystal': ["Rings like a bell when struck.", "Cut from a single geode.", "Light splits into colors inside it.",
                "Grown in the Crystal Caverns over a thousand years.", "Hums at a note only dogs hear.", "It never chips. It only gets sharper."],
    'honey': ["Sticky. Always sticky.", "Bees follow it everywhere.", "Smells sweet. Stings sour.",
              "Built from wax and something stronger.", "The hive gave it freely. Mostly.", "A faint buzzing comes from inside."],
    'bone': ["Carved from something that was very large.", "It rattles when nobody touches it.", "Taken from the Buried King's own guard.",
             "The dead do not like it, and say so.", "Cold, dry and patient.", "Old bones remember how to fight."],
    'light': ["Warm, like morning sun through a window.", "It casts no shadow.", "Polished until it shines on its own.",
              "Blessed by a choir that no longer sings.", "Darkness backs away from it.", "Too bright to stare at for long."],
    'blood': ["It drinks what it cuts.", "Red even in total darkness.", "The grip is warm, as if someone just let go.",
              "Every scratch on it has a story.", "It gets hungrier the longer it waits.", "Forged with a price. You are still paying."],
    'tide': ["Wet, no matter how long it dries.", "You can hear the sea in it.", "Pulled from a wreck in the drowned caves.",
             "Barnacles keep growing back on it.", "Salt crusts along its edge.", "It pulls toward water like a compass."],
}
# family: (fn, nouns, damage mult, use label, effect text, rig)
F = {
 'warrior': [
  (I.broadsword, ['Blade', 'Broadsword', 'Sword', 'Edge'], 1.0, 'Average', 'Wide swing', dict(kind='swing', grip=[10.5, 21.5], dur=0.34)),
  (I.greatsword, ['Greatsword', 'Claymore', 'Colossus', 'Zweihander'], 1.45, 'Very slow', 'Huge swing, knockback', dict(kind='swing', grip=[8.5, 24], dur=0.5, big=True)),
  (I.katana, ['Katana', 'Tachi', 'Nodachi', 'Uchigatana'], 0.8, 'Very fast', 'Fast double slash', dict(kind='swing', grip=[7, 25], dur=0.22, double=True)),
  (I.rapier, ['Rapier', 'Estoc', 'Foil', 'Needle'], 0.7, 'Very fast', 'Rapid thrusts', dict(kind='thrust', grip=[9, 23], rot=0.785, hits=2)),
  (I.dagger, ['Dagger', 'Kris', 'Fang', 'Dirk'], 0.6, 'Insanely fast', 'Triple stab', dict(kind='thrust', grip=[9, 23], rot=0.785, hits=3, short=True)),
  (I.cleaver, ['Cleaver', 'Butcher', 'Chopper', 'Hewer'], 1.2, 'Slow', 'Heavy chop', dict(kind='swing', grip=[6, 26], dur=0.36)),
  (I.scythe, ['Scythe', 'Reaper', 'Harvester', 'Sickle'], 1.15, 'Average', 'Fires a crescent', dict(kind='swing', grip=[8, 27], dur=0.36, proj=True, speed=190)),
  (I.spear, ['Spear', 'Lance', 'Pike', 'Partisan'], 0.9, 'Average', 'Long reach thrust', dict(kind='thrust', grip=[6, 28], rot=0.83, hits=1, long=True)),
  (I.halberd, ['Halberd', 'Poleaxe', 'Bardiche', 'Guisarme'], 1.25, 'Slow', 'Wide sweeping arc', dict(kind='swing', grip=[6, 28], dur=0.42, big=True)),
  (I.warhammer, ['Warhammer', 'Maul', 'Crusher', 'Breaker'], 1.4, 'Very slow', 'Ground shockwave', dict(kind='slam', grip=[7, 27], dur=0.5)),
  (I.mace, ['Mace', 'Morningstar', 'Flail', 'Bludgeon'], 1.1, 'Slow', 'Stuns on hit', dict(kind='swing', grip=[7, 28], dur=0.38)),
  (I.battleaxe, ['Battleaxe', 'Waraxe', 'Labrys', 'Executioner'], 1.3, 'Slow', 'Cleaving blow', dict(kind='swing', grip=[6, 29], dur=0.42)),
  (I.chakram, ['Chakram', 'Disc', 'Ringblade', 'Wheel'], 0.85, 'Fast', 'Thrown, returns', dict(kind='throw', grip=[16, 16], spin=True, ret=True, speed=210)),
 ],
 'ranger': [
  (I.shortbow, ['Shortbow', 'Bow', 'Flatbow', 'Quickbow'], 0.7, 'Fast', 'Quick arrows', dict(kind='shoot', proj='arrow', grip=[18.5, 16], muzzle=[14, 16], rot=-0.1, shots=[0.2, 0.75], speed=240, arc=8)),
  (I.longbow, ['Longbow', 'Warbow', 'Sightbow', 'Farshot'], 1.0, 'Average', 'Arrows leave a trail', dict(kind='shoot', proj='arrow', grip=[19.5, 16], muzzle=[14, 16], rot=-0.1, shots=[0.3], speed=260, arc=16, trail=0.05)),
  (I.greatbow, ['Greatbow', 'Recurve', 'Siegebow', 'Skypiercer'], 1.3, 'Slow', 'Twin heavy arrows', dict(kind='shoot', proj='arrow', grip=[20.5, 16], muzzle=[12, 16], rot=-0.1, shots=[0.3, 0.38], speed=300, arc=12, trail=0.04, boom=True)),
  (I.crossbow, ['Crossbow', 'Arbalest', 'Boltcaster', 'Windlass'], 1.05, 'Slow', 'Piercing bolts', dict(kind='shoot', proj='bolt', grip=[6, 19], muzzle=[30, 14], shots=[0.25], speed=380, kick=0.15)),
  (I.repeater, ['Repeater', 'Autobow', 'Rattler', 'Chattercross'], 0.6, 'Rapid', '3-bolt burst', dict(kind='shoot', proj='bolt', grip=[6, 19], muzzle=[30, 14], shots=[0.15, 0.35, 0.55], speed=330, kick=0.1, trail=0.05)),
  (I.pistol, ['Pistol', 'Flintlock', 'Derringer', 'Handcannon'], 0.9, 'Average', 'Uses bullets', dict(kind='shoot', proj='bullet', grip=[7, 20], muzzle=[30, 10.5], shots=[0.25], speed=430, kick=0.35, muzzle_fx=True)),
  (I.revolver, ['Revolver', 'Sixgun', 'Wheelgun', 'Sixshooter'], 0.8, 'Fast', 'Double tap', dict(kind='shoot', proj='bullet', grip=[8, 19], muzzle=[30, 12], shots=[0.2, 0.42], speed=450, kick=0.3, muzzle_fx=True)),
  (I.rifle, ['Rifle', 'Longrifle', 'Marksman', 'Musket'], 1.35, 'Slow', 'High velocity', dict(kind='shoot', proj='bullet', grip=[4, 18], muzzle=[31, 12], shots=[0.3], speed=650, kick=0.2, muzzle_fx=True, trail=0.012)),
  (I.shotgun, ['Shotgun', 'Blunderbuss', 'Scattergun', 'Boomstick'], 0.5, 'Slow', '5 pellets', dict(kind='shoot', proj='pellet', grip=[4, 19], muzzle=[31, 12.5], shots=[0.3], speed=360, kick=0.45, muzzle_fx=True, spread=5)),
  (I.minigun, ['Minigun', 'Gatling', 'Chaingun', 'Shredder'], 0.35, 'Insanely fast', 'Bullet stream', dict(kind='shoot', proj='bullet', grip=[7, 22], muzzle=[31, 12], shots=[0.15 + i * 0.07 for i in range(12)], speed=500, kick=0.06, muzzle_fx=True)),
  (I.launcher, ['Launcher', 'Bombard', 'Rocketeer', 'Cannon'], 1.6, 'Very slow', 'Explosive rockets', dict(kind='shoot', proj='rocket', grip=[12, 21], muzzle=[29, 8], rot=0.5, shots=[0.25], speed=160, kick=0.25, trail=0.035, exhaust=True, boom=True, muzzle_fx=True)),
  (I.throwing_knives, ['Knives', 'Throwing Knives', 'Kunai', 'Flechettes'], 0.55, 'Fast', 'Throws 3 knives', dict(kind='shoot', proj='knife', grip=[8, 25], muzzle=[18, 15], shots=[0.15, 0.25, 0.35], speed=280, arc=6, hide_after=True)),
  (I.shuriken, ['Shuriken', 'Star', 'Pinwheel', 'Throwing Star'], 0.6, 'Fast', 'Spinning stars', dict(kind='throw', grip=[16, 16], spin=True, speed=260, count=2)),
 ],
 'mage': [
  (I.staff, ['Staff', 'Greatstaff', 'Spire', 'Crook'], 1.0, 'Average', 'Comet bolt, explodes', dict(kind='cast', proj='comet', grip=[7, 28], muzzle=[22.5, 7.5], shots=[0.25], speed=180, boom=True)),
  (I.wand, ['Wand', 'Spark', 'Baton', 'Switch'], 0.65, 'Fast', 'Quick bolts', dict(kind='cast', proj='orb', grip=[9, 26], muzzle=[23, 8], shots=[0.2, 0.55, 0.9], speed=260)),
  (I.tome, ['Tome', 'Codex', 'Lexicon', 'Almanac'], 0.5, 'Channel', 'Continuous beam', dict(kind='beam', grip=[6, 15], muzzle=[24, 15], rot=0)),
  (I.scepter, ['Scepter', 'Crozier', 'Regalia', 'Insignia'], 1.5, 'Slow', 'Slow orb, big blast', dict(kind='cast', proj='bigorb', grip=[8, 28], muzzle=[22, 9.5], shots=[0.3], speed=90, boom=True)),
  (I.rod, ['Rod', 'Spindle', 'Conductor', 'Coil'], 0.55, 'Fast', '3 homing shards', dict(kind='cast', proj='shard', grip=[6, 28], muzzle=[24, 6], shots=[0.2, 0.3, 0.4], speed=170, home=True)),
  (I.orb, ['Orb', 'Sphere', 'Crystal Ball', 'Seer\'s Globe'], 0.9, 'Slow', 'Ring nova around you', dict(kind='nova', grip=[16, 27], muzzle=[16, 13], rot=0)),
  (I.meteor_staff, ['Comet Staff', 'Starfall', 'Meteor Staff', 'Skyfall'], 1.6, 'Very slow', 'Calls a meteor', dict(kind='meteor', grip=[6, 29], muzzle=[24, 8])),
  (I.grimoire, ['Grimoire', 'Libram', 'Spellbook', 'Psalter'], 0.6, 'Average', 'Rains bolts from above', dict(kind='rain', grip=[6, 16], muzzle=[14, 16], rot=0)),
  (I.horn, ['Horn', 'Bugle', 'Warhorn', 'Conch'], 0.8, 'Average', 'Sonic waves pierce', dict(kind='cast', proj='wave', grip=[6, 25], muzzle=[27, 9], rot=0.3, shots=[0.2, 0.4, 0.6], speed=220)),
  (I.trident, ['Trident', 'Fork', 'Triad', 'Prongstaff'], 0.7, 'Average', '3-way bolt spread', dict(kind='cast', proj='orb', grip=[5, 29], muzzle=[27, 5], shots=[0.25], speed=240, spread=3)),
  (I.rune_tablet, ['Runestone', 'Tablet', 'Stele', 'Monolith'], 1.3, 'Slow', 'Erupts under the target', dict(kind='erupt', grip=[16, 27], muzzle=[16, 14], rot=0)),
  (I.censer, ['Censer', 'Thurible', 'Incense', 'Smokepot'], 0.4, 'Average', 'Lingering cloud', dict(kind='cloud', grip=[16, 2], muzzle=[16, 20], rot=0, hang=True)),
  (I.scroll, ['Scroll', 'Sigil Scroll', 'Parchment', 'Edict'], 0.75, 'Average', 'Shard burst in all directions', dict(kind='radial', grip=[16, 25], muzzle=[16, 16], rot=0)),
 ],
 'summoner': [
  (I.staff_slime, ['Slime Staff', 'Ooze Staff', 'Gel Staff', 'Blob Staff'], 0.6, 'Summon', 'Hopping slime', dict(kind='summon', minion='slime', proj='orb', grip=[7, 29])),
  (I.staff_mush, ['Sporeling Staff', 'Shroom Staff', 'Cap Staff', 'Toadstool Staff'], 0.6, 'Summon', 'Sporeling spits spores', dict(kind='summon', minion='sporeling', proj='orb', grip=[7, 29])),
  (I.staff_lantern, ['Wisp Lantern', 'Lantern', 'Ghostlamp', 'Soul Lamp'], 0.7, 'Summon', 'Wisp circles and shoots', dict(kind='summon', minion='wisp', proj='orb', grip=[6, 29])),
  (I.staff_hive, ['Hive Staff', 'Swarm Staff', 'Nest Staff', 'Drone Staff'], 0.55, 'Summon', 'Hornet fires stingers', dict(kind='summon', minion='hornet', proj='bullet', grip=[7, 29])),
  (I.staff_bat, ['Bat Staff', 'Wing Staff', 'Roost Staff', 'Night Staff'], 0.7, 'Summon', 'Bat dives at foes', dict(kind='summon', minion='bat', grip=[7, 29])),
  (I.staff_spider, ['Spider Staff', 'Brood Staff', 'Weaver Staff', 'Crawler Staff'], 0.65, 'Summon', 'Spider shoots webs', dict(kind='summon', minion='spider', proj='orb', grip=[7, 29])),
  (I.staff_skull, ['Skull Staff', 'Bonecaller', 'Lich Staff', 'Wraith Staff'], 0.8, 'Summon', 'Flaming skull', dict(kind='summon', minion='skull', proj='comet', grip=[7, 29])),
  (I.staff_imp, ['Imp Staff', 'Familiar Staff', 'Gremlin Staff', 'Devilkin Staff'], 0.75, 'Summon', 'Imp throws fireballs', dict(kind='summon', minion='imp', proj='comet', grip=[7, 29])),
  (I.staff_eye, ['Eye Staff', 'Watcher Staff', 'Gazer Staff', 'Oculus'], 0.7, 'Summon', 'Eye fires a beam', dict(kind='summon', minion='eye', proj='orb', grip=[7, 29])),
  (I.staff_sentry, ['Sentry Staff', 'Turret Staff', 'Obelisk', 'Warden Staff'], 0.8, 'Sentry', 'Places a turret', dict(kind='summon', minion='sentry', proj='shard', grip=[7, 29])),
  (I.whip_lash, ['Whip', 'Lash', 'Crop', 'Bullwhip'], 0.6, 'Whip', 'Minions +dmg to the marked foe', dict(kind='whip', whip='lash', grip=[5, 28])),
  (I.whip_chain, ['Chain Whip', 'Scourge', 'Chainlash', 'Linkwhip'], 0.75, 'Whip', 'Long reach, crits marked foes', dict(kind='whip', whip='chain', grip=[5, 28])),
  (I.whip_thorn, ['Thorn Whip', 'Briarlash', 'Vinewhip', 'Barbed Whip'], 0.7, 'Whip', 'Bleeds the marked foe', dict(kind='whip', whip='thorn', grip=[5, 28])),
 ],
}
CLS_OFF = {'warrior': 0, 'ranger': 1, 'mage': 2, 'summoner': 3}


def h(*k):
    return int(hashlib.md5('|'.join(map(str, k)).encode()).hexdigest()[:8], 16)


def build():
    out, names = [], set()
    used_lore = {}
    for cls, fams in F.items():
        for i, (fn, nouns, mult, use, effect, rig) in enumerate(fams):
            for k in range(4):
                el = E[(i * 5 + k * 3 + CLS_OFF[cls] * 7) % 12]
                tier = (1 + (i % 3)) + 2 * k
                noun = nouns[k]
                pre = PREFIX[el]
                j = h(cls, i, k) % len(pre)
                for t in range(len(pre)):
                    p = pre[(j + t) % len(pre)]
                    name = f'{p} {noun}'
                    if p.lower() not in noun.lower() and name not in names:
                        break
                names.add(name)
                wid = name.lower().replace("'", '').replace(' ', '_')
                n = used_lore.get(el, h(el) % 6)
                used_lore[el] = n + 1
                lore = LORE[el][n % 6]
                dmg = int(round((8 + tier * 9) * mult))
                if cls == 'mage':
                    extra = f'{4 + tier} mana'
                elif cls == 'summoner':
                    extra = '1 minion slot' if rig['kind'] == 'summon' and rig.get('minion') != 'sentry' else ('1 sentry slot' if rig.get('minion') == 'sentry' else 'Tags the target')
                else:
                    extra = ''
                out.append(dict(id=wid, name=name, cls=cls, family=fn.__name__, element=el, fx=palettes.PAL[el]['fx'], tier=tier,
                                damage=dmg, use=use, effect=effect, extra=extra, lore=lore, rig=dict(rig), _fn=fn))
    return out


if __name__ == '__main__':
    ws = build()
    print(len(ws), len({w['id'] for w in ws}))
    from collections import Counter
    print(Counter(w['element'] for w in ws))
    for w in ws[:8] + ws[100:104]: print(w['name'], w['element'], w['tier'], w['damage'])
