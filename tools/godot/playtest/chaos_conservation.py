"""Strict native conservation/recovery evidence for CHAOS-05."""
from __future__ import annotations

import hashlib
import json
import math

PREFIX = "CHAOS_CONSERVATION "
SCHEMA = "everward.chaos-conservation/1"
MAX_LOG = 4 * 1024 * 1024
MAX_TIMEOUT = 300
MAX_TRIAL_SECONDS = 120
COMMON = (("energy_bounds", 0), ("storage_bounds", 0))
# Independent ordered catalog. Each operation must provide every applicable
# audit plus the two continuous capacity bounds. A green native exit alone
# cannot hide an omitted, duplicated or falsified audit.
CASES = {
    "mining": {
        "prepare": (('prepare', 0), ('deposit_bounds', 0), ('deposit_mass', 1e-09)),
        "cut_start": (('accepted', 0), ('prepaid', 1e-06), ('busy', 0), ('deposit_bounds', 0), ('deposit_mass', 1e-09)),
        "cut_duplicate": (('refused', 0), ('no_energy_delta', 1e-06), ('busy', 0), ('busy_save_refused', 0)),
        "cut_cancel": (('cancelled', 0), ('no_refund', 1e-06), ('no_extraction', 1e-09), ('no_chip', 0), ('deposit_bounds', 0), ('deposit_mass', 1e-09)),
        "cut_retry": (('accepted', 0), ('prepaid', 1e-06)),
        "cut_complete": (('completed', 0), ('extracted', 1e-09), ('debit', 1e-09), ('no_inventory_credit', 1e-09), ('loose_unique', 0), ('deposit_bounds', 0), ('deposit_mass', 1e-09)),
        "collect_first": (('delivered', 0), ('storage_credit', 1e-09), ('lot_credit', 1e-09), ('source_identity', 0), ('no_loose', 0)),
        "cut_second": (('completed', 0), ('extracted', 1e-09), ('loose_unique', 0), ('deposit_bounds', 0), ('deposit_mass', 1e-09)),
        "collect_second": (('delivered', 0), ('storage_credit', 1e-09), ('same_source', 0), ('same_material_property', 0), ('first_lot_retained', 1e-09), ('second_lot_credit', 1e-09)),
        "fit_drill": (('fitted', 0), ('consumed_lot', 1e-09), ('bit_mass', 1e-09), ('fit_storage_conserved', 1e-09), ('deposit_bounds', 0), ('deposit_mass', 1e-09)),
        "drill_start": (('accepted', 0), ('prepaid', 1e-06)),
        "drill_cancel": (('cancelled', 0), ('no_refund', 1e-06), ('no_bulk', 1e-09), ('deposit_bounds', 0), ('deposit_mass', 1e-09)),
        "drill_retry": (('accepted', 0),),
        "drill_complete": (('completed', 0), ('bulk_credit', 1e-09), ('bulk_key', 1e-09), ('debit_net_weather', 1e-09), ('renewal_credit', 1e-09), ('extracted', 1e-09), ('storage_credit', 1e-09), ('no_new_specimen', 0), ('bit_identity', 0), ('bit_mass', 1e-09), ('deposit_bounds', 0), ('deposit_mass', 1e-09)),
        "weather_replenish": (('advanced', 0), ('day_crossed', 0), ('actually_renewed', 0), ('renewed_rock', 1e-09), ('extracted_unchanged', 1e-09), ('no_inventory_grant', 1e-09), ('no_new_specimen', 0), ('bulk_unchanged', 1e-09), ('deposit_bounds', 0), ('deposit_mass', 1e-09)),
        "recharge_for_second": (('recovered', 0), ('reserve', 0), ('no_bulk_credit', 1e-09), ('bit_identity', 0), ('renewed_rock', 1e-09), ('extracted_unchanged', 1e-09), ('deposit_bounds', 0), ('deposit_mass', 1e-09)),
        "drill_again": (('accepted', 0), ('prepaid', 1e-06)),
        "drill_complete_again": (('completed', 0), ('bulk_credit', 1e-09), ('bulk_key', 1e-09), ('debit_net_weather', 1e-09), ('renewal_credit', 1e-09), ('extracted', 1e-09), ('storage_credit', 1e-09), ('no_new_specimen', 0), ('bit_identity', 0), ('bit_mass', 1e-09), ('deposit_bounds', 0), ('deposit_mass', 1e-09)),
    },
    "parcels": {
        "fill": (('accepted', 0), ('import_receipt', 1e-09), ('full', 1e-09), ('conserved_ledger', 1e-09), ('cache_bounds', 0), ('cache_sum', 1e-09)),
        "send_first": (('accepted', 0), ('cache_debit', 1e-09), ('escrow', 1e-09), ('conserved_ledger', 1e-09), ('cache_bounds', 0), ('cache_sum', 1e-09)),
        "fill_again": (('accepted', 0), ('import_receipt', 1e-09), ('conserved_ledger', 1e-09), ('cache_bounds', 0), ('cache_sum', 1e-09)),
        "return_blocked": (('refused', 0), ('escrow_retained', 1e-09), ('return_waiting', 0), ('conserved_ledger', 1e-09), ('cache_bounds', 0), ('cache_sum', 1e-09)),
        "receive_duplicate": (('acknowledged', 0), ('no_duplicate_import', 1e-09), ('conserved_ledger', 1e-09), ('cache_bounds', 0), ('cache_sum', 1e-09)),
        "send_second": (('accepted', 0), ('escrow', 1e-09), ('conserved_ledger', 1e-09), ('cache_bounds', 0), ('cache_sum', 1e-09)),
        "settle_export": (('accepted', 0), ('no_second_debit', 1e-09), ('escrow', 1e-09), ('conserved_ledger', 1e-09), ('cache_bounds', 0), ('cache_sum', 1e-09)),
        "return_retry": (('recovered', 0), ('returned_once', 1e-09), ('escrow_empty', 1e-09), ('conserved_ledger', 1e-09), ('cache_bounds', 0), ('cache_sum', 1e-09)),
        "return_duplicate": (('refused', 0), ('conserved_ledger', 1e-09), ('cache_bounds', 0), ('cache_sum', 1e-09)),
    },
    "manufacture": {
        "prepare": (('ready', 0), ('source_proven', 0)),
        "start": (('accepted', 0), ('prepaid', 1e-06), ('no_early_debit', 1e-09)),
        "duplicate": (('refused', 0), ('no_energy_delta', 1e-06), ('no_mass_delta', 1e-09)),
        "cancel": (('cancelled', 0), ('no_refund', 1e-06), ('no_debit', 1e-09), ('no_upgrade', 0)),
        "retry": (('accepted', 0), ('prepaid', 1e-06), ('no_early_debit', 1e-09)),
        "complete": (('completed', 0), ('recipe_debit', 1e-09), ('total_debit', 1e-09), ('source_proof_retained', 0), ('cache_bounds', 0), ('cache_sum', 1e-09)),
        "built_duplicate": (('refused', 0), ('no_energy_delta', 1e-06), ('no_mass_delta', 1e-09)),
    },
    "bots": {
        "prepare": (('ready', 0), ('probe_bit_exists', 0)),
        "start": (('accepted', 0), ('prepaid', 1e-06), ('no_early_debit', 1e-09)),
        "cancel": (('cancelled', 0), ('no_refund', 1e-06), ('no_debit', 1e-09), ('bit_identity', 0), ('bit_mass', 1e-09)),
        "retry": (('accepted', 0), ('prepaid', 1e-06), ('no_early_debit', 1e-09)),
        "complete": (('completed', 0), ('worker_exists', 0), ('recipe_debit', 1e-09), ('probe_bit_identity', 0), ('probe_bit_mass', 1e-09), ('independent_worker_bit', 0), ('worker_bit_mass', 1e-09)),
        "built_duplicate": (('refused', 0), ('no_energy_delta', 1e-06), ('no_mass_delta', 1e-09)),
    },
    "power": {
        "prepare": (('ready', 0),),
        "balance_step": (('advanced', 0), ('energy_balance', 1e-06)),
        "dark": (('advanced', 0), ('no_solar', 1e-06)),
        "near_empty_fixture": (('loaded', 0), ('fixture_reserve', 1e-06)),
        "deplete": (('advanced', 0), ('depleted', 1e-06), ('loads_cleared', 1e-06)),
        "refuse_power": (('refused', 0), ('no_free_energy', 1e-06)),
        "passive_recovery": (('advanced', 0), ('charged', 0), ('loads_stay_off', 1e-06)),
        "restart_cpu": (('accepted', 0), ('cpu_w', 1e-06)),
    },
    "orbit": {
        "prepare": (('in_orbit', 0), ('undocked', 0), ('gas_mirror', 1e-09)),
        "relaunch_refused": (('refused', 0), ('no_gas_delta', 1e-09), ('no_energy_delta', 1e-06), ('in_orbit', 0)),
        "coast": (('advanced', 0), ('no_gas_delta', 1e-09), ('gas_mirror', 1e-09)),
        "thrust": (('advanced', 0), ('burn_mass', 1e-09), ('gas_mirror', 1e-09), ('in_orbit', 0)),
        "release": (('advanced', 0), ('no_gas_delta', 1e-09), ('gas_mirror', 1e-09), ('in_orbit', 0)),
    },
}


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def integer(value):
    return type(value) is int and 0 <= value <= 2**53-1


