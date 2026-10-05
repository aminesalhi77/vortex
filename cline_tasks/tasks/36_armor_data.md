# Task 36 — Class armor data: 480 pieces, 480 recipes, 486 icons

**This is an instruction to act, not a question. Do it now; do not wait for "go".**
Tasks 01-13 must already be applied. Read `36_INDEX.md` first for the apply order.

## What the user wants (read this before anything else)
120 new armor sets — 30 for each class (warrior, mage, ranger, summoner) — spread across seven bands from starter to NG+. Every set is 4 pieces (head, body, legs, feet), every piece is craftable, every set has a different set bonus and a lore line pulled from Vael's history. This task adds the **data, recipes and icons** only. Wearing them is task 40, seeing them on the player is 37-38, the bonuses doing things is 39.

**Do NOT change:** existing items, existing recipes, the 45 base armor pieces, weapons, blocks.

## Schema

Every piece matches the existing armor schema and adds the class fields:

```json
{
  "id": "berserkers_harness_helm",
  "name": "Berserker's Harness Helm",
  "category": "armor",
  "desc": "Strapped tight enough to hurt. That is the point.",
  "stack_size": 1,
  "slot": "head",
  "defense": 1,
  "tier": 1,
  "icon": "res://assets/items/berserkers_harness_helm.png",
  "icon_color": "#5e3522",
  "icon_accent": "#7a4a2e",
  "armor_set": "Berserker's Harness",
  "armor_set_id": "berserkers_harness",
  "armor_band": "T0",
  "set_bonus": "First Blood: +15% melee damage while below 50% HP.",
  "set_bonus_name": "First Blood",
  "set_bonus_category": 1,
  "class_affinity": "warrior",
  "stats": {
    "melee_damage": 0.02,
    "knockback_resist": 0.03
  },
  "source": "recipe"
}
```

| Field | Meaning |
|---|---|
| `slot` | `head`, `body`, `legs` or `feet` (class armor has no shield) |
| `tier` | the project's 1-10 scale (see below) |
| `armor_band` | `T0` ... `T5`, `NG+` — the brief's grouping |
| `armor_set` / `armor_set_id` | display name / snake_case id, the same on all 4 pieces |
| `set_bonus` | the bonus text, **identical on all 4 pieces** |
| `set_bonus_name`, `set_bonus_category` | HUD name; 1 stat, 2 trigger, 3 visible, 4 active |
| `class_affinity` | `warrior` / `mage` / `ranger` / `summoner` |
| `stats` | the piece's own class stats, always on while worn (no full set needed) |
| `icon_accent` | second colour: trim on the icon, accent ramp in the overlay shader |
| `source` | always `recipe` |

## Tiers and defense

The project's tier field runs 1-9 for armor and weapons, so it stays on that scale and the band is its own field.

| Band | Tier | Sets per class | Defense head / body / legs / feet | Set total | Material spine | Station |
|---|---|---|---|---|---|---|
| T0 | 1 | 4 | 1 / 1 / 1 / 1 | 4 | leather x3, cloth x2 | loom |
| T1 | 3 | 5 | 3 / 4 / 3 / 2 | 12 | iron_bar x3 + sigil x1 | anvil |
| T2 | 4 | 5 | 5 / 6 / 5 / 4 | 20 | silver_bar x3 + sigil x1 | anvil |
| T3 | 6 | 5 | 8 / 10 / 8 / 6 | 32 | sporesteel_bar x3 + sigil x2 | anvil |
| T4 | 7 | 5 | 12 / 15 / 12 / 9 | 48 | obsidian_bar x3 + sigil x2 | emberite_anvil |
| T5 | 9 | 5 | 18 / 22 / 18 / 14 | 72 | vortexium_bar x3, voidstone x2 + sigil x3 | sigil_forge |
| NG+ | 10 | 1 | 22 / 27 / 22 / 17 | 88 | vortexium_bar x4, voidstone x4 + sigil x4 | sigil_forge |

Every recipe = the band's spine + the class sigil + one thematic ingredient (listed per set below). The body piece costs one extra of the first spine item. T0 recipes are unlocked from the start; the rest unlock the usual way.

From T3 up a full class set out-defends base ore armor of the same tier (sporesteel 4 pieces = 27, a T3 class set = 32), which is the reason to commit to a class.

## Per-piece class stats

From the brief's class identities. `f` = 1 at T0, 2 at T1 ... 6 at T5, 7 at NG+.

| Class | Head | Body | Legs | Feet |
|---|---|---|---|---|
| Warrior | melee_damage 0.02f, knockback_resist 0.03f | max_hp 5f, melee_damage 0.02f | move_speed 0.015f, knockback_resist 0.03f | move_speed 0.015f, jump_height 0.03f |
| Mage | max_mana 5f, magic_damage 0.02f | max_mana 10f, cast_speed 0.02f | mana_regen 0.03f, move_speed 0.015f | move_speed 0.015f, max_mana 4f |
| Ranger | crit_chance 0.01f, ranged_damage 0.015f | ranged_damage 0.03f, crit_damage 0.03f | move_speed 0.015f, crit_chance 0.01f | move_speed 0.015f, jump_height 0.03f, dash_distance 0.04f |
| Summoner | minion_damage 0.02f, minion_count 0.2f | minion_hp 0.04f, minion_damage 0.02f | minion_speed 0.03f, move_speed 0.015f | move_speed 0.015f, minion_lifesteal 0.01f |

`minion_count` is fractional; the player gets `floor(total)` extra slots (`PlayerEquipment.minion_slots_bonus()`).

## New items and stations

| Id | Category | Recipe | Station |
|---|---|---|---|
| `warrior_sigil` | material | iron_bar x2, bone x2, leather x2 | sigil_forge |
| `mage_sigil` | material | iron_bar x2, crystal_shard x2, cloth x2 | sigil_forge |
| `ranger_sigil` | material | iron_bar x2, feather x3, silk x2 | sigil_forge |
| `summoner_sigil` | material | iron_bar x2, skull x1, spore_pod x2 | sigil_forge |
| `voidstone` | material | obsidian x4, voidpearl x1, vortexium_bar x1 (makes 2) | sigil_forge |
| `sigil_forge` | station | stone_brick x20, iron_bar x8, crystal_shard x4 | workbench |

