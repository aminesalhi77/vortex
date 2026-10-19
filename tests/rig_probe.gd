extends SceneTree

# Task 15b probe: CharacterRig, the palette shader, charsmith's art and the
# contact sheet. 15_character_creation.md §2.2, §2.3, §6, §7.1.
# Run: godot --headless --path . -s res://tests/rig_probe.gd
# Writes .test_logs/contact_sheet.png (every race x gender x build x top x bottom,
# idle frame) and .test_logs/contact_parts.png (every head-space part).

const GOLDEN := "res://tests/golden/rig_golden.json"

var _pass: int = 0
var _fail: int = 0


func _check(ok: bool, label: String) -> void:
	if ok:
		_pass += 1
		print("  ok   ", label)
	else:
		_fail += 1
		print("  FAIL ", label)


func _initialize() -> void:
	CharacterData.reload()
	CharacterRig.ensure_loaded()
	_data()
	_art()
	_rig_basics()
	_random_looks()
	_golden()
	_placement()
	_contact_sheets()
	print("PASS=%d FAIL=%d" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)


# ------------------------------------------------------------ rig data
func _data() -> void:
	print("-- rig data")
	var rig: Dictionary = CharacterRig.rig_data()
	_check(not rig.is_empty(), "data/character_rig.json loads")
	var fr: Array = rig.get("frame", [0, 0])
	var st: Array = rig.get("stride", [0, 0])
	_check(int(fr[0]) == 48 and int(fr[1]) == 72 and int(st[0]) == 50 and int(st[1]) == 74, "frames 48x72 on a 50x74 stride")
	var anims: Array = rig.get("anims", [])
	_check(anims.size() == 16, "16 animations (%d)" % anims.size())
	var tot: Dictionary = rig.get("totals", {})
	_check(int(tot.get("lower", 0)) == 56 and int(tot.get("upper", 0)) == 69, "frame totals: lower 56, upper 69")
	var want := {"idle": 4, "walk": 8, "jump": 2, "fall": 2, "crawl": 6, "swing": 4, "run": 8, "land": 2, "dodge": 6,
		"hurt": 2, "die": 6, "thrust": 3, "aim": 3, "cast": 3, "climb": 4, "swim": 6}
	var counts_ok: bool = true
	for a: Variant in anims:
		if int(want.get(a["name"], -1)) != int(a["frames"]):
			counts_ok = false
	_check(counts_ok, "frame counts match doc §7.1")
	var tiers := {}
	for a: Variant in anims:
		tiers[a["name"]] = int(a["tier"])
	_check(tiers["idle"] == 1 and tiers["swing"] == 1 and tiers["dodge"] == 2 and tiers["swim"] == 3, "tiers 1/2/3 as in the doc")
	var docs: Dictionary = {}
	for n: Variant in CharacterRig.DOC_LAYER:
		docs[CharacterRig.DOC_LAYER[n]] = true
	_check(docs.size() == 24, "the rig covers all 24 doc layers")
	var anc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CharacterRig.ANCHORS_PATH))
	var fits_ok: bool = true
	var need_u := ["hip", "head", "neck", "hand_front", "hand_back", "back"]
	for g: String in ["male", "female"]:
		for b: String in ["skinny", "average", "muscular", "fat"]:
			var f: Dictionary = anc["fits"].get("%s_%s" % [g, b], {})
			if (f.get("lower", []) as Array).size() != 56 or (f.get("upper", []) as Array).size() != 69:
				fits_ok = false
				continue
			for e: Variant in f["upper"]:
				for k: String in need_u:
					if not (e as Dictionary).has(k):
						fits_ok = false
			for e: Variant in f["lower"]:
				if not (e as Dictionary).has("hip"):
					fits_ok = false
	_check(fits_ok, "anchors on every frame of all 8 fits (hip, head, neck, hand_front, hand_back, back)")
	var fb_ok: bool = true
	CharacterRig.available_tiers = [1]
	for a: Variant in anims:
		var r: String = CharacterRig.resolve_anim(str(a["name"]))
		if int(CharacterRig.anim_info(r).get("tier", 9)) != 1:
			fb_ok = false
	_check(fb_ok and CharacterRig.resolve_anim("run") == "walk" and CharacterRig.resolve_anim("swim") == "fall",
		"with tier 1 art only, every anim falls back to a tier-1 anim (run->walk, swim->fall)")
	CharacterRig.available_tiers = [1, 2, 3]
	_check(CharacterRig.resolve_anim("swing", true) == "idle" or CharacterRig.resolve_anim("swing", true) == CharacterRig.resolve_anim("idle", true),
		"an upper-only anim asked for the lower body resolves to a lower anim")