def number(value):
    return type(value) in (float, int) and math.isfinite(value)


def canonical_plan(case):
    require(case in CASES, "unknown case")
    return list(CASES[case])


def validate_plan(case, plan):
    require(isinstance(plan, list) and 1 <= len(plan) <= len(canonical_plan(case))
            and plan == canonical_plan(case)[:len(plan)], "plan is not a canonical nonempty prefix")
    return plan


def fingerprint(case, action, oracle):
    return hashlib.sha256(f"{SCHEMA}|{case}|{action}|{oracle}".encode()).hexdigest()


def inspect_conservation(code, log, case, plan):
    """Recompute per-operation numeric oracles; never equate refusal with a bug."""
    summary = {"classification": "INCONCLUSIVE", "reason": "", "case": case,
               "requested_plan": plan, "executed_plan": [], "observations": [],
               "checks": 0, "failures": [], "last_attempt": ""}
    try:
        validate_plan(case, plan)
        require(type(code) is int and code in (0, 1), "native exit unavailable or refused")
        require(len(log.encode("utf-8")) <= MAX_LOG and "CHAOS_CONSERVATION_REFUSED" not in log,
                "oversize or refused native evidence")
        started = ended = False
        pending = None
        last_tick = None
        for line in log.splitlines():
            if not line.startswith(PREFIX):
                continue
            row = json.loads(line[len(PREFIX):])
            require(isinstance(row, dict) and row["case"] == case and not ended, "unexpected native event")
            kind = row["event"]
            if kind == "start":
                require(not started and row["plan"] == plan, "wrong or duplicate plan")
                started = True
                continue
            require(started, "event before start")
            if kind == "attempt":
                idx = len(summary["executed_plan"])
                require(pending is None and not summary["failures"] and idx < len(plan)
                        and integer(row["index"]) and row["index"] == idx
                        and row["action"] == plan[idx] and integer(row["tick"])
                        and (last_tick is None or row["tick"] >= last_tick), "invalid attempt")
                pending = row
                summary["last_attempt"] = row["action"]
            elif kind == "result":
                require(pending is not None and row["action"] == pending["action"]
                        and integer(row["index"]) and row["index"] == pending["index"]
                        and integer(row["tick"]) and row["tick"] >= pending["tick"]
                        and type(row["ok"]) is bool and isinstance(row["job"], str)
                        and isinstance(row["detail"], str), "invalid or unpaired result")
                action = row["action"]
                expected = CASES[case][action] + COMMON
                checks = row["checks"]
                require(isinstance(checks, list) and len(checks) == len(expected), "missing or excess audits")
                failed = []
                for check, (oracle, tolerance) in zip(checks, expected):
                    require(isinstance(check, dict) and set(check) == {"id", "actual", "expected", "tolerance", "ok"}
                            and check["id"] == oracle and number(check["tolerance"])
                            and check["tolerance"] == tolerance and type(check["ok"]) is bool,
                            "wrong, duplicate, or malformed audit")
                    actual, target = check["actual"], check["expected"]
                    require((actual is None or number(actual)) and (target is None or number(target)),
                            "non-numeric observation")
                    ok = actual is not None and target is not None and abs(actual-target) <= tolerance
                    require(ok == check["ok"], "native audit disagrees with independent arithmetic")
                    if not ok:
                        failed.append({"action": action, "oracle": oracle,
                                       "fingerprint": fingerprint(case, action, oracle),
                                       "actual": actual, "expected": target, "tolerance": tolerance})
                # Cross-check the independently emitted state bounds against
                # the corresponding native boolean audits.
                for field, cap, tol, check in (("energy_j", "energy_capacity_j", 1e-6, checks[-2]),
                                                ("storage_kg", "storage_capacity_kg", 1e-9, checks[-1])):
                    value, capacity = row[field], row[cap]
                    require((value is None or number(value)) and (capacity is None or number(capacity)),
                            "invalid state observation")
                    bounds = value is not None and capacity is not None and 0 <= capacity and 0 <= value <= capacity+tol
                    require(check["expected"] == 1 and check["actual"] == int(bounds)
                            and check["ok"] == bounds, "state bounds disagree")
                require(row["ok"] == (not failed), "result does not agree with audits")
                summary["failures"].extend(failed)
                summary["executed_plan"].append(action)
                summary["observations"].append({"action": action, "tick_before": pending["tick"],
                                                "tick": row["tick"], "checks": checks,
                                                "energy_j": row["energy_j"], "energy_capacity_j": row["energy_capacity_j"],
                                                "storage_kg": row["storage_kg"], "storage_capacity_kg": row["storage_capacity_kg"],
                                                "job": row["job"], "detail": row["detail"]})
                summary["checks"] += len(checks)
                last_tick = row["tick"]
                pending = None
            elif kind == "end":
                require(pending is None and integer(row["completed"]) and integer(row["failed"])
                        and row["completed"] == len(summary["executed_plan"]) and row["completed"] > 0
                        and row["failed"] == int(bool(summary["failures"])), "inconsistent final receipt")
                ended = True
            else:
                raise ValueError("unknown event")
        require(started and ended, "missing complete native trace")
        if code == 1:
            require(bool(summary["failures"]), "failure without a measured failed audit")
            summary["classification"] = "FAIL"
        else:
            require(not summary["failures"] and summary["executed_plan"] == plan, "short or faulty successful run")
            summary["classification"] = "PASS" if plan == canonical_plan(case) else "PASS_PREFIX"
    except (ValueError, TypeError, KeyError, IndexError, OverflowError) as exc:
        summary.update(classification="INCONCLUSIVE", reason=str(exc))
    return summary


def exact_match(source, replay):
    """Compare concrete measured command receipts, not merely pass/fail or seed."""
    return (source["classification"] in ("PASS", "FAIL")
            and replay["classification"] == source["classification"]
            and all(source[key] == replay[key] for key in
                    ("case", "executed_plan", "observations", "checks", "failures")))
