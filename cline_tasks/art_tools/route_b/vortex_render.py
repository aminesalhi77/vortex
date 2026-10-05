"""vortex_render — Route B: render a rigged 3D body / garment into Vortex index-map strips.

15_character_creation.md §7.4 Route B ("3D-to-pixel"), §2.2 (index maps), §6.2
(anchors). One Blender scene per body (race x gender, with build shape keys) or
per garment; this script renders ONE layer of ONE fit per call into exactly the
files Route C writes, so the game, charsmith verify and the probes don't change.

    # inside Blender
    blender -b human_male.blend -P vortex_render.py -- --project ../../.. --layer lower --fit male_average --race human
    # or with the bpy module (pip install bpy)
    python3 vortex_render.py --blend human_male.blend --project ../../.. --layer lower --fit male_average --race human
    python3 vortex_render.py --selftest            # builds the test mannequin, renders it, checks the output

Per call:
  --layer  lower | upper | arm_front | arm_back      (body)  -> body/<race>_<fit>_<layer>.png
           top | sleeve_front | sleeve_back | bottom | footwear (garments: --item <id>)
                                                               -> top/<id>_<fit>.png, top/<id>_<fit>_sleeve_front.png ...
  --fit    male_average ... female_fat   (applies shape keys skinny / muscular / fat, see --build-keys)
  --anims  all (default) or a comma list; frames go to the strip slots of data/character_rig.json
  --anchors  also write the fit's anchors (body lower/upper only) into data/character_rig_anchors.json

How a pixel is made (the same resolve as Route C's cs_raster, so both routes look alike):
  1. two Cycles renders at 4x (192x288 per frame, 1 sample, box filter 0.01, film transparent):
     a. ID pass:     emission = (palette slot, object part id, vortex_dark) per material
     b. normal pass: emission = world normal * 0.5 + 0.5
  2. light = 0.10 + 0.98 * clip((N.L + 0.30) / 1.30), L = (0.38, -0.72, 0.58) in screen space
  3. cs_raster.Raster.resolve(): majority slot per pixel (coverage >= 0.45), shade = light quantized
     into the slot's shade count (character_palettes.json), one-step shadow where a part meets a part
     behind it, 1 px outline (slot 0 shade 0)
  4. strip: 48x72 frames on a 50x74 stride, frame k at x = k*50+1, y = 1; R = slot*8 + shade, A = 255

Scene conventions (ROUTE_B.md has the full list):
  * the character faces +X, feet on the ground at the world origin; 1 px = --mpp metres (1.8/67)
  * collections named after the layers (lower, upper, arm_front, arm_back; garments: top, sleeve_front,
    sleeve_back, bottom, footwear); only the rendered layer's collection is visible. The head is NOT
    rendered: heads, ears, faces and hair are the hand-drawn head-space images placed at anchor_head
  * every material has the custom property vortex_slot: a slot id from character_palettes.json
    ("skin", "cloth_main", "leather", ...) or its index; optional vortex_dark (-1 = one shade darker,
    back limbs) and vortex_shade (a fixed shade: outline / white details)
  * one armature; its actions are named after the animations (idle, walk, ... swim); the action's
    frame range is the cycle (loops) or the motion (one-shots)
  * anchors = HEADS of the bones anchor_hip, anchor_neck, anchor_head, anchor_hand_front,
    anchor_hand_back, anchor_back (the Route C marker colours, as bones)
"""
import argparse
import json
import math
import os
import struct
import sys
import tempfile
import zlib

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ART = os.path.dirname(HERE)
sys.path.insert(0, ART)

FW, FH, SW, SH = 48, 72, 50, 74
SS = 4
LIGHT = np.array([0.38, -0.72, 0.58]) / np.linalg.norm([0.38, -0.72, 0.58])
ANCHOR_BONES = ["hip", "neck", "head", "hand_front", "hand_back", "back"]
BODY_LAYERS = ["lower", "upper", "arm_front", "arm_back"]
GARMENT_LAYERS = ["top", "sleeve_front", "sleeve_back", "bottom", "footwear"]
LOWER_KINDS = {"lower", "bottom", "footwear"}


def argv():
    a = sys.argv
    return a[a.index("--") + 1:] if "--" in a else a[1:]


