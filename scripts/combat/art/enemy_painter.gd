class_name EnemyPainter
extends RefCounted
## Procedural enemy art — the painter every enemy _draw() goes through.
##
## Coordinates are "sheet pixels": origin at the feet pivot, +x = facing,
## -y = up. EnemyArt applies the 0.75 world scale and the facing flip.
##
## Performance rule: shapes are BUILT ONCE (static, cached, pre-shaded with
## Geometry2D, baked into GPU meshes with antialiased outlines) and then only
## moved with transforms. Per frame a part is one canvas_item_add_mesh
## command (~1-2 us of script) — no polygon math, no buffer uploads. Static
## clusters (a head with its hat, a torso with its belt) are recorded once
## into a single mesh (see grp/rec). Fading uses the mesh modulate.

const OL := Color(0.094, 0.094, 0.157)          # #181828 — the sheets' outline colour
const SHADOW := Color(0.11, 0.078, 0.188)       # #1c1430 — shadows lean violet
const LIGHT := Color(1.0, 0.965, 0.878)         # #fff6e0 — lights lean warm

static var _unit: Dictionary = {}               # n -> unit circle
static var cache: Dictionary = {}               # key -> anything built once
## debug: report polygons Godot cannot triangulate (with a stack trace)
static var validate := false

var ci: CanvasItem = null
var _rid := RID()
var xf := Transform2D.IDENTITY
var _stack: Array[Transform2D] = []
var olc := OL
var olw := 1.0
var alpha := 1.0
# group recording (static clusters baked into one mesh)
static var groups: Dictionary = {}
var _rec := false
var _rec_key := &""
var _rec_inv := Transform2D.IDENTITY
var _rv := PackedVector2Array()
var _ri := PackedInt32Array()
var _rc := PackedColorArray()


# ------------------------------------------------------------------ frame
## The transform stack lives here, not on the canvas: cached meshes are
## submitted with `xf` directly, and the canvas transform is only synced
## (lazily) for the rare immediate-mode draws.
var _synced := false        # canvas draw transform currently == xf (else identity)


func begin(canvas: CanvasItem, base: Transform2D) -> void:
	ci = canvas
	_rid = canvas.get_canvas_item()
	xf = base
	_stack.clear()
	alpha = 1.0
	olc = OL
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)
	_synced = false


func end() -> void:
	if _synced:
		ci.draw_set_transform_matrix(Transform2D.IDENTITY)
		_synced = false


## call before any ci.draw_* so it lands in the current frame
func sync() -> void:
	ci.draw_set_transform_matrix(xf)
	_synced = true


## before a mesh command: meshes carry xf themselves
func _unsync() -> void:
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)
	_synced = false


func setx(t: Transform2D) -> void:
	xf = t


func push() -> void:
	_stack.append(xf)


func pop() -> void:
	xf = _stack.pop_back()


func tl(x: float, y: float) -> void:
	xf = xf.translated_local(Vector2(x, y))


func rot(r: float) -> void:
	xf = xf * Transform2D(r, Vector2.ZERO)


func sc(x: float, y: float) -> void:
	xf = xf.scaled_local(Vector2(x, y))


## horizontal shear: x += k * y  (robes, capes, flames swaying)
func skew(k: float) -> void:
	xf = xf * Transform2D(Vector2(1.0, 0.0), Vector2(k, 1.0), Vector2.ZERO)


## submit a cached mesh at a full transform
func _dm(mesh: RID, t: Transform2D, mod: Color) -> void:
	if _synced:
		_unsync()
	RenderingServer.canvas_item_add_mesh(_rid, mesh, t, mod)


## antialiased arc (immediate)
func arc(c: Vector2, r: float, a0: float, a1: float, n: int, col: Color, w: float) -> void:
	sync()
	ci.draw_arc(c, r, a0, a1, n, _c(col), w, true)


# ------------------------------------------------------------------ colour
func _check(pts: PackedVector2Array, what: String) -> void:
	if Geometry2D.triangulate_polygon(pts).is_empty():
		push_warning("EnemyPainter: untriangulable polygon (%s, %d pts)" % [what, pts.size()])
		print_stack()


func _c(col: Color) -> Color:
	if alpha >= 0.999:
		return col
	return Color(col.r, col.g, col.b, col.a * alpha)


static func dk(c: Color, f: float = 0.34) -> Color:
	return c.lerp(SHADOW, f)


