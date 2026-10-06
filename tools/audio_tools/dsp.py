"""Vortex audio toolkit: small DSP building blocks (numpy + scipy only).

Every generator takes an explicit numpy Generator, so the same seed always
renders the same file. Mono signals are 1-D arrays; stereo are (n, 2).
"""
import numpy as np
from scipy.signal import butter, sosfilt, fftconvolve, lfilter

SR = 44100


def secs(n_or_sec):
    return int(SR * n_or_sec)


def tline(sec):
    return np.arange(secs(sec)) / SR


def env_ad(n, attack, decay, curve=5.0):
    """Linear attack, exponential decay over `decay` seconds (reaches ~e^-curve)."""
    x = np.arange(n) / SR
    return np.where(x < attack, x / max(attack, 1e-6), np.exp(-(x - attack) * curve / max(decay, 1e-6)))


def env_adsr(n, a, d, s, r):
    """Attack/decay/sustain-level/release (seconds); release takes the last r seconds."""
    e = np.full(n, s, dtype=float)
    ia, id_, ir = secs(a), secs(d), secs(r)
    ia = min(ia, n); e[:ia] = np.linspace(0, 1, ia, endpoint=False)
    id_ = min(id_, n - ia); e[ia:ia + id_] = np.linspace(1, s, id_, endpoint=False)
    ir = min(ir, n); e[n - ir:] *= np.linspace(1, 0, ir)
    return e


def _sos(kind, f, order=2):
    return butter(order, f, kind, fs=SR, output="sos")


def lp(x, f, order=2):
    return sosfilt(_sos("lowpass", min(f, SR / 2 - 100), order), x, axis=0)


def hp(x, f, order=2):
    return sosfilt(_sos("highpass", f, order), x, axis=0)


def bp(x, lo, hi, order=2):
    return sosfilt(_sos("bandpass", [max(20, lo), min(hi, SR / 2 - 100)], order), x, axis=0)


def resonator(x, freq, q):
    """Two-pole resonant bandpass (formant / body resonance)."""
    w = 2 * np.pi * freq / SR
    r = np.exp(-np.pi * (freq / q) / SR)
    a = [1, -2 * r * np.cos(w), r * r]
    b = [(1 - r * r) * 0.5, 0, -(1 - r * r) * 0.5]
    return lfilter(b, a, x)


def noise(rng, n):
    return rng.standard_normal(n)


def sine_sweep(f0, f1, sec, curve="exp"):
    n = secs(sec)
    f = np.geomspace(max(f0, 1), max(f1, 1), n) if curve == "exp" else np.linspace(f0, f1, n)
    return np.sin(2 * np.pi * np.cumsum(f) / SR)


def bell(freq, sec, partials=((1, 1.0), (2.76, 0.4), (5.4, 0.2), (8.93, 0.08)), bright=1.0):
    n = secs(sec); t = np.arange(n) / SR
    out = np.zeros(n)
    for m, g in partials:
        if freq * m > SR / 2 - 500:
            continue
        out += np.sin(2 * np.pi * freq * m * t) * env_ad(n, 0.002, sec * 0.6 / m ** (0.5 / bright), 5) * g
    return out


def fm_bell(freq, sec, ratio=3.5, index=2.0):
    n = secs(sec); t = np.arange(n) / SR
    e = env_ad(n, 0.002, sec, 5)
    mod = np.sin(2 * np.pi * freq * ratio * t) * index * e
    return np.sin(2 * np.pi * freq * t + mod) * e


def pluck(rng, freq, sec, damp=0.996, bright=0.5):
    """Karplus-Strong string, vectorised with lfilter (comb + averaging loop filter)."""
    n = secs(sec)
    N = max(2, int(round(SR / freq)))
    burst = lp(rng.uniform(-1, 1, N), 1500 + 9000 * bright)
    x = np.zeros(n); x[:N] = burst
    a = np.zeros(N + 2); a[0] = 1; a[N] = -0.5 * damp; a[N + 1] = -0.5 * damp
    y = lfilter([1.0], a, x)
    return y * env_adsr(n, 0.001, 0.01, 1.0, min(0.08, sec / 4))


def marimba(freq, sec):
    n = secs(sec); t = np.arange(n) / SR
    out = np.sin(2 * np.pi * freq * t) * env_ad(n, 0.002, sec * 0.5, 5)
    out += 0.35 * np.sin(2 * np.pi * freq * 3.93 * t) * env_ad(n, 0.001, sec * 0.12, 5)
    out += 0.15 * np.sin(2 * np.pi * freq * 9.2 * t) * env_ad(n, 0.001, 0.03, 5)
    return out


def pad(rng, freqs, sec, cutoff=1200, detune=0.25, attack=1.5, release=1.5):
    """Detuned saw pad through a low-pass, soft ADSR."""
    n = secs(sec); t = np.arange(n) / SR
    out = np.zeros(n)
    for f in freqs:
        for d in (-detune, 0.0, detune):
            ph = rng.uniform(0, 1)
            saw = 2 * ((t * (f + d) + ph) % 1.0) - 1
            out += saw
    out = lp(out, cutoff, 2)
    return out * env_adsr(n, attack, 0.5, 0.85, release) / max(1, len(freqs) * 3)


