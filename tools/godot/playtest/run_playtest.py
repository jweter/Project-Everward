#!/usr/bin/env python3
"""Everward Godot playtest runner (developer only; #378 G04/G12/G13 and the owner's autonomous-playtest goal).

One command runs the world-spike acceptance modes through the real game (real key handler, simulation-authorized
mechanics, no state edits), collects every run's report.json, and writes one playtest report:
  <out>/playtest.json  machine-readable (schema everward.godot.playtest/1)
  <out>/playtest.md    readable summary with failed checks and exact reproduction commands
  <out>/playtest.html  the same, for a browser

Classification per run:
  PASS                 the mode's report says PASS and the engine log has no script errors
  FAIL                 a check failed while every precondition held (a finding about the game)
  REVIEW_REQUIRED      mechanics passed but something needs a person: script errors in the log, or rendered frames
                       that were captured but are only judged by a human (or an advisory vision model) -- a visual
                       result is never PASS without inspection
  ENVIRONMENT_FAILURE  the run could not establish its situation: report INCONCLUSIVE, missing or unreadable report,
                       timeout, too little free RAM, or (rendered) no frames
Visual status is recorded separately; headless runs say NOT_RUN, never PASS.

Laptop protection: headless by default (no window, no input capture). --rendered opens a game window and is refused
unless --exclusive says the worker has the machine to itself. Each run waits for --min-free-ram-gb or is classified
ENVIRONMENT_FAILURE. No network, no paid services.
"""
from __future__ import annotations

import argparse
import ctypes
import datetime as dt
import html
import json
import os
import subprocess
import struct
import sys
import zlib
from pathlib import Path

SCHEMA = "everward.godot.playtest/1"
HERE = Path(__file__).resolve().parent
WORLD = HERE.parent / "world-spike"
# The default suite plays the game as it ships today: the earned-eye opening in awakening.tscn, where the probe wakes
# blind and immobile and earns its eye, its arm and its drive. Each mode is one of the earned-eye test scripts run as a
# playtest (`-- --playtest=<mode> --out=DIR`), so its checks land in report.json like every other mode.
EARNED_EYE = {
    "controltest": ("test_playtest_controls.gd", ["--controltest"]),      # every opening key, in the real key handler
    "exploretest": ("test_playtest_controls.gd", ["--exploretest"]),      # seeded random play; invariants after each act
    "researchtest": ("test_research_terminal.gd", []),                     # the research terminal and its experiments
    "miningtest": ("test_outcrop_mining.gd", []),                          # outcrop recovery and storage
    "savetest": ("test_save_games.gd", []),                                # named saves: save, list, load any, delete
    "feedbacktest": ("test_opening_feedback.gd", []),                      # what the player is told after each action
    "engineeringtest": ("test_engineering_terminal.gd", []),               # the Engineering terminal and its plans
}
DEFAULT_MODES = ["openingtest", "controltest", "exploretest", "researchtest", "miningtest", "savetest",
                 "feedbacktest", "engineeringtest", "planstest", "campaigntest"]
# Rendered-only: the whole campaign in a window, photographing the battery bench and metrology (9 frames).
RENDERED_ONLY = {"campaigntest"}
# The free-flying voxel prototype in main.tscn (the Unreal-era design): still runnable by name, never by default.
LEGACY_MODES = ["firstloop", "powertest", "hudtest", "approachtest", "contacttest", "visualtest", "legacy-exploretest",
                "legacy-controltest"]
MACHINE_JUDGED_VISUAL = "visualtest"   # checks the frames themselves; the others only capture them
# How many usable frames a rendered mode has to save before its result means anything. This is per mode because the
# modes photograph different amounts: --firstloop takes 9 screenshots across the loop, --visualtest takes 3 and
# inspects them. One flat minimum of 5 classified every successful --visualtest as ENVIRONMENT_FAILURE (Codex #458).
RENDERED_FRAMES_MIN = {"visualtest": 3, "firstloop": 5, "campaigntest": 9}
OPENING_FRAMES = ("01_blind", "02_first_eye", "03_recovery", "04_approach", "05_carry", "06_intake", "07_research", "08_hibernation")
RENDERED_FRAMES_MIN_DEFAULT = 3  # a rendered mode nobody has characterised still has to produce something to look at


