#!/usr/bin/env python3
"""Run bounded, isolated CHAOS opening, guided progression or adversarial sessions."""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import subprocess

from chaos_guided import PROFILES, inspect_guided
from chaos_novice import inspect_novice
from chaos_adversarial import PROFILE, MAX_SECONDS, MAX_SEED, inspect_adversarial
from chaos_replay import encode_plan, inspect_trace
from chaos_persistence_ui import PROFILE as PERSISTENCE_UI, MAX_SECONDS as SAVE_MAX_SECONDS, inspect_persistence_ui


def classify(code, log: str, steps: int, profile: str, seed: int) -> str:
    """Use the same strict native oracle contract for recording and replay."""
    if code is None or code == 2 or 'CHAOS_REFUSED' in log:
        return 'ENVIRONMENT_FAILURE'
    if 'SCRIPT ERROR' in log or 'Parse Error' in log or 'ERROR:' in log:
        return 'REVIEW_REQUIRED'
    evidence = inspect_trace(code, log, profile, seed, steps, profile)
    if evidence["classification"] in ("PASS", "FAIL"):
        return evidence["classification"]
    return 'ENVIRONMENT_FAILURE'


def run(godot: Path, project: Path, out: Path, profile: str, seed: int, steps: int, timeout: int, build_id: str = "unverified") -> dict:
    if profile not in ('normal', 'rebel') or not 17 <= steps <= 200 or not 1 <= timeout <= 300:
        raise ValueError('profile or execution budget invalid')
    return _run_isolated(godot, project, out, timeout, "chaos_bot.gd",
                         [f"--profile={profile}", f"--seed={seed}", f"--steps={steps}"],
                         {"profile": profile, "seed": seed, "steps": steps},
                         build_id, lambda code, log: {"classification": classify(code, log, steps, profile, seed)})


def run_guided(godot: Path, project: Path, out: Path, profile: str, timeout: int,
               build_id: str = "unverified", novice: bool = False) -> dict:
    if profile not in PROFILES or not 1 <= timeout <= 3600:
        raise ValueError("guided profile or execution budget invalid")
    flags = ["--chaos-guided"]
    if novice:
        flags.append("--chaos-novice")
    if profile == "guided-resume":
        flags.append("--resume")
    elif profile == "guided-workshop":
        flags.append("--workshop")
    return _run_isolated(godot, project, out, timeout, "test_guided_start.gd", flags,
                         {"profile": profile, **({"novice_mode": True} if novice else {})}, build_id,
                         lambda code, log: (inspect_novice if novice else inspect_guided)(code, log, profile))


def run_adversarial(godot: Path, project: Path, out: Path, seed: int, timeout: int,
                    build_id: str = "unverified") -> dict:
    if type(seed) is not int or not 0 <= seed <= MAX_SEED or not 1 <= timeout <= MAX_SECONDS:
        raise ValueError("adversarial seed or execution budget invalid")
    return _run_isolated(godot, project, out, timeout, "chaos_adversarial.gd",
                         [f"--seed={seed}"], {"profile": PROFILE, "seed": seed},
                         build_id, lambda code, log: inspect_adversarial(code, log, seed))


def run_persistence_ui(godot: Path, project: Path, out: Path, timeout: int,
                       build_id: str = "unverified") -> dict:
    if type(timeout) is not int or not 1 <= timeout <= SAVE_MAX_SECONDS:
        raise ValueError("save suite execution budget invalid")
    return _run_isolated(godot, project, out, timeout, "test_save_games.gd",
                         ["--chaos-persistence"], {"profile": PERSISTENCE_UI}, build_id,
                         inspect_persistence_ui)


def run_replay(godot: Path, project: Path, out: Path, plan: list, seed: int,
               goals: str, timeout: int, build_id: str) -> dict:
    encoded = encode_plan(plan)
    if goals not in ("normal", "rebel") or type(seed) is not int or not 0 <= seed <= MAX_SEED or not 1 <= timeout <= 300:
        raise ValueError("invalid replay context or process budget")
    return _run_isolated(godot, project, out, timeout, "chaos_bot.gd",
                         ["--profile=replay", f"--seed={seed}", f"--steps={len(plan)}",
                          f"--goals={goals}", f"--replay={encoded}"],
                         {"profile": "replay", "seed": seed, "steps": len(plan), "goals": goals},
                         build_id, lambda code, log: inspect_trace(code, log, "replay", seed, len(plan), goals, plan))