static func lt(c: Color, f: float = 0.2) -> Color:
	return c.lerp(LIGHT, f)


static func al(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, c.a * a)


# ------------------------------------------------------------------ draw
## Every cached shape is ONE baked triangle mesh (fills + shading + facets +
## an antialiased outline ring with per-vertex alpha). It becomes an ArrayMesh
## per colouring (one-colour shapes and strokes share a single white mesh that
## is tinted by modulate). Repeated dynamic polygons/lines are promoted to
## cached meshes too; anything truly one-off is drawn immediately.

const FEATHER := 0.45          # outline/stroke antialias fringe, in sheet px
# colour roles inside a baked mesh
const R_DARK := 0
const R_BASE := 1
const R_LIGHT := 2
const R_FACET := 3
const R_EDGE := 4
const R_GLINT := 5
const R_RING := 7

static var _dyn: Dictionary = {}     # content hash -> baked mesh
static var stat_meshes := 0          # profiling: GPU meshes created
static var stat_imm := 0             # profiling: immediate (uncached) polygons
static var _seen: Dictionary = {}    # content hashes drawn once (promote on repeat)
static var _glow_mesh: Dictionary = {}


func poly(pts: PackedVector2Array, col: Color, ol: bool = true) -> void:
	if pts.size() < 3:
		return
	if validate:
		_check(pts, "poly")
	var m: Variant = _promote(hash(pts) ^ int(olw * 977.0), pts, false, 0.0)
	if m == null and _rec:
		m = flat(pts)
		_bake(m)
	if m == null:
		stat_imm += 1
		sync()
		ci.draw_colored_polygon(pts, _c(col))
		if ol:
			var cl := pts.duplicate()
			cl.append(pts[0])
			ci.draw_polyline(cl, _c(olc), olw, true)
		return
	shf(m, col, ol)


## flat fill, never outlined
func fill(pts: PackedVector2Array, col: Color) -> void:
	poly(pts, col, false)


## draw a prepared (pre-shaded) shape: shadow base, lit area, highlight, outline
func shp(sp: Dictionary, base: Color, ol: bool = true, dkf: float = 0.34, ltf: float = 0.2, g: float = 1.0) -> void:
	if not sp.has("mv"):
		_bake(sp)
	_put(sp, ol, base, dkf, ltf, g, false)


## draw a prepared shape flat (one colour) — cheap details
func shf(sp: Dictionary, col: Color, ol: bool = true) -> void:
	if not sp.has("mv"):
		_bake(sp)
	_put(sp, ol, col, 0.0, 0.0, 0.0, true)


## A baked shape in a given colouring becomes one cached GPU mesh; drawing it
## is a single cheap command. Fading (death) is a modulate, not a re-colour.
func _put(sp: Dictionary, ol: bool, base: Color, dkf: float, ltf: float, g: float, flat_: bool) -> void:
	if flat_ and (not ol or sp.has("stroke")) and not _rec:
		# one colour everywhere: a white mesh tinted by modulate
		var wk := "mw1" if ol else "mw0"
		var wm: Variant = sp.get(wk)
		if wm == null:
			wm = _mesh(sp["mv"], sp["mi"] if ol else sp["mi0"], _colors(sp, 0x7fffffff, Color.WHITE, 0.0, 0.0, 0.0, true))
			sp[wk] = wm
		if wm is ArrayMesh:
			_dm(wm.get_rid(), xf, Color(base.r, base.g, base.b, base.a * alpha))
		return
	var key := base.to_rgba32() ^ (olc.to_rgba32() * 7919) ^ (int(dkf * 255.0) << 2) ^ (int(ltf * 255.0) << 11) ^ (int(g * 15.0) << 20) ^ (1 if flat_ else 0)
	if _rec:
		_emit(sp["mv"], sp["mi"] if ol else sp["mi0"], _colors(sp, key, base, dkf, ltf, g, flat_))
		return
	var mk := key ^ (0x40000000 if ol else 0)
	var mm: Dictionary = sp["mm"]
	var m: Variant = mm.get(mk)
	if m == null:
		if mm.size() >= 24:
			# this shape's colours keep changing (animated tint): stop making
			# meshes for it and stream its triangles instead
			sp["churn"] = true
			mm.clear()
		if sp.get("churn", false):
			sync()
			RenderingServer.canvas_item_add_triangle_array(_rid, sp["mi"] if ol else sp["mi0"], sp["mv"], _ca(_colors(sp, key, base, dkf, ltf, g, flat_)))
			return
		m = _mesh(sp["mv"], sp["mi"] if ol else sp["mi0"], _colors(sp, key, base, dkf, ltf, g, flat_))
		mm[mk] = m
	if m is ArrayMesh:
		_dm(m.get_rid(), xf, Color(1.0, 1.0, 1.0, alpha))