# ------------------------------------------------------------ small PNG writer (no PIL inside Blender)
def write_png(path, rgba):
    h, w, _ = rgba.shape
    raw = b"".join(b"\x00" + rgba[y].astype(np.uint8).tobytes() for y in range(h))

    def chunk(t, d):
        c = struct.pack(">I", len(d)) + t + d
        return c + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)

    os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))
                + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def read_png_rgba(path):
    """Tiny PNG reader for our own 8-bit RGBA, non-interlaced files (selftest)."""
    data = open(path, "rb").read()
    pos, idat, w, h = 8, b"", 0, 0
    while pos < len(data):
        n = struct.unpack(">I", data[pos:pos + 4])[0]
        t = data[pos + 4:pos + 8]
        d = data[pos + 8:pos + 8 + n]
        if t == b"IHDR":
            w, h = struct.unpack(">II", d[:8])
        elif t == b"IDAT":
            idat += d
        pos += 12 + n
    raw = zlib.decompress(idat)
    out = np.zeros((h, w, 4), np.uint8)
    stride = w * 4
    prev = np.zeros(stride, np.int32)
    for y in range(h):
        ft = raw[y * (stride + 1)]
        line = np.frombuffer(raw[y * (stride + 1) + 1:(y + 1) * (stride + 1)], np.uint8).astype(np.int32)
        if ft == 0:
            cur = line
        elif ft == 2:
            cur = (line + prev) & 255
        else:
            raise ValueError("unsupported PNG filter %d (only our own files)" % ft)
        out[y] = cur.reshape(w, 4)
        prev = cur
    return out


# ------------------------------------------------------------ project data
class Project:
    def __init__(self, root):
        self.root = root
        self.rig = json.load(open(os.path.join(root, "data", "character_rig.json"), encoding="utf-8"))
        pal = json.load(open(os.path.join(root, "data", "character_palettes.json"), encoding="utf-8"))
        self.slot_ids = {s["id"]: int(s["index"]) for s in pal["slots"]}
        self.shades = {int(s["index"]): int(s["shades"]) for s in pal["slots"]}
        self.anims = {a["name"]: a for a in self.rig["anims"]}

    def slot_of(self, v):
        if isinstance(v, (int, float)):
            return int(v)
        if str(v).isdigit():
            return int(v)
        if v not in self.slot_ids:
            raise SystemExit("vortex_render: unknown vortex_slot %r (character_palettes.json slots: %s)"
                             % (v, ", ".join(self.slot_ids)))
        return self.slot_ids[v]

    def strip_len(self, kind):
        t = self.rig["totals"]
        return int(t["lower"] if kind in LOWER_KINDS else t["upper"])

    def frames_for(self, kind, anims):
        """[(anim, i, strip_index)] for this layer kind."""
        out = []
        lower = kind in LOWER_KINDS
        for name in anims:
            a = self.anims[name]
            key = "start_lower" if lower else "start_upper"
            if lower and "lower" not in a["strips"]:
                continue
            if a.get(key) is None:
                continue
            for i in range(int(a["frames"])):
                out.append((name, i, int(a[key]) + i))
        return out


