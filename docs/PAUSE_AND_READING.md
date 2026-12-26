# Pause, reading and quitting

- **Esc** opens the menu from anywhere, and closes it again. Everything stops: the
  clock, the battery, the sun, running experiments and workers. They go on from
  the same point. Esc first closes an open picture or dialog when there is one.
- Resume, Save, Load, Settings, Controls, Report a problem, Save and quit, Main menu,
  Quit. Quitting with unsaved play asks first. **Save and quit** reads the save back
  and stays open if that fails. The window's close button asks the same question.
- **Reading is free.** While a computer screen is open, nothing is running and the
  battery would only drain, time stands still and the screen says so. A running test
  or a charging battery keeps the clock going, so waiting still works. Working machines
  (bots, furnace, tender, hauler, dock, flyer) keep it going on Workers and Recovery,
  where they are watched; on every other screen reading stays free.
  Settings can switch this off. It never applies in the optical view.
- Settings live in `user://everward_settings.json`, apart from the saves.
- The title screen appears only in the launched game and only when a save exists.
  Tests load the scene themselves and see neither.

## The drive marker

`look_step(why, keys, to)` in `engineering_terminal.gd` carries the spot a step drives
to. `rock_markers.gd` draws it: a pin with a ring on the ground, a pin on the lower
edge when the spot is right under the picture, or an arrow at the side to turn to.
A new guide step that says "drive N m" must pass `to`.
