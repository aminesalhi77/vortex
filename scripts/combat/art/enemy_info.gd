class_name EnemyInfo
extends RefCounted
## Per-enemy facts lifted from enemy_sheets.json so nothing needs the sheets:
## archetype, biome, size class, original cell size, idle-frame bounds
## (sheet px, feet origin) and the death animation length in seconds.

const DATA := {
	"roadside_bandit": {"arch": "brawler", "biome": "verdant_hills", "size": "M", "cell": 48, "bb": [-20, -36, 24, 0], "die": 0.72},
	"blightback_boar": {"arch": "charger", "biome": "verdant_hills", "size": "L", "cell": 64, "bb": [-31, -36, 31, 0], "die": 0.72},
	"hollow_farmer": {"arch": "brawler", "biome": "verdant_hills", "size": "M", "cell": 48, "bb": [-20, -42, 24, 0], "die": 0.72},
	"hedge_hermit": {"arch": "ranged", "biome": "verdant_hills", "size": "M", "cell": 48, "bb": [-19, -42, 24, 0], "die": 0.72},
	"moss_hood": {"arch": "ranged", "biome": "verdant_hills", "size": "M", "cell": 48, "bb": [-19, -42, 23, 0], "die": 0.72},
	"bramble_archer": {"arch": "ranged", "biome": "verdant_hills", "size": "M", "cell": 48, "bb": [-17, -41, 24, 0], "die": 0.72},
	"waylayer": {"arch": "ranged", "biome": "verdant_hills", "size": "M", "cell": 48, "bb": [-17, -41, 24, 0], "die": 0.72},
	"dusk_cutthroat": {"arch": "charger", "biome": "verdant_hills", "size": "M", "cell": 48, "bb": [-24, -40, 24, 0], "die": 0.72},
	"satchel_fox": {"arch": "charger", "biome": "verdant_hills", "size": "S", "cell": 32, "bb": [-16, -19, 16, 0], "die": 0.72},
	"hill_wolf": {"arch": "charger", "biome": "verdant_hills", "size": "L", "cell": 64, "bb": [-32, -34, 31, 0], "die": 0.72},
	"thornbee_swarm": {"arch": "flyer", "biome": "verdant_hills", "size": "L", "cell": 64, "bb": [-32, -51, 32, 0], "die": 0.72},
	"hollow_sheep": {"arch": "charger", "biome": "verdant_hills", "size": "S", "cell": 32, "bb": [-16, -25, 16, 0], "die": 0.72},
	"hollow_shepherd": {"arch": "summoner", "biome": "verdant_hills", "size": "L", "cell": 64, "bb": [-27, -39, 29, 0], "die": 0.72},
	"alpha_wolf": {"arch": "charger", "biome": "verdant_hills", "size": "XL", "cell": 96, "bb": [-48, -51, 46, 0], "die": 0.72},
	"bandit_chief": {"arch": "brute", "biome": "verdant_hills", "size": "L", "cell": 64, "bb": [-25, -46, 31, 0], "die": 0.96},
	"wandering_mage": {"arch": "ranged", "biome": "verdant_hills", "size": "L", "cell": 64, "bb": [-25, -55, 30, 0], "die": 0.72},
	"druid_of_the_rot": {"arch": "summoner", "biome": "verdant_hills", "size": "BOSS", "cell": 128, "bb": [-56, -118, 56, 0], "die": 0.72},
	"cave_troll": {"arch": "brute", "biome": "topsoil_caves", "size": "XL", "cell": 96, "bb": [-38, -74, 48, 0], "die": 0.96},
	"fungal_grunt": {"arch": "brawler", "biome": "topsoil_caves", "size": "M", "cell": 48, "bb": [-19, -41, 23, 0], "die": 0.72},
	"blind_prophet": {"arch": "ranged", "biome": "topsoil_caves", "size": "M", "cell": 48, "bb": [-15, -42, 18, 0], "die": 0.72},
	"spore_caller": {"arch": "summoner", "biome": "topsoil_caves", "size": "M", "cell": 48, "bb": [-20, -44, 20, 0], "die": 0.72},
	"bone_thrower": {"arch": "ranged", "biome": "topsoil_caves", "size": "M", "cell": 48, "bb": [-15, -42, 21, 0], "die": 0.72},
	"tunnel_scout": {"arch": "ranged", "biome": "topsoil_caves", "size": "M", "cell": 48, "bb": [-17, -41, 24, 0], "die": 0.72},
	"rat_lord": {"arch": "summoner", "biome": "topsoil_caves", "size": "L", "cell": 64, "bb": [-27, -47, 29, 0], "die": 0.72},
	"mother_slime": {"arch": "slime", "biome": "topsoil_caves", "size": "L", "cell": 64, "bb": [-32, -50, 32, 0], "die": 0.92},
	"web_lurker": {"arch": "charger", "biome": "topsoil_caves", "size": "L", "cell": 64, "bb": [-32, -36, 30, 0], "die": 0.72},
	"lost_delver": {"arch": "charger", "biome": "topsoil_caves", "size": "L", "cell": 64, "bb": [-32, -29, 31, 0], "die": 0.72},
	"rootbat_swarm": {"arch": "flyer", "biome": "topsoil_caves", "size": "L", "cell": 64, "bb": [-31, -56, 32, 0], "die": 0.72},
	"lamp_mole": {"arch": "burrower", "biome": "topsoil_caves", "size": "L", "cell": 64, "bb": [-23, -43, 32, 0], "die": 0.72},
	"slimeling": {"arch": "slime", "biome": "topsoil_caves", "size": "S", "cell": 32, "bb": [-16, -32, 16, 0], "die": 0.92},
	"burrow_rat": {"arch": "brawler", "biome": "topsoil_caves", "size": "S", "cell": 32, "bb": [-14, -20, 16, 0], "die": 0.72},
	"ghost_rat": {"arch": "flyer", "biome": "topsoil_caves", "size": "S", "cell": 32, "bb": [-16, -19, 16, 0], "die": 0.72},
	"bramble_shaman": {"arch": "ranged", "biome": "topsoil_caves", "size": "L", "cell": 64, "bb": [-25, -46, 31, 0], "die": 0.72},
	"crowned_gnawer": {"arch": "summoner", "biome": "topsoil_caves", "size": "BOSS", "cell": 128, "bb": [-60, -62, 60, 0], "die": 0.72},
	"web_matron": {"arch": "summoner", "biome": "topsoil_caves", "size": "BOSS", "cell": 128, "bb": [-60, -75, 60, 0], "die": 0.72},
	"moldmask_crone": {"arch": "ranged", "biome": "topsoil_caves", "size": "L", "cell": 64, "bb": [-26, -51, 31, 0], "die": 0.72},
	"rock_golem": {"arch": "brute", "biome": "stonebeds", "size": "L", "cell": 64, "bb": [-26, -44, 29, 0], "die": 0.96},
	"stone_mimic": {"arch": "sentinel", "biome": "stonebeds", "size": "L", "cell": 64, "bb": [-23, -50, 26, 0], "die": 0.72},
	"iron_sentinel": {"arch": "sentinel", "biome": "stonebeds", "size": "L", "cell": 64, "bb": [-20, -56, 22, 0], "die": 0.72},
	"dust_wraith": {"arch": "flyer", "biome": "stonebeds", "size": "L", "cell": 64, "bb": [-32, -59, 32, 0], "die": 0.72},
	"geomancer": {"arch": "ranged", "biome": "stonebeds", "size": "M", "cell": 48, "bb": [-20, -42, 24, 0], "die": 0.72},
	"boulder_thrower": {"arch": "ranged", "biome": "stonebeds", "size": "L", "cell": 64, "bb": [-25, -54, 32, 0], "die": 0.72},
	"quake_archer": {"arch": "ranged", "biome": "stonebeds", "size": "M", "cell": 48, "bb": [-18, -41, 24, 0], "die": 0.72},
	"shard_master": {"arch": "ranged", "biome": "stonebeds", "size": "M", "cell": 48, "bb": [-16, -42, 20, 0], "die": 0.72},
	"golem_binder": {"arch": "summoner", "biome": "stonebeds", "size": "L", "cell": 64, "bb": [-27, -52, 29, 0], "die": 0.72},
	"cave_assassin": {"arch": "charger", "biome": "stonebeds", "size": "M", "cell": 48, "bb": [-24, -32, 24, 0], "die": 0.72},
	"stone_stalker": {"arch": "charger", "biome": "stonebeds", "size": "L", "cell": 64, "bb": [-32, -40, 31, 0], "die": 0.72},
	"deep_worm": {"arch": "burrower", "biome": "stonebeds", "size": "L", "cell": 64, "bb": [-23, -50, 32, 0], "die": 0.72},
	"pebble_crab": {"arch": "bomber", "biome": "stonebeds", "size": "S", "cell": 32, "bb": [-15, -20, 14, 0], "die": 0.3},
	"ironclad_golem": {"arch": "brute", "biome": "stonebeds", "size": "XL", "cell": 96, "bb": [-39, -73, 48, 0], "die": 0.96},
	"mimic_mother": {"arch": "sentinel", "biome": "stonebeds", "size": "BOSS", "cell": 128, "bb": [-50, -114, 53, 0], "die": 0.72},
	"dust_lord": {"arch": "ranged", "biome": "stonebeds", "size": "L", "cell": 64, "bb": [-24, -37, 31, 0], "die": 0.72},
	"shard_princess": {"arch": "brawler", "biome": "stonebeds", "size": "L", "cell": 64, "bb": [-26, -48, 31, 0], "die": 0.72},
	"tunnel_tyrant": {"arch": "burrower", "biome": "stonebeds", "size": "BOSS", "cell": 128, "bb": [-49, -84, 60, 0], "die": 0.72},
	"prism_golem": {"arch": "brute", "biome": "crystal_caverns", "size": "L", "cell": 64, "bb": [-26, -49, 30, 0], "die": 0.96},
	"crystal_brute": {"arch": "brute", "biome": "crystal_caverns", "size": "L", "cell": 64, "bb": [-26, -45, 30, 0], "die": 0.96},
	"choral_wisp": {"arch": "flyer", "biome": "crystal_caverns", "size": "L", "cell": 64, "bb": [-29, -53, 32, 0], "die": 0.72},
	"crystal_mage": {"arch": "ranged", "biome": "crystal_caverns", "size": "M", "cell": 48, "bb": [-19, -42, 23, 0], "die": 0.72},
	"refraction": {"arch": "bomber", "biome": "crystal_caverns", "size": "S", "cell": 32, "bb": [-14, -30, 14, 0], "die": 0.3},
	"shard_thrower": {"arch": "ranged", "biome": "crystal_caverns", "size": "L", "cell": 64, "bb": [-24, -43, 32, 0], "die": 0.72},
	"prism_caller": {"arch": "summoner", "biome": "crystal_caverns", "size": "M", "cell": 48, "bb": [-18, -44, 19, 0], "die": 0.72},
	"crystal_queen": {"arch": "sentinel", "biome": "crystal_caverns", "size": "XL", "cell": 96, "bb": [-33, -83, 35, 0], "die": 0.72},
	"crystal_spider": {"arch": "charger", "biome": "crystal_caverns", "size": "L", "cell": 64, "bb": [-32, -35, 31, 0], "die": 0.72},
	"reflection": {"arch": "brawler", "biome": "crystal_caverns", "size": "M", "cell": 48, "bb": [-15, -42, 20, 0], "die": 0.72},
	"crystal_larva_swarm": {"arch": "slime", "biome": "crystal_caverns", "size": "L", "cell": 64, "bb": [-32, -53, 32, 0], "die": 0.92},
	"prism_bat": {"arch": "flyer", "biome": "crystal_caverns", "size": "L", "cell": 64, "bb": [-28, -27, 32, 0], "die": 0.72},
	"prismatic_reflection": {"arch": "brawler", "biome": "crystal_caverns", "size": "L", "cell": 64, "bb": [-19, -55, 27, 0], "die": 0.72},
	"wisp_choir": {"arch": "flyer", "biome": "crystal_caverns", "size": "BOSS", "cell": 128, "bb": [-64, -92, 64, 0], "die": 0.72},
	"crystal_countess": {"arch": "ranged", "biome": "crystal_caverns", "size": "L", "cell": 64, "bb": [-18, -55, 25, 0], "die": 0.72},
	"forgotten_king_of_crystal": {"arch": "brute", "biome": "crystal_caverns", "size": "BOSS", "cell": 128, "bb": [-54, -66, 64, 0], "die": 0.96},
	"mirror_twin": {"arch": "brawler", "biome": "crystal_caverns", "size": "L", "cell": 64, "bb": [-18, -55, 28, 0], "die": 0.72},
	"mushroom_knight": {"arch": "brawler", "biome": "fungal_deeps", "size": "M", "cell": 48, "bb": [-20, -37, 23, 0], "die": 0.72},
	"rot_troll": {"arch": "brute", "biome": "fungal_deeps", "size": "L", "cell": 64, "bb": [-25, -55, 31, 0], "die": 0.96},
	"spore_priest": {"arch": "ranged", "biome": "fungal_deeps", "size": "M", "cell": 48, "bb": [-14, -42, 17, 0], "die": 0.72},
	"mycelium_mage": {"arch": "ranged", "biome": "fungal_deeps", "size": "L", "cell": 64, "bb": [-24, -51, 31, 0], "die": 0.72},
	"spore_thrower": {"arch": "ranged", "biome": "fungal_deeps", "size": "L", "cell": 64, "bb": [-24, -54, 32, 0], "die": 0.72},
	"cap_sniper": {"arch": "ranged", "biome": "fungal_deeps", "size": "M", "cell": 48, "bb": [-15, -41, 24, 0], "die": 0.72},
	"rotmother_cultist": {"arch": "summoner", "biome": "fungal_deeps", "size": "M", "cell": 48, "bb": [-15, -44, 15, 0], "die": 0.72},
	"fungal_queen": {"arch": "sentinel", "biome": "fungal_deeps", "size": "BOSS", "cell": 128, "bb": [-50, -100, 53, 0], "die": 0.72},
	"rot_hound": {"arch": "charger", "biome": "fungal_deeps", "size": "L", "cell": 64, "bb": [-32, -36, 31, 0], "die": 0.72},
	"cap_crawler": {"arch": "charger", "biome": "fungal_deeps", "size": "L", "cell": 64, "bb": [-32, -30, 31, 0], "die": 0.72},
	"spore_wyrm": {"arch": "burrower", "biome": "fungal_deeps", "size": "L", "cell": 64, "bb": [-22, -55, 32, 0], "die": 0.72},
	"poison_cloud": {"arch": "bomber", "biome": "fungal_deeps", "size": "L", "cell": 64, "bb": [-28, -51, 26, 0], "die": 0.3},
	"rotfather": {"arch": "charger", "biome": "fungal_deeps", "size": "XL", "cell": 96, "bb": [-48, -57, 46, 0], "die": 0.72},
	"great_sporeling": {"arch": "slime", "biome": "fungal_deeps", "size": "L", "cell": 64, "bb": [-29, -64, 30, 0], "die": 0.92},
	"mushroom_warlord": {"arch": "brawler", "biome": "fungal_deeps", "size": "L", "cell": 64, "bb": [-24, -37, 31, 0], "die": 0.72},
	"mycelium_prophet": {"arch": "ranged", "biome": "fungal_deeps", "size": "L", "cell": 64, "bb": [-22, -55, 28, 0], "die": 0.72},
	"rotmothers_hand": {"arch": "charger", "biome": "fungal_deeps", "size": "BOSS", "cell": 128, "bb": [-64, -100, 64, 0], "die": 0.72},
	"cinder_knight": {"arch": "brawler", "biome": "ash_halls", "size": "M", "cell": 48, "bb": [-20, -38, 23, 0], "die": 0.72},
	"slag_golem": {"arch": "brute", "biome": "ash_halls", "size": "L", "cell": 64, "bb": [-25, -38, 29, 0], "die": 0.96},
	"ashen_ogre": {"arch": "brute", "biome": "ash_halls", "size": "XL", "cell": 96, "bb": [-39, -73, 48, 0], "die": 0.96},
	"ember_wisp": {"arch": "bomber", "biome": "ash_halls", "size": "S", "cell": 32, "bb": [-15, -31, 14, 0], "die": 0.3},
	"ash_pilgrim": {"arch": "ranged", "biome": "ash_halls", "size": "M", "cell": 48, "bb": [-18, -42, 22, 0], "die": 0.72},
	"soot_stalker": {"arch": "ranged", "biome": "ash_halls", "size": "M", "cell": 48, "bb": [-19, -41, 24, 0], "die": 0.72},
	"molten_archer": {"arch": "ranged", "biome": "ash_halls", "size": "M", "cell": 48, "bb": [-19, -40, 24, 0], "die": 0.72},
	"firewhirl_adept": {"arch": "ranged", "biome": "ash_halls", "size": "L", "cell": 64, "bb": [-23, -55, 30, 0], "die": 0.72},
	"ember_cultist": {"arch": "summoner", "biome": "ash_halls", "size": "M", "cell": 48, "bb": [-21, -44, 21, 0], "die": 0.72},
	"smoke_shade": {"arch": "flyer", "biome": "ash_halls", "size": "L", "cell": 64, "bb": [-31, -59, 32, 0], "die": 0.72},
	"magma_hound": {"arch": "charger", "biome": "ash_halls", "size": "L", "cell": 64, "bb": [-32, -37, 30, 0], "die": 0.72},
	"magma_worm": {"arch": "burrower", "biome": "ash_halls", "size": "L", "cell": 64, "bb": [-23, -48, 32, 0], "die": 0.72},
	"molten_knight": {"arch": "brawler", "biome": "ash_halls", "size": "XL", "cell": 96, "bb": [-37, -55, 48, 0], "die": 0.72},
	"fire_lord": {"arch": "ranged", "biome": "ash_halls", "size": "XL", "cell": 96, "bb": [-36, -70, 45, 0], "die": 0.72},
	"obsidian_king": {"arch": "brute", "biome": "ash_halls", "size": "BOSS", "cell": 128, "bb": [-58, -93, 64, 0], "die": 0.96},
	"ash_wraith_lord": {"arch": "flyer", "biome": "ash_halls", "size": "XL", "cell": 96, "bb": [-45, -67, 48, 0], "die": 0.72},
	"the_smoldering": {"arch": "brute", "biome": "ash_halls", "size": "BOSS", "cell": 128, "bb": [-59, -108, 64, 0], "die": 0.96},
	"pale_echo": {"arch": "flyer", "biome": "the_mouth", "size": "M", "cell": 48, "bb": [-17, -45, 22, 0], "die": 0.72},
	"unmade_man": {"arch": "brawler", "biome": "the_mouth", "size": "M", "cell": 48, "bb": [-13, -42, 19, 0], "die": 0.72},
	"afterimage": {"arch": "flyer", "biome": "the_mouth", "size": "M", "cell": 48, "bb": [-20, -45, 24, 0], "die": 0.72},
	"smiling_sheet": {"arch": "flyer", "biome": "the_mouth", "size": "M", "cell": 48, "bb": [-22, -45, 24, 0], "die": 0.72},
	"voidwarden": {"arch": "brawler", "biome": "the_mouth", "size": "L", "cell": 64, "bb": [-20, -54, 26, 0], "die": 0.72},
	"silent_archivist": {"arch": "ranged", "biome": "the_mouth", "size": "L", "cell": 64, "bb": [-25, -51, 31, 0], "die": 0.72},
	"hollow_paladin": {"arch": "brute", "biome": "the_mouth", "size": "L", "cell": 64, "bb": [-25, -55, 31, 0], "die": 0.96},
	"shattered_expeditioner": {"arch": "brawler", "biome": "the_mouth", "size": "L", "cell": 64, "bb": [-16, -55, 24, 0], "die": 0.72},
}


static func has_enemy(id: String) -> bool:
	return DATA.has(id)


static func arch(id: String) -> String:
	return DATA[id]["arch"] if DATA.has(id) else ""


static func biome(id: String) -> String:
	return DATA[id]["biome"] if DATA.has(id) else ""


static func die_time(id: String) -> float:
	return float(DATA[id]["die"]) if DATA.has(id) else 0.72


static func ids_in(biome_id: String) -> Array:
	var out := []
	for k in DATA:
		if DATA[k]["biome"] == biome_id:
			out.append(k)
	return out
