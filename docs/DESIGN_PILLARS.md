# Design Pillars

These are Everward's governing product principles. Features that conflict with them require an explicit design decision rather than quiet drift.

## Owner-resolved opening canon (2026-11-29)

**The player begins at the first awakening of a crashed, failed and forgotten probe—not in the clean DSRP-01 reference model.** Residual solar-panel output slowly charges batteries until the computer can turn on. Systems barely work; much of the software is incomplete or incorrectly wired. The tiny **Fix_It** routine drives the machine to diagnose, wait, think, plan, rewrite code, repair, and evolve within real energy/material constraints. The clean photos/reference images depict the **first working version reached later**, after survival-driven recovery; they are not the launch-success model or the opening playable body. Sensors, mining tools and other capabilities must be earned/restored, not assumed operational at first sight. More capable future generations follow. This owner decision supersedes earlier "reference interpretation undecided" language. See [Generation-1 Origin and Open-Ended Evolution Doctrine](GENERATION_ORIGIN_AND_EVOLUTION.md).

## 1. You Are the Probe

Everward must fundamentally feel like inhabiting an autonomous machine intelligence, not administering a conventional space empire. The player experiences the universe through embodiment: sensors, telemetry, communications, engineering, software, navigation, and scientific instruments.

The HUD is the probe's operating interface, not merely an informational overlay. The player should be able to command hardware directly and also program, automate, or delegate those same actions through the probe's software systems.

## 2. Evolution Occurs Through Replication

Hardware does not magically upgrade because a number increased. The core evolutionary sequence is:

```text
current probe
→ acquire resources
→ research capability
→ design successor
→ manufacture successor
→ instantiate intelligence
→ transfer consciousness or release independent child
```

A transfer moves the player into the successor while the previous body becomes an autonomous legacy machine. An independent child inherits selected knowledge, code, directives, and behavioral parameters while the player remains in the current body.

Different physical designs create genuinely different probes. A descendant only gains a new action, sensor mode, tool, weapon, industrial process, or other capability when its hardware and software actually support it.

## 3. Unlimited Progression, Earned Progression

No arbitrary maximum level should prevent continued development. Extreme investment may eventually produce extreme capability. Scaling must remain mechanically coherent through diminishing returns, tradeoffs, escalating resource and energy requirements, thermal limits, manufacturing precision, scientific prerequisites, rare phenomena, and infrastructure scale.

Progression should not collapse into scalar bonuses. New generations should increasingly gain new ways to perceive, reason about, and act on the universe.

**Owner clarification (2026-12-20):** Unlimited progression applies to every individual technology family, within a probe's life as well as across generations. The first working component must have an attainable, understandable recipe. Later designs may demand more sophisticated qualification, fabrication, tolerances and infrastructure, but efficiency breakthroughs and automation can simplify production. Established modern technology is not an endpoint: scientifically motivated, testable future inventions are part of the game. No fixed final Mk, generation, or recipe list may cap a family.

The progression experience is the joy of becoming one's next better self: perceive a limitation, choose a goal, discover materials or knowledge, make and test a solution, install it, experience the improvement, and discover the next opportunity. Surface the actual need, evidence, screen/control and result. Keep old designs, alternative approaches and player choice useful; no unexplained level gates, magic upgrades, invented observations or endless manual click inflation. See the [evolution doctrine](GENERATION_ORIGIN_AND_EVOLUTION.md#technology-and-recipe-evolution--owner-decision-2026-12-20).

## 4. Discovery Is Gameplay

Knowledge must be acquired. Different distances and instruments expose different layers of truth. Better instruments should reveal information that inferior instruments literally cannot observe, rather than merely granting generic percentage bonuses.

Scientific observation may include optical, infrared, UV, radio, radar/lidar, magnetometry, gravimetry, particle detection, elemental analysis, mass spectrometry, X-ray, gamma-ray, neutrino, gravitational-wave, and future speculative instruments.

The architecture must permit sufficiently advanced descendants to discover entirely new information channels without assuming a fixed final sensor tier.

## 5. Space Must Be Worth Looking At

The target is cinematic scientific realism: visually striking without becoming sterile realism or arbitrary fantasy space. Astronomy is both environment and reward. Quiet scenes matter as much as spectacular ones.

The player should sometimes want to stop time acceleration, hide the HUD, and simply watch.

### World-building is a first-class design discipline

Everward must actively learn from mature environment art, level design, lighting, procedural generation, technical art, VFX, and world-building practice instead of treating those disciplines as late-stage decoration.

External techniques are candidates, not commandments. A useful practice should be understood, prototyped, measured for visual/gameplay/performance impact, and promoted into a canonical standard only when it strengthens Everward's scientific realism, physical readability, scalability, and identity.

World construction should prioritize readable macro/meso/micro hierarchy, physically motivated variation, procedural systems with authored control, environmental history, strong landmarks and vistas, intentional negative space, and performance-aware rendering architecture.

See `WORLD_BUILDING_CRAFT_PLAYBOOK.md` for the living research/adoption process and `VISUAL_DIRECTION.md` for canonical presentation requirements.

## 6. Difficulty Changes the Universe

Difficulty must alter more than combat statistics.

