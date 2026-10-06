"""Render every Vortex sound into assets/audio/ and write data/audio_catalog.json.

Run from the project root:  python3 cline_tasks/audio_tools/build_all.py [sfx|ambience|music|all]
Same code + same seeds = byte-identical files. Requires numpy, scipy; ffmpeg for .ogg.
"""
import hashlib, json, os, subprocess, sys, time
import numpy as np
from scipy.io import wavfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import dsp  # noqa: E402

ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
OUT = os.path.join(ROOT, "assets", "audio")
CATALOG = os.path.join(ROOT, "data", "audio_catalog.json")


def seeded(*parts):
    h = hashlib.sha256("|".join(str(p) for p in parts).encode()).digest()
    return np.random.default_rng(int.from_bytes(h[:8], "little"))


def write_wav(path, x):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    wavfile.write(path, dsp.SR, (np.clip(x, -1, 1) * 32767).astype(np.int16))


def write_ogg(path, x, quality=4):
    tmp = path[:-4] + ".tmp.wav"
    write_wav(tmp, x)
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", tmp, "-c:a", "libvorbis", "-q:a", str(quality), path], check=True)
    os.remove(tmp)


def qa(x):
    m = x if x.ndim == 1 else x.max(axis=1)
    return {"sec": round(len(x) / dsp.SR, 2), "peak": round(float(np.max(np.abs(x))), 3),
            "rms_db": round(dsp.rms_db(x), 1), "nan": bool(np.isnan(x).any()), "silent": bool(np.max(np.abs(m)) < 1e-3)}


def build_sfx(catalog):
    import sfx
    report = []
    for sid, (fn, variants, bus, vol, note) in sfx.SFX.items():
        files = []
        for k in range(variants):
            rng = seeded("sfx", sid, k)
            x = np.asarray(fn(rng, k), dtype=float)
            x = dsp.trim_silence(x)
            x = dsp.fade_tail(dsp.normalize(x, 0.89), 6)
            rel = f"sfx/{sid}_{k + 1}.wav"
            write_wav(os.path.join(OUT, rel), x)
            files.append("res://assets/audio/" + rel)
            report.append((sid, k + 1, qa(x)))
        catalog["sfx"][sid] = {"files": files, "bus": bus, "volume_db": vol, "pitch_jitter": 0.05, "when": note}
    return report


def build_ambience(catalog):
    import ambience
    report = []
    for aid, (fn, sec, bus, vol, note) in ambience.AMBIENCE.items():
        rng = seeded("amb", aid)
        x = fn(rng, sec)
        x = dsp.normalize(x, 0.8)
        rel = f"ambience/{aid}.ogg"
        write_ogg(os.path.join(OUT, rel), x, 3)
        catalog["ambience"][aid] = {"file": "res://assets/audio/" + rel, "loop": True, "bus": bus, "volume_db": vol, "when": note}
        report.append((aid, 0, qa(x)))
    return report


def build_music(catalog):
    import music
    report = []
    for mid, spec in music.TRACKS.items():
        t0 = time.time()
        stems = music.render(mid, spec, seeded("music", mid))
        entry = {"bpm": spec["bpm"], "loop": spec.get("loop", True), "bus": "Music", "volume_db": spec.get("volume_db", -6),
                 "when": spec["when"], "stems": {}}
        for stem, x in stems.items():
            rel = f"music/{mid}{'' if stem == 'main' else '_' + stem}.ogg"
            write_ogg(os.path.join(OUT, rel), x, 4)
            entry["stems"][stem] = "res://assets/audio/" + rel
            report.append((mid, stem, qa(x)))
        entry["seconds"] = round(len(stems["main"]) / dsp.SR, 2)
        if entry["loop"]:   # even out loudness between tracks: every main stem plays at -18 dB RMS
            entry["volume_db"] = round(min(0.0, entry["volume_db"] + (-18.0 - dsp.rms_db(stems["main"]))), 1)
        catalog["music"][mid] = entry
        print(f"  music {mid:16s} {entry['seconds']:6.1f}s  {time.time() - t0:5.1f}s render")
    return report


