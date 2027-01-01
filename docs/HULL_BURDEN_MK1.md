# The hull sheds its dead weight (Mk I)

Owner, December 27: "do we change after we cut things off? ... we should see chunks of destroyed material being
cut off, and we can emerge like a butterfly."

- The dead engine, the crushed shield and the burst tank hang on the wreck from the first minute (`hull_burden.gd`).
- While the arm cuts one, its mounts glow and spark, and near the end of the cut it sags.
- When it is free, a camera outside the hull shows it drop, tumble and settle where the salvage then finds it
  (`shed_view.gd`, a few seconds, any key goes on). The line names the part and the new weight.
- Only what the simulation reports is shown: which section is cut, how far, and where the piece lies. Falling is
  faster than the real 0.12 m/s² so that it fits one look. A save loaded after the cut shows the piece at rest.
- With a menu, photo mode, time-lapse or flight on the screen the scene waits until the eye is free.
