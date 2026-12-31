"""Strict, offline CHAOS-09 rendered receipt and PNG admission.

A PASS is a scoped objective result, not artist, hardware-performance, or
release approval. Process/device errors never become gameplay defects.
"""
from __future__ import annotations

import hashlib
import json
import math
import struct
import zlib
from pathlib import Path

SCHEMA = "everward.chaos-rendered/1"
PREFIX = "CHAOS_RENDERED "
CAPTURES = ("blind", "powered", "power", "work", "recovered")
CHECKS = ("blind_terminal", "next_card", "next_bounds", "next_font",
          "optics_restored", "terminal_toggle", "drive_disabled",
          "drive_bounds", "drive_refused", "work_toggle",
          "recovery_complete", "geometry")
RESOLUTIONS = ((960, 540), (1280, 720))
PRESETS = ("low", "medium", "high")
MAX_LOG = 8 * 1024 * 1024
MAX_PNG = 8 * 1024 * 1024
MIN_COLORS = 12


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def count(value, limit=600):
    return type(value) is int and 0 <= value <= limit


def number(value, maximum):
    return type(value) in (int, float) and math.isfinite(value) and 0 <= value <= maximum


def unique_object(pairs):
    result = {}
    for key, value in pairs:
        require(key not in result, "duplicate JSON key")
        result[key] = value
    return result


def decode(value):
    def invalid_constant(_):
        raise ValueError("invalid constant")
    return json.loads(value, object_pairs_hook=unique_object, parse_constant=invalid_constant)


def read_frame(path, resolution):
    """Bound PNG chunks and decode RGB/RGBA8 scanlines without dependencies."""
    require(not path.is_symlink() and path.is_file() and path.stat().st_size <= MAX_PNG,
            "missing or oversized PNG")
    with path.open("rb") as stream:
        raw = stream.read(MAX_PNG + 1)
    require(len(raw) <= MAX_PNG and raw.startswith(b"\x89PNG\r\n\x1a\n"), "invalid PNG")
    pos, width, height, channels = 8, 0, 0, 0
    compressed = bytearray()
    ended = False
    idat_started = False
    idat_finished = False
    while pos < len(raw):
        require(pos + 12 <= len(raw) and not ended, "truncated or trailing PNG")
        size, kind = struct.unpack_from(">I4s", raw, pos)
        end = pos + size + 12
        require(end <= len(raw), "truncated PNG chunk")
        data = raw[pos + 8:end - 4]
        require(zlib.crc32(kind + data) & 0xffffffff == struct.unpack_from(">I", raw, end - 4)[0],
                "corrupt PNG CRC")
        if pos == 8:
            require(kind == b"IHDR" and size == 13, "missing PNG header")
            width, height, depth, color, compression, filt, interlace = struct.unpack(">IIBBBBB", data)
            require((width, height) == resolution and depth == 8 and color in (2, 6)
                    and (compression, filt, interlace) == (0, 0, 0), "unsupported PNG format")
            channels = 3 if color == 2 else 4
        elif kind == b"IDAT":
            require(not idat_finished, "noncontiguous image data")
            compressed.extend(data)
            idat_started = True
        elif kind == b"IEND":
            require(size == 0 and idat_started, "bad image end")
            ended = True
        else:
            require(kind != b"IHDR" and (kind == b"PLTE" or kind[0] & 32),
                    "unknown critical PNG chunk")
            idat_finished |= idat_started
        pos = end
    require(ended and compressed, "missing PNG image data")
    stride = width * channels
    expected = height * (stride + 1)
    decoder = zlib.decompressobj()
    pixels = decoder.decompress(compressed, expected + 1)
    require(len(pixels) == expected and decoder.eof and not decoder.unused_data and not decoder.unconsumed_tail,
            "invalid decompressed image length")
    previous = bytearray(stride)
    colors = set()
    sample_hash = hashlib.sha256()
    for y in range(height):
        offset = y * (stride + 1)
        filt = pixels[offset]
        row = bytearray(pixels[offset + 1:offset + stride + 1])
        require(filt <= 4, "invalid PNG scanline filter")
        if filt:
            for i, byte in enumerate(row):
                left = row[i - channels] if i >= channels else 0
                above = previous[i]
                upper_left = previous[i - channels] if i >= channels else 0
                if filt == 1:
                    predict = left
                elif filt == 2:
                    predict = above
                elif filt == 3:
                    predict = (left + above) // 2
                else:
                    p = left + above - upper_left
                    a, b, c = abs(p-left), abs(p-above), abs(p-upper_left)
                    predict = left if a <= b and a <= c else above if b <= c else upper_left
                row[i] = (byte + predict) & 255
        if y % 8 == 0:
            for x in range(0, width, 8):
                i = x * channels
                color = bytes(row[i:i+3]) if channels == 3 or row[i+3] else b"\0\0\0"
                colors.add(color)
                sample_hash.update(color)
        previous = row
    return {"sha256": hashlib.sha256(raw).hexdigest(), "sample_sha256": sample_hash.hexdigest(),
            "sample_colors": len(colors), "width": width, "height": height, "bytes": len(raw)}


