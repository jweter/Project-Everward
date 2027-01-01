"""Synthetic fixtures test the receipt contract; not evidence of real rendering."""
import hashlib
import json
import os
import sys
import time
import struct
import tempfile
import unittest
import zlib
from pathlib import Path
from unittest.mock import patch

import chaos_rendered as render
import run_rendered_chaos as launcher


def chunk(kind, data):
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind+data) & 0xffffffff)


def png(width=960, height=540, salt=0, flat=False):
    # Real unfiltered RGB PNG; varying pixels and capture-specific color.
    row = bytes(v for x in range(width) for v in (
        (x+salt)%251 if not flat else 30, (x*3)%251 if not flat else 30,
        (x*7)%251 if not flat else 30))
    raw = (b"\0" + row) * height
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width,height,8,2,0,0,0)) + chunk(b"IDAT",zlib.compress(raw)) + chunk(b"IEND",b"")


class RenderedEvidenceTests(unittest.TestCase):
    def setUp(self):
        tmp=tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root=Path(tmp.name)
        self.frames=self.root/"frames"
        self.frames.mkdir()
        self.rows=[dict(event="start",schema=render.SCHEMA,display="Windows",method="gl_compatibility",
                        adapter="Intel Iris Xe",vendor="Intel",api="OpenGL",preset="low",width=960,height=540)]
        for i,name in enumerate(render.CAPTURES):
            (self.frames/(name+".png")).write_bytes(png(salt=i))
            self.rows.append(dict(event="frame",id=name,width=960,height=540,capture_wait_ms=16.0,
                                  sha256=hashlib.sha256((self.frames/(name+".png")).read_bytes()).hexdigest()))
        for name in render.CHECKS:
            self.rows.append(dict(event="check",id=name,ok=True))
        self.rows.append(dict(event="geometry",mesh_count=5,poses=30,clear=22,held=24,held_clear=16,max_joint_error_m=0.001))
        self.rows.append(dict(event="end",frames=len(render.CAPTURES),checks=len(render.CHECKS),failures=0))

    def update_frame(self,name,data):
        (self.frames/(name+".png")).write_bytes(data)
        next(row for row in self.rows if row.get("id")==name)["sha256"]=hashlib.sha256(data).hexdigest()

    def inspect(self, code=0):
        return render.inspect(code,"\n".join(render.PREFIX+json.dumps(r) for r in self.rows),
                              self.frames,"low",(960,540))

    def test_complete_receipts(self):
        r=self.inspect()
        self.assertEqual(r["classification"],"PASS")
        self.assertEqual(len(r["frames"]),5)
        self.assertEqual(r["renderer_category"],"HARDWARE_REPORTED")
        self.assertEqual(r["subjective_acceptance"],"NOT_RUN")
        self.assertEqual(r["release_gate"],"UNCHANGED")

    def test_failed_objective_stays_red(self):
        self.rows[-4]["ok"]=False
        self.rows[-1]["failures"]=1
        r=self.inspect(1)
        self.assertEqual(r["classification"],"FAIL")
        self.assertEqual(len(r["failed_checks"]),1)

    def test_zero_exit_cannot_hide_failed_objective(self):
        self.rows[-4]["ok"]=False
        self.rows[-1]["failures"]=1
        self.assertEqual(self.inspect()["classification"],"ENVIRONMENT_FAILURE")

    def test_missing_or_duplicate_receipts(self):
        original=self.rows[:]
        for rows in (original[:-1], original[:2]+original[3:], original[:2]+original[1:],
                     original[:1]+original[2:3]+original[1:2]+original[3:]):
            self.rows=rows
            self.assertEqual(self.inspect()["classification"],"ENVIRONMENT_FAILURE")

    def test_blank_frame_is_objective_failure(self):
        self.update_frame(render.CAPTURES[1],png(flat=True))
        self.assertEqual(self.inspect()["classification"],"FAIL")
        self.assertIn("frame_nonblank:"+render.CAPTURES[1],self.inspect()["failed_checks"])

    def test_duplicate_frame_bytes_are_not_a_distinct_capture(self):
        a,b=render.CAPTURES[:2]
        self.update_frame(b,(self.frames/(a+".png")).read_bytes())
        self.assertEqual(self.inspect()["classification"],"FAIL")

    def test_missing_corrupt_wrong_size_and_bad_crc(self):
        f=self.frames/(render.CAPTURES[0]+".png")
        valid=f.read_bytes()
        for raw in (b"not a png", valid[:-1], png(800,540), valid[:-5]+bytes([valid[-5]^1])+valid[-4:]):
            self.update_frame(render.CAPTURES[0],raw)
            self.assertEqual(self.inspect()["classification"],"ENVIRONMENT_FAILURE")
        f.unlink()
        self.assertEqual(self.inspect()["classification"],"ENVIRONMENT_FAILURE")

    def test_geometry_counters_recomputed(self):
        self.rows[-2]["clear"]=21
        self.assertEqual(self.inspect()["classification"],"ENVIRONMENT_FAILURE")
        # A failed geometric assertion plus consistent numbers is admitted red.
        self.rows[-3]["ok"]=False
        self.rows[-1]["failures"]=1
        self.assertEqual(self.inspect(1)["classification"],"FAIL")

    def test_headless_and_software_distinguished(self):
        self.rows[0]["display"]="headless"
        self.assertEqual(self.inspect()["classification"],"ENVIRONMENT_FAILURE")
        self.rows[0]["display"]="X11"
        self.rows[0]["adapter"]="llvmpipe (LLVM 19)"
        self.assertEqual(self.inspect()["classification"],"REVIEW_REQUIRED")
        self.assertEqual(self.inspect()["renderer_category"],"SOFTWARE_REPORTED")
        for adapter in ("unknown","other","Microsoft Basic Display","GDI Generic"):
            self.rows[0]["adapter"]=adapter
            self.assertEqual(self.inspect()["classification"],"REVIEW_REQUIRED")

    def test_engine_error_dominates_complete_receipt(self):
        log="\n".join(render.PREFIX+json.dumps(r) for r in self.rows)+"\nERROR: Vulkan device lost"
        self.assertEqual(render.inspect(0,log,self.frames,"low",(960,540))["classification"],"ENVIRONMENT_FAILURE")

    def test_swapped_png_and_empty_mesh_are_not_valid_evidence(self):
        a,b=render.CAPTURES[:2]
        ap,bp=self.frames/(a+".png"),self.frames/(b+".png")
        aa,bb=ap.read_bytes(),bp.read_bytes()
        ap.write_bytes(bb); bp.write_bytes(aa)
        self.assertEqual(self.inspect()["classification"],"ENVIRONMENT_FAILURE")
        ap.write_bytes(aa); bp.write_bytes(bb)
        self.rows[-2]["mesh_count"]=0
        self.assertEqual(self.inspect()["classification"],"ENVIRONMENT_FAILURE")

    def test_impossible_geometry_overlap(self):
        self.rows[-2].update(poses=30,clear=29,held=29,held_clear=16)
        self.assertEqual(self.inspect()["classification"],"ENVIRONMENT_FAILURE")

    def test_nan_and_forged_frame_time(self):
        self.rows[1]["capture_wait_ms"]=float("nan")
        self.assertEqual(self.inspect()["classification"],"ENVIRONMENT_FAILURE")

    def test_extra_or_symlink_frame_refused(self):
        f=self.frames/"extra.png"
        f.write_bytes(png())
        self.assertEqual(self.inspect()["classification"],"ENVIRONMENT_FAILURE")
        f.unlink()
        p=self.frames/(render.CAPTURES[0]+".png")
        target=self.root/"other.png"
        p.rename(target)
        try:
            p.symlink_to(target)
        except OSError:
            self.skipTest("symlinks unavailable")
        self.assertEqual(self.inspect()["classification"],"ENVIRONMENT_FAILURE")