def _run_isolated(godot, project, out, timeout, script, flags, identity, build_id, inspect):
    godot, project, out = godot.resolve(), project.resolve(), out.resolve()
    if not (project / 'project.godot').is_file():
        raise ValueError('prepared Godot project required')
    out.mkdir(parents=True, exist_ok=False)
    sandbox = out / 'sandbox'
    sandbox.mkdir()
    if script == "test_guided_start.gd":
        (sandbox / ".everward-chaos-guided").write_bytes(b"everward.chaos-guided/1\n")
    if script == "test_save_games.gd":
        (sandbox / ".everward-chaos-persistence").write_bytes(b"everward.chaos-persistence/1\n")
    if script == "chaos_adversarial.gd":
        (sandbox / ".everward-chaos-adversarial").write_bytes(b"everward.chaos-adversarial/1\n")
    if "--profile=replay" in flags:
        (sandbox / ".everward-chaos-replay").write_bytes(b"everward.chaos-replay/1\n")
    env = os.environ.copy()
    # The Godot-side guards check the actual user data path independently.
    for key in ('XDG_DATA_HOME', 'XDG_CONFIG_HOME', 'XDG_CACHE_HOME', 'APPDATA', 'LOCALAPPDATA'):
        env[key] = str(sandbox)
    cmd = [str(godot), '--headless', '--path', str(project), '--log-file',
           str(sandbox / 'godot.log'), '--script',
           f'res://earned_eye/{script}', '--', *flags, f'--sandbox={sandbox.as_posix()}']
    code = None
    reason = ''
    with (out / 'engine.log').open('w', encoding='utf-8') as stream:
        try:
            code = subprocess.run(cmd, env=env, stdout=stream, stderr=subprocess.STDOUT,
                                  timeout=timeout, check=False).returncode
        except subprocess.TimeoutExpired:
            reason = 'wall-clock timeout'
        except OSError as exc:
            reason = f'launch failed: {exc}'
    log = (out / 'engine.log').read_text(encoding='utf-8', errors='replace')
    evidence = inspect(code, log)
    report = {'schema': 'everward.chaos/1', **identity, 'timeout_seconds': timeout,
              'exit_code': code, **evidence, 'reason': reason or evidence.get('reason', ''),
              'reported_build_id': build_id, 'command': cmd, 'visual': 'NOT_RUN', 'release_gate': 'UNCHANGED'}
    (out / 'report.json').write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')
    return report


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--godot', type=Path, required=True)
    parser.add_argument('--project', type=Path, required=True)
    parser.add_argument('--out', type=Path, required=True)
    parser.add_argument('--profile', choices=('normal', 'rebel', *PROFILES, PROFILE, PERSISTENCE_UI), required=True)
    parser.add_argument('--novice', action='store_true', help='observe and follow the presented NEXT card on a guided route')
    parser.add_argument('--seed', type=int)
    parser.add_argument('--steps', type=int)
    parser.add_argument('--timeout', type=int)
    parser.add_argument('--build-id', default='unverified', help='reported source/build identity')
    args = parser.parse_args()
    try:
        config = vars(args).copy()
        if args.novice and args.profile not in PROFILES:
            parser.error("--novice requires a guided profile")
        if args.profile not in PROFILES:
            config.pop("novice")
        if args.profile in PROFILES:
            if args.seed is not None or args.steps is not None:
                parser.error("guided profiles use the existing route and step limit, not seed/steps")
            config = {key: value for key, value in config.items() if key not in ("seed", "steps")}
            config["timeout"] = args.timeout if args.timeout is not None else 3600
            report = run_guided(**config)
        elif args.profile == PERSISTENCE_UI:
            if args.seed is not None or args.steps is not None:
                parser.error("persistence UI uses fixed save suite, not seed/steps")
            report = run_persistence_ui(args.godot, args.project, args.out,
                                        args.timeout if args.timeout is not None else SAVE_MAX_SECONDS,
                                        args.build_id)
        elif args.profile == PROFILE:
            if args.steps is not None:
                parser.error("adversarial profile has a fixed bounded case set")
            config = {key: value for key, value in config.items() if key not in ("profile", "steps")}
            config["seed"] = args.seed if args.seed is not None else 42
            config["timeout"] = args.timeout if args.timeout is not None else MAX_SECONDS
            report = run_adversarial(**config)
        else:
            config["seed"] = args.seed if args.seed is not None else 1
            config["steps"] = args.steps if args.steps is not None else 24
            config["timeout"] = args.timeout if args.timeout is not None else 120
            report = run(**config)
    except (OSError, ValueError) as exc:
        parser.error(str(exc))
    print(json.dumps(report))
    return 0 if report['classification'] == 'PASS' else 1


if __name__ == '__main__':
    raise SystemExit(main())
