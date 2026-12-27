# Owner playtest, December 25 afternoon and December 26: what was reported and what was done

Reports filed with F6: four files from Jeremy, three from a second player in the same household ("player 2" below).
The zips and their pictures stay out of this public repository.

Two of the seven files (player 2, 13 reports, and Jeremy, 18 reports, both from the morning of December 25) were already
handled by `OWNER_PLAYTEST_2026-12-25_REMEDIATION.md`. The other sixteen reports come down to the eleven points here.

| # | From | Report | Done |
|---|------|--------|------|
| 1 | Both | The picture of a test is cartoony; every material looks alike | `sample_look.gd`: each specimen and big rock has its own shape, grain, colour, crystals and gloss. A finished test plays over again from its record. The footer says that a look proves nothing |
| 2 | Both | A small window that shows the work while it happens | The job panel of PR 753; it shows the new pictures |
| 3 | Player 2 | No sound while specimen 08 is fetched | The sound was off, and the key list said "M sound off", which reads like an action. It now says "turn sound on". Building and furnace jobs, which were silent, have the work sound |
| 4 | Player 2 | "Preserve energy reserve" never says it is done | The goal closes with "is done" and the battery's charge |
| 5 | Player 2 | Right on crag G and it cannot be mined; the map says it is farther | F lines the hull up, then grinds a bit, then drills, at any known crag. José no longer says "You are here" while the arm faces away. Both maps draw the hull and the crags at true size |
| 6 | Player 2 | Too many repeated tasks | PR 756 (bots collect and analyze) |
| 7 | Player 2 | A picture when a mining bot is sent out | `send_off.gd`: any worker that gets its orders is shown setting out, in the job panel and on the eye's picture, clear of every button |
| 8 | Jeremy | Monochrome while moving after the lens upgrade | By design: one exposure for each colour filter. The screen now says so while driving, and the lens notice says where colour comes from |
| 9 | Jeremy | A popup covers a button | PR 750 |
| 10 | Jeremy | "Drive 8 m farther out", but where? | After an empty survey NEXT names a place and marks it, and keeps it until the probe is there. The places are spread evenly and give no rock away |
| 11 | Jeremy | Battery slots are red although the cell is built | The four slots fold away once a good cell exists; "Build another cell" opens them. The lists show plain names |
| 12 | Jeremy (late evening) | "Only 16 save slots": the game cannot be saved | There is no limit. A furnace order out of the arm's reach had failed, and a failed order refused every save. Now only a running job or a held specimen does, and the reason is in plain words. `test_save_games.gd` |

## Limits

- Hand-cut samples of basin crags were not added: the arm cuts samples only at the crash site. Crags are drilled, by the probe or by a bot.
- The send-off picture uses the eye's own colour rule: grey until colour filters are fitted.
- Frame rate of the new pictures on a real graphics card, and the sounds, need a person.
- Checked by `test_december_playtest.gd`, `test_survival_energy.gd`, `jose_ground_checks.gd` and `test_integrated_progression.gd`.
