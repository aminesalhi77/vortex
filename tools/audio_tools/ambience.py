"""Vortex ambience beds: seamless stereo loops. Events are placed with wrap-around and the
reverb is a circular convolution, so every loop point is invisible.
AMBIENCE id -> (fn(rng, seconds) -> (n, 2) array, seconds, bus, volume_db, where it plays)
"""
import numpy as np
import dsp
from dsp import SR, secs, env_ad, env_adsr, lp, hp, bp, resonator, sine_sweep, bell


# ------------------------------------------------------------- helpers ----
def bed(rng, n, lo, hi, lfo_sec=8.0, depth=0.5, order=2):
    """Filtered noise bed that loops: built circularly in the frequency domain."""
    spec = np.fft.rfft(rng.standard_normal(n))
    f = np.fft.rfftfreq(n, 1 / SR)
    shape = 1 / np.sqrt(1 + (lo / np.maximum(f, 1)) ** (2 * order)) / np.sqrt(1 + (f / hi) ** (2 * order))
    x = np.fft.irfft(spec * shape, n)
    x /= np.max(np.abs(x)) + 1e-9
    t = np.arange(n) / SR
    k = max(1, round(n / SR / lfo_sec))                      # whole cycles per loop
    return x * (1 - depth + depth * (0.5 + 0.5 * np.sin(2 * np.pi * k * t / (n / SR) + rng.uniform(0, 6))))


def slow_noise(rng, n, cycles=6):
    """Smooth random 0..1 curve that loops (sum of whole-cycle sines)."""
    t = np.arange(n) / n
    y = sum(np.sin(2 * np.pi * c * t + rng.uniform(0, 6)) / c for c in range(1, cycles + 1))
    return (y - y.min()) / (y.max() - y.min() + 1e-9)


def stereo_events(rng, n, count, make, spread=0.8):
    out = np.zeros((n, 2))
    for _ in range(count):
        x = make(rng)
        p = rng.uniform(-spread, spread)
        st = int(rng.uniform(0, n))
        dsp.place(out[:, 0], x * np.cos((p + 1) * np.pi / 4), st)
        dsp.place(out[:, 1], x * np.sin((p + 1) * np.pi / 4), st)
    return out


def loop_reverb(rng, x, sec=2.5, mix=0.35, bright=4000):
    """Circular stereo reverb: the tail wraps to the start, so the loop stays seamless."""
    n = len(x)
    irl, irr = dsp.stereo_ir(rng, min(sec, n / SR * 0.9), bright)
    out = x * (1 - mix)
    for ch, ir in ((0, irl), (1, irr)):
        h = np.zeros(n); h[:len(ir)] = ir
        out[:, ch] += np.fft.irfft(np.fft.rfft(x[:, ch]) * np.fft.rfft(h), n) * mix * 1.6
    return out


def st(x, width=0.0, rng=None):
    """Mono -> stereo, optionally with a tiny decorrelating delay."""
    if width and rng is not None:
        d = secs(0.011)
        return np.stack([x, np.roll(x, d)], axis=1)
    return np.stack([x, x], axis=1)


def drip(rng):
    f0 = rng.uniform(900, 2200)
    n = secs(0.25)
    return sine_sweep(f0 * 1.3, f0, 0.25) * env_ad(n, 0.001, 0.12, 6) * rng.uniform(0.2, 0.6)


def chirp_phrase(rng):
    base = rng.uniform(2600, 4800)
    notes = rng.integers(3, 8)
    out = np.zeros(secs(1.2)); pos = 0
    for _ in range(notes):
        d = rng.uniform(0.04, 0.09)
        c = sine_sweep(base * rng.uniform(0.85, 1.0), base * rng.uniform(1.05, 1.35), d)
        c = c * env_ad(len(c), 0.005, d, 4)
        seg = out[pos:pos + len(c)]; seg += c[:len(seg)]
        pos += secs(d + rng.uniform(0.01, 0.06))
        if pos >= len(out):
            break
    return out * rng.uniform(0.1, 0.3)


def cricket(rng):
    f = rng.uniform(4000, 4800); rate = rng.uniform(25, 35)
    n = secs(0.35); t = np.arange(n) / SR
    am = (np.sin(2 * np.pi * rate * t) > 0.3).astype(float)
    return np.sin(2 * np.pi * f * t) * am * env_adsr(n, 0.02, 0.05, 0.9, 0.05) * rng.uniform(0.05, 0.12)


def croak(rng):
    n = secs(rng.uniform(0.25, 0.45)); t = np.arange(n) / SR
    pulses = (np.sin(2 * np.pi * rng.uniform(18, 26) * t) > 0.6).astype(float)
    x = resonator(pulses * rng.standard_normal(n) * 0.5 + pulses, rng.uniform(350, 650), 6)
    return x * env_adsr(n, 0.02, 0.05, 0.8, 0.08) * rng.uniform(0.15, 0.35)


def chitter(rng):
    out = np.zeros(secs(0.6)); pos = 0
    for _ in range(rng.integers(4, 10)):
        ln = secs(0.006)
        c = bp(rng.standard_normal(ln), 2500, 6000) * env_ad(ln, 0.0005, 0.005, 6)
        seg = out[pos:pos + ln]; seg += c[:len(seg)]
        pos += secs(rng.uniform(0.02, 0.06))
        if pos >= len(out):
            break
    return out * rng.uniform(0.2, 0.5)


def crackle(rng):
    ln = secs(rng.uniform(0.002, 0.008))
    return hp(rng.standard_normal(ln), 1500) * env_ad(ln, 0.0003, ln / SR, 6) * rng.uniform(0.1, 0.5)


def lava_pop(rng):
    d = rng.uniform(0.08, 0.2); n = secs(d)
    b = sine_sweep(rng.uniform(60, 120), rng.uniform(200, 400), d) * env_ad(n, 0.005, d, 4)
    return lp(b, 1200) * rng.uniform(0.3, 0.8)


def distant_thud(rng):
    n = secs(1.2)
    x = sine_sweep(rng.uniform(70, 100), 35, 1.2) * env_ad(n, 0.01, 0.7, 4)
    return lp(x + lp(rng.standard_normal(n), 200) * env_ad(n, 0.01, 0.6, 4) * 0.5, 300) * rng.uniform(0.3, 0.7)


def creak(rng):
    d = rng.uniform(0.5, 1.1); n = secs(d)
    f = np.geomspace(rng.uniform(140, 220), rng.uniform(100, 180), n) * (1 + 0.05 * np.sin(2 * np.pi * rng.uniform(8, 14) * np.arange(n) / SR))
    saw = 2 * ((np.cumsum(f) / SR) % 1) - 1
    return bp(saw, 300, 2200) * env_adsr(n, 0.15, 0.1, 0.6, 0.3) * rng.uniform(0.05, 0.12)


def pick_tap(rng):
    n = secs(0.3)
    x = sum(np.sin(2 * np.pi * f * np.arange(n) / SR) * env_ad(n, 0.001, 0.15, 5) * g for f, g in [(1900, .5), (2900, .3)])
    return bp(x + rng.standard_normal(n) * env_ad(n, 0.0005, 0.01, 6), 800, 5000) * 0.08


# ----------------------------------------------------------- ambiences ----
def a_wind(lo, hi, howl=False, gust=0.6):
    def f(rng, sec):
        n = secs(sec)
        x = bed(rng, n, lo, hi, 9, gust)
        g = slow_noise(rng, n, 5)
        x = x * (0.35 + 0.65 * g)
        out = np.stack([x, np.roll(x, secs(0.37))], axis=1)
        if howl:
            t = np.arange(n) / SR
            k = round(sec / 10)
            fc = 520 + 260 * np.sin(2 * np.pi * k * t / sec)
            w = np.zeros(n); src = bed(rng, n, 200, 3000, 10, 0.0)
            hop = 2048
            for i in range(0, n, hop):
                seg = src[i:i + hop * 2]
                w[i:i + len(seg)] += resonator(seg, fc[i], 30) * np.hanning(len(seg))
            w = w / (np.max(np.abs(w)) + 1e-9) * g * 0.5
            out += np.stack([w, np.roll(w, secs(0.2))], axis=1)
        return out
    return f


def a_verdant(rng, sec):
    n = secs(sec)
    wind = a_wind(150, 1800, gust=0.5)(rng, sec) * 0.5
    birds = stereo_events(rng, n, int(sec / 2.5), chirp_phrase, 0.9)
    leaves = st(bed(rng, n, 2500, 9000, 7, 0.7) * 0.08)
    return loop_reverb(rng, wind + birds + leaves, 1.2, 0.2, 6000)


def a_wildwood(rng, sec):
    n = secs(sec)
    wind = a_wind(120, 1400, gust=0.7)(rng, sec) * 0.45
    leaves = st(bed(rng, n, 1800, 8000, 6, 0.8) * 0.18 * (0.4 + 0.6 * slow_noise(rng, n, 4)))
    birds = stereo_events(rng, n, int(sec / 5), chirp_phrase, 0.9) * 0.7
    knock = stereo_events(rng, n, 3, lambda r: lp(r.standard_normal(secs(0.05)), 900) * env_ad(secs(0.05), 0.001, 0.03, 6) * 0.2)
    return loop_reverb(rng, wind + leaves + birds + knock, 2.0, 0.3, 5000)


