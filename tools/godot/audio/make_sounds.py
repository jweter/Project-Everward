"""The game's machine sounds and music, computed from nothing: no recordings, no samples.

    python3 make_sounds.py [name ...]      # needs numpy, scipy and ffmpeg with libvorbis

Jeremy picked these from auditions on 2026-12-25. Output goes to
../world-spike/earned_eye/*.snd: Ogg Vorbis under a name Godot does not try to
import (as with *.surf); sound_files.gd reads it. Loops are cut where they fit
onto themselves. docs/SOUND_AND_MUSIC_MK1.md says what plays when.
"""
import subprocess
import sys
from pathlib import Path

import numpy as np
from scipy.signal import butter, sosfilt, fftconvolve, lfilter

OUT = Path(__file__).resolve().parent.parent / "world-spike" / "earned_eye"
SR = 48000
TAU = 2 * np.pi
def T(s): return np.arange(int(s * SR)) / SR
def rng(k): return np.random.default_rng(k)
def hz(m): return 440 * 2 ** ((m - 69) / 12)
def lp(x, f, o=2): return sosfilt(butter(o, f, 'low', fs=SR, output='sos'), x, axis=0)
def hp(x, f, o=2): return sosfilt(butter(o, f, 'high', fs=SR, output='sos'), x, axis=0)
def bp(x, a, b, o=2): return sosfilt(butter(o, [a, b], 'band', fs=SR, output='sos'), x, axis=0)
def curve(t, *pts): return np.interp(t, *zip(*pts))
def smooth(x, s):
    n = int(s * SR); k = np.hanning(n + 2); return fftconvolve(x, k / k.sum(), 'same')
def drift(n, f, seed):
    """Slow random curve, about unit deviation."""
    m = max(8, int(n / SR * f) + 6); p = rng(seed).standard_normal(m)
    return smooth(np.interp(np.linspace(0, m - 1, n), np.arange(m), p), .6 / f)
def modes(x, table):
    """Ring a metal structure: (Hz, seconds to fade, level)."""
    out = np.zeros(len(x))
    for f, d, g in table:
        r = np.exp(-6.9 / (d * SR)); w = TAU * f / SR
        out += g * lfilter([(1 - r) * 2 * np.sin(w) + 1e-9], [1, -2 * r * np.cos(w), r * r], x) * np.sqrt(d * SR) / 6
    return out
HULL = [(43, .5, 1), (71, .45, .8), (118, .4, .6), (187, .35, .42), (263, .3, .3), (411, .22, .18), (655, .16, .1)]
STEEL = [(212, .5, .7), (347, .6, .6), (583, .45, .5), (911, .4, .35), (1490, .3, .25), (2380, .2, .15), (3650, .12, .08)]
def pan(x, p): a = (p + 1) * np.pi / 4; return np.stack([x * np.cos(a), x * np.sin(a)], 1) * 1.2
def put(buf, x, at):
    i = int(at * SR); n = min(len(x), len(buf) - i)
    if n > 0: buf[i:i + n] += x[:n]
def room(x, secs, wet, bright=5000, pre=.02, seed=9):
    n = int(secs * SR); t = np.arange(n) / SR; ir = np.zeros((n, 2))
    for lo, hi, k in [(60, 300, 1.0), (300, 1200, 1.0), (1200, 3500, .72), (3500, 9000, .42)]:
        if lo > bright: break
        ir += bp(rng(seed + lo).standard_normal((n, 2)), lo, min(hi, bright + 100)) * np.exp(-6.9 * t / (secs * k))[:, None]
    ir *= (1 - np.exp(-t / .03))[:, None]; ir /= np.sqrt((ir ** 2).sum(0))
    ir = np.vstack([np.zeros((int(pre * SR), 2)), ir])
    return x + wet * np.stack([fftconvolve(x[:, c], ir[:, c])[:len(x)] for c in (0, 1)], 1)

# ---------- machines: a steady loop each, and what starts or ends it ----------
SECS = 5.5
def loop(x, secs=4.5, blend=.35):
    """Cuts a loop: finds where the sound comes closest to its own start, and blends over it."""
    x = x[int(.5 * SR):]; b = int(blend * SR); a = x[:b].sum(1); near = int(secs * SR); wide = int(.12 * SR)
    best = near - wide + int(np.argmax(fftconvolve(x[near - wide:near + b].sum(1), a[::-1], "valid")[:wide]))
    u = np.linspace(0, np.pi / 2, b)[:, None]
    c = np.clip(float(a @ x[best:best + b].sum(1)) / np.linalg.norm(a) / np.linalg.norm(x[best:best + b].sum(1)), 0, 1)
    out = x[:best].copy(); mix = np.sin(u) * x[:b] + np.cos(u) * x[best:best + b]
    out[:b] = mix / np.sqrt(1 + 2 * c * np.sin(u) * np.cos(u)); return out