`Stations` gains `loom`, `emberite_anvil` and `sigil_forge`. (The loom already existed as an item but was not a registered crafting station.) The NG+ sets each take one of the nine city sigils that already exist (`sigil_of_aldren`, `sigil_of_esmer`, `sigil_of_ister`, `sigil_of_durn`).

## The 120 sets

### Warrior

| Band | Tier | Set | Def | Pieces (head / body / legs / feet) | Thematic ingredient | Lore |
|---|---|---|---|---|---|---|
| T0 | 1 | **Berserker's Harness** | 4 | `berserkers_harness_helm` 1 / `berserkers_harness_plate` 1 / `berserkers_harness_greaves` 1 / `berserkers_harness_boots` 1 | bone x2 | Brisk's pit-fighters cut the sleeves off so the crowd could watch them bleed. |
| T0 | 1 | **Vanguard's Bulwark** | 4 | `vanguards_bulwark_helm` 1 / `vanguards_bulwark_plate` 1 / `vanguards_bulwark_greaves` 1 / `vanguards_bulwark_boots` 1 | leather x4 | Aldren drilled its vanguard to die in a line rather than live in a scatter. |
| T0 | 1 | **Pit Fighter's Rig** | 4 | `pit_fighters_rig_helm` 1 / `pit_fighters_rig_plate` 1 / `pit_fighters_rig_greaves` 1 / `pit_fighters_rig_boots` 1 | cloth x3 | The rig of a fighter who only ever won when the odds were bad enough to bet on. |
| T0 | 1 | **Battleworn Leathers** | 4 | `battleworn_leathers_helm` 1 / `battleworn_leathers_plate` 1 / `battleworn_leathers_greaves` 1 / `battleworn_leathers_boots` 1 | sticks x4 | Every strap has been cut and re-tied. Whoever owned it kept getting back up. |
| T1 | 3 | **Ironclad Guard** | 12 | `ironclad_guard_helm` 3 / `ironclad_guard_plate` 4 / `ironclad_guard_greaves` 3 / `ironclad_guard_boots` 2 | iron_bar x2 | Durn's foundries set the rivets facing outward on purpose. |
| T1 | 3 | **Warlord's Legacy** | 12 | `warlords_legacy_helm` 3 / `warlords_legacy_plate` 4 / `warlords_legacy_greaves` 3 / `warlords_legacy_boots` 2 | iron_bar x2 | Hesk's last warlord never stopped moving, because stopping is when they got you. |
| T1 | 3 | **Forge-Scarred Plate** | 12 | `forge_scarred_plate_helm` 3 / `forge_scarred_plate_plate` 4 / `forge_scarred_plate_greaves` 3 / `forge_scarred_plate_boots` 2 | coal x4 | Quenched in the same trough for forty years, until the steel forgot how to burn. |
| T1 | 3 | **Throne-Bound Armor** | 12 | `throne_bound_armor_helm` 3 / `throne_bound_armor_plate` 4 / `throne_bound_armor_greaves` 3 / `throne_bound_armor_boots` 2 | gold_bar x1 | Corvel's regents were armored while seated and unarmored the moment they bled. |
| T1 | 3 | **Blackguard's Chitin** | 12 | `blackguards_chitin_helm` 3 / `blackguards_chitin_plate` 4 / `blackguards_chitin_greaves` 3 / `blackguards_chitin_boots` 2 | grub_chitin x3 | Galt's blackguards harvested the hive and wore what they took. |
| T2 | 4 | **Silver Warden** | 20 | `silver_warden_helm` 5 / `silver_warden_plate` 6 / `silver_warden_greaves` 5 / `silver_warden_boots` 4 | silver_bar x1 | Esmer's wardens were paid to watch the backs of people who never looked up. |
| T2 | 4 | **Gladiator's Glory** | 20 | `gladiators_glory_helm` 5 / `gladiators_glory_plate` 6 / `gladiators_glory_greaves` 5 / `gladiators_glory_boots` 4 | gold_bar x2 | Fenn's arenas gilded the wounded, because the wounded sold more tickets. |
| T2 | 4 | **Spartan Discipline** | 20 | `spartan_discipline_helm` 5 / `spartan_discipline_plate` 6 / `spartan_discipline_greaves` 5 / `spartan_discipline_boots` 4 | silver_bar x2 | Ister trained its line to fear turning more than dying. |
| T2 | 4 | **Runeplate Guard** | 20 | `runeplate_guard_helm` 5 / `runeplate_guard_plate` 6 / `runeplate_guard_greaves` 5 / `runeplate_guard_boots` 4 | amethyst x2 | The runes only wake when the wearer is nearly gone. Corvel considered this a feature. |
| T2 | 4 | **Banner-Bearer's Harness** | 20 | `banner_bearers_harness_helm` 5 / `banner_bearers_harness_plate` 6 / `banner_bearers_harness_greaves` 5 / `banner_bearers_harness_boots` 4 | cloth x6 | The bearer's job was never to fight. It was to be visible from the back line. |
| T3 | 6 | **Grove-Warden Bark** | 32 | `grove_warden_bark_helm` 8 / `grove_warden_bark_plate` 10 / `grove_warden_bark_greaves` 8 / `grove_warden_bark_boots` 6 | fungal_sapling x2 | Barkskin grown, not forged. The Warden's grove still answers to whoever wears it. |
| T3 | 6 | **Stonebound Colossus** | 32 | `stonebound_colossus_helm` 8 / `stonebound_colossus_plate` 10 / `stonebound_colossus_greaves` 8 / `stonebound_colossus_boots` 6 | deep_stone x8 | The Stonebeds reward patience. They have had two hundred years of practice. |
| T3 | 6 | **Bladesinger's Coat** | 32 | `bladesingers_coat_helm` 8 / `bladesingers_coat_plate` 10 / `bladesingers_coat_greaves` 8 / `bladesingers_coat_boots` 6 | ruby x2 | Three notes and a rest. Bladesingers counted their killing in bars. |
| T3 | 6 | **Warcaller's Mantle** | 32 | `warcallers_mantle_helm` 8 / `warcallers_mantle_plate` 10 / `warcallers_mantle_greaves` 8 / `warcallers_mantle_boots` 6 | skull x3 | A warcaller never needed to win the whole field. Only the first man on it. |
| T3 | 6 | **Embered Forgeplate** | 32 | `embered_forgeplate_helm` 8 / `embered_forgeplate_plate` 10 / `embered_forgeplate_greaves` 8 / `embered_forgeplate_boots` 6 | ember_core x2 | Still carrying the heat of the forge that killed the smith who made it. |
| T4 | 7 | **Chained Titan** | 48 | `chained_titan_helm` 12 / `chained_titan_plate` 15 / `chained_titan_greaves` 12 / `chained_titan_boots` 9 | iron_bar x6 | The chains were not to hold the titan in. They were to bring the rest in with it. |
| T4 | 7 | **Colossus Shell** | 48 | `colossus_shell_helm` 12 / `colossus_shell_plate` 15 / `colossus_shell_greaves` 12 / `colossus_shell_boots` 9 | basalt x10 | It armours the wearer the way a wound armours itself: too late and too much. |
| T4 | 7 | **Siegebreaker Plate** | 48 | `siegebreaker_plate_helm` 12 / `siegebreaker_plate_plate` 15 / `siegebreaker_plate_greaves` 12 / `siegebreaker_plate_boots` 9 | obsidian_brick x8 | Built for the first blow against a gate, and useless once the gate was open. |
| T4 | 7 | **Pyre Knight Armor** | 48 | `pyre_knight_armor_helm` 12 / `pyre_knight_armor_plate` 15 / `pyre_knight_armor_greaves` 12 / `pyre_knight_armor_boots` 9 | ember_core x4 | The pyre was lit for her funeral. She has not yet consented to attend it. |
| T4 | 7 | **Ashen Guard Harness** | 48 | `ashen_guard_harness_helm` 12 / `ashen_guard_harness_plate` 15 / `ashen_guard_harness_greaves` 12 / `ashen_guard_harness_boots` 9 | ash_block x10 | The last ash-guard of the Halls held a corridor for eleven days and was never relieved. |
| T5 | 9 | **Void Chained Warlord** | 72 | `void_chained_warlord_helm` 18 / `void_chained_warlord_plate` 22 / `void_chained_warlord_greaves` 18 / `void_chained_warlord_boots` 14 | voidpearl x2 | Chained to the Mouth and still giving orders. The chains are the rank insignia. |
| T5 | 9 | **Ironhold Eternal** | 72 | `ironhold_eternal_helm` 18 / `ironhold_eternal_plate` 22 / `ironhold_eternal_greaves` 18 / `ironhold_eternal_boots` 14 | diamond x2 | Ironhold did not fall. It is simply no longer reachable, and neither is its last guard. |
| T5 | 9 | **Deep Warden's Shell** | 72 | `deep_wardens_shell_helm` 18 / `deep_wardens_shell_plate` 22 / `deep_wardens_shell_greaves` 18 / `deep_wardens_shell_boots` 14 | onyx x3 | The deep wardens learned that nothing in the Mouth comes when it is called politely. |
| T5 | 9 | **Stone Pact Armor** | 72 | `stone_pact_armor_helm` 18 / `stone_pact_armor_plate` 22 / `stone_pact_armor_greaves` 18 / `stone_pact_armor_boots` 14 | marble x12 | The pact was signed in the Stonebeds. The terms were simple: it keeps what you kill. |
| T5 | 9 | **Warlord's Chosen** | 72 | `warlords_chosen_helm` 18 / `warlords_chosen_plate` 22 / `warlords_chosen_greaves` 18 / `warlords_chosen_boots` 14 | heart_crystal x1 | Chosen is the warlord's word for it. The chosen themselves tend to use a shorter one. |
| NG+ | 10 | **The Ninth City Armor** | 88 | `the_ninth_city_helm` 22 / `the_ninth_city_plate` 27 / `the_ninth_city_greaves` 22 / `the_ninth_city_boots` 17 | sigil_of_aldren x1 | There were nine cities. Someone who has closed the Wells once is what the ninth left behind. |

