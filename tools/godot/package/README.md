# A copy of Everward to hand to someone

`make_package.py` builds a zip a player can unpack and double-click. It needs no Godot, git or installer on their
computer. `.github/workflows/windows-package.yml` runs it on a clean Windows machine, starts the result with
`check_windows_package.ps1`, and keeps the zip as that run's `Everward-windows` artifact. Start it by hand from the
Actions tab ("Windows package", "Run workflow") to get a copy of the current `main`.

- Only scripts the opening scene can reach are included; tests and saved-game fixtures stay out.
- The commit is written into `build.txt`, so F6 reports from a copy name the source they came from.
- The simulation must be a `template_release` build. A `template_debug` library crashes inside an exported game.
- `Licences.txt` is written by the engine itself (`write_licences.gd`) and must stay in the folder.
- The program is not signed, so Windows shows its "protected your PC" box the first time.
- Everward is proprietary. Making a package is not permission to publish one: that is the owner's decision.