def drill(close):
    t = T(SECS); n = len(t); r = rng(1); load = .75 + .12 * drift(n, 1.5, 12)
    rev = 38 * (1 + .03 * drift(n, 7, 2)); ph = TAU * np.cumsum(rev) / SR
    motor = sum(g * np.sin(k * ph + k) for k, g in [(1, .5), (2, .4), (6, .55), (12, .28), (18, .13), (24, .07)]) * .7
    bite = np.zeros(n)                                     # three teeth a turn, each landing a little differently
    hit = np.flatnonzero(np.diff(np.floor(3 * ph / TAU)) > 0); bite[hit] = r.uniform(.3, 1, len(hit)) * load[hit]
    crumb = np.zeros(n); k = r.integers(0, n, 6200); crumb[k] = r.pareto(2.5, 6200).clip(0, 6) * load[k]
    grit = r.standard_normal(n) * load * (.45 + .55 * np.abs(np.sin(1.5 * ph)) ** 3)
    if close:
        x = .22 * motor + bp(crumb, 900, 6000) * 1.6 + bp(grit, 500, 3800) * .5 + modes(bite, STEEL) * 2.4 + modes(bite, HULL) * 1.2
        side = bp(np.roll(crumb, 311), 1200, 7000) * .5
    else:
        x = lp(motor, 700) * .5 + modes(bite, HULL[2:]) * 5 + modes(bite, HULL[:2]) * 1.8 + modes(bite, STEEL[:3]) * 1.6
        x = lp(x + modes(grit * .05, HULL) * 1.4 + lp(crumb, 500) * .9 + .1 * load * np.sin(ph), 1500); side = lp(np.roll(grit, 400), 260) * .25
    return loop(room(np.stack([x + side, x - side], 1), .5, .14, 3000))
def engine():
    n = int(SECS * SR); w = rng(5).standard_normal((n, 2)); brown = lfilter([.02], [1, -.985], w, axis=0) * 3
    flut = (1 + .28 * drift(n, 11, 6) + .15 * drift(n, 31, 7))[:, None]
    x = (lp(brown, 95) * .6 + bp(w, 90, 420) + bp(w, 420, 2200) * .3) * flut + modes(w[:, 0] * .06, HULL[2:])[:, None] * 2.2
    return loop(room(x, 1.1, .2, 2500))
def engine_start():
    t = T(2.6); imp = np.zeros(len(t)); imp[100] = 1
    boom = np.sin(TAU * (46 * t + 5 * (1 - np.exp(-t * 9)))) * np.exp(-t * 2.4) * .5
    return room(pan(modes(lp(imp * 30, 2500), STEEL) * .9 + modes(imp * 14, HULL) * 3 + boom, 0), 1.1, .2, 2500)
def engine_stop():
    t = T(4.2); imp = np.zeros(len(t)); imp[100] = .8; imp[int(.13 * SR)] = .4
    tick = np.zeros(len(t))                                 # hot metal cooling, slower and slower
    for i, a in enumerate([.53, .7, .94, 1.24, 1.6, 2.08, 2.75]): tick[int(a * SR)] = .3 * .82 ** i
    return room(pan(modes(lp(imp * 30, 2500), STEEL) * .9 + modes(imp * 14, HULL) * 3 + modes(tick * 30, STEEL[2:]) * .8, 0), 1.1, .2, 2500)
def jets():
    w = rng(8).standard_normal((int(SECS * SR), 2))
    return loop(room(bp(w, 260, 900) + bp(w, 900, 3200) * .42 + bp(w, 3200, 8000) * .07 + lp(w, 120) * 2.4, .7, .16, 4000))
def valve():
    imp = np.zeros(int(.5 * SR)); imp[20] = 1
    return room(pan(modes(lp(imp * 14, 4000), STEEL) * .55 + modes(imp * 6, HULL) * 1.4, 0), .4, .12, 4000)
