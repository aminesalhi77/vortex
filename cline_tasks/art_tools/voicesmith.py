#!/usr/bin/env python3
"""voicesmith — placeholder player voices for Vortex (tasks 15g / 15h).

Synthesizes every race x gender voice set (12) x category (13) = 156 short
vocal sounds, plus 8 speech syllables per voice set (96) that PlayerSpeech
strings together into "babble" for spoken lines. A small source-filter voice:
a glottal pulse train (or breath noise) through three formant resonators, then
a per-race colour (Hollin gravel, Vessari echoing shimmer, Murrow wet breath,
Cindrel crackle, Hushed whisper and delay). Deterministic: the same command
gives the same audio (the Ogg container serial differs per run, the samples do not).

These are PLACEHOLDERS so the game has a voice from day one. The real voices
come from the prompts in voice_prompts.md (recorded or generated), dropped in
under the same file names; nothing else changes.

  python3 voicesmith.py --project ../..        (writes assets/audio/voice/player/*.ogg + speech/*.ogg
                                               + assets/audio/ambient/creation_dark.ogg)
  python3 voicesmith.py --prompts voice_prompts.md

Requires numpy and soundfile (pip install soundfile).
"""
import argparse
import json
import math
import os

import numpy as np

SR = 22050
RACES = ["human", "hollin", "vessari", "murrow", "cindrel", "hushed"]
GENDERS = ["male", "female"]
CATEGORIES = ["hurt_light", "hurt_heavy", "death", "attack_light", "attack_heavy", "dodge", "land", "jump", "mine",
              "level_up", "boss_taunt", "idle_breath", "idle_sigh"]

VOWELS = {"a": (800, 1250, 2550), "o": (520, 900, 2400), "u": (360, 820, 2250), "e": (520, 1850, 2550),
          "i": (320, 2250, 3000), "uh": (620, 1150, 2450), "ae": (700, 1650, 2500)}

# base pitch (Hz), formant scale
GENDER = {"male": (112.0, 1.0), "female": (208.0, 1.16)}

RACE = {
    # f0 x, formant x, speed x, breath, gravel, shimmer, echo, wet, crackle, whisper, delay, volume, lowpass Hz
    "human":   dict(f0=1.00, fm=1.00, speed=1.00, breath=0.10, gravel=0.0, shimmer=0.0, echo=0.0, wet=0.0, crackle=0.0, whisper=0.0, delay=0.00, vol=0.85, lp=6500),
    "hollin":  dict(f0=0.78, fm=0.90, speed=1.22, breath=0.08, gravel=0.55, shimmer=0.0, echo=0.12, wet=0.0, crackle=0.0, whisper=0.0, delay=0.00, vol=0.90, lp=4200),
    "vessari": dict(f0=1.12, fm=1.04, speed=1.05, breath=0.06, gravel=0.0, shimmer=0.45, echo=0.45, wet=0.0, crackle=0.0, whisper=0.0, delay=0.00, vol=0.75, lp=8000),
    "murrow":  dict(f0=0.96, fm=0.97, speed=1.08, breath=0.38, gravel=0.0, shimmer=0.0, echo=0.0, wet=0.55, crackle=0.0, whisper=0.0, delay=0.00, vol=0.80, lp=3600),
    "cindrel": dict(f0=1.04, fm=1.00, speed=0.82, breath=0.12, gravel=0.20, shimmer=0.0, echo=0.0, wet=0.0, crackle=0.55, whisper=0.0, delay=0.00, vol=0.95, lp=7000),
    "hushed":  dict(f0=1.02, fm=1.06, speed=1.10, breath=0.30, gravel=0.0, shimmer=0.0, echo=0.30, wet=0.0, crackle=0.0, whisper=0.62, delay=0.07, vol=0.62, lp=7500),
}

