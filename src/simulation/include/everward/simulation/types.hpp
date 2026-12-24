#pragma once

#include "everward/simulation/science_knowledge.hpp"

#include <array>
#include <cmath>
#include <cstdint>
#include <map>
#include <string>

namespace everward::simulation {

struct Vector3d {
    double x{};
    double y{};
    double z{};
};

struct EulerAttitudeDegrees {
    double yaw{};
    double pitch{};
    double roll{};
};

// Engine-independent physical body used by the first Phase-2 contact solver.
// Bodies are intentionally simple spheres for this foundation slice. More
// detailed shape/mesh support can replace or extend this representation later
// without making Unreal Engine the owner of collision truth.
struct StaticSphereBody {
    std::string body_id;
    Vector3d center_m{};
    double radius_m{1.0};
    // Ground-truth material composition, if this body actually has a known
    // one (e.g. a mineable deposit). Empty for plain reference/navigation
    // bodies with no composition of interest. This is read-only ground truth
    // the science-knowledge layer may reveal once a scan earns it -- it is
    // never itself a statement of what the player currently knows.
    std::string material_id{};
    // Slice 12 ("resource/sample loop") "sampleable object/material": the
    // mass this body contributes to authoritative storage if a manipulator
    // arm collects it whole (see manipulator_collection.hpp), as opposed to
    // mining.hpp's repeated-cycle tool-beam extraction from a deposit. Zero
    // (default) means the body is not manipulator-collectible -- a plain
    // reference/navigation body or an ordinary mining deposit target, neither
    // of which are meant to be picked up and stowed in one action.
    double sample_mass_kg{0.0};
    // Authoritative inertial velocity for movable registered bodies; reference bodies default to rest.
    Vector3d velocity_mps{};
};

// Authoritative local-space contact samples for the Prime Generation-1 body.
// This is the first step away from the temporary 8 m bounding sphere. The
// samples deliberately approximate the long central hull plus the two broad
// radiator regions while remaining simple enough for deterministic swept
// sphere-vs-sphere contact tests in the engine-independent runtime.
//
// The figures come from the owner's canonical dimensions sheet
// (assets/reference/probe/gen1-prime/canonical/03_dimensions_and_scale.jpeg),
// which the owner confirmed on 2026-11-28 is the authority for proportions:
// 15.80 m overall length, 3.20 m maximum body width, 4.40 m radiator width.
// Before that the envelope spanned 12.85 m and 8.00 m, so the drawn probe and
// the collision hull disagreed by three metres of length -- the picture and
// the physics describing different machines. The manipulator arms are NOT in
// this envelope; they reach 7.80 m deployed and have their own contact model
// in manipulator_hull_contact.hpp.
struct ProbeCollisionSphereSample {
    Vector3d local_center_m{};
    double radius_m{1.0};
};

struct ProbeCompoundCollisionEnvelope {
    static constexpr std::size_t SampleCount = 12;

    // Where the deployable arrays ride, and which two samples represent them.
    static constexpr double kArrayStationM = -0.94;   // centre of the instrument payload truss
    static constexpr double kArrayOffsetM = 2.35;     // 2.35 + 1.00 radius = the sheet's 6.70 m height
    static constexpr std::size_t kArraySampleA = 3;
    static constexpr std::size_t kArraySampleB = 4;
    // Fixed, hull-bonded thermal radiators are distinct from solar collectors.
    // Keep their coarse collision spheres static while the solar motors move.
    static constexpr std::size_t kThermalRadiatorPortSample = 10;
    static constexpr std::size_t kThermalRadiatorStarboardSample = 11;