def free_ram_gb() -> float | None:
    if os.name != "nt":
        try:
            for line in open("/proc/meminfo"):
                if line.startswith("MemAvailable:"):
                    return int(line.split()[1]) / 1024 / 1024
        except OSError:
            return None
        return None

    class MS(ctypes.Structure):
        _fields_ = [("dwLength", ctypes.c_ulong), ("dwMemoryLoad", ctypes.c_ulong),
                    ("ullTotalPhys", ctypes.c_ulonglong), ("ullAvailPhys", ctypes.c_ulonglong),
                    ("ullTotalPageFile", ctypes.c_ulonglong), ("ullAvailPageFile", ctypes.c_ulonglong),
                    ("ullTotalVirtual", ctypes.c_ulonglong), ("ullAvailVirtual", ctypes.c_ulonglong),
                    ("ullAvailExtendedVirtual", ctypes.c_ulonglong)]
    m = MS()
    m.dwLength = ctypes.sizeof(MS)
    if not ctypes.windll.kernel32.GlobalMemoryStatusEx(ctypes.byref(m)):
        return None
    return m.ullAvailPhys / 1024 ** 3


def _text(stream) -> str:
    if stream is None:
        return ""
    return stream if isinstance(stream, str) else stream.decode("utf-8", "replace")


def png_dimensions(path: Path) -> tuple[int, int] | None:
    """Check a bounded PNG container, including chunk CRCs; not a pixel decoder."""
    try:
        with path.open("rb") as stream:
            data = stream.read(32 * 1024 * 1024 + 1)
    except OSError:
        return None
    if len(data) > 32 * 1024 * 1024 or data[:8] != b"\x89PNG\r\n\x1a\n":
        return None
    offset = 8
    dimensions = None
    has_data = False
    while offset + 12 <= len(data):
        length, kind = struct.unpack_from(">I4s", data, offset)
        end = offset + 12 + length
        if end > len(data):
            return None
        chunk = data[offset + 4:end - 4]
        if zlib.crc32(chunk) != struct.unpack_from(">I", data, end - 4)[0]:
            return None
        if offset == 8:
            if kind != b"IHDR" or length != 13:
                return None
            w, h = struct.unpack_from(">II", chunk, 4)
            if not (0 < w <= 16384 and 0 < h <= 16384):
                return None
            dimensions = (w, h)
        elif kind == b"IHDR":
            return None
        elif kind == b"IDAT" and length:
            has_data = True
        elif kind == b"IEND":
            return dimensions if length == 0 and has_data and end == len(data) else None
        offset = end
    return None


def opening_frames(run_dir: Path, started: float, report: dict) -> list[str]:
    """The low-res/black frames may compress below 20 KB; check exact names and PNG container integrity."""
    names = []
    for stem in OPENING_FRAMES:
        path = run_dir / (stem + ".png")
        try:
            if path.stat().st_mtime < started:
                continue
            dimensions = png_dimensions(path)
            if dimensions and dimensions[0] >= 640 and dimensions[1] >= 360 and path.name in report.get("frames", []):
                names.append(path.name)
        except OSError:
            continue
    return names


