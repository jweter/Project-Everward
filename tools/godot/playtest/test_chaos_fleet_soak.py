"""Synthetic receipt/launcher regressions; native C++ soak is separate."""
import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

from chaos_fleet_soak import AUDITS, EPOCH_TICKS, inspect
import run_fleet_soak as runner

BUILD = "a"*40
def transcript(epochs=4, fail=None):
    def line(row):
        return "CHAOS_SOAK "+json.dumps(row)
    rows=[line(dict(event="start",schema="everward.chaos-soak/1",epochs=epochs,tick=100,network_kg=52.2,extracted_kg=0.0))]
    for i in range(epochs):
        checks={name: True for name in AUDITS}
        if i==fail:
            checks["worker_identity"]=False
        rows.append(line(dict(event="epoch",index=i,tick=100+(i+1)*EPOCH_TICKS,
                              moved=1,extracted_kg=1.0+i,cache_kg=10.,cache_capacity=45.,
                              energy_j=120.,energy_capacity=120000.,network_kg=52.2,
                              save_bytes=1000,delivered=0 if i%4==3 else 1,
                              backpressure=i==0,sender="left" if (i-i//4)%2==0 else "right",audits=checks)))
        if i==fail:
            break
    rows.append(line(dict(event="end",epochs=len(rows)-1,failures=int(fail is not None))))
    return "\n".join(rows)+"\n"

class ParserTests(unittest.TestCase):
    def test_complete_and_objective_failure(self):
        ok=inspect(0,transcript(),4)
        self.assertEqual(ok["classification"],"PASS")
        self.assertEqual(ok["epochs"],4)
        self.assertEqual(ok["delivered"],3)
        self.assertEqual(ok["moved"],4)
        bad=inspect(1,transcript(fail=1),4)
        self.assertEqual(bad["classification"],"FAIL")
        self.assertEqual(bad["failures"],[{"epoch":1,"id":"worker_identity"}])
    def test_partial_and_wrong_exit_not_green(self):
        for code,log in [(0,transcript().split("CHAOS_SOAK ")[0]),(0,transcript(fail=1)),(1,transcript()),(None,transcript()),(0,transcript().replace('"epochs": 4','"epochs": 3',1))]:
            with self.subTest(code=code):
                self.assertEqual(inspect(code,log,4)["classification"],"INCONCLUSIVE")
    def test_malformed_counts_and_numeric_bounds(self):
        for log in [transcript().replace('"index": 1','"index": 0'),transcript().replace('"moved": 1','"moved": true'),transcript().replace('"cache_kg": 10.0','"cache_kg": 100.0'),transcript().replace('"network_kg": 52.2','"network_kg": 53.2',1),transcript().replace('"save_bytes": 1000','"save_bytes": 5000000'),transcript().replace('"backpressure": true','"backpressure": false'),transcript().replace('"worker_identity": true','"unknown": true'),transcript()+"CHAOS_SOAK "+"["*100000+"]"*100000]:
            self.assertEqual(inspect(0,log,4)["classification"],"INCONCLUSIVE")
    def test_duplicate_keys_and_invented_fixture_capacity(self):
        for log in [transcript().replace('"worker_identity": true','"worker_identity": false, "worker_identity": true'),
                    transcript().replace('"tick": 100','"tick": 999, "tick": 100',1),
                    transcript().replace('"cache_capacity": 45.0','"cache_capacity": 1e300'),
                    transcript().replace('"energy_capacity": 120000.0','"energy_capacity": 1e300')]:
            self.assertEqual(inspect(0,log,4)["classification"],"INCONCLUSIVE")
    def test_first_epoch_mass_drift_not_green(self):
        log=transcript(1).replace('"network_kg": 52.2','"network_kg": 52.2',1)
        lines=log.splitlines()
        lines[1]=lines[1].replace('"network_kg": 52.2','"network_kg": 53.2')
        self.assertEqual(inspect(0,"\n".join(lines),1)["classification"],"INCONCLUSIVE")
    def test_balanced_peer_direction_and_idle_metrics(self):
        report=inspect(0,transcript(8),8)
        self.assertEqual(report["classification"],"PASS")
        self.assertEqual(report["extraction_gain_kg"],8)
        self.assertEqual(report["longest_idle_epochs"],0)
        self.assertEqual(inspect(0,transcript(8).replace('"sender": "right"','"sender": "left"'),8)["classification"],"INCONCLUSIVE")
    def test_no_activity_cannot_pass(self):
        self.assertEqual(inspect(0,transcript().replace('"moved": 1','"moved": 0'),4)["classification"],"INCONCLUSIVE")

class RunnerTests(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root=Path(self.tmp.name)
        self.repo=self.root/"repo";self.repo.mkdir()
        p=self.repo/runner.FIXTURE;p.parent.mkdir(parents=True);p.write_bytes(b"fixture")
        self.binary=self.root/"native";self.binary.write_bytes(b"binary")
        self.out=self.root/"out"
    def run_case(self,**kwargs):
        config=dict(binary=self.binary,repo=self.repo,out=self.out,build_id=BUILD,
                    epochs=4,timeout=5,memory_mib=128)
        config.update(kwargs)
        return runner.run(**config)
    def fake(self,cmd,repo,log,timeout,memory):
        self.assertEqual(cmd,[str(self.binary),"--epochs","4"])
        log.write_text(transcript())
        return 0,""
    def test_manifest_and_digest(self):
        with patch.object(runner,"execute",side_effect=self.fake),patch.object(runner.sys,"platform","linux"):
            r=self.run_case()
        self.assertEqual(r["classification"],"PASS")
        self.assertTrue(r["runtime_unchanged"])
        self.assertEqual(r,json.loads((self.out/"report.json").read_text()))
        self.assertEqual(r["log_sha256"],runner.digest(self.out/"native.log",runner.MAX_LOG))
    def test_refuse_invalid_or_overlap_before_launch(self):
        with patch.object(runner,"execute") as launch,patch.object(runner.sys,"platform","linux"):
            for kw in [dict(epochs=121),dict(epochs=True),dict(timeout=301),dict(memory_mib=127),dict(out=self.repo/"inside"),dict(out=self.root)]:
                with self.assertRaises(ValueError): self.run_case(**kw)
            launch.assert_not_called()
    def test_runtime_changed_after_execution(self):
        def change(*args):
            result=self.fake(*args)
            self.binary.write_bytes(b"modified")
            return result
        with patch.object(runner,"execute",side_effect=change),patch.object(runner.sys,"platform","linux"):
            r=self.run_case()
        self.assertEqual(r["classification"],"INCONCLUSIVE")
    def test_unsupported_hard_limit_platform_refused(self):
        with patch.object(runner.sys,"platform","win32"),patch.object(runner,"execute") as child:
            with self.assertRaises(ValueError): self.run_case()
            child.assert_not_called()
    @unittest.skipUnless(sys.platform=="linux","Linux hard child limits")
    def test_real_child_limits_and_timeout(self):
        for i,(code,timeout) in enumerate([
            ("import resource; assert resource.getrlimit(resource.RLIMIT_AS)==(128*1024**2,)*2; assert resource.getrlimit(resource.RLIMIT_FSIZE)==(2097152,)*2",5),
            ("import time; time.sleep(30)",1),
            ("import os; os.write(1,b'x'*3000000)",5),
            ("x=bytearray(256*1024**2)",5)]):
            log=self.root/f"log-{i}"
            exit_code,reason=runner.execute([sys.executable,"-c",code],self.repo,log,timeout,128)
            if i==0:
                self.assertEqual((exit_code,reason),(0,""))
            else:
                self.assertTrue(reason or exit_code!=0)
            self.assertLessEqual(log.stat().st_size,runner.MAX_LOG)

if __name__=="__main__": unittest.main()