def arm(heavy):
    t = T(SECS); n = len(t); r = rng(11)
    if not heavy:
        ph = TAU * np.cumsum(104 * (1 + .006 * drift(n, 9, 3))) / SR
        x = sum(g * np.sin(k * ph + .7 * k + .25 * np.sin(ph / 7)) for k, g in [(1, .5), (2, .32), (3, .1), (5, .2), (7, .1), (10, .05)])
        x = .42 * lp(x + bp(r.standard_normal(n), 700, 2600) * .07 * (1 + .6 * np.sin(ph / 6)), 2200)
    else:
        ph = TAU * np.cumsum(40 * (1 + .03 * drift(n, 5, 4))) / SR
        whine = sum(g * np.sin(k * ph + k * k) for k, g in [(1, .2), (2, .45), (3, .5), (4, .35), (7, .28), (9, .16)]) * (1 + .3 * np.sin(ph / 9))
        teeth = np.zeros(n); h = np.flatnonzero(np.diff(np.floor(ph / TAU / 2.5)) > 0); teeth[h] = r.uniform(.35, 1, len(h)) * np.where(np.arange(len(h)) % 7 == 0, 1.8, 1)
        cr = np.sin(TAU * np.cumsum(230 + 60 * drift(n, 3, 5)) / SR); cr = np.sign(cr) * np.abs(cr) ** .4
        creak = bp(cr * np.clip(drift(n, 4, 6) - .9, 0, 1), 200, 1400)
        x = lp(whine, 900) * .3 + modes(lp(teeth * 5, 3000), STEEL) * .3 + modes(teeth * 3, HULL[2:]) * .9 + modes(teeth * 3, HULL[:2]) * .25 + creak * .22
    return loop(room(pan(x, 0) + pan(np.roll(x, 331), 0) * [[.15, -.15]], .5, .13, 3500))
def arm_stop(heavy):
    imp = np.zeros(int(1.1 * SR)); imp[100] = 1.3 if heavy else .5
    x = modes(lp(imp * 9, 1800 if heavy else 3500), STEEL) * .5 + modes(imp * (8 if heavy else 5), HULL) * (1.5 if heavy else 1)
    return room(pan(x, 0), .5, .13, 3500)
def chime():
    """The first notes of the Return Signal theme, asking, and asking again."""
    out = np.zeros((int(6.4 * SR), 2))
    for rep, at in enumerate((.02, 2.9)):
        for i, m in enumerate((69, 76)): put(out, pan(glass(m, 1.9), -.15 + .3 * i) * (.8 if rep == 0 else 1), at + i * .26)
        put(out, pan(glass(71, 2.0), 0) * .7, at + .78)
    return room(out, 1.6, .22, 5000)
def buzzer():
    """A worn buzzer, felt through the frame, louder each time."""
    out = np.zeros((int(6.2 * SR), 2))
    for g, at0 in ((.75, .02), (.87, 2.1), (1, 4.2)):
        for k in range(3):
            d = .19 if k < 2 else .5; t = T(d + .25); f = 311 if k < 2 else 233
            e = np.minimum(1, t / .006) * np.where(t < d, 1, np.exp(-(t - d) * 40))
            s = sum(np.sin(TAU * f * h * t) / h for h in (1, 3, 5, 7)) + .5 * sum(np.sin(TAU * f * 1.4983 * h * t) / h for h in (1, 3, 5))
            s = np.tanh(1.4 * s) * e * (1 + .2 * np.sin(TAU * 27 * t))
            put(out, pan(bp(s, 220, 2400) + .6 * modes(s * .05, HULL), 0) * g * .5, at0 + k * .27)
    return room(out, .5, .15, 3000)

# ---------- instruments ----------
def glass(m, d, seed=0):
    f = hz(m); t = T(d + 2.2); r = rng(m + seed)
    x = sum(g * np.exp(-t * k) * np.sin(TAU * f * q * t + r.uniform(0, 6)) for q, g, k in [(1, 1, 1.3), (1.003, .5, 1.1), (2.0, .3, 2.2), (2.76, .2, 3.8), (5.4, .09, 7), (8.9, .03, 14)] if f * q < 14000)
    return x * np.minimum(1, t / .004) * np.minimum(1, (t[-1] - t) / .5) * .4