def flute(rng, freq, sec, vibrato=5.0, depth=0.006, breath=0.06):
    n = secs(sec); t = np.arange(n) / SR
    vib = 1 + depth * np.sin(2 * np.pi * vibrato * t) * np.clip(t / 0.3, 0, 1)
    ph = np.cumsum(freq * vib) / SR
    tone = np.sin(2 * np.pi * ph) + 0.18 * np.sin(4 * np.pi * ph) + 0.06 * np.sin(6 * np.pi * ph)
    air = bp(rng.standard_normal(n), freq * 0.8, freq * 4) * breath
    return (tone + air) * env_adsr(n, 0.08, 0.1, 0.8, min(0.25, sec / 3))


def bass(freq, sec, tri=True):
    n = secs(sec); t = np.arange(n) / SR
    ph = (t * freq) % 1.0
    w = (4 * np.abs(ph - 0.5) - 1) if tri else np.sin(2 * np.pi * freq * t)
    return lp(w, 600) * env_adsr(n, 0.01, 0.1, 0.8, min(0.1, sec / 3))


def drum_low(rng, sec=0.6, f0=120, f1=45, noise_amt=0.25):
    n = secs(sec)
    body = sine_sweep(f0, f1, sec) * env_ad(n, 0.002, sec * 0.7, 5)
    skin = lp(rng.standard_normal(n), 2500) * env_ad(n, 0.001, 0.05, 6) * noise_amt
    return body + skin


def drum_frame(rng, sec=0.25):
    n = secs(sec)
    return bp(rng.standard_normal(n), 300, 3000) * env_ad(n, 0.001, 0.08, 6) + \
        0.5 * sine_sweep(320, 180, sec) * env_ad(n, 0.001, 0.06, 6)


def shaker(rng, sec=0.12):
    n = secs(sec)
    return hp(rng.standard_normal(n), 5000) * env_adsr(n, 0.02, 0.02, 0.6, 0.06)


def metal_hit(rng, sec=0.8, base=420):
    n = secs(sec); t = np.arange(n) / SR
    out = np.zeros(n)
    for m in (1.0, 1.47, 2.09, 2.56, 3.37):
        out += np.sin(2 * np.pi * base * m * t + rng.uniform(0, 6)) * env_ad(n, 0.001, sec / m, 4)
    return out / 3 + bp(rng.standard_normal(n), 2000, 8000) * env_ad(n, 0.001, 0.02, 6) * 0.5


def grains(rng, sec, count, lo, hi, glen=(0.01, 0.05), decay_whole=True):
    n = secs(sec); out = np.zeros(n)
    for _ in range(count):
        st = int(rng.uniform(0, 0.8) * n); ln = secs(rng.uniform(*glen))
        if ln < 4 or st >= n:
            continue
        a = rng.uniform(lo, hi * 0.6); b = rng.uniform(a * 1.4, hi)
        g = bp(rng.standard_normal(ln), a, b) * env_ad(ln, 0.0005, ln / SR, 6)
        g = g[: n - st]
        out[st:st + len(g)] += g * rng.uniform(0.3, 1.0) * ((1 - st / n) if decay_whole else 1.0)
    return out


# ---------------------------------------------------------------- voice ----
VOWELS = {  # adult male formants (Hz) and bandwidths
    "uh": ((640, 80), (1190, 90), (2390, 120)),
    "ah": ((730, 90), (1090, 110), (2440, 140)),
    "eh": ((530, 70), (1840, 100), (2480, 120)),
    "oo": ((300, 60), (870, 80), (2240, 110)),
    "m": ((280, 60), (1000, 200), (2200, 300)),      # nasal murmur, F2/F3 heavily damped
}


def glottal(rng, f0_curve, jitter=0.01, shimmer=0.06, tilt=1800, breath=0.05):
    """Pulse train with a falling spectral tilt, jitter/shimmer for a human, non-buzzy source."""
    n = len(f0_curve)
    f = f0_curve * (1 + jitter * lp(rng.standard_normal(n), 30) * 3)
    ph = np.cumsum(f) / SR
    frac = ph % 1.0
    pulse = np.where(frac < 0.6, np.sin(np.pi * frac / 0.6) ** 2, 0.0)       # Rosenberg-like opening
    src = np.diff(pulse, prepend=0) * SR / np.maximum(f, 1) / 6
    src *= 1 + shimmer * lp(rng.standard_normal(n), 40) * 3
    src = lp(src, tilt, 1)
    src += bp(rng.standard_normal(n), 400, 6000) * breath
    return src


def formant_filter(src, vowel, scale=1.0, gains=(1.0, 0.5, 0.25)):
    out = np.zeros_like(src)
    for (f, bw), g in zip(VOWELS[vowel], gains):
        out += resonator(src, f * scale, max(2.0, f * scale / bw)) * g
    return out


