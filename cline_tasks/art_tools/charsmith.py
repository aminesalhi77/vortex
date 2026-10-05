#!/usr/bin/env python3
"""charsmith — the character art pipeline for Vortex (task 15b).

15_character_creation.md §2.2 / §6.2 / §7.4. One tool for both art routes:

  Route C (ships first): procedural placeholders for EVERY id.
      python3 charsmith.py build --project ../..          (about 6 min on 2 cores)

  Route A/B (final art): authoring PNGs painted with a race key palette
  (Pixelorama, or the Blender render script) -> index maps.
      python3 charsmith.py import  art.png --race hollin --out body/hollin_female_average_lower.png
      python3 charsmith.py anchors markers.png --kind lower    -> anchors JSON on stdout
      python3 charsmith.py keypal  --project ../..             -> assets/reference/character/key_palette_<race>.png/.json

  Checks and sheets:
      python3 charsmith.py verify  --project ../..   strip sizes, clean gutters, anchors shared +-1 px per fit
      python3 charsmith.py height  strip.png -4 out.png       a short/tall variant by the thigh-shin band
      python3 charsmith.py contact --project ../..   .test_logs/contact_sheet_py.png
      python3 charsmith.py golden  --project ../..   tests/golden/rig_golden.json (rig_probe compares)
      python3 charsmith.py selftest                  importer + anchors + height round trips

Index map format: R = slot*8 + shade, G = B = 0, A = 255; transparent = A 0.
Frame strips: 48x72 frames on a 50x74 stride (1 px clean gutter), frame k at x = k*50+1, y = 1.
Requirements: python3 with numpy and pillow.
"""
import argparse
import hashlib
import json
import math
import os
import sys
import time
from multiprocessing import Pool

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import cs_pose                                        # noqa: E402
from cs_pose import ANIMS, FALLBACK                   # noqa: E402
from cs_body import RACES, GENDERS, BUILDS, body_layers, apply_patterns   # noqa: E402
from cs_raster import to_index, from_index           # noqa: E402
import cs_head                                        # noqa: E402
import cs_clothes                                     # noqa: E402
import cs_armor                                       # noqa: E402
from cs_compose import BAND, band_rows, apply_band, Look, compose, colorize, ORDER, LAYER_KIND, MARGIN   # noqa: E402
from cs_provider import FileProvider, skeleton_anchors   # noqa: E402

FW, FH, SW, SH = 48, 72, 50, 74
MARKERS = {"head": (255, 0, 255), "neck": (0, 255, 255), "hip": (255, 255, 0), "hand_front": (255, 0, 0),
           "hand_back": (0, 255, 0), "back": (0, 0, 255)}
FITS = ["%s_%s" % (g, b) for g in GENDERS for b in BUILDS]
OUT_SUB = os.path.join("assets", "sprites", "character")


def fail(msg):
    print("charsmith: ERROR: " + msg, file=sys.stderr)
    sys.exit(2)


# ------------------------------------------------------------------ strips
def frame_list(kind):
    return cs_pose.all_frames(kind)


def new_strip(n):
    return np.zeros((SH, SW * n, 4), dtype=np.uint8)


def put_frame(strip, k, frame):
    strip[1:1 + FH, k * SW + 1:k * SW + 1 + FW] = frame


def get_frame(strip, k):
    return strip[1:1 + FH, k * SW + 1:k * SW + 1 + FW]