# category: list of segments (vowel or "h"/"f"/"s" breath, seconds, pitch from->to (x f0), loudness)
DESIGN = {
    "hurt_light":   [("h", 0.03, 1.0, 1.0, 0.4), ("ae", 0.18, 1.18, 0.92, 0.7)],
    "hurt_heavy":   [("h", 0.08, 1.0, 1.0, 0.7), ("a", 0.42, 1.35, 0.85, 1.0), ("h", 0.10, 1.0, 1.0, 0.5)],
    "death":        [("a", 0.55, 1.15, 0.95, 0.9), ("o", 0.70, 0.95, 0.62, 0.7), ("h", 0.35, 1.0, 1.0, 0.35)],
    "attack_light": [("h", 0.04, 1.0, 1.0, 0.5), ("uh", 0.13, 1.05, 1.15, 0.8)],
    "attack_heavy": [("h", 0.05, 1.0, 1.0, 0.6), ("a", 0.38, 1.25, 1.05, 1.0), ("ae", 0.08, 1.05, 0.9, 0.7)],
    "dodge":        [("f", 0.22, 1.0, 1.0, 0.55)],
    "land":         [("u", 0.10, 0.95, 0.85, 0.7), ("f", 0.08, 1.0, 1.0, 0.4)],
    "jump":         [("h", 0.03, 1.0, 1.0, 0.4), ("u", 0.11, 1.05, 1.2, 0.65)],
    "mine":         [("uh", 0.16, 1.0, 0.92, 0.6), ("h", 0.05, 1.0, 1.0, 0.3)],
    "level_up":     [("h", 0.04, 1.0, 1.0, 0.5), ("a", 0.22, 1.1, 1.25, 0.9), ("a", 0.10, 0.9, 0.9, 0.2),
                     ("e", 0.30, 1.3, 1.45, 1.0)],
    "boss_taunt":   [("uh", 0.14, 1.1, 1.15, 0.9), ("o", 0.18, 1.2, 1.3, 1.0), ("a", 0.32, 1.35, 1.05, 1.0)],
    "idle_breath":  [("s", 0.45, 1.0, 1.0, 0.22), ("h", 0.50, 1.0, 1.0, 0.18)],
    "idle_sigh":    [("h", 0.10, 1.0, 1.0, 0.3), ("a", 0.65, 0.95, 0.72, 0.35), ("h", 0.40, 1.0, 1.0, 0.25)],
}

SYLLABLES = [("b", "a"), ("d", "o"), ("m", "e"), ("l", "a"), ("k", "u"), ("n", "i"), ("r", "o"), ("t", "e")]


def rng_for(*keys):
    """Deterministic per-file seed (never Python's salted hash())."""
    import zlib
    return np.random.default_rng(zlib.crc32(("vortex|" + "|".join(keys)).encode()))


def resonator(x, f, bw):
    """Two-pole resonator (formant)."""
    r = math.exp(-math.pi * bw / SR)
    c = 2 * r * math.cos(2 * math.pi * f / SR)
    y = np.zeros_like(x)
    y1 = y2 = 0.0
    g = (1 - r) * 4.0
    for n in range(len(x)):
        v = g * x[n] + c * y1 - r * r * y2
        y[n] = v
        y2, y1 = y1, v
    return y


def lowpass(x, fc):
    a = math.exp(-2 * math.pi * fc / SR)
    y = np.zeros_like(x)
    p = 0.0
    for n in range(len(x)):
        p = (1 - a) * x[n] + a * p
        y[n] = p
    return y


def highpass(x, fc):
    return x - lowpass(x, fc)


