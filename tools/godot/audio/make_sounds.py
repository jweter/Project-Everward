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
# ---------- more for the long hours in orbit ----------
# Each has its own key, pulse and lead instrument, so that one is not mistaken for the other.
def low_line(m, d, g=1.0, seed=0): return bow(m, d, 90 + seed, .5, 1.1, .55, 2) * g
def sweep(x, lo, hi, period, seed=0):
    """A filter that opens and closes: a cross between a dark and a bright copy."""
    t = np.arange(len(x)) / SR; k = (.5 - .5 * np.cos(TAU * t / period + seed))[:, None]
    return lp(x, lo) * (1 - k) + lp(x, hi) * k
def far():
    """Sparse piano in F lydian, every phrase answered an octave up by nobody."""
    L = 138; x = np.zeros((L * SR, 2)); r = rng(21)
    roots = [41, 48, 43, 45, 41, 50, 43, 48, 41]; tunes = [(72, 76, 79), (76, 74, 71), (74, 79, 83), (72, 76, 71), (77, 76, 72), (74, 69, 76), (79, 74, 71), (76, 72, 67), (72, 76, 77)]
    for i, (root, tune) in enumerate(zip(roots, tunes)):
        s = .6 + i * 14.2
        put(x, pan(piano(root, 9, .42), -.25), s); put(x, pan(piano(root + 7, 8, .3), -.15), s + 1.9); put(x, pan(piano(root + 16, 7, .26), -.05), s + 3.1)
        for k, m in enumerate(tune): put(x, pan(piano(m, 5.5, .5 - .05 * k), .2), s + 4.4 + k * (1.7 + r.uniform(-.1, .12)))
        if i % 2: put(x, pan(piano(tune[0] + 12, 5, .24), .5), s + 10.9)
        if i >= 2: put(x, bow(root + 12, 10, i, 4, 4, .05, 3) * .22, s + 1)
    return room(x, 7, .62, 4800, .05)