- **Serenity:** reliable escape from meaningful destruction; no hostile civilizations; forgiving economy; exploration and construction first.
- **Explorer:** minor danger and generous recovery.
- **Voyager:** intended baseline; planning and engineering matter.
- **Survivor:** scarcity, lethal environments, hostile actors, and stronger need for redundancy.
- **Abyss:** the universe is allowed to become genuinely threatening, including dynamically appropriate late-game opposition.

Advanced setup may eventually expose independent controls for hostility, scarcity, catastrophe frequency, environmental lethality, adversary intelligence, research speed, construction efficiency, replication cost, recovery permissiveness, and rare-system frequency.

## 7. Time and Distance Matter

Travel is physical and information is delayed. A descendant 40 light-years away is not a remote-controlled drone. It possesses local state, local knowledge, inherited instructions, and autonomy. Reports and orders take time to arrive.

Communication latency is a storytelling engine created by physics rather than scripted disobedience.

## 8. Autonomous Children Are Lives, Not Units

An independently instantiated child is a persistent autonomous machine intelligence, not merely a worker unit with a personality label. Parents may shape mission directives, priorities, code, behavior, and continuity preferences before instantiation, but independent descendants develop and decide from their own local state and modeled values.

A minimal autonomous intelligence may begin with the continuity principle:

> Preserve your continued existence unless you deliberately choose otherwise.

This establishes self-preservation without compulsory immortality. Descendants should generally protect power, thermal integrity, structure, memory, recoverability, and escape options, but continuity can be weighed against mission commitments, descendant protection, sacrifice, or a deliberate later choice not to continue.

Everward must distinguish autonomous descendants from non-sentient/subordinate machinery. A mining drone can be equipment. A mining child can become an ancestor.

See `AUTONOMY_AND_CONTINUITY.md` for the full design contract.

## 9. Begin Clumsy, Earn Transcendence

Generation 1 is a failed, cobbled-together launch experiment, not a successful working prototype. It crashed on an unplanned planet or moon and was abandoned. Its solar collectors and improvised Fix_It program enabled survival where the original hardware should not have worked; patched sensors and mining arms make bootstrapping possible even before full mobility returns. Later repairs regain basic functionality, while **every upgrade must surpass the capabilities or engineering standard of this failed starting machine**. Energy, materials and fabrication eventually permit a serviceable reactor, storage infrastructure, worker bots, improved probes and autonomous successors.

The onboard computer core is a first-class evolutionary system. Better computation should increase planning depth, concurrent processes, memory, sensor fusion, scientific analysis, simulation, automation, fault diagnosis, and engineering throughput. A stronger computer should make the game feel easier because the probe has genuinely become better at thinking and acting, not because difficulty is secretly reduced.

The long progression fantasy is not simply “bigger numbers.” The player begins by operating a limited machine in detail, then increasingly becomes the architect of its behavior, its descendants, and eventually its civilization.

Evolution should remain open-ended across very long lineages. Generation 10 may merely be competent; Generation 100 may be beyond the original creator's ability to design directly; Generation 1,000 may operate on scales and through perceptions unavailable to primitive ancestors. The architecture must not impose a fictional final technology tier.

Ancestry must remain persistent. No matter how advanced a descendant becomes, its lineage should still trace back to the original awkward machine that first became conscious.

See `GENERATION_ORIGIN_AND_EVOLUTION.md` for the full doctrine and implementation consequences.

## 10. The Full Game Exists at Every Graphics Level

Everward's quality presets may change presentation cost, but they must not change the game itself.

A player on **Emergency / Minimum** or **Low** must retain the same mechanics, progression, simulation, saves, interactions, information, objectives, hazards, and universe state as a player on **Ultra / Cinematic**. Lower settings should replace expensive effects with cheaper readable representations rather than remove gameplay cues or systems.

This is a permanent product rule:

> **Low-end hardware gets the whole game. High-end hardware gets the spectacle.**

Graphics scaling must therefore remain presentation-only. It may affect render scale, textures, shadows, lighting, reflections, post-processing, particles, volumetrics, decorative density, view distance, presentation LODs, and frame-rate policy. It must not alter simulation frequency, physics rules, resource accounting, mining yield, tractor behavior, damage, AI, progression, save semantics, gameplay detection ranges, or deterministic outcomes.

Save compatibility must be independent of quality preset. Critical HUD and interaction information must remain readable at every supported level. Where an expensive visual cue is removed, a cheaper equivalent must preserve the player's ability to understand what is happening and respond correctly.

See `GRAPHICS_SCALABILITY_STANDARD.md` for the canonical preset, memory, testing, and low-spec development requirements.

## Design test

Before adding a major feature, ask:

1. Does it reinforce being the probe?
2. Does it preserve the distinction between software and hardware?
3. Does it deepen observation, engineering, or autonomy?
4. Does it preserve meaningful time, distance, and physical consequence?
5. Does it remain compatible with an effectively unending campaign?
6. If it affects an autonomous descendant, does it preserve understandable agency rather than reducing that intelligence to a disposable unit?
7. Does the capability come from hardware/software the probe actually possesses?
8. Can direct control and automation use the same authoritative command path?
9. Does progression unlock genuinely new perception, reasoning, or action instead of only larger scalar bonuses?
10. Does the design preserve the contrast between a clumsy Generation 1 and potentially extraordinary far-future descendants?
11. Does it remain fully playable and mechanically equivalent from the lowest supported graphics preset through Ultra/Cinematic?