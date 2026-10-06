"""Vortex sound effects. Each entry: id -> (function(rng, k) -> mono array, variants, bus, volume_db, note).

k is the variant index (0..variants-1); functions also draw small random changes from rng,
so variants differ in pitch, timing and texture while staying the same sound.
"""
import numpy as np
import dsp
from dsp import SR, secs, env_ad, env_adsr, lp, hp, bp, resonator, noise, sine_sweep, bell, grains, voice


def _add(buf, x, start):
    seg = buf[start:start + len(x)]
    seg += x[:len(seg)]


def _p(rng, base, spread=0.06):
    return base * (1 + rng.uniform(-spread, spread))


# ------------------------------------------------------------ mining ------
def pick_stone(rng, k):
    n = secs(0.4)
    click = bp(noise(rng, n), 2500, 6500) * env_ad(n, 0.001, 0.03, 6)
    ring = sum(np.sin(2 * np.pi * _p(rng, f) * dsp.tline(0.4)) * env_ad(n, 0.001, 0.22, 5) * g
               for f, g in [(1870, .5), (2950, .3), (4100, .15)])
    body = np.sin(2 * np.pi * _p(rng, 160) * dsp.tline(0.4)) * env_ad(n, 0.002, 0.08, 6)
    return dsp.reverb(rng, click * 1.2 + ring * 0.3 + body * 0.8, 0.5, 0.15)


def pick_dirt(rng, k):
    n = secs(0.25)
    thud = np.sin(2 * np.pi * _p(rng, 95) * dsp.tline(0.25)) * env_ad(n, 0.002, 0.07, 6)
    crumb = lp(noise(rng, n), _p(rng, 900)) * env_ad(n, 0.003, 0.12, 5)
    return thud + crumb * 0.9


def pick_sand(rng, k):
    n = secs(0.25)
    return dsp.mix((bp(noise(rng, n), 800, 5000) * env_ad(n, 0.004, 0.15, 4), 0.7), (pick_dirt(rng, k), 0.4))


def pick_wood(rng, k):
    n = secs(0.3)
    knock = sum(resonator(noise(rng, n) * env_ad(n, 0.0005, 0.01, 6), _p(rng, f), 18) * g
                for f, g in [(420, 1.0), (980, 0.6), (1650, 0.3)])
    return knock * 4 + bp(noise(rng, n), 1500, 5000) * env_ad(n, 0.001, 0.02, 6) * 0.5


def pick_ore(rng, k):
    x = pick_stone(rng, k)
    n = secs(0.8)
    ring = dsp.metal_hit(rng, 0.8, _p(rng, 880, 0.04)) * 0.6
    out = np.zeros(max(len(x), n)); out[:len(x)] += x; out[:n] += ring
    return out


def pick_crystal(rng, k):
    n = secs(0.9)
    tink = sum(bell(_p(rng, f, 0.03), 0.9) * g for f, g in [(2093, 0.6), (3136, 0.4)])
    return dsp.reverb(rng, tink + bp(noise(rng, n), 4000, 10000) * env_ad(n, 0.0005, 0.01, 6) * 0.4, 0.8, 0.3, 7000)


def break_stone(rng, k):
    x = grains(rng, 0.6, 38, 600, 5000)
    x += np.sin(2 * np.pi * _p(rng, 120) * dsp.tline(0.6)) * env_ad(secs(0.6), 0.002, 0.1, 5) * 0.8
    return dsp.reverb(rng, x, 0.5, 0.15)


def break_dirt(rng, k):
    n = secs(0.45)
    x = lp(noise(rng, n), _p(rng, 1200)) * env_ad(n, 0.004, 0.3, 4)
    x += grains(rng, 0.45, 14, 200, 1500, (0.02, 0.06)) * 0.6
    x += np.sin(2 * np.pi * 80 * dsp.tline(0.45)) * env_ad(n, 0.002, 0.08, 5) * 0.7
    return x


def break_sand(rng, k):
    n = secs(0.5)
    return dsp.mix((bp(noise(rng, n), 600, 6000) * env_adsr(n, 0.01, 0.1, 0.5, 0.3), 0.8), (break_dirt(rng, k), 0.4))


def break_wood(rng, k):
    n = secs(0.6)
    crack = bp(noise(rng, n), 900, 4000) * env_ad(n, 0.0005, 0.06, 6)
    splinter = grains(rng, 0.6, 18, 1200, 6000, (0.005, 0.02))
    body = sum(resonator(noise(rng, n) * env_ad(n, 0.0005, 0.02, 6), _p(rng, f), 12) * g for f, g in [(300, 1), (700, .5)]) * 3
    return crack + splinter * 0.8 + body


def break_ore(rng, k):
    x = break_stone(rng, k)
    m = dsp.metal_hit(rng, 1.0, _p(rng, 660)) * 0.7
    out = np.zeros(max(len(x), len(m))); out[:len(x)] += x; out[:len(m)] += m
    return out


def break_crystal(rng, k):
    n = secs(1.4)
    x = np.zeros(n)
    for i in range(9):
        st = secs(rng.uniform(0, 0.25))
        b = bell(rng.choice([1760, 2093, 2349, 2637, 3136, 3520]), 1.0) * rng.uniform(0.2, 0.6)
        x[st:st + len(b)] += b[: n - st]
    x += hp(noise(rng, n), 5000) * env_ad(n, 0.001, 0.15, 5) * 0.4
    return dsp.reverb(rng, x, 1.2, 0.3, 8000)


def break_plant(rng, k):
    n = secs(0.35)
    return bp(noise(rng, n), 1500, 8000) * env_adsr(n, 0.01, 0.05, 0.5, 0.2) * 0.6 + grains(rng, 0.35, 10, 2000, 8000, (0.005, 0.02)) * 0.5


def place_stone(rng, k):
    n = secs(0.2)
    return np.sin(2 * np.pi * _p(rng, 140) * dsp.tline(0.2)) * env_ad(n, 0.001, 0.06, 6) + bp(noise(rng, n), 1000, 4000) * env_ad(n, 0.0005, 0.02, 6) * 0.7


def place_dirt(rng, k):
    n = secs(0.18)
    return lp(noise(rng, n), 800) * env_ad(n, 0.002, 0.08, 5) + np.sin(2 * np.pi * 90 * dsp.tline(0.18)) * env_ad(n, 0.002, 0.05, 6) * 0.6


def place_wood(rng, k):
    return pick_wood(rng, k) * 0.9


def tree_fall(rng, k):
    n = secs(2.2)
    t = dsp.tline(2.2)
    creak = np.zeros(n)
    m = secs(0.9)
    f = np.geomspace(_p(rng, 180), _p(rng, 120), m) * (1 + 0.05 * np.sin(2 * np.pi * 9 * np.arange(m) / SR))
    saw = 2 * ((np.cumsum(f) / SR) % 1) - 1
    creak[:m] = bp(saw, 300, 2500) * env_adsr(m, 0.1, 0.2, 0.7, 0.3) * 0.5
    crash = np.zeros(n); st = secs(1.0)
    c = lp(noise(rng, n - st), 1500) * env_ad(n - st, 0.002, 0.6, 4) + grains(rng, (n - st) / SR, 30, 500, 5000)[: n - st] * 0.6
    c += np.sin(2 * np.pi * 60 * np.arange(n - st) / SR) * env_ad(n - st, 0.002, 0.3, 4)
    crash[st:] = c
    rustle = bp(noise(rng, n), 2000, 9000) * np.clip((t - 0.7) * 3, 0, 1) * env_ad(n, 0.8, 1.2, 3) * 0.3
    return dsp.reverb(rng, creak + crash + rustle, 1.0, 0.15)


def door(rng, opening):
    n = secs(0.6)
    m = secs(0.4)
    f = np.geomspace(_p(rng, 220 if opening else 300), _p(rng, 330 if opening else 200), m)
    saw = 2 * ((np.cumsum(f * (1 + 0.04 * np.sin(2 * np.pi * 14 * np.arange(m) / SR))) / SR) % 1) - 1
    x = np.zeros(n); x[:m] = bp(saw, 400, 2200) * env_adsr(m, 0.05, 0.1, 0.6, 0.15) * 0.4
    thud = pick_wood(rng, 0); st = secs(0.38 if not opening else 0.0)
    x[st:st + len(thud)] += thud[: n - st] * (1.0 if not opening else 0.4)
    return x


def chest(rng, opening):
    x = door(rng, opening) * 0.7
    latch = dsp.metal_hit(rng, 0.3, _p(rng, 1400)) * 0.25
    out = np.zeros(max(len(x), len(latch))); out[:len(x)] += x; out[:len(latch)] += latch
    if opening:
        sparkle = bell(2637, 0.6) * 0.15
        st = secs(0.25); out = np.concatenate([out, np.zeros(secs(0.5))]); out[st:st + len(sparkle)] += sparkle
    return out


def torch_place(rng, k):
    n = secs(0.6)
    whoosh = bp(noise(rng, n), 300, 2500) * env_adsr(n, 0.03, 0.1, 0.4, 0.4)
    crackle = grains(rng, 0.6, 12, 2000, 8000, (0.002, 0.008), False) * 0.5
    return whoosh + crackle


def sign_interact(rng, k):
    n = secs(0.3)
    return bp(noise(rng, n), 2000, 7000) * env_adsr(n, 0.02, 0.05, 0.4, 0.2) * 0.5 + pick_wood(rng, 0)[:n] * 0.5


# ---------------------------------------------------------- movement ------
def jump_voice(gender):
    def f(rng, k):
        f0 = _p(rng, 118 if gender == "male" else 228, 0.07)
        hum = rng.uniform(0.09, 0.13)
        v = voice(rng, gender, [("m", hum, 1.0), ("uh", 0.025, 0.3), ("breath", rng.uniform(0.07, 0.1), 4.0)],
                  f0 * 1.06, f0 * 0.86, rough=0.15)
        return dsp.fade_tail(v)
    return f


def hurt_voice(gender):
    def f(rng, k):
        f0 = _p(rng, 135 if gender == "male" else 250, 0.08)
        v = voice(rng, gender, [("uh", rng.uniform(0.12, 0.17), 1.0), ("breath", 0.06, 2.0)],
                  f0 * 1.25, f0 * 0.85, rough=0.35)
        return dsp.fade_tail(v)
    return f


def death_voice(gender):
    def f(rng, k):
        f0 = _p(rng, 125 if gender == "male" else 235, 0.05)
        v = voice(rng, gender, [("ah", 0.55, 1.0), ("oo", 0.25, 0.6), ("breath", 0.22, 1.0)],
                  f0 * 1.15, f0 * 0.6, rough=0.3)
        v = hp(v, 160 if gender == "male" else 340, 3) + resonator(v, 900 if gender == "male" else 1150, 3) * (1.5 if gender == "male" else 2.5)
        return dsp.reverb(rng, dsp.fade_tail(v), 1.0, 0.2)
    return f


def dodge_voice(gender):
    def f(rng, k):
        f0 = _p(rng, 130 if gender == "male" else 245, 0.06)
        v = voice(rng, gender, [("uh", 0.05, 0.8), ("breath", 0.05, 3.0)], f0, f0 * 0.95, rough=0.1)
        return dsp.fade_tail(v)
    return f


def landing(surface):
    def f(rng, k):
        n = secs(0.3)
        if surface == "soft":      # grass, dirt, sand, snow
            x = lp(noise(rng, n), _p(rng, 700)) * env_ad(n, 0.002, 0.1, 5) * 1.0
            x += np.sin(2 * np.pi * _p(rng, 70) * dsp.tline(0.3)) * env_ad(n, 0.002, 0.08, 6) * 0.9
            x += bp(noise(rng, n), 1500, 6000) * env_ad(n, 0.003, 0.08, 5) * 0.25
        elif surface == "hard":    # stone, ore, brick
            x = np.sin(2 * np.pi * _p(rng, 110) * dsp.tline(0.3)) * env_ad(n, 0.001, 0.06, 6)
            x += bp(noise(rng, n), 800, 5000) * env_ad(n, 0.001, 0.04, 6) * 0.8
            x += grains(rng, 0.3, 6, 2000, 7000, (0.003, 0.01)) * 0.3
        else:                      # wood
            x = pick_wood(rng, k)[:n] * 0.8
            x += np.sin(2 * np.pi * _p(rng, 90) * dsp.tline(0.3)) * env_ad(n, 0.002, 0.07, 6) * 0.7
        return x
    return f


def land_heavy(rng, k):
    n = secs(0.6)
    x = np.sin(2 * np.pi * np.geomspace(_p(rng, 90), 40, n) .cumsum() / SR) * env_ad(n, 0.002, 0.25, 5)
    x += lp(noise(rng, n), 900) * env_ad(n, 0.002, 0.2, 5) * 0.8
    x += grains(rng, 0.6, 14, 400, 4000) * 0.4
    return dsp.reverb(rng, x, 0.5, 0.15)


def footstep(surface):
    params = {  # (lowpass of the scuff, body Hz, crunch amount, crunch band, length)
        "grass": (2500, 0, 0.6, (2000, 9000), 0.14), "dirt": (900, 85, 0.2, (500, 2500), 0.12),
        "stone": (3000, 130, 0.15, (2000, 7000), 0.1), "wood": (1800, 0, 0.0, (0, 0), 0.12),
        "sand": (5000, 0, 0.9, (1000, 7000), 0.16), "snow": (3000, 0, 1.0, (600, 4000), 0.18),
        "ice": (6000, 160, 0.1, (3000, 9000), 0.09), "mud": (500, 70, 0.4, (200, 900), 0.2),
    }[surface]

    def f(rng, k):
        lpf, body, crunch, band, ln = params
        n = secs(ln)
        x = lp(noise(rng, n), _p(rng, lpf)) * env_ad(n, 0.003, ln * 0.6, 5) * 0.6
        if body:
            x += np.sin(2 * np.pi * _p(rng, body) * dsp.tline(ln)) * env_ad(n, 0.002, 0.04, 6) * 0.7
        if crunch:
            x += grains(rng, ln, 8, band[0], band[1], (0.004, 0.02)) * crunch
        if surface == "wood":
            x += pick_wood(rng, k)[:n] * 0.5
        if surface == "mud":
            x += sine_sweep(_p(rng, 300), 120, ln) * env_ad(n, 0.01, ln * 0.6, 5) * 0.3
        return x
    return f


def crawl(rng, k):
    n = secs(0.35)
    return dsp.mix((bp(noise(rng, n), 300, 3000) * env_adsr(n, 0.05, 0.05, 0.6, 0.15), 0.5), (footstep("dirt")(rng, k), 0.3))


def dodge_roll(rng, k):
    n = secs(0.38)
    w = whoosh(rng, 0.32, 500, 2200)
    cloth = bp(noise(rng, n), 400, 3500) * env_adsr(n, 0.04, 0.05, 0.5, 0.2) * 0.5
    x = cloth.copy(); x[:len(w)] += w * 0.8
    land = landing("soft")(rng, k)
    st = secs(0.26); out = np.zeros(st + len(land)); out[:n] += x[:min(n, len(out))]; out[st:st + len(land)] += land * 0.5
    return out


def splash(rng, enter):
    n = secs(0.8 if enter else 0.5)
    x = bp(noise(rng, n), 300, 6000) * env_ad(n, 0.003 if enter else 0.02, 0.35, 4)
    for _ in range(10 if enter else 5):
        st = secs(rng.uniform(0.02, 0.5 if enter else 0.3)); ln = secs(rng.uniform(0.02, 0.05))
        b = sine_sweep(rng.uniform(500, 1200), rng.uniform(1500, 3000), ln / SR)
        _add(x, b * env_ad(len(b), 0.002, ln / SR, 5) * 0.3, st)
    if enter:
        x += np.sin(2 * np.pi * 70 * dsp.tline(0.8)) * env_ad(n, 0.002, 0.1, 5) * 0.6
    return x


def swim_stroke(rng, k):
    n = secs(0.45)
    return bp(noise(rng, n), 300, 2500) * env_adsr(n, 0.08, 0.1, 0.5, 0.2) * 0.7 + splash(rng, False)[:n] * 0.3


def bubble(rng, k):
    n = secs(0.3); x = np.zeros(n)
    for _ in range(4):
        st = secs(rng.uniform(0, 0.2)); ln = secs(rng.uniform(0.02, 0.05))
        b = sine_sweep(rng.uniform(400, 900), rng.uniform(1200, 2400), ln / SR)
        _add(x, b * env_ad(len(b), 0.002, ln / SR, 5), st)
    return lp(x, 3000)


# ------------------------------------------------------------ combat ------
def whoosh(rng, sec, lo, hi):
    n = secs(sec)
    out = np.zeros(n); src = noise(rng, n)
    centers = np.linspace(lo, hi, n) * np.sin(np.linspace(0.2, np.pi, n)) + lo * 0.5
    hop = 256
    for i in range(0, n, hop):
        seg = src[i:i + hop * 2]
        if len(seg) < 16:
            break
        c = centers[min(i, n - 1)]
        out[i:i + len(seg)] += bp(seg, c * 0.6, c * 1.7) * np.hanning(len(seg))
    return out * np.sin(np.linspace(0, np.pi, n)) ** 1.5


def swing_light(rng, k):
    return whoosh(rng, _p(rng, 0.22), _p(rng, 900), _p(rng, 3200))


def swing_heavy(rng, k):
    return dsp.mix(whoosh(rng, _p(rng, 0.42), _p(rng, 300), _p(rng, 1600)), (lp(noise(rng, secs(0.42)), 300) * np.hanning(secs(0.42)), 0.3))


def hit_flesh(rng, k):
    n = secs(0.25)
    x = np.sin(2 * np.pi * np.geomspace(_p(rng, 160), 60, n).cumsum() / SR) * env_ad(n, 0.001, 0.08, 6)
    x += lp(noise(rng, n), _p(rng, 1800)) * env_ad(n, 0.001, 0.05, 6) * 0.9
    x += bp(noise(rng, n), 3000, 7000) * env_ad(n, 0.0005, 0.01, 6) * 0.4
    return x


def hit_armor(rng, k):
    n = secs(0.7)
    out = dsp.metal_hit(rng, 0.7, _p(rng, 620)) * 0.8
    h = hit_flesh(rng, k) * 0.5
    out[:len(h)] += h
    return out


def hit_crit(rng, k):
    x = hit_flesh(rng, k) * 1.2
    sp = bell(_p(rng, 1760), 0.5) * 0.4
    out = np.zeros(len(sp)); out[:len(x)] += x; out += sp
    return dsp.reverb(rng, out, 0.6, 0.2, 7000)


def bow_draw(rng, k):
    n = secs(0.6)
    f = np.linspace(_p(rng, 140), _p(rng, 220), n)
    creak = bp(2 * ((np.cumsum(f * (1 + 0.08 * np.sin(2 * np.pi * 23 * np.arange(n) / SR))) / SR) % 1) - 1, 300, 2500)
    return creak * env_adsr(n, 0.1, 0.1, 0.7, 0.1) * 0.4 + bp(noise(rng, n), 2000, 6000) * env_adsr(n, 0.1, 0.1, 0.4, 0.1) * 0.15


def arrow_release(rng, k):
    n = secs(0.35)
    t = dsp.tline(0.35)
    twang = np.sin(2 * np.pi * _p(rng, 190) * t) * env_ad(n, 0.001, 0.2, 5) * (1 + 0.3 * np.sin(2 * np.pi * 7 * t))
    w = whoosh(rng, 0.2, 2000, 6000) * 0.5
    out = twang * 0.6
    out[:len(w)] += w
    return out


def arrow_impact(rng, k):
    n = secs(0.3)
    thunk = sum(resonator(noise(rng, n) * env_ad(n, 0.0005, 0.008, 6), _p(rng, f), 10) * g for f, g in [(350, 1), (900, .5)]) * 4
    quiver = np.sin(2 * np.pi * _p(rng, 95) * dsp.tline(0.3)) * env_ad(n, 0.005, 0.25, 4) * (np.sin(2 * np.pi * 38 * dsp.tline(0.3)) > 0) * 0.15
    return thunk + quiver


def magic_cast(rng, k):
    n = secs(0.7)
    f = np.geomspace(_p(rng, 300), _p(rng, 1400), n)
    tone = np.sin(2 * np.pi * np.cumsum(f) / SR) * env_adsr(n, 0.02, 0.1, 0.6, 0.4) * 0.35
    shimmer = sum(np.sin(2 * np.pi * np.cumsum(f * m) / SR) for m in (1.5, 2.01, 3.02)) * env_adsr(n, 0.1, 0.1, 0.3, 0.4) * 0.12
    air = bp(noise(rng, n), 1500, 8000) * env_adsr(n, 0.05, 0.1, 0.4, 0.4) * 0.3
    return dsp.reverb(rng, tone + shimmer + air, 1.0, 0.3, 8000)


def spell_impact(rng, k):
    n = secs(0.8)
    boom = np.sin(2 * np.pi * np.geomspace(_p(rng, 300), 60, n).cumsum() / SR) * env_ad(n, 0.001, 0.25, 5)
    fizz = bp(noise(rng, n), 2000, 9000) * env_ad(n, 0.001, 0.4, 4) * 0.5
    sparkle = sum(bell(rng.choice([1568, 2093, 2637, 3136]), 0.6) for _ in range(3)) * 0.1
    x = boom + fizz; x[:len(sparkle)] += sparkle
    return dsp.reverb(rng, x, 1.0, 0.25, 7000)


def summon(rng, k):
    n = secs(1.2)
    rise = np.zeros(n)
    for f0 in (220, 277, 330, 440):
        rise += np.sin(2 * np.pi * np.cumsum(np.geomspace(f0 * 0.5, f0, n)) / SR) * env_adsr(n, 0.4, 0.2, 0.6, 0.5) * 0.2
    pop = bell(_p(rng, 880), 0.8) * 0.4
    st = secs(0.6); rise[st:st + len(pop)] += pop[: n - st]
    return dsp.reverb(rng, rise + bp(noise(rng, n), 500, 4000) * env_adsr(n, 0.4, 0.2, 0.3, 0.4) * 0.2, 1.4, 0.35)