MATERIAL_SETS = {  # material -> sound ids per action
    "stone":   {"pick": "pick_stone", "break": "break_stone", "place": "place_stone", "step": "step_stone", "land": "land_hard"},
    "ore":     {"pick": "pick_ore", "break": "break_ore", "place": "place_stone", "step": "step_stone", "land": "land_hard"},
    "crystal": {"pick": "pick_crystal", "break": "break_crystal", "place": "place_stone", "step": "step_stone", "land": "land_hard"},
    "ice":     {"pick": "pick_crystal", "break": "break_crystal", "place": "place_stone", "step": "step_ice", "land": "land_hard"},
    "dirt":    {"pick": "pick_dirt", "break": "break_dirt", "place": "place_dirt", "step": "step_dirt", "land": "land_soft"},
    "grass":   {"pick": "pick_dirt", "break": "break_dirt", "place": "place_dirt", "step": "step_grass", "land": "land_soft"},
    "mud":     {"pick": "pick_dirt", "break": "break_dirt", "place": "place_dirt", "step": "step_mud", "land": "land_soft"},
    "sand":    {"pick": "pick_sand", "break": "break_sand", "place": "place_dirt", "step": "step_sand", "land": "land_soft"},
    "snow":    {"pick": "pick_sand", "break": "break_sand", "place": "place_dirt", "step": "step_snow", "land": "land_soft"},
    "wood":    {"pick": "pick_wood", "break": "break_wood", "place": "place_wood", "step": "step_wood", "land": "land_wood"},
    "plant":   {"pick": "pick_dirt", "break": "break_plant", "place": "place_dirt", "step": "step_grass", "land": "land_soft"},
    "liquid":  {},
}


def block_material(b):
    i, fam = b["id"], b.get("family", "")
    if i in ("water", "lava"):
        return "liquid"
    if i.startswith("ice") or i in ("ice_brick",):
        return "ice"
    metal_blocks = ("copper_block", "iron_block", "silver_block", "gold_block", "sporesteel_block",
                    "emberite_block", "vortexium_block", "starbrass_plate")
    if i.endswith("_ore") or "_ore_" in i or i in metal_blocks:
        return "ore"
    if any(k in i for k in ("crystal", "quartz", "amethyst", "geode", "glass", "sunglass")):
        return "crystal"
    if any(k in i for k in ("leaves", "cactus", "fungal_cap", "glow_mushroom", "cloud", "hay_bale", "wool")) or i == "spore_block":
        return "plant"
    if any(k in i for k in ("wood", "planks", "crate", "fungal_stem")):
        return "wood"
    if i == "snow":
        return "snow"
    if i in ("sand", "dune_sand", "gravel", "cave_gravel", "ash"):
        return "sand"
    if i in ("mud",):
        return "mud"
    if i in ("grass", "flower_grass", "swamp_grass", "aether_grass", "mycelium"):
        return "grass"
    if i in ("dirt", "clay", "spore_soil", "aether_soil"):
        return "dirt"
    return "stone"


def build_materials(catalog):
    blocks = json.load(open(os.path.join(ROOT, "data", "blocks_catalog.json")))["blocks"]
    catalog["material_sets"] = MATERIAL_SETS
    catalog["block_material"] = {b["id"]: block_material(b) for b in blocks}


def main():
    what = sys.argv[1] if len(sys.argv) > 1 else "all"
    catalog = {"version": 1, "sample_rate": dsp.SR,
               "buses": {"Music": -6, "Ambience": -8, "SFX": 0, "Voice": 0, "UI": -4},
               "sfx": {}, "ambience": {}, "music": {}}
    if os.path.exists(CATALOG):
        old = json.load(open(CATALOG))
        for key in ("sfx", "ambience", "music"):
            catalog[key] = old.get(key, {})
    reports = []
    t0 = time.time()
    if what in ("sfx", "all"):
        catalog["sfx"] = {}; reports += build_sfx(catalog)
    if what in ("ambience", "all"):
        catalog["ambience"] = {}; reports += build_ambience(catalog)
    if what in ("music", "all"):
        catalog["music"] = {}; reports += build_music(catalog)
    build_materials(catalog)
    os.makedirs(os.path.dirname(CATALOG), exist_ok=True)
    json.dump(catalog, open(CATALOG, "w"), indent=1)
    bad = [r for r in reports if r[2]["nan"] or r[2]["silent"]]
    print(f"{len(reports)} files in {time.time() - t0:.1f}s; problems: {bad if bad else 'none'}")


if __name__ == "__main__":
    main()
