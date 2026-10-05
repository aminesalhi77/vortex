"""
mechanics.py — every set bonus as data the game can execute and the probe can test.

The set_bonus STRING on each piece is for the player. This file is the same bonus
as numbers, conditions, triggers and cooldowns, which ArmorEffects
(scripts/combat/armor_effects.gd) evaluates at runtime.

Shape of one record
  mods      stat changes, optionally conditional or scaled
            {"stat": "melee_mult", "add": 0.15, "when": {"hp_below": 0.5}}
            {"stat": "melee_mult", "add_per": 0.08, "by": "stack:momentum"}
  flags     always-on flags, e.g. "immune_burning_ground"
  triggers  {"on": event, "do": action, ...params, cooldown, chance, every, when}
  active    the F-key ability: {"ability", "cooldown", "do", ...params, "buffs": [...]}
  visual    {"id": ..., "when": {...}}   a rig effect the set shows while true
  auras     buffs given to allies in a radius (for co-op / NPC allies)

This module also holds an independent Python evaluator and builds the probe cases
from it, so set_bonus_probe.gd compares two separate implementations instead of
checking ArmorEffects against itself.
"""
import copy, math

STONE = ["stone", "dark_stone", "deep_stone", "moss_stone", "stone_brick", "basalt", "marble", "obsidian"]


def mod(stat, add=None, mul=None, when=None, add_per=None, by=None, cap=None, offset=0, step=None, max_value=None):
    m = {"stat": stat}
    if add is not None:
        m["add"] = add
    if mul is not None:
        m["mul"] = mul
    if add_per is not None:
        m["add_per"] = add_per
        m["by"] = by
        if cap is not None:
            m["cap"] = cap
        if offset:
            m["offset"] = offset
        if step:
            m["step"] = step
        if max_value is not None:
            m["max"] = max_value
    if when:
        m["when"] = when
    return m


def trig(on, do, cooldown=0, chance=None, every=None, when=None, **params):
    t = {"on": on, "do": do, "params": params}
    if cooldown:
        t["cooldown"] = cooldown
    if chance is not None:
        t["chance"] = chance
    if every:
        t["every"] = every
    if when:
        t["when"] = when
    return t


def buff(stat=None, add=None, mul=None, flag=None, duration=0):
    b = {"duration": duration}
    if stat:
        b["stat"] = stat
    if add is not None:
        b["add"] = add
    if mul is not None:
        b["mul"] = mul
    if flag:
        b["flag"] = flag
    return b


def act(ability, cooldown, do, buffs=None, **params):
    a = {"ability": ability, "cooldown": cooldown, "do": do, "params": params}
    if buffs:
        a["buffs"] = buffs
    return a


M = {}


def S(sid, mods=None, flags=None, triggers=None, active=None, visual=None, auras=None):
    rec = {}
    if mods:
        rec["mods"] = mods
    if flags:
        rec["flags"] = flags
    if triggers:
        rec["triggers"] = triggers
    if active:
        rec["active"] = active
    if visual:
        rec["visual"] = visual
    if auras:
        rec["auras"] = auras
    assert sid not in M, sid
    M[sid] = rec


# ════════════════════════════════ WARRIOR ════════════════════════════════
S("berserkers_harness", mods=[mod("melee_mult", add=0.15, when={"hp_below": 0.5})])
S("vanguards_bulwark", mods=[mod("incoming_mult", add=-0.12, when={"still": True})])
S("pit_fighters_rig", mods=[mod("melee_mult", add_per=0.06, by="enemies_within_4", cap=4)])
S("battleworn_leathers", triggers=[trig("player_hit", "buff", buff=buff("speed_mult", add=0.20, duration=3.0))])
S("ironclad_guard", triggers=[trig("player_hit", "reflect", amount=4)])
S("warlords_legacy", mods=[mod("melee_mult", add_per=0.08, by="stack:momentum")],
  triggers=[trig("kill", "stack", key="momentum", max=5, duration=3.0)])
S("forge_scarred_plate", mods=[mod("knockback_resist", add=0.18)], flags=["immune_burning_ground"])
S("throne_bound_armor", mods=[mod("defense", add=3, when={"hp_full": True})])
S("blackguards_chitin", triggers=[trig("player_hit", "negate_hit", cooldown=8.0)])
S("silver_warden", mods=[mod("melee_mult", add=0.25, when={"target_not_on_player": True})])
S("gladiators_glory", mods=[mod("melee_mult", add_per=0.02, by="missing_hp_pct", max_value=0.30)])
S("spartan_discipline", mods=[mod("incoming_mult", add=-0.30, when={"hit_from_front": True}),
                              mod("incoming_mult", add=0.15, when={"hit_from_front": False})])
