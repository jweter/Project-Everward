# Strong press and reaction cell Mk I

Two lab parts that answer questions the test fixture could only mark as "not in this build". The fabricator makes both, from rock that stood the 750 N crush.

| Part | Made from | Cost | What it adds |
|---|---|---|---|
| `strong-press` | 1.5 kg of proven hard rock | 3000 J, 90 s | a 1500 N load in the test fixture |
| `reaction-cell` | 1 kg of proven hard rock | 3000 J, 90 s | the test "Does it react when hot?" |

## Strong press
- The model's rocks break between 350 and 1000 N, so 1500 N breaks any whole specimen that stood 750 N.
- A specimen that broke at 1500 N still counts as proven hard: it stood 750 N first, and both trials stay on its record.
- The load that breaks a specimen is not a hardness, a stress or a building strength. The report says so.

## Reaction cell
A 1 g spot on a whole specimen is heated to 900 K twice, and the change in weight is read to 1 mg/g. 900 J, 2 g of captured gas.
1. **In vacuum.** Weight lost is gas leaving the rock: a physical change. It equals the rock's outgas fraction.
2. **In rock gas, mostly steam.** Weight gained is oxygen taken up: a chemical change, with heat given off (2.4 kJ per g of oxygen, the order of iron and steam to magnetite).

Conducting rock (below 1000 ohm) gains 40 to 160 mg/g. Three in five insulating rocks do not react; the others gain 5 to 30 mg/g. The specimen stays whole. The test names no compound.

## Rules
- Both parts are saved in `opening_upgrades`; the test is saved as `reaction_test_v1` (its tick). The readings are worked out again from the rock.
- A save is refused if it holds a 1500 N trial without the press, a reaction test without the cell, or a test whose gas was never captured. Older saves load unchanged.
- The NEXT card leads to a part only when the player chooses its project in Engineering, so the guided opening is no longer than before.
- Values are game balance, not a real instrument.
