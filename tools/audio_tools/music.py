"""Vortex placeholder music: small generative compositions, one per biome/layer.

Each looping track renders two stems of identical length and tempo:
  main    exploration mix (pad, bass, arpeggio, melody, light percussion)
  combat  drums + low ostinato, meant to fade in on top of `main` when enemies are near
Notes are placed with wrap-around and the reverb is circular, so loops are seamless.
"""
import numpy as np
import dsp
from dsp import SR, secs
from ambience import loop_reverb

SCALES = {
    "major": [0, 2, 4, 5, 7, 9, 11], "aeolian": [0, 2, 3, 5, 7, 8, 10], "dorian": [0, 2, 3, 5, 7, 9, 10],
    "lydian": [0, 2, 4, 6, 7, 9, 11], "mixolydian": [0, 2, 4, 5, 7, 9, 10], "phrygian": [0, 1, 3, 5, 7, 8, 10],
    "phrygian_dom": [0, 1, 4, 5, 7, 8, 10],
}
NOTE = {"C": 0, "C#": 1, "D": 2, "D#": 3, "E": 4, "F": 5, "F#": 6, "G": 7, "G#": 8, "A": 9, "A#": 10, "B": 11}


def hz(midi):
    return 440.0 * 2 ** ((midi - 69) / 12)


class Key:
    def __init__(self, root, mode):
        self.root = NOTE[root]; self.steps = SCALES[mode]

    def midi(self, degree, octave):
        """degree may be any integer (wraps through octaves)."""
        o, d = divmod(degree, len(self.steps))
        return 12 * (octave + 1 + o) + self.root + self.steps[d]

    def chord(self, degree, octave, size=3):
        return [self.midi(degree + 2 * i, octave) for i in range(size)]


RHYTHMS = [  # one bar of 4 beats: list of (beat_length, is_note)
    [(1, 1), (1, 1), (2, 1)], [(0.5, 1), (0.5, 1), (1, 1), (2, 1)], [(1.5, 1), (0.5, 1), (2, 1)],
    [(2, 1), (1, 1), (1, 1)], [(1, 1), (0.5, 1), (0.5, 1), (1, 1), (1, 0)], [(3, 1), (1, 0)],
    [(0.5, 0), (0.5, 1), (1, 1), (1, 1), (1, 1)],
]


