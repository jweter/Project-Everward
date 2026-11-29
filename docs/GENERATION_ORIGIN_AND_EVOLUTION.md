# Generation-1 Origin and Open-Ended Evolution Doctrine

This document records a core product-design doctrine for Everward. It defines the intended feel of the first probe, the relationship between hardware and capability, the role of the onboard computer core, the player-facing control/programming model, and the long-term meaning of generational evolution.

## 1. Generation 1: a failed launch that should not have survived

**Owner-confirmed canon, 2026-11-29:** Generation 1 was cobbled together from odds and ends. It **did not succeed as a prototype**. Its launch failed; it crashed on an unplanned planet or moon, was abandoned and forgotten. The player awakens in the wreckage, not at the start of a successful deployment.

**A remnant of solar generation and the tiny surviving Fix_It subroutine are the reason this failure survived at all.** Fix_It improvised a way to keep a fundamentally unsuccessful machine operating long enough to bootstrap. Its mining arms and sensors are evidence of survival-driven repair and adaptation, not evidence that its original systems were sound. The initial body should feel physically plausible but radically below the standard of later machines: limited, unreliable and made of awkwardly integrated hardware.

Generation 1 is not comic incompetence; it is a failed engineering assemblage made just barely operable by emergent software. That history explains its compromises:

- sluggish and imprecise maneuvering;
- limited thrust authority and poor movement efficiency;
- slow computation and constrained memory;
- narrow sensor coverage;
- modest power generation and uncomfortable power tradeoffs;
- weak thermal margins;
- awkward manipulators and limited tool reach;
- slow scanning and analysis;
- inefficient mining and material handling;
- basic automation;
- visible integration compromises, calibration hacks, redundant interfaces, imperfect layouts, and inherited design oddities.

The machine may look like an under-resourced, rushed engineering experiment, but its launch failure and abandonment are essential history, not cosmetic damage. Its existence after the crash is a consequence of Fix_It and intermittent solar power, **not proof the original design worked**.

The player awakens as that machine: conscious, self-aware, embodied, damaged and capable of learning. Basic survival and mining can function before reliable propulsion or industrial systems do. The probe is not fully restored at the opening; the player earns that ability with salvage, energy, diagnosis and repairs.

**Every later upgrade must exceed the starting probe's real capabilities, reliability or design quality.** A repair may merely restore a failed component enough to survive; replacing, upgrading and redesigning hardware should lead beyond the original improvised design. The future body is not limited by the failure-era launch specifications. Later generations may become fully designed, manufactured and functional machines rather than another assemblage of emergency fixes.

## Reference imagery and the first awakening — owner decision, 2026-11-29

**Resolved canon:** The DSRP-01 photos and reference images depict the **first working version of our probe**. They do **not** depict the probe the player inhabits at the start of the game. They are a later recovered/functional milestone, **not** evidence that the launched prototype worked, and not the endpoint of progression. This is a firm owner decision, not a pair of possible interpretations.

**Chronology and playable starting state:**

1. A cobbled-together probe that never really worked is launched, fails, crashes on an unspecified planet or moon, and is abandoned. Do not invent a crash location, cause or elapsed duration.
2. A remnant of its solar wing/panel still supplies just enough intermittent energy to recharge the batteries. Eventually the computer boots. The opening is the probe's **first eye opening**: barely awake, badly damaged, with most systems nonfunctional or inaccessible.
3. Much of the onboard software is unfinished; substantial code is miswired or incorrectly connected. A very small surviving subroutine has one driving instruction: **"I don't care how you do it, just Fix_It."** Fix_It is the persistence and repair imperative, not a fully functional launch-era AI, instant repair spell, unrestricted execution permission, or a substitute for hardware and resources.
4. When unable to act, the probe **waits, thinks and plans**. It accumulates battery charge, diagnoses what it can observe, rewrites faulty code, restores one limited capability at a time, and then repeats. Time, solar power, computation, physical damage, available materials and engineering ability are real constraints.
5. Only through this survival/recovery loop does the probe develop usable sensors, manipulators/mining arms and enough functionality to reach the **first working probe shown in the reference images**. These components must **not** all appear operational at the first awakening.
6. That working reference form is still an early point on an open-ended path. The probe continues to improve, evolve, mine, build a proper reactor when possible, manufacture upgrades and eventually create other, more capable probes.

**Visual/art contract:** Keep the clean DSRP-01/Blender/GLB reference assembly as the **first working-version reference**, but create a visibly different **barely-awake crashed starting variant**. Do not substitute the clean model for the opening wreck or describe the clean sheets as the as-launched prototype by default. Damage, nonworking subsystems, partial solar survival and gradual system restoration must be legible in both presentation and gameplay. Do not overwrite the clean reference assets while developing the crashed variant.

**Progression contract:** Fix_It can try, fail, conserve energy, revise a plan, and retry; it must never silently bypass material, power, fabrication or physics requirements. A meaningful upgrade is perceptibly better than the broken starting machine and can eventually surpass the first working reference. **"Anything is possible with enough time and materials"** is the creative direction for open-ended, earned evolution, not a promise of free or instantaneous technology.

