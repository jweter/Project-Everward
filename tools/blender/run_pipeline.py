#!/usr/bin/env python3
"""Everward asset pipeline: generate parts in Blender, import them, accept them in the game.

This runs on the host, NOT inside Blender. One command takes a part from Python source to rendered
evidence, and fails loudly at the first step that does not hold.

    python tools/blender/run_pipeline.py --blender <blender.exe> --godot <godot.exe>
    python tools/blender/run_pipeline.py --parts radio_dish --stage --accept

Stages, in order:

  1. GENERATE  each tools/blender/build_<part>.py into an isolated workspace, never the game's parts
     directory. Nothing is staged until it has been generated and validated.
  2. VALIDATE  by reimporting the .glb into a clean Blender scene and checking what actually survived
     export: triangle count, socket_* empties, material names and real-world extent. An exporter dropping
     a socket is silent otherwise.
  3. STAGE     copy the .glb into tools/godot/world-spike/parts/. Opt-in (--stage), because #473's
     acceptance gate says assets stay out of the game directory until a human has looked at them.
  4. IMPORT    godot --headless --import. NOT optional and easy to miss: a .glb in parts/ is invisible to
     ResourceLoader until Godot imports it, so without this the loader reports the part missing, silently
     uses the procedural fallback, and every acceptance gate below PASSES while testing the fallback.
  5. ACCEPT    run the game's own modes and read back the parts manifest, which is the only thing that
     proves a render was showing real art rather than the fallback.

Exit code is non-zero if any requested stage fails, so this is safe to call from automation.
"""

from __future__ import annotations

import argparse
import json
import re
import shutil
import subprocess
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
BLENDER_DIR = REPO / "tools" / "blender"
SPIKE = REPO / "tools" / "godot" / "world-spike"
PARTS_DIR = SPIKE / "parts"

DEFAULT_BLENDER = r"C:/IronGod/Tools/blender-4.5.17-windows-x64/blender.exe"
DEFAULT_GODOT = r"C:/IronGod/TestTemp/godot-spike/godot-voxel/godot.windows.editor.x86_64.exe"

VALIDATE_SCRIPT = BLENDER_DIR / "validate_part.py"


def discover_parts() -> list[str]:
    """Every part with a generator, so adding build_<part>.py is all it takes to join the pipeline."""
    return sorted(p.stem[len("build_"):] for p in BLENDER_DIR.glob("build_*.py"))


def run(cmd: list[str], label: str, cwd: Path | None = None) -> subprocess.CompletedProcess:
    print("  $ %s" % " ".join(str(c) for c in cmd))
    proc = subprocess.run([str(c) for c in cmd], capture_output=True, text=True,
                          cwd=str(cwd) if cwd else None)
    if proc.returncode != 0:
        print("  %s FAILED (exit %d)" % (label, proc.returncode))
        tail = (proc.stdout or "")[-2500:] + (proc.stderr or "")[-2500:]
        for line in tail.splitlines()[-25:]:
            print("    | %s" % line)
    return proc


def generate(blender: Path, part: str, workspace: Path) -> tuple[bool, str]:
    script = BLENDER_DIR / ("build_%s.py" % part)
    if not script.exists():
        return False, "no generator: %s" % script.name
    proc = run([blender, "--background", "--factory-startup", "--python-exit-code", "1",
                "--python", script, "--", "--output", workspace.as_posix()],
               "generate %s" % part, cwd=REPO)
    if proc.returncode != 0:
        return False, "generator exited %d" % proc.returncode
    built = [l for l in (proc.stdout or "").splitlines() if l.startswith("ASSET_BUILT")]
    if not built:
        return False, "generator printed no ASSET_BUILT line"
    return True, built[-1].strip()


def validate(blender: Path, part: str, workspace: Path) -> tuple[bool, dict]:
    glb = workspace / ("%s.glb" % part)
    if not glb.exists():
        return False, {"error": "no %s" % glb.name}
    proc = run([blender, "--background", "--factory-startup", "--python-exit-code", "1",
                "--python", VALIDATE_SCRIPT, "--", "--glb", glb.as_posix()],
               "validate %s" % part, cwd=REPO)
    if proc.returncode != 0:
        return False, {"error": "validator exited %d" % proc.returncode}
    for line in (proc.stdout or "").splitlines():
        if line.startswith("VALIDATION_JSON "):
            return True, json.loads(line[len("VALIDATION_JSON "):])
    return False, {"error": "validator printed no VALIDATION_JSON line"}


