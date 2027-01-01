# OPS-03 communications contract

The local mining bridge uses the native simulation and explicit acceptance readback. Existing listening-dish and message counts are player-visible evidence, not a confirmed bidirectional path. Unknown links never deliver commands.

The bounded ledger supports deadlines, cancellation, delayed delivery, explicit receipts and versioned checkpoint/restore. On restore, in-transit entries return to awaiting delivery; delivered or dispatching entries become uncertain and require native receipt reconciliation. Accepted and terminal entries are retained. No automatic retry of uncertain work.

Checkpoint is an in-memory DTO contract only; durable save integration requires native persistent asset identity, save ownership and atomic receipt reconciliation. Do not attach it to the player save or claim remote command execution until those contracts exist. No new save schema or transport is introduced here.

Verification: existing pinned Godot parity workflow runs test_operations_link.gd and native orbital fixture. Exact-head compilation, tests and independent review remain required. Coordinate overlapping files with OPS-02 #807.