def whip_crack(rng, k):
    n = secs(0.3)
    w = np.pad(whoosh(rng, 0.15, 1500, 5000) * 0.5, (0, n - secs(0.15)))
    st = secs(0.14); crack = hp(noise(rng, n - st), 1500) * env_ad(n - st, 0.0003, 0.015, 7) * 1.5
    w[st:] += crack
    return w


def gun_shot(rng, k):
    n = secs(0.8)
    blast = lp(noise(rng, n), _p(rng, 3500)) * env_ad(n, 0.0005, 0.12, 5)
    boom = np.sin(2 * np.pi * np.geomspace(_p(rng, 180), 50, n).cumsum() / SR) * env_ad(n, 0.0005, 0.15, 5)
    return dsp.reverb(rng, blast + boom * 0.8, 0.9, 0.25)


def throw(rng, k):
    return whoosh(rng, 0.25, 700, 2600) * 0.8


def explosion(rng, k):
    n = secs(1.6)
    rumble = lp(noise(rng, n), 400) * env_ad(n, 0.003, 1.0, 4)
    crack = bp(noise(rng, n), 800, 6000) * env_ad(n, 0.0005, 0.15, 5) * 0.7
    boom = np.sin(2 * np.pi * np.geomspace(_p(rng, 110), 30, n).cumsum() / SR) * env_ad(n, 0.002, 0.6, 4)
    debris = grains(rng, 1.6, 30, 400, 5000, (0.01, 0.05)) * 0.3
    return dsp.reverb(rng, rumble * 1.2 + crack + boom + debris, 1.5, 0.25)


def beam(rng, k):
    n = secs(0.9); t = dsp.tline(0.9)
    f = _p(rng, 110)
    buzz = sum(np.sin(2 * np.pi * f * m * t + rng.uniform(0, 6)) / m for m in range(1, 12))
    buzz *= 1 + 0.3 * np.sin(2 * np.pi * 13 * t)
    return lp(buzz, 3000) * env_adsr(n, 0.05, 0.1, 0.8, 0.2) * 0.4 + bp(noise(rng, n), 3000, 9000) * env_adsr(n, 0.05, 0.1, 0.5, 0.2) * 0.15





# ------------------------------------------------------------- enemies ----
def creature(kind, death=False):
    def f(rng, k):
        if kind == "brute":
            f0 = _p(rng, 75, 0.1); segs = [("ah", 0.45 if death else 0.28, 1.0)] + ([("oo", 0.4, 0.7)] if death else [])
            v = voice(rng, "male", segs, f0 * 1.2, f0 * (0.6 if death else 0.85), rough=0.9)
            v = hp(v, 90) + resonator(v, 650, 2.5) * 1.5
            return dsp.reverb(rng, lp(v, 3500), 0.8, 0.2)
        if kind == "caster":
            f0 = _p(rng, 620, 0.1); segs = [("eh", 0.5 if death else 0.22, 1.0)]
            v = voice(rng, "female", segs, f0 * (1.5 if not death else 1.2), f0 * (0.5 if death else 1.1), rough=0.4)
            return dsp.reverb(rng, v + bp(noise(rng, len(v)), 3000, 9000) * env_ad(len(v), 0.01, 0.2, 4) * 0.05, 1.0, 0.3, 7000)
        # beast: snarl = noisy, rough, mid
        f0 = _p(rng, 140, 0.1); segs = [("ah", 0.4 if death else 0.25, 1.0)] + ([("breath", 0.3, 3.0)] if death else [])
        v = voice(rng, "male", segs, f0 * 1.3, f0 * (0.5 if death else 0.9), rough=0.9)
        v += bp(noise(rng, len(v)), 600, 3000) * env_adsr(len(v), 0.02, 0.05, 0.6, 0.1) * 0.02
        return v
    return f


def slime_hop(rng, k):
    n = secs(0.3)
    x = sine_sweep(_p(rng, 180), _p(rng, 420), 0.3) * env_ad(n, 0.005, 0.15, 5) * (1 + 0.4 * np.sin(2 * np.pi * 30 * dsp.tline(0.3)))
    return lp(x, 2000) + resonator(lp(noise(rng, n), 1500) * env_ad(n, 0.003, 0.1, 5), 500, 3) * 0.6


def slime_land(rng, k):
    n = secs(0.3)
    x = resonator(lp(noise(rng, n), 1200) * env_ad(n, 0.002, 0.12, 5), _p(rng, 300), 3) * 1.5
    x += sine_sweep(_p(rng, 260), 90, 0.3) * env_ad(n, 0.002, 0.1, 6) * 0.6
    return x


def slime_hurt(rng, k):
    n = secs(0.35)
    w = sine_sweep(_p(rng, 520), _p(rng, 240), 0.35) * (1 + 0.6 * np.sin(2 * np.pi * 22 * dsp.tline(0.35)))
    return dsp.mix(lp(w, 2500) * env_ad(len(w), 0.003, 0.25, 4), (slime_land(rng, k), 0.5))


def slime_death(rng, k):
    n = secs(0.7)
    pop = resonator(noise(rng, n) * env_ad(n, 0.001, 0.03, 6), _p(rng, 700), 4) * 3
    splat = grains(rng, 0.7, 16, 200, 2000, (0.02, 0.06)) * 0.7
    blub = sine_sweep(_p(rng, 400), 80, 0.7) * env_ad(n, 0.01, 0.4, 4) * 0.4
    return pop + splat + lp(blub, 1500)


def enemy_poof(rng, k):
    n = secs(0.6)
    out = bp(noise(rng, n), 400, 5000) * env_ad(n, 0.005, 0.35, 4) * 0.7
    b = bell(_p(rng, 392), 0.4) * 0.15
    out[:len(b)] += b
    return out