# ------------------------------------------------------------ Blender side
class Renderer:
    def __init__(self, proj, mpp, ss=SS):
        import bpy
        self.bpy = bpy
        self.proj = proj
        self.mpp = mpp
        self.ss = ss
        self.tmp = tempfile.mkdtemp(prefix="vortex_rb_")
        sc = bpy.context.scene
        self.scene = sc
        sc.render.engine = "CYCLES"
        sc.cycles.samples = 1
        sc.cycles.use_denoising = False
        sc.cycles.pixel_filter_type = "BOX"
        sc.cycles.filter_width = 0.01
        sc.cycles.max_bounces = 0
        sc.render.film_transparent = True
        sc.render.resolution_x = FW * ss
        sc.render.resolution_y = FH * ss
        sc.render.resolution_percentage = 100
        sc.view_settings.view_transform = "Standard"
        sc.render.image_settings.file_format = "OPEN_EXR"
        sc.render.image_settings.color_depth = "32"
        cam = bpy.data.cameras.new("VortexCam")
        cam.type = "ORTHO"
        cam.ortho_scale = FH * mpp
        co = bpy.data.objects.new("VortexCam", cam)
        sc.collection.objects.link(co)
        origin = proj.rig.get("origin", [24, 72])
        # pixel (24, 72) = the feet: the camera centre sits (24 - 24, 72 - 36) px away
        co.location = ((FW / 2 - origin[0]) * mpp, -50.0, (origin[1] - FH / 2) * mpp)
        co.rotation_euler = (math.pi / 2, 0.0, 0.0)
        cam.clip_end = 200.0
        sc.camera = co
        self.cam = co
        self.rig = next((o for o in sc.objects if o.type == "ARMATURE"), None)
        if self.rig is None:
            raise SystemExit("vortex_render: no armature in the scene")
        self._id_mats = {}
        self._n_mats = {}
        self._orig = {}

    # ---- materials
    def _emission(self, name, rgb=None, normal=False):
        bpy = self.bpy
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        nt = m.node_tree
        nt.nodes.clear()
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        em = nt.nodes.new("ShaderNodeEmission")
        em.inputs["Strength"].default_value = 1.0
        if normal:
            geo = nt.nodes.new("ShaderNodeNewGeometry")
            vm = nt.nodes.new("ShaderNodeVectorMath")
            vm.operation = "MULTIPLY_ADD"
            vm.inputs[1].default_value = (0.5, 0.5, 0.5)
            vm.inputs[2].default_value = (0.5, 0.5, 0.5)
            nt.links.new(geo.outputs["Normal"], vm.inputs[0])
            nt.links.new(vm.outputs[0], em.inputs["Color"])
        else:
            em.inputs["Color"].default_value = (rgb[0], rgb[1], rgb[2], 1.0)
        nt.links.new(em.outputs[0], out.inputs["Surface"])
        return m

    def _layer_objects(self, layer):
        col = self.bpy.data.collections.get(layer)
        if col is None:
            raise SystemExit("vortex_render: no collection named %r in the scene" % layer)
        return [o for o in col.all_objects if o.type == "MESH"]

    def _prepare(self, layer):
        mine = set(self._layer_objects(layer))
        for o in self.scene.objects:
            if o.type == "MESH":
                o.hide_render = o not in mine
        self.objs = sorted(mine, key=lambda o: o.name)
        for o in self.objs:
            self._orig[o.name] = [s.material for s in o.material_slots]

    def _assign(self, mode):
        for part, o in enumerate(self.objs):
            for i, slot in enumerate(o.material_slots):
                src = self._orig[o.name][i]
                if mode == "normal":
                    m = self._n_mats.get("n") or self._emission("vortex_normal", normal=True)
                    self._n_mats["n"] = m
                else:
                    key = (src.name if src else "", part)
                    if key not in self._id_mats:
                        if src is None or "vortex_slot" not in src:
                            raise SystemExit("vortex_render: material %r on %r has no vortex_slot"
                                             % (src.name if src else None, o.name))
                        sl = self.proj.slot_of(src["vortex_slot"])
                        dark = float(src.get("vortex_dark", 0))
                        fixed = float(src.get("vortex_shade", -1))
                        # R = slot, G = part, B = dark + 8 * (fixed + 1): small exact integers in float EXR
                        self._id_mats[key] = self._emission("vortex_id_%d_%d" % (sl, part),
                                                            (float(sl), float(part), dark + 8.0 * (fixed + 1.0) + 4.0))
                    m = self._id_mats[key]
                slot.link = "OBJECT"
                slot.material = m

    def _restore(self):
        for o in self.objs:
            for i, slot in enumerate(o.material_slots):
                slot.link = "OBJECT"
                slot.material = self._orig[o.name][i]
                slot.link = "DATA"

    def _shot(self, tag):
        bpy = self.bpy
        path = os.path.join(self.tmp, tag + ".exr")
        self.scene.render.filepath = path
        bpy.ops.render.render(write_still=True)
        img = bpy.data.images.load(path, check_existing=False)
        w, h = img.size
        a = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)[::-1]
        bpy.data.images.remove(img)
        return a

    # ---- pose
    def set_pose(self, anim, i, n, loop):
        act = self.bpy.data.actions.get(anim)
        if act is None:
            return False
        self.rig.animation_data_create()
        self.rig.animation_data.action = act
        f0, f1 = act.frame_range
        if loop:
            f = f0 + (f1 - f0) * i / max(n, 1)
        else:
            f = f0 + (f1 - f0) * i / max(n - 1, 1)
        self.scene.frame_set(int(math.floor(f)), subframe=f - math.floor(f))
        return True

    def anchors_now(self):
        out = {}
        for name in ANCHOR_BONES:
            pb = self.rig.pose.bones.get("anchor_" + name)
            if pb is None:
                continue
            w = self.rig.matrix_world @ pb.head
            out[name] = self.world_to_px(w)
        return out

    def world_to_px(self, w):
        origin = self.proj.rig.get("origin", [24, 72])
        x = origin[0] + w[0] / self.mpp
        y = origin[1] - w[2] / self.mpp
        return [int(round(x - 0.5)), int(round(y - 0.5))]

    # ---- one frame
    def frame(self, layer):
        import cs_raster
        self._assign("id")
        ida = self._shot("id")
        self._assign("normal")
        na = self._shot("n")
        self._restore()
        filled = ida[..., 3] > 0.5
        r = cs_raster.Raster(FW, FH, ss=self.ss)
        slot = np.where(filled, np.round(ida[..., 0]), -1).astype(np.int16)
        part = np.where(filled, np.round(ida[..., 1]), -1).astype(np.int32)
        b = np.round(ida[..., 2] - 4.0)
        fixed = np.where(filled, np.floor((b + 4.0) / 8.0) - 1.0, -1).astype(np.int16)
        dark = np.where(filled, b - 8.0 * (fixed + 1.0), 0).astype(np.int8)
        n = na[..., :3] * 2.0 - 1.0
        # world (X right, Y away from the camera, Z up) -> screen (x right, y down, z to the viewer)
        nx, ny, nz = n[..., 0], -n[..., 2], -n[..., 1]
        d = nx * LIGHT[0] + ny * LIGHT[1] + nz * LIGHT[2]
        light = 0.10 + 0.98 * np.clip((d + 0.30) / 1.30, 0, 1)
        r.slot[:] = slot
        r.part[:] = part
        r.light[:] = np.where(filled, light, 0).astype(np.float32)
        r.dark[:] = dark
        r.fixed[:] = fixed
        s, sh, _ = r.resolve(outline=True, inner_edges=True)
        return cs_raster.to_index(s, sh)