### Mage

| Band | Tier | Set | Def | Pieces (head / body / legs / feet) | Thematic ingredient | Lore |
|---|---|---|---|---|---|---|
| T0 | 1 | **Scholar's Patience** | 4 | `scholars_patience_hood` 1 / `scholars_patience_robe` 1 / `scholars_patience_leggings` 1 / `scholars_patience_slippers` 1 | quill_and_ink x1 | Esmer's reading rooms were silent because the magic required it, not the librarians. |
| T0 | 1 | **Ink-Stained Robes** | 4 | `ink_stained_robes_hood` 1 / `ink_stained_robes_robe` 1 / `ink_stained_robes_leggings` 1 / `ink_stained_robes_slippers` 1 | cloth x4 | Someone annotated every book in Corvel's archive and never signed a single note. |
| T0 | 1 | **Apprentice's First Set** | 4 | `apprentices_first_set_hood` 1 / `apprentices_first_set_robe` 1 / `apprentices_first_set_leggings` 1 / `apprentices_first_set_slippers` 1 | leather x2 | Issued at the gate, taken back at the end of term. This one was never returned. |
| T0 | 1 | **Winterkin's Robes** | 4 | `winterkin_robes_hood` 1 / `winterkin_robes_robe` 1 / `winterkin_robes_leggings` 1 / `winterkin_robes_slippers` 1 | ice x6 | The winterkin walked out of Hesk in midwinter wearing this and nothing else. |
| T1 | 3 | **Arcanist's Vestments** | 12 | `arcanists_vestments_hood` 3 / `arcanists_vestments_robe` 4 / `arcanists_vestments_leggings` 3 / `arcanists_vestments_slippers` 2 | crystal_shard x3 | The first arcanists drank from the Wells. The vestments remember the taste. |
| T1 | 3 | **Spellweaver's Robes** | 12 | `spellweavers_robes_hood` 3 / `spellweavers_robes_robe` 4 / `spellweavers_robes_leggings` 3 / `spellweavers_robes_slippers` 2 | silk x4 | Woven on a Fenn loom by a weaver who could not cast and understood it anyway. |
| T1 | 3 | **Frostbound Scholar** | 12 | `frostbound_scholar_hood` 3 / `frostbound_scholar_robe` 4 / `frostbound_scholar_leggings` 3 / `frostbound_scholar_slippers` 2 | ice x8 | Hesk's frost scholars studied the Wells in winter because the cold kept them honest. |
| T1 | 3 | **Pyromancer's Mantle** | 12 | `pyromancers_mantle_hood` 3 / `pyromancers_mantle_robe` 4 / `pyromancers_mantle_leggings` 3 / `pyromancers_mantle_slippers` 2 | ember_core x1 | The mantle came back from the Ash Halls. Its owner is still listed as outstanding. |
| T1 | 3 | **Geomancer's Coat** | 12 | `geomancers_coat_hood` 3 / `geomancers_coat_robe` 4 / `geomancers_coat_leggings` 3 / `geomancers_coat_slippers` 2 | stone x12 | Durn's geomancers counted themselves part of the floor, and the floor agreed. |
| T2 | 4 | **Storm-Caller's Robe** | 20 | `storm_callers_robe_hood` 5 / `storm_callers_robe_robe` 6 / `storm_callers_robe_leggings` 5 / `storm_callers_robe_slippers` 4 | topaz x2 | Galt's storm-callers burned out young and were never short of volunteers. |
| T2 | 4 | **Runebinder's Vestments** | 20 | `runebinders_vestments_hood` 5 / `runebinders_vestments_robe` 6 / `runebinders_vestments_leggings` 5 / `runebinders_vestments_slippers` 4 | amethyst x3 | A runebinder works at arm's length. It is the single most dangerous habit in the craft. |
| T2 | 4 | **Emberweaver's Robes** | 20 | `emberweavers_robes_hood` 5 / `emberweavers_robes_robe` 6 / `emberweavers_robes_leggings` 5 / `emberweavers_robes_slippers` 4 | ember_core x2 | Woven from thread pulled through a flame. The weaver's hands did not survive it. |
| T2 | 4 | **Prism-Sage's Robe** | 20 | `prism_sages_robe_hood` 5 / `prism_sages_robe_robe` 6 / `prism_sages_robe_leggings` 5 / `prism_sages_robe_slippers` 4 | diamond x1 | The Crystal Caverns taught Brisk's sages that one light can be made to be several. |
| T2 | 4 | **Wellkeeper's Vestments** | 20 | `wellkeepers_vestments_hood` 5 / `wellkeepers_vestments_robe` 6 / `wellkeepers_vestments_leggings` 5 / `wellkeepers_vestments_slippers` 4 | mana_star x1 | Nine cities kept wellkeepers. Nine cities sent them down first. |
| T3 | 6 | **Bloomtender's Robe** | 32 | `bloomtenders_robe_hood` 8 / `bloomtenders_robe_robe` 10 / `bloomtenders_robe_leggings` 8 / `bloomtenders_robe_slippers` 6 | glowberries x6 | The Rotmother's garden had a tender once. She kept the good things growing too. |
| T3 | 6 | **Wildheart Vestments** | 32 | `wildheart_vestments_hood` 8 / `wildheart_vestments_robe` 10 / `wildheart_vestments_leggings` 8 / `wildheart_vestments_slippers` 6 | fungal_sapling x4 | Something in the Fungal Deeps decided that dying should be useful to someone. |
| T3 | 6 | **Plaguebearer's Coat** | 32 | `plaguebearers_coat_hood` 8 / `plaguebearers_coat_robe` 10 / `plaguebearers_coat_leggings` 8 / `plaguebearers_coat_slippers` 6 | spore_pod x5 | The plaguebearer's notes end mid-sentence. The sentence was about containment. |
| T3 | 6 | **Soulbound Mage** | 32 | `soulbound_mage_hood` 8 / `soulbound_mage_robe` 10 / `soulbound_mage_leggings` 8 / `soulbound_mage_slippers` 6 | sapphire x2 | Binding two souls is simple. The hard part was ever telling them apart afterwards. |
| T3 | 6 | **Mirror-Mage Armor** | 32 | `mirror_mage_armor_hood` 8 / `mirror_mage_armor_robe` 10 / `mirror_mage_armor_leggings` 8 / `mirror_mage_armor_slippers` 6 | glass x10 | There is one of these in Corvel's hall of mirrors. Nobody has confirmed which one. |
| T4 | 7 | **Starcaller's Mantle** | 48 | `starcallers_mantle_hood` 12 / `starcallers_mantle_robe` 15 / `starcallers_mantle_leggings` 12 / `starcallers_mantle_slippers` 9 | fallen_star x2 | Starcallers claimed the sky was still up there. From the Ash Halls, that was a radical position. |
| T4 | 7 | **Deep-Reader's Robe** | 48 | `deep_readers_robe_hood` 12 / `deep_readers_robe_robe` 15 / `deep_readers_robe_leggings` 12 / `deep_readers_robe_slippers` 9 | tome_of_the_wells x1 | The deeper the reader went, the better the text became. That was the problem. |
| T4 | 7 | **Void Scholar Vestments** | 48 | `void_scholar_vestments_hood` 12 / `void_scholar_vestments_robe` 15 / `void_scholar_vestments_leggings` 12 / `void_scholar_vestments_slippers` 9 | voidpearl x1 | A void scholar is someone who read the whole shelf and is now mostly footnotes. |
| T4 | 7 | **Ink Sage's Robe** | 48 | `ink_sages_robe_hood` 12 / `ink_sages_robe_robe` 15 / `ink_sages_robe_leggings` 12 / `ink_sages_robe_slippers` 9 | ancient_scroll x3 | The sage stopped writing in books and started writing in the air around himself. |
| T4 | 7 | **Chrono-Fracture Armor** | 48 | `chrono_fracture_armor_hood` 12 / `chrono_fracture_armor_robe` 15 / `chrono_fracture_armor_leggings` 12 / `chrono_fracture_armor_slippers` 9 | chroniclers_lens x1 | Time in the Mouth does not run; it pools. This armour is a cup for it. |
| T5 | 9 | **Hymn Singer's Robe** | 72 | `hymn_singers_robe_hood` 18 / `hymn_singers_robe_robe` 22 / `hymn_singers_robe_leggings` 18 / `hymn_singers_robe_slippers` 14 | mana_star x3 | The Choir sang the Wells quiet. One singer kept the note and would not put it down. |
| T5 | 9 | **Mouth-Touched Vestments** | 72 | `mouth_touched_vestments_hood` 18 / `mouth_touched_vestments_robe` 22 / `mouth_touched_vestments_leggings` 18 / `mouth_touched_vestments_slippers` 14 | voidpearl x3 | The Mouth touched this one and gave it back. Nobody has established why. |
| T5 | 9 | **Star-Woven Robe** | 72 | `star_woven_robe_hood` 18 / `star_woven_robe_robe` 22 / `star_woven_robe_leggings` 18 / `star_woven_robe_slippers` 14 | fallen_star x4 | Woven from thread that fell. Fenn paid a city's harvest for a bolt of it. |
| T5 | 9 | **Chronomancer's Loop** | 72 | `chronomancers_loop_hood` 18 / `chronomancers_loop_robe` 22 / `chronomancers_loop_leggings` 18 / `chronomancers_loop_slippers` 14 | chroniclers_journal x1 | The loop is not long. Three seconds is all anyone has ever got out of the Mouth for free. |
| T5 | 9 | **Voidcaller's Crown** | 72 | `voidcallers_crown_hood` 18 / `voidcallers_crown_robe` 22 / `voidcallers_crown_leggings` 18 / `voidcallers_crown_slippers` 14 | void_compass_charm x1 | A crown for calling the void. It answers. That was never the uncertain part. |
| NG+ | 10 | **Unmade Robes** | 88 | `unmade_robes_hood` 22 / `unmade_robes_robe` 27 / `unmade_robes_leggings` 22 / `unmade_robes_slippers` 17 | sigil_of_esmer x1 | Closing the Wells once leaves a person partly unwritten. The robes are what is left legible. |