def segment(kind, dur, p0, p1, loud, f0, fm, rc, rng):
    n = max(1, int(dur * SR))
    t = np.arange(n) / SR
    env = np.minimum(1.0, t / 0.015) * np.minimum(1.0, (dur - t) / 0.04).clip(0, 1)
    env = env * loud
    noise = rng.standard_normal(n)
    if kind in ("h", "f", "s"):
        src = noise
        if kind == "f":
            out = highpass(src, 1800) * 0.5
        elif kind == "s":
            out = lowpass(highpass(src, 600), 2600) * 0.45
        else:
            out = resonator(src, 1100 * fm, 900) * 0.25 + resonator(src, 2400 * fm, 1200) * 0.12
        return out * env * 0.8
    # voiced: glottal pulse train with vibrato, jitter
    pitch = f0 * (p0 + (p1 - p0) * (t / max(dur, 1e-3)))
    pitch = pitch * (1 + 0.012 * np.sin(2 * math.pi * 5.2 * t)) * (1 + 0.006 * rng.standard_normal(n).cumsum() / max(n, 1) ** 0.5)
    phase = np.cumsum(pitch / SR)
    saw = 2 * (phase % 1.0) - 1
    src = saw - lowpass(saw, 60) * 0.5
    if rc["gravel"]:
        fry = 0.5 + 0.5 * np.sign(np.sin(2 * math.pi * pitch * 0.5 * t))
        src = src * (1 - rc["gravel"] * 0.6 + rc["gravel"] * 0.6 * fry)
    breath = rc["breath"] + rc["whisper"]
    src = src * (1 - min(breath, 0.9)) + noise * min(breath, 0.9) * 0.9
    F = VOWELS.get(kind, VOWELS["uh"])
    out = (resonator(src, F[0] * fm, 90) * 1.0 + resonator(src, F[1] * fm, 120) * 0.6
           + resonator(src, F[2] * fm, 160) * 0.3)
    if rc["shimmer"]:
        out = out + rc["shimmer"] * 0.18 * (np.sin(2 * math.pi * np.cumsum(pitch * 2) / SR)
                                            + 0.6 * np.sin(2 * math.pi * np.cumsum(pitch * 3) / SR))
    return out * env


def colour(x, rc, rng):
    n = len(x)
    x = x / (np.max(np.abs(x)) + 1e-9) * 0.7      # a known level before any saturation
    if rc["wet"]:
        t = np.arange(n) / SR
        x = x * (1 - rc["wet"] * 0.35 * (0.5 + 0.5 * np.sin(2 * math.pi * 9 * t)))
        pops = np.zeros(n)
        for k in rng.integers(0, max(n - 400, 1), size=int(6 * rc["wet"] * n / SR) + 1):
            m = min(300, n - k)
            pops[k:k + m] += np.sin(np.linspace(0, math.pi * 6, m)) * np.linspace(1, 0, m) * 0.25
        x = x + lowpass(pops, 900) * rc["wet"]
    if rc["crackle"]:
        clicks = np.zeros(n)
        idx = rng.integers(0, n, size=int(40 * rc["crackle"] * n / SR) + 1)
        clicks[idx] = rng.uniform(-1, 1, size=len(idx)) * 0.6
        x = x + highpass(clicks, 2000) * rc["crackle"]
        x = np.tanh(x * (1 + rc["crackle"] * 1.5)) / (1 + rc["crackle"] * 0.5)
    if rc["gravel"]:
        x = np.tanh(x * (1 + rc["gravel"]))
    x = lowpass(x, rc["lp"])
    if rc["whisper"]:
        x = highpass(x, 220)
    if rc["echo"]:
        out = np.concatenate([x, np.zeros(int(0.32 * SR))])
        for d, g in ((0.09, 0.45), (0.18, 0.25), (0.29, 0.12)):
            k = int(d * SR)
            out[k:k + n] += x * g * rc["echo"] * 1.6
        x = out
    if rc["delay"]:
        x = np.concatenate([np.zeros(int(rc["delay"] * SR)), x])
    return x


def render(race, gender, segments, seed_key):
    rc = RACE[race]
    f0g, fmg = GENDER[gender]
    f0 = f0g * rc["f0"]
    fm = fmg * rc["fm"]
    rng = rng_for(race, gender, seed_key)
    parts = [segment(k, d * rc["speed"], p0, p1, l, f0, fm, rc, rng) for (k, d, p0, p1, l) in segments]
    x = np.concatenate(parts) if parts else np.zeros(10)
    x = colour(x, rc, rng)
    peak = np.max(np.abs(x)) + 1e-9
    x = x / peak * 0.8 * rc["vol"]                # -2 dB headroom for the Vorbis encoder
    # trim the silent tail an echo leaves behind
    loud = np.nonzero(np.abs(x) > 0.01)[0]
    if len(loud):
        x = x[:min(len(x), loud[-1] + int(0.03 * SR))]
    fade = min(len(x), int(0.02 * SR))
    x[-fade:] *= np.linspace(1, 0, fade)
    return x.astype(np.float32)