static func _mesh(v: PackedVector2Array, idx: PackedInt32Array, cols: PackedColorArray) -> Variant:
	if idx.is_empty():
		return false
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_INDEX] = idx
	if cols.size() != v.size():
		var full := PackedColorArray()
		full.resize(v.size())
		full.fill(cols[0])
		cols = full
	arr[Mesh.ARRAY_COLOR] = cols
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	stat_meshes += 1
	return m


func ell(cx: float, cy: float, rx: float, ry: float, col: Color, ol: bool = true) -> void:
	push()
	tl(cx, cy)
	poly(Transform2D(0.0, Vector2(rx, ry), 0.0, Vector2.ZERO) * unit(20), col, ol)
	pop()


func circ(cx: float, cy: float, r: float, col: Color, ol: bool = false) -> void:
	if r <= 0.0:
		return
	if not ol:
		stamp(_unit_disc(), col, cx, cy, 0.0, r, r)
		return
	push()
	tl(cx, cy)
	poly(Transform2D(0.0, Vector2(r, r), 0.0, Vector2.ZERO) * unit(16), col, ol)
	pop()


## tapered limb between two points (built at the origin so it caches)
func limb(x1: float, y1: float, x2: float, y2: float, r1: float, r2: float, col: Color, ol: bool = true) -> void:
	var d := Vector2(x2 - x1, y2 - y1)
	push()
	tl(x1, y1)
	rot(d.angle())
	poly(capP(0, 0, snappedf(d.length(), 0.25), 0, r1, r2, 5), col, ol)
	pop()


## antialiased stroke (cached as a mesh once it repeats)
func line(pts: PackedVector2Array, col: Color, w: float) -> void:
	if pts.size() < 2:
		return
	var m: Variant = _promote(hash(pts) ^ int(w * 7919.0), pts, true, w)
	if m == null and _rec:
		var r := ring(pts, w, false)
		m = {"mv": r["v"], "mi": r["i"], "ml": [[r["v"].size(), 8, r["n"]]], "cc": {}, "mm": {}, "stroke": true}
	if m == null:
		stat_imm += 1
		sync()
		ci.draw_polyline(pts, _c(col), w, true)
		return
	_put(m, true, col, 0.0, 0.0, 0.0, true)


## stroke with a dark core under it (staff shafts, bow limbs, tails)
func oline(pts: PackedVector2Array, col: Color, w: float) -> void:
	line(pts, olc, w + olw * 2.0)
	line(pts, col, w)


func seg(x1: float, y1: float, x2: float, y2: float, col: Color, w: float) -> void:
	if _rec:
		line(PackedVector2Array([Vector2(x1, y1), Vector2(x2, y2)]), col, w)
		return
	var d := Vector2(x2 - x1, y2 - y1)
	var L := d.length()
	if L < 0.001:
		return
	var wq := snappedf(w, 0.05)
	var key := int(wq * 100.0)
	var sm: Variant = _segs.get(key)
	if sm == null:
		# unit-length stroke along +x; stretched to length by the transform
		var r := ring(PackedVector2Array([Vector2.ZERO, Vector2(1, 0)]), wq, false)
		sm = {"mv": r["v"], "mi": r["i"], "ml": [[r["v"].size(), 8, r["n"]]], "cc": {}, "mm": {}, "stroke": true}
		sm["mw"] = _mesh(sm["mv"], sm["mi"], _colors(sm, 0x7fffffff, Color.WHITE, 0.0, 0.0, 0.0, true))
		_segs[key] = sm
	_dm(sm["mw"].get_rid(), xf * Transform2D(d.angle(), Vector2(L, 1.0), 0.0, Vector2(x1, y1)), Color(col.r, col.g, col.b, col.a * alpha))


