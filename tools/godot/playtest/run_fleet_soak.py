#!/usr/bin/env python3
"""Opt-in Linux native soak with hard process address-space/file limits."""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys
from chaos_fleet_soak import MAX_EPOCHS,MAX_LOG,MAX_SAVE,SCHEMA,inspect
from chaos_replay import is_int,require
from replay_chaos import dump

FIXTURE="tools/godot/world-spike/earned_eye/team_save.json"
MAX_TIMEOUT=300
MAX_MEMORY_MIB=1024


def digest(path,limit):
    h=hashlib.sha256()
    size=0
    with path.open("rb") as f:
        while block:=f.read(1024*1024):
            size+=len(block)
            require(size<=limit,"file exceeds evidence limit")
            h.update(block)
    return h.hexdigest()


def identity(binary,repo,build_id):
    require(isinstance(build_id,str) and re.fullmatch(r"[0-9a-f]{40}",build_id),"full commit build id required")
    return {"build_id":build_id,"binary_sha256":digest(binary,256*1024*1024),
            "fixture_sha256":digest(repo/FIXTURE,MAX_SAVE)}


def execute(cmd,repo,log,timeout,memory_mib):
    # Linux only. No threads or foreign child processes; preexec applies
    # both hard and soft limits before the trusted native binary executes.
    import resource
    def limits():
        cap=memory_mib*1024**2
        resource.setrlimit(resource.RLIMIT_AS,(cap,cap))
        resource.setrlimit(resource.RLIMIT_FSIZE,(MAX_LOG,MAX_LOG))
        resource.setrlimit(resource.RLIMIT_CORE,(0,0))
    with log.open("xb") as f:
        try:
            code=subprocess.run(cmd,cwd=repo,stdin=subprocess.DEVNULL,stdout=f,stderr=subprocess.STDOUT,
                                preexec_fn=limits,timeout=timeout,check=False).returncode
            if log.stat().st_size>=MAX_LOG:
                return code,"log_limit"
            return code,"" if code in (0,1) else "native_exit_or_resource_limit"
        except subprocess.TimeoutExpired:
            return None,"wall_clock_timeout"
        except (OSError,subprocess.SubprocessError) as exc:
            return None,"launch_or_limit_failure: "+str(exc)


def run(binary,repo,out,build_id,epochs=60,timeout=180,memory_mib=512):
    require(sys.platform=="linux","Linux hard process limits required for execution")
    require(is_int(epochs,1,MAX_EPOCHS) and is_int(timeout,1,MAX_TIMEOUT)
            and is_int(memory_mib,128,MAX_MEMORY_MIB),"invalid soak budget")
    binary,repo,out=binary.resolve(),repo.resolve(),out.resolve()
    require(binary.is_file() and (repo/FIXTURE).is_file(),"binary and bundled fixture required")
    require(not out.exists() and not out.is_relative_to(repo) and not repo.is_relative_to(out)
            and not binary.is_relative_to(out),"new disjoint output required")
    runtime=identity(binary,repo,build_id)
    out.mkdir(parents=True,exist_ok=False)
    log=out/"native.log"
    code,reason=execute([str(binary),"--epochs",str(epochs)],repo,log,timeout,memory_mib)
    try:
        unchanged=runtime==identity(binary,repo,build_id)
    except (ValueError,OSError):
        unchanged=False
    raw=None
    try:
        with log.open("rb") as f:
            raw=f.read(MAX_LOG+1)
        require(len(raw)<=MAX_LOG,"log limit")
        evidence=inspect(code,raw.decode("utf-8",errors="strict"),epochs)
    except (ValueError,OSError,RecursionError) as exc:
        evidence={"classification":"INCONCLUSIVE","reason":str(exc)}
    status=evidence["classification"]
    if reason or not unchanged:
        status="INCONCLUSIVE"
    report={"schema":SCHEMA,"runtime":runtime,"runtime_unchanged":unchanged,
            "budget":{"epochs":epochs,"timeout_seconds":timeout,"address_space_mib":memory_mib,
                      "log_bytes":MAX_LOG,"checkpoint_bytes":MAX_SAVE},
            "exit_code":code,"log_sha256":hashlib.sha256(raw).hexdigest() if raw is not None and len(raw)<=MAX_LOG else None,
            "classification":status,"reason":reason or ("runtime_changed" if not unchanged else evidence.get("reason","")),
            "trace":evidence,"visual":"NOT_RUN","release_gate":"UNCHANGED"}
    dump(out/"report.json",report)
    return report


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--binary",type=Path,required=True);p.add_argument("--repo",type=Path,required=True)
    p.add_argument("--out",type=Path,required=True);p.add_argument("--build-id",required=True)
    p.add_argument("--epochs",type=int,default=60);p.add_argument("--timeout",type=int,default=180)
    p.add_argument("--memory-mib",type=int,default=512)
    try: report=run(**vars(p.parse_args()))
    except (ValueError,OSError) as exc: p.error(str(exc))
    print("CHAOS_FLEET_SOAK",report["classification"],"epochs",report["trace"].get("epochs",0))
    return 0 if report["classification"]=="PASS" else 1

if __name__=="__main__": raise SystemExit(main())