### Ranger

| Band | Tier | Set | Def | Pieces (head / body / legs / feet) | Thematic ingredient | Lore |
|---|---|---|---|---|---|---|
| T0 | 1 | **Hush-Hide Leathers** | 4 | `hush_hide_leathers_cowl` 1 / `hush_hide_leathers_jerkin` 1 / `hush_hide_leathers_breeches` 1 / `hush_hide_leathers_treads` 1 | leather x3 | Cut from something that never heard the shot that took it. |
| T0 | 1 | **Trailwalker's Wrap** | 4 | `trailwalkers_wrap_cowl` 1 / `trailwalkers_wrap_jerkin` 1 / `trailwalkers_wrap_breeches` 1 / `trailwalkers_wrap_treads` 1 | cloth x3 | A trailwalker's only real skill is leaving before it becomes a fight. |
| T0 | 1 | **Hunter's First Kill** | 4 | `hunters_first_kill_cowl` 1 / `hunters_first_kill_jerkin` 1 / `hunters_first_kill_breeches` 1 / `hunters_first_kill_treads` 1 | bone x2 | Everyone keeps something from the first one. This is what this ranger kept. |
| T0 | 1 | **Moss-Cloak Leathers** | 4 | `moss_cloak_leathers_cowl` 1 / `moss_cloak_leathers_jerkin` 1 / `moss_cloak_leathers_breeches` 1 / `moss_cloak_leathers_treads` 1 | leaves x8 | Left in the Verdant Hills long enough that the hills took partial ownership. |
| T1 | 3 | **Deadeye's Focus** | 12 | `deadeyes_focus_cowl` 3 / `deadeyes_focus_jerkin` 4 / `deadeyes_focus_breeches` 3 / `deadeyes_focus_treads` 2 | iron_bar x2 | Ister's deadeyes were paid by the shot, which made them very patient men. |
| T1 | 3 | **Falconer's Harness** | 12 | `falconers_harness_cowl` 3 / `falconers_harness_jerkin` 4 / `falconers_harness_breeches` 3 / `falconers_harness_treads` 2 | feather x10 | Galt's falconers lost their birds in the Wells and kept wearing the gloves. |
| T1 | 3 | **Rootbound Cloak** | 12 | `rootbound_cloak_cowl` 3 / `rootbound_cloak_jerkin` 4 / `rootbound_cloak_breeches` 3 / `rootbound_cloak_treads` 2 | sapling x6 | The roots make arrows faster than a fletcher can. They also do not ask to be paid. |
| T1 | 3 | **Thorne's Wrap** | 12 | `thornes_wrap_cowl` 3 / `thornes_wrap_jerkin` 4 / `thornes_wrap_breeches` 3 / `thornes_wrap_treads` 2 | grub_chitin x2 | Thorne barbed every arrow he ever made and died of an infection from one of them. |
| T1 | 3 | **Longshot's Vest** | 12 | `longshots_vest_cowl` 3 / `longshots_vest_jerkin` 4 / `longshots_vest_breeches` 3 / `longshots_vest_treads` 2 | silk x3 | The record, from Ister's west wall, is still painted on the wall. |
| T2 | 4 | **Marksman's Coat** | 20 | `marksmans_coat_cowl` 5 / `marksmans_coat_jerkin` 6 / `marksmans_coat_breeches` 5 / `marksmans_coat_treads` 4 | silver_bar x2 | A marksman's coat is cut for standing where the fight is not. |
| T2 | 4 | **Beaststalker's Hide** | 20 | `beaststalkers_hide_cowl` 5 / `beaststalkers_hide_jerkin` 6 / `beaststalkers_hide_breeches` 5 / `beaststalkers_hide_treads` 4 | skull x2 | Eleven expeditions went for the small things. This one went for the big ones and came back. |
| T2 | 4 | **Bramble-Archer's Vest** | 20 | `bramble_archers_vest_cowl` 5 / `bramble_archers_vest_jerkin` 6 / `bramble_archers_vest_breeches` 5 / `bramble_archers_vest_treads` 4 | fungal_sapling x3 | Bramble archers fletched with thorn and never once apologised for it. |
| T2 | 4 | **Windrunner's Leathers** | 20 | `windrunners_leathers_cowl` 5 / `windrunners_leathers_jerkin` 6 / `windrunners_leathers_breeches` 5 / `windrunners_leathers_treads` 4 | feather x12 | Everything that could be cut off this set has been cut off it. |
| T2 | 4 | **Ranger-Captain's Coat** | 20 | `ranger_captains_coat_cowl` 5 / `ranger_captains_coat_jerkin` 6 / `ranger_captains_coat_breeches` 5 / `ranger_captains_coat_treads` 4 | gold_bar x2 | Nine cities sent rangers down. Exactly one captain's coat ever came back up. |
| T3 | 6 | **Packleader's Pelts** | 32 | `packleaders_pelts_cowl` 8 / `packleaders_pelts_jerkin` 10 / `packleaders_pelts_breeches` 8 / `packleaders_pelts_treads` 6 | jade x2 | A packleader does not hunt better alone. That is the whole of the philosophy. |
| T3 | 6 | **Silentfoot Wraps** | 32 | `silentfoot_wraps_cowl` 8 / `silentfoot_wraps_jerkin` 10 / `silentfoot_wraps_breeches` 8 / `silentfoot_wraps_treads` 6 | silk x8 | The wraps do not hide you. They make the room stop expecting you. |
| T3 | 6 | **Trailblazer's Kit** | 32 | `trailblazers_kit_cowl` 8 / `trailblazers_kit_jerkin` 10 / `trailblazers_kit_breeches` 8 / `trailblazers_kit_treads` 6 | surveyors_compass x1 | A trailblazer's kit is mostly a way of never losing something you have already hurt. |
| T3 | 6 | **Warden-of-Woods Vest** | 32 | `warden_of_woods_vest_cowl` 8 / `warden_of_woods_vest_jerkin` 10 / `warden_of_woods_vest_breeches` 8 / `warden_of_woods_vest_treads` 6 | living_planks x6 | The Warden's woods did the holding. The vest only ever had to ask. |
| T3 | 6 | **Pit-Sniper's Rig** | 32 | `pit_snipers_rig_cowl` 8 / `pit_snipers_rig_jerkin` 10 / `pit_snipers_rig_breeches` 8 / `pit_snipers_rig_treads` 6 | vortexium_bar x1 | Pit snipers worked the Mouth's edge, one shot at a time, for years. |
| T4 | 7 | **Ash-Walker's Cloak** | 48 | `ash_walkers_cloak_cowl` 12 / `ash_walkers_cloak_jerkin` 15 / `ash_walkers_cloak_breeches` 12 / `ash_walkers_cloak_treads` 9 | ash_block x8 | Ash-walkers crossed the Halls by never being where the last kill happened. |
| T4 | 7 | **Duskhunter's Leathers** | 48 | `duskhunters_leathers_cowl` 12 / `duskhunters_leathers_jerkin` 15 / `duskhunters_leathers_breeches` 12 / `duskhunters_leathers_treads` 9 | obsidian_bar x3 | A duskhunter does not start fights. A duskhunter finishes other people's. |
| T4 | 7 | **Throat-Cutter's Wrap** | 48 | `throat_cutters_wrap_cowl` 12 / `throat_cutters_wrap_jerkin` 15 / `throat_cutters_wrap_breeches` 12 / `throat_cutters_wrap_treads` 9 | onyx x2 | Marking them first is a courtesy the wrap extends to its wearer, not to them. |
| T4 | 7 | **Windstep Coat** | 48 | `windstep_coat_cowl` 12 / `windstep_coat_jerkin` 15 / `windstep_coat_breeches` 12 / `windstep_coat_treads` 9 | feather x20 | The coat does not make you fly. It makes the air argue about letting you down. |
| T4 | 7 | **Deepsight Vest** | 48 | `deepsight_vest_cowl` 12 / `deepsight_vest_jerkin` 15 / `deepsight_vest_breeches` 12 / `deepsight_vest_treads` 9 | chroniclers_lens x1 | Deepsight was meant for finding ore. Finding other things was an accident nobody fixed. |
| T5 | 9 | **Perfect Shot Focus** | 72 | `perfect_shot_focus_cowl` 18 / `perfect_shot_focus_jerkin` 22 / `perfect_shot_focus_breeches` 18 / `perfect_shot_focus_treads` 14 | diamond x2 | Five is the number. Nobody has ever satisfactorily explained why it is not six. |
| T5 | 9 | **Ghoststep Cloak** | 72 | `ghoststep_cloak_cowl` 18 / `ghoststep_cloak_jerkin` 22 / `ghoststep_cloak_breeches` 18 / `ghoststep_cloak_treads` 14 | voidpearl x2 | The cloak was recovered from a corridor with footprints going in and none coming out. |
| T5 | 9 | **Star-Hunter's Rig** | 72 | `star_hunters_rig_cowl` 18 / `star_hunters_rig_jerkin` 22 / `star_hunters_rig_breeches` 18 / `star_hunters_rig_treads` 14 | fallen_star x3 | Star-hunters shot at things in the dark on the theory that something would be hit. |
| T5 | 9 | **Silent Watcher's Mantle** | 72 | `silent_watchers_mantle_cowl` 18 / `silent_watchers_mantle_jerkin` 22 / `silent_watchers_mantle_breeches` 18 / `silent_watchers_mantle_treads` 14 | jade x4 | The silent watchers chose one thing each and waited however long it took. |
| T5 | 9 | **Fang Armor** | 72 | `fang_armor_cowl` 18 / `fang_armor_jerkin` 22 / `fang_armor_breeches` 18 / `fang_armor_treads` 14 | emberite_bar x4 | Built from the teeth of something that fell a very long way and kept biting. |
| NG+ | 10 | **Well-Forged Hunter** | 88 | `well_forged_hunter_cowl` 22 / `well_forged_hunter_jerkin` 27 / `well_forged_hunter_breeches` 22 / `well_forged_hunter_treads` 17 | sigil_of_ister x1 | Nine Wells, nine shots. Someone who has closed them once does not miss any more. |