def a_night(rng, sec):
    n = secs(sec)
    crickets = stereo_events(rng, n, int(sec * 2.2), cricket, 1.0)
    wind = a_wind(100, 900, gust=0.4)(rng, sec) * 0.25
    return loop_reverb(rng, crickets + wind, 1.0, 0.2, 7000)


def a_dunes(rng, sec):
    n = secs(sec)
    wind = a_wind(300, 4500, gust=0.7)(rng, sec) * 0.6
    sand = st(bed(rng, n, 3000, 12000, 5, 0.9) * 0.12 * slow_noise(rng, n, 6), 1, rng)
    return loop_reverb(rng, wind + sand, 1.0, 0.1, 8000)


def a_frost(rng, sec):
    return a_wind(200, 2500, howl=True, gust=0.6)(rng, sec) * 0.7


def a_mirefen(rng, sec):
    n = secs(sec)
    frogs = stereo_events(rng, n, int(sec * 0.9), croak, 0.9)
    insects = stereo_events(rng, n, int(sec * 1.2), cricket, 1.0) * 0.5
    water = st(bed(rng, n, 200, 1500, 6, 0.5) * 0.15)
    drips = stereo_events(rng, n, int(sec / 2), drip) * 0.3
    return loop_reverb(rng, frogs + insects + water + drips, 1.5, 0.25, 5000)


def a_crag(rng, sec):
    n = secs(sec)
    wind = a_wind(100, 1600, howl=True, gust=0.8)(rng, sec) * 0.6
    stones = stereo_events(rng, n, 4, lambda r: dsp.grains(r, 0.6, 8, 800, 5000) * 0.15)
    return loop_reverb(rng, wind + stones, 3.0, 0.3, 4000)


def a_ocean(rng, sec):
    n = secs(sec); t = np.arange(n) / SR
    k = round(sec / 7.5)
    swell = (0.5 + 0.5 * np.sin(2 * np.pi * k * t / sec)) ** 2
    surf = bed(rng, n, 100, 1200, 9, 0.0) * swell
    foam = bed(rng, n, 1500, 9000, 9, 0.0) * np.roll(swell, secs(0.6)) ** 2 * 0.4
    gulls = stereo_events(rng, n, 2, lambda r: sine_sweep(r.uniform(1500, 1900), r.uniform(900, 1100), 0.5) * env_adsr(secs(0.5), 0.05, 0.1, 0.6, 0.2) * 0.06)
    x = np.stack([surf + foam, np.roll(surf + foam, secs(0.3))], axis=1)
    return loop_reverb(rng, x + gulls, 1.5, 0.2, 6000)


def a_sky(rng, sec):
    n = secs(sec)
    wind = a_wind(400, 5000, gust=0.5)(rng, sec) * 0.35
    shimmer = stereo_events(rng, n, int(sec / 4), lambda r: bell(r.choice([1318.5, 1760, 1975.5, 2637]), 2.0) * 0.05)
    return loop_reverb(rng, wind + shimmer, 3.0, 0.35, 8000)


def a_space(rng, sec):
    n = secs(sec); t = np.arange(n) / SR
    hum = sum(np.sin(2 * np.pi * f * t) * g for f, g in [(55, 0.05), (82.5, 0.03)]) * (0.6 + 0.4 * slow_noise(rng, n, 3))
    stars = stereo_events(rng, n, int(sec / 2.5), lambda r: bell(r.uniform(2500, 5000), 1.5) * 0.04)
    return loop_reverb(rng, st(hum) + stars, 4.0, 0.5, 9000)


def a_cave(rng, sec):
    n = secs(sec)
    air = st(bed(rng, n, 60, 500, 10, 0.4) * 0.15)
    drips = stereo_events(rng, n, int(sec / 1.6), drip)
    return loop_reverb(rng, air + drips, 3.0, 0.45, 3500)


def a_stonebeds(rng, sec):
    n = secs(sec)
    base = a_cave(rng, sec) * 0.8
    thuds = np.zeros((n, 2))
    period = sec / round(sec / 2.0)                 # steady distant pulse every ~2 s
    for i in range(round(sec / period)):
        x = distant_thud(rng)
        dsp.place(thuds[:, 0], x, secs(i * period)); dsp.place(thuds[:, 1], x * 0.9, secs(i * period) + 200)
    return base + loop_reverb(rng, thuds, 3.5, 0.5, 1500) * 0.7


