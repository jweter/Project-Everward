#!/usr/bin/env python3
"""Rebuild the crash basin's landform, ground and rock surfaces.

    python3 bake.py            # needs g++, Pillow

Everything comes from seeded noise and erosion in bake_surfaces.cpp: no photos,
scans or third-party assets. Output goes to ../earned_eye/*.surf (WebP or
deflated data under a name Godot does not try to import); surfaces.gd reads it.
"""
import io, os, struct, subprocess, sys, tempfile, zlib
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "earned_eye")


def webp(mode, size, raw, quality):
    data = io.BytesIO()
    Image.frombytes(mode, (size, size), raw).save(data, "WEBP", quality=quality, alpha_quality=60, method=5)
    return data.getvalue()


def main():
    tmp = sys.argv[1] if len(sys.argv) > 1 else tempfile.mkdtemp()
    log = os.path.join(tmp, "bake.log")
    if not os.path.exists(log):
        tool = os.path.join(tmp, "bake")
        subprocess.check_call(["g++", "-O3", "-std=c++20", os.path.join(HERE, "bake_surfaces.cpp"), "-o", tool])
        with open(log, "w") as f:
            subprocess.check_call([tool, tmp], stdout=f)
    read = lambda name: open(os.path.join(tmp, name), "rb").read()
    out = {}
    for line in open(log):
        word = line.split()
        if word[0] == "land":
            n = int(word[1])
            out["land"] = struct.pack("<I5f", n, *map(float, word[2:7])) + zlib.compress(read("land.u16"), 9)
            out["land_mask"] = webp("RGB", n, read("land_mask.rgb"), 80)
        elif word[0] == "surface":
            name, n = os.path.basename(word[1]), int(word[2])
            out[name + "_colour"] = webp("RGBA", n, read(name + "_colour.rgba"), 86)
            out[name + "_normal"] = webp("RGBA", n, read(name + "_normal.rgba"), 78)
        elif word[0] == "boulders":
            raw = read("boulders.bin")
            out["boulders"] = struct.pack("<I", len(raw)) + zlib.compress(raw, 9)
    for name, data in out.items():
        with open(os.path.join(OUT, name + ".surf"), "wb") as f:
            f.write(data)
        print("%-16s %5.2f MB" % (name, len(data)/1e6))


if __name__ == "__main__":
    main()