class LauncherTests(unittest.TestCase):
    def setUp(self):
        tmp=tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root=Path(tmp.name)
        self.project=self.root/"project"
        self.project.mkdir()
        (self.project/"project.godot").write_text("test")
        self.godot=self.root/"godot"
        self.godot.write_bytes(b"fixture executable")
        self.out=self.root/"run"

    def run_fixture(self, **overrides):
        config=dict(godot=self.godot,project=self.project,out=self.out,build_id="a"*40,
                    preset="low",resolution=(960,540),timeout=30,execute=True,admission_ref="worker:admitted-1")
        config.update(overrides)
        return launcher.run(**config)

    def test_no_confirmed_admission_no_process_or_destination(self):
        with patch.object(launcher,"execute_bounded") as execute:
            for kwargs in (dict(execute=False),dict(admission_ref=""),dict(timeout=181),dict(admission_ref="\ninvalid")):
                with self.assertRaises(ValueError):
                    self.run_fixture(**kwargs)
            execute.assert_not_called()
        self.assertFalse(self.out.exists())

    def test_inside_project_or_existing_output_refused(self):
        with self.assertRaises(ValueError):
            self.run_fixture(out=self.project/"run")
        self.out.mkdir()
        with self.assertRaises(ValueError):
            self.run_fixture()

    def test_fresh_environment_and_fixed_render_command(self):
        with patch.object(launcher,"execute_bounded",return_value=(None,"timeout")) as execute:
            report=self.run_fixture()
            cmd,env,log,timeout=execute.call_args.args
            self.assertNotIn("--headless",cmd)
            self.assertIn("--windowed",cmd)
            self.assertEqual(cmd[cmd.index("--log-file")+1],str(self.out/"sandbox/godot.log"))
            self.assertIn("--resolution",cmd)
            self.assertIn("--graphics=low",cmd)
            sandbox=self.out/"sandbox"
            self.assertEqual(env["XDG_DATA_HOME"],str(sandbox))
            self.assertEqual(env["APPDATA"],str(sandbox))
            self.assertTrue((sandbox/".everward-chaos-rendered").is_file())
            self.assertEqual(report["classification"],"ENVIRONMENT_FAILURE")
            self.assertEqual(report["visual"],"NOT_VERIFIED")

    def test_actual_bounded_child_log_overflow_and_timeout(self):
        with patch.object(launcher,"MAX_LOG",1024):
            log=self.root/"overflow.log"
            code,reason=launcher.execute_bounded([sys.executable,"-c","print('x'*3000)"],os.environ.copy(),log,5)
            self.assertIsNone(code)
            self.assertEqual(reason,"log_limit_or_read_error")
            self.assertLessEqual(log.stat().st_size,1024)
        log=self.root/"timeout.log"
        before=time.monotonic()
        code,reason=launcher.execute_bounded([sys.executable,"-c","import time;time.sleep(10)"],os.environ.copy(),log,1)
        self.assertEqual((code,reason),(None,"timeout"))
        self.assertLess(time.monotonic()-before,5)

    def test_secondary_godot_log_budget(self):
        logfile=self.root/"godot.log"
        with patch.object(launcher,"MAX_LOG",1024):
            code,reason=launcher.execute_bounded(
                [sys.executable,"-c","import pathlib,sys,time;pathlib.Path(sys.argv[2]).write_bytes(b'x'*2048);time.sleep(10)",
                 "--log-file",str(logfile)],os.environ.copy(),self.root/"bounded.log",5)
        self.assertEqual((code,reason),(None,"engine_log_limit"))

    def test_changed_runtime_cannot_pass(self):
        def fake(cmd,env,log,timeout):
            (self.project/"project.godot").write_text("modified")
            return 0,""
        with patch.object(launcher,"execute_bounded",side_effect=fake), patch.object(
                launcher,"inspect",return_value={"classification":"PASS"}):
            result=self.run_fixture()
        self.assertEqual(result["classification"],"ENVIRONMENT_FAILURE")
        self.assertFalse(result["runtime_unchanged"])


if __name__=="__main__":
    unittest.main()