## Draw a cached flat shape (no outline) at a local offset/rotation/scale,
## tinted by `col` — particles, eyes, sparks: one cheap mesh command each.
func stamp(sp: Dictionary, col: Color, x: float, y: float, ang: float = 0.0, sx: float = 1.0, sy: float = 1.0) -> void:
	if not sp.has("mv"):
		_bake(sp)
	if _rec:
		push()
		tl(x, y)
		rot(ang)
		sc(sx, sy)
		shf(sp, col, false)
		pop()
		return
	var wm: Variant = sp.get("mw0")
	if wm == null:
		wm = _mesh(sp["mv"], sp["mi0"], _colors(sp, 0x7fffffff, Color.WHITE, 0.0, 0.0, 0.0, true))
		sp["mw0"] = wm
	if wm is ArrayMesh:
		_dm(wm.get_rid(), xf * Transform2D(ang, Vector2(sx, sy), 0.0, Vector2(x, y)), Color(col.r, col.g, col.b, col.a * alpha))


static var _segs: Dictionary = {}


static func _unit_disc() -> Dictionary:
	var d: Variant = cache.get(&"_disc")
	if d == null:
		d = flat(unit(24))
		cache[&"_disc"] = d
	return d


## soft radial glow: one cached gradient disc, scaled
func glow(cx: float, cy: float, r: float, col: Color, a: float = 1.0) -> void:
	if r <= 0.0 or a <= 0.0:
		return
	var gm := _glow_geo()
	push()
	tl(cx, cy)
	sc(r, r)
	if _rec:
		var cols := PackedColorArray()
		for c in gm["c"]:
			cols.append(Color(col.r, col.g, col.b, col.a * a * c.a))
		_emit(gm["v"], gm["i"], cols)
	else:
		_dm(gm["m"].get_rid(), xf, Color(col.r, col.g, col.b, col.a * a * alpha))
	pop()


## crescent swing trail
func swoosh(cx: float, cy: float, r: float, a0: float, a1: float, w: float, col: Color) -> void:
	var n := 14
	var out := PackedVector2Array()
	for i in n + 1:
		var t := lerpf(a0, a1, float(i) / n)
		out.append(Vector2(cx + cos(t) * r, cy + sin(t) * r))
	for i in range(n - 1, 0, -1):
		var t := lerpf(a0, a1, float(i) / n)
		var rr := r - w * sin(float(i) / n * PI)
		out.append(Vector2(cx + cos(t) * rr, cy + sin(t) * rr))
	if _rec:
		return
	sync()
	ci.draw_colored_polygon(out, _c(col))


## small square particle (dust, sparks, spores)
func dot(x: float, y: float, s: float, col: Color) -> void:
	if s <= 0.0:
		return
	if _rec:
		_emit(PackedVector2Array([Vector2(x - s, y - s), Vector2(x + s, y - s), Vector2(x + s, y + s), Vector2(x - s, y + s)]), PackedInt32Array([0, 1, 2, 0, 2, 3]), PackedColorArray([col]))
		return
	var q: Variant = cache.get(&"_sq")
	if q == null:
		q = flat(V([-1, -1, 1, -1, 1, 1, -1, 1]))
		cache[&"_sq"] = q
	stamp(q, col, x, y, 0.0, s, s)


# ------------------------------------------------------------------ groups
## Static cluster caching. Usage:
##     if p.rec(key):
##         ...draw calls...
##         p.rec_end()
## On a cache hit rec() draws the stored mesh and returns false (skip the block).
## Only put content in a group that never changes for that key.
func rec(key: StringName) -> bool:
	var g: Variant = groups.get(key)
	if g != null:
		if g is ArrayMesh:
			_dm(g.get_rid(), xf, Color(1.0, 1.0, 1.0, alpha))
		return false
	_rec = true
	_rec_key = key
	_rec_inv = xf.affine_inverse()
	_rv = PackedVector2Array()
	_ri = PackedInt32Array()
	_rc = PackedColorArray()
	return true


func rec_end() -> void:
	_rec = false
	var g: Variant = _mesh(_rv, _ri, _rc)
	groups[_rec_key] = g
	if g is ArrayMesh:
		_dm(g.get_rid(), xf, Color(1.0, 1.0, 1.0, alpha))


static var _gid_counter := 0


