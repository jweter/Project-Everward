# Genesis IV Slice 73 â€” Durable checkpoint file transaction

Explicit file API stages complete bounded checkpoint text in a sibling temporary file, verifies it, then renames it into the requested save slot. Existing file remains on failed staging/rename. Read is bounded; no automatic save or real user file touched in tests. Test isolated temporary slots, overwrite and invalid input preservation.

Headless recharge-focused 38/38 PASS. No installed-game changes. Exact-head CI/review and cumulative rendered validation required.