def run_mode(godot: str, mode: str, out: Path, rendered: bool, seed: int, timeout: int, min_ram: float,
             extra: list[str] | None = None) -> dict:
    run_dir = out / (mode + ("-rendered" if rendered else ""))
    run_dir.mkdir(parents=True, exist_ok=True)
    # Evidence from an earlier run must never be read as this one's (Codex #456): a run that writes nothing would
    # otherwise inherit the old report.json and its old frames. Only files written after this run started count, and
    # a run directory that already holds evidence stops the run instead of mixing the two.
    stale = sorted(f.name for f in run_dir.iterdir() if f.is_file())
    if stale:
        return {"mode": mode, "rendered": rendered, "out": str(run_dir), "command": "",
                "visual": "NOT_RUN", "classification": "ENVIRONMENT_FAILURE",
                "reason": f"run directory already holds evidence ({', '.join(stale[:4])}); use a fresh --out"}
    flag = mode[len("legacy-"):] if mode.startswith("legacy-") else mode
    cmd = [godot] + ([] if rendered else ["--headless"]) + ["--path", str(WORLD), "--", f"--{flag}",
                                                          f"--out={run_dir.as_posix()}", f"--seed={seed}"] + (extra or [])
    if mode in EARNED_EYE:
        script, args = EARNED_EYE[mode]
        cmd = [godot, "--headless", "--path", str(WORLD), "--script", f"res://earned_eye/{script}", "--"] + args + [
            f"--playtest={mode}", f"--out={run_dir.as_posix()}", f"--seed={seed}"] + (extra or [])
    if mode == "openingtest":
        cmd = [godot] + ([] if rendered else ["--headless"]) + [
            "--path", str(WORLD), "--script", "res://earned_eye/test_player_experience.gd",
            "--", "--openingtest", f"--out={run_dir.as_posix()}"] + (
                ["--capture-opening", "--exclusive"] if rendered else [])
    if mode == "planstest":
        # Engineering plan smoke check: plays the whole earned-eye campaign headless and audits every project's plan
        # and its "Go to step" button at every experiment. Headless only; it has no frames to capture.
        cmd = [godot, "--headless", "--path", str(WORLD), "--script", "res://earned_eye/test_integrated_progression.gd",
               "--", "--planstest", f"--out={run_dir.as_posix()}"]
    if mode == "campaigntest":
        # The same campaign in a window: photographs the battery bench at four checkpoints and the metrology screen.
        cmd = [godot, "--path", str(WORLD), "--script", "res://earned_eye/test_integrated_progression.gd",
               "--", "--capture-battery", "--exclusive", f"--out={run_dir.as_posix()}"]
    entry = {"mode": mode, "rendered": rendered, "command": subprocess.list2cmdline(cmd), "out": str(run_dir),
             "visual": "NOT_RUN (headless: no rendered frame exists)" if not rendered else "NOT_INSPECTED"}
    ram = free_ram_gb()
    entry["free_ram_gb_before"] = None if ram is None else round(ram, 2)
    if ram is not None and ram < min_ram:
        entry.update(classification="ENVIRONMENT_FAILURE", reason=f"only {ram:.1f} GB RAM free (< {min_ram} GB)")
        return entry
    started = dt.datetime.now(dt.timezone.utc)
    try:
        p = subprocess.run(cmd, capture_output=True, text=True, errors="replace", timeout=timeout)
        log, code = p.stdout + p.stderr, p.returncode
    except OSError as e:
        # --godot exists but will not launch (not an executable, a directory, the wrong architecture): a setup
        # problem, so the suite keeps its classified report instead of dying on a traceback (Codex #456).
        entry.update(classification="ENVIRONMENT_FAILURE", reason=f"could not launch {godot}: {e}")
        return entry
    except subprocess.TimeoutExpired as e:
        # Keep whatever the run printed before it hung: that output is the only clue to why (Codex #456). Python may
        # hand these back as bytes even with text=True, and stderr was being dropped either way.
        log, code = _text(e.stdout) + _text(e.stderr), None
    entry["seconds"] = round((dt.datetime.now(dt.timezone.utc) - started).total_seconds(), 1)
    entry["exit_code"] = code
    (run_dir / "engine.log").write_text(log, encoding="utf-8")
    entry["script_errors"] = log.count("SCRIPT ERROR")
    report_path = run_dir / "report.json"
    report = None
    if report_path.exists() and report_path.stat().st_mtime >= started.timestamp():
        try:
            report = json.loads(report_path.read_text(encoding="utf-8"))
        except (OSError, ValueError):
            report = None
    if code is None:
        entry.update(classification="ENVIRONMENT_FAILURE", reason=f"timed out after {timeout} s")
        return entry
    if report is None:
        entry.update(classification="ENVIRONMENT_FAILURE", reason=f"no fresh report.json (exit {code})")
        return entry
    entry["verdict"] = report.get("verdict")
    entry["reasons"] = report.get("reasons", [])
    entry["build"] = report.get("build", {})
    entry["engine"] = report.get("engine", {})
    entry["extension"] = report.get("extension", {})
    entry["memory_end"] = report.get("memory_end", {})
    entry["failed"] = [c for c in report.get("checks", []) if not c.get("ok")]
    entry["failed_preconditions"] = [c for c in report.get("preconditions", []) if not c.get("ok")]
    entry["checks_total"] = len(report.get("checks", []))
    verdict = report.get("verdict")
    if verdict == "INCONCLUSIVE":
        entry.update(classification="ENVIRONMENT_FAILURE", reason="; ".join(entry["reasons"]))
    elif verdict == "FAIL":
        entry.update(classification="FAIL", reason="; ".join(entry["reasons"]))
    elif verdict == "PASS":
        entry.update(classification="PASS", reason="")
        # A report is written before the engine shuts down, so a PASS report plus an abnormal exit means the game
        # crashed or failed on the way out: a finding, never a pass (Codex #456).
        if code != 0:
            entry.update(classification="FAIL",
                         reason=f"every check passed but the game exited abnormally (code {code})")
        elif entry["script_errors"]:
            entry.update(classification="REVIEW_REQUIRED", reason=f"{entry['script_errors']} script errors in the engine log")
    else:
        entry.update(classification="ENVIRONMENT_FAILURE", reason=f"unknown verdict {verdict!r}")
    if rendered:
        judged = mode == MACHINE_JUDGED_VISUAL
        frames = sorted(str(f.name) for f in run_dir.glob("*.png")
                        if f.stat().st_size > 20000 and f.stat().st_mtime >= started.timestamp()
                        and png_dimensions(f) is not None)
        entry["frames"] = frames
        least = RENDERED_FRAMES_MIN.get(mode, RENDERED_FRAMES_MIN_DEFAULT)
        if mode == "openingtest":
            frames = opening_frames(run_dir, started.timestamp(), report)
            entry["frames"] = frames
            least = len(OPENING_FRAMES)
        if len(frames) < least:
            entry["visual"] = f"ENVIRONMENT_FAILURE ({len(frames)} of the {least} frames this mode saves)"
            if entry["classification"] == "PASS":
                entry.update(classification="ENVIRONMENT_FAILURE",
                             reason=f"rendered run saved {len(frames)} usable frames, fewer than the {least} "
                                    f"{mode} captures: the run did not get far enough to be believed")
        elif judged:
            # VERIFIED means the visual checks ran on real frames and passed. A failed, inconclusive or
            # script-error run inspected frames too, and has to report what that inspection found: claiming
            # verification the checks rejected is the one thing a visual status must never do (Codex #458).
            total = entry.get("checks_total", 0)
            if entry["classification"] == "PASS":
                entry["visual"] = (f"VERIFIED ({total} deterministic checks on {len(frames)} rendered frames; "
                                   "artistic quality not judged)")
            elif entry["classification"] == "FAIL":
                entry["visual"] = (f"FAILED ({len(entry.get('failed', []))} of {total} visual checks failed on "
                                   f"{len(frames)} rendered frames)")
            elif entry["classification"] == "REVIEW_REQUIRED":
                entry["visual"] = (f"REVIEW_REQUIRED ({len(frames)} rendered frames inspected, but the engine log "
                                   f"has {entry['script_errors']} script errors)")
            else:
                entry["visual"] = (f"INCONCLUSIVE ({len(frames)} rendered frames saved; the run could not establish "
                                   "its own situation)")
        else:
            entry["visual"] = f"REVIEW_REQUIRED ({len(frames)} frames captured; not machine-judged)"
            if entry["classification"] == "PASS":
                entry.update(classification="REVIEW_REQUIRED", reason="rendered frames need review")
    return entry


