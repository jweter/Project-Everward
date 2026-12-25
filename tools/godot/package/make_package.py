#!/usr/bin/env python3
"""Puts together a copy of Everward that runs without Godot, git or an installer.

  python make_package.py --godot <godot 4.7.2> --library <release EverwardSim library> --out <new folder>
                         [--platform windows|linux] [--revision <commit>]

Writes <out>/Everward (the folder a player unpacks) and <out>/Everward-<platform>.zip. Godot's export templates for
the same version must be installed. The Linux build exists to check the exported game on a development machine.
"""
import argparse
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[2]
SPIKE = REPO / "tools" / "godot" / "world-spike"
BINDING = REPO / "tools" / "godot" / "sim-binding" / "project"
WRECK = "awakening_wreck_power.glb"
PROGRAM = {"windows": "Everward.exe", "linux": "Everward.x86_64"}
PRESET = {"windows": "Windows Desktop", "linux": "Linux"}
SUFFIX = {"windows": ".dll", "linux": ".so"}

PROJECT = """config_version=5
[application]
config/name="Everward"
config/version="{version}"
run/main_scene="res://earned_eye/awakening.tscn"
config/features=PackedStringArray("4.7", "Forward Plus")
[debug]
file_logging/enable_file_logging=true
[display]
window/size/viewport_width=960
window/size/viewport_height=540
[rendering]
renderer/rendering_method="forward_plus"
"""

PRESETS = """[preset.0]
name="Everward"
platform="{platform}"
runnable=true
export_filter="all_resources"
include_filter="*.surf,*.snd,*.glb,build.txt"
exclude_filter=""
script_export_mode=2
[preset.0.options]
binary_format/embed_pck=false
binary_format/architecture="x86_64"
debug/export_console_wrapper=0
application/modify_resources=false
"""

# The game reads the wreck's own file, so the export must not swap it for an imported scene.
KEEP = '[remap]\n\nimporter="keep"\n'


def shipped_scripts(folder):
    """Every script the game can reach from its scene, so tests and fixtures stay out."""
    found, waiting = set(), {"earned_eye.gd"}
    while waiting:
        name = waiting.pop()
        found.add(name)
        text = (folder / name).read_text(encoding="utf-8")
        waiting |= set(re.findall(r"res://earned_eye/(\w+\.gd)", text)) - found
    return found


def assemble(project, library, platform, revision):
    for part in ("bin", "earned_eye", "wreck_preview"):
        (project / part).mkdir(parents=True)
    source = SPIKE / "earned_eye"
    for name in shipped_scripts(source):
        shutil.copy(source / name, project / "earned_eye")
        shutil.copy(source / (name + ".uid"), project / "earned_eye")
    for kind in ("*.surf", "*.snd"):
        for path in source.glob(kind):
            shutil.copy(path, project / "earned_eye")
    shutil.copy(source / "awakening.tscn", project / "earned_eye")
    shutil.copy(SPIKE / "wreck_preview" / WRECK, project / "wreck_preview")
    (project / "wreck_preview" / (WRECK + ".import")).write_text(KEEP, encoding="utf-8")
    shutil.copy(BINDING / "everward_sim.gdextension", project)
    # The exporter reads both entries; only the release library is shipped.
    for target in ("debug", "release"):
        shutil.copy(library, project / "bin" / f"everward_sim.{platform}.template_{target}.x86_64{SUFFIX[platform]}")
    (project / "build.txt").write_text(revision + "\n", encoding="utf-8")
    (project / "project.godot").write_text(PROJECT.format(version=revision[:12]), encoding="utf-8")
    (project / "export_presets.cfg").write_text(PRESETS.format(platform=PRESET[platform]), encoding="utf-8")


def export(godot, project, target):
    first = subprocess.run([godot, "--headless", "--path", str(project), "--import"], timeout=600)
    if first.returncode:
        # Same first-import shutdown crash as the earned-eye test project; a second failure is real.
        subprocess.run([godot, "--headless", "--path", str(project), "--import"], check=True, timeout=600)
    subprocess.run([godot, "--headless", "--path", str(project), "--export-release", "Everward", str(target)],
                   check=True, timeout=900)


def add_player_files(godot, folder, platform):
    licences = folder / "Licences.txt"
    with tempfile.TemporaryDirectory() as empty:
        subprocess.run([godot, "--headless", "--path", empty, "--script", str(HERE / "write_licences.gd"), "--",
                        str(licences)], check=True, timeout=120)
    if "Permission is hereby granted" not in licences.read_text(encoding="utf-8"):
        sys.exit("The licence notices are missing")
    if platform == "windows":
        for name in ("START HERE.txt", "Everward (low graphics).cmd"):
            text = (HERE / name).read_text(encoding="utf-8")
            (folder / name).write_text(text, encoding="utf-8", newline="\r\n")


def pack(folder, archive):
    with zipfile.ZipFile(archive, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as out:
        for path in sorted(folder.rglob("*")):
            if path.is_file():
                out.write(path, Path(folder.name) / path.relative_to(folder))


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--godot", required=True)
    parser.add_argument("--library", required=True, type=Path)
    parser.add_argument("--out", required=True, type=Path)
    parser.add_argument("--platform", choices=sorted(PROGRAM), default="windows")
    parser.add_argument("--revision")
    args = parser.parse_args()
    if args.out.exists():
        parser.error(f"{args.out} already exists; name a new folder")
    revision = args.revision or subprocess.run(
        ["git", "-C", str(REPO), "rev-parse", "HEAD"], check=True, capture_output=True, text=True).stdout.strip()
    out = args.out.resolve()
    project, folder = out / "project", out / "Everward"
    folder.mkdir(parents=True)
    assemble(project, args.library, args.platform, revision)
    godot = str(Path(args.godot).resolve())
    export(godot, project, folder / PROGRAM[args.platform])
    names = {path.name for path in folder.rglob("*")}
    library = f"everward_sim.{args.platform}.template_release.x86_64{SUFFIX[args.platform]}"
    for needed in (PROGRAM[args.platform], "Everward.pck", library):
        if needed not in names:
            sys.exit(f"The export has no {needed}: {sorted(names)}")
    add_player_files(godot, folder, args.platform)
    archive = out / f"Everward-{args.platform}.zip"
    pack(folder, archive)
    print(f"PACKAGE_READY {archive} {archive.stat().st_size} bytes, revision {revision}")


if __name__ == "__main__":
    main()
