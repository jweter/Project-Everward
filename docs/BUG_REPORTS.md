# Bug reports during play (F6)

The owner asked for this on December 24, 2026: play normally, and when
something breaks or the next step is unclear, press F6, type a line, submit and
keep playing. The reports are then worked through as fixes.

## For the player

1. Press **F6** at any time, also with the onboard computer open or in photo
   mode. The game pauses and a small box opens.
2. Type what went wrong. **Enter** submits, **Shift+Enter** starts a new line
   and **Esc** cancels. The words are optional.
3. Keep playing.

Each playthrough makes one zip in `Documents/Everward bug reports`, named after
the time of its first report. "Open reports folder" in the box opens it. If
Documents cannot be written, the game uses its own `bug-reports` data folder.

Nothing is sent anywhere. The player hands the zip over.

## What a report holds

Each report has a numbered folder in the zip:

| File | Contents |
| --- | --- |
| `screenshot.jpg` | The last frame before F6, without the box |
| `report.json` | The note, the open screen, the NEXT card's words, the status text, position, battery, frame rate, graphics setting, graphics card and source commit |
| `save.json` | The game at that moment |
| `log.txt` | The last 80 lines of the engine log, with the home folder's name removed |

`save_loads` in `report.json` says whether `save.json` is an ordinary save. In
the middle of an arm job or a fixture test the game cannot make one, so the raw
simulation state goes in and `save_blocker` says why.

## Turning reports into fixes

1. Unzip and read `report.json` beside the screenshot, in order.
2. Load the save on the named commit and reproduce the problem.
3. Add a failing test, fix it, and name the report in the pull request.

Do not commit report zips or their pictures: this repository is public.

## Limits

- F6 does nothing while a confirmation window (load or delete a save) is open.
- A crash or freeze cannot be reported from inside the game.
- Checked with `test_bug_report.gd` and software-rendered frames, not yet by a
  person or on Windows.
