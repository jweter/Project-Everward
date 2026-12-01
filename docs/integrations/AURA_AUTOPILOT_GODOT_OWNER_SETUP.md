# Aura Autopilot — Godot owner setup (2026-11-30)

Status: official Godot add-on downloaded, SHA-256 verified, and extracted on Azathoth outside the game tree. Not installed into a game project, enabled, onboarded or run. This is a development-only tool, never a shipped dependency.

## Compatibility and provenance

- Upstream: https://github.com/ramenvr/autopilot (Apache-2.0; bundled fonts have separate notices).
- Pinned release: https://github.com/ramenvr/autopilot/releases/tag/v1.0.0-c84203c
- Asset: Autopilot-Godot.zip, 1,621,611 bytes; SHA-256 56ad876eb2e74082eeac2c1b3243a7051410cacf409ae6d02ca01d03c2d6b92b.
- Local archive inspection: 75 entries, 2,806,072 uncompressed bytes; path traversal and symlink checks passed; plugin.cfg declares version 1.0.0.
- Upstream requires Godot >=4.7. Azathoth's runtime executable reports 4.7.2.stable.custom_build. Compatibility is version-level only; actual add-on loading remains untested.
- Official setup: https://github.com/ramenvr/autopilot/blob/main/README.md

## Existing safety gates remain in force

The owner-only cost policy in OWNER_RUN_AURA_REPORT_TO_ROADMAP.md and open issue #378 remain binding. This Godot setup does not supersede the prior hard gate or grant permission to prepare a paid run, enable unattended execution, install or start the agent service, connect Claude/Codex MCP, send project data, or spend credits. Do not treat migration from Unreal to Godot as automatic closure of the G01–G13 checklist. A reviewed Godot evidence mapping and explicit owner disposition of the Unreal-specific requirements are needed.

Autopilot's editor plugin adds a gameplay autoload, debugger bridge, and persistent project ID. Consequently do not enable it in a verified candidate, primary checkout, packaged build or automated worker. Once the existing gate is cleared, any authorized owner-only activation must use a separate disposable copy of an exact verified Godot candidate; retain the native extension and relative directory layout. The upstream manual Godot installation is to copy addons/autopilot into the project, then enable it in Project > Project Settings > Plugins. Account/service onboarding and optional data sharing are separate owner decisions. No global MCP changes.

## Objective evidence and next engineering work

- The previous verified local candidate f0672afdfb456182ad362f03c0e551aa4a6bf4f2 had 49/49 independent parity lines and 102/102 gameplay checks according to the verified build record. Visual acceptance was not run. A newer candidate was still missing a verified manifest when inspected. Neither result establishes Aura readiness or completes issue #378.
- Retain native Godot tests and real gameplay evidence as truth; use completed owner-provided Aura reports only as advisory input. Record exact revision, seed, action outcomes, named inventory/deposit changes, power and repair integrity, screenshots, and report limitations. No screenshots/source sent to Aura in this staging operation.
- Next: map every outstanding G-item to exact Godot runtime acceptance checks; verify current candidate results; reconcile the old Unreal-specific gate with the owner before any new paid session. No changes to existing launchers, schedules, CI gates, or worker budgets.