# What the machine cannot judge, per mode. A green suite says the mechanics hold and the frames were drawn; it says
# nothing about whether any of it feels right, and no amount of checks will. These are the specific things to go and
# try on the machine afterwards -- named so they can be done in a minute, not "see if it feels good".
FEEL = {
    "openingtest": [
        "Review 01_blind and 02_first_eye: does the transition from darkness to the first image feel earned?",
        "Review 03_recovery through 06_intake: can you see the arm, the actual sample, and understand progress?",
        "Review 07_research and 08_hibernation: is the next question or recovery action clear without instructions?",
    ],
    "controltest": [
        "Start a new game and press nothing for a minute. Is it clear the probe cannot move yet, and what to press "
        "first?",
        "Turn the optics off with X mid-recovery, then back on with O. Does the screen tell you what happened?",
    ],
    "exploretest": [
        "Press keys in the wrong order on purpose for a minute (H, C, G, Tab). Does the probe ever leave you stuck "
        "with no hint?",
    ],
    "researchtest": [
        "Run one experiment on a specimen and read the result. Do you know what you learned and what to try next?",
    ],
    "miningtest": [
        "Recover from the outcrop until storage is nearly full. Is it obvious when to stop and what full means?",
    ],
    "savetest": [
        "Press F5, save twice under different names, then load the first one. Was it always clear which save was which?",
    ],
    "feedbacktest": [
        "Do something that fails on purpose (recover with the optics off). Does the message say why and how to fix "
        "it?",
    ],
    "engineeringtest": [
        "Open Engineering, pick a project and press Go to step. Did it take you to the screen you expected?",
    ],
    "planstest": [
        "Follow the Battery plan from four specimens to install without reading anything else. Does any step leave "
        "you guessing?",
    ],
    "campaigntest": [
        "Look at the battery bench frames at full size: can you tell the cell's state from the picture alone?",
    ],
    "firstloop": [
        "(Legacy voxel prototype) Hold P through the auto-approach: does the arm settle or snap into the mining pose?",
    ],
    "visualtest": [
        "(Legacy voxel prototype) Do the saved frames read as the probe, or as boxes in roughly the right places?",
    ],
}


