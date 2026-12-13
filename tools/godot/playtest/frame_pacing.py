"""Summarize steady, rendered Godot frame intervals and compare like captures."""

import argparse
import json
from math import ceil
from pathlib import Path
import re
import sys


def summarize(report):
    if (report["schema"] != "everward.godot.evidence/1" or report["mode"] != "visualtest"
            or report["verdict"] not in {"PASS", "FAIL"}):
        raise ValueError("Expected a conclusive rendered visualtest report")
    build, engine, extension = report["build"], report["engine"], report["extension"]
    if (build["known"] is not True or build["dirty"] is not False
            or not re.fullmatch("[0-9a-f]{40}", build["commit"])
            or extension["loaded"] is not True or not re.fullmatch("[0-9a-f]{32}", extension["md5"])):
        raise ValueError("A clean revision and loaded extension with hashes are required")
    if engine["display"] == "headless" or not engine["renderer"]:
        raise ValueError("No rendered frames")
    pacing = report["frame_pacing"]
    if pacing["window"] != "visualtest/steady-arm-v1":
        raise ValueError("Unknown measurement window")
    intervals = pacing["intervals_us"]
    if not isinstance(intervals, list) or not intervals or any(
        type(t) is not int or t <= 0 for t in intervals
    ):
        raise ValueError("Missing or invalid monotonic microsecond samples")
    frames = sorted(intervals)
    count = len(frames)
    tail = frames[-ceil(count / 100):]
    metrics = {
        "fps": count * 1e6 / sum(frames),
        "slowest_1pct_fps": len(tail) * 1e6 / sum(tail),
        "worst_ms": frames[-1] / 1000,
        "static_peak_mib": pacing["static_peak_bytes"] / 1048576,
    }
    for p in (50, 95, 99):
        metrics[f"p{p}_ms"] = frames[ceil(count * p / 100) - 1] / 1000
    config = {key: pacing[key] for key in (
        "window", "resolution", "cpu", "driver", "vsync", "fps_limit", "physics_hz")}
    config.update(engine=engine, os=report["host"]["os"], ram=report["host"]["memory"]["physical"])
    return {
        "commit": build["commit"], "extension_md5": extension["md5"],
        "visual_verdict": report["verdict"], "config": config, "frames": count,
        "seconds": sum(frames) / 1e6, "metrics": metrics,
        "unmeasured": ["GPU time", "audio CPU/underruns", "peak process RAM/VRAM", "display presentation"],
    }


def compare(baseline, current):
    if baseline["config"] != current["config"]:
        raise ValueError("Different hardware, renderer, engine or timing configuration")
    if baseline["visual_verdict"] != "PASS":
        raise ValueError("Use a passing rendered baseline")
    delta = {key: value - baseline["metrics"][key] for key, value in current["metrics"].items()}
    worse = [key for key, change in delta.items() if (change < 0 if key.endswith("fps") else change > 0)]
    return {"baseline_commit": baseline["commit"], "baseline_extension_md5": baseline["extension_md5"],
            "change_from_baseline": delta, "slower_or_larger": worse}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("report", type=Path)
    parser.add_argument("--baseline", type=Path)
    args = parser.parse_args()
    try:
        current = summarize(json.loads(args.report.read_text(encoding="utf-8")))
        if args.baseline:
            baseline = summarize(json.loads(args.baseline.read_text(encoding="utf-8")))
            current["comparison"] = compare(baseline, current)
    except (OSError, KeyError, TypeError, ValueError, OverflowError) as exc:
        print(f"UNVERIFIED: {exc}", file=sys.stderr)
        return 2
    print(json.dumps(current, indent=2))
    return 0 if current["visual_verdict"] == "PASS" else 1


if __name__ == "__main__":
    sys.exit(main())
