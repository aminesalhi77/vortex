#!/usr/bin/env python3
"""
apply_step36.py — applies the class armor pack (tasks 36-40) to a Vortex project.

    python3 cline_tasks/tools/apply_step36.py --step 36      # one task
    python3 cline_tasks/tools/apply_step36.py --step all     # 36, 40, 37, 38, 39 in order
    python3 cline_tasks/tools/apply_step36.py --step all --check   # dry run: report anchors only

Run from the project root (the folder with project.godot). Safe to run twice:
every edit is skipped when its marker is already present.

Each step copies cline_tasks/files/stepNN/ into the project, then makes small
anchored edits to existing scripts. When an anchor is not found (the file has
changed since this pack was made), the step does NOT guess: it prints exactly
what to add and where, and exits non-zero so the change is made by hand.
"""
import argparse, os, re, shutil, sys

HERE = os.path.dirname(os.path.abspath(__file__))
PACK = os.path.dirname(HERE)                     # .../cline_tasks
ORDER = ["36", "40", "37", "38", "39"]

problems = []
notes = []


def rd(p):
    with open(p, encoding="utf-8") as f:
        return f.read()


def wr(p, s, check):
    if not check:
        with open(p, "w", encoding="utf-8", newline="\n") as f:
            f.write(s)


def manual(path, what):
    problems.append("%s\n      %s" % (path, what.replace("\n", "\n      ")))


def copy_tree(step, proj, check):
    src = os.path.join(PACK, "files", "step" + step)
    n = 0
    for root, _, files in os.walk(src):
        for fn in files:
            s = os.path.join(root, fn)
            rel = os.path.relpath(s, src)
            d = os.path.join(proj, rel)
            if not check:
                os.makedirs(os.path.dirname(d), exist_ok=True)
                shutil.copy2(s, d)
            n += 1
    print("  copied %d files from files/step%s" % (n, step))


# ═══════════════════════════════ step 36 edits ═══════════════════════════════

def edit_item_registry(proj, check):
    p = os.path.join(proj, "scripts/items/item_registry.gd")
    s = rd(p)
    if "ARMOR_PATH" in s:
        print("  item_registry.gd: already has ARMOR_PATH")
        return
    m = re.search(r'^const WEAPONS_PATH := .*\n', s, re.M) or re.search(r'^const CATALOG_PATH := .*\n', s, re.M)
    loop = re.search(r'for path: String in \[([^\]]*)\]:', s)
    if not m or not loop:
        manual(p, 'add  const ARMOR_PATH := "res://data/armor_catalog.json"  next to CATALOG_PATH, and add\n'
                  'ARMOR_PATH to the list of catalog files _ensure_loaded() merges (after WEAPONS_PATH).')
        return
    s = s[:m.end()] + ('# Task 36: 120 class armor sets (480 pieces), 4 class sigils, voidstone, Sigil Forge.\n'
                       'const ARMOR_PATH := "res://data/armor_catalog.json"\n') + s[m.end():]
    s = re.sub(r'for path: String in \[([^\]]*)\]:',
               lambda mm: "for path: String in [%s, ARMOR_PATH]:" % mm.group(1).strip(), s, count=1)
    wr(p, s, check)
    print("  item_registry.gd: ARMOR_PATH added to the catalog list")


RECIPE_FN = '''

# Task 36: class armor recipes, kept in their own file and merged after recipes.json.
static func _extra_recipe_entries() -> Array:
	if not FileAccess.file_exists(ARMOR_RECIPES_PATH):
		return []
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ARMOR_RECIPES_PATH))
	if not (parsed is Dictionary):
		push_error("[Vortex] armor recipe file is not a JSON object: %s" % ARMOR_RECIPES_PATH)
		return []
	var list: Variant = (parsed as Dictionary).get("recipes", null)
	return list if list is Array else []
'''