def piano(m, d, v=.7):
    """Felt piano: stiff strings, two of them slightly apart, a soft hammer."""
    f = hz(m); t = T(d + 1.6); r = rng(m); x = np.zeros(len(t)); B = .0004 * 2 ** ((m - 60) / 14)
    for k in range(1, 15):
        fk = f * k * np.sqrt(1 + B * k * k)
        if fk > 7000: break
        g = np.exp(-k * (.62 - .28 * v)) * abs(np.sin(np.pi * k * .13)) * 2.6; q = .55 * (f / 260) ** .5 * (1 + .32 * k)
        for det in (-.0004, .00045): x += .5 * g * (.8 * np.exp(-t * q * 1.9) + .2 * np.exp(-t * q * .4)) * np.sin(TAU * fk * (1 + det) * t + r.uniform(0, .6))
    x *= np.minimum(1, t / .007) * np.where(t < d, 1, np.exp(-(t - d) * 4.5)) * np.minimum(1, (t[-1] - t) / .1)
    knock = lp(r.standard_normal(len(t)) * np.exp(-t * 55), 380) * .16 * v * np.minimum(1, t / .003)
    return (x + knock) * v
def bow(m, d, seed=0, rise=1.6, fall=2.0, bright=1.0, voices=4):
    """Strings: several players, each with their own vibrato and drift. Stereo."""
    f = hz(m); t = T(d + fall); n = len(t); out = np.zeros((n, 2))
    env = np.sin(np.clip(t / rise, 0, 1) * np.pi / 2) ** 1.5 * np.where(t < d, 1, np.cos(np.clip((t - d) / fall, 0, 1) * np.pi / 2) ** 2)
    for v in range(voices):
        r = rng(m * 97 + v + seed * 1000)
        vib = .0032 * np.clip((t - .5) / 1.5, 0, 1) * np.sin(TAU * r.uniform(4.4, 5.4) * t + r.uniform(0, 6)) + .0013 * drift(n, 1.5, m * 7 + v + seed) + r.uniform(-.0035, .0035)
        ph = TAU * np.cumsum(f * (1 + vib)) / SR + r.uniform(0, 6); x = np.zeros(n); top = (700 + 1500 * bright) 
        for k in range(1, int(min(26, 6500 / f)) + 1):
            fk = f * k; g = 1 / k / (1 + (fk / top) ** 2) ** (1.2 - .35 * 0) * (1 + .5 * np.exp(-((fk - 480) / 160) ** 2) + .35 * np.exp(-((fk - 1150) / 300) ** 2))
            x += g * env ** (1 + .06 * k) * np.sin(k * ph)
        x += bp(r.standard_normal(n), 1200, 4200) * .012 * env * bright
        out += pan(x, -.75 + 1.5 * (v + .5) / voices)
    return out * .28 / np.sqrt(voices)
def choir(m, d, seed=0, rise=2.0, fall=2.4, vowel='oo', voices=5):
    F = {'oo': [(330, 90, 1), (780, 110, .2), (2400, 200, .03)], 'ah': [(640, 110, 1), (1080, 130, .6), (2600, 220, .1)]}[vowel]
    f = hz(m); t = T(d + fall); n = len(t); out = np.zeros((n, 2))
    env = np.sin(np.clip(t / rise, 0, 1) * np.pi / 2) ** 2 * np.where(t < d, 1, np.cos(np.clip((t - d) / fall, 0, 1) * np.pi / 2) ** 2)
    for v in range(voices):
        r = rng(m * 31 + v + seed * 977 + 5)
        vib = .005 * np.clip((t - .8) / 2, 0, 1) * np.sin(TAU * r.uniform(4.8, 5.9) * t + r.uniform(0, 6)) + .0028 * drift(n, 2, m * 11 + v + seed) + r.uniform(-.005, .005)
        ph = TAU * np.cumsum(f * (1 + vib)) / SR + r.uniform(0, 6); x = np.zeros(n)
        for k in range(1, int(min(24, 4500 / f)) + 1):
            fk = f * k; g = sum(a / (1 + ((fk - c) / b) ** 2) for c, b, a in F) + (.35 if k == 1 else 0); x += g / k ** .35 * np.sin(k * ph)
        x += bp(r.standard_normal(n), 500, 3000) * .03
        out += pan(x * env, -.8 + 1.6 * (v + .5) / voices)
    return out * .22 / np.sqrt(voices)
def sub(m, d, rise=.4, fall=1.0):
    t = T(d + fall); f = hz(m); e = np.clip(t / rise, 0, 1) ** 2 * np.where(t < d, 1, np.cos(np.clip((t - d) / fall, 0, 1) * np.pi / 2) ** 2)
    return pan(np.tanh(1.3 * np.sin(TAU * f * t) + .25 * np.sin(2 * TAU * f * t)) * e, 0) * .34
