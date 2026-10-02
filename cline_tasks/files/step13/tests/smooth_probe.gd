extends SceneTree

# Checks SmoothRules against the Python reference: every cell in
# res://cline_tasks/smooth_blocks/cases.json (demo grids + the real world at
# spawn) must get exactly the same quarter states, fills, strips and fillets.
# Also checks that every block in data/blocks_catalog.json has a piece sheet.
#
#   GODOT --headless --path . -s res://tests/smooth_probe.gd
# Prints PASS=.. FAIL=..

const CASES := "res://data/smooth_cases.json"
const PIECES := "res://assets/tiles/smooth/"

var _pass: int = 0
var _fail: int = 0


func _ok(cond: bool, what: String) -> void:
	if cond:
		_pass += 1
	else:
		_fail += 1
		if _fail <= 20:
			print("FAIL ", what)


func _init() -> void:
	_ok(SmoothRules.load_rules(), "rules load")
	_check_cases()
	_check_sheets()
	print("PASS=%d FAIL=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)


func _check_cases() -> void:
	var f := FileAccess.open(CASES, FileAccess.READ)
	_ok(f != null, "cases file " + CASES)
	if f == null:
		return
	var data: Dictionary = JSON.parse_string(f.get_as_text())
	var cells_checked: int = 0
	for case_v: Variant in data["cases"]:
		var case_d: Dictionary = case_v
		var rows: Array = case_d["rows"]
		var x0: int = int(case_d["x0"])
		var z_top: int = int(case_d["z_top"])
		var bad_in_case: int = 0
		for cell_v: Variant in case_d["cells"]:
			var cell: Dictionary = cell_v
			var x: int = int(cell["x"])
			var z: int = int(cell["z"])
			var c: int = x - x0
			var r: int = z_top - z
			var nb: Array = []
			for dr in [-1, 0, 1]:
				for dc in [-1, 0, 1]:
					nb.append(str((rows[r + dr] as Array)[c + dc]))
			var got: Dictionary = SmoothRules.decide(nb, x, z)
			var same: bool = _same(cell, got)
			if not same:
				bad_in_case += 1
				if bad_in_case <= 3:
					print("  mismatch in '%s' at (%d,%d): want %s got %s" % [case_d["name"], x, z, str(cell), str(got)])
			_ok(same, "cell %s (%d,%d)" % [case_d["name"], x, z])
			cells_checked += 1
	print("cells checked: ", cells_checked)


func _same(want: Dictionary, got: Dictionary) -> bool:
	if want.has("fillets"):
		if not got.has("fillets"):
			return false
		var wf: Array = want["fillets"]
		var gf: Array = got["fillets"]
		if wf.size() != gf.size():
			return false
		for i in wf.size():
			var a: Dictionary = wf[i]
			var b: Dictionary = gf[i]
			if SmoothRules.QUARTERS[int(b["quarter"])] != str(a["quarter"]) or str(b["block"]) != str(a["block"]):
				return false
		return true
	if want.has("plain"):
		return got.has("plain")
	if not got.has("quarters"):
		return false
	var wq: Dictionary = want["quarters"]
	var gq: PackedInt32Array = got["quarters"]
	for qi in 4:
		if SmoothRules.STATES[gq[qi]] != str(wq[SmoothRules.QUARTERS[qi]]):
			return false
	var wc: Dictionary = want["cut_fills"]
	var gc: Dictionary = got["cut_fills"]
	if wc.size() != gc.size():
		return false
	for qi: Variant in gc.keys():
		if str(wc.get(SmoothRules.QUARTERS[int(qi)], "")) != str(gc[qi]):
			return false
	var ws: Array = want["strips"]
	var gs: Array = got["strips"]
	if ws.size() != gs.size():
		return false
	for i in ws.size():
		var a: Dictionary = ws[i]
		var b: Dictionary = gs[i]
		if SmoothRules.SIDES[int(b["side"])] != str(a["side"]) or str(b["block"]) != str(a["block"]):
			return false
		if int(b["profile"]) != int(a["profile"]) or SmoothRules.CLIPS[int(b["clip"])] != str(a["clip"]):
			return false
	return true


func _check_sheets() -> void:
	var f := FileAccess.open("res://data/blocks_catalog.json", FileAccess.READ)
	if f == null:
		_ok(false, "blocks_catalog.json")
		return
	var d: Variant = JSON.parse_string(f.get_as_text())
	var blocks: Array = (d as Dictionary)["blocks"] if typeof(d) == TYPE_DICTIONARY else d
	var missing: int = 0
	for b_v: Variant in blocks:
		var id: String = str((b_v as Dictionary)["id"])
		var path: String = PIECES + id + "_pieces.png"
		var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
		if tex == null or tex.get_width() != 256 or tex.get_height() != 240:
			missing += 1
			if missing <= 5:
				print("  no 256x240 piece sheet for ", id)
	_ok(missing == 0, "piece sheet for every catalog block (%d missing)" % missing)
	# A known piece: stone, NE quarter, HV (rounded) has a transparent top-right
	# corner pixel and an opaque pixel at the tile centre side.
	var img: Image = (load(PIECES + "stone_pieces.png") as Texture2D).get_image()
	var r: Rect2i = SmoothRules.quarter_rect(0, 1, SmoothRules.S_HV)
	_ok(img.get_pixel(r.position.x + 7, r.position.y).a < 0.1, "stone NE/HV corner is cut")
	_ok(img.get_pixel(r.position.x, r.position.y + 7).a > 0.9, "stone NE/HV inner pixel is solid")
	var full: Rect2i = SmoothRules.quarter_rect(0, 1, SmoothRules.S_FULL)
	_ok(img.get_pixel(full.position.x + 7, full.position.y).a > 0.9, "stone NE/FULL corner is solid")
