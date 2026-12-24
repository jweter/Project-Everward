# Rift hop Mk I

A crack crosses the whole basin floor about 48 m to the right of the crash point. The tracks cannot cross it. The thruster can, so it is the first ground the player reaches only by flying.

- Drive up to the edge facing it, stow both arms and press **Space**. The core works out the hop from where the wreck stands and how it is turned: about 4.5 m on roughly 4 kg of gas.
- When the tank only reaches the far side, the prompt says so and the first press of **Space** warns instead of taking off. A second press goes anyway.
- The way back costs the same. A wreck that crosses on its last gas has to bake more on the far side.
- Crags M, P and U stand beyond it. U holds the basin's only red glass, the last filter a full-colour eye needs. Like the other crags they are found by the basin survey.

## Model

- The crack is 2.2 m wide and wanders (`rift_bend(x)`). The centre of the wreck must stay clear of both edges by its own footing, so the shortest legal hop is longer than the crack.
- The ground drive stops at the edge on both sides. Only a landed hop puts the wreck on the far floor.
- `rift_hop_m()` marches along the heading, forward and back, and returns the signed distance that lands clear. The game rounds it up to 5 cm.
- On the basin floor hops follow the heading. On the spine they still follow the drive line. The longest guided hop is now 4.9 m (was 3.0 m).
- Flight, gas and checks are those of Flight Recovery slice 5B.
- The sun furnace now takes up to 9 kg of rock a load, because four loads per crossing is a choice and dozens are a chore.

## Presentation

The jet, the dust it drives along the ground, the grit and the lean of the hull are drawn from the native hop state and change nothing. The eye turns down to watch the crack pass underneath and lifts to the landing. There is no dust over the crack.

## Save

`hop_flights_v1` records gain a sideways start and a heading, written only when they are not zero. Older saves load unchanged. A save with the wreck beyond the rift is refused unless a landed hop took it there.

## Tests

`specimen_native_smoke.cpp` earns the gas in the furnace and crosses (`RIFT_NATIVE_PASS`: 4.80 m, 4.17 kg, 11.9 s, 0.79 m high). With `EVERWARD_RIFT_SAVE=file` it writes the save from just before take-off, which `test_rift_hop.gd` then flies with the Space key.

Not checked: how the hop feels to a person, and its frame rate on a real graphics card.