S("runeplate_guard", mods=[mod("defense_mult", mul=1.2, when={"hp_below": 0.30})])
S("banner_bearers_harness", mods=[mod("defense", add=2)],
  auras=[{"stat": "defense", "add": 2, "radius": 6}])
S("grove_warden_bark", triggers=[trig("tick_1s", "heal", amount=1, when={"near_tile_in": ["grass", "dirt"]}, radius=3)])
S("stonebound_colossus", mods=[mod("defense", add=6, when={"still_for": 2.0, "floor_in": STONE})])
S("bladesingers_coat", triggers=[trig("melee_hit", "damage_mult", every=3, mult=2.0, same_target=True, reset_after=2.5)])
S("warcallers_mantle", triggers=[trig("kill", "flee_area", radius=5, duration=1.5)])
S("embered_forgeplate", triggers=[trig("kill", "spawn_aura", radius=2, dps=5, life=3.0)])
S("chained_titan", triggers=[trig("player_hit", "yank", cooldown=0.6, tiles=2, time=0.25)])
S("colossus_shell", mods=[mod("defense", add=8, when={"hp_below": 0.5}),
                          mod("speed_mult", add=-0.10, when={"hp_below": 0.5})],
  visual={"id": "colossus_plates", "when": {"hp_below": 0.5}})
S("siegebreaker_plate", mods=[mod("melee_mult", add=0.40, when={"target_hp_above": 0.80})])
S("pyre_knight_armor", triggers=[trig("tick_1s", "damage_area", amount=6, radius=1.5, when={"hp_above": 0.80})],
  visual={"id": "flame_crown", "when": {"hp_above": 0.80}})
S("ashen_guard_harness", mods=[mod("incoming_mult", add=0.20)],
  triggers=[trig("tick_0_5s", "taunt_area", radius=5), trig("player_hit", "stagger_attacker", duration=0.3)],
  visual={"id": "ash_ring"})
S("void_chained_warlord", active=act("Warlord's Call", 90, "stun_area", radius=8, duration=2.0))
S("ironhold_eternal", active=act("Unbreakable", 90, "taunt_area", radius=10,
                                 buffs=[buff(flag="invulnerable", duration=3.0)]))
S("deep_wardens_shell", active=act("Titan's Grasp", 45, "grasp", range=12, mult=3.0, pull_time=0.3))
S("stone_pact_armor", active=act("Bloodstorm", 60, "whirlwind", radius=4, hits=5, duration=2.0))
S("warlords_chosen", active=act("Berserker's Roar", 60, "roar",
                                buffs=[buff("melee_mult", add=0.50, duration=8.0),
                                       buff("incoming_mult", add=0.25, duration=8.0)]))
S("the_ninth_city", active=act("Ninth City Standard", 30, "plant_standard", radius=8, duration=10.0,
                               ally_incoming_mult=0.60, buffs=[buff(flag="immune_stun", duration=10.0)]),
  visual={"id": "nine_sigils"})

# ═════════════════════════════════ MAGE ═════════════════════════════════
S("scholars_patience", mods=[mod("magic_mult", add=0.10, when={"still": True})])
S("ink_stained_robes", mods=[mod("max_mana", add=15), mod("mana_regen_mult", add=0.10)])
S("apprentices_first_set", mods=[mod("mana_cost_mult", add=-0.10, when={"mana_above": 0.80})])
S("winterkin_robes", mods=[mod("magic_mult", add=0.12, when={"target_tag_any": ["slowed", "chilled", "frozen"]})])
S("arcanists_vestments", triggers=[trig("spell_hit", "restore_mana", fraction=0.05)])
S("spellweavers_robes", triggers=[trig("spell_hit", "buff", buff=buff("cast_speed_mult", add=0.20, duration=2.0))])
S("frostbound_scholar", triggers=[trig("spell_hit", "apply_status", status="slowed", mult=0.80, duration=2.0)])
S("pyromancers_mantle", mods=[mod("magic_mult", add=0.25, when={"target_tag_any": ["burning"]})])
S("geomancers_coat", mods=[mod("knockback_resist", add=0.20, when={"grounded": True}),
                           mod("defense", add=2, when={"grounded": True})])
