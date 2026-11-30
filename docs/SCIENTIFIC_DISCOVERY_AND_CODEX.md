# Everward — The Science of Discovery

**Owner-endorsed concept, 2026-11-29.** Preserve the vision; implementation details and sequencing below are proposals, not claims of shipped features.

> Everward is a playable scientific journey through the universe, disguised as a survival and engineering game.

## Vision

A failed, forgotten machine awakens with residual solar energy and one tiny directive: `Fix_It`. It learns to diagnose itself, rewrite its software, survive, manipulate its surroundings and eventually understand the universe. The player learns alongside it. Scientific discovery is a natural consequence of survival, exploration, engineering and curiosity, not a classroom interruption or a conventional experience-point system.

The opening is still the barely functioning wreck, not the clean first working DSRP-01 reference. New abilities require actual hardware, software, energy and materials. Scientific knowledge informs capability; knowing a principle alone does not manufacture an upgrade.

## Discovery loop

Observe → Question → Experiment → Discover → Apply → Explore.

Encounter a phenomenon; formulate a hypothesis; gather measurements using available instruments; change a variable or perform a controlled test; interpret results, including failures and uncertainty; record a principle; apply it to an engineering challenge; reach a new environment that raises new questions. Let players discover at their own pace, with optional deeper explanations and no compulsory quizzes or intrusive lecture popups.

## Scientific Codex

A persistent, initially sparse, diegetic knowledge journal in the probe's interface. It grows through observations, experiments and discoveries. Proposed stable entry fields: ID, discipline, title, short explanation, optional technical explanation and equations (SI units and assumptions), observation/trigger, evidence, uncertainty, practical application, related entries, scientific classification and reviewed references. Separate observed evidence, inferred conclusions and established principles. Failed experiments can be recorded without treating them as proof. Unlock once; revisit freely; persist across save/load, with versioned content and explicit inheritance rules for successors. A discovery should be grounded in actual simulation events, not invented telemetry. Reading is optional; gameplay remains complete without opening the Codex. No online AI or paid service is required.

Example PHY-001: Conservation of energy. Trigger: first successful solar charging cycle. Explain transfers and transformations; show input = useful output + dissipated energy + change in stored energy for a defined system and time interval. Apply to energy budgeting, orientation and reducing waste. Avoid double-counting heat or storage.

## Disciplines and teachable moments

| Discipline | Gameplay opportunities |
| --- | --- |
| Programming and computer science | Repair incomplete or miswired subroutines, debug, reason about algorithms, logic, memory, automation, efficiency and control. |
| Thermodynamics | Heat transfer, energy balance, entropy, thermal equilibrium, radiator design, reactor efficiency and cooling. |
| Physics | Gravity, inertia, momentum, acceleration, forces, orbital mechanics, material stresses, electricity and magnetism. |
| Geometry and accessible mathematics | Triangulation, mapping, angles, vectors, distance, trajectories, scaling, energy budgets and unit conversions. |
| Optics and electromagnetic waves | Light, reflection, refraction, spectroscopy, diffraction, lasers, absorption, radar time-of-flight and wavelength. |
| Acoustics | Sound requires a medium; vibration, sonar, echo timing and sound speed in different fluids and materials. |
| Solar energy | Photovoltaic conversion, inverse-square irradiance for an ideal point source, orientation, shadows, storage, efficiency. |
| Nuclear science | Conceptual fission, decay, heat conversion, cooling, shielding, defense in depth and tradeoffs; safety is conditional, not absolute. |
| Chemistry | Elemental analysis, bonding, oxidation/reduction, corrosion, refining, phase changes, materials and reaction energetics. |
| Geology | Mineral identification, deposits, erosion, volcanic activity, planetary formation and history. |
| Meteorology | Atmosphere composition, pressure, storms, winds, clouds, turbulence, weather prediction and environmental hazards. |
| Engineering | Strength-to-weight tradeoffs, reliability, redundancy, fabrication tolerances, structures, sensors and machines. |
| Astronomy and astrophysics | Moons, planets, asteroids, comets, gas giants, stars, stellar evolution, supernovae, quasars, black holes, gravitational lensing, accretion disks and relativity. |
| Biology and astrobiology | Investigate possible ecosystems, biosignatures, habitability and alternative explanations without assuming life exists. |
| Philosophy | Purpose, identity, consciousness, autonomy, knowledge, ethics and responsibilities toward descendants; avoid declaring contested answers as established facts. |

## Worked discovery: What happens when the probe goes underwater?

An unexplored ocean invites curiosity. Entering it changes the available sensor and propulsion modes. Depending on liquid composition, depth, temperature, gravity, frequency and design, radio signals may attenuate severely, solar illumination may diminish, drag increases relative to vacuum, buoyancy changes loading, pressure rises and vulnerable components may suffer corrosion or ingress. Heat transfer can improve in some conditions but depends on temperature, flow and the thermal design. Fix_It diagnoses these consequences; the player experiments, retreats or builds appropriate upgrades, eventually exploring deeper environments with suitable sealing, pressure-rated structures, propulsion, sonar and instruments. No blanket rule that every liquid or radio band behaves identically.