## Group helper keyed per style dict: 0 = cached & drawn (skip the block),
## 1 = recording (draw, then call grp_end), 2 = grouping off (just draw).
func grp(s: Dictionary, k: String) -> int:
	if _rec or s.get("nogroup", false):
		return 2
	if not s.has("_k"):
		_gid_counter += 1
		s["_k"] = {}
		s["_gid"] = _gid_counter
	var kk: Dictionary = s["_k"]
	var v: int = s.get("_gv", 0)     # colour variant (styles that recolour at runtime)
	var kv: Variant = k if v == 0 else "%s#%d" % [k, v]
	var key: Variant = kk.get(kv)
	if key == null:
		key = StringName("g%d_%s" % [s["_gid"], kv])
		kk[kv] = key
	return 1 if rec(key) else 0


func grp_end(state: int) -> void:
	if state == 1:
		rec_end()


## send a mesh to the canvas, or into the group being recorded
func _emit(v: PackedVector2Array, idx: PackedInt32Array, cols: PackedColorArray) -> void:
	if not _rec:
		sync()
		RenderingServer.canvas_item_add_triangle_array(_rid, idx, v, _ca(cols))
		return
	var base := _rv.size()
	_rv.append_array((_rec_inv * xf) * v)
	for k in idx:
		_ri.append(base + k)
	if cols.size() == v.size():
		_rc.append_array(cols)
	else:
		_block(_rc, v.size(), cols[0])


# ------------------------------------------------------------------ mesh baking
## extra fill layer baked into a prepared shape (facets etc.), drawn over the shading
static func layer(sp: Dictionary, pts: PackedVector2Array, role: int) -> Dictionary:
	if not sp.has("x"):
		sp["x"] = []
	sp["x"].append([pts, Geometry2D.triangulate_polygon(pts), role, false, 0.0])
	return sp


## extra stroke layer baked into a prepared shape (edges, glints)
static func stroke_layer(sp: Dictionary, pts: PackedVector2Array, w: float, role: int) -> Dictionary:
	if not sp.has("x"):
		sp["x"] = []
	sp["x"].append([pts, PackedInt32Array(), role, true, w])
	return sp


static func _bake(sp: Dictionary) -> void:
	var v := PackedVector2Array()
	var idx := PackedInt32Array()
	var layers := []
	_add(v, idx, layers, sp["p"], sp["pi"], R_DARK)
	var lit: Array = sp["l"]
	for i in lit.size():
		_add(v, idx, layers, lit[i], sp["li"][i], R_BASE)
	var hl: Array = sp["h"]
	for i in hl.size():
		_add(v, idx, layers, hl[i], sp["hi"][i], R_LIGHT)
	for e in sp.get("x", []):
		if e[3]:
			var rr := ring(e[0], e[4], false)
			_add(v, idx, layers, rr["v"], rr["i"], e[2], rr["n"])
		else:
			_add(v, idx, layers, e[0], e[1], e[2])
	sp["mi0"] = idx.duplicate()
	var r := ring(sp["p"], sp.get("ow", 1.0), true)
	_add(v, idx, layers, r["v"], r["i"], R_RING, r["n"])
	sp["mv"] = v
	sp["mi"] = idx
	sp["ml"] = layers
	sp["cc"] = {}
	sp["mm"] = {}


static func _add(v: PackedVector2Array, idx: PackedInt32Array, layers: Array, pts: PackedVector2Array, pi: PackedInt32Array, role: int, ring_n: int = 0) -> void:
	var base := v.size()
	v.append_array(pts)
	for k in pi:
		idx.append(base + k)
	layers.append([pts.size(), role, ring_n])


## Antialiased band along a polyline: 4 rows of n vertices (outer fringe,
## outer edge, inner edge, inner fringe) so colours fill in 4 native blocks.
static func ring(pts: PackedVector2Array, w: float, closed: bool) -> Dictionary:
	var n := pts.size()
	var h := w * 0.5
	var rows := [PackedVector2Array(), PackedVector2Array(), PackedVector2Array(), PackedVector2Array()]
	for i in n:
		var p := pts[i]
		var prev := pts[(i - 1 + n) % n] if closed else pts[maxi(i - 1, 0)]
		var nxt := pts[(i + 1) % n] if closed else pts[mini(i + 1, n - 1)]
		var d1 := (p - prev).normalized()
		var d2 := (nxt - p).normalized()
		if d1 == Vector2.ZERO:
			d1 = d2
		if d2 == Vector2.ZERO:
			d2 = d1
		var n1 := d1.orthogonal()
		var nm := (n1 + d2.orthogonal()).normalized()
		if nm == Vector2.ZERO:
			nm = n1
		var ml := 1.0 / maxf(nm.dot(n1), 0.35)
		rows[0].append(p + nm * (h + FEATHER) * ml)
		rows[1].append(p + nm * h * ml)
		rows[2].append(p - nm * h * ml)
		rows[3].append(p - nm * (h + FEATHER) * ml)
	var v := PackedVector2Array()
	for r in rows:
		v.append_array(r)
	var idx := PackedInt32Array()
	var segs := n if closed else n - 1
	for i in segs:
		var j := (i + 1) % n
		for k in 3:
			var a := k * n + i
			var b := k * n + j
			var c := (k + 1) * n + j
			var d := (k + 1) * n + i
			idx.append_array([a, b, c, a, c, d])
	return {"v": v, "i": idx, "n": n}