S("storm_callers_robe", mods=[mod("magic_mult", add=0.25), mod("max_mana_mult", mul=0.85)])
S("runebinders_vestments", mods=[mod("magic_mult", add=0.30, when={"distance_le": 3})])
S("emberweavers_robes", mods=[mod("magic_mult", add=0.18), mod("max_hp_mult", mul=0.90)])
S("prism_sages_robe", mods=[mod("pierce", add=1)])
S("wellkeepers_vestments", mods=[mod("max_mana", add=40), mod("mana_regen_mult", add=0.25, when={"mana_below": 0.5})])
S("bloomtenders_robe", triggers=[trig("heal_cast", "cleanse", count=1)])
S("wildheart_vestments", triggers=[trig("spell_kill", "spawn_bloom", radius=2, hps=3, life=4.0)])
S("plaguebearers_coat", triggers=[trig("spell_kill", "spawn_cloud", radius=3, dps=4, life=4.0)])
S("soulbound_mage", triggers=[trig("spell_crit", "link", fraction=0.25, duration=6.0)])
S("mirror_mage_armor", triggers=[trig("player_hit", "decoy", cooldown=4.0, chance=0.30, life=3.0, radius=8)])
S("starcallers_mantle", triggers=[trig("cast", "star", every=5, damage=30, radius=1.5)],
  visual={"id": "constellation"})
S("deep_readers_robe", mods=[mod("magic_mult", add_per=0.02, by="depth", offset=250, step=100, max_value=0.30)])
S("void_scholar_vestments", mods=[mod("magic_mult", add=0.50), mod("max_hp_mult", mul=0.75)])
S("ink_sages_robe", triggers=[trig("cast", "empower", every=9, mana_cost_mult=0.0, mult=1.5)],
  visual={"id": "orbiting_pages"})
S("chrono_fracture_armor", triggers=[trig("cast", "double_cast", when={"still_for": 2.0})],
  visual={"id": "clock_face", "when": {"still": True}})
S("hymn_singers_robe", active=act("Well of Power", 75, "power_zone", radius=6, duration=10.0,
                                  self_mult=0.50, ally_mult=0.25))
S("mouth_touched_vestments", active=act("Time Stop", 90, "freeze_area", radius=12, duration=2.0))
S("star_woven_robe", active=act("Meteor Call", 75, "meteors", count=5, duration=2.0, damage=40, radius=2))
S("chronomancers_loop", active=act("Chronomancer's Loop", 60, "rewind_damage", window=3.0))
S("voidcallers_crown", active=act("Arcane Singularity", 90, "singularity", radius=10, gather=0.8,
                                  damage=80, blast=3))
S("unmade_robes", active=act("Unmaking", 30, "unmaking", duration=6.0, backlash=0.10,
                             buffs=[buff("mana_cost_mult", mul=0.0, duration=6.0),
                                    buff(flag="uninterruptible", duration=6.0)]),
  visual={"id": "unspooling_letters"})

# ════════════════════════════════ RANGER ════════════════════════════════
S("hush_hide_leathers", triggers=[trig("ranged_hit", "buff", buff=buff("attack_speed_mult", add=0.15, duration=2.0))])
S("trailwalkers_wrap", mods=[mod("speed_mult", add=0.12, when={"hp_above": 0.90})])
S("hunters_first_kill", mods=[mod("crit_damage_mult", add=0.20, when={"target_full_hp": True})])
S("moss_cloak_leathers", mods=[mod("crit_chance", add=0.10, when={"floor_in": ["grass", "moss_stone", "spore_soil"]})])
S("deadeyes_focus", triggers=[trig("ranged_attack", "empower", when={"still_for": 1.0}, force_crit=True)])
S("falconers_harness", mods=[mod("ranged_mult", add=0.15, when={"target_airborne": True}), mod("jump_mult", add=0.10)])
S("rootbound_cloak", triggers=[trig("tick_1s", "give_ammo", when={"still": True}, count=1)])
S("thornes_wrap", triggers=[trig("ranged_hit", "apply_status", status="bleed", dps=2, duration=3.0, max_stacks=3)])
S("longshots_vest", mods=[mod("ranged_mult", add_per=0.02, by="tiles_travelled", max_value=0.30)])
S("marksmans_coat", mods=[mod("crit_chance", add=0.20, when={"distance_gt": 10})])
S("beaststalkers_hide", mods=[mod("damage_mult", add=0.30, when={"target_boss": True}),
                              mod("damage_mult", add=-0.20, when={"target_boss": False})])
S("bramble_archers_vest", mods=[mod("pierce", add=1)],
  triggers=[trig("ranged_hit", "apply_status", status="slowed", mult=0.85, duration=1.5)])