def accept(godot: Path, out_dir: Path, modes: list[str]) -> tuple[bool, dict]:
    """Run the game's acceptance modes and read the parts manifest back out of the evidence."""
    results: dict = {}
    ok = True
    for mode in modes:
        mode_out = out_dir / mode
        if mode_out.exists():
            shutil.rmtree(mode_out)
        mode_out.mkdir(parents=True, exist_ok=True)
        # main.gd parses ONLY "--out=<dir>" (main.gd: `if a.begins_with("--out=")`). A split
        # "--out <dir>" is accepted by no one, silently ignored, and the run writes its evidence to the
        # default user://spike_out instead -- leaving this function reading an empty directory.
        proc = run([godot, "--path", SPIKE, "--", "--%s" % mode, "--out=%s" % mode_out.as_posix(),
                    "--seed=1"], "accept --%s" % mode, cwd=REPO)
        results[mode] = {"exit": proc.returncode}
        if proc.returncode != 0:
            ok = False
        metrics = mode_out / "metrics.txt"
        if not metrics.exists():
            # No evidence is a failure, not a thing to skip past. Reading nothing and returning ok is the
            # precise shape of the silent success this pipeline exists to prevent.
            results[mode]["error"] = "no metrics.txt written to %s" % mode_out
            ok = False
            continue
        text = metrics.read_text(encoding="utf-8", errors="replace")
        found = re.search(r"probe parts modelled=(\d+)/(\d+) modelled=\[([^\]]*)\]", text)
        if found:
            results[mode]["modelled"] = int(found.group(1))
            results[mode]["total"] = int(found.group(2))
            results[mode]["parts"] = [p.strip() for p in found.group(3).split(",") if p.strip()]
            # A part file the builder has no route for is reported separately by probe_parts.manifest():
            # it loads, so it looks modelled, and the build never instances it. Staging one is a silent
            # no-op, which is the failure this whole pipeline exists to make loud.
            ignored = re.search(r"ignored=\[([^\]]*)\]", text)
            if ignored:
                results[mode]["ignored"] = [p.strip() for p in ignored.group(1).split(",") if p.strip()]
        else:
            # Not every mode reports the manifest -- visualtest does not. Record its absence explicitly so
            # the caller can tell "this mode does not report parts" from "the manifest said zero".
            results[mode]["manifest"] = "absent"
    return ok, results


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__,
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--blender", default=DEFAULT_BLENDER, type=Path)
    parser.add_argument("--godot", default=DEFAULT_GODOT, type=Path)
    parser.add_argument("--parts", nargs="*", default=None,
                        help="parts to build; default is every build_<part>.py found")
    parser.add_argument("--workspace", type=Path, default=Path("C:/IronGod/TestTemp/blender-ws/pipeline"),
                        help="isolated output directory, never the game's parts directory")
    parser.add_argument("--stage", action="store_true",
                        help="copy validated .glb files into the game's parts directory")
    parser.add_argument("--accept", action="store_true",
                        help="import and run the game's acceptance modes")
    parser.add_argument("--modes", nargs="*", default=["probeshot", "visualtest"])
    args = parser.parse_args()

    parts = args.parts if args.parts else discover_parts()
    if not parts:
        print("no generators found in %s" % BLENDER_DIR)
        return 1
    if not args.blender.exists():
        print("blender not found: %s" % args.blender)
        return 1

    workspace = args.workspace.resolve()
    workspace.mkdir(parents=True, exist_ok=True)
    print("Everward asset pipeline")
    print("  repo      %s" % REPO)
    print("  blender   %s" % args.blender)
    print("  workspace %s" % workspace)
    print("  parts     %s" % ", ".join(parts))
    print()

    report: dict = {"parts": {}, "staged": [], "accept": {}}
    failed: list[str] = []

    for part in parts:
        print("[generate] %s" % part)
        ok, detail = generate(args.blender, part, workspace)
        report["parts"][part] = {"generated": ok, "detail": detail}
        if not ok:
            failed.append(part)
            print("  -> %s\n" % detail)
            continue
        print("  %s" % detail)

        print("[validate] %s" % part)
        ok, info = validate(args.blender, part, workspace)
        report["parts"][part]["validated"] = ok
        report["parts"][part]["validation"] = info
        if not ok:
            failed.append(part)
            print("  -> %s\n" % info.get("error"))
            continue
        print("  triangles=%s sockets=%s materials=%s"
              % (info.get("triangles"), ",".join(info.get("sockets", [])),
                 ",".join(info.get("materials", []))))
        godot_extent = info.get("godot_extent", {})
        print("  godot extent x=%.3f y=%.3f z=%.3f"
              % (godot_extent.get("x", 0.0), godot_extent.get("y", 0.0), godot_extent.get("z", 0.0)))
        print()

    staged_any = False
    if args.stage:
        PARTS_DIR.mkdir(parents=True, exist_ok=True)
        for part in parts:
            entry = report["parts"].get(part, {})
            if not entry.get("validated"):
                continue
            src = workspace / ("%s.glb" % part)
            shutil.copy2(src, PARTS_DIR / src.name)
            report["staged"].append(part)
            staged_any = True
            print("[stage] %s -> %s" % (src.name, PARTS_DIR))
        print()

    if args.accept:
        if not args.godot.exists():
            print("godot not found: %s" % args.godot)
            return 1
        # The step that cannot be skipped. Without it ResourceLoader cannot see a new .glb at all, the
        # loader quietly falls back to procedural, and the acceptance runs below pass while proving nothing.
        print("[import] godot --headless --import   (required: a .glb is invisible until Godot imports it)")
        proc = run([args.godot, "--headless", "--path", SPIKE, "--import"], "import", cwd=REPO)
        report["import_exit"] = proc.returncode
        if proc.returncode != 0:
            print("  import failed; not running acceptance against an unimported asset")
            return 1

        print("\n[accept] %s" % ", ".join(args.modes))
        ok, results = accept(args.godot, workspace / "accept", args.modes)
        report["accept"] = results
        reported_manifest = False
        for mode, info in results.items():
            manifest = ""
            if "modelled" in info:
                manifest = "  modelled=%d/%d %s" % (info["modelled"], info["total"],
                                                    info.get("parts") or "[]")
            elif info.get("manifest") == "absent":
                manifest = "  (mode reports no parts manifest)"
            print("  --%-12s exit=%d%s" % (mode, info["exit"], manifest))
            if "error" in info:
                print("    FAILED: %s" % info["error"])
            # Staging without the manifest moving is the exact failure this pipeline exists to catch.
            # Only modes that actually report a manifest can answer this: visualtest never prints one, and
            # treating its silence as "zero parts loaded" made --stage fail against a perfectly good build.
            if "modelled" in info:
                reported_manifest = True
                missing = sorted(set(report["staged"]) - set(info.get("parts", [])))
                if missing:
                    info["missing_staged"] = missing
                    print("    FAILED: staged parts not instanced in this acceptance mode: %s"
                          % ", ".join(missing))
                    ok = False
                if info.get("ignored"):
                    print("    FAILED: the game loaded these part files but never instanced them, so they"
                          " are not in the build: %s" % ", ".join(info["ignored"]))
                    print("            The part needs a route in probe_mark1.gd; staging it alone does"
                          " nothing.")
                    ok = False
        if staged_any and not reported_manifest:
            # Every mode stayed silent about parts, so nothing here checked whether the staged asset
            # actually loaded. That is not a pass; it is an untested run.
            print("    FAILED: parts were staged but no mode reported a parts manifest -- nothing verified"
                  " that the asset loaded. Include a mode that prints it, such as probeshot.")
            ok = False
        if not ok:
            failed.append("acceptance")

    report_path = workspace / "pipeline_report.json"
    report_path.write_text(json.dumps(report, indent=2), encoding="utf-8")
    print("\nreport: %s" % report_path)

    if failed:
        print("PIPELINE FAILED: %s" % ", ".join(sorted(set(failed))))
        return 1
    print("PIPELINE OK: %d part(s)" % len(parts))
    return 0


if __name__ == "__main__":
    sys.exit(main())