def make_melody(rng, key, prog, bars, bars_per_chord, octave, density=1.0):
    """Motif-based melody in an A A' B A form. Mostly stepwise; strong beats land on the nearest
    chord tone; range held to about an octave and a half. Returns [(start_beat, beats, midi)]."""
    LOW, HIGH = -2, 9                       # scale degrees relative to the key root at `octave`

    def nearest_chord_tone(deg, chord_deg):
        tones = [chord_deg + 7 * o + c for o in (-2, -1, 0, 1, 2) for c in (0, 2, 4)]
        tones = [t for t in tones if LOW <= t <= HIGH] or [chord_deg]
        return min(tones, key=lambda t: (abs(t - deg), t))

    def make_steps(length):
        return list(rng.choice([-2, -1, -1, 0, 1, 1, 2, 3, -3], size=length, p=[.08, .22, .0, .1, .22, .0, .2, .1, .08]))

    motif_A = [RHYTHMS[i] for i in rng.choice(len(RHYTHMS), 2, replace=False)]
    motif_B = [RHYTHMS[i] for i in rng.choice(len(RHYTHMS), 2, replace=False)]
    steps_A = make_steps(16); steps_B = make_steps(16)
    form = [(motif_A, steps_A, False), (motif_A, steps_A, True), (motif_B, steps_B, False), (motif_A, steps_A, True)]
    notes = []
    deg = 2
    for start in range(0, bars, 4):
        rhythms, steps, cadence = form[(start // 4) % 4]
        k = 0
        for b in range(4):
            bar = start + b
            if bar >= bars:
                break
            chord_deg = prog[(bar // bars_per_chord) % len(prog)]
            rhythm = [(3, 1), (1, 0)] if (cadence and b == 3) else rhythms[b % 2]
            beat = 0.0
            for length, is_note in rhythm:
                if is_note:
                    deg = deg + int(steps[k % len(steps)]); k += 1
                    if deg > HIGH: deg = HIGH - (deg - HIGH)
                    if deg < LOW: deg = LOW + (LOW - deg)
                    if beat in (0.0, 2.0) or (cadence and b == 3):
                        deg = nearest_chord_tone(deg, chord_deg)
                    if cadence and b == 3:
                        deg = min((chord_deg + 7 * o for o in (-1, 0, 1)), key=lambda t: abs(t - deg))
                    if rng.random() < density or beat == 0.0:
                        notes.append((bar * 4 + beat, length, key.midi(deg, octave)))
                beat += length
    return notes


def render_note(rng, inst, f, dur):
    if inst == "pluck":
        return dsp.pluck(rng, f, min(dur + 1.2, 3.0), 0.996, 0.45)
    if inst == "harp":
        return dsp.pluck(rng, f, min(dur + 2.0, 4.0), 0.998, 0.3)
    if inst == "oud":
        return dsp.pluck(rng, f, min(dur + 0.8, 2.0), 0.993, 0.75)
    if inst == "bell":
        return dsp.bell(f, min(dur + 2.5, 4.5)) * 0.6
    if inst == "glass":
        return dsp.fm_bell(f, min(dur + 2.0, 4.0), 3.5, 1.2) * 0.6
    if inst == "marimba":
        return dsp.marimba(f, min(dur + 0.6, 1.5))
    if inst == "flute":
        return dsp.flute(rng, f, dur * 0.95)
    if inst == "flute_low":
        return dsp.flute(rng, f, dur * 0.95, 4.5, 0.004, 0.09)
    raise ValueError(inst)


def add(buf, x, start, p=0.0, gain=1.0):
    a = (p + 1) * np.pi / 4
    dsp.place(buf[:, 0], x * np.cos(a) * gain, start)
    dsp.place(buf[:, 1], x * np.sin(a) * gain, start)


def render(mid, spec, rng):
    bpm = spec["bpm"]; beat = 60.0 / bpm
    bars = spec.get("bars", 16)
    n = secs(bars * 4 * beat)
    key = Key(*spec["key"])
    prog = spec["prog"]; bpc = spec.get("bars_per_chord", 2)
    main = np.zeros((n, 2)); combat = np.zeros((n, 2))
    jitter = lambda: int(rng.normal(0, 0.006) * SR)

    # pad: one chord per bars_per_chord, slightly overlapping
    if spec.get("pad"):
        cutoff, gain = spec["pad"]
        for i in range(0, bars, bpc):
            deg = prog[(i // bpc) % len(prog)]
            chord = [hz(m) for m in key.chord(deg, spec.get("pad_oct", 3), 3)]
            x = dsp.pad(rng, chord, bpc * 4 * beat + 1.0, cutoff, 0.35, 0.8, 1.0)
            add(main, x, secs(i * 4 * beat), 0.0, gain)
    # drone (held root)
    if spec.get("drone"):
        t = np.arange(n) / SR
        d = sum(np.sin(2 * np.pi * hz(key.midi(0, 1)) * m * t) * g for m, g in [(1, 1), (2, 0.4), (3, 0.15)])
        main += np.stack([d, d], axis=1) * spec["drone"]
    # bass
    if spec.get("bass"):
        pattern, gain = spec["bass"]
        for bar in range(bars):
            deg = prog[(bar // bpc) % len(prog)]
            for b0, ln in pattern:
                f = hz(key.midi(deg, 2))
                add(main, dsp.bass(f, ln * beat), secs((bar * 4 + b0) * beat), 0.0, gain)
    # arpeggio
    if spec.get("arp"):
        inst, step, pattern, gain, oct_ = spec["arp"]
        for bar in range(bars):
            deg = prog[(bar // bpc) % len(prog)]
            chord = key.chord(deg, oct_, 4)
            k = 0; b = 0.0
            while b < 4 - 1e-6:
                m = chord[pattern[k % len(pattern)] % len(chord)] + (12 if pattern[k % len(pattern)] >= len(chord) else 0)
                if rng.random() < spec.get("arp_density", 1.0):
                    add(main, render_note(rng, inst, hz(m), step * beat), secs((bar * 4 + b) * beat) + jitter(),
                        rng.uniform(-0.5, 0.5), gain * rng.uniform(0.7, 1.0))
                b += step; k += 1
    # melody
    if spec.get("melody"):
        inst, oct_, gain, density = spec["melody"]
        for b0, ln, m in make_melody(rng, key, prog, bars, bpc, oct_, density):
            add(main, render_note(rng, inst, hz(m), ln * beat), secs(b0 * beat) + jitter(), 0.15, gain * rng.uniform(0.85, 1.0))
    # light percussion in the main stem
    if spec.get("perc"):
        kind, gain = spec["perc"]
        for bar in range(bars):
            for b in np.arange(0, 4, 0.5):
                if kind == "shaker" and rng.random() < 0.8:
                    add(main, dsp.shaker(rng), secs((bar * 4 + b) * beat) + jitter(), 0.3, gain * (1.0 if b % 1 == 0 else 0.6))
                if kind == "frame" and b in (0, 1.5, 2.5):
                    add(main, dsp.drum_frame(rng), secs((bar * 4 + b) * beat) + jitter(), -0.2, gain)
                if kind == "pulse" and b % 1 == 0:
                    add(main, dsp.drum_low(rng, 0.5, 90, 40, 0.1), secs((bar * 4 + b) * beat), 0.0, gain * (1.0 if b == 0 else 0.55))
                if kind == "metal" and b in (1.5, 3.5):
                    add(main, dsp.metal_hit(rng, 0.6, 330), secs((bar * 4 + b) * beat), rng.uniform(-0.6, 0.6), gain * 0.5)
                if kind == "taiko" and b in (0, 2.5):
                    add(main, dsp.drum_low(rng, 0.9, 110, 38, 0.3), secs((bar * 4 + b) * beat), 0.0, gain)
    # combat layer
    if spec.get("combat", True):
        cg = spec.get("combat_gain", 1.0)
        for bar in range(bars):
            deg = prog[(bar // bpc) % len(prog)]
            for b in np.arange(0, 4, 0.5):
                t0 = secs((bar * 4 + b) * beat)
                if b in (0, 2) or (b == 3.5 and bar % 2 == 1):
                    add(combat, dsp.drum_low(rng, 0.7, 130, 42, 0.35), t0, 0.0, 1.0 * cg)
                if b in (1, 3):
                    add(combat, dsp.drum_frame(rng, 0.3) * 1.3, t0 + jitter(), -0.15, 0.8 * cg)
                add(combat, dsp.shaker(rng, 0.08), t0 + jitter(), 0.35, 0.35 * cg)
                add(combat, dsp.shaker(rng, 0.06), t0 + secs(beat / 4) + jitter(), -0.35, 0.2 * cg)
                f = hz(key.midi(deg, 2) + (0 if b % 1 == 0 else 12))
                add(combat, dsp.pluck(rng, f, 0.5, 0.99, 0.6), t0, 0.0, 0.45 * cg)
    rv_sec, rv_mix, rv_bright = spec.get("reverb", (2.5, 0.3, 5000))
    main = loop_reverb(rng, main, rv_sec, rv_mix, rv_bright)
    if np.any(combat):
        combat = loop_reverb(rng, combat, 1.2, 0.15, 6000)
    combat *= 1.6                                    # combat layer ~4 dB hotter than written
    target_db = -18.0                                # every track's main stem at the same loudness
    s = 10 ** ((target_db - dsp.rms_db(main)) / 20)
    s = min(s, 0.95 / (np.max(np.abs(main + combat)) + 1e-9))
    stems = {"main": main * s}
    if np.any(combat):
        stems["combat"] = combat * s
    return stems


def render_stinger(spec, rng):
    """Non-looping one-shots (victory, death)."""
    n = secs(spec["seconds"])
    out = np.zeros((n, 2))
    key = Key(*spec["key"])
    beat = 60.0 / spec["bpm"]
    for b0, deg, ln, inst, oct_, g in spec["notes"]:
        add(out, render_note(rng, inst, hz(key.midi(deg, oct_)), ln * beat), secs(b0 * beat), rng.uniform(-0.3, 0.3), g)
    if spec.get("pad"):
        for deg, b0, ln in spec["pad"]:
            x = dsp.pad(rng, [hz(m) for m in key.chord(deg, 3, 3)], ln * beat, 1400, 0.3, 0.3, ln * beat * 0.5)
            add(out, x, secs(b0 * beat), 0, 0.8)
    out = dsp.reverb_stereo(rng, out, 2.5, 0.35, 5000)
    out *= np.linspace(1, 0, n)[:, None] ** 0.5
    return {"main": dsp.normalize(out, 0.85)}


# ------------------------------------------------------------------ tracks
TRACKS = {
    "menu_theme": {"when": "main menu, character + world creation", "key": ("A", "aeolian"), "bpm": 72, "bars": 16,
                   "prog": [0, 5, 2, 6], "pad": (1100, 0.6), "arp": ("harp", 0.5, [0, 1, 2, 3, 2, 1], 0.35, 4),
                   "melody": ("flute", 4, 0.45, 0.9), "bass": ([(0, 4)], 0.5), "reverb": (3.5, 0.4, 5000), "combat": False},
    "verdant": {"when": "Verdant Hills by day", "key": ("G", "major"), "bpm": 90, "prog": [0, 4, 5, 3],
                "pad": (1400, 0.45), "arp": ("pluck", 0.5, [0, 2, 1, 2, 3, 2, 1, 2], 0.3, 3),
                "melody": ("flute", 4, 0.5, 0.85), "bass": ([(0, 2), (2, 2)], 0.5), "perc": ("shaker", 0.12), "reverb": (2.0, 0.25, 6000)},
    "wildwood": {"when": "Wildwood", "key": ("E", "dorian"), "bpm": 80, "prog": [0, 3, 0, 6],
                 "pad": (1000, 0.5), "arp": ("harp", 0.5, [0, 1, 2, 1, 3, 1, 2, 1], 0.3, 3),
                 "melody": ("flute_low", 4, 0.5, 0.8), "bass": ([(0, 3), (3, 1)], 0.5), "perc": ("frame", 0.2), "reverb": (2.5, 0.3, 4500)},
    "dunes": {"when": "Sunwrack Dunes", "key": ("D", "phrygian_dom"), "bpm": 92, "prog": [0, 1, 0, 6],
              "drone": 0.08, "arp": ("oud", 0.5, [0, 1, 2, 1, 0, 2, 1, 2], 0.35, 3), "melody": ("oud", 4, 0.55, 0.95),
              "bass": ([(0, 1.5), (1.5, 0.5), (2, 2)], 0.45), "perc": ("frame", 0.3), "reverb": (1.8, 0.22, 6000)},
    "frostreach": {"when": "Frostreach", "key": ("F#", "aeolian"), "bpm": 64, "prog": [0, 5, 2, 6],
                   "pad": (900, 0.55), "arp": ("glass", 1.0, [0, 2, 1, 3], 0.25, 5), "arp_density": 0.6,
                   "melody": ("bell", 4, 0.35, 0.6), "bass": ([(0, 4)], 0.45), "reverb": (4.0, 0.45, 6000)},
    "mirefen": {"when": "Mirefen", "key": ("C", "dorian"), "bpm": 68, "prog": [0, 6, 3, 0],
                "pad": (700, 0.55), "arp": ("marimba", 0.5, [0, 1, 2, 1], 0.35, 3), "arp_density": 0.75,
                "melody": ("flute_low", 4, 0.45, 0.7), "bass": ([(0, 2), (2.5, 1.5)], 0.5), "reverb": (2.8, 0.35, 3500)},
    "crag": {"when": "Greyspire Crags", "key": ("D", "mixolydian"), "bpm": 70, "prog": [0, 6, 3, 0],
             "pad": (700, 0.6), "pad_oct": 2, "arp": ("harp", 1.0, [0, 1, 2, 3], 0.3, 3),
             "melody": ("flute_low", 4, 0.5, 0.75), "bass": ([(0, 4)], 0.6), "perc": ("taiko", 0.35), "reverb": (3.5, 0.4, 4000)},
    "ocean": {"when": "Saltmarch Coast", "key": ("A", "major"), "bpm": 76, "prog": [0, 3, 4, 0],
              "pad": (1200, 0.5), "arp": ("harp", 0.5, [0, 1, 2, 3, 2, 1, 0, 1], 0.3, 3),
              "melody": ("flute", 4, 0.45, 0.7), "bass": ([(0, 4)], 0.45), "reverb": (3.0, 0.35, 5500)},
    "sky": {"when": "Sky Islands and Space", "key": ("E", "lydian"), "bpm": 84, "prog": [0, 1, 0, 4],
            "pad": (2000, 0.45), "arp": ("glass", 0.5, [0, 2, 1, 3, 2, 1], 0.22, 5), "melody": ("bell", 4, 0.35, 0.7),
            "bass": ([(0, 4)], 0.35), "reverb": (4.5, 0.5, 8000), "combat_gain": 0.8},
    "stonebeds": {"when": "Stonebeds, Topsoil caves, Granite Deeps, Old Mines", "key": ("C", "aeolian"), "bpm": 96,
                  "prog": [0, 5, 6, 4], "pad": (600, 0.5), "bass": ([(0, 0.5), (0.5, 0.5), (1, 0.5), (1.5, 0.5), (2, 0.5), (2.5, 0.5), (3, 0.5), (3.5, 0.5)], 0.45),
                  "perc": ("pulse", 0.4), "melody": ("pluck", 4, 0.35, 0.55), "reverb": (3.0, 0.4, 3000)},
    "crystal": {"when": "Crystal Caverns, Rime Caverns", "key": ("B", "lydian"), "bpm": 70, "prog": [0, 1, 5, 4],
                "pad": (1800, 0.45), "arp": ("glass", 0.5, [0, 2, 1, 3, 2, 1, 0, 2], 0.3, 5), "melody": ("bell", 4, 0.4, 0.75),
                "bass": ([(0, 4)], 0.35), "reverb": (5.0, 0.55, 7000)},
    "fungal": {"when": "Fungal Deeps, Drowned Hollows", "key": ("G#", "phrygian"), "bpm": 64, "prog": [0, 1, 0, 5],
               "pad": (650, 0.55), "arp": ("marimba", 0.5, [0, 2, 1, 2], 0.35, 4), "arp_density": 0.55,
               "melody": ("flute_low", 4, 0.4, 0.5), "bass": ([(0, 3)], 0.5), "perc": ("shaker", 0.08), "reverb": (3.5, 0.45, 3000)},
    "ash": {"when": "Ash Halls", "key": ("D", "phrygian"), "bpm": 84, "prog": [0, 1, 6, 0],
            "drone": 0.1, "pad": (500, 0.45), "pad_oct": 2, "arp": ("oud", 1.0, [0, 1, 2, 1], 0.3, 3),
            "melody": ("pluck", 3, 0.45, 0.6), "bass": ([(0, 2), (2, 1), (3, 1)], 0.55), "perc": ("taiko", 0.5), "reverb": (3.0, 0.35, 2800)},
    "mouth": {"when": "The Mouth", "key": ("A", "aeolian"), "bpm": 40, "bars": 8, "prog": [0, 0, 5, 0],
              "pad": (500, 0.5), "pad_oct": 2, "drone": 0.06, "arp": ("bell", 4.0, [0, 2], 0.12, 5), "arp_density": 0.5,
              "reverb": (6.0, 0.6, 2000), "combat": False},
    "boss": {"when": "any boss fight (until each boss gets its own theme)", "key": ("E", "aeolian"), "bpm": 140, "bars": 32,
             "prog": [0, 5, 6, 4], "bars_per_chord": 1, "pad": (1600, 0.4),
             "bass": ([(b / 2, 0.5) for b in range(8)], 0.55), "arp": ("pluck", 0.25, [0, 1, 2, 1, 3, 2, 1, 2], 0.25, 4),
             "melody": ("flute", 4, 0.5, 1.0), "perc": ("taiko", 0.55), "reverb": (2.0, 0.25, 6000), "combat_gain": 1.2},
}
STINGERS = {
    "victory": {"when": "boss defeated (5 s)", "key": ("C", "major"), "bpm": 110, "seconds": 5.0,
                "notes": [(0, 0, 0.5, "harp", 4, 0.6), (0.5, 2, 0.5, "harp", 4, 0.6), (1, 4, 0.5, "harp", 4, 0.6),
                          (1.5, 7, 2.5, "bell", 4, 0.7), (1.5, 9, 2.5, "bell", 4, 0.5), (1.5, 11, 3, "flute", 4, 0.5)],
                "pad": [(0, 1.5, 6)]},
    "death": {"when": "player died (8 s): 'The Silence takes you...'", "key": ("A", "aeolian"), "bpm": 50, "seconds": 8.0,
              "notes": [(0, 0, 4, "bell", 3, 0.5), (1, 2, 4, "bell", 3, 0.35), (2, 4, 4, "bell", 3, 0.3)],
              "pad": [(0, 0, 6)]},
    "discovery": {"when": "new biome / Well found (3 s)", "key": ("E", "lydian"), "bpm": 90, "seconds": 3.5,
                  "notes": [(0, 0, 1, "glass", 5, 0.5), (0.5, 4, 1, "glass", 5, 0.45), (1, 7, 2, "glass", 5, 0.5)],
                  "pad": [(0, 0, 4)]},
}


# build_all calls render(mid, spec, rng) for every entry in TRACKS; stingers go through the same path.
for _sid, _spec in STINGERS.items():
    TRACKS[_sid] = dict(_spec, loop=False, volume_db=-4, stinger=True)

_render_loop = render


def render(mid, spec, rng):  # noqa: F811  (dispatch: loops vs stingers)
    return render_stinger(spec, rng) if spec.get("stinger") else _render_loop(mid, spec, rng)
