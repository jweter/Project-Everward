# Coated Colour Glass Mk I

One job gives the eye full colour, right after its lens. Built on December 27 because the owner called the
path to a better camera "very long winded": the three coloured glasses of
[Colour Filter Wheel Mk I](COLOUR_FILTER_WHEEL_MK1.md) sat in three far-apart rocks, one of them over the rift.

## How it works

The probe cuts three 5 g discs from the clear glass it already has and lays a stack of very thin films on each,
in the vacuum outside. The films pass one colour and mirror the others away.

- **Mechanism:** thin-film interference. Light reflected from the top and the bottom of a film adds up or cancels,
  depending on how the film's thickness compares with the wavelength. Real telescopes and space cameras use
  filters made this way, and a vacuum is what coating needs.
- **Measured quantity:** selectivity, the same number the tinted filters use. Coated discs reach 0.55 in every band.
- **Limitation:** one exposure per disc, so colour is only right while the probe stands still.
- **Player's choice:** the job costs 900 J and 15 g of the lens's glass. Tinted rock still works: a filter made
  the old way keeps its place in the wheel, and strongly tinted glass splits its colour a little better.

## Rules

- Question id `coat_filters`, offered on a cast blank once a lens is installed and that glass is proven clear.
- Saved on the specimen as `coat_v1` (start, end, energy, selectivity). Older saves load unchanged.
- Refused on load: coating before the lens, the wrong energy or selectivity, a blank whose mass does not add up.

## Tests

`COATED_NATIVE_PASS` in `specimen_native_smoke.cpp`, and `test_guided_start.gd`, where the NEXT card reaches full
colour right after the lens. The numbers are game balance, not an optical standard.