def boss_roar(rng, k):
    f0 = _p(rng, 62)
    v = voice(rng, "male", [("ah", 1.3, 1.0), ("oo", 0.6, 0.8)], f0 * 1.4, f0 * 0.7, rough=1.4)
    v = hp(v, 140, 3) + resonator(v, 550, 2.5) * 3.0
    t = np.arange(len(v)) / SR
    rasp = bp(noise(rng, len(v)), 350, 2200) * (0.6 + 0.4 * np.sin(2 * np.pi * 29 * t)) * env_adsr(len(v), 0.08, 0.3, 0.7, 0.5)
    v = v / (np.max(np.abs(v)) + 1e-9) + rasp * 0.35
    sub = np.sin(2 * np.pi * np.cumsum(np.geomspace(45, 32, len(v))) / SR) * env_adsr(len(v), 0.1, 0.3, 0.7, 0.5) * 0.25
    return dsp.reverb(rng, lp(v, 4000) + sub, 2.5, 0.35, 3500)


def boss_hurt(rng, k):
    n = secs(0.7)
    thud = np.sin(2 * np.pi * np.geomspace(_p(rng, 90), 35, n).cumsum() / SR) * env_ad(n, 0.002, 0.4, 4)
    return dsp.reverb(rng, thud + lp(noise(rng, n), 600) * env_ad(n, 0.002, 0.2, 5) * 0.6, 1.2, 0.25)


# ----------------------------------------------------------------- UI -----
def ui_tick(freq, sec=0.06, wood=True):
    def f(rng, k):
        n = secs(sec)
        x = np.sin(2 * np.pi * freq * dsp.tline(sec)) * env_ad(n, 0.0005, sec * 0.4, 7) * 0.5
        if wood:
            x += bp(noise(rng, n), 1800, 5000) * env_ad(n, 0.0005, 0.012, 7)
        return x
    return f


def ui_chord(freqs, sec, gap=0.06, rev=0.3):
    def f(rng, k):
        out = np.zeros(secs(sec + gap * len(freqs)))
        for i, fr in enumerate(freqs):
            b = bell(fr, sec) * 0.5
            st = secs(gap * i); out[st:st + len(b)] += b
        return dsp.reverb(rng, out, 1.0, rev, 6000)
    return f


def inventory(rng, opening):
    n = secs(0.3)
    cloth = bp(noise(rng, n), 500, 4000) * env_adsr(n, 0.04, 0.05, 0.5, 0.15) * 0.6
    clasp = ui_tick(1200 if opening else 900, 0.08)(rng, 0)
    st = secs(0.0 if opening else 0.18); cloth[st:st + len(clasp)] += clasp[: n - st]
    return cloth


def item_drop(rng, k):
    return landing("soft")(rng, k) * 0.6 + np.pad(ui_tick(700, 0.05)(rng, k), (0, secs(0.3) - secs(0.05)))


def craft_success(rng, k):
    hammer = dsp.metal_hit(rng, 0.4, 900) * 0.4
    ch = ui_chord([523.3, 659.3, 784.0, 1046.5], 0.7, 0.07, 0.25)(rng, k)
    out = np.zeros(len(ch) + secs(0.1)); out[:len(hammer)] += hammer; out[secs(0.1):] += ch
    return out


def craft_fail(rng, k):
    n = secs(0.35)
    return (np.sin(2 * np.pi * 220 * dsp.tline(0.35)) + 0.5 * np.sin(2 * np.pi * 233 * dsp.tline(0.35))) * env_ad(n, 0.003, 0.25, 5) * 0.5 + \
        lp(noise(rng, n), 600) * env_ad(n, 0.002, 0.1, 5) * 0.3


def denied(rng, k):
    n = secs(0.22)
    return lp(2 * ((dsp.tline(0.22) * 150) % 1) - 1, 1200) * env_ad(n, 0.003, 0.15, 5) * 0.5


def coin(rng, k):
    a = bell(_p(rng, 1975, 0.02), 0.35); b = bell(_p(rng, 2637, 0.02), 0.5)
    out = np.zeros(secs(0.6)); out[:len(a)] += a * 0.6; st = secs(0.05); out[st:st + len(b)] += b[: len(out) - st] * 0.5
    return out


def level_up(rng, k):
    notes = [392.0, 523.3, 659.3, 784.0, 1046.5]
    out = np.zeros(secs(2.2))
    for i, fr in enumerate(notes):
        b = dsp.mix((bell(fr, 1.4), 0.45), (dsp.pluck(rng, fr, 1.2), 0.25))
        st = secs(0.09 * i); out[st:st + len(b)] += b[: len(out) - st]
    sh = hp(noise(rng, len(out)), 6000) * env_adsr(len(out), 0.3, 0.2, 0.3, 1.0) * 0.06
    return dsp.reverb(rng, out + sh, 1.8, 0.35, 8000)


def achievement(rng, k):
    return ui_chord([659.3, 830.6, 987.8, 1318.5], 1.2, 0.12, 0.4)(rng, k)


def menu_confirm(rng, k):
    return ui_chord([392.0, 587.3, 784.0], 1.4, 0.0, 0.45)(rng, k)


def pickup(rng, k):
    a = bell(_p(rng, 1318.5, 0.015), 0.5); b = bell(_p(rng, 1975.5, 0.015), 0.7)
    x = np.zeros(secs(0.85)); x[:len(a)] += a; s = secs(0.07); x[s:s + len(b)] += b[: len(x) - s]
    return dsp.reverb(rng, x, 0.9, 0.25, 6000)


