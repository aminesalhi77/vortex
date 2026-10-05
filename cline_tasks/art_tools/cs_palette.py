"""cs_palette — Python twin of CharacterData.palette_rows() (task 15a/15b).

Used by charsmith's previews, the contact sheet and the golden composites that
rig_probe compares against the GDScript compositor. Keep the two in step: the
probe fails if they ever disagree.
"""
import colorsys
import json
import os

SLOT = {"fixed": 0, "skin": 1, "pattern_a": 2, "pattern_b": 3, "pattern_c": 4, "lips": 5, "hair": 6,
        "hair_highlight": 7, "brows": 8, "facial_hair": 9, "iris": 10, "sclera": 11, "hand": 12, "wrist": 13,
        "cloth_main": 14, "cloth_trim": 15, "cloth_bottom": 16, "leather": 17, "metal": 18, "ink": 19,
        "feature": 20, "glow": 21, "hair_back": 30}


class Palettes:
    def __init__(self, data_dir):
        self.pal = json.load(open(os.path.join(data_dir, "character_palettes.json")))
        self.opts = json.load(open(os.path.join(data_dir, "character_options.json")))
        self.races = json.load(open(os.path.join(data_dir, "races.json")))
        self.ramps = self.pal["ramps"]
        self.derive = self.pal["derive"]
        self.cats = {c["id"]: c for c in self.opts["type_categories"] + self.opts["color_categories"]}

    def ramp(self, rid):
        return self.ramps.get(rid, [])

    @staticmethod
    def pick(r, picks):
        return [r[max(0, min(len(r) - 1, i))] if r else "#ff00ff" for i in picks]

    @staticmethod
    def lighten(hexes, amt):
        # Godot Color.lightened(amt): c + (1 - c) * amt per channel
        out = []
        for h in hexes:
            r, g, b = (int(h[i:i + 2], 16) / 255.0 for i in (1, 3, 5))
            r, g, b = r + (1 - r) * amt, g + (1 - g) * amt, b + (1 - b) * amt
            out.append("#%02x%02x%02x" % tuple(int(round(c * 255)) for c in (r, g, b)))
        return out

    def default_appearance(self, race, gender="male"):
        rd = self.races["races"][race]["defaults"]
        app = {}
        for c in self.opts["type_categories"] + self.opts["color_categories"]:
            pass
        fields = self.opts["fields"]
        for f, cat in fields.items():
            if f == "gender":
                app[f] = gender
                continue
            if f == "head":
                app[f] = rd["head_" + gender]
                continue
            c = self.cats[cat]
            d = c.get("default", "")
            app[f] = rd.get(f, "") if d == "race" else d
        return app

    def rows(self, app):
        R = self.ramp
        rows = [[] for _ in range(32)]
        skin = R(app.get("skin", "")) or R("skin_human_tan")
        hair = R(app.get("hair_color", "hair_brown")) or R("hair_brown")
        rows[0] = R("fixed")
        rows[1] = skin
        race = app.get("skin", "skin_human_tan").split("_")[1]
        pats = self.races["races"].get(race, {}).get("looks", {}).get("patterns", [])
        unsel = self.pick(skin, self.derive["pattern_unselected"]["pick"])
        pat_col = R(app.get("pattern_color", ""))
        sel = pats.index(app["pattern"]) if app.get("pattern") in pats else -1
        for k in range(3):
            rows[2 + k] = pat_col if (k == sel and pat_col) else unsel
        lip = app.get("lip_color", "lip_natural")
        rows[5] = self.pick(skin, self.derive["lips_natural"]["pick"]) if lip == "lip_natural" or not R(lip) else R(lip)
        rows[6] = hair
        hl = app.get("highlight", "none")
        hl_ramp = R(app.get("highlight_color", "hair_golden")) or hair
        hair_mid = self.pick(hair, [2, 3, 4])
        hl_mid = self.pick(hl_ramp, [2, 3, 4])
        rows[7] = (hl_mid if hl == "tips" else hair_mid) + (hl_mid if hl == "streak" else hair_mid)
        rows[30] = hl_ramp if hl == "two_tone" else hair
        hid = app.get("hair_color", "hair_brown")
        bc = app.get("brow_color", "match_hair")
        rows[8] = self.pick(R(hid if bc == "match_hair" else bc), self.derive["brows"]["pick"])
        fc = app.get("facial_hair_color", "match_hair")
        rows[9] = self.pick(R(hid if fc == "match_hair" else fc), self.derive["facial_hair"]["pick"])
        eye = app.get("eye_color", "eye_brown")
        rows[10] = R(eye) or R("eye_brown")
        rows[11] = R("sclera_void" if eye == "eye_hushed_void" else "sclera_white")
        leather = R(app.get("leather", "leather_brown"))
        metal = R(app.get("metal", "metal_iron"))
        hand_bare = self.pick(skin, self.derive["hand_bare"]["pick"])
        hands = app.get("hands", "bare")
        if hands == "gloves":
            rows[12] = self.pick(leather, self.derive["hand_gloves"]["pick"])
            rows[13] = rows[12]
        elif hands == "bracers":
            rows[12] = hand_bare
            rows[13] = self.pick(leather, [0, 1, 3]) + self.pick(metal, [3])
        else:
            rows[12] = hand_bare
            rows[13] = hand_bare
        rows[14] = R(app.get("top_color", "cloth_teal"))
        rows[15] = self.pick(R(app.get("trim_color", "cloth_bone")), self.derive["cloth_trim"]["pick"])
        rows[16] = self.pick(R(app.get("bottom_color", "cloth_umber")), self.derive["cloth_bottom"]["pick"])
        rows[17] = leather
        rows[18] = metal
        rows[19] = R(app.get("ink", "ink_soot"))
        feat = R(app.get("feature_color", ""))
        rows[20] = feat if feat else self.pick(skin, [0, 1, 2, 3, 4])
        glows = self.cats["pattern"].get("glows", [])
        if app.get("pattern") in glows and pat_col:
            rows[21] = self.lighten(pat_col, self.derive["glow"]["lighten"])
        elif feat:
            rows[21] = self.pick(feat, self.derive["glow"]["feature_pick"])
        else:
            rows[21] = self.pick(skin, [3, 4, 5])
        for i in range(22, 30):
            rows[i] = ["#808080"]
        rows[31] = ["#000000"]
        return rows

    def lut(self, app, armor=None):
        """-> list of 256 RGBA tuples, index = slot*8 + shade."""
        rows = self.rows(app)
        if armor:
            for slot, r in armor.items():
                rows[slot] = r
        lut = [(0, 0, 0, 0)] * 256
        for y in range(32):
            r = rows[y]
            if not r:
                continue
            for x in range(8):
                h = r[min(x, len(r) - 1)]
                lut[y * 8 + x] = (int(h[1:3], 16), int(h[3:5], 16), int(h[5:7], 16), 255)
        return lut