def feel_notes(summary: dict, limit: int = 5) -> list[str]:
    """Three to five specific things to go and try, drawn from what actually ran."""
    notes: list[str] = []
    ran = [r for r in summary["runs"] if r.get("classification") in ("PASS", "REVIEW_REQUIRED")]
    for r in ran:
        for hint in FEEL.get(r["mode"], []):
            if hint not in notes:
                notes.append(hint)
    # Anything measured that a number cannot settle gets named with its number, so the question is concrete.
    for r in ran:
        if r["mode"] == "visualtest" and r.get("frames"):
            where = r["out"]
            notes.insert(0, f"The visual checks passed on frames in `{where}` -- they prove the arm is drawn where "
                            f"the simulation says, not that the probe looks right. That judgement is still yours.")
            break
    return notes[:limit]


def html_body(lines: list[str]) -> str:
    """Markdown lines as HTML: a run of `|` rows becomes one real table (it used to be one <pre> per row, which
    pasted as a stack of separate code blocks), headings become headings, and the rest paragraphs."""
    parts: list[str] = []
    table: list[list[str]] = []

    def flush() -> None:
        if not table:
            return
        rows = [r for r in table if not all(set(c) <= set("-: ") for c in r)]
        head, rest = rows[0], rows[1:]
        parts.append("<table><tr>" + "".join(f"<th>{html.escape(c)}</th>" for c in head) + "</tr>" + "".join(
            "<tr>" + "".join(f"<td>{html.escape(c)}</td>" for c in r) + "</tr>" for r in rest) + "</table>")
        table.clear()

    for line in lines:
        if line.startswith("|"):
            table.append([c.strip() for c in line.strip().strip("|").split("|")])
            continue
        flush()
        if not line:
            continue
        level = len(line) - len(line.lstrip("#"))
        if 0 < level <= 3 and line[level:level + 1] == " ":
            parts.append(f"<h{level}>{html.escape(line[level + 1:])}</h{level}>")
        else:
            parts.append(f"<p>{html.escape(line)}</p>")
    flush()
    return "".join(parts)