S("windrunners_leathers", mods=[mod("speed_mult", add=0.18), mod("max_hp_mult", mul=0.90)])
S("ranger_captains_coat", mods=[mod("crit_chance", add=0.08)],
  auras=[{"stat": "crit_chance", "add": 0.08, "radius": 6}])
S("packleaders_pelts", mods=[mod("ranged_mult", add_per=0.05, by="friendlies_within_6", cap=4)])
S("silentfoot_wraps", triggers=[trig("ranged_attack", "empower", when={"still_for": 2.0}, mult=2.5, breaks_stealth=True)],
  visual={"id": "unseen", "when": {"still_for": 2.0}})
S("trailblazers_kit", mods=[mod("damage_mult", add=0.15, when={"target_hp_below": 1.0, "distance_le": 20})],
  visual={"id": "wounded_outline"})
S("warden_of_woods_vest", triggers=[trig("ranged_crit", "root", duration=1.0, per_target_cooldown=6.0)])
S("pit_snipers_rig", triggers=[trig("ranged_attack", "empower", when={"still_for": 1.0}, mult=3.0, pierce=-1)])
S("ash_walkers_cloak", triggers=[trig("kill", "buff", buff=buff("speed_mult", add=0.25, duration=3.0)),
                                 trig("kill", "spawn_trail", life=3.0, slow=0.70)])
S("duskhunters_leathers", mods=[mod("damage_mult", add=0.25, when={"target_hp_below": 0.30})])
S("throat_cutters_wrap", mods=[mod("damage_mult", add=0.80, when={"target_tag_any": ["throat_mark"]})],
  triggers=[trig("tick_0_5s", "mark_nearest", radius=16, tag="throat_mark")],
  visual={"id": "throat_mark"})
S("windstep_coat", triggers=[trig("dash", "hover", duration=3.0, gravity=0.60, replaces_dash=True)],
  visual={"id": "wind_trails"})
S("deepsight_vest", mods=[mod("crit_chance", add=0.12, when={"target_tag_any": ["deepsight_glow"]})],
  triggers=[trig("tick_0_5s", "reveal", radius=14, tag="deepsight_glow")],
  visual={"id": "see_through"})
S("perfect_shot_focus", active=act("Perfect Shot", 75, "charge_shots", count=5, force_crit=True, pierce=-1, homing=True))
S("ghoststep_cloak", active=act("Ghoststep", 45, "ghost_dash", tiles=8, duration=1.5, next_hit_mult=2.0))
S("star_hunters_rig", active=act("Storm of Arrows", 60, "arrow_storm", count=20, arc=90, duration=1.0))
S("silent_watchers_mantle", active=act("Hunter's Mark", 45, "hunters_mark", duration=15.0, mult=0.50))
S("fang_armor", active=act("Rain of Blades", 60, "blade_rain", count=10, duration=4.0, radius=6))
S("well_forged_hunter", active=act("Nine Shots", 30, "charge_shots", count=9, force_crit=True, pierce=-1, homing=True),
  visual={"id": "nine_motes"})

# ═══════════════════════════════ SUMMONER ═══════════════════════════════
S("bone_charm_robes", mods=[mod("minion_slots", add=1), mod("minion_hp_mult", mul=0.80)])
S("whisper_bound_leathers", mods=[mod("minion_mult", add=0.12, when={"still": True})])
S("hive_tenders_wrap", triggers=[trig("tick_1s", "heal_minions", fraction=0.02)])
S("rot_priests_robes", triggers=[trig("minion_kill", "heal", amount=2)])
S("necromancers_vestments", triggers=[trig("minion_death", "restore_mana", amount=10)])
S("beastmasters_hide", mods=[mod("minion_mult", add=0.20), mod("minion_speed_mult", add=-0.10)])
S("sporebound_robes", triggers=[trig("minion_death", "damage_area", amount=5, radius=2, at="corpse")])
S("rootcallers_mantle", triggers=[trig("minion_hit", "root", duration=0.5, per_target_cooldown=3.0)])
S("bone_whisperers_coat", mods=[mod("minion_mult", add_per=0.06, by="minions_alive", cap=5)])
S("ember_keepers_robes", triggers=[trig("minion_hit", "apply_status", status="burning", dps=3, duration=2.0)])
S("hive_mind_vestments", mods=[mod("incoming_mult", add=-0.20, when={"minions_alive_ge": 1})],
  triggers=[trig("player_hit", "share_damage", when={"minions_alive_ge": 1}, fraction=0.20)])