def build_keys(fit, keys_arg, gender_key="female"):
    """'female_muscular' -> {muscular: 1, skinny: 0, fat: 0, female: 1}; average = build keys 0.
    Bodies are one blend per race x gender (the gender key is simply absent there);
    garments are one blend with a 'female' shape key (§7.4: same gender + build keys)."""
    gender, build = (fit.split("_", 1) + ["average"])[:2]
    v = {k: (1.0 if k == build else 0.0) for k in keys_arg.split(",") if k}
    if gender_key:
        v[gender_key] = 1.0 if gender == "female" else 0.0
    return v


def apply_shape_keys(bpy, values):
    for o in bpy.context.scene.objects:
        sk = getattr(o.data, "shape_keys", None) if o.type == "MESH" else None
        if sk is None:
            continue
        for kb in sk.key_blocks:
            if kb.name in values:
                kb.value = values[kb.name]


def out_path(project, layer, fit, race, item):
    base = os.path.join(project, "assets", "sprites", "character")
    if layer in BODY_LAYERS:
        return os.path.join(base, "body", "%s_%s_%s.png" % (race, fit, layer))
    if layer == "top":
        return os.path.join(base, "top", "%s_%s.png" % (item, fit))
    if layer in ("sleeve_front", "sleeve_back"):
        return os.path.join(base, "top", "%s_%s_%s.png" % (item, fit, layer))
    if layer == "bottom":
        return os.path.join(base, "bottom", "%s_%s.png" % (item, fit))
    return os.path.join(base, "feet", "%s_%s.png" % (item, fit))


def render_layer(a):
    import bpy
    if a.blend:
        bpy.ops.wm.open_mainfile(filepath=a.blend)
    proj = Project(a.project)
    apply_shape_keys(bpy, build_keys(a.fit, a.build_keys, a.gender_key))
    rd = Renderer(proj, a.mpp)
    rd._prepare(a.layer)
    kind = a.layer
    names = list(proj.anims) if a.anims == "all" else a.anims.split(",")
    frames = proj.frames_for(kind, names)
    n_total = proj.strip_len(kind)
    strip = np.zeros((SH, n_total * SW, 4), np.uint8)
    anchors = [None] * n_total
    missing = set()
    for anim, i, k in frames:
        info = proj.anims[anim]
        if not rd.set_pose(anim, i, int(info["frames"]), bool(info.get("loop", False))):
            missing.add(anim)
            continue
        img = rd.frame(a.layer)
        strip[1:1 + FH, k * SW + 1:k * SW + 1 + FW] = img
        anchors[k] = rd.anchors_now()
    path = out_path(a.project, a.layer, a.fit, a.race, a.item)
    write_png(path, strip)
    print("vortex_render: %s (%d frames%s)" % (path, len(frames) - sum(1 for f in frames if f[0] in missing),
                                              ", no action for: " + ", ".join(sorted(missing)) if missing else ""))
    if a.anchors and a.layer in ("lower", "upper"):
        merge_anchors(a.project, a.fit, a.layer, anchors)
    return path, anchors