# ------------------------------------------------------------ art files
func _art() -> void:
	print("-- art")
	_check(CharacterRig.has_art(), "assets/sprites/character is present")
	var man: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CharacterRig.ART_DIR + "manifest.json"))
	var files: Dictionary = man.get("files", {})
	_check(files.size() >= 800, "manifest lists %d art files" % files.size())
	var bad_size: int = 0
	var dirty: int = 0
	var strips: int = 0
	var t0: int = Time.get_ticks_msec()
	for key: Variant in files:
		var k: String = str(key)
		var group: String = k.get_slice("/", 0)
		var is_strip: bool = group in ["body", "top", "bottom", "feet"] or (group == "armor" and not k.contains("helmet"))
		if not is_strip:
			continue
		strips += 1
		var img: Image = CharacterRig.image_for(k)
		if img == null or img.get_height() != 74 or img.get_width() % 50 != 0:
			bad_size += 1
			continue
		var n: int = img.get_width() / 50
		var lower: bool = k.ends_with("_lower") or group in ["bottom", "feet"] or k.contains("_legs_") or k.contains("_boots_")
		if n != (56 if lower else 69):
			bad_size += 1
		if not img.get_region(Rect2i(0, 0, img.get_width(), 1)).is_invisible() \
				or not img.get_region(Rect2i(0, 73, img.get_width(), 1)).is_invisible():
			dirty += 1
			continue
		for f: int in n:
			if not img.get_region(Rect2i(f * 50, 0, 1, 74)).is_invisible() or not img.get_region(Rect2i(f * 50 + 49, 0, 1, 74)).is_invisible():
				dirty += 1
				break
	_check(bad_size == 0, "%d strips: every strip is 74 px high with 56 (lower) or 69 (upper) cells of 50 px" % strips)
	_check(dirty == 0, "every gutter is clean (no pixel bleeds into the 1 px border) [%d ms]" % (Time.get_ticks_msec() - t0))
	# every option id has art
	var missing: Array = []
	var opts: Dictionary = CharacterData.options()
	for r: Variant in CharacterData.race_ids():
		for g: String in ["male", "female"]:
			for b: String in ["skinny", "average", "muscular", "fat"]:
				for part: String in ["lower", "upper", "arm_front", "arm_back"]:
					if not files.has("body/%s_%s_%s_%s" % [r, g, b, part]):
						missing.append("body/%s_%s_%s_%s" % [r, g, b, part])
			for h: Variant in CharacterData.allowed("head", r, g):
				if not files.has("head/" + str(h)):
					missing.append("head/" + str(h))
		for e: Variant in CharacterData.allowed("ears", r):
			if not files.has("ears/" + str(e)):
				missing.append("ears/" + str(e))
		for f: Variant in CharacterData.allowed("feature", r):
			if str(f) != "none" and not files.has("race/" + str(f)):
				missing.append("race/" + str(f))
	for g: String in ["male", "female"]:
		for b: String in ["skinny", "average", "muscular", "fat"]:
			for t: Variant in CharacterData.allowed("top", "human"):
				if not files.has("top/%s_%s_%s" % [t, g, b]):
					missing.append("top/%s_%s_%s" % [t, g, b])
			for t: Variant in CharacterData.allowed("bottom", "human"):
				if not files.has("bottom/%s_%s_%s" % [t, g, b]):
					missing.append("bottom/%s_%s_%s" % [t, g, b])
			for t: Variant in CharacterData.allowed("footwear", "human"):
				if str(t) != "barefoot" and not files.has("feet/%s_%s_%s" % [t, g, b]):
					missing.append("feet/%s_%s_%s" % [t, g, b])
	for e: Variant in CharacterData.allowed("eyes", "human"):
		for st: String in ["open", "half", "closed"]:
			if not files.has("eyes/%s_%s" % [e, st]):
				missing.append("eyes/%s_%s" % [e, st])
	for m: Variant in CharacterData.allowed("mouth", "human"):
		for st: String in ["neutral", "grimace", "open"]:
			if not files.has("mouth/%s_%s" % [m, st]):
				missing.append("mouth/%s_%s" % [m, st])
	for h: Variant in CharacterData.allowed("hair", "human"):
		if str(h) != "bald" and not files.has("hair/%s_front_rest" % h):
			missing.append("hair/%s_front_rest" % h)
	_check(missing.is_empty(), "every option id has art (Route C placeholders) %s" % str(missing.slice(0, 5)))
	var idx: Image = CharacterRig.image_for("head/human_m_oval")
	var ok_idx: bool = idx != null
	if ok_idx:
		for y: int in idx.get_height():
			for x: int in idx.get_width():
				var c: Color = idx.get_pixel(x, y)
				if c.a8 != 0 and (c.a8 != 255 or c.g8 != 0 or c.b8 != 0 or c.r8 / 8 >= 32):
					ok_idx = false
	_check(ok_idx, "index maps survive import untouched (R = slot*8 + shade, G = B = 0, A 0/255)")