def edit_recipe_registry(proj, check):
    p = os.path.join(proj, "scripts/crafting/recipe_registry.gd")
    s = rd(p)
    if "ARMOR_RECIPES_PATH" in s:
        print("  recipe_registry.gd: already reads armor_recipes.json")
        return
    c = re.search(r'^const RECIPES_PATH := .*\n', s, re.M)
    e = re.search(r'^(\t+)var entries: Array = list\n', s, re.M)
    if not c or not e:
        manual(p, 'add  const ARMOR_RECIPES_PATH := "res://data/armor_recipes.json"  and make _ensure_loaded()\n'
                  'append the "recipes" array of that file to the entries it loads from recipes.json.')
        return
    ind = e.group(1)
    s = s[:e.start()] + ("%svar entries: Array = (list as Array).duplicate()\n"
                         "%sentries.append_array(_extra_recipe_entries())\t# task 36\n" % (ind, ind)) + s[e.end():]
    c = re.search(r'^const RECIPES_PATH := .*\n', s, re.M)
    s = s[:c.end()] + ('# Task 36: class armor recipes (480 pieces + 6 reagent/station recipes).\n'
                       'const ARMOR_RECIPES_PATH := "res://data/armor_recipes.json"\n') + s[c.end():]
    s = s.rstrip("\n") + "\n" + RECIPE_FN
    wr(p, s, check)
    print("  recipe_registry.gd: merges data/armor_recipes.json")


STATIONS = [("LOOM", "loom", "Loom"), ("EMBERITE_ANVIL", "emberite_anvil", "Emberite Anvil"),
            ("SIGIL_FORGE", "sigil_forge", "Sigil Forge")]


def edit_stations(proj, check):
    p = os.path.join(proj, "scripts/crafting/stations.gd")
    s = rd(p)
    missing = [st for st in STATIONS if ('"%s"' % st[1]) not in s]
    if not missing:
        print("  stations.gd: loom / emberite_anvil / sigil_forge already registered")
        return
    all_m = re.search(r'const ALL: Array\[String\] = \[([^\]]*)\]', s)
    names_m = re.search(r'(const DISPLAY_NAMES := \{.*?)(\n\})', s, re.S)
    consts = list(re.finditer(r'^const [A-Z_]+ := "[a-z_]+"\n', s, re.M))
    if not all_m or not names_m or not consts:
        manual(p, "register the stations %s: a const each, add them to ALL and to DISPLAY_NAMES."
               % ", ".join('"%s"' % st[1] for st in missing))
        return
    add_consts = "".join('const %s := "%s"\t# task 36\n' % (c, i) for c, i, _ in missing)
    s = s[:consts[-1].end()] + add_consts + s[consts[-1].end():]
    s = re.sub(r'const ALL: Array\[String\] = \[([^\]]*)\]',
               lambda mm: "const ALL: Array[String] = [%s, %s]" % (mm.group(1).strip(), ", ".join(c for c, _, _ in missing)),
               s, count=1)
    names_m = re.search(r'(const DISPLAY_NAMES := \{.*?)(\n\})', s, re.S)
    s = s[:names_m.end(1)] + "".join('\n\t%s: "%s",' % (c, n) for c, _, n in missing) + s[names_m.end(1):]
    wr(p, s, check)
    print("  stations.gd: registered %s" % ", ".join(i for _, i, _ in missing))


def edit_run_tests(proj, check, name, minimum, task):
    """List a probe in run_tests.sh, or raise its minimum when a later task adds checks."""
    p = os.path.join(proj, "cline_tasks/tools/run_tests.sh")
    if not os.path.exists(p):
        notes.append("run_tests.sh not found; add %s (PASS >= %d) to your test runner by hand" % (name, minimum))
        return
    s = rd(p)
    # The task field stops before a closing quote: the last TESTS line ends in `"`.
    cur = re.search(r'^%s:(\d+):([^\s"]+)' % re.escape(name), s, re.M)
    if cur:
        if int(cur.group(1)) >= minimum:
            print("  run_tests.sh: %s already listed (PASS >= %s)" % (name, cur.group(1)))
            return
        s = s[:cur.start()] + "%s:%d:%s" % (name, minimum, task) + s[cur.end():]
        wr(p, s, check)
        print("  run_tests.sh: %s minimum raised to %d" % (name, minimum))
        return
    m = re.search(r'TESTS="(.*?)"\n', s, re.S)
    if not m:
        manual(p, 'add the line  %s:%d:%s  to the TESTS list' % (name, minimum, task))
        return
    block = m.group(1).rstrip("\n") + "\n%s:%d:%s" % (name, minimum, task)
    s = s[:m.start(1)] + block + s[m.end(1):]
    wr(p, s, check)
    print("  run_tests.sh: added %s (PASS >= %d)" % (name, minimum))


# ═══════════════════════════════ step 40 edits ═══════════════════════════════

def edit_player_equipment(proj, check):
    p = os.path.join(proj, "scripts/entities/player.gd")
    s = rd(p)
    if "var equipment: PlayerEquipment" in s:
        print("  player.gd: already has player.equipment")
        return
    m = re.search(r'^var inventory: PlayerInventory = PlayerInventory\.new\(\)\n', s, re.M)
    if not m:
        manual(p, "add  var equipment: PlayerEquipment = PlayerEquipment.new()  next to the player's inventory var.")
        return
    s = s[:m.end()] + ("# Task 40: the four armor slots (head, body, legs, feet) and the set bonus.\n"
                       "var equipment: PlayerEquipment = PlayerEquipment.new()\n") + s[m.end():]
    wr(p, s, check)
    print("  player.gd: var equipment added")


UI_FUNCS = '''

# ============================================================
#	Equipment slots (task 40)
# ============================================================
# The four slots beside the portrait hold real armor now. Left click with a
# piece on the cursor wears it (the old piece moves onto the cursor); left or
# right click on a worn piece takes it off into the bag. Right click on armor
# in the bag wears it directly.

var _equip_panels: Dictionary = {}


func _make_equip_slot(slot_name: String, ghost: String) -> Panel:
	var p := _make_deco_slot(TIN_EQUIP, ghost)
	p.name = "Equip_%s" % slot_name
	p.tooltip_text = slot_name.capitalize()
	var icon := TextureRect.new()
	icon.name = "Worn"
	icon.size = Vector2(ICON_SIZE, ICON_SIZE)
	icon.position = Vector2((SLOT_SIZE - ICON_SIZE) * 0.5, (SLOT_SIZE - ICON_SIZE) * 0.5)
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.visible = false
	p.add_child(icon)
	p.gui_input.connect(_on_equip_input.bind(slot_name))
	_equip_panels[slot_name] = p
	return p


func _on_equip_input(event: InputEvent, slot_name: String) -> void:
	if player == null or not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if not mb.pressed:
		return
	if mb.button_index == MOUSE_BUTTON_LEFT:
		on_equip_pressed(slot_name)
	elif mb.button_index == MOUSE_BUTTON_RIGHT:
		player.equipment.unequip_to_inventory(player.inventory, slot_name)
	refresh()


func on_equip_pressed(slot_name: String) -> void:
	var eq: PlayerEquipment = player.equipment
	if _held == null:
		eq.unequip_to_inventory(player.inventory, slot_name)
		return
	var stack: Dictionary = _held
	var item_id: String = str(stack.get("item_id", ""))
	if PlayerEquipment.slot_of(item_id) != slot_name:
		return
	var previous: Variant = eq.equip(item_id)
	if previous == null:
		return
	var count: int = int(stack.get("count", 1))
	if count > 1:
		stack["count"] = count - 1
		_held = stack
		if not str(previous).is_empty():
			player.inventory.add_item(str(previous), 1)
	else:
		_held = null if str(previous).is_empty() else {"item_id": str(previous), "count": 1}
	_update_cursor()


func _try_equip_from(slot: Slot) -> bool:
	var data: Variant = player.inventory.get_slot(slot.area, slot.index)
	if data == null:
		return false
	if PlayerEquipment.slot_of(str((data as Dictionary).get("item_id", ""))).is_empty():
		return false
	if player.equipment.equip_from_inventory(player.inventory, slot.area, slot.index):
		refresh()
		return true
	return false


func _refresh_equip() -> void:
	if player == null or _equip_panels.is_empty():
		return
	for slot_name: Variant in _equip_panels.keys():
		var p: Panel = _equip_panels[slot_name]
		var worn: String = player.equipment.get_item(str(slot_name))
		for child: Node in p.get_children():
			if child.name == "Worn":
				var tr := child as TextureRect
				tr.visible = not worn.is_empty()
				tr.texture = ItemRegistry.icon(worn) if not worn.is_empty() else null
			elif child is CanvasItem:
				(child as CanvasItem).visible = worn.is_empty()
'''


def edit_inventory_ui(proj, check):
    p = os.path.join(proj, "scripts/ui/inventory_ui.gd")
    s = rd(p)
    if "_make_equip_slot" in s:
        print("  inventory_ui.gd: equipment slots already live")
        return
    ghost = re.search(r'^(\t+)for ghost: String in EQUIP_GHOSTS:\n\t+equip_col\.add_child\(_make_deco_slot\(TIN_EQUIP, ghost\)\)\n', s, re.M)
    setup = re.search(r'^(\t+)player\.inventory\.changed\.connect\(refresh\)\n', s, re.M)
    refresh = re.search(r'^func refresh\(\) -> void:\n', s, re.M)
    right = re.search(r'^func on_slot_right_pressed\(slot: Slot\) -> void:\n\tvar inv: PlayerInventory = slot_inventory\(\)\n\tif inv == null:\n\t\treturn\n', s, re.M)
    if not (ghost and setup and refresh and right):
        which = [n for n, m in (("EQUIP_GHOSTS loop", ghost), ("setup() inventory connect", setup),
                                ("refresh()", refresh), ("on_slot_right_pressed()", right)) if not m]
        manual(p, "anchors not found (%s). Follow 40_equip_system.md section 'Inventory sheet' by hand." % ", ".join(which))
        return
    ind = ghost.group(1)
    s = s[:right.end()] + ("\t# Task 40: right-click a piece of armor to wear it.\n"
                           "\tif _held == null and player != null and inv == player.inventory and _try_equip_from(slot):\n"
                           "\t\treturn\n") + s[right.end():]
    refresh = re.search(r'^func refresh\(\) -> void:\n', s, re.M)
    s = s[:refresh.end()] + "\t_refresh_equip()\t# task 40\n" + s[refresh.end():]
    setup = re.search(r'^(\t+)player\.inventory\.changed\.connect\(refresh\)\n', s, re.M)
    s = s[:setup.end()] + ("\tif player != null and not player.equipment.changed.is_connected(refresh):\t# task 40\n"
                           "\t\tplayer.equipment.changed.connect(refresh)\n") + s[setup.end():]
    ghost = re.search(r'^(\t+)for ghost: String in EQUIP_GHOSTS:\n\t+equip_col\.add_child\(_make_deco_slot\(TIN_EQUIP, ghost\)\)\n', s, re.M)
    s = s[:ghost.start()] + ("%sfor i in EQUIP_GHOSTS.size():\t# task 40: real slots, ghost art when empty\n"
                             "%s\tequip_col.add_child(_make_equip_slot(PlayerEquipment.SLOTS[i], EQUIP_GHOSTS[i]))\n"
                             % (ind, ind)) + s[ghost.end():]
    s = s.rstrip("\n") + "\n" + UI_FUNCS
    wr(p, s, check)
    print("  inventory_ui.gd: 4 live equipment slots, right-click to wear")


def find_save_system(proj):
    hits = []
    for root, _, files in os.walk(os.path.join(proj, "scripts")):
        for fn in files:
            if fn.endswith(".gd"):
                t = rd(os.path.join(root, fn))
                writes = "store_string" in t or "store_var" in t or "store_buffer" in t
                if writes and (re.search(r'\binventory\.', t) or "save" in fn.lower()):
                    hits.append(os.path.relpath(os.path.join(root, fn), proj))
    return hits


# ═══════════════════════════════ step 37 edits ═══════════════════════════════

def edit_player_rig(proj, check):
    p = os.path.join(proj, "scripts/entities/player.gd")
    s = rd(p)
    if "PlayerArmor.new()" in s:
        print("  player.gd: PlayerArmor already attached")
        return
    m = re.search(r'^func _ready\(\) -> void:\n((?:\t.*\n|\n)*?)(\t_build\(\)\n)', s, re.M)
    if not m:
        manual(p, "in _ready(), right after the player builds its nodes, add:\n    add_child(PlayerArmor.new())")
        return
    s = s[:m.end()] + ("\t# Task 37: armor rig, worn overlays, set bonus effects and the ability key.\n"
                       "\tadd_child(PlayerArmor.new())\n") + s[m.end():]
    wr(p, s, check)
    print("  player.gd: PlayerArmor attached in _ready()")


# ═══════════════════════════════════ main ═══════════════════════════════════

# PASS counts measured on the Oct 2 project replay with each task applied in order.
# A probe's count grows as later tasks switch on more of its checks.
MINIMUMS = {
    "36": [("armor_probe", 72)],
    "40": [("armor_probe", 90)],
    "37": [("rig_probe", 38)],
    "38": [("rig_probe", 51)],
    "39": [("rig_probe", 53), ("set_bonus_probe", 136)],
}


def step(n, proj, check):
    print("\n== task %s ==" % n)
    copy_tree(n, proj, check)
    for probe, minimum in MINIMUMS[n]:
        edit_run_tests(proj, check, probe, minimum, {"armor_probe": "36", "rig_probe": "37"}.get(probe, n))
    if n == "36":
        edit_item_registry(proj, check)
        edit_recipe_registry(proj, check)
        edit_stations(proj, check)
    elif n == "40":
        edit_player_equipment(proj, check)
        edit_inventory_ui(proj, check)
        saves = find_save_system(proj)
        if saves:
            notes.append("save system found in %s: add\n"
                         "      data[\"equipment\"] = player.equipment.to_dict()           (when saving)\n"
                         "      player.equipment.from_dict(data.get(\"equipment\", {}))   (when loading)\n"
                         "      — see 40_equip_system.md 'Saving'." % ", ".join(saves))
        else:
            notes.append("no save system found in this project: wire player.equipment.to_dict()/from_dict() into "
                         "the save when task 07 is applied (40_equip_system.md 'Saving').")
    elif n == "37":
        edit_player_rig(proj, check)
    elif n == "38":
        pass
    elif n == "39":
        notes.append("combat hooks: wire ArmorEffects into your combat code — 39_set_bonuses.md, "
                     "'Hooking into combat' (10 call sites).")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--step", default="all")
    ap.add_argument("--project", default=".")
    ap.add_argument("--check", action="store_true", help="dry run: report what would change")
    a = ap.parse_args()
    proj = os.path.abspath(a.project)
    if not os.path.exists(os.path.join(proj, "project.godot")):
        print("Run from the project root, or pass --project <folder with project.godot>.")
        sys.exit(2)
    steps = ORDER if a.step == "all" else [a.step]
    for n in steps:
        if n not in ORDER:
            print("unknown step %s (use one of %s or all)" % (n, ", ".join(ORDER)))
            sys.exit(2)
        step(n, proj, a.check)
    if notes:
        print("\nNOTES")
        for n in notes:
            print("  - " + n)
    if problems:
        print("\nMANUAL EDITS NEEDED (anchor not found — nothing was guessed):")
        for p in problems:
            print("  - " + p)
        sys.exit(1)
    print("\n%s" % ("check passed: every anchor found" if a.check else "applied"))


if __name__ == "__main__":
    main()
