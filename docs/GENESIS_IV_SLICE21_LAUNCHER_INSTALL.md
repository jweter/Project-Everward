# Genesis IV, Slice 21 — Owner-approved launcher installation

The existing desktop shortcut targets play_everward.cmd. The existing updater promotes only the active-repo pointer, so promotion alone would still launch the legacy --sim environment. This increment supplies a repository-owned installer for use after existing owner-approved activation. Default invocation is read-only; explicit -Install is required to change the two launcher files. It uses the updater mutex, requires an existing active pointer, matching manifest revision and clean source, requires tracked launcher sources, runs the existing launcher check and bounded actual opening smoke, and refuses a competing Godot process. It stages copies, retains prior files in a unique backup directory, checks the installed wrapper, and attempts rollback on failure. It does not modify the pointer or promote a candidate.

Windows preflight tests 5/5: absent pointer, absent manifest, valid synthetic check, dirty source refusal, preservation of the original wrapper and pointer. Actual Azathoth preflight exit 2: no activated verified build. No installed files changed. Actual installation and rollback behavior on a promoted build are not yet verified. The full graphical opening remains uninspected; no exclusive graphical session assumed.

#575 was merged externally into main abd572d while parity was in progress; this turn did not merge it or bypass gates. Prior candidate broad regression was still running and native-build admission refused a competing Godot process. Do not launch another build until admission permits. No promotion approval, schedules, native physics, budget or owner controls changed.

After verified production update and existing owner approval, run from the approved repository:
    powershell.exe -NoProfile -File tools/godot/playtest/install_everward_launcher.ps1
    powershell.exe -NoProfile -File tools/godot/playtest/install_everward_launcher.ps1 -Install
Then verify the existing desktop wrapper and inspect the actual opening in an admitted graphical session. No claim of installation or artistic acceptance from this change alone.