def pulse(m, g=1.0, seed=0):
    t = T(.7); f = hz(m); x = np.sin(TAU * (f * t + 1.2 * (1 - np.exp(-t * 30)))) * np.exp(-t * 7) + .25 * np.sin(TAU * 2 * f * t) * np.exp(-t * 14)
    return pan((x + lp(rng(seed).standard_normal(len(t)) * np.exp(-t * 60), 700) * .3) * np.minimum(1, t / .003) * np.minimum(1, (.7 - t) / .05), 0) * .6 * g
THEME = [(0, 57), (1.5, 64), (3, 71), (5.5, 67)]             # A E B G, the repo's Return Signal theme

# ---------- music ----------
def liftoff():
    b = .75; L = 66; dry = np.zeros((L * SR, 2)); wet = np.zeros((L * SR, 2)); end = 56 * b     # engine stops at 42 s
    for i in range(112):
        at = i * b / 2; k = at / end
        if i % 2 == 0 or i >= 48: put(dry, pulse(33 if i % 2 == 0 else 45, (.35 + .6 * k) * (1 if i % 8 == 0 else .72 if i % 2 == 0 else .42), i), at)
    for s, g, up in ((8, .8, 0), (16, .85, 0), (24, .9, 0)):
        for o, m in THEME: put(wet, pan(piano(m + up, 2.6 * b, g), .12), (s + o) * b)
    ch = [(16, (45, 52, 60)), (24, (41, 53, 60)), (32, (45, 52, 59, 64)), (36, (41, 53, 57, 64)), (40, (48, 55, 59, 64)), (44, (43, 50, 59, 62)), (48, (41, 53, 60, 65, 69)), (52, (43, 55, 62, 67, 71))]
    for j, (s, c) in enumerate(ch):
        d = (ch[j + 1][0] if j + 1 < len(ch) else 56) - s; k = j / 7
        for m in c: put(wet, bow(m, d * b, j, 1.4 - .7 * k, .9 if j < 7 else .25, .35 + .9 * k) * (.5 + .6 * k), s * b)
        if s >= 32: put(dry, sub(min(c) - 12 if min(c) > 42 else min(c), d * b, .2, .3) * (.6 + .3 * k), s * b)
    for s, m, d in ((32, 69, 3), (35, 76, 5), (40, 83, 3.5), (43.5, 79, 4.5), (48, 81, 4), (52, 83, 4)):
        put(wet, bow(m, d * b, 40, .35, .8 if s < 52 else .3, 1.3, 5) * .85, s * b); put(wet, choir(m - 12, d * b, 3, .5, .8 if s < 52 else .3, 'ah') * .9, s * b)
    n = int(12 * SR); w = rng(77).standard_normal((n, 2)); t = np.arange(n) / SR
    put(wet, bp(w, 200, 2600) * ((t / 12) ** 3)[:, None] * .22, end - 12)
    for (o, m), p in zip(THEME, (-.3, .3, -.1, .1)): put(wet, pan(glass(m + 24, 3.4), p) * .5, end + 2.6 + o * 1.15)
    put(wet, choir(57, 11, 8, 4, 5) * .32, end + 4); put(wet, choir(64, 10, 8, 5, 5) * .28, end + 5)
    return dry + room(wet, 4.5, .42, 6500, .03)
def glasswing():
    b = 1.1; L = 74; x = np.zeros((L * SR, 2)); r = rng(4)
    ch = [(45, 60, 64, 71), (41, 60, 64, 67), (48, 59, 64, 74), (40, 59, 62, 67), (45, 60, 64, 71), (38, 60, 65, 69), (41, 57, 64, 67), (45, 59, 64, 69)]
    for i, c in enumerate(ch):
        s = i * 8 * b * .92
        for m in c[1:]: put(x, bow(m, 6.6 * b, i, 3, 3.2, .1, 3) * .30, s)
        put(x, pan(piano(c[0], 6 * b, .45), -.1), s); put(x, pan(piano(c[0] + 7, 5 * b, .3), -.05), s + 1.0 * b)
        for o in (2.5, 4.3, 5.7):
            if r.random() < .75: put(x, pan(glass(int(r.choice(c[1:])) + 24, 2), r.uniform(-.8, .8)) * r.uniform(.1, .22), s + (o + r.uniform(-.1, .1)) * b)
        if i in (0, 2, 4, 6):
            th = THEME if i in (0, 4) else [(0, 60), (1.5, 64), (3, 74), (5.5, 71)] if i == 2 else [(0, 60), (1.5, 67), (3, 72), (5.5, 71)]
            for o, m in th: put(x, pan(piano(m + 12, 3 * b, .62 if i != 4 else .72), .15), s + (o + .25) * b * 1.05 + r.uniform(0, .025))
    put(x, pan(piano(69, 5, .5), .1), 64.6)
    return room(x, 5.5, .5, 5500, .035)