For constant liquid density and gravity, gauge pressure increment is ΔP = ρgh; absolute pressure adds surface pressure. Earth-like seawater (1025 kg/m³, g = 9.81 m/s²) at 100 m gives approximately 1.01 MPa above surface pressure. Alien gravity and liquid composition change results. Present model assumptions; introduce more complex models as needed. Use actual simulated depth and conditions, not a scripted universal number.

Further discoveries: hydrothermal vents, bathymetry, buoyancy, acoustic propagation, attenuation and underwater chemistry. Scientific exploration expands the accessible world.

## Additional examples

- Metallurgy: pure iron melts near 1538 °C at ordinary pressure; steel alloys have composition-dependent melting ranges and can lose load-bearing strength well below melting. Explore furnace temperatures, phase behavior and structural safety through engineering.
- Solar charging: observe changing light angle and shadows, compare measured power, budget energy and orient panels.
- Radar: electromagnetic pulses and return timing reveal range; compare radar, lidar and sonar and their operating environments.
- Reactors: learn energy conversion, cooling, shielding, redundancy and safety systems at a conceptual level; avoid suggesting that reactors are inherently risk-free.
- Gas giants: learn that a conventional solid surface is not generally accessible; atmospheric pressure, storms, composition and magnetic fields constrain exploration.
- Black holes: distinguish event horizons, tidal forces, gravitational lensing and accretion; gravity does not indiscriminately suck in all distant objects.
- Supernovae and quasars: observe spectacular astrophysics, learn stellar nucleosynthesis and enrichment (multiple processes contribute to element origins), and distinguish quasars from stellar explosions.
- Programming: inspect broken code, form hypotheses about unexpected behavior, test changes and observe real consequences; offer simple and advanced layers.

## Scientific integrity and player agency

1. Established science, simplified models, open scientific questions, speculative science and fictional technology must be visibly distinguishable.
2. Use dimensionally consistent equations, stated assumptions and units; never sacrifice truth for a convenient lesson. Review claims and cite credible scientific references before shipping Codex content.
3. The authoritative simulation determines evidence. Do not teach a law by displaying a result the game contradicts without explaining the abstraction.
4. Failed experiments, uncertainty and competing hypotheses are meaningful; do not manufacture certainty.
5. Learning is optional and rewarded by practical utility, curiosity and access, not arbitrary mandatory tests.
6. Preserve accessibility, low-end hardware parity, player control, pacing and existing progression constraints.
7. Fictional technologies must remain internally consistent; future discoveries and science beyond current human understanding are allowed but never represented as established real-world facts.

## Narrative and philosophy

The probe begins with `Fix_It`: repair itself. It gradually learns to repair, understand and alter its environment, and eventually asks questions its creators never programmed it to ask. What does it mean to be alive? Is consciousness necessary for purpose? Does intelligence create responsibility? When everything is repaired, what is left to fix? Let those questions emerge from lived choices, descendants and exploration rather than prescribing answers.

## Proposed implementation milestones (not a schedule change)

1. First vertical slice: data-driven Codex entry for solar charging/energy conservation tied to an existing authoritative gameplay event; non-modal notification, accessible journal, repeat-trigger deduplication and save/load tests.
2. Add existing mining, sensing, thermal and programming observations; optional short/advanced explanations with reviewed citations; test evidence against simulation outputs.
3. Add environmental discovery chains for planetary atmospheres, geology, oceans and underwater engineering as those mechanics become available.
4. Extend to orbital physics, astrophysics, reactor science and descendant knowledge inheritance when supporting systems exist.
5. Maintain scientific review, content versioning, regression tests and discovery accessibility throughout development.

First-slice definition of done: a player can discover and revisit one scientifically reviewed principle through normal play; it triggers from a genuine observed event, records only once, survives save/load, does not grant unearned hardware or block gameplay, and works at all supported graphics levels. Tests cover trigger, non-trigger, repeated event and persistence. Do not change existing owner controls, CI gates or approved execution priorities to implement this proposal.

## Related canon

- [Design Pillars](DESIGN_PILLARS.md), especially Discovery Is Gameplay.
- [Simulation Philosophy](SIMULATION_PHILOSOPHY.md)
- [Starter Awakening and Self Repair](STARTER_AWAKENING_AND_SELF_REPAIR.md)
- [Quantum Science Canon](QUANTUM_SCIENCE_CANON.md)
- [Target-aware scientific scanning](TARGET_AWARE_SCIENTIFIC_SCANNING_2026-11-17.md)

Source: owner conversation of November 29, 2026, explicitly requesting preservation of teachable moments and the Scientific Codex idea in the Everward repository. This is a design capture, not a verified scientific reference collection or implementation completion report.
