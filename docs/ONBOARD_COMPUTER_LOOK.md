# The look of the onboard computer

The owner asked (26 December 2026) for an interface that is "easy to look at", shows the inventory at a glance and is no longer "just numbers and menus". These are the parts and the rules. Everything here is presentation: no save field and no simulation step depends on it.

## Parts (`tools/godot/world-spike/earned_eye/`)

| File | What it is |
| --- | --- |
| `interface_theme.gd` | Colours, plates, text styles. `Look.text(words, size, ink, drawn)` makes a label. |
| `lettering.surf` | Our own typeface, drawn by `../bake/make_lettering.py`. No third-party font. |
| `icons.gd` | About 85 line signs drawn in code: `Icons.get_icon(name, px, ink)`. |
| `item_models.gd`, `item_pictures.gd` | Small models of everything the probe can carry, photographed once in a dark studio: `Pictures.of(lot, form, metal)`. `Pictures.of_body` does the same for a worker. |
| `hold_view.gd`, `item_tile.gd`, `item_stage.gd`, `property_cards.gd` | The Materials screen: tiles, a turntable and the measured facts as cards. The old table is behind the "Table" button. |
| `ship_screen.gd` | The first screen: road to orbit, power, hold, ground, condition. |
| `site_guide.gd`, `relief.gd`, `map_marks.gd` | The round mini map in the eye's picture, its shaded ground and its badges. The Map and Ship screens use the same ground and badges. Z changes its range. |
| `condition_screen.gd` | Diagnostics: the four hurt systems, and what you built that helps each. |
| `rock_book.gd` | The Knowledge screen: one page for every rock, its picture and what it is good for. |
| `save_cards.gd` | The save list. A save keeps a small `.jpg` of the eye's picture beside its `.json`; it is no part of the save and may be missing. |
| `guidance_card.gd` | The NEXT card. It says everything on Ship and keeps to the step on the other screens. |
| `note_view.gd`, `pretty_list.gd`, `plan_line.gd` | Turn the plain reports, lists and plans into signs, cards and steps. |
| `worker_portrait.gd`, `health_view.gd`, `menu_backdrop.gd` | A worker's picture with its stores; the system dials; the dark, blurred view behind the menu. |

## Rules

- Amber means "act here", ice blue "sensed or chosen", red "blocked or critical", green "done". Everything else stays grey.
- The plain-text labels (`status`, `guidance.source`, `data_label`, list texts, `research_info`) hold the full words. Tests read them, and the drawn views follow them. Change the words there, never in a view.
- A picture of a rock stays grey, with a question mark, until its tests have named the rock or the eye has colour filters. Things the probe made are always in colour.
- The mini map and the Map show ground only where the probe has looked, or next to a rock it knows.
- The launched game scales the interface to about 1280 x 720 (`window_fit.gd`). Judge a screen at 1280 x 720 and 960 x 540, not at the size of the monitor.
- Nothing may lie over a button. Results have their own line at the foot.