    std::array<ProbeCollisionSphereSample, SampleCount> samples{{
        // Forward optics and computation section; 6.55 + 1.35 puts the nose at 7.90 m.
        {{6.55, 0.0, 0.0}, 1.35},
        // Central hull. The 1.60 m radius is the sheet's 3.20 m maximum body width.
        {{0.0, 0.0, 0.0}, 1.60},
        // Aft propulsion section and engine; -6.40 - 1.50 puts the tail at -7.90 m, for 15.80 m overall.
        {{-6.40, 0.0, 0.0}, 1.50},
        // The two deployable arrays, AT REST. These two samples are the only ones that move: the arrays
        // turn about the long axis to follow the star, so set_array_gimbal() below rewrites them from the
        // live angle. At rest the arrays are top and bottom, per sheet DSRP-01 item 6 "RADIATOR ARRAY
        // ASSEMBLIES (x2) ... (TOP AND BOTTOM)" and key design note 2, which mounts them to the central
        // truss.
        //
        // The former port/starboard sphere samples now represent fixed THERMAL radiator hardware at
        // separate indices below; they must not be repurposed as moving solar panels. A probe whose
        // solar collectors turn needs their collision samples to turn too.
        //
        // Station -0.94 m is the centre of the instrument payload truss in this frame (simulation +x is
        // the game's -z). 2.35 + 1.00 gives the sheet's 6.70 m maximum height, which IS the array span.
        {{kArrayStationM, 0.0, kArrayOffsetM}, 1.00},
        {{kArrayStationM, 0.0, -kArrayOffsetM}, 1.00},
        // Overlapping axial samples bridge the solid module stack without
        // extending the canonical nose, tail or radiator bounds.
        // Narrow forward spine: preserve clearance around the deployed arm
        // pivots while overlapping along the longitudinal axis.
        {{2.20, 0.0, 0.0}, 0.90},
        {{3.30, 0.0, 0.0}, 0.90},
        {{4.40, 0.0, 0.0}, 0.90},
        {{-2.20, 0.0, 0.0}, 1.35},
        {{-4.40, 0.0, 0.0}, 1.35},
        // The Gen-1 THERMAL radiator fans stay fixed on port and starboard
        // faces, separate from the dorsal/ventral SOLAR collectors. Restore
        // their original collision protection instead of repurposing those
        // spheres for moving solar panels. `_sim_to_godot(x,y,z)=(y,z,-x)`
        // maps these to Godot (-1.20,0,3.30) and (+1.20,0,3.30), within
        // 0.10 m of the fallback fan pivots in probe_mark1.gd. These are
        // coarse hub spheres, not a final swept collision mesh for fan fins.
        {{-3.30, -1.20, 0.0}, 1.00},
        {{-3.30, 1.20, 0.0}, 1.00},
    }};

    // Put the array samples where the arrays actually are.
    //
    // Only the POSITIONS move. The arrays ride a collar that turns about the long axis, so the gimbal
    // angle carries them round the hull; the tilt axis pitches each panel on its own mount and barely
    // shifts its centre, so a sphere approximation ignores it. The spheres stay the same size: turning an
    // array does not change how big it is.
    //
    // A gimbal of zero leaves them top and bottom, which is the rest pose on the sheet.
    // AGREED CROSS-AGENT OBSERVABLE, settled with the Godot side on 2026-11-29 (mailbox seq 1047/1049):
    //
    //     at gimbal 0      the dorsal array is ABOVE the hull (+z) and the ventral BELOW (-z)
    //     at gimbal +pi/2  the dorsal array is to PORT
    //
    // Port is -y in this frame. The renderer measured the same thing on the real GLB -- dorsal hub
    // (0, +1.15, 0) moving to (-1.15, 0, 0) -- and the two agree, which is the point of stating it as an
    // observable rather than as a matrix.
    //
    // It is stated this way because the frames are related by a REFLECTION, not a rotation. The game's
    // _sim_to_godot(x, y, z) = (y, z, -x) has determinant -1, so a positive rotation here is a NEGATIVE
    // visual rotation there, and a matrix agreed in a document would not have caught that. Both sides
    // now test this one observable, so an inverted adapter fails on both sides at once instead of
    // looking correct on each side separately.
    void set_array_gimbals(double dorsal_rad, double ventral_rad) noexcept {
        // Two motors, two angles. The arrays are independently replaceable hardware, so one can be
        // jammed, unpowered or removed while the other keeps tracking -- a single shared angle would
        // quietly hide that, and the collision samples would describe a probe that does not exist.
        if (std::isfinite(dorsal_rad)) {
            samples[kArraySampleA].local_center_m = {
                kArrayStationM, -std::sin(dorsal_rad) * kArrayOffsetM,
                std::cos(dorsal_rad) * kArrayOffsetM};
        }
        if (std::isfinite(ventral_rad)) {
            // The ventral array rests at the opposite pole, so its own zero is half a turn round.
            samples[kArraySampleB].local_center_m = {
                kArrayStationM, std::sin(ventral_rad) * kArrayOffsetM,
                -std::cos(ventral_rad) * kArrayOffsetM};
        }
    }

    // What is left of the opening wreck: a fragment about 2.2 m square and 3.8 m tall
    // (awakening_wreck_power.glb), as three stacked spheres. Every sample is used, so
    // no canonical hull or array sphere is left behind.
    void set_opening_fragment() noexcept {
        for (std::size_t i=0; i<SampleCount; ++i)
            samples[i]={{0.09,-0.20,0.20+0.93*static_cast<double>(i%3)},1.00};
    }

    void set_array_gimbal(double gimbal_rad) noexcept { set_array_gimbals(gimbal_rad, gimbal_rad); }
};

struct ProbeStateSnapshot {
    std::string probe_id{"EV-0001"};
    std::uint32_t generation{1};
    Vector3d position_m{};
    Vector3d velocity_mps{};
    // Authoritative Generation-1 attitude. Euler angles are sufficient for
    // the current deterministic command-driven embodiment pass; a future
    // rigid-body flight model may replace the representation behind this
    // read model without moving mechanical truth into Unreal.
    EulerAttitudeDegrees attitude_degrees{};
    double mass_kg{2500.0};

    // Authoritative shape description. ProbeRuntime's swept-contact solver
    // (see software_policy.hpp) sweeps these local-space samples,
    // rotated by attitude_degrees, against physical bodies instead of one
    // oversized bounding sphere.
    ProbeCompoundCollisionEnvelope compound_collision_envelope{};

    // Legacy single-sphere radius. The swept-contact solver no longer
    // consumes this value; it is retained only as a coarse diagnostic/
    // telemetry figure (e.g. the existing Unreal collision-envelope display)
    // until presentation-side consumers migrate to the compound envelope.
    double collision_envelope_radius_m{8.0};
    bool has_contact_history{false};
    std::string last_contact_body_id{};
    Vector3d last_contact_point_m{};
    Vector3d last_contact_surface_normal{};
    Vector3d last_contact_relative_velocity_mps{};
    double last_contact_normal_speed_mps{0.0};
    std::int64_t last_contact_tick{0};

    double stored_energy_j{5.0e8};
    double energy_capacity_j{1.0e9};
    // Constant passive power supply applied every fixed step alongside
    // allocated consumption (see integrate_energy_balance() in core.hpp).
    // This models an RTG-style (radioisotope thermoelectric generator)
    // source rather than solar: solar generation would need the
    // star-distance/irradiance model that does not exist yet, while a
    // constant baseline is the self-contained addition available today.
    // Defaults to 0.0 so a bare, engine-neutral SimulationCore() keeps an
    // exact, generation-free energy/timing baseline.
    double energy_generation_w{0.0};
    // Set once stored_energy_j transitions from having stored energy to
    // having none, and cleared again once a net-positive energy balance
    // recharges it back above zero.
    bool is_energy_depleted{false};
    double temperature_k{293.15};
    double thermal_capacity_j_per_k{2.5e6};
    double ambient_temperature_k{293.15};
    double passive_cooling_w_per_k{2.0};
    double max_operating_temperature_k{373.15};
    bool is_overheated{false};
    double storage_used_kg{0.0};
    double storage_capacity_kg{500.0};
    // Per-material breakdown of storage_used_kg by material_id (e.g.
    // "raw_regolith"). The sum of values must always equal storage_used_kg;
    // SimulationCore::add_stored_material_kg()/consume_stored_material_kg()
    // are the sole mutation boundary that keeps this invariant, the same way
    // storage_used_kg itself is never touched outside those methods. A
    // std::map (rather than unordered_map) keeps save serialization and any
    // future inventory readout deterministically ordered by material_id.
    // Save data captured before this field existed has no entry here; see
    // save_data.hpp's material_inventory_kg deserialization for how a
    // pre-existing storage_used_kg is inferred into this breakdown.
    std::map<std::string, double> material_inventory_kg{};
    // Slice 11 ("Science as gameplay") foundation: per-target accumulated
    // knowledge from observation, keyed by target_id. science_knowledge.hpp
    // is the engine-independent read/mutate model; SimulationCore's
    // integrate_scan() is the sole authoritative accumulation point (see its
    // observe_active_scan_progress()), the same way material_inventory_kg
    // above is only ever mutated through add/consume_stored_material_kg().
    // A std::map keeps save serialization deterministically ordered by
    // target_id. Absent for any target never observed, and absent entirely
    // on saves captured before this field existed (see save_data.hpp).
    std::map<std::string, TargetKnowledgeState> target_knowledge{};
    bool can_scan{true};
    bool can_thrust{true};
    // Independent hardware-operational state for each power subsystem.
    bool sensors_operational{true};
    bool propulsion_operational{true};
    bool computation_operational{true};
    bool thermal_operational{true};
    bool is_scanning{false};
    std::string active_scan_target_id{};
    double scan_remaining_s{0.0};
    double power_capacity_w{750.0};
    double power_allocated_sensors_w{0.0};
    double power_allocated_propulsion_w{0.0};
    double power_allocated_computation_w{0.0};
    double power_allocated_thermal_w{0.0};
    double awakening_collector_peak_w{0.0};
    double awakening_fan_peak_w{0.0}; // the refitted fan array, 0 until it is cast
    double awakening_drive_force_n{0.0};
    bool awakening_fragment_v1{false}; // persisted fixed opening energy profile
};

enum class PowerSubsystem {
    Sensors,
    Propulsion,
    Computation,
    Thermal
};

enum class DomainEventType {
    SimulationAdvanced,
    ScanStarted,
    ScanCompleted,
    ScanCancelled,
    PowerAllocationChanged,
    SubsystemOperationalStateChanged,
    EnergyDepleted,
    EnergyRestored,
    OverheatStarted,
    OverheatEnded,
    PolicyChanged,
    PolicyRuleTriggered,
    PolicyActionRejected,
    AttitudeChanged,
    ManeuverStarted,
    ManeuverCompleted,
    Contact,
    MaterialStored,
    MaterialConsumed,
    EnergyConsumed
};

struct DomainEvent {
    std::int64_t tick{};
    DomainEventType type{DomainEventType::SimulationAdvanced};
    std::string detail;
};

} // namespace everward::simulation