def geometry_pass(g):
    # Same absolute and fractional coverage gate as occlusion_probe.gd.
    return (g["mesh_count"] > 0 and g["poses"] >= 30 and g["clear"] >= 22 and g["held"] >= 24 and g["held_clear"] >= 16
            and g["clear"]*30 >= g["poses"]*22 and g["held_clear"]*24 >= g["held"]*16
            and g["max_joint_error_m"] <= 0.01)


def inspect(code, log, frames_dir: Path, preset, resolution):
    result = {"classification": "ENVIRONMENT_FAILURE", "reason": "", "frames": [],
              "failed_checks": [], "renderer_category": "UNKNOWN",
              "subjective_acceptance": "NOT_RUN", "release_gate": "UNCHANGED"}
    try:
        require(type(code) is int and code in (0, 1), "process did not complete")
        require(preset in PRESETS and resolution in RESOLUTIONS, "unknown scenario")
        require(len(log.encode("utf-8")) <= MAX_LOG and not any(
            s in log.lower() for s in ("script error", "parse error", "error:",
                                      "device lost", "device_lost", "chaos_rendered_refused")),
            "engine refusal or error")
        events = [decode(line[len(PREFIX):]) for line in log.splitlines() if line.startswith(PREFIX)]
        require(len(events) == len(CAPTURES) + len(CHECKS) + 3, "incomplete receipt")
        start = events[0]
        require(start["event"] == "start" and start["schema"] == SCHEMA and start["preset"] == preset
                and (start["width"], start["height"]) == resolution, "wrong start context")
        for key in ("display","method","adapter","vendor","api"):
            require(isinstance(start[key], str) and 0 < len(start[key]) <= 160
                    and all(ch.isprintable() for ch in start[key]), "invalid renderer identity")
        require(start["display"].casefold() not in ("headless", "dummy")
                and start["method"] in ("forward_plus", "mobile", "gl_compatibility"),
                "no rendered display")
        adapter = start["adapter"].casefold().strip()
        if any(s in adapter for s in ("llvmpipe","lavapipe","swiftshader","software",
                                      "basic render","basic display","softpipe","gdi generic")):
            result["renderer_category"] = "SOFTWARE_REPORTED"
        elif any(s in adapter for s in ("intel","iris","nvidia","geforce","radeon","amd","apple",
                                          "adreno","mali","qualcomm","powervr","arc")):
            result["renderer_category"] = "HARDWARE_REPORTED"
        else:
            result["renderer_category"] = "UNKNOWN"
        result["renderer"] = {key: start[key] for key in ("display","method","adapter","vendor","api")}

        require(not frames_dir.is_symlink() and frames_dir.is_dir()
                and {p.name for p in frames_dir.iterdir()} == {name+".png" for name in CAPTURES},
                "unexpected frame directory")
        hashes = set()
        frame_failures = []
        for name, event in zip(CAPTURES, events[1:1+len(CAPTURES)]):
            require(event["event"] == "frame" and event["id"] == name
                    and (event["width"],event["height"]) == resolution
                    and number(event["capture_wait_ms"],180000), "invalid frame receipt")
            evidence = read_frame(frames_dir/(name+".png"),resolution)
            require(event["sha256"] == evidence["sha256"], "PNG receipt hash mismatch")
            result["frames"].append({"id":name, "capture_wait_ms":event["capture_wait_ms"], **evidence})
            if evidence["sample_colors"] < MIN_COLORS:
                frame_failures.append("frame_nonblank:"+name)
            if evidence["sample_sha256"] in hashes:
                frame_failures.append("frame_distinct:"+name)
            hashes.add(evidence["sample_sha256"])
        observed = {}
        for name,event in zip(CHECKS, events[1+len(CAPTURES):-2]):
            require(event["event"] == "check" and event["id"] == name and type(event["ok"]) is bool,
                    "invalid objective receipt")
            observed[name] = event["ok"]
        g = events[-2]
        require(g["event"] == "geometry" and all(count(g[k]) for k in ("poses","clear","held","held_clear"))
                and count(g["mesh_count"],10000) and g["clear"] <= g["poses"] and g["held"] <= g["poses"]
                and max(0,g["held"]+g["clear"]-g["poses"]) <= g["held_clear"] <= min(g["held"],g["clear"])
                and number(g["max_joint_error_m"],1000000)
                and observed["geometry"] == geometry_pass(g), "contradictory geometry receipt")
        result["geometry"] = {k:g[k] for k in ("mesh_count","poses","clear","held","held_clear","max_joint_error_m")}
        failed = [k for k,v in observed.items() if not v]
        end = events[-1]
        require(end["event"] == "end" and all(type(end[k]) is int for k in ("frames","checks","failures"))
                and (end["frames"],end["checks"],end["failures"]) == (len(CAPTURES),len(CHECKS),len(failed))
                and code == int(bool(failed)), "contradictory final receipt")
        result["failed_checks"] = failed + frame_failures
        result["classification"] = ("FAIL" if result["failed_checks"] else
            "REVIEW_REQUIRED" if result["renderer_category"] != "HARDWARE_REPORTED" else "PASS")
    except (ValueError, OSError, KeyError, TypeError, IndexError, OverflowError, RecursionError, zlib.error) as exc:
        # No arbitrary engine text or private filesystem path in diagnostic.
        result.update(classification="ENVIRONMENT_FAILURE", reason=type(exc).__name__)
    return result
