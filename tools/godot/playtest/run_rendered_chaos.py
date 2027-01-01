#!/usr/bin/env python3
"""Explicit opt-in rendered probe; only an already admitted idle worker may execute."""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import re
import subprocess
import threading
import time

from chaos_rendered import SCHEMA, MAX_LOG, PRESETS, RESOLUTIONS, inspect
from chaos_replay import runtime_identity

MAX_TIMEOUT = 180
ADMISSION_REF = re.compile(r"[A-Za-z0-9_.:/-]{1,160}")


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def execute_bounded(cmd, env, log, timeout):
    """Stop only our own child on timeout or log overflow."""
    reason = ""
    # Godot requires a regular log file (device sinks fail rotation). Watch its
    # duplicate engine log as well as the strictly capped stdout transcript.
    engine_log = Path(cmd[cmd.index("--log-file")+1]) if "--log-file" in cmd else None
    def engine_log_exceeded():
        if engine_log is None:
            return False
        try:
            return engine_log.stat().st_size > MAX_LOG
        except FileNotFoundError:
            return False
        except OSError:
            return True
    limit = threading.Event()
    stop = threading.Event()
    write_lock = threading.Lock()
    with log.open("xb") as stream:
        try:
            process = subprocess.Popen(cmd, env=env, stdin=subprocess.DEVNULL,
                                       stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        except OSError:
            return None, "launch_failed"

        def kill_child():
            if process.poll() is None:
                try:
                    process.kill()
                except OSError:
                    pass

        def drain():
            remaining = MAX_LOG
            try:
                while not stop.is_set():
                    block = process.stdout.read1(65536)
                    if not block:
                        break
                    with write_lock:
                        if stop.is_set():
                            break
                        stream.write(block[:remaining])
                    remaining -= min(remaining, len(block))
                    if remaining == 0:
                        limit.set()
                        kill_child()
                        break
            except (OSError, ValueError):
                limit.set()
                kill_child()
            finally:
                process.stdout.close()

        reader = threading.Thread(target=drain, daemon=True)
        reader.start()
        deadline = time.monotonic() + timeout
        code = None
        try:
            while True:
                if engine_log_exceeded():
                    reason = "engine_log_limit"
                    break
                if (code := process.poll()) is not None:
                    break
                remaining = deadline - time.monotonic()
                if remaining <= 0:
                    reason = "timeout"
                    break
                try:
                    code = process.wait(timeout=min(remaining,0.1))
                    break
                except subprocess.TimeoutExpired:
                    continue
            if reason:
                kill_child()
                try:
                    code = process.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    code = None
            if engine_log_exceeded():
                reason = "engine_log_limit"
        finally:
            reader.join(timeout=2)
            if reader.is_alive():
                # A descendant may retain the pipe. Never close its buffered
                # reader from this thread; stop future writes under the lock.
                limit.set()
                with write_lock:
                    stop.set()
        if reason or limit.is_set():
            return None, reason or "log_limit_or_read_error"
        return code, ""


def run(godot: Path, project: Path, out: Path, build_id: str, preset: str,
        resolution: tuple, timeout: int, execute: bool, admission_ref: str):
    # An external grant must already exist; this reference is not a new
    # admission system or proof of an idle machine. No default execution.
    require(execute is True and isinstance(admission_ref,str) and ADMISSION_REF.fullmatch(admission_ref),
            "explicit execution and external worker admission reference required")
    require(type(timeout) is int and 1 <= timeout <= MAX_TIMEOUT and preset in PRESETS
            and resolution in RESOLUTIONS, "invalid bounded run configuration")
    godot,project,out = godot.resolve(),project.resolve(),out.resolve()
    require(not out.exists() and not out.is_relative_to(project) and not project.is_relative_to(out),
            "new output must be disjoint from prepared project")
    runtime = runtime_identity(godot,project,build_id)
    out.mkdir(parents=True,exist_ok=False)
    sandbox = out/"sandbox"
    sandbox.mkdir()
    frames = sandbox/"frames"
    frames.mkdir()
    (sandbox/".everward-chaos-rendered").write_bytes((SCHEMA+"\n").encode())
    env = os.environ.copy()
    for key in ("XDG_DATA_HOME","XDG_CONFIG_HOME","XDG_CACHE_HOME","APPDATA","LOCALAPPDATA"):
        env[key] = str(sandbox)
    width,height = resolution
    cmd = [str(godot),"--path",str(project),"--windowed","--resolution",f"{width}x{height}",
           "--log-file",str(sandbox/"godot.log"),"--script","res://earned_eye/chaos_rendered_probe.gd","--",
           f"--graphics={preset}",f"--sandbox={sandbox.as_posix()}",f"--capture-size={width}x{height}"]
    log = out/"engine.log"
    code,reason = execute_bounded(cmd,env,log,timeout)
    try:
        unchanged = runtime == runtime_identity(godot,project,build_id)
    except (OSError, ValueError):
        unchanged = False
    report = inspect(code,log.read_text(encoding="utf-8",errors="replace") if log.exists() else "",frames,preset,resolution)
    if reason or not unchanged:
        report.update(classification="ENVIRONMENT_FAILURE",reason=reason or "runtime_changed")
    report.update(schema=SCHEMA,profile="rendered-opening",reported_build_id=build_id,runtime=runtime,
                  runtime_unchanged=unchanged,preset=preset,resolution=list(resolution),timeout_seconds=timeout,
                  exit_code=code,admission_reference=admission_ref,
                  admission="EXTERNAL_REFERENCE_NOT_VERIFIED",visual="OBJECTIVE_RENDERED_RECEIPT" if
                  report["classification"]=="PASS" else "NOT_VERIFIED",
                  subjective_acceptance="NOT_RUN",release_gate="UNCHANGED")
    with (out/"report.json").open("x",encoding="utf-8") as stream:
        json.dump(report,stream,indent=2,allow_nan=False)
        stream.write("\n")
    return report


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--godot",type=Path,required=True)
    p.add_argument("--project",type=Path,required=True)
    p.add_argument("--out",type=Path,required=True)
    p.add_argument("--build-id",required=True)
    p.add_argument("--preset",choices=PRESETS,default="low")
    p.add_argument("--resolution",choices=("960x540","1280x720"),default="960x540")
    p.add_argument("--timeout",type=int,default=MAX_TIMEOUT)
    p.add_argument("--execute-rendered",dest="execute",action="store_true")
    p.add_argument("--admission-ref",default="",help="existing idle-machine admission reference, not a grant")
    args=vars(p.parse_args())
    args["resolution"]=tuple(map(int,args["resolution"].split("x")))
    try:
        report=run(**args)
    except (ValueError,OSError) as exc:
        p.error(f"rendered run refused ({type(exc).__name__}): {exc}")
    print("CHAOS_RENDERED_RESULT",report["classification"])
    return 0 if report["classification"]=="PASS" else 1


if __name__=="__main__":
    raise SystemExit(main())