### Summoner

| Band | Tier | Set | Def | Pieces (head / body / legs / feet) | Thematic ingredient | Lore |
|---|---|---|---|---|---|---|
| T0 | 1 | **Bone-Charm Robes** | 4 | `bone_charm_robes_veil` 1 / `bone_charm_robes_vestment` 1 / `bone_charm_robes_wraps` 1 / `bone_charm_robes_sandals` 1 | bone x4 | Every charm is a knuckle from someone who agreed to the arrangement first. |
| T0 | 1 | **Whisper-Bound Leathers** | 4 | `whisper_bound_leathers_veil` 1 / `whisper_bound_leathers_vestment` 1 / `whisper_bound_leathers_wraps` 1 / `whisper_bound_leathers_sandals` 1 | cloth x3 | The whispering is instructions. It only works if the instructor holds position. |
| T0 | 1 | **Hive-Tender's Wrap** | 4 | `hive_tenders_wrap_veil` 1 / `hive_tenders_wrap_vestment` 1 / `hive_tenders_wrap_wraps` 1 / `hive_tenders_wrap_sandals` 1 | silk x4 | Galt's hive-tenders kept the brood warm with their own body heat and lost toes to it. |
| T0 | 1 | **Rot-Priest's Robes** | 4 | `rot_priests_robes_veil` 1 / `rot_priests_robes_vestment` 1 / `rot_priests_robes_wraps` 1 / `rot_priests_robes_sandals` 1 | spore_pod x3 | The rot-priests took a tithe from every death they arranged. It kept them healthy. |
| T1 | 3 | **Necromancer's Vestments** | 12 | `necromancers_vestments_veil` 3 / `necromancers_vestments_vestment` 4 / `necromancers_vestments_wraps` 3 / `necromancers_vestments_sandals` 2 | bone x6 | Durn's necromancers never mourned a servant. They invoiced for it. |
| T1 | 3 | **Beastmaster's Hide** | 12 | `beastmasters_hide_veil` 3 / `beastmasters_hide_vestment` 4 / `beastmasters_hide_wraps` 3 / `beastmasters_hide_sandals` 2 | leather x8 | Heavier beasts hit harder. Esmer's beastmasters considered the trade obvious. |
| T1 | 3 | **Sporebound Robes** | 12 | `sporebound_robes_veil` 3 / `sporebound_robes_vestment` 4 / `sporebound_robes_wraps` 3 / `sporebound_robes_sandals` 2 | spore_pod x6 | The Rotmother's children were never meant to be worth more alive than dead. |
| T1 | 3 | **Rootcaller's Mantle** | 12 | `rootcallers_mantle_veil` 3 / `rootcallers_mantle_vestment` 4 / `rootcallers_mantle_wraps` 3 / `rootcallers_mantle_sandals` 2 | sapling x8 | Rootcallers did not command their servants. They asked the floor to help. |
| T1 | 3 | **Bone-Whisperer's Coat** | 12 | `bone_whisperers_coat_veil` 3 / `bone_whisperers_coat_vestment` 4 / `bone_whisperers_coat_wraps` 3 / `bone_whisperers_coat_sandals` 2 | skull x4 | Each one sings a different note. Enough of them and the chord does the work. |
| T2 | 4 | **Ember-Keeper's Robes** | 20 | `ember_keepers_robes_veil` 5 / `ember_keepers_robes_vestment` 6 / `ember_keepers_robes_wraps` 5 / `ember_keepers_robes_sandals` 4 | ember_core x2 | The ember-keepers of the Ash Halls lit their servants and sent them walking. |
| T2 | 4 | **Hive-Mind Vestments** | 20 | `hive_mind_vestments_veil` 5 / `hive_mind_vestments_vestment` 6 / `hive_mind_vestments_wraps` 5 / `hive_mind_vestments_sandals` 4 | grub_chitin x5 | The Hive Mother shared pain across the brood. Her servants rarely noticed. |
| T2 | 4 | **Wraithcaller's Mantle** | 20 | `wraithcallers_mantle_veil` 5 / `wraithcallers_mantle_vestment` 6 / `wraithcallers_mantle_wraps` 5 / `wraithcallers_mantle_sandals` 4 | voidpearl x1 | A wraithcaller's servants were never entirely required to be present. |
| T2 | 4 | **Runeswarm Robes** | 20 | `runeswarm_robes_veil` 5 / `runeswarm_robes_vestment` 6 / `runeswarm_robes_wraps` 5 / `runeswarm_robes_sandals` 4 | amethyst x3 | Runeswarm is a counting spell. The servants do the counting without being told the number. |
| T2 | 4 | **Chitterlord's Mantle** | 20 | `chitterlords_mantle_veil` 5 / `chitterlords_mantle_vestment` 6 / `chitterlords_mantle_wraps` 5 / `chitterlords_mantle_sandals` 4 | grub_chitin x6 | The chittering is encouragement. It does not carry more than four tiles. |
| T3 | 6 | **Drowned Conductor's Robes** | 32 | `drowned_conductors_robes_veil` 8 / `drowned_conductors_robes_vestment` 10 / `drowned_conductors_robes_wraps` 8 / `drowned_conductors_robes_sandals` 6 | silver_bar x4 | The Drowned Choir conducted in water, where one note reaches everybody at once. |
| T3 | 6 | **Ash Shaman Vestments** | 32 | `ash_shaman_vestments_veil` 8 / `ash_shaman_vestments_vestment` 10 / `ash_shaman_vestments_wraps` 8 / `ash_shaman_vestments_sandals` 6 | ash_block x6 | The ash shamans held that nothing should be allowed to finish burning. |
| T3 | 6 | **Wisp-Binder's Coat** | 32 | `wisp_binders_coat_veil` 8 / `wisp_binders_coat_vestment` 10 / `wisp_binders_coat_wraps` 8 / `wisp_binders_coat_sandals` 6 | glow_mushroom x8 | A wisp-binder never wastes a death. It is the only resource down here with a steady supply. |
| T3 | 6 | **Fungal Lord Vestments** | 32 | `fungal_lord_vestments_veil` 8 / `fungal_lord_vestments_vestment` 10 / `fungal_lord_vestments_wraps` 8 / `fungal_lord_vestments_sandals` 6 | purple_mushroom x10 | The Fungal Deeps do not heal a wound. They occupy it and start paying rent. |
| T3 | 6 | **Throng-Lord Armor** | 32 | `throng_lord_armor_veil` 8 / `throng_lord_armor_vestment` 10 / `throng_lord_armor_wraps` 8 / `throng_lord_armor_sandals` 6 | bone x12 | A throng-lord's servants are worthless alone and have never once been alone. |
| T4 | 7 | **Swarm-Caller's Robes** | 48 | `swarm_callers_robes_veil` 12 / `swarm_callers_robes_vestment` 15 / `swarm_callers_robes_wraps` 12 / `swarm_callers_robes_sandals` 9 | spore_pod x10 | The swarm pays for itself, provided something keeps dying to seed it. |
| T4 | 7 | **Gate-Keeper Vestments** | 48 | `gate_keeper_vestments_veil` 12 / `gate_keeper_vestments_vestment` 15 / `gate_keeper_vestments_wraps` 12 / `gate_keeper_vestments_sandals` 9 | obsidian_brick x6 | The gate is the strongest point of any wall. Esmer's keepers summoned at the gate. |
| T4 | 7 | **Eggkeeper's Wrap** | 48 | `eggkeepers_wrap_veil` 12 / `eggkeepers_wrap_vestment` 15 / `eggkeepers_wrap_wraps` 12 / `eggkeepers_wrap_sandals` 9 | egg x6 | Hive Mother's clutch. Somebody walked out of the nest with three and was not followed. |
| T4 | 7 | **Well-Tender's Robes** | 48 | `well_tenders_robes_veil` 12 / `well_tenders_robes_vestment` 15 / `well_tenders_robes_wraps` 12 / `well_tenders_robes_sandals` 9 | well_bell x1 | Well-tenders stood in the shallows and kept the things that came up alive. |
| T4 | 7 | **Soulbound Summoner** | 48 | `soulbound_summoner_veil` 12 / `soulbound_summoner_vestment` 15 / `soulbound_summoner_wraps` 12 / `soulbound_summoner_sandals` 9 | heart_crystal x1 | Soulbinding is not affection. It is a way of being paid when they stop working. |
| T5 | 9 | **Legion's Crown** | 72 | `legions_crown_veil` 18 / `legions_crown_vestment` 22 / `legions_crown_wraps` 18 / `legions_crown_sandals` 14 | skull x9 | A crown is just the thing a legion has to agree to look at. |
| T5 | 9 | **Titan-Caller Armor** | 72 | `titan_caller_armor_veil` 18 / `titan_caller_armor_vestment` 22 / `titan_caller_armor_wraps` 18 / `titan_caller_armor_sandals` 14 | vortexium_bar x4 | Something in the Mouth is enormous. The armour knows how to ask it for the trick. |
| T5 | 9 | **Choir's Heir Robes** | 72 | `choirs_heir_robes_veil` 18 / `choirs_heir_robes_vestment` 22 / `choirs_heir_robes_wraps` 18 / `choirs_heir_robes_sandals` 14 | heart_of_vael x1 | The Choir left an heir. The inheritance was the harvest, not the singing. |
| T5 | 9 | **Void-Shepherd Vestments** | 72 | `void_shepherd_vestments_veil` 18 / `void_shepherd_vestments_vestment` 22 / `void_shepherd_vestments_wraps` 18 / `void_shepherd_vestments_sandals` 14 | bone x20 | A shepherd's first job is the fence. Everything else about the job is optional. |
| T5 | 9 | **Voidswarm Mantle** | 72 | `voidswarm_mantle_veil` 18 / `voidswarm_mantle_vestment` 22 / `voidswarm_mantle_wraps` 18 / `voidswarm_mantle_sandals` 14 | spore_pod x16 | The swarm was already in the void. The mantle only introduced it to the idea of spreading. |
| NG+ | 10 | **The Return Robes** | 88 | `the_return_robes_veil` 22 / `the_return_robes_vestment` 27 / `the_return_robes_wraps` 22 / `the_return_robes_sandals` 17 | sigil_of_durn x1 | Whoever closes the Wells comes back. The robes argue that so should everyone they brought. |