def syllable(race, gender, k):
    cons, vow = SYLLABLES[k]
    segs = []
    if cons in ("b", "d", "k", "t"):
        segs.append(("h", 0.018, 1.0, 1.0, 0.5))
    elif cons in ("m", "n", "l", "r"):
        segs.append(("uh", 0.035, 1.0, 1.0, 0.45))
    segs.append((vow, 0.085, 1.02, 0.98, 0.8))
    return render(race, gender, segs, "syl%d" % k)


def write(path, x):
    import soundfile as sf
    os.makedirs(os.path.dirname(path), exist_ok=True)
    for _ in range(4):                            # Vorbis can overshoot on noisy sounds: re-encode quieter
        sf.write(path, x, SR, format="OGG", subtype="VORBIS")
        back, _sr = sf.read(path)
        peak = float(np.max(np.abs(back))) if len(back) else 0.0
        if peak <= 0.95:
            break
        x = (x * (0.9 / peak)).astype(np.float32)


def ambience(seconds=24.0):
    """Creation-screen bed (brief §14 'Who climbs out of the dark?'): a distant
    low hum that swells and fades, water drips in a cave, and now and then a slow
    breath. Seamless loop: every element wraps around the end."""
    n = int(seconds * SR)
    t = np.arange(n) / SR
    rng = rng_for("ambience", "creation")
    # the hum: 55 Hz + harmonics, slow swell on a period that divides the loop
    swell = 0.55 + 0.45 * np.sin(2 * math.pi * t / (seconds / 2) - math.pi / 2)
    hum = (np.sin(2 * math.pi * 55 * t) * 0.5 + np.sin(2 * math.pi * 82.5 * t) * 0.22
           + np.sin(2 * math.pi * 110 * t + 0.6 * np.sin(2 * math.pi * 0.25 * t)) * 0.14)
    hum = hum * swell * 0.20
    # air: band-limited noise, very quiet
    air = lowpass(highpass(rng.standard_normal(n), 200), 900) * 0.05
    # drips: decaying resonant pings, wrapping at the loop point
    drips = np.zeros(n)
    for _ in range(int(seconds / 1.6)):
        k = int(rng.integers(0, n))
        f = float(rng.uniform(900, 1700))
        m = int(0.45 * SR)
        idx = (k + np.arange(m)) % n
        tt = np.arange(m) / SR
        ping = np.sin(2 * math.pi * f * tt * (1 + 0.25 * np.exp(-tt * 30))) * np.exp(-tt * 11) * float(rng.uniform(0.10, 0.22))
        drips[idx] += ping
        # a softer echo of the drip
        e = (idx + int(0.21 * SR)) % n
        drips[e] += ping * 0.3
    # breath: two slow filtered-noise breaths per loop
    breath = np.zeros(n)
    for start in (0.28, 0.78):
        k = int(start * n)
        m = int(2.6 * SR)
        idx = (k + np.arange(m)) % n
        env = np.sin(np.linspace(0, math.pi, m)) ** 2
        breath[idx] += lowpass(highpass(rng.standard_normal(m), 300), 1400) * env * 0.05
    x = hum + air + drips + breath
    x = x / (np.max(np.abs(x)) + 1e-9) * 0.6
    return x.astype(np.float32)


def build(project):
    write(os.path.join(project, "assets", "audio", "ambient", "creation_dark.ogg"), ambience())
    base = os.path.join(project, "assets", "audio", "voice", "player")
    n = 0
    for r in RACES:
        for g in GENDERS:
            for c in CATEGORIES:
                write(os.path.join(base, "%s_%s_%s.ogg" % (r, g, c)), render(r, g, DESIGN[c], c))
                n += 1
            for k in range(len(SYLLABLES)):
                write(os.path.join(base, "speech", "%s_%s_syl%d.ogg" % (r, g, k)), syllable(r, g, k))
                n += 1
    print("voicesmith: %d voice files -> %s (+ assets/audio/ambient/creation_dark.ogg)" % (n, base))