def a_mines(rng, sec):
    n = secs(sec)
    return a_cave(rng, sec) * 0.7 + loop_reverb(rng, stereo_events(rng, n, 5, creak) + stereo_events(rng, n, 6, pick_tap), 3.0, 0.5, 4000)


def a_silkveil(rng, sec):
    n = secs(sec)
    skitter = stereo_events(rng, n, int(sec / 1.5), lambda r: chitter(r) * 0.35)
    return a_cave(rng, sec) * 0.6 + loop_reverb(rng, skitter, 1.5, 0.3, 6000)


def a_crystal(rng, sec):
    n = secs(sec); t = np.arange(n) / SR
    drone = np.zeros(n)
    for f0, g in [(55.0, 1.0), (82.41, 0.6), (110.0, 0.4), (164.81, 0.25)]:
        for det in (-0.3, 0.3):
            drone += g * np.sin(2 * np.pi * (f0 + det) * t + rng.uniform(0, 6.28))
    drone = lp(drone, 900) * (0.55 + 0.45 * slow_noise(rng, n, 3))
    drone /= np.max(np.abs(drone))
    penta = [659.3, 740.0, 880.0, 987.8, 1108.7, 1318.5, 1480.0, 1760.0]
    chimes = stereo_events(rng, n, int(sec), lambda r: bell(r.choice(penta), r.uniform(2.0, 3.0)) * r.uniform(0.15, 0.45))
    return loop_reverb(rng, st(drone * 0.5) + chimes, 3.5, 0.45, 4500)


def a_fungal(rng, sec):
    n = secs(sec)
    wet = st(bed(rng, n, 80, 700, 7, 0.5) * 0.2)
    drips = stereo_events(rng, n, int(sec / 1.1), lambda r: lp(drip(r), 2500) * 1.3)
    chit = stereo_events(rng, n, int(sec / 3), chitter) * 0.5
    bubbles = stereo_events(rng, n, int(sec / 2), lambda r: lp(sine_sweep(r.uniform(150, 300), r.uniform(500, 900), 0.08) * env_ad(secs(0.08), 0.005, 0.07, 5), 1500) * 0.15)
    return loop_reverb(rng, wet + drips + chit + bubbles, 2.5, 0.4, 3000)


def a_glowcap(rng, sec):
    n = secs(sec)
    return a_fungal(rng, sec) * 0.7 + loop_reverb(rng, stereo_events(rng, n, int(sec / 3), lambda r: bell(r.choice([523.3, 622.3, 784.0, 932.3]), 2.5) * 0.08), 3.0, 0.5, 5000)


def a_ash(rng, sec):
    n = secs(sec)
    rumble = st(bed(rng, n, 25, 160, 9, 0.6) * 0.6)
    crack = stereo_events(rng, n, int(sec * 3), crackle)
    roar = stereo_events(rng, n, 2, lambda r: lp(r.standard_normal(secs(4)), 250) * env_adsr(secs(4), 1.5, 0.5, 0.6, 1.5) * 0.4)
    return loop_reverb(rng, rumble + crack + roar, 3.0, 0.4, 2500)


def a_lava(rng, sec):
    n = secs(sec)
    bubbling = stereo_events(rng, n, int(sec * 2.5), lava_pop)
    rumble = st(bed(rng, n, 25, 140, 7, 0.4) * 0.5)
    hiss = st(bed(rng, n, 3000, 9000, 5, 0.7) * 0.05)
    return loop_reverb(rng, bubbling + rumble + hiss, 1.5, 0.3, 3000)


def a_mouth(rng, sec):
    """'Silence + a single sustained note' (VISION 5.1)."""
    n = secs(sec); t = np.arange(n) / SR
    k = max(1, round(sec / 20))
    swell = (0.5 - 0.5 * np.cos(2 * np.pi * k * t / sec)) ** 1.5
    note = (np.sin(2 * np.pi * 55 * t) + 0.25 * np.sin(2 * np.pi * 110.4 * t) + 0.08 * np.sin(2 * np.pi * 164.6 * t)) * swell * 0.4
    air = bed(rng, n, 40, 300, 12, 0.3) * 0.03
    return loop_reverb(rng, st(note + air), 5.0, 0.55, 1500)


