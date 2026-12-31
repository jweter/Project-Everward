#!/usr/bin/env python3
"""Run a bounded, local CHAOS opening session against a prepared Godot project."""
from __future__ import annotations

import argparse
import json
import math
import os
from pathlib import Path
import subprocess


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
    godot, project, out = godot.resolve(), project.resolve(), out.resolve()
    if not (project / 'project.godot').is_file():
        raise ValueError('prepared Godot project required')
    out.mkdir(parents=True, exist_ok=False)
    sandbox = out / 'sandbox'
    sandbox.mkdir()
    env = os.environ.copy()
    # Godot uses XDG on Linux and APPDATA on Windows. The Godot-side guard
    # independently checks the actual path and refuses if isolation failed.
    for key in ('XDG_DATA_HOME', 'XDG_CONFIG_HOME', 'XDG_CACHE_HOME', 'APPDATA', 'LOCALAPPDATA'):
        env[key] = str(sandbox)
    cmd = [str(godot), '--headless', '--path', str(project), '--log-file',
           str(sandbox / 'godot.log'), '--script',
           'res://earned_eye/chaos_bot.gd', '--', f'--profile={profile}', f'--seed={seed}',
           f'--steps={steps}', f'--sandbox={sandbox.as_posix()}']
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
    report = {'schema': 'everward.chaos/1', 'profile': profile, 'seed': seed, 'steps': steps,
              'timeout_seconds': timeout, 'exit_code': code, 'classification': classify(code, log, steps, profile, seed),
              'reason': reason, 'reported_build_id': build_id, 'command': cmd, 'visual': 'NOT_RUN', 'release_gate': 'UNCHANGED'}
    (out / 'report.json').write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')
    return report


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--godot', type=Path, required=True)
    parser.add_argument('--project', type=Path, required=True)
    parser.add_argument('--out', type=Path, required=True)
    parser.add_argument('--profile', choices=('normal', 'rebel'), required=True)
    parser.add_argument('--seed', type=int, default=1)
    parser.add_argument('--steps', type=int, default=24)
    parser.add_argument('--timeout', type=int, default=120)
    parser.add_argument('--build-id', default='unverified', help='reported source/build identity')
    args = parser.parse_args()
    try:
        report = run(**vars(args))
    except (OSError, ValueError) as exc:
        parser.error(str(exc))
    print(json.dumps(report))
    return 0 if report['classification'] == 'PASS' else 1


if __name__ == '__main__':
    raise SystemExit(main())
