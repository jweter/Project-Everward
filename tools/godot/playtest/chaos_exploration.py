"""Deterministic finite-state frontier over validated opening replay receipts.

Coverage describes observed abstract transitions, not game or code coverage.
Only successful executions contribute to the corpus.
"""
from __future__ import annotations

from collections import defaultdict
from chaos_replay import ACTIONS, encode_plan, is_int, require, sha

SCHEMA = "everward.chaos-exploration/1"
MAX_TRIALS = 16
MAX_STEPS = 32
MAX_TOTAL_STEPS = 256
MAX_SECONDS = 600
MAX_PROCESS_SECONDS = 120
START = ("start",)


def action(name, ticks=0):
    return {"action": name, "wait_ticks": ticks}


CATALOG = [action(name) for name in sorted(ACTIONS - {"wait"})] + [
    action("wait", n) for n in (1, 12, 60)]


def start_plan(limit):
    require(is_int(limit, 1, MAX_STEPS), "invalid initial plan budget")
    # Same legal opening path used by the normal bot; rebel goals mean partial
    # mutations are not incorrectly judged as a failed normal-player objective.
    return ([action("O"), action("close_menu"), action("G")]
            + [action("wait", 60) for _ in range(10)]
            + [action("save"), action("H"), action("restore")])[:limit]


def variant(row):
    if row["action"] != "wait":
        return row["action"], "key"
    ticks = row["wait_ticks"]
    return "wait", "short" if ticks <= 3 else "medium" if ticks <= 15 else "long"


def direction(old, new, tolerance):
    if old is None:
        return "initial"
    return "up" if new > old + tolerance else "down" if new < old - tolerance else "same"


def state_edges(trace):
    """Caller passes the strict inspect_trace result, never a stored summary."""
    if trace["classification"] != "PASS":
        return []
    previous = None
    state = START
    checkpoint = False
    edges = []
    for row, obs in zip(trace["plan"], trace["observations"]):
        checkpoint = checkpoint or obs["result"] == "saved"
        dest = (obs["result"], direction(previous["tick"] if previous else None, obs["tick"], 0),
                direction(previous["energy_j"] if previous else None, obs["energy_j"], 1e-6),
                "empty" if obs["storage_kg"] <= 1e-9 else "nonempty",
                "checkpoint" if checkpoint else "no_checkpoint")
        edges.append((state, variant(row), dest))
        state, previous = dest, obs
    return edges


class Frontier:
    def __init__(self, seed, steps):
        require(is_int(seed, 0, 2**31-1) and is_int(steps, 1, MAX_STEPS), "invalid frontier configuration")
        self.seed = seed
        self.steps = steps
        self.coverage = set()
        self.witnesses = {START: {"plan": [], "trial": None}}
        self.attempts = set()
        self.outgoing = defaultdict(set)

    def record_attempt(self, plan):
        wire = encode_plan(plan)
        require(len(plan) <= self.steps and wire not in self.attempts, "duplicate or oversized exploration plan")
        self.attempts.add(wire)

    def observe(self, trace, trial):
        for index, edge in enumerate(state_edges(trace)):
            source, move, dest = edge
            self.coverage.add(edge)
            self.outgoing[source].add(move)
            prefix = trace["plan"][:index+1]
            existing = self.witnesses.get(dest)
            if existing is None or len(prefix) < len(existing["plan"]):
                self.witnesses[dest] = {"plan": prefix, "trial": trial}

    def next_plan(self, remaining):
        limit = min(self.steps, remaining)
        ranked = []
        for state, witness in self.witnesses.items():
            prefix = witness["plan"]
            if len(prefix) >= limit:
                continue
            for move in CATALOG:
                key = variant(move)
                if key in self.outgoing[state]:
                    continue
                candidate = prefix + [move]
                wire = encode_plan(candidate)
                if wire in self.attempts:
                    continue
                # Stable tie-break independent of Python hash randomization.
                rank = (len(self.outgoing[state]), -len(prefix),
                        sha(f"{self.seed}|{wire}".encode()), wire)
                ranked.append((rank, {"plan": candidate, "state": list(state),
                                      "action_variant": list(key), "parent_trial": witness["trial"]}))
        return min(ranked, key=lambda x: x[0])[1] if ranked else None

    def report_coverage(self):
        return [[list(source), list(move), list(dest)] for source, move, dest in sorted(self.coverage)]