func _colors(sp: Dictionary, key: int, base: Color, dkf: float, ltf: float, g: float, flat_: bool) -> PackedColorArray:
	var cc: Dictionary = sp["cc"]
	var hit: Variant = cc.get(key)
	if hit != null:
		return hit
	var rc: Array
	if flat_:
		rc = [base, base, base, base, base, base, base, olc, base]
	else:
		rc = [base.lerp(SHADOW, dkf), base, base.lerp(LIGHT, ltf) if ltf > 0.0 else base, base.lerp(SHADOW, 0.28),
			base.lerp(LIGHT, 0.35), Color(1, 1, 1, 0.9 * g), base, olc, base]
	var cols := PackedColorArray()
	for L in sp["ml"]:
		var c: Color = rc[L[1]]
		if L[2] > 0:
			var nn: int = L[2]
			var clear := Color(c.r, c.g, c.b, 0.0)
			_block(cols, nn, clear)
			_block(cols, nn * 2, c)
			_block(cols, nn, clear)
		else:
			_block(cols, L[0], c)
	if cc.size() > 24:
		cc.clear()
	cc[key] = cols
	return cols


static func _block(cols: PackedColorArray, n: int, c: Color) -> void:
	var t := PackedColorArray()
	t.resize(n)
	t.fill(c)
	cols.append_array(t)


func _ca(cols: PackedColorArray) -> PackedColorArray:
	if alpha >= 0.999:
		return cols
	var out := cols.duplicate()
	for i in out.size():
		out[i].a *= alpha
	return out


## promote repeated dynamic content to a baked mesh (null = draw immediately)
static func _promote(h: int, pts: PackedVector2Array, stroke: bool, w: float) -> Variant:
	var m: Variant = _dyn.get(h)
	if m != null:
		return m
	if not _seen.has(h):
		if _seen.size() > 4096:
			_seen.clear()
		_seen[h] = true
		return null
	if stroke:
		var r := ring(pts, w, false)
		m = {"mv": r["v"], "mi": r["i"], "ml": [[r["v"].size(), 8, r["n"]]], "cc": {}, "mm": {}, "stroke": true}
	else:
		m = flat(pts)
		_bake(m)
	if _dyn.size() > 2048:
		_dyn.clear()
	_dyn[h] = m
	return m


static func _glow_geo() -> Dictionary:
	if cache.has(&"_glow"):
		return cache[&"_glow"]
	var v := PackedVector2Array([Vector2.ZERO])
	for i in 12:
		var t := TAU * i / 12.0
		v.append(Vector2(cos(t), sin(t)) * 0.55)
	for i in 12:
		var t := TAU * i / 12.0
		v.append(Vector2(cos(t), sin(t)))
	var idx := PackedInt32Array()
	for i in 12:
		var j := (i + 1) % 12
		idx.append_array([0, 1 + i, 1 + j])
		idx.append_array([1 + i, 13 + i, 13 + j, 1 + i, 13 + j, 1 + j])
	var c := PackedColorArray([Color(1, 1, 1, 0.42)])
	for i in 12:
		c.append(Color(1, 1, 1, 0.18))
	for i in 12:
		c.append(Color(1, 1, 1, 0.0))
	var g := {"v": v, "i": idx, "c": c, "m": _mesh(v, idx, c)}
	cache[&"_glow"] = g
	return g


# ------------------------------------------------------------------ cache
static func has(key: StringName) -> bool:
	return cache.has(key)


static func put(key: StringName, v: Variant) -> Variant:
	cache[key] = v
	return v