def a_hum_rift(rng, sec):
    n = secs(sec); t = np.arange(n) / SR
    hum = sum(np.sin(2 * np.pi * f * t + rng.uniform(0, 6)) * g for f, g in [(41.2, 1), (41.7, 0.8), (61.8, 0.4), (123.6, 0.2), (247.2, 0.05)])
    shimmer = stereo_events(rng, n, int(sec / 2), lambda r: dsp.fm_bell(r.uniform(700, 1400), 2.5, 1.41, 3.0) * 0.06)
    return loop_reverb(rng, st(hum * 0.3) + shimmer, 3.0, 0.4, 3000)


def a_underwater(rng, sec):
    n = secs(sec)
    body = st(bed(rng, n, 30, 350, 6, 0.5) * 0.5)
    bub = stereo_events(rng, n, int(sec * 1.5), lambda r: lp(sine_sweep(r.uniform(300, 700), r.uniform(900, 1800), 0.05) * env_ad(secs(0.05), 0.002, 0.05, 5), 2000) * 0.2)
    return loop_reverb(rng, body + bub, 2.0, 0.4, 1200)


def a_rain(rng, sec):
    n = secs(sec)
    bed_ = st(bed(rng, n, 400, 7000, 8, 0.25) * 0.5, 1, rng)
    drops = stereo_events(rng, n, int(sec * 60), lambda r: hp(r.standard_normal(secs(0.004)), 2500) * r.uniform(0.05, 0.25), 1.0)
    return loop_reverb(rng, bed_ + drops, 1.0, 0.2, 8000)


def a_well(rng, sec):
    n = secs(sec); t = np.arange(n) / SR
    k = max(1, round(sec / 6))
    pulse = 0.6 + 0.4 * np.sin(2 * np.pi * k * t / sec)
    x = sum(np.sin(2 * np.pi * f * t + rng.uniform(0, 6)) * g for f, g in [(41.2, 1), (61.7, 0.5), (82.4, 0.4), (123.5, 0.15)]) * pulse
    return loop_reverb(rng, st(x * 0.4), 4.0, 0.5, 2000)


AMBIENCE = {
    # surface (day); crossfade with ambience_night by time of day
    "verdant_day": (a_verdant, 40, "Ambience", -8, "Verdant Hills by day"),
    "wildwood": (a_wildwood, 40, "Ambience", -8, "Wildwood"),
    "night_crickets": (a_night, 30, "Ambience", -10, "any grassy surface at night"),
    "dunes_wind": (a_dunes, 36, "Ambience", -9, "Sunwrack Dunes"),
    "frost_wind": (a_frost, 40, "Ambience", -9, "Frostreach"),
    "mirefen": (a_mirefen, 40, "Ambience", -8, "Mirefen"),
    "crag_wind": (a_crag, 40, "Ambience", -9, "Greyspire Crags"),
    "ocean_waves": (a_ocean, 45, "Ambience", -8, "Saltmarch Coast"),
    "sky_wind": (a_sky, 40, "Ambience", -10, "Sky Islands"),
    "space": (a_space, 40, "Ambience", -12, "Space layer"),
    # underground
    "cave_drips": (a_cave, 36, "Ambience", -9, "Topsoil caves, Rootways, any cave without its own bed"),
    "stonebeds_pulse": (a_stonebeds, 36, "Ambience", -9, "Stoneworks, Granite Deeps, Echo Chasms"),
    "old_mines": (a_mines, 40, "Ambience", -9, "Old Mines, Hollow Roots"),
    "silkveil": (a_silkveil, 32, "Ambience", -9, "Silkveil Nests, Bone Pits"),
    "crystal_resonance": (a_crystal, 36, "Ambience", -8, "Crystal Caverns regions, Rime Caverns"),
    "fungal_wet": (a_fungal, 36, "Ambience", -8, "Mycelial Wastes, Rot Marsh, Chitin Hive, Drowned Hollows"),
    "glowcap": (a_glowcap, 36, "Ambience", -8, "Glowcap Forest"),
    "ash_rumble": (a_ash, 40, "Ambience", -8, "Ash Halls regions"),
    "lava_bubbling": (a_lava, 30, "Ambience", -8, "near lava; Magma Sea"),
    "mouth_note": (a_mouth, 40, "Ambience", -6, "The Mouth (single sustained note)"),
    "hum_rift": (a_hum_rift, 32, "Ambience", -8, "inside a Hum Rift"),
    "well_hum": (a_well, 30, "Ambience", -6, "near one of the Nine Wells"),
    # weather / states
    "rain": (a_rain, 30, "Ambience", -7, "rain (surface)"),
    "underwater": (a_underwater, 30, "Ambience", -6, "player's head under water (also low-pass the SFX bus)"),
}