def write_reports(out: Path, summary: dict) -> None:
    # Computed before the JSON is written so the machine-readable report carries it too: Iron God and the other
    # agents should see what is still unjudged, not just the verdicts.
    notes = feel_notes(summary)
    summary["feel"] = notes
    (out / "playtest.json").write_text(json.dumps(summary, indent=2), encoding="utf-8")
    lines = [f"# Everward playtest {summary['started_utc']}", "",
             f"Overall: **{summary['overall']}**. Commit `{summary['commit']}` (dirty: {summary['dirty']}), "
             f"Godot {summary['godot']}, seed {summary['seed']}, host {summary['host']}.", "",
             "| Run | Result | Checks | Visual | Time | Reason |", "|---|---|---|---|---|---|"]
    for r in summary["runs"]:
        name = r["mode"] + (" (rendered)" if r["rendered"] else "")
        checks = f"{r.get('checks_total', 0) - len(r.get('failed', []))}/{r.get('checks_total', 0)}"
        lines.append(f"| {name} | {r['classification']} | {checks} | {r['visual']} | {r.get('seconds', '-')} s | {r.get('reason', '')} |")
    problems = [r for r in summary["runs"] if r["classification"] != "PASS"]
    if problems:
        lines += ["", "## Needs attention", ""]
        for r in problems:
            lines += [f"### {r['mode']}{' (rendered)' if r['rendered'] else ''}: {r['classification']}", "",
                      f"- Reason: {r.get('reason', '')}", f"- Reproduce: `{r['command']}`", f"- Evidence: `{r['out']}`"]
            for c in r.get("failed_preconditions", []) + r.get("failed", []):
                lines.append(f"- FAIL {c['name']}: {c['detail'][:400]}")
            for f in r.get("frames", []):
                lines.append(f"- Frame: `{f}`")
            lines.append("")
    if notes:
        lines += ["", "## What the machine could not judge", "",
                  "Everything above is mechanical. None of it says the game feels right. Specific things to try:", ""]
        lines += [f"{i + 1}. {n}" for i, n in enumerate(notes)]
        lines.append("")
    md = "\n".join(lines) + "\n"
    (out / "playtest.md").write_text(md, encoding="utf-8")
    body = html_body(lines)
    (out / "playtest.html").write_text(
        "<!doctype html><meta charset='utf-8'><title>Everward playtest</title>"
        "<style>body{font:14px system-ui;margin:24px;max-width:1100px}table{border-collapse:collapse}"
        "th,td{border:1px solid #bbb;padding:4px 8px;text-align:left;vertical-align:top}</style>"
        + body, encoding="utf-8")


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--godot", default=os.environ.get("EVERWARD_GODOT", ""), help="godot-voxel editor build")
    ap.add_argument("--out", default="", help="report directory (default C:/IronGod/TestTemp/playtest/<UTC>)")
    ap.add_argument("--modes", default=",".join(DEFAULT_MODES))
    ap.add_argument("--seed", type=int, default=1, help="seed for reproducible exploratory action sequence")
    ap.add_argument("--explore-steps", type=int, default=40, help="number of bounded seeded input actions (1 to 64)")
    ap.add_argument("--rendered", action="store_true", help="also run the opening and the campaign in a window and capture frames")
    ap.add_argument("--exclusive", action="store_true", help="the worker has the machine to itself (required by --rendered)")
    ap.add_argument("--min-free-ram-gb", type=float, default=2.0)
    ap.add_argument("--timeout", type=int, default=900, help="seconds per run")
    ap.add_argument("--mode-arg", action="append", default=[], help="extra argument for every mode, e.g. --selftest-fail=noclear")
    a = ap.parse_args()
    if not a.godot or not Path(a.godot).exists():
        print("ENVIRONMENT_FAILURE: pass --godot or set EVERWARD_GODOT to the godot-voxel editor build")
        return 2
    if a.explore_steps < 1 or a.explore_steps > 64 or a.seed < 0:
        print("ENVIRONMENT_FAILURE: --explore-steps must be 1..64 and --seed must be nonnegative")
        return 2
    if a.rendered and not a.exclusive:
        print("refused: --rendered opens a game window; add --exclusive only when nobody is using the machine")
        return 2
    stamp = dt.datetime.now(dt.timezone.utc).strftime("%Y%m%dT%H%M%SZ")
    # Absolute: Godot's --path changes the process working directory, so a relative --out would make the scenario
    # write beside the world spike while the runner looked for it here and reported a missing report (Codex #456).
    out = Path(a.out or f"C:/IronGod/TestTemp/playtest/{stamp}").resolve()
    out.mkdir(parents=True, exist_ok=True)
    modes = [m.strip() for m in a.modes.split(",") if m.strip()]
    if not modes:
        # An empty automation parameter must never read as a clean suite (Codex #456).
        print("ENVIRONMENT_FAILURE: no scenarios selected (--modes is empty)")
        return 2
    unknown = [m for m in modes if m not in DEFAULT_MODES and m not in LEGACY_MODES]
    if unknown:
        print(f"ENVIRONMENT_FAILURE: unknown mode(s) {', '.join(unknown)}; choose from "
              f"{', '.join(DEFAULT_MODES)} (legacy voxel prototype: {', '.join(LEGACY_MODES)})")
        return 2
    def steps(m: str) -> list[str]:
        return [f"--steps={a.explore_steps}"] if m in ("exploretest", "legacy-exploretest") else []
    runs = [run_mode(a.godot, m, out, False, a.seed, a.timeout, a.min_free_ram_gb, a.mode_arg + steps(m))
            for m in modes if m not in RENDERED_ONLY and m != "visualtest"]
    if a.rendered:
        for m in modes:
            if m in ("openingtest", "campaigntest"):
                runs.append(run_mode(a.godot, m, out, True, a.seed, a.timeout, a.min_free_ram_gb))
            elif m in ("visualtest", "firstloop"):
                runs.append(run_mode(a.godot, m, out, True, a.seed, a.timeout, a.min_free_ram_gb, a.mode_arg))
    if not runs:
        print("ENVIRONMENT_FAILURE: the selected modes only run with --rendered")
        return 2
    for r in runs:
        print(f"{r['classification']:<20} {r['mode']}{' (rendered)' if r['rendered'] else ''}  {r.get('reason', '')}")
    classes = {r["classification"] for r in runs}
    overall = ("FAIL" if "FAIL" in classes else "ENVIRONMENT_FAILURE" if "ENVIRONMENT_FAILURE" in classes
               else "REVIEW_REQUIRED" if "REVIEW_REQUIRED" in classes else "PASS")
    builds = [r.get("build", {}) for r in runs if r.get("build")]
    engines = [r.get("engine", {}) for r in runs if r.get("engine")]
    summary = {"schema": SCHEMA, "started_utc": stamp, "overall": overall, "seed": a.seed,
               "commit": builds[0].get("commit", "unknown") if builds else "unknown",
               "dirty": builds[0].get("dirty") if builds else None,
               "godot": engines[0].get("version", "unknown") if engines else "unknown",
               "host": f"{os.environ.get('COMPUTERNAME', 'unknown')} ({sys.platform})", "runs": runs}
    write_reports(out, summary)
    print(f"OVERALL {overall}  report: {out / 'playtest.md'}")
    return {"PASS": 0, "REVIEW_REQUIRED": 0, "FAIL": 1}.get(overall, 2)


if __name__ == "__main__":
    sys.exit(main())