def save(img, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    Image.fromarray(img, "RGBA").save(path, optimize=True)


def load(path):
    return np.array(Image.open(path).convert("RGBA"))


def _resolve_body(r, race):
    slot, shade, _ = r.resolve(no_outline=getattr(r, "no_outline", None))
    apply_patterns(slot, shade, (r.out_lu, r.out_lv, r.out_seed), race)
    return to_index(slot, shade)


# ------------------------------------------------------------------ jobs (one strip family each)
def job_body(args):
    race, gender, build, out = args
    up = frame_list("upper")
    lower_names = {a[0] for a in cs_pose.lower_anims()}
    strips = {"upper": new_strip(len(up)), "arm_front": new_strip(len(up)), "arm_back": new_strip(len(up)),
              "lower": new_strip(56)}
    kl = 0
    for k, (anim, i, p) in enumerate(up):
        sk = cs_pose.solve(p)
        L = body_layers(sk, race, gender, build)
        for part in ("upper", "arm_front", "arm_back"):
            put_frame(strips[part], k, _resolve_body(L[part], race))
        if anim in lower_names:
            put_frame(strips["lower"], kl, _resolve_body(L["lower"], race))
            kl += 1
    base = os.path.join(out, "body", "%s_%s_%s" % (race, gender, build))
    for part, s in strips.items():
        save(s, base + "_" + part + ".png")
    return "body %s %s %s" % (race, gender, build)


def job_top(args):
    kind, gender, build, out = args
    up = frame_list("upper")
    parts = {"": new_strip(len(up)), "_sleeve_front": new_strip(len(up)), "_sleeve_back": new_strip(len(up))}
    for k, (anim, i, p) in enumerate(up):
        T = cs_clothes.top(kind, gender, build, cs_pose.solve(p))
        put_frame(parts[""], k, T["top"])
        if T["sleeve_front"] is not None:
            put_frame(parts["_sleeve_front"], k, T["sleeve_front"])
            put_frame(parts["_sleeve_back"], k, T["sleeve_back"])
    base = os.path.join(out, "top", "%s_%s_%s" % (kind, gender, build))
    for suf, s in parts.items():
        if suf and cs_clothes.SLEEVES[kind] is None:
            continue
        save(s, base + suf + ".png")
    return "top %s %s %s" % (kind, gender, build)


def job_lower(args):
    group, kind, gender, build, out = args
    lo = frame_list("lower")
    s = new_strip(len(lo))
    for k, (anim, i, p) in enumerate(lo):
        sk = cs_pose.solve(p)
        f = cs_clothes.bottom(kind, gender, build, sk) if group == "bottom" else cs_clothes.footwear(kind, gender, build, sk)
        if f is not None:
            put_frame(s, k, f)
    save(s, os.path.join(out, group, "%s_%s_%s.png" % (kind, gender, build)))
    return "%s %s %s %s" % (group, kind, gender, build)


def job_armor(args):
    style, gender, build, out = args
    up = frame_list("upper")
    lo_names = {a[0] for a in cs_pose.lower_anims()}
    S = {"chest": new_strip(69), "chest_arm_front": new_strip(69), "chest_arm_back": new_strip(69),
         "legs": new_strip(56), "boots": new_strip(56)}
    kl = 0
    for k, (anim, i, p) in enumerate(up):
        sk = cs_pose.solve(p)
        C = cs_armor.chest(style, gender, build, sk)
        put_frame(S["chest"], k, C["chest"])
        put_frame(S["chest_arm_front"], k, C["arm_front"])
        put_frame(S["chest_arm_back"], k, C["arm_back"])
        if anim in lo_names:
            put_frame(S["legs"], kl, cs_armor.legs(style, gender, build, sk))
            put_frame(S["boots"], kl, cs_armor.boots(style, gender, build, sk))
            kl += 1
    for part, s in S.items():
        if part.startswith("chest_arm"):
            name = "chest_%s_%s_%s" % (gender, build, part[6:])
        else:
            name = "%s_%s_%s" % (part, gender, build)
        save(s, os.path.join(out, "armor", "%s_%s.png" % (style, name)))
    return "armor %s %s %s" % (style, gender, build)


def opts_data(project):
    d = os.path.join(project, "data")
    return (json.load(open(os.path.join(d, "character_options.json"))),
            json.load(open(os.path.join(d, "races.json"))))


def head_space(out, opts, races):
    """Every small image (doc §7.4: ~290)."""
    n = 0
    cats = {c["id"]: c for c in opts["type_categories"]}
    ids = lambda c: [o["id"] for o in cats[c]["options"]]

    def w(img, rel):
        nonlocal n
        if img is None:
            return
        save(img, os.path.join(out, rel + ".png"))
        n += 1
    for r in RACES:
        lk = races["races"][r]["looks"]
        for g in GENDERS:
            for hid in lk["heads"][g]:
                w(cs_head.head(r, g, hid.split("_", 2)[2]), "head/" + hid)
        for eid in lk["ears"]:
            w(cs_head.ears(r, eid.split("_", 1)[1]), "ears/" + eid)
        for fid in lk["features"]:
            w(cs_head.feature(fid, "front"), "race/" + fid)
            w(cs_head.feature(fid, "back"), "race/" + fid + "_back")
    for e in ids("eyes"):
        for st in ("open", "half", "closed"):
            w(cs_head.eyes(e, st), "eyes/%s_%s" % (e, st))
    for b in ids("brows"):
        w(cs_head.brows(b), "brows/" + b)
    for no in ids("nose"):
        w(cs_head.nose(no), "nose/" + no)
    for m in ids("mouth"):
        for st in ("neutral", "grimace", "open"):
            w(cs_head.mouth(m, st), "mouth/%s_%s" % (m, st))
    for fh in ids("facial_hair"):
        w(cs_head.facial_hair(fh), "facial_hair/" + fh)
    for h in ids("hair"):
        for part in ("front", "back"):
            for sway in ("rest", "trail", "swing"):
                w(cs_head.hair(h, part, sway), "hair/%s_%s_%s" % (h, part, sway))
    for s in ids("scar") + ids("marking"):
        w(cs_head.mark(s), "marks/" + s)
    for a in ids("accessory"):
        w(cs_head.accessory(a), "acc/" + a)
    for nk in ids("neckwear"):
        for b in BUILDS:
            for sway in ("rest", "trail"):
                w(cs_clothes.neckwear(nk, b, sway), "neck/%s_%s_%s" % (nk, b, sway))
    for bt in ids("belt"):
        for g in GENDERS:
            for b in BUILDS:
                w(cs_clothes.belt(bt, g, b), "belt/%s_%s_%s" % (bt, g, b))
    for style in cs_armor.STYLES:
        w(cs_armor.helmet(cs_armor.HELMETS[style]), "armor/helmet_" + cs_armor.HELMETS[style])
    return n


# ------------------------------------------------------------------ rig data
def rig_json():
    lo, nlo = cs_pose.frame_offsets("lower")
    up, nup = cs_pose.frame_offsets("upper")
    anims = []
    for (name, n, strips, driver, tier, fps, height, loop) in ANIMS:
        e = {"name": name, "frames": n, "strips": "lower+upper" if strips == "lu" else "upper", "driver": driver,
             "tier": tier, "fps": fps, "height": height, "loop": loop, "start_upper": up[name]}
        if name in lo:
            e["start_lower"] = lo[name]
        if name in FALLBACK:
            e["fallback"] = FALLBACK[name]
        anims.append(e)
    layers = []
    for i, node in enumerate(ORDER):
        layers.append({"order": i + 1, "node": node, "kind": LAYER_KIND[node]})
    return {
        "format": "vortex.character_rig", "version": 1,
        "doc": "15_character_creation.md §2.3, §6, §7.1. Built by cline_tasks/art_tools/charsmith.py.",
        "frame": [FW, FH], "stride": [SW, SH], "gutter": 1, "origin": [24, 72], "world_scale": 2.0 / 3.0,
        "band": list(BAND), "canonical_height": 67,
        "head_space": {"size": [cs_head.HEAD_W, cs_head.HEAD_H], "pivot": list(cs_head.PIVOT)},
        "hair_space": {"size": [cs_head.HAIR_W, cs_head.HAIR_H], "pivot": list(cs_head.HAIR_PIVOT)},
        "neck_space": {"size": [cs_head.NECK_W, cs_head.NECK_H], "pivot": list(cs_head.NECK_PIVOT)},
        "belt_space": {"size": [cs_head.BELT_W, cs_head.BELT_H], "pivot": list(cs_head.BELT_PIVOT)},
        "back_space": {"size": [cs_head.BACK_W, cs_head.BACK_H], "pivot": list(cs_head.BACK_PIVOT)},
        "hand_space": {"size": [cs_head.HAND_W, cs_head.HAND_H], "pivot": list(cs_head.HAND_PIVOT)},
        "totals": {"lower": nlo, "upper": nup},
        "anims": anims,
        "layers": layers,
        "armor_layers": {"ArmorArmBack": "after SleeveBack", "ArmorLegs": "after Bottom",
                         "ArmorBoots": "after FootwearOver", "ArmorChest": "after Top",
                         "ArmorHelmet": "after HairFront", "ArmorArmFront": "after SleeveFront"},
        "armor": {"styles": cs_armor.STYLES, "class_style": cs_armor.CLASS_STYLE, "helmets": cs_armor.HELMETS,
                  "hair_mode": cs_armor.HAIR_MODE, "slots": cs_armor.SLOTS},
        "action_from_rig_kind": {"swing": "swing", "slam": "swing", "whip": "swing", "throw": "swing",
                                 "thrust": "thrust", "shoot": "aim", "beam": "aim", "cast": "cast", "cloud": "cast",
                                 "erupt": "cast", "meteor": "cast", "nova": "cast", "radial": "cast", "rain": "cast",
                                 "summon": "cast"},
        "secondary": {"hair_sways": ["rest", "trail", "swing"], "neck_sways": ["rest", "trail"],
                      "stop_swing_frames": 2, "blink_every": [2.5, 6.0], "blink_time": 0.12},
        "markers": {k: "#%02x%02x%02x" % v for k, v in MARKERS.items()},
    }


def anchors_json():
    fits = {}
    for fit in FITS:
        g, b = fit.split("_")
        lower = [skeleton_anchors("lower", a, i, g, b)[0] for (a, i, p) in frame_list("lower")]
        upper = [skeleton_anchors("upper", a, i, g, b)[0] for (a, i, p) in frame_list("upper")]
        fits[fit] = {"lower": lower, "upper": upper}
    return {"format": "vortex.character_rig_anchors", "version": 1,
            "doc": "Per-frame anchor pixels (frame coordinates, origin top-left of the 48x72 frame). Shared by "
                   "every race of a fit (doc §6.2). Route C: from the charsmith skeleton; final art: from marker PNGs.",
            "source": "charsmith skeleton (Route C)", "fits": fits}


def manifest(out):
    files = {}
    for root, _, fs in os.walk(out):
        for f in fs:
            if f.endswith(".png"):
                rel = os.path.relpath(os.path.join(root, f), out)[:-4].replace(os.sep, "/")
                im = Image.open(os.path.join(root, f))
                files[rel] = list(im.size)
    return {"format": "vortex.character_art", "version": 1, "route": "C (charsmith procedural placeholders)",
            "count": len(files), "files": dict(sorted(files.items()))}


# ------------------------------------------------------------------ commands
def cmd_build(a):
    project = os.path.abspath(a.project)
    out = os.path.join(project, OUT_SUB)
    opts, races = opts_data(project)
    t0 = time.time()
    only = set(a.only.split(",")) if a.only else {"body", "clothes", "head", "armor"}
    jobs = []
    cats = {c["id"]: c for c in opts["type_categories"]}
    ids = lambda c: [o["id"] for o in cats[c]["options"]]
    if "body" in only:
        jobs += [(job_body, (r, g, b, out)) for r in RACES for g in GENDERS for b in BUILDS]
    if "clothes" in only:
        jobs += [(job_top, (k, g, b, out)) for k in ids("top") for g in GENDERS for b in BUILDS]
        jobs += [(job_lower, ("bottom", k, g, b, out)) for k in ids("bottom") for g in GENDERS for b in BUILDS]
        jobs += [(job_lower, ("feet", k, g, b, out)) for k in ids("footwear") if k != "barefoot"
                 for g in GENDERS for b in BUILDS]
    if "armor" in only:
        jobs += [(job_armor, (s, g, b, out)) for s in cs_armor.STYLES for g in GENDERS for b in BUILDS]
    if a.race:
        jobs = [j for j in jobs if j[0] is not job_body or j[1][0] in a.race.split(",")]
    n_small = head_space(out, opts, races) if "head" in only else 0
    print("small images: %d" % n_small)
    with Pool(a.jobs) as pool:
        for i, msg in enumerate(pool.imap_unordered(_run, jobs)):
            if (i + 1) % 10 == 0 or i + 1 == len(jobs):
                print("  %d/%d strips families  (%s)  %.0fs" % (i + 1, len(jobs), msg, time.time() - t0), flush=True)
    data = os.path.join(project, "data")
    json.dump(rig_json(), open(os.path.join(data, "character_rig.json"), "w"), indent=1)
    json.dump(anchors_json(), open(os.path.join(data, "character_rig_anchors.json"), "w"), indent=None,
              separators=(",", ":"))
    m = manifest(out)
    json.dump(m, open(os.path.join(out, "manifest.json"), "w"), indent=0)
    print("built %d files in %.0fs -> %s" % (m["count"], time.time() - t0, out))


def _run(j):
    return j[0](j[1])


# ---- key palettes + importer (Route A/B)
def key_palette(project, race):
    """The race key palette: one exact RGB per slot x shade, close to the race's default look so
    authoring art reads naturally. Unique by construction (nudged until no two entries collide)."""
    sys.path.insert(0, HERE)
    from cs_palette import Palettes
    P = Palettes(os.path.join(project, "data"))
    app = P.default_appearance(race, "male")
    if race != "human":
        app["pattern"] = P.races["races"][race]["looks"]["patterns"][0]
    rows = P.rows(app)
    used = {}
    table = {}
    shades = {s["index"]: s["shades"] for s in P.pal["slots"]}
    for slot in range(32):
        n = shades.get(slot, 0)
        r = rows[slot] or ["#808080"]
        for sh in range(n):
            h = r[min(sh, len(r) - 1)]
            c = [int(h[1:3], 16), int(h[3:5], 16), int(h[5:7], 16)]
            k = 0
            while tuple(c) in used:
                k += 1
                c = [(c[0] + (k % 3 == 0)) % 256, (c[1] + (k % 3 == 1)) % 256, (c[2] + (k % 3 == 2)) % 256]
            used[tuple(c)] = slot * 8 + sh
            table["#%02x%02x%02x" % tuple(c)] = slot * 8 + sh
    return table


def cmd_keypal(a):
    project = os.path.abspath(a.project)
    d = os.path.join(project, "assets", "reference", "character")
    os.makedirs(d, exist_ok=True)
    for race in RACES:
        t = key_palette(project, race)
        json.dump({"race": race, "colors": t}, open(os.path.join(d, "key_palette_%s.json" % race), "w"), indent=0)
        img = np.zeros((32, 8, 4), np.uint8)
        for h, idx in t.items():
            img[idx // 8, idx % 8] = (int(h[1:3], 16), int(h[3:5], 16), int(h[5:7], 16), 255)
        Image.fromarray(img).resize((64, 256), Image.NEAREST).save(os.path.join(d, "key_palette_%s.png" % race))
    print("key palettes ->", d)


def import_rgb(rgb, table, label="image"):
    """Authoring RGBA -> index map. Fails loudly on any colour not in the key palette."""
    out = np.zeros(rgb.shape[:2] + (4,), np.uint8)
    bad = {}
    h, w = rgb.shape[:2]
    for y in range(h):
        for x in range(w):
            p = rgb[y, x]
            if p[3] == 0:
                continue
            key = "#%02x%02x%02x" % (p[0], p[1], p[2])
            idx = table.get(key)
            if idx is None:
                bad.setdefault(key, []).append((x, y))
                continue
            out[y, x] = (idx, 0, 0, 255)
    if bad:
        lines = ["%s at %s%s" % (k, v[:4], " ..." if len(v) > 4 else "") for k, v in list(bad.items())[:12]]
        raise ValueError("%s: %d colour(s) not in the key palette:\n  %s" % (label, len(bad), "\n  ".join(lines)))
    return out


def export_rgb(idx, table):
    inv = {v: k for k, v in table.items()}
    out = np.zeros(idx.shape, np.uint8)
    ys, xs = np.nonzero(idx[..., 3])
    for y, x in zip(ys, xs):
        h = inv[int(idx[y, x, 0])]
        out[y, x] = (int(h[1:3], 16), int(h[3:5], 16), int(h[5:7], 16), 255)
    return out


def cmd_import(a):
    project = os.path.abspath(a.project)
    t = key_palette(project, a.race)
    try:
        out = import_rgb(load(a.png), t, a.png)
    except ValueError as e:
        fail(str(e))
    save(out, a.out)
    print("imported", a.png, "->", a.out)


def extract_anchors(marker_strip, kind, n=None):
    """Marker PNG (same layout as the strip) -> list of per-frame anchors."""
    n = n or marker_strip.shape[1] // SW
    need = ["hip"] + (["head", "neck", "hand_front", "hand_back", "back"] if kind == "upper" else [])
    out = []
    for k in range(n):
        f = get_frame(marker_strip, k)
        a = {}
        for name in need:
            col = MARKERS[name]
            m = (f[..., 0] == col[0]) & (f[..., 1] == col[1]) & (f[..., 2] == col[2]) & (f[..., 3] > 0)
            ys, xs = np.nonzero(m)
            if len(xs) != 1:
                raise ValueError("frame %d: %d '%s' marker pixels (need exactly 1)" % (k, len(xs), name))
            a[name] = [int(xs[0]), int(ys[0])]
        out.append(a)
    return out


def cmd_anchors(a):
    try:
        print(json.dumps(extract_anchors(load(a.png), a.kind)))
    except ValueError as e:
        fail(str(e))


def height_variant(strip, delta, kind="lower", rig=None):
    """Short/tall variant of a lower strip: band rows per frame (only 'band' anims)."""
    out = strip.copy()
    names = [(a, i) for (a, i, p) in frame_list(kind)]
    modes = {x[0]: x[6] for x in ANIMS}
    for k, (anim, i) in enumerate(names):
        if modes[anim] != "band":
            continue
        put_frame(out, k, apply_band(get_frame(strip, k).copy(), delta))
    return out


def cmd_height(a):
    save(height_variant(load(a.strip), int(a.delta)), a.out)
    print("height variant %+d -> %s" % (int(a.delta), a.out))


def cmd_verify(a):
    project = os.path.abspath(a.project)
    out = os.path.join(project, OUT_SUB)
    errs = 0
    m = json.load(open(os.path.join(out, "manifest.json")))
    for key, size in m["files"].items():
        if key.split("/")[0] in ("body", "top", "bottom", "feet") or (key.startswith("armor/") and "helmet" not in key):
            s = load(os.path.join(out, key + ".png"))
            n = s.shape[1] // SW
            if s.shape[0] != SH or s.shape[1] % SW:
                print("BAD SIZE", key, s.shape)
                errs += 1
                continue
            g = s[..., 3].copy()
            for k in range(n):
                g[1:1 + FH, k * SW + 1:k * SW + 1 + FW] = 0
            if g.any():
                print("DIRTY GUTTER", key)
                errs += 1
    anc = json.load(open(os.path.join(project, "data", "character_rig_anchors.json")))
    # Route C anchors come from one skeleton; real art: compare every race marker file of a fit
    ref = os.path.join(project, "assets", "reference", "character", "markers")
    if os.path.isdir(ref):
        for fit in FITS:
            for kind in ("lower", "upper"):
                base = anc["fits"][fit][kind]
                for race in RACES:
                    p = os.path.join(ref, "%s_%s_%s.png" % (race, fit, kind))
                    if not os.path.exists(p):
                        continue
                    got = extract_anchors(load(p), kind)
                    for k, (x, y) in enumerate(zip(got, base)):
                        for name in x:
                            if max(abs(x[name][0] - y[name][0]), abs(x[name][1] - y[name][1])) > 1:
                                print("ANCHOR %s %s %s frame %d %s %s vs %s" % (race, fit, kind, k, name, x[name], y[name]))
                                errs += 1
    print("verify: %d files, %d problems" % (m["count"], errs))
    sys.exit(1 if errs else 0)


# ---- contact sheet + goldens
def _look(P, race, gender, build, **over):
    app = P.default_appearance(race, gender)
    app["body"] = build
    app.update(over)
    return Look(race, app)


def cmd_contact(a):
    project = os.path.abspath(a.project)
    from cs_palette import Palettes
    P = Palettes(os.path.join(project, "data"))
    prov = FileProvider(project)
    opts = P.opts
    tops = [o["id"] for o in P.cats["top"]["options"]]
    bottoms = [o["id"] for o in P.cats["bottom"]["options"]]
    cells = []
    for race in RACES:
        for g in GENDERS:
            for b in BUILDS:
                for t in tops:
                    for bo in bottoms:
                        L = _look(P, race, g, b, top=t, bottom=bo)
                        cells.append(colorize(compose(L, prov, ("idle", 0), ("idle", 0)), P.lut(L.app)))
    cols = 60
    h, w = cells[0].shape[:2]
    rows = (len(cells) + cols - 1) // cols
    S = np.zeros((rows * h, cols * w, 4), np.uint8)
    S[...] = (52, 56, 70, 255)
    for k, c in enumerate(cells):
        y, x = (k // cols) * h, (k % cols) * w
        m = c[..., 3] > 0
        S[y:y + h, x:x + w][m] = c[m]
    d = os.path.join(project, ".test_logs")
    os.makedirs(d, exist_ok=True)
    Image.fromarray(S).save(os.path.join(d, "contact_sheet_py.png"))
    print("contact sheet: %d looks -> %s" % (len(cells), os.path.join(d, "contact_sheet_py.png")))


GOLDEN_LOOKS = [
    ("human", "male", "average", {}, ("idle", 0), ("idle", 0), 0),
    ("hollin", "female", "muscular", {"hair": "braid", "top": "delver_vest", "bottom": "loose_pants",
                                      "footwear": "short_boots", "neckwear": "scarf", "hands": "bracers",
                                      "scar": "brow_cut", "accessory": "headband", "pattern": "hollin_veined",
                                      "highlight": "tips", "facial_hair": "short_beard"},
     ("walk", 3), ("swing", 2), -6),
    ("vessari", "male", "skinny", {"hair": "long_loose", "top": "robe_top", "bottom": "long_robe",
                                   "footwear": "foot_wraps", "neckwear": "cowl", "belt": "sash",
                                   "marking": "well_sigil", "feature": "vessari_shard_crown",
                                   "pattern": "vessari_faceted", "highlight": "two_tone"},
     ("die", 5), ("die", 5), 4),
]


def golden_looks(P):
    out = []
    for (race, g, b, over, lower, upper, delta) in GOLDEN_LOOKS:
        L = _look(P, race, g, b, **over)
        out.append((L, lower, upper, delta))
    return out


def cmd_golden(a):
    project = os.path.abspath(a.project)
    from cs_palette import Palettes
    P = Palettes(os.path.join(project, "data"))
    prov = FileProvider(project)
    gold = []
    d = os.path.join(project, "tests", "golden")
    os.makedirs(d, exist_ok=True)
    for k, (L, lower, upper, delta) in enumerate(golden_looks(P)):
        feat = L.app.get("feature", "none")
        fa = "head"
        idx = compose(L, prov, lower, upper, delta=delta, feature_anchor=fa)
        rgb = colorize(idx, P.lut(L.app))
        save(idx, os.path.join(d, "rig_golden_%d_index.png" % k))
        save(rgb, os.path.join(d, "rig_golden_%d.png" % k))
        pix = {}
        ys, xs = np.nonzero(idx[..., 3])
        for y, x in zip(ys, xs):
            pix["%d,%d" % (x, y)] = int(idx[y, x, 0])
        gold.append({"race": L.race, "class": L.class_id, "appearance": L.app, "lower": list(lower),
                     "upper": list(upper), "delta": delta, "margin": MARGIN,
                     "size": [idx.shape[1], idx.shape[0]], "opaque": len(pix),
                     "index_sha1": hashlib.sha1(idx.tobytes()).hexdigest(),
                     "rgb_sha1": hashlib.sha1(rgb.tobytes()).hexdigest()})
    json.dump({"format": "vortex.rig_golden", "version": 1, "looks": gold}, open(os.path.join(d, "rig_golden.json"), "w"),
              indent=1)
    print("goldens ->", d)


def cmd_selftest(a):
    """Importer, anchor and height round trips on generated art."""
    import tempfile
    project = os.path.abspath(a.project)
    t = key_palette(project, "hollin")
    # 1 a rendered frame -> key RGB -> import = identical indices
    sk = cs_pose.solve(cs_pose.anim_pose("walk", 2))
    L = body_layers(sk, "hollin", "female", "average")
    idx = _resolve_body(L["upper"], "hollin")
    back = import_rgb(export_rgb(idx, t), t)
    ok1 = np.array_equal(back, idx)
    # 2 an unknown colour fails loudly
    rgb = export_rgb(idx, t)
    ys, xs = np.nonzero(rgb[..., 3])
    rgb[ys[0], xs[0]] = (1, 2, 3, 255)
    try:
        import_rgb(rgb, t)
        ok2 = False
    except ValueError:
        ok2 = True
    # 3 markers -> anchors
    strip = new_strip(2)
    for k, (an, i) in enumerate([("idle", 0), ("walk", 3)]):
        A, _ = skeleton_anchors("upper", an, i)
        f = np.zeros((FH, FW, 4), np.uint8)
        for name in ("hip", "head", "neck", "hand_front", "hand_back", "back"):
            x, y = A[name]
            f[y, x] = MARKERS[name] + (255,)
        put_frame(strip, k, f)
    got = extract_anchors(strip, "upper")
    ok3 = got[1]["head"] == skeleton_anchors("upper", "walk", 3)[0]["head"]
    # 4 height: +3 then the band grows by 3 rows, rows below the band untouched
    rows = band_rows(3)
    ok4 = rows[FH - 1] == FH - 1 and rows[BAND[1]] == BAND[1] and rows[0] == 3 and len(set(rows[BAND[0] - 3:BAND[1]])) <= BAND[1] - BAND[0]
    rows_s = band_rows(-4)
    ok5 = rows_s[FH - 1] == FH - 1 and rows_s[10] == 6 and rows_s[0] == -1
    for name, ok in (("import round trip", ok1), ("unknown colour refused", ok2), ("markers -> anchors", ok3),
                     ("height +3 band", ok4), ("height -4 band", ok5)):
        print(("  ok   " if ok else "  FAIL ") + name)
    sys.exit(0 if all((ok1, ok2, ok3, ok4, ok5)) else 1)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    b = sub.add_parser("build")
    b.add_argument("--project", default=os.path.join(HERE, "..", ".."))
    b.add_argument("--only", default="")
    b.add_argument("--race", default="")
    b.add_argument("--jobs", type=int, default=max(1, os.cpu_count() or 1))
    for name in ("keypal", "verify", "contact", "golden", "selftest"):
        p = sub.add_parser(name)
        p.add_argument("--project", default=os.path.join(HERE, "..", ".."))
    p = sub.add_parser("import")
    p.add_argument("png")
    p.add_argument("--race", required=True)
    p.add_argument("--out", required=True)
    p.add_argument("--project", default=os.path.join(HERE, "..", ".."))
    p = sub.add_parser("anchors")
    p.add_argument("png")
    p.add_argument("--kind", choices=["lower", "upper"], required=True)
    p = sub.add_parser("height")
    p.add_argument("strip")
    p.add_argument("delta")
    p.add_argument("out")
    a = ap.parse_args()
    {"build": cmd_build, "keypal": cmd_keypal, "import": cmd_import, "anchors": cmd_anchors, "height": cmd_height,
     "verify": cmd_verify, "contact": cmd_contact, "golden": cmd_golden, "selftest": cmd_selftest}[a.cmd](a)


if __name__ == "__main__":
    main()