VOICE_TEXT = {
    "human": "neutral, familiar, warm, the baseline; plain speaking voice, unhurried",
    "hollin": "deep, gravelly, slow and resonant, like a voice heard through stone; a little vocal fry",
    "vessari": "light, clear and musical, slightly echoing as if in a crystal cave; notes ring a moment after",
    "murrow": "soft, wet and breathy, slightly gurgling; kind, a little hoarse",
    "cindrel": "hot, rough and quick, with a crackle in the throat like embers; clipped and forceful",
    "hushed": "hollow, thin, whisper-adjacent; slightly delayed, as if the sound arrives late",
}
GENDER_TEXT = {"male": "male, lower register, chest resonance", "female": "female, higher register, slightly brighter"}
CATEGORY_TEXT = {
    "hurt_light": "a small pained 'ah' or 'ugh', a quick inhale", "hurt_heavy": "real pain, a gasping cry",
    "death": "a long, final dying breath that fades out", "attack_light": "a short effort grunt",
    "attack_heavy": "a real battle yell", "dodge": "a quick breath out while rolling", "land": "a small 'oof' on landing",
    "jump": "a small effort sound on a jump", "mine": "an effort sound per pickaxe swing",
    "level_up": "a triumphant, joyful shout", "boss_taunt": "a competitive challenge shout",
    "idle_breath": "a subtle calm breath, barely audible", "idle_sigh": "a rare quiet sigh",
}


def prompts(path):
    lines = ["# Vortex player voice prompts (156) — tasks 15g / 15h", "",
             "Placeholder audio ships from `voicesmith.py`. For real voices, record or generate each line below "
             "and save it under the same file name in `assets/audio/voice/player/` (OGG Vorbis, mono, 22-48 kHz, "
             "peak -3 dB, 0.1-1.5 s, no music, no words unless the category says so). Nothing in code changes.", "",
             "Template: *Non-verbal game character vocalization, [race voice], [gender voice], [category]. Dry studio "
             "recording, no reverb (the game adds none except where the race voice says so), no background noise.*", ""]
    for r in RACES:
        for g in GENDERS:
            lines.append("## %s %s" % (r.capitalize(), g))
            lines.append("Voice: %s; %s." % (VOICE_TEXT[r], GENDER_TEXT[g]))
            lines.append("")
            lines.append("| File | Prompt |")
            lines.append("|---|---|")
            for c in CATEGORIES:
                lines.append("| `%s_%s_%s.ogg` | Non-verbal game character vocalization, %s, %s: %s. |" % (
                    r, g, c, VOICE_TEXT[r].split(";")[0], GENDER_TEXT[g].split(",")[0], CATEGORY_TEXT[c]))
            lines.append("")
    lines += ["## Spoken lines (task 15h)", "",
              "Recipe used by the game: every spoken line is voiced by its race x gender voice set. Record the base "
              "lines ONCE per gender in a neutral voice (Human male / Human female), then derive the other races with "
              "these shifts (or record per race with the voice notes above):", "",
              "| Race | Pitch | Formant | Tempo | Effect |", "|---|---|---|---|---|"]
    for r in RACES:
        rc = RACE[r]
        fx = [k for k in ("gravel", "shimmer", "echo", "wet", "crackle", "whisper", "delay") if rc[k]]
        lines.append("| %s | x%.2f | x%.2f | x%.2f | %s |" % (r.capitalize(), rc["f0"], rc["fm"], 1 / rc["speed"],
                                                          ", ".join(fx) if fx else "none"))
    lines += ["", "Until those exist, PlayerSpeech plays a 'babble': 8 syllables per voice set "
              "(`speech/<race>_<gender>_syl0..7.ogg`), one per ~2 letters of the line, pitch rising on '?', "
              "lifted on '!', falling and slowing on '...'."]
    open(path, "w").write("\n".join(lines) + "\n")
    print("prompts ->", path)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--project", default=os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
    ap.add_argument("--prompts", default="")
    a = ap.parse_args()
    if a.prompts:
        prompts(a.prompts)
    else:
        build(a.project)
