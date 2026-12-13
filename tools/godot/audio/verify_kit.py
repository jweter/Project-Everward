"""Round-trip the generated MIDI events, check assets and prove source protection."""

from collections import Counter
from io import BytesIO
import json
from pathlib import Path
import struct
import sys
from tempfile import TemporaryDirectory
import unittest

import export_opening as kit

DEST = None


def events(data: bytes, expected_bpm: int) -> dict:
    def read_number(stream):
        value = 0
        for _ in range(4):
            part = stream.read(1)[0]
            value = value * 128 + (part & 127)
            if part < 128:
                return value
        raise ValueError("Invalid MIDI integer")

    source = BytesIO(data)
    header, size, fmt, count, division = struct.unpack(">4sIHHH", source.read(14))
    if (header, size, fmt, division * expected_bpm) != (b"MThd", 6, int(count > 1), 60000):
        raise ValueError("Unexpected MIDI header")
    parts = {}
    tempos = []
    for index in range(count):
        marker, length = struct.unpack(">4sI", source.read(8))
        if marker != b"MTrk":
            raise ValueError("Missing track")
        track = BytesIO(source.read(length))
        tick, title = 0, None
        active = {}
        notes = []
        while True:
            tick += read_number(track)
            event = track.read(1)[0]
            if event == 255:
                meta = track.read(1)[0]
                content = track.read(read_number(track))
                if meta == 0x2f:
                    if track.tell() != length or content or active:
                        raise ValueError("Truncated track or unterminated notes")
                    break
                if meta == 0x51:
                    tempos.append((tick, int.from_bytes(content, "big")))
                if meta == 3:
                    title = content.decode("ascii")
                continue
            if event & 15 != index - fmt:
                raise ValueError("Unexpected instrument channel")
            key, level = track.read(2)
            if key > 127 or level > 127:
                raise ValueError("Invalid MIDI data")
            if event >> 4 == 9 and level and key not in active:
                active[key] = tick, level
            elif event >> 4 == 8 and key in active:
                start, velocity = active.pop(key)
                notes.append((start, tick - start, key, velocity))
            else:
                raise ValueError("Unexpected or overlapping event")
        if title:
            parts[title] = sorted(notes)
    if source.read() or len(parts) != count - fmt or tempos != [(0, 60000000 // expected_bpm)]:
        raise ValueError("Trailing data, missing instrument or incorrect tempo")
    return parts


class AudioTests(unittest.TestCase):
    def test_theme(self):
        tracks = kit.theme.score()
        expected = {name: sorted((a, d, p, round(127 * v)) for a, d, p, v in notes)
                    for name, notes in tracks.items()}
        self.assertEqual(events(kit.midi(tracks, 80), 80), expected)
        self.assertEqual(sum(map(len, expected.values())), 108)

    def test_cue_overlap(self):
        example = {"eye": [[0, 125, 57, .70], [86, 155, 64, .85]]}
        self.assertEqual(events(kit.midi(example, 120), 120),
                         {"eye": [(0, 125, 57, 89), (86, 155, 64, 108)]})

    def test_existing_folder(self):
        with TemporaryDirectory() as tmp:
            path = Path(tmp)
            (path / "master").write_bytes(b"original")
            with self.assertRaises(FileExistsError):
                kit.export("unused", path)
            self.assertEqual((path / "master").read_bytes(), b"original")

    def test_export(self):
        if DEST is None:
            self.skipTest("provide a rendered kit directory to verify files")
        files = json.loads((DEST / "Manifest.json").read_text(encoding="utf-8"))["files"]
        self.assertEqual(Counter(Path(path).suffix for path in files),
                         {".wav": 12, ".mid": 8, ".txt": 1})
        for path, meta in files.items():
            file = DEST / path
            self.assertEqual(kit.sha(file), meta["sha256"])
            if file.suffix == ".mid":
                theme = file.stem == "Return_Signal"
                decoded = events(file.read_bytes(), 80 if theme else 120)
                if theme:
                    self.assertEqual(set(decoded), set(kit.theme.score()))
                else:
                    stops = [a + d for a, d, _, _ in decoded[file.stem]]
                    self.assertEqual(max(stops), files[file.with_suffix(".wav").relative_to(DEST).as_posix()]["duration_ms"])


if __name__ == "__main__":
    if len(sys.argv) == 2:
        DEST = Path(sys.argv.pop())
    unittest.main()