static func get_(key: StringName) -> Variant:
	return cache[key]


# ------------------------------------------------------------------ geometry (static)
## flat [x0,y0, x1,y1 ...] -> PackedVector2Array
static func V(a: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(a.size() / 2)
	for i in out.size():
		out[i] = Vector2(a[i * 2], a[i * 2 + 1])
	return out


static func unit(n: int) -> PackedVector2Array:
	if _unit.has(n):
		return _unit[n]
	var out := PackedVector2Array()
	for i in n:
		var t := TAU * i / n
		out.append(Vector2(cos(t), sin(t)))
	_unit[n] = out
	return out


static func ellP(cx: float, cy: float, rx: float, ry: float, rot: float = 0.0, n: int = 28) -> PackedVector2Array:
	return Transform2D(rot, Vector2(rx, ry), 0.0, Vector2(cx, cy)) * unit(n)


static func arcP(cx: float, cy: float, rx: float, ry: float, a0: float, a1: float, n: int = 12) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n + 1:
		var t := lerpf(a0, a1, float(i) / n)
		out.append(Vector2(cx + cos(t) * rx, cy + sin(t) * ry))
	return out


static func capP(x1: float, y1: float, x2: float, y2: float, r1: float, r2: float, n: int = 7) -> PackedVector2Array:
	var ang := atan2(y2 - y1, x2 - x1)
	var out := PackedVector2Array()
	for i in n + 1:
		var t := ang + PI * 0.5 + PI * i / n
		out.append(Vector2(x1 + cos(t) * r1, y1 + sin(t) * r1))
	for i in n + 1:
		var t := ang - PI * 0.5 + PI * i / n
		out.append(Vector2(x2 + cos(t) * r2, y2 + sin(t) * r2))
	return out


static func rrP(x: float, y: float, w: float, h: float, r: float) -> PackedVector2Array:
	r = minf(r, minf(w * 0.5, h * 0.5))
	var cxs := [x + w - r, x + w - r, x + r, x + r]
	var cys := [y + r, y + h - r, y + h - r, y + r]
	var st := [-PI * 0.5, 0.0, PI * 0.5, PI]
	var out := PackedVector2Array()
	for k in 4:
		for i in 5:
			var t: float = st[k] + PI * 0.5 * i / 4.0
			out.append(Vector2(cxs[k] + cos(t) * r, cys[k] + sin(t) * r))
	return out


## Chaikin smoothing, closed polygon
static func smooth(pts: PackedVector2Array, it: int = 2) -> PackedVector2Array:
	var p := pts
	for k in it:
		var q := PackedVector2Array()
		var n := p.size()
		for i in n:
			var a := p[i]
			var b := p[(i + 1) % n]
			q.append(a * 0.75 + b * 0.25)
			q.append(a * 0.25 + b * 0.75)
		p = q
	return p


## Chaikin smoothing, open polyline (keeps the end points)
static func smoothO(pts: PackedVector2Array, it: int = 2) -> PackedVector2Array:
	var p := pts
	for k in it:
		var q := PackedVector2Array()
		q.append(p[0])
		for i in p.size() - 1:
			var a := p[i]
			var b := p[i + 1]
			q.append(a * 0.75 + b * 0.25)
			q.append(a * 0.25 + b * 0.75)
		q.append(p[p.size() - 1])
		p = q
	return p


static func S(a: Array, it: int = 2) -> PackedVector2Array:
	return smooth(V(a), it)


static func SO(a: Array, it: int = 2) -> PackedVector2Array:
	return smoothO(V(a), it)


## bumpy ellipse (rocks, moss, smoke, wool)
static func lumpP(cx: float, cy: float, rx: float, ry: float, n: int, amp: float, seed: float, rot: float = 0.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	var c := cos(rot)
	var s := sin(rot)
	for i in n:
		var t := TAU * i / n
		var k := 1.0 + amp * (hr(seed + i * 3.1) * 2.0 - 1.0)
		var x := cos(t) * rx * k
		var y := sin(t) * ry * k
		out.append(Vector2(cx + x * c - y * s, cy + x * s + y * c))
	return smooth(out, 2)


## scalloped ellipse (wool, clouds)
static func scallopP(cx: float, cy: float, rx: float, ry: float, n: int, depth: float, seed: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var m := n * 6
	for i in m:
		var t := TAU * i / m
		var bump := absf(sin(t * n * 0.5 + seed))
		var k := 1.0 - depth + depth * bump
		out.append(Vector2(cx + cos(t) * rx * k, cy + sin(t) * ry * k))
	return out


static func starP(cx: float, cy: float, r1: float, r2: float, n: int, rot: float = 0.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n * 2:
		var t := rot + TAU * i / (n * 2)
		var r := r1 if i % 2 == 0 else r2
		out.append(Vector2(cx + cos(t) * r, cy + sin(t) * r))
	return out


static func tf(pts: PackedVector2Array, x: float, y: float, rot: float = 0.0, sx: float = 1.0, sy: float = 1.0) -> PackedVector2Array:
	return Transform2D(rot, Vector2(sx, sy), 0.0, Vector2(x, y)) * pts


static func bounds(pts: PackedVector2Array) -> Rect2:
	var r := Rect2(pts[0], Vector2.ZERO)
	for v in pts:
		r = r.expand(v)
	return r


## Pre-shade a polygon once: lit ellipse toward the top-left + small highlight.
##   o = lit-ellipse offset fraction, r = lit-ellipse radius fraction
static func prep(pts: PackedVector2Array, o: float = 0.1, r: float = 0.44, ow: float = 1.0) -> Dictionary:
	var b := bounds(pts)
	var w := b.size.x
	var h := b.size.y
	var c := b.get_center()
	var lit := Geometry2D.intersect_polygons(pts, ellP(c.x - w * o, c.y - h * o * 1.25, w * r, h * r, 0.0, 20))
	var hl := Geometry2D.intersect_polygons(pts, ellP(c.x - w * (o + 0.16), c.y - h * (o + 0.2), w * r * 0.42, h * r * 0.34, 0.0, 16))
	var cl := pts.duplicate()
	cl.append(pts[0])
	var li := []
	for q in lit:
		li.append(Geometry2D.triangulate_polygon(q))
	var hi := []
	for q in hl:
		hi.append(Geometry2D.triangulate_polygon(q))
	return {"p": pts, "pi": Geometry2D.triangulate_polygon(pts), "l": lit, "li": li, "h": hl, "hi": hi, "c": cl, "ow": ow}


## boxy parts: bigger lit area so corners don't fall into shadow
static func prepb(pts: PackedVector2Array) -> Dictionary:
	return prep(pts, 0.16, 0.6)


## an unshaded prepared shape (for shf)
static func flat(pts: PackedVector2Array, ow: float = 1.0) -> Dictionary:
	var cl := pts.duplicate()
	cl.append(pts[0])
	return {"p": pts, "pi": Geometry2D.triangulate_polygon(pts), "l": [], "li": [], "h": [], "hi": [], "c": cl, "ow": ow}


# ------------------------------------------------------------------ math (static)
static func hr(i: float) -> float:
	var s := sin(i * 127.1 + 311.7) * 43758.5453
	return s - floorf(s)


static func sat(x: float) -> float:
	return clampf(x, 0.0, 1.0)


static func eout(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	return 1.0 - (1.0 - t) * (1.0 - t)


static func ein(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	return t * t


static func eio(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	return 2.0 * t * t if t < 0.5 else 1.0 - 2.0 * (1.0 - t) * (1.0 - t)


static func tri(k: float) -> float:
	k = clampf(k, 0.0, 1.0)
	return k * 2.0 if k < 0.5 else (1.0 - k) * 2.0


static func pulse(t: float, f: float) -> float:
	return 0.5 + 0.5 * sin(t * f)


## two-bone IK: the joint between a and b. bend = +1/-1 picks the side.
static func ik(a: Vector2, b: Vector2, l1: float, l2: float, bend: float) -> Vector2:
	var d := b - a
	var dist := d.length()
	var maxd := (l1 + l2) * 0.999
	if dist > maxd:
		d *= maxd / dist
		dist = maxd
	dist = maxf(dist, 0.001)
	var ang := d.angle()
	var cosb := clampf((l1 * l1 + dist * dist - l2 * l2) / (2.0 * l1 * dist), -1.0, 1.0)
	var bb := acos(cosb) * bend
	return a + Vector2(cos(ang - bb), sin(ang - bb)) * l1


static func reach(a: Vector2, t: Vector2, maxl: float) -> Vector2:
	var d := t - a
	if d.length() <= maxl:
		return t
	return a + d.normalized() * maxl
