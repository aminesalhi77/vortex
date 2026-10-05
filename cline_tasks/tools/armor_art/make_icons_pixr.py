"""Render every class-armor icon with class_armor.py (pixr), plus the reagents.

  python3 make_icons_pixr.py <design.json> <out_dir>
"""
import hashlib, json, os, sys
from concurrent.futures import ProcessPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, "art"))


def _one(args):
    st, slot, pid, out_dir = args
    from class_armor import render_piece
    img = render_piece(st, slot)
    img.save(os.path.join(out_dir, pid + ".png"))
    return pid, hashlib.sha256(img.tobytes()).hexdigest()


def reagents(out_dir):
    from pixr import Canvas
    import mats  # noqa
    import lib as L
    from class_armor import _mat
    # sigils: the project's own sigil family, one metal + gem per class
    for iid, metal, gem in (("warrior_sigil", "iron", "ruby"), ("mage_sigil", "silver", "sapphire"),
                            ("ranger_sigil", "copper", "emerald"), ("summoner_sigil", "bone_m", "amethyst")):
        L.sigil(metal, gem).save(os.path.join(out_dir, iid + ".png"))
    # voidstone: a faceted dark stone with a violet core
    _mat("voidstone__b", "#2a1a3a", "metal", lift=0.04)
    _mat("voidstone__g", "#8b5cf6", "bright", lift=0.1, emissive=True)
    c = Canvas()
    c.poly([(9, 7), (21, 5), (26, 13), (24, 24), (14, 28), (6, 20)], "voidstone__b", bevel=3.2, ridge=True)
    c.poly([(12.6, 12), (19.4, 10.6), (21.4, 16.6), (17.4, 21.6), (11.6, 19.4)], "voidstone__g", bevel=1.8, ridge=True)
    c.render().save(os.path.join(out_dir, "voidstone.png"))
    # sigil forge: the project's anvil on a stone base with a glowing sigil
    c = Canvas()
    c.poly([(5, 20), (27, 20), (28, 28.6), (4, 28.6)], "stone", bevel=1.6)
    c.poly([(8, 11), (24, 11), (22.6, 20.4), (9.4, 20.4)], "obsidian", bevel=2.0)
    c.poly([(4.6, 8.6), (27.4, 8.6), (26.0, 12.4), (6.0, 12.4)], "iron", bevel=1.2)
    c.dome((16, 15.6), 2.6, 2.6, "voidstone__g")
    c.capsule((6, 24.4), (26, 24.4), 0.6, "gold")
    c.render().save(os.path.join(out_dir, "sigil_forge.png"))


def main():
    from class_armor import assign_styles
    design = assign_styles(json.load(open(sys.argv[1])))
    json.dump(design, open(sys.argv[1], "w"), indent=1)      # keep style in the design dump
    out_dir = sys.argv[2]
    os.makedirs(out_dir, exist_ok=True)
    jobs = [(st, p["slot"], p["id"], out_dir) for st in design for p in st["pieces"]]
    with ProcessPoolExecutor() as ex:
        res = list(ex.map(_one, jobs, chunksize=8))
    reagents(out_dir)
    hashes = {}
    for pid, h in res:
        hashes.setdefault(h, []).append(pid)
    dupes = [v for v in hashes.values() if len(v) > 1]
    print("rendered %d armor icons + 6 reagent icons" % len(res))
    print("unique armor images: %d / %d" % (len(hashes), len(res)))
    if dupes:
        print("DUPLICATES:", dupes[:10])
        sys.exit(1)


if __name__ == "__main__":
    main()