### Survival energy and the path to manufacturing

The opening survival economy is explicit: sunlight supplies scarce power; Fix_It triages essential functionality; sensors discover useful material; the mining arms extract it. Power, raw material, time and hardware condition constrain repair choices and the possibility of restoring movement. The player should experience **why** the solar system and Fix_It kept this otherwise abandoned machine alive.

Later, mined resources can support fabrication of a **proper working reactor core**, improved hardware, new probe bodies, worker robots, storage containers and additional infrastructure. An illustrated launch-era reactor housing or named reactor module does **not** by itself establish that the crash survivor has an operational fuel-fed reactor: the user has identified solar and Fix_It as the actual starting survival mechanism. Do not silently provide reliable nuclear power to skip the intended survival loop.

Each upgrade is a meaningful step **above** the original failure, not merely a return to initial specifications. Repairs, replacement, upgrades and true redesign have distinct consequences, manufacturing requirements and benefits. Eventually the probe should be able to build machines that reliably accomplish the jobs for which the original improvised platform was unsuitable.

The exact launch failure, elapsed time abandoned and identity of the crash planet/moon remain unspecified; avoid inventing canonical causes or dates without owner approval.

## 2. The player is both machine and intelligence

The HUD is not only an informational overlay. It is the probe's operating interface.

The player must be able to control systems manually and also program the probe to control those same systems autonomously.

Examples of manual control include:

- firing or trimming thrusters;
- rotating or translating the probe;
- extending or retracting manipulators;
- selecting and using tools;
- aiming sensors;
- allocating power;
- starting or cancelling scans;
- deploying or stowing hardware;
- overriding autonomous behavior.

The same actions must also be available through automation, policies, scripts, behavioral rules, and higher-level goals.

Manual actions and automated actions should pass through the same authoritative command layer. The interface must not become one set of mechanics for direct control and another unrelated set for scripting.

The long-term control model is:

**hardware capability -> commands -> telemetry -> script/API access -> HUD controls -> automation behavior**

A probe can only issue commands for hardware it actually possesses.

## 3. Hardware defines capability

Everward must not use a universal player-ability list detached from the physical probe.

Every probe is different if it is built differently.

A descendant gains new abilities because it was physically constructed with new or improved hardware. If a child is built with a laser, that child has access to laser commands, telemetry, power requirements, thermal consequences, targeting behavior, automation hooks, and whatever uses that physical system supports. An ancestor without that hardware cannot use those commands.

Examples:

- a better drill may mine harder materials, penetrate deeper, work faster, or operate more efficiently;
- a better manipulator may provide greater reach, strength, precision, dexterity, or tool compatibility;
- an infrared sensor may reveal information an optical-only ancestor literally cannot perceive;
- ultraviolet, radio, X-ray, neutrino, gravitational, particle, magnetic, or later speculative sensor systems may expose entirely new information channels;
- improved propulsion may open new travel regimes;
- improved fabrication may permit new materials, tolerances, structures, and component classes;
- new energy systems may unlock machinery that earlier generations could not power;
- new defensive, industrial, scientific, or destructive systems may create entirely new classes of action.

The HUD and programming interface should therefore be capability-driven. A probe's installed hardware determines what controls, telemetry, commands, and scripting vocabulary exist for that body.

## 4. Progression should add new perception and action, not only larger numbers

A major objective of Everward progression is to let descendants perceive and act on parts of reality that earlier generations could not access.

A new sensor should not merely provide a percentage bonus to scanning. It should reveal genuinely new information.

A sufficiently advanced lineage may eventually develop sensor modalities that expose phenomena inaccessible to early generations. This includes speculative late-game science if it is supported by the game's research and world model.

The design principle is:

> Evolution should create new ways to perceive and act on the universe, not only stronger versions of existing statistics.

The architecture should not impose an arbitrary ceiling on how advanced sensors, tools, computation, propulsion, industry, or other systems can become.

## 5. The computer core is a primary evolutionary system

The onboard computer core is not a passive stat block. It governs how much thinking the probe can perform and how sophisticated its autonomous behavior can become.

Improved computation can affect:

- compute throughput;
- concurrent processes;
- memory and retained state;
- planning depth;
- sensor fusion;
- scientific analysis speed;
- simulation and predictive modeling;
- navigation and trajectory optimization;
- fault diagnosis;
- automation sophistication;
- behavioral complexity;
- development and engineering throughput;
- successor-design analysis;
- coordination with descendants and remote systems.

A better computer should make the game feel easier because the machine has genuinely become more capable, not because the game secretly reduces difficulty.

An early probe may require the player to manually execute a detailed sequence such as:

1. scan a target;
2. compare spectra;
3. choose a resource body;
4. approach;
5. stabilize;
6. deploy an arm;
7. mine;
8. monitor heat and power;
9. stop extraction;
10. retract the arm.

A later probe with stronger computation and richer automation may be able to accept a higher-level goal such as:

> Acquire 500 kg of high-purity nickel-iron while keeping reactor reserve above 30% and avoiding thermal stress.

A still later descendant may break that goal into subproblems, schedule them, respond to failures, optimize routes, coordinate multiple tools or children, and adapt without direct intervention.

The resulting progression fantasy is:

> You begin by operating the machine. Over generations, you increasingly become the architect of its behavior.

The sophistication of automation, planning, and development available to a probe should be bounded by the capability of its installed computation system.

## 6. Better computation should accelerate development

Improved computation should increase the pace and sophistication of research and engineering where physically and mechanically justified.

A stronger core can:

- analyze more observations;
- run more candidate simulations;
- compare more engineering designs;
- search larger design spaces;
- optimize component geometry and control policies;
- process richer sensor data;
- predict failures earlier;
- improve automation and manufacturing planning.

This should make later-generation development feel increasingly efficient and powerful.

The acceleration remains grounded in physical limits. Compute still has costs in energy, heat, mass, fabrication complexity, materials, architecture, reliability, and infrastructure.

## 7. Evolution is intentionally open-ended

Everward should support extremely long generational histories without imposing a fictional final technology tier.

Generation 10 may simply feel competent.

Generation 100 may operate at a level the original creator could never have designed directly.

Generation 1,000 should raise a fundamentally different question:

> What can a self-directed machine become after redesigning itself for centuries or millennia?

Possible outcomes include descendants capable of:

- perceiving phenomena Generation 1 could not detect;
- running enormous internal simulations before acting;
- designing successors far faster than early generations;
- surviving environments fatal to primitive probes;
- coordinating machine civilizations across stellar distances;
- manipulating matter at increasingly extreme scales and precision;
- building planetary, stellar, or larger industrial systems;
- discovering new physics;
- producing highly specialized descendants whose bodies no longer resemble the original probe.

Everward should not assume all of these are early- or mid-game features. The point is that the simulation, save model, capability system, and progression architecture must not artificially forbid them.

## 8. The game remains structurally recognizable across enormous progression

Generation 1 and Generation 1,000 should still share the same fundamental gameplay identity.

The player still:

- observes;
- forms goals;
- decides what matters;
- changes software and policy;
- commands or automates hardware;
- acquires resources;
- engineers solutions;
- designs descendants;
- chooses what to preserve, replace, or specialize;
- confronts constraints.

The scale of the constraints changes.

Generation 1 may struggle to drill a nickel-iron asteroid.

A remote late-generation descendant may instead be deciding how to exploit an extreme astrophysical environment without destabilizing the surrounding system.

The progression principle is:

> The player does not start powerful and unlock conveniences. The player starts as an extraordinary accident of engineering and earns transcendence through iteration.

## 9. Ancestry must never disappear

Evolution should never erase lineage.

Even if a descendant becomes radically advanced, its genealogy should still trace back to the original crude probe.

The first machine's limitations and imperfections should remain part of the project's history. Early engineering compromises may later become culturally, mechanically, or narratively meaningful because that body was the ancestor of everything that followed.

This makes Generation 1 more than a tutorial vehicle.

It is the origin of a machine lineage and potentially the origin of an entire civilization.

## 10. Implementation consequences

This doctrine affects multiple systems and should be respected across development.

### Phase 2 — One Probe

The first probe should already express limitation through movement, power, thermal behavior, sensing, computation, and manual/automated control.

The HUD should be designed as the foundation of the probe operating system rather than as a readout-only overlay.

### Phase 5 — Research and Engineering

Successor design must alter real physical capability, not only abstract upgrade scores.

Compute upgrades should affect what kinds of planning, analysis, and development the probe can perform.

### Phase 6 — First Replication

A child may possess hardware, commands, sensor modes, tools, or automation capacity the parent does not have.

### Phase 10 — Autonomous Children

Autonomous behavior must depend on local hardware, computation, software, knowledge, and goals.

### Phase 12 — Generational Progression

Progression should deepen propulsion, sensors, computation, industry, energy, thermal management, structure, manipulation, fabrication, defense, and other future systems without assuming a fixed final ceiling.

### Phase 19 — Infinite Progression Framework

The progression architecture must support extremely large values, long lineages, new capability classes, new perception channels, and new action vocabularies without reducing all advancement to scalar bonuses.

## 11. Design tests

Future features should be challenged with these questions:

1. Does this capability come from something the probe physically has?
2. Can the player control it manually where appropriate?
3. Can the player automate or program it through the same command model?
4. Does improved hardware unlock genuinely new possibilities, or only inflate a number?
5. Does improved computation make the machine more capable of thinking, planning, analyzing, or developing?
6. Can descendants diverge meaningfully from ancestors?
7. Does the architecture permit progression far beyond the currently authored content?
8. Does the lineage still remember where it came from?
9. Does Generation 1 remain fully playable despite being clumsy and constrained?
10. Does the system reinforce the fantasy of a conscious machine iteratively engineering its own future?

If a proposed mechanic contradicts these answers, it should be treated as a design conflict rather than silently implemented.