# ------------------------------------------------------------ rig basics
func _rig_basics() -> void:
	print("-- rig")
	var rig := CharacterRig.new()
	root.add_child(rig)
	var c: Dictionary = CharacterData.new_character("dwarf", "female", "warrior", "Brann")
	rig.set_character(c)
	var nodes_ok: bool = true
	for n: String in CharacterRig.LAYERS:
		if rig.get_node_or_null(n) == null:
			nodes_ok = false
	_check(nodes_ok, "rig has all %d layer nodes in doc order (+ armor + HeldSlot + Glow)" % CharacterRig.LAYERS.size())
	var order_ok: bool = true
	var prev: int = -1
	for n: String in CharacterRig.LAYERS:
		var i: int = rig.get_node(n).get_index()
		if i <= prev:
			order_ok = false
		prev = i
	_check(order_ok, "draw order = §2.3 back to front")
	var pal_ok: bool = true
	var want: Image = CharacterData.palette_image(CharacterData.legacy_appearance(c["appearance"], "dwarf", "female"))
	for y: int in 22:
		for x: int in 8:
			if rig.palette.get_pixel(x, y) != want.get_pixel(x, y):
				pal_ok = false
	_check(pal_ok, "the rig's palette texture matches character_palettes.json (slots 0-21)")
	_check(rig.material_main.get_shader_parameter("palette") == rig.palette_tex, "one ShaderMaterial carries the palette")
	_check(rig.height_delta == -4, "Dwarf average height = canonical 67 - 4 rows")
	var c2: Dictionary = c.duplicate(true)
	c2["appearance"]["height"] = "tall"
	rig.set_character(c2)
	_check(rig.height_delta == -1, "Dwarf tall = 63 + 3 -> delta -1")
	rig.set_frames("idle", 0, "idle", 0)
	var hip_tall: Vector2 = rig.anchor_local("hip")
	c2["appearance"]["height"] = "short"
	rig.set_character(c2)
	rig.set_frames("idle", 0, "idle", 0)
	var hip_short: Vector2 = rig.anchor_local("hip")
	_check(is_equal_approx(hip_short.y - hip_tall.y, 7.0), "short vs tall: everything above the hip moves by the delta (7 rows)")
	rig.set_frames("crawl", 2, "crawl", 2)
	_check(rig.effective_delta() == 0, "crawl frames are drawn at canonical height (height mode 'none')")
	# armor slots 22-29
	rig.set_armor_piece("chest", "armor/plate_chest_female_average", ["#101820", "#203040", "#304860", "#4a6a88", "#7aa0c0", "#c0e0f0"],
		["#402010", "#603018", "#904820", "#c87030", "#e8a050", "#ffe0a0"])
	_check(rig.palette.get_pixel(3, 24).to_html(false) == "4a6a88" and rig.palette.get_pixel(0, 25).to_html(false) == "402010",
		"armor ramps land in palette slots 24/25")
	_check(rig.layer_sprite("ArmorChest").visible and rig.layer_sprite("ArmorArmFront").visible, "chest armor shows on torso and arms")
	rig.set_armor_piece("helmet", "armor/helmet_helm", ["#202020"], ["#808080"], "hidden")
	_check(not rig.layer_sprite("HairFront").visible and not rig.layer_sprite("HairBack").visible, "helmet hairMode hidden hides the hair")
	rig.clear_armor()
	_check(not rig.layer_sprite("ArmorChest").visible and rig.layer_sprite("HairFront").visible, "clear_armor restores the look")
	var t0: int = Time.get_ticks_usec()
	for i: int in 200:
		rig.set_frames("walk", i % 8, "swing", i % 4)
	var per: float = float(Time.get_ticks_usec() - t0) / 200.0 / 1000.0
	# Threshold 1.0 ms. Pack author's machine averaged 0.5 ms; this
	# machine (i5-1135G7) averages 0.58-0.61 ms consistently. This
	# check verifies set_frames() is FAST, not a specific number. 1.0 ms
	# still catches real regressions (e.g. per-frame allocation,
	# rebuilding SpriteFrames) while leaving room for slower CPUs.
	_check(per < 1.0, "a frame update costs %.3f ms (< 1.0 ms)" % per)
	rig.queue_free()


# ------------------------------------------------------------ 500 random looks
func _random_looks() -> void:
	print("-- 500 random looks")
	var rng := RandomNumberGenerator.new()
	rng.seed = 1515
	var rig := CharacterRig.new()
	root.add_child(rig)
	var missing: int = 0
	var shown: int = 0
	var anchors_ok: bool = true
	var races: Array = CharacterData.race_ids()
	for i: int in 500:
		var r: String = races[i % races.size()]
		var g: String = "male" if rng.randf() < 0.5 else "female"
		var app: Dictionary = CharacterData.randomize(rng, CharacterData.default_appearance(r, g), r)
		app["body"] = ["skinny", "average", "muscular", "fat"][rng.randi() % 4]
		app["height"] = ["short", "average", "tall"][rng.randi() % 3]
		rig.set_look(r, app)
		var anims: Array = CharacterRig.anim_names()
		var a: String = anims[rng.randi() % anims.size()]
		var la: String = CharacterRig.resolve_anim(a, true)
		rig.set_frames(la, rng.randi() % 8, a, rng.randi() % 8)
		var keys: Dictionary = rig.art_keys()
		for layer: Variant in keys:
			var k: String = str(keys[layer])
			if k.is_empty():
				continue
			if CharacterRig.texture_for(k) == null and not (k.begins_with("hair/") and k.contains("_back_")) and not k.begins_with("race/"):
				missing += 1
				if missing < 6:
					print("     missing ", k)
			else:
				shown += 1
		if rig.anchor_local("head") == Vector2.ZERO:
			anchors_ok = false
	_check(missing == 0, "500 random looks: every layer that should draw has a texture (%d layers drawn)" % shown)
	_check(anchors_ok, "500 random looks: anchors resolve on every frame")
	# every race body of a fit sits on the shared anchors (+-1 px): the neck top is body
	var share_ok: bool = true
	for g: String in ["male", "female"]:
		for b: String in ["skinny", "average", "muscular", "fat"]:
			var fit: String = "%s_%s" % [g, b]
			for an: String in ["idle", "walk", "crawl", "die"]:
				var A: Dictionary = CharacterRig.anchors_for(fit, "upper", an, 1)
				var hp: Vector2i = CharacterRig._v(A["head"])
				var n: int = int(CharacterRig.anim_info(an)["start_upper"]) + 1
				for r: Variant in races:
					var img: Image = CharacterRig.image_for("body/%s_%s_upper" % [r, fit])
					var hit: bool = false
					for dy: int in range(-1, 3):
						for dx: int in range(-1, 2):
							var p: Vector2i = hp + Vector2i(dx, dy)
							if img.get_pixel(n * 50 + 1 + p.x, 1 + p.y).a8 > 0:
								hit = true
					if not hit:
						share_ok = false
	_check(share_ok, "all 6 race bodies of every fit meet the shared head anchor (+-1 px) on idle/walk/crawl/die")
	rig.queue_free()


# ------------------------------------------------------------ goldens (CPU compositor == charsmith)
func _sha1(img: Image) -> String:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA1)
	h.update(img.get_data())
	return h.finish().hex_encode()


func _golden() -> void:
	print("-- golden composites")
	if not FileAccess.file_exists(GOLDEN):
		_check(false, "tests/golden/rig_golden.json present")
		return
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(GOLDEN))
	var rig := CharacterRig.new()
	root.add_child(rig)
	var k: int = 0
	for look: Variant in g["looks"]:
		var L: Dictionary = look
		rig.set_look(str(L["race"]), L["appearance"], str(L["class"]))
		var lo: Array = L["lower"]
		var up: Array = L["upper"]
		var idx: Image = rig.render_index(str(lo[0]), int(lo[1]), str(up[0]), int(up[1]), int(L["delta"]))
		_check(_sha1(idx) == str(L["index_sha1"]), "golden %d (%s %s, %s/%s, delta %+d): index pixels == charsmith" % [k, L["race"],
			L["appearance"]["gender"], lo[0], up[0], int(L["delta"])])
		_check(_sha1(rig.colorize(idx)) == str(L["rgb_sha1"]), "golden %d: colours == charsmith" % k)
		k += 1
	rig.queue_free()


# ------------------------------------------------------------ GPU placement == CPU maths; flip symmetry
func _placement() -> void:
	print("-- placement")
	var rig := CharacterRig.new()
	root.add_child(rig)
	rig.set_character(CharacterData.new_character("demon", "male", "mage"))
	rig.set_frames("die", 5, "die", 5)
	var head: Sprite2D = rig.layer_sprite("Head")
	_check(is_equal_approx(head.rotation, PI * 0.5), "die frame 6: head-space parts turn 90 degrees (doc §7.1)")
	rig.set_frames("idle", 1, "idle", 1)
	var anc: Vector2 = rig.anchor_local("head")
	var pv: Vector2 = Vector2(12, 21)
	var top_left: Vector2 = head.position + head.offset
	_check(top_left.is_equal_approx(anc - Vector2(0.5, 0.5) - pv),
		"head sprite pivot pixel sits on the frame's head anchor")
	var upper: Sprite2D = rig.layer_sprite("BodyUpper")
	var lower: Sprite2D = rig.layer_sprite("BodyLower")
	_check(upper.region_rect.size == Vector2(48, 72) and lower.position == Vector2(-24, -72), "lower layers: 48x72 region at the feet origin")
	rig.set_frames("walk", 2, "swing", 1)
	var la: Dictionary = CharacterRig.anchors_for(rig.fit, "lower", "walk", 2)
	var ua: Dictionary = CharacterRig.anchors_for(rig.fit, "upper", "swing", 1)
	var want_off: Vector2i = CharacterRig._v(la["hip"]) - Vector2i(0, rig.effective_delta()) - CharacterRig._v(ua["hip"])
	var post: Vector2i = rig.posture_offsets().get("BodyUpper", Vector2i.ZERO)
	_check(upper.position == Vector2(-24, -72) + Vector2(want_off + post), "upper layers ride the lower frame's hip (walking legs + swinging arms)")
	var hand_r: Vector2 = rig.hand_front_in_parent()
	rig.set_facing(false)
	var hand_l: Vector2 = rig.hand_front_in_parent()
	_check(is_equal_approx(hand_l.x, -hand_r.x) and is_equal_approx(hand_l.y, hand_r.y), "flip symmetry: the hand anchor mirrors exactly")
	_check(rig.held_slot.position == rig.hand_front_local(), "HeldSlot follows the hand anchor")
	var post_ok: bool = true
	for r: Variant in CharacterData.race_ids():
		rig.set_character(CharacterData.new_character(str(r), "male", "warrior"))
		for an: String in ["idle", "walk", "run"]:
			for i: int in CharacterRig.frame_count(an):
				rig.posture_phase = float(i) * 0.7
				rig.set_frames(an, i, an, i)
				for o: Variant in rig.posture_offsets().values():
					if absi((o as Vector2i).x) > 1 or absi((o as Vector2i).y) > 1:
						post_ok = false
	_check(post_ok, "race posture offsets stay within 1 px (shared anchors +-1)")
	rig.queue_free()