The full per-piece record (name, desc, stats, colours) is `files/step36/data/armor_catalog.json`; recipes are `data/armor_recipes.json`.

## Files created
- `data/armor_catalog.json` — 480 pieces + 6 new items (loaded after `weapons_catalog.json`)
- `data/armor_recipes.json` — 486 recipes (loaded after `recipes.json`)
- `data/armor_sets.json` — one record per set: pieces, bonus, mechanics (task 39), overlay paths (task 38), probe steps
- `assets/items/*.png` — 486 icons, 32x32
- `scripts/items/armor_sets.gd` — `ArmorSets`, static lookup over `armor_sets.json`
- `tests/armor_probe.gd`

## Files edited
- `scripts/items/item_registry.gd` — `const ARMOR_PATH`, and `ARMOR_PATH` added to the catalog list `_ensure_loaded()` merges.
- `scripts/crafting/recipe_registry.gd` — `const ARMOR_RECIPES_PATH`; `_ensure_loaded()` appends that file's recipes; new `_extra_recipe_entries()`.
- `scripts/crafting/stations.gd` — `LOOM`, `EMBERITE_ANVIL`, `SIGIL_FORGE` in the consts, `ALL` and `DISPLAY_NAMES`.
- `cline_tasks/tools/run_tests.sh` — `armor_probe:72:36`.

## Steps
1. `python3 cline_tasks/tools/apply_step36.py --step 36 --check`, then without `--check`.
2. If it reports a missing anchor, make that one edit by hand exactly as printed (the three edits above), then re-run: it skips what is already done.
3. `godot --headless --path . --import`
4. `godot --headless -s res://tests/armor_probe.gd` and then `GODOT=godot bash cline_tasks/tools/run_tests.sh`.

## Done when
- `armor_probe` PASS >= 72, FAIL = 0 (it reaches 90 once task 40 is in).
- Every existing baseline is unchanged (`36_INDEX.md`, "Baselines"), boot has 0 SCRIPT ERROR.
- In game: the crafting list at a loom shows the 16 T0 pieces; a Sigil Forge can be built at a workbench.

## Commit message
```
Task 36: class armor data — 120 sets, 480 pieces, 480 recipes, 486 icons

Adds data/armor_catalog.json, armor_recipes.json and armor_sets.json, the
ArmorSets lookup, 4 class sigils, voidstone and the Sigil Forge, and registers
the loom, emberite anvil and sigil forge as stations. Icons are drawn with the
project's pixr renderer. New probe: armor_probe.
```