# ---------------------------------------------------------- world one-shots
def lava_hiss(rng, k):
    n = secs(1.2)
    return bp(noise(rng, n), 2000, 9000) * env_adsr(n, 0.01, 0.2, 0.5, 0.8) * 0.6 + grains(rng, 1.2, 20, 500, 3000, (0.005, 0.02)) * 0.3


def ore_glint(rng, k):
    return dsp.reverb(rng, bell(_p(rng, 3136, 0.03), 0.6) * 0.5, 1.0, 0.4, 9000)


def well_hum(rng, k):
    n = secs(4.0); t = dsp.tline(4.0)
    x = sum(np.sin(2 * np.pi * f * t + rng.uniform(0, 6)) * g for f, g in [(41.2, 1), (61.7, 0.5), (82.4, 0.4), (123.5, 0.15)])
    x *= env_adsr(n, 1.0, 0.5, 0.8, 1.5) * (1 + 0.2 * np.sin(2 * np.pi * 0.7 * t))
    return dsp.reverb(rng, x, 3.0, 0.4, 2000)


def thunder(rng, k):
    n = secs(4.0)
    crack = hp(noise(rng, n), 800) * env_ad(n, 0.002, 0.3, 5) * 0.6
    roll = lp(noise(rng, n), 250) * env_adsr(n, 0.15, 0.6, 0.5, 2.5) * (1 + 0.5 * lp(noise(rng, n), 4))
    return dsp.reverb(rng, crack + roll * 1.4, 2.5, 0.3, 2000)