def voice(rng, gender, segments, f0, f0_end=None, rough=0.0):
    """segments: list of (vowel_or_'breath', seconds, gain). f0 glides f0 -> f0_end.
    gender: 'male' or 'female' (female: f0 given directly, formants x1.17, softer tilt)."""
    n = sum(secs(s[1]) for s in segments)
    f0_end = f0 if f0_end is None else f0_end
    curve = np.geomspace(f0, f0_end, n)
    scale = 1.0 if gender == "male" else 1.17
    tilt = 2800 if gender == "male" else 3800
    src = glottal(rng, curve, tilt=tilt, breath=0.02 if gender == "male" else 0.035)
    if rough > 0:  # growl / strain: amplitude roughness at ~30 Hz plus a subharmonic
        t = np.arange(n) / SR
        src = src * (1 + rough * np.sin(2 * np.pi * 31 * t)) + rough * 0.5 * np.sin(np.pi * np.cumsum(curve) / SR) * 0.05
    out = np.zeros(n)
    pos = 0
    for vowel, sec, gain in segments:
        ln = secs(sec)
        seg_env = env_adsr(ln, min(0.015, sec / 4), 0.02, 1.0, min(0.04, sec / 3))
        if vowel == "breath":
            b = bp(rng.standard_normal(ln), 300 * scale, 2200 * scale) * env_ad(ln, 0.004, sec, 4)
            out[pos:pos + ln] += b * gain * 0.25
        elif vowel == "m":  # nasal hum: mostly the low murmur, lips closed
            v = resonator(src[pos:pos + ln], 260 * scale, 4.0) + 0.15 * resonator(src[pos:pos + ln], 2100 * scale, 8.0)
            out[pos:pos + ln] += lp(v, 900 * scale) * seg_env * gain * 2.2
        else:
            v = formant_filter(src[pos:pos + ln], vowel, scale, (1.0, 0.75, 0.45))
            out[pos:pos + ln] += v * seg_env * gain
        pos += ln
    return out


# --------------------------------------------------------------- space -----
def stereo_ir(rng, sec, bright=4000, decay=5.0, predelay=0.012):
    n = secs(sec)
    pre = secs(predelay)
    irs = []
    for _ in range(2):
        ir = rng.standard_normal(n) * np.exp(-np.arange(n) / SR * decay / sec)
        ir = lp(ir, bright)
        ir = np.concatenate([np.zeros(pre), ir])
        irs.append(ir / np.sqrt(np.sum(ir ** 2)))
    return irs


def reverb(rng, x, sec=1.5, mix=0.3, bright=4000):
    """Mono in -> mono out with tail appended."""
    ir = stereo_ir(rng, sec, bright)[0]
    wet = fftconvolve(x, ir)
    out = np.zeros(len(wet)); out[:len(x)] = x * (1 - mix)
    return out + wet * mix * 1.6


def reverb_stereo(rng, x, sec=2.5, mix=0.3, bright=4000):
    """Mono or stereo in -> stereo out (same length as input; tail truncated)."""
    if x.ndim == 1:
        x = np.stack([x, x], axis=1)
    irl, irr = stereo_ir(rng, sec, bright)
    wl = fftconvolve(x[:, 0], irl)[: len(x)]
    wr = fftconvolve(x[:, 1], irr)[: len(x)]
    return x * (1 - mix) + np.stack([wl, wr], axis=1) * mix * 1.6


def pan(x, p):
    """p in -1..1, constant power."""
    a = (p + 1) * np.pi / 4
    return np.stack([x * np.cos(a), x * np.sin(a)], axis=1)


def place(buf, x, start):
    """Add x into buf at sample `start`, wrapping around (for seamless loops)."""
    n = len(buf)
    start %= n
    end = start + len(x)
    if end <= n:
        buf[start:end] += x
    else:
        k = n - start
        buf[start:] += x[:k]
        rest = x[k:]
        while len(rest):
            m = min(len(rest), n)
            buf[:m] += rest[:m]
            rest = rest[m:]


def normalize(x, peak=0.89):
    m = np.max(np.abs(x))
    return x if m == 0 else x / m * peak


def rms_db(x):
    return 20 * np.log10(np.sqrt(np.mean(np.square(x))) + 1e-12)


def fade_tail(x, ms=8):
    k = min(len(x), int(SR * ms / 1000))
    if k:
        x[-k:] *= np.linspace(1, 0, k)[:, None] if x.ndim == 2 else np.linspace(1, 0, k)
    return x


def trim_silence(x, thresh=0.0008):
    idx = np.where(np.abs(x if x.ndim == 1 else x.max(axis=1)) > thresh)[0]
    return x if len(idx) == 0 else x[: idx[-1] + secs(0.02)]


def mix(*parts):
    """Sum signals of different lengths (each optionally (signal, gain))."""
    items = [(p, 1.0) if not isinstance(p, tuple) else p for p in parts]
    n = max(len(p) for p, _ in items)
    out = np.zeros(n)
    for p, g in items:
        out[:len(p)] += p * g
    return out