S("wraithcallers_mantle", mods=[mod("minion_speed_mult", add=0.15)], flags=["minion_phase"])
S("runeswarm_robes", triggers=[trig("minion_hit", "damage_area", every=8, amount=20, radius=2)])
S("chitterlords_mantle", mods=[mod("minion_attack_speed_mult", add=0.25, when={"minion_distance_le": 4})])
S("drowned_conductors_robes", triggers=[trig("minion_hit", "chain", fraction=0.40, radius=4)])
S("ash_shaman_vestments", triggers=[trig("minion_kill", "spawn_projectile", homing=True, damage=12, range=12)])
S("wisp_binders_coat", mods=[mod("minion_mult", add_per=0.10, by="stack:wisp")],
  triggers=[trig("minion_death", "stack", key="wisp", max=3, duration=8.0)])
S("fungal_lord_vestments", mods=[mod("minion_slots", add=1, when={"stack_ge": {"fungal": 5}})],
  triggers=[trig("player_hit", "stack_set", key="fungal", by="hp_lost_total", step=0.10, max=5),
            trig("full_heal", "clear_stack", key="fungal")],
  visual={"id": "shoulder_mushrooms"})
S("throng_lord_armor", mods=[mod("minion_mult", add=0.20, when={"minion_has_company": True})])
S("swarm_callers_robes", triggers=[trig("kill", "free_summon", cooldown=30.0)])
S("gate_keeper_vestments", triggers=[trig("summon", "minion_hp_mult", when={"summon_distance_le": 2}, mult=1.5)])
S("eggkeepers_wrap", triggers=[trig("tick_20s", "hatch", life=30.0, eggs=3, refill=60.0)],
  visual={"id": "back_eggs"})
S("well_tenders_robes", triggers=[trig("tick_1s", "heal_minions_radius", radius=4, amount=4)],
  visual={"id": "well_ring"})
S("soulbound_summoner", mods=[mod("minion_mult", add_per=0.08, by="stack:soulbound")],
  triggers=[trig("minion_death", "stack", key="soulbound", max=4, duration=10.0)],
  visual={"id": "minion_tethers"})
S("legions_crown", active=act("Legion", 90, "summon", count=5, ignore_slots=True, free=True))
S("titan_caller_armor", active=act("Titan's Command", 90, "minion_titan", scale=2.0, duration=10.0,
                                   buffs=[buff("minion_mult", add=1.0, duration=10.0)]))
S("choirs_heir_robes", active=act("Soul Harvest", 60, "soul_harvest", duration=30.0,
                                  buffs=[buff(flag="soul_harvest", duration=30.0)]),
  triggers=[trig("minion_kill", "heal", amount=5, when={"flag": "soul_harvest"})])
S("void_shepherd_vestments", active=act("Bone Wall", 60, "bone_wall", width=6, duration=8.0))
S("voidswarm_mantle", active=act("Plague Swarm", 75, "plague", duration=15.0, dps=4, status_duration=4.0,
                                 spread_radius=3))
S("the_return_robes", active=act("The Return", 30, "return_minions", max=9, life=20.0),
  visual={"id": "lost_minion_echoes"})


# ════════════════════════ independent evaluator ════════════════════════
# Mirrors armor_effects.gd. Kept deliberately simple and separate so the probe is
# a real cross-check.

def is_mult(stat):
    return stat.endswith("_mult")


