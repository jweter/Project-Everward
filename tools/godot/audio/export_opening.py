"""Export original Everward masters and MIDI to a NEW folder with standard Python and Godot."""

import argparse
from array import array
import hashlib
import json
from pathlib import Path
import shutil
import struct
import subprocess
import sys
from tempfile import TemporaryDirectory
import wave

import return_signal as theme

HERE = Path(__file__).resolve().parent
BANK = HERE.parent / "world-spike" / "earned_eye" / "opening_tones.gd"
CUES = {"eye", "grasp", "intake", "interrupted", "critical", "empty", "charged"}


def variable(value: int) -> bytes:
    if not 0 <= value < 1 << 28:
        raise ValueError("MIDI delta outside the four-byte range")
    encoded = bytearray([value & 127])
    while value >= 128:
        value >>= 7
        encoded.insert(0, 128 | (value & 127))
    return bytes(encoded)


def track(events) -> bytes:
    result = bytearray()
    previous = 0
    for tick, _, message in sorted(events):
        result.extend(variable(tick - previous))
        result.extend(message)
        previous = tick
    result.extend(b"\x00\xff\x2f\x00")
    return b"MTrk" + struct.pack(">I", len(result)) + result


def midi(parts: dict, bpm: int) -> bytes:
    # A tick is one millisecond at either authored tempo (500 or 750 PPQ).
    division = 60000 // bpm
    tempo = (division * 1000).to_bytes(3, "big")
    timing = [(0, 0, b"\xff\x51\x03" + tempo), (0, 0, b"\xff\x58\x04\x04\x02\x18\x08")]
    multi = int(len(parts) > 1)
    tracks = [track(timing)] if multi else []
    for channel, (name, notes) in enumerate(parts.items()):
        label = name.encode("ascii")
        events = [] if multi else timing.copy()
        events.append((0, 0, b"\xff\x03" + variable(len(label)) + label))
        for start, duration, pitch, level in notes:
            if start < 0 or duration <= 0 or not 0 < level <= 1 or not 0 <= pitch < 128:
                raise ValueError(f"Invalid note in {name}")
            velocity = max(1, round(127 * level))
            events.append((int(start), 2, bytes([0x90 + channel, int(pitch), velocity])))
            events.append((int(start + duration), 1, bytes([0x80 + channel, int(pitch), 0])))
        tracks.append(track(events))
    return b"MThd" + struct.pack(">IHHH", 6, multi, len(tracks), division) + b"".join(tracks)


def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def inspect(path: Path, channels: int, duration_ms: int) -> dict:
    with wave.open(str(path), "rb") as reader:
        count = reader.getnframes()
        if (reader.getframerate(), reader.getnchannels(), reader.getsampwidth(), count) != (
            theme.RATE, channels, 2, duration_ms * (theme.RATE // 1000)
        ):
            raise ValueError(f"Unexpected format or duration for {path.name}")
        pcm = array("h", reader.readframes(count))
    if sys.byteorder == "big":
        pcm.byteswap()
    if len(pcm) != channels * count or any(pcm[:channels]) or any(pcm[-channels:]):
        raise ValueError(f"Truncation or nonzero boundary in {path.name}")
    peak = max(abs(min(pcm)), abs(max(pcm)))
    if not 0 < peak < 32767:
        raise ValueError(f"Silent or clipped master {path.name}")
    return {"peak_int16": peak, "duration_ms": duration_ms, "channels": channels,
            "sample_rate": theme.RATE, "sample_bits": 16, "loop": False}


def export(godot: str, destination: Path) -> None:
    if destination.exists() or destination.is_symlink():
        raise FileExistsError(f"Choose a new output directory. Refusing to replace {destination}")
    destination.parent.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(prefix="everward-audio-", dir=destination.parent) as tmp:
        scratch = Path(tmp)
        (scratch / "project.godot").write_text("config_version=5\n", encoding="utf-8")
        for path in [BANK, HERE / "render_cues.gd"]:
            shutil.copyfile(path, scratch / path.name)
        subprocess.run([godot, "--headless", "--path", str(scratch), "--script",
                        "res://render_cues.gd"], check=True, timeout=60)
        result = json.loads((scratch / "score.json").read_text(encoding="utf-8"))
        if set(result["cues"]) != CUES:
            raise ValueError("The opening bank and approved cue list differ")
        kit = scratch / "kit"
        cues = kit / "Diagnostics"
        cues.mkdir(parents=True)
        audio = {}
        for name, notes in result["cues"].items():
            wav = cues / f"{name}.wav"
            shutil.copyfile(scratch / wav.name, wav)
            duration = int(max(note[0] + note[1] for note in notes))
            if duration >= 300:
                raise ValueError(f"Opening cue exceeds duration limit: {name}")
            audio[wav] = inspect(wav, 1, duration)
            wav.with_suffix(".mid").write_bytes(midi({name: notes}, 120))
        parts = theme.score()
        (kit / "Return_Signal.mid").write_bytes(midi(parts, theme.BPM))
        theme.render(parts, kit)
        for wav in [kit / "Return_Signal.wav", *(kit / "Stems" / (k + ".wav") for k in parts)]:
            audio[wav] = inspect(wav, 2, theme.DURATION)
        (kit / "Start_Here.txt").write_text(NOTES, encoding="utf-8")
        manifest = {
            "project": "Project Everward", "author": "Everward / Codex original synthesis",
            "source": "Project-authored notes and waveforms. No samples, recordings or plug-ins.",
            "scope": "Project material under repository terms. Offline theme study only.",
            "godot": result["godot"], "python": sys.version.split()[0],
            "sources_sha256": {p.name: sha(p) for p in [
                BANK, HERE / "render_cues.gd", HERE / "export_opening.py", HERE / "return_signal.py"]},
            "files": {p.relative_to(kit).as_posix(): {"sha256": sha(p), **audio.get(p, {})}
                      for p in sorted(kit.rglob("*")) if p.is_file()},
        }
        (kit / "Manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
        # Reserve the final location exclusively, including against a concurrent export.
        destination.mkdir()
        for asset in kit.iterdir():
            asset.rename(destination / asset.name)
        print(f"EVERWARD_AUDIO_PASS wav={len(audio)} midi={len(CUES) + 1} out={destination}")


NOTES = """EVERWARD    /    RETURN SIGNAL
Original Fix_It sketch    •    80 BPM    •    4/4    •    39 seconds

Start with Return_Signal.wav. A single call grows into a four-part response.
The first two fifths reach upward. The fourth note answers from below.

For FL Studio, start an empty project at 80 BPM. Import Return_Signal.mid
and keep the four named instruments separate. Choose your own sounds.
Signal carries the melody, Halo holds the chords, Current is the bass
and Glints adds the small echoes of the main idea.

To hear these exact sounds, place all four stereo WAV files in Stems at
bar 1 with their original lengths and unity gain. Mute the reference mix
while playing the stems. The last bar leaves space for the releases.

Diagnostics contains seven short mono cues and their editable MIDI notes.
Use 120 BPM for these separate files. The WAVs are the Godot masters before
the game's gain and pitch variation. The MIDI files carry notes and timing.
They contain no synth patches. All WAV files use 48 kHz, 16-bit PCM.

This sketch is for review. It does not play during First Awakening.
Original synthesis for Project Everward. No third-party samples or plugins.
"""


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()
    export(args.godot, args.out.absolute())