# --------------------------------------------------------------- table ----
# id: (fn, variants, bus, volume_db, when it plays)
SFX = {
    # mining and building
    "pick_stone": (pick_stone, 3, "SFX", -4, "pickaxe hit on stone-family tiles"),
    "pick_dirt": (pick_dirt, 3, "SFX", -4, "pickaxe hit on dirt, clay, mud, grass"),
    "pick_sand": (pick_sand, 3, "SFX", -5, "pickaxe hit on sand, snow, gravel"),
    "pick_wood": (pick_wood, 3, "SFX", -4, "axe/pickaxe hit on wood, planks, trees"),
    "pick_ore": (pick_ore, 3, "SFX", -4, "pickaxe hit on any ore"),
    "pick_crystal": (pick_crystal, 3, "SFX", -6, "pickaxe hit on crystal, quartz, ice, glass"),
    "break_stone": (break_stone, 3, "SFX", -2, "stone-family tile breaks"),
    "break_dirt": (break_dirt, 3, "SFX", -3, "dirt-family tile breaks"),
    "break_sand": (break_sand, 3, "SFX", -4, "sand, snow, gravel breaks"),
    "break_wood": (break_wood, 3, "SFX", -3, "wood tile breaks"),
    "break_ore": (break_ore, 3, "SFX", -2, "ore tile breaks"),
    "break_crystal": (break_crystal, 3, "SFX", -5, "crystal/ice/glass breaks"),
    "break_plant": (break_plant, 3, "SFX", -6, "leaves, grass tufts, mushrooms break"),
    "place_stone": (place_stone, 3, "SFX", -5, "place stone-family tile"),
    "place_dirt": (place_dirt, 3, "SFX", -5, "place dirt-family tile"),
    "place_wood": (place_wood, 3, "SFX", -5, "place wood-family tile"),
    "tree_fall": (tree_fall, 2, "SFX", -2, "a chopped tree comes down"),
    "door_open": (lambda r, k: door(r, True), 2, "SFX", -5, "door opens"),
    "door_close": (lambda r, k: door(r, False), 2, "SFX", -5, "door closes"),
    "chest_open": (lambda r, k: chest(r, True), 2, "SFX", -4, "chest opens"),
    "chest_close": (lambda r, k: chest(r, False), 2, "SFX", -5, "chest closes"),
    "torch_place": (torch_place, 2, "SFX", -6, "torch placed / lit"),
    "sign_interact": (sign_interact, 1, "SFX", -6, "read a sign"),
    # movement (player)
    "jump_male": (jump_voice("male"), 4, "Voice", -6, "player jumps (male body)"),
    "jump_female": (jump_voice("female"), 4, "Voice", -6, "player jumps (female body)"),
    "land_soft": (landing("soft"), 3, "SFX", -5, "landing on grass, dirt, sand, snow, mud"),
    "land_hard": (landing("hard"), 3, "SFX", -5, "landing on stone, ore, brick, ice"),
    "land_wood": (landing("wood"), 3, "SFX", -5, "landing on wood, planks, platforms"),
    "land_heavy": (land_heavy, 2, "SFX", -3, "landing after a fall of more than 8 tiles"),
    "step_grass": (footstep("grass"), 4, "SFX", -12, "footstep"),
    "step_dirt": (footstep("dirt"), 4, "SFX", -12, "footstep"),
    "step_stone": (footstep("stone"), 4, "SFX", -12, "footstep"),
    "step_wood": (footstep("wood"), 4, "SFX", -12, "footstep"),
    "step_sand": (footstep("sand"), 4, "SFX", -12, "footstep"),
    "step_snow": (footstep("snow"), 4, "SFX", -12, "footstep"),
    "step_ice": (footstep("ice"), 4, "SFX", -12, "footstep"),
    "step_mud": (footstep("mud"), 4, "SFX", -11, "footstep"),
    "crawl": (crawl, 3, "SFX", -12, "each crawl cycle"),
    "dodge_roll": (dodge_roll, 2, "SFX", -5, "dodge roll"),
    "dodge_male": (dodge_voice("male"), 3, "Voice", -9, "dodge effort (male)"),
    "dodge_female": (dodge_voice("female"), 3, "Voice", -9, "dodge effort (female)"),
    "splash_enter": (lambda r, k: splash(r, True), 2, "SFX", -4, "enter water"),
    "splash_exit": (lambda r, k: splash(r, False), 2, "SFX", -6, "leave water"),
    "swim_stroke": (swim_stroke, 3, "SFX", -9, "each swim stroke"),
    "bubble": (bubble, 3, "SFX", -10, "underwater breath bubbles"),
    # player voice
    "hurt_male": (hurt_voice("male"), 4, "Voice", -4, "player takes damage (male)"),
    "hurt_female": (hurt_voice("female"), 4, "Voice", -4, "player takes damage (female)"),
    "death_male": (death_voice("male"), 2, "Voice", -3, "player dies (male)"),
    "death_female": (death_voice("female"), 2, "Voice", -3, "player dies (female)"),
    # combat
    "swing_light": (swing_light, 4, "SFX", -5, "swing: swords, daggers, pickaxes, whips"),
    "swing_heavy": (swing_heavy, 3, "SFX", -4, "swing: hammers, axes, broadswords"),
    "hit_flesh": (hit_flesh, 4, "SFX", -4, "weapon hits an unarmored enemy"),
    "hit_armor": (hit_armor, 3, "SFX", -5, "weapon hits an armored/stone enemy"),
    "hit_crit": (hit_crit, 2, "SFX", -4, "critical hit"),
    "parry": (lambda r, k: dsp.reverb(r, dsp.metal_hit(r, 0.9, _p(r, 980)), 0.7, 0.2, 8000), 2, "SFX", -5, "shield block / parry"),
    "bow_draw": (bow_draw, 2, "SFX", -8, "bow drawn"),
    "arrow_release": (arrow_release, 3, "SFX", -5, "arrow / bolt fired"),
    "arrow_impact": (arrow_impact, 3, "SFX", -6, "arrow hits tile or enemy"),
    "gun_shot": (gun_shot, 3, "SFX", -4, "firearm (shoot rig with gun family)"),
    "throw": (throw, 3, "SFX", -6, "thrown weapon"),
    "magic_cast": (magic_cast, 3, "SFX", -5, "cast rig: staves, tomes, wands"),
    "spell_impact": (spell_impact, 3, "SFX", -4, "magic projectile hits"),
    "beam": (beam, 2, "SFX", -7, "beam rig fires"),
    "explosion": (explosion, 3, "SFX", -2, "meteor, nova, erupt, bombs"),
    "summon": (summon, 2, "SFX", -5, "summon rig: minion appears"),
    "whip_crack": (whip_crack, 3, "SFX", -5, "whip rig"),
    # enemies
    "slime_hop": (slime_hop, 3, "SFX", -9, "slime jumps"),
    "slime_land": (slime_land, 3, "SFX", -9, "slime lands"),
    "slime_hurt": (slime_hurt, 3, "SFX", -6, "slime takes damage"),
    "slime_death": (slime_death, 2, "SFX", -5, "slime dies"),
    "brute_hurt": (creature("brute"), 3, "SFX", -5, "brute-class enemy hurt (growl)"),
    "brute_death": (creature("brute", True), 2, "SFX", -4, "brute-class enemy dies"),
    "caster_hurt": (creature("caster"), 3, "SFX", -7, "caster-class enemy hurt (shriek)"),
    "caster_death": (creature("caster", True), 2, "SFX", -6, "caster-class enemy dies"),
    "beast_hurt": (creature("beast"), 3, "SFX", -5, "beast-class enemy hurt (snarl)"),
    "beast_death": (creature("beast", True), 2, "SFX", -4, "beast-class enemy dies"),
    "enemy_poof": (enemy_poof, 2, "SFX", -6, "generic enemy vanish / death puff"),
    "boss_roar": (boss_roar, 2, "SFX", -2, "boss intro / phase change"),
    "boss_hurt": (boss_hurt, 3, "SFX", -4, "boss takes damage"),
    # UI
    "ui_hover": (ui_tick(1600, 0.04), 1, "UI", -16, "pointer moves onto a button"),
    "ui_click": (ui_tick(900, 0.06), 1, "UI", -8, "button pressed"),
    "ui_back": (ui_tick(600, 0.07), 1, "UI", -8, "back / cancel"),
    "ui_tab": (ui_tick(1200, 0.05), 1, "UI", -10, "tab or hotbar slot changes"),
    "inventory_open": (lambda r, k: inventory(r, True), 1, "UI", -7, "inventory opens"),
    "inventory_close": (lambda r, k: inventory(r, False), 1, "UI", -7, "inventory closes"),
    "item_pickup": (pickup, 3, "UI", -8, "item picked up"),
    "item_drop": (item_drop, 2, "SFX", -8, "item dropped"),
    "coin": (coin, 3, "UI", -8, "coins picked up"),
    "craft_success": (craft_success, 2, "UI", -6, "craft succeeded"),
    "craft_fail": (craft_fail, 1, "UI", -7, "craft failed / missing materials"),
    "denied": (denied, 1, "UI", -8, "not enough mana / can't do that"),
    "level_up": (level_up, 1, "UI", -3, "level up"),
    "achievement": (achievement, 1, "UI", -4, "achievement / discovery"),
    "menu_confirm": (menu_confirm, 1, "UI", -4, "Create / Begin / Load"),
    # world one-shots
    "lava_hiss": (lava_hiss, 2, "SFX", -6, "water touches lava"),
    "ore_glint": (ore_glint, 3, "SFX", -14, "Hollin Grainsense: ore glints nearby"),
    "well_hum": (well_hum, 1, "Ambience", -6, "approaching a Well"),
    "thunder": (thunder, 3, "Ambience", -3, "lightning strike (weather)"),
}
