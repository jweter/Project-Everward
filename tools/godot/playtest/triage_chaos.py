#!/usr/bin/env python3
"""Produce offline, deduplicated GitHub bug *proposals* from CHAOS receipts.

No subprocess, network, issue writes, save reads, or game execution. Raw logs
are reparsed through the owning CHAOS contract; report strings and commands
are never copied into the public-facing proposal. This is not attestation.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import re

from chaos_adversarial import PROFILE as ADVERSARIAL, inspect_adversarial
from chaos_conservation import (CASES, SCHEMA as NATIVE, canonical_plan,
                                exact_match, inspect_conservation)
from chaos_guided import PROFILES, inspect_guided
from chaos_novice import inspect_novice
from chaos_persistence_ui import PROFILE as SAVE_UI, inspect_persistence_ui
from chaos_replay import SCHEMA as OPENING, inspect_trace, observations_match, encode_plan
from run_conservation import FIXTURES

SCHEMA = "everward.chaos-defect-proposals/1"
REPO = "jweter/Project-Everward"
MAX_FILE = 16 * 1024 * 1024
MAX_TOTAL = 128 * 1024 * 1024
MAX_INPUTS = 40
MAX_ISSUES = 3000
MAX_PROPOSALS = 250
MARKER = re.compile(r"^<!-- everward-chaos-fingerprint: ([0-9a-f]{64}) -->$", re.M)
HEX40 = re.compile(r"[0-9a-f]{40}")
HEX64 = re.compile(r"[0-9a-f]{64}")
SAFE_ID = re.compile(r"[A-Za-z0-9_-]{1,100}")
NOVICE_OBJECTIVE = {"NEXT_MISSING", "NEXT_AMBIGUOUS", "NEXT_DISPLAY_MISMATCH",
                    "NEXT_BUTTON_MISSING", "NEXT_BUTTON_DISABLED", "BLOCKER_UNEXPLAINED",
                    "TARGET_NOT_VISIBLE"}
NOVICE_CANDIDATE = {"ACQUISITION_HINT_UNCLEAR", "ACTION_NOT_FOUND", "TARGET_DISABLED",
                    "REPEATED_WITHOUT_PROGRESS", "ALTERNATING_WITHOUT_PROGRESS"}
EXPECTED = {
    "energy_bounds": "Stored energy remains within authoritative bounds.",
    "storage_bounds": "Stored material remains within authoritative capacity.",
    "checkpoint_tick": "Restored checkpoint returns to its captured native tick.",
    "opening_specimen": "The opening route acquires a specimen.",
    "checkpoint_roundtrip": "The normal opening checkpoint round trip succeeds.",
    "NEXT_MISSING": "A named visible NEXT action is available.",
    "NEXT_AMBIGUOUS": "Exactly one visible NEXT action is presented.",
    "NEXT_DISPLAY_MISMATCH": "Actual presented NEXT agrees with authored guidance.",
    "NEXT_BUTTON_MISSING": "The guide button is named and visible.",
    "NEXT_BUTTON_DISABLED": "The NEXT control can be used.",
    "BLOCKER_UNEXPLAINED": "An unavailable NEXT control explains the blocker.",
    "TARGET_NOT_VISIBLE": "The required target is visible in the opened panel.",
}


def require(ok, message):
    if not ok:
        raise ValueError(message)


def digest(raw):
    return hashlib.sha256(raw).hexdigest()


def ishash(value, pattern=HEX64):
    return isinstance(value, str) and pattern.fullmatch(value) is not None


def stable(family, *parts):
    return digest(json.dumps([SCHEMA, family, *parts], ensure_ascii=False,
                             separators=(",", ":")).encode())


def unique_object(pairs):
    result = {}
    for key, value in pairs:
        require(key not in result, "duplicate JSON key")
        result[key] = value
    return result


def invalid_constant(_value):
    raise ValueError("non-finite JSON constant")


def decode(raw):
    return json.loads(raw, object_pairs_hook=unique_object, parse_constant=invalid_constant)


class Evidence:
    """Read only explicit run artifacts, with bounded bytes and no symlink traversal."""
    def __init__(self):
        self.total = 0

    def read(self, root, *parts):
        path = Path(root)
        require(path.is_dir() and not any(parent.is_symlink() for parent in (path, *path.parents)),
                "evidence directory unavailable or symlinked")
        for part in parts:
            require(part not in ("", ".", "..") and Path(part).name == part, "invalid evidence member")
            path = path / part
            require(not path.is_symlink(), "symlink evidence refused")
        require(path.is_file() and path.stat().st_size <= MAX_FILE, "missing or oversize evidence file")
        require(self.total < MAX_TOTAL, "evidence byte budget exhausted")
        with path.open("rb") as stream:
            raw = stream.read(min(MAX_FILE, MAX_TOTAL - self.total) + 1)
        self.total += len(raw)
        require(len(raw) <= MAX_FILE and self.total <= MAX_TOTAL, "evidence byte budget exceeded")
        return raw

    def json(self, root, *parts):
        raw = self.read(root, *parts)
        return decode(raw), digest(raw)


def identity_ok(identity, build, native):
    if not isinstance(identity, dict) or identity.get("build_id") != build:
        return False
    if native:
        fixtures = identity.get("fixtures")
        return (set(identity) == {"build_id", "binary_sha256", "fixtures"}
                and ishash(identity["binary_sha256"]) and isinstance(fixtures, dict)
                and set(fixtures) == set(FIXTURES) and all(ishash(v) for v in fixtures.values()))
    return (set(identity) == {"build_id", "godot_sha256", "project_sha256", "file_count"}
            and ishash(identity["godot_sha256"]) and ishash(identity["project_sha256"])
            and type(identity["file_count"]) is int and 1 <= identity["file_count"] <= 10000)


def compare_report(report, derived):
    # The launcher reason can contain a machine path on an OSError or timeout;
    # it is intentionally neither compared nor exported for infrastructure runs.
    require(report.get("classification") == derived["classification"], "classification mismatch")
    require(all(report.get(k) == v for k, v in derived.items() if k != "reason"),
            "report differs from independently parsed receipts")


def receipt(profile, log_sha, report_sha, **context):
    return {"profile": profile, "log_sha256": log_sha, "report_sha256": report_sha, **context}


def observation(family, code, scope, origin, repro, evidence, *, objective=True, actual=None):
    require(all(isinstance(v, str) and SAFE_ID.fullmatch(v) for v in [family, code, *scope]),
            "unstable proposal identity")
    key = stable(family, code, *scope)
    return {"fingerprint": key, "family": family, "code": code, "scope": scope,
            "objective": objective, "oracle_fingerprint": origin, "reproduction": repro,
            "evidence": evidence, "actual": actual}


class Collector:
    def __init__(self, build):
        require(ishash(build, HEX40), "full lowercase commit ID required")
        self.build = build
        self.reader = Evidence()
        self.items = []
        self.runs = []
        self.current = 0

    def status(self, family, status, **details):
        # Diagnostics never include raw exception/engine strings or file paths.
        self.runs.append({"input": self.current, "family": family, "status": status, **details})

    def add(self, item):
        require(len(self.items) < 2000, "observation count budget exceeded")
        self.items.append(item)

    def godot(self, root, *, replay_context=None):
        report, report_sha = self.reader.json(root, "report.json")
        raw = self.reader.read(root, "engine.log")
        log = raw.decode("utf-8", errors="replace")
        require(isinstance(report, dict) and report.get("schema") == "everward.chaos/1"
                and report.get("reported_build_id") == self.build, "wrong launcher schema/build")
        profile, code = report["profile"], report["exit_code"]
        require(code is None or type(code) is int, "invalid process receipt")
        require(isinstance(profile, str) and profile in ("normal", "rebel", "replay", *PROFILES, ADVERSARIAL, SAVE_UI),
                "unsupported run profile")
        base = receipt(profile, digest(raw), report_sha)
        if profile in ("normal", "rebel", "replay"):
            require(profile != "replay" or replay_context is not None, "standalone replay is not verified")
            goals, expected = (profile, None) if replay_context is None else replay_context
            seed, steps = report["seed"], report["steps"]
            require(type(seed) is int and 0 <= seed <= 2**31-1 and type(steps) is int
                    and 1 <= steps <= 200, "invalid opening metadata")
            trace = inspect_trace(code, log, profile, seed, steps, goals, expected)
            if profile == "replay":
                require(report.get("goals") == goals, "replay goal mismatch")
                compare_report(report, trace)
            elif trace["classification"] in ("PASS", "FAIL"):
                require(report.get("classification") == trace["classification"], "opening classification mismatch")
            base.update(seed=seed, steps=steps)
        elif profile in PROFILES:
            mode = report.get("novice_mode", False)
            require(type(mode) is bool, "invalid novice mode")
            trace = (inspect_novice if mode else inspect_guided)(code, log, profile)
            compare_report(report, trace)
            base["novice_mode"] = mode
        elif profile == ADVERSARIAL:
            require(type(report["seed"]) is int and 0 <= report["seed"] <= 2**31-1, "invalid seed")
            trace = inspect_adversarial(code, log, report["seed"])
            compare_report(report, trace)
            base["seed"] = report["seed"]
        elif profile == SAVE_UI:
            trace = inspect_persistence_ui(code, log)
            compare_report(report, trace)
        else:
            raise ValueError("unsupported run profile")
        return report, trace, base

    def opening_items(self, trace, evidence, reproduced=False):
        if trace["classification"] != "FAIL":
            return
        for oracle in trace["oracles"]:
            self.add(observation("opening", oracle["id"], [oracle["action"]], oracle["fingerprint"],
                                 "EXACT_BASELINE_REPRODUCED" if reproduced else "REPLAY_REQUIRED",
                                 evidence | {"oracle_index": oracle["index"], "plan": encode_plan(trace["plan"])}))

    def run(self, root):
        report, trace, evidence = self.godot(root)
        profile, status = report["profile"], trace["classification"]
        self.status(profile, status, evidence=evidence)
        if status not in ("PASS", "FAIL"):
            return
        if profile in ("normal", "rebel"):
            self.opening_items(trace, evidence)
        elif profile == ADVERSARIAL and status == "FAIL":
            for fail in trace["failed_checks"]:
                self.add(observation("adversarial", fail["id"], [fail["case"]], None,
                                     "RERUN_REQUIRED", evidence))
        elif profile == SAVE_UI and status == "FAIL":
            for check in trace["failures"]:
                self.add(observation("save-ui", check, [], None, "RERUN_REQUIRED", evidence))
            if trace["suite_failures"] > len(trace["failures"]):
                self.status(profile, "LEGACY_UNKEYED_FAILURE_REVIEW")
        elif profile in PROFILES:
            if evidence["novice_mode"]:
                for finding in trace["novice"]["findings"]:
                    code, origin = finding["code"], finding["fingerprint"]
                    objective = finding["severity"] == "failure"
                    require(code in (NOVICE_OBJECTIVE if objective else NOVICE_CANDIDATE)
                            and ishash(origin), "unknown novice finding")
                    self.add(observation("novice", code, [origin], origin,
                                         "RERUN_REQUIRED" if objective else "HUMAN_REVIEW",
                                         evidence | {"first_step": finding["first_step"],
                                                     "last_step": finding["last_step"],
                                                     "occurrences": finding["occurrences"]},
                                         objective=objective))
                if trace["novice"]["findings_truncated"]:
                    self.status(profile, "FINDINGS_TRUNCATED_REVIEW")
            if status == "FAIL" and trace["failures"]:
                # Old human-readable assertion text is not a stable oracle ID.
                self.status(profile, "GUIDED_UNKEYED_FAILURE_REVIEW")

    def opening_pair(self, source, replay):
        report, trace, ev = self.godot(source)
        profile = report["profile"]
        require(profile in ("normal", "rebel"), "wrong opening source profile")
        self.status(profile, trace["classification"], evidence=ev)
        if trace["classification"] not in ("PASS", "FAIL"):
            return
        if trace["classification"] == "PASS" and not Path(replay).exists():
            self.status("opening-replay", "NOT_RUN_FOR_PASS")
            return
        # A verified single observation survives a missing/corrupt replay;
        # it cannot be upgraded without all of the source and baseline receipts.
        confirmed = False
        evidence = ev
        try:
            manifest, ms = self.reader.json(source, "replay-source.json")
            require(manifest["schema"] == OPENING and identity_ok(manifest["identity"], self.build, False)
                    and manifest["trace"] == trace and manifest["log_sha256"] == ev["log_sha256"]
                    and manifest["report_sha256"] == ev["report_sha256"]
                    and (manifest["profile"], manifest["seed"], manifest["steps"], manifest["exit_code"])
                    == (profile, report["seed"], report["steps"], report["exit_code"]), "bad source manifest")
            summary, ss = self.reader.json(replay, "replay-summary.json")
            require(Path(source).resolve() != Path(replay).resolve(), "same replay directory")
            require(summary["schema"] == OPENING and summary["identity"] == manifest["identity"]
                    and summary["source_log_sha256"] == ev["log_sha256"]
                    and summary["source_classification"] == trace["classification"]
                    and summary["source_plan"] == trace["plan"] and summary["status"] == "REPRODUCED"
                    and summary["confirmed"] is True and summary["trial_dirs"][0] == "trial-01",
                    "unconfirmed opening replay")
            repeated, observed, rev = self.godot(Path(replay)/"trial-01",
                                                  replay_context=(profile, trace["plan"]))
            require(repeated["profile"] == "replay" and repeated["seed"] == report["seed"]
                    and repeated["steps"] == len(trace["plan"]) and observations_match(trace, observed),
                    "exact opening baseline differs")
            confirmed = True
            evidence = ev | {"record_manifest_sha256": ms, "replay_summary_sha256": ss,
                             "replay_log_sha256": rev["log_sha256"], "replay_report_sha256": rev["report_sha256"],
                             "runtime": manifest["identity"]}
            self.status("opening-replay", "EXACT_BASELINE_REPRODUCED", evidence=evidence)
        except (OSError, ValueError, KeyError, TypeError, IndexError, OverflowError):
            self.status("opening-replay", "REPLAY_UNAVAILABLE_OR_INVALID")
        self.opening_items(trace, evidence, confirmed)

    def native_receipt(self, root, case, plan, entry=None):
        report, rs = self.reader.json(root, case, "report.json")
        raw = self.reader.read(root, case, "native.log")
        ls = digest(raw)
        require(report["schema"] == NATIVE and report["log_sha256"] == ls, "native log/report hash mismatch")
        if entry is not None:
            require(entry["report_sha256"] == rs and entry["log_sha256"] == ls, "native manifest hash mismatch")
        log = raw.decode("utf-8", errors="replace")
        require(not any(line.startswith(("SCRIPT ERROR", "Parse Error", "ERROR:")) for line in log.splitlines()),
                "native engine error")
        trace = inspect_conservation(report["exit_code"], log, case, plan)
        require(trace == report["trace"] and (entry is None or entry["classification"] == trace["classification"]),
                "native trace mismatch")
        return trace, receipt("native", ls, rs, case=case, commands=trace["executed_plan"])

    def native_pair(self, source, replay):
        manifest, ms = self.reader.json(source, "manifest.json")
        require(manifest["schema"] == NATIVE and identity_ok(manifest["identity"], self.build, True)
                and manifest["runtime_unchanged"] is True, "unverified native source runtime")
        chosen = manifest["cases"]
        require(isinstance(chosen, dict) and 1 <= len(chosen) <= len(CASES)
                and all(case in CASES for case in chosen), "unknown native cases")
        classes = [entry["classification"] for entry in chosen.values()]
        expected_class = ("PASS" if all(c == "PASS" for c in classes) else
                          "FAIL" if all(c in ("PASS", "FAIL") for c in classes) else "INCONCLUSIVE")
        require(manifest["classification"] == expected_class, "native aggregate mismatch")
        summary = None
        ss = None
        try:
            require(Path(source).resolve() != Path(replay).resolve(), "same replay directory")
            summary, ss = self.reader.json(replay, "replay-summary.json")
            require(summary["schema"] == NATIVE and summary["identity"] == manifest["identity"]
                    and summary["runtime_unchanged"] is True and summary["status"] == "REPRODUCED"
                    and isinstance(summary["cases"], dict) and summary["cases"] and set(summary["cases"]).issubset(chosen)
                    and all(row["matched"] is True for row in summary["cases"].values())
                    and summary["all_pass"] is all(row["classification"] == "PASS" for row in summary["cases"].values()),
                    "unverified native replay runtime")
        except (ValueError, OSError, KeyError, TypeError, IndexError, OverflowError):
            summary = None
            self.status("native-replay", "REPLAY_UNAVAILABLE_OR_INVALID")
        for case, entry in sorted(chosen.items()):
            try:
                trace, ev = self.native_receipt(source, case, canonical_plan(case), entry)
                self.status("native", trace["classification"], case=case, evidence=ev)
                if trace["classification"] not in ("PASS", "FAIL"):
                    continue
                confirmed = False
                ev |= {"record_manifest_sha256": ms, "runtime": manifest["identity"]}
                if summary is not None and case in summary["cases"]:
                    try:
                        replayed, rev = self.native_receipt(replay, case, trace["executed_plan"])
                        result = summary["cases"][case]
                        require(result["matched"] is True and result["source_classification"] == trace["classification"]
                                and result["classification"] == replayed["classification"]
                                and result["actions"] == len(replayed["executed_plan"])
                                and result["checks"] == replayed["checks"]
                                and result["failure_fingerprints"] == [f["fingerprint"] for f in replayed["failures"]]
                                and exact_match(trace, replayed), "native baseline differs")
                        confirmed = True
                        ev |= {"replay_summary_sha256": ss, "replay_log_sha256": rev["log_sha256"],
                               "replay_report_sha256": rev["report_sha256"]}
                        self.status("native-replay", "EXACT_BASELINE_REPRODUCED", case=case)
                    except (ValueError, OSError, KeyError, TypeError, IndexError, OverflowError):
                        self.status("native-replay", "REPLAY_UNAVAILABLE_OR_INVALID", case=case)
                if trace["classification"] == "FAIL":
                    for failure in trace["failures"]:
                        self.add(observation("native", failure["oracle"], [case, failure["action"]],
                                             failure["fingerprint"],
                                             "EXACT_BASELINE_REPRODUCED" if confirmed else "REPLAY_REQUIRED", ev,
                                             actual={k: failure[k] for k in ("actual", "expected", "tolerance")}))
            except (ValueError, OSError, KeyError, TypeError, IndexError, OverflowError):
                self.status("native", "INVALID_OR_UNAVAILABLE", case=case)

    def collect(self, runs, openings, natives):
        require(1 <= len(runs) + len(openings) + len(natives) <= MAX_INPUTS, "input count budget")
        for func, inputs in ((self.run, [(x,) for x in runs]), (self.opening_pair, openings),
                             (self.native_pair, natives)):
            for args in inputs:
                self.current += 1
                start = len(self.items)
                try:
                    func(*args)
                except (ValueError, OSError, KeyError, TypeError, IndexError, OverflowError, RecursionError):
                    del self.items[start:]
                    self.status("input", "INVALID_OR_UNAVAILABLE")
        return self


def issue_inventory(reader, path):
    if path is None:
        return None, None
    raw = reader.read(path.parent, path.name)
    rows = decode(raw)
    require(isinstance(rows, list), "issue inventory must be an array")
    if rows and all(isinstance(page, list) for page in rows):
        rows = [item for page in rows for item in page]
    require(len(rows) <= MAX_ISSUES, "issue inventory exceeds bounds")
    issues = []
    seen = set()
    for row in rows:
        require(isinstance(row, dict), "invalid issue row")
        if "pull_request" in row:
            continue
        require(isinstance(row["state"], str), "invalid issue state")
        num, state, title, body = row["number"], row["state"].lower(), row["title"], row["body"] or ""
        url = row.get("html_url", row.get("url"))
        require(type(num) is int and num > 0 and num not in seen and state in ("open", "closed")
                and isinstance(title, str) and isinstance(body, str)
                and url == f"https://github.com/{REPO}/issues/{num}", "invalid or foreign issue row")
        seen.add(num)
        issues.append({"number": num, "state": state, "title": title, "keys": set(MARKER.findall(body))})
    return issues, digest(raw)


def dedup_status(key, title, issues):
    if issues is None:
        return "LOOKUP_REQUIRED", []
    exact = [r for r in issues if key in r["keys"]]
    matched = exact or [r for r in issues if title.casefold() == r["title"].strip().casefold()]
    status = ("MULTIPLE_MATCHES_REVIEW" if len(exact) > 1 else
              "EXISTING_OPEN" if exact and exact[0]["state"] == "open" else
              "RECHECK_CLOSED" if exact else "POSSIBLE_TITLE_MATCH" if matched else "NO_EXACT_MATCH_IN_SNAPSHOT")
    return status, [{"number": r["number"], "state": r["state"],
                     "url": f"https://github.com/{REPO}/issues/{r['number']}"} for r in sorted(matched, key=lambda x:x["number"])]


def repro_instruction(item, ev, build):
    prefix = "python tools/godot/playtest/"
    profile = ev["profile"]
    godot_args = f"--godot GODOT --project PREPARED_PROJECT --build-id {build}"
    if item["family"] == "native":
        return (f"{prefix}run_conservation.py record --binary NATIVE --repo . --out NEW_SOURCE "
                f"--build-id {build} --case {ev['case']}\n"
                f"{prefix}run_conservation.py replay --binary NATIVE --repo . --source NEW_SOURCE "
                f"--out NEW_REPLAY --build-id {build} --case {ev['case']}")
    if item["family"] == "opening":
        return (f"{prefix}replay_chaos.py record {godot_args} --out NEW_SOURCE "
                f"--profile {profile} --seed {ev['seed']} --steps {ev['steps']}\n"
                f"{prefix}replay_chaos.py replay {godot_args} --source NEW_SOURCE --out NEW_REPLAY")
    args = f"--profile {profile}"
    if profile == ADVERSARIAL:
        args += f" --seed {ev['seed']}"
    if ev.get("novice_mode"):
        args += " --novice"
    return f"{prefix}run_chaos.py {godot_args} --out NEW_RUN {args}"


def render_body(proposal, build):
    item, evidence = proposal, proposal["observations"][0]
    scope = " / ".join(item["scope"] if item["family"] != "novice" else ["visible-guidance"])
    expected = EXPECTED.get(item["code"], f"The named {item['family']} assertion passes.")
    observed = f"Validated failed assertion: `{item['code']}`."
    if evidence.get("actual") is not None:
        observed += " Numeric audit: " + json.dumps(evidence["actual"], sort_keys=True, allow_nan=False) + "."
    ev = evidence["evidence"]
    lines = [f"<!-- everward-chaos-fingerprint: {item['fingerprint']} -->",
             "## Summary", f"CHAOS {item['family']} assertion `{item['code']}` ({scope or 'save suite'}).",
             "## Reproduction", f"Exact reported commit: `{build}`. Status: **{evidence['reproduction']}**.",
             "Use an isolated prepared test runtime; replace the uppercase path placeholders. Never use a player save.",
             "```sh", repro_instruction(item, ev, build), "```"]
    if "plan" in ev:
        lines += [f"Observed allowlisted action prefix: `{ev['plan']}`."]
    if "commands" in ev:
        lines += ["Observed native command prefix: `" + ",".join(ev["commands"]) + "`."]
    if "first_step" in ev:
        lines += [f"First/last guided decision: {ev['first_step']}/{ev['last_step']}."]
    lines += ["## Expected", expected, "## Actual", observed, "## Environment",
              f"Reported Git commit: `{build}`; isolated synthetic runtime. OS/GPU and rendered behavior are not attested.",
              "## Evidence",
              f"- Original engine/native log SHA-256: `{ev['log_sha256']}`.",
              f"- Original report SHA-256: `{ev['report_sha256']}`."]
    for key in ("record_manifest_sha256", "replay_summary_sha256", "replay_log_sha256", "replay_report_sha256"):
        if ev.get(key):
            lines.append(f"- {key}: `{ev[key]}`.")
    if "runtime" in ev:
        for key in ("godot_sha256", "project_sha256", "binary_sha256"):
            if key in ev["runtime"]:
                lines.append(f"- Prepared runtime {key}: `{ev['runtime'][key]}`.")
    if evidence.get("oracle_fingerprint"):
        lines.append(f"- Original oracle fingerprint: `{evidence['oracle_fingerprint']}`.")
    lines += ["## Regression acceptance",
              f"- Reproduce the same named assertion/fingerprint on the reported build using the runner above.",
              "- Add or retain a failing scoped regression, then fix the actual defect; rerun the same scenario on the fix and require the assertion and existing CI gates to pass.",
              "- Link the fix PR and verified regression evidence; this proposal does not claim a fix or a new regression test already exists.",
              "## Review before publication",
              "- [ ] Confirm this is a gameplay defect rather than a fixture, adapter or infrastructure error.",
              "- [ ] Check the current issue list and existing reports; reopen/link rather than duplicate where appropriate.",
              "- [ ] Review evidence for secrets and private material before attaching any logs. Raw logs, notes, paths and saves are intentionally excluded here.",
              "- [ ] Obtain the required owner/reviewer disposition. No issue, merge or release was performed."]
    return "\n".join(lines) + "\n"


def build_report(collector, issues, snapshot_sha):
    grouped = {}
    for item in collector.items:
        grouped.setdefault(item["fingerprint"], []).append(item)
    proposals = []
    candidates = []
    for key, items in sorted(grouped.items()):
        # One source log digest is one observation, even if copied to another
        # directory or supplied again alongside its exact replay. Prefer proof.
        bylog = {}
        for item in items:
            ls = item["evidence"]["log_sha256"]
            if ls not in bylog or item["reproduction"] == "EXACT_BASELINE_REPRODUCED":
                bylog[ls] = item
        observed = sorted(bylog.values(), key=lambda x: (x["reproduction"] != "EXACT_BASELINE_REPRODUCED",
                                                        x["evidence"]["log_sha256"]))
        first = observed[0]
        family, code, scope = first["family"], first["code"], first["scope"]
        title_scope = " / ".join(scope if family != "novice" else [scope[0][:12]])
        title = f"[Bug] CHAOS {family}: {code}" + (f" ({title_scope})" if title_scope else "")
        status, matches = dedup_status(key, title, issues)
        row = {k: first[k] for k in ("fingerprint", "family", "code", "scope", "objective")}
        row |= {"title": title, "deduplication": status, "matching_issues": matches,
                "evidence_count": len(observed), "observations": [
                    {k:x[k] for k in ("reproduction", "evidence", "actual", "oracle_fingerprint")} for x in observed]}
        if first["objective"]:
            row["disposition"] = ("REVIEW_REPRODUCED_DEFECT" if first["reproduction"] == "EXACT_BASELINE_REPRODUCED"
                                  else "REPRODUCTION_REQUIRED")
            row["review_action"] = {
                "LOOKUP_REQUIRED": "CHECK_CURRENT_ISSUES",
                "EXISTING_OPEN": "LINK_OR_UPDATE_EXISTING",
                "RECHECK_CLOSED": "REVIEW_CLOSED_OR_REGRESSION",
                "MULTIPLE_MATCHES_REVIEW": "RESOLVE_DUPLICATES",
                "POSSIBLE_TITLE_MATCH": "REVIEW_POSSIBLE_DUPLICATE",
                "NO_EXACT_MATCH_IN_SNAPSHOT": ("REVIEW_NEW_PROPOSAL" if first["reproduction"] == "EXACT_BASELINE_REPRODUCED"
                                                else "REPRODUCE_BEFORE_NEW_PROPOSAL"),
            }[status]
            row["body_markdown"] = render_body(row, collector.build)
            proposals.append(row)
        else:
            row["disposition"] = "FRICTION_REVIEW_ONLY"
            candidates.append(row)
    require(len(proposals) + len(candidates) <= MAX_PROPOSALS, "proposal count budget exceeded")
    return {"schema": SCHEMA, "repository": REPO, "reported_build_id": collector.build,
            "issue_snapshot_sha256": snapshot_sha, "issue_snapshot_count": None if issues is None else len(issues),
            "publication": "PROPOSAL_ONLY", "visual": "NOT_RUN", "release_gate": "UNCHANGED",
            "runs": collector.runs, "defect_proposals": proposals, "friction_candidates": candidates}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--build-id", required=True)
    parser.add_argument("--out", type=Path, required=True, help="new output directory outside all evidence")
    parser.add_argument("--run", type=Path, action="append", default=[], help="single launcher run directory")
    parser.add_argument("--opening", type=Path, action="append", nargs=2, default=[], metavar=("SOURCE", "REPLAY"))
    parser.add_argument("--native", type=Path, action="append", nargs=2, default=[], metavar=("SOURCE", "REPLAY"))
    parser.add_argument("--issues-json", type=Path, help="optional read-only all-state GitHub issue snapshot")
    args = parser.parse_args()
    try:
        paths = [*args.run, *(p for pair in args.opening + args.native for p in pair)]
        require(all(not args.out.resolve().is_relative_to(p.resolve())
                    and not p.resolve().is_relative_to(args.out.resolve()) for p in paths), "output must be disjoint from inputs")
        collector = Collector(args.build_id).collect(args.run, args.opening, args.native)
        issues, snapshot_sha = issue_inventory(collector.reader, args.issues_json)
        report = build_report(collector, issues, snapshot_sha)
        args.out.mkdir(parents=True, exist_ok=False)
        with (args.out/"triage.json").open("x", encoding="utf-8") as stream:
            json.dump(report, stream, ensure_ascii=False, indent=2, allow_nan=False)
            stream.write("\n")
        with (args.out/"proposals.md").open("x", encoding="utf-8") as stream:
            stream.write("# CHAOS defect proposals (not submitted)\n\n")
            stream.write(f"Reported commit: `{args.build_id}`. "
                         f"{len(report['defect_proposals'])} objective proposals; "
                         f"{len(report['friction_candidates'])} review-only friction candidates.\n\n")
            for item in report["defect_proposals"]:
                stream.write(f"## {item['title']}\n\nDeduplication: {item['deduplication']} | "
                             f"{item['disposition']} | {item['review_action']}\n\n{item['body_markdown']}\n---\n\n")
            stream.write("See triage.json for review-only candidates, input diagnostics and evidence hashes. "
                         "No issue has been published.\n")
    except (ValueError, OSError, KeyError, TypeError, IndexError, OverflowError, RecursionError) as exc:
        # Do not emit raw paths or attacker-controlled report content to CI logs.
        parser.error(f"triage refused input or output ({type(exc).__name__}); original evidence unchanged")
    print(f"CHAOS_TRIAGE_PROPOSALS {len(report['defect_proposals'])} "
          f"FRICTION {len(report['friction_candidates'])} PUBLICATION PROPOSAL_ONLY")
    # This is a reporting utility, NOT the gameplay verdict. Original red gates remain red.
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
