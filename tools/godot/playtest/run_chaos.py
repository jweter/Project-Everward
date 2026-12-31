#!/usr/bin/env python3
"""Run bounded, isolated CHAOS opening, guided progression or adversarial sessions."""
from __future__ import annotations

import argparse
import json
import math
import os
from pathlib import Path
import subprocess

from chaos_guided import PROFILES, inspect_guided
from chaos_adversarial import PROFILE, MAX_SECONDS, MAX_SEED, inspect_adversarial
from chaos_replay import encode_plan, inspect_trace


def classify(code, log: str, steps: int, profile: str, seed: int) -> str:
    """Missing evidence, script errors and timeouts must never pass."""
    if code is None or code == 2 or 'CHAOS_REFUSED' in log:
        return 'ENVIRONMENT_FAILURE'
    if 'SCRIPT ERROR' in log or 'Parse Error' in log or 'ERROR:' in log:
        return 'REVIEW_REQUIRED'
    try:
        def records(prefix):
            return [json.loads(line[len(prefix):]) for line in log.splitlines()
                    if line.startswith(prefix)]
        starts = records('CHAOS_START ')
        actions = records('CHAOS_ACTION ')
        results = records('CHAOS_RESULT ')
        ends = records('CHAOS_END ')
        if len(starts) != 1 or len(ends) != 1 or not actions or len(actions) != len(results):
            return 'ENVIRONMENT_FAILURE'
        if (starts[0]['profile'], starts[0]['seed'], starts[0]['steps']) != (profile, seed, steps) or [a['index'] for a in actions] != list(range(len(actions))):
            return 'ENVIRONMENT_FAILURE'
        if [r['index'] for r in results] != list(range(len(actions))) or len(actions) > steps:
            return 'ENVIRONMENT_FAILURE'
        for action, result in zip(actions, results):
            if not isinstance(action['action'], str) or not action['action']:
                return 'ENVIRONMENT_FAILURE'
            if not 0 <= action['wait_ticks'] <= 60 or not isinstance(result['result'], str):
                return 'ENVIRONMENT_FAILURE'
            if not all(math.isfinite(result[key]) for key in ('tick', 'energy_j', 'storage_kg', 'failures')):
                return 'ENVIRONMENT_FAILURE'
        if code == 1 and ends[0]['failures'] > 0:
            return 'FAIL'
        if code == 0 and ends[0]['failures'] == 0 and ends[0]['checks'] >= 2 * steps and len(actions) == steps and all(r['failures'] == 0 for r in results):
            return 'PASS'
    except (ValueError, KeyError, TypeError):
        pass
    return 'ENVIRONMENT_FAILURE'


def run(godot: Path, project: Path, out: Path, profile: str, seed: int, steps: int, timeout: int, build_id: str = "unverified") -> dict:
    if profile not in ('normal', 'rebel') or not 17 <= steps <= 200 or not 1 <= timeout <= 300:
        raise ValueError('profile or execution budget invalid')
    return _run_isolated(godot, project, out, timeout, "chaos_bot.gd",
                         [f"--profile={profile}", f"--seed={seed}", f"--steps={steps}"],
                         {"profile": profile, "seed": seed, "steps": steps},
                         build_id, lambda code, log: {"classification": classify(code, log, steps, profile, seed)})


def run_guided(godot: Path, project: Path, out: Path, profile: str, timeout: int,
               build_id: str = "unverified") -> dict:
    if profile not in PROFILES or not 1 <= timeout <= 3600:
        raise ValueError("guided profile or execution budget invalid")
    flags = ["--chaos-guided"]
    if profile == "guided-resume":
        flags.append("--resume")
    elif profile == "guided-workshop":
        flags.append("--workshop")
    return _run_isolated(godot, project, out, timeout, "test_guided_start.gd", flags,
                         {"profile": profile}, build_id,
                         lambda code, log: inspect_guided(code, log, profile))


def run_adversarial(godot: Path, project: Path, out: Path, seed: int, timeout: int,
                    build_id: str = "unverified") -> dict:
    if type(seed) is not int or not 0 <= seed <= MAX_SEED or not 1 <= timeout <= MAX_SECONDS:
        raise ValueError("adversarial seed or execution budget invalid")
    return _run_isolated(godot, project, out, timeout, "chaos_adversarial.gd",
                         [f"--seed={seed}"], {"profile": PROFILE, "seed": seed},
                         build_id, lambda code, log: inspect_adversarial(code, log, seed))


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
    parser.add_argument('--profile', choices=('normal', 'rebel', *PROFILES, PROFILE), required=True)
    parser.add_argument('--seed', type=int)
    parser.add_argument('--steps', type=int)
    parser.add_argument('--timeout', type=int)
    parser.add_argument('--build-id', default='unverified', help='reported source/build identity')
    args = parser.parse_args()
    try:
        config = vars(args)
        if args.profile in PROFILES:
            if args.seed is not None or args.steps is not None:
                parser.error("guided profiles use the existing route and step limit, not seed/steps")
            config = {key: value for key, value in config.items() if key not in ("seed", "steps")}
            config["timeout"] = args.timeout if args.timeout is not None else 3600
            report = run_guided(**config)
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