def when_ok(when, ctx, state):
    if not when:
        return True
    for k, v in when.items():
        if k == "still" and not (ctx.get("still_time", 0.0) > 0.0):
            return False
        if k == "still_for" and not (ctx.get("still_time", 0.0) >= v):
            return False
        if k == "grounded" and bool(ctx.get("grounded", True)) != v:
            return False
        if k == "hp_below" and not (ctx.get("hp_ratio", 1.0) < v):
            return False
        if k == "hp_above" and not (ctx.get("hp_ratio", 1.0) > v):
            return False
        if k == "hp_full" and not (ctx.get("hp_ratio", 1.0) >= 1.0):
            return False
        if k == "mana_above" and not (ctx.get("mana_ratio", 1.0) > v):
            return False
        if k == "mana_below" and not (ctx.get("mana_ratio", 1.0) < v):
            return False
        if k == "target_hp_above" and not (ctx.get("target_hp_ratio", 1.0) > v):
            return False
        if k == "target_hp_below" and not (ctx.get("target_hp_ratio", 1.0) < v):
            return False
        if k == "target_full_hp" and not (ctx.get("target_hp_ratio", 1.0) >= 1.0):
            return False
        if k == "target_boss" and bool(ctx.get("target_boss", False)) != v:
            return False
        if k == "target_tag_any" and not any(t in ctx.get("target_tags", []) for t in v):
            return False
        if k == "target_not_on_player" and ctx.get("target_aggro_on_player", True):
            return False
        if k == "target_airborne" and not ctx.get("target_airborne", False):
            return False
        if k == "distance_le" and not (ctx.get("target_distance", 0.0) <= v):
            return False
        if k == "distance_gt" and not (ctx.get("target_distance", 0.0) > v):
            return False
        if k == "floor_in" and ctx.get("floor_tile", "") not in v:
            return False
        if k == "near_tile_in" and not any(t in ctx.get("near_tiles", []) for t in v):
            return False
        if k == "hit_from_front" and bool(ctx.get("hit_from_front", True)) != v:
            return False
        if k == "minions_alive_ge" and not (ctx.get("minions_alive", 0) >= v):
            return False
        if k == "minion_has_company" and not ctx.get("minion_has_company", False):
            return False
        if k == "minion_distance_le" and not (ctx.get("minion_distance", 99.0) <= v):
            return False
        if k == "summon_distance_le" and not (ctx.get("summon_distance", 99.0) <= v):
            return False
        if k == "flag" and v not in state.get("flags", []):
            return False
        if k == "stack_ge":
            for sk, n in v.items():
                if state.get("stacks", {}).get(sk, 0) < n:
                    return False
    return True


def scale_value(m, ctx, state):
    by = m["by"]
    if by.startswith("stack:"):
        units = state.get("stacks", {}).get(by[6:], 0)
    else:
        units = max(0.0, ctx.get(by, 0.0) - m.get("offset", 0))
        if m.get("step"):
            units = math.floor(units / m["step"])
    if "cap" in m:
        units = min(units, m["cap"])
    v = m["add_per"] * units
    if "max" in m:
        v = min(v, m["max"])
    return v


def stat(rec, name, ctx, state=None):
    state = state or {}
    adds, muls = 0.0, 1.0
    for m in rec.get("mods", []) + state.get("buff_mods", []):
        if m["stat"] != name or not when_ok(m.get("when"), ctx, state):
            continue
        if "add" in m:
            adds += m["add"]
        if "mul" in m:
            muls *= m["mul"]
        if "add_per" in m:
            adds += scale_value(m, ctx, state)
    if is_mult(name):
        return round((1.0 + adds) * muls, 6)
    return round(adds, 6)


# ════════════════════════ probe case generation ════════════════════════
# Each set gets a list of steps. set_bonus_probe.gd runs them against
# ArmorEffects and the set passes only if every step matches.

TRUE_CTX = {
    "still": {"still_time": 0.5}, "still_for": None, "grounded": None, "hp_below": None, "hp_above": None,
}


def ctx_for(when, truth):
    """A context that satisfies `when` (truth=True) or breaks its first condition (False)."""
    ctx = {"hp_ratio": 0.7, "mana_ratio": 0.6, "target_hp_ratio": 0.6, "still_time": 0.0, "grounded": True,
           "target_distance": 6.0, "target_tags": [], "floor_tile": "dirt", "near_tiles": [],
           "target_aggro_on_player": True, "hit_from_front": True, "minions_alive": 0, "target_boss": False}
    if not when:
        return ctx
    first = True
    for k, v in when.items():
        ok = truth or not first
        first = False
        if k == "still":
            ctx["still_time"] = 0.5 if ok else 0.0
        elif k == "still_for":
            ctx["still_time"] = v + 0.5 if ok else max(0.0, v - 0.5)
        elif k == "grounded":
            ctx["grounded"] = v if ok else (not v)
        elif k == "hp_below":
            ctx["hp_ratio"] = v - 0.1 if ok else min(1.0, v + 0.1)
        elif k == "hp_above":
            ctx["hp_ratio"] = min(1.0, v + 0.05) if ok else v - 0.1
        elif k == "hp_full":
            ctx["hp_ratio"] = 1.0 if ok else 0.9
        elif k == "mana_above":
            ctx["mana_ratio"] = min(1.0, v + 0.1) if ok else v - 0.1
        elif k == "mana_below":
            ctx["mana_ratio"] = v - 0.2 if ok else v + 0.2
        elif k == "target_hp_above":
            ctx["target_hp_ratio"] = min(1.0, v + 0.1) if ok else v - 0.2
        elif k == "target_hp_below":
            ctx["target_hp_ratio"] = v - 0.1 if ok else 1.0
        elif k == "target_full_hp":
            ctx["target_hp_ratio"] = 1.0 if ok else 0.5
        elif k == "target_boss":
            ctx["target_boss"] = v if ok else (not v)
        elif k == "target_tag_any":
            ctx["target_tags"] = [v[0]] if ok else []
        elif k == "target_not_on_player":
            ctx["target_aggro_on_player"] = not ok
        elif k == "target_airborne":
            ctx["target_airborne"] = ok
        elif k == "distance_le":
            ctx["target_distance"] = v - 1 if ok else v + 3
        elif k == "distance_gt":
            ctx["target_distance"] = v + 4 if ok else v - 2
        elif k == "floor_in":
            ctx["floor_tile"] = v[0] if ok else "sand"
        elif k == "near_tile_in":
            ctx["near_tiles"] = [v[0]] if ok else ["sand"]
        elif k == "hit_from_front":
            ctx["hit_from_front"] = v if ok else (not v)
        elif k == "minions_alive_ge":
            ctx["minions_alive"] = v if ok else 0
        elif k == "minion_has_company":
            ctx["minion_has_company"] = ok
        elif k == "minion_distance_le":
            ctx["minion_distance"] = v - 1 if ok else v + 4
        elif k == "summon_distance_le":
            ctx["summon_distance"] = v - 1 if ok else v + 4
    return ctx


