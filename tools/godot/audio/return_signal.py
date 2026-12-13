"""Return Signal. Original offline Fix_It sketch for editing, never loaded by the game."""

from array import array
from functools import lru_cache
from math import cos, exp, pi, sin, tau
from pathlib import Path
import sys
import wave

RATE = 48000
BPM = 80
BEAT = 60000 // BPM  # milliseconds
DURATION = 52 * BEAT  # 12 bars and one bar of release


def score() -> dict[str, list]:
    """Events use the same [onset ms, duration ms, MIDI note, level] as opening_tones."""
    signal, halo, current, glints = [], [], [], []

    def note(part, beat, length, pitch, level):
        part.append([round(beat * BEAT), round(length * BEAT), pitch, level])

    # A rising fifth, another fifth, a descent. Leave room for the answer.
    for start, pitches, level in [
        (0, [57, 64, 71, 67], 0.80), (8, [57, 64, 72, 71], 0.77),
        (16, [57, 64, 71, 67], 0.89), (24, [62, 69, 76, 72], 0.85),
        (32, [69, 76, 83, 79], 0.77), (40, [64, 71, 67, 69], 0.74),
    ]:
        for pitch, onset, length, accent in zip(
            pitches, (0, 1.5, 3, 5.5), (1.4, 1.2, 2.1, 2.4), (1, .76, .95, .67)
        ):
            note(signal, start + onset, length, pitch, level * accent)
    changes = [
        (33, (52, 59, 60)), (29, (53, 57, 64)), (36, (55, 59, 64)),
        (31, (50, 57, 59)), (33, (52, 59, 60)), (29, (53, 60, 64)),
        (38, (53, 60, 64)), (31, (55, 59, 62)), (29, (53, 60, 64)),
        (36, (55, 59, 64)), (31, (50, 57, 59)), (33, (52, 59, 60)),
    ]
    for bar, (root, chord) in enumerate(changes):
        beat = bar * 4
        if bar:
            for i, pitch in enumerate(chord):
                note(halo, beat + i * .07, 3.72, pitch, .34 if bar < 4 else .53)
        if bar >= 3:
            note(current, beat, 3.56, root, .66 if bar < 10 else .49)
        if 4 <= bar <= 10:
            for i, slot in enumerate((0, 2, 1, 2, 0, 1)):
                note(glints, beat + (.5, 1, 1.75, 2.5, 3, 3.5)[i], .45,
                     chord[slot] + (24 if i == 3 else 12), (.40, .24, .35, .26, .31, .20)[i])
    return {"Signal": signal, "Halo": halo, "Current": current, "Glints": glints}


@lru_cache(maxsize=96)
def voice(name: str, pitch: int, length: int) -> array:
    hz = 440 * 2 ** ((pitch - 69) / 12)
    attack, decay, release, gain = {
        "Signal": (.012, 1.22, 1.2, .40),
        "Glints": (.006, 3.1, .55, .16),
        "Halo": (.85, .10, 1.45, .125),
        "Current": (.22, .26, .78, .235),
    }[name]
    frames = round((length / 1000 + release) * RATE)
    out = array("f")
    for i in range(frames):
        t = i / RATE
        phase = tau * hz * t
        envelope = min(1, t / attack, (frames - 1 - i) / (RATE * release))
        envelope = .5 - .5 * cos(pi * envelope)
        if name == "Halo":
            value = (.61 * sin(phase) + .28 * sin(phase * 1.003)
                     + .18 * sin(phase * 1.997) + .09 * sin(phase * 3.001))
        elif name == "Current":
            value = sin(phase) + .24 * sin(phase * 2) + .11 * sin(phase * 3)
        else:
            shimmer = exp(-3.5 * t)
            value = (sin(phase) + .22 * sin(phase * 2.002)
                     + shimmer * (.29 * sin(phase * 3.011) + .09 * sin(phase * 5.017)))
        out.append(value * gain * envelope * exp(-decay * t))
    return out


def render(tracks: dict, target: Path) -> None:
    """Write time-aligned stems with independent echoes. All share one gain."""
    frames = DURATION * (RATE // 1000)
    stems = {}
    for name, events in tracks.items():
        stem = array("f", [0.0]) * (frames * 2)
        for j, (start, length, pitch, velocity) in enumerate(events):
            note = voice(name, pitch, length)
            pan = {"Signal": .04, "Current": 0, "Glints": .48, "Halo": .34}[name]
            pan *= 1 if j % 2 else -1
            taps = [(0, 1, pan)]
            if name != "Current":
                taps += [(282, .16, -.58), (563, .125, .55), (1125, .072, -.27)]
            for delay, level, position in taps:
                pos = (start + delay) * (RATE // 1000) * 2
                angle = (1 + position) * pi / 4
                left = cos(angle) * level * velocity
                right = sin(angle) * level * velocity
                if pos + 2 * len(note) > len(stem):
                    raise ValueError("Extend the release before writing a clipped tail")
                for sample in note:
                    stem[pos] += sample * left
                    stem[pos + 1] += sample * right
                    pos += 2
        stems[name] = stem
    mix = array("f", map(sum, zip(*stems.values())))
    peak = max(max(abs(min(track)), abs(max(track))) for track in [mix, *stems.values()])
    scale = 0.70 * 32767 / peak
    for name, track in [("Return_Signal", mix), *stems.items()]:
        pcm = array("h", (round(x * scale) for x in track))
        if sys.byteorder == "big":
            pcm.byteswap()
        path = target if name == "Return_Signal" else target / "Stems"
        path.mkdir(exist_ok=True)
        with wave.open(str(path / (name + ".wav")), "wb") as out:
            out.setparams((2, 2, RATE, frames, "NONE", "NONE"))
            out.writeframes(pcm.tobytes())
