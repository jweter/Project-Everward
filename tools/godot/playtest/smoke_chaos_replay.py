#!/usr/bin/env python3
"""Actual Godot replay smoke against a disposable synthetic scene, not game QA."""
from __future__ import annotations

import argparse
from pathlib import Path
import os
import shutil
import subprocess
import tempfile

from replay_chaos import record, replay

# Deliberately tiny substitutes for the real opening scene and parent control
# harness. The real checked-in CHAOS driver is copied unchanged.
FIXTURES = {
    'project.godot': '''config_version=5
[application]
config/name="CHAOS replay synthetic fixture"
[rendering]
renderer/rendering_method="gl_compatibility"
''',
    'earned_eye/test_playtest_controls.gd': '''extends SceneTree
const Scene = preload("res://earned_eye/awakening.tscn")
var checks := 0
var failures := 0
var eye: Node
var t: CanvasLayer
var r: VBoxContainer
func _initialize():
	run.call_deferred()
func run():
	pass
func settle():
	await process_frame
	await process_frame
func key(code: Key):
	eye.sim.key_pressed(code)
	await settle()
func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		printerr("PLAYTEST_CONTROLS_FAIL " + label)
	return ok
''',
    'earned_eye/awakening.tscn': '''[gd_scene load_steps=2 format=3]
[ext_resource type="Script" path="res://earned_eye/awakening.gd" id="1"]
[node name="Awakening" type="Node"]
script = ExtResource("1")
''',
    'earned_eye/awakening.gd': '''extends Node
const DEFECT := false
class Sim:
	var tick := 0
	var energy := 10.0
	var pressed_w := false
	func key_pressed(code: Key):
		if code == KEY_W: pressed_w = true
		if DEFECT and code == KEY_X and pressed_w: energy = -1.0
	func get_tick(): return tick
	func get_stored_energy_j(): return energy
	func get_energy_capacity_j(): return 100.0
	func get_storage_used_kg(): return 1.0
	func get_storage_capacity_kg(): return 10.0
class Library:
	var dir := ""
	var legacy_path := ""
	var sim: Sim
	var saved := -1
	func entries(): return []
	func save(_label):
		saved = sim.tick
		return dir.path_join("synthetic.json")
	func load_save(_path):
		sim.tick = saved
		return true
class Saves:
	var library := Library.new()
class Terminal extends CanvasLayer:
	var recovery := VBoxContainer.new()
	var menu := Control.new()
	var guidance_button := Button.new()
	var saves := Saves.new()
	func _ready():
		add_child(recovery)
		add_child(menu)
		add_child(guidance_button)
		guidance_button.disabled = true
	func refresh(): pass
var ready_for_boot := true
var running := false
var sim := Sim.new()
var terminal := Terminal.new()
func _ready():
	add_child(terminal)
	terminal.saves.library.sim = sim
func step(_dt): sim.tick += 1
''',
}

def fixture(root, fault):
    root.mkdir()
    for name, content in FIXTURES.items():
        path = root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        if fault and name.endswith("awakening.gd"):
            content = content.replace("const DEFECT := false", "const DEFECT := true")
        path.write_text(content, encoding="utf-8")
    driver = Path(__file__).resolve().parents[1] / "world-spike/earned_eye/chaos_bot.gd"
    shutil.copyfile(driver, root / "earned_eye/chaos_bot.gd")


def check_admission(godot, project, root):
    root.mkdir()
    sandbox = root / "home"
    sandbox.mkdir()
    env = os.environ.copy()
    for name in ("APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME"):
        env[name] = str(sandbox)
    base = [str(godot), "--headless", "--path", str(project), "--log-file", str(sandbox / "godot.log"),
            "--script", "res://earned_eye/chaos_bot.gd", "--", "--profile=replay",
            "--seed=42", "--steps=1", "--goals=rebel"]
    home = f"--sandbox={sandbox.as_posix()}"

    def refused(flags):
        result = subprocess.run(base + flags, env=env, timeout=20, stdout=subprocess.PIPE,
                                stderr=subprocess.STDOUT, text=True, encoding="utf-8", errors="replace")
        if result.returncode != 2 or "CHAOS_REFUSED" not in result.stdout or "CHAOS_START " in result.stdout:
            raise RuntimeError(f"admission failure: {result.returncode}: {result.stdout[-1000:]}")

    refused(["--replay=wait:1", home])  # no marker
    (sandbox / ".everward-chaos-replay").write_bytes(b"everward.chaos-replay/1\n")
    refused(["--replay=unexpected:0", home])
    refused(["--replay=wait:61", home])
    refused(["--replay=wait:1", home, "--save=not-allowed"])
    refused(["--replay=wait:1", f"--sandbox={(root / 'wrong').as_posix()}"])
    print("5 replay admission refusals verified", flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", type=Path, required=True)
    parser.add_argument("--build-id", required=True)
    args = parser.parse_args()
    godot = args.godot.resolve()
    with tempfile.TemporaryDirectory(prefix="everward-chaos-replay-smoke-") as temp:
        root = Path(temp)
        healthy = root / "healthy"
        fixture(healthy, False)
        check_admission(godot, healthy, root / "guard")
        source = root / "healthy-source"
        initial = record(godot, healthy, source, args.build_id, "rebel", 42, 17, 30)
        repeated = replay(godot, healthy, source, root / "healthy-replay", args.build_id, total_timeout=60)
        if initial["trace"]["classification"] != "PASS" or repeated["status"] != "REPRODUCED" or not repeated["confirmed"]:
            raise RuntimeError("synthetic healthy replay did not reproduce")
        fault = root / "fault"
        fixture(fault, True)
        source = root / "fault-source"
        initial = record(godot, fault, source, args.build_id, "rebel", 42, 17, 30)
        shortened = replay(godot, fault, source, root / "fault-replay", args.build_id, reduce=True,
                           max_trials=16, total_timeout=120)
        expected = [{"action": "W", "wait_ticks": 0}, {"action": "X", "wait_ticks": 0}]
        if (initial["trace"]["classification"] != "FAIL" or shortened["status"] != "REPRODUCED"
                or shortened["reduction"] != "ONE_MINIMAL" or not shortened["confirmed"]
                or shortened["candidate"] != expected):
            raise RuntimeError("synthetic injected failure did not reduce and confirm")
        print("17-action exact replay; injected 6-action failure reduced to 2 and independently confirmed", flush=True)
        print("SYNTHETIC FIXTURE ONLY: real game gameplay not tested by this smoke", flush=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