def voices():
    L = 74; x = np.zeros((L * SR, 2)); d = 9.0
    ch = [((45, 52), (57, 64)), ((45, 53), (60, 64, 69)), ((45, 50), (57, 65, 72)), ((40, 52), (59, 64, 69)), ((41, 53), (60, 64, 72)), ((43, 50), (59, 67, 74)), ((45, 52), (59, 64, 69, 76))]
    for i, (lo, hi) in enumerate(ch):
        s = .3 + i * d * .98; g = (.5, .62, .75, .7, .9, 1, .8)[i]; last = i == 6
        for m in lo: put(x, bow(m, d - .3, i, 3, 3.6 if not last else 5, .25 + .3 * g, 5) * g * .9, s)
        for j, m in enumerate(hi): put(x, choir(m, d - .8, i, 3.2, 3.2 if not last else 4.5, 'oo' if i < 4 or last else 'ah', 6) * g * .8, s + .5 * j)
        if i >= 2: put(x, sub(lo[0] - 12, d - 1.5, 3, 3) * .32 * g, s)
    for k, (o, m) in enumerate(((0, 69), (3, 76), (6, 83), (11, 79))): put(x, bow(m, 3.2 if k < 3 else 5, 60, 1.1, 2, .7, 3) * .42, 28 + o)
    return room(x, 6.5, .6, 5000, .04)
# name: [maker, loudness in LUFS (None: peak at 0.5), kind]
SOUNDS = {
    "drill": [lambda: drill(False), -20, "loop"], "cutter": [lambda: drill(True), -20, "loop"],
    "engine": [engine, -18, "loop"], "engine_start": [engine_start, None, "once"], "engine_stop": [engine_stop, None, "once"],
    "jets": [jets, -21, "loop"], "valve": [valve, None, "once"],
    "arm": [lambda: arm(False), -23, "loop"], "arm_stop": [lambda: arm_stop(False), None, "once"],
    "arm_heavy": [lambda: arm(True), -22, "loop"], "arm_heavy_stop": [lambda: arm_stop(True), None, "once"],
    "chime": [chime, -21, "once"], "buzzer": [buzzer, -21, "once"],
    "music_liftoff": [liftoff, -17, "music"], "music_piano": [glasswing, -19, "music"], "music_voices": [voices, -19, "music"],
}
def loud(x):
    """Gated loudness, close to LUFS."""
    y = hp(x, 60); y = y + .58 * hp(y, 1700); p = np.array([(y[i:i + 19200] ** 2).mean(0).sum() for i in range(0, max(1, len(y) - 19200), 4800)]) + 1e-12
    g = p[p > 1e-7]; g = g[g > g.mean() * .1]; return -.7 + 10 * np.log10(g.mean())
def finish(name):
    make, target, kind = SOUNDS[name]; x = make()
    if kind != "loop": x = hp(x, 24)                       # a filter that starts from rest would break a seam
    for _ in range(3):
        x = x * (10 ** ((target - loud(x)) / 20) if target else .5 / np.abs(x).max()); a = np.abs(x)
        x = np.where(a > .55, np.sign(x) * (.55 + .32 * np.tanh((a - .55) / .32)), x)
    if kind != "loop":
        f = int((1.5 if kind == "music" else .12) * SR); x[-f:] *= np.cos(np.linspace(0, np.pi / 2, f))[:, None] ** 2; x[:96] *= np.linspace(0, 1, 96)[:, None]
    return x
def main():
    for name in sys.argv[1:] or SOUNDS:
        x = finish(name); quality = "5" if name.startswith("music") else "4"
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-", "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact",
                        "-c:a", "libvorbis", "-q:a", quality, "-f", "ogg", str(OUT / (name + ".snd"))], input=x.astype("<f4").tobytes(), check=True)
        print(f"{name}: {len(x) / SR:.2f} s, loudness {loud(x):.1f}, peak {np.abs(x).max():.2f}", flush=True)
if __name__ == "__main__":
    main()
