#!/usr/bin/env python3
"""Prepare a bounded, read-only CHAOS handoff for the existing coordination channel."""
import argparse
import json
from pathlib import Path

from dashboard_chaos import collect

SCHEMA = "everward.chaos-operational/1"


def operational(build, normal, novice, rebel, replay):
    # Use the owning dashboard's strict raw-log verification, not receipt claims.
    model = collect(build, runs=[normal, novice], openings=[(rebel, replay)])
    triage = model["triage"]
    rows = triage["runs"]
    profiles = {}
    for index, name in enumerate(("normal", "novice", "rebel"), 1):
        group = [r for r in rows if r["input"] == index]
        expected = ("guided-workshop", "guided-road", "guided-resume") if name == "novice" else (name,)
        matching = [r for r in group if r["family"] in expected and "evidence" in r]
        status = "REVIEW_REQUIRED"
        if len(matching) == 1:
            run = matching[0]
            if name != "novice" or run.get("evidence", {}).get("novice_mode") is True:
                if run["status"] == "FAIL":
                    status = "FAIL"
                elif run["status"] == "PASS":
                    allowed = {"PASS", "EXACT_BASELINE_REPRODUCED"}
                    if all(r["status"] in allowed for r in group):
                        if name != "rebel" or any(
                            r["family"] == "opening-replay" and
                            r["status"] == "EXACT_BASELINE_REPRODUCED" for r in group
                        ):
                            status = "PASS"
        profiles[name] = status
    defects = triage["defect_proposals"]
    friction = triage["friction_candidates"]
    if "FAIL" in profiles.values() or defects:
        disposition = "DEFECT_REVIEW"
    elif any(s != "PASS" for s in profiles.values()) or model["truncated"]:
        disposition = "EVIDENCE_REVIEW"
    elif friction:
        disposition = "FRICTION_REVIEW"
    else:
        disposition = "VERIFIED_EVIDENCE"
    findings = [{"fingerprint": r["fingerprint"], "code": r["code"],
                 "disposition": r["disposition"]} for r in defects + friction]
    return dict(schema=SCHEMA, reported_build_id=build, profiles=profiles,
                disposition=disposition, findings=findings,
                publication="PROPOSAL_ONLY", release_gate="UNCHANGED",
                admission="NOT_REQUESTED")


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--build-id", required=True)
    for name in ("normal", "novice", "rebel", "replay"):
        p.add_argument("--" + name, type=Path, required=True)
    args = p.parse_args()
    try:
        result = operational(args.build_id, args.normal, args.novice, args.rebel, args.replay)
    except (ValueError, OSError, KeyError, TypeError):
        p.error("operational evidence refused")
    print(json.dumps(result, sort_keys=True, allow_nan=False))
    return 0 if result["disposition"] == "VERIFIED_EVIDENCE" else 1


if __name__ == "__main__":
    raise SystemExit(main())