def merge_anchors(project, fit, kind, frames):
    p = os.path.join(project, "data", "character_rig_anchors.json")
    d = json.load(open(p, encoding="utf-8"))
    cur = d["fits"][fit][kind]
    for k, an in enumerate(frames):
        if an is None:
            continue
        rec = dict(cur[k])
        for name, xy in an.items():
            if kind == "lower" and name != "hip":
                continue
            rec[name] = xy
        cur[k] = rec
    d["source"] = "Route B render (vortex_render.py) + charsmith skeleton for frames without an action"
    with open(p, "w", encoding="utf-8") as f:
        json.dump(d, f, indent=1)
    print("vortex_render: anchors merged into", p)


# ------------------------------------------------------------ selftest
def selftest(a):
    import bpy
    sys.path.insert(0, HERE)
    import make_test_scene
    tmp = tempfile.mkdtemp(prefix="vortex_rb_test_")
    proj_src = a.project
    proj = os.path.join(tmp, "project")
    os.makedirs(os.path.join(proj, "data"))
    for f in ("character_rig.json", "character_palettes.json", "character_rig_anchors.json"):
        with open(os.path.join(proj_src, "data", f), encoding="utf-8") as src:
            open(os.path.join(proj, "data", f), "w", encoding="utf-8").write(src.read())
    make_test_scene.build()
    blend = os.path.join(tmp, "mannequin.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend)
    ok = True
    results = []
    for layer in ("lower", "upper", "arm_front"):
        ns = argparse.Namespace(blend=blend, project=proj, layer=layer, fit="male_average", race="human",
                                item="", anims="idle,walk", build_keys="skinny,muscular,fat", gender_key="female", mpp=1.8 / 67.0,
                                anchors=(layer != "arm_front"))
        path, anchors = render_layer(ns)
        img = read_png_rgba(path)
        p = Project(proj)
        n = p.strip_len(layer)
        size_ok = img.shape[:2] == (SH, n * SW)
        gut = np.zeros(img.shape[:2], bool)
        for k in range(n):
            gut[:, k * SW] = True
            gut[:, k * SW + SW - 1] = True
        gut[0, :] = True
        gut[SH - 1, :] = True
        gutter_ok = not img[gut][:, 3].any()
        filled = img[..., 3] > 0
        slots = (img[..., 0][filled] // 8).astype(int)
        shades = (img[..., 0][filled] % 8).astype(int)
        valid = all(sh < max(p.shades.get(int(s), 1), 1) for s, sh in zip(slots[::7], shades[::7]))
        idle_px = int(filled[1:1 + FH, 1:1 + FW].sum())
        outline = int(((img[..., 0] == 0) & filled).sum())
        results.append((layer, size_ok, gutter_ok, valid, idle_px, outline))
        ok &= size_ok and gutter_ok and valid and idle_px > 30 and outline > 10
    an = json.load(open(os.path.join(proj, "data", "character_rig_anchors.json")))
    hip0 = an["fits"]["male_average"]["lower"][0]["hip"]
    head0 = an["fits"]["male_average"]["upper"][0]["head"]
    walk_lower = an["fits"]["male_average"]["lower"][4:12]
    anchors_ok = abs(hip0[0] - 24) <= 1 and abs(hip0[1] - 42) <= 2 and 10 <= head0[1] <= 24
    ok &= anchors_ok
    for r in results:
        print("  %-10s strip size %s, clean gutters %s, valid slot/shade %s, frame-0 pixels %d, outline px %d" % r)
    print("  anchors: hip %s (Route C 24,42), head %s, walk hips %s -> %s" % (hip0, head0, [w["hip"] for w in walk_lower][:3],
                                                                          "ok" if anchors_ok else "BAD"))
    print("vortex_render selftest:", "OK" if ok else "FAILED", "(files in %s)" % tmp)
    return 0 if ok else 1


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--blend", default="")
    ap.add_argument("--project", default=os.path.join(ART, "..", ".."))
    ap.add_argument("--layer", default="lower", choices=BODY_LAYERS + GARMENT_LAYERS)
    ap.add_argument("--fit", default="male_average")
    ap.add_argument("--race", default="human")
    ap.add_argument("--item", default="", help="garment id for top/sleeve/bottom/footwear layers")
    ap.add_argument("--anims", default="all")
    ap.add_argument("--build-keys", dest="build_keys", default="skinny,muscular,fat")
    ap.add_argument("--gender-key", dest="gender_key", default="female")
    ap.add_argument("--mpp", type=float, default=1.8 / 67.0, help="metres per pixel")
    ap.add_argument("--anchors", action="store_true")
    ap.add_argument("--selftest", action="store_true")
    a = ap.parse_args(argv())
    if a.selftest:
        sys.exit(selftest(a))
    if a.layer in GARMENT_LAYERS and not a.item:
        ap.error("--item is required for garment layers")
    render_layer(a)


if __name__ == "__main__":
    main()
