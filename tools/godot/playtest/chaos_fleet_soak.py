"""Strict ordered receipt contract for the native bounded fleet soak."""
from __future__ import annotations

import json
import math
from chaos_replay import is_int, require

SCHEMA="everward.chaos-soak/1"
EPOCH_TICKS=1800*16667
MAX_EPOCHS=120
MAX_LOG=2*1024*1024
MAX_SAVE=4*1024*1024
AUDITS=frozenset(("advance","worker_identity","worker_bounds","source_bounds",
                  "probe_bounds","cache_bounds","backpressure","network_transaction",
                  "network_mass","save_bounds","activity"))
TOL=1e-7
FIXTURE_CACHE_KG=45.0
FIXTURE_ENERGY_J=120000.0


def real(x):
    return type(x) in (float,int) and math.isfinite(x)


def bounded(x,cap):
    return real(x) and real(cap) and cap>=0 and -TOL<=x<=cap+TOL


def unique_object(pairs):
    result={}
    for key,value in pairs:
        require(key not in result,"duplicate JSON key")
        result[key]=value
    return result


def inspect(code,log,epochs):
    result={"classification":"INCONCLUSIVE","reason":"","epochs":0,"moved":0,
            "delivered":0,"max_save_bytes":0,"extraction_gain_kg":0.0,"longest_idle_epochs":0,
            "failures":[],"observations":[]}
    try:
        require(type(code) is int and code in (0,1) and is_int(epochs,1,MAX_EPOCHS)
                and len(log.encode("utf-8"))<=MAX_LOG,"invalid launch or log size")
        started=ended=False
        tick=network=extracted=first_extracted=None
        idle=0
        for line in log.splitlines():
            if not line.strip():
                continue
            prefix,sep,data=line.partition(" ")
            require(prefix=="CHAOS_SOAK" and sep and not ended,"unexpected or trailing native output")
            row=json.loads(data,object_pairs_hook=unique_object)
            require(isinstance(row,dict),"invalid event")
            event=row.get("event")
            if event=="start":
                require(not started and set(row)=={"event","schema","epochs","tick","network_kg","extracted_kg"} and row["schema"]==SCHEMA
                        and type(row["epochs"]) is int and row["epochs"]==epochs and is_int(row["tick"]) and real(row["network_kg"]) and row["network_kg"]>=0
                        and real(row["extracted_kg"]) and row["extracted_kg"]>=0,"invalid start")
                started=True
                tick=row["tick"]
                network=row["network_kg"];extracted=first_extracted=row["extracted_kg"]
            elif event=="epoch":
                index=result["epochs"]
                require(started and not result["failures"] and index<epochs and
                        set(row)=={"event","index","tick","moved","extracted_kg","cache_kg","cache_capacity",
                                   "energy_j","energy_capacity","network_kg","save_bytes","delivered","backpressure","sender","audits"}
                        and is_int(row["index"]) and row["index"]==index and is_int(row["tick"])
                        and is_int(row["moved"],0,3) and is_int(row["save_bytes"])
                        and is_int(row["delivered"],0,1) and type(row["backpressure"]) is bool
                        and row["sender"]==("left" if (index-index//4)%2==0 else "right"),"invalid epoch")
                audits=row["audits"]
                require(isinstance(audits,dict) and set(audits)==AUDITS and all(type(v) is bool for v in audits.values()),"invalid audit set")
                checks={
                    "advance": row["tick"]==tick+(index+1)*EPOCH_TICKS,
                    "source_bounds":real(row["extracted_kg"]) and row["extracted_kg"]>=-TOL and
                                    (extracted is None or row["extracted_kg"]>=extracted-TOL),
                    "cache_bounds":bounded(row["cache_kg"],row["cache_capacity"]) and row["cache_capacity"]==FIXTURE_CACHE_KG,
                    "probe_bounds":bounded(row["energy_j"],row["energy_capacity"]) and row["energy_capacity"]==FIXTURE_ENERGY_J,
                    "network_mass":real(row["network_kg"]) and row["network_kg"]>=-TOL and
                                   (network is None or abs(row["network_kg"]-network)<=TOL),
                    "network_transaction":row["delivered"]==(0 if index%4==3 else 1),
                    "backpressure":row["backpressure"]==(index==0),
                    "save_bounds":1<=row["save_bytes"]<=MAX_SAVE,
                    "activity":index+1<epochs or result["moved"]+row["moved"]>0,
                }
                require(all(not audits[name] or ok for name,ok in checks.items()),"numeric observation contradicts audit")
                for field in ("extracted_kg","cache_kg","cache_capacity","energy_j","energy_capacity","network_kg"):
                    require(row[field] is None or real(row[field]),"invalid numeric value")
                extracted=row["extracted_kg"]
                if real(extracted): result["extraction_gain_kg"]=extracted-first_extracted
                idle=idle+1 if row["moved"]==0 else 0
                result["longest_idle_epochs"]=max(result["longest_idle_epochs"],idle)
                if network is None: network=row["network_kg"]
                result["epochs"]+=1
                result["moved"]+=row["moved"]
                result["delivered"]+=row["delivered"]
                result["max_save_bytes"]=max(result["max_save_bytes"],row["save_bytes"])
                result["failures"].extend({"epoch":index,"id":name} for name in sorted(AUDITS) if not audits[name])
                result["observations"].append(row)
            elif event=="end":
                require(started and result["epochs"]>0 and set(row)=={"event","epochs","failures"}
                        and is_int(row["epochs"]) and row["epochs"]==result["epochs"]
                        and is_int(row["failures"]) and row["failures"]==len(result["failures"]),"invalid end")
                ended=True
            else:
                raise ValueError("unknown event")
        require(ended,"missing final receipt")
        if code==0:
            require(result["epochs"]==epochs and not result["failures"] and result["moved"]>0,"incomplete or inactive successful soak")
            result["classification"]="PASS"
        else:
            require(bool(result["failures"]),"failure without objective audit")
            result["classification"]="FAIL"
    except (ValueError,TypeError,KeyError,OverflowError,RecursionError) as exc:
        result["reason"]=str(exc)
    return result