def stats_touched(rec):
    return sorted({m["stat"] for m in rec.get("mods", [])})


def build_cases(rec):
    steps = []
    # mods: one true and one false context per conditional mod, scaled mods at three levels
    for m in rec.get("mods", []):
        if "add_per" in m and not m["by"].startswith("stack:"):
            for units in (1, 3, 40):
                ctx = ctx_for(m.get("when"), True)
                ctx[m["by"]] = m.get("offset", 0) + units * (m.get("step") or 1)
                steps.append({"op": "stat", "stat": m["stat"], "ctx": ctx, "expect": stat(rec, m["stat"], ctx)})
            continue
        if "add_per" in m:
            continue                                  # stack-scaled: covered by the trigger steps
        for truth in ((True, False) if m.get("when") and "stack_ge" not in m["when"] and "flag" not in m["when"]
                      else (True,)):
            ctx = ctx_for(m.get("when"), truth)
            if m.get("when") and ("stack_ge" in m["when"]):
                continue
            steps.append({"op": "stat", "stat": m["stat"], "ctx": ctx, "expect": stat(rec, m["stat"], ctx)})
    for f in rec.get("flags", []):
        steps.append({"op": "flag", "flag": f, "expect": True})

    # triggers
    for t in rec.get("triggers", []):
        tw = t.get("when") or {}
        if "flag" in tw or t["do"] in ("clear_stack",):
            continue
        ctx = ctx_for({k: v for k, v in tw.items()}, True)
        ctx.update({"roll": 0.0, "target_id": 7})
        ev = t["on"]
        if t["do"] == "stack_set":
            ctx["hp_lost_total"] = 0.55
            steps.append({"op": "event", "event": ev, "ctx": ctx, "expect_do": "stack_set"})
            for m in rec.get("mods", []):
                if m.get("when", {}).get("stack_ge"):
                    steps.append({"op": "stat", "stat": m["stat"], "ctx": ctx_for(None, True),
                                  "expect": stat(rec, m["stat"], {}, {"stacks": {t["params"]["key"]: 5}})})
            steps.append({"op": "event", "event": "full_heal", "ctx": ctx, "expect_do": "clear_stack"})
            for m in rec.get("mods", []):
                if m.get("when", {}).get("stack_ge"):
                    steps.append({"op": "stat", "stat": m["stat"], "ctx": ctx_for(None, True),
                                  "expect": stat(rec, m["stat"], {}, {"stacks": {}})})
            continue
        if t.get("every"):
            n = t["every"]
            for i in range(n - 1):
                steps.append({"op": "event", "event": ev, "ctx": ctx, "expect_none": t["do"]})
            steps.append({"op": "event", "event": ev, "ctx": ctx, "expect_do": t["do"]})
            continue
        if t["do"] == "stack":
            key, mx, dur = t["params"]["key"], t["params"]["max"], t["params"]["duration"]
            scaled = [m for m in rec.get("mods", []) if m.get("by") == "stack:" + key]
            for i in range(mx + 1):
                steps.append({"op": "event", "event": ev, "ctx": ctx, "expect_do": "stack"})
                for m in scaled:
                    steps.append({"op": "stat", "stat": m["stat"], "ctx": ctx_for(None, True),
                                  "expect": stat(rec, m["stat"], {}, {"stacks": {key: min(i + 1, mx)}})})
            steps.append({"op": "advance", "dt": dur + 0.5})
            for m in scaled:
                steps.append({"op": "stat", "stat": m["stat"], "ctx": ctx_for(None, True),
                              "expect": stat(rec, m["stat"], {}, {"stacks": {}})})
            continue
        steps.append({"op": "event", "event": ev, "ctx": ctx, "expect_do": t["do"]})
        if t["do"] == "buff":
            b = t["params"]["buff"]
            bm = dict(b)
            steps.append({"op": "stat", "stat": b["stat"], "ctx": ctx_for(None, True),
                          "expect": stat(rec, b["stat"], ctx_for(None, True), {"buff_mods": [bm]})})
            steps.append({"op": "advance", "dt": b["duration"] + 0.5})
            steps.append({"op": "stat", "stat": b["stat"], "ctx": ctx_for(None, True),
                          "expect": stat(rec, b["stat"], ctx_for(None, True))})
        if tw:
            bad = ctx_for(tw, False)
            bad.update({"roll": 0.0, "target_id": 7})
            steps.append({"op": "advance", "dt": t.get("cooldown", 0) + 0.1})
            steps.append({"op": "event", "event": ev, "ctx": bad, "expect_none": t["do"]})
        if t.get("cooldown"):
            steps.append({"op": "advance", "dt": t["cooldown"] + 0.1})
            steps.append({"op": "event", "event": ev, "ctx": ctx, "expect_do": t["do"]})
            steps.append({"op": "event", "event": ev, "ctx": ctx, "expect_none": t["do"]})
        if t.get("chance") is not None:
            steps.append({"op": "advance", "dt": t.get("cooldown", 0) + 0.1})
            miss = dict(ctx)
            miss["roll"] = 0.99
            steps.append({"op": "event", "event": ev, "ctx": miss, "expect_none": t["do"]})
        if t["params"].get("per_target_cooldown"):
            steps.append({"op": "event", "event": ev, "ctx": ctx, "expect_none": t["do"]})
            other = dict(ctx)
            other["target_id"] = 8
            steps.append({"op": "event", "event": ev, "ctx": other, "expect_do": t["do"]})

    # active ability
    a = rec.get("active")
    if a:
        if a["do"] == "rewind_damage":
            steps.append({"op": "damage", "amount": 30})
            steps.append({"op": "advance", "dt": 1.0})
            steps.append({"op": "damage", "amount": 20})
        steps.append({"op": "activate", "expect_do": a["do"],
                      "expect_params": {"amount": 50} if a["do"] == "rewind_damage" else {}})
        for b in a.get("buffs", []):
            if "stat" in b:
                steps.append({"op": "stat", "stat": b["stat"], "ctx": ctx_for(None, True),
                              "expect": stat(rec, b["stat"], ctx_for(None, True), {"buff_mods": [dict(b)]})})
            else:
                steps.append({"op": "flag", "flag": b["flag"], "expect": True})
        # soul harvest: the gated trigger fires only while the buff flag is up
        for t in rec.get("triggers", []):
            if (t.get("when") or {}).get("flag"):
                steps.append({"op": "event", "event": t["on"], "ctx": {"target_id": 1}, "expect_do": t["do"]})
        steps.append({"op": "activate_refused"})
        steps.append({"op": "advance", "dt": a["cooldown"] + 0.1})
        for b in a.get("buffs", []):
            if "stat" in b:
                steps.append({"op": "stat", "stat": b["stat"], "ctx": ctx_for(None, True),
                              "expect": stat(rec, b["stat"], ctx_for(None, True))})
            else:
                steps.append({"op": "flag", "flag": b["flag"], "expect": False})
        for t in rec.get("triggers", []):
            if (t.get("when") or {}).get("flag"):
                steps.append({"op": "event", "event": t["on"], "ctx": {"target_id": 1}, "expect_none": t["do"]})
        steps.append({"op": "activate", "expect_do": a["do"], "expect_params": {}})

    # visual effects
    v = rec.get("visual")
    if v:
        steps.append({"op": "visual", "id": v["id"], "ctx": ctx_for(v.get("when"), True), "expect": True})
        if v.get("when"):
            steps.append({"op": "visual", "id": v["id"], "ctx": ctx_for(v.get("when"), False), "expect": False})
    return steps