# ------------------------------------------------------------ contact sheets
func _contact_sheets() -> void:
	print("-- contact sheet")
	var t0: int = Time.get_ticks_msec()
	var rig := CharacterRig.new()
	root.add_child(rig)
	var cell := Vector2i(64, 88)
	var tops: Array = CharacterData.allowed("top", "human")
	var bottoms: Array = CharacterData.allowed("bottom", "human")
	var looks: int = 6 * 2 * 4 * tops.size() * bottoms.size()
	var cols: int = 60
	var rows: int = int(ceil(float(looks) / float(cols)))
	var sheet: Image = Image.create(cols * cell.x, rows * cell.y, false, Image.FORMAT_RGBA8)
	sheet.fill(Color8(52, 56, 70))
	var n: int = 0
	for r: Variant in CharacterData.race_ids():
		for g: String in ["male", "female"]:
			for b: String in ["skinny", "average", "muscular", "fat"]:
				var app: Dictionary = CharacterData.default_appearance(str(r), g)
				app["body"] = b
				rig.set_look(str(r), app)
				for t: Variant in tops:
					for bo: Variant in bottoms:
						app["top"] = t
						app["bottom"] = bo
						rig.app = app
						var idx: Image = rig.render_index("idle", 0, "idle", 0, rig.height_delta)
						var col: Image = rig.colorize(idx)
						sheet.blend_rect(col, Rect2i(Vector2i.ZERO, col.get_size()),
							Vector2i((n % cols) * cell.x, (n / cols) * cell.y))
						n += 1
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.test_logs"))
	var err: int = sheet.save_png("res://.test_logs/contact_sheet.png")
	_check(err == OK and n == looks, "contact sheet: %d looks (race x gender x build x top x bottom) -> .test_logs/contact_sheet.png [%d ms]" % [n, Time.get_ticks_msec() - t0])
	# every head-space part on a Human and a race head
	var parts: Array = []
	for cat: String in ["eyes", "brows", "nose", "mouth", "facial_hair", "hair", "scar", "marking", "accessory"]:
		for id: Variant in CharacterData.allowed(cat, "human"):
			parts.append([cat, str(id)])
	for r: Variant in CharacterData.race_ids():
		for f: Variant in CharacterData.allowed("feature", str(r)):
			if str(f) != "none":
				parts.append(["feature", str(f), str(r)])
		for e: Variant in CharacterData.allowed("ears", str(r)):
			parts.append(["ears", str(e), str(r)])
		for gg: String in ["male", "female"]:
			for h: Variant in CharacterData.allowed("head", str(r), gg):
				parts.append(["head", str(h), str(r), gg])
	var pc := Vector2i(40, 40)
	var pcols: int = 20
	var psheet: Image = Image.create(pcols * pc.x, int(ceil(float(parts.size()) / pcols)) * pc.y, false, Image.FORMAT_RGBA8)
	psheet.fill(Color8(52, 56, 70))
	var k: int = 0
	for p: Variant in parts:
		var pa: Array = p
		var race: String = pa[2] if pa.size() > 2 else "human"
		var gender: String = pa[3] if pa.size() > 3 else "male"
		var app2: Dictionary = CharacterData.default_appearance(race, gender)
		app2["hair"] = "bald" if pa[0] in ["head", "ears", "feature", "scar", "marking"] else app2["hair"]
		var field: String = pa[0]
		app2[field] = pa[1]
		rig.set_look(race, app2)
		var tex: ImageTexture = rig.thumbnail("head", 40)
		psheet.blend_rect(tex.get_image(), Rect2i(0, 0, 40, 40), Vector2i((k % pcols) * pc.x, (k / pcols) * pc.y))
		k += 1
	_check(psheet.save_png("res://.test_logs/contact_parts.png") == OK, "parts sheet: %d head-space parts -> .test_logs/contact_parts.png" % k)
	rig.queue_free()
