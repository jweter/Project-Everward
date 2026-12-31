"""Launcher regressions: incomplete or stale evidence cannot pass."""
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from run_chaos import classify, run


def trace(steps=17, failures=0):
    def line(prefix, data):
        return prefix + json.dumps(data) + '\n'
    log = line('CHAOS_START ', {'profile': 'rebel', 'seed': 7, 'steps': steps, 'goals': 'rebel'})
    for i in range(steps if failures == 0 else 1):
        log += line('CHAOS_ACTION ', {'index': i, 'action': 'wait', 'wait_ticks': 1})
        if failures:
            log += line('CHAOS_ORACLE ', {'id': 'energy_bounds', 'index': i, 'action': 'wait'})
        log += line('CHAOS_RESULT ', {'index': i, 'result': 'attempted', 'tick': i, 'energy_j': 1, 'storage_kg': 0, 'failures': failures})
    return log + line('CHAOS_END ', {'checks': 2 * (1 if failures else steps), 'failures': failures, 'saves': 0, 'restores': 0})


class ChaosTests(unittest.TestCase):
    def test_complete_trace(self):
        self.assertEqual(classify(0, trace(), 17, 'rebel', 7), 'PASS')
        self.assertEqual(classify(1, trace(failures=1), 17, 'rebel', 7), 'FAIL')

    def test_never_passes_missing_or_corrupt_trace(self):
        for log in ('', trace().replace('CHAOS_RESULT ', 'LOST ', 1),
                    trace().replace('"index": 0', '"index": 1', 1),
                    trace().replace('CHAOS_END ', 'CHAOS_END invalid ', 1), trace(18)):
            self.assertEqual(classify(0, log, 17, 'rebel', 7), 'ENVIRONMENT_FAILURE')
        self.assertEqual(classify(None, trace(), 17, 'rebel', 7), 'ENVIRONMENT_FAILURE')
        self.assertEqual(classify(2, trace(), 17, 'rebel', 7), 'ENVIRONMENT_FAILURE')
        self.assertEqual(classify(0, trace() + 'SCRIPT ERROR\n', 17, 'rebel', 7), 'REVIEW_REQUIRED')

    def test_fresh_data_home_and_timeout(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            (root / 'project.godot').touch()
            out = root / 'out'
            with patch('run_chaos.subprocess.run') as process:
                import subprocess
                process.side_effect = subprocess.TimeoutExpired('godot', 1)
                report = run(root / 'godot', root, out, 'rebel', 7, 17, 1)
                kwargs = process.call_args.kwargs
                self.assertEqual(kwargs['timeout'], 1)
                self.assertIn(str(out / 'sandbox' / 'godot.log'), process.call_args.args[0])
                self.assertEqual(kwargs['env']['APPDATA'], str(out / 'sandbox'))
                self.assertEqual(kwargs['env']['XDG_DATA_HOME'], str(out / 'sandbox'))
                self.assertEqual(report['classification'], 'ENVIRONMENT_FAILURE')
                self.assertTrue((out / 'report.json').is_file())
                with self.assertRaises(FileExistsError):
                    run(root / 'godot', root, out, 'rebel', 7, 17, 1)
                with self.assertRaises(ValueError):
                    run(root / 'godot', root, root / 'bad', 'rebel', 7, 201, 1)


if __name__ == '__main__':
    unittest.main()
