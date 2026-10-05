"""cs_compose — the reference compositor (task 15b).

Puts a character together from index-map art exactly the way CharacterRig does
in Godot: the 24 layers of doc §2.3 in order, upper layers offset by the lower
frame's hip anchor and the height delta, head-space parts at the head anchor
(quarter-turned for die/dodge), the belt at the hip, neckwear at the neck.
rig_probe renders the same looks with CharacterRig.render_image() and compares
against the golden files this writes.
"""
import numpy as np

from cs_head import PIVOT, HAIR_PIVOT, NECK_PIVOT, BELT_PIVOT, BACK_PIVOT, HAND_PIVOT
from cs_raster import stamp

FRAME_W, FRAME_H = 48, 72
STRIDE_W, STRIDE_H = 50, 74
BAND = (49, 63)          # thigh-shin band rows of the canonical lower frame (doc §2.3)
MARGIN = 8               # composite canvas = frame + margin on every side

TALL_BOOTS = {"tall_boots"}


def band_rows(delta):
    """Source row for every output row of a lower frame stretched by delta rows.

    Rows below the band stay; the band [B0, B1) is resampled to B1-B0+delta rows
    (nearest); everything above moves up by delta. Same integer maths as
    CharacterRig.band_source_row() in GDScript.
    """
    b0, b1 = BAND
    n = b1 - b0
    out = []
    for y in range(FRAME_H):
        if delta == 0 or y >= b1:
            out.append(y)
        elif y >= b0 - delta:
            out.append(b0 + ((y - (b0 - delta)) * n) // (n + delta))
        else:
            src = y + delta
            out.append(src if 0 <= src < FRAME_H else -1)
    return out


def apply_band(frame, delta):
    if delta == 0:
        return frame
    rows = band_rows(delta)
    out = np.zeros_like(frame)
    for y, s in enumerate(rows):
        if s >= 0:
            out[y] = frame[s]
    return out


def rot_quarter(img, q, pivot):
    """Rotate an index image q quarter turns clockwise about its pivot pixel.
    -> (image, new pivot)."""
    q %= 4
    if q == 0:
        return img, pivot
    h, w = img.shape[:2]
    px, py = pivot
    out = np.rot90(img, k=-q, axes=(0, 1)).copy()
    # clockwise (screen, y down): (x, y) -> (h-1-y, x)
    for _ in range(q):
        px, py = (h - 1 - py, px)
        h, w = w, h
    return out, (px, py)


class Look:
    def __init__(self, race, app, class_id="warrior"):
        self.race = race
        self.app = app
        self.class_id = class_id
        self.gender = app["gender"]
        self.build = app["body"]
        self.fit = "%s_%s" % (self.gender, self.build)


def art_keys(look, eyes="open", mouth="neutral", sway="rest", neck_sway="rest"):
    """The art key of every layer for this look (doc §2.3 'Art key' column)."""
    a = look.app
    r, g, b = look.race, look.gender, look.build
    feat = a.get("feature", "none")
    k = {
        "HairBack": "hair/%s_back_%s" % (a["hair"], sway) if a["hair"] != "bald" else None,
        "RaceBack": ("race/%s_back" % feat) if feat != "none" else None,
        "ArmBack": "body/%s_%s_%s_arm_back" % (r, g, b),
        "SleeveBack": "top/%s_%s_%s_sleeve_back" % (a["top"], g, b) if a["top"] != "sleeveless_jerkin" else None,
        "BodyLower": "body/%s_%s_%s_lower" % (r, g, b),
        "FootwearUnder": ("feet/%s_%s_%s" % (a["footwear"], g, b))
        if a["footwear"] != "barefoot" and a["footwear"] not in TALL_BOOTS else None,
        "Bottom": "bottom/%s_%s_%s" % (a["bottom"], g, b),
        "FootwearOver": ("feet/%s_%s_%s" % (a["footwear"], g, b)) if a["footwear"] in TALL_BOOTS else None,
        "BodyUpper": "body/%s_%s_%s_upper" % (r, g, b),
        "Top": "top/%s_%s_%s" % (a["top"], g, b),
        "Belt": ("belt/%s_%s_%s" % (a["belt"], g, b)) if a["belt"] != "none" else None,
        "Neckwear": ("neck/%s_%s_%s" % (a["neckwear"], b, "trail" if neck_sway == "trail" else "rest"))
        if a["neckwear"] != "none" else None,
        "Head": "head/%s" % a["head"],
        "Ears": "ears/%s" % a["ears"],
        "Scar": ("marks/%s" % a["scar"]) if a["scar"] != "none" else None,
        "Marking": ("marks/%s" % a["marking"]) if a["marking"] != "none" else None,
        "Eyes": "eyes/%s_%s" % (a["eyes"], eyes),
        "Brows": "brows/%s" % a["brows"],
        "Nose": "nose/%s" % a["nose"],
        "Mouth": "mouth/%s_%s" % (a["mouth"], mouth),
        "FacialHair": ("facial_hair/%s" % a["facial_hair"]) if a["facial_hair"] != "none" else None,
        "HairFront": "hair/%s_front_%s" % (a["hair"], sway) if a["hair"] != "bald" else None,
        "RaceFeature": ("race/%s" % feat) if feat != "none" else None,
        "HeadAccessory": ("acc/%s" % a["accessory"]) if a["accessory"] != "none" else None,
        "ArmFront": "body/%s_%s_%s_arm_front" % (r, g, b),
        "SleeveFront": "top/%s_%s_%s_sleeve_front" % (a["top"], g, b) if a["top"] != "sleeveless_jerkin" else None,
    }
    return k


# kind of every layer: lower / upper strip, or the anchor a head-space image hangs on
LAYER_KIND = {
    "HairBack": "head:hair", "RaceBack": "head", "ArmBack": "upper", "SleeveBack": "upper",
    "BodyLower": "lower", "FootwearUnder": "lower", "Bottom": "lower", "FootwearOver": "lower",
    "BodyUpper": "upper", "Top": "upper", "Belt": "hip", "Neckwear": "neck", "Head": "head", "Ears": "head",
    "Scar": "head", "Marking": "head", "Eyes": "head", "Brows": "head", "Nose": "head", "Mouth": "head",
    "FacialHair": "head", "HairFront": "head:hair", "RaceFeature": "head", "HeadAccessory": "head",
    "ArmFront": "upper", "SleeveFront": "upper",
}
ORDER = ["HairBack", "RaceBack", "ArmBack", "SleeveBack", "BodyLower", "FootwearUnder", "Bottom", "FootwearOver",
         "BodyUpper", "Top", "Belt", "Neckwear", "Head", "Ears", "Scar", "Marking", "Eyes", "Brows", "Nose",
         "Mouth", "FacialHair", "HairFront", "RaceFeature", "HeadAccessory", "ArmFront", "SleeveFront"]
PIVOTS = {"head": PIVOT, "head:hair": HAIR_PIVOT, "neck": NECK_PIVOT, "hip": BELT_PIVOT, "back": BACK_PIVOT,
          "hand_front": HAND_PIVOT}


def compose(look, prov, lower, upper, delta=0, feature_anchor="head", posture=None, eyes=None, mouth=None,
            sway=None, layers=None):
    """-> RGBA index canvas (FRAME + 2*MARGIN square-ish), frame origin at (MARGIN, MARGIN).

    lower/upper = (anim, i). prov supplies frames, images and anchors.
    """
    la, li = lower
    ua, ui = upper
    lA = prov.anchors("lower", look.fit, la, li)
    uA = prov.anchors("upper", look.fit, ua, ui)
    d = delta if prov.height_mode(la) == "band" else 0
    hip = (lA["hip"][0], lA["hip"][1] - d)
    off = (hip[0] - uA["hip"][0], hip[1] - uA["hip"][1])
    keys = art_keys(look, eyes or uA.get("eyes", "open"), mouth or uA.get("mouth", "neutral"),
                    sway or uA.get("sway", "rest"), sway or uA.get("sway", "rest"))
    W, H = FRAME_W + 2 * MARGIN, FRAME_H + 2 * MARGIN
    canvas = np.zeros((H, W, 4), dtype=np.uint8)
    post = posture or {}
    order = list(ORDER)
    if feature_anchor == "hand_front" and "RaceFeature" in order:
        order.remove("RaceFeature")
        order.append("RaceFeature")
    for layer in order:
        if layers is not None and layer not in layers:
            continue
        key = keys.get(layer)
        if not key:
            continue
        kind = LAYER_KIND[layer]
        if layer in ("RaceFeature", "RaceBack") and feature_anchor != "head":
            if layer == "RaceBack":
                continue
            kind = feature_anchor
        pd = post.get(layer, (0, 0))
        if kind == "lower":
            fr = prov.frame(key, "lower", la, li)
            if fr is None:
                continue
            fr = apply_band(fr, d)
            stamp(canvas, fr, MARGIN + pd[0], MARGIN + pd[1])
        elif kind == "upper":
            fr = prov.frame(key, "upper", ua, ui)
            if fr is None:
                continue
            stamp(canvas, fr, MARGIN + off[0] + pd[0], MARGIN + off[1] + pd[1])
        else:
            img = prov.image(key)
            if img is None:
                continue
            base = kind.split(":")[0]
            pivot = PIVOTS[kind]
            if base == "head":
                anc = uA["head"]
                q = uA.get("head_rot", 0)
                ax, ay = anc[0] + off[0], anc[1] + off[1]
            elif base == "neck":
                anc = uA["neck"]
                q = uA.get("torso_rot", 0)
                ax, ay = anc[0] + off[0], anc[1] + off[1]
            elif base == "hip":
                ax, ay = hip
                q = lA.get("torso_rot", 0)
            elif base == "back":
                anc = uA["back"]
                q = uA.get("torso_rot", 0)
                ax, ay = anc[0] + off[0], anc[1] + off[1]
            else:  # hand_front
                anc = uA["hand_front"]
                q = 0
                ax, ay = anc[0] + off[0], anc[1] + off[1]
            img, pv = rot_quarter(img, q, pivot)
            stamp(canvas, img, MARGIN + ax - pv[0] + pd[0], MARGIN + ay - pv[1] + pd[1])
    return canvas


def colorize(idx, lut):
    out = np.zeros(idx.shape, dtype=np.uint8)
    a = idx[..., 3] > 0
    L = np.array(lut, dtype=np.uint8)
    out[a] = L[idx[..., 0][a]]
    return out
