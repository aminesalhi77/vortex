"""cs_provider — where the compositor gets art: rendered on demand (charsmith
build) or loaded from assets/sprites/character (checks, contact sheet)."""
import json
import math
import os

import numpy as np
from PIL import Image

import cs_pose
from cs_body import body_layers, apply_patterns
from cs_raster import to_index
import cs_head
import cs_clothes

FRAME_W, FRAME_H = 48, 72
STRIDE_W, STRIDE_H = 50, 74


def _floor(p):
    return [int(math.floor(p[0])), int(math.floor(p[1]))]


def torso_quarter(pose):
    a = pose.lean + pose.rot
    return int(round(a / (math.pi / 2))) % 4


def skeleton_anchors(kind, anim, i, gender="male", build="average"):
    """Anchors of one frame from the shared skeleton (all races of a fit share them)."""
    p = cs_pose.anim_pose(anim, i)
    sk = cs_pose.solve(p)
    j = sk.j
    a = {"hip": _floor(j["pelvis"]), "torso_rot": torso_quarter(p)}
    if kind == "upper":
        a.update({"head": _floor(j["head"]), "neck": _floor(j["neck"]), "hand_front": _floor(j["hand_f"]),
                  "hand_back": _floor(j["hand_b"]), "back": _floor(j["back"]), "head_rot": p.head_rot,
                  "eyes": p.eyes, "mouth": p.mouth, "sway": p.sway})
    return a, sk


class RenderProvider:
    """Renders art on demand (with a cache). Used by charsmith to build the files."""

    def __init__(self):
        self.cache = {}
        self.sk_cache = {}

    def height_mode(self, anim):
        return {a[0]: a[6] for a in cs_pose.ANIMS}[anim]

    def anchors(self, kind, fit, anim, i):
        g, b = fit.split("_")
        a, _ = skeleton_anchors(kind, anim, i, g, b)
        return a

    def _sk(self, anim, i):
        k = (anim, i)
        if k not in self.sk_cache:
            self.sk_cache[k] = cs_pose.solve(cs_pose.anim_pose(anim, i))
        return self.sk_cache[k]

    def frame(self, key, kind, anim, i):
        ck = (key, anim, i)
        if ck in self.cache:
            return self.cache[ck]
        sk = self._sk(anim, i)
        group, name = key.split("/", 1)
        img = None
        if group == "body":
            race, g, b, part = name.split("_", 3)
            L = body_layers(sk, race, g, b)
            for part_name, r in L.items():
                slot, shade, _ = r.resolve(no_outline=getattr(r, "no_outline", None))
                apply_patterns(slot, shade, (r.out_lu, r.out_lv, r.out_seed), race)
                self.cache[("body/%s_%s_%s_%s" % (race, g, b, part_name), anim, i)] = to_index(slot, shade)
            return self.cache[ck]
        if group == "top":
            parts = name.split("_")
            if parts[-2] == "sleeve":
                side = parts[-1]
                kind_, g, b = "_".join(parts[:-4]), parts[-4], parts[-3]
            else:
                kind_, g, b = "_".join(parts[:-2]), parts[-2], parts[-1]
            T = cs_clothes.top(kind_, g, b, sk)
            base = "top/%s_%s_%s" % (kind_, g, b)
            self.cache[(base, anim, i)] = T["top"]
            self.cache[(base + "_sleeve_front", anim, i)] = T["sleeve_front"]
            self.cache[(base + "_sleeve_back", anim, i)] = T["sleeve_back"]
            return self.cache[ck]
        if group == "bottom":
            parts = name.split("_")
            img = cs_clothes.bottom("_".join(parts[:-2]), parts[-2], parts[-1], sk)
        elif group == "feet":
            parts = name.split("_")
            img = cs_clothes.footwear("_".join(parts[:-2]), parts[-2], parts[-1], sk)
        self.cache[ck] = img
        return img

    def image(self, key):
        if key in self.cache:
            return self.cache[key]
        group, name = key.split("/", 1)
        img = None
        if group == "head":
            race, gl, shape = name.split("_", 2)
            img = cs_head.head(race, "female" if gl == "f" else "male", shape)
        elif group == "ears":
            race, kind = name.split("_", 1)
            img = cs_head.ears(race, kind)
        elif group == "eyes":
            kind, state = name.rsplit("_", 1)
            img = cs_head.eyes(kind, state)
        elif group == "brows":
            img = cs_head.brows(name)
        elif group == "nose":
            img = cs_head.nose(name)
        elif group == "mouth":
            kind, state = name.rsplit("_", 1)
            img = cs_head.mouth(kind, state)
        elif group == "facial_hair":
            img = cs_head.facial_hair(name)
        elif group == "hair":
            style, rest = name.rsplit("_", 2)[0], name.rsplit("_", 2)[1:]
            img = cs_head.hair(style, rest[0], rest[1])
        elif group == "marks":
            img = cs_head.mark(name)
        elif group == "acc":
            img = cs_head.accessory(name)
        elif group == "race":
            if name.endswith("_back"):
                img = cs_head.feature(name[:-5], "back")
            else:
                img = cs_head.feature(name, "front")
        elif group == "neck":
            parts = name.split("_")
            img = cs_clothes.neckwear("_".join(parts[:-2]), parts[-2], parts[-1])
        elif group == "belt":
            parts = name.split("_")
            img = cs_clothes.belt("_".join(parts[:-2]), parts[-2], parts[-1])
        self.cache[key] = img
        return img


class FileProvider:
    """Loads the built art (assets/sprites/character) + data/character_rig*.json."""

    def __init__(self, project):
        self.root = os.path.join(project, "assets", "sprites", "character")
        self.rig = json.load(open(os.path.join(project, "data", "character_rig.json")))
        self.anc = json.load(open(os.path.join(project, "data", "character_rig_anchors.json")))
        self.strips = {}
        self.imgs = {}
        self.off = {k: {a["name"]: a["start_" + k] for a in self.rig["anims"] if ("start_" + k) in a}
                    for k in ("lower", "upper")}

    def height_mode(self, anim):
        return {a["name"]: a["height"] for a in self.rig["anims"]}[anim]

    def anchors(self, kind, fit, anim, i):
        return self.anc["fits"][fit][kind][self.off[kind][anim] + i]

    def _load(self, key):
        p = os.path.join(self.root, key + ".png")
        if not os.path.exists(p):
            return None
        return np.array(Image.open(p).convert("RGBA"))

    def frame(self, key, kind, anim, i):
        if key not in self.strips:
            self.strips[key] = self._load(key)
        s = self.strips[key]
        if s is None:
            return None
        n = self.off[kind][anim] + i
        x = n * STRIDE_W + 1
        return s[1:1 + FRAME_H, x:x + FRAME_W]

    def image(self, key):
        if key not in self.imgs:
            self.imgs[key] = self._load(key)
        return self.imgs[key]
