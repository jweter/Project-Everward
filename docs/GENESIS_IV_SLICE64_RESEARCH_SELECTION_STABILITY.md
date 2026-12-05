# Genesis IV Slice 64 — Stable research controls during telemetry refresh

Do not clear and rebuild sample/experiment controls on every telemetry update. Preserve selection and existing items for unchanged identities; update question text when native readiness changes, and clear stale controls when evidence disappears. This prevents periodic refresh from unnecessarily disrupting the player's investigation. Regression verifies unchanged controls, selection identity, and exact save equality.

Headless research 943/943 PASS. No installed-game changes. Exact-head CI/review and cumulative rendered validation required.