def orrery():
    """Three rings of notes, 3, 4 and 5 to the turn, that meet again and again."""
    turn = 6.4; turns = 22; L = int(turn * turns + 10); x = np.zeros((L * SR, 2)); r = rng(22)
    chords = [(50, 57, 62, 66, 69), (47, 54, 62, 66, 71), (43, 55, 62, 67, 71), (45, 57, 61, 64, 69)]
    for i in range(turns):
        c = chords[(i // 2) % 4]; s = .5 + i * turn; k = np.sin(np.pi * (i + .5) / turns) ** .6
        for j in range(3): put(x, pan(piano(c[2 + j % 3], 3, .34 + .14 * k), -.35), s + j * turn / 3 + r.uniform(0, .015))
        if i >= 2:
            for j in range(4): put(x, pan(piano(c[1 + (j * 2) % 4] + 12, 2.2, .24 + .16 * k), .35), s + j * turn / 4 + r.uniform(0, .015))
        if i >= 5:
            for j in range(5): put(x, pan(glass(c[j] + 24, 1.6), -.7 + .35 * j) * .13 * k, s + j * turn / 5)
        if i % 2 == 0: put(x, pan(piano(c[0] - 12, 7, .45), 0), s); put(x, bow(c[0], 11, i, 3.5, 3.5, .15, 3) * .22 * k, s)
        if i in (8, 12, 16): put(x, bow(c[4] + 12, 9, 61 + i, 2.5, 3, .5, 3) * .28, s)
    return room(x, 4.5, .42, 6000, .03)
def tide():
    """Strings that come in and go out in E minor, one long breath after another."""
    L = 150; x = np.zeros((L * SR, 2)); d = 15.5
    ch = [((40, 47), (59, 64)), ((36, 48), (60, 64, 67)), ((45, 52), (60, 64, 69)), ((47, 54), (59, 62, 66)), ((40, 52), (59, 67, 71)), ((43, 50), (59, 62, 74)), ((36, 48), (64, 67, 71)), ((45, 52), (57, 64, 72)), ((40, 47), (59, 64, 71))]
    for i, (lo, hi) in enumerate(ch):
        s = .4 + i * d; g = (.45, .6, .7, .65, .9, 1, .9, .7, .5)[i]
        for m in lo: put(x, bow(m, d - 4, 20 + i, 5, 6, .2 + .25 * g, 4) * g * .85, s)
        for j, m in enumerate(hi): put(x, bow(m, d - 5.5, 30 + i, 5, 6, .3 + .4 * g, 4) * g * .6, s + .9 * j)
        if 3 <= i <= 7: put(x, sub(lo[0] - 12 if lo[0] > 40 else lo[0], d - 5, 5, 5) * .3 * g, s)
    for o, m, n in ((62, 71, 5), (68, 74, 4), (73, 76, 7), (82, 79, 5), (88, 78, 4), (93, 76, 8)): put(x, bow(m, n, 70, 1.6, 2.6, .8, 3) * .5, o)
    return room(x, 6.5, .55, 5200, .04)
def workshop():
    """A quiet motor in G: plucked pulses whose filter opens and closes. For watching machines work."""
    b = .3; bars = 40; L = int(bars * 8 * b + 9); dry = np.zeros((L * SR, 2)); wet = np.zeros((L * SR, 2)); r = rng(24)
    chords = [(43, 55, 59, 62, 69), (41, 53, 60, 64, 67), (48, 55, 60, 64, 74), (50, 57, 62, 65, 69)]; order = (0, 2, 3, 1, 4, 2, 3, 1)
    for i in range(bars):
        c = chords[(i // 2) % 4]; k = np.sin(np.pi * (i + .5) / bars) ** .7
        for j in range(8):
            if i < 4 and j % 2: continue
            m = c[order[j]] + (12 if j == 4 and i % 4 == 3 else 0); t = T(1.1); f = hz(m)
            tone = sum(np.sin(TAU * f * h * t) * np.exp(-t * (3 + 1.9 * h)) / h for h in range(1, 9)) * np.minimum(1, t / .004)
            put(wet, pan(tone, .5 * np.sin(j * 1.9 + i)) * (.17 if j % 4 else .24) * (.5 + .5 * k), (i * 8 + j) * b + r.uniform(0, .008))
        if i >= 6 and i < bars - 3: put(dry, pulse(c[0] - 12 if c[0] > 45 else c[0], .34 * k, i), i * 8 * b); put(dry, pulse(c[0], .16 * k, i + 99), (i * 8 + 5) * b)
        if i % 2 == 0 and i >= 4:
            for m in c[1:4]: put(wet, bow(m, 15 * b, i, 2, 2, .15, 3) * .24 * k, i * 8 * b)
    for o, m, n in ((12, 74, 9), (16, 71, 6), (18, 72, 9), (22, 69, 8), (26, 79, 10), (30, 76, 6), (32, 74, 12)): put(wet, bow(m, n * b * 1.6, 80, .8, 1.8, .7, 3) * .42, o * 8 * b)
    return dry + sweep(room(wet, 3.6, .38, 6000, .03), 900, 5200, 52)
def cello():
    """One low voice over a held fifth in C minor. It takes its time."""
    L = 146; x = np.zeros((L * SR, 2))
    for i, (a, c) in enumerate(((36, 43), (36, 43), (44, 51), (43, 50), (41, 48), (36, 43))):
        for m in (a, c): put(x, bow(m, 20, 40 + i, 6, 7, .1, 4) * (.38 if i else .28), .3 + i * 23)
    tune = [(9, 48, 5), (14, 51, 2.5), (16.5, 50, 2.5), (19, 43, 7), (30, 48, 4), (34, 55, 5), (39, 53, 2.5), (41.5, 51, 6), (52, 56, 5), (57, 55, 2.5), (59.5, 51, 2.5), (62, 48, 7), (73, 50, 4), (77, 55, 3), (80, 58, 3), (83, 62, 8), (95, 60, 5), (100, 56, 3), (103, 53, 3), (106, 55, 8), (118, 51, 4), (122, 50, 3), (125, 48, 11)]
    for k, (s, m, d) in enumerate(tune): put(x, low_line(m, d, .62 + .18 * np.sin(np.pi * k / len(tune)), k % 3), s)
    for s, m in ((28, 75), (50, 79), (71, 74), (92, 84), (115, 79), (134, 72)): put(x, pan(glass(m, 4), .4) * .16, s); put(x, pan(glass(m + 7, 4), -.4) * .1, s + .9)
    return room(x, 5.5, .48, 4600, .035)
def lanterns():
    """Bells far apart in A major pentatonic, with a choir that only breathes."""
    L = 132; x = np.zeros((L * SR, 2)); r = rng(26); scale = [69, 71, 73, 76, 78, 81, 83, 85, 88]; at = 1.0; i = 4
    while at < L - 14:
        i = int(np.clip(i + r.integers(-2, 3), 0, 8)); p = r.uniform(-.8, .8); g = r.uniform(.16, .34)
        put(x, pan(glass(scale[i], 4, 3), p) * g, at)
        if r.random() < .45: put(x, pan(glass(scale[max(0, i - 2)], 4, 5), -p) * g * .7, at + .42)
        at += r.choice([1.4, 2.1, 2.1, 2.8, 4.2])
    for k, c in enumerate(((57, 64), (54, 61), (50, 57, 66), (52, 59, 64), (57, 64, 73), (50, 62, 66), (57, 64))):
        for m in c: put(x, choir(m, 11, 50 + k, 5, 6, 'oo', 5) * (.34 if k else .25), 3 + k * 17.5)
    return room(x, 6.5, .6, 6500, .05)
# ---------- fanfares: an upgrade is finished ----------
def brass(m, d, loud=1.0, seed=0, players=3, kind="trumpet", fall=.16):
    """Horns: the tone brightens as it is blown harder, each player lands and drifts a little apart."""
    f = hz(m); t = T(d + fall + .1); n = len(t); out = np.zeros((n, 2))
    top, bump = {"trumpet": (2600, 1250), "horn": (1100, 480), "trombone": (1500, 620)}[kind]
    for v in range(players):
        r = rng(m * 53 + v + seed * 1009); late = r.uniform(0, .012); u = np.clip(t - late, 0, None)
        blow = np.interp(u, [0, .028, .09, max(.1, d * .6), max(.11, d), d + fall], [0, 1, .8, .86, .9 if d > .5 else .7, 0]) ** 1.2
        vib = .0042 * np.clip((u - .35) / .5, 0, 1) * np.sin(TAU * r.uniform(5.0, 5.8) * u + r.uniform(0, 6))
        scoop = -.022 * np.exp(-u / .022)
        ph = TAU * np.cumsum(f * (1 + vib + scoop + .0009 * drift(n, 2, m * 3 + v) + r.uniform(-.0022, .0022))) / SR + r.uniform(0, 6); x = np.zeros(n)
        for k in range(1, int(min(28, 11000 / f)) + 1):
            fk = f * k; g = (1 / (1 + (fk / (top * (.6 + .6 * loud))) ** 2.2)) * (.55 + np.exp(-((fk - bump) / (bump * .55)) ** 2))
            x += g * blow ** (1 + .16 * k) * np.sin(k * ph + .3 * k)
        x += bp(r.standard_normal(n), 900, 5000) * .05 * blow * np.exp(-u * 9)
        out += pan(np.tanh(x * .5) * 1.6, -.5 + (v + .5) / players)
    return out * .2 * loud / np.sqrt(players)
def timpani(m, g=1.0, seed=0):
    t = T(1.9); f = hz(m) * (1 + .03 * np.exp(-t * 26)); ph = TAU * np.cumsum(f) / SR
    x = sum(a * np.sin(q * ph) * np.exp(-t * k) for q, a, k in [(1, 1, 2.6), (1.5, .55, 3.4), (1.99, .35, 4.6), (2.44, .2, 6.5)])
    x += lp(rng(seed + 300).standard_normal(len(t)), 900) * np.exp(-t * 45) * 1.1
    return pan(x * np.minimum(1, t / .002) * np.minimum(1, (1.9 - t) / .2), -.2) * .42 * g
def snare(g=1.0, seed=0):
    t = T(.24); r = rng(seed + 500); w = r.standard_normal((len(t), 2))
    x = bp(w, 1500, 9000) * np.exp(-t * 26)[:, None] * .8 + (np.sin(TAU * 196 * t) * np.exp(-t * 38) * .5)[:, None]
    return x * np.minimum(1, t / .001)[:, None] * .34 * g
def cymbals(g=1.0, secs=3.6, seed=0):
    """A pair, clashed: two plates of dense, unrelated partials that meet a hair apart, then shimmer."""
    t = T(secs); n = len(t); r = rng(seed + 700); out = np.zeros((n, 2))
    for plate, late in ((0, 0.0), (1, .014)):
        u = np.clip(t - late, 0, None); x = np.zeros(n)
        for f in np.exp(r.uniform(np.log(310), np.log(11500), 90)):
            x += np.sin(TAU * f * u + r.uniform(0, 6)) * np.exp(-u * r.uniform(.7, 1.6) * (.75 + f / 6500)) * r.uniform(.4, 1)
        w = r.standard_normal(n)
        hiss = hp(w, 5200) * np.exp(-u * 1.7) * 1.5 + bp(w, 1800, 6000) * np.exp(-u * 4.5) * 1.6 + hp(w, 3000) * np.exp(-u * 28) * 3.4
        x = (x / 9 + hiss) * (1 - np.exp(-u / .0012)); out += pan(x, -.45 if plate == 0 else .45)
    return out * np.minimum(1, (secs - t) / .5)[:, None] * .14 * g
def swell(secs, g=1.0, seed=0):
    """A cymbal rolled up into the hit."""
    t = T(secs); w = rng(seed + 800).standard_normal((len(t), 2))
    return hp(w, 4200) * ((t / secs) ** 3.2 * np.minimum(1, (secs - t) / .012))[:, None] * .12 * g
def shout(secs, high, r):
    """One person in the crowd: yeah, or whoo, each with their own throat and their own moment."""
    t = T(secs); n = len(t); whoo = r.random() < .38; s = np.linspace(0, 1, n)
    base = (r.uniform(260, 420) if high else r.uniform(150, 250)) * (1.35 if whoo else 1)
    pitch = base * np.interp(s, [0, .18, .5, 1], [.8, 1.18, 1.05, .72] if not whoo else [.72, 1.25, 1.45, .95]) * (1 + .012 * drift(n, 6, int(r.integers(1e6))))
    ph = TAU * np.cumsum(pitch) / SR
    a, b = ([(330, 100), (850, 140)], [(380, 100), (950, 150)]) if whoo else ([(420, 90), (2050, 220)], [(820, 150), (1350, 200)])
    m = np.clip(s / .32, 0, 1); size = r.uniform(1.0, 1.16) if high else r.uniform(.88, 1.0)
    form = [((a[i][0] + (b[i][0] - a[i][0]) * m) * size, a[i][1] * 1.2) for i in (0, 1)] + [(np.full(n, 2750 * size), 330)]
    x = np.zeros(n)
    for k in range(1, 15):
        fk = pitch * k; x += sum(g / (1 + ((fk - c) / w) ** 2) for (c, w), g in zip(form, (1, .75, .3))) * np.sin(k * ph + k) * (fk < 7000)
    rough = 1 + .3 * np.sin(ph / 2) * r.uniform(0, 1)
    x = x * rough + bp(r.standard_normal(n), 700, 4500) * .16
    return np.tanh(x * 1.3) * np.interp(s, [0, .07, .55, 1], [0, 1, .85, 0])
def crowd(secs, people, claps, seed=0):
    """A cheer that breaks out all at once and dies away in applause."""
    r = rng(seed + 900); n = int(secs * SR); out = np.zeros((n, 2))
    for i in range(people):
        at = abs(r.normal(0, .13)) if i < people * .45 else r.uniform(.15, secs * .66); d = r.uniform(.55, 1.5); far = r.uniform(.25, 1)
        x = shout(d, r.random() < .55, r); x = lp(x, 1600 + 5200 * far)
        put(out, pan(x, r.uniform(-.95, .95)) * far * (1 - .3 * at / secs), at)
    for i in range(max(2, people // 22)):                 # somebody always whistles
        t = T(.62); f = r.uniform(1900, 2500) * np.interp(t, [0, .12, .3, .62], [.8, 1.25, 1.0, 1.35])
        put(out, pan(np.sin(TAU * np.cumsum(f) / SR) * np.sin(np.pi * t / .62) ** .6, r.uniform(-.8, .8)) * .2, r.uniform(.25, secs * .5))
    hands = [bp(r.standard_normal(int(.035 * SR)), lo, lo * 2.6) * np.exp(-T(.035) * r.uniform(110, 200)) for lo in r.uniform(700, 1700, 24)]
    for i in range(claps):
        at = secs * .93 * r.beta(1.3, 1.9); put(out, pan(hands[int(r.integers(24))], r.uniform(-1, 1)) * r.uniform(.3, 1.3), at)
    t = np.arange(n) / SR
    return out * np.interp(t, [0, .1, secs * .3, secs * .6, secs], [0, .8, 1.3, 1.7, 0])[:, None] * .75 / np.sqrt(people)
def band(L, notes, hits, rolls, cheer, beat):
    """notes: (beat, midi, beats, loud, kind); hits: (beat, size, timpani note); rolls: (beat from, beats)."""
    x = np.zeros((int(L * SR), 2)); hall = np.zeros_like(x)
    for i, (s, m, d, g, kind) in enumerate(notes): put(hall, brass(m, d * beat * .92, g, i, 3 if kind == "trumpet" else 2, kind), s * beat + .03)
    for i, (s, g, m) in enumerate(hits):
        put(hall, timpani(m, g, i), s * beat + .03)
        if g >= .8: put(x, cymbals(g, 4.2, i) * 1.3, s * beat + .03); put(hall, swell(min(.9, max(.3, s * beat)), g, i), max(0, s * beat + .03 - min(.9, max(.3, s * beat))))
    for i, (s, d) in enumerate(rolls):
        k = max(2, int(d * beat / .058))
        for j in range(k): put(hall, snare(.25 + .6 * j / k, i * 100 + j), (s + d * j / k) * beat + .03)
    people, claps, at, secs = cheer
    put(hall, crowd(secs, people, claps, people) * 1.7, at * beat - .05)
    return x + room(hall, 1.9, .3, 7000, .018)
def chord(s, notes, d, g): return [(s, m, d, g, "trumpet" if m >= 67 else "horn" if m >= 55 else "trombone") for m in notes]
def fanfare_1():
    """Three quick calls and a leap: ta-ta-ta TAA, ta TAAA."""
    n = [(i / 3, 69, .3, .75, "trumpet") for i in range(3)] + [(i / 3, 64, .3, .7, "horn") for i in range(3)]
    n += chord(1, (45, 57, 64, 69, 73), .95, .9) + chord(2, (50, 57, 66, 74), .6, .85) + chord(2.67, (52, 59, 68, 76), .32, .9) + chord(3, (45, 52, 57, 64, 69, 73, 76, 81), 3.2, 1.1)
    return band(6.4, n, [(1, .55, 45), (3, 1, 45)], [(0, .95), (2, .95)], (85, 420, 3, 4.4), .46)
def fanfare_2():
    """A dotted climb, the horns answering underneath."""
    n = chord(0, (57, 64, 69), .68, .75) + chord(.75, (69,), .22, .7) + chord(1, (50, 57, 66, 71, 74), .7, .85) + chord(1.75, (74,), .22, .8) + chord(2, (52, 59, 64, 71, 76), .92, .95)
    n += chord(3, (45, 52, 57, 64, 69, 73, 76, 81), 3.4, 1.1) + [(3.5, 64, .4, .7, "horn"), (4, 69, .4, .75, "horn"), (4.5, 73, 1.6, .8, "horn")]
    return band(6.4, n, [(0, .5, 45), (2, .6, 52), (3, 1, 45)], [(2, .95)], (80, 460, 3, 4.4), .46)
def fanfare_3():
    """The Return Signal, A E B G, given to the trumpets, and turned to a bright A."""
    n = [(0, 69, .45, .8, "trumpet"), (.5, 76, .45, .85, "trumpet"), (1, 83, .9, .95, "trumpet"), (2, 79, .9, .95, "trumpet")]
    n += chord(0, (45, 57, 64), .9, .75) + chord(1, (52, 59, 64, 71), .9, .8) + chord(2, (43, 55, 62, 71, 74), .92, .9) + chord(3, (45, 52, 57, 64, 69, 73, 76, 81), 3.3, 1.1)
    return band(6.4, n, [(0, .5, 45), (1, .5, 40), (2, .6, 43), (3, 1, 45)], [(2, .95)], (90, 420, 3, 4.4), .46)
def fanfare_grand():
    """For the great ones: the whole theme, two clashes, voices, and a crowd that will not stop."""
    n = [(0, 57, .3, .7, "horn"), (.33, 57, .3, .7, "horn"), (.67, 57, .3, .75, "horn")]
    n += [(1, 69, .95, .85, "trumpet"), (2, 76, .95, .9, "trumpet"), (3, 83, 1.4, 1, "trumpet"), (4.5, 81, .45, .9, "trumpet"), (5, 79, .95, .95, "trumpet"), (6, 76, .6, .9, "trumpet"), (6.67, 74, .3, .85, "trumpet")]
    n += chord(1, (45, 57, 64), 1.9, .8) + chord(3, (41, 53, 60, 69, 72), 1.9, .9) + chord(5, (43, 55, 62, 71), .95, .9) + chord(6, (52, 59, 68, 71), .95, .95)
    n += chord(7, (33, 45, 52, 57, 64, 69, 73, 76, 81), 1.8, 1.1) + chord(9, (50, 57, 66, 74, 78), .9, 1) + chord(10, (33, 45, 52, 57, 64, 69, 73, 76, 81, 85), 4, 1.15)
    x = band(11.5, n, [(1, .6, 45), (3, .85, 41), (5, .5, 43), (6, .6, 40), (7, 1, 45), (9, .6, 50), (10, 1.1, 45)], [(0, .95), (5, 1.95), (9, .95)], (150, 1100, 7, 7.6), .48)
    for m, s, d in ((57, 7, 7), (64, 7, 7), (69, 7, 7), (73, 7, 7)): put(x, choir(m, d * .48, 5, .25, 1.2, "ah", 5) * .55, s * .48)
    return x
# ---------- the calmer ways to say it: no crowd, no clash ----------
# They land where the horns land, 1.41 s (and 1.47, 3.39, 4.83 s for the great ones), because
# the picture does too. Each has two short forms that take turns, and a long one.
LAND, LANDS = 1.41, (1.47, 3.39, 4.83)
def harp(m, d, v=.7):
    """A plucked string: bright for a moment, then round."""
    f = hz(m); t = T(d); r = rng(m + 400); x = np.zeros(len(t))
    for k in range(1, 18):
        if f * k > 9000: break
        x += abs(np.sin(np.pi * k * .22)) / k ** (1.5 - .4 * v) * np.exp(-t * (.9 + .55 * k) * (f / 330) ** .4) * np.sin(TAU * f * k * (1 + .00006 * k * k) * t + r.uniform(0, .5))
    return x * np.minimum(1, t / .003) * np.minimum(1, (d - t) / .25) * v
def great_bell(m, d, v=1.0):
    """One bell as tall as a person, struck with a soft log. Its partials beat slowly. It is cast
    with a major third, as few bells are, so that it does not mourn."""
    f = hz(m); t = T(d); r = rng(m + 600); out = np.zeros((len(t), 2))
    for q, g, k in [(.5, .55, .28), (1, 1, .42), (1.25, .45, .7), (1.5, .28, .9), (2, .62, .8), (2.52, .2, 1.5), (3.01, .24, 1.8), (4.1, .13, 2.8), (5.4, .07, 4), (6.8, .04, 6)]:
        for side, beat in ((-.5, -.35), (.5, .35)):
            out += pan(g * np.exp(-t * k) * np.sin(TAU * (f * q + beat * q ** .5) * t + r.uniform(0, 6)), side) * .5
    knock = lp(r.standard_normal(len(t)), 500) * np.exp(-t * 30) * .5
    return (out + pan(knock, 0)) * (np.minimum(1, t / .009) * np.minimum(1, (d - t) / .8))[:, None] * .3 * v
def pad(m, d, rise, fall, seed=0, top=2600):
    """A wide, slow tone that opens as it rises."""
    f = hz(m); t = T(d + fall); n = len(t); out = np.zeros((n, 2)); r = rng(m * 13 + seed)
    e = np.sin(np.clip(t / rise, 0, 1) * np.pi / 2) ** 2 * np.where(t < d, 1, np.cos(np.clip((t - d) / fall, 0, 1) * np.pi / 2) ** 2)
    for v in range(5):
        ph = TAU * np.cumsum(f * (1 + r.uniform(-.004, .004) + .0012 * drift(n, .7, m * 5 + v + seed))) / SR + r.uniform(0, 6)
        x = sum(np.sin(k * ph) / k / (1 + (f * k / (top * (.15 + .85 * e))) ** 2) for k in range(1, int(min(20, 8000 / f)) + 1))
        out += pan(x * e, -.9 + .45 * v)
    return out * .12
def air(secs, peak, g=1.0, seed=0):
    """Breath that gathers until the moment, and lets go."""
    t = T(secs); w = rng(seed + 850).standard_normal((len(t), 2))
    e = np.where(t < peak, (t / peak) ** 2.6, np.exp(-(t - peak) * 2.2)) * np.minimum(1, (secs - t) / .2)
    return bp(w, 500, 5200) * e[:, None] * .1 * g
def hall(L, parts, secs=3.0, wet=.4, bright=6500):
    """parts: (the moment it starts, the sound, how loud); room for all of them."""
    x = np.zeros((int(L * SR), 2))
    for at, s, g in parts: put(x, (pan(s, 0) if s.ndim == 1 else s) * g, max(0, at))
    return room(x, secs, wet, bright, .025)
def warm(which):
    """Horns alone, played softly in a large hall, over low strings."""
    def horns(at, notes, d, g): return [(at, brass(m, d, g, i, 3, "horn" if m >= 52 else "trombone", .5), .95) for i, m in enumerate(notes)]
    if which < 2:
        call = [(0, (57, 64), .42), (.46, (59, 66), .42), (.92, (61, 69), .44)] if which == 0 else [(0, (62, 66), .66), (.7, (61, 69), .3), (1.05, (64, 71), .32)]
        p = [q for at, c, d in call for q in horns(at, c, d, .55)]
        p += horns(LAND, (45, 57, 64, 69, 73) if which == 0 else (50, 57, 62, 66, 74), 2.6, .68) + [(LAND, timpani(45 if which == 0 else 50, .5), .8)]
        p += [(LAND - .25, bow(m, 2.9, 7, .3, 1.5, .5, 4), .5) for m in ((57, 64, 73, 76) if which == 0 else (50, 62, 69, 78))]
        return hall(6.4, p, 2.8, .42, 5500)
    p = horns(0, (57, 64), .45, .5) + horns(.5, (59, 66), .45, .52) + horns(1, (61, 69), .44, .56)
    p += horns(LANDS[0], (50, 57, 66, 74), .9, .64) + horns(2.43, (52, 59, 68, 76), .92, .66) + horns(LANDS[1], (54, 61, 69, 78), .9, .7) + horns(4.35, (52, 59, 68, 76), .4, .5)
    p += horns(LANDS[2], (45, 52, 57, 64, 69, 73, 76, 81), 3.6, .95) + [(at, timpani(m, g), .8) for at, m, g in ((LANDS[0], 50, .7), (LANDS[1], 42, .8), (LANDS[2], 45, 1.1))]
    for at, c, d in ((LANDS[0] - .2, (50, 62, 69), 1.9), (LANDS[1] - .2, (54, 61, 69), 1.4), (LANDS[2] - .25, (57, 64, 73, 76, 81), 4.2)): p += [(at, bow(m, d, 8, .3, 1.5, .6, 4), .5) for m in c]
    return hall(10.5, p, 3.2, .42, 5800)
def touch(at, notes, g):
    """What gives a soft chord its moment: a drum under it and plucked strings on it."""
    return [(at, timpani(notes[0] if notes[0] < 52 else notes[0] - 12, .75 * g), 1)] + [(at + .012 * i, pan(harp(m, 2.4, .8), -.4 + .8 * i / len(notes)), .7 * g) for i, m in enumerate(notes)]
def strings(which):
    """A string section and voices that swell up into the light."""
    if which < 2:
        a, b = (((50, 57, 62, 66), (45, 57, 64, 69, 73, 76)), ((53, 57, 60, 69), (50, 57, 62, 66, 69, 78)))[which]
        p = [(0, bow(m, LAND - .1, 1, 1.2, .5, .7, 5), .8) for m in a] + [(LAND - .3, bow(m, 2.9, 2, .32, 1.9, 1.1, 5), .8) for m in b]
        p += [(LAND - .35, choir(m, 2.8, 3, .4, 2, "ah", 5), .75) for m in b[-3:]] + [(LAND - .25, sub(b[0] - 12, 2.2, .25, 1.6), .6)]
        p += touch(LAND, b, .9)
        p += up_notes(LAND, .15, (b[-1] - 12, b[-1] - 5, b[-1]), .4)
        return hall(6.4, p, 3.4, .45, 6500)
    ch = [(0, (57, 64, 69), LANDS[0]), (LANDS[0], (50, 57, 66, 74), 1.92), (LANDS[1], (54, 61, 69, 78), 1.44), (LANDS[2], (45, 57, 64, 69, 73, 76, 81), 3.6)]
    p = []
    for i, (at, c, d) in enumerate(ch):
        s = max(0, at - .3); k = (.65, .75, .85, 1)[i]
        p += [(s, bow(m, d, 10 + i, .9 if i == 0 else .34, .7 if i < 3 else 2, .6 + .2 * i, 5), .8 * k) for m in c] + [(s, choir(m, d, 20 + i, .9 if i == 0 else .4, .7 if i < 3 else 2.2, "oo" if i < 2 else "ah", 5), .7 * k) for m in c[-2:]]
        if i: p += touch(at, c, (.6, .7, 1.1)[i - 1]) + [(at - .25, sub(c[0] - 12 if c[0] > 47 else c[0], d - .2, .25, .8), .6 * k)]
    return hall(10.5, p + up_notes(LANDS[2], .15, (69, 76, 81), .4), 3.8, .48, 6500)
def up_notes(land, step, notes, g):
    """Small glass notes that arrive at the moment, and one after it."""
    return [(land - step * (len(notes) - 1 - i), pan(glass(m + 12, 1.6), -.4 + .8 * i / max(1, len(notes) - 1)), g * (.7 + .3 * i / max(1, len(notes) - 1))) for i, m in enumerate(notes)]
def grand_piano(which):
    """A piano that climbs, opens its hands, and has strings held under it."""
    def run(land, step, notes, v): return [(land - step * (len(notes) - i), pan(piano(m, 1.6, v * (.7 + .3 * i / len(notes))), -.35 + .7 * i / len(notes)), .9) for i, m in enumerate(notes)]
    def open_hands(at, notes, d, v): return [(at + .012 * i, pan(piano(m, d, v), -.4 + .8 * i / len(notes)), .9) for i, m in enumerate(notes)]
    if which < 2:
        r, c, after = (((57, 61, 64, 69, 73, 76), (45, 52, 61, 69, 76, 81), (85, 88)), ((50, 57, 62, 66, 69, 74), (50, 57, 66, 74, 78, 81), (86, 90)))[which]
        p = run(LAND, .19, r, .62) + open_hands(LAND, c, 3.2, .85) + [(LAND + .5 + .34 * i, pan(piano(m, 2.4, .5), .35), .8) for i, m in enumerate(after)]
        p += [(LAND - .3, bow(m, 2.8, 4, .5, 1.9, .5, 4), .42) for m in c[1:5]]
        return hall(6.4, p, 3.0, .36, 6000)
    p = run(LANDS[0], .19, (57, 61, 64, 69, 73, 76), .6) + open_hands(LANDS[0], (50, 57, 66, 74), 1.9, .72)
    p += [(LANDS[0] + .48 * i, pan(piano(m, 1.4, .62), .2), .9) for i, m in ((1, 78), (2, 76), (3, 74))] + open_hands(LANDS[1], (42, 54, 61, 69, 78), 1.4, .78)
    p += run(LANDS[2], .12, (66, 69, 73, 76, 78, 80), .62) + open_hands(LANDS[2], (33, 45, 52, 61, 69, 76, 81), 4.2, .95) + [(LANDS[2] + .6 + .36 * i, pan(piano(m, 3, .5), .35), .8) for i, m in enumerate((85, 88, 93))]
    for at, c, d in ((LANDS[0] - .25, (50, 57, 66), 1.9), (LANDS[1] - .25, (54, 61, 69), 1.4), (LANDS[2] - .3, (57, 64, 73, 76), 3.9)): p += [(at, bow(m, d, 5, .4, 1.6, .6, 4), .45) for m in c]
    return hall(10.5, p, 3.4, .38, 6000)
def harp_glass(which):
    """A harp swept upwards, and glass where it arrives."""
    def sweep_up(land, notes, step, g): return [(land - step * (len(notes) - i) * (1 + .018 * (len(notes) - i)), pan(harp(m, 2.6, .45 + .35 * i / len(notes)), -.7 + 1.4 * i / len(notes)), g) for i, m in enumerate(notes)]
    def arrive(at, notes, g, d=2.6): return [(at + .018 * i, pan(harp(m, 3.6, .9), -.4 + .2 * i), .9 * g) for i, m in enumerate(notes)] + [(at + .02, pan(glass(m + 12, d), .5 - .5 * i), .5 * g) for i, m in enumerate(notes[-3:])]
    scale = [45 + o + s for o in (0, 12, 24, 36) for s in (0, 2, 4, 7, 9)]          # A, and no note that could sound wrong
    if which < 2:
        s, c = ((scale[4:18], (45, 57, 64, 73, 76, 81)), ([m + 5 for m in scale[2:16]], (50, 57, 66, 69, 78, 81)))[which]
        p = sweep_up(LAND, s, .068, .75) + arrive(LAND, c, 1) + [(LAND + .55 + .3 * i, pan(glass(m, 2.2), -.5 + .5 * i), .32) for i, m in enumerate((c[-2] + 12, c[-1] + 12, c[-1] + 19))]
        p += [(LAND - .4, choir(m, 2.6, 6, .7, 2.2, "oo", 5), .42) for m in c[1:4]]
        return hall(6.4, p, 3.4, .42, 7500)
    p = sweep_up(LANDS[0], scale[2:15], .07, .7) + arrive(LANDS[0], (50, 57, 66, 74), .8, 1.6) + sweep_up(LANDS[1], [m + 5 for m in scale[6:16]], .07, .6) + arrive(LANDS[1], (54, 61, 69, 78), .85, 1.4)
    p += sweep_up(LANDS[2], scale[3:20], .062, .75) + arrive(LANDS[2], (45, 52, 57, 64, 73, 76, 81), 1.1, 3.6) + [(LANDS[2] + .6 + .32 * i, pan(glass(m, 3), -.6 + .4 * i), .32) for i, m in enumerate((88, 93, 97, 100))]
    for at, c, d in ((LANDS[0] - .4, (57, 62), 1.9), (LANDS[1] - .4, (57, 61), 1.4), (LANDS[2] - .4, (57, 64, 69, 73), 3.8)): p += [(at, choir(m, d, 9, .6, 2, "oo", 5), .42) for m in c]
    return hall(10.5, p, 3.8, .44, 7500)
def deep(which):
    """A door opening on the dark: breath, a low wave, and wide slow light."""
    def wave(at, m, g): return (at, pulse(m, 1.5 * g) + 0, 1.0)
    def stars(at, notes, g, gap=.23): return [(at + gap * i, pan(glass(m, 2.4, 2), (-.7, .6, -.3, .8, 0)[i % 5]), g * .86 ** i) for i, m in enumerate(notes)]
    if which < 2:
        lo, c, s = ((33, (45, 52, 61, 64, 71), (88, 85, 92, 95)), (38, (50, 57, 64, 66, 73), (90, 85, 93, 97)))[which]
        p = [(0, air(3.2, LAND, 1.2, which), 1), wave(LAND, lo, .9), (LAND - .3, sub(lo, 2.8, .3, 1.8), 1)]
        p += [(.1, pad(m, 1.2, 1.3, .5, 1, 900), .5) for m in c[:2]] + [(LAND - .35, pad(m, 2.7, .38, 2.2, 2), .62) for m in c] + stars(LAND + .05, s, .3)
        return hall(6.4, p, 4.2, .5, 7000)
    p = [(0, air(2.6, LANDS[0], .9, 3), 1), (LANDS[1] - 1.3, air(2.4, 1.3, .9, 4), 1), (LANDS[2] - 1.2, air(3.4, 1.2, 1.3, 5), 1)]
    for at, lo, c, d, g in ((LANDS[0], 38, (50, 57, 64, 66), 1.9, .75), (LANDS[1], 30, (54, 57, 61, 69), 1.4, .85), (LANDS[2], 33, (45, 52, 59, 61, 64, 73, 76), 3.7, 1.0)):
        p += [wave(at, lo, g), (at - .3, sub(lo, d, .3, 1.4), g)] + [(at - .35, pad(m, d, .4, 1.0 if d < 3 else 2.4, 6), .6 * g) for m in c]
    p += [(.1, pad(m, 1.2, 1.3, .5, 1, 900), .5) for m in (45, 52)] + stars(LANDS[0] + .1, (88, 90, 85), .24) + stars(LANDS[1] + .1, (85, 93), .26) + stars(LANDS[2] + .05, (88, 92, 95, 97, 100), .3)
    return hall(10.5, p, 4.8, .52, 7000)
def one_bell(which):
    """The quietest: a single great bell, and the air it leaves ringing."""
    if which < 2:
        m = (45, 50)[which]
        return hall(6.4, [(LAND - .9, pad(m + 12, .9, .9, 1.6, 3, 800), .4), (LAND, great_bell(m, 4.9, 1), 1), (LAND + .02, pan(glass(m + 31, 3), .2), .16)], 4.5, .4, 5000)
    p = [(LANDS[0], great_bell(50, 4, .7), 1), (LANDS[1], great_bell(54, 4, .78), 1), (LANDS[2], great_bell(45, 5.6, 1.1), 1), (LANDS[2], great_bell(57, 5.4, .45), 1), (LANDS[2] + .02, pan(glass(76, 4), .2), .2)]
    return hall(10.5, p + [(LANDS[0] - .9, pad(57, 6.5, 2, 2.5, 3, 900), .3), (LANDS[2] - .4, choir(57, 3.4, 4, .8, 2.4, "oo", 5), .3), (LANDS[2] - .4, choir(64, 3.4, 4, .8, 2.4, "oo", 5), .26)], 5, .42, 5000)
CALM = {"warm": (warm, -18), "strings": (strings, -18), "piano": (grand_piano, -18), "harp": (harp_glass, -19), "deep": (deep, -18), "bell": (one_bell, -20)}
# name: [maker, loudness in LUFS (None: peak at 0.5), kind]
SOUNDS = {
    "drill": [lambda: drill(False), -20, "loop"], "cutter": [lambda: drill(True), -20, "loop"],
    "engine": [engine, -18, "loop"], "engine_start": [engine_start, None, "once"], "engine_stop": [engine_stop, None, "once"],
    "jets": [jets, -21, "loop"], "valve": [valve, None, "once"],
    "arm": [lambda: arm(False), -23, "loop"], "arm_stop": [lambda: arm_stop(False), None, "once"],
    "arm_heavy": [lambda: arm(True), -22, "loop"], "arm_heavy_stop": [lambda: arm_stop(True), None, "once"],
    "chime": [chime, -21, "once"], "buzzer": [buzzer, -21, "once"],
    "music_liftoff": [liftoff, -17, "music"], "music_piano": [glasswing, -19, "music"], "music_voices": [voices, -19, "music"],
    "music_far": [far, -20, "music"], "music_orrery": [orrery, -19, "music"], "music_tide": [tide, -19, "music"],
    "music_workshop": [workshop, -19, "music"], "music_cello": [cello, -19, "music"], "music_lanterns": [lanterns, -20, "music"],
    "fanfare_1": [fanfare_1, -16, "once"], "fanfare_2": [fanfare_2, -16, "once"], "fanfare_3": [fanfare_3, -16, "once"], "fanfare_grand": [fanfare_grand, -15, "once"],
}
for _name, (_make, _loud) in CALM.items():
    for _which, _form in enumerate(("1", "2", "grand")):
        SOUNDS[f"fanfare_{_name}_{_form}"] = [lambda make=_make, which=_which: make(which), _loud + (_form == "grand"), "once"]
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
        f = int((1.5 if kind == "music" else .6 if name.startswith("fanfare") else .12) * SR); x[-f:] *= np.cos(np.linspace(0, np.pi / 2, f))[:, None] ** 2; x[:96] *= np.linspace(0, 1, 96)[:, None]
    return x
PICKED = ("music_liftoff", "music_piano", "music_voices")      # kept byte for byte as they were chosen
def kind_of(name): return SOUNDS[name][2]
def main():
    for name in sys.argv[1:] or SOUNDS:
        x = finish(name); quality = ("3" if kind_of(name) == "music" and name not in PICKED else "5" if name.startswith("music") else "4")
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-", "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact",
                        "-c:a", "libvorbis", "-q:a", quality, "-f", "ogg", str(OUT / (name + ".snd"))], input=x.astype("<f4").tobytes(), check=True)
        print(f"{name}: {len(x) / SR:.2f} s, loudness {loud(x):.1f}, peak {np.abs(x).max():.2f}", flush=True)
if __name__ == "__main__":
    main()
