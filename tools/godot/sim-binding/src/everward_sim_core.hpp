#pragma once
// Engine-independent core of the Godot binding (Godot path G1). It owns the real Everward simulation
// objects and exposes the few operations the binding spike needs. The GDExtension wrapper and the plain
// C++ reference program both use this file, so a parity check compares Godot's results with native ones.
//
// Mining follows the Unreal adapter's bridge (ProbeMiningBridge.cpp): a fresh MiningSystem is built for each
// attempt from the deposit's current remaining mass, and the runtime's storage_used_kg is the single storage
// account. (MiningSystem also counts what it extracted; keeping one alive across attempts would count cargo
// twice.) Every operation that can see bad input returns a failure instead of throwing into the engine.

#include "everward/simulation/tow.hpp"
#include "everward/simulation/old_wrecks.hpp"
#include "everward/simulation/ascent.hpp"
#include "everward/simulation/hand_drill.hpp"
#include "everward/simulation/free_flight.hpp"
#include "everward/simulation/first_loop_controls.hpp"
#include "everward/simulation/input_binding.hpp"
#include "everward/simulation/compound_contact.hpp"
#include "everward/simulation/fix_it.hpp"
#include "everward/simulation/solar_power.hpp"
#include "everward/simulation/manipulator_hull_contact.hpp"
#include "everward/simulation/manipulator_path_planner.hpp"
#include "everward/simulation/carried_sample.hpp"
#include "everward/simulation/manipulator_grasp.hpp"
#include "everward/simulation/mining.hpp"
#include "everward/simulation/material_research_questions.hpp"
#include "everward/simulation/mining_staging.hpp"
#include "everward/simulation/save_data.hpp"
#include "everward/simulation/first_successor.hpp"
#include "everward/simulation/own_flight.hpp"
#include "everward/simulation/great_visit.hpp"

#include <bit>
#include <algorithm>
#include <array>
#include <set>
#include <cctype>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <limits>
#include <numbers>
#include <exception>
#include <functional>
#include <map>
#include <optional>
#include <string>
#include <utility>
#include <vector>

namespace everward::binding {

using namespace everward::simulation;

struct MineResult {
    bool accepted{false};
    double extracted_kg{0.0};
    double remaining_kg{0.0};
    double tool_gap_m{0.0};
    int arm{0};
    std::string material_id;
    std::string reason;
};

// G3: a mineable deposit placed in the world (a registered static body plus its resource record).
struct WorldDeposit {
    ResourceDeposit deposit;
    double extracted_kg{0.0};
    bool surveyed{false};
};

struct StagingPlan {
    bool has_solution{false};
    Vector3d probe_position{};
    ManipulatorArmAngles angles{};
    double tool_gap_m{0.0};
};

// Fix_It as the Unreal FixItRuntimeActor runs it: replan when idle, start a Repair decision only when stored
// material and energy cover it, advance the executor, wait (never run) when short.
struct FixItInfo {
    bool enabled{false};
    std::string state{"off"};     // off, monitor, waiting, repairing
    std::string stage;
    std::string subsystem;
    std::string reason;
    double progress{0.0};
    double material_required_kg{0.0};
    double material_consumed_kg{0.0};
    double last_completed_material_consumed_kg{0.0};
    // Every kilogram Fix_It has taken from storage since it was enabled (completed and active repairs), measured as
    // the storage debit of each executor step.
    double total_material_consumed_kg{0.0};
    double energy_required_j{0.0};
    double energy_consumed_j{0.0};
    double target_integrity{0.0};
    std::string last_event;
};

struct ArmInfo {
    bool deployed{false};
    bool deploying{false};
    bool stowing{false};
    bool tool_attached{false};
    bool accepts_joint_commands{false};
    double deployment_fraction{0.0};
    ManipulatorArmAngles angles{};
    ManipulatorArmAngles commanded{};
};

class SimCore {
public:
    // The Unreal adapter's fixed step (ProbeSimulationAdapter.h FixedStepTicks): wall time is accumulated and the
    // runtime and the manipulator rig advance together in whole steps of this size, so the arm path planner's
    // frame time matches the follower's exactly.
    static constexpr std::int64_t kFixedStepTicks = 16667;

    SimCore() { reset(); }
    // The rig's collision guard reads this object's runtime, so a SimCore is never copied or moved.
    SimCore(const SimCore&) = delete;
    SimCore& operator=(const SimCore&) = delete;

    void reset() {
        acquisition_target_.clear();
        released_specimen_.clear();
        specimen_receipts_.clear();
        experimental_cells_.clear();
        pending_specimen_receipt_.reset();
        campaign_optical_lot_.clear();
        phase_cycle_.reset();
        tray_job_.reset();
        ground_trial_ticks_=0;
        ground_trial_target_x_.reset();
        ground_turn_=false;
        ground_free_=false;
        ground_turn_target_.reset();
        last_ground_result_.clear();
        outcrop_cut_.reset();
        hand_.let_go();
        last_hand_ = {};
        last_outcrop_result_.clear();
        caches_.clear();
        stations_.clear();
        bots_.clear(); team_ = {};
        fabricators_.clear();
        furnace_built_.reset();
        furnace_loads_.clear();
        salvage_={};
        recycler_={}; recycler_status_.clear();
        lab_={}; lab_status_.clear();
        neighbour_={}; company_near_=false; company_study_=1.0;
        tender_.reset();
        flyer_.reset();
        departure_.reset();
        free_flight_.reset();
        docking_=latched_=false; hauler_={}; weld_s_=0.0; ship_.reset(); rock_found_=false; dock_={}; works_={}; voyage_={}; wrecks_={}; ring_holds_=false; wreck_lamp_={}; world_={}; world_now_={}; world_eye_={}; world_looking_=false; worlds_={}; stars_={}; new_now_={}; new_eye_={}; legacy_.reset(); digger_.reset(); tug_.reset(); own_wheel_.reset(); station_=false;
        runtime_.set_above_night(false);
        runtime_.set_stern_fan_w(0.0);
        readings_.clear();
        upgrades_.clear();
        casting_ = false;
        refining_ = false;
        separation_input_j_ = 0;
        release_campaign_crusher();
        runtime_ = DamageAwareProbeRuntime::make_canonical_ev0001();
        rig_ = ManipulatorRig(collision_guard());
        deposit_remaining_kg_ = 0.0;
        extracted_kg_ = 0.0;
        has_deposit_ = false;
        deposits_.clear();
        pending_contacts_ = 0;
        accumulator_ticks_ = 0;
        fix_it_enabled_ = false;
        research_lab_ = PrimitiveMaterialLab{};
        research_bench_ = false;
        specimen_research_preview_ = false;
        preview_sample_delivered_ = false;
        preview_crusher_seated_ = false;
        preview_crusher_load_step_ = 0;
        fix_it_running_ = false;
        fix_it_waiting_ = false;
        fix_it_repair_ = FixItRepairExecutor{};
        fix_it_last_completed_material_consumed_kg_ = 0.0;
        fix_it_total_material_consumed_kg_ = 0.0;
        fix_it_last_decision_.reset();
        fix_it_last_event_.clear();
        fix_it_events_.clear();
        universe_seed_ = 0;
        generation_algorithm_version_ = 1;
        generated_regions_.clear();
    }

    // Commands return false for input the simulation rejects; no exception ever leaves this class.
    bool advance_ticks(std::int64_t wall_ticks) {
        if (wall_ticks < 0) return false;
        try {
            accumulator_ticks_ += wall_ticks;
            while (accumulator_ticks_ >= kFixedStepTicks) {
                const bool trial=ground_trial_ticks_>0;
                if (trial) use_drive_envelope();
                if (trial && ground_free_) advance_ground_drive();
                else if (trial && ground_turn_) advance_ground_turn();
                else if (trial) {
                    const double dt=double(kFixedStepTicks)/SimulationClock::TicksPerSecond;
                    const double next=ground_trial_direction_*std::min(0.05,std::abs(ground_speed())+ground_accel(ground_trial_direction_)*dt);
                    roll(next,dt);
                }
                const auto before_contact=runtime_.snapshot().last_contact_tick;
                if (hop_) steer_hop();
                runtime_.advance_wall_ticks(kFixedStepTicks);
                if (hop_) follow_hop(runtime_.snapshot().last_contact_tick!=before_contact);
                if (ground_trial_ticks_>0) {
                    ground_trial_ticks_-=kFixedStepTicks;
                    // A targeted pulse (José) brakes once it reaches its stop point.
                    const bool arrived=ground_trial_target_x_ &&
                        ground_offset_to(*ground_trial_target_x_)*ground_trial_direction_<=kGroundTargetStopM;
                    if (ground_trial_ticks_<=0 || arrived || (!ground_turn_ && runtime_.snapshot().last_contact_tick!=before_contact) ||
                        !runtime_.set_opening_ground_velocity(ground_speed())) {
                        const bool hit=ground_free_ && runtime_.snapshot().last_contact_tick!=before_contact;
                        stop_ground_trial();
                        if (hit) last_ground_result_="Stopped against "+runtime_.snapshot().last_contact_body_id+". Back up, or turn and go round.";
                    }
                }
                rig_.advance(static_cast<double>(kFixedStepTicks) / SimulationClock::TicksPerSecond);
                for (auto id : {ManipulatorArmId::Port,ManipulatorArmId::Starboard}) {
                    if (!rig_.arm(id).grasped_target_body_id.empty() &&
                        (!make_preview_payload_guard(runtime_,rig_)(id,rig_.arm(id).deployment_fraction,rig_.arm(id).angles) ||
                         !sync_carried_sample(runtime_,rig_,id))) {
                        // Leave the specimen at its last valid registered position.
                        begin_specimen_withdrawal(id);
                    }
                }
                finish_specimen_withdrawal();
                advance_phase_cycle(static_cast<double>(kFixedStepTicks)/SimulationClock::TicksPerSecond);
                advance_tray_job(static_cast<double>(kFixedStepTicks)/SimulationClock::TicksPerSecond);
                advance_bulk_degas(static_cast<double>(kFixedStepTicks)/SimulationClock::TicksPerSecond);
                advance_strip(static_cast<double>(kFixedStepTicks)/SimulationClock::TicksPerSecond);
                advance_outcrop_cut();
                weather_outcrops();
                advance_propellant_run();
                advance_laboratory();
                advance_recycler(static_cast<double>(kFixedStepTicks)/SimulationClock::TicksPerSecond);
                advance_worker_bots();
                advance_tender();
                advance_flyer();
                advance_free_flight();
                advance_hauler();
                if (fix_it_enabled_) advance_fix_it(static_cast<double>(kFixedStepTicks) / SimulationClock::TicksPerSecond);
                accumulator_ticks_ -= kFixedStepTicks;
                consume_events();
            }
            return true;
        } catch (const std::exception&) {
            return false;
        }
    }
    [[nodiscard]] std::int64_t tick() const { return runtime_.tick(); }
    bool set_velocity(double x, double y, double z) {
        if (in_flight()) return false;   // the hop guidance owns velocity until touchdown
        if ((preview_crusher_seated_ || !campaign_crusher_lot_.empty()) && (x != 0 || y != 0 || z != 0)) return false;
        if ((holding_specimen() || !released_specimen_.empty() || !acquisition_target_.empty()) && (x != 0 || y != 0 || z != 0)) return false;
        if (!std::isfinite(x) || !std::isfinite(y) || !std::isfinite(z)) return false;
        try {
            runtime_.set_velocity_mps({x, y, z});
            return true;
        } catch (const std::exception&) {
            return false;
        }
    }
    [[nodiscard]] Vector3d position() const { return runtime_.snapshot().position_m; }
    [[nodiscard]] Vector3d velocity() const { return runtime_.snapshot().velocity_mps; }
    [[nodiscard]] EulerAttitudeDegrees attitude() const { return runtime_.snapshot().attitude_degrees; }

    // G2 flight: turn the probe, and change velocity in the probe's own frame (x forward, y right, z up).
    bool adjust_attitude(double yaw, double pitch, double roll) {
        if ((preview_crusher_seated_ || !campaign_crusher_lot_.empty()) && (yaw != 0 || pitch != 0 || roll != 0)) return false;
        if ((holding_specimen() || !released_specimen_.empty() || !acquisition_target_.empty()) && (yaw != 0 || pitch != 0 || roll != 0)) return false;
        if (!std::isfinite(yaw) || !std::isfinite(pitch) || !std::isfinite(roll)) return false;
        try {
            runtime_.adjust_attitude_degrees({yaw, pitch, roll});
            return true;
        } catch (const std::exception&) {
            return false;
        }
    }
    bool adjust_local_velocity(double x, double y, double z) {
        if ((preview_crusher_seated_ || !campaign_crusher_lot_.empty()) && (x != 0 || y != 0 || z != 0)) return false;
        if ((holding_specimen() || !released_specimen_.empty() || !acquisition_target_.empty()) && (x != 0 || y != 0 || z != 0)) return false;
        if (!std::isfinite(x) || !std::isfinite(y) || !std::isfinite(z)) return false;
        try {
            runtime_.adjust_local_velocity_mps({x, y, z});
            return true;
        } catch (const std::exception&) {
            return false;
        }
    }

    // Static sphere bodies the probe can collide with (rocks, boulders). The simulation owns contact.
    // Explicit preview ABI: not enabled in the production player scene.
    // A held sample is authoritative runtime state, never a GDScript inventory.
    bool add_specimen(const std::string& id, double x, double y, double z,
                      double radius, const std::string& lot, double mass) {
        if (specimen_research_preview_ || research_bench_) return false;
        if (lot.starts_with("campaign-fragments:") || lot.starts_with("campaign-cast:") || refinement_reserved(lot) || tray_reserved(lot) || link_reserved(lot) || battery_reserved(lot) || solar_reserved(lot) || fragment_screen_reserved(lot) || specimen_identity_used(id,lot)) return false;
        if (id.empty() || lot.empty() || find_body(id) || deposits_.count(id) ||
            !std::isfinite(x) || !std::isfinite(y) || !std::isfinite(z) ||
            !std::isfinite(radius) || radius <= 0 ||
            !std::isfinite(mass) || mass <= 0) return false;
        try {
            runtime_.add_static_sphere_body({id,{x,y,z},radius,lot,mass});
            return true;
        } catch (const std::exception&) { return false; }
    }

    [[nodiscard]] std::string held_specimen(int arm) const {
        const auto id = arm_id(arm);
        return id ? rig_.arm(*id).grasped_target_body_id : std::string{};
    }

    // Explicit gripper approach: only one named, stationary specimen and
    // one deployed, untooled arm may use the gripper capture aperture.
    bool begin_specimen_acquisition(int arm,const std::string& target) {
        const auto id=arm_id(arm);
        const auto b=find_body(target);
        if (!id || !b || research_bench_ || !campaign_crusher_lot_.empty() || holding_specimen() ||
            !released_specimen_.empty() || !acquisition_target_.empty() ||
            b->material_id.empty() || !std::isfinite(b->sample_mass_kg) || b->sample_mass_kg<=0 ||
            !std::isfinite(b->radius_m) || b->radius_m<=0 || b->radius_m>kIntakeCaptureRadiusM ||
            contact_dot(b->velocity_mps,b->velocity_mps)>1e-12 ||
            contact_dot(runtime_.snapshot().velocity_mps,runtime_.snapshot().velocity_mps)>1e-12)
            return false;
        const auto& a=rig_.arm(*id);
        if (!a.is_deployed || a.is_deploying || a.is_stowing || a.tool_attached) return false;
        acquisition_target_=target;
        acquisition_arm_=*id;
        return true;
    }

    bool cancel_specimen_acquisition(int arm) {
        const auto id=arm_id(arm);
        if (!id || acquisition_target_.empty() || *id!=acquisition_arm_) return false;
        // If the aperture already surrounds the sample, use the same
        // monotonic separation guard as a release; never drop the exemption
        // while overlapping and strand the arm.
        released_specimen_=std::move(acquisition_target_);
        acquisition_target_.clear();
        released_arm_=*id;
        finish_specimen_withdrawal();
        return true;
    }

    bool grasp_specimen(int arm, const std::string& target) {
        const auto id = arm_id(arm);
        const auto b = find_body(target);
        if (!acquisition_target_.empty() && (!id || *id!=acquisition_arm_ || target!=acquisition_target_)) return false;
        if (!id || !b || research_bench_ || !campaign_crusher_lot_.empty() || b->sample_mass_kg <= 0 ||
            b->radius_m > kIntakeCaptureRadiusM || !released_specimen_.empty() || !held_specimen(0).empty() ||
            !held_specimen(1).empty()) return false;
        const auto& state = rig_.arm(*id);
        if (!state.is_deployed || state.is_deploying || state.is_stowing ||
            state.tool_attached) return false;
        // Keep this first slice stationary and require actual gripper alignment,
        // not the historical two-metre reach envelope alone.
        const auto& snap = runtime_.snapshot();
        if (contact_dot(snap.velocity_mps,snap.velocity_mps) > 1e-12 ||
            contact_dot(b->velocity_mps,b->velocity_mps) > 1e-12) return false;
        const auto w = arm_points(arm).at(2);
        const auto delta = contact_subtract(w,b->center_m);
        if (contact_dot(delta,delta) > 0.0009) return false;
        try {
            auto staged = rig_;
            if (!attempt_grasp_selected_target(staged,*id,
                    ProbeWorldPose{snap.position_m,snap.attitude_degrees},
                    runtime_.static_bodies(),target)) return false;
            const auto guard = make_preview_payload_guard(runtime_,staged);
            if (!guard(*id,state.deployment_fraction,state.angles)) return false;
            // Capture the source before the gripper moves the world body.
            std::optional<SpecimenProvenance> receipt;
            if (!specimen_research_preview_) {
                if (specimen_identity_used(target,b->material_id,true)) return false;
                receipt = SpecimenProvenance{b->material_id,target,b->center_m,runtime_.tick(),0,arm,b->sample_mass_kg,b->radius_m};
                const auto fragment = campaign_fragment_lot(b->material_id);
                if (b->material_id.starts_with("campaign-fragments:") || specimen_identity_used("",fragment)) return false;
                receipt->mechanical_model_version = 1;
            }
            runtime_.update_static_sphere_body_velocity(target,{});
            runtime_.update_static_sphere_body_position(target,w);
            rig_ = std::move(staged);
            pending_specimen_receipt_ = std::move(receipt);
            campaign_optical_lot_.clear();
            acquisition_target_.clear();
            return true;
        } catch (const std::exception&) { return false; }
    }

    [[nodiscard]] std::optional<std::vector<ManipulatorArmAngles>> plan_specimen_delivery(int arm) const {
        const auto id = arm_id(arm);
        if (!id) return std::nullopt;
        try {
            JointPathOptions options;
            options.frame_seconds = static_cast<double>(kFixedStepTicks)/SimulationClock::TicksPerSecond;
            const auto& a = rig_.arm(*id);
            if (a.grasped_target_body_id.empty() || !a.is_deployed ||
                a.is_deploying || a.is_stowing) return std::nullopt;
            return plan_collision_free_joint_path(*id,a.deployment_fraction,a.angles,
                kIntakeDeliveryPose,make_preview_payload_guard(runtime_,rig_),options);
        } catch (const std::exception&) { return std::nullopt; }
    }

    bool deliver_specimen(int arm) {
        const auto id = arm_id(arm);
        if (!id || held_specimen(arm).empty()) return false;
        const auto& a = rig_.arm(*id);
        if (!make_preview_payload_guard(runtime_,rig_)(*id,a.deployment_fraction,a.angles))
            return false;
        const bool research_sample = specimen_research_preview_ && held_specimen(arm) == "preview-specimen";
        try {
            auto next = specimen_receipts_;
            auto next_lab = research_lab_;
            if (!specimen_research_preview_) {
                if (!pending_specimen_receipt_ || pending_specimen_receipt_->source_body_id != held_specimen(arm) ||
                    pending_specimen_receipt_->arm != arm ||
                    specimen_identity_used(held_specimen(arm),pending_specimen_receipt_->lot_id,true)) return false;
                auto receipt = *pending_specimen_receipt_;
                receipt.delivery_tick = runtime_.tick();
                if (!next.emplace(receipt.lot_id,receipt).second) return false;
                next_lab.register_sample(campaign_profile(receipt));
            }
            const bool delivered = deliver_grasped_sample_to_intake(rig_,runtime_,*id,
                preview_intake_socket(*id,true)).has_value();
            if (!delivered) return false;
            specimen_receipts_ = std::move(next);
            research_lab_ = std::move(next_lab);
            pending_specimen_receipt_.reset();
            if (research_sample) preview_sample_delivered_ = true;
            return true;
        } catch (const std::exception&) { return false; }
    }

    bool release_specimen(int arm) {
        const auto id = arm_id(arm);
        if (!id || held_specimen(arm).empty()) return false;
        try { begin_specimen_withdrawal(*id); return true; }
        catch (const std::exception&) { return false; }
    }

    bool add_sphere_body(const std::string& id, double x, double y, double z, double radius) {
        for (const auto& [lot,r] : specimen_receipts_) if (r.source_body_id == id) return false;
        if (id.empty() || !std::isfinite(x) || !std::isfinite(y) || !std::isfinite(z) || !std::isfinite(radius) ||
            radius <= 0.0) {
            return false;
        }
        try {
            StaticSphereBody body;
            body.body_id = id;
            body.center_m = {x, y, z};
            body.radius_m = radius;
            runtime_.add_static_sphere_body(body);
            return true;
        } catch (const std::exception&) {
            return false;
        }
    }
    void clear_bodies() noexcept { if (!holding_specimen() && released_specimen_.empty() && acquisition_target_.empty()) runtime_.clear_static_bodies(); }
    // G07: a body that moves by itself (a tractor target, debris). The simulation advances it every step and sweeps it
    // against the probe, unlike move_sphere_body, which teleports it between steps.
    bool set_sphere_body_velocity(const std::string& id, double x, double y, double z) {
        if ((!acquisition_target_.empty() && id == acquisition_target_) || (!released_specimen_.empty() && id == released_specimen_) || (holding_specimen() && (id == held_specimen(0) || id == held_specimen(1)))) return false;
        if (id.empty() || !std::isfinite(x) || !std::isfinite(y) || !std::isfinite(z) || !find_body(id)) return false;
        try {
            runtime_.update_static_sphere_body_velocity(id, {x, y, z});
            return true;
        } catch (const std::exception&) {
            return false;
        }
    }
    struct HullSample {
        Vector3d center;
        double radius;
    };
    // G07: the probe's authoritative compound collision envelope placed at its current pose (world centres and radii),
    // the geometry contact is decided with.
    [[nodiscard]] std::vector<HullSample> hull_samples() const {
        const auto& s = runtime_.snapshot();
        std::vector<HullSample> out;
        for (const ProbeCollisionSphereSample& sample : s.compound_collision_envelope.samples) {
            out.push_back({contact_add(s.position_m, rotate_local_contact_offset(sample.local_center_m, s.attitude_degrees)),
                           sample.radius_m});
        }
        return out;
    }
    // Moves a registered body (used for terrain proxy spheres that follow the ground under the probe).
    bool move_sphere_body(const std::string& id, double x, double y, double z) {
        if ((!acquisition_target_.empty() && id == acquisition_target_) || (!released_specimen_.empty() && id == released_specimen_) || (holding_specimen() && (id == held_specimen(0) || id == held_specimen(1)))) return false;
        if (id.empty() || !std::isfinite(x) || !std::isfinite(y) || !std::isfinite(z)) return false;
        bool known = false;  // the simulation ignores unknown ids silently; report them instead
        for (const StaticSphereBody& body : runtime_.static_bodies()) known = known || body.body_id == id;
        if (!known) return false;
        try {
            runtime_.update_static_sphere_body_position(id, {x, y, z});
            return true;
        } catch (const std::exception&) {
            return false;
        }
    }

    struct ContactInfo {
        bool has_contact{false};
        std::string body_id;
        Vector3d point{};
        Vector3d normal{};
        double normal_speed{0.0};
        std::int64_t tick{0};
    };
    [[nodiscard]] ContactInfo last_contact() const {
        const auto& s = runtime_.snapshot();
        return ContactInfo{s.has_contact_history, s.last_contact_body_id, s.last_contact_point_m,
                           s.last_contact_surface_normal, s.last_contact_normal_speed_mps, s.last_contact_tick};
    }
    // Returns how many contact events the simulation raised since the last call.
    int drain_contact_events() {
        consume_events();
        const int contacts = pending_contacts_;
        pending_contacts_ = 0;
        return contacts;
    }

    // ------------------------------------------------------------------ G3 first loop
    // A deposit in the world: a static body the probe collides with, and the resource it holds.
    bool add_deposit(const std::string& id, double x, double y, double z, double radius, const std::string& material_id,
                     const std::string& display_name, double remaining_kg, double kg_per_cycle) {
        if (specimen_research_preview_ && (id == "preview-specimen" || material_id == "opaque-preview-lot" || material_id == "opaque-preview-lot-F")) return false;
        if (is_outcrop_material(material_id) && !registering_outcrop_) return false;
        if (material_id.starts_with("campaign-fragments:") || material_id.starts_with("campaign-cast:") || refinement_reserved(material_id) || tray_reserved(material_id) || link_reserved(material_id) || battery_reserved(material_id) || solar_reserved(material_id) || fragment_screen_reserved(material_id) || specimen_receipts_.contains(material_id)) return false;
        for (const auto& b : runtime_.static_bodies()) if (b.sample_mass_kg > 0 && b.material_id == material_id) return false;
        if (id.empty() || material_id.empty() || deposits_.count(id) != 0 || !std::isfinite(remaining_kg) ||
            remaining_kg < 0.0 || !std::isfinite(kg_per_cycle) || kg_per_cycle <= 0.0) {
            return false;
        }
        if (!add_sphere_body(id, x, y, z, radius)) return false;
        WorldDeposit d;
        d.deposit.body = find_body(id).value();
        d.deposit.body.material_id = material_id;
        d.deposit.material_id = material_id;
        d.deposit.display_name = display_name.empty() ? material_id : display_name;
        d.deposit.remaining_kg = remaining_kg;
        d.deposit.extraction_kg_per_cycle = kg_per_cycle;
        deposits_.emplace(id, d);
        return true;
    }
    [[nodiscard]] bool is_surveyed(const std::string& id) const {
        const auto it = deposits_.find(id);
        return it != deposits_.end() && it->second.surveyed;
    }
    [[nodiscard]] double world_deposit_remaining_kg(const std::string& id) const {
        const auto it = deposits_.find(id);
        return it == deposits_.end() ? -1.0 : it->second.deposit.remaining_kg;
    }

    bool start_scan(const std::string& target_id, double duration_s) {
        last_scan_refusal_.clear();
        if (target_id.empty() || !std::isfinite(duration_s) || duration_s <= 0.0) {
            last_scan_refusal_ = "invalid scan request";
            return false;
        }
        try {
            runtime_.start_scan(target_id, duration_s);
            return true;
        } catch (const std::exception& e) {
            last_scan_refusal_ = e.what();  // e.g. the sensor-power guidance (G09)
            return false;
        }
    }
    [[nodiscard]] const std::string& last_scan_refusal() const { return last_scan_refusal_; }

    // ------------------------------------------------------------------ power and software policy (#378 G09)
    // Subsystems: 0 sensors, 1 propulsion, 2 computation, 3 thermal. Lowering sensors below the scan floor during a
    // scan cancels it (the simulation's rule).
    bool allocate_power(int subsystem, double watts) {
        const auto s = power_subsystem(subsystem);
        if (!s || !std::isfinite(watts) || watts < 0.0) return false;
        try {
            runtime_.allocate_power(*s, watts);
            return true;
        } catch (const std::exception&) {
            return false;
        }
    }
    [[nodiscard]] std::vector<double> power_allocations() const {
        const auto& s = runtime_.snapshot();
        return {s.power_allocated_sensors_w, s.power_allocated_propulsion_w, s.power_allocated_computation_w,
                s.power_allocated_thermal_w};
    }
    // The Unreal adapter's GEN1 BASIC SURVIVAL policy (CommandInstallBasicSurvivalPolicy), rule for rule: shed sensor
    // power below 60% stored energy, shed propulsion above 350 K.
    bool install_basic_survival_policy() {
        try {
            SoftwarePolicy policy;
            policy.id = "gen1_basic_survival";
            policy.rules = {
                {"shed_sensors_below_60_percent_energy", PolicyConditionKind::EnergyFractionBelow, 0.60,
                 PolicyActionKind::SetPowerAllocation, PowerSubsystem::Sensors, 0.0},
                {"shed_propulsion_above_350_kelvin", PolicyConditionKind::TemperatureAboveKelvin, 350.0,
                 PolicyActionKind::SetPowerAllocation, PowerSubsystem::Propulsion, 0.0},
            };
            runtime_.install_policy(std::move(policy));
            return true;
        } catch (const std::exception&) {
            return false;
        }
    }
    bool clear_policy() {
        if (!runtime_.policy_status().installed) return false;
        runtime_.clear_policy();
        return true;
    }
    [[nodiscard]] SoftwarePolicyStatus policy_status() const { return runtime_.policy_status(); }
    [[nodiscard]] SensorPowerGuidance scan_power_guidance() const { return runtime_.scan_power_guidance(); }
    bool cancel_scan() {
        try {
            runtime_.cancel_scan();
            return true;
        } catch (const std::exception&) {
            return false;
        }
    }
    [[nodiscard]] bool is_scanning() const { return runtime_.snapshot().is_scanning; }
    [[nodiscard]] double scan_remaining_s() const { return runtime_.snapshot().scan_remaining_s; }
    [[nodiscard]] std::string scan_target() const { return runtime_.snapshot().active_scan_target_id; }

    // Arms: 0 = port, 1 = starboard. One key toggles an arm; first_loop_controls decides the direction (G06).
    // What pressing the arm key would do, and why it would be refused -- decided by running the identical
    // code path on a COPY of the rig. A hand-written predicate beside the real rule drifts from it; this
    // cannot, because it is the same rule. The copy is discarded, so nothing moves (#384).
    struct ArmTogglePlan {
        bool deploying{false};   // true: the key deploys. false: the key stows.
        std::string refusal;     // empty when the key would be accepted.
    };

    [[nodiscard]] ArmTogglePlan arm_toggle_plan(int arm) const {
        ArmTogglePlan plan;
        const auto id = arm_id(arm);
        if (!id) {
            plan.refusal = "no such arm";
            return plan;
        }
        try {
            ManipulatorRig probe = rig_;
            plan.deploying = arm_toggle_command(probe.arm(*id)) == ArmToggleCommand::Deploy;
            if (plan.deploying) {
                probe.begin_deploy(*id);
            } else {
                require_clear_withdrawal(*id);
                probe.begin_stow(*id);
            }
        } catch (const std::exception& e) {
            plan.refusal = e.what();
        }
        return plan;
    }

    bool toggle_arm(int arm) {
        if (probe_motion_active()) return false;
        // On the ramp the wreck leans: the arms stay stowed until it stands level.
        if (runtime_.snapshot().awakening_fragment_v1 && !on_level_ground()) return false;
        if (arm == 0 && !campaign_crusher_lot_.empty()) return false;
        const auto id = arm_id(arm);
        if (!id) return false;
        try {
            if (arm_toggle_command(rig_.arm(*id)) == ArmToggleCommand::Deploy) {
                rig_.begin_deploy(*id);
            } else {
                require_clear_withdrawal(*id);
                rig_.begin_stow(*id);
            }
            return true;
        } catch (const std::exception&) {
            return false;
        }
    }
    bool attach_tool(int arm) {
        if (!acquisition_target_.empty() && arm_id(arm)==acquisition_arm_) return false;
        const auto id = arm_id(arm);
        if (!id) return false;
        try {
            rig_.attach_tool(*id);
            return true;
        } catch (const std::exception&) {
            return false;
        }
    }
    bool detach_tool(int arm) {
        if (arm == 0 && (phase_cycle_ || tray_job_)) return false;
        const auto id = arm_id(arm);
        if (!id) return false;
        try {
            rig_.detach_tool(*id);
            if (*id == ManipulatorArmId::Port) { release_preview_crusher(); release_campaign_crusher(); }
            return true;
        } catch (const std::exception&) {
            return false;
        }
    }
    bool set_joint_targets(int arm, double shoulder, double elbow, double wrist) {
        if (arm == 0 && !campaign_crusher_lot_.empty()) return false;
        const auto id = arm_id(arm);
        if (!id) return false;
        try {
            rig_.command_joint_target_degrees(*id, ManipulatorJoint::Shoulder, shoulder);
            rig_.command_joint_target_degrees(*id, ManipulatorJoint::Elbow, elbow);
            rig_.command_joint_target_degrees(*id, ManipulatorJoint::Wrist, wrist);
            return true;
        } catch (const std::exception&) {
            return false;
        }
    }
    [[nodiscard]] ArmInfo arm_info(int arm) const {
        ArmInfo out;
        const auto id = arm_id(arm);
        if (!id) return out;
        const ManipulatorArmState& s = rig_.arm(*id);
        out.deployed = s.is_deployed;
        out.deploying = s.is_deploying;
        out.stowing = s.is_stowing;
        out.tool_attached = s.tool_attached;
        out.accepts_joint_commands = arm_accepts_joint_commands(s.is_deployed, s.is_deploying, s.is_stowing);
        out.deployment_fraction = s.deployment_fraction;
        out.angles = s.angles;
        out.commanded = s.commanded_angles;
        return out;
    }

    // ------------------------------------------------------------------ Fix_It (#378 G02)
    // Turns Fix_It on. With seed_damaged_awakening, an undamaged probe first wakes at the Unreal actor's Gen-1
    // startup integrity (computation 18%, thermal 22%, sensors 35%, propulsion 40%).
    void enable_fix_it(bool seed_damaged_awakening) {
        fix_it_enabled_ = true;
        const auto& i = runtime_.component_integrity();
        if (seed_damaged_awakening && i.sensors >= 0.999 && i.propulsion >= 0.999 && i.computation >= 0.999 &&
            i.thermal >= 0.999) {
            runtime_.set_subsystem_integrity(PowerSubsystem::Computation, 0.18);
            runtime_.set_subsystem_integrity(PowerSubsystem::Thermal, 0.22);
            runtime_.set_subsystem_integrity(PowerSubsystem::Sensors, 0.35);
            runtime_.set_subsystem_integrity(PowerSubsystem::Propulsion, 0.40);
            fix_it_event("Fix_It active: Gen-1 startup integrity COMPUTATION 18%, THERMAL 22%, SENSORS 35%, PROPULSION 40%.");
        }
    }
    // --- Deployable solar arrays ---------------------------------------------------------------
    //
    // The simulation is the source of truth for where the arrays point. Godot reads these angles and
    // applies them to the visual pivots; it must never compute a tracking angle itself, or the two
    // would disagree the moment damage, occlusion or a jammed motor entered the picture.
    bool configure_awakening_energy() {
        if (research_bench_ || specimen_research_preview_ || !runtime_.static_bodies().empty() || accumulator_ticks_!=0) return false;
        return runtime_.configure_awakening_energy();
    }
    [[nodiscard]] bool awakening_energy_active() const {return runtime_.snapshot().awakening_fragment_v1;}
    [[nodiscard]] double awakening_irradiance() const {return awakening_energy_active()?runtime_.awakening_light_w_m2():0.0;}
    void fit_mark1_solar_arrays() {
        SolarArray dorsal = mark1_solar_array();
        dorsal.local_normal = {0.0, 0.0, 1.0};
        SolarArray ventral = dorsal;
        runtime_.fit_solar_arrays(dorsal, ventral);
    }

    void set_solar_star(Vector3d direction, double irradiance_w_per_m2, double occlusion) {
        SolarEnvironment env{};
        env.sun_direction = direction;
        env.irradiance_w_per_m2 = irradiance_w_per_m2;
        env.occlusion = occlusion;
        runtime_.set_solar_environment(env);
    }

    struct SolarReadout {
        double dorsal_gimbal_rad{0.0};
        double dorsal_tilt_rad{0.0};
        bool dorsal_tracking{false};
        bool dorsal_deployed{false};
        double ventral_gimbal_rad{0.0};
        double ventral_tilt_rad{0.0};
        bool ventral_tracking{false};
        bool ventral_deployed{false};
        double generation_w{0.0};
    };

    [[nodiscard]] SolarReadout solar_readout() const {
        const SolarArray& d = runtime_.solar_array_dorsal();
        const SolarArray& v = runtime_.solar_array_ventral();
        SolarReadout out;
        out.dorsal_gimbal_rad = d.gimbal_rad;
        out.dorsal_tilt_rad = d.tilt_rad;
        out.dorsal_tracking = d.gimbal_tracking;
        out.dorsal_deployed = d.deployed;
        out.ventral_gimbal_rad = v.gimbal_rad;
        out.ventral_tilt_rad = v.tilt_rad;
        out.ventral_tracking = v.gimbal_tracking;
        out.ventral_deployed = v.deployed;
        out.generation_w = awakening_energy_active()?awakening_fragment_w(tick(),runtime_.above_night())+(collector_peak()+fan_peak()+runtime_.stern_fan_w())*awakening_irradiance()/1000.0:runtime_.solar_generation_w();
        return out;
    }

    [[nodiscard]] ComponentIntegritySnapshot integrity() const { return runtime_.component_integrity(); }
    [[nodiscard]] double energy_capacity_j() const {return runtime_.snapshot().energy_capacity_j;}
    [[nodiscard]] double stored_energy_j() const { return runtime_.snapshot().stored_energy_j; }
    [[nodiscard]] FixItInfo fix_it_info() const {
        FixItInfo out;
        out.enabled = fix_it_enabled_;
        out.last_event = fix_it_last_event_;
        out.last_completed_material_consumed_kg = fix_it_last_completed_material_consumed_kg_;
        out.total_material_consumed_kg = fix_it_total_material_consumed_kg_;
        if (!fix_it_enabled_) return out;
        out.state = fix_it_running_ ? "repairing" : (fix_it_waiting_ ? "waiting" : "monitor");
        const auto& status = fix_it_repair_.status();
        const std::optional<FixItDecision>& d = fix_it_running_ ? status.decision : fix_it_last_decision_;
        if (d) {
            out.stage = stage_name(d->stage);
            out.subsystem = subsystem_name(d->subsystem);
            out.reason = d->reason;
            out.material_required_kg = d->material_required_kg;
            out.energy_required_j = d->energy_required_j;
            out.target_integrity = d->target_integrity;
        }
        if (fix_it_running_ && status.decision) {
            out.progress = std::clamp(status.elapsed_s / status.decision->time_required_s, 0.0, 1.0);
            out.material_consumed_kg = status.material_consumed_kg;
            out.energy_consumed_j = status.energy_consumed_j;
        }
        return out;
    }
    // Fix_It's event lines since the last call (started, completed with the materials consumed, interrupted).
    std::vector<std::string> drain_fix_it_events() {
        std::vector<std::string> out;
        out.swap(fix_it_events_);
        return out;
    }

    // World positions (simulation frame) of the arm's shoulder, elbow, wrist and tool tip, from the same forward
    // kinematics MiningSystem and the hull checks use, for drawing the arm. Empty when the arm id is invalid.
    [[nodiscard]] std::vector<Vector3d> arm_points(int arm) const {
        std::vector<Vector3d> out;
        const auto id = arm_id(arm);
        if (!id) return out;
        const ManipulatorArmState& s = rig_.arm(*id);
        const auto links = manipulator_arm_contact_samples(*id, s.deployment_fraction, s.angles);
        const auto tip = manipulator_tool_tip_contact_sample(*id, s.deployment_fraction, s.angles);
        const auto& snap = runtime_.snapshot();
        for (const Vector3d& local : {ManipulatorArmLayoutMeters::shoulder_pivot_local_m(*id), links.elbow.center_m,
                                      links.wrist.center_m, tip.center_m}) {
            out.push_back(contact_add(snap.position_m, rotate_local_contact_offset(local, snap.attitude_degrees)));
        }
        return out;
    }

    // The #375 staging solver: where the probe must stand, at its current attitude, for this arm's tool to sit just
    // off the deposit surface without the hull or arm touching anything. Same call as the Unreal adapter's.
    [[nodiscard]] StagingPlan plan_staging(int arm, const std::string& target_id) const {
        StagingPlan out;
        const auto id = arm_id(arm);
        const auto target = find_body(target_id);
        if (!id || !target) return out;
        const auto& s = runtime_.snapshot();
        const auto solution = mining_staging_solution(*id, *target, s.attitude_degrees, s.position_m,
                                                      ProbeCompoundCollisionEnvelope{}, runtime_.static_bodies());
        if (!solution) return out;
        out.has_solution = true;
        out.probe_position = solution->probe_position_m;
        out.angles = solution->angles;
        out.tool_gap_m = solution->tool_surface_gap_m;
        return out;
    }

    // G10: the first body the probe's compound hull would touch flying in a straight line from where it is to (x, y, z)
    // at its current attitude, using the sweep the simulation uses for contact; "" when the line is clear. Fails closed:
    // a non-finite destination is reported as blocked.
    [[nodiscard]] std::string approach_blocker(double x, double y, double z) const {
        if (!std::isfinite(x) || !std::isfinite(y) || !std::isfinite(z)) return "invalid destination";
        const auto& s = runtime_.snapshot();
        std::string first;
        double earliest = std::numeric_limits<double>::infinity();
        for (const StaticSphereBody& body : runtime_.static_bodies()) {
            const CompoundContactCandidate c = sweep_compound_probe_against_body(
                s.position_m, Vector3d{x, y, z}, s.attitude_degrees, ProbeCompoundCollisionEnvelope{}, body);
            if (c.hit && c.fraction < earliest) {
                earliest = c.fraction;
                first = body.body_id;
            }
        }
        return first;
    }
    // Where a registered body is now (bodies can move); empty optional for an unknown id.
    [[nodiscard]] std::optional<Vector3d> body_center(const std::string& id) const {
        const auto body = find_body(id);
        if (!body) return std::nullopt;
        return body->center_m;
    }

    // Collision-free joint waypoints from the arm's current pose to the goal (empty optional: no path).
    [[nodiscard]] std::optional<std::vector<ManipulatorArmAngles>> plan_arm_path(int arm, double shoulder, double elbow,
                                                                                double wrist) const {
        const auto id = arm_id(arm);
        if (!released_specimen_.empty()) return std::nullopt;
        if (!id) return std::nullopt;
        try {
            const ManipulatorArmState& s = rig_.arm(*id);
            JointPathOptions options;
            options.frame_seconds = static_cast<double>(kFixedStepTicks) / SimulationClock::TicksPerSecond;
            return plan_collision_free_joint_path(*id, s.deployment_fraction, s.angles,
                                                  ManipulatorArmAngles{shoulder, elbow, wrist}, collision_guard(),
                                                  options);
        } catch (const std::exception&) {
            return std::nullopt;
        }
    }

    // A pose that puts the tool tip at this body's face from wherever the wreck stands, for sites
    // without an authored one. Nothing if the arm cannot reach it, or (once deployed) has no clear
    // path. Deterministic: a fixed joint grid, least joint travel first.
    [[nodiscard]] std::optional<ManipulatorArmAngles> tool_work_pose(int arm, const std::string& body_id) const {
        if (const auto body = find_body(body_id)) return tool_work_pose(arm, body->center_m, body->radius_m);
        // The furnace is placed from where the wreck stands, so its pose is known before it is built.
        if (body_id == kSunFurnaceId && !furnace_built_) return tool_work_pose(arm, furnace_site().hearth, kFurnaceHearthM);
        return std::nullopt;
    }
    [[nodiscard]] std::optional<ManipulatorArmAngles> tool_work_pose(int arm, const Vector3d& center, double radius) const {
        const auto id = arm_id(arm);
        if (!id || !awakening_energy_active() || !on_level_ground() || probe_motion_active() ||
            !released_specimen_.empty() || !acquisition_target_.empty() || !rig_.arm(*id).grasped_target_body_id.empty())
            return std::nullopt;
        const auto& snap = runtime_.snapshot();
        const auto world = [&](Vector3d p) {
            return contact_add(snap.position_m, rotate_local_contact_offset(p, snap.attitude_degrees));
        };
        const auto distance = [&](Vector3d p) {
            const auto d = contact_subtract(p, center);
            return std::sqrt(contact_dot(d, d)) - radius;
        };
        constexpr double kReachM = ManipulatorArmLayoutMeters::kElbowOffsetFromShoulderM +
            ManipulatorArmLayoutMeters::kWristOffsetFromElbowM + ManipulatorToolLayoutMeters::kTipOffsetFromWristM;
        if (distance(world(ManipulatorArmLayoutMeters::shoulder_pivot_local_m(*id))) > kReachM + 0.3) return std::nullopt;
        const auto& state = rig_.arm(*id);
        const auto guard = collision_guard();
        std::vector<std::pair<double, ManipulatorArmAngles>> found;
        for (double s = -90; s <= 90; s += 5)
            for (double e = 0; e <= 150; e += 5)
                for (double w = -180; w <= 180; w += 5) {
                    const ManipulatorArmAngles a{s, e, w};
                    const auto tip = manipulator_tool_tip_contact_sample(*id, 1.0, a);
                    const double gap = distance(world(tip.center_m)) - tip.radius_m;
                    if (gap < 0.005 || gap > 0.09 || !tip_above_ground(a, *id) || !guard(*id, 1.0, a)) continue;
                    found.push_back({std::abs(s - state.angles.shoulder_degrees) + std::abs(e - state.angles.elbow_degrees) +
                                     std::abs(w - state.angles.wrist_degrees), a});
                }
        std::stable_sort(found.begin(), found.end(), [](const auto& l, const auto& r) { return l.first < r.first; });
        if (found.empty()) return std::nullopt;
        if (!state.is_deployed) return found.front().second;
        constexpr std::size_t kTries = 12;
        // Spread the tries over the whole list, not twelve neighbours of the first.
        const std::size_t step = std::max<std::size_t>(1, found.size() / kTries);
        for (std::size_t i = 0; i < found.size(); i += step) {
            const auto& a = found[i].second;
            if (plan_arm_path(arm, a.shoulder_degrees, a.elbow_degrees, a.wrist_degrees)) return a;
        }
        return std::nullopt;
    }

    // Mines a world deposit from the probe's real pose with whichever ready arm is closest. MiningSystem judges
    // survey, reach, storage and the deposit; a fresh one is built per attempt as in ProbeMiningBridge.
    // Ask whether mining would be accepted right now, without doing it. Shares every rule with
    // mine_deposit() because both come from the same MiningSystem gate, so the interface can never tell the
    // player something the simulation will contradict a keypress later (#384).
    [[nodiscard]] MineResult evaluate_mine(const std::string& target_id) const {
        MineResult out;
        const auto it = deposits_.find(target_id);
        if (it == deposits_.end()) {
            out.reason = "target has no registered resource deposit";
            return out;
        }
        if (is_outcrop_material(it->second.deposit.material_id)) {
            out.reason = "opening outcrop: cut a sample with the processing tool instead";
            return out;
        }
        const WorldDeposit& d = it->second;
        try {
            MiningSystem mining;
            ResourceDeposit current = d.deposit;
            if (const auto body = find_body(target_id)) current.body.center_m = body->center_m;
            mining.add_deposit(current);
            if (d.surveyed) mining.mark_surveyed(target_id);
            const auto& snap = runtime_.snapshot();
            const auto r = mining.evaluate_mine(
                target_id, rig_, ProbeWorldPose{snap.position_m, snap.attitude_degrees},
                snap.storage_used_kg, snap.storage_capacity_kg);
            out.accepted = r.ready;   // "would be accepted"; nothing was extracted
            out.remaining_kg = r.remaining_deposit_kg;
            out.tool_gap_m = r.tool_surface_gap_m;
            out.arm = r.arm == ManipulatorArmId::Starboard ? 1 : 0;
            out.reason = r.detail;
        } catch (const std::exception& e) {
            out.reason = std::string("rejected: ") + e.what();
        }
        return out;
    }

    MineResult mine_deposit(const std::string& target_id) {
        MineResult out;
        if (!campaign_crusher_lot_.empty()) { out.reason = "crusher occupied"; return out; }
        const auto it = deposits_.find(target_id);
        if (it == deposits_.end()) {
            out.reason = "target has no registered resource deposit";
            return out;
        }
        if (is_outcrop_material(it->second.deposit.material_id)) {
            out.reason = "opening outcrop: cut a sample with the processing tool instead";
            return out;
        }
        WorldDeposit& d = it->second;
        MiningAttemptResult r;
        try {
            MiningSystem mining;
            ResourceDeposit current = d.deposit;
            if (const auto body = find_body(target_id)) current.body.center_m = body->center_m;
            mining.add_deposit(current);
            if (d.surveyed) mining.mark_surveyed(target_id);
            const auto& snap = runtime_.snapshot();
            r = mining.mine_once(target_id, rig_, ProbeWorldPose{snap.position_m, snap.attitude_degrees},
                                 snap.storage_used_kg, snap.storage_capacity_kg);
        } catch (const std::exception& e) {
            out.reason = std::string("rejected: ") + e.what();
            return out;
        }
        out.accepted = r.accepted;
        out.remaining_kg = r.remaining_deposit_kg;
        out.tool_gap_m = r.tool_surface_gap_m;
        out.arm = r.arm == ManipulatorArmId::Starboard ? 1 : 0;
        out.reason = r.detail;
        if (r.accepted) {
            runtime_.add_stored_material_kg(r.extracted_kg, r.material_id);
            d.deposit.remaining_kg = r.remaining_deposit_kg;
            d.extracted_kg += r.extracted_kg;
            out.extracted_kg = r.extracted_kg;
            out.material_id = r.material_id;
        }
        return out;
    }

    // ------------------------------------------------------------------ opening outcrop (mine slice 1)
    // A fixed crash-site outcrop the processing tool can cut loose samples
    // from. It is an ordinary persisted world deposit whose material id
    // carries the reserved "outcrop:" prefix, so instant G3 mining refuses
    // it. Each completed cut is prepaid energy and simulation time, debits
    // the deposit by exactly one chip and registers that chip as a normal
    // loose specimen at a validated pickup point. The chip then goes through
    // the existing gripper acquisition, intake receipt and research rules.
    // Nothing is credited to inventory by cutting; interruption never
    // refunds the energy and never produces a chip. Provisional constants.
    static constexpr double kOutcropCutJ = 600.0;
    static constexpr std::int64_t kOutcropCutTicks = 30 * SimulationClock::TicksPerSecond;
    static constexpr double kOutcropChipKg = 0.10;
    static constexpr double kOutcropChipRadiusM = 0.06;
    static constexpr double kOutcropPickupReachM = 0.60;
    static constexpr int kOutcropMaxCuts = 99;
    // Mine slice 2 (drill). The outcrop is now authored at bulk scale;
    // slice-1 saves carried a 1.2 kg outcrop and grow once to this size.
    static constexpr double kOutcropMaxKg = 100.0;
    // A drill bit is ground from a whole intact lot whose crush receipt
    // shows no fracture at the 750 N crusher step. The lot's mass moves to
    // "drill-bit:<lot>" stored material, so the fitted bit is ordinary
    // persisted inventory and needs no new save field.
    static constexpr double kDrillBitJ = 400.0;
    static constexpr std::int64_t kDrillBitTicks = 20 * SimulationClock::TicksPerSecond;
    static constexpr double kDrillBitMinKg = 0.05;
    // One drill pass: prepaid energy and time; cuttings go straight into
    // probe storage as "bulk:<outcrop>" material.
    static constexpr double kDrillPassJ = 1500.0;
    static constexpr std::int64_t kDrillPassTicks = 60 * SimulationClock::TicksPerSecond;
    static constexpr double kDrillPassKg = 0.50;
    [[nodiscard]] static std::string drill_bit_key(const std::string& lot) { return "drill-bit:" + lot; }
    [[nodiscard]] static std::string bulk_key(const std::string& outcrop) { return "bulk:" + outcrop; }

    [[nodiscard]] static bool is_outcrop_material(const std::string& material_id) {
        return material_id.starts_with("outcrop:");
    }
    [[nodiscard]] static std::string outcrop_cut_number(int cut) {
        const std::string digits = std::to_string(cut);
        return digits.size() < 2 ? "0" + digits : digits;
    }
    [[nodiscard]] static std::string outcrop_chip_id(const std::string& outcrop, int cut) {
        return outcrop + ":cut-" + outcrop_cut_number(cut);
    }
    [[nodiscard]] static std::string outcrop_chip_lot(const std::string& outcrop, int cut) {
        return outcrop + "-cut-" + outcrop_cut_number(cut);
    }

    bool add_opening_outcrop(const std::string& id, double x, double y, double z, double radius, double remaining_kg) {
        if (!awakening_energy_active() || research_bench_ || specimen_research_preview_ || deposits_.count(id)) return false;
        if (id.empty() || id.find(':') != std::string::npos || !std::isfinite(remaining_kg) || remaining_kg <= 0.0 ||
            remaining_kg > (id == kIceSeamId ? ice_seam_kg : kOutcropMaxKg) + 1e-9) return false;
        registering_outcrop_ = true;
        const bool ok = add_deposit(id, x, y, z, radius, "outcrop:" + id, "Crash-site outcrop", remaining_kg, kOutcropChipKg);
        registering_outcrop_ = false;
        if (!ok) return false;
        // Its surface and extent are visible to the optics; composition is
        // still unknown. Survey here means only "located", not identified.
        deposits_.at(id).surveyed = true;
        return true;
    }

    // Flight Recovery Mk I slice 5E: a fixed rubble ridge. It is an ordinary
    // static sphere, so the ground drive stops on contact and the hop's arc is
    // swept against it like any other body. Registered once, in the opening,
    // only where it touches neither the wreck nor another body.
    bool add_opening_ridge(const std::string& id, double x, double y, double z, double radius) {
        if (!awakening_energy_active() || research_bench_ || specimen_research_preview_ || probe_motion_active()) return false;
        if (id.empty() || id.find(':') != std::string::npos || find_body(id) || deposits_.count(id)) return false;
        if (!std::isfinite(x) || !std::isfinite(y) || !std::isfinite(z) || !std::isfinite(radius) || radius <= 0.0) return false;
        const Vector3d c{x, y, z};
        for (const auto& h : hull_samples()) {
            const auto d = contact_subtract(h.center, c);
            if (std::sqrt(contact_dot(d, d)) < h.radius + radius) return false;
        }
        for (const auto& b : runtime_.static_bodies()) {
            const auto d = contact_subtract(b.center_m, c);
            if (std::sqrt(contact_dot(d, d)) < b.radius_m + radius) return false;
        }
        return add_sphere_body(id, x, y, z, radius);
    }

    // Grow a slice-1 outcrop (authored at 1.2 kg) to the bulk size. Only
    // ever grows, never while a job runs, and keeps everything already cut.
    bool grow_opening_outcrop(const std::string& id, double total_kg) {
        const auto it = deposits_.find(id);
        if (it == deposits_.end() || !is_outcrop_material(it->second.deposit.material_id) || outcrop_cut_) return false;
        if (!std::isfinite(total_kg) || total_kg > kOutcropMaxKg + 1e-9) return false;
        auto& d = it->second;
        const double total = d.deposit.remaining_kg + d.extracted_kg;
        if (total_kg <= total + 1e-9) return false;
        d.deposit.remaining_kg += total_kg - total;
        return true;
    }

    // Rock comes back (docs/ROCK_COMES_BACK_MK1.md). An outcrop is the exposed
    // tip of far more rock. Every day the surface heats and every night it
    // freezes; that cracks it, and fresh rock works loose at the worked face.
    static constexpr double kRockReturnShare = 0.20;   // of a full outcrop, each day
    static constexpr std::int64_t kSpecimenReturnTicks = kAwakeningLightPeriodTicks;
    [[nodiscard]] static double full_outcrop_kg(const std::string& id) { return id == kIceSeamId ? ice_seam_kg : kSurveySiteKg; }
    static constexpr const char* kRockGoneMiner = "Outcrop exhausted for today; it goes on when more has come loose.";
    static constexpr const char* kRockGoneTender = "Its crag is worked out for today. It goes on when more has come loose.";
    void weather_outcrops() {
        if (!awakening_energy_active() || runtime_.tick() % kAwakeningLightPeriodTicks >= kFixedStepTicks) return;
        for (auto& [id, d] : deposits_) {
            if (!is_outcrop_material(d.deposit.material_id) || d.extracted_kg <= 0.0) continue;
            const double full = full_outcrop_kg(id);
            if (d.deposit.remaining_kg < full) d.deposit.remaining_kg = std::min(full, d.deposit.remaining_kg + kRockReturnShare * full);
        }
        // A worker that stopped only because its rock ran out goes on by itself.
        for (auto& [id, b] : bots_)
            if (!b.working && b.status.starts_with("Outcrop exhausted") && deposits_.count(b.outcrop_id)) { b.working = true; b.status = "More rock has come loose. Back to work."; }
        if (tender_ && !tender_->working && tender_->status.starts_with("Its crag is worked out")) { tender_->working = true; tender_->status = "More rock has come loose. Back to work."; }
    }

    // How many pieces of one authored specimen there have been, the first
    // included. The later ones are "<specimen>:fresh-02", "-03" and so on.
    [[nodiscard]] static std::string fresh_specimen_name(const std::string& first, const char* mark, int n) {
        return n <= 1 ? first : first + mark + outcrop_cut_number(n);
    }
    [[nodiscard]] int specimen_pieces(const std::string& id) const {
        int n = 0;
        const auto count = [&](const std::string& body) {
            if (body == id) n = std::max(n, 1);
            else if (body.starts_with(id + ":fresh-")) n = std::max(n, std::atoi(body.c_str() + id.size() + 7));
        };
        for (const auto& [lot, r] : specimen_receipts_) count(r.source_body_id);
        for (const auto& b : runtime_.static_bodies()) if (b.sample_mass_kg > 0.0) count(b.body_id);
        return n;
    }
    // Changes whenever a piece of rock comes loose, is taken in or changes its mass, and
    // when a station stands. Lets a screen keep its list of pieces until there is a new one.
    [[nodiscard]] std::uint64_t piece_stamp() const {
        std::uint64_t h = 1469598103934665603ull;
        const auto mix = [&h](std::uint64_t v) { h = (h ^ v) * 1099511628211ull; h ^= h >> 29; };
        for (const auto& b : runtime_.static_bodies())
            if (b.sample_mass_kg > 0.0) { mix(std::hash<std::string>{}(b.body_id)); mix(std::bit_cast<std::uint64_t>(b.sample_mass_kg)); }
        mix(specimen_receipts_.size());
        for (const auto& [lot, r] : specimen_receipts_) mix(std::hash<std::string>{}(r.source_body_id));
        mix(deposits_.size()); mix(stations_.size());
        return h;
    }
    // A day after a specimen was taken in, the next piece of the same rock lies
    // in the same place. Never under the probe, and never while the arm carries.
    bool return_specimen(const std::string& id, double x, double y, double z, double radius, const std::string& lot, double mass) {
        if (!awakening_energy_active() || id.empty() || id.find(':') != std::string::npos || in_flight() || probe_motion_active() ||
            holding_specimen() || !released_specimen_.empty() || !acquisition_target_.empty()) return false;
        const int n = specimen_pieces(id);
        if (n < 1 || n >= kOutcropMaxCuts) return false;
        const auto last = fresh_specimen_name(id, ":fresh-", n);
        const SpecimenProvenance* taken = nullptr;
        for (const auto& [key, r] : specimen_receipts_) if (r.source_body_id == last) taken = &r;
        if (!taken || runtime_.tick() < taken->delivery_tick + kSpecimenReturnTicks) return false;
        const Vector3d c{x, y, z};
        for (const auto& h : hull_samples()) {
            const auto d = contact_subtract(h.center, c);
            if (std::sqrt(contact_dot(d, d)) < h.radius + radius) return false;
        }
        return add_specimen(fresh_specimen_name(id, ":fresh-", n + 1), x, y, z, radius, fresh_specimen_name(lot, "-fresh-", n + 1), mass);
    }

    struct OutcropInfo {
        bool exists{false};
        double remaining_kg{0.0};
        double extracted_kg{0.0};
        int cuts{0};
        std::string loose_chip;   // registered, uncollected chip body id
        std::string next_chip;
        std::string next_lot;
        bool cutting{false};
        double cut_remaining_s{0.0};
        double tool_gap_m{0.0};
        bool drilling{false};
        double drilled_kg{0.0};       // extracted by drill passes (not cut samples)
        double bulk_stock_kg{0.0};    // "bulk:<id>" material currently in storage
    };

    // Cut samples are counted by their identities (bodies or receipts), so
    // bulk drilling can debit the same deposit without changing the count.
    [[nodiscard]] int outcrop_cuts(const std::string& id) const {
        int cut = 0;
        while (cut < kOutcropMaxCuts) {
            const auto chip = outcrop_chip_id(id, cut + 1);
            if (!find_body(chip) && !specimen_identity_used(chip, outcrop_chip_lot(id, cut + 1))) break;
            ++cut;
        }
        return cut;
    }

    [[nodiscard]] std::string outcrop_loose_chip(const std::string& id) const {
        const auto it = deposits_.find(id);
        if (it == deposits_.end()) return {};
        for (int cut = 1; cut <= outcrop_cuts(id); ++cut) {
            const auto chip = outcrop_chip_id(id, cut);
            if (find_body(chip)) return chip;
        }
        return {};
    }

    [[nodiscard]] OutcropInfo outcrop_info(const std::string& id) const {
        OutcropInfo out;
        const auto it = deposits_.find(id);
        if (it == deposits_.end() || !is_outcrop_material(it->second.deposit.material_id)) return out;
        const auto& d = it->second;
        out.exists = true;
        out.remaining_kg = d.deposit.remaining_kg;
        out.extracted_kg = d.extracted_kg;
        out.cuts = outcrop_cuts(id);
        out.drilled_kg = std::max(0.0, d.extracted_kg - out.cuts * kOutcropChipKg);
        out.bulk_stock_kg = inventory_kg(bulk_key(id));
        out.loose_chip = outcrop_loose_chip(id);
        out.next_chip = outcrop_chip_id(id, out.cuts + 1);
        out.next_lot = outcrop_chip_lot(id, out.cuts + 1);
        out.cutting = outcrop_cut_ && outcrop_cut_->outcrop == id && outcrop_cut_->kind == OutcropJobKind::Cut;
        out.drilling = outcrop_cut_ && outcrop_cut_->outcrop == id && outcrop_cut_->kind == OutcropJobKind::Drill;
        out.cut_remaining_s = out.cutting || out.drilling ?
            arm_job_seconds(outcrop_cut_->ticks_left) : 0.0;
        out.tool_gap_m = outcrop_tool_gap(id, 0).value_or(-1.0);
        return out;
    }

    // Tool-tip surface gap from the arm's visible tool tip, using the same
    // MiningSystem contact rule as G3 mining (0 .. 0.55 m, no penetration).
    [[nodiscard]] std::optional<double> outcrop_tool_gap(const std::string& id, int arm) const {
        const auto it = deposits_.find(id);
        if (it == deposits_.end() && !caches_.contains(id) && !stations_.contains(id) && !fabricators_.contains(id) &&
            !(furnace_built_ && id == kSunFurnaceId) && salvage_section_of(id).empty())
            return std::nullopt;
        const auto body = find_body(id);
        if (!body) return std::nullopt;
        return tool_gap_to(arm, body->center_m, body->radius_m);
    }
    // Tool-tip surface gap to any sphere (also an unbuilt cache site).
    [[nodiscard]] std::optional<double> tool_gap_to(int arm, const Vector3d& center, double radius) const {
        const auto a = arm_id(arm);
        if (!a) return std::nullopt;
        const auto& state = rig_.arm(*a);
        if (!state.is_deployed || state.is_deploying || state.is_stowing || !state.tool_attached) return std::nullopt;
        const auto& snap = runtime_.snapshot();
        const auto tip = manipulator_tool_tip_contact_sample(*a, state.deployment_fraction, state.angles);
        const auto world = contact_add(snap.position_m, rotate_local_contact_offset(tip.center_m, snap.attitude_degrees));
        const auto delta = contact_subtract(world, center);
        return std::sqrt(contact_dot(delta, delta)) - (radius + tip.radius_m);
    }

    [[nodiscard]] std::string outcrop_cut_blocker(int arm, const std::string& id, const Vector3d& pickup) const {
        const auto it = deposits_.find(id);
        if (it == deposits_.end() || !is_outcrop_material(it->second.deposit.material_id)) return "No registered outcrop";
        const auto& d = it->second;
        if (!awakening_energy_active() || research_bench_ || specimen_research_preview_) return "Opening campaign only";
        if (outcrop_cut_) return "A cut, drill or bit job is already running";
        if (probe_motion_active() || phase_cycle_ || tray_job_ || bulk_degas_ || strip_ || !campaign_crusher_lot_.empty())
            return "Finish fixture work or movement first";
        if (holding_specimen() || !released_specimen_.empty() || !acquisition_target_.empty())
            return "Finish the current acquisition first";
        if (d.deposit.remaining_kg + 1e-9 < kOutcropChipKg) return "Outcrop exhausted";
        if (outcrop_cuts(id) >= kOutcropMaxCuts) return "Outcrop exhausted";
        if (!outcrop_loose_chip(id).empty()) return "Collect the loose cut sample first";
        const auto a = arm_id(arm);
        if (!a) return "No such arm";
        const auto& state = rig_.arm(*a);
        if (!state.is_deployed || state.is_deploying || state.is_stowing) return "Deploy the arm";
        if (!state.tool_attached) return "Fit the processing tool";
        const auto gap = outcrop_tool_gap(id, arm);
        if (!gap || *gap > MiningSystem::kGeneration1ToolWorkingReachM) return "Move the tool tip to the outcrop face";
        if (*gap < -0.02) return "Tool is penetrating the outcrop; back out";
        const auto& s = runtime_.snapshot();
        if (contact_dot(s.velocity_mps, s.velocity_mps) > 1e-12) return "Stop the probe first";
        if (!s.computation_operational || s.power_allocated_computation_w < 25 || !s.sensors_operational ||
            s.power_allocated_sensors_w < 50 || s.is_overheated) return "CPU and optics power required";
        if (s.stored_energy_j < kOutcropCutJ + 1e-9) return "600 J of stored energy required";
        if (!std::isfinite(pickup.x) || !std::isfinite(pickup.y) || !std::isfinite(pickup.z)) return "Invalid pickup point";
        // The chip must come to rest touching the outcrop it came from, not
        // inside it, and must not collide with any other registered body.
        const auto body = find_body(id);
        if (!body) return "No registered outcrop";
        const auto from_outcrop = contact_subtract(pickup, body->center_m);
        const double surface = std::sqrt(contact_dot(from_outcrop, from_outcrop)) - body->radius_m;
        if (surface < kOutcropChipRadiusM - 1e-9 || surface > kOutcropPickupReachM) return "Pickup point is not at the outcrop";
        for (const auto& other : runtime_.static_bodies()) {
            if (other.body_id == id) continue;
            const auto delta = contact_subtract(pickup, other.center_m);
            if (std::sqrt(contact_dot(delta, delta)) < other.radius_m + kOutcropChipRadiusM) return "Pickup point is obstructed";
        }
        return {};
    }

    bool start_outcrop_cut(int arm, const std::string& id, const Vector3d& pickup) {
        if (!outcrop_cut_blocker(arm, id, pickup).empty()) return false;
        try {
            runtime_.consume_stored_energy_j(kOutcropCutJ);  // prepaid; never refunded
            outcrop_cut_ = OutcropCut{OutcropJobKind::Cut, id, *arm_id(arm), rig_.arm(*arm_id(arm)).angles, pickup, kOutcropCutTicks, ""};
            return true;
        } catch (const std::exception&) { return false; }
    }

    // ---- drill bit (mine slice 2)
    [[nodiscard]] std::string fitted_drill_bit() const {
        for (const auto& [key, kg] : runtime_.snapshot().material_inventory_kg)
            if (key.starts_with("drill-bit:") && kg > 1e-9) return key.substr(10);
        return {};
    }

    // Miners built before they had drills of their own took the probe's bit with them, and a probe without one
    // can drill nothing, however near the rock. Such a miner gets its own bit, and the probe its old one back.
    bool reclaim_drill_bit() {
        if (!awakening_energy_active() || research_bench_ || specimen_research_preview_ || outcrop_cut_ || !fitted_drill_bit().empty()) return false;
        WorkerBotSaveData* from = nullptr;
        for (auto& [id, b] : bots_)
            if (b.kind == "miner" && !b.drill_bit_lot.empty() && !b.drill_bit_lot.starts_with("bot-bit:") &&
                (!from || (hard_faced(from->drill_bit_lot) && !hard_faced(b.drill_bit_lot)))) from = &b;
        if (!from) return false;
        try { runtime_.add_stored_material_kg(from->drill_bit_kg, "drill-bit:" + from->drill_bit_lot); }
        catch (const std::exception&) { return false; }
        from->drill_bit_lot = worker_integral_bit_id(from->body_id);
        from->drill_bit_kg = kWorkerIntegralBitKg;
        return true;
    }

    // Rock that stood 750 N makes a proper bit. Rock that only stood 250 N makes
    // a soft one: it cuts the same rock for the same energy but takes twice as
    // long, so a probe that spent its hard specimens can always drill again.
    [[nodiscard]] static bool stood(const SpecimenProvenance& r, int step) {
        return std::any_of(r.crush_trials.begin(), r.crush_trials.end(), [&](const auto& t) {
            return !t.fractured && t.force_n >= campaign_crusher_force_n(step) - 1e-9; });
    }
    [[nodiscard]] bool soft_bit(const std::string& bit_lot) const {
        const auto it = specimen_receipts_.find(bit_lot);
        return it != specimen_receipts_.end() && !stood(it->second, 2);
    }

    [[nodiscard]] std::string drill_bit_blocker(const std::string& lot) const {
        if (!awakening_energy_active() || research_bench_ || specimen_research_preview_) return "Opening campaign only";
        if (!fitted_drill_bit().empty()) return "A drill bit is already fitted";
        if (outcrop_cut_) return "A cut, drill or bit job is already running";
        const auto it = specimen_receipts_.find(lot);
        if (it == specimen_receipts_.end()) return "Choose a banked lot";
        const auto& r = it->second;
        if (!stood(r, 1)) return "Needs a crush test with no fracture at 250 N or more";
        if (r.collected_mass_kg < kDrillBitMinKg - 1e-9) return "Lot too small for a bit (50 g minimum)";
        if (inventory_kg(lot) != r.collected_mass_kg) return "The whole intact lot must still be in storage";
        if (campaign_crusher_lot_ == lot || phase_cycle_ || tray_job_ || !campaign_crusher_lot_.empty())
            return "Finish fixture work first";
        if (probe_motion_active()) return "Stop the probe first";
        const auto& s = runtime_.snapshot();
        if (!s.computation_operational || s.power_allocated_computation_w < 25 || !s.sensors_operational ||
            s.power_allocated_sensors_w < 50 || s.is_overheated) return "CPU and optics power required";
        if (s.stored_energy_j < kDrillBitJ + 1e-9) return "400 J of stored energy required";
        return {};
    }

    bool start_drill_bit(const std::string& lot) {
        if (!drill_bit_blocker(lot).empty()) return false;
        try {
            runtime_.consume_stored_energy_j(kDrillBitJ);  // prepaid; never refunded
            outcrop_cut_ = OutcropCut{OutcropJobKind::Bit, lot, ManipulatorArmId::Port, {}, {}, kDrillBitTicks, ""};
            return true;
        } catch (const std::exception&) { return false; }
    }

    [[nodiscard]] std::string drill_blocker(int arm, const std::string& id) const {
        const auto it = deposits_.find(id);
        if (it == deposits_.end() || !is_outcrop_material(it->second.deposit.material_id)) return "No registered outcrop";
        if (!awakening_energy_active() || research_bench_ || specimen_research_preview_) return "Opening campaign only";
        if (fitted_drill_bit().empty()) return "Grind a drill bit from a hard lot first";
        if (outcrop_cut_) return "A cut, drill or bit job is already running";
        if (probe_motion_active() || phase_cycle_ || tray_job_ || bulk_degas_ || strip_ || !campaign_crusher_lot_.empty())
            return "Finish fixture work or movement first";
        if (holding_specimen() || !released_specimen_.empty() || !acquisition_target_.empty())
            return "Finish the current acquisition first";
        if (it->second.deposit.remaining_kg <= 1e-9) return "Outcrop exhausted";
        const auto a = arm_id(arm);
        if (!a) return "No such arm";
        const auto& state = rig_.arm(*a);
        if (!state.is_deployed || state.is_deploying || state.is_stowing) return "Deploy the arm";
        if (!state.tool_attached) return "Fit the processing tool";
        const auto gap = outcrop_tool_gap(id, arm);
        if (!gap || *gap > MiningSystem::kGeneration1ToolWorkingReachM) return "Move the tool tip to the outcrop face";
        if (*gap < -0.02) return "Tool is penetrating the outcrop; back out";
        const auto& s = runtime_.snapshot();
        if (contact_dot(s.velocity_mps, s.velocity_mps) > 1e-12) return "Stop the probe first";
        if (!s.computation_operational || s.power_allocated_computation_w < 25 || !s.sensors_operational ||
            s.power_allocated_sensors_w < 50 || s.is_overheated) return "CPU and optics power required";
        if (s.stored_energy_j < drill_pass_j(fitted_drill_bit()) + 1e-9) {
            char text[64];
            std::snprintf(text, sizeof text, "%.0f J of stored energy required", drill_pass_j(fitted_drill_bit()));
            return text;
        }
        const double kg = std::min(kDrillPassKg, it->second.deposit.remaining_kg);
        if (s.storage_used_kg + kg > s.storage_capacity_kg + 1e-9) return "Probe storage is full";
        return {};
    }

    bool start_drill_pass(int arm, const std::string& id) {
        if (!drill_blocker(arm, id).empty()) return false;
        try {
            const auto bit = fitted_drill_bit();
            runtime_.consume_stored_energy_j(drill_pass_j(bit));  // prepaid; never refunded
            outcrop_cut_ = OutcropCut{OutcropJobKind::Drill, id, *arm_id(arm), rig_.arm(*arm_id(arm)).angles, {}, drill_pass_ticks(bit), ""};
            return true;
        } catch (const std::exception&) { return false; }
    }

    // ---- storage cache (mine slice 3)
    // A rubble-walled bin built at the crash site from drilled rock. It is a
    // static collision sphere plus a persisted structure record (save field
    // opening_structures). Rock moves between probe storage and the cache
    // only by timed arm transfers with the tool at the cache.
    static constexpr double kCacheBuildKg = 5.0;
    static constexpr double kCacheBuildJ = 3000.0;
    static constexpr std::int64_t kCacheBuildTicks = 60 * SimulationClock::TicksPerSecond;
    static constexpr double kCacheTransferKg = 2.0;
    static constexpr double kCacheTransferJ = 200.0;
    static constexpr std::int64_t kCacheTransferTicks = 15 * SimulationClock::TicksPerSecond;
    static constexpr double kCacheCapacityKg = kOpeningCacheCapacityKg;
    // Mine slice 8: a fabricated wall of hard rock blocks raises the cache.
    [[nodiscard]] double cache_capacity_kg() const {
        return kCacheCapacityKg + (upgrades_.contains("cache-wall") ? kOpeningCacheWallKg : 0.0);
    }

    struct CacheInfo {
        bool exists{false};
        double capacity_kg{0.0};
        double stored_kg{0.0};
        std::map<std::string, double> stored{};
        std::int64_t built_tick{0};
        double tool_gap_m{-1.0};
    };
    [[nodiscard]] CacheInfo cache_info(const std::string& id) const {
        CacheInfo out;
        const auto it = caches_.find(id);
        if (it == caches_.end()) return out;
        out.exists = true;
        out.capacity_kg = cache_capacity_kg();
        out.stored = it->second.stored;
        for (const auto& [k, kg] : out.stored) out.stored_kg += kg;
        out.built_tick = it->second.built_tick;
        out.tool_gap_m = outcrop_tool_gap(id, 0).value_or(-1.0);
        return out;
    }
    // Largest bulk-rock stock in probe storage (deterministic: map order breaks ties).
    [[nodiscard]] std::string probe_bulk_key() const {
        std::string best;
        double kg = 0.0;
        for (const auto& [key, m] : runtime_.snapshot().material_inventory_kg)
            if (key.starts_with("bulk:") && m > kg + 1e-12) { best = key; kg = m; }
        return best;
    }
    // Which rock the cache hands over: the one with the most measured gas, which
    // is what gets carried off to be baked, else the largest stock.
    [[nodiscard]] std::string cache_take_key(const std::map<std::string, double>& stored) const {
        std::string best;
        double score = -1.0;
        for (const auto& [key, kg] : stored) {
            const auto f = outcrop_measured_gas_fraction(key.substr(5));
            const double v = f && *f >= propellant_min_fraction ? 1.0 + *f : kg / 1000.0;
            if (v > score) { score = v; best = key; }
        }
        return best;
    }
    // Which rock on board becomes a wall or a wheel: never the gassy one while
    // there is other rock. Known-dry rock goes first, then unmeasured.
    [[nodiscard]] std::string building_rock_key() const {
        std::string best;
        double score = -1.0;
        for (const auto& [key, kg] : runtime_.snapshot().material_inventory_kg) {
            if (!key.starts_with("bulk:") || kg <= 1e-12) continue;
            const auto f = outcrop_measured_gas_fraction(key.substr(5));
            const double v = (!f ? 1.0 : *f < propellant_min_fraction ? 2.0 : 0.0) + kg / 1000.0;
            if (v > score) { score = v; best = key; }
        }
        return best;
    }
    [[nodiscard]] double probe_bulk_kg() const {
        double kg = 0.0;
        for (const auto& [key, m] : runtime_.snapshot().material_inventory_kg) if (key.starts_with("bulk:")) kg += m;
        return kg;
    }

    // Common arm/power/exclusivity gate for jobs done with the tool at a sphere.
    [[nodiscard]] std::string tool_job_blocker(int arm, const Vector3d& center, double radius, double energy_j,
                                               const std::string& site = "cache site") const {
        if (!awakening_energy_active() || research_bench_ || specimen_research_preview_) return "Opening campaign only";
        if (outcrop_cut_) return "A cut, drill or bit job is already running";
        if (probe_motion_active() || phase_cycle_ || tray_job_ || bulk_degas_ || strip_ || !campaign_crusher_lot_.empty())
            return "Finish fixture work or movement first";
        if (holding_specimen() || !released_specimen_.empty() || !acquisition_target_.empty())
            return "Finish the current acquisition first";
        const auto a = arm_id(arm);
        if (!a) return "No such arm";
        const auto& state = rig_.arm(*a);
        if (!state.is_deployed || state.is_deploying || state.is_stowing) return "Deploy the arm";
        if (!state.tool_attached) return "Fit the processing tool";
        const auto gap = tool_gap_to(arm, center, radius);
        if (!gap || *gap > MiningSystem::kGeneration1ToolWorkingReachM) return "Move the tool tip to the " + site;
        if (*gap < -0.02) return "Tool is penetrating the " + site + "; back out";
        const auto& s = runtime_.snapshot();
        if (contact_dot(s.velocity_mps, s.velocity_mps) > 1e-12) return "Stop the probe first";
        if (!s.computation_operational || s.power_allocated_computation_w < 25 || !s.sensors_operational ||
            s.power_allocated_sensors_w < 50 || s.is_overheated) return "CPU and optics power required";
        if (s.stored_energy_j < energy_j + 1e-9) {
            char need[64];
            std::snprintf(need, sizeof need, "%.0f J of stored energy required", energy_j);
            return need;
        }
        return {};
    }

    [[nodiscard]] std::string cache_build_blocker(int arm, const std::string& id, const Vector3d& center, double radius) const {
        if (id.empty() || id.find(':') != std::string::npos) return "Invalid cache id";
        if (caches_.contains(id) || find_body(id)) return "Cache already built";
        if (!caches_.empty()) return "One cache at the crash site for now";
        if (!std::isfinite(center.x) || !std::isfinite(center.y) || !std::isfinite(center.z) ||
            !std::isfinite(radius) || radius < 0.15 || radius > 0.5) return "Invalid cache site";
        if (probe_bulk_kg() + 1e-9 < kCacheBuildKg) return "5 kg of drilled rock required";
        for (const auto& other : runtime_.static_bodies()) {
            const auto delta = contact_subtract(center, other.center_m);
            if (std::sqrt(contact_dot(delta, delta)) < other.radius_m + radius + 0.05) return "Cache site is obstructed";
        }
        return tool_job_blocker(arm, center, radius, kCacheBuildJ);
    }
    bool start_cache_build(int arm, const std::string& id, const Vector3d& center, double radius) {
        if (!cache_build_blocker(arm, id, center, radius).empty()) return false;
        try {
            runtime_.consume_stored_energy_j(kCacheBuildJ);  // prepaid; never refunded
            outcrop_cut_ = OutcropCut{OutcropJobKind::Build, id, *arm_id(arm), rig_.arm(*arm_id(arm)).angles, center,
                                      kCacheBuildTicks, "", radius};
            return true;
        } catch (const std::exception&) { return false; }
    }

    // A full cache makes room for a rock there is less of: some of the most plentiful
    // kind is tipped out. Returns how much of it that takes, or 0 when there is room
    // already or the new rock is itself the plentiful one.
    [[nodiscard]] double cache_tip_kg(const std::map<std::string, double>& stored, const std::string& key, double load_kg) const {
        double total = 0.0;
        for (const auto& [k, kg] : stored) total += kg;
        const double need = total + load_kg - cache_capacity_kg();
        if (need <= 1e-9 || load_kg <= 1e-9 || stored.empty()) return 0.0;
        const auto most = std::max_element(stored.begin(), stored.end(), [](const auto& x, const auto& y) { return x.second < y.second; });
        const auto own = stored.find(key);
        return most->first != key && (own == stored.end() ? 0.0 : own->second) + load_kg <= most->second - need ? need : 0.0;
    }
    void make_cache_room(std::map<std::string, double>& stored, const std::string& key, double load_kg) {
        const double need = cache_tip_kg(stored, key, load_kg);
        if (need <= 0.0) return;
        std::max_element(stored.begin(), stored.end(), [](const auto& x, const auto& y) { return x.second < y.second; })->second -= need;
    }
    [[nodiscard]] bool cache_takes_load(const std::string& id) const {
        const auto it = caches_.find(id);
        const auto key = probe_bulk_key();
        if (it == caches_.end() || key.empty()) return false;
        double total = 0.0;
        for (const auto& [k, kg] : it->second.stored) total += kg;
        return total + 1e-9 < cache_capacity_kg() ||
            cache_tip_kg(it->second.stored, key, std::min(kCacheTransferKg, inventory_kg(key))) > 0.0;
    }

    // to_cache: probe storage -> cache; otherwise cache -> probe storage.
    [[nodiscard]] std::string cache_transfer_blocker(int arm, const std::string& id, bool to_cache) const {
        const auto it = caches_.find(id);
        const auto body = find_body(id);
        if (it == caches_.end() || !body) return "No cache built";
        if (to_cache) {
            if (probe_bulk_key().empty()) return "No drilled rock in probe storage";
            if (!cache_takes_load(id)) return "Cache is full";
        } else {
            if (it->second.stored.empty()) return "Cache is empty";
            const auto& s = runtime_.snapshot();
            if (s.storage_used_kg + 1e-3 > s.storage_capacity_kg) return "Probe storage is full";
        }
        return tool_job_blocker(arm, body->center_m, body->radius_m, kCacheTransferJ);
    }
    bool start_cache_transfer(int arm, const std::string& id, bool to_cache) {
        if (!cache_transfer_blocker(arm, id, to_cache).empty()) return false;
        try {
            runtime_.consume_stored_energy_j(kCacheTransferJ);  // prepaid; never refunded
            outcrop_cut_ = OutcropCut{to_cache ? OutcropJobKind::Store : OutcropJobKind::Take, id, *arm_id(arm),
                                      rig_.arm(*arm_id(arm)).angles, {}, kCacheTransferTicks, ""};
            return true;
        } catch (const std::exception&) { return false; }
    }

    // ---- research station (mine slice 4)
    // Built beside the cache from cache rock. It stores nothing; it prepares
    // 0.100 kg test portions of cache rock and sets each one loose on its
    // bench, where the normal gripper route acquires it. A portion is the
    // same material as the outcrop its rock came from. Provisional constants.
    static constexpr double kStationBuildKg = 8.0;
    static constexpr double kStationBuildJ = 4000.0;
    static constexpr std::int64_t kStationBuildTicks = 90 * SimulationClock::TicksPerSecond;
    static constexpr double kPortionKg = kOpeningPortionKg;
    // A made part needs more rock than a test does, so the station also cuts a
    // large sample. It is the same material and follows the same rules.
    static constexpr double kLargePortionKg = kOpeningLargePortionKg;
    static constexpr double kPortionJ = 300.0;
    static constexpr std::int64_t kPortionTicks = 20 * SimulationClock::TicksPerSecond;
    static constexpr int kMaxPortions = 99;
    [[nodiscard]] static std::string portion_id(const std::string& outcrop, int n) {
        return outcrop + ":portion-" + outcrop_cut_number(n);
    }
    [[nodiscard]] static std::string portion_lot(const std::string& outcrop, int n) {
        return outcrop + "-portion-" + outcrop_cut_number(n);
    }
    // Portions are counted by identity (loose body or receipt), like cuts.
    [[nodiscard]] int portions(const std::string& outcrop) const {
        int n = 0;
        while (n < kMaxPortions) {
            const auto id = portion_id(outcrop, n + 1);
            if (!find_body(id) && !specimen_identity_used(id, portion_lot(outcrop, n + 1))) break;
            ++n;
        }
        return n;
    }
    [[nodiscard]] std::string loose_portion() const {
        for (const auto& [id, d] : deposits_)
            for (int n = 1; n <= portions(id); ++n)
                if (find_body(portion_id(id, n))) return portion_id(id, n);
        return {};
    }
    // Largest rock stock held in any cache (map order breaks ties).
    [[nodiscard]] std::string cache_rock_key() const {
        std::string best;
        double kg = 0.0;
        for (const auto& [cid, c] : caches_)
            for (const auto& [key, m] : c.stored) if (key != reclaimed_rock_key && m > kg + 1e-12) { best = key; kg = m; }
        return best;
    }
    [[nodiscard]] double cache_rock_kg() const {
        double kg = 0.0;
        for (const auto& [cid, c] : caches_) for (const auto& [key, m] : c.stored) kg += m;
        return kg;
    }
    // Reclaimed rock goes first: nobody can prove what it is, and building does not mind.
    void debit_cache_rock(double kg) {
        for (auto& [cid, c] : caches_) {
            const auto it = c.stored.find(reclaimed_rock_key);
            if (it == c.stored.end()) continue;
            const double take = std::min(kg, it->second);
            it->second -= take;
            kg -= take;
            if (it->second <= 1e-9) c.stored.erase(it);
        }
        while (kg > 1e-12) {
            const auto key = cache_rock_key();
            if (key.empty()) return;
            for (auto& [cid, c] : caches_) {
                auto it = c.stored.find(key);
                if (it == c.stored.end()) continue;
                const double take = std::min(kg, it->second);
                it->second -= take;
                kg -= take;
                if (it->second <= 1e-9) c.stored.erase(it);
                break;
            }
        }
    }

    struct StationInfo {
        bool exists{false};
        std::int64_t built_tick{0};
        double tool_gap_m{-1.0};
        std::string source_outcrop{};   // where the next portion's rock comes from
        int portions{0};
        std::string loose_portion{};
        double loose_portion_kg{0.0};
        std::string next_portion{};
        std::string next_lot{};
        double cache_rock_kg{0.0};
        // Mine slice 6: every outcrop's portion count and cached rock.
        std::map<std::string, int> rock_portions{};
        std::map<std::string, double> rock_cache_kg{};
    };
    [[nodiscard]] double cache_rock_kg(const std::string& outcrop) const {
        double kg = 0.0;
        for (const auto& [cid, c] : caches_)
            if (const auto it = c.stored.find(bulk_key(outcrop)); it != c.stored.end()) kg += it->second;
        return kg;
    }
    [[nodiscard]] StationInfo station_info(const std::string& id) const {
        StationInfo out;
        out.cache_rock_kg = cache_rock_kg();
        const auto key = cache_rock_key();
        out.source_outcrop = key.empty() ? std::string{} : key.substr(5);
        // With the cache empty, still report the (first) outcrop so earlier
        // portions stay listed.
        if (out.source_outcrop.empty())
            for (const auto& [did, d] : deposits_)
                if (is_outcrop_material(d.deposit.material_id)) { out.source_outcrop = did; break; }
        out.loose_portion = loose_portion();
        if (const auto loose = find_body(out.loose_portion)) out.loose_portion_kg = loose->sample_mass_kg;
        for (const auto& [did, d] : deposits_)
            if (is_outcrop_material(d.deposit.material_id)) {
                out.rock_portions[did] = portions(did);
                out.rock_cache_kg[did] = cache_rock_kg(did);
            }
        if (!out.source_outcrop.empty()) {
            out.portions = portions(out.source_outcrop);
            out.next_portion = portion_id(out.source_outcrop, out.portions + 1);
            out.next_lot = portion_lot(out.source_outcrop, out.portions + 1);
        }
        const auto it = stations_.find(id);
        if (it == stations_.end()) return out;
        out.exists = true;
        out.built_tick = it->second;
        out.tool_gap_m = outcrop_tool_gap(id, 0).value_or(-1.0);
        return out;
    }

    [[nodiscard]] std::string station_build_blocker(int arm, const std::string& id, const Vector3d& center, double radius) const {
        if (id.empty() || id.find(':') != std::string::npos) return "Invalid station id";
        if (stations_.contains(id) || find_body(id)) return "Research station already built";
        if (!stations_.empty()) return "One research station at the crash site for now";
        if (caches_.empty()) return "Build the storage cache first";
        if (!std::isfinite(center.x) || !std::isfinite(center.y) || !std::isfinite(center.z) ||
            !std::isfinite(radius) || radius < 0.15 || radius > 0.5) return "Invalid station site";
        if (cache_rock_kg() + 1e-9 < kStationBuildKg) return "8 kg of rock in the cache required";
        for (const auto& other : runtime_.static_bodies()) {
            const auto delta = contact_subtract(center, other.center_m);
            if (std::sqrt(contact_dot(delta, delta)) < other.radius_m + radius + 0.05) return "Station site is obstructed";
        }
        return tool_job_blocker(arm, center, radius, kStationBuildJ, "station site");
    }
    bool start_station_build(int arm, const std::string& id, const Vector3d& center, double radius) {
        if (!station_build_blocker(arm, id, center, radius).empty()) return false;
        try {
            runtime_.consume_stored_energy_j(kStationBuildJ);  // prepaid; never refunded
            outcrop_cut_ = OutcropCut{OutcropJobKind::StationBuild, id, *arm_id(arm), rig_.arm(*arm_id(arm)).angles, center,
                                      kStationBuildTicks, "", radius};
            return true;
        } catch (const std::exception&) { return false; }
    }

    // rock: the outcrop whose cache rock to use; empty = the largest stock.
    [[nodiscard]] std::string portion_blocker(int arm, const std::string& id, const Vector3d& pickup,
                                              const std::string& rock = {}, bool large = false) const {
        const auto body = find_body(id);
        if (!stations_.contains(id) || !body) return "No research station built";
        if (!loose_portion().empty()) return "Collect the loose test portion first";
        const auto key = rock.empty() ? cache_rock_key() : bulk_key(rock);
        if (key.empty() || cache_rock_kg(key.substr(5)) + 1e-9 < kPortionKg)
            return rock.empty() ? "No rock in the cache" : "No " + rock + " rock in the cache";
        if (large && cache_rock_kg(key.substr(5)) + 1e-9 < kLargePortionKg) return "A large sample needs 0.300 kg of one rock in the cache";
        if (portions(key.substr(5)) >= kMaxPortions) return "No test portion labels left for this rock";
        if (!std::isfinite(pickup.x) || !std::isfinite(pickup.y) || !std::isfinite(pickup.z)) return "Invalid pickup point";
        const auto from_station = contact_subtract(pickup, body->center_m);
        const double surface = std::sqrt(contact_dot(from_station, from_station)) - body->radius_m;
        if (surface < kOutcropChipRadiusM - 1e-9 || surface > kOutcropPickupReachM) return "Pickup point is not at the station";
        for (const auto& other : runtime_.static_bodies()) {
            if (other.body_id == id) continue;
            const auto delta = contact_subtract(pickup, other.center_m);
            if (std::sqrt(contact_dot(delta, delta)) < other.radius_m + kOutcropChipRadiusM) return "Pickup point is obstructed";
        }
        return tool_job_blocker(arm, body->center_m, body->radius_m, kPortionJ, "research station");
    }
    bool start_portion(int arm, const std::string& id, const Vector3d& pickup, const std::string& rock = {}, bool large = false) {
        if (!portion_blocker(arm, id, pickup, rock, large).empty()) return false;
        try {
            runtime_.consume_stored_energy_j(kPortionJ);  // prepaid; never refunded
            outcrop_cut_ = OutcropCut{OutcropJobKind::Portion, id, *arm_id(arm), rig_.arm(*arm_id(arm)).angles, pickup,
                                      kPortionTicks, rock.empty() ? cache_rock_key() : bulk_key(rock)};
            outcrop_cut_->portion_kg = large ? kLargePortionKg : kPortionKg;
            return true;
        } catch (const std::exception&) { return false; }
    }

    // ---- worker bots (mine slice 5)
    // A small tracked miner built at the research station from cache rock, including
    // its own integral cutting head. It drives a fixed straight-line route
    // dock -> outcrop -> cache, drills with its own bit, carries up to 1 kg of
    // bulk rock to the cache, and charges from the probe battery at its dock.
    // Everything it does costs its own battery energy; charging costs the
    // probe's. Provisional constants.
    static constexpr double kBotBuildKg = 4.0;          // chassis and integral cutting head
    static constexpr double kBotBuildJ = 6000.0;
    static constexpr std::int64_t kBotBuildTicks = 120 * SimulationClock::TicksPerSecond;
    static constexpr double kBotBatteryJ = kWorkerBotBatteryJ;
    static constexpr double kBotCargoKg = kWorkerBotCargoKg;
    static constexpr double kBotRadiusM = kWorkerBotRadiusM;
    static constexpr double kBotSpeedMps = 0.05;
    static constexpr double kBotDriveW = 6.0;
    static constexpr double kBotChargeW = 40.0;
    static constexpr double kBotProbeReserveJ = 20000.0;  // never charge the probe below this
    static constexpr double kBotUnloadJ = 100.0;
    static constexpr std::int64_t kBotUnloadTicks = 15 * SimulationClock::TicksPerSecond;
    static constexpr double kBotTripReserveJ = 600.0;     // drive home and unload after a pass
    // Leave the dock once a full load (two passes) and the trip home are covered.
    static constexpr double kBotLeaveJ = 2 * kDrillPassJ + kBotTripReserveJ + 400.0;
    // Mine slice 13: a miner's tray holds 1.0 kg, or 1.5 kg once widened.
    [[nodiscard]] double bot_cargo_kg(const WorkerBotSaveData& b) const {
        return b.kind == "miner" && upgrades_.contains("wide-tray") ? kWorkerBotWideTrayKg : kBotCargoKg;
    }
    // Leave the dock once a full tray of passes and the trip home are covered.
    [[nodiscard]] double bot_leave_j(const WorkerBotSaveData& b) const {
        // Two passes leave at kBotLeaveJ; each extra pass adds its energy
        // plus 400 J of drive margin.
        const double passes = std::round(bot_cargo_kg(b) / kDrillPassKg);
        return kBotLeaveJ + (passes - 2.0) * (kDrillPassJ + 400.0) + bot_far_j(b);
    }

    // Worker Drive Mk I: a route the player showed it can be far longer than the first ones.
    // It keeps enough to come home and unload, and leaves with enough for the way there too.
    // Far Mining Mk I (docs/FAR_MINING_MK1.md): on rollers of hard rock the tracks run three
    // times as fast for the same power, so each metre costs a third.
    static constexpr double kRollerSpeedup = 3.0;
    [[nodiscard]] double bot_speed_mps() const { return upgrades_.contains(track_rollers_upgrade) ? kRollerSpeedup * kBotSpeedMps : kBotSpeedMps; }
    [[nodiscard]] double bot_drive_j_per_m() const { return kBotDriveW / bot_speed_mps(); }
    [[nodiscard]] static double bot_haul_m(const WorkerBotSaveData& b) {
        const auto ch = bot_chain(b);
        return ch.length() - ch.cache_s;
    }
    [[nodiscard]] double bot_home_j(const WorkerBotSaveData& b) const {
        return std::max(kBotTripReserveJ, bot_haul_m(b) * bot_drive_j_per_m() + kBotUnloadJ + 100.0);
    }
    [[nodiscard]] double bot_far_j(const WorkerBotSaveData& b) const {
        if (bot_home_j(b) <= kBotTripReserveJ) return 0.0;  // the first routes keep their old rhythm
        return std::max(0.0, 2.0 * bot_haul_m(b) * bot_drive_j_per_m() + kBotUnloadJ + 100.0 - kBotTripReserveJ);
    }

    struct BotInfo {
        bool exists{false};
        WorkerBotSaveData bot{};
        Vector3d position{};
    };
    [[nodiscard]] BotInfo bot_info(const std::string& id) const {
        BotInfo out;
        const auto it = bots_.find(id);
        if (it == bots_.end()) return out;
        out.exists = true;
        out.bot = it->second;
        if (const auto body = find_body(id)) out.position = body->center_m;
        return out;
    }
    // A route point is valid if a bot sphere there touches no registered body
    // (other than the bot itself) and sits away from the probe.
    [[nodiscard]] std::string bot_point_blocker(const std::string& self, const Vector3d& p) const {
        if (!std::isfinite(p.x) || !std::isfinite(p.y) || !std::isfinite(p.z)) return "Invalid route point";
        const auto here = runtime_.snapshot().position_m;
        const auto from_probe = contact_subtract(p, here);
        if (std::sqrt(contact_dot(from_probe, from_probe)) < 1.8) return "Route point is too close to the probe";
        for (const auto& other : runtime_.static_bodies()) {
            if (other.body_id == self) continue;
            const auto delta = contact_subtract(p, other.center_m);
            if (std::sqrt(contact_dot(delta, delta)) < other.radius_m + kBotRadiusM + 0.01)
                return "Route is blocked by " + other.body_id;
        }
        return {};
    }
    [[nodiscard]] std::string bot_route_blocker(const std::string& self, const Vector3d& a, const Vector3d& b) const {
        constexpr int kSamples = 40;
        for (int i = 0; i <= kSamples; ++i) {
            const double t = static_cast<double>(i) / kSamples;
            const Vector3d p{a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, a.z + (b.z - a.z) * t};
            if (auto r = bot_point_blocker(self, p); !r.empty()) return r;
        }
        return {};
    }
    [[nodiscard]] std::string bot_build_blocker(int arm, const std::string& id, const std::string& station,
                                                const Vector3d& dock, const Vector3d& cache_point, const Vector3d& outcrop_point) const {
        if (id.empty() || id.find(':') != std::string::npos) return "Invalid bot id";
        if (bots_.contains(id) || find_body(id)) return "Mining bot already built";
        int miners = 0;
        for (const auto& [bid, other] : bots_) if (other.kind == "miner") ++miners;
        if (miners >= kWorkerBotMaxMiners) return "Two mining bots at the crash site for now";
        const auto sbody = find_body(station);
        if (!stations_.contains(station) || !sbody) return "Build the research station first";
        if (caches_.empty()) return "Build the storage cache first";
        const std::string outcrop = miner_outcrop_at(outcrop_point);
        if (outcrop.empty()) return any_outcrop() ? "Outcrop stop is not at the outcrop" : "No registered outcrop";
        if (cache_rock_kg() + 1e-9 < kBotBuildKg) return "4 kg of rock in the cache required";
        if (auto r = bot_point_blocker(id, dock); !r.empty()) return "Dock: " + r;
        if (auto r = bot_point_blocker(id, cache_point); !r.empty()) return "Cache stop: " + r;
        if (auto r = bot_point_blocker(id, outcrop_point); !r.empty()) return "Outcrop stop: " + r;
        if (auto r = bot_route_blocker(id, dock, cache_point); !r.empty()) return "Dock to cache: " + r;
        if (auto r = bot_route_blocker(id, cache_point, outcrop_point); !r.empty()) return "Cache to outcrop: " + r;
        const auto cbody = find_body(caches_.begin()->first);
        const auto gap = [&](const Vector3d& p, const StaticSphereBody& b) {
            const auto d = contact_subtract(p, b.center_m);
            return std::sqrt(contact_dot(d, d)) - b.radius_m - kBotRadiusM;
        };
        if (!cbody || gap(cache_point, *cbody) > 0.10) return "Cache stop is not beside the cache";
        return tool_job_blocker(arm, sbody->center_m, sbody->radius_m, kBotBuildJ, "research station");
    }
    [[nodiscard]] bool any_outcrop() const {
        for (const auto& [did, d] : deposits_) if (is_outcrop_material(d.deposit.material_id)) return true;
        return false;
    }
    // Mine slice 12: a new miner works the registered outcrop its stop is
    // beside (gap at most 0.10 m), so the second bot can start at C.
    [[nodiscard]] std::string miner_outcrop_at(const Vector3d& stop) const {
        for (const auto& [did, d] : deposits_) {
            if (!is_outcrop_material(d.deposit.material_id)) continue;
            const auto body = find_body(did);
            if (!body) continue;
            const auto delta = contact_subtract(stop, body->center_m);
            if (std::sqrt(contact_dot(delta, delta)) - body->radius_m - kBotRadiusM <= 0.10) return did;
        }
        return {};
    }
    bool start_bot_build(int arm, const std::string& id, const std::string& station,
                         const Vector3d& dock, const Vector3d& cache_point, const Vector3d& outcrop_point) {
        if (!bot_build_blocker(arm, id, station, dock, cache_point, outcrop_point).empty()) return false;
        try {
            runtime_.consume_stored_energy_j(kBotBuildJ);  // prepaid; never refunded
            pending_bot_ = WorkerBotSaveData{};
            pending_bot_->body_id = id;
            pending_bot_->dock_m = dock;
            pending_bot_->cache_point_m = cache_point;
            pending_bot_->outcrop_point_m = outcrop_point;
            outcrop_cut_ = OutcropCut{OutcropJobKind::BotBuild, station, *arm_id(arm), rig_.arm(*arm_id(arm)).angles, {},
                                      kBotBuildTicks, id};
            return true;
        } catch (const std::exception&) { pending_bot_.reset(); return false; }
    }
    // ---- survey bot (mine slice 6)
    // A light tracked scout built at the station from cache rock. It needs no
    // drill bit. One trip: drive dock -> cache stop -> survey stop, survey the
    // site (prepaid), and if rock is there register it as a new outcrop and
    // bring a 0.50 kg core back to the cache. The site is unknown to the probe
    // until surveyed. Provisional constants.
    static constexpr double kScoutBuildKg = 3.0;
    static constexpr double kScoutBuildJ = 4000.0;
    static constexpr std::int64_t kScoutBuildTicks = 90 * SimulationClock::TicksPerSecond;
    static constexpr double kSurveyJ = 2000.0;
    static constexpr std::int64_t kSurveyTicks = 120 * SimulationClock::TicksPerSecond;
    static constexpr double kSurveyCoreKgNative = kSurveyCoreKg;
    // Leave once the survey, the trip both ways and the unload are covered.
    static constexpr double kScoutLeaveJ = kSurveyJ + 2 * kBotTripReserveJ + kBotUnloadJ;

    [[nodiscard]] std::string scout_build_blocker(int arm, const std::string& id, const std::string& station,
                                                  const Vector3d& dock, const Vector3d& cache_point, const Vector3d& site_stop,
                                                  const std::string& site_id, const Vector3d& site, double site_radius) const {
        if (id.empty() || id.find(':') != std::string::npos) return "Invalid bot id";
        if (bots_.contains(id) || find_body(id)) return "Survey bot already built";
        for (const auto& [bid, other] : bots_) if (other.kind == "surveyor") return "One survey bot at the crash site for now";
        const auto sbody = find_body(station);
        if (!stations_.contains(station) || !sbody) return "Build the research station first";
        if (caches_.empty()) return "Build the storage cache first";
        if (cache_rock_kg() + 1e-9 < kScoutBuildKg) return "3 kg of rock in the cache required";
        if (site_id.empty() || site_id.find(':') != std::string::npos || site_id == id) return "Invalid survey site";
        if (!std::isfinite(site.x) || !std::isfinite(site.y) || !std::isfinite(site.z) || !std::isfinite(site_radius) ||
            site_radius < 0.15 || site_radius > 0.5) return "Invalid survey site";
        // A site that is already known is no survey target.
        if (deposits_.contains(site_id) || find_body(site_id)) return "Survey site already known";
        if (auto r = bot_point_blocker(id, dock); !r.empty()) return "Dock: " + r;
        if (auto r = bot_point_blocker(id, cache_point); !r.empty()) return "Cache stop: " + r;
        if (auto r = bot_point_blocker(id, site_stop); !r.empty()) return "Survey stop: " + r;
        if (auto r = bot_route_blocker(id, dock, cache_point); !r.empty()) return "Dock to cache: " + r;
        if (auto r = bot_route_blocker(id, cache_point, site_stop); !r.empty()) return "Cache to survey site: " + r;
        const auto len = [](const Vector3d& p, const Vector3d& q) {
            const auto d = contact_subtract(p, q);
            return std::sqrt(contact_dot(d, d));
        };
        const auto cbody = find_body(caches_.begin()->first);
        if (!cbody || len(cache_point, cbody->center_m) - cbody->radius_m - kBotRadiusM > 0.10) return "Cache stop is not beside the cache";
        const double site_gap = len(site_stop, site) - site_radius - kBotRadiusM;
        if (site_gap < 0.0 || site_gap > 0.10) return "Survey stop is not at the survey site";
        // The route must stay clear of the rock it will find.
        constexpr int kSamples = 40;
        for (int i = 0; i <= kSamples; ++i) {
            const double t = static_cast<double>(i) / kSamples;
            const Vector3d a{dock.x + (cache_point.x - dock.x) * t, dock.y + (cache_point.y - dock.y) * t, dock.z + (cache_point.z - dock.z) * t};
            const Vector3d b{cache_point.x + (site_stop.x - cache_point.x) * t, cache_point.y + (site_stop.y - cache_point.y) * t,
                             cache_point.z + (site_stop.z - cache_point.z) * t};
            if (len(a, site) < site_radius + kBotRadiusM || len(b, site) < site_radius + kBotRadiusM - 1e-9)
                return "Route crosses the survey site";
        }
        for (const auto& other : runtime_.static_bodies())
            if (len(site, other.center_m) < other.radius_m + site_radius + 0.05) return "Survey site overlaps " + other.body_id;
        return tool_job_blocker(arm, sbody->center_m, sbody->radius_m, kScoutBuildJ, "research station");
    }
    bool start_scout_build(int arm, const std::string& id, const std::string& station,
                           const Vector3d& dock, const Vector3d& cache_point, const Vector3d& site_stop,
                           const std::string& site_id, const Vector3d& site, double site_radius) {
        if (!scout_build_blocker(arm, id, station, dock, cache_point, site_stop, site_id, site, site_radius).empty()) return false;
        try {
            runtime_.consume_stored_energy_j(kScoutBuildJ);  // prepaid; never refunded
            pending_bot_ = WorkerBotSaveData{};
            pending_bot_->body_id = id;
            pending_bot_->kind = "surveyor";
            pending_bot_->outcrop_id = site_id;
            pending_bot_->dock_m = dock;
            pending_bot_->cache_point_m = cache_point;
            pending_bot_->outcrop_point_m = site_stop;
            pending_bot_->site_m = site;
            pending_bot_->site_radius_m = site_radius;
            outcrop_cut_ = OutcropCut{OutcropJobKind::BotBuild, station, *arm_id(arm), rig_.arm(*arm_id(arm)).angles, {},
                                      kScoutBuildTicks, id};
            return true;
        } catch (const std::exception&) { pending_bot_.reset(); return false; }
    }
    [[nodiscard]] bool site_found(const WorkerBotSaveData& b) const { return deposits_.contains(b.outcrop_id); }

    // ---- mine slice 10: send the survey bot to a farther site. Once its
    // current site is found, a parked, idle, empty survey bot can be given a
    // new, still unknown site and stop; its dock and cache stop stay. No new
    // save field: the target is its existing outcrop_id, site_m and stop.
    [[nodiscard]] std::string scout_site_blocker(const std::string& id, const std::string& site_id, const Vector3d& site,
                                                 double site_radius, const Vector3d& stop) const {
        const auto it = bots_.find(id);
        if (it == bots_.end() || it->second.kind != "surveyor") return "No survey bot built";
        const auto& b = it->second;
        if (!site_found(b)) return "Finish the current survey first";
        if (b.working || b.state != "docked" || b.cargo_kg > 1e-9) return "Recall the survey bot and let it park empty first";
        if (site_id.empty() || site_id.find(':') != std::string::npos || site_id == id) return "Invalid survey site";
        if (!std::isfinite(site.x) || !std::isfinite(site.y) || !std::isfinite(site.z) || !std::isfinite(site_radius) ||
            site_radius < 0.15 || site_radius > 0.5) return "Invalid survey site";
        if (deposits_.contains(site_id) || find_body(site_id)) return "Survey site already known";
        if (auto r = bot_point_blocker(id, stop); !r.empty()) return "Survey stop: " + r;
        if (auto r = bot_route_blocker(id, b.cache_point_m, stop); !r.empty()) return "Cache to survey site: " + r;
        const auto len = [](const Vector3d& p, const Vector3d& q) {
            const auto d = contact_subtract(p, q);
            return std::sqrt(contact_dot(d, d));
        };
        const double gap = len(stop, site) - site_radius - kBotRadiusM;
        if (gap < 0.0 || gap > 0.10) return "Survey stop is not at the survey site";
        constexpr int kSamples = 40;
        for (const auto& [from, to] : {std::pair{b.dock_m, b.cache_point_m}, std::pair{b.cache_point_m, stop}})
            for (int i = 0; i <= kSamples; ++i) {
                const double t = static_cast<double>(i) / kSamples;
                const Vector3d q{from.x + (to.x - from.x) * t, from.y + (to.y - from.y) * t, from.z + (to.z - from.z) * t};
                if (len(q, site) < site_radius + kBotRadiusM - 1e-9) return "Route crosses the survey site";
            }
        for (const auto& other : runtime_.static_bodies())
            if (len(site, other.center_m) < other.radius_m + site_radius + 0.05) return "Survey site overlaps " + other.body_id;
        return {};
    }
    bool set_scout_site(const std::string& id, const std::string& site_id, const Vector3d& site, double site_radius,
                        const Vector3d& stop) {
        if (!scout_site_blocker(id, site_id, site, site_radius, stop).empty()) return false;
        auto& b = bots_.at(id);
        b.outcrop_id = site_id;
        b.site_m = site;
        b.site_radius_m = site_radius;
        b.outcrop_point_m = stop;
        b.status = "Next survey site set. Send it when ready.";
        return true;
    }

    // ---- fabricator (mine slice 8)
    // A third structure, built beside the station from cache rock. It turns
    // cache rock of a rock proven hard (a banked lot from that outcrop that
    // did not fracture at 750 N) into wear parts: a hard-faced drill bit
    // (each drill pass frees 0.8 kg instead of 0.5) and a wall of hard
    // blocks that raises the cache to 45 kg. Provisional constants.
    static constexpr double kFabBuildKg = 6.0;
    static constexpr double kFabBuildJ = 5000.0;
    static constexpr std::int64_t kFabBuildTicks = 120 * SimulationClock::TicksPerSecond;
    static constexpr double kHardFacedPassJ = 900.0;
    static constexpr std::int64_t kHardFacedPassTicks = 36 * SimulationClock::TicksPerSecond;
    // proof: "hard" (a banked lot survived the 750 N crush) or "insulator"
    // (hard, and a banked lot measured at least 10 kohm at 1 V).
    struct Recipe { const char* id; double rock_kg; double energy_j; std::int64_t ticks; const char* proof; };
    static constexpr Recipe kRecipes[] = {
        {"hard-faced-bit", 1.0, 2500.0, 60 * SimulationClock::TicksPerSecond, "hard"},
        {"cache-wall", 2.0, 3000.0, 90 * SimulationClock::TicksPerSecond, "hard"},
        // Mine slice 11: an insulated charging lead for the bot docks. The
        // bare lead is current-limited to 40 W because conductive drill dust
        // would short it; sleeved in hard insulating rock (one that neither
        // conducts nor cracks) it can carry 80 W.
        {"insulated-lead", 1.0, 2000.0, 60 * SimulationClock::TicksPerSecond, "insulator"},
        // Mine slice 13: hard rock plates widen the miners' cargo trays, so
        // a trip carries three drill passes (1.5 kg) instead of two.
        {"wide-tray", 1.5, 3000.0, 90 * SimulationClock::TicksPerSecond, "hard"},
        // Far Mining Mk I: rollers of hard rock under the bots' tracks.
        {track_rollers_upgrade, 1.5, 3000.0, 90 * SimulationClock::TicksPerSecond, "hard"},
        // A steering mirror for the eye (docs/SCAN_MIRROR_MK1.md): hard rock
        // plates for its frame, then a stage cut from clear, hard, insulating
        // crystal that can place the image finely enough to fill in detail.
        {"scan-mirror", 1.0, 3500.0, 120 * SimulationClock::TicksPerSecond, "hard"},
        {"fine-scan", 1.0, 5000.0, 150 * SimulationClock::TicksPerSecond, "crystal"},
        // Lab upgrades (docs/STRONG_PRESS_AND_REACTION_CELL_MK1.md): a lever
        // frame with hard anvils doubles the fixture's 750 N, and a lined cup
        // holds a hot spot under vacuum or under rock gas.
        {"strong-press", 1.5, 3000.0, 90 * SimulationClock::TicksPerSecond, "hard"},
        {"reaction-cell", 1.0, 3000.0, 90 * SimulationClock::TicksPerSecond, "hard"},
        // Recycler Mk I (docs/RECYCLER_MK1.md): hard jaws that take the laboratory's leavings.
        {recycler_upgrade, 2.0, 4000.0, 120 * SimulationClock::TicksPerSecond, "hard"},
        // Laboratory Mk I (docs/LABORATORY_MK1.md): a carousel that feeds the test fixture.
        {sample_changer_upgrade, 1.5, 3500.0, 100 * SimulationClock::TicksPerSecond, "hard"},
        // Fix_It slice 2: pressed hard-rock bearings free the seized starboard
        // arm. It braces the wreck against the rock, so the port arm's tool can
        // press harder: the same work and energy, in two thirds of the time.
        {"starboard-arm", 2.0, 4000.0, 120 * SimulationClock::TicksPerSecond, "hard"},
    };
    static constexpr double kWideTrayKg = kWorkerBotWideTrayKg;
    static constexpr std::int64_t kBracedStepTicks = kFixedStepTicks * 3 / 2;
    [[nodiscard]] bool starboard_arm_repaired() const { return upgrades_.contains("starboard-arm"); }
    // Job progress made in one fixed step; bots work on their own clock.
    [[nodiscard]] std::int64_t arm_job_step_ticks() const {
        const auto own = starboard_arm_repaired() ? kBracedStepTicks : kFixedStepTicks;
        return company_near_ ? own * 3 / 2 : own;   // the other player's probe steadies it
    }
    // Simulated seconds an arm job of this much work takes now.
    [[nodiscard]] double arm_job_seconds(std::int64_t work_ticks) const {
        return static_cast<double>(work_ticks) / SimulationClock::TicksPerSecond *
            static_cast<double>(kFixedStepTicks) / static_cast<double>(arm_job_step_ticks());
    }
    static constexpr double kInsulatorOhm = kOpeningInsulatorOhm;
    static constexpr double kInsulatedChargeW = 80.0;
    [[nodiscard]] double bot_charge_w() const { return upgrades_.contains("insulated-lead") ? kInsulatedChargeW : kBotChargeW; }
    // The proofs below hold when the probe tested the rock itself, or was taught
    // by the other player (docs/TEACH_AND_SEND_MK1.md).
    // A banked lot from this outcrop measured as an insulator at 1 V.
    [[nodiscard]] bool rock_proven_insulator(const std::string& outcrop) const {
        if (neighbour_.knows(outcrop, "insulator")) return true;
        for (const auto& [lot, r] : specimen_receipts_)
            if (material_source_key(r.source_body_id) == outcrop && r.electrical_resistance_ohm &&
                *r.electrical_resistance_ohm >= kInsulatorOhm) return true;
        return false;
    }
    // A cast blank of a banked lot from this outcrop measured as optically clear.
    [[nodiscard]] bool rock_proven_clear(const std::string& outcrop) const {
        if (neighbour_.knows(outcrop, "clear")) return true;
        for (const auto& [lot, r] : specimen_receipts_)
            if (material_source_key(r.source_body_id) == outcrop && !r.lens_stages.empty() &&
                r.lens_stages[0].measurement >= scan_crystal_min_transmission) return true;
        return false;
    }
    [[nodiscard]] bool rock_proven(const std::string& outcrop, const std::string& proof) const {
        if (proof == "crystal") return rock_proven_hard(outcrop) && rock_proven_insulator(outcrop) && rock_proven_clear(outcrop);
        return proof == "insulator" ? rock_proven_hard(outcrop) && rock_proven_insulator(outcrop) : rock_proven_hard(outcrop);
    }
    [[nodiscard]] static const Recipe* recipe(const std::string& id) {
        for (const auto& r : kRecipes) if (id == r.id) return &r;
        return nullptr;
    }
    [[nodiscard]] bool hard_faced(const std::string& bit_lot) const {
        return !bit_lot.empty() && upgrades_.contains("hard-faced-bit:" + bit_lot);
    }
    [[nodiscard]] double drill_pass_j(const std::string& bit_lot) const {
        return hard_faced(bit_lot) ? kHardFacedPassJ : kDrillPassJ;
    }
    [[nodiscard]] std::int64_t drill_pass_ticks(const std::string& bit_lot) const {
        return hard_faced(bit_lot) ? kHardFacedPassTicks : soft_bit(bit_lot) ? 2 * kDrillPassTicks : kDrillPassTicks;
    }
    // Upgrade parked miners first, then the probe, without requiring that its
    // bit be removed. Return an already-faced bit only when nothing remains.
    [[nodiscard]] std::string facing_target_bit() const {
        std::string done;
        for (const auto& [id, b] : bots_)
            if (b.kind == "miner" && !b.drill_bit_lot.empty() && b.state == "docked" && !b.working) {
                if (!hard_faced(b.drill_bit_lot)) return b.drill_bit_lot;
                if (done.empty()) done = b.drill_bit_lot;
            }
        const auto bit = fitted_drill_bit();
        if (!bit.empty()) return bit;
        return done;
    }
    [[nodiscard]] bool has_upgrade(const std::string& id) const { return upgrades_.contains(id); }
    [[nodiscard]] const std::set<std::string>& upgrades() const { return upgrades_; }

    // ---- Teach and Send Mk I (docs/TEACH_AND_SEND_MK1.md)
    [[nodiscard]] const Neighbour& neighbour() const { return neighbour_; }
    [[nodiscard]] bool recipe_built(const std::string& what) const {
        return what == "hard-faced-bit" ? std::any_of(upgrades_.begin(), upgrades_.end(), [](const auto& u) { return u.starts_with("hard-faced-bit:"); })
                                        : upgrades_.contains(what);
    }
    // ---- Better Together Mk I (docs/BETTER_TOGETHER_MK1.md). Never part of a save: it holds
    // only while the other player is there, and the link says so every frame.
    void set_company(bool near, double study_pace) {
        company_near_ = near;
        company_study_ = std::isfinite(study_pace) ? std::clamp(study_pace, 1.0, taught_study_pace) : 1.0;
    }
    [[nodiscard]] bool company_near() const { return company_near_; }
    [[nodiscard]] double company_study() const { return company_study_; }
    bool puff_hand() { return company_near_ && hand_fits() && hand_.puff(); }
    [[nodiscard]] double charge_kj() const { return runtime_.snapshot().stored_energy_j / 1000.0; }
    [[nodiscard]] bool dock_trades() const { return departure_ && dock_.done(); }
    [[nodiscard]] static std::set<std::string> recipe_proofs(const std::string& what) {
        const auto* r = recipe(what);
        if (!r) return {};
        const std::string proof = r->proof;
        if (proof == "crystal") return {"hard", "insulator", "clear"};
        return proof == "insulator" ? std::set<std::string>{"hard", "insulator"} : std::set<std::string>{"hard"};
    }
    // The rocks this recipe is known to work with here: what a lesson in it says.
    [[nodiscard]] RockProofs lesson(const std::string& what) const {
        RockProofs out;
        const auto* r = recipe(what);
        if (!r || !recipe_built(what)) return out;
        for (const auto& [rock, d] : deposits_)
            if (is_outcrop_material(d.deposit.material_id) && rock_proven(rock, r->proof)) out[rock] = recipe_proofs(what);
        return out;
    }
    // Nothing about this recipe is left to find out: it is built, or a rock for it is proven.
    [[nodiscard]] bool recipe_known(const std::string& what) const {
        const auto* r = recipe(what);
        return r && (recipe_built(what) || std::any_of(deposits_.begin(), deposits_.end(), [&](const auto& e) {
            return is_outcrop_material(e.second.deposit.material_id) && rock_proven(e.first, r->proof); }));
    }
    [[nodiscard]] std::string learn_blocker(const std::string& what, const RockProofs& proofs) const {
        if (!recipe(what)) return "This game does not know that part";
        if (recipe_built(what)) return "Already built";
        if (proofs.empty() || !rock_proofs_true(proofs)) return "The lesson does not fit this world";
        const auto need = recipe_proofs(what);
        for (const auto& [rock, known] : proofs) if (known != need) return "The lesson does not fit this world";
        if (neighbour_.taught.contains(what)) return "Already taught";
        if (recipe_known(what)) return "Already known: the rock for it is proven";
        auto all = neighbour_.proofs;
        all.insert(proofs.begin(), proofs.end());
        return all.size() > neighbour_most_rocks ? "The lesson does not fit this world" : "";
    }
    bool learn(const std::string& what, const RockProofs& proofs) {
        if (!learn_blocker(what, proofs).empty()) return false;
        for (const auto& [rock, known] : proofs) neighbour_.proofs[rock].insert(known.begin(), known.end());
        neighbour_.taught.insert(what);
        return true;
    }
    // What could go into a parcel: proven kinds of rock in the cache, and metal on board.
    [[nodiscard]] std::map<std::string, double> parcel_stock() const {
        std::map<std::string, double> out;
        if (const double kj = charge_kj() - charge_keep_kj; company_near_ && kj >= parcel_min_kg) out[parcel_charge] = kj;
        if (dock_trades()) {
            if (dock_.iron_kg >= parcel_min_kg) out[parcel_dock_iron] = dock_.iron_kg;
            if (dock_.gas_kg >= parcel_min_kg) out[parcel_dock_gas] = dock_.gas_kg;
        }
        if (departure_) return out;
        for (const auto& [id, c] : caches_) for (const auto& [key, kg] : c.stored) if (key != reclaimed_rock_key && kg >= parcel_min_kg) out[key] += kg;
        if (const double kg = inventory_kg(salvage_metal_lot); kg >= parcel_min_kg) out[salvage_metal_lot] = kg;
        return out;
    }
    // The room there is for more of this material.
    [[nodiscard]] double parcel_room_kg(const std::string& key) const {
        if (key == parcel_charge) return std::max(0.0, runtime_.snapshot().energy_capacity_j / 1000.0 - charge_kj());
        if (parcel_dock(key)) return !dock_trades() ? 0.0 : std::max(0.0, key == parcel_dock_iron ? dock_.iron_room_kg() - dock_.iron_kg : dock_.gas_room_kg() - dock_.gas_kg);
        if (key == salvage_metal_lot) {
            const auto& s = runtime_.snapshot();
            return std::max(0.0, s.storage_capacity_kg - s.storage_used_kg);
        }
        double room = 0.0;
        for (const auto& [id, c] : caches_) {
            double stored = 0.0;
            for (const auto& [k, kg] : c.stored) stored += kg;
            room = std::max(room, cache_capacity_kg() - stored);
        }
        return room;
    }
    [[nodiscard]] std::string send_blocker(const std::string& key, double kg) const {
        const bool anywhere = key == parcel_charge || parcel_dock(key);
        if (departure_ && !anywhere) return "You have left the ground: the cache is down there";
        if (key == parcel_charge && !company_near_) return "Charge goes over a lead: stand beside each other first";
        if (outcrop_cut_ && !anywhere) return "Wait until the arm has finished its job";
        if (neighbour_.outbox.size() >= parcel_most_waiting) return "Too many parcels are still on their way";
        if (!std::isfinite(kg) || kg < parcel_min_kg - 1e-9 || kg > parcel_max_kg + 1e-9) return key == parcel_charge ? "Send between 0.1 and 200 kJ" : "Send between 0.1 and 200 kg";
        const auto stock = parcel_stock();
        const auto it = stock.find(key);
        return it == stock.end() || it->second + 1e-9 < kg ? "There is not that much of it here" : "";
    }
    bool send_parcel(const std::string& id, const std::string& to, const std::string& key, double kg) {
        if (!parcel_name_valid(id) || !parcel_name_valid(to) || !send_blocker(key, kg).empty() ||
            std::any_of(neighbour_.outbox.begin(), neighbour_.outbox.end(), [&](const auto& p) { return p.id == id; })) return false;
        kg = std::min(kg, parcel_stock().at(key));
        if (key == parcel_charge) {
            try { runtime_.consume_stored_energy_j(kg * 1000.0); } catch (const std::exception&) { return false; }
        } else if (parcel_dock(key)) {
            auto& store = key == parcel_dock_iron ? dock_.iron_kg : dock_.gas_kg;
            store = std::max(0.0, store - kg);
        } else if (key == salvage_metal_lot) {
            try { runtime_.consume_stored_material_kg(key, kg); } catch (const std::exception&) { return false; }
        } else {
            double left = kg;
            for (auto& [cid, c] : caches_) {
                const auto it = c.stored.find(key);
                if (it == c.stored.end() || left <= 0.0) continue;
                const double take = std::min(left, it->second);
                it->second -= take;
                left -= take;
                if (it->second <= 1e-9) c.stored.erase(it);
            }
        }
        neighbour_.outbox.push_back({id, to, key, kg, false, false});
        return true;
    }
    [[nodiscard]] std::string receive_blocker(const std::string& id, const std::string& key, double kg) const {
        if (!parcel_name_valid(id) || !std::isfinite(kg) || kg < parcel_min_kg - 1e-9 || kg > parcel_max_kg + 1e-9) return "Not a parcel this game knows";
        if (key == parcel_charge) return parcel_room_kg(key) + 1e-9 < kg ? "Their battery has no room for that much" : "";
        if (parcel_dock(key)) return !dock_trades() ? "They have no space dock yet" : parcel_room_kg(key) + 1e-9 < kg ? "Their dock has no room for it" : "";
        if (key != salvage_metal_lot) {
            const auto d = deposits_.find(key.starts_with("bulk:") ? key.substr(5) : "");
            if (d == deposits_.end() || !is_outcrop_material(d->second.deposit.material_id)) return "That rock is not known there yet";
        }
        if (departure_) return "They have left the ground";
        if (key != salvage_metal_lot && caches_.empty()) return "They have no storage cache yet";
        if (parcel_room_kg(key) + 1e-9 < kg) return key == salvage_metal_lot ? "Their probe has no room for it" : "Their cache has no room for it";
        return {};
    }
    [[nodiscard]] bool parcel_taken(const std::string& id) const {
        return std::find(neighbour_.taken.begin(), neighbour_.taken.end(), id) != neighbour_.taken.end();
    }
    // A parcel that was already unpacked is taken again without adding anything.
    bool receive_parcel(const std::string& id, const std::string& key, double kg) {
        if (parcel_taken(id)) return true;
        if (!receive_blocker(id, key, kg).empty() || !unpack(key, kg)) return false;
        neighbour_.received_kg[key] += kg;
        neighbour_.taken.push_back(id);
        if (neighbour_.taken.size() > parcel_ids_kept) neighbour_.taken.erase(neighbour_.taken.begin());
        return true;
    }
    // From here on the other game may have unpacked it, whether its answer arrives or not.
    bool tell_parcel(const std::string& id) {
        for (auto& p : neighbour_.outbox) if (p.id == id && !p.refused) return p.told = true;
        return false;
    }
    // By hand, and only while the other game cannot have it: the same rock must not be in both.
    bool take_back_parcel(const std::string& id) {
        return std::any_of(neighbour_.outbox.begin(), neighbour_.outbox.end(), [&](const auto& p) { return p.id == id && !p.told; }) && settle_parcel(id, false);
    }
    // The answer to a parcel. Refused, it comes back, and waits outside while there is no room.
    bool settle_parcel(const std::string& id, bool taken) {
        const auto p = std::find_if(neighbour_.outbox.begin(), neighbour_.outbox.end(), [&](const auto& o) { return o.id == id; });
        if (p == neighbour_.outbox.end()) return false;
        if (!taken) {
            p->refused = true;
            if (!unpack(p->key, p->kg)) return false;
        }
        neighbour_.outbox.erase(p);
        return true;
    }
private:
    bool unpack(const std::string& key, double kg) {
        if (parcel_room_kg(key) + 1e-9 < kg) return false;
        if (key == parcel_charge) { runtime_.add_stored_energy_j(kg * 1000.0); return true; }
        if (parcel_dock(key)) { (key == parcel_dock_iron ? dock_.iron_kg : dock_.gas_kg) += kg; return true; }
        if (key == salvage_metal_lot) {
            try { runtime_.add_stored_material_kg(kg, key); } catch (const std::exception&) { return false; }
            return true;
        }
        for (auto& [id, c] : caches_) {
            double stored = 0.0;
            for (const auto& [k, m] : c.stored) stored += m;
            if (cache_capacity_kg() - stored + 1e-9 < kg) continue;
            c.stored[key] += kg;
            return true;
        }
        return false;
    }
public:
    [[nodiscard]] bool fabricator_exists(const std::string& id) const { return fabricators_.contains(id); }
    [[nodiscard]] std::int64_t fabricator_built_tick(const std::string& id) const {
        const auto it = fabricators_.find(id);
        return it == fabricators_.end() ? -1 : it->second;
    }
    // A banked lot from this outcrop survived the 750 N crush.
    [[nodiscard]] bool rock_proven_hard(const std::string& outcrop) const {
        if (neighbour_.knows(outcrop, "hard")) return true;
        for (const auto& [lot, r] : specimen_receipts_) {
            if (material_source_key(r.source_body_id) != outcrop) continue;
            for (const auto& t : r.crush_trials)
                if (!t.fractured && t.force_n >= campaign_crusher_force_n(2) - 1e-9) return true;
        }
        return false;
    }
    [[nodiscard]] std::string fabricator_build_blocker(int arm, const std::string& id, const Vector3d& center, double radius) const {
        if (id.empty() || id.find(':') != std::string::npos) return "Invalid fabricator id";
        if (fabricators_.contains(id) || find_body(id)) return "Fabricator already built";
        if (!fabricators_.empty()) return "One fabricator at the crash site for now";
        if (stations_.empty()) return "Build the research station first";
        if (!std::isfinite(center.x) || !std::isfinite(center.y) || !std::isfinite(center.z) ||
            !std::isfinite(radius) || radius < 0.15 || radius > 0.5) return "Invalid fabricator site";
        if (cache_rock_kg() + 1e-9 < kFabBuildKg) return "6 kg of rock in the cache required";
        for (const auto& other : runtime_.static_bodies()) {
            const auto delta = contact_subtract(center, other.center_m);
            if (std::sqrt(contact_dot(delta, delta)) < other.radius_m + radius + 0.05) return "Fabricator site is obstructed";
        }
        return tool_job_blocker(arm, center, radius, kFabBuildJ, "fabricator site");
    }
    bool start_fabricator_build(int arm, const std::string& id, const Vector3d& center, double radius) {
        if (!fabricator_build_blocker(arm, id, center, radius).empty()) return false;
        try {
            runtime_.consume_stored_energy_j(kFabBuildJ);  // prepaid; never refunded
            outcrop_cut_ = OutcropCut{OutcropJobKind::FabBuild, id, *arm_id(arm), rig_.arm(*arm_id(arm)).angles, center,
                                      kFabBuildTicks, "", radius};
            return true;
        } catch (const std::exception&) { return false; }
    }
    // rock: the outcrop whose cache rock to use; it must be proven hard.
    [[nodiscard]] std::string fabricate_blocker(int arm, const std::string& id, const std::string& what, const std::string& rock) const {
        const auto body = find_body(id);
        if (!fabricators_.contains(id) || !body) return "No fabricator built";
        const auto* r = recipe(what);
        if (!r) return "Unknown recipe";
        if (!deposits_.contains(rock) || !is_outcrop_material(deposits_.at(rock).deposit.material_id)) return "No such rock";
        if (!rock_proven_hard(rock))
            return "Prove the rock hard first: a banked lot of it must survive the 750 N crush";
        if (std::string(r->proof) == "insulator" && !rock_proven_insulator(rock))
            return "Prove the rock insulating first: a banked lot of it must measure at least 10 kohm at 1 V";
        if (std::string(r->proof) == "crystal" && !rock_proven_insulator(rock))
            return "Prove the crystal insulating first: a banked lot of it must measure at least 10 kohm at 1 V";
        if (std::string(r->proof) == "crystal" && !rock_proven_clear(rock))
            return "Prove the crystal clear first: a cast blank of it must pass at least 75% of light";
        if (what == "strong-press" && upgrades_.contains("strong-press")) return "The strong press is already fitted";
        if (what == "reaction-cell" && upgrades_.contains("reaction-cell")) return "The reaction cell is already fitted";
        if (what == recycler_upgrade && upgrades_.contains(recycler_upgrade)) return "The recycler is already built";
        if (what == sample_changer_upgrade && upgrades_.contains(sample_changer_upgrade)) return "The sample changer is already built";
        if (what == "scan-mirror") {
            if (upgrades_.contains("scan-mirror")) return "The scan mirror is already mounted";
            if (!installed_lens()) return "Install Lens Mk I first: the mirror steps its image";
        }
        if (what == "fine-scan") {
            if (upgrades_.contains("fine-scan")) return "The fine stage is already mounted";
            if (!upgrades_.contains("scan-mirror")) return "Mount the scan mirror first";
        }
        if (what == "wide-tray") {
            if (upgrades_.contains("wide-tray")) return "The cargo trays are already widened";
            bool miner = false;
            for (const auto& [bid, b] : bots_) miner = miner || b.kind == "miner";
            if (!miner) return "Build a mining bot first";
        }
        if (what == track_rollers_upgrade) {
            if (upgrades_.contains(track_rollers_upgrade)) return "The bots already drive on rollers";
            if (std::none_of(bots_.begin(), bots_.end(), [](const auto& e) { return e.second.kind == "miner"; })) return "Build a mining bot first";
        }
        if (what == "insulated-lead") {
            if (upgrades_.contains("insulated-lead")) return "The charging lead is already insulated";
            if (bots_.empty()) return "Build a worker bot first";
        }
        if (what == "hard-faced-bit") {
            const auto bit = facing_target_bit();
            if (bit.empty()) return "Fit a drill bit to the probe, or park the mining bot, first";
            if (upgrades_.contains("hard-faced-bit:" + bit)) return "That drill bit is already hard-faced";
        }
        if (what == "starboard-arm" && starboard_arm_repaired()) return "The starboard arm is already repaired";
        if (what == "cache-wall") {
            if (caches_.empty()) return "Build the storage cache first";
            if (upgrades_.contains("cache-wall")) return "The cache wall is already raised";
        }
        if (cache_rock_kg(rock) + 1e-9 < r->rock_kg) {
            char text[96];
            std::snprintf(text, sizeof text, "%.1f kg of %s rock in the cache required", r->rock_kg, rock.c_str());
            return text;
        }
        return tool_job_blocker(arm, body->center_m, body->radius_m, r->energy_j, "fabricator");
    }
    bool start_fabricate(int arm, const std::string& id, const std::string& what, const std::string& rock) {
        if (!fabricate_blocker(arm, id, what, rock).empty()) return false;
        const auto* r = recipe(what);
        try {
            runtime_.consume_stored_energy_j(r->energy_j);  // prepaid; never refunded
            outcrop_cut_ = OutcropCut{OutcropJobKind::Fabricate, id, *arm_id(arm), rig_.arm(*arm_id(arm)).angles, {},
                                      r->ticks, what + "|" + rock};
            return true;
        } catch (const std::exception&) { return false; }
    }

    // ---- Laboratory Mk I (docs/LABORATORY_MK1.md)
    [[nodiscard]] const auto& specimen_receipts() const { return specimen_receipts_; }
    [[nodiscard]] const LabProgram& laboratory() const { return lab_; }
    [[nodiscard]] const std::string& laboratory_status() const { return lab_status_; }
    void set_laboratory_clear(bool clear) { lab_clear_ = clear; }
    bool set_lab_test(const std::string& id, bool on) {
        if (!upgrades_.contains(sample_changer_upgrade) || !lab_test_known(id)) return false;
        std::erase(lab_.tests, id);
        if (on) lab_.tests.push_back(id);
        const auto place = [](const std::string& t) { return std::find(lab_tests.begin(), lab_tests.end(), t) - lab_tests.begin(); };
        std::sort(lab_.tests.begin(), lab_.tests.end(), [&](const auto& a, const auto& b) { return place(a) < place(b); });
        if (lab_.tests.empty() && !lab_.project) lab_.working = false;
        return true;
    }
    bool set_lab_kept(const std::string& lot, bool keep) {
        if (!upgrades_.contains(sample_changer_upgrade) || !specimen_receipts_.contains(lot)) return false;
        std::erase(lab_.kept, lot);
        if (keep) lab_.kept.push_back(lot);
        return true;
    }
    bool set_laboratory_working(bool on) {
        if (!upgrades_.contains(sample_changer_upgrade) || (on && lab_.tests.empty() && !lab_.project)) return false;
        lab_.working = on;
        lab_status_.clear();
        return true;
    }
    // Standing orders beyond the samples on board: cut one from the cache, and have the rock fetched.
    bool set_lab_cut(bool on) {
        if (!upgrades_.contains(sample_changer_upgrade)) return false;
        lab_.cut = on;
        if (!on) lab_.fetch = false;
        return true;
    }
    bool set_lab_fetch(bool on) {
        if (!upgrades_.contains(sample_changer_upgrade)) return false;
        lab_.fetch = on;
        if (on) lab_.cut = true;
        return true;
    }
    // The active project first. What it needs is worked out from its plan and handed over as jobs.
    bool set_lab_project(bool on) {
        if (!upgrades_.contains(sample_changer_upgrade)) return false;
        lab_.project = on;
        if (!on) {
            lab_.jobs.clear();
            lab_.spare.clear();
            if (lab_.tests.empty()) lab_.working = false;
        }
        return true;
    }
    bool set_lab_needs(const std::vector<LabJob>& jobs, const std::vector<std::string>& spare) {
        if (!lab_.project || !std::all_of(jobs.begin(), jobs.end(), [](const auto& j) { return lab_test_known(j.test); }) ||
            std::set<std::string>(spare.begin(), spare.end()).size() != spare.size()) return false;
        lab_.jobs = jobs;
        lab_.spare = spare;
        return true;
    }
    [[nodiscard]] bool lab_possible(const std::string& id) const {
        return id == "tap_test" ? vibration_installed() : id == "burn" ? upgrades_.contains("reaction-cell") : true;
    }
    [[nodiscard]] static bool lab_answered(const SpecimenProvenance& r, const std::string& id) {
        if (id == "inspect") return r.optical_inspection_tick.has_value();
        if (id == "electrical") return r.electrical_tick.has_value();
        if (id == "thermal") return r.thermal_tick.has_value();
        if (id == "bias_pulse") return r.bias_pulse.has_value();
        if (id == "tap_test") return r.tap_test_tick.has_value();
        if (id == "burn") return r.reaction_test_tick.has_value();
        return !r.crush_trials.empty() && (r.crush_trials.back().fractured || r.crush_trials.back().force_n >= campaign_crusher_force_n(2) - 1e-9);
    }
    // One report on any sample of a rock answers a test for that rock. A test that is left, with
    // no sample that could answer it, is what a new sample is cut for: so it never cuts two at a time.
    [[nodiscard]] LabRock lab_rock(const std::string& rock) const {
        LabRock out;
        std::vector<const SpecimenProvenance*> of_it;
        for (const auto& [lot, r] : specimen_receipts_)
            if (r.source_body_id.starts_with(rock) && material_source_key(r.source_body_id) == rock) of_it.push_back(&r);
        for (const auto& id : lab_.tests) {
            if (!lab_possible(id)) continue;
            if (std::any_of(of_it.begin(), of_it.end(), [&](const auto* r) { return lab_answered(*r, id); })) { ++out.done; continue; }
            ++out.left;
            out.needs_sample = out.needs_sample || std::none_of(of_it.begin(), of_it.end(), [&](const auto* r) {
                return !lab_.keeps(r->lot_id) && lab_whole(*r) && (id != "crush" || (r->lot_id.find("-portion-") != std::string::npos && !lab_.spares(r->lot_id))); });
        }
        for (const auto* r : of_it) {
            if (r->electrical_resistance_ohm) out.resistance_ohm = *r->electrical_resistance_ohm;
            for (const auto& t : r->crush_trials) {
                out.broke = out.broke || (t.fractured && t.force_n <= campaign_crusher_force_n(2) + 1e-9);
                out.hard = out.hard || (!t.fractured && t.force_n >= campaign_crusher_force_n(2) - 1e-9);
            }
        }
        return out;
    }
    // The program wants this rock and the cache has none to cut.
    [[nodiscard]] bool lab_wants_fetched(const std::string& rock) const {
        return lab_.working && lab_.cut && lab_.fetch && cache_rock_kg(rock) + 1e-9 < lab_cut_min_kg && lab_rock(rock).needs_sample;
    }
    [[nodiscard]] std::vector<std::string> lab_rocks() const {
        std::vector<std::string> out;
        for (const auto& [id, d] : deposits_) {
            if (!is_outcrop_material(d.deposit.material_id)) continue;
            if (cache_rock_kg(id) > 1e-9 || team_.routes.contains(id) || std::any_of(specimen_receipts_.begin(), specimen_receipts_.end(),
                    [&](const auto& e) { return material_source_key(e.second.source_body_id) == id; })) out.push_back(id);
        }
        return out;
    }
    [[nodiscard]] bool lab_whole(const SpecimenProvenance& r) const {
        return r.source_radius_m && r.mechanical_model_version && !r.phase_evidence && inventory_kg(r.lot_id) > 1e-9 &&
            inventory_kg(r.lot_id) == r.collected_mass_kg && !crushed_specimen(r);
    }
    // Whether the program still has this test to do on this sample.
    [[nodiscard]] bool lab_due(const SpecimenProvenance& r, const std::string& id) const {
        if (!lab_whole(r)) return false;
        if (id == "inspect") return !r.optical_inspection_tick;
        if (id == "electrical") return !r.electrical_tick;
        if (id == "thermal") return !r.thermal_tick;
        if (id == "bias_pulse") return !r.bias_pulse;
        if (id == "tap_test") return !r.tap_test_tick && vibration_installed();
        if (id == "burn") return !r.reaction_test_tick && upgrades_.contains("reaction-cell");
        // The press can break a sample, so it only gets drilled portions, there is always more
        // of, and only until one of them has shown what its rock does at 750 N.
        if (id != "crush" || r.lot_id.find("-portion-") == std::string::npos || lab_.spares(r.lot_id)) return false;
        const auto rock = material_source_key(r.source_body_id);
        return std::none_of(specimen_receipts_.begin(), specimen_receipts_.end(), [&](const auto& other) {
            const auto& o = other.second;
            return material_source_key(o.source_body_id) == rock && !o.crush_trials.empty() &&
                (o.crush_trials.back().fractured || o.crush_trials.back().force_n >= campaign_crusher_force_n(2) - 1e-9);
        });
    }
    [[nodiscard]] std::size_t lab_due_count(const std::string& id) const {
        return static_cast<std::size_t>(std::count_if(specimen_receipts_.begin(), specimen_receipts_.end(),
            [&](const auto& e) { return !lab_.keeps(e.first) && lab_due(e.second, id); }));
    }

    // ---- Recycler Mk I (docs/RECYCLER_MK1.md)
    struct RecycleItem { std::string lot, kind; double kg{}; bool waste{}; bool queued{}; };
    [[nodiscard]] const Recycler& recycler() const { return recycler_; }
    [[nodiscard]] const std::string& recycler_status() const { return recycler_status_; }
    [[nodiscard]] double reclaimed_kg() const {
        double kg = 0.0;
        for (const auto& [id, c] : caches_) if (const auto it = c.stored.find(reclaimed_rock_key); it != c.stored.end()) kg += it->second;
        return kg;
    }
    // What the jaws may take. Waste is spent for good, so an order for "all waste"
    // covers it; anything else could still be used and needs the player's own choice.
    [[nodiscard]] std::vector<RecycleItem> recycle_items() const {
        std::vector<RecycleItem> out;
        for (const auto& [lot, kg] : runtime_.snapshot().material_inventory_kg) {
            if (kg <= 0.0 || kg > recycler_max_lot_kg) continue;
            RecycleItem item{lot, recycle_kind(lot), kg, lot.starts_with("campaign-residue:") || lot.find("-scrap:") != std::string::npos, false};
            if (lot.starts_with("campaign-cell:")) {
                const auto c = std::find_if(experimental_cells_.begin(), experimental_cells_.end(), [&](const auto& x) { return x.lot_id == lot; });
                if (c == experimental_cells_.end() || !cell_failed(*c)) continue;
                item.waste = true;
            } else if (lot.starts_with("campaign-electrical:")) {
                const auto r = specimen_receipts_.find(recycle_root(lot));
                item.waste = r != specimen_receipts_.end() && r->second.link_stages.size() == 3 &&
                    !link_qc_pass(r->second.link_stages[0].measurement, r->second.link_stages[2].measurement);
                if (!item.waste) continue;
            } else if (item.kind.empty()) {
                const auto r = specimen_receipts_.find(lot);
                if (r == specimen_receipts_.end() || !r->second.source_radius_m || kg >= r->second.collected_mass_kg - 1e-12) continue;
                item.kind = "part-used specimen";
            }
            item.queued = std::find(recycler_.queue.begin(), recycler_.queue.end(), lot) != recycler_.queue.end();
            out.push_back(std::move(item));
        }
        return out;
    }
    bool set_recycler_automatic(bool on) {
        if (!upgrades_.contains(recycler_upgrade)) return false;
        recycler_.automatic = on;
        return true;
    }
    bool order_recycling(const std::string& lot, bool on) {
        if (!upgrades_.contains(recycler_upgrade)) return false;
        auto& q = recycler_.queue;
        const auto at = std::find(q.begin(), q.end(), lot);
        if (!on) {
            if (recycler_.lot == lot) { recycler_.lot.clear(); recycler_.done_j = 0.0; }
            if (at != q.end()) q.erase(at);
            return true;
        }
        const auto items = recycle_items();
        if (at != q.end() || std::none_of(items.begin(), items.end(), [&](const auto& i) { return i.lot == lot; })) return false;
        q.push_back(lot);
        return true;
    }

    // ---- mine slice 7: send the mining bot to another outcrop. Only a parked,
    // idle, empty miner can change outcrop; its dock and cache stop stay put.
    [[nodiscard]] std::string bot_target_blocker(const std::string& id, const std::string& outcrop, const Vector3d& stop) const {
        const auto it = bots_.find(id);
        if (it == bots_.end() || it->second.kind != "miner") return "No mining bot built";
        const auto& b = it->second;
        if (b.outcrop_id == outcrop) return "The mining bot already works that outcrop";
        if (b.working || b.state != "docked" || b.cargo_kg > 1e-9) return "Stop the mining bot and let it park empty first";
        const auto d = deposits_.find(outcrop);
        const auto body = find_body(outcrop);
        if (d == deposits_.end() || !is_outcrop_material(d->second.deposit.material_id) || !body) return "No such outcrop";
        if (auto r = bot_point_blocker(id, stop); !r.empty()) return "Outcrop stop: " + r;
        if (auto r = bot_route_blocker(id, b.cache_point_m, stop); !r.empty()) return "Cache to outcrop: " + r;
        const auto delta = contact_subtract(stop, body->center_m);
        const double gap = std::sqrt(contact_dot(delta, delta)) - body->radius_m - kBotRadiusM;
        if (gap < 0.0 || gap > 0.10) return "Outcrop stop is not at the outcrop";
        return {};
    }
    bool set_bot_target(const std::string& id, const std::string& outcrop, const Vector3d& stop) {
        if (!bot_target_blocker(id, outcrop, stop).empty()) return false;
        auto& b = bots_.at(id);
        b.next_rock.clear();
        b.outcrop_id = outcrop;
        b.outcrop_point_m = stop;
        b.via_m.clear();
        b.route_s_m = 0.0;
        b.orders.resting = false;
        b.status = "Now assigned to " + outcrop + ".";
        team_learn(team_, outcrop, {stop});
        return true;
    }

    // Worker Orders Mk I (docs/WORKER_ORDERS_MK1.md): standing orders for one
    // worker. They can change at any time; the worker acts on them at its next decision.
    [[nodiscard]] WorkerOrders worker_orders(const std::string& id) const {
        if (tender_ && id == kFurnaceTenderId) return tender_->orders;
        const auto it = bots_.find(id);
        return it == bots_.end() ? WorkerOrders{} : it->second.orders;
    }
    bool set_worker_orders(const std::string& id, const WorkerOrders& orders) {
        if (!worker_orders_valid(orders)) return false;
        if (tender_ && id == kFurnaceTenderId) {
            // It runs on its own panel and never touches the probe's battery.
            if (orders.probe_reserve_j != worker_probe_reserve_min_j) return false;
            tender_->orders = orders;
            return true;
        }
        const auto it = bots_.find(id);
        if (it == bots_.end() || (it->second.kind == "surveyor" && (orders.keep_kg > 0.0 || orders.stop_when_met))) return false;
        it->second.orders = orders;
        return true;
    }
    // Rock in the cache from the outcrop this miner works.
    [[nodiscard]] double bot_stock_kg(const std::string& id) const {
        const auto it = bots_.find(id);
        return it == bots_.end() ? 0.0 : bot_stock_kg(it->second);
    }
    [[nodiscard]] double bot_stock_kg(const WorkerBotSaveData& b) const {
        const auto c = caches_.find(b.cache_id);
        if (c == caches_.end()) return 0.0;
        const auto k = c->second.stored.find(bulk_key(b.outcrop_id));
        return k == c->second.stored.end() ? 0.0 : k->second;
    }
    // A miner whose orders are met says so, and says when it will go out again.
    void say_order_met(WorkerBotSaveData& b) const {
        char text[160];
        const double stock = bot_stock_kg(b);
        if (b.orders.stop_when_met) std::snprintf(text, sizeof text, "Order met: %.1f kg in the cache. Work stopped.", stock);
        else std::snprintf(text, sizeof text, "Order met: %.1f kg in the cache. It goes out again at %.1f kg.", stock, worker_order_again_kg(b.orders, bot_cargo_kg(b)));
        b.status = text;
    }

    // Worker Drive Mk I: the player takes one worker's controls. Session-only:
    // a save made meanwhile holds a worker on its way back to its route.
    struct WorkerWheel { std::string id; double heading_deg{}; int forward{}, turn{}, climb{}; double speed_mps{}; std::string note; };
    [[nodiscard]] const std::optional<WorkerWheel>& driven_worker() const { return wheel_; }
    [[nodiscard]] std::string worker_drive_note() const { return wheel_ ? wheel_->note : std::string{}; }
    [[nodiscard]] std::string take_wheel_blocker(const std::string& id) const {
        if (wheel_) return wheel_->id == id ? "You already have its controls" : "Let go of the other one first";
        if (tender_ && id == kFurnaceTenderId) return tender_->state == "serving" ? "It is working the hearth: wait a moment" : "";
        if (flyer_ && id == kFlyerId) return flyer_wheel_blocker();
        return bots_.contains(id) ? "" : "No such worker";
    }
    // Heading in degrees, from native +x towards +y.
    bool take_wheel(const std::string& id, double heading_deg) {
        if (!take_wheel_blocker(id).empty() || !std::isfinite(heading_deg)) return false;
        const auto body = find_body(id);
        if (!body) return false;
        const auto grab = [&](std::string& state, std::string& status, std::int64_t& job, WorkerTrail& trail) {
            job = 0;   // a pass or a survey under way is abandoned, as when it is told to stop
            if (state != "retracing") trail = {body->center_m};
            state = "retracing";
            status = "You have its controls.";
        };
        if (flyer_ && id == kFlyerId) flyer_->status = "You have its controls.";
        else if (tender_ && id == kFurnaceTenderId) grab(tender_->state, tender_->status, tender_->job_ticks_left, tender_->trail);
        else { auto& b = bots_.at(id); grab(b.state, b.status, b.job_ticks_left, b.trail); }
        wheel_ = WorkerWheel{id, heading_deg, 0, 0, 0, 0.0, {}};
        return true;
    }
    bool steer_worker(int forward, int turn, int climb = 0) {
        if (!wheel_) return false;
        wheel_->forward = std::clamp(forward, -1, 1);
        wheel_->turn = std::clamp(turn, -1, 1);
        wheel_->climb = std::clamp(climb, -1, 1);
        return true;
    }
    bool let_go_wheel() {
        if (!wheel_) return false;
        if (wheel_->id == kFlyerId) {send_flyer_home("On its way back."); wheel_.reset(); return true;}
        (wheel_->id == kFurnaceTenderId ? tender_->status : bots_.at(wheel_->id).status) = "On its way back.";
        wheel_.reset();
        return true;
    }
    // ---- Flyer Mk I (docs/FLYER_MK1.md): a small worker on gas jets, cast from the wreck's metal.
    // It fills up from the furnace jar, searches the basin by itself and can be flown by hand.
    [[nodiscard]] const std::optional<Flyer>& flyer() const { return flyer_; }
    [[nodiscard]] double flyer_push_mps2() const { return flyer_push_mps2_; }
    [[nodiscard]] double flyer_reserve_kg() const {
        const auto body = find_body(kFlyerId);
        return flyer_ && body ? flyer_home_gas_kg(body->center_m, flyer_->pad_m) : 0.0;
    }
    [[nodiscard]] std::string flyer_wheel_blocker() const {
        if (flyer_->state == "parked" && flyer_->gas_kg < flyer_reserve_kg() + 0.25)
            return tender_jar_kg() > 0.0 ? "It is filling its tank: wait a moment" : "It has no gas. Let the furnace tender fill the jar first";
        return flyer_->gas_kg < flyer_reserve_kg() ? "It has just enough gas to get home" : "";
    }
    [[nodiscard]] std::string flyer_search_blocker() const {
        if (!flyer_) return "Cast the flyer first";
        if (wheel_ && wheel_->id == kFlyerId) return "Let go of its controls first";
        return flyer_->ordered ? "It is already searching" : "";
    }
    bool send_flyer() {
        if (!flyer_search_blocker().empty()) return false;
        flyer_->ordered = true;
        flyer_->row = 0;
        flyer_->status = "It searches the basin as soon as its tank is full.";
        flyer_found_.clear();
        return true;
    }
    bool recall_flyer() {
        if (!flyer_ || !flyer_->ordered) return false;
        flyer_->ordered = false;
        if (flyer_->state == "searching") send_flyer_home("Called home.");
        else flyer_->status = "Its search is called off.";
        return true;
    }
    // Where its middle rests at a spot. Over the spine, the talus and the rift there is nowhere to stand.
    [[nodiscard]] static double flyer_ground_z(double x, double y) {
        if (over_rift(x, y)) return kBasinGroundZ - 30.0;
        if (const auto level = ground_level(x, y); level && y > 1.0) return *level - 1.0 + flyer_rest_m;
        if (worker_floor(x, y)) return kBasinGroundZ + flyer_rest_m;
        return x > -13.0 && x < 14.5 && y > -1.0 && y < 11.5 ? 0.6 : kBasinGroundZ + flyer_rest_m;
    }
    // A level place near the hearth, clear of everything, on the side away from the dish and its mirrors.
    [[nodiscard]] std::optional<Vector3d> flyer_spot() const {
        const auto h = find_body(kSunFurnaceId), d = find_body(kSunFurnaceDishId);
        if (!h || !d) return std::nullopt;
        const double away = std::atan2(h->center_m.y - d->center_m.y, h->center_m.x - d->center_m.x);
        const auto near_leg = [](const Vector3d& p, const Vector3d& a, const Vector3d& b) {
            const double dx = b.x - a.x, dy = b.y - a.y, ll = dx * dx + dy * dy;
            const double u = ll <= 0.0 ? 0.0 : std::clamp(((p.x - a.x) * dx + (p.y - a.y) * dy) / ll, 0.0, 1.0);
            return std::hypot(p.x - a.x - u * dx, p.y - a.y - u * dy);
        };
        // The launch tank may stand anywhere up to 126 degrees from the dish, close in; the pad keeps out of its way.
        for (const double most : {0.55, 1.9})
          for (const double r : {2.4, 3.0, 3.6, 4.4, 5.2, 6.2, 7.2})
            for (int k = 0; k < 23; ++k) {
                const double turn = (k % 2 ? 1.0 : -1.0) * ((k + 1) / 2) * std::numbers::pi / 18.0;
                if (std::abs(turn) > most || (most > 1.0 && r < 5.0)) continue;
                const Vector3d p{h->center_m.x + r * std::cos(away + turn), h->center_m.y + r * std::sin(away + turn), kBasinGroundZ + flyer_rest_m};
                const auto level = ground_level(p.x, p.y);
                if (!level || std::abs(*level - kFloorZ) > 1e-9 || on_ramp(p.x, p.y) || (std::abs(p.x) < kRampHalfWidthM + 1.5 && p.y < kRampFootM + 3.0)) continue;
                if (worker_leg_m(p, position()) < 2.6) continue;
                bool clear = true;
                for (const auto& b : runtime_.static_bodies())
                    clear = clear && (b.body_id == kFlyerId || worker_leg_m(b.center_m, p) > b.radius_m + flyer_radius_m + 0.6);
                if (clear && tender_)
                    clear = std::min(near_leg(p, tender_->dock_m, tender_->via_m), near_leg(p, tender_->via_m, tender_->stop_m)) > flyer_radius_m + furnace_tender_radius_m + 0.35;
                if (clear) return p;
            }
        return std::nullopt;
    }
    bool build_flyer() {
        const auto spot = flyer_spot();
        if (!spot || flyer_) return false;
        auto staged = runtime_;
        try {
            staged.add_static_sphere_body({kFlyerId, *spot, flyer_radius_m, std::string("bot:") + kFlyerId, 0.0});
        } catch (const std::exception&) { return false; }
        runtime_ = std::move(staged);
        Flyer f;
        f.built_tick = runtime_.tick();
        f.pad_m = *spot;
        f.status = "Built. Its tank is empty.";
        flyer_ = f;
        return true;
    }
    void send_flyer_home(const std::string& why) {
        // The wreck may have parked where it used to stand.
        if (worker_leg_m(flyer_->pad_m, position()) < 2.4) if (const auto spot = flyer_spot()) flyer_->pad_m = *spot;
        flyer_->state = "returning";
        flyer_->status = why;
    }
    // Whatever it flies over, near enough to tell from the ground.
    void flyer_look(const Vector3d& at) {
        for (const auto& site : basin_sites()) {
            if (deposits_.contains(site.id) || std::hypot(site.center.x - at.x, site.center.y - at.y) > flyer_sight_m) continue;
            if (site.id == std::string(kIceSeamId) && mounted_filter_count() < 3) continue;
            if (!add_opening_outcrop(site.id, site.center.x, site.center.y, site.center.z, site.radius_m, site.kg)) continue;
            char text[96];
            std::snprintf(text, sizeof text, "%sCrag %c, %s", flyer_found_.empty() ? "" : "; ",
                static_cast<char>(std::toupper(static_cast<unsigned char>(site.id[11]))), site_appearance(site.id).c_str());
            flyer_found_ += text;
            if (wheel_) wheel_->note = "Found: " + flyer_found_ + ".";
        }
    }
    void advance_flyer() {
        if (!flyer_) return;
        auto& f = *flyer_;
        const double dt = static_cast<double>(kFixedStepTicks) / SimulationClock::TicksPerSecond;
        const bool held = wheel_ && wheel_->id == kFlyerId;
        flyer_push_mps2_ = 0.0;
        if (f.state == "parked" && !held) {
            const double take = std::min({flyer_fill_kg_per_s * dt, flyer_tank_kg - f.gas_kg, tender_jar_kg()});
            if (take > 0.0) { f.gas_kg += take; f.jar_drawn_kg += take; }
            const bool full = f.gas_kg >= flyer_tank_kg - 1e-9;
            if (f.ordered && full) { f.state = "searching"; f.status = "Searching the basin."; }
            else if (!full) f.status = tender_jar_kg() > 0.0 ? "Filling its tank from the furnace jar." : "Waiting for gas: the furnace jar is empty.";
            else if (f.status.starts_with("Filling") || f.status.starts_with("Waiting")) f.status = "Tank full. Ready to fly.";
            return;
        }
        FlyerMotion m{find_body(kFlyerId)->center_m, f.velocity_mps, f.gas_kg};
        const double ground = flyer_ground_z(m.at.x, m.at.y);
        Vector3d want{};
        if (held) {
            auto& w = *wheel_;
            if (m.gas_kg <= flyer_home_gas_kg(m.at, f.pad_m)) {
                wheel_.reset();
                send_flyer_home("Just enough gas to get home: it is flying back.");
                return;
            }
            if (f.state == "parked" && w.climb > 0) f.state = "returning";
            w.heading_deg = std::remainder(w.heading_deg + w.turn * flyer_turn_dps * dt, 360.0);
            const double rad = w.heading_deg * std::numbers::pi / 180.0, go = w.forward > 0 ? flyer_speed_mps : w.forward < 0 ? -0.5 * flyer_speed_mps : 0.0;
            want = {go * std::cos(rad), go * std::sin(rad), w.climb * flyer_climb_mps};
            // Out of reach of its radio it turns no further out.
            const auto fence = [&](double at, double lo, double hi, double& v) {
                if ((at < lo && v < 0.0) || (at > hi && v > 0.0)) { v = 0.0; w.note = "The edge of its radio's reach."; }
            };
            if (w.forward || w.turn || w.climb) w.note.clear();
            fence(m.at.x, -16.0, 28.0, want.x);
            fence(m.at.y, -9.0, 66.0, want.y);
            if (m.at.z > flyer_ceiling_z_m) want.z = std::min(want.z, -0.2);
            // Over the rift and the broken rock it keeps itself up.
            if (m.at.z < kBasinGroundZ + 1.5 && over_rift(m.at.x, m.at.y)) want.z = std::max(want.z, 0.6);
        } else if (f.state == "searching") {
            const auto& rows = flyer_search_rows();
            if (m.gas_kg <= flyer_home_gas_kg(m.at, f.pad_m)) { send_flyer_home("Home for gas, then on with its search."); return; }
            if (std::hypot(rows[f.row].x - m.at.x, rows[f.row].y - m.at.y) < 0.6) {
                if (f.row + 1 < rows.size()) ++f.row;
                else {
                    f.ordered = false;
                    f.row = 0;
                    send_flyer_home(flyer_found_.empty() ? "Search done: nothing new in the basin." : "Search done. Found: " + flyer_found_ + ".");
                    last_outcrop_result_ = "Flyer: " + f.status;
                    return;
                }
            }
            want = flyer_over(m, rows[f.row]);
        } else {
            if (worker_leg_m(f.pad_m, position()) < 2.0) if (const auto spot = flyer_spot()) f.pad_m = *spot;
            want = flyer_way(m, f.pad_m, ground);
        }
        auto n = flyer_step(m, want, ground, dt);
        if (const auto why = flyer_step_blocker(m.at, n.at); !why.empty()) {   // it touches, and stops dead
            n.at = m.at;
            n.v = {};
            if (held) wheel_->note = why;
        }
        if (n.gas_kg < m.gas_kg) flyer_push_mps2_ = (m.gas_kg - n.gas_kg) / dt * flyer_exhaust_mps / (flyer_dry_kg + m.gas_kg);
        f.velocity_mps = n.v;
        f.gas_kg = n.gas_kg;
        runtime_.update_static_sphere_body_position(kFlyerId, n.at);
        if (held) wheel_->speed_mps = std::hypot(n.v.x, n.v.y);
        if (n.at.z > kBasinGroundZ + 1.5) flyer_look(n.at);
        if (!held && f.state == "returning" && flyer_landed(n, f.pad_m)) f.state = "parked";
    }
    [[nodiscard]] std::string flyer_step_blocker(const Vector3d& at, const Vector3d& next) const {
        const auto hits = [&](const Vector3d& o, double r) {
            const auto a = contact_subtract(at, o), b = contact_subtract(next, o);
            const double now = std::sqrt(contact_dot(a, a)), then = std::sqrt(contact_dot(b, b));
            return then < r && then < now;
        };
        if (hits(position(), 2.0)) return "Too close to the probe.";
        for (const auto& o : runtime_.static_bodies())
            if (o.body_id != kFlyerId && hits(o.center_m, o.radius_m + flyer_radius_m + 0.02)) return deposits_.contains(o.body_id) ? "It is up against the rock." : "Something is in the way.";
        return {};
    }
    // How far it has to drive to where the player took over.
    [[nodiscard]] double worker_way_home_m() const {
        if (!wheel_) return 0.0;
        const auto body = find_body(wheel_->id);
        if (body && wheel_->id == kFlyerId) return worker_leg_m(body->center_m, flyer_->pad_m);
        return body ? worker_trail_m(wheel_->id == kFurnaceTenderId ? tender_->trail : bots_.at(wheel_->id).trail, body->center_m) : 0.0;
    }
    // The rock it stands beside, if any.
    [[nodiscard]] std::string worker_rock_here() const {
        if (!wheel_ || wheel_->id == kFlyerId) return {};
        const auto body = find_body(wheel_->id);
        return body ? miner_outcrop_at(body->center_m) : std::string{};
    }
    // "Work here": a mining bot learns the way it was driven; the tender looks for its own.
    [[nodiscard]] std::vector<Vector3d> shown_route() const {
        const auto& b = bots_.at(wheel_->id);
        std::vector<Vector3d> way{b.cache_point_m};
        way.insert(way.end(), b.trail.begin(), b.trail.end());
        way.push_back(find_body(b.body_id)->center_m);
        return worker_route_pull(way, [&](const Vector3d& p, const Vector3d& q) { return worker_leg_clear(b.body_id, p, q); });
    }
    [[nodiscard]] std::string work_here_blocker() const {
        if (!wheel_) return "Take a worker's controls first";
        const auto rock = worker_rock_here();
        if (rock.empty()) return "Drive up to a rock until it touches";
        if (wheel_->id == kFurnaceTenderId) return tender_order_blocker(rock);
        const auto& b = bots_.at(wheel_->id);
        if (b.kind != "miner") return "It has no drill: only a mining bot or the tender can work rock";
        if (deposits_.at(rock).deposit.remaining_kg <= 1e-9) return "This rock is worked out for today; more comes loose at daybreak";
        if (b.cargo_kg > 1e-9 && b.outcrop_id != rock) return "It still carries other rock. Let go and it takes that to the cache first";
        const auto way = shown_route();
        double haul = 0.0;
        for (std::size_t i = 1; i < way.size(); ++i) {
            if (!worker_leg_clear(b.body_id, way[i - 1], way[i])) return "The way from the cache is too tight for it to drive alone";
            haul += worker_leg_m(way[i - 1], way[i]);
        }
        const double passes = std::round(bot_cargo_kg(b) / kDrillPassKg) * drill_pass_j(b.drill_bit_lot);
        const double farthest = (kBotBatteryJ - passes - kBotUnloadJ - 1500.0) / (2.0 * bot_drive_j_per_m());
        if (haul > farthest) {
            char text[128];
            std::snprintf(text, sizeof text, "Too far from the cache: %.0f m, and its battery is good for %.0f m each way", haul, farthest);
            return text;
        }
        return {};
    }
    bool work_here() {
        if (!work_here_blocker().empty()) return false;
        const auto rock = worker_rock_here();
        if (wheel_->id == kFurnaceTenderId) {
            const auto r = tender_route(rock);
            // The crumbs lead back to its old route; from there on, to its dock, which every route starts from.
            const auto old = bot_chain({tender_->dock_m, tender_->via_m, tender_->stop_m});
            const double s0 = bot_chain_s(old, tender_->trail.front());
            WorkerTrail home;
            for (double s = 0.0; s < s0 - 1e-6; s += worker_crumb_m) home.push_back(bot_chain_point(old, s));
            tender_->trail.insert(tender_->trail.begin(), home.begin(), home.end());
            tender_->outcrop_id = rock; tender_->via_m = r.via; tender_->stop_m = r.stop;
            tender_->working = true;
            wheel_.reset();
            tender_->status = "It knows the rock now. Going home for its first trip.";
            return true;
        }
        auto way = shown_route();
        auto& b = bots_.at(wheel_->id);
        b.outcrop_id = rock;
        b.next_rock.clear();
        b.outcrop_point_m = way.back();
        b.via_m.assign(way.begin() + 1, way.end() - 1);
        b.trail.clear();
        b.route_s_m = b.via_m.empty() ? 0.0 : bot_chain(b).length();
        b.orders.resting = false;
        b.state = "to_outcrop";
        b.working = true;
        b.status = "It knows this rock now.";
        team_learn(team_, rock, {way.begin() + 1, way.end()});
        wheel_.reset();
        return true;
    }
    // Worker Teams Mk I (docs/WORKER_TEAMS_MK1.md): miners that share one stock list.
    [[nodiscard]] const WorkerTeam& team() const { return team_; }
    bool set_team_member(const std::string& id, bool on) {
        const auto it = bots_.find(id);
        if (it == bots_.end() || it->second.kind != "miner") return false;
        if (!on) {
            if (team_.members.erase(id) && team_.working) set_bot_working(id, false);
            return true;
        }
        for (const auto& [bid, b] : bots_) if (b.kind == "miner") team_learn(team_, b.outcrop_id, bot_way(b));
        team_.members.insert(id);
        bots_.at(id).next_rock.clear();
        team_find_ways();
        if (team_.working) set_bot_working(id, true);
        return true;
    }
    bool set_team_want(const std::string& rock, double kg) {
        const auto d = deposits_.find(rock);
        if (d == deposits_.end() || !is_outcrop_material(d->second.deposit.material_id)) return false;
        if (!std::isfinite(kg) || kg < 0.0 || kg > team_want_max_kg) return false;
        if (kg <= 1e-9) team_.want.erase(rock); else team_.want[rock] = kg;
        team_.full.erase(rock);
        team_find_ways();
        return true;
    }
    [[nodiscard]] std::string team_work_blocker() const {
        if (team_.members.empty()) return "Nobody is on the team";
        if (team_.want.empty() && !lab_.fetch) return "Say how much of which rock to keep";
        return {};
    }
    bool set_team_working(bool on) {
        if (on && !team_work_blocker().empty()) return false;
        team_.working = on;
        if (on) team_find_ways();
        for (const auto& id : team_.members) set_bot_working(id, on);
        return true;
    }
    // A stop the player knows of, for any miner that can get there.
    bool teach_team(const std::string& rock, const Vector3d& stop) {
        const auto d = deposits_.find(rock);
        const auto body = find_body(rock);
        if (d == deposits_.end() || !body || !is_outcrop_material(d->second.deposit.material_id)) return false;
        const auto delta = contact_subtract(stop, body->center_m);
        const double gap = std::sqrt(contact_dot(delta, delta)) - body->radius_m - kBotRadiusM;
        if (!(gap >= 0.0 && gap <= 0.10)) return false;
        team_learn(team_, rock, {stop});
        return true;
    }
    [[nodiscard]] double team_stock_kg(const std::string& rock) const {
        double kg = 0.0;
        for (const auto& [id, c] : caches_) if (const auto k = c.stored.find(bulk_key(rock)); k != c.stored.end()) kg += k->second;
        return kg;
    }

    // Clear of every standing body. Other workers move, so they are not counted.
    [[nodiscard]] bool worker_leg_clear(const std::string& self, const Vector3d& a, const Vector3d& b) const {
        const int n = std::max(1, static_cast<int>(std::ceil(worker_leg_m(a, b) / 0.05)));
        for (int i = 0; i <= n; ++i) {
            const double u = static_cast<double>(i) / n;
            const Vector3d p{a.x + (b.x - a.x) * u, a.y + (b.y - a.y) * u, a.z};
            if (!worker_floor(p.x, p.y)) return false;
            for (const auto& o : runtime_.static_bodies()) {
                if (o.body_id == self || o.body_id == kFurnaceTenderId || bots_.contains(o.body_id)) continue;
                const auto d = contact_subtract(p, o.center_m);
                if (std::sqrt(contact_dot(d, d)) < o.radius_m + kBotRadiusM + 0.005) return false;
            }
        }
        return true;
    }

    // Start or stop the work cycle. Stopping abandons a drill pass (its energy
    // is spent) and sends the bot home with whatever it carries.
    bool set_bot_working(const std::string& id, bool working) {
        const auto it = bots_.find(id);
        if (it == bots_.end()) return false;
        auto& b = it->second;
        // Told to stay parked: it does not go back to work by itself when more rock comes loose.
        if (!working && !b.working && b.status == kRockGoneMiner) b.status = "Parked.";
        if (b.working == working) return true;
        if (working && b.kind == "miner" && b.cargo_kg <= 1e-9 && b.orders.stop_when_met && worker_order_met(b.orders, bot_stock_kg(b))) {
            say_order_met(b);
            return false;
        }
        b.working = working;
        if (!working) {
            if (b.state == "drilling") { b.job_ticks_left = 0; b.status = "Stopped mid-pass; that pass's energy is spent."; }
            if (b.state == "surveying") { b.job_ticks_left = 0; b.status = "Survey abandoned; its energy is spent."; }
            if (b.state == "unloading") { b.job_ticks_left = 0; }
            if (b.state != "docked" && b.state != "retracing") b.state = "to_dock";
            if (b.status.empty() || b.state == "to_dock") b.status = "Returning to dock.";
        } else {
            if (b.kind == "surveyor" && site_found(b) && b.cargo_kg <= 1e-9) {
                b.working = false;
                b.status = "Survey done: no other survey site in range.";
                return false;
            }
            b.status = b.kind == "surveyor" ? "Survey trip started." : "Work started.";
        }
        return true;
    }

    [[nodiscard]] std::string outcrop_job_kind() const {
        if (!outcrop_cut_) return {};
        switch (outcrop_cut_->kind) {
            case OutcropJobKind::Cut: return "cut";
            case OutcropJobKind::Drill: return "drill";
            case OutcropJobKind::Bit: return "bit";
            case OutcropJobKind::Build: return "build";
            case OutcropJobKind::Store: return "store";
            case OutcropJobKind::Take: return "take";
            case OutcropJobKind::StationBuild: return "station";
            case OutcropJobKind::Portion: return "portion";
            case OutcropJobKind::BotBuild: return "bot";
            case OutcropJobKind::FabBuild: return "fabricator";
            case OutcropJobKind::Fabricate: return "fabricate";
            case OutcropJobKind::Survey: return "survey";
            case OutcropJobKind::Reading: return "reading";
            case OutcropJobKind::FurnaceBuild: return "furnace";
            case OutcropJobKind::FurnaceService: return "furnace_service";
            case OutcropJobKind::TenderBuild: return "furnace_tender";
            case OutcropJobKind::Salvage: return "salvage";
            case OutcropJobKind::MetalService: return "metal_service";
            case OutcropJobKind::CastPart: return "cast_part";
        }
        return {};
    }
    [[nodiscard]] double outcrop_job_remaining_s() const {
        return outcrop_cut_ ? arm_job_seconds(outcrop_cut_->ticks_left) : 0.0;
    }

    // ---- Hand on the drill Mk I (docs/HAND_ON_THE_DRILL_MK1.md)
    // What the player can lean on: the tool against rock or wreckage.
    [[nodiscard]] bool hand_fits() const {
        return outcrop_cut_ && (outcrop_cut_->kind == OutcropJobKind::Drill || outcrop_cut_->kind == OutcropJobKind::Cut ||
                                outcrop_cut_->kind == OutcropJobKind::Salvage);
    }
    bool set_hand(bool held) {
        hand_.held = held && hand_fits();
        return hand_.held == held;
    }
    [[nodiscard]] const HandDrill& hand() const { return hand_; }
    // How much of the running job is done, 0 to 1.
    [[nodiscard]] double outcrop_job_done() const {
        return outcrop_cut_ && outcrop_cut_->ticks_total > 0 ?
            std::clamp(1.0 - static_cast<double>(outcrop_cut_->ticks_left) / static_cast<double>(outcrop_cut_->ticks_total), 0.0, 1.0) : 0.0;
    }
    // The last job that a hand helped with. n counts them, so that each is told once.
    struct HandResult { int n{0}; std::string kind{}; double kg{0.0}; double good{0.0}; int binds{0}; bool clean{false}; };
    [[nodiscard]] const HandResult& last_hand() const { return last_hand_; }

    bool cancel_outcrop_cut() {
        if (!outcrop_cut_) return false;
        hand_.let_go();
        const auto k = outcrop_cut_->kind;
        last_outcrop_result_ = k == OutcropJobKind::Cut ?
            "Cut cancelled; spent energy is not refunded and no sample was produced." :
            k == OutcropJobKind::Drill ?
            "Drilling stopped; spent energy is not refunded and this pass produced nothing." :
            k == OutcropJobKind::Build ?
            "Cache building stopped; spent energy is not refunded and no rock was used." :
            k == OutcropJobKind::Store || k == OutcropJobKind::Take ?
            "Transfer stopped; spent energy is not refunded and no rock moved." :
            k == OutcropJobKind::StationBuild ?
            "Station building stopped; spent energy is not refunded and no rock was used." :
            k == OutcropJobKind::Portion ?
            "Portion preparation stopped; spent energy is not refunded and no rock was used." :
            k == OutcropJobKind::BotBuild ?
            "Bot assembly stopped; spent energy is not refunded and no rock or bit was used." :
            k == OutcropJobKind::FabBuild ?
            "Fabricator building stopped; spent energy is not refunded and no rock was used." :
            k == OutcropJobKind::Fabricate ?
            "Fabrication stopped; spent energy is not refunded and no rock was used." :
            k == OutcropJobKind::Survey ?
            "Survey stopped; spent energy is not refunded and nothing was recorded." :
            k == OutcropJobKind::Reading ?
            "Reading stopped; spent energy is not refunded and nothing was recorded." :
            k == OutcropJobKind::Salvage ?
            "Cutting stopped; spent energy is not refunded and no scrap came away." :
            k == OutcropJobKind::MetalService || k == OutcropJobKind::CastPart ?
            "Furnace work stopped; spent energy is not refunded and no metal moved." :
            "Bit grinding stopped; spent energy is not refunded and the lot is unchanged.";
        outcrop_cut_.reset();
        return true;
    }
    [[nodiscard]] const std::string& last_outcrop_result() const { return last_outcrop_result_; }

private:
    enum class OutcropJobKind { Cut, Drill, Bit, Build, Store, Take, StationBuild, Portion, BotBuild, FabBuild, Fabricate, Survey, Reading, FurnaceBuild, FurnaceService, TenderBuild, Salvage, MetalService, CastPart };
    struct OpeningCache {
        std::int64_t built_tick{0};
        std::map<std::string, double> stored{};
    };
    std::map<std::string, OpeningCache> caches_;
    std::map<std::string, std::int64_t> stations_;  // mine slice 4: id -> built tick
    std::map<std::string, WorkerBotSaveData> bots_;  // mine slice 5
    WorkerTeam team_{};
    std::optional<WorkerBotSaveData> pending_bot_;   // route of the bot being assembled
    std::map<std::string, std::int64_t> fabricators_;  // mine slice 8: id -> built tick
    std::set<std::string> upgrades_;                    // mine slice 8: fabricated upgrades
    Recycler recycler_;                                 // Recycler Mk I
    bool company_near_{false};                          // the other probe stands beside this one
    double company_study_{1.0};
    Neighbour neighbour_;                               // Teach and Send Mk I
    std::string recycler_status_;
    LabProgram lab_;                                    // Laboratory Mk I
    std::string lab_status_;
    bool lab_clear_{true};                              // the player is not using the arm or the fixture
    // Flight Recovery Mk I slice 5A: drilled rock baked for propellant.
    struct BulkDegasJob { std::string outcrop; std::int64_t start_tick{}; double input_j{}; double target_j{}; };
    std::optional<BulkDegasJob> bulk_degas_;            // session-only, like a tray job
    std::vector<BulkDegasBatch> bulk_batches_;
    struct StripJob { std::string section; std::int64_t start_tick{}; double input_j{}; };
    // Flight Recovery Mk I slice 5D: an unattended propellant run. Session-only;
    // every step goes through the same native gates as the player's commands.
    struct PropellantRun {
        std::string outcrop; double target_kg{}; int drill_arm{-1};
        bool charging{}; std::array<double,4> load{}; std::int64_t start_tick{};
        int batches{}, passes{}, charges{}; double start_kg{};
    };
    std::optional<PropellantRun> run_;
    std::string last_run_result_;
    std::optional<StripJob> strip_;                     // session-only, like a bake
    std::vector<StripRecord> strips_;
    std::string last_strip_result_;
    std::string last_bulk_degas_result_;
    // Flight Recovery Mk I slice 5B: one guided hop at a time on the drive axis.
    struct HopJob {
        HopProfile profile; int direction{}; Vector3d start{}; std::int64_t start_tick{};
        double t{}; bool falling{}; double fall_vz{}; std::string abort_body;
        Vector3d aim{1,0,0}; double heading_deg{};
    };
    std::optional<HopJob> hop_;                         // session-only, like a ground trial
    std::vector<HopFlight> hops_;
    std::string last_hop_result_;
    struct OutcropCut {
        OutcropJobKind kind{OutcropJobKind::Cut};
        std::string outcrop;      // outcrop id, or the lot for a Bit job
        ManipulatorArmId arm{ManipulatorArmId::Port};
        ManipulatorArmAngles angles{};
        Vector3d pickup{};
        std::int64_t ticks_left{0};
        std::string detail;
        double radius{0.0};       // Build/StationBuild: planned radius (pickup holds its centre)
        double portion_kg{kPortionKg};  // Portion: rock taken from the cache
        std::int64_t ticks_total{0};    // set by its first step
    };
    std::optional<OutcropCut> outcrop_cut_;
    HandDrill hand_{};              // session-only, like the job it helps
    HandResult last_hand_{};

    // One step of the tool, by hand or not, in ticks of creeping.
    [[nodiscard]] std::int64_t hand_step_ticks(OutcropCut& c) {
        if (c.ticks_total == 0) { c.ticks_total = c.ticks_left; hand_.new_pass(); }
        const std::int64_t creep = arm_job_step_ticks();
        if (!hand_fits() || (!hand_.held && hand_.force <= 0.0 && !hand_.bound())) { hand_.speed = 1.0; return creep; }
        std::string rock = c.outcrop;
        double tough = 900.0, out_kg = 0.0;
        if (c.kind == OutcropJobKind::Salvage) {
            const auto taken = salvage_.taken_kg.find(c.detail);
            out_kg = taken == salvage_.taken_kg.end() ? 0.0 : taken->second / cut_pass_kg() * kDrillPassKg;
        } else {
            tough = campaign_fracture_threshold_v1(rock);
            if (const auto d = deposits_.find(rock); d != deposits_.end()) out_kg = d->second.extracted_kg;
        }
        const double founder = hand_founder(rock, tough, out_kg + outcrop_job_done() * kDrillPassKg);
        const double speed = hand_drill_step(hand_, founder, static_cast<double>(kFixedStepTicks) / SimulationClock::TicksPerSecond);
        const auto cut = std::min(c.ticks_left, static_cast<std::int64_t>(std::llround(static_cast<double>(creep) * speed)));
        hand_drill_cut(hand_, static_cast<double>(cut) / static_cast<double>(c.ticks_total));
        return cut;
    }
    void tell_hand(const std::string& kind, double kg) {
        if (hand_.touched) last_hand_ = {last_hand_.n + 1, kind, kg, hand_.good, hand_.binds, hand_.clean()};
    }
    std::string last_outcrop_result_;
    bool registering_outcrop_{false};

    // Route: dock (0), cache stop (cache_s), the corners of a route the player
    // showed it, and the outcrop stop (length()).
    struct BotChain {
        std::vector<Vector3d> p; std::vector<double> l; double cache_s{};
        [[nodiscard]] double length() const { double m = 0.0; for (const double x : l) m += x; return m; }
    };
    [[nodiscard]] static BotChain bot_chain(std::vector<Vector3d> points) {
        BotChain ch{std::move(points), {}, 0.0};
        for (std::size_t i = 1; i < ch.p.size(); ++i) {
            const auto d = contact_subtract(ch.p[i], ch.p[i - 1]);
            ch.l.push_back(std::sqrt(contact_dot(d, d)));
        }
        ch.cache_s = ch.l.front();
        return ch;
    }
    [[nodiscard]] static BotChain bot_chain(const WorkerBotSaveData& w) {
        std::vector<Vector3d> points{w.dock_m, w.cache_point_m};
        points.insert(points.end(), w.via_m.begin(), w.via_m.end());
        points.push_back(w.outcrop_point_m);
        return bot_chain(std::move(points));
    }
    [[nodiscard]] static double bot_chain_s(const BotChain& ch, const Vector3d& p) {
        double best = 0.0, best_dist = std::numeric_limits<double>::infinity(), from = 0.0;
        for (std::size_t i = 0; i < ch.l.size(); ++i) {
            const auto &a = ch.p[i], &b = ch.p[i + 1];
            double t = 0.0;
            const auto ab = contact_subtract(b, a);
            if (ch.l[i] > 1e-12) t = std::clamp(contact_dot(contact_subtract(p, a), ab) / (ch.l[i] * ch.l[i]), 0.0, 1.0);
            const Vector3d on{a.x + ab.x * t, a.y + ab.y * t, a.z + ab.z * t};
            const auto d = contact_subtract(p, on);
            if (const double dist = std::sqrt(contact_dot(d, d)); dist < best_dist) { best_dist = dist; best = from + t * ch.l[i]; }
            from += ch.l[i];
        }
        return best;
    }
    [[nodiscard]] static Vector3d bot_chain_point(const BotChain& ch, double s) {
        double from = 0.0;
        for (std::size_t i = 0; i < ch.l.size(); ++i) {
            const bool last = i + 1 == ch.l.size();
            if (s <= from + ch.l[i] || last) {
                if (ch.l[i] <= 1e-12) return last ? ch.p[i + 1] : ch.p[i];
                const auto &a = ch.p[i], &b = ch.p[i + 1];
                const double t = i == 0 ? (s - from) / ch.l[i] : std::min(1.0, (s - from) / ch.l[i]);
                return {a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, a.z + (b.z - a.z) * t};
            }
            from += ch.l[i];
        }
        return ch.p.back();
    }
    void bot_decide(WorkerBotSaveData& b, const std::string& where) {
        char text[160];
        if (where == "dock") { b.state = "docked"; return; }
        if (where == "outcrop" && b.kind == "surveyor") {
            if (!b.working || site_found(b)) { b.state = b.cargo_kg > 1e-9 ? "to_cache" : "to_dock"; return; }
            if (b.battery_j >= kSurveyJ + kBotTripReserveJ) {
                b.battery_j -= kSurveyJ;  // prepaid from the bot battery
                b.state = "surveying";
                b.job_ticks_left = kSurveyTicks;
                b.status = "Surveying the site.";
                return;
            }
            b.state = "to_dock";
            b.status = "Battery low; returning to charge.";
            return;
        }
        if (where == "outcrop") {
            if (!b.working || (b.cargo_kg <= 1e-9 && miner_done(b))) { b.state = "to_dock"; return; }
            const auto d = deposits_.find(b.outcrop_id);
            if (d == deposits_.end() || d->second.deposit.remaining_kg <= 1e-9) {
                if (on_team(b)) {
                    b.status = "This rock is used up. The team moves on.";
                    b.state = b.cargo_kg > 1e-9 ? "to_cache" : "to_dock";
                    return;
                }
                b.status = kRockGoneMiner;
                b.working = b.cargo_kg > 1e-9;
                b.state = b.cargo_kg > 1e-9 ? "to_cache" : "to_dock";
                return;
            }
            if (b.cargo_kg + kDrillPassKg <= bot_cargo_kg(b) + 1e-9 && b.battery_j >= drill_pass_j(b.drill_bit_lot) + bot_home_j(b)) {
                b.battery_j -= drill_pass_j(b.drill_bit_lot);  // prepaid from the bot battery
                b.state = "drilling";
                b.job_ticks_left = drill_pass_ticks(b.drill_bit_lot);
                b.status = "Drilling the outcrop.";
                return;
            }
            b.state = b.cargo_kg > 1e-9 ? "to_cache" : "to_dock";
            if (b.cargo_kg <= 1e-9) b.status = "Battery low; returning to charge.";
            return;
        }
        // cache
        if (b.cargo_kg > 1e-9) {
            const auto c = caches_.find(b.cache_id);
            // More of what fills the cache is no use: its own miner stops instead, and tips
            // out its load, as a parked bot with rock on board can do nothing else.
            if (c != caches_.end()) make_cache_room(c->second.stored, bulk_key(b.outcrop_id), b.cargo_kg);
            double stored = 0.0;
            if (c != caches_.end()) for (const auto& [k, kg] : c->second.stored) stored += kg;
            if (c == caches_.end() || stored + 1e-9 >= cache_capacity_kg()) {
                b.status = "Cache full; it tipped its load out and stopped work.";
                b.cargo_kg = 0.0;
                b.working = false;
                b.state = "to_dock";
                return;
            }
            if (b.battery_j >= kBotUnloadJ) {
                b.battery_j -= kBotUnloadJ;
                b.state = "unloading";
                b.job_ticks_left = kBotUnloadTicks;
                std::snprintf(text, sizeof text, "Unloading %.2f kg into the cache.", b.cargo_kg);
                b.status = text;
                return;
            }
            b.status = "Battery too low to unload; returning to charge.";
            b.state = "to_dock";
            return;
        }
        if (b.kind == "surveyor") {
            // One trip: after the core is in the cache the survey is done.
            b.state = "to_dock";
            if (b.working && site_found(b)) { b.working = false; b.status += " Survey complete; returning to dock."; }
            return;
        }
        if (b.working && (!b.next_rock.empty() || miner_done(b) || (on_team(b) && !lab_errand(b).empty()))) { b.state = "to_dock"; return; }
        b.state = b.working && b.battery_j >= drill_pass_j(b.drill_bit_lot) + kBotTripReserveJ + 100.0 + bot_far_j(b) ? "to_outcrop" : "to_dock";
        if (b.state == "to_dock" && b.working) b.status = "Battery low; returning to charge.";
    }
    // A teammate goes by the stock list; its own keep order waits until it leaves the team.
    [[nodiscard]] bool on_team(const WorkerBotSaveData& b) const { return team_.working && team_.members.contains(b.body_id); }
    [[nodiscard]] bool miner_done(const WorkerBotSaveData& b) const {
        if (!on_team(b)) return worker_order_met(b.orders, bot_stock_kg(b));
        const auto w = team_.want.find(b.outcrop_id);
        const auto d = deposits_.find(b.outcrop_id);
        if (d != deposits_.end() && d->second.deposit.remaining_kg > 1e-9 && lab_wants_fetched(b.outcrop_id)) return false;
        return w == team_.want.end() || d == deposits_.end() || d->second.deposit.remaining_kg <= 1e-9 || team_stock_kg(b.outcrop_id) >= w->second - 1e-9;
    }
    [[nodiscard]] static std::vector<Vector3d> bot_way(const WorkerBotSaveData& b) {
        auto way = b.via_m;
        way.push_back(b.outcrop_point_m);
        return way;
    }
    // Clear of every standing body, and of the others' docks: they may be parked there.
    [[nodiscard]] bool team_leg_clear(const WorkerBotSaveData& b, const Vector3d& from, const Vector3d& to) const {
        const double l2 = std::max(1e-12, (to.x - from.x) * (to.x - from.x) + (to.y - from.y) * (to.y - from.y));
        for (const auto& [id, o] : bots_) {
            if (id == b.body_id) continue;
            const double u = std::clamp(((o.dock_m.x - from.x) * (to.x - from.x) + (o.dock_m.y - from.y) * (to.y - from.y)) / l2, 0.0, 1.0);
            const Vector3d on{from.x + u * (to.x - from.x), from.y + u * (to.y - from.y), from.z};
            if (worker_leg_m(o.dock_m, on) < 2.0 * kBotRadiusM + 0.02) return false;
        }
        return worker_leg_clear(b.body_id, from, to);
    }
    // Straight there, or round one corner. Empty when neither is clear.
    [[nodiscard]] std::vector<Vector3d> team_leg(const WorkerBotSaveData& b, const Vector3d& from, const Vector3d& to) const {
        if (team_leg_clear(b, from, to)) return {to};
        const double l = worker_leg_m(from, to);
        if (l < 1e-6) return {};
        std::vector<Vector3d> best;
        double best_m = std::numeric_limits<double>::infinity();
        for (const double u : {0.2, 0.35, 0.5, 0.65, 0.8}) for (const double side : {0.3, -0.3, 0.6, -0.6, 0.9, -0.9, 1.3, -1.3}) {
            const Vector3d c{from.x + u * (to.x - from.x) - side * (to.y - from.y) / l, from.y + u * (to.y - from.y) + side * (to.x - from.x) / l, from.z};
            const double m = worker_leg_m(from, c) + worker_leg_m(c, to);
            if (m < best_m && team_leg_clear(b, from, c) && team_leg_clear(b, c, to)) { best = {c, to}; best_m = m; }
        }
        return best;
    }
    // Far Mining Mk I: with rollers a miner finds its own way over the basin floor.
    [[nodiscard]] static double segment_gap_m(const Vector3d& p, const Vector3d& q, const Vector3d& at) {
        const double dx = q.x - p.x, dy = q.y - p.y, ll = dx * dx + dy * dy;
        const double u = ll < 1e-12 ? 0.0 : std::clamp(((at.x - p.x) * dx + (at.y - p.y) * dy) / ll, 0.0, 1.0);
        return std::hypot(p.x + u * dx - at.x, p.y + u * dy - at.y);
    }
    [[nodiscard]] bool far_leg_clear(const WorkerBotSaveData& b, const Vector3d& p, const Vector3d& q) const {
        if (segment_gap_m(p, q, position()) <= 1.85 || !team_leg_clear(b, p, q)) return false;
        // Nobody tries this way first, so nothing may be left to a near miss between two samples.
        return std::none_of(runtime_.static_bodies().begin(), runtime_.static_bodies().end(), [&](const auto& o) {
            const double dz = o.center_m.z - p.z;
            return o.body_id != b.body_id && o.body_id != kFurnaceTenderId && !bots_.contains(o.body_id) &&
                std::hypot(segment_gap_m(p, q, o.center_m), dz) < o.radius_m + kBotRadiusM + 0.015; });
    }
    // A free place to drill from, on the side the bot comes from, or as near to that as there is.
    [[nodiscard]] std::vector<Vector3d> far_stops(const WorkerBotSaveData& b, const std::string& rock) const {
        std::vector<Vector3d> stops;
        const auto body = find_body(rock);
        if (!body) return stops;
        const double z = b.cache_point_m.z, dz = z - body->center_m.z, reach = body->radius_m + kBotRadiusM + 0.05;
        const double r = std::sqrt(std::max(0.0, reach * reach - dz * dz));
        for (int k = 0; k < 16; ++k) {
            const double a = k * std::numbers::pi / 8.0;
            const Vector3d p{body->center_m.x + r * std::cos(a), body->center_m.y + r * std::sin(a), z};
            if (miner_outcrop_at(p) != rock || !far_leg_clear(b, p, p)) continue;
            if (std::none_of(bots_.begin(), bots_.end(), [&](const auto& e) {
                    return e.first != b.body_id && e.second.kind == "miner" && worker_leg_m(e.second.outcrop_point_m, p) < 2.0 * kBotRadiusM + 0.06; })) stops.push_back(p);
        }
        return stops;
    }
    // Every place on the floor the bot can drive to from the cache, and how. One search serves all rocks.
    struct FloorWays {
        static constexpr double cell = 0.4, x0 = -16.0, y0 = -8.0;
        static constexpr int nx = 111, ny = 139;
        std::vector<double> m = std::vector<double>(nx * ny, std::numeric_limits<double>::infinity());
        std::vector<int> from = std::vector<int>(nx * ny, -1);
        [[nodiscard]] static Vector3d at(int i, double z) { return {x0 + cell * (i % nx), y0 + cell * (i / nx), z}; }
        template <class Visit> static void near(const Vector3d& p, int reach, Visit visit) {
            const int cx = static_cast<int>(std::lround((p.x - x0) / cell)), cy = static_cast<int>(std::lround((p.y - y0) / cell));
            for (int y = std::max(0, cy - reach); y <= std::min(ny - 1, cy + reach); ++y)
                for (int x = std::max(0, cx - reach); x <= std::min(nx - 1, cx + reach); ++x) visit(y * nx + x);
        }
    };
    [[nodiscard]] FloorWays floor_ways(const WorkerBotSaveData& b) const {
        FloorWays f;
        std::set<std::pair<double, int>> open;
        const double z = b.cache_point_m.z;
        const auto offer = [&](int i, int from, double m) {
            if (m >= f.m[i] - 1e-9) return;
            open.erase({f.m[i], i});
            f.m[i] = m; f.from[i] = from;
            open.insert({m, i});
        };
        FloorWays::near(b.cache_point_m, 3, [&](int i) {
            const auto p = FloorWays::at(i, z);
            if (far_leg_clear(b, b.cache_point_m, p)) offer(i, -1, worker_leg_m(b.cache_point_m, p));
        });
        while (!open.empty()) {
            const int i = open.begin()->second;
            open.erase(open.begin());
            const auto p = FloorWays::at(i, z);
            FloorWays::near(p, 1, [&](int j) {
                const auto q = FloorWays::at(j, z);
                const double m = f.m[i] + worker_leg_m(p, q);
                if (j != i && m < f.m[j] - 1e-9 && far_leg_clear(b, p, q)) offer(j, i, m);
            });
        }
        return f;
    }
    // Corners from the cache, and last the stop beside the rock. Empty when there is no way.
    [[nodiscard]] std::vector<Vector3d> far_way(const WorkerBotSaveData& b, const std::string& rock, const FloorWays& f) const {
        const double z = b.cache_point_m.z;
        double best = std::numeric_limits<double>::infinity();
        int last = -1;
        Vector3d stop{};
        for (const auto& s : far_stops(b, rock)) FloorWays::near(s, 2, [&](int i) {
            const auto p = FloorWays::at(i, z);
            if (const double m = f.m[i] + worker_leg_m(p, s); m < best - 1e-9 && far_leg_clear(b, p, s)) { best = m; last = i; stop = s; }
        });
        if (last < 0) return {};
        std::vector<Vector3d> way{stop};
        for (int i = last; i >= 0; i = f.from[i]) way.push_back(FloorWays::at(i, z));
        way.push_back(b.cache_point_m);
        std::reverse(way.begin(), way.end());
        way = worker_route_pull(way, [&](const Vector3d& p, const Vector3d& q) { return far_leg_clear(b, p, q); });
        way.erase(way.begin());
        auto trial = b;
        trial.via_m.assign(way.begin(), way.end() - 1);
        trial.outcrop_point_m = way.back();
        return way.size() <= team_route_points_max && bot_leave_j(trial) <= kBotBatteryJ ? way : std::vector<Vector3d>{};
    }
    // Rocks the player knows of that stand where tracks can go. The ice is the furnace's business,
    // and outcrop E counts once the basin has been looked at.
    [[nodiscard]] std::string far_rock_blocker(const std::string& rock) const {
        const auto d = deposits_.find(rock);
        const auto body = find_body(rock);
        if (d == deposits_.end() || !body || !is_outcrop_material(d->second.deposit.material_id)) return "No such rock";
        if (rock == kIceSeamId) return "Ice melts in a cargo tray: the probe or the furnace tender has to dig it";
        if (!worker_floor(body->center_m.x, body->center_m.y)) return "It is beyond the rift, and tracks cannot cross";
        return {};
    }
    [[nodiscard]] bool basin_known() const {
        return std::any_of(deposits_.begin(), deposits_.end(), [](const auto& e) { return e.first.starts_with("crash-crag-"); });
    }
    void team_find_ways() {
        if (!upgrades_.contains(track_rollers_upgrade)) return;
        for (const auto& id : team_.members) {
            const auto& b = bots_.at(id);
            std::optional<FloorWays> f;
            for (const auto& [rock, d] : deposits_) {
                const bool far = rock.starts_with("crash-crag-") || (rock == "crash-outcrop-e" && basin_known());
                if (!far || !far_rock_blocker(rock).empty() || !team_way(b, rock).empty()) continue;
                if (!f) f = floor_ways(b);
                if (const auto way = far_way(b, rock, *f); !way.empty()) team_learn(team_, rock, way);
            }
        }
    }
public:
    [[nodiscard]] static std::vector<Vector3d> bot_road(const WorkerBotSaveData& b) {
        std::vector<Vector3d> road{b.dock_m, b.cache_point_m};
        road.insert(road.end(), b.via_m.begin(), b.via_m.end());
        road.push_back(b.outcrop_point_m);
        return road;
    }
    // Sends one miner to a rock, now or as soon as it is home and empty.
    [[nodiscard]] std::string send_miner_blocker(const std::string& id, const std::string& rock) const {
        const auto it = bots_.find(id);
        if (it == bots_.end() || it->second.kind != "miner") return "No mining bot built";
        const auto& b = it->second;
        if (auto why = far_rock_blocker(rock); !why.empty()) return why;
        if (!upgrades_.contains(track_rollers_upgrade)) return "It cannot find its way there yet. Track rollers from the fabricator take it to any rock this side of the rift";
        if (on_team(b)) return "It works for the mining team: say there how much of this rock to keep";
        if (wheel_ && wheel_->id == id) return "Let go of its controls first";
        if (b.next_rock == rock || (b.next_rock.empty() && b.outcrop_id == rock && b.working)) return "It is on that job already";
        if (deposits_.at(rock).deposit.remaining_kg <= 1e-9) return "This rock is worked out for today; more comes loose at daybreak";
        return {};
    }
    bool send_miner(const std::string& id, const std::string& rock) {
        if (!send_miner_blocker(id, rock).empty()) return false;
        auto& b = bots_.at(id);
        if (rock != b.outcrop_id && far_way(b, rock, floor_ways(b)).empty()) return false;
        b.next_rock = rock == b.outcrop_id ? std::string{} : rock;
        b.orders.resting = false;
        set_bot_working(id, true);
        if (!b.next_rock.empty() && b.state == "to_outcrop" && b.cargo_kg <= 1e-9) b.state = "to_dock";
        b.status = b.state == "docked" ? "Getting ready to leave." : "It comes home first, then goes to its new rock.";
        return true;
    }
private:
    // Home and empty: now it learns the way to its next rock. False when there is none after all.
    bool take_next_rock(WorkerBotSaveData& b) {
        const auto rock = std::exchange(b.next_rock, {});
        const auto way = far_rock_blocker(rock).empty() ? far_way(b, rock, floor_ways(b)) : std::vector<Vector3d>{};
        if (way.empty()) { b.working = false; b.status = "Parked: something stands in the only way to its new rock."; return false; }
        b.outcrop_id = rock;
        b.outcrop_point_m = way.back();
        b.via_m.assign(way.begin(), way.end() - 1);
        b.route_s_m = 0.0;
        team_learn(team_, rock, way);
        return true;
    }
    // The probe may have parked on a far route since. Then the bot looks for another before it sets out.
    bool way_past_probe(WorkerBotSaveData& b) const {
        if (b.kind != "miner" || b.via_m.empty() || !upgrades_.contains(track_rollers_upgrade)) return true;
        auto from = b.cache_point_m;
        bool clear = true;
        for (const auto& p : bot_way(b)) { clear = clear && segment_gap_m(from, p, position()) > 1.81; from = p; }
        if (clear) return true;
        if (runtime_.tick() % (10 * SimulationClock::TicksPerSecond) >= kFixedStepTicks) return false;
        const auto way = far_way(b, b.outcrop_id, floor_ways(b));
        if (way.empty()) { b.status = "Waiting: the probe is parked in its way."; return false; }
        b.outcrop_point_m = way.back();
        b.via_m.assign(way.begin(), way.end() - 1);
        b.route_s_m = 0.0;
        return true;
    }
    // The shortest way to this rock that ends at a free stop, is clear, and is within its battery.
    [[nodiscard]] std::vector<Vector3d> team_way(const WorkerBotSaveData& b, const std::string& rock) const {
        const auto known = team_.routes.find(rock);
        if (known == team_.routes.end()) return {};
        std::vector<Vector3d> best;
        double best_m = std::numeric_limits<double>::infinity();
        for (const auto& r : known->second) {
            bool good = true;
            for (const auto& [id, o] : bots_)
                if (id != b.body_id && o.working && o.kind == "miner" && worker_leg_m(o.outcrop_point_m, r.way.back()) < 2.0 * kBotRadiusM + 0.01) good = false;
            std::vector<Vector3d> way;
            Vector3d from = b.cache_point_m;
            double haul = 0.0;
            for (const auto& p : r.way) {
                const auto leg = good ? team_leg(b, from, p) : std::vector<Vector3d>{};
                if (leg.empty()) { good = false; break; }
                for (const auto& q : leg) { haul += worker_leg_m(from, q); from = q; way.push_back(q); }
            }
            if (!good || haul >= best_m || way.size() > team_route_points_max) continue;
            auto trial = b;
            trial.via_m.assign(way.begin(), way.end() - 1);
            trial.outcrop_point_m = way.back();
            if (bot_leave_j(trial) <= kBotBatteryJ) { best = way; best_m = haul; }
        }
        return best;
    }
    // The laboratory's own wish: one load of a rock it has a test left for and none in store. One
    // member goes, before its next load for the player's list, and the list stays as it is.
    [[nodiscard]] std::string lab_errand(const WorkerBotSaveData& b) const {
        if (!lab_.working || !lab_.fetch) return {};
        for (const auto& [rock, ways] : team_.routes) {
            const auto d = deposits_.find(rock);
            if (d == deposits_.end() || d->second.deposit.remaining_kg <= 1e-9 || !lab_wants_fetched(rock)) continue;
            const bool taken = std::any_of(team_.members.begin(), team_.members.end(), [&](const auto& id) {
                const auto& o = bots_.at(id);   // on its way there or back, not just parked with that rock in mind
                return id != b.body_id && o.working && o.outcrop_id == rock && (o.state != "docked" || o.cargo_kg > 1e-9); });
            if (!taken && !team_way(b, rock).empty()) return rock;
        }
        return {};
    }
    // Parked and empty: take the rock the team is furthest short of. False when there is nothing to do.
    bool team_assign(WorkerBotSaveData& b) {
        // A rock found since, or a way that something stood in: look again once a minute.
        if (runtime_.tick() % (60 * SimulationClock::TicksPerSecond) < kFixedStepTicks) team_find_ways();
        std::vector<TeamRock> rocks;
        bool short_of = false, in_hand = false;
        for (const auto& [rock, kg] : team_.want) {
            const auto d = deposits_.find(rock);
            TeamRock r{rock, kg, team_stock_kg(rock), d == deposits_.end() ? 0.0 : d->second.deposit.remaining_kg, 0};
            for (const auto& id : team_.members) if (id != b.body_id && bots_.at(id).working && bots_.at(id).outcrop_id == rock) ++r.mates;
            const bool lacks_load = team_wants(r, bot_cargo_kg(b));   // before "filling" is known
            if (lacks_load) team_.full.erase(rock);
            else if (r.stock_kg >= kg - 1e-6) team_.full.insert(rock);
            r.filling = !team_.full.contains(rock);
            short_of = short_of || (r.filling && r.stock_kg < kg - 1e-6);
            if (!team_wants(r, bot_cargo_kg(b))) continue;
            if (!team_way(b, rock).empty()) rocks.push_back(std::move(r));
            else in_hand = in_hand || r.mates > 0;
        }
        const auto errand = lab_errand(b);
        const auto rock = errand.empty() ? team_next_rock(rocks) : errand;
        if (rock.empty()) {
            b.status = in_hand ? "Its teammate has the only place left to dig." : short_of ? "Nothing for it to do: no rock on the team's list is left within its reach." : "The team's stores are full. It goes out again when some is used.";
            return false;
        }
        if (rock != b.outcrop_id) {
            const auto way = team_way(b, rock);
            b.outcrop_id = rock;
            b.outcrop_point_m = way.back();
            b.via_m.assign(way.begin(), way.end() - 1);
            b.route_s_m = 0.0;
        }
        return true;
    }
    // Two workers nose to nose would wait for each other for ever. The one later in the alphabet
    // backs up the way it came until the other is past.
    [[nodiscard]] static bool bot_on_the_move(const WorkerBotSaveData& b) { return b.state == "to_dock" || b.state == "to_cache" || b.state == "to_outcrop"; }
    // How near the other one's next step comes to me.
    [[nodiscard]] double bot_next_gap(const std::string& other, const Vector3d& me) const {
        const auto& o = bots_.at(other);
        const auto ch = bot_chain(o);
        const double s = o.via_m.empty() ? bot_chain_s(ch, find_body(other)->center_m) : o.route_s_m;
        const double to = o.state == "to_dock" ? 0.0 : o.state == "to_cache" ? ch.cache_s : ch.length();
        const double step = bot_speed_mps() * static_cast<double>(kFixedStepTicks) / SimulationClock::TicksPerSecond;
        return worker_leg_m(bot_chain_point(ch, s + std::clamp(to - s, -step, step)), me);
    }
    // It is blocked: is this a standoff, and is it the one to give way?
    void bot_yield(const std::string& id, WorkerBotSaveData& b) const {
        const auto me = find_body(id)->center_m;
        for (const auto& [oid, o] : bots_)
            if (oid < id && bot_on_the_move(o) && bot_next_gap(oid, me) < 2.0 * kBotRadiusM + 0.01) { b.giving_way_to = oid; return; }
    }
    // Giving way: back up while the other needs the room. True while it does.
    bool bot_gives_way(const std::string& id, WorkerBotSaveData& b, const BotChain& ch, double s, bool outward) {
        const auto o = bots_.find(b.giving_way_to);
        const auto me = find_body(id)->center_m;
        if (o == bots_.end() || !bot_on_the_move(o->second) || bot_next_gap(b.giving_way_to, me) >= 2.0 * kBotRadiusM + 0.06) { b.giving_way_to.clear(); return false; }
        const double dt = static_cast<double>(kFixedStepTicks) / SimulationClock::TicksPerSecond;
        const double s1 = std::clamp(s + (outward ? -1.0 : 1.0) * bot_speed_mps() * dt, 0.0, ch.length());
        const auto next = bot_chain_point(ch, s1);
        b.status = "Giving way to " + b.giving_way_to + ".";
        if (b.battery_j < kBotDriveW * dt || !bot_point_blocker(id, next).empty()) return true;
        b.battery_j -= kBotDriveW * dt;
        if (!b.via_m.empty()) b.route_s_m = s1;
        runtime_.update_static_sphere_body_position(id, next);
        return true;
    }
    void advance_worker_bots() {
        const double dt = static_cast<double>(kFixedStepTicks) / SimulationClock::TicksPerSecond;
        for (auto& [id, b] : bots_) {
            const auto body = find_body(id);
            if (!body) continue;
            if (b.state == "retracing") {
                if (wheel_ && wheel_->id == id) drive_worker(b.trail, b.battery_j, b.dock_m, bot_chain_s(bot_chain(b), b.trail.front()));
                else retrace_worker(id, b.trail, b.battery_j, b.state, b.status);
                continue;
            }
            if (b.state == "drilling" || b.state == "unloading" || b.state == "surveying") {
                b.job_ticks_left -= kFixedStepTicks;
                if (b.job_ticks_left > 0) continue;
                b.job_ticks_left = 0;
                char text[200];
                if (b.state == "surveying") {
                    finish_survey(b);
                    continue;
                }
                if (b.state == "drilling") {
                    auto d = deposits_.find(b.outcrop_id);
                    const double kg = d == deposits_.end() ? 0.0 :
                        std::min({kDrillPassKg, d->second.deposit.remaining_kg, bot_cargo_kg(b) - b.cargo_kg});
                    if (kg > 1e-9) {
                        d->second.deposit.remaining_kg = std::max(0.0, d->second.deposit.remaining_kg - kg);
                        d->second.extracted_kg += kg;
                        b.cargo_kg += kg;
                    }
                    std::snprintf(text, sizeof text, "Drill pass done: carrying %.2f kg.", b.cargo_kg);
                    b.status = text;
                    bot_decide(b, "outcrop");
                } else {
                    auto c = caches_.find(b.cache_id);
                    double stored = 0.0;
                    if (c != caches_.end()) for (const auto& [k, kg] : c->second.stored) stored += kg;
                    const double kg = c == caches_.end() ? 0.0 : std::min(b.cargo_kg, cache_capacity_kg() - stored);
                    if (kg > 1e-9) {
                        c->second.stored[bulk_key(b.outcrop_id)] += kg;
                        b.cargo_kg = std::max(0.0, b.cargo_kg - kg);
                        if (b.cargo_kg < 1e-9) b.cargo_kg = 0.0;
                    }
                    std::snprintf(text, sizeof text, "Unloaded %.2f kg into the cache.", kg);
                    b.status = text;
                    bot_decide(b, "cache");
                }
                continue;
            }
            if (b.state == "docked") {
                if (!b.working) continue;
                if (b.cargo_kg > 1e-9 && b.battery_j >= kBotTripReserveJ) { b.state = "to_cache"; b.status = "Taking its load to the cache."; continue; }
                if (b.kind == "surveyor" && site_found(b)) { b.working = false; b.status = "Survey done: no other survey site in range."; continue; }
                if (!b.next_rock.empty() && b.cargo_kg <= 1e-9 && !take_next_rock(b)) continue;
                if (on_team(b)) {
                    if (b.cargo_kg <= 1e-9 && !team_assign(b)) continue;
                } else if (b.kind == "miner" && b.cargo_kg <= 1e-9 && worker_order_rest(b.orders, bot_stock_kg(b), bot_cargo_kg(b))) {
                    if (b.orders.stop_when_met) b.working = false;
                    say_order_met(b);
                    continue;
                }
                if (b.battery_j >= (b.kind == "surveyor" ? kScoutLeaveJ : bot_leave_j(b))) {
                    if (!way_past_probe(b)) continue;
                    b.state = "to_outcrop";
                    b.status = b.kind == "surveyor" ? "Driving to the survey site." : "Driving to the outcrop.";
                    continue;
                }
                const double probe_j = runtime_.snapshot().stored_energy_j;
                const double give = std::min({bot_charge_w() * dt, kBotBatteryJ - b.battery_j, probe_j - b.orders.probe_reserve_j});
                if (give > 0.0) {
                    runtime_.consume_stored_energy_j(give);
                    b.battery_j += give;
                    b.status = "Charging from the probe at the dock.";
                } else if (b.orders.probe_reserve_j > kBotProbeReserveJ) {
                    char text[96];
                    std::snprintf(text, sizeof text, "Waiting: its orders leave the probe %.0f kJ.", b.orders.probe_reserve_j / 1000.0);
                    b.status = text;
                } else {
                    b.status = "Waiting: the probe battery must stay above 20 kJ.";
                }
                continue;
            }
            // Moving along the route.
            const auto ch = bot_chain(b);
            const double target = b.state == "to_dock" ? 0.0 : b.state == "to_cache" ? ch.cache_s : ch.length();
            // A route the player showed it can cross itself, so there it remembers how far along it stands.
            const double s0 = b.via_m.empty() ? bot_chain_s(ch, body->center_m) : b.route_s_m;
            if (std::abs(target - s0) <= 1e-6) {
                runtime_.update_static_sphere_body_position(id, bot_chain_point(ch, target));
                if (!b.via_m.empty()) b.route_s_m = target;
                bot_decide(b, b.state == "to_dock" ? "dock" : b.state == "to_cache" ? "cache" : "outcrop");
                continue;
            }
            if (!b.giving_way_to.empty() && bot_gives_way(id, b, ch, s0, target > s0)) continue;
            const double drive_j = kBotDriveW * dt;
            if (b.battery_j < drive_j) { b.status = "Battery empty; stopped on the route."; continue; }
            const double step = std::min(bot_speed_mps() * dt, std::abs(target - s0));
            const double s1 = s0 + (target > s0 ? step : -step);
            const auto next = bot_chain_point(ch, s1);
            if (auto r = bot_point_blocker(id, next); !r.empty()) {
                b.status = "Waiting: " + r + ".";
                bot_yield(id, b);
                continue;
            }
            b.battery_j -= drive_j;
            if (!b.via_m.empty()) b.route_s_m = s1;
            runtime_.update_static_sphere_body_position(id, next);
        }
    }

    // One step of a worker with the player at the wheel. It lays crumbs, stops at anything solid,
    // and always keeps enough in its battery to follow them home. home_s_m is the rest of the way, along its route.
    void drive_worker(WorkerTrail& trail, double& battery_j, const Vector3d& dock, double home_s_m) {
        auto& w = *wheel_;
        const double dt = static_cast<double>(kFixedStepTicks) / SimulationClock::TicksPerSecond;
        const bool tender = w.id == kFurnaceTenderId;
        w.heading_deg = std::remainder(w.heading_deg + w.turn * worker_drive_turn_dps * dt, 360.0);
        w.speed_mps = 0.0;
        if (w.forward == 0) { if (w.turn != 0) w.note.clear(); return; }
        const auto at = find_body(w.id)->center_m;
        const double step = worker_drive_mps * dt * (w.forward > 0 ? 1.0 : -0.5), rad = w.heading_deg * std::numbers::pi / 180.0;
        const Vector3d next{at.x + step * std::cos(rad), at.y + step * std::sin(rad), dock.z};
        const double per_m = tender ? furnace_tender_drive_w / furnace_tender_speed_mps : bot_drive_j_per_m();
        const bool outward = worker_leg_m(next, trail.back()) > worker_leg_m(at, trail.back());
        if (outward && battery_j - std::abs(step) * per_m < 1.1 * per_m * (worker_trail_m(trail, next) + home_s_m) + 20.0) {
            w.note = "Its battery is only enough to get home. Let go and it drives back by itself.";
            return;
        }
        if (outward && trail.size() >= worker_trail_max) { w.note = "It cannot remember a longer way than this."; return; }
        if (!worker_floor(next.x, next.y)) {
            w.note = next.y > 40.0 && next.x > -16.0 && next.x < 28.0 ? "The rift: far too wide for it." : "The ground is too rough for it that way.";
            return;
        }
        if (const auto why = worker_step_blocker(w.id, at, next); !why.empty()) { w.note = why; return; }
        battery_j -= std::abs(step) * per_m;
        w.speed_mps = step / dt;
        w.note.clear();
        runtime_.update_static_sphere_body_position(w.id, next);
        worker_trail_step(trail, next);
    }
    // What stops one step. Whatever it already touches, it may always back away from.
    [[nodiscard]] std::string worker_step_blocker(const std::string& self, const Vector3d& at, const Vector3d& next) const {
        const auto hits = [&](const Vector3d& o, double r) {
            const auto a = contact_subtract(at, o), b = contact_subtract(next, o);
            const double now = std::sqrt(contact_dot(a, a)), then = std::sqrt(contact_dot(b, b));
            return then < r && then < now;
        };
        if (hits(runtime_.snapshot().position_m, 1.8)) return "Too close to the probe.";
        for (const auto& o : runtime_.static_bodies()) {
            if (o.body_id == self || !hits(o.center_m, o.radius_m + kBotRadiusM + 0.01)) continue;
            return deposits_.contains(o.body_id) ? "It is up against the rock." : "Something is in the way.";
        }
        return {};
    }
    // Nobody at the wheel: back along the crumbs to its route, then on as before.
    void retrace_worker(const std::string& id, WorkerTrail& trail, double& battery_j, std::string& state, std::string& status) {
        const double dt = static_cast<double>(kFixedStepTicks) / SimulationClock::TicksPerSecond;
        const double per_m = id == kFurnaceTenderId ? furnace_tender_drive_w / furnace_tender_speed_mps : bot_drive_j_per_m();
        const auto at = find_body(id)->center_m;
        const double cost = worker_drive_mps * dt * per_m;
        if (battery_j < cost) { status = "Battery empty; stopped on the way back."; return; }
        auto left = trail;
        const auto next = worker_trail_back(left, at, worker_drive_mps * dt);
        if (const auto why = worker_step_blocker(id, at, next); !why.empty()) { status = "Waiting on the way back: something is in its way."; return; }
        battery_j -= cost;
        runtime_.update_static_sphere_body_position(id, next);
        trail = std::move(left);
        status = "On its way back.";
        if (trail.empty()) state = "to_dock";
    }

    void finish_survey(WorkerBotSaveData& b) {
        char text[200];
        registering_outcrop_ = true;
        const bool ok = add_deposit(b.outcrop_id, b.site_m.x, b.site_m.y, b.site_m.z, b.site_radius_m, "outcrop:" + b.outcrop_id,
                                    "Surveyed outcrop", kSurveySiteKg, kOutcropChipKg);
        registering_outcrop_ = false;
        if (!ok) {
            b.working = false;
            b.state = "to_dock";
            b.status = "Survey found nothing it could register: the site is obstructed.";
            return;
        }
        auto& d = deposits_.at(b.outcrop_id);
        d.surveyed = true;
        const double kg = std::min(kSurveyCoreKgNative, d.deposit.remaining_kg);
        d.deposit.remaining_kg -= kg;
        d.extracted_kg += kg;
        b.cargo_kg += kg;
        std::snprintf(text, sizeof text, "Found a new outcrop (%s, about %.0f kg); bringing a %.2f kg core to the cache.",
                      b.outcrop_id.c_str(), kSurveySiteKg, kg);
        b.status = text;
        b.state = "to_cache";
    }

    // One test on one sample, by the player's own steps. Nothing is spent when it is refused.
    [[nodiscard]] std::string run_lab_test(const std::string& lot, const std::string& id) {
        const auto& port = rig_.arm(ManipulatorArmId::Port);
        const auto& starboard = rig_.arm(ManipulatorArmId::Starboard);
        if (!port.is_deployed || port.is_deploying || port.is_stowing) return "Unfold the port arm";
        const bool look = id == "inspect", had_tool = port.tool_attached;
        const bool starboard_free = starboard.is_deployed && !starboard.is_deploying && !starboard.is_stowing && !starboard.tool_attached;
        if (look && had_tool && !starboard_free && !detach_tool(0)) return "The arm tool does not come off";
        if (!look && !had_tool && !attach_tool(0)) return "The arm tool does not go on";
        std::string why;
        if (look ? !stage_campaign_optics(lot) : !seat_campaign_crusher(lot)) why = specimen_load_blocker(lot);
        else {
            if (id == "crush") {
                const auto& r = specimen_receipts_.at(lot);
                set_campaign_crusher_load(r.crush_trials.empty() ? 1 : 2);
                const auto done = run_research_question(lot, r.crush_trials.empty() ? "crush" : "higher_load");
                if (!done.accepted) why = done.refusal;
            } else {
                const auto done = run_research_question(lot, id);
                if (!done.accepted) why = done.refusal;
            }
            campaign_optical_lot_.clear();
            release_campaign_crusher();
            if (why.empty()) return {};
        }
        if (look && had_tool && !port.tool_attached) attach_tool(0);
        if (why.starts_with("Question not ready: ")) why.erase(0, 20);
        return why.empty() ? "The sample could not be loaded" : why;
    }
    void advance_laboratory() {
        if (!lab_.working || !upgrades_.contains(sample_changer_upgrade) || runtime_.tick() % SimulationClock::TicksPerSecond >= kFixedStepTicks) return;
        if (runtime_.tick() < lab_.last_tick + lab_change_ticks) return;
        if (in_flight()) { lab_status_ = "Resting while you fly."; return; }
        if (!lab_clear_ || !campaign_crusher_lot_.empty() || !campaign_optical_lot_.empty() || phase_cycle_ || tray_job_ || bulk_degas_ || strip_ ||
            outcrop_cut_ || holding_specimen() || !released_specimen_.empty() || !acquisition_target_.empty()) {
            lab_status_ = "Waiting: the arm or the fixture is in use.";
            return;
        }
        if (stored_energy_j() < lab_reserve * energy_capacity_j() + 1000.0) { lab_status_ = "Waiting for the battery: it leaves 30% alone."; return; }
        std::string waiting;
        // True when the report is filed. Otherwise the next sample may be ready when this one is not.
        // Every other test needs a sample that has been looked at, so that comes first, ticked or not.
        const auto test = [&](const std::string& lot, std::string id, const char* whose) {
            const auto it = specimen_receipts_.find(lot);
            if (it == specimen_receipts_.end() || lab_.keeps(lot) || !lab_due(it->second, id)) return false;
            if (!it->second.optical_inspection_tick) id = "inspect";
            const std::string name = lot;
            const auto why = run_lab_test(name, id);
            if (!why.empty()) {
                if (waiting.empty()) waiting = why;
                return false;
            }
            runtime_.consume_stored_energy_j(lab_change_j);
            lab_.last_tick = runtime_.tick();
            ++lab_.reports;
            lab_status_ = std::string("Report filed") + whose + ": " + id + " on " + name + ".";
            return true;
        };
        for (const auto& job : lab_.jobs)
            if (test(job.lot, job.test, " for your project")) return;
        std::vector<std::string> lots;
        for (const auto& [lot, r] : specimen_receipts_) lots.push_back(lot);
        for (const auto& id : lab_.tests)
            for (const auto& lot : lots)
                if (test(lot, id, "")) return;
        if (lab_.cut) {
            const auto why = cut_lab_sample();
            if (why.empty()) return;
            if (waiting.empty() && why != "nothing") waiting = why;
        }
        lab_status_ = waiting.empty() ? "Every sample is done. New ones are tested as they come in." : "Waiting: " + waiting + ".";
    }
    // The station's saw takes one test portion from the cache, at the price the player pays for
    // one, and the changer puts it with the other samples. Empty when it did.
    [[nodiscard]] std::string cut_lab_sample() {
        std::string rock, wanted;
        for (const auto& id : lab_rocks()) {
            const bool there = cache_rock_kg(id) + 1e-9 >= lab_cut_min_kg;
            if ((there ? !rock.empty() : !wanted.empty()) || !lab_rock(id).needs_sample) continue;
            (there ? rock : wanted) = id;
        }
        if (rock.empty()) return wanted.empty() ? "nothing" : "no " + wanted + " rock in the cache to cut a sample from";
        if (stations_.empty()) return "there is no research station to cut a sample at";
        const auto station = find_body(stations_.begin()->first);
        const auto& s = runtime_.snapshot();
        if (!station) return "there is no research station to cut a sample at";
        const auto away = contact_subtract(station->center_m, s.position_m);
        if (std::sqrt(contact_dot(away, away)) > lab_station_reach_m) return "come back to the research station, where it cuts samples";
        if (!loose_portion().empty()) return "a test portion still lies on the bench";
        if (!s.computation_operational || s.power_allocated_computation_w < 25 || !s.sensors_operational || s.power_allocated_sensors_w < 50)
            return "CPU and optics power required";
        const int n = portions(rock) + 1;
        const auto id = portion_id(rock, n), lot = portion_lot(rock, n);
        if (n > kMaxPortions || specimen_identity_used(id, lot) || specimen_identity_used("", campaign_fragment_lot(lot))) return "no sample labels are left for " + rock;
        if (s.storage_capacity_kg - s.storage_used_kg < kPortionKg) return "there is no room on board for another sample";
        try {
            auto runtime = runtime_;
            auto receipts = specimen_receipts_;
            auto lab = research_lab_;
            SpecimenProvenance r{lot, id, station->center_m, runtime_.tick(), runtime_.tick(), 0, kPortionKg, kOutcropChipRadiusM};
            r.mechanical_model_version = 1;
            if (!receipts.emplace(lot, r).second) return "the sample could not be labelled";
            lab.register_sample(campaign_profile(r));
            runtime.consume_stored_energy_j(kPortionJ + lab_change_j);
            runtime.add_stored_material_kg(kPortionKg, lot);
            runtime_ = std::move(runtime);
            specimen_receipts_ = std::move(receipts);
            research_lab_ = std::move(lab);
        } catch (const std::exception&) { return "the sample could not be cut"; }
        for (auto& [cid, cache] : caches_) {
            const auto it = cache.stored.find(bulk_key(rock));
            if (it == cache.stored.end()) continue;
            it->second -= kPortionKg;
            if (it->second <= 1e-9) cache.stored.erase(it);
            break;
        }
        lab_.last_tick = runtime_.tick();
        lab_status_ = "Cut a new sample: " + lot + ".";
        return {};
    }

    // One lot at a time. The lot stays in stock until the last joule is in, so stopping
    // half way, or needing it after all, loses only the energy.
    void advance_recycler(double seconds) {
        if (!upgrades_.contains(recycler_upgrade) || (!recycler_.automatic && recycler_.queue.empty() && recycler_.lot.empty())) return;
        if (recycler_.lot.empty() && runtime_.tick() % SimulationClock::TicksPerSecond >= kFixedStepTicks) return;
        if (departure_) { recycler_status_ = "Left behind on the ground."; return; }
        const auto body = fabricators_.empty() ? std::nullopt : find_body(fabricators_.begin()->first);
        if (!body || caches_.empty()) return;
        const auto away = contact_subtract(position(), body->center_m);
        if (std::sqrt(contact_dot(away, away)) > recycler_reach_m) { recycler_status_ = "Waiting for you to come back: the waste is on board."; return; }
        if (phase_cycle_ || tray_job_ || !campaign_crusher_lot_.empty()) { recycler_status_ = "Waiting for the laboratory to finish."; return; }
        const auto items = recycle_items();
        const auto item = [&](const std::string& lot) { return std::find_if(items.begin(), items.end(), [&](const auto& i) { return i.lot == lot; }); };
        if (!recycler_.lot.empty() && item(recycler_.lot) == items.end()) { recycler_.lot.clear(); recycler_.done_j = 0.0; }
        if (recycler_.lot.empty()) {
            std::erase_if(recycler_.queue, [&](const auto& lot) { return item(lot) == items.end(); });
            if (!recycler_.queue.empty()) recycler_.lot = recycler_.queue.front();
            else if (recycler_.automatic)
                if (const auto w = std::find_if(items.begin(), items.end(), [](const auto& i) { return i.waste; }); w != items.end()) recycler_.lot = w->lot;
            if (recycler_.lot.empty()) { recycler_status_ = "Idle. No waste to take."; return; }
        }
        const auto now = item(recycler_.lot);
        const double kg = now->kg, back = kg * recycler_yield;
        double room = 0.0;
        auto& cache = caches_.begin()->second;
        for (const auto& [key, m] : cache.stored) room += m;
        if (cache_capacity_kg() - room + 1e-9 < back) { recycler_status_ = "The cache is full. Build something, or take rock out."; return; }
        const double need = recycler_need_j(kg), step = std::min(recycler_power_w * seconds, need - recycler_.done_j);
        if (stored_energy_j() - step < recycler_reserve * energy_capacity_j()) { recycler_status_ = "Waiting for the battery: it leaves 30% alone."; return; }
        if (step > 0.0) runtime_.consume_stored_energy_j(step);
        recycler_.done_j += step;
        recycler_status_ = "Crushing: " + now->kind + ".";
        if (recycler_.done_j + 1e-6 < need) return;
        runtime_.consume_stored_material_kg(recycler_.lot, kg);
        cache.stored[reclaimed_rock_key] += back;
        recycler_.taken.push_back({recycler_.lot, kg, runtime_.tick()});
        std::erase(recycler_.queue, recycler_.lot);
        if (campaign_optical_lot_ == recycler_.lot) campaign_optical_lot_.clear();
        recycler_.lot.clear();
        recycler_.done_j = 0.0;
    }

    void finish_station_job(const OutcropCut& c) {
        if (c.kind == OutcropJobKind::FabBuild) {
            if (cache_rock_kg() + 1e-9 < kFabBuildKg || find_body(c.outcrop)) {
                last_outcrop_result_ = "Fabricator building interrupted: cache rock or site no longer available.";
                return;
            }
            try {
                runtime_.add_static_sphere_body({c.outcrop, c.pickup, c.radius, "fabricator:" + c.outcrop, 0.0});
            } catch (const std::exception&) {
                last_outcrop_result_ = "Fabricator building interrupted: the site is obstructed.";
                return;
            }
            debit_cache_rock(kFabBuildKg);
            fabricators_[c.outcrop] = runtime_.tick();
            last_outcrop_result_ = "Fabricator built from 6.0 kg of cache rock.";
            return;
        }
        if (c.kind == OutcropJobKind::Fabricate) {
            const auto bar = c.detail.find('|');
            const auto what = c.detail.substr(0, bar);
            const auto rock = c.detail.substr(bar + 1);
            const auto* r = recipe(what);
            const auto bit = facing_target_bit();
            const std::string upgrade = what == "hard-faced-bit" ? "hard-faced-bit:" + bit : what;
            if (!r || cache_rock_kg(rock) + 1e-9 < r->rock_kg || (what == "hard-faced-bit" && bit.empty()) ||
                upgrades_.contains(upgrade)) {
                last_outcrop_result_ = "Fabrication interrupted: the rock or the part to upgrade is no longer available.";
                return;
            }
            double kg = r->rock_kg;
            for (auto& [cid, cache] : caches_) {
                auto it = cache.stored.find(bulk_key(rock));
                if (it == cache.stored.end()) continue;
                const double take = std::min(kg, it->second);
                it->second -= take;
                kg -= take;
                if (it->second <= 1e-9) cache.stored.erase(it);
                if (kg <= 1e-12) break;
            }
            upgrades_.insert(upgrade);
            // "crash-outcrop-b" reads as "outcrop B" in the result line.
            std::string label = rock;
            if (label.starts_with("crash-crag-") && label.size() == 12)
                label = std::string("crag ") + static_cast<char>(std::toupper(static_cast<unsigned char>(label.back())));
            else if (label.starts_with("crash-outcrop-") && label.size() == 15)
                label = std::string("outcrop ") + static_cast<char>(std::toupper(static_cast<unsigned char>(label.back())));
            char text[240];
            if (what == "hard-faced-bit")
                std::snprintf(text, sizeof text, "Drill bit %s hard-faced with %.1f kg of %s rock: a drill pass now takes %.0f J and %.0f s.",
                              bit.c_str(), r->rock_kg, label.c_str(), kHardFacedPassJ,
                              static_cast<double>(kHardFacedPassTicks) / SimulationClock::TicksPerSecond);
            else if (what == "wide-tray")
                std::snprintf(text, sizeof text, "Cargo trays widened with %.1f kg of %s rock plates: each mining bot now carries %.1f kg (three drill passes) per trip.",
                              r->rock_kg, label.c_str(), kWorkerBotWideTrayKg);
            else if (what == track_rollers_upgrade)
                std::snprintf(text, sizeof text, "Track rollers fitted, cut from %.1f kg of %s rock: your bots drive three times as fast and far, and find their own way to any rock on this side of the rift.",
                              r->rock_kg, label.c_str());
            else if (what == "scan-mirror" || what == "fine-scan")
                std::snprintf(text, sizeof text, "%s mounted, made with %.1f kg of %s rock: standing still, the eye now resolves %.0f pixels across.",
                              what == "scan-mirror" ? "Scan mirror" : "Fine stage", r->rock_kg, label.c_str(), eye_feed_px(false));
            else if (what == "strong-press")
                std::snprintf(text, sizeof text, "Strong press fitted, with anvils and a lever made from %.1f kg of %s rock: the fixture now also presses with %.0f N.",
                              r->rock_kg, label.c_str(), campaign_crusher_force_n(3));
            else if (what == "reaction-cell")
                std::snprintf(text, sizeof text, "Reaction cell fitted, lined with %.1f kg of %s rock: a hot spot can now be watched in vacuum and in rock gas.",
                              r->rock_kg, label.c_str());
            else if (what == sample_changer_upgrade)
                std::snprintf(text, sizeof text, "Sample changer built from %.1f kg of %s rock: give the laboratory its program on the Workers screen.",
                              r->rock_kg, label.c_str());
            else if (what == recycler_upgrade)
                std::snprintf(text, sizeof text, "Recycler built, with jaws of %.1f kg of %s rock: it turns waste back into building rock, at %.0f W.",
                              r->rock_kg, label.c_str(), recycler_power_w);
            else if (what == "insulated-lead")
                std::snprintf(text, sizeof text, "Charging lead insulated with %.1f kg of %s rock: bots now charge at %.0f W.",
                              r->rock_kg, label.c_str(), kInsulatedChargeW);
            else if (what == "starboard-arm")
                std::snprintf(text, sizeof text, "Starboard arm repaired with %.1f kg of %s rock bearings: it braces the wreck, so arm jobs take a third less time.",
                              r->rock_kg, label.c_str());
            else
                std::snprintf(text, sizeof text, "Cache wall raised with %.1f kg of %s rock blocks: the cache now holds %.0f kg.",
                              r->rock_kg, label.c_str(), cache_capacity_kg());
            last_outcrop_result_ = text;
            return;
        }
        if (c.kind == OutcropJobKind::BotBuild && pending_bot_ && pending_bot_->kind == "surveyor") {
            if (caches_.empty() || cache_rock_kg() + 1e-9 < kScoutBuildKg || deposits_.contains(pending_bot_->outcrop_id) ||
                !bot_point_blocker(c.detail, pending_bot_->dock_m).empty()) {
                last_outcrop_result_ = "Survey bot assembly interrupted: cache rock or the dock is no longer available.";
                pending_bot_.reset();
                return;
            }
            auto b = *pending_bot_;
            pending_bot_.reset();
            try {
                runtime_.add_static_sphere_body({b.body_id, b.dock_m, kBotRadiusM, "bot:" + b.body_id, 0.0});
            } catch (const std::exception&) {
                last_outcrop_result_ = "Survey bot assembly interrupted: the dock is obstructed.";
                return;
            }
            debit_cache_rock(kScoutBuildKg);
            b.built_tick = runtime_.tick();
            b.cache_id = caches_.begin()->first;
            b.state = "docked";
            b.status = "Assembled. Battery empty; it charges at the dock when sent.";
            bots_[b.body_id] = b;
            last_outcrop_result_ = "Survey bot assembled from 3.0 kg of cache rock.";
            return;
        }
        if (c.kind == OutcropJobKind::BotBuild) {
            const std::string outcrop = pending_bot_ ? miner_outcrop_at(pending_bot_->outcrop_point_m) : std::string{};
            if (!pending_bot_ || outcrop.empty() || caches_.empty() || cache_rock_kg() + 1e-9 < kBotBuildKg ||
                !bot_point_blocker(c.detail, pending_bot_->dock_m).empty()) {
                last_outcrop_result_ = "Bot assembly interrupted: cache rock, outcrop or dock is no longer available.";
                pending_bot_.reset();
                return;
            }
            auto b = *pending_bot_;
            pending_bot_.reset();
            try {
                runtime_.add_static_sphere_body({b.body_id, b.dock_m, kBotRadiusM, "bot:" + b.body_id, 0.0});
            } catch (const std::exception&) {
                last_outcrop_result_ = "Bot assembly interrupted: the dock is obstructed.";
                return;
            }
            // The build already pays for the whole machine. Reserve 100 g of that
            // feedstock for its independent cutting head; never debit the probe bit.
            debit_cache_rock(kBotBuildKg);
            b.kind = "miner";
            b.built_tick = runtime_.tick();
            b.drill_bit_lot = worker_integral_bit_id(b.body_id);
            b.drill_bit_kg = kWorkerIntegralBitKg;
            b.outcrop_id = outcrop;
            b.cache_id = caches_.begin()->first;
            b.state = "docked";
            b.status = "Assembled. Battery empty; it charges at the dock when work starts.";
            bots_[b.body_id] = b;
            last_outcrop_result_ = "Mining bot assembled from 4.0 kg of cache rock, including its own drill bit. Probe tooling unchanged.";
            return;
        }
        if (c.kind == OutcropJobKind::StationBuild) {
            if (cache_rock_kg() + 1e-9 < kStationBuildKg || find_body(c.outcrop)) {
                last_outcrop_result_ = "Station building interrupted: cache rock or site no longer available.";
                return;
            }
            try {
                runtime_.add_static_sphere_body({c.outcrop, c.pickup, c.radius, "station:" + c.outcrop, 0.0});
            } catch (const std::exception&) {
                last_outcrop_result_ = "Station building interrupted: the site is obstructed.";
                return;
            }
            debit_cache_rock(kStationBuildKg);
            stations_[c.outcrop] = runtime_.tick();
            last_outcrop_result_ = "Research station built from 8.0 kg of cache rock.";
            return;
        }
        const auto key = c.detail.empty() ? cache_rock_key() : c.detail;
        if (!stations_.contains(c.outcrop) || key.empty() || cache_rock_kg(key.substr(5)) + 1e-9 < c.portion_kg) {
            last_outcrop_result_ = "Portion preparation interrupted: no rock in the cache.";
            return;
        }
        const auto outcrop = key.substr(5);
        const int n = portions(outcrop) + 1;
        const auto id = portion_id(outcrop, n);
        const auto lot = portion_lot(outcrop, n);
        if (n > kMaxPortions || find_body(id) || specimen_identity_used(id, lot)) {
            last_outcrop_result_ = "Portion preparation interrupted: sample identity already used.";
            return;
        }
        try {
            runtime_.add_static_sphere_body({id, c.pickup, kOutcropChipRadiusM, lot, c.portion_kg});
        } catch (const std::exception&) {
            last_outcrop_result_ = "Portion preparation interrupted: the portion could not rest on the bench.";
            return;
        }
        // Debit exactly this outcrop's cache rock.
        for (auto& [cid, cache] : caches_) {
            auto it = cache.stored.find(key);
            if (it == cache.stored.end()) continue;
            it->second -= c.portion_kg;
            if (it->second <= 1e-9) cache.stored.erase(it);
            break;
        }
        last_outcrop_result_ = "Test portion " + std::to_string(n) + " ready: " + (c.portion_kg > kPortionKg ? "0.300" : "0.100") + " kg of " + outcrop + " rock is on the station bench.";
    }

    void finish_cache_job(const OutcropCut& c) {
        char mass[32];
        if (c.kind == OutcropJobKind::Build) {
            if (probe_bulk_kg() + 1e-9 < kCacheBuildKg || find_body(c.outcrop)) {
                last_outcrop_result_ = "Cache building interrupted: rock or site no longer available.";
                return;
            }
            try {
                runtime_.add_static_sphere_body({c.outcrop, c.pickup, c.radius, "cache:" + c.outcrop, 0.0});
            } catch (const std::exception&) {
                last_outcrop_result_ = "Cache building interrupted: the site is obstructed.";
                return;
            }
            double need = kCacheBuildKg;
            while (need > 1e-12) {
                const auto key = probe_bulk_key();
                const double take = std::min(need, inventory_kg(key));
                runtime_.consume_stored_material_kg(key, take);
                need -= take;
            }
            caches_[c.outcrop] = OpeningCache{runtime_.tick(), {}};
            last_outcrop_result_ = "Storage cache built from 5.0 kg of drilled rock.";
            return;
        }
        auto it = caches_.find(c.outcrop);
        if (it == caches_.end()) { last_outcrop_result_ = "Transfer interrupted: cache missing."; return; }
        auto& stored = it->second.stored;
        if (c.kind == OutcropJobKind::Store) {
            const auto key = probe_bulk_key();
            if (!key.empty()) make_cache_room(stored, key, std::min(kCacheTransferKg, inventory_kg(key)));
            double total = 0.0;
            for (const auto& [k, kg] : stored) total += kg;
            const double kg = std::min({kCacheTransferKg, key.empty() ? 0.0 : inventory_kg(key), cache_capacity_kg() - total});
            if (kg <= 1e-9) { last_outcrop_result_ = "Transfer interrupted: nothing to store or cache full."; return; }
            runtime_.consume_stored_material_kg(key, kg);
            stored[key] += kg;
            std::snprintf(mass, sizeof mass, "%.2f", kg);
            last_outcrop_result_ = std::string("Stored ") + mass + " kg of rock in the cache.";
            return;
        }
        if (stored.empty()) { last_outcrop_result_ = "Transfer interrupted: cache empty."; return; }
        const auto best = stored.find(cache_take_key(stored));
        const auto& snap = runtime_.snapshot();
        const double kg = std::min({kCacheTransferKg, best->second, snap.storage_capacity_kg - snap.storage_used_kg});
        if (kg <= 1e-9) { last_outcrop_result_ = "Transfer interrupted: probe storage full."; return; }
        runtime_.add_stored_material_kg(kg, best->first);
        best->second -= kg;
        if (best->second <= 1e-9) stored.erase(best);
        std::snprintf(mass, sizeof mass, "%.2f", kg);
        last_outcrop_result_ = std::string("Took ") + mass + " kg of rock from the cache into probe storage.";
    }

    void advance_outcrop_cut() {
        if (!outcrop_cut_) { hand_.rest(static_cast<double>(kFixedStepTicks) / SimulationClock::TicksPerSecond); return; }
        auto& c = *outcrop_cut_;
        const auto& s = runtime_.snapshot();
        if (c.kind == OutcropJobKind::Survey || c.kind == OutcropJobKind::Reading) {
            if (!survey_powered() || probe_motion_active()) {
                last_outcrop_result_ = std::string(c.kind == OutcropJobKind::Survey ? "Survey interrupted: " : "Reading interrupted: ") +
                    (probe_motion_active() ? "the probe moved" : "CPU or optics power was lost") +
                    ". Spent energy is not refunded and nothing was recorded.";
                outcrop_cut_.reset();
                return;
            }
            c.ticks_left -= kFixedStepTicks;
            if (c.ticks_left > 0) return;
            if (c.kind == OutcropJobKind::Survey) finish_basin_survey(); else finish_rock_reading(c.outcrop);
            outcrop_cut_.reset();
            return;
        }
        if (c.kind == OutcropJobKind::Bit) {
            const auto r = specimen_receipts_.find(c.outcrop);
            const bool powered = s.computation_operational && s.power_allocated_computation_w >= 25 &&
                s.sensors_operational && s.power_allocated_sensors_w >= 50 && !s.is_overheated && !s.is_energy_depleted;
            const bool intact = r != specimen_receipts_.end() && inventory_kg(c.outcrop) == r->second.collected_mass_kg;
            const bool exclusive = !phase_cycle_ && !tray_job_ && campaign_crusher_lot_.empty() && !probe_motion_active();
            if (!powered || !intact || !exclusive) {
                last_outcrop_result_ = std::string("Bit grinding interrupted: ") +
                    (!powered ? "CPU or optics power was lost" : !intact ? "the lot changed" : "fixture work or movement started") +
                    ". Spent energy is not refunded and the lot is unchanged.";
                outcrop_cut_.reset();
                return;
            }
            c.ticks_left -= arm_job_step_ticks();
            if (c.ticks_left > 0) return;
            const double kg = inventory_kg(c.outcrop);
            runtime_.consume_stored_material_kg(c.outcrop, kg);
            runtime_.add_stored_material_kg(kg, drill_bit_key(c.outcrop));
            char mass[32];
            std::snprintf(mass, sizeof mass, "%.3f", kg);
            last_outcrop_result_ = "Drill bit ground from " + c.outcrop + " (" + mass + " kg) and fitted to the processing tool.";
            outcrop_cut_.reset();
            return;
        }
        const auto& a = rig_.arm(c.arm);
        const bool station_job = c.kind == OutcropJobKind::StationBuild || c.kind == OutcropJobKind::Portion ||
            c.kind == OutcropJobKind::BotBuild || c.kind == OutcropJobKind::FabBuild || c.kind == OutcropJobKind::Fabricate;
        const bool cache_job = c.kind == OutcropJobKind::Build || c.kind == OutcropJobKind::Store || c.kind == OutcropJobKind::Take ||
            station_job;
        const bool furnace_job = c.kind == OutcropJobKind::FurnaceBuild || c.kind == OutcropJobKind::FurnaceService ||
            c.kind == OutcropJobKind::TenderBuild;
        const bool metal_job = c.kind == OutcropJobKind::Salvage || c.kind == OutcropJobKind::MetalService || c.kind == OutcropJobKind::CastPart;
        const auto gap = c.kind == OutcropJobKind::Build || c.kind == OutcropJobKind::StationBuild || c.kind == OutcropJobKind::FabBuild ||
                c.kind == OutcropJobKind::FurnaceBuild ?
            tool_gap_to(c.arm == ManipulatorArmId::Starboard ? 1 : 0, c.pickup, c.radius) :
            outcrop_tool_gap(c.outcrop, c.arm == ManipulatorArmId::Starboard ? 1 : 0);
        const bool steady = a.is_deployed && !a.is_deploying && !a.is_stowing && a.tool_attached &&
            std::abs(a.angles.shoulder_degrees - c.angles.shoulder_degrees) <= 1e-6 &&
            std::abs(a.angles.elbow_degrees - c.angles.elbow_degrees) <= 1e-6 &&
            std::abs(a.angles.wrist_degrees - c.angles.wrist_degrees) <= 1e-6 &&
            gap && *gap <= MiningSystem::kGeneration1ToolWorkingReachM && *gap >= -0.02;
        const bool exclusive = !phase_cycle_ && !tray_job_ && campaign_crusher_lot_.empty() && !probe_motion_active() &&
            !holding_specimen() && released_specimen_.empty() && acquisition_target_.empty();
        const bool powered = s.computation_operational && s.power_allocated_computation_w >= 25 &&
            s.sensors_operational && s.power_allocated_sensors_w >= 50 && !s.is_overheated &&
            !s.is_energy_depleted;
        if (!steady || !powered || !exclusive) {
            last_outcrop_result_ = metal_job ? std::string(c.kind == OutcropJobKind::Salvage ? "Cutting interrupted: " : "Furnace work interrupted: ") +
                    (!steady ? "the tool left its work" : !powered ? "CPU or optics power was lost" : "other arm or fixture work started") +
                    ". Spent energy is not refunded and no metal moved." :
                furnace_job ? std::string(c.kind == OutcropJobKind::FurnaceBuild ? "Furnace building interrupted: " :
                    c.kind == OutcropJobKind::TenderBuild ? "Tender assembly interrupted: " : "Furnace work interrupted: ") +
                    (!steady ? "the tool left the furnace" : !powered ? "CPU or optics power was lost" : "other arm or fixture work started") +
                    ". Spent energy is not refunded and no rock or gas moved." :
                std::string(c.kind == OutcropJobKind::Drill ? "Drilling interrupted: " :
                c.kind == OutcropJobKind::Build ? "Cache building interrupted: " :
                c.kind == OutcropJobKind::StationBuild ? "Station building interrupted: " :
                c.kind == OutcropJobKind::Portion ? "Portion preparation interrupted: " :
                c.kind == OutcropJobKind::BotBuild ? "Bot assembly interrupted: " :
                c.kind == OutcropJobKind::FabBuild ? "Fabricator building interrupted: " :
                c.kind == OutcropJobKind::Fabricate ? "Fabrication interrupted: " :
                cache_job ? "Transfer interrupted: " : "Cut interrupted: ") +
                (!steady ? (c.kind == OutcropJobKind::FabBuild || c.kind == OutcropJobKind::Fabricate ? "the tool left the fabricator" :
                            station_job ? "the tool left the station" : cache_job ? "the tool left the cache" : "the tool left the outcrop face") :
                 !powered ? "CPU or optics power was lost" : "other arm or fixture work started") +
                (c.kind == OutcropJobKind::Drill ? ". Spent energy is not refunded and this pass produced nothing." :
                 c.kind == OutcropJobKind::Build || station_job ? ". Spent energy is not refunded and no rock was used." :
                 cache_job ? ". Spent energy is not refunded and no rock moved." :
                 ". Spent energy is not refunded and no sample was produced.");
            hand_.let_go();
            outcrop_cut_.reset();
            return;
        }
        c.ticks_left -= hand_step_ticks(c);
        if (c.ticks_left > 0) return;
        if (metal_job) {
            finish_metal_job(c);
            if (c.kind == OutcropJobKind::Salvage) tell_hand("salvage", 0.0);
            outcrop_cut_.reset();
            return;
        }
        if (furnace_job) {
            finish_furnace_job(c);
            outcrop_cut_.reset();
            return;
        }
        if (station_job) {
            finish_station_job(c);
            outcrop_cut_.reset();
            return;
        }
        if (cache_job) {
            finish_cache_job(c);
            outcrop_cut_.reset();
            return;
        }
        if (c.kind == OutcropJobKind::Drill) {
            auto dit = deposits_.find(c.outcrop);
            double kg = dit == deposits_.end() ? 0.0 : std::min(kDrillPassKg, dit->second.deposit.remaining_kg);
            // Chips instead of dust: a pass well pressed by hand brings up more of the rock, if there is room.
            if (kg > 1e-9 && hand_.touched)
                kg = std::max(kg, std::min({kg * hand_.yield(), dit->second.deposit.remaining_kg, s.storage_capacity_kg - s.storage_used_kg}));
            if (kg <= 1e-9 || s.storage_used_kg + kg > s.storage_capacity_kg + 1e-9) {
                last_outcrop_result_ = "Drilling interrupted: outcrop exhausted or storage full.";
                outcrop_cut_.reset();
                return;
            }
            runtime_.add_stored_material_kg(kg, bulk_key(c.outcrop));
            dit->second.deposit.remaining_kg = std::max(0.0, dit->second.deposit.remaining_kg - kg);
            dit->second.extracted_kg += kg;
            char mass[32];
            std::snprintf(mass, sizeof mass, "%.2f", kg);
            last_outcrop_result_ = std::string("Drill pass complete: ") + mass + " kg of outcrop rock went into storage.";
            tell_hand("drill", kg);
            outcrop_cut_.reset();
            return;
        }
        auto it = deposits_.find(c.outcrop);
        if (it == deposits_.end() || it->second.deposit.remaining_kg + 1e-9 < kOutcropChipKg) {
            last_outcrop_result_ = "Cut interrupted: outcrop unavailable.";
            outcrop_cut_.reset();
            return;
        }
        const int cut = outcrop_cuts(c.outcrop) + 1;
        const auto chip = outcrop_chip_id(c.outcrop, cut);
        const auto lot = outcrop_chip_lot(c.outcrop, cut);
        if (find_body(chip) || specimen_identity_used(chip, lot)) {
            last_outcrop_result_ = "Cut interrupted: sample identity already used.";
            outcrop_cut_.reset();
            return;
        }
        try {
            runtime_.add_static_sphere_body({chip, c.pickup, kOutcropChipRadiusM, lot, kOutcropChipKg});
        } catch (const std::exception&) {
            last_outcrop_result_ = "Cut interrupted: the sample could not come to rest at the pickup point.";
            outcrop_cut_.reset();
            return;
        }
        it->second.deposit.remaining_kg = std::max(0.0, it->second.deposit.remaining_kg - kOutcropChipKg);
        it->second.extracted_kg += kOutcropChipKg;
        tell_hand("cut", kOutcropChipKg);
        last_outcrop_result_ = "Cut " + std::to_string(cut) + " complete: a 0.100 kg sample is loose at the outcrop.";
        outcrop_cut_.reset();
    }

public:
    // Deploy the port arm, attach its tool and register a surveyed deposit just beyond the tool tip (the same
    // setup the native save/deposit regression test uses).
    bool setup_bootstrap_deposit(double remaining_kg) {
        if (!campaign_crusher_lot_.empty()) return false;
        if (holding_specimen() || !released_specimen_.empty() || !acquisition_target_.empty()) return false;
        if (!std::isfinite(remaining_kg) || remaining_kg < 0.0) return false;
        rig_ = ManipulatorRig(collision_guard());
        rig_.begin_deploy(ManipulatorArmId::Port);
        rig_.advance(ManipulatorRig::kDeployStowDurationS);
        rig_.attach_tool(ManipulatorArmId::Port);
        deposit_remaining_kg_ = remaining_kg;
        has_deposit_ = true;
        return true;
    }

    MineResult mine_once() {
        MineResult out;
        if (!campaign_crusher_lot_.empty()) { out.reason = "crusher occupied"; return out; }
        if (!has_deposit_) {
            out.reason = "no deposit";
            return out;
        }
        MiningAttemptResult r;
        try {
            MiningSystem mining;  // fresh per attempt, like the game's mining bridge
            mining.add_deposit(deposit_at_tool_tip(deposit_remaining_kg_));
            mining.mark_surveyed(kTarget);
            const auto& snap = runtime_.snapshot();
            r = mining.mine_once(kTarget, rig_, ProbeWorldPose{}, snap.storage_used_kg, snap.storage_capacity_kg);
        } catch (const std::exception& e) {
            out.reason = std::string("rejected: ") + e.what();
            return out;
        }
        out.accepted = r.accepted;
        out.remaining_kg = r.remaining_deposit_kg;
        out.reason = r.detail;
        if (r.accepted) {
            runtime_.add_stored_material_kg(r.extracted_kg, r.material_id);
            extracted_kg_ += r.extracted_kg;
            deposit_remaining_kg_ = r.remaining_deposit_kg;
            out.extracted_kg = r.extracted_kg;
            out.material_id = r.material_id;
        }
        return out;
    }

    // Explicit developer bench, not an acquisition action. No production caller
    // can supply hidden properties, free sample mass or arbitrary test forces.
    // Explicit diagnostic fixture: sample starts in the world, not in storage.
    // The intake observation proxy is scoped to this preview, never campaign hardware.
    bool setup_specimen_research_preview(double x, double y, double z) {
        if (specimen_research_preview_ || research_bench_ || runtime_.tick() != 0 || accumulator_ticks_ != 0 ||
            fix_it_enabled_ || has_deposit_ || !deposits_.empty() || !runtime_.static_bodies().empty() ||
            runtime_.snapshot().storage_used_kg != 0.0) return false;
        try {
            PrimitiveMaterialLab lab;
            lab.register_sample({"opaque-preview-lot", "opaque-preview-lot-F", "Opaque solid", 500.0});
            if (!add_specimen("preview-specimen",x,y,z,.06,"opaque-preview-lot",.42)) return false;
            research_lab_ = std::move(lab);
            specimen_research_preview_ = true;
            return true;
        } catch (const std::exception&) { return false; }
    }

    // Diagnostic intake fixture only. Seating reserves the delivered lot in
    // place; the lab remains the sole authority for inventory and energy.
    bool seat_preview_crusher() {
        if (!preview_crusher_can_seat() || preview_crusher_seated_) return false;
        preview_crusher_seated_ = true;
        preview_crusher_load_step_ = 0;
        return true;
    }
    bool set_preview_crusher_load(int step) {
        if (step < 0 || step > 2 || !preview_crusher_seated_ ||
            !preview_crusher_can_seat()) return false;
        preview_crusher_load_step_ = step;
        return true;
    }
    bool release_preview_crusher() {
        if (!specimen_research_preview_ || !preview_crusher_seated_) return false;
        preview_crusher_seated_ = false;
        preview_crusher_load_step_ = 0;
        return true;
    }
    [[nodiscard]] double preview_crusher_travel_m() const {
        if (!preview_crusher_seated()) return 0.0;
        return preview_crusher_load_step_ == 1 ? .01 :
            preview_crusher_load_step_ == 2 ? .03 : 0.0;
    }
    [[nodiscard]] double preview_crusher_force_n() const {
        // Authored diagnostic calibration, not a production actuator rating.
        return 25000.0 * preview_crusher_travel_m();
    }
    [[nodiscard]] bool preview_crusher_seated() const {
        return preview_crusher_seated_ && preview_crusher_can_seat();
    }

    bool setup_research_bench() {
        if (holding_specimen() || !released_specimen_.empty() || !acquisition_target_.empty()) return false;
        if (specimen_research_preview_ || research_bench_ || runtime_.tick() != 0 || accumulator_ticks_ != 0 ||
            fix_it_enabled_ || has_deposit_ || !deposits_.empty() ||
            runtime_.snapshot().storage_used_kg != 0.0) return false;
        try {
            auto staged = runtime_;
            PrimitiveMaterialLab lab;
            lab.register_sample({"MAT-0001","MAT-0001-F","Irregular opaque solid",500.0});
            lab.register_sample({"MAT-0002","MAT-0002-F","Smooth opaque solid",2000.0});
            staged.add_stored_material_kg(0.5,"MAT-0001");
            staged.add_stored_material_kg(0.75,"MAT-0002");
            ManipulatorArmState port;
            port.is_deployed = true;
            port.deployment_fraction = 1.0;
            port.tool_attached = true;
            auto bench_rig = ManipulatorRig::restore_from_snapshot(
                port, ManipulatorArmState{}, collision_guard());
            runtime_ = std::move(staged);
            rig_ = std::move(bench_rig);
            research_lab_ = std::move(lab);
            research_bench_ = true;
            return true;
        } catch (const std::exception&) { return false; }
    }

    [[nodiscard]] bool research_bench_active() const { return research_bench_; }
    [[nodiscard]] std::vector<std::string> research_samples() const {
        if (specimen_research_preview_) return preview_sample_delivered_ ? std::vector<std::string>{"opaque-preview-lot"} : std::vector<std::string>{};
        if (!research_bench_) {
            std::vector<std::string> lots;
            for (const auto& [lot,receipt] : specimen_receipts_) lots.push_back(lot);
            return lots;
        }
        // Retain original lot IDs in the menu for historical observations.
        return {"MAT-0001","MAT-0002"};
    }
    // Explicit logical optical staging at the intake. This is not a spatial
    // sample-storage transfer or a ray-traced optical instrument.
    bool stage_campaign_optics(const std::string& lot) {
        if (!campaign_optics_can_stage(lot)) return false;
        campaign_optical_lot_ = lot;
        return true;
    }
    [[nodiscard]] bool campaign_optics_can_stage(const std::string& lot) const {
        if (research_bench_ || specimen_research_preview_ || !campaign_crusher_lot_.empty() || holding_specimen() ||
            !released_specimen_.empty() || !acquisition_target_.empty()) return false;
        const auto it = specimen_receipts_.find(lot);
        if (it == specimen_receipts_.end() || !it->second.source_radius_m ||
            inventory_kg(lot) <= 1e-9 || inventory_kg(lot) != it->second.collected_mass_kg ||
            it->second.optical_inspection_tick) return false;
        const auto& snap = runtime_.snapshot();
        if (contact_dot(snap.velocity_mps,snap.velocity_mps) > 1e-12) return false;
        for (auto side : {ManipulatorArmId::Port,ManipulatorArmId::Starboard}) {
            const auto& a = rig_.arm(side);
            if (a.is_deployed && !a.is_deploying && !a.is_stowing && !a.tool_attached) return true;
        }
        return false;
    }

    [[nodiscard]] static bool crushed_specimen(const SpecimenProvenance& r) {
        return !r.crush_trials.empty() && r.crush_trials.back().fractured;
    }
    // All the fragments of a crushed specimen whose rock is known to hold gas.
    [[nodiscard]] bool bakeable_leftovers(const SpecimenProvenance& r) const {
        if (!crushed_specimen(r) || r.gas_capture || r.fragment_screen ||
            inventory_kg(campaign_fragment_lot(r.lot_id))!=r.collected_mass_kg) return false;
        const auto f=outcrop_measured_gas_fraction(material_source_key(r.source_body_id));
        return f && *f>=propellant_min_fraction;
    }
    // Whether anything of this lot is left that the fixture can hold.
    [[nodiscard]] bool fixture_material(const std::string& lot) const {
        const auto it = specimen_receipts_.find(lot);
        if (it == specimen_receipts_.end()) return false;
        const auto& r=it->second;
        const bool raw=inventory_kg(lot)==r.collected_mass_kg && inventory_kg(campaign_fragment_lot(lot))==0.0;
        const bool processed=r.refinement_evidence && r.tray_stages.size()<4 &&
            inventory_kg(r.solar_stages.size()>=2?campaign_solar_lot(lot):r.link_stages.size()>=2?campaign_link_lot(lot):r.tray_stages.size()<2?campaign_refined_lot(lot):campaign_tray_lot(lot))==r.refinement_evidence->balance.retained_kg();
        // Optical Lens Mk I works on the lot's cast blank (see lens_blocker).
        // Colour Filter Wheel Mk I cuts filters from the same blank (see filter_blocker).
        const bool cast_blank=r.cast_evidence && (r.lens_stages.size()<4 || r.filter_stages.size()<3 || !r.filter_coat) &&
            std::abs(inventory_kg(campaign_cast_lot(lot))-optical_cast_remaining_kg(r.collected_mass_kg,r.lens_stages.size(),r.filter_stages.size(),r.filter_coat.has_value()))<=1e-12;
        // Cold-gas thruster Mk I: the machined nozzle/valve returns to the fixture
        // for its fire test and installation (see thruster_blocker).
        const bool thruster_part=r.thruster_form && !r.thruster_install &&
            std::abs(inventory_kg(campaign_thruster_lot(lot))-thruster_part_kg())<=1e-12;
        return raw || processed || cast_blank || thruster_part || bakeable_leftovers(r);
    }
    // Why a specimen cannot be loaded into the fixture or the inspection stage.
    // Powering circuits, unfolding the arm, swapping its tool and unloading an
    // idle fixture are left out: the player can always do those.
    [[nodiscard]] std::string specimen_load_blocker(const std::string& lot) const {
        if (research_bench_ || specimen_research_preview_) return "Campaign physical intake required";
        const auto it=specimen_receipts_.find(lot);
        if (it==specimen_receipts_.end()) return "No physical specimen selected";
        if (phase_cycle_ || tray_job_) return "The fixture is working on "+campaign_crusher_lot_+". Wait for it to finish, or press Abort";
        if (bulk_degas_) return "The fixture is baking drilled rock. Wait for the batch, or stop it in Recovery";
        if (strip_) return "The arm is cutting the wreck. Wait for it to finish";
        if (holding_specimen() || !released_specimen_.empty() || !acquisition_target_.empty())
            return "The arm is still carrying a specimen. Finish that in Recovery";
        const auto& s=runtime_.snapshot();
        if (contact_dot(s.velocity_mps,s.velocity_mps)>1e-12) return "The probe is moving. Stop first";
        const auto& r=it->second;
        if (r.optical_inspection_tick ? fixture_material(lot) && r.mechanical_model_version!=0
                                      : r.source_radius_m && inventory_kg(lot)>1e-9 && inventory_kg(lot)==r.collected_mass_kg) return {};
        for (const auto& c:experimental_cells_)
            for (const auto& used:c.role_lots)
                if (used==lot) return "20 g of it is sealed in a cell, so no whole specimen is left to test";
        if (r.gas_capture) return "Its gas was captured. The dry rock that is left is no longer a whole specimen";
        if (!r.crush_trials.empty() && r.crush_trials.back().fractured) return "It was crushed. Only its fragments are left";
        if (r.refinement_evidence) return "All of its refined stock has been made into parts";
        if (r.cast_evidence) return "It was cast, and nothing is left to make from the blank";
        return "No whole specimen is left to load";
    }
    [[nodiscard]] bool can_seat_campaign_crusher(const std::string& lot) const {
        if (research_bench_ || specimen_research_preview_ || holding_specimen() || bulk_degas_ || strip_ ||
            !released_specimen_.empty() || !acquisition_target_.empty()) return false;
        const auto it = specimen_receipts_.find(lot);
        if (it == specimen_receipts_.end() || !it->second.mechanical_model_version ||
            !it->second.optical_inspection_tick || !fixture_material(lot)) return false;
        const auto& a = rig_.arm(ManipulatorArmId::Port);
        const auto& s = runtime_.snapshot();
        return a.is_deployed && !a.is_deploying && !a.is_stowing && a.tool_attached &&
            contact_dot(s.velocity_mps,s.velocity_mps) <= 1e-12;
    }
    bool seat_campaign_crusher(const std::string& lot) {
        if (!campaign_crusher_lot_.empty() || !can_seat_campaign_crusher(lot)) return false;
        campaign_optical_lot_.clear();
        campaign_crusher_lot_ = lot;
        campaign_crusher_step_ = 0;
        return true;
    }
    bool set_campaign_crusher_load(int step) {
        if (phase_cycle_ || tray_job_) return false;
        if (!campaign_crusher_lot_.empty() && inventory_kg(campaign_crusher_lot_)==0) return false;
        if (step < 0 || step > (upgrades_.contains("strong-press") ? 3 : 2) || campaign_crusher_lot_.empty() ||
            !can_seat_campaign_crusher(campaign_crusher_lot_)) return false;
        campaign_crusher_step_ = step;
        return true;
    }
    bool release_campaign_crusher() {
        if (phase_cycle_) { phase_cycle_->abort(); return true; }
        tray_job_.reset();
        const bool was_seated = !campaign_crusher_lot_.empty();
        campaign_crusher_lot_.clear();
        campaign_crusher_step_ = 0;
        return was_seated;
    }
    [[nodiscard]] const std::string& campaign_crusher_lot() const { return campaign_crusher_lot_; }
    [[nodiscard]] double campaign_crusher_load_n() const {
        return !campaign_crusher_lot_.empty() && can_seat_campaign_crusher(campaign_crusher_lot_) ?
            campaign_crusher_force_n(campaign_crusher_step_) : 0.0;
    }

    [[nodiscard]] const std::optional<PhaseCycle>& phase_cycle() const { return phase_cycle_; }
    [[nodiscard]] const std::optional<TrayJob>& tray_job() const { return tray_job_; }
    [[nodiscard]] double drive_force() const {return runtime_.snapshot().awakening_drive_force_n;}
    [[nodiscard]] bool ground_trial_active() const {return ground_trial_ticks_>0;}
    [[nodiscard]] bool in_flight() const {return hop_.has_value() || departure_.has_value();}
    [[nodiscard]] bool probe_motion_active() const {return ground_trial_active() || in_flight();}
    [[nodiscard]] std::string ground_trial_blocker() const {
        const auto& s=runtime_.snapshot();
        if (!awakening_energy_active() || drive_force()<125 || research_bench_ || specimen_research_preview_) return "Earn and install ground drive";
        if (probe_motion_active() || phase_cycle_ || tray_job_ || bulk_degas_ || strip_ || !campaign_crusher_lot_.empty() || holding_specimen() ||
            !released_specimen_.empty() || !acquisition_target_.empty() || outcrop_cut_) return "Finish active work";
        for(auto id:{ManipulatorArmId::Port,ManipulatorArmId::Starboard})
            if(rig_.arm(id).deployment_fraction!=0 || rig_.arm(id).is_deploying || rig_.arm(id).is_stowing) return "Stow both arms";
        if (contact_dot(s.velocity_mps,s.velocity_mps)>1e-12 || !s.propulsion_operational || !s.computation_operational ||
            !s.sensors_operational || s.is_overheated || s.power_allocated_computation_w<25 ||
            s.power_allocated_sensors_w<50 || s.stored_energy_j<=ground_trial_j) return "Stationary powered probe and >400 J reserve required";
        return {};
    }
    bool start_ground_trial(int direction) {
        if ((direction!=1 && direction!=-1) || !ground_trial_blocker().empty()) return false;
        // Refuse a pulse that has no rock to roll onto before it is paid for.
        if (footing_edge(direction*0.001)) {last_ground_result_=footing_message(); return false;}
        return begin_ground_pulse(direction,4);
    }
    // Heading in degrees: 0 along the drive line (+X), positive to the right (+Y).
    [[nodiscard]] double heading_degrees() const {return attitude().yaw;}
    // On the drive line and facing along it: where the authored arm routes and hops are valid.
    [[nodiscard]] bool squared_up() const {return std::abs(heading_degrees())<=kSquareToleranceDeg;}
    [[nodiscard]] const std::string& last_ground_result() const {return last_ground_result_;}
    // Turn on the spot, right (+1) or left (-1). Same traction hardware, blockers and
    // prepaid 400 J as a drive pulse: at most 15 degrees or 6 s, whichever comes first.
    bool start_ground_turn(int direction) {
        if (direction!=1 && direction!=-1) return false;
        return begin_ground_turn(direction,kTurnPulseDeg);
    }
    // One turn pulse toward a heading, the short way round. A far heading takes several pulses.
    bool start_ground_turn_to(double heading) {
        if (!std::isfinite(heading)) return false;
        const double offset=std::remainder(heading-heading_degrees(),360.0);
        if (std::abs(offset)<=kSquareToleranceDeg) return false;
        return begin_ground_turn(offset>0?1:-1,std::min(kTurnPulseDeg,std::abs(offset)));
    }
    // Hold to drive: throttle and steer are each -1, 0 or 1, and hold for half a second
    // unless repeated, so letting go (or a stalled screen) stops the probe. Energy is paid
    // as it moves, not in advance. (0,0) brakes at once.
    bool set_ground_drive(int throttle,int steer) {
        if (throttle<-1 || throttle>1 || steer<-1 || steer>1) return false;
        if (throttle==0 && steer==0) return ground_free_ ? stop_ground_trial() : true;
        if (!ground_free_) {
            if (!ground_trial_blocker().empty()) return false;
            // The same step is refused again and again while a key is held against an edge: keep its reason.
            if (throttle!=0 && steer==0 && footing_edge(throttle*0.001)) {last_ground_result_=footing_message(); return false;}
            if (!runtime_.set_opening_ground_velocity(0)) return false;
            ground_free_=true;
            ground_turn_=false;
            ground_turn_rate_=0;
            last_ground_result_.clear();
        }
        ground_trial_direction_=throttle;
        ground_steer_=steer;
        ground_trial_ticks_=kGroundHoldTicks;
        return true;
    }
    [[nodiscard]] bool ground_drive_held() const {return ground_free_;}
    // Below the crest, on the ramp or the basin floor.
    [[nodiscard]] bool off_spine() const {return position().z<-kDriveLineToleranceM;}
    // Standing level: on the crest or the basin floor, not on the ramp.
    [[nodiscard]] bool on_level_ground() const {
        return !off_spine() || std::abs(position().z-kFloorZ)<=kDriveLineToleranceM;
    }
    // Rise of the ground per metre toward +Y under the probe, for the hull's lean.
    [[nodiscard]] double ground_slope() const {return ramp_slope(position().x,position().y);}
    [[nodiscard]] bool ground_turn_active() const {return ground_trial_active() && ground_turn_;}
    // Same prepaid, bounded pulse as start_ground_trial, aimed at target_x: the
    // simulation brakes deterministically when the probe reaches it (or the
    // pulse ends first). Same blockers and 400 J cost; no new movement rules.
    bool start_ground_trial_to(double target_x) {
        if (!std::isfinite(target_x)) return false;
        // Measured along the heading, so a turned probe stops abreast of the point on the drive line.
        const double offset=ground_offset_to(target_x);
        if (std::abs(offset)<=kGroundTargetStopM) return false;
        if (!start_ground_trial(offset>0?1:-1)) return false;
        ground_trial_target_x_=target_x;
        return true;
    }
    [[nodiscard]] bool ground_trial_targeted() const {return ground_trial_active() && ground_trial_target_x_.has_value();}
    bool stop_ground_trial() {
        if (in_flight()) return false;
        if (ground_trial_ticks_<=0 && !awakening_energy_active()) return false;
        ground_trial_ticks_=0;
        ground_trial_target_x_.reset();
        ground_turn_=false;
        ground_free_=false;
        ground_turn_target_.reset();
        runtime_.set_opening_fragment_envelope(false);
        return runtime_.set_opening_ground_velocity(0);
    }
    [[nodiscard]] std::string drive_blocker(const std::string& lot,bool install) const {
        if (research_bench_ || specimen_research_preview_ || phase_cycle_ || tray_job_ || probe_motion_active()) return "Fixture unavailable";
        const auto it=specimen_receipts_.find(lot);
        if (it==specimen_receipts_.end()) return "Physical specimen required";
        const auto& r=it->second;
        if (!r.refinement_evidence || r.link_stages.size()!=3 || link_kind(r.link_stages[0].measurement)!=1 ||
            !link_qc_pass(r.link_stages[0].measurement,r.link_stages[2].measurement) ||
            inventory_kg(campaign_link_lot(lot))!=r.refinement_evidence->balance.retained_kg()) return "Available QC-passed conductor required";
        if (!install && r.drive_test) return "Drive qualification recorded";
        if (install && (!r.drive_test || r.drive_test->measurement<125 || r.drive_install || drive_force()!=0 ||
            !awakening_energy_active())) return "Passed 125 N proxy test and empty opening drive mount required";
        if (campaign_crusher_lot_!=lot || campaign_crusher_step_!=0 || !can_seat_campaign_crusher(lot)) return "Seat precursor in zero-load fixture";
        const auto& s=runtime_.snapshot();
        if (!s.computation_operational || s.power_allocated_computation_w<25 || !s.sensors_operational || s.power_allocated_sensors_w<50 ||
            s.stored_energy_j<(install?drive_install_j:drive_test_j)) return "CPU, optics and work energy required";
        return {};
    }
    // Flight Recovery Mk I slice 4C (docs/FLIGHT_RECOVERY_MK1.md): machine a
    // cold-gas nozzle and valve from a QC-passed part, fire it once on the
    // fixture with captured propellant, then install it. Stage 0 form, 1 test, 2 install.
    [[nodiscard]] bool thruster_installed() const {
        for (const auto& [id,r]:specimen_receipts_) if (r.thruster_install) return true;
        return false;
    }
    [[nodiscard]] std::optional<ThrustQualification> thrust_result(const SpecimenProvenance& r) const {
        if (!r.thrust_test) return std::nullopt;
        // Thrust and exhaust speed are fixed by the pulse; weight is today's mass under the measured gravity.
        const double g=gravity_measured()?drop_gravity_estimate_mps2():crash_site_gravity_mps2;
        return thrust_test_result_v1(r.source_body_id,runtime_.snapshot().mass_kg,g);
    }
    // Flight Recovery Mk I slice 5A: bake drilled rock from probe storage in
    // the sealed fixture. Yield is the outcrop's measured gas fraction.
    [[nodiscard]] std::optional<double> outcrop_measured_gas_fraction(const std::string& outcrop) const {
        for (const auto& [lot,r]:specimen_receipts_)
            if (r.outgas_test_tick && material_source_key(r.source_body_id)==outcrop) return outgas_measured_fraction_v1(outcrop);
        // Slice 5E: a baked batch weighs its rock before and after, so it measures the fraction too.
        for (const auto& b:bulk_batches_) if (b.outcrop_id==outcrop) return outgas_measured_fraction_v1(outcrop);
        for (const auto& l:furnace_loads_) if (l.outcrop_id==outcrop && l.taken_tick>=0) return outgas_measured_fraction_v1(outcrop);
        return std::nullopt;
    }
    [[nodiscard]] std::string bulk_degas_blocker(const std::string& outcrop) const {
        if (!awakening_energy_active() || research_bench_ || specimen_research_preview_) return "Opening campaign only";
        if (bulk_degas_) return "The fixture is already baking rock";
        if (strip_) return "Finish cutting the wreck section first";
        if (in_flight()) return "Probe is in flight";
        const auto d=deposits_.find(outcrop);
        if (d==deposits_.end() || d->second.deposit.material_id!="outcrop:"+outcrop) return "Not a registered outcrop";
        // Unmeasured rock may be baked once: that assay bake measures its gas (slice 5E).
        const auto f=outcrop_measured_gas_fraction(outcrop);
        if (f && *f<propellant_min_fraction) {
            char b[120]; std::snprintf(b,sizeof(b),"This outcrop's rock is too dry (%.1f%% gas; baking needs at least %.0f%%)",100**f,100*propellant_min_fraction);
            return b;
        }
        if (inventory_kg(bulk_key(outcrop))+1e-12<bulk_degas_batch_kg_v1(outcrop)) {
            char b[140]; std::snprintf(b,sizeof(b),"Need %.4g kg of this outcrop's drilled rock in probe storage; it holds %.2f kg (drill, or take rock from the cache)",
                bulk_degas_batch_kg_v1(outcrop),inventory_kg(bulk_key(outcrop)));
            return b;
        }
        if (phase_cycle_ || tray_job_ || !campaign_crusher_lot_.empty() || holding_specimen() || probe_motion_active() || outcrop_cut_)
            return "Fixture unavailable: finish or release the current work";
        const auto& s=runtime_.snapshot();
        if (contact_dot(s.velocity_mps,s.velocity_mps)>1e-12) return "Probe must be stationary";
        if (!s.computation_operational || s.power_allocated_computation_w<25 || !s.sensors_operational || s.power_allocated_sensors_w<50)
            return "Powered CPU and sensors required";
        // Refuse a bake the battery cannot finish on its own: an interrupted
        // bake loses its energy, so do not start one that would brown out.
        if (s.stored_energy_j<bulk_degas_reserve_j(outcrop)) {
            char b[140]; std::snprintf(b,sizeof(b),"Charge to %.0f kJ first: %.1f kJ of heat plus CPU and sensor load over %.0f s",
                bulk_degas_reserve_j(outcrop)/1000,bulk_degas_energy_j_v1(outcrop,bulk_degas_batch_kg_v1(outcrop))/1000,bulk_degas_seconds_v1(outcrop,bulk_degas_batch_kg_v1(outcrop)));
            return b;
        }
        return {};
    }
    // Battery needed to finish one batch with no generation at current allocations.
    [[nodiscard]] double bulk_degas_reserve_j(const std::string& outcrop) const {
        const auto& s=runtime_.snapshot();
        double load=0.0;
        for (const double w:power_allocations()) load+=w;
        (void)s;
        return bulk_degas_energy_j_v1(outcrop,bulk_degas_batch_kg_v1(outcrop))+load*bulk_degas_seconds_v1(outcrop,bulk_degas_batch_kg_v1(outcrop));
    }
    bool start_bulk_degas(const std::string& outcrop) {
        if (!bulk_degas_blocker(outcrop).empty()) return false;
        bulk_degas_=BulkDegasJob{outcrop,runtime_.tick(),0.0,bulk_degas_energy_j_v1(outcrop,bulk_degas_batch_kg_v1(outcrop))};
        last_bulk_degas_result_.clear();
        return true;
    }
    // Stops the bake; energy already spent is not refunded and the rock is unchanged.
    bool stop_bulk_degas() {
        if (!bulk_degas_) return false;
        bulk_degas_.reset();
        last_bulk_degas_result_="Bake stopped: the rock was not degassed; energy already used is lost.";
        return true;
    }
    [[nodiscard]] const std::optional<BulkDegasJob>& bulk_degas_job() const { return bulk_degas_; }
    [[nodiscard]] const std::vector<BulkDegasBatch>& bulk_degas_batches() const { return bulk_batches_; }
    [[nodiscard]] const std::string& last_bulk_degas_result() const { return last_bulk_degas_result_; }
    // Flight Recovery Mk I slice 5C: strip dead structure off the wreck with the
    // port arm's tool so the cold-gas thruster has less mass to lift.
    [[nodiscard]] bool section_stripped(const std::string& id) const {
        return std::any_of(strips_.begin(),strips_.end(),[&](const auto& r){return r.section_id==id;});
    }
    [[nodiscard]] double strip_reserve_j(const std::string& id) const {
        const auto sec=strip_section_v1(id);
        if (!sec) return 0.0;
        double load=0.0;
        for (const double w:power_allocations()) load+=w;
        return sec->energy_j+load*strip_seconds_v1(*sec);
    }
    [[nodiscard]] std::string strip_blocker(const std::string& id) const {
        if (!awakening_energy_active() || research_bench_ || specimen_research_preview_) return "Opening campaign only";
        const auto sec=strip_section_v1(id);
        if (!sec) return "Unknown wreck section";
        if (strip_) return "Already cutting a section";
        if (in_flight()) return "Probe is in flight";
        if (section_stripped(id)) return "Already cut free";
        if (!gravity_measured()) return "Measure local gravity first: the wreck's weight decides what to cut";
        if (phase_cycle_ || tray_job_ || bulk_degas_ || !campaign_crusher_lot_.empty() || holding_specimen() ||
            !released_specimen_.empty() || !acquisition_target_.empty() || outcrop_cut_ || probe_motion_active()) return "Finish active work";
        const auto& port=rig_.arm(ManipulatorArmId::Port);
        if (!port.is_deployed || port.is_deploying || port.is_stowing || !port.tool_attached) return "Deploy the port arm with its tool fitted";
        const auto& s=runtime_.snapshot();
        if (contact_dot(s.velocity_mps,s.velocity_mps)>1e-12) return "Probe must be stationary";
        if (!s.computation_operational || s.power_allocated_computation_w<25 || !s.sensors_operational || s.power_allocated_sensors_w<50)
            return "Powered CPU and sensors required";
        if (s.stored_energy_j<strip_reserve_j(id)) {
            char b[160]; std::snprintf(b,sizeof(b),"Charge to %.0f kJ first: %.0f kJ of cutting plus CPU and sensor load over %.0f s",
                strip_reserve_j(id)/1000,sec->energy_j/1000,strip_seconds_v1(*sec));
            return b;
        }
        return {};
    }
    bool start_strip(const std::string& id) {
        if (!strip_blocker(id).empty()) return false;
        strip_=StripJob{id,runtime_.tick(),0.0};
        last_strip_result_.clear();
        return true;
    }
    // Stops the cut; energy already spent is lost and the section stays attached.
    bool stop_strip() {
        if (!strip_) return false;
        strip_.reset();
        last_strip_result_="Cut stopped: the section is still attached; energy already used is lost.";
        return true;
    }
    [[nodiscard]] const std::optional<StripJob>& strip_job() const { return strip_; }
    [[nodiscard]] const std::vector<StripRecord>& strip_records() const { return strips_; }
    [[nodiscard]] const std::string& last_strip_result() const { return last_strip_result_; }
    [[nodiscard]] double probe_mass_kg() const { return runtime_.snapshot().mass_kg; }
    // ---- Flight Recovery Mk I slice 5D: propellant run
    // Repeats drill pass -> bake -> hibernate and recharge until the tank holds
    // target_kg. Only what the player could do by hand, through the same gates:
    // the run isolates CPU, sensor and thermal load to charge, restores exactly
    // the loads it found, and stops with the native reason on any refusal.
    [[nodiscard]] double run_load_w(const std::array<double,4>& l) const { return l[0]+l[1]+l[2]+l[3]; }
    [[nodiscard]] std::array<double,4> current_loads() const {
        const auto v=power_allocations(); return {v[0],v[1],v[2],v[3]};
    }
    [[nodiscard]] double run_bake_reserve_j(const std::string& outcrop, double load_w) const {
        return bulk_degas_energy_j_v1(outcrop,bulk_degas_batch_kg_v1(outcrop))+load_w*bulk_degas_seconds_v1(outcrop,bulk_degas_batch_kg_v1(outcrop));
    }
    [[nodiscard]] double run_drill_reserve_j(double load_w) const {
        return drill_pass_j(fitted_drill_bit())+load_w*double(drill_pass_ticks(fitted_drill_bit()))/SimulationClock::TicksPerSecond;
    }
    // Gas the run could still make from stored rock plus what is left in the outcrop.
    [[nodiscard]] double run_gas_available_kg(const std::string& outcrop, bool drilling) const {
        double rock=inventory_kg(bulk_key(outcrop));
        if (drilling) if (const auto d=deposits_.find(outcrop); d!=deposits_.end()) rock+=d->second.deposit.remaining_kg;
        return bulk_degas_gas_kg_v1(outcrop,std::floor(rock/bulk_degas_batch_kg_v1(outcrop)+1e-9)*bulk_degas_batch_kg_v1(outcrop));
    }
    // The arm that may drill for the run: one already at the face with the processing tool.
    [[nodiscard]] int run_drill_arm(const std::string& outcrop) const {
        for (int arm:{0,1}) {
            const auto why=drill_blocker(arm,outcrop);
            if (why.empty() || why.ends_with("J of stored energy required")) return arm;
        }
        return -1;
    }
    [[nodiscard]] std::string propellant_run_blocker(const std::string& outcrop, double target_kg) const {
        if (!awakening_energy_active() || research_bench_ || specimen_research_preview_) return "Opening campaign only";
        if (run_) return "A propellant run is already active";
        if (bulk_degas_) return "Finish or stop the current bake first";
        if (outcrop_cut_) return "Finish the current cut or drill pass first";
        if (!std::isfinite(target_kg) || target_kg<=0) return "Choose how much gas to bank";
        const double tank=inventory_kg(propellant_lot);
        if (target_kg<=tank+1e-9) return "The tank already holds that much gas";
        // Every bake gate except charge: the run charges by itself.
        const auto why=bulk_degas_blocker(outcrop);
        const bool rockless=why.starts_with("Need ");
        if (!why.empty() && !why.starts_with("Charge to ") && !rockless) return why;
        // A run never assays: it would hide the measurement inside an unattended loop.
        if (!outcrop_measured_gas_fraction(outcrop)) return "Bake one batch by hand first: it measures this outcrop's gas";
        const int arm=run_drill_arm(outcrop);
        if (rockless && arm<0) return why+"; or put an arm with its processing tool at the outcrop face to drill as it goes";
        if (tank+run_gas_available_kg(outcrop,arm>=0)+1e-9<target_kg) {
            char b[200]; std::snprintf(b,sizeof(b),"Only %.2f kg more gas is reachable (%s); the tank holds %.2f kg",
                run_gas_available_kg(outcrop,arm>=0),arm>=0?"stored and undrilled rock":"stored rock; put an arm at the face to drill",tank);
            return b;
        }
        if (run_drill_reserve_j(run_load_w(current_loads()))>runtime_.snapshot().energy_capacity_j ||
            run_bake_reserve_j(outcrop,run_load_w(current_loads()))>runtime_.snapshot().energy_capacity_j)
            return "A batch needs more than a full battery at the current load";
        return {};
    }
    bool start_propellant_run(const std::string& outcrop, double target_kg) {
        if (!propellant_run_blocker(outcrop,target_kg).empty()) return false;
        run_=PropellantRun{outcrop,target_kg,run_drill_arm(outcrop),false,current_loads(),runtime_.tick(),0,0,0,inventory_kg(propellant_lot)};
        last_run_result_.clear();
        return true;
    }
    // Ends the run. A batch already baking or a drill pass already cut keeps going;
    // loads the run isolated are restored.
    bool stop_propellant_run() {
        if (!run_) return false;
        finish_run("Propellant run stopped by command.");
        return true;
    }
    [[nodiscard]] const std::optional<PropellantRun>& propellant_run() const { return run_; }
    [[nodiscard]] const std::string& last_propellant_run_result() const { return last_run_result_; }
    [[nodiscard]] double run_charge_target_j() const {
        if (!run_) return 0.0;
        const double w=run_load_w(run_->load);
        return inventory_kg(bulk_key(run_->outcrop))+1e-12>=bulk_degas_batch_kg_v1(run_->outcrop) ? run_bake_reserve_j(run_->outcrop,w) : run_drill_reserve_j(w);
    }
    // Flight Recovery Mk I slice 5B: a guided hop on the drive axis, flown by
    // the native core from the installed thruster's measured thrust. The
    // whole hop's gas and the guidance energy are prepaid; nothing is refunded.
    [[nodiscard]] std::optional<SpecimenProvenance> installed_thruster() const {
        for (const auto& [id,r]:specimen_receipts_) if (r.thruster_install) return r;
        return std::nullopt;
    }
    [[nodiscard]] HopProfile hop_plan(double distance_m) const {
        const auto r=installed_thruster();
        if (!r || !gravity_measured()) return {};
        const auto q=thrust_result(*r);
        if (!q) return {};
        return hop_profile_v1(distance_m,q->thrust_n,q->mass_flow_kg_s,runtime_.snapshot().mass_kg,drop_gravity_estimate_mps2());
    }
    // ---- Departure Mk I (docs/DEPARTURE_MK1.md): what a launch to orbit still lacks.
    [[nodiscard]] AscentPlan departure_plan() const {
        const auto r=installed_thruster();
        if (!r || !gravity_measured()) return {};
        const auto q=thrust_result(*r);
        return q ? departure_plan_v1(runtime_.snapshot().mass_kg+flight_reserve_kg,q->thrust_n,q->mass_flow_kg_s,drop_gravity_estimate_mps2()) : AscentPlan{};
    }
    // What has to be on board: the burn, and some to steer with in orbit.
    [[nodiscard]] double departure_load_kg() const {const auto p=departure_plan(); return p.valid?p.gas_kg+flight_reserve_kg:0.0;}
    // Gas for the launch counts wherever it is: on board, or in the tank at the furnace.
    [[nodiscard]] double departure_gas_kg() const {return inventory_kg(propellant_lot)+tender_jar_kg();}
    [[nodiscard]] std::string departure_blocker() const {
        if (!awakening_energy_active() || research_bench_ || specimen_research_preview_) return "Opening campaign only";
        if (in_flight()) return "Already in flight";
        if (!installed_thruster()) return "Install the thruster first";
        if (!gravity_measured()) return "Measure local gravity first";
        if (!salvage_.parts.contains("launch-tank")) return "Cast the launch tank first";
        if (!salvage_.parts.contains("launch-nozzle")) return "Cast the launch nozzle first";
        const auto p=departure_plan();
        if (!p.valid) return "The thruster cannot carry the wreck to orbit";
        if (inventory_kg(propellant_lot)+1e-9<departure_load_kg()) {
            char b[160]; std::snprintf(b,sizeof b,"The launch takes %.0f kg of gas; %.0f kg is on board and %.0f kg waits at the furnace",
                std::ceil(departure_load_kg()),std::floor(inventory_kg(propellant_lot)),std::floor(tender_jar_kg()));
            return b;
        }
        for (auto id:{ManipulatorArmId::Port,ManipulatorArmId::Starboard})
            if (rig_.arm(id).deployment_fraction!=0 || rig_.arm(id).is_deploying || rig_.arm(id).is_stowing) return "Stow both arms";
        if (!off_spine() || !on_level_ground()) return "Stand on level ground in the open first";
        if (probe_motion_active()) return "Stop the probe first";
        if (phase_cycle_ || tray_job_ || bulk_degas_ || strip_ || !campaign_crusher_lot_.empty() || holding_specimen() ||
            !released_specimen_.empty() || !acquisition_target_.empty() || outcrop_cut_) return "Finish active work";
        const auto& s=runtime_.snapshot();
        if (!s.computation_operational || !s.sensors_operational || s.is_overheated ||
            s.power_allocated_computation_w<25 || s.power_allocated_sensors_w<50) return "Powered CPU and sensors required";
        return {};
    }
    // The launch is the end of this chapter. It is never part of a save: the caller
    // keeps one from just before it, and loading that brings the basin back.
    bool start_departure() {
        if (!departure_blocker().empty()) return false;
        const auto p=departure_plan();
        try {runtime_.consume_stored_material_kg(propellant_lot,p.gas_kg);} catch (const std::exception&) {return false;}
        departure_=DepartureFlight{p,runtime_.tick()};
        return true;
    }
    struct DepartureFlight {AscentPlan plan{}; std::int64_t start_tick{};};
    // Free flight Mk I (docs/FREE_FLIGHT_MK1.md): once in orbit the player steers. Positions are
    // metres from where the engine stopped, in a frame that goes round with the probe.
    [[nodiscard]] const std::optional<FlightState>& free_flight() const {return free_flight_;}
    [[nodiscard]] const FlightScheme& flight_scheme() const {return flight_schemes[flight_scheme_];}
    [[nodiscard]] const FlightCommand& flight_command() const {return flight_command_;}
    [[nodiscard]] bool stern_found() const {return stern_found_;}
    [[nodiscard]] double flight_gas_kgps() const {return flight_gas_kgps_;}
    [[nodiscard]] double stern_bump_mps() const {return stern_bump_mps_;}
    // Docking Mk I (docs/WHOLE_AGAIN_MK1.md): the computer flies the last metres, latches hold.
    // Touching the controls takes them back.
    void set_flight_command(const FlightCommand& c) {
        flight_command_=c;
        const auto any=[](const std::array<double,3>& v) {return std::any_of(v.begin(),v.end(),[](double x) {return x!=0.0;});};
        if (docking_ && !towing() && (c.brake || any(c.push) || any(c.turn))) docking_=false;
    }
    [[nodiscard]] bool docking() const {return docking_;}
    [[nodiscard]] bool latched() const {return latched_;}
    [[nodiscard]] bool docked() const {return latched_ && free_flight_ && dock_closed(*free_flight_);}
    [[nodiscard]] double stern_gas_kg() const {return stern_gas_kg_;}
    [[nodiscard]] std::string dock_blocker() const {
        if (!free_flight_) return "Only in orbit";
        if (latched_) return "Already joined";
        if (towing()) return "The hauler has the probe in tow";
        if (!runtime_.snapshot().computation_operational) return "The flight computer needs its processor";
        if (free_flight_->gas_kg<=0.0) return "No gas to steer with";
        const auto d=dock_offset(*free_flight_);
        if (std::hypot(d.along_m,d.off_line_m)>dock_help_m) return "Come within "+std::to_string(static_cast<int>(dock_help_m))+" m of the break first";
        const auto& v=free_flight_->velocity_mps;
        if (std::hypot(v[0],v[1],v[2])>1.0) return "Slow down first";
        return {};
    }
    bool start_docking() {
        if (docking_ || !dock_blocker().empty()) return false;
        flight_command_={};
        return docking_=true;
    }
    // Tow Mk I (docs/NO_LOST_PROGRESS.md): with no gas to fly home on, the hauler comes for the probe.
    [[nodiscard]] bool towing() const {return tow_s_>0.0;}
    [[nodiscard]] bool adrift() const {
        if (!free_flight_ || towing()) return false;
        const double gas=inventory_kg(propellant_lot);
        if (!latched_) return !docking_ && gas<=tow_empty_kg;
        if (!ship_ || !ship_home() || !voyage_.home() || voyage_.under_way()) return false;   // farther out the dock sends gas
        if (hauler_.ordered || hauler_.state!="docked" || hauler_.hold_kg>0.0 || (dock_.done() && beside_rock())) return false;
        // Not enough for one trip to the rock. What is in the hauler only counts beside it: the ship cannot fly there on that.
        return gas+(beside_rock() ? hauler_.gas_kg : 0.0)<rock_trip_tank_kg+1.0;
    }
    bool call_tow() {
        if (!adrift()) return false;
        double far=0.0;
        for (std::size_t i=0;i<3;++i) {const double d=ship_ ? ship_->position_m[i]-rock_centre_m[i] : free_flight_->position_m[i]-stern_break_m(i); far+=d*d;}
        tow_fast_=tow_fast_mps(std::sqrt(far)); tow_s_=flight_step_s; flight_command_={};
        if (voyage_.plotted()) forget_voyage();
        return true;
    }
    // Hauler Mk I (docs/HAULER_MK1.md): the stern's cargo lander, and the plates that weld the break.
    [[nodiscard]] const Hauler& hauler() const {return hauler_;}
    [[nodiscard]] double orbit_seconds() const {return departure_ && free_flight_ ? departure_seconds()-departure_->plan.burn_s : 0.0;}
    [[nodiscard]] double hauler_gravity() const {return drop_gravity_estimate_mps2();}
    [[nodiscard]] double hauler_pass_in_s() const {
        const double t=orbit_seconds();
        return departure_ ? hauler_next_pass_s(t,hauler_period_s(departure_->plan.orbit_mps))-t : 0.0;
    }
    // About how long until it is back with what it was sent for.
    [[nodiscard]] double hauler_home_in_s() const {
        if (!departure_ || !hauler_.ordered) return 0.0;
        const double t=orbit_seconds(),round=hauler_period_s(departure_->plan.orbit_mps);
        if (hauler_.cargo=="rock") {
            const double dig=(rock_hold_kg()-hauler_.hold_kg)/rock_dig_kgps;
            if (hauler_.state=="docked") return hauler_.hold_kg>0.0 ? 0.0 : 2.0*rock_way_s+dig;
            return hauler_.state=="up" ? std::max(0.0,hauler_.arrive_s-t) : hauler_.state=="down" ? std::max(0.0,hauler_.arrive_s-t)+dig+rock_way_s : dig+rock_way_s;
        }
        if (hauler_.state=="up") return std::max(0.0,hauler_.arrive_s-t);
        if (hauler_.state=="loading" || hauler_.state=="below") return hauler_pass_in_s()+hauler_way_s;
        if (hauler_.state=="down") return std::max(0.0,hauler_.arrive_s-t)+round+hauler_way_s;
        const double ready=t+(hauler_tank_kg-hauler_.gas_kg)/hauler_fill_kgps+hauler_way_s;
        return hauler_next_pass_s(ready,round)-t+round+hauler_way_s;
    }
    [[nodiscard]] double hull_plate_left_kg() const {
        double kg=0.0;
        for (const auto& b:runtime_.static_bodies()) if (const auto id=salvage_section_of(b.body_id); !id.empty()) kg+=salvage_.plate_left_kg(id);
        return kg;
    }
    [[nodiscard]] std::string hauler_blocker(std::string_view cargo) const {
        if (!ship_home()) return "The ship is not at the dock";
        if (cargo=="rock") {
            if (!beside_ground()) return voyage_.under_way() ? "The ship is on its way" : "Bring the probe up beside the rock first";
            return everward::simulation::hauler_blocker(hauler_,inventory_kg(propellant_lot),docked(),true);
        }
        if (!voyage_.home()) return "The basin is out of the hauler's reach from here";
        // What the stern still pumps over is as good as on board.
        if (const auto why=everward::simulation::hauler_blocker(hauler_,inventory_kg(propellant_lot)+(docked() ? stern_gas_kg_ : 0.0),docked()); !why.empty()) return why;
        if (cargo=="gas" && tender_jar_kg()<hauler_jar_worth_kg)
            return "The jar in the basin holds "+std::to_string(static_cast<int>(tender_jar_kg()))+" kg of gas, and a trip pays from "+std::to_string(static_cast<int>(hauler_jar_worth_kg))+" kg";
        if (cargo=="plates" && hull_plate_left_kg()<hauler_worth_kg) return "There is no hull left in the basin to cut";
        return {};
    }
    bool send_hauler(std::string_view cargo,bool keep_going) {
        if ((cargo!="plates" && cargo!="gas" && cargo!="rock") || !hauler_blocker(cargo).empty() || hauler_.hold_kg>0.0) return false;
        hauler_.cargo=cargo; hauler_.ordered=true; hauler_.keep_going=keep_going; hauler_.arrive_s=-1.0;
        return true;
    }
    // On a trip it finishes that one. Still filling, it stays.
    void recall_hauler() {
        hauler_.keep_going=false;
        if (hauler_.state=="docked" && hauler_.hold_kg<=0.0) hauler_.ordered=false;
    }
    [[nodiscard]] bool welded() const {return weld_s_>=weld_total_s;}
    [[nodiscard]] double weld_share() const {return weld_s_/weld_total_s;}
    [[nodiscard]] std::string weld_blocker() const {
        if (!docked()) return "Join the probe to its stern first";
        if (welded()) return "The break is welded";
        if (weld_s_>0.0) return "The weld is running";
        if (hauler_.bay_plate_kg+1e-9<weld_plate_kg) return "It takes "+std::to_string(static_cast<int>(weld_plate_kg))+" kg of hull plates: send the hauler for them";
        return {};
    }
    bool start_weld() {
        if (!weld_blocker().empty()) return false;
        hauler_.bay_plate_kg=std::max(0.0,hauler_.bay_plate_kg-weld_plate_kg);
        weld_s_=flight_step_s;
        return true;
    }
    // Only once the latches are home: half closed they would tear. A weld holds for good.
    bool undock() {
        if (!docked() || weld_s_>0.0) return false;
        free_flight_=undock_state(*free_flight_);
        latched_=false;
        runtime_.set_stern_fan_w(0.0);
        return true;
    }
    // Whole Flight Mk I (docs/WHOLE_FLIGHT_MK1.md): welded, both halves fly as one craft.
    [[nodiscard]] const std::optional<FlightState>& ship() const {return ship_;}
    [[nodiscard]] bool rock_found() const {return rock_found_;}
    // While the hauler is out on an order the computer keeps the ship level and still for it.
    [[nodiscard]] bool ship_held() const {return ship_ && !towing() && (station_ || !ship_home() || voyage_.under_way() || hauler_.ordered || hauler_.state!="docked" || dock_busy());}
    // The builder is handed its iron, so the ship stays while there is something to hand over.
    [[nodiscard]] bool dock_busy() const {return dock_.working && beside_rock();}
    // Ready for the hauler: level for a trip to the basin, and just still for one to the rock.
    [[nodiscard]] bool ship_ready() const {return !ship_ || (hauler_.cargo=="rock" ? flight_still(*ship_) : whole_level(*ship_));}
    [[nodiscard]] double iron_kg() const {return rock_iron_share*hauler_.rock_kg+voyage_got(voyage_).iron+dock_.given_iron_kg-dock_.iron_used_kg()-works_.paid_iron_kg-world_.paid_own_kg-world_.idea_own_kg-worlds_.paid_own_kg-wrecks_.ring.own_kg-stars_.own_kg();}
    // Space Dock Mk I (docs/SPACE_DOCK_MK1.md): the builder, and what it builds on the rock.
    [[nodiscard]] const SpaceDock& dock() const {return dock_;}
    [[nodiscard]] bool beside_rock() const {return voyage_.home() && beside_ground();}
    // Beside whatever place the ship is at.
    [[nodiscard]] bool beside_ground() const {return ship_ && ship_home() && !voyage_.under_way() && place_found() && place_gap_m(*ship_,voyage_.at)<=rock_haul_m;}
    [[nodiscard]] bool place_found() const {return voyage_.any() ? voyage_.reached : rock_found_;}
    [[nodiscard]] std::string dock_build_blocker() const {return dock_wait(dock_,iron_kg(),beside_rock());}
    bool order_dock(bool on) {
        if (on && (dock_.done() || !dock_build_blocker().empty())) return false;
        dock_.working=on;
        return true;
    }
    // Dock Works Mk I (docs/DOCK_WORKS_MK1.md): what the finished dock makes, and its orders.
    [[nodiscard]] const DockWorks& works() const {return works_;}
    [[nodiscard]] std::string make_blocker(std::string_view what) const {
        if (!dock_.done()) return "The dock is not finished";
        const bool near=beside_rock();
        if (what=="engine" && !works_.engine && works_.heavy_kg()+1e-9>=engine_heavy_kg && !near) return "Bring the probe up beside the rock first";
        const auto why=works_blocker(works_,what,dock_.iron_kg+(near ? std::max(0.0,iron_kg()) : 0.0),
            dock_.gas_kg+(near ? std::max(0.0,inventory_kg(propellant_lot)-works_leave_gas_kg) : 0.0));
        // A level can cost more than the stores hold: then waiting never helps, so it says what does.
        if ((what=="center" || what=="seed" || what=="heart" || station_kind(what)>=0) && !why.empty() && !near && (what=="center" ? center_level_iron_kg(works_.center.level+1) : what=="seed" ? seed_iron_at_kg(works_.station.swarm.out()+1) : what=="heart" ? heart_iron_at_kg(works_.station.great.out()+1) : module_iron_at_kg(works_.station.out()+1))>dock_.iron_room_kg() && why.ends_with("of iron"))
            return why+", and the stores hold "+std::to_string(static_cast<int>(dock_.iron_room_kg()))+" kg. Make more room, or bring the probe beside the rock to add its own";
        return why;
    }
    bool make_at_dock(std::string_view what) {
        if (!make_blocker(what).empty()) return false;
        pay_from_probe(works_begin(works_,dock_,what));
        return true;
    }
    void pay_from_probe(const WorksBill& bill) {
        if (bill.gas_kg<=0.0) return;
        runtime_.consume_stored_material_kg(propellant_lot,std::min(bill.gas_kg,inventory_kg(propellant_lot)));
        free_flight_->gas_kg=inventory_kg(propellant_lot);
    }
    // Control Center Mk I (docs/CONTROL_CENTER_MK1.md): what it works out, and whether it goes on by itself.
    [[nodiscard]] std::string program_blocker(int which) const {
        const double iron=dock_.iron_kg+own_iron_kg(),gas=dock_.gas_kg+own_gas_kg();
        return everward::simulation::program_blocker(works_.center,which,iron,gas);
    }
    bool study_program(std::string_view id) {
        const int which=program_index(id);
        if (!dock_.done() || !program_blocker(which).empty()) return false;
        pay_from_probe(program_begin(works_,dock_,which));
        return true;
    }
    bool keep_studying(bool on) {
        if (works_.center.level<center_keeps_level) return false;
        works_.center.keeps=on;
        return true;
    }
    bool order_digging(std::string_view id) {
        if (!dock_.done()) return false;
        for (std::size_t i=0;i<dig_orders.size();++i) if (dig_orders[i].id==id) {works_.order=i; return true;}
        return false;
    }
    // Digger Drive Mk I (docs/DIGGER_DRIVE_MK1.md): one of them under the player's hand. Never part of a save.
    [[nodiscard]] const std::optional<DiggerWheel>& driven_digger() const {return digger_;}
    [[nodiscard]] DigRate dig_now() const {return dig_rate(works_,dock_dig_kgps+(legacy_ ? legacy_->dig_kgps() : 0.0),digger_ ? digger_->which : -1);}
    [[nodiscard]] std::string digger_wheel_blocker(int which) const {
        if (!dock_.done() || which<0 || which>=works_.diggers) return "There is no such digger";
        if (!beside_rock() || !flight_still(*ship_)) return "Be beside the dock, and still";
        return {};
    }
    bool drive_digger(int which) {
        if (!digger_wheel_blocker(which).empty()) return false;
        own_wheel_.reset();
        digger_=DiggerWheel{which,digger_nose(works_,which)};
        return true;
    }
    bool steer_digger(int forward,int turn) {
        if (!digger_) return false;
        digger_->forward=std::clamp(forward,-1,1); digger_->turn=std::clamp(turn,-1,1);
        if (digger_->forward==0) digger_->stopped.clear();
        return true;
    }
    bool digger_dig_here() {
        if (!digger_ || !everward::simulation::digger_dig_here(works_,digger_->which)) return false;
        digger_.reset();
        return true;
    }
    bool let_go_digger() {const bool had=digger_.has_value(); digger_.reset(); return had;}
    // Station Modules Mk I (docs/STATION_MODULES_MK1.md): the tug that puts a module in its place, by itself or
    // under the player's hand. Where the player has flown it is never part of a save.
    [[nodiscard]] const std::optional<Tug>& tug() const {return tug_;}
    bool send_tug() {
        if (works_.station.adrift<0 || works_.station.tow_s>=0.0) return false;
        tug_.reset(); works_.station.tow_s=0.0;
        return true;
    }
    bool fly_tug() {
        if (works_.station.adrift<0) return false;
        own_wheel_.reset();
        works_.station.tow_s=-1.0; tug_=Tug{};
        return true;
    }
    bool steer_tug(int along,int across,int out) {
        if (!tug_) return false;
        tug_->push={std::clamp(along,-1,1),std::clamp(across,-1,1),std::clamp(out,-1,1)};
        if (along!=0 || across!=0 || out!=0) tug_->stopped.clear();
        return true;
    }
    bool let_go_tug() {const bool had=tug_.has_value(); tug_.reset(); return had;}
    // Sun Collectors Mk I (docs/SUN_COLLECTORS_MK1.md): whether more are made, and where their light goes.
    [[nodiscard]] std::string collectors_blocker() const {return collectors_wait(works_,collectors_spare_kg(works_,dock_)+collectors_own_kg(works_,own_iron_kg()));}
    bool spin_collectors(bool on) {
        if (works_.station.count(4)==0) return false;
        works_.station.spinning=on;
        return true;
    }
    bool send_light(std::string_view job) {
        if (works_.station.count(4)==0) return false;
        for (std::size_t i=0;i<light_jobs.size();++i) if (light_jobs[i]==job) {works_.station.light=static_cast<int>(i); return true;}
        return false;
    }
    // Star Swarm Mk I (docs/STAR_SWARM_MK1.md): where a seed goes, and what the yards there make.
    bool send_seed(std::string_view stone) {return seed_send(works_.station.swarm,sun_stone(stone));}
    bool order_yards(std::string_view stone,bool copying) {
        for (auto& y:works_.station.swarm.yards)
            if (y.at().id==stone && !y.done() && (!copying || y.yards_kg<yards_most_share*stone_metal_kg(y.at()))) {y.copying=copying; y.finning=false; return true;}
        return false;
    }
    // Star Beam Mk I (docs/STAR_BEAM_MK1.md)
    [[nodiscard]] std::string beam_blocker() const {return !stars_.home() ? "Your mirrors are at your own sun" : everward::simulation::lens_blocker(works_.station.swarm);}
    bool grow_lens() {return beam_blocker().empty() && everward::simulation::lens_begin(works_.station.swarm);}
    // Star Heat Mk I (docs/STAR_HEAT_MK1.md)
    bool order_fins(std::string_view stone) {
        for (auto& y:works_.station.swarm.yards) if (y.at().id==stone && y.can_fin()) {y.finning=true; return true;}
        return false;
    }
    // Great Ships Mk I (docs/GREAT_SHIPS_MK1.md): the form, the sections, and the way home.
    bool send_heart(std::string_view form) {return heart_send(works_.station.great,great_form(form));}
    bool ask_section(int at,std::string_view kind) {return great_ask(works_.station.great,at,great_kind(kind));}
    bool drop_section(int at) {return great_drop(works_.station.great,at);}
    bool great_sets_out(const std::string& name) {return successor_name_ok(name) && great_set_out(works_.station.great,name);}
    bool order_survey(bool on) {
        if (works_.probes.empty()) return false;
        works_.surveying=on;
        return true;
    }
    // Freight Mk I (docs/FREIGHT_MK1.md): there and back between the dock and a place that was visited.
    // The factory's list decides where they go while it works.
    // Build List Mk I (docs/BUILD_LIST_MK1.md)
    bool list_build(std::string_view what) {return dock_.done() && build_list_add(works_,what);}
    bool list_sooner(int i) {return build_list_sooner(works_,i);}
    bool list_drop(int i) {return build_list_drop(works_,i);}
    bool list_work(bool on) {return dock_.done() && build_list_work(works_,on);}
    [[nodiscard]] std::string list_wait() const {return build_list_wait(works_,dock_,own_iron_kg());}
    bool order_freight(int which,int body) {return which>=0 && !works_.factory.working && freight_order(works_,static_cast<std::size_t>(which),body);}
    // Factory Mk I (docs/FACTORY_MK1.md): how many of each to keep, and where the freighters go.
    bool order_factory(std::string_view what,int body,int n) {return factory_order(works_,what,body,n);}
    bool set_factory_working(bool on) {return factory_work(works_,on);}
    // Shipyard Mk I (docs/SHIPYARD_MK1.md): an order waits for its metal; "" calls it off.
    [[nodiscard]] std::string yard_blocker(std::string_view id) const {
        const int part=yard_part(id);
        if (const auto why=everward::simulation::yard_blocker(works_.yard,works_.factory.built,part); !why.empty()) return why;
        if (part==yard_bot && voyage_.home() && ship_ && yard_touch(*ship_).gap_m<0.0) return "Your ship is where the yard will be: move it from behind the dock";
        if (part==yard_bot && legacy_ && yard_touch(legacy_->at).gap_m<0.0) return "Your other body is where the yard will be: move it from behind the dock";
        return {};
    }
    bool order_yard(std::string_view id) {
        if (!id.empty() && !yard_blocker(id).empty()) return false;
        return yard_order(works_.yard,works_.factory.built,id.empty() ? yard_none : yard_part(id));
    }
    [[nodiscard]] std::string yard_waits_for() const {return everward::simulation::yard_waits_for(works_,dock_,own_iron_kg());}
    // Ship design Mk I (docs/SHIP_DESIGN_MK1.md). was: the name it is kept under now, "" for a new one.
    [[nodiscard]] std::string drawing_blocker(const ShipDrawing& d, std::string_view was) const {
        if (!works_.yard.bot) return "The builder bot has to stand first";
        if (!successor_name_ok(d.name)) return "Give it a name of letters and numbers";
        if (const auto why=drawing_refused(d); !why.empty()) return why;
        const auto& all=works_.yard.drawings;
        const auto named=[&](std::string_view n) {return std::any_of(all.begin(),all.end(),[&](const auto& x) {return x.name==n;});};
        if (!was.empty() && !named(was)) return "There is no such drawing";
        if (d.name!=was && named(d.name)) return "Another drawing has that name";
        if (was.empty() && all.size()>=drawings_most) return "The drawer is full: throw one away first";
        return {};
    }
    bool keep_drawing(const ShipDrawing& d, std::string_view was) {
        if (!drawing_blocker(d,was).empty()) return false;
        auto& all=works_.yard.drawings;
        const auto at=std::find_if(all.begin(),all.end(),[&](const auto& x) {return !was.empty() && x.name==was;});
        if (at==all.end()) all.push_back(d); else *at=d;
        return true;
    }
    bool drop_drawing(std::string_view name) {return std::erase_if(works_.yard.drawings,[&](const auto& x) {return x.name==name;})>0;}
    // Lays a kept drawing down in the berth. What is begun is finished.
    [[nodiscard]] std::string ship_blocker(std::string_view name) const {
        const auto& y=works_.yard;
        if (!y.bot) return "The builder bot has to stand first";
        const auto at=std::find_if(y.drawings.begin(),y.drawings.end(),[&](const auto& x) {return x.name==name;});
        if (at==y.drawings.end()) return "Keep the drawing first";
        if (y.berth) return y.berth->drawing.name+" is in the berth";
        if (!y.knows(*at)) return "The yard has not worked out all of its parts yet";
        if (const auto wrong=drawing_faults(*at); !wrong.empty()) return wrong.front().words;
        return {};
    }
    bool begin_ship(std::string_view name) {
        if (!ship_blocker(name).empty()) return false;
        auto& y=works_.yard;
        y.berth=berth_for(*std::find_if(y.drawings.begin(),y.drawings.end(),[&](const auto& x) {return x.name==name;}));
        return true;
    }
    // ---- Swarms (docs/SWARM_MK1.md): made together from one kept drawing.
    [[nodiscard]] std::string swarm_blocker(std::string_view name) const {
        const auto& y=works_.yard;
        if (!y.bot) return "The builder bot has to stand first";
        const auto at=std::find_if(y.drawings.begin(),y.drawings.end(),[&](const auto& x) {return x.name==name;});
        if (at==y.drawings.end()) return "Keep the drawing first";
        if (y.swarm) return "You have a swarm of "+y.swarm->drawing.name+". Melt it down first";
        if (!y.knows(*at)) return "The yard has not worked out all of its parts yet";
        return swarm_refused(*at);
    }
    bool begin_swarm(std::string_view name,int count) {
        if (!swarm_blocker(name).empty()) return false;
        auto& y=works_.yard;
        const auto& d=*std::find_if(y.drawings.begin(),y.drawings.end(),[&](const auto& x) {return x.name==name;});
        if (count<1 || count>swarm_fits(drawing_numbers(d))) return false;
        y.swarm=swarm_for(d,count);
        return true;
    }
    // Their metal goes back to the dock. What is left of their gas blows away.
    bool melt_swarm() {
        auto& y=works_.yard;
        if (!y.swarm || y.swarm->stage!="dock") return false;
        const double iron=y.swarm->iron_kg*y.swarm->share();
        y.swarm.reset();
        iron_back(iron);
        return true;
    }
    // Iron that is no longer in anything goes back to the dock, no more than fits.
    void iron_back(double iron) {
        const double too_much=std::max(0.0,works_.paid_iron_kg-works_.cost_iron_kg());
        works_.paid_iron_kg-=too_much; dock_.iron_kg=std::max(dock_.iron_kg,std::min(dock_.iron_room_kg(),dock_.iron_kg+std::max(0.0,iron-too_much)));
    }
    // ---- Makes and refits (docs/SHIP_MAKES_MK1.md). Why this ship cannot be rebuilt as this drawing, "" when it can.
    [[nodiscard]] std::string refit_blocker(int which,ShipDrawing d) const {
        const auto& y=works_.yard;
        if (which<0 || which>=static_cast<int>(y.ships.size())) return "There is no such ship";
        const auto& s=y.ships[static_cast<std::size_t>(which)]; d.name=s.drawing.name;
        if (y.berth) return y.berth->drawing.name+" is in the berth";
        if (s.towed()) return "The tug is bringing it back";
        if (own_wheel_ || !s.still() || !own_moored(static_cast<std::size_t>(which),own_moored_m)) return "Bring it home first";
        if (const auto why=drawing_refused(d); !why.empty()) return why;
        if (const auto wrong=drawing_faults(d); !wrong.empty()) return wrong.front().words;
        if (!y.knows(d)) return "The yard has not worked out all of its parts yet";
        return d==s.drawing ? "Nothing about it is new" : std::string{};
    }
    [[nodiscard]] bool own_moored(std::size_t i,double within) const {const auto& all=works_.yard.ships; return !all[i].towed() && own_apart_m(all[i].at.position_m,own_mooring(all,i).position_m)<=within;}
    bool refit_ship(int which,ShipDrawing d) {
        if (!refit_blocker(which,d).empty()) return false;
        auto& y=works_.yard; const auto at=y.ships.begin()+which; d.name=at->drawing.name;
        std::vector<std::size_t> row;                  // those that lie behind it move up, and the tug takes them there
        for (auto i=static_cast<std::size_t>(which)+1;i<y.ships.size();++i) if (y.ships[i].still() && own_moored(i,own_moored_m)) row.push_back(i-1);
        auto was=*at; y.ships.erase(at);
        y.berth=berth_for(d,0.0,std::move(was));
        for (const auto i : row) if (!own_moored(i,0.01)) y.ships[i].tow_s=0.0;
        return true;
    }
    [[nodiscard]] std::string swarm_waits_for() const {return everward::simulation::swarm_waits_for(works_,dock_,own_iron_kg());}
    // Why they cannot fly this ring now, "" when they can.
    [[nodiscard]] std::string swarm_ring_blocker(double tilt_deg) const {
        const auto& s=works_.yard.swarm;
        if (!s || !worlds_.there() || s->stage=="dock") return "There is no swarm on board";
        if (s->stage=="back") return "They are on their way back";
        if (!std::isfinite(tilt_deg) || tilt_deg<0.0 || tilt_deg>90.0) return "There is no such ring";
        const auto facts=new_facts(worlds_.at);
        if (s->out()) return swarm_lean_mps(facts,tilt_deg-s->tilt_deg)+swarm_keep_mps(facts)>s->speed_mps() ? "They need what is left in their tanks to come back" : std::string{};
        const double most=swarm_reach_deg(*s,facts);
        if (most<0.0) return s->gas_kg<0.5*s->each.gas_kg ? "Their tanks are too empty" : "Their tanks are too small for this world";
        return std::abs(tilt_deg-swarm_ship_tilt_deg)>most-swarm_ship_tilt_deg+1e-9 ? "Their tanks are too small for so steep a ring" : std::string{};
    }
    // Lets them go into a ring, or leans the ring they are in.
    bool send_swarm(double tilt_deg) {
        if (!swarm_ring_blocker(tilt_deg).empty()) return false;
        auto& s=*works_.yard.swarm; const auto facts=new_facts(worlds_.at);
        swarm_burn(s,s.out() ? swarm_lean_mps(facts,tilt_deg-s.tilt_deg) : swarm_drop_mps(facts,tilt_deg));
        if (!s.out()) s.age_s=0.0;
        s.stage="out"; s.tilt_deg=tilt_deg;
        return true;
    }
    bool call_swarm() {
        auto& s=works_.yard.swarm;
        if (!s || !s->out()) return false;
        swarm_burn(*s,swarm_keep_mps(new_facts(worlds_.at)));
        s->stage="back"; s->left_s=swarm_up_s;
        return true;
    }
    bool call_off_ship() {
        if (!works_.yard.berth || works_.yard.berth->done_s>0.0) return false;
        if (auto& was=works_.yard.berth->was) {
            auto& all=works_.yard.ships; all.push_back(std::move(*was));
            if (!own_moored(all.size()-1,0.01)) all.back().tow_s=0.0;
        }
        works_.yard.berth.reset();
        return true;
    }
    // Own Flight Mk I (docs/SHIP_DESIGN_MK1.md): the player's own ships. which: in the order they left the
    // berth, -1 for the one that is whole and still in it.
    [[nodiscard]] const std::optional<OwnWheel>& own_wheel() const {return own_wheel_;}
    // At another world the ships in the halls of the great ship can be flown, and nothing of home is near.
    [[nodiscard]] bool out_there() const {return carrier() && worlds_.there();}
    [[nodiscard]] bool out_now() const {return std::any_of(works_.yard.ships.begin(),works_.yard.ships.end(),[](const auto& s) {return s.from.has_value();});}
    [[nodiscard]] bool came_along(std::size_t i) const {const auto& s=works_.yard.ships[i]; return out_there() && (s.from || (!s.towed() && great_aboard(works_.station.great,s.at.position_m).ship==works_.station.great.away));}
    [[nodiscard]] std::string out_blocker(int which) const {
        const auto& all=works_.yard.ships;
        if (which<0 || which>=static_cast<int>(all.size())) return "There is no such ship";
        const auto i=static_cast<std::size_t>(which);
        if (!came_along(i)) return "It stayed at home";
        if (worlds_.site>=0 || worlds_.lander!="none") return "Come back up to the great ship first";
        if (out_now()) return "A tug is bringing a ship back into its hall";
        if (all[i].at.gas_kg+out_gas_spare_kg()<own_fill_least*all[i].numbers.gas_kg) return "Its tanks are empty, and there is no gas to spare";
        return {};
    }
    // Out there the gas comes from the probe's own tank.
    [[nodiscard]] double out_gas_spare_kg() const {return ship_gas_spare_kg();}
    // For as long as the nose points at a place on the world below, the ship looks at it.
    // False when the great ship stands in the way. way: toward it, in flight axes.
    bool look_from_own_ship(int site,const Way& way) {
        if (!own_wheel_) return false;
        own_wheel_->look=-1;
        const double n=std::hypot(way[0],way[1],way[2]);
        if (!out_there() || site<0 || site>=static_cast<int>(new_site_count) || !std::isfinite(n) || n<1e-9) return false;
        if (great_hides(works_.station.great,works_.yard.ships[own_wheel_->which].at.position_m,{way[0]/n,way[1]/n,way[2]/n})) return false;
        own_wheel_->look=site;
        return true;
    }
    void advance_out(OwnShip& s) {
        auto& great=works_.station.great;
        if (own_wheel_ && own_wheel_->look>=0 && great_aboard(great,s.at.position_m).ship<0) {
            auto& q=worlds_.worlds[static_cast<std::size_t>(worlds_.at)].sites[static_cast<std::size_t>(own_wheel_->look)];
            q.scanned=std::min(1.0,q.scanned+flight_step_s/look_time_s(s.drawing));
        }
        if (out_far_m(great,s.at.position_m)>great_lost_m) own_wheel_.reset();
    }
    [[nodiscard]] std::string own_ship_blocker(int which) const {
        if (out_there()) return out_blocker(which);
        const auto& y=works_.yard;
        if (which<-1 || which>=static_cast<int>(y.ships.size())) return "There is no such ship";
        if (which<0) {
            if (!y.berth) return "There is no ship in the berth";
            if (!y.berth->ready()) return "It is not whole yet";
            if (y.ships.size()>=own_ships_most) return "You have as many ships out there as you can watch over";
        }
        if (!beside_rock() || !flight_still(*ship_)) return "Be beside the dock, and still";
        const double room=which<0 ? drawing_numbers(y.berth->drawing).gas_kg : y.ships[static_cast<std::size_t>(which)].numbers.gas_kg;
        const double has=which<0 ? (y.berth->was ? std::min(y.berth->was->at.gas_kg,room) : 0.0) : y.ships[static_cast<std::size_t>(which)].at.gas_kg;
        if (which>=0 && y.ships[static_cast<std::size_t>(which)].towed()) return "The tug is bringing it back";
        const double near=which<0 || own_near_hoses(static_cast<std::size_t>(which)) ? own_gas_spare_kg() : 0.0;
        if (has+near<own_fill_least*room) return near>0.0 || which<0 || own_near_hoses(static_cast<std::size_t>(which)) ? "The dock has no gas for it yet" : "Its tanks are empty: have it brought home";
        return {};
    }
    bool fly_own_ship(int which) {
        if (!own_ship_blocker(which).empty()) return false;
        auto& y=works_.yard;
        if (which<0) {
            const auto n=drawing_numbers(y.berth->drawing);
            const auto& was=y.berth->was; const double before=y.cost_iron_kg();
            auto s=own_ship(y.berth->drawing,own_in_berth(y.berth->drawing,n,was ? std::min(was->at.gas_kg,n.gas_kg) : 0.0));
            if (was) { const auto v=ship_next_version(*was,s.drawing); s.major=v[0]; s.minor=v[1]; s.past=ship_history_after(*was); }
            s.since_s=orbit_seconds();
            y.ships.push_back(std::move(s));
            y.berth.reset();
            iron_back(before-y.cost_iron_kg());
            which=static_cast<int>(y.ships.size())-1;
        }
        digger_.reset(); tug_.reset(); flight_command_={};
        if (out_there()) {auto& s=y.ships[static_cast<std::size_t>(which)]; s.from=s.at; s.from->velocity_mps=s.from->rate_rps={};}
        own_wheel_=OwnWheel{}; own_wheel_->which=static_cast<std::size_t>(which);
        fill_own_ship();
        return true;
    }
    bool steer_own_ship(const FlightCommand& c) {
        if (!own_wheel_) return false;
        own_wheel_->command=c;
        return true;
    }
    // What the dock can spare goes into the tanks of the ship at hand. Returns how much.
    double fill_own_ship() {
        if (!own_wheel_ || !own_near_hoses(own_wheel_->which)) return 0.0;
        auto& s=works_.yard.ships[own_wheel_->which];
        if (out_there()) {
            const double kg=std::clamp(s.numbers.gas_kg-s.at.gas_kg,0.0,out_gas_spare_kg());
            if (kg>0.0) {runtime_.consume_stored_material_kg(propellant_lot,kg); works_.yard.lent_kg+=kg; s.at.gas_kg=std::min(s.numbers.gas_kg,s.at.gas_kg+kg); ship_->gas_kg=free_flight_->gas_kg=inventory_kg(propellant_lot);}
            return kg;
        }
        const double kg=std::clamp(s.numbers.gas_kg-s.at.gas_kg,0.0,own_gas_spare_kg());
        dock_.gas_kg-=kg; s.at.gas_kg=std::min(s.numbers.gas_kg,s.at.gas_kg+kg); works_.yard.tanked_kg+=kg;
        return kg;
    }
    bool start_trial(bool on) {
        if (!own_wheel_ || out_there()) return false;
        own_wheel_->gate=on ? 0 : -1; own_wheel_->passed=0; own_wheel_->trial_s=0.0;
        return true;
    }
    // In a hall of a great ship its arms take hold, and its hoses fill the tanks. The player stays at the
    // controls: a push or a turn, and the arms open.
    bool hold_own_ship() {
        if (!own_wheel_ || own_wheel_->held) return false;
        auto& s=works_.yard.ships[own_wheel_->which];
        const auto hall=great_aboard(works_.station.great,s.at.position_m);
        if (hall.ship<0 || !slow_for_arms(s.at) || (out_there() && hall.ship!=works_.station.great.away)) return false;
        s.at.velocity_mps=s.at.rate_rps={};
        own_wheel_->held=true; own_wheel_->command={};
        fill_own_ship();
        auto& big=works_.station.great.ships[static_cast<std::size_t>(hall.ship)];
        big.visited=big.landed=true;
        return true;
    }
    bool let_go_own_ship() {const bool had=own_wheel_.has_value(); own_wheel_.reset(); return had;}
    bool tow_own_ship(int which) {
        auto& all=works_.yard.ships;
        if (which<0 || which>=static_cast<int>(all.size()) || all[static_cast<std::size_t>(which)].towed()) return false;
        if (!worlds_.home() && !all[static_cast<std::size_t>(which)].from) return false;      // no tug of home reaches that far
        if (own_wheel_ && own_wheel_->which==static_cast<std::size_t>(which)) own_wheel_.reset();
        auto& s=all[static_cast<std::size_t>(which)];
        s.at.velocity_mps=s.at.rate_rps={}; s.tow_s=0.0;
        return true;
    }
    [[nodiscard]] double own_gas_spare_kg() const {return std::max(0.0,dock_.gas_kg-freight_keep_gas_kg(works_,dock_));}
    [[nodiscard]] bool own_near_hoses(std::size_t which) const {if (out_there()) return came_along(which) && great_beside(works_.station.great,works_.yard.ships[which].at.position_m,true)==works_.station.great.away; return own_at_hoses(works_.yard.ships,which,rock_centre_m) || great_beside(works_.station.great,works_.yard.ships[which].at.position_m,true)>=0;}
    [[nodiscard]] std::string berth_waits_for() const {return everward::simulation::berth_waits_for(works_,dock_,own_iron_kg());}
    bool name_yard_ship(std::string_view name) {
        if (!works_.yard.bot || !successor_name_ok(name)) return false;
        works_.yard.name=name;
        return true;
    }
    // First Successor Mk I (docs/FIRST_SUCCESSOR_MK1.md): designed, built by the dock, woken, let go.
    [[nodiscard]] double own_iron_kg() const {return beside_rock() ? std::max(0.0,iron_kg()) : 0.0;}
    [[nodiscard]] double own_gas_kg() const {return beside_rock() ? std::max(0.0,inventory_kg(propellant_lot)-works_leave_gas_kg) : 0.0;}
    bool design_successor(std::string_view better,std::string_view task,std::string_view name,std::string_view design={}) {return dock_.done() && successor_begin(works_,better,task,name,design,version());}
    // The design of the body the player is in; the wreck is 1.
    [[nodiscard]] int version() const {return in_new_body() ? works_.body.version : 1;}
    [[nodiscard]] std::string successor_waits_for() const {return successor_wait(works_,dock_,own_iron_kg());}
    [[nodiscard]] std::string wake_blocker() const {return successor_wake_blocker(works_,dock_,own_gas_kg());}
    bool wake_successor() {
        const auto woke=successor_wake(works_,dock_,own_gas_kg());
        if (woke.gas_kg>0.0) {
            runtime_.consume_stored_material_kg(propellant_lot,std::min(woke.gas_kg,inventory_kg(propellant_lot)));
            free_flight_->gas_kg=inventory_kg(propellant_lot);
        }
        return woke.ok;
    }
    bool release_successor() {return successor_release(works_);}
    // Far Family Mk I (docs/FAR_FAMILY_MK1.md): those who left write home, and can be asked things.
    std::string tell_child(int which,std::string_view what) {return far_tell(works_.family,which,what);}
    bool read_letter(int which) {return far_read(works_.family,which);}
    // Change of Body Mk I (docs/CHANGE_OF_BODY_MK1.md): the player moves into the one in the ring.
    [[nodiscard]] const std::optional<LegacyBody>& legacy() const {return legacy_;}
    [[nodiscard]] std::string body_blocker() const {
        if (const auto why=everward::simulation::body_blocker(works_,dock_,own_gas_kg()); !why.empty()) return why;
        if (!beside_rock() || !flight_still(*ship_)) return "Be beside the dock, and still";
        if (voyage_.plotted()) return "Forget the road first";
        if (hauler_.ordered || hauler_.state!="docked" || hauler_.hold_kg>0.0) return "Call the hauler home first";
        return {};
    }
    bool move_in() {
        if (!body_blocker().empty()) return false;
        const auto took=body_take(works_,dock_,own_gas_kg());
        const double tank=inventory_kg(propellant_lot);
        legacy_=LegacyBody{*ship_,tank-took.gas_kg,true};
        legacy_->at.velocity_mps=legacy_->at.rate_rps={}; legacy_->at.gas_kg=0.0;
        ship_=body_in_ring(successor_gas_kg);
        if (tank>successor_gas_kg) runtime_.consume_stored_material_kg(propellant_lot,tank-successor_gas_kg);
        else runtime_.add_stored_material_kg(successor_gas_kg-tank,propellant_lot);
        ship_->gas_kg=free_flight_->gas_kg=inventory_kg(propellant_lot);
        flight_command_={};
        return true;
    }
    // And from then on between the two, as often as the player likes.
    [[nodiscard]] bool in_new_body() const {return legacy_ && !legacy_->first;}
    [[nodiscard]] std::string switch_blocker() const {
        if (!legacy_) return "You have only the one body";
        if (!ship_ || !voyage_.home() || !ship_home()) return "Fly home first";
        if (towing()) return "The hauler has the probe in tow";
        if (voyage_.plotted()) return "Forget the road first";
        if (!slow_enough_to_leave(*ship_)) return "Hold still first";
        if (in_ring(*ship_)) return "Fly out of the ring first";
        if (hauler_.ordered || hauler_.state!="docked" || hauler_.hold_kg>0.0) return "Call the hauler home first";
        return {};
    }
    bool switch_body() {
        if (!switch_blocker().empty()) return false;
        const double tank=inventory_kg(propellant_lot), other=legacy_->gas_kg;
        std::swap(*ship_,legacy_->at);
        legacy_->at.velocity_mps=legacy_->at.rate_rps={}; legacy_->at.gas_kg=0.0;
        legacy_->gas_kg=tank; legacy_->first=!legacy_->first;
        if (tank>other) runtime_.consume_stored_material_kg(propellant_lot,tank-other);
        else runtime_.add_stored_material_kg(other-tank,propellant_lot);
        ship_->gas_kg=free_flight_->gas_kg=inventory_kg(propellant_lot);
        flight_command_={}; digger_.reset(); tug_.reset(); own_wheel_.reset();
        return true;
    }
    bool order_legacy(bool digs) {
        if (!legacy_) return false;
        legacy_->digs=digs;
        return true;
    }
    // Of the body the player is in.
    [[nodiscard]] double ship_tank_kg() const {return in_new_body() ? successor_gas_kg : launch_tank_kg;}
    [[nodiscard]] double rock_hold_kg() const {return in_new_body() ? body_rock_hold_kg(works_.body.better) : hauler_hold_kg;}
    // Voyage Mk I (docs/VOYAGE_MK1.md): the whole probe goes to what its survey probes found.
    [[nodiscard]] const Voyage& voyage() const {return voyage_;}
    [[nodiscard]] double voyage_orbit_mps() const {return departure_ ? departure_->plan.orbit_mps : 0.0;}
    [[nodiscard]] std::string voyage_blocker(int to) const {
        if (!ship_) return "Only the whole probe goes that far";
        if (!ship_home()) return "The ship is not at the dock";
        const bool idle=!hauler_.ordered && hauler_.state=="docked" && hauler_.hold_kg<=0.0;
        return everward::simulation::voyage_blocker(voyage_,works_,to,inventory_kg(propellant_lot),whole_dry_kg(),voyage_orbit_mps(),idle,way_exhaust_mps());
    }
    // side: from the middle of the goal to where the ship will stand.
    bool plot_voyage(int to,std::array<double,3> side) {
        const double n=std::hypot(side[0],side[1],side[2]);
        if (!voyage_blocker(to).empty() || !std::isfinite(n) || n<1e-6) return false;
        for (auto& x:side) x/=n;
        const bool found=place_found();
        std::array<double,3> away=ship_->position_m;
        for (std::size_t i=0;i<3;++i) away[i]-=rock_centre_m[i];
        voyage_.road=voyage_road(voyage_.at,to,away); voyage_.side=side; voyage_.to=to; voyage_.reached=found;
        return true;
    }
    bool forget_voyage() {
        if (!voyage_.plotted() || voyage_.under_way()) return false;
        const bool found=place_found();
        voyage_.to=voyage_nowhere; voyage_.reached=found;
        return true;
    }
    // Two ships nobody here built (docs/OLD_WRECKS_MK1.md).
    [[nodiscard]] const OldWrecks& wrecks() const {return wrecks_;}
    [[nodiscard]] const WreckLamp& wreck_lamp() const {return wreck_lamp_;}
    [[nodiscard]] bool at_wrecks() const {return ship_ && world_.home() && voyage_.at==wreck_place && !voyage_.under_way();}
    [[nodiscard]] int wreck_in_view() const {return at_wrecks() ? wreck_looked_at(*ship_) : -1;}
    // Floating Ring Mk I (docs/FLOATING_RING_MK1.md): what the pale one knew, round the player's own engine.
    [[nodiscard]] std::string ring_blocker() const {
        if (wrecks_.ring.asked) return "You have ordered it already";
        if (!ship_ || !works_.engine) return "It needs a main engine that burns";
        if (!wrecks_.knows_ring()) return "You do not know yet how they did it";
        return {};
    }
    bool ask_ring() {if (!ring_blocker().empty()) return false; wrecks_.ring.asked=true; return true;}
    [[nodiscard]] bool ring_holds() const {return ring_holds_;}
    [[nodiscard]] double ring_iron_have_kg() const {return std::max(0.0,iron_kg())+(ship_home() && beside_rock() ? dock_.iron_kg : 0.0);}
    // What the computer plans a way with. It counts on the ring once that has held.
    [[nodiscard]] double way_exhaust_mps() const {return ship_craft().exhaust_mps*(wrecks_.ring.proven() && !wrecks_.ring.dropped ? ring_way_gain : 1.0);}
    // To another world it turns round and lets the main engine do both burns, in pulses, so that the ring keeps cool.
    [[nodiscard]] double crossing_exhaust_mps() const {return ship_craft().exhaust_mps*(wrecks_.ring.proven() ? ring_gain : 1.0);}
    bool flash_at_wreck() {return at_wrecks() && wreck_flash(wreck_lamp_,wrecks_,wreck_in_view());}
    [[nodiscard]] double voyage_brake_left_s() const {return voyage_.under_way() ? voyage_brake_s(voyage_,voyage_orbit_mps(),whole_dry_kg()+inventory_kg(propellant_lot)) : 0.0;}
    // Too little gas to get home: the dock sends some after it.
    [[nodiscard]] bool stranded() const {
        return ship_ && !voyage_.home() && !voyage_.under_way()
            && inventory_kg(propellant_lot)<voyage_need_kg(voyage_.at,-1,voyage_orbit_mps(),whole_dry_kg()+inventory_kg(propellant_lot),way_exhaust_mps());
    }
    bool call_relief() {
        if (!stranded() || voyage_.relief_s>0.0) return false;
        voyage_.relief_s=survey_way_s(-1,voyage_.at);
        return true;
    }
    // Living World Mk I (docs/LIVING_WORLD_MK1.md): a planet with life, on its own road round the sun.
    [[nodiscard]] const LivingWorld& living_world() const {return world_;}
    [[nodiscard]] const WorldNow& world_now() const {return world_now_;}
    [[nodiscard]] double world_time_s() const {return static_cast<double>(runtime_.tick())/SimulationClock::TicksPerSecond;}
    // The rover stops for a save; it is never kept half way along a drive.
    [[nodiscard]] LivingWorld living_world_saved() const {auto w=world_; w.rover.mps=0.0; return w;}
    // Somebody has to point it out: the first child does, and it is seen from then on.
    [[nodiscard]] bool world_in_sight() const {return ship_ && works_.engine && dock_.done() && (world_.any() || works_.family.light_told());}
    [[nodiscard]] double world_gas_kg() const {return world_need_kg(whole_dry_kg()+inventory_kg(propellant_lot),crossing_exhaust_mps(),world_.burn_mps());}
    [[nodiscard]] double world_iron_kg() const {return std::max(0.0,iron_kg())+(stars_.home() ? dock_.iron_kg : 0.0);}
    bool read_world_light(bool on) {
        if (on && (!world_in_sight() || !ship_home() || world_.read())) return false;
        world_looking_=on;
        return true;
    }
    [[nodiscard]] bool reading_world_light() const {return world_looking_;}
    [[nodiscard]] std::string world_blocker() const {
        if (!world_in_sight()) return "Nobody has seen that place yet";
        if (world_.stage=="out" || world_.stage=="back" || !worlds_.home()) return "The ship is on its way";
        if (!stars_.home()) return "That world goes round your own sun";
        if (world_.there()) return world_.lander=="falling" ? "The lander is on its way down" : std::string{};
        if (!world_.read()) return "Read its light first";
        if (voyage_.home() && voyage_.plotted()) return "Forget the road first";
        if (hauler_.ordered || hauler_.state!="docked" || hauler_.hold_kg>0.0) return "Call the hauler home first";
        // The computer takes the ship out and brings it back to where it lay, so resting against the dock is near enough.
        if (!beside_rock() || !slow_enough_to_leave(*ship_)) return "Be beside the dock, and still";
        if (inventory_kg(propellant_lot)+1e-9<world_gas_kg()) return "It takes "+std::to_string(static_cast<int>(std::ceil(world_gas_kg())))+" kg of gas there and back, and there are "+std::to_string(static_cast<int>(inventory_kg(propellant_lot)))+" kg on board";
        if (world_.lander=="none" && world_iron_kg()+1e-9<world_lander_iron_kg) return "The lander takes "+std::to_string(static_cast<int>(world_lander_iron_kg))+" kg of iron, and there are "+std::to_string(static_cast<int>(world_iron_kg()))+" kg";
        return {};
    }
    // Out, or home again: the same burn either way.
    bool cross_to_world() {
        if (!world_blocker().empty()) return false;
        const double tank=inventory_kg(propellant_lot);
        const double burn=std::min(tank,world_burn_kg(world_.burn_mps(),whole_dry_kg()+tank,crossing_exhaust_mps()));
        if (world_.home() && world_.lander=="none") {
            world_.paid_dock_kg=std::min(world_lander_iron_kg,dock_.iron_kg); world_.paid_own_kg=world_lander_iron_kg-world_.paid_dock_kg;
            dock_.iron_kg-=world_.paid_dock_kg;
            world_.lander="aboard";
        }
        if (world_.lander=="waiting") world_.lander="aboard";
        world_.body={}; world_.stage=world_.home() ? "out" : "back"; world_.left_s=world_way_s; world_.rover.mps=0.0;
        runtime_.consume_stored_material_kg(propellant_lot,burn);
        ship_->gas_kg=free_flight_->gas_kg=inventory_kg(propellant_lot);
        ship_->velocity_mps=ship_->rate_rps={}; flight_command_={}; world_eye_={}; world_now_={}; world_looking_=false; digger_.reset(); tug_.reset(); own_wheel_.reset();
        return true;
    }
    bool drop_world_lander(bool on) {
        if (!world_.there() || world_.lander!=(on ? "aboard" : "waiting")) return false;
        world_.lander=on ? "waiting" : "aboard";
        return true;
    }
    bool name_world(const std::string& name) {
        if (world_.crossings<1 || (!name.empty() && !world_name_ok(name))) return false;
        world_.name=name;
        return true;
    }
    // Where the player looks from and what the wheels are told. Never saved.
    void set_world_eye(const WorldEye& eye) {
        world_eye_=eye;
        for (double* x:{&world_eye_.forward,&world_eye_.turn,&world_eye_.yaw,&world_eye_.tip,&world_eye_.rise}) if (!std::isfinite(*x)) *x=0.0;
        world_eye_.zoom=std::isfinite(eye.zoom) ? std::clamp(eye.zoom,1.0,8.0) : 1.0;
    }
    bool build_world_idea(const std::string& id) {return world_ask_v1(world_,id);}
    bool build_world_body(int kind) {return world_ask_body_v1(world_,kind);}
    bool be_world_body(int kind) {return world_be_v1(world_,world_now_,kind);}
    bool say_as_body() {return body_say_v1(world_.body,world_now_.body);}
    [[nodiscard]] double stern_fan_now_w() const {return stern_fan_peak_w*(world_.made(4) ? 1.25 : 1.0);}
    // What the ship makes for itself of what it learned there: with its own iron, and the dock's when it lies beside it.
    void make_world_ideas() {
        const bool could=world_.made(4);
        dock_.iron_kg-=world_ship_ideas_v1(world_,std::max(0.0,iron_kg()),ship_home() && beside_rock() ? dock_.iron_kg : 0.0,flight_step_s);
        if (!could && world_.made(4) && docked()) runtime_.set_stern_fan_w(stern_fan_now_w());
    }
    bool light_world_lamp(bool on) {if (!world_.landed()) return false; world_.rover.lamp=on; return true;}
    // New Worlds Mk I (docs/NEW_WORLDS_MK1.md): made by rules from one seed, found in the sky, gone to.
    [[nodiscard]] bool ship_home() const {return world_.home() && worlds_.home() && stars_.home();}
    [[nodiscard]] const NewWorlds& new_worlds() const {return worlds_;}
    [[nodiscard]] const NewNow& new_now() const {return new_now_;}
    [[nodiscard]] NewWorlds new_worlds_saved() const {auto w=worlds_; for (auto& x:w.worlds) for (auto& s:x.sites) s.rover.mps=0.0; return w;}
    [[nodiscard]] bool sky_open() const {return ship_ && works_.engine && dock_.done();}
    [[nodiscard]] std::string sky_blocker() const {
        if (!sky_open()) return "The eye needs the quiet beside a finished dock, and the ship its main engine";
        if (!near_sun() || !voyage_.home()) return "Fly home first";
        if (worlds_.any() && worlds_.found>=new_worlds_most(worlds_.seed)) return "Nothing else moves that this eye can see";
        return {};
    }
    // The first look settles what is out there, for this game and for good.
    bool open_sky() {
        if (!sky_blocker().empty()) return false;
        if (!worlds_.any()) {
            std::uint64_t s=static_cast<std::uint64_t>(universe_seed_); astronomy::catalog_detail::absorb(s,static_cast<std::uint64_t>(runtime_.tick()));
            worlds_.seed=static_cast<std::int64_t>(s>>12)+1;
        }
        return true;
    }
    bool mark_sky(double x,double y) {
        if (!worlds_.any() || !sky_blocker().empty() || !std::isfinite(x) || !std::isfinite(y) || !new_sky_hit(new_sky_plate(worlds_.seed,worlds_.found),x,y)) return false;
        ++worlds_.found;
        return true;
    }
    [[nodiscard]] NewWorldFacts new_facts(int i) const {return warm_facts(new_world_facts(worlds_.seed,static_cast<std::size_t>(i)),worlds_.worlds[static_cast<std::size_t>(i)].warm);}
    [[nodiscard]] double new_gas_kg(int i) const {return world_need_kg(whole_dry_kg()+inventory_kg(propellant_lot),crossing_exhaust_mps(),new_burn_mps(new_facts(i),world_.made(5)));}
    // Who goes: -1 the probe by itself, or a great ship with the probe and your other ships in its halls.
    [[nodiscard]] const GreatShip* carrier() const {const auto& y=works_.station.great; return y.away<0 ? nullptr : &y.ships[static_cast<std::size_t>(y.away)];}
    [[nodiscard]] double new_trip_s(int i,int big) const {return new_way_s(new_facts(i))*(big<0 ? 1.0 : great_slower(works_.station.great.ships[static_cast<std::size_t>(big)]));}
    [[nodiscard]] int ships_in_halls(int big) const {const auto& y=works_.station.great; return static_cast<int>(std::count_if(works_.yard.ships.begin(),works_.yard.ships.end(),[&](const auto& s) {return !s.towed() && great_aboard(y,s.at.position_m).ship==big;}));}
    [[nodiscard]] std::string carry_blocker(int big) const {
        const auto& y=works_.station.great;
        if (big<0 || big>=static_cast<int>(y.ships.size()) || !y.ships[static_cast<std::size_t>(big)].home()) return "That ship is not here";
        if (!stars_.home()) return "The great ships wait at home";
        if (!y.ships[static_cast<std::size_t>(big)].landed) return "Set a ship of yours down in one of its halls first";
        for (const auto& s : works_.yard.ships)
            if (!s.towed() && great_aboard(y,s.at.position_m).ship<0 && own_apart_m(s.at.position_m,great_berth(static_cast<std::size_t>(big)).at)<great_tip_m+great_near_m) return "One of your ships floats close to it. Bring it into a hall, or home";
        return {};
    }
    // One for the probe and one for each ship in the halls, as long as there is a place without a rover.
    [[nodiscard]] int landers_wanted(int i,int big) const {
        int open=0;
        for (const auto& s : worlds_.worlds[static_cast<std::size_t>(i)].sites) open+=!s.down;
        return big<0 ? 1 : std::max(1,std::min(open,1+ships_in_halls(big)));
    }
    [[nodiscard]] std::string new_blocker(int i,int big=-1) const {
        if (!worlds_.any() || i<0 || i>=worlds_.found) return "Nobody has seen that place yet";
        if (!near_sun() && !worlds_.there()) return "The ship is on its way";
        if (worlds_.there() && worlds_.at==i && works_.yard.swarm && works_.yard.swarm->away()) return "Call the swarm back first";
        if (worlds_.there() && out_now()) return "Bring your ship back into its hall first";
        if (worlds_.there()) return worlds_.at!=i ? "Fly home first" : worlds_.lander=="falling" ? "The lander is on its way down" : std::string{};
        if (stars_.home()) {   // beside another sun there is no dock, no hauler and no road
            if (voyage_.home() && voyage_.plotted()) return "Forget the road first";
            if (hauler_.ordered || hauler_.state!="docked" || hauler_.hold_kg>0.0) return "Call the hauler home first";
            if (!beside_rock() || !slow_enough_to_leave(*ship_)) return "Be beside the dock, and still";
        }
        if (big>=0) {if (auto why=carry_blocker(big); !why.empty()) return why;}
        else if (inventory_kg(propellant_lot)+1e-9<new_gas_kg(i)) return "It takes "+std::to_string(static_cast<int>(std::ceil(new_gas_kg(i))))+" kg of gas there and back, and there are "+std::to_string(static_cast<int>(inventory_kg(propellant_lot)))+" kg on board";
        if (worlds_.aboard==0 && world_iron_kg()+1e-9<new_lander_iron_kg) return "The lander takes "+std::to_string(static_cast<int>(new_lander_iron_kg))+" kg of iron, and there are "+std::to_string(static_cast<int>(world_iron_kg()))+" kg";
        return {};
    }
    // Out to it, or home again when the ship is there.
    bool cross_to_new(int i,int big=-1) {
        if (!new_blocker(i,big).empty()) return false;
        auto& great=works_.station.great;
        if (worlds_.home()) great.away=std::max(-1,big);
        const double tank=inventory_kg(propellant_lot); const auto facts=new_facts(i);
        const double burn=great.away>=0 ? 0.0 : std::min(tank,world_burn_kg(new_burn_mps(facts,world_.made(5)),whole_dry_kg()+tank,crossing_exhaust_mps()));
        if (worlds_.home()) for (int want=landers_wanted(i,great.away); worlds_.aboard<want && world_iron_kg()+1e-9>=new_lander_iron_kg;) {
            const double from_dock=stars_.home() ? std::min(new_lander_iron_kg,dock_.iron_kg) : 0.0;
            dock_.iron_kg-=from_dock; worlds_.paid_dock_kg+=from_dock; worlds_.paid_own_kg+=new_lander_iron_kg-from_dock; ++worlds_.aboard;
        }
        if (worlds_.lander=="waiting") {worlds_.lander="none"; ++worlds_.aboard;}
        for (auto& w:worlds_.worlds) for (auto& s:w.sites) {s.rover.mps=s.sea.diver.mps=0.0; s.sea.diver.in=false;}
        if (ship_home() && works_.yard.swarm && works_.yard.swarm->ready()) works_.yard.swarm->stage="aboard";
        worlds_.stage=worlds_.home() ? "out" : "back"; worlds_.at=i; worlds_.site=-1; worlds_.left_s=new_trip_s(i,great.away);
        if (great.away>=0) for (auto& s:works_.yard.ships) if (!s.towed() && great_aboard(great,s.at.position_m).ship==great.away) s.at.velocity_mps=s.at.rate_rps={};
        if (burn>0.0) runtime_.consume_stored_material_kg(propellant_lot,burn);
        ship_->gas_kg=free_flight_->gas_kg=inventory_kg(propellant_lot);
        ship_->velocity_mps=ship_->rate_rps={}; flight_command_={}; new_eye_={}; new_now_={}; world_looking_=false; digger_.reset(); tug_.reset(); own_wheel_.reset();
        return true;
    }
    // Down to one of its places: with a lander, or back into the rover that stands there.
    [[nodiscard]] std::string new_site_blocker(int site) const {
        if (!worlds_.there()) return "The ship is not there";
        if (site<0 || site>=static_cast<int>(new_site_count)) return "There is no such place";
        if (worlds_.lander!="none") return worlds_.lander=="falling" ? "The lander is on its way down" : "A lander waits for the light already";
        if (worlds_.worlds[static_cast<std::size_t>(worlds_.at)].sites[static_cast<std::size_t>(site)].down || worlds_.aboard>0) return {};
        if (std::max(0.0,iron_kg())+1e-9<new_lander_iron_kg) return "Another lander takes "+std::to_string(static_cast<int>(new_lander_iron_kg))+" kg of iron, and the ship carries "+std::to_string(static_cast<int>(std::max(0.0,iron_kg())))+" kg";
        return {};
    }
    bool go_to_new_site(int site) {
        if (!new_site_blocker(site).empty()) return false;
        auto& w=worlds_.worlds[static_cast<std::size_t>(worlds_.at)];
        if (worlds_.site>=0) w.sites[static_cast<std::size_t>(worlds_.site)].rover.mps=0.0;
        worlds_.site=site; new_now_={}; new_eye_={}; own_wheel_.reset();
        if (w.sites[static_cast<std::size_t>(site)].down) return true;
        if (worlds_.aboard>0) --worlds_.aboard; else worlds_.paid_own_kg+=new_lander_iron_kg;
        worlds_.lander="waiting";
        return true;
    }
    bool hold_new_lander() {
        if (worlds_.lander!="waiting") return false;
        // One made here goes into the hold where the other was.
        if (worlds_.aboard>0) return false;
        worlds_.lander="none"; worlds_.aboard=1; worlds_.site=-1;
        return true;
    }
    // Up to the ship again; the rover stays where it stands.
    bool leave_new_site() {
        if (!worlds_.down()) return false;
        auto& s=worlds_.worlds[static_cast<std::size_t>(worlds_.at)].sites[static_cast<std::size_t>(worlds_.site)];
        s.rover.mps=s.sea.diver.mps=0.0; s.sea.diver.in=false;
        worlds_.site=-1; new_now_={}; new_eye_={};
        return true;
    }
    bool name_new_world(int i,const std::string& name) {
        if (i<0 || i>=worlds_.found || worlds_.worlds[static_cast<std::size_t>(i)].visits<1 || (!name.empty() && !world_name_ok(name))) return false;
        worlds_.worlds[static_cast<std::size_t>(i)].name=name;
        return true;
    }
    // Other Stars Mk I (docs/OTHER_STARS_MK1.md): the ship crosses to other suns on light, asleep.
    [[nodiscard]] const StarWay& stars() const {return stars_;}
    // One count, over the worlds of every sun there is a chart of.
    template <class F> [[nodiscard]] int all_worlds(F count) const {
        // A system is either put away or the one the ship is at, never both.
        int n=static_cast<int>(std::invoke(count,worlds_))+static_cast<int>(std::invoke(count,stars_.ours));
        for (const auto& s:stars_.stars) n+=static_cast<int>(std::invoke(count,s.worlds));
        return n;
    }
    [[nodiscard]] std::int64_t star_sky() const {return star_universe(stars_,worlds_);}
    [[nodiscard]] bool near_sun() const {return world_.home() && worlds_.home() && !stars_.asleep();}   // the ship floats free, by ours or another
    [[nodiscard]] bool stars_open() const {return sky_open() && (stars_.any() || all_worlds(&NewWorlds::landed)>0);}
    [[nodiscard]] std::string star_watch_blocker() const {
        if (!stars_open()) return "Land on a world of your own sun first";
        if (!near_sun() || (stars_.home() && !voyage_.home())) return "The eye has to be still for so long a look";
        return {};
    }
    // The player says: folded so, the dips lie on each other.
    bool mark_star(const astronomy::Coordinate& sector,unsigned slot,double times) {
        if (!star_watch_blocker().empty()) return false;
        const auto s=star_of(star_sky(),sector,slot);
        if (!s) return false;
        int i=star_index(stars_,sector,slot);
        const int dips=i<0 ? 0 : stars_.stars[static_cast<std::size_t>(i)].dips;
        if ((i>=0 && stars_.stars[static_cast<std::size_t>(i)].visits>0) || !star_folds(*s,dips,times)) return false;
        if (i<0) {
            if (stars_.stars.size()>=stars_most) return false;
            stars_.stars.push_back({sector,slot,0,0,{},{},0.0}); i=static_cast<int>(stars_.stars.size())-1;
        }
        ++stars_.stars[static_cast<std::size_t>(i)].dips;
        return true;
    }
    [[nodiscard]] std::string sail_blocker() const {
        if (stars_.sail_done()) return "The sail is ready";
        if (!stars_open() || stars_.stars.empty()) return "Find a world in the light of another star first";
        if (!ship_home() || !beside_rock()) return "Be beside the dock";
        if (world_iron_kg()+1e-9<sail_part_kg) return "A petal takes "+std::to_string(static_cast<int>(sail_part_kg))+" kg of iron, and there are "+std::to_string(static_cast<int>(world_iron_kg()))+" kg";
        return {};
    }
    bool make_sail_part() {
        if (!sail_blocker().empty()) return false;
        const double from_dock=std::min(sail_part_kg,dock_.iron_kg);
        dock_.iron_kg-=from_dock; stars_.sail_dock_kg+=from_dock; stars_.sail_own_kg+=sail_part_kg-from_dock; ++stars_.sail;
        return true;
    }
    // to: one of the stars that were watched, or -1 for ours.
    [[nodiscard]] std::string star_blocker(int to) const {
        if (stars_.asleep()) return "The ship is on its way";
        if (to<-1 || to>=static_cast<int>(stars_.stars.size())) return "Watch its light first, to know that there is a world";
        if (to==stars_.at) return "You are there";
        if (!near_sun()) return "Come back to the ship and away from this world first";
        if (!stars_.sail_done()) return "The sail has "+std::to_string(stars_.sail)+" of "+std::to_string(sail_parts)+" petals";
        if (to>=0 && stars_.at>=0 && star_gap_ly(star_sky(),stars_,stars_.at,to)>star_reach_ly) return "Too far for this sail. Go by a star between";
        if (to>=0 && star_gap_ly(star_sky(),stars_,stars_.at,to)>star_reach(beam_rings())) return "Too far for this sail. Go by a star between";
        if (stars_.home()) {
            if (!voyage_.home()) return "Fly home first";
            if (voyage_.plotted()) return "Forget the road first";
            if (hauler_.ordered || hauler_.state!="docked" || hauler_.hold_kg>0.0) return "Call the hauler home first";
            if (!beside_rock() || !slow_enough_to_leave(*ship_)) return "Be beside the dock, and still";
        }
        return {};
    }
    // How fast the sail would be now, as a share of the speed of light. Whatever pushes it harder goes in here.
    // The lens stands at our own sun: it helps on every way that begins or ends there.
    [[nodiscard]] int beam_rings() const {return works_.station.swarm.lens;}
    [[nodiscard]] double sail_share(int to) const {return stars_.at<0 || to<0 ? beam_sail_share(beam_rings()) : sail_light_share;}
    bool cross_to_star(int to) {
        if (!star_blocker(to).empty()) return false;
        star_leave(stars_,worlds_,to,star_gap_ly(star_sky(),stars_,stars_.at,to),sail_share(to));
        ship_->velocity_mps=ship_->rate_rps={}; flight_command_={}; new_eye_={}; new_now_={}; world_looking_=false; digger_.reset(); tug_.reset(); own_wheel_.reset();
        return true;
    }
    bool name_star(int i,const std::string& name) {
        if (i<0 || i>=static_cast<int>(stars_.stars.size()) || stars_.stars[static_cast<std::size_t>(i)].visits<1 || (!name.empty() && !world_name_ok(name))) return false;
        stars_.stars[static_cast<std::size_t>(i)].name=name;
        return true;
    }
    // What the tank should hold there: enough for the farthest world that was found, there and back.
    [[nodiscard]] double star_gas_want_kg() const {double v=0.0; for (int i=0;i<worlds_.found;++i) v=std::max(v,new_gas_kg(i)); return 1.1*v;}
    // No dock out there. A stone of ice and iron beside the ship gives what the next trip takes.
    void gather_at_star() {
        if (stars_.at<0 || !near_sun()) return;
        if (const double iron=std::max(0.0,iron_kg()); iron<star_iron_most_kg) stars_.stone_kg+=std::min(star_iron_most_kg-iron,star_iron_kgps*flight_step_s);
        if (worlds_.found>0) if (const double want=star_gas_want_kg(),have=inventory_kg(propellant_lot); have<want) runtime_.add_stored_material_kg(std::min(want-have,want/star_gas_s*flight_step_s),propellant_lot);
    }
    // Growing Mk I (docs/GROWING_MK1.md): what the living world taught, and what is done with it here.
    [[nodiscard]] std::string seed_blocker(int seed) const {   // empty: the player knows how to write it
        const auto read=[&](std::size_t k) {return world_.readings[k]>=world_read_s;};
        switch (seed) {
            case seed_crust: return read(1) ? "" : "Read the sea of the living world: everything there began in it";
            case seed_moss: return read(2) ? "" : "Read the leaves on the living world";
            case seed_grass: return !read(2) ? "Read the leaves on the living world" : world_.seasons[0] || world_.seasons[1] ? "" : "See spring or summer on the living world, to learn when grass wakes";
            case seed_parasol: return !read(2) ? "Read the leaves on the living world" : world_.seasons[2] ? "" : "See an autumn on the living world, to learn what a tree keeps";
            case seed_bladder: return !read(2) ? "Read the leaves on the living world" : world_.seasons[3] ? "" : "See a winter on the living world, to learn how a tree lives through it";
            default: return "There is no such seed";
        }
    }
    [[nodiscard]] const NewSiteState* new_here() const {return worlds_.down() ? &worlds_.worlds[static_cast<std::size_t>(worlds_.at)].sites[static_cast<std::size_t>(worlds_.site)] : nullptr;}
    [[nodiscard]] std::string sow_blocker(int seed) const {
        const auto* s=new_here();
        if (!s) return "No rover stands on the ground";
        if (const auto why=seed_blocker(seed); !why.empty()) return why;
        return grow_blocker(new_place_now(worlds_),static_cast<std::size_t>(worlds_.site),s->grow,seed,s->rover.x,s->rover.z,world_time_s());
    }
    bool sow(int seed) {
        if (!sow_blocker(seed).empty()) return false;
        auto& s=worlds_.worlds[static_cast<std::size_t>(worlds_.at)].sites[static_cast<std::size_t>(worlds_.site)];
        return grow_sow(new_place_now(worlds_),static_cast<std::size_t>(worlds_.site),s.grow,seed,s.rover.x,s.rover.z,world_time_s());
    }
    // Warming Mk I (docs/WARMING_MK1.md): mills that throw iron dust into the air of a cold world.
    [[nodiscard]] std::string mill_blocker() const {
        const auto* s=new_here();
        if (!s) return "No rover stands on the ground";
        const auto& w=worlds_.worlds[static_cast<std::size_t>(worlds_.at)];
        if (!warm_world(new_place_of(worlds_).facts)) return "Mills are for cold worlds with iron in their dust";
        for (const double r:s->readings) if (r<new_read_s) return "First find out what its air, its ground and the deep are made of";
        const auto& p=new_place_of(worlds_); const auto [x,z]=warm_mill_spot(p,s->mills,w.mills(),s->rover.x,s->rover.z,s->rover.yaw,new_house(worlds_.seed,worlds_.at,worlds_.site));
        if (const auto why=warm_ground_blocker(p,s->mills,w.mills(),x,z,new_house(worlds_.seed,worlds_.at,worlds_.site)); !why.empty()) return why;
        return s->mills.sets(grow_step_at(world_time_s()))>0 ? "" : "The rover is still making parts out of the red dust";
    }
    bool build_mill() {
        const auto* here=new_here();
        if (!here || !mill_blocker().empty()) return false;
        auto& w=worlds_.worlds[static_cast<std::size_t>(worlds_.at)]; auto& s=w.sites[static_cast<std::size_t>(worlds_.site)]; const auto now=grow_step_at(world_time_s());
        const auto [x,z]=warm_mill_spot(new_place_of(worlds_),s.mills,w.mills(),s.rover.x,s.rover.z,s.rover.yaw,new_house(worlds_.seed,worlds_.at,worlds_.site));
        s.mills.at.push_back({x,z}); s.mills.take(now); s.rover.mps=0.0;
        if (!w.warm.any()) w.warm.step=std::max<std::int64_t>(1,now);
        return true;
    }
    // Seas Mk I (docs/SEAS_MK1.md): the lander's diver, and what the player puts into the water.
    [[nodiscard]] std::string sea_seed_blocker(int seed) const {   // empty: the player knows how to make it
        if (world_.readings[1]<world_read_s) return "Read the sea of the living world: everything there began in it";
        switch (seed) {
            case sea_iron: case sea_plankton: return "";
            case sea_kelp: return world_.readings[2]>=world_read_s ? "" : "Read the leaves on the living world";
            case sea_reef: return world_.looked(4) ? "" : "Watch a mirror crab on the living world, to learn how a shell is made from water";
            case sea_swimmers: return world_.looked(2) ? "" : "Watch the ribbons in the living world's bay, to learn how a school keeps together";
            default: return "There is no such thing";
        }
    }
    [[nodiscard]] std::string dive_blocker() const {
        if (!new_here()) return "No rover stands on the ground";
        if (!sea_world(new_place_of(worlds_),static_cast<std::size_t>(worlds_.site))) return "There is no sea to dive in here";
        return new_lake_full(worlds_,static_cast<std::size_t>(worlds_.at)) ? "" : "The water is still rising";
    }
    // Into the diver, or back into the rover. Each waits where it was left.
    bool dive(bool in) {
        if (!dive_blocker().empty()) return false;
        auto& s=worlds_.worlds[static_cast<std::size_t>(worlds_.at)].sites[static_cast<std::size_t>(worlds_.site)];
        auto& d=s.sea.diver;
        if (d.in==in) return false;
        if (!d.made) {d=sea_diver(new_place_of(worlds_),static_cast<std::size_t>(worlds_.site)); if (!d.made) return false; s.sea.step=grow_step_at(world_time_s());}
        d.in=in; d.mps=s.rover.mps=0.0; new_now_={};
        return true;
    }
    [[nodiscard]] std::string sea_sow_blocker(int seed) const {
        const auto* s=new_here();
        if (!s || !s->sea.diver.in) return "The diver is not in the water";
        if (const auto why=sea_seed_blocker(seed); !why.empty()) return why;
        return sea_blocker(new_place_now(worlds_),static_cast<std::size_t>(worlds_.site),s->sea,seed,s->sea.diver.x,s->sea.diver.z,world_time_s());
    }
    bool sow_sea(int seed) {
        if (!sea_sow_blocker(seed).empty()) return false;
        auto& s=worlds_.worlds[static_cast<std::size_t>(worlds_.at)].sites[static_cast<std::size_t>(worlds_.site)].sea;
        return sea_sow(new_place_now(worlds_),static_cast<std::size_t>(worlds_.site),s,seed,s.diver.x,s.diver.z,world_time_s());
    }
    // A place looked at from above by small craft, share by share. It is kept, and never gets less.
    bool scan_new_site(int world,int site,double share) {
        if (!worlds_.there() || worlds_.at!=world || site<0 || site>=static_cast<int>(new_site_count) || !(share>0.0 && share<=1.0)) return false;
        auto& s=worlds_.worlds[static_cast<std::size_t>(world)].sites[static_cast<std::size_t>(site)];
        s.scanned=std::max(s.scanned,share);
        return true;
    }
    void set_new_eye(const WorldEye& eye) {
        new_eye_=eye;
        for (double* x:{&new_eye_.forward,&new_eye_.turn,&new_eye_.yaw,&new_eye_.tip,&new_eye_.rise}) if (!std::isfinite(*x)) *x=0.0;
        new_eye_.zoom=std::isfinite(eye.zoom) ? std::clamp(eye.zoom,1.0,8.0) : 1.0;
    }
    // Lost Colonies Mk I (docs/LOST_COLONIES_MK1.md): one knock or one flash at what waits for it.
    bool tap_at_colony() {
        const int who=worlds_.down() ? worlds_.people() : -1;
        return who>=0 && colony_tap(worlds_.colonies[static_cast<std::size_t>(who)],new_now_.colony);
    }
    // Other Peoples Mk I (docs/OTHER_PEOPLES_MK1.md): a knock, a flash or a low note at what they left.
    KinHeard call_kin(int way) {return worlds_.down() && worlds_.at_kin() ? kin_call(kin_at(worlds_.seed),worlds_.kin,new_now_.kin,way) : kin_nothing;}
    // A record at the old wrecks that was answered names the world its people lived on.
    [[nodiscard]] const NewWorlds& our_worlds() const {return stars_.home() ? worlds_ : stars_.ours;}   // those round the sun at home
    [[nodiscard]] bool colony_told(std::size_t people) const {
        for (std::size_t i=0;i<wreck_trace_count;++i) if (wreck_traces[i].record && wreck_traces[i].species==static_cast<int>(people)) return wrecks_.done(i);
        return false;
    }
    bool light_new_lamp(bool on) {if (!worlds_.down()) return false; worlds_.worlds[static_cast<std::size_t>(worlds_.at)].sites[static_cast<std::size_t>(worlds_.site)].rover.lamp=on; return true;}
    [[nodiscard]] FlightCraft ship_craft() const {return in_new_body() ? body_craft(works_.body.better) : works_.engine ? whole_craft_mended : whole_craft;}
    // Welded and empty.
    [[nodiscard]] double whole_dry_kg() const {return in_new_body() ? successor_dry_kg : runtime_.snapshot().mass_kg+stern_dry_kg+weld_plate_kg+hauler_.bay_plate_kg;}
    void keep_station(bool on) {station_=on && ship_.has_value();}
    bool set_flight_scheme(std::string_view id) {
        for (std::size_t i=0;i<flight_schemes.size();++i) if (flight_schemes[i].id==id) {flight_scheme_=i; return true;}
        return false;
    }
    [[nodiscard]] const std::optional<DepartureFlight>& departure() const {return departure_;}
    [[nodiscard]] double departure_seconds() const {
        return departure_ ? static_cast<double>(runtime_.tick()-departure_->start_tick)/SimulationClock::TicksPerSecond : 0.0;
    }
    [[nodiscard]] DepartureState departure_state() const {return departure_ ? departure_state_v1(departure_->plan,departure_seconds()) : DepartureState{};}
    [[nodiscard]] double hop_reserve_j(double distance_m) const {
        const auto p=hop_plan(distance_m);
        double load=0.0;
        for (const double w:power_allocations()) load+=w;
        return hop_guidance_j+load*(p.valid?p.total_s:0.0);
    }
    // The first registered body the hull would touch along the planned arc, if any.
    [[nodiscard]] std::string hop_path_obstacle(int direction, const HopProfile& p) const {
        // Out on the floor the hull is the short fragment that is left, as it is for driving.
        auto staged=runtime_;
        staged.set_opening_fragment_envelope(off_spine());
        const auto& s=staged.snapshot();
        const auto aim=hop_aim();
        constexpr int samples=96;
        Vector3d prev=s.position_m;
        for (int i=1; i<=samples; ++i) {
            const auto pt=hop_point_v1(p,p.total_s*double(i)/samples);
            const Vector3d next{s.position_m.x+direction*pt.s*aim.x,s.position_m.y+direction*pt.s*aim.y,s.position_m.z+pt.z};
            const Vector3d seg{next.x-prev.x,next.y-prev.y,next.z-prev.z};
            for (const auto& body:runtime_.static_bodies()) {
                const auto hit=sweep_compound_probe_against_body(prev,next,s.attitude_degrees,s.compound_collision_envelope,body);
                if (!hit.hit) continue;
                // Already touching but moving away (resting contact at take-off) is not an obstacle.
                if (hit.fraction==0.0 && seg.x*hit.normal.x+seg.y*hit.normal.y+seg.z*hit.normal.z>=0.0) continue;
                return body.body_id;
            }
            prev=next;
        }
        return {};
    }
    // Along the drive line on the spine; wherever the hull points on the basin floor.
    [[nodiscard]] Vector3d hop_aim() const {return off_spine() ? ground_heading() : Vector3d{1,0,0};}
    [[nodiscard]] Vector3d hop_landing(int direction, double distance_m) const {
        const auto p=position(),a=hop_aim();
        return {p.x+direction*distance_m*a.x,p.y+direction*distance_m*a.y,p.z};
    }
    // The rift crosses the whole basin: nothing drives over it.
    [[nodiscard]] static double rift_bend(double x) {return basin_rift_bend(x);}
    [[nodiscard]] static bool beyond_rift(double x,double y) {return y>=kFarFloorM+rift_bend(x);}
    [[nodiscard]] static bool over_rift(double x,double y) {return y>kBasinRightM+rift_bend(x) && !beyond_rift(x,y);}
    [[nodiscard]] bool rift_crossed() const {
        return std::any_of(hops_.begin(),hops_.end(),[](const HopFlight& h) {
            return !h.aborted && beyond_rift(h.land_x(),h.land_y()+1e-6) != beyond_rift(h.from_x,h.from_y+1e-6);});
    }
    // Shortest hop along the hull that lands on the other side; 0 when it points nowhere near.
    [[nodiscard]] double rift_hop_m() const {
        if (!off_spine()) return 0;
        const auto p=position(),a=ground_heading();
        const bool far=beyond_rift(p.x,p.y);
        for (int dir:{1,-1})
            for (double d=0.05;d<=12.0;d+=0.01) {
                const double x=p.x+dir*d*a.x,y=p.y+dir*d*a.y;
                if (!over_rift(x,y) && beyond_rift(x,y)!=far && ground_level(x,y)) return dir*d;
            }
        return 0;
    }
    [[nodiscard]] std::string hop_blocker(int direction, double distance_m) const {
        if (!awakening_energy_active() || research_bench_ || specimen_research_preview_) return "Opening campaign only";
        if (in_flight()) return "Already in flight";
        if (strip_) return "Finish cutting the wreck section first";
        if (!installed_thruster()) return "Install the thruster first";
        if (!gravity_measured()) return "Measure local gravity first";
        if (direction!=1 && direction!=-1) return "Choose forward or back";
        if (!std::isfinite(distance_m) || distance_m<hop_min_m-1e-12 || distance_m>hop_max_m+1e-12) {
            char b[96]; std::snprintf(b,sizeof(b),"Hop distance must be %.2f to %.2f m",hop_min_m,hop_max_m); return b;
        }
        const auto p=hop_plan(distance_m);
        if (!p.valid) {
            char b[120]; std::snprintf(b,sizeof(b),"This thruster cannot lift the wreck %.0f cm clear of the rubble",100*hop_clearance_m); return b;
        }
        if (inventory_kg(propellant_lot)+1e-12<p.gas_kg) {
            char b[160]; std::snprintf(b,sizeof(b),"Need %.2f kg of gas for a %.2f m hop; the tank holds %.3f kg",p.gas_kg,distance_m,inventory_kg(propellant_lot));
            return b;
        }
        if (ground_trial_active() || phase_cycle_ || tray_job_ || bulk_degas_ || strip_ || !campaign_crusher_lot_.empty() || holding_specimen() ||
            !released_specimen_.empty() || !acquisition_target_.empty() || outcrop_cut_) return "Finish active work";
        for (auto id:{ManipulatorArmId::Port,ManipulatorArmId::Starboard})
            if (rig_.arm(id).deployment_fraction!=0 || rig_.arm(id).is_deploying || rig_.arm(id).is_stowing) return "Stow both arms";
        const auto& s=runtime_.snapshot();
        if (off_spine()) {
            if (!on_level_ground()) return "Stand on level ground first";
            const auto land=hop_landing(direction,distance_m);
            const auto level=ground_level(land.x,land.y);
            if (!level && over_rift(land.x,land.y)) {
                char b[160]; std::snprintf(b,sizeof(b),"That lands in the rift. Clearing it from here takes %.2f m",std::abs(rift_hop_m()));
                return rift_hop_m()*direction>0 ? std::string(b) : "That lands in the rift";
            }
            if (!level || std::abs(*level-kFloorZ)>kDriveLineToleranceM) return "No level ground to land on there";
        } else {
            if (!squared_up()) return "Square up to the drive line first; the thruster guidance only flies along it";
            if (std::abs(s.position_m.y)>kDriveLineToleranceM) return "Return to the drive line first (Recovery: José)";
        }
        if (contact_dot(s.velocity_mps,s.velocity_mps)>1e-12) return "Probe must be stationary";
        if (!s.propulsion_operational || !s.computation_operational || !s.sensors_operational || s.is_overheated ||
            s.power_allocated_computation_w<25 || s.power_allocated_sensors_w<50) return "Powered CPU and sensors required";
        if (s.stored_energy_j<hop_reserve_j(distance_m)) {
            char b[160]; std::snprintf(b,sizeof(b),"Charge to %.1f kJ first: guidance plus CPU and sensor load over the %.1f s hop",hop_reserve_j(distance_m)/1000,p.total_s);
            return b;
        }
        if (const auto hit=hop_path_obstacle(direction,p); !hit.empty()) return "Flight path or landing site blocked by "+hit;
        return {};
    }
    bool start_hop(int direction, double distance_m) {
        if (!hop_blocker(direction,distance_m).empty()) return false;
        const auto p=hop_plan(distance_m);
        auto staged=runtime_;
        staged.consume_stored_material_kg(propellant_lot,p.gas_kg);
        staged.consume_stored_energy_j(hop_guidance_j);
        runtime_=std::move(staged);
        hop_=HopJob{p,direction,position(),runtime_.tick(),0.0,false,0.0,{},hop_aim(),off_spine()?heading_degrees():0.0};
        runtime_.set_opening_fragment_envelope(off_spine());
        last_hop_result_.clear();
        return true;
    }
    // Same hop aimed at a point on the drive axis.
    bool start_hop_to(double target_x) {
        if (!std::isfinite(target_x)) return false;
        const double offset=target_x-position().x;
        return start_hop(offset>0?1:-1,std::abs(offset));
    }
    [[nodiscard]] std::string hop_to_blocker(double target_x) const {
        if (!std::isfinite(target_x)) return "Choose a landing point";
        const double offset=target_x-position().x;
        return hop_blocker(offset>0?1:-1,std::abs(offset));
    }
    [[nodiscard]] const std::optional<HopJob>& hop_job() const { return hop_; }
    [[nodiscard]] const std::vector<HopFlight>& hop_flights() const { return hops_; }
    [[nodiscard]] const std::string& last_hop_result() const { return last_hop_result_; }
#ifdef EVERWARD_SIM_TEST_HOOKS
    // Native smoke only: fill the tank to exercise a whole hop without the
    // ~160 bake batches it would take. The shipped binding never defines this.
    void test_only_fit_part(const std::string& id) { salvage_.parts[id]=runtime_.tick(); }
    void test_only_add_propellant_kg(double kg) { runtime_.add_stored_material_kg(kg,propellant_lot); }
#endif

    [[nodiscard]] std::string thruster_blocker(const std::string& lot,int stage) const {
        if (research_bench_ || specimen_research_preview_) return "Campaign physical intake required";
        if (phase_cycle_ || tray_job_ || probe_motion_active()) return "Fixture unavailable";
        const auto it=specimen_receipts_.find(lot);
        if (it==specimen_receipts_.end()) return "Physical specimen required";
        const auto& r=it->second;
        const auto& s=runtime_.snapshot();
        if (stage==0) {
            if (r.thruster_form) return "Nozzle and valve already machined from this lot";
            if (!r.refinement_evidence || r.link_stages.size()!=3 || link_kind(r.link_stages[0].measurement)==0 ||
                !link_qc_pass(r.link_stages[0].measurement,r.link_stages[2].measurement) ||
                inventory_kg(campaign_link_lot(lot))!=r.refinement_evidence->balance.retained_kg())
                return "Available QC-passed electrical part required";
            if (!plan_thruster_fabrication_v1(ThrusterFeedEvidence::QcPassedPart,r.refinement_evidence->balance.retained_kg(),thruster_form_j)) {
                char b[120]; std::snprintf(b,sizeof(b),"Part is %.1f g; the nozzle and valve need %.1f g",
                    1000*r.refinement_evidence->balance.retained_kg(),1000*thruster_input_kg());
                return b;
            }
        } else if (stage==1) {
            if (!r.thruster_form) return "Machine the nozzle and valve first";
            if (r.thrust_test) return "Thrust test already recorded";
            if (inventory_kg(campaign_thruster_lot(lot))!=thruster_part_kg()) return "Nozzle and valve not in storage";
            if (!gravity_measured()) return "Measure local gravity first; the test compares thrust with the wreck's weight";
            if (inventory_kg(propellant_lot)+1e-12<thrust_test_gas_kg) {
                char b[120]; std::snprintf(b,sizeof(b),"Test pulse needs %.1f g of propellant; tank holds %.1f g",
                    1000*thrust_test_gas_kg,1000*inventory_kg(propellant_lot));
                return b;
            }
        } else if (stage==2) {
            if (r.thruster_install) return "Thruster already installed";
            if (!r.thrust_test) return "Fire-test the thruster first";
            const auto q=thrust_result(r);
            if (!q || !q->exceeds_hover) {
                char b[200]; std::snprintf(b,sizeof(b),"Measured thrust %.0f N cannot lift the wreck's %.0f N weight; cut dead structure off the wreck in Recovery or machine another nozzle",
                    q?q->thrust_n:0.0,s.mass_kg*(gravity_measured()?drop_gravity_estimate_mps2():crash_site_gravity_mps2));
                return b;
            }
            if (thruster_installed()) return "The thruster mount is already in use";
            if (!awakening_energy_active()) return "Opening thruster mount unavailable";
            if (inventory_kg(campaign_thruster_lot(lot))!=thruster_part_kg()) return "Nozzle and valve not in storage";
        } else return "Unknown thruster stage";
        if (campaign_crusher_lot_!=lot || campaign_crusher_step_!=0 || !can_seat_campaign_crusher(lot)) return "Seat the lot in the zero-load fixture";
        if (!s.computation_operational || s.power_allocated_computation_w<25 || !s.sensors_operational || s.power_allocated_sensors_w<50)
            return "Powered CPU and sensors required";
        if (s.stored_energy_j<(stage==0?thruster_form_j:stage==1?thrust_test_j:thruster_install_j)) return "Insufficient stored energy";
        return {};
    }
    // What still stands between the wreck and its first hop, from receipts only.
    [[nodiscard]] FlightReadiness flight_readiness() const {
        bool built=false;
        std::optional<ThrustQualification> best;
        bool installed=false;
        for (const auto& [id,r]:specimen_receipts_) {
            if (!r.thruster_form) continue;
            const auto q=thrust_result(r);
            if (r.thruster_install) {installed=true; best=q; built=true; break;}
            if (inventory_kg(campaign_thruster_lot(id))>0) built=true;
            if (q && (!best || (q->exceeds_hover && !best->exceeds_hover) || (q->exceeds_hover==best->exceeds_hover && q->thrust_n>best->thrust_n))) best=q;
        }
        return flight_readiness_v1(gravity_measured(),inventory_kg(propellant_lot),runtime_.snapshot().mass_kg,built,best,installed);
    }
    [[nodiscard]] double collector_peak() const {return runtime_.snapshot().awakening_collector_peak_w;}
    [[nodiscard]] double fan_peak() const {return runtime_.snapshot().awakening_fan_peak_w;}
    [[nodiscard]] int installed_collector_count() const {
        int n=0;
        for (const auto& [id,r]:specimen_receipts_) if (r.solar_stages.size()==4) ++n;
        return n;
    }
    [[nodiscard]] std::string collector_blocker(const std::string& lot,int stage) const {
        if (research_bench_ || specimen_research_preview_ || phase_cycle_ || tray_job_) return "Fixture unavailable";
        const auto it=specimen_receipts_.find(lot);
        if (it==specimen_receipts_.end()) return "Physical specimen required";
        const auto& r=it->second;
        if (stage<0 || stage>=4 || r.solar_stages.size()!=static_cast<std::size_t>(stage)) return "Complete previous collector stages";
        if (!r.refinement_evidence || r.link_stages.size()!=3 || link_kind(r.link_stages[0].measurement)!=1 ||
            !link_qc_pass(r.link_stages[0].measurement,r.link_stages[2].measurement)) return "QC-passed electrical substrate required";
        if (inventory_kg(stage<2?campaign_link_lot(lot):campaign_solar_lot(lot))!=r.refinement_evidence->balance.retained_kg()) return "Collector precursor unavailable";
        if (stage>0 && r.solar_stages[0].measurement<=0) return "No light response measured";
        if (stage==3 && (r.solar_stages[2].measurement<=0 || !awakening_energy_active())) return "Passed load QC required";
        if (stage==3 && installed_collector_count()>=kAwakeningCollectorMounts) return "All three collector mounts are in use";
        if (stage==1 && specimen_identity_used("",campaign_solar_lot(lot))) return "Collector lot identity occupied";
        if (campaign_crusher_lot_!=lot || campaign_crusher_step_!=0 || !can_seat_campaign_crusher(lot)) return "Seat precursor in zero-load fixture";
        const auto& s=runtime_.snapshot();
        if (!s.computation_operational || s.power_allocated_computation_w<25 || !s.sensors_operational || s.power_allocated_sensors_w<50) return "Powered CPU and optics required";
        if (s.stored_energy_j<collector_work_j[stage]) return "Insufficient stored energy";
        return {};
    }
    [[nodiscard]] bool xrf_installed() const {
        for (const auto& [id,r]:specimen_receipts_) if (r.xrf_install_tick) return true;
        return false;
    }
    [[nodiscard]] std::string xrf_install_blocker(const std::string& lot) const {
        if (xrf_installed()) return "XRF prototype already installed";
        // Reuse the native conductor/fixture installation prerequisites, not screen ownership.
        if (research_bench_ || specimen_research_preview_ || phase_cycle_ || tray_job_ ||
            holding_specimen() || !released_specimen_.empty() || !acquisition_target_.empty())
            return "Fixture unavailable";
        const auto it=specimen_receipts_.find(lot);
        if (it==specimen_receipts_.end()) return "Physical precursor required";
        const auto& r=it->second;
        if (r.link_stages.size()!=3 || !r.refinement_evidence || link_kind(r.link_stages[0].measurement)!=1 ||
            !link_qc_pass(r.link_stages[0].measurement,r.link_stages[2].measurement) ||
            inventory_kg(campaign_link_lot(lot))!=r.refinement_evidence->balance.retained_kg())
            return "Available QC-passed conductor required";
        if (campaign_crusher_lot_!=lot || campaign_crusher_step_!=0 || !can_seat_campaign_crusher(lot))
            return "Seat conductor in zero-load fixture";
        const auto& s=runtime_.snapshot();
        if (contact_dot(s.velocity_mps,s.velocity_mps)>1e-12 || !s.computation_operational ||
            s.power_allocated_computation_w<25 || !s.sensors_operational || s.power_allocated_sensors_w<50)
            return "Stationary powered CPU and optical fixture required";
        if (s.stored_energy_j<xrf_install_j) return "Insufficient stored energy";
        return {};
    }
    // Flight Recovery Mk I slice 1 (docs/FLIGHT_RECOVERY_MK1.md): local gravity
    // measured by timing an intact specimen's fall down the fixture guide.
    [[nodiscard]] bool gravity_measured() const {
        for (const auto& [id,r]:specimen_receipts_) if (r.drop_test_tick) return true;
        return false;
    }
    // Flight Recovery Mk I slice 2: headspace outgassing (volatile fraction).
    [[nodiscard]] std::string outgas_test_blocker(const std::string& lot) const {
        const auto it=specimen_receipts_.find(lot);
        if (it==specimen_receipts_.end()) return "Physical specimen required";
        const auto& r=it->second;
        if (r.outgas_test_tick) return "Outgassing test already recorded";
        if (!r.source_radius_m || !r.mechanical_model_version) return "Legacy receipt lacks mechanical model";
        if (r.phase_evidence && r.phase_evidence->melted) return "Melting already drove off its volatiles";
        if (!r.crush_trials.empty() && r.crush_trials.back().fractured) return "Fractured specimens leak gas before they can be sealed";
        if (inventory_kg(lot)<=0) return "Intact specimen must be in storage";
        if (research_bench_ || specimen_research_preview_ || phase_cycle_ || tray_job_ || holding_specimen())
            return "Fixture unavailable";
        const auto& s=runtime_.snapshot();
        if (contact_dot(s.velocity_mps,s.velocity_mps)>1e-12) return "Probe must be stationary";
        if (!s.computation_operational || s.power_allocated_computation_w<25 || !s.sensors_operational || s.power_allocated_sensors_w<50)
            return "Powered CPU and sensors required";
        if (s.stored_energy_j<outgas_test_j) return "Insufficient stored energy";
        return {};
    }
    // Slice 3: capture a gas-rich specimen's volatiles as propellant.
    [[nodiscard]] std::string gas_capture_blocker(const std::string& lot) const {
        if (research_bench_ || specimen_research_preview_) return "Campaign physical intake required";
        if (phase_cycle_ || tray_job_) return "Fixture process active";
        const auto it=specimen_receipts_.find(lot);
        if (it==specimen_receipts_.end()) return "Physical specimen required";
        const auto& r=it->second;
        if (r.gas_capture) return "Gas already captured";
        const bool crushed=crushed_specimen(r);
        if (!r.outgas_test_tick && !crushed) return "Run the outgassing test first";
        if (crushed && !outcrop_measured_gas_fraction(material_source_key(r.source_body_id))) return "Measure the gas of a whole specimen of the same rock first";
        if (outgas_measured_fraction_v1(r.source_body_id)<propellant_min_fraction) return "Too little gas to be worth capturing";
        if (crushed ? !bakeable_leftovers(r) : inventory_kg(lot)!=r.collected_mass_kg || inventory_kg(campaign_fragment_lot(lot))!=0.0 ||
            (r.phase_evidence && r.phase_evidence->melted)) return crushed ? "All the fragments of this specimen are required" : "The whole intact specimen is required";
        if (campaign_crusher_lot_!=lot || campaign_crusher_step_!=0 || !can_seat_campaign_crusher(lot)) return "Seat the specimen at the fixture";
        const auto& s=runtime_.snapshot();
        if (!s.computation_operational || s.power_allocated_computation_w<25.0 || !s.sensors_operational || s.power_allocated_sensors_w<50.0)
            return "Powered CPU and sensors required";
        // Running out part way loses the work, so the whole job has to fit first.
        const double heat=leftover_energy_j_v1(r.source_body_id,r.collected_mass_kg,crushed),need=gas_capture_reserve_j(lot);
        if (s.stored_energy_j<need) {
            char b[200];
            if (need>s.energy_capacity_j) std::snprintf(b,sizeof(b),"This battery is too small: capturing takes %.0f kJ and it holds %.0f kJ. Use a smaller sample of the same rock",need/1000,s.energy_capacity_j/1000);
            else std::snprintf(b,sizeof(b),"Insufficient stored energy. Charge to %.0f kJ first: %.1f kJ of heat plus CPU and sensor load over %.0f s",std::ceil(need/1000),heat/1000,heat/capture_power_w);
            return b;
        }
        return {};
    }
    // Battery needed to finish a capture with no generation at current allocations.
    [[nodiscard]] double gas_capture_reserve_j(const std::string& lot) const {
        const auto it=specimen_receipts_.find(lot);
        if (it==specimen_receipts_.end()) return 0.0;
        double load=0.0;
        for (const double w:power_allocations()) load+=w;
        const double heat=leftover_energy_j_v1(it->second.source_body_id,it->second.collected_mass_kg,crushed_specimen(it->second));
        return heat+load*heat/capture_power_w;
    }
    [[nodiscard]] std::string drop_test_blocker(const std::string& lot) const {
        const auto it=specimen_receipts_.find(lot);
        if (it==specimen_receipts_.end()) return "Physical specimen required";
        const auto& r=it->second;
        if (r.drop_test_tick) return "Drop test already recorded";
        if (!r.source_radius_m || !r.mechanical_model_version) return "Legacy receipt lacks mechanical model";
        if (r.phase_evidence && r.phase_evidence->melted) return "Melted specimens are no longer whole";
        if (!r.crush_trials.empty() && r.crush_trials.back().fractured) return "Fractured specimens cannot be dropped as one piece";
        if (inventory_kg(lot)<=0) return "Intact specimen must be in storage";
        if (research_bench_ || specimen_research_preview_ || phase_cycle_ || tray_job_ || holding_specimen())
            return "Fixture unavailable";
        const auto& s=runtime_.snapshot();
        if (contact_dot(s.velocity_mps,s.velocity_mps)>1e-12) return "Probe must be stationary";
        if (!s.computation_operational || s.power_allocated_computation_w<25 || !s.sensors_operational || s.power_allocated_sensors_w<50)
            return "Powered CPU and optics required to time the fall";
        if (s.stored_energy_j<drop_test_j) return "Insufficient stored energy";
        return {};
    }
    // Vibration Sensor Mk I (docs/VIBRATION_SENSOR_MK1.md).
    [[nodiscard]] bool vibration_installed() const {
        for (const auto& [id,r]:specimen_receipts_) if (r.vibration_install_tick) return true;
        return false;
    }
    [[nodiscard]] std::string vibration_install_blocker(const std::string& lot) const {
        if (vibration_installed()) return "Vibration sensor already installed";
        auto reason=xrf_install_blocker(lot);
        if (reason=="XRF prototype already installed") reason.clear();
        if (!reason.empty()) return reason;
        // xrf_install_blocker checks the XRF budget; recheck against this one.
        if (runtime_.snapshot().stored_energy_j<vibration_install_j) return "Insufficient stored energy";
        return {};
    }
    [[nodiscard]] std::string tap_test_blocker(const std::string& lot) const {
        if (!vibration_installed()) return "Install the vibration sensor first";
        const auto it=specimen_receipts_.find(lot);
        if (it==specimen_receipts_.end()) return "Physical specimen required";
        const auto& r=it->second;
        if (r.tap_test_tick) return "Tap test already recorded";
        if (!r.source_radius_m || !r.mechanical_model_version) return "Legacy receipt lacks mechanical model";
        if (r.phase_evidence && r.phase_evidence->melted) return "Melted specimens no longer ring as recovered";
        if (!r.crush_trials.empty() && r.crush_trials.back().fractured) return "Fractured specimens cannot be tap-tested";
        if (inventory_kg(lot)<=0) return "Intact specimen must be in storage";
        if (research_bench_ || specimen_research_preview_ || phase_cycle_ || tray_job_ || holding_specimen())
            return "Fixture unavailable";
        const auto& s=runtime_.snapshot();
        if (contact_dot(s.velocity_mps,s.velocity_mps)>1e-12) return "Probe must be stationary";
        if (!s.computation_operational || s.power_allocated_computation_w<25 || !s.sensors_operational || s.power_allocated_sensors_w<50)
            return "Powered CPU and sensors required";
        if (s.stored_energy_j<tap_test_j) return "Insufficient stored energy";
        return {};
    }
    // Reaction Cell Mk I: a 1 g spot, so the specimen stays whole.
    [[nodiscard]] std::string reaction_test_blocker(const std::string& lot) const {
        if (!upgrades_.contains("reaction-cell")) return "Build the reaction cell at the fabricator first";
        const auto it=specimen_receipts_.find(lot);
        if (it==specimen_receipts_.end()) return "Physical specimen required";
        const auto& r=it->second;
        if (r.reaction_test_tick) return "Reaction test already recorded";
        if (!r.source_radius_m || !r.mechanical_model_version) return "Legacy receipt lacks mechanical model";
        if (!r.crush_trials.empty() && r.crush_trials.back().fractured) return "Fractured specimens have no whole face to heat";
        if (inventory_kg(lot)<=0) return "Intact specimen must be in storage";
        if (!r.electrical_tick) return "Measure its resistance first: a conducting rock is where metal is expected";
        if (research_bench_ || specimen_research_preview_ || phase_cycle_ || tray_job_ || holding_specimen())
            return "Release the fixture first";
        const auto& s=runtime_.snapshot();
        if (contact_dot(s.velocity_mps,s.velocity_mps)>1e-12) return "Probe must be stationary";
        if (!s.computation_operational || s.power_allocated_computation_w<25 || !s.sensors_operational || s.power_allocated_sensors_w<50)
            return "Powered CPU and optics required";
        if (inventory_kg(propellant_lot)+1e-12<reaction_gas_kg) return "Needs 2 g of captured gas in the tank";
        if (s.stored_energy_j<reaction_test_j) return "Insufficient stored energy";
        return {};
    }
    [[nodiscard]] static ReactionReading reaction_reading(const SpecimenProvenance& r) {
        return reaction_reading_v1(r.source_body_id,r.electrical_resistance_ohm.value_or(kOpeningInsulatorOhm)<1000.0);
    }
    [[nodiscard]] bool xrf_calibrated() const {
        for (const auto& [id,r]:specimen_receipts_) if (r.xrf_install_tick && r.xrf_calibration_tick) return true;
        return false;
    }
    [[nodiscard]] std::string xrf_idle_blocker(double energy_j) const {
        if (research_bench_ || specimen_research_preview_ || phase_cycle_ || tray_job_ ||
            holding_specimen() || !released_specimen_.empty() || !acquisition_target_.empty() ||
            !campaign_crusher_lot_.empty() || !campaign_optical_lot_.empty())
            return "Release other fixtures first";
        const auto& s=runtime_.snapshot();
        if (contact_dot(s.velocity_mps,s.velocity_mps)>1e-12 || !s.computation_operational ||
            s.power_allocated_computation_w<25 || !s.sensors_operational || s.power_allocated_sensors_w<50)
            return "Stationary powered CPU and optical fixture required";
        if (s.stored_energy_j<energy_j) return "Insufficient stored energy";
        return {};
    }
    [[nodiscard]] std::string xrf_calibration_blocker(const std::string& lot) const {
        const auto it=specimen_receipts_.find(lot);
        if (it==specimen_receipts_.end() || !it->second.xrf_install_tick) return "Install XRF prototype first";
        if (it->second.xrf_calibration_tick) return "Reference check already recorded";
        return xrf_idle_blocker(xrf_calibration_j);
    }
    [[nodiscard]] std::string xrf_scan_blocker(const std::string& lot) const {
        if (!xrf_calibrated()) return "Complete installed XRF reference check first";
        const auto it=specimen_receipts_.find(lot);
        if (it==specimen_receipts_.end()) return "Physical specimen required";
        const auto& r=it->second;
        if (r.xrf_scan_tick) return "XRF spectrum already recorded";
        if (!r.source_radius_m || !r.mechanical_model_version || (r.phase_evidence && r.phase_evidence->melted) || r.cast_evidence || r.refinement_evidence || r.fragment_screen)
            return "Unprocessed physical specimen or complete original fragments required";
        const bool fragmented=!r.crush_trials.empty() && r.crush_trials.back().fractured;
        if (inventory_kg(fragmented?campaign_fragment_lot(lot):lot)!=r.collected_mass_kg)
            return "Complete original specimen mass required";
        const auto& a=rig_.arm(ManipulatorArmId::Port);
        if (!a.is_deployed || a.is_deploying || a.is_stowing || !a.tool_attached)
            return "Deployed port tool required";
        return xrf_idle_blocker(xrf_scan_j);
    }
    [[nodiscard]] bool fragment_screen_installed() const {
        for (const auto& [id,r]:specimen_receipts_) if (r.fragment_screen_install_tick) return true;
        return false;
    }
    [[nodiscard]] std::string fragment_screen_blocker(const std::string& lot,bool install) const {
        if (research_bench_ || specimen_research_preview_ || phase_cycle_ || tray_job_ ||
            holding_specimen() || !released_specimen_.empty() || !acquisition_target_.empty())
            return "Fixture unavailable";
        const auto it=specimen_receipts_.find(lot);
        if (it==specimen_receipts_.end()) return "Physical specimen required";
        const auto& r=it->second;
        if (install) {
            if (fragment_screen_installed()) return "Fragment screen already installed";
            if (r.link_stages.size()!=3 || !r.refinement_evidence ||
                link_kind(r.link_stages[0].measurement)!=1 ||
                !link_qc_pass(r.link_stages[0].measurement,r.link_stages[2].measurement) ||
                inventory_kg(campaign_link_lot(lot))!=r.refinement_evidence->balance.retained_kg())
                return "Available QC-passed conductor required";
            if (campaign_crusher_lot_!=lot || campaign_crusher_step_!=0 || !can_seat_campaign_crusher(lot))
                return "Seat conductor in zero-load fixture";
        } else {
            if (!fragment_screen_installed()) return "Install fragment screen from QC-passed conductor";
            if (r.fragment_screen) return "Classification already recorded";
            if (r.crush_trials.empty() || !r.crush_trials.back().fractured ||
                inventory_kg(campaign_fragment_lot(lot))!=r.collected_mass_kg)
                return "Complete original fragment lot required";
            if (!campaign_crusher_lot_.empty() || !campaign_optical_lot_.empty())
                return "Release other specimen fixtures first";
            const auto& a=rig_.arm(ManipulatorArmId::Port);
            if (!a.is_deployed || a.is_deploying || a.is_stowing || !a.tool_attached)
                return "Deployed port tool required to transfer fragments";
            if (specimen_identity_used("",fragment_fine_lot(lot)) || specimen_identity_used("",fragment_coarse_lot(lot)) ||
                inventory_kg(fragment_fine_lot(lot))!=0.0 || inventory_kg(fragment_coarse_lot(lot))!=0.0)
                return "Classification output identity already used";
        }
        const auto& s=runtime_.snapshot();
        if (contact_dot(s.velocity_mps,s.velocity_mps)>1e-12) return "Stationary probe required";
        if (!s.computation_operational || s.power_allocated_computation_w<25 ||
            !s.sensors_operational || s.power_allocated_sensors_w<50)
            return "Powered CPU and optical fixture required";
        if (s.stored_energy_j<(install?fragment_screen_install_j:fragment_screen_test_j))
            return "Insufficient stored energy";
        return {};
    }
    [[nodiscard]] std::string fraction_electrical_blocker(const std::string& lot,bool coarse,bool thermal=false,bool compact=false,bool coupon=false) const {
        if (research_bench_ || specimen_research_preview_ || phase_cycle_ || tray_job_ ||
            holding_specimen() || !released_specimen_.empty() || !acquisition_target_.empty() ||
            !campaign_crusher_lot_.empty() || !campaign_optical_lot_.empty())
            return "Release other fixtures first";
        const auto it=specimen_receipts_.find(lot);
        if (it==specimen_receipts_.end() || !it->second.fragment_screen || !fragment_screen_installed())
            return "Complete physical fragment classification first";
        const auto& r=it->second;
        if (coupon) {
            if (!r.fraction_compact_tick[coarse?1:0]) return "Manufacture selected test coupon first";
            if (r.coupon_electrical[coarse?1:0]) return "Coupon measurement already recorded";
        } else if (compact) {
            if (r.fraction_compact_tick[coarse?1:0]) return "Fraction already processed";
            if (!r.fraction_electrical[coarse?1:0] || !r.fraction_thermal[coarse?1:0]) return "Complete selected fraction electrical and thermal measurements";
            if (inventory_kg(fraction_coupon_lot(lot,coarse))!=0.0) return "Coupon identity already used";
        } else if (thermal?r.fraction_thermal[coarse?1:0].has_value():r.fraction_electrical[coarse?1:0].has_value()) return "Fraction measurement already recorded";
        const auto& f=*r.fragment_screen;
        if (inventory_kg(coupon?fraction_coupon_lot(lot,coarse):(coarse?fragment_coarse_lot(lot):fragment_fine_lot(lot)))!=(coarse?f.feed_kg-f.fine_kg:f.fine_kg))
            return coupon?"Complete selected coupon required":"Complete selected fraction required";
        if (thermal && (coarse?f.feed_kg-f.fine_kg:f.fine_kg)<fraction_thermal_min_kg)
            return "Thermal fixture requires at least 10 g";
        const auto& a=rig_.arm(ManipulatorArmId::Port);
        if (!a.is_deployed || a.is_deploying || a.is_stowing || !a.tool_attached)
            return "Deployed port tool required";
        const auto& s=runtime_.snapshot();
        if (contact_dot(s.velocity_mps,s.velocity_mps)>1e-12) return "Stationary probe required";
        if (!s.computation_operational || s.power_allocated_computation_w<25 ||
            !s.sensors_operational || s.power_allocated_sensors_w<50)
            return "Powered CPU and optical fixture required";
        if (s.stored_energy_j<(coupon?coupon_electrical_energy_j:compact?fraction_compact_energy_j:thermal?fraction_thermal_energy_j:fraction_electrical_energy_j)) return "Insufficient stored energy";
        return {};
    }
    [[nodiscard]] bool metrology_installed() const {
        for (const auto& [id,r]:specimen_receipts_) if (r.metrology_install) return true;
        return false;
    }
    [[nodiscard]] std::string metrology_blocker(const std::string& lot,bool install) const {
        if (research_bench_ || specimen_research_preview_ || phase_cycle_ || tray_job_) return "Fixture unavailable";
        const auto it=specimen_receipts_.find(lot);
        if (it==specimen_receipts_.end()) return "Physical specimen required";
        const auto& r=it->second;
        if (install) {
            if (metrology_installed()) return "Metrology instrument already installed";
            if (r.link_stages.size()!=3 || link_kind(r.link_stages[0].measurement)!=1 ||
                !link_qc_pass(r.link_stages[0].measurement,r.link_stages[2].measurement) ||
                inventory_kg(campaign_link_lot(lot))!=r.refinement_evidence->balance.retained_kg())
                return "Available QC-passed conductor required";
        } else {
            if (!metrology_installed()) return "Install a metrology instrument from a QC-passed conductor";
            if (r.metrology_measure || !r.source_radius_m || !metrology_radius_supported(*r.source_radius_m) ||
                r.phase_evidence || inventory_kg(lot)!=r.collected_mass_kg)
                return "Untested intact pre-heating sample within 10-150 mm radius required";
        }
        if (campaign_crusher_lot_!=lot || campaign_crusher_step_!=0 || !can_seat_campaign_crusher(lot))
            return "Seat lot in zero-load fixture";
        const auto& s=runtime_.snapshot();
        if (!s.computation_operational || s.power_allocated_computation_w<25 ||
            !s.sensors_operational || s.power_allocated_sensors_w<50)
            return "Powered CPU and optical metrology required";
        if (s.stored_energy_j<(install?metrology_install_j:metrology_measure_j)) return "Insufficient stored energy";
        return {};
    }
    [[nodiscard]] bool tray_installed() const {
        for (const auto& [id,r]:specimen_receipts_) if (r.tray_stages.size()==4) return true;
        return false;
    }
    [[nodiscard]] std::string tray_blocker(const std::string& lot,int stage) const {
        if (phase_cycle_ || tray_job_) return "Fixture process active";
        const auto it=specimen_receipts_.find(lot);
        if (it==specimen_receipts_.end() || !it->second.refinement_evidence) return "Refined feedstock required";
        const auto& r=it->second;
        if (!r.link_stages.empty()) return "Lot committed to electrical recipe";
        if (!tray_feed_eligible(r.refinement_evidence->balance)) return component_feed_blocker(r.refinement_evidence->balance,inventory_kg(campaign_refined_lot(lot)));
        if (stage<0 || stage>3 || r.tray_stages.size()!=static_cast<std::size_t>(stage)) return "Complete preceding tray stages";
        if (stage>0 && !tray_proof_pass(r.tray_stages[0])) return "Proof test failed; feedstock not qualified";
        if (stage==3 && (!tray_qc_pass(r.tray_stages[2]) || tray_installed())) return "QC failed or auxiliary tray already installed";
        if (stage==1 && specimen_identity_used("",campaign_tray_lot(lot))) return "Tray identity occupied";
        if (campaign_crusher_lot_!=lot || campaign_crusher_step_!=0 || !can_seat_campaign_crusher(lot)) return "Seat the processed lot at the fixture";
        const auto& s=runtime_.snapshot();
        if (!s.computation_operational || s.power_allocated_computation_w<25.0) return "Powered computation required";
        if (s.stored_energy_j<tray_work_j[stage]) return "Insufficient stored energy";
        return {};
    }
    [[nodiscard]] const SpecimenProvenance* installed_lens() const {
        for (const auto& [id,r]:specimen_receipts_) if (r.lens_stages.size()==4) return &r;
        return nullptr;
    }
    // Effective horizontal resolution of the optical feed: the measured QC value
    // of the installed lens, else the original 160-pixel damaged eye.
    [[nodiscard]] double optical_resolution_px() const {
        const auto* r=installed_lens();
        return r ? r->lens_stages[2].measurement : static_cast<double>(lens_baseline_px);
    }
    // What the eye resolves across the field with its steering mirror: the lens's
    // own detail times the image steps it can stitch, up to the display's 1920.
    // A moving hull only holds still long enough for half of them.
    [[nodiscard]] double eye_feed_px(bool moving) const {
        const double lens=optical_resolution_px();
        const int steps=!installed_lens() ? 1 : upgrades_.contains("fine-scan") ? scan_fine_steps : upgrades_.contains("scan-mirror") ? scan_mirror_steps : 1;
        const double full=std::min(scan_max_px,lens*steps);
        return moving ? std::max(lens,full/2) : full;
    }

    // ---- Basin survey (docs/BASIN_SURVEY.md): stand level, turn the eye through a
    // full circle and pick out rock worth driving to. How far it can tell a rock from
    // the ground follows from what the eye resolves, so a better eye finds more.
    // Finding locates and describes; only samples identify.
    struct BasinSite { const char* id; Vector3d center; double radius_m; double kg; bool buried{false}; };
    static constexpr double kSiteSurveyJ=1200.0;
    static constexpr std::int64_t kSiteSurveyTicks=24*SimulationClock::TicksPerSecond;
    static constexpr double kSurveyMetresPerPx=0.05;
    static constexpr double kSurveyMinIrradiance=150.0;
    [[nodiscard]] static const std::vector<BasinSite>& basin_sites() {
        static const std::vector<BasinSite> sites{
            {"crash-crag-g",{-9.0,20.5,-3.75},0.45,40.0},
            {"crash-crag-f",{20.0,40.0,-3.70},0.50,40.0},
            {"crash-crag-h",{16.0,16.0,-3.75},0.50,40.0},
            {"crash-crag-j",{6.0,27.0,-3.75},0.42,40.0},
            {"crash-crag-k",{-12.0,37.0,-3.75},0.48,40.0},
            // Buried ice: only an eye with all three filters tells it from the ground.
            {kIceSeamId,{-3.0,30.0,-3.75},0.55,ice_seam_kg},
            // Beyond the rift.
            {"crash-crag-m",{3.0,58.0,-3.75},0.52,40.0},
            {"crash-crag-p",{18.0,62.0,-3.75},0.46,40.0},
            // The basin's only red glass (docs/COLOUR_FILTER_WHEEL_MK1.md).
            {"crash-crag-u",{-5.0,61.0,-3.75},0.50,40.0},
            // Sunk in the sand up to their tops: only the flyer, looking down, tells them from the ground.
            {"crash-crag-z",{25.0,27.0,-3.88},0.44,40.0,true},
            {"crash-crag-x",{10.5,60.0,-3.88},0.44,40.0,true}};
        return sites;
    }
    [[nodiscard]] double survey_range_m() const {return eye_feed_px(false)*kSurveyMetresPerPx;}
    [[nodiscard]] bool survey_powered() const {
        const auto& s=runtime_.snapshot();
        return s.computation_operational && s.power_allocated_computation_w>=25 && s.sensors_operational &&
            s.power_allocated_sensors_w>=50 && !s.is_overheated && !s.is_energy_depleted;
    }
    [[nodiscard]] std::string basin_survey_blocker() const {
        if (!awakening_energy_active() || research_bench_ || specimen_research_preview_) return "Opening campaign only";
        if (in_flight()) return "Probe is in flight";
        if (outcrop_cut_) return "Finish the current rock job first";
        if (phase_cycle_ || tray_job_ || bulk_degas_ || strip_ || !campaign_crusher_lot_.empty() || holding_specimen()) return "Finish fixture work first";
        if (probe_motion_active()) return "Stop the probe first";
        if (!on_level_ground()) return "Stand on level ground first";
        if (!survey_powered()) return "CPU and optics power required";
        if (awakening_irradiance()<kSurveyMinIrradiance) return "Too dark to survey: wait for daylight";
        if (runtime_.snapshot().stored_energy_j<kSiteSurveyJ+1e-9) return "1200 J of stored energy required";
        return {};
    }
    bool start_basin_survey() {
        if (!basin_survey_blocker().empty()) return false;
        try {
            runtime_.consume_stored_energy_j(kSiteSurveyJ);  // prepaid; never refunded
            outcrop_cut_=OutcropCut{OutcropJobKind::Survey,"basin",ManipulatorArmId::Port,{},{},kSiteSurveyTicks,""};
            return true;
        } catch (const std::exception&) {return false;}
    }
    // What one look tells from a distance: how pale it is, and a tint once filters are mounted.
    [[nodiscard]] std::string site_appearance(const std::string& id) const {
        if (id==kIceSeamId) return "an ice seam, white and wide";
        // One grey exposure cannot tell frost from clear rock: both are pale. Reading
        // the rock's light through filters can (start_rock_reading).
        std::string look=lens_transmission_v1(id)>=scan_crystal_min_transmission || volatile_fraction_v1(id)>=0.05 ? "pale" : "dark";
        bool filters=false;
        for (const auto& [lot,r]:specimen_receipts_) filters=filters || r.filter_coat || r.filter_stages.size()==filter_work_j.size();
        if (filters && filter_band_v1(id)<filter_band_count && filter_selectivity_v1(id)>=filter_min_selectivity)
            look+=std::string(", tinted ")+filter_band_name[static_cast<std::size_t>(filter_band_v1(id))];
        return look;
    }
    void finish_basin_survey() {
        std::string found;
        const auto p=position();
        for (const auto& site:basin_sites()) {
            if (site.buried || (site.id==std::string(kIceSeamId) && mounted_filter_count()<3)) continue;
            if (deposits_.contains(site.id) || std::hypot(site.center.x-p.x,site.center.y-p.y)>survey_range_m()) continue;
            if (!add_opening_outcrop(site.id,site.center.x,site.center.y,site.center.z,site.radius_m,site.kg)) continue;
            char text[200];
            std::snprintf(text,sizeof text,"%sCrag %c, %.0f m away: %s.",found.empty()?"":" ",
                static_cast<char>(std::toupper(static_cast<unsigned char>(site.id[11]))),
                std::hypot(site.center.x-p.x,site.center.y-p.y),site_appearance(site.id).c_str());
            found+=text;
        }
        char range[160];
        std::snprintf(range,sizeof range,"Survey complete: nothing new within %.0f m, as far as this eye can tell rock from ground.",survey_range_m());
        last_outcrop_result_=found.empty() ? std::string(range) : "Survey complete. "+found;
    }
    // ---- Reading a rock's light (docs/ROCK_LIGHT_MK1.md): one exposure through each
    // mounted filter. Says what to expect before the drive; only samples prove it.
    [[nodiscard]] int mounted_filter_count() const {
        if (coated_filters()) return filter_band_count;
        int n=0;
        for (const auto* f:installed_filters()) n+=f!=nullptr;
        return n;
    }
    [[nodiscard]] int rock_pixels(const std::string& rock) const {
        const auto info=outcrop_info(rock);
        const auto body=find_body(rock);
        if (!info.exists || !body) return 0;
        const auto p=position();
        return static_cast<int>(rock_light_pixels(eye_feed_px(false),body->radius_m,std::hypot(body->center_m.x-p.x,body->center_m.y-p.y,body->center_m.z-p.z)));
    }
    // From the basin floor the spine the wreck crashed on (crest 1 m below the
    // crash point, native x -9 to 12.5) hides everything on its far side. Loose
    // rocks never hide each other: the eye stands higher than all of them.
    [[nodiscard]] bool behind_spine(const std::string& rock) const {
        const auto body=find_body(rock);
        const auto p=position();
        if (!body || (p.y>0.0)==(body->center_m.y>0.0)) return false;
        const double f=p.y/(p.y-body->center_m.y);
        const double x=p.x+f*(body->center_m.x-p.x), z=p.z+f*(body->center_m.z+body->radius_m-p.z);
        return x>-9.0 && x<12.5 && z<-1.0;
    }
    [[nodiscard]] double rock_reading_j() const {return rock_light_setup_j+rock_light_band_j*mounted_filter_count();}
    [[nodiscard]] double rock_reading_seconds() const {return rock_light_band_seconds*mounted_filter_count();}
    [[nodiscard]] std::string rock_reading_blocker(const std::string& rock) const {
        if (!awakening_energy_active() || research_bench_ || specimen_research_preview_) return "Opening campaign only";
        if (in_flight()) return "Probe is in flight";
        if (outcrop_cut_) return "Finish the current rock job first";
        if (phase_cycle_ || tray_job_ || bulk_degas_ || strip_ || !campaign_crusher_lot_.empty() || holding_specimen()) return "Finish fixture work first";
        if (!outcrop_info(rock).exists) return "Find the rock first";
        if (mounted_filter_count()==0) return "Mount a colour filter first: one grey picture cannot tell frost from clear rock";
        if (probe_motion_active()) return "Stop the probe first";
        if (!survey_powered()) return "CPU and optics power required";
        if (awakening_irradiance()<kSurveyMinIrradiance) return "Too dark to read: wait for daylight";
        if (behind_spine(rock)) return "The rock spine hides it from here: read it from the other side";
        const int px=rock_pixels(rock);
        if (px<rock_light_min_px) return "Only "+std::to_string(px)+" pixels across from here: get closer or sharpen the eye";
        const auto* had=rock_reading(rock);
        if (had && rock_light_spread_v1(mounted_filter_count(),px)>=rock_light_spread_v1(had->bands,had->pixels)-1e-12)
            return "This would be no sharper than the reading you have: get closer, add a filter or sharpen the eye";
        if (runtime_.snapshot().stored_energy_j<rock_reading_j()+1e-9) return std::to_string(static_cast<int>(rock_reading_j()))+" J of stored energy required";
        return {};
    }
    bool start_rock_reading(const std::string& rock) {
        if (!rock_reading_blocker(rock).empty()) return false;
        try {
            runtime_.consume_stored_energy_j(rock_reading_j());  // prepaid; never refunded
            outcrop_cut_=OutcropCut{OutcropJobKind::Reading,rock,ManipulatorArmId::Port,{},{},
                static_cast<std::int64_t>(rock_reading_seconds()*SimulationClock::TicksPerSecond),""};
            return true;
        } catch (const std::exception&) {return false;}
    }
    [[nodiscard]] const RockLightReading* rock_reading(const std::string& rock) const {
        const auto it=std::find_if(readings_.begin(),readings_.end(),[&](const auto& r){return r.rock==rock;});
        return it==readings_.end() ? nullptr : &*it;
    }
    void finish_rock_reading(const std::string& rock) {
        const auto r=rock_light_reading_v1(rock,runtime_.tick(),mounted_filter_count(),rock_pixels(rock));
        const auto it=std::find_if(readings_.begin(),readings_.end(),[&](const auto& o){return o.rock==rock;});
        if (it==readings_.end()) readings_.push_back(r); else *it=r;
        char text[260];
        std::snprintf(text,sizeof text,"Light read in %d colour%s, %d pixels across: gas %.1f%% ± %.1f, clear %.0f%% ± %.0f. In short: %s.",
            r.bands,r.bands==1?"":"s",r.pixels,100*r.gas,100*r.gas_error,100*r.clear,100*r.clear_error,rock_light_words(r).c_str());
        last_outcrop_result_=text;
    }
    std::vector<RockLightReading> readings_{};
    // ---- Sun furnace Mk I (docs/SUN_FURNACE_MK1.md): a foil dish and a stone hearth
    // placed on the basin floor beside the wreck. It bakes by itself in daylight.
    static constexpr double kFurnaceHearthM=0.35,kFurnaceDishM=0.95;
    static constexpr double kFurnaceBuildJ=4000.0,kFurnaceServiceJ=300.0;
    static constexpr std::int64_t kFurnaceBuildTicks=120*SimulationClock::TicksPerSecond;
    static constexpr std::int64_t kFurnaceServiceTicks=20*SimulationClock::TicksPerSecond;
    struct FurnaceSite {Vector3d hearth,dish;};
    // Off the port bow, inside the arm's reach; the dish stands beyond the hearth.
    [[nodiscard]] FurnaceSite furnace_site() const {
        const auto p=position();
        const auto at=[&](double ahead,double left,double z) {
            const auto o=rotate_local_contact_offset({ahead,-left,0},attitude());
            return Vector3d{p.x+o.x,p.y+o.y,z};
        };
        return {at(3.0,1.7,-3.80),at(3.5,3.6,-2.55)};
    }
    [[nodiscard]] bool furnace_built() const {return furnace_built_.has_value();}
    [[nodiscard]] const std::vector<SunFurnaceLoad>& furnace_loads() const {return furnace_loads_;}
    [[nodiscard]] const SunFurnaceLoad* furnace_load() const {
        return furnace_loads_.empty() || furnace_loads_.back().taken_tick>=0 ? nullptr : &furnace_loads_.back();
    }
    [[nodiscard]] bool furnace_done() const {
        const auto* l=furnace_load();
        return l && sun_furnace_baked(*l,runtime_.tick(),salvage_.mirrors())>=1.0;
    }
    [[nodiscard]] std::string furnace_site_blocker() const {
        if (furnace_built_) return "The wreck had foil for one dish, and it is built";
        if (!off_spine() || !on_level_ground()) return "Drive down to the basin floor: the dish needs open level ground";
        const auto site=furnace_site();
        for (const auto& [c,r]:{std::pair{site.hearth,kFurnaceHearthM},std::pair{site.dish,kFurnaceDishM}}) {
            const auto level=ground_level(c.x,c.y);
            if (!level || std::abs(*level-kFloorZ)>1e-9) return "The ground to port is not level. Move farther out or turn";
            if (std::abs(c.x)<kRampHalfWidthM+3.0 && c.y<kRampFootM+5.0) return "Too close to the foot of the ramp: the way home must stay open";
            for (const auto& b:runtime_.static_bodies())
                if (std::hypot(b.center_m.x-c.x,b.center_m.y-c.y)<b.radius_m+r+0.3) return "Something is in the way to port. Move or turn";
        }
        return {};
    }
    [[nodiscard]] std::string furnace_build_blocker(int arm) const {
        if (const auto why=furnace_site_blocker(); !why.empty()) return why;
        if (probe_bulk_kg()+1e-9<sun_furnace_build_kg) {
            char b[120]; std::snprintf(b,sizeof b,"%.0f kg of drilled rock required on board; it holds %.1f kg",sun_furnace_build_kg,probe_bulk_kg());
            return b;
        }
        return tool_job_blocker(arm,furnace_site().hearth,kFurnaceHearthM,kFurnaceBuildJ,"furnace site");
    }
    bool start_furnace_build(int arm) {
        if (!furnace_build_blocker(arm).empty()) return false;
        try {
            runtime_.consume_stored_energy_j(kFurnaceBuildJ);  // prepaid; never refunded
            outcrop_cut_=OutcropCut{OutcropJobKind::FurnaceBuild,kSunFurnaceId,*arm_id(arm),rig_.arm(*arm_id(arm)).angles,
                furnace_site().hearth,kFurnaceBuildTicks,"",kFurnaceHearthM};
            return true;
        } catch (const std::exception&) {return false;}
    }
    // The rock on board to bake next: the richest measured one, else the largest unmeasured stock.
    [[nodiscard]] std::string furnace_next_rock() const {
        std::string best;
        double score=-1.0;
        for (const auto& [key,kg]:runtime_.snapshot().material_inventory_kg) {
            if (!key.starts_with("bulk:") || kg+1e-9<sun_furnace_min_load_kg) continue;
            const auto f=outcrop_measured_gas_fraction(key.substr(5));
            if (f && *f<propellant_min_fraction) continue;
            const double v=f ? 1.0+*f : kg/1000.0;
            if (v>score) {score=v; best=key.substr(5);}
        }
        return best;
    }
    // What one visit can bring on board from the jar: everything when it fits, else whole loads, oldest first.
    // Gas past what the launch takes leaves room on board for other work; the rest keeps in the jar.
    static constexpr double kGasRoomLeftKg=25.0;
    [[nodiscard]] double storage_room_kg() const {const auto& s=runtime_.snapshot(); return std::max(0.0,s.storage_capacity_kg-s.storage_used_kg);}
    [[nodiscard]] double jar_collect_kg(std::size_t* loads=nullptr) const {
        const double jar=tender_jar_kg(),room=storage_room_kg();
        if (loads) *loads=furnace_loads_.size();
        if (jar<=room+1e-9) return jar;
        const double need=departure_load_kg(),missing=need-inventory_kg(propellant_lot);
        const double take=need<=0.0 ? room : std::max(missing>0.0 ? std::min(room,missing+sun_furnace_max_load_kg) : 0.0,room-kGasRoomLeftKg);
        double kg=0.0;
        std::size_t n=0;
        for (std::size_t i=0;i<furnace_loads_.size();++i) {
            const auto& l=furnace_loads_[i];
            if (l.by_tender && l.collected_tick<0) {
                const double g=sun_furnace_gas_kg(l);
                if (kg+g>take+1e-9 || kg+g>jar+1e-9) break;   // part of the jar's gas was burned by the flyer
                kg+=g;
            }
            n=i+1;
        }
        if (loads) *loads=n;
        return kg;
    }
    // One visit takes out what has baked and puts in the next rock, whichever of the two there is.
    [[nodiscard]] std::string furnace_service_blocker(int arm) const {
        if (!furnace_built_) return "Build the furnace first";
        if (tender_ && tender_->state=="serving") return "The tender is at the hearth";
        const double jar=jar_collect_kg();
        if (salvage_.melt() && jar<=0.0) return "Metal is in the hearth: take it out first";
        if (furnace_load() && !furnace_done() && jar<=0.0) {
            char b[120]; std::snprintf(b,sizeof b,"Still baking: %.0f%% done",std::floor(100*sun_furnace_baked(*furnace_load(),runtime_.tick(),salvage_.mirrors())));
            return b;
        }
        if (!furnace_load() && furnace_next_rock().empty() && jar<=0.0 && tender_jar_kg()>0.0) return "No room on board for more gas. It keeps in the jar";
        if (!furnace_load() && furnace_next_rock().empty() && jar<=0.0) return "Bring at least 0.5 kg of drilled rock that is not known to be dry";
        const auto body=find_body(kSunFurnaceId);
        return body ? tool_job_blocker(arm,body->center_m,body->radius_m,kFurnaceServiceJ,"furnace") : "Build the furnace first";
    }
    bool start_furnace_service(int arm) {
        if (!furnace_service_blocker(arm).empty()) return false;
        try {
            runtime_.consume_stored_energy_j(kFurnaceServiceJ);  // prepaid; never refunded
            outcrop_cut_=OutcropCut{OutcropJobKind::FurnaceService,kSunFurnaceId,*arm_id(arm),rig_.arm(*arm_id(arm)).angles,{},kFurnaceServiceTicks,""};
            return true;
        } catch (const std::exception&) {return false;}
    }
    void finish_furnace_job(const OutcropCut& c) {
        char text[320];
        if (c.kind==OutcropJobKind::FurnaceBuild) {
            const auto site=furnace_site();
            if (probe_bulk_kg()+1e-9<sun_furnace_build_kg || !furnace_site_blocker().empty()) {
                last_outcrop_result_="Furnace building interrupted: the rock or the site is no longer available.";
                return;
            }
            auto staged=runtime_;
            try {
                staged.add_static_sphere_body({kSunFurnaceId,site.hearth,kFurnaceHearthM,std::string("furnace:")+kSunFurnaceId,0.0});
                staged.add_static_sphere_body({kSunFurnaceDishId,site.dish,kFurnaceDishM,"furnace-dish",0.0});
            } catch (const std::exception&) {
                last_outcrop_result_="Furnace building interrupted: the site is obstructed.";
                return;
            }
            runtime_=std::move(staged);
            for (double left=sun_furnace_build_kg; left>1e-9;) {
                const auto key=building_rock_key();
                const double kg=std::min(left,inventory_kg(key));
                runtime_.consume_stored_material_kg(key,kg);
                left-=kg;
            }
            furnace_built_=runtime_.tick();
            last_outcrop_result_="Sun furnace built: a stone hearth under a dish of the wreck's own foil. Load it with gas-rich rock.";
            return;
        }
        if (c.kind==OutcropJobKind::TenderBuild) {finish_tender_build(); return;}
        std::string said;
        const auto rock=furnace_next_rock();
        // What the tender has put by comes on board first.
        std::size_t loads=0;
        if (const double jar=jar_collect_kg(&loads); jar>0.0) {
            const bool all=loads==furnace_loads_.size();
            runtime_.add_stored_material_kg(jar,propellant_lot);
            for (std::size_t i=0;i<loads;++i) if (auto& l=furnace_loads_[i]; l.by_tender && l.collected_tick<0) l.collected_tick=runtime_.tick();
            if (all && flyer_) flyer_->jar_drawn_kg=0.0;
            std::snprintf(text,sizeof text,"Collected %.2f kg of gas from the tender's jar (tank %.2f kg).",jar,inventory_kg(propellant_lot));
            if (!all) std::snprintf(text,sizeof text,"Collected %.1f kg of gas, as much as there is room for (tank %.1f kg). %.1f kg keeps in the jar.",jar,inventory_kg(propellant_lot),tender_jar_kg());
            said=text;
            if (salvage_.melt() || (furnace_load() && !furnace_done())) {last_outcrop_result_=said; return;}
        }
        if (furnace_done()) {
            auto& l=furnace_loads_.back();
            const double gas=sun_furnace_gas_kg(l);
            const bool assay=!outcrop_measured_gas_fraction(l.outcrop_id);
            const double room=storage_room_kg();
            // The hearth always comes free: with no room on board the gas goes to the jar, and what fits nowhere blows off.
            const bool to_jar=gas>room+1e-9 && tender_ && tender_jar_kg()+gas<=tender_jar_max_kg()+1e-9;
            const double kept=to_jar ? gas : std::min(gas,room);
            l.taken_tick=runtime_.tick();
            if (to_jar) l.by_tender=true;
            else if (kept>0.0) runtime_.add_stored_material_kg(kept,propellant_lot);
            if (to_jar) std::snprintf(text,sizeof text,"%sEmptied the hearth: %.1f kg of gas went into the jar.",said.empty()?"":" ",gas);
            else if (kept+1e-9<gas) std::snprintf(text,sizeof text,"%sEmptied the hearth. The jar and the probe are full, so %.1f kg of gas blew off.",said.empty()?"":" ",gas-kept);
            else std::snprintf(text,sizeof text,"%sTook %.0f g of gas from %.1f kg of baked rock (tank %.2f kg).",said.empty()?"":" ",1000*gas,l.rock_kg,inventory_kg(propellant_lot));
            said+=text;
            if (assay) {
                const double f=outgas_measured_fraction_v1(l.outcrop_id);
                std::snprintf(text,sizeof text," This rock is %.1f%% gas: %s.",100*f,f>=propellant_min_fraction?"worth baking":"too dry to bake again");
                said+=text;
            }
        }
        // Scrap on board was brought for this hearth: it goes in next, not more rock.
        if (!said.empty() && inventory_kg(salvage_scrap_lot)+1e-9>=salvage_min_melt_kg) {last_outcrop_result_=said+" The hearth is free for the scrap."; return;}
        // Emptying the hearth can show that the waiting rock is dry.
        const auto known=rock.empty() ? std::optional<double>() : outcrop_measured_gas_fraction(rock);
        if (!rock.empty() && !(known && *known<propellant_min_fraction)) {
            const double kg=std::min(sun_furnace_max_load_kg,inventory_kg(bulk_key(rock)));
            runtime_.consume_stored_material_kg(bulk_key(rock),kg);
            furnace_loads_.push_back({rock,kg,runtime_.tick(),-1});
            std::snprintf(text,sizeof text,"%sLoaded %.1f kg. It needs about %.0f min, nights included, and bakes while you are away.",said.empty()?"":" ",
                kg,std::ceil(sun_furnace_seconds_left(furnace_loads_.back(),runtime_.tick(),salvage_.mirrors())/60.0));
            said+=text;
        }
        last_outcrop_result_=said;
    }
    // ---- Furnace tender Mk I (docs/FURNACE_TENDER_MK1.md): a worker bot that keeps the furnace fed.
    static constexpr double kTenderBuildJ=3000.0;
    static constexpr std::int64_t kTenderBuildTicks=90*SimulationClock::TicksPerSecond;
    [[nodiscard]] const std::optional<FurnaceTender>& tender() const {return tender_;}
    [[nodiscard]] double tender_jar_kg() const {return std::max(0.0,furnace_jar_kg(furnace_loads_)-(flyer_ ? flyer_->jar_drawn_kg : 0.0)-(free_flight_ ? hauler_.jar_drawn_kg : 0.0));}
    [[nodiscard]] Vector3d tender_dock() const {
        const auto h=find_body(kSunFurnaceId),d=find_body(kSunFurnaceDishId);
        return h && d ? furnace_tender_dock(h->center_m,d->center_m) : Vector3d{};
    }
    [[nodiscard]] std::string tender_build_blocker(int arm) const {
        if (tender_) return "The tender is already built";
        if (!furnace_built_) return "Build the furnace first";
        if (probe_bulk_kg()+1e-9<furnace_tender_build_kg) {
            char b[120]; std::snprintf(b,sizeof b,"%.0f kg of drilled rock required on board; it holds %.1f kg",furnace_tender_build_kg,probe_bulk_kg());
            return b;
        }
        const auto body=find_body(kSunFurnaceId);
        return body ? tool_job_blocker(arm,body->center_m,body->radius_m,kTenderBuildJ,"furnace") : "Build the furnace first";
    }
    bool start_tender_build(int arm) {
        if (!tender_build_blocker(arm).empty()) return false;
        try {
            runtime_.consume_stored_energy_j(kTenderBuildJ);  // prepaid; never refunded
            outcrop_cut_=OutcropCut{OutcropJobKind::TenderBuild,kSunFurnaceId,*arm_id(arm),rig_.arm(*arm_id(arm)).angles,{},kTenderBuildTicks,""};
            return true;
        } catch (const std::exception&) {return false;}
    }
    void finish_tender_build() {
        const auto dock=tender_dock();
        if (probe_bulk_kg()+1e-9<furnace_tender_build_kg || !tender_point_blocker(dock).empty()) {
            last_outcrop_result_="Tender assembly interrupted: the rock or its parking place is no longer available.";
            return;
        }
        auto staged=runtime_;
        try {
            staged.add_static_sphere_body({kFurnaceTenderId,dock,furnace_tender_radius_m,std::string("bot:")+kFurnaceTenderId,0.0});
        } catch (const std::exception&) {
            last_outcrop_result_="Tender assembly interrupted: its parking place is obstructed.";
            return;
        }
        runtime_=std::move(staged);
        for (double left=furnace_tender_build_kg; left>1e-9;) {
            const auto key=building_rock_key();
            const double kg=std::min(left,inventory_kg(key));
            runtime_.consume_stored_material_kg(key,kg);
            left-=kg;
        }
        FurnaceTender t;
        t.built_tick=runtime_.tick();
        t.dock_m=t.via_m=t.stop_m=dock;
        t.status="Built. Choose a crag for it.";
        tender_=t;
        last_outcrop_result_="Furnace tender built. Choose a crag and it will keep the furnace fed while you are away.";
    }
    // What stops the tender standing at a point: a body, uneven ground, or the wreck itself.
    [[nodiscard]] std::string tender_point_blocker(const Vector3d& p) const {
        const auto level=ground_level(p.x,p.y);
        if (!level || std::abs(*level-kFloorZ)>1e-9) return "the ground between is not level";
        for (const auto& o:runtime_.static_bodies()) {
            if (o.body_id==kFurnaceTenderId) continue;
            const auto d=contact_subtract(p,o.center_m);
            if (std::sqrt(contact_dot(d,d))<o.radius_m+furnace_tender_radius_m-1e-6) return o.body_id==kSunFurnaceId ? "the hearth is in the way" : "a rock is in the way";
        }
        return {};
    }
    [[nodiscard]] std::string tender_leg_blocker(const Vector3d& a,const Vector3d& b) const {
        const int n=std::max(1,static_cast<int>(std::ceil(furnace_tender_leg_m(a,b)/0.08)));
        for (int i=0;i<=n;++i) {
            const double u=static_cast<double>(i)/n;
            if (auto r=tender_point_blocker({a.x+(b.x-a.x)*u,a.y+(b.y-a.y)*u,furnace_tender_z_m}); !r.empty()) return r;
        }
        return {};
    }
    // The shortest clear way to a crag: straight, or out to one side of the furnace first.
    struct TenderRoute {Vector3d via,stop; std::string blocker; double length_m{};};
    [[nodiscard]] TenderRoute tender_route(const std::string& outcrop) const {
        TenderRoute best; best.blocker="No such crag";
        const auto rock=find_body(outcrop);
        const auto d=deposits_.find(outcrop);
        if (!furnace_built_ || !rock || d==deposits_.end() || !is_outcrop_material(d->second.deposit.material_id)) return best;
        const auto dock=tender_dock();
        const auto here=beyond_rift(dock.x,dock.y);
        if (here!=beyond_rift(rock->center_m.x,rock->center_m.y)) {best.blocker="It is across the rift from the furnace"; return best;}
        const auto body=find_body(kSunFurnaceId);
        const double ux=(dock.x-body->center_m.x)/0.62,uy=(dock.y-body->center_m.y)/0.62;
        std::string why;
        for (const auto& via:{dock,Vector3d{dock.x-1.1*uy,dock.y+1.1*ux,dock.z},Vector3d{dock.x+1.1*uy,dock.y-1.1*ux,dock.z}}) {
            const double l=furnace_tender_leg_m(rock->center_m,via),r=rock->radius_m+furnace_tender_radius_m+furnace_tender_stop_gap_m;
            if (l<=r) continue;
            const Vector3d stop{rock->center_m.x+(via.x-rock->center_m.x)*r/l,rock->center_m.y+(via.y-rock->center_m.y)*r/l,furnace_tender_z_m};
            const double length=furnace_tender_leg_m(dock,via)+furnace_tender_leg_m(via,stop);
            auto no=length>furnace_tender_range_m ? std::string("it is too far from the furnace") : tender_leg_blocker(dock,via);
            if (no.empty()) no=tender_leg_blocker(via,stop);
            if (!no.empty()) {if (why.empty()) why=no; continue;}
            if (best.blocker.empty() && best.length_m<=length) continue;
            best={via,stop,{},length};
        }
        if (!best.blocker.empty() && !why.empty()) {
            why[0]=static_cast<char>(std::toupper(static_cast<unsigned char>(why[0])));
            best.blocker=why;
        }
        return best;
    }
    [[nodiscard]] std::string tender_rock_blocker(const std::string& outcrop) const {
        if (const auto why=tender_order_blocker(outcrop); !why.empty()) return why;
        if (outcrop!=tender_->outcrop_id && tender_->state!="docked") return "Call the tender home first";
        return {};
    }
    // What stops it from working a rock at all, wherever it stands now.
    [[nodiscard]] std::string tender_order_blocker(const std::string& outcrop) const {
        if (!tender_) return "Build the tender first";
        if (const auto r=tender_route(outcrop); !r.blocker.empty()) return r.blocker;
        if (deposits_.at(outcrop).deposit.remaining_kg<sun_furnace_min_load_kg) return "It is worked out for today";
        if (const auto f=outcrop_measured_gas_fraction(outcrop); f && *f<propellant_min_fraction) return "It is known to be dry";
        return {};
    }
    // Every crag it could work, nearest first.
    [[nodiscard]] std::vector<std::string> tender_rocks() const {
        std::vector<std::pair<double,std::string>> found;
        for (const auto& [id,d]:deposits_) if (tender_rock_blocker(id).empty()) found.push_back({tender_route(id).length_m,id});
        std::sort(found.begin(),found.end());
        std::vector<std::string> out;
        for (auto& [m,id]:found) out.push_back(std::move(id));
        return out;
    }
    bool send_tender(const std::string& outcrop) {
        if (!tender_rock_blocker(outcrop).empty()) return false;
        auto& t=*tender_;
        if (outcrop!=t.outcrop_id) {
            const auto r=tender_route(outcrop);
            t.outcrop_id=outcrop; t.via_m=r.via; t.stop_m=r.stop;
            // Called home with rock on board and sent somewhere else, it tips that rock out first:
            // the hearth may be full of metal for hours, and nothing else could take it off its hands.
            t.cargo_kg=0.0;
        }
        t.working=true;
        t.status="Work started.";
        return true;
    }
    bool recall_tender() {
        if (!tender_ || !tender_->working) return false;
        auto& t=*tender_;
        t.working=false;
        if (t.state=="chiselling") {t.job_ticks_left=0; t.state="to_dock";}
        if (t.state=="to_rock") t.state="to_dock";
        t.status=t.state=="to_dock" ? "Called home." : "Stopped.";
        return true;
    }
    void advance_tender() {
        if (!tender_) return;
        auto& t=*tender_;
        const double dt=static_cast<double>(kFixedStepTicks)/SimulationClock::TicksPerSecond;
        const auto body=find_body(kFurnaceTenderId);
        if (!body) return;
        char text[200];
        if (t.state=="retracing") {
            // Its panel works out on the floor too.
            t.battery_j=std::min(furnace_tender_battery_j,t.battery_j+furnace_tender_panel_w*awakening_irradiance_w_m2(runtime_.tick())/1000.0*dt);
            if (wheel_ && wheel_->id==kFurnaceTenderId) drive_worker(t.trail,t.battery_j,t.dock_m,0.0);
            else retrace_worker(kFurnaceTenderId,t.trail,t.battery_j,t.state,t.status);
            return;
        }
        if (t.job_ticks_left>0) {
            t.job_ticks_left=std::max<std::int64_t>(0,t.job_ticks_left-kFixedStepTicks);
            if (t.job_ticks_left>0) return;
            if (t.state=="serving") {finish_tender_service(); return;}
            auto& d=deposits_.at(t.outcrop_id);
            const double kg=std::min({tender_pass_kg(),d.deposit.remaining_kg,tender_cargo_max_kg()-t.cargo_kg});
            if (kg>1e-9) {
                d.deposit.remaining_kg=std::max(0.0,d.deposit.remaining_kg-kg);
                d.extracted_kg+=kg;
                t.cargo_kg+=kg;
            }
            tender_at_rock();
            return;
        }
        if (t.state=="docked") {
            t.battery_j=std::min(furnace_tender_battery_j,t.battery_j+furnace_tender_panel_w*awakening_irradiance_w_m2(runtime_.tick())/1000.0*dt);
            if (!t.working) return;
            const auto f=outcrop_measured_gas_fraction(t.outcrop_id);
            const bool dry=f && *f<propellant_min_fraction;
            // The first load showed the rock is dry: the next one is not worth a bake, and holding on to it
            // would keep the tender from every other crag.
            if (dry) t.cargo_kg=0.0;
            const bool arm_here=outcrop_cut_ && outcrop_cut_->outcrop==kSunFurnaceId;
            const bool take=furnace_done(), met=tender_order_met();
            const bool put=!met && (take || !furnace_load()) && t.cargo_kg+1e-9>=sun_furnace_min_load_kg;
            const double full=take ? tender_jar_kg()+sun_furnace_gas_kg(*furnace_load()) : 0.0;
            if (salvage_.melt() && t.cargo_kg+1e-9>=sun_furnace_min_load_kg) {t.status="Next load ready. Metal is melting in the hearth."; return;}
            if (full>tender_jar_max_kg()+1e-9) {t.status="The gas jar is full. It waits for you to collect it."; return;}
            if (take || put) {
                if (arm_here) {t.status="Waiting for the arm to finish at the hearth."; return;}
                if (t.battery_j<furnace_tender_service_j) {t.status="Charging in the sun."; return;}
                t.battery_j-=furnace_tender_service_j;
                t.state="serving"; t.job_ticks_left=furnace_tender_service_ticks;
                t.status="Working the hearth.";
                return;
            }
            // Worker Orders Mk I: enough gas is waiting. What still bakes comes out first.
            if (met && !furnace_load()) {
                if (t.orders.stop_when_met) t.working=false;
                std::snprintf(text,sizeof text,"Order met: %.2f kg of gas in the jar. %s",tender_jar_kg(),t.working ? "It bakes more once you collect it." : "Work stopped.");
                t.status=text;
                return;
            }
            const double left=deposits_.at(t.outcrop_id).deposit.remaining_kg;
            if (dry) {t.working=false; t.status="This rock is dry. Choose another crag."; return;}
            if (left<=1e-9 || (left<sun_furnace_min_load_kg && t.cargo_kg<=1e-9)) {
                if (furnace_load()) {t.status="Its crag is worked out. Waiting for the last load."; return;}
                t.working=false; t.status=kRockGoneTender;
                return;
            }
            if (t.cargo_kg+tender_pass_kg()>tender_cargo_max_kg()+1e-9) {t.status="Next load ready, waiting for the bake."; return;}
            if (t.battery_j<furnace_tender_leave_j(t,tender_cargo_max_kg(),tender_pass_kg())) {t.status="Charging in the sun."; return;}
            if (!furnace_tender_morning(runtime_.tick())) {t.status="Waiting for morning light."; return;}
            t.state="to_rock"; t.status="On its way to the rock.";
            return;
        }
        // On the road.
        const auto ch=bot_chain({t.dock_m,t.via_m,t.stop_m});
        const double target=t.state=="to_rock" ? ch.length() : 0.0, at=bot_chain_s(ch,body->center_m);
        if (std::abs(target-at)<=1e-6) {
            runtime_.update_static_sphere_body_position(kFurnaceTenderId,bot_chain_point(ch,target));
            if (t.state=="to_dock") {t.state="docked"; if (!t.working) t.status="Parked at the furnace."; return;}
            tender_at_rock();
            return;
        }
        const double cost=furnace_tender_drive_w*dt;
        if (t.battery_j<cost) {
            // Its panel works out on the floor too, so it is late rather than lost.
            t.battery_j+=furnace_tender_panel_w*awakening_irradiance_w_m2(runtime_.tick())/1000.0*dt;
            t.status="Flat battery. Charging where it stands.";
            return;
        }
        const double step=std::min(furnace_tender_speed_mps*dt,std::abs(target-at));
        const auto next=bot_chain_point(ch,at+(target>at?step:-step));
        const auto p=runtime_.snapshot().position_m;
        const double gap=std::hypot(next.x-p.x,next.y-p.y);
        if (p.z<kFloorZ+0.5 && gap<2.6 && gap<std::hypot(body->center_m.x-p.x,body->center_m.y-p.y)) {t.status="Waiting: the wreck is in the way."; return;}
        if (const auto why=tender_point_blocker(next); !why.empty()) {t.status="Waiting: "+why+"."; return;}
        t.battery_j-=cost;
        t.status=t.state=="to_rock" ? "On its way to the rock." : t.cargo_kg>1e-9 ? (std::snprintf(text,sizeof text,"Bringing back %.1f kg.",t.cargo_kg),text) : "Coming home.";
        runtime_.update_static_sphere_body_position(kFurnaceTenderId,next);
    }
    [[nodiscard]] bool tender_order_met() const {return tender_ && worker_order_met(tender_->orders,tender_jar_kg());}
    void tender_at_rock() {
        auto& t=*tender_;
        const double left=deposits_.at(t.outcrop_id).deposit.remaining_kg;
        const double home=furnace_tender_route_m(t)/furnace_tender_speed_mps*furnace_tender_drive_w+furnace_tender_service_j;
        if (t.working && left>1e-9 && t.cargo_kg+tender_pass_kg()<=tender_cargo_max_kg()+1e-9 && t.battery_j>=furnace_tender_pass_j+home) {
            t.battery_j-=furnace_tender_pass_j;
            t.state="chiselling"; t.job_ticks_left=furnace_tender_pass_ticks;
            t.status="Chiselling rock.";
            return;
        }
        t.state="to_dock"; t.status="Coming home.";
    }
    void finish_tender_service() {
        auto& t=*tender_;
        t.state="docked"; t.status="Parked at the furnace.";
        if (furnace_done()) {
            auto& l=furnace_loads_.back();
            l.taken_tick=runtime_.tick(); l.by_tender=true;
        }
        if (furnace_load() || salvage_.melt() || t.cargo_kg+1e-9<sun_furnace_min_load_kg) return;
        const auto f=outcrop_measured_gas_fraction(t.outcrop_id);
        if (f && *f<propellant_min_fraction) return;
        if (tender_order_met()) return;   // the load it just took out was enough
        furnace_loads_.push_back({t.outcrop_id,t.cargo_kg,runtime_.tick(),-1});
        t.cargo_kg=0.0;
    }
    void advance_hauler() {
        if (!free_flight_) return;
        const double dt=static_cast<double>(kFixedStepTicks)/SimulationClock::TicksPerSecond;
        if (weld_s_>0.0 && !welded() && runtime_.snapshot().stored_energy_j>weld_w*dt+1000.0) {
            runtime_.consume_stored_energy_j(weld_w*dt);
            weld_s_=std::min(weld_total_s,weld_s_+dt);
        }
        if (dock_.print_s>0.0 || dock_.working) {
            const double had=dock_.given_gas_kg,made=dock_.print_s;
            if (digger_ && !digger_wheel_blocker(digger_->which).empty()) digger_.reset();
            if (digger_) digger_drive_step_v1(works_,*digger_,dt);
            digger_return_v1(works_,digger_ ? digger_->which : -1,dt);
            const auto dig=dig_now();
            if (tug_ && works_.station.adrift<0) tug_.reset();
            if (tug_ && tug_step_v1(*tug_,dt)) {station_place(works_.station); tug_.reset();}
            const auto keep=factory_keeps(works_);
            dock_build_v1(dock_,{dt,iron_kg(),ship_tank_kg()-inventory_kg(propellant_lot),beside_rock() && flight_still(*ship_),runtime_.snapshot().stored_energy_j>builder_print_w*dt+1000.0,
                dig.kgps,dig.ice,dig.iron,freight_keep_gas_kg(works_,dock_)+keep.gas_kg,keep.iron_kg+yard_keeps_iron_kg(works_,own_iron_kg())});
            if (dock_.done() && company_study_>1.0 && works_.center.study>=0) {
                const double extra=(company_study_-1.0)*dt;
                center_step_v1(works_.center,extra*works_.study_pace());
                neighbour_.lent_s+=extra;
            }
            if (dock_.done()) {works_step_v1(works_,dt); factory_step_v1(works_,dock_); build_list_step_v1(works_,dock_,own_iron_kg()); freight_step_v1(works_,dock_,dt); successor_step_v1(works_,dock_,own_iron_kg(),dt); yard_step_v1(works_,dock_,own_iron_kg(),dt); swarm_fill_v1(works_,dock_,own_gas_spare_kg()); center_work_v1(works_,dock_,own_iron_kg(),dt); station_step_v1(works_.station,dig.kgps,dt); collectors_step_v1(works_,dock_,own_iron_kg(),dt); family_step_v1(works_,dock_,dt);}
            if (dock_.print_s>made) runtime_.consume_stored_energy_j(builder_print_w*dt);
            if (dock_.given_gas_kg>had) {
                runtime_.add_stored_material_kg(dock_.given_gas_kg-had,propellant_lot);
                free_flight_->gas_kg=inventory_kg(propellant_lot);
            }
        }
        // Heavy metal the probe dug itself goes to the dock when it is back beside it.
        if (dock_.done() && beside_rock()) works_.hauled_heavy_kg=voyage_got(voyage_).heavy;
        if (voyage_.relief_s>0.0) {
            // It comes when it comes, but not with less than it was sent for.
            voyage_.relief_s=std::max(voyage_.relief_s-dt,dock_.gas_kg<voyage_relief_kg ? dt : 0.0);
            if (voyage_.relief_s<=0.0) {
                const double kg=std::min(voyage_relief_kg,ship_tank_kg()-inventory_kg(propellant_lot));
                dock_.gas_kg-=kg; dock_.given_gas_kg+=kg;
                runtime_.add_stored_material_kg(kg,propellant_lot);
                free_flight_->gas_kg=inventory_kg(propellant_lot);
            }
        }
        if (!hauler_.ordered && hauler_.state=="docked" && hauler_.hold_kg<=0.0) return;
        const double tank=inventory_kg(propellant_lot);
        const auto m=hauler_step_v1(hauler_,{orbit_seconds(),dt,hauler_gravity(),hauler_period_s(departure_->plan.orbit_mps),
            tank,tender_jar_kg(),hauler_.state=="loading" ? hull_plate_left_kg() : 0.0,ship_tank_kg()-tank,docked() && ship_ready(),voyage_place(voyage_.at).ice,voyage_.at>=0,rock_hold_kg()});
        if (voyage_.at>=0) voyage_.dug_kg[static_cast<std::size_t>(voyage_.at)]+=m.rock_aboard;
        if (m.gas_from_probe>0.0) runtime_.consume_stored_material_kg(propellant_lot,std::min(m.gas_from_probe,tank));
        if (m.gas_to_probe>0.0) runtime_.add_stored_material_kg(m.gas_to_probe,propellant_lot);
        if (m.gas_from_probe>0.0 || m.gas_to_probe>0.0) free_flight_->gas_kg=inventory_kg(propellant_lot);
        for (double cut=m.plate_cut; cut>1e-12;) {   // off the biggest piece first
            std::string most;
            for (const auto& b:runtime_.static_bodies()) for (const auto& sec:strip_sections)
                if (b.body_id==salvage_body_id(sec.id) && salvage_.plate_left_kg(sec.id)>0.0 && (most.empty() || salvage_.plate_left_kg(sec.id)>salvage_.plate_left_kg(most))) most=sec.id;
            if (most.empty()) break;
            const double kg=std::min(cut,salvage_.plate_left_kg(most));
            salvage_.taken_kg[most]+=kg; cut-=kg;
        }
    }
    void advance_free_flight() {
        if (!departure_ || !departure_state().in_orbit) return;
        if (!free_flight_) {
            free_flight_=FlightState{};
            runtime_.set_above_night(true);
            free_flight_->gas_kg=inventory_kg(propellant_lot);
            flight_command_={}; flight_gas_kgps_=stern_bump_mps_=tow_s_=0.0;
            stern_found_=docking_=latched_=false; stern_gas_kg_=stern_gas_full_kg; hauler_={}; weld_s_=0.0; ship_.reset(); rock_found_=false; dock_={}; works_={}; voyage_={}; wrecks_={}; ring_holds_=false; wreck_lamp_={}; world_={}; world_now_={}; world_eye_={}; world_looking_=false; worlds_={}; stars_={}; new_now_={}; new_eye_={}; legacy_.reset(); digger_.reset(); tug_.reset(); own_wheel_.reset(); station_=false;
        }
        if (latched_) {
            free_flight_=latch_step_v1(*free_flight_);
            flight_gas_kgps_=0.0;
            if (!docked()) return;
            // Joined, the stern's fans feed the bus and its tanks fill the probe's.
            runtime_.set_stern_fan_w(stern_fan_now_w());
            const double give=in_new_body() ? 0.0 : std::clamp(std::min(stern_gas_kgps*flight_step_s,launch_tank_kg-inventory_kg(propellant_lot)),0.0,stern_gas_kg_);
            if (give>0.0) {
                runtime_.add_stored_material_kg(give,propellant_lot);
                stern_gas_kg_-=give;
                free_flight_->gas_kg=inventory_kg(propellant_lot);
            }
            if (welded()) advance_ship();
            return;
        }
        const auto& s=runtime_.snapshot();
        const double before=free_flight_->gas_kg;
        if (towing() && !docking_) {
            tow_s_+=flight_step_s; flight_gas_kgps_=0.0;
            if (!tow_to_break_v1(*free_flight_,tow_fast_)) return;
            stern_found_=true;
            const double give=std::min({tow_gas_kg,stern_gas_kg_,launch_tank_kg-before});
            if (give<tow_gas_kg) {   // nothing left to dock on: it pushes the probe into the latches
                free_flight_=undock_state(docked_state(before)); free_flight_->velocity_mps={};
                latched_=true; tow_s_=0.0; return;
            }
            runtime_.add_stored_material_kg(give,propellant_lot); stern_gas_kg_-=give;
            free_flight_->gas_kg=inventory_kg(propellant_lot); docking_=true;
            return;
        }
        if (docking_ && (!s.computation_operational || before<=0.0)) {docking_=false; tow_s_=0.0;}
        // The flight computer needs its processor; without it the probe drifts.
        free_flight_=docking_ ? dock_step_v1(*free_flight_,s.mass_kg) : flight_step_v1(*free_flight_,s.computation_operational?flight_command_:FlightCommand{},
            s.computation_operational?flight_scheme():flight_schemes[0],s.mass_kg);   // mass_kg leaves cargo out
        if (const double hit=stern_contact_v1(*free_flight_); hit>0.0) stern_bump_mps_=hit;
        if (stern_reached(*free_flight_)) stern_found_=true;
        // Close, slow and tail first, the latches catch, whoever flew it there.
        if (dock_ready(*free_flight_)) {stern_found_=latched_=true; docking_=false; tow_s_=0.0; flight_command_={};}
        flight_gas_kgps_=(before-free_flight_->gas_kg)/flight_step_s;
        if (const double used=before-free_flight_->gas_kg; used>0.0) runtime_.consume_stored_material_kg(propellant_lot,std::min(used,inventory_kg(propellant_lot)));
    }
    void advance_own_ships() {
        auto& all=works_.yard.ships;
        if (all.empty()) return;
        const bool out=out_there();
        if (own_wheel_ && !out && (!beside_rock() || !flight_still(*ship_))) own_wheel_.reset();
        // Nobody flies it any more: it stays in the hall where it is, or the great ship's tug brings it in.
        for (auto& s : all) if (s.from && !s.towed() && !own_wheel_) {
            s.at.velocity_mps=s.at.rate_rps={};
            if (great_aboard(works_.station.great,s.at.position_m).ship==works_.station.great.away) s.from.reset(); else s.tow_s=0.0;
        }
        for (std::size_t i=0;i<all.size();++i) {
            auto& s=all[i];
            if (s.towed()) {
                s.tow_s+=flight_step_s;
                if (s.tow_s>=own_tow_time_s(all,i)) {s.at=own_mooring(all,i); s.tow_s=-1.0; s.from.reset();}
                continue;
            }
            OwnWheel* const w=own_wheel_ && own_wheel_->which==i ? &*own_wheel_ : nullptr;
            if (!w && s.still()) continue;
            if (w && w->held) {if (!w->asked()) continue; w->held=false;}
            if (s.from) {
                own_step_v1(s,w,flight_scheme(),[&](FlightState& at) {
                    const auto g=static_cast<std::size_t>(works_.station.great.away); const auto berth=great_berth(g); const auto& big=works_.station.great.ships[g];
                    double hit=frame_contact_v1(at,[&](const FlightState& x) {return great_touch(berth,big,x,s.shape);});
                    for (std::size_t k=0;k<all.size();++k) {
                        const auto& o=all[k];
                        if (k==i || !came_along(k) || own_apart_m(o.at.position_m,at.position_m)>o.shape.reach_m+s.shape.reach_m) continue;
                        for (const auto& b : o.shape.balls) hit=std::max(hit,frame_contact_v1(at,[&](const FlightState& x) {return own_touch(x,s.shape,b.r,[&](auto&& f) {f(own_ball_m(o.at,b));});}));
                    }
                    return hit;
                });
                advance_out(s);
                continue;
            }
            own_step_v1(s,w,flight_scheme(),[&](FlightState& at) {
                double hit=frame_contact_v1(at,[&](const FlightState& x) {return own_rock_touch(x,s.shape);});
                hit=std::max(hit,frame_contact_v1(at,[&](const FlightState& x) {return own_touch(x,s.shape,dock_beam_m,[&](auto&& f) {dock_points(dock_standing(dock_),f);});}));
                hit=std::max(hit,frame_contact_v1(at,[&](const FlightState& x) {return own_touch(x,s.shape,yard_ball_m,[](auto&& f) {yard_points(f);});}));
                if (const int places=station_places(works_.center.level); places>0)
                    hit=std::max(hit,frame_contact_v1(at,[&](const FlightState& x) {return own_touch(x,s.shape,boom_ball_m,[&](auto&& f) {boom_points(places,f);});}));
                const auto off=[&](const FlightState& body) {
                    return frame_contact_v1(at,[&](const FlightState& x) {auto t=probe_own_touch(body,x,s.shape); for (auto& o : t.out) o=-o; return t;});
                };
                for (std::size_t g=0;g<works_.station.great.ships.size();++g) if (const auto& big=works_.station.great.ships[g]; big.home() && static_cast<int>(g)!=works_.station.great.away) {
                    const auto berth=great_berth(g);
                    hit=std::max(hit,frame_contact_v1(at,[&](const FlightState& x) {return great_touch(berth,big,x,s.shape);}));
                }
                if (voyage_.home() && ship_home()) hit=std::max(hit,off(*ship_));
                if (legacy_) hit=std::max(hit,off(legacy_->at));
                for (std::size_t k=0;k<all.size();++k) {
                    const auto& o=all[k];
                    if (k==i || o.towed() || own_apart_m(o.at.position_m,at.position_m)>o.shape.reach_m+s.shape.reach_m) continue;
                    for (const auto& b : o.shape.balls) hit=std::max(hit,frame_contact_v1(at,[&](const FlightState& x) {return own_touch(x,s.shape,b.r,[&](auto&& f) {f(own_ball_m(o.at,b));});}));
                }
                return hit;
            });
            if (const int g=great_beside(works_.station.great,s.at.position_m,false); w && g>=0) works_.station.great.ships[static_cast<std::size_t>(g)].visited=true;
            if (own_lost(works_.station.great,s.at.position_m,rock_centre_m)) {
                if (w) own_wheel_.reset();
                s.at.velocity_mps=s.at.rate_rps={}; s.tow_s=0.0;
            }
        }
    }
    // The swarm goes where the ship goes, and round a world by itself.
    void advance_swarm() {
        auto& s=works_.yard.swarm;
        if (!s) return;
        if (worlds_.home()) {if (s->stage=="aboard") s->stage="dock"; return;}
        if (!s->away() || !worlds_.there()) return;
        auto& w=worlds_.worlds[static_cast<std::size_t>(worlds_.at)];
        const auto& facts=new_place(worlds_.seed,static_cast<std::size_t>(worlds_.at),0).facts;
        if (swarm_step_v1(*s,facts,w.chart,world_time_s(),flight_step_s))
            for (std::size_t k=0;k<new_site_count;++k) w.sites[k].scanned=std::max(w.sites[k].scanned,chart_site_share(w.chart,facts.sites[k]));
        if (s->stage!="aboard") return;
        // What the ship can spare after the way home goes into their tanks.
        const double kg=std::min(s->count*(s->each.gas_kg-s->gas_kg),ship_gas_spare_kg());
        if (kg>0.0) {runtime_.consume_stored_material_kg(propellant_lot,kg); works_.yard.lent_kg+=kg; s->gas_kg=std::min(s->each.gas_kg,s->gas_kg+kg/s->count); ship_->gas_kg=free_flight_->gas_kg=inventory_kg(propellant_lot);}
    }
    [[nodiscard]] double ship_gas_spare_kg() const {
        const double tank=inventory_kg(propellant_lot);
        if (carrier()) return std::max(0.0,tank-world_spare_kg);      // somebody else brings it home
        return std::max(0.0,tank-world_burn_kg(new_burn_mps(new_facts(worlds_.at),world_.made(5)),whole_dry_kg()+tank,ship_craft().exhaust_mps)-world_spare_kg);
    }
    // Nothing solid lets the ship in, under its own jets or in tow: a save from inside one is refused.
    // Returns how hard it struck, or 0.
    double keep_ship_outside() {
        double hardest=0.0;
        const auto knock=[&](double hit) {if (hit>0.0) {stern_bump_mps_=hit; hardest=std::max(hardest,hit);}};
        knock(place_contact_v1(*ship_,voyage_.at));
        if (voyage_.at<0) knock(dock_contact_v1(*ship_,dock_standing(dock_)));
        if (voyage_.at<0 && works_.yard.paid(yard_bot)) knock(yard_contact_v1(*ship_));
        if (voyage_.at<0) for (const auto& o : works_.yard.ships) if (!o.towed()) knock(frame_contact_v1(*ship_,[&](const FlightState& x) {return probe_own_touch(x,o.at,o.shape);}));
        if (legacy_ && voyage_.home()) knock(legacy_contact_v1(*ship_,legacy_->at));
        return hardest;
    }
    void advance_ship() {
        const double tank=inventory_kg(propellant_lot);
        if (!ship_) {ship_=whole_home(tank); flight_command_={};}
        const double stored=runtime_.snapshot().stored_energy_j;
        dock_.iron_kg-=ring_make_v1(wrecks_.ring,std::max(0.0,iron_kg()),ship_home() && beside_rock() ? dock_.iron_kg : 0.0,flight_step_s);
        ring_holds_=ring_step_v1(wrecks_.ring,ship_home() && !voyage_.under_way() && !ship_held() && !towing() && tank>0.0 && runtime_.snapshot().computation_operational
            && flight_command_.push[0]>0.0 && !flight_command_.brake,stored,flight_step_s);
        if (ring_holds_) runtime_.consume_stored_energy_j(ring_field_w*flight_step_s);
        ship_->gas_kg=tank;
        advance_own_ships();
        if (world_.home() && !world_looking_) {}
        else living_world_step_v1(world_,world_now_,world_eye_,world_looking_,world_time_s(),flight_step_s);
        if (world_.read()) world_looking_=false;
        make_world_ideas();
        // What is kept of its flight is where it lay beside the rock, and there it comes back to.
        star_way_step_v1(star_universe(stars_,worlds_),stars_,worlds_,flight_step_s);
        gather_at_star();
        if (new_worlds_grow_v1(worlds_,world_time_s())) new_now_.stopped="Water gathers in the low ground. The rover has driven up to the shore.";
        if (!worlds_.home()) new_worlds_step_v1(worlds_,new_now_,new_eye_,world_time_s(),flight_step_s);
        if (new_now_.kin.near && worlds_.kin.answered && worlds_.kin.star==-1) kin_points(star_universe(stars_,worlds_),stars_,worlds_);
        if (auto& great=works_.station.great; worlds_.home()) great.away=-1;
        else if (great.away>=0 && worlds_.there()) great.ships[static_cast<std::size_t>(great.away)].sailed=true;
        advance_swarm();
        if (!ship_home()) {flight_gas_kgps_=0.0; return;}
        const auto& s=runtime_.snapshot();
        const double dry=whole_dry_kg();
        if (voyage_.under_way()) {
            voyage_step_v1(voyage_,*ship_,voyage_orbit_mps(),dry,flight_step_s,ship_craft().exhaust_mps);
            flight_gas_kgps_=(tank-ship_->gas_kg)/flight_step_s;
            if (const double used=tank-ship_->gas_kg; used>0.0) runtime_.consume_stored_material_kg(propellant_lot,std::min(used,tank));
            ship_->gas_kg=free_flight_->gas_kg=inventory_kg(propellant_lot);
            return;
        }
        if (towing()) {
            tow_s_+=flight_step_s; flight_gas_kgps_=0.0;
            if (!tow_to_rock_v1(*ship_,tow_fast_,dock_.print_s>0.0 ? tow_dock_m : tow_rock_m)) {
                if (keep_ship_outside()>0.0 && place_gap_m(*ship_,voyage_.at)>rock_haul_m) tow_round_v1(*ship_);
                return;
            }
            tow_s_=0.0; rock_found_=true;
            if (voyage_.any()) voyage_.reached=true;
            // It had its hold full of rock by then, and the ice in it is gas to go on with.
            hauler_.cargo="rock"; hauler_.hold_kg=rock_hold_kg(); ++hauler_.trips; hauler_.keep_going=false; hauler_.arrive_s=-1.0;
            return;
        }
        // Holding still for the hauler is the one thing that goes on while the rest of it sleeps.
        const FlightCommand still{{},{},true};
        ship_=ship_held() ? hauler_.cargo=="rock" || (!hauler_.ordered && hauler_.state=="docked") ? flight_step_v1(*ship_,still,flight_schemes[1],dry,nullptr,whole_craft) : whole_level_step_v1(*ship_,dry) : flight_step_v1(*ship_,s.computation_operational?flight_command_:FlightCommand{},
            s.computation_operational?flight_scheme():flight_schemes[0],dry,nullptr,ring_holds_ ? ring_craft(ship_craft()) : ship_craft());
        keep_ship_outside();
        if (voyage_.at==wreck_place) {
            if (const double hit=wreck_contact_v1(*ship_); hit>0.0) stern_bump_mps_=hit;
            wrecks_step_v1(wrecks_,wreck_lamp_,*ship_,flight_step_s);
        } else wreck_lamp_={};
        if (place_reached(*ship_,voyage_.at)) {if (voyage_.at<0) rock_found_=true; if (voyage_.any()) voyage_.reached=true;}
        flight_gas_kgps_=(tank-ship_->gas_kg)/flight_step_s;
        if (const double used=tank-ship_->gas_kg; used>0.0) runtime_.consume_stored_material_kg(propellant_lot,std::min(used,tank));
        ship_->gas_kg=free_flight_->gas_kg=inventory_kg(propellant_lot);
        // Fast enough along the road, and with gas to stop at the end of it: it is on its way.
        if (voyage_.plotted() && voyage_fast(voyage_,ship_->velocity_mps,voyage_orbit_mps())
            && ship_->gas_kg>1.05*voyage_burn_kg(voyage_burn_mps(voyage_.at,voyage_.to,voyage_orbit_mps()),dry+ship_->gas_kg,ship_craft().exhaust_mps)) {
            voyage_.left_s=voyage_way_s(voyage_.at,voyage_.to); voyage_.reached=false; voyage_.relief_s=0.0;
            flight_command_={};
        }
    }
    std::optional<WorkerWheel> wheel_{};      // the player at a worker's controls; session-only
    std::optional<DepartureFlight> departure_{};
    std::optional<FlightState> free_flight_{};
    FlightCommand flight_command_{};
    double flight_gas_kgps_{};  // what the jets take right now
    double stern_bump_mps_{};   // the last touch
    bool stern_found_{};
    double tow_s_{}, tow_fast_{};      // seconds in tow, 0 when not; a save holds the drift, and the tow is called again
    bool docking_{}, latched_{};
    std::optional<LegacyBody> legacy_{};   // the body the player is not in, once there are two
    std::optional<DiggerWheel> digger_;
    std::optional<Tug> tug_;
    std::optional<OwnWheel> own_wheel_;
    Hauler hauler_{};
    double weld_s_{};
    std::optional<FlightState> ship_{};
    SpaceDock dock_{};
    DockWorks works_{};
    Voyage voyage_{};
    bool ring_holds_{};   // just now
    OldWrecks wrecks_{};
    WreckLamp wreck_lamp_{};         // the player's lamp at a record, never saved
    LivingWorld world_{};
    WorldNow world_now_{};           // the animals just now, never saved
    WorldEye world_eye_{};
    bool world_looking_{};           // the eye held on its light; never saved
    StarWay stars_{};                // other suns, and the way there (star_way.hpp)
    NewWorlds worlds_{};             // those found in the sky (new_worlds.hpp)
    NewNow new_now_{};
    WorldEye new_eye_{};
    bool station_{};                 // held in place while time is let go; never saved
    bool rock_found_{};
    double stern_gas_kg_{stern_gas_full_kg};
    std::size_t flight_scheme_{1};   // the forgiving one until the player chooses
    std::optional<FurnaceTender> tender_{};
    std::optional<Flyer> flyer_{};
    double flyer_push_mps2_{};   // what its jets give right now, for the eye and ear
    std::string flyer_found_{};  // what this flight has found
    std::optional<std::int64_t> furnace_built_{};
    std::vector<SunFurnaceLoad> furnace_loads_{};
    // ---- Salvage Mk I (docs/SALVAGE_MK1.md): the sections cut off the wreck lie on the
    // basin floor. Cut one up, melt the scrap in the sun furnace, cast parts beside it.
    static constexpr std::int64_t kSalvagePassTicks=60*SimulationClock::TicksPerSecond;
    [[nodiscard]] const Salvage& salvage() const {return salvage_;}
    [[nodiscard]] double tender_jar_max_kg() const {return salvage_.jar_max_kg(furnace_tender_jar_kg);}
    [[nodiscard]] double cut_pass_kg() const {return salvage_.parts.contains("tender-sled") ? salvage_sled_pass_kg : salvage_pass_kg;}
    [[nodiscard]] double cut_pass_j() const {return salvage_.parts.contains("tender-sled") ? salvage_sled_pass_j : salvage_pass_j;}
    [[nodiscard]] double tender_cargo_max_kg() const {return salvage_.parts.contains("tender-sled") ? tender_sled_cargo_kg : furnace_tender_cargo_kg;}
    [[nodiscard]] double tender_pass_kg() const {return salvage_.parts.contains("tender-sled") ? tender_sled_pass_kg : furnace_tender_pass_kg;}
    [[nodiscard]] double floor_max_mps() const {return salvage_.parts.contains("road-wheels") ? road_wheels_max_mps : kFloorMaxMps;}
    [[nodiscard]] std::string salvage_blocker(int arm,const std::string& section) const {
        if (salvage_section_kg(section)<=0.0) return "Unknown wreck section";
        if (!section_stripped(section)) return "Cut it off the wreck first";
        const auto body=find_body(salvage_body_id(section));
        if (!body) return "It has not come to rest yet";
        if (salvage_.left_kg(section)<=1e-9) return "Nothing left in it that this furnace can melt";
        const double kg=std::min(cut_pass_kg(),salvage_.left_kg(section));
        const auto& s=runtime_.snapshot();
        if (s.storage_used_kg+kg>s.storage_capacity_kg+1e-9) return "Probe storage is full";
        return tool_job_blocker(arm,body->center_m,body->radius_m,cut_pass_j(),"wreckage");
    }
    bool start_salvage(int arm,const std::string& section) {
        return salvage_blocker(arm,section).empty() && begin_metal_job(OutcropJobKind::Salvage,salvage_body_id(section),arm,cut_pass_j(),kSalvagePassTicks,section);
    }
    [[nodiscard]] bool metal_done() const {const auto* m=salvage_.melt(); return m && salvage_melted(*m,runtime_.tick(),salvage_.mirrors())>=1.0;}
    // One visit pours what has melted and puts in the next scrap, whichever there is.
    [[nodiscard]] std::string metal_service_blocker(int arm) const {
        if (!furnace_built_) return "Build the furnace first";
        if (tender_ && tender_->state=="serving") return "The tender is at the hearth";
        if (furnace_load()) return "Rock is in the hearth: take it out first";
        if (const auto* m=salvage_.melt(); m && !metal_done()) {
            char b[120]; std::snprintf(b,sizeof b,"Still melting: %.0f%% done",std::floor(100*salvage_melted(*m,runtime_.tick(),salvage_.mirrors())));
            return b;
        }
        if (!salvage_.melt() && inventory_kg(salvage_scrap_lot)+1e-9<salvage_min_melt_kg) return "Bring at least 1 kg of scrap from the wreck's fallen sections";
        return at_furnace(arm,kFurnaceServiceJ);
    }
    // Without reload the hearth stays empty after the pour, free for rock.
    bool start_metal_service(int arm,bool reload=true) {
        if (!reload && !metal_done()) return false;
        return metal_service_blocker(arm).empty() && begin_metal_job(OutcropJobKind::MetalService,kSunFurnaceId,arm,kFurnaceServiceJ,kFurnaceServiceTicks,reload?"":"pour");
    }
    [[nodiscard]] std::string cast_blocker(int arm,const std::string& id) const {
        const auto* p=salvage_part(id);
        if (!p) return "Unknown part";
        if (salvage_.parts.contains(id)) return "Already cast and fitted";
        if (!furnace_built_) return "Build the furnace first";
        if (id=="gas-bottle" && !tender_) return "Build the furnace tender first: the bottle is for its gas";
        if (id=="launch-tank" && !tender_) return "Build the furnace tender first: it fills the tank";
        if (id=="flyer" && !tender_) return "Build the furnace tender first: the flyer runs on gas from its jar";
        if (id=="flyer" && !flyer_spot()) return "The flyer needs a clear place to stand near the furnace";
        if (id=="launch-nozzle" && !installed_thruster()) return "Install the thruster first: the nozzle is made to match it";
        if (id=="tender-sled" && !tender_) return "Build the furnace tender first: the sled is for it to pull";
        for (std::size_t i=1;i<mirror_rows.size();++i)
            if (id==mirror_rows[i].id && !salvage_.parts.contains(mirror_rows[i-1].id)) return "Cast the row before it first";
        if (tender_ && tender_->state=="serving") return "The tender is at the hearth";
        if (inventory_kg(salvage_metal_lot)+1e-9<p->metal_kg) {
            char b[120]; std::snprintf(b,sizeof b,"%.0f kg of metal required; %.1f kg on board",p->metal_kg,inventory_kg(salvage_metal_lot));
            return b;
        }
        return at_furnace(arm,p->energy_j);
    }
    bool start_cast(int arm,const std::string& id) {
        if (!cast_blocker(arm,id).empty()) return false;
        const auto* p=salvage_part(id);
        return begin_metal_job(OutcropJobKind::CastPart,kSunFurnaceId,arm,p->energy_j,p->ticks,id);
    }
private:
    Salvage salvage_{};
    [[nodiscard]] std::string at_furnace(int arm,double energy_j) const {
        const auto body=find_body(kSunFurnaceId);
        return body ? tool_job_blocker(arm,body->center_m,body->radius_m,energy_j,"furnace") : "Build the furnace first";
    }
    bool begin_metal_job(OutcropJobKind kind,const std::string& body,int arm,double energy_j,std::int64_t ticks,const std::string& detail) {
        try {
            runtime_.consume_stored_energy_j(energy_j);  // prepaid; never refunded
            outcrop_cut_=OutcropCut{kind,body,*arm_id(arm),rig_.arm(*arm_id(arm)).angles,{},ticks,detail};
            return true;
        } catch (const std::exception&) {return false;}
    }
    // Puts every cut section that is not on the ground yet at the first resting place clear of
    // everything there: right after a cut, and when a save from before salvage is loaded.
    void settle_sections() {
        for (std::size_t i=0;i<strip_sections.size();++i) {
            const std::string id=strip_sections[i].id;
            if (!section_stripped(id) || find_body(salvage_body_id(id))) continue;
            for (std::size_t k=0;k<salvage_rests.size();++k) {
                const auto& at=salvage_rests[(i+k)%salvage_rests.size()];
                if (!rest_clear(at)) continue;
                auto staged=runtime_;
                try {
                    staged.add_static_sphere_body({salvage_body_id(id),{at.x,at.y,salvage_hulk_z_m},salvage_hulk_radius_m,salvage_material_id(id),0.0});
                } catch (const std::exception&) {continue;}
                runtime_=std::move(staged);
                break;
            }
        }
    }
    [[nodiscard]] bool rest_clear(const SalvageRest& at) const {
        const auto p=position();
        if (std::hypot(p.x-at.x,p.y-at.y)<salvage_hulk_radius_m+3.0) return false;
        for (const auto& b:runtime_.static_bodies())
            if (std::hypot(b.center_m.x-at.x,b.center_m.y-at.y)<b.radius_m+salvage_hulk_radius_m+0.6) return false;
        if (!tender_) return true;
        const auto off=[&](const Vector3d& a,const Vector3d& b) {
            const double dx=b.x-a.x,dy=b.y-a.y,ll=dx*dx+dy*dy;
            const double u=ll<=0.0 ? 0.0 : std::clamp(((at.x-a.x)*dx+(at.y-a.y)*dy)/ll,0.0,1.0);
            return std::hypot(at.x-a.x-u*dx,at.y-a.y-u*dy);
        };
        return std::min(off(tender_->dock_m,tender_->via_m),off(tender_->via_m,tender_->stop_m))>=salvage_hulk_radius_m+furnace_tender_radius_m+0.3;
    }
    void finish_metal_job(const OutcropCut& c) {
        char text[320];
        const auto& s=runtime_.snapshot();
        if (c.kind==OutcropJobKind::Salvage) {
            const double kg=std::min(cut_pass_kg(),salvage_.left_kg(c.detail));
            if (kg<=1e-9 || s.storage_used_kg+kg>s.storage_capacity_kg+1e-9) {last_outcrop_result_="Cutting interrupted: probe storage is full."; return;}
            runtime_.add_stored_material_kg(kg,salvage_scrap_lot);
            salvage_.taken_kg[c.detail]+=kg;
            std::snprintf(text,sizeof text,"Cut %.1f kg of scrap (%.1f kg on board). About %.0f kg is left in it.",kg,inventory_kg(salvage_scrap_lot),salvage_.left_kg(c.detail));
            last_outcrop_result_=text;
            return;
        }
        if (c.kind==OutcropJobKind::CastPart) {
            const auto* p=salvage_part(c.detail);
            if (!p || inventory_kg(salvage_metal_lot)+1e-9<p->metal_kg) {last_outcrop_result_="Casting interrupted: the metal is no longer on board."; return;}
            if (c.detail=="flyer" && !build_flyer()) {last_outcrop_result_="Casting interrupted: the flyer has no clear place to stand."; return;}
            runtime_.consume_stored_material_kg(salvage_metal_lot,std::min(p->metal_kg,inventory_kg(salvage_metal_lot)));
            salvage_.parts[c.detail]=runtime_.tick();
            if (c.detail=="road-wheels") std::snprintf(text,sizeof text,"Road wheels cast and fitted. The belts now run at up to %.1f m/s on open ground, from %.2f.",road_wheels_max_mps,kFloorMaxMps);
            else if (c.detail=="fan-array") {
                runtime_.install_awakening_fan();
                std::snprintf(text,sizeof text,"Fan array cast and unfolded. It adds up to %.0f W in full light.",fan_array_peak_w);
            }
            else if (c.detail.starts_with("mirror-row-")) std::snprintf(text,sizeof text,"%s cast and aimed at the hearth. The furnace now gathers light from %.0f m2, from %.0f with its dish alone.",p->name,sun_furnace_area_m2(runtime_.tick(),salvage_.mirrors()),sun_furnace_dish_m2);
            else if (c.detail=="launch-tank") std::snprintf(text,sizeof text,"Launch tank cast. It stands at the furnace and holds up to %.0f kg of gas.",launch_tank_kg);
            else if (c.detail=="flyer") std::snprintf(text,sizeof text,"Flyer cast. It stands beside the furnace and fills its tank from the jar. Send it to search the basin, or press Q to fly it.");
            else if (c.detail=="launch-nozzle") std::snprintf(text,sizeof text,"Launch nozzle cast and mounted beside the thruster. A launch flies on both, with twice the thrust.");
            else if (c.detail=="tender-sled") std::snprintf(text,sizeof text,"Sled cast and hitched to the tender. It brings %.0f kg a trip, from %.0f.",tender_sled_cargo_kg,furnace_tender_cargo_kg);
            else std::snprintf(text,sizeof text,"Gas bottle cast and fitted at the furnace. It holds %.0f kg for you, from %.0f.",gas_bottle_jar_kg,furnace_tender_jar_kg);
            last_outcrop_result_=text;
            return;
        }
        std::string said;
        if (metal_done()) {
            auto& m=salvage_.melts.back();
            if (s.storage_used_kg+m.kg>s.storage_capacity_kg+1e-9) {last_outcrop_result_="Furnace work stopped: probe storage has no room for the metal."; return;}
            runtime_.add_stored_material_kg(m.kg,salvage_metal_lot);
            m.taken_tick=runtime_.tick();
            std::snprintf(text,sizeof text,"Poured %.1f kg of metal into ingots (%.1f kg on board).",m.kg,inventory_kg(salvage_metal_lot));
            said=text;
        }
        if (c.detail!="pour" && !salvage_.melt() && !furnace_load() && inventory_kg(salvage_scrap_lot)+1e-9>=salvage_min_melt_kg) {
            const double kg=std::min(salvage_.max_melt_kg(runtime_.tick()),inventory_kg(salvage_scrap_lot));
            runtime_.consume_stored_material_kg(salvage_scrap_lot,kg);
            salvage_.melts.push_back({kg,runtime_.tick(),-1});
            std::snprintf(text,sizeof text,"%sLoaded %.1f kg of scrap. It needs about %.0f min to melt, nights included.",said.empty()?"":" ",kg,
                std::ceil(salvage_melt_seconds_left(salvage_.melts.back(),runtime_.tick(),salvage_.mirrors())/60.0));
            said+=text;
        }
        last_outcrop_result_=said;
    }
public:
    [[nodiscard]] std::string lens_blocker(const std::string& lot,int stage) const {
        if (research_bench_ || specimen_research_preview_) return "Campaign physical intake required";
        if (phase_cycle_ || tray_job_) return "Fixture process active";
        const auto it=specimen_receipts_.find(lot);
        if (it==specimen_receipts_.end() || !it->second.cast_evidence) return "Cast blank required";
        const auto& r=it->second;
        if (stage<0 || stage>3 || r.lens_stages.size()!=static_cast<std::size_t>(stage)) return "Complete preceding lens stages";
        if (stage>0 && !lens_transmission_pass(r.lens_stages[0])) {
            char details[160];
            std::snprintf(details,sizeof(details),"Transmission %.0f%% is below the %.0f%% lens requirement; screen another cast blank",
                100*r.lens_stages[0].measurement,100*lens_min_transmission);
            return details;
        }
        if (stage==1 && inventory_kg(campaign_cast_lot(lot))<lens_feed_kg) return "Cast blank below the 20 g lens feed";
        if (stage==1 && (specimen_identity_used("",campaign_lens_lot(lot)) || specimen_identity_used("",campaign_lens_scrap_lot(lot))))
            return "Lens output identity occupied";
        if (stage==3 && !lens_qc_pass(r.lens_stages[2])) {
            char details[160];
            std::snprintf(details,sizeof(details),"Lens QC failed: %.0f px resolved, %d px required; the original optic stays in service",
                r.lens_stages[2].measurement,lens_min_px);
            return details;
        }
        if (stage==3 && installed_lens()) return "A lens is already installed";
        if (campaign_crusher_lot_!=lot || campaign_crusher_step_!=0 || !can_seat_campaign_crusher(lot)) return "Seat the cast blank at the fixture";
        const auto& s=runtime_.snapshot();
        if (!s.computation_operational || s.power_allocated_computation_w<25.0) return "Powered computation required";
        if (stage!=1 && (!s.sensors_operational || s.power_allocated_sensors_w<50.0)) return "Powered optics required";
        if (s.stored_energy_j<lens_work_j[stage]) return "Insufficient stored energy";
        return {};
    }
    // Colour Filter Wheel Mk I (docs/COLOUR_FILTER_WHEEL_MK1.md).
    [[nodiscard]] std::array<const SpecimenProvenance*,filter_band_count> installed_filters() const {
        std::array<const SpecimenProvenance*,filter_band_count> bands{};
        for (const auto& [id,r]:specimen_receipts_) if (r.filter_stages.size()==3) {
            const int b=filter_band_v1(r.source_body_id);
            if (b<filter_band_count) bands[b]=&r;
        }
        return bands;
    }
    [[nodiscard]] bool coated_filters() const {
        for (const auto& [id,r]:specimen_receipts_) if (r.filter_coat) return true;
        return false;
    }
    // Which colours the wheel holds, and how cleanly each splits off.
    [[nodiscard]] double filter_selectivity(int band) const {
        const auto* own=installed_filters()[static_cast<std::size_t>(band)];
        return own ? own->filter_stages[0].measurement : coated_filters() ? coat_selectivity : 0.0;
    }
    // Any blank proven clear will do; the lens's own has plenty left (docs/COATED_COLOUR_GLASS_MK1.md).
    [[nodiscard]] std::string coat_blocker(const std::string& lot) const {
        if (research_bench_ || specimen_research_preview_) return "Campaign physical intake required";
        if (phase_cycle_ || tray_job_) return "Fixture process active";
        const auto it=specimen_receipts_.find(lot);
        if (it==specimen_receipts_.end() || !it->second.cast_evidence) return "Cast blank required";
        const auto& r=it->second;
        if (mounted_filter_count()>=filter_band_count) return "The wheel already holds red, green and blue";
        if (!installed_lens()) return "Install a lens first; the filter wheel mounts on the lens's optical head";
        if (r.lens_stages.empty()) return "Measure how clear this glass is first";
        if (!lens_transmission_pass(r.lens_stages[0])) return "This glass is too cloudy to coat; use the glass of the lens";
        if (inventory_kg(campaign_cast_lot(lot))<coat_feed_kg-1e-12) return "Cast blank below the 15 g the three discs take";
        if (campaign_crusher_lot_!=lot || campaign_crusher_step_!=0 || !can_seat_campaign_crusher(lot)) return "Seat the cast blank at the fixture";
        const auto& s=runtime_.snapshot();
        if (!s.computation_operational || s.power_allocated_computation_w<25.0) return "Powered computation required";
        if (!s.sensors_operational || s.power_allocated_sensors_w<50.0) return "Powered optics required";
        if (s.stored_energy_j<coat_work_j) return "Insufficient stored energy";
        return {};
    }
    [[nodiscard]] std::string filter_blocker(const std::string& lot,int stage) const {
        if (research_bench_ || specimen_research_preview_) return "Campaign physical intake required";
        if (phase_cycle_ || tray_job_) return "Fixture process active";
        const auto it=specimen_receipts_.find(lot);
        if (it==specimen_receipts_.end() || !it->second.cast_evidence) return "Cast blank required";
        const auto& r=it->second;
        if (stage<0 || stage>2 || r.filter_stages.size()!=static_cast<std::size_t>(stage)) return "Complete preceding filter stages";
        if (stage>0 && !filter_screen_pass(r.source_body_id,r.filter_stages[0])) {
            if (filter_band_v1(r.source_body_id)>=filter_band_count) return "This glass passes all colours about equally; screen another cast blank";
            char details[160];
            std::snprintf(details,sizeof(details),"Selectivity %.2f is below the %.2f filter requirement; screen another cast blank",
                r.filter_stages[0].measurement,filter_min_selectivity);
            return details;
        }
        if (stage==1 && inventory_kg(campaign_cast_lot(lot))<filter_feed_kg-1e-12) return "Cast blank below the 5 g filter feed";
        if (stage==1 && specimen_identity_used("",campaign_filter_lot(lot))) return "Filter output identity occupied";
        if (stage==2 && !installed_lens()) return "Install a lens first; the filter wheel mounts on the lens's optical head";
        if (stage==2 && (coated_filters() || installed_filters()[filter_band_v1(r.source_body_id)])) return "A filter is already installed in this band";
        if (campaign_crusher_lot_!=lot || campaign_crusher_step_!=0 || !can_seat_campaign_crusher(lot)) return "Seat the cast blank at the fixture";
        const auto& s=runtime_.snapshot();
        if (!s.computation_operational || s.power_allocated_computation_w<25.0) return "Powered computation required";
        if (stage!=1 && (!s.sensors_operational || s.power_allocated_sensors_w<50.0)) return "Powered optics required";
        if (s.stored_energy_j<filter_work_j[stage]) return "Insufficient stored energy";
        return {};
    }
    [[nodiscard]] std::string link_blocker(const std::string& lot,int stage) const {
        if (phase_cycle_ || tray_job_) return "Fixture process active";
        const auto it=specimen_receipts_.find(lot);
        if (it==specimen_receipts_.end() || !it->second.refinement_evidence) return "Refined feedstock required";
        const auto& r=it->second;
        if (!r.tray_stages.empty()) return "Lot committed to tray recipe";
        if (!link_feed_eligible(r.refinement_evidence->balance)) return component_feed_blocker(r.refinement_evidence->balance,inventory_kg(campaign_refined_lot(lot)));
        if (stage<0 || stage>=3 || r.link_stages.size()!=static_cast<std::size_t>(stage)) return "Complete preceding electrical stages";
        if (stage>0 && link_kind(r.link_stages[0].measurement)==0) return "Neither conductor nor insulator qualified at 1 V";
        if (stage==1 && specimen_identity_used("",campaign_link_lot(lot))) return "Electrical part identity occupied";
        if (campaign_crusher_lot_!=lot || campaign_crusher_step_!=0 || !can_seat_campaign_crusher(lot)) return "Seat the processed lot at the fixture";
        const auto& s=runtime_.snapshot();
        if (!s.computation_operational || s.power_allocated_computation_w<25.0) return "Powered computation required";
        if (s.stored_energy_j<link_work_j[stage]) return "Insufficient stored energy";
        return {};
    }
    [[nodiscard]] bool casting() const { return casting_; }
    [[nodiscard]] bool refining() const { return refining_; }
    [[nodiscard]] double separation_input_j() const { return separation_input_j_; }
    [[nodiscard]] double separation_fraction() const {
        if (!refining_ || !phase_cycle_) return 0.0;
        return std::clamp(separation_input_j_/campaign_refinement_plan(specimen_receipts_.at(campaign_crusher_lot_).source_body_id,phase_cycle_->plan.mass_kg).separation_j(),0.0,1.0);
    }
    [[nodiscard]] std::string bias_pulse_blocker(const std::string& lot) const {
        if (research_bench_ || specimen_research_preview_) return "Campaign physical intake required";
        if (phase_cycle_ || tray_job_) return "Fixture process active";
        const auto it = specimen_receipts_.find(lot);
        if (it == specimen_receipts_.end() || !it->second.source_radius_m ||
            it->second.mechanical_model_version != 1) return "New physical specimen and contact model required";
        const auto& r = it->second;
        if (r.bias_pulse) return "Polarization observation already recorded";
        if (!r.electrical_tick || !r.thermal_tick)
            return "Record optical, resistance and thermal screening first";
        if (r.phase_evidence || r.cast_evidence || r.refinement_evidence)
            return "Untreated specimen required; phase-processed material needs a separate model";
        if (inventory_kg(lot) != r.collected_mass_kg)
            return "Intact unprocessed specimen required";
        if (campaign_crusher_lot_ != lot || campaign_crusher_step_ != 0 ||
            !can_seat_campaign_crusher(lot))
            return "Seat specimen in zero-load electrical contact fixture";
        const auto& s = runtime_.snapshot();
        if (!s.computation_operational || s.power_allocated_computation_w < 25.0 ||
            !s.sensors_operational || s.power_allocated_sensors_w < 50.0 ||
            !s.thermal_operational || s.power_allocated_thermal_w < thermal_minimum_power_w)
            return "Powered computation, sensing and thermal regulation required";
        if (s.stored_energy_j < campaign_bias_pulse_energy_j) return "Insufficient stored energy";
        return {};
    }
    // Why one specimen cannot take a cell role. `test` names the next screening
    // experiment when that is all it lacks; empty means nothing can clear it.
    struct CellRoleStatus { bool ready{}; std::string reason, test; };
    [[nodiscard]] CellRoleStatus cell_role_status(const std::string& lot) const {
        const auto it=specimen_receipts_.find(lot);
        if (it==specimen_receipts_.end()) return {false,"No physical specimen",{}};
        const auto& r=it->second;
        for (const auto& c:experimental_cells_)
            for (const auto& used:c.role_lots)
                if (used==lot) return {false,"Already built into a cell",{}};
        if (r.refinement_evidence) return {false,"Refined: no longer untreated",{}};
        if (r.cast_evidence) return {false,"Cast into a blank: no longer untreated",{}};
        if (r.phase_evidence) return {false,"Heated in the melt test: no longer untreated",{}};
        if (r.gas_capture) return {false,"Its gas was captured: no longer untreated",{}};
        if (!r.crush_trials.empty() && r.crush_trials.back().fractured) return {false,"Crushed into fragments",{}};
        if (inventory_kg(lot)!=r.collected_mass_kg) return {false,"Partly used: no longer whole",{}};
        if (r.collected_mass_kg<cell_component_mass_kg) return {false,"Too small: a role takes 20 g",{}};
        if (r.bias_pulse) return {true,{},{}};
        if (!r.source_radius_m || r.mechanical_model_version!=1) return {false,"Too old a record for the bias test",{}};
        if (!r.optical_inspection_tick) return {false,"Needs the optical, resistance, heat and bias tests","inspect"};
        if (!r.electrical_tick) return {false,r.thermal_tick?"Needs the resistance and bias tests":"Needs the resistance, heat and bias tests","electrical"};
        if (!r.thermal_tick) return {false,"Needs the heat and bias tests","thermal"};
        return {false,"Needs the bias test","bias_pulse"};
    }
    // Four roles clamped dry: reads what a sealed cell of the same arrangement
    // would give, without cutting or sealing anything. A screen, not a
    // qualification: only the sealed cell's own two cycles qualify it.
    [[nodiscard]] std::string cell_trial_blocker(const std::array<std::string,4>& roles) const {
        const auto why=cell_assembly_blocker(roles);
        // The trial leaves the specimens alone, so it needs only its own energy.
        if (why=="Insufficient stored energy" && runtime_.snapshot().stored_energy_j>=cell_trial_energy_j) return {};
        return why;
    }
    std::optional<CellResponseV1> trial_cell_stack(const std::array<std::string,4>& roles) {
        if (!cell_trial_blocker(roles).empty()) return std::nullopt;
        runtime_.consume_stored_energy_j(cell_trial_energy_j);
        std::array<std::string,4> sources;
        for (std::size_t i=0;i<4;++i) sources[i]=specimen_receipts_.at(roles[i]).source_body_id;
        return cell_response_v2(sources);
    }
    // A four-part, physically earned test cell. Materials remain identifiable
    // within the sealed assembly; no player battery capacity or energy awarded.
    [[nodiscard]] std::string cell_assembly_blocker(const std::array<std::string,4>& roles) const {
        if (research_bench_ || specimen_research_preview_) return "Campaign physical intake required";
        if (phase_cycle_ || tray_job_ || !campaign_crusher_lot_.empty())
            return "Release the fixture and finish active processing";
        if (holding_specimen() || !released_specimen_.empty() || !acquisition_target_.empty())
            return "Finish specimen transport first";
        std::set<std::string> names;
        for (const auto& lot:roles) {
            if (lot.empty() || !names.insert(lot).second) return "Four distinct physical specimens required";
            const auto it=specimen_receipts_.find(lot);
            if (it==specimen_receipts_.end() || !it->second.bias_pulse)
                return "Each role requires its own electrochemical bias observation";
            const auto& r=it->second;
            if (r.phase_evidence || r.refinement_evidence || r.cast_evidence ||
                !r.crush_trials.empty() && r.crush_trials.back().fractured ||
                inventory_kg(lot) != r.collected_mass_kg ||
                inventory_kg(lot)<cell_component_mass_kg)
                return "Untreated intact material with at least 0.02 kg per role required";
            for (const auto& c:experimental_cells_)
                for (const auto& used:c.role_lots)
                    if (used==lot) return "This specimen is committed to a cell";
        }
        if (specimen_identity_used("",campaign_cell_lot(roles[0])))
            return "Experimental cell identity already occupied";
        const auto& s=runtime_.snapshot();
        if (!s.computation_operational || s.power_allocated_computation_w<25.0 ||
            !s.sensors_operational || s.power_allocated_sensors_w<50.0 ||
            !s.thermal_operational || s.power_allocated_thermal_w<thermal_minimum_power_w)
            return "Powered computation, measurement and thermal regulation required";
        if (s.stored_energy_j<cell_assembly_energy_j) return "Insufficient stored energy";
        return {};
    }
    bool assemble_experimental_cell(const std::array<std::string,4>& roles) {
        if (!cell_assembly_blocker(roles).empty()) return false;
        try {
            auto staged=runtime_;
            for (const auto& role:roles) staged.consume_stored_material_kg(role,cell_component_mass_kg);
            staged.add_stored_material_kg(4.0*cell_component_mass_kg,campaign_cell_lot(roles[0]));
            staged.consume_stored_energy_j(cell_assembly_energy_j);
            ExperimentalCell c;
            c.lot_id=campaign_cell_lot(roles[0]);
            c.role_lots=roles;
            c.assembled_tick=runtime_.tick();
            c.last_tick=c.assembled_tick;
            experimental_cells_.push_back(c);
            runtime_=std::move(staged);
            return true;
        } catch (const std::exception&) { return false; }
    }
    [[nodiscard]] const std::vector<ExperimentalCell>& experimental_cells() const { return experimental_cells_; }
    [[nodiscard]] std::string battery_fixture_blocker() const {
        if (research_bench_ || specimen_research_preview_ || phase_cycle_ || tray_job_ ||
            !campaign_crusher_lot_.empty() || holding_specimen() || !released_specimen_.empty() || !acquisition_target_.empty())
            return "Release fixture and finish transport";
        const auto& a=rig_.arm(ManipulatorArmId::Port);
        const auto& s=runtime_.snapshot();
        if (!a.is_deployed || a.is_deploying || a.is_stowing || !a.tool_attached ||
            contact_dot(s.velocity_mps,s.velocity_mps)>1e-12) return "Stationary probe and deployed port tool required";
        if (!s.computation_operational || s.power_allocated_computation_w<25.0 ||
            !s.sensors_operational || s.power_allocated_sensors_w<50.0 ||
            !s.thermal_operational || s.power_allocated_thermal_w<thermal_minimum_power_w)
            return "Powered computation, metrology and thermal regulation required";
        return {};
    }
    [[nodiscard]] std::string battery_manufacture_blocker(const std::string& id,const std::string& conductor,const std::string& insulator) const {
        const auto fixture=battery_fixture_blocker();
        if (!fixture.empty()) return fixture;
        const auto it=std::find_if(experimental_cells_.begin(),experimental_cells_.end(),[&](const auto& c){return c.lot_id==id;});
        if (it==experimental_cells_.end() || !cell_candidate_qualified_v1(*it) || it->module_tick ||
            inventory_kg(id)!=4.0*cell_component_mass_kg || runtime_.tick()<=it->last_tick)
            return "Completed uncharged qualified cell and later tick required";
        int kind=1;
        for (const auto& part:{conductor,insulator}) {
            const auto r=std::find_if(specimen_receipts_.begin(),specimen_receipts_.end(),
                [&](const auto& entry){return campaign_link_lot(entry.first)==part;});
            if (r==specimen_receipts_.end() || !r->second.refinement_evidence || r->second.link_stages.size()!=3 ||
                link_kind(r->second.link_stages[0].measurement)!=kind++ ||
                !link_qc_pass(r->second.link_stages[0].measurement,r->second.link_stages[2].measurement) ||
                r->second.link_stages[2].end_tick>=runtime_.tick() ||
                inventory_kg(part)!=r->second.refinement_evidence->balance.retained_kg())
                return "Distinct available QC-passed conductor and insulator required";
        }
        if (specimen_identity_used("",campaign_battery_lot(id))) return "Module identity occupied";
        if (stored_energy_j()<battery_pack_work_j) return "Insufficient packaging energy";
        return {};
    }
    bool manufacture_battery(const std::string& id,const std::string& conductor,const std::string& insulator) {
        if (!battery_manufacture_blocker(id,conductor,insulator).empty()) return false;
        try {
            auto& cell=*std::find_if(experimental_cells_.begin(),experimental_cells_.end(),[&](const auto& c){return c.lot_id==id;});
            auto c=cell;
            c.conductor_lot=conductor; c.insulator_lot=insulator;
            c.module_tick=runtime_.tick();
            c.module_mass_kg=4.0*cell_component_mass_kg+inventory_kg(conductor)+inventory_kg(insulator);
            auto staged=runtime_;
            for (const auto& lot:{id,conductor,insulator}) staged.consume_stored_material_kg(lot,inventory_kg(lot));
            staged.add_stored_material_kg(c.module_mass_kg,campaign_battery_lot(id));
            staged.consume_stored_energy_j(battery_pack_work_j);
            runtime_=std::move(staged); cell=std::move(c);
            return true;
        } catch (const std::exception&) {return false;}
    }
    [[nodiscard]] std::string cell_step_blocker(const std::string& id,const std::string& stage) const {
        const auto it=std::find_if(experimental_cells_.begin(),experimental_cells_.end(),
            [&](const auto& c){return c.lot_id==id;});
        if (it==experimental_cells_.end()) return "Unknown experimental cell";
        if (research_bench_ || specimen_research_preview_ || phase_cycle_ || tray_job_ ||
            !campaign_crusher_lot_.empty()) return "Research fixture unavailable";
        if (stage=="install_battery") {
            const auto fixture=battery_fixture_blocker();
            if (!fixture.empty()) return fixture;
            if (!it->module_tick || it->installed_tick || runtime_.tick()<=it->module_tick ||
                inventory_kg(campaign_battery_lot(id))!=it->module_mass_kg)
                return "Bank a manufactured module before installation";
            for (const auto& c:experimental_cells_) if (c.installed_tick) return "Prototype battery mount already occupied";
            if (stored_energy_j()<battery_install_work_j) return "Insufficient installation energy";
            return {};
        }
        if (it->module_tick) return "Cell committed to battery module";
        if (runtime_.tick()<=it->last_tick) return "Advance simulation time before the next experiment";
        const auto& s=runtime_.snapshot();
        if (!s.computation_operational || s.power_allocated_computation_w<25.0 ||
            !s.sensors_operational || s.power_allocated_sensors_w<50.0 ||
            !s.thermal_operational || s.power_allocated_thermal_w<thermal_minimum_power_w)
            return "Powered metrology and thermal regulation required";
        const auto& c=*it;
        double energy=0;
        if (stage=="measure") {
            if (c.measured_tick) return "Voltage and load response already recorded";
            energy=cell_ocv_test_energy_j;
        } else if (stage=="charge") {
            if (!c.measured_tick || c.charged || c.cycles>=2 || c.thermal_tested)
                return "Measured uncharged cell with fewer than two cycles required";
            energy=cell_charge_input_j;
        } else if (stage=="discharge") {
            if (!c.charged) return "Charge the cell before testing load output";
        } else if (stage=="thermal") {
            if (!c.measured_tick || c.charged || c.cycles!=2 || c.thermal_tested)
                return "Complete two discharged cycles before stability assessment";
            energy=cell_thermal_test_energy_j;
        } else return "Unknown cell experiment";
        if (s.stored_energy_j<energy) return "Insufficient stored energy";
        return {};
    }
    bool run_cell_step(const std::string& id,const std::string& stage) {
        if (!cell_step_blocker(id,stage).empty()) return false;
        try {
            auto& c=*std::find_if(experimental_cells_.begin(),experimental_cells_.end(),
                [&](const auto& x){return x.lot_id==id;});
            std::array<std::string,4> sources;
            for (std::size_t i=0;i<4;++i) sources[i]=specimen_receipts_.at(c.role_lots[i]).source_body_id;
            const auto response=cell_response(c.response_model,sources);
            if (stage=="install_battery") {
                auto staged=runtime_;
                const double base=energy_capacity_j();
                staged.consume_stored_material_kg(campaign_battery_lot(id),c.module_mass_kg);
                staged.consume_stored_energy_j(battery_install_work_j);
                staged.extend_energy_capacity_j(battery_capacity_v2(c));
                runtime_=std::move(staged);
                c.base_capacity_j=base;
                c.installed_tick=runtime_.tick();
                return true;
            }
            if (stage=="measure") {
                runtime_.consume_stored_energy_j(cell_ocv_test_energy_j);
                c.measured_tick=runtime_.tick();
                c.open_circuit_v=response.open_circuit_v;
                c.internal_resistance_ohm=response.internal_resistance_ohm;
            } else if (stage=="charge") {
                runtime_.consume_stored_energy_j(cell_charge_input_j);
                c.charged=true;
                c.buffered_energy_j=response.retained_charge_j;
                c.cumulative_charge_input_j+=cell_charge_input_j;
            } else if (stage=="discharge") {
                // Resistive calibration sink: neither load output nor loss is
                // returned to the probe's battery. Nothing creates free energy.
                c.charged=false;
                c.buffered_energy_j=0.0;
                c.cumulative_load_output_j+=response.discharge_to_sink_j;
                ++c.cycles;
            } else if (stage=="thermal") {
                runtime_.consume_stored_energy_j(cell_thermal_test_energy_j);
                c.thermal_tested=true;
                c.max_temperature_k=response.max_temperature_k;
            }
            c.last_tick=runtime_.tick();
            return true;
        } catch (const std::exception&) { return false; }
    }
    [[nodiscard]] std::string phase_blocker(const std::string& lot, bool cast = false, bool refine = false) const {
        if (phase_cycle_ || tray_job_) return "Fixture process active";
        const auto it = specimen_receipts_.find(lot);
        if (it == specimen_receipts_.end() || !it->second.thermal_tick) return "Thermal screening required";
        if (inventory_kg(lot)!=it->second.collected_mass_kg) return "Intact raw feedstock required";
        if (refine) {
            if (it->second.refinement_evidence) return "Refinement already completed";
            if (!it->second.phase_evidence || !it->second.phase_evidence->melted) return "Successful melt and cooldown evidence required";
            if (!campaign_refinement_plan(it->second.source_body_id,it->second.collected_mass_kg).valid()) return "Unsupported feed mass";
            if (specimen_identity_used("",campaign_refined_lot(lot)) || specimen_identity_used("",campaign_residue_lot(lot))) return "Refinement output identity occupied";
        } else if (cast) {
            if (it->second.cast_evidence) return "Cast blank already manufactured";
            if (!it->second.phase_evidence || !it->second.phase_evidence->melted)
                return "Successful melt and cooldown evidence required";
            if (specimen_identity_used("",campaign_cast_lot(lot))) return "Cast output identity occupied";
        } else if (it->second.phase_evidence) return "Phase cycle already recorded";
        if (campaign_crusher_lot_ != lot || campaign_crusher_step_ != 0 || !can_seat_campaign_crusher(lot))
            return "Seat intact specimen in zero-load sealed thermal fixture";
        const auto& s = runtime_.snapshot();
        if (!s.computation_operational || s.power_allocated_computation_w < 25.0 ||
            !s.thermal_operational || s.power_allocated_thermal_w < thermal_minimum_power_w)
            return "Powered computation and thermal circuits required";
        if (s.stored_energy_j < phase_process_power_w) return "Insufficient energy to start heater";
        return {};
    }
    bool start_phase_cycle(const std::string& lot, bool cast = false, bool refine = false) {
        if (!phase_blocker(lot,cast,refine).empty()) return false;
        const auto& r = specimen_receipts_.at(lot);
        phase_cycle_ = PhaseCycle{campaign_phase_plan(r.source_body_id,r.collected_mass_kg),runtime_.tick()};
        casting_ = cast;
        refining_ = refine;
        separation_input_j_ = 0;
        return true;
    }
    // Known work debit, not standby draw or a promise that a process will complete.
    [[nodiscard]] std::optional<double> research_work_j(const std::string& lot,const MaterialResearchQuestion& q) const {
        if (q.state==ResearchQuestionState::Investigated || q.state==ResearchQuestionState::FutureInstrument) return std::nullopt;
        if (q.id=="inspect") return PrimitiveMaterialLab::inspect_energy_j;
        if (q.id=="electrical") return PrimitiveMaterialLab::electrical_energy_j;
        if (q.test==PrimitiveTest::Crush) return PrimitiveMaterialLab::crush_energy_j;
        if (q.id=="thermal" && inventory_kg(lot)>0.0) return thermal_test_energy_j(inventory_kg(lot));
        if (q.id=="bias_pulse") return campaign_bias_pulse_energy_j;
        for (std::size_t i=0;i<tray_question.size();++i) if (q.id==tray_question[i]) return tray_work_j[i];
        for (std::size_t i=0;i<link_question.size();++i) if (q.id==link_question[i]) return link_work_j[i];
        for (std::size_t i=0;i<collector_questions.size();++i)
            if (q.id==collector_questions[i]) return collector_work_j[i];
        if (q.id=="qualify_drive") return drive_test_j;
        if (q.id=="install_drive") return drive_install_j;
        if (q.id==thruster_question[0]) return thruster_form_j;
        if (q.id==thruster_question[1]) return thrust_test_j;
        if (q.id==thruster_question[2]) return thruster_install_j;
        if (q.id=="install_metrology") return metrology_install_j;
        if (q.id=="measure_density") return metrology_measure_j;
        if (q.id=="drop_test") return drop_test_j;
        if (q.id=="outgas_test") return outgas_test_j;
        if (q.id=="capture_gas") { const auto it=specimen_receipts_.find(lot); if (it!=specimen_receipts_.end()) return leftover_energy_j_v1(it->second.source_body_id,it->second.collected_mass_kg,crushed_specimen(it->second)); }
        for (std::size_t i=0;i<lens_question.size();++i) if (q.id==lens_question[i]) return lens_work_j[i];
        for (std::size_t i=0;i<filter_question.size();++i) if (q.id==filter_question[i]) return filter_work_j[i];
        if (q.id==coat_question) return coat_work_j;
        if (q.id=="install_vibration") return vibration_install_j;
        if (q.id=="tap_test") return tap_test_j;
        if (q.id=="burn") return reaction_test_j;
        return std::nullopt; // variable phase cycle and other work: no speculative price
    }
    [[nodiscard]] std::vector<MaterialResearchQuestion> research_questions(const std::string& lot) const {
        if (specimen_research_preview_) {
            if (!preview_sample_delivered_ || lot != "opaque-preview-lot") return {};
        } else if (!research_bench_) {
            const auto it = specimen_receipts_.find(lot);
            if (it == specimen_receipts_.end()) return {};
            if (!it->second.source_radius_m)
                return {{"inspect","What does it look like?",ResearchQuestionState::Blocked,PrimitiveTest::Inspect,
                    "Legacy receipt lacks source geometry; acquire a new specimen.",std::nullopt}};
            const auto equipment = campaign_equipment(lot);
            auto questions = material_research_questions(lot,research_lab_,runtime_,rig_,equipment);
            const auto& r = it->second;
            const auto blocked = research_lab_.blocker(lot,PrimitiveTest::Electrical,runtime_,rig_,equipment);
            questions.push_back({"electrical","Does it conduct electricity?",
                r.electrical_tick ? ResearchQuestionState::Investigated :
                !r.mechanical_model_version ? ResearchQuestionState::FutureInstrument :
                blocked.empty() ? ResearchQuestionState::Ready : ResearchQuestionState::Blocked,
                PrimitiveTest::Electrical,r.electrical_tick ? ("Measured "+std::to_string(*r.electrical_resistance_ohm)+" ohm at 1 V. "+PrimitiveMaterialLab::electrical_detail()) :
                blocked.empty() ? "Measure two-terminal resistance at 1 V." : blocked,std::nullopt});
            const auto thermal_blocked = research_lab_.blocker(lot,PrimitiveTest::Thermal,runtime_,rig_,equipment);
            questions.push_back({"thermal","How does it respond to heat?",
                r.thermal_tick ? ResearchQuestionState::Investigated :
                !r.mechanical_model_version ? ResearchQuestionState::FutureInstrument :
                thermal_blocked.empty() ? ResearchQuestionState::Ready : ResearchQuestionState::Blocked,
                PrimitiveTest::Thermal,r.thermal_tick ? ("Measured rise "+std::to_string(*r.thermal_rise_millikelvin/1000.0)+" K. "+PrimitiveMaterialLab::thermal_detail()) :
                thermal_blocked.empty() ? "Apply controlled 1000 J/kg heat pulse." : thermal_blocked,std::nullopt});
            const auto bias_reason = bias_pulse_blocker(lot);
            questions.push_back({"bias_pulse","Does reversing a bias reveal polarization?",
                r.bias_pulse ? ResearchQuestionState::Investigated :
                bias_reason.empty() ? ResearchQuestionState::Ready : ResearchQuestionState::Blocked,
                std::nullopt,r.bias_pulse ?
                "Two-terminal +/-0.5 V pulse recorded. Response includes interfaces; ion transport and reversible capacity are UNKNOWN." :
                bias_reason.empty() ?
                "Measure current at +/-0.5 V and post-bias relaxation. Costs 20 J; not battery qualification." :
                bias_reason,std::nullopt});
            for (auto& q : questions) if (q.id == "melt") {
                const auto reason = phase_blocker(lot);
                q.state = r.phase_evidence ? ResearchQuestionState::Investigated :
                    reason.empty() ? ResearchQuestionState::Ready : ResearchQuestionState::Blocked;
                q.explanation = r.phase_evidence ? (r.phase_evidence->melted ?
                    "Melting and resolidification observed; no composition or recipe established." :
                    "No melting at 423.15 K; higher temperatures untested.") :
                    reason.empty() ? "Start sealed heat/cool cycle up to 423.15 K." : reason;
            }
            for (auto& q : questions) {
                if (q.id=="higher_load" && !upgrades_.contains("strong-press") && q.observed_force_n.value_or(0.0)>=campaign_crusher_force_n(2))
                    q.explanation="It stood 750 N, the most this fixture can press. Build the strong press (1500 N) at the fabricator.";
                if (q.id!="burn") continue;
                q.question="Does it react when hot?";
                if (r.reaction_test_tick) {
                    const auto x=reaction_reading(r);
                    char seen[320];
                    if (x.gain_mg>0.0)
                        std::snprintf(seen,sizeof seen,"In vacuum it lost %.0f mg/g (gas leaving: physical). In rock gas it then gained %.0f mg/g from %.0f K and gave off %.0f J/g: a chemical reaction, most likely oxidation.",
                            x.loss_mg,x.gain_mg,x.onset_k,x.heat_j);
                    else
                        std::snprintf(seen,sizeof seen,"In vacuum it lost %.0f mg/g (gas leaving: physical). In rock gas nothing more changed up to %.0f K, within %.0f mg/g: no reaction seen.",
                            x.loss_mg,reaction_peak_k,reaction_balance_mg);
                    q.state=ResearchQuestionState::Investigated;
                    q.explanation=seen;
                    continue;
                }
                const auto reason=reaction_test_blocker(lot);
                if (!upgrades_.contains("reaction-cell")) { q.explanation=reason+". It heats a spot in vacuum and in rock gas and weighs it."; continue; }
                q.state=reason.empty()?ResearchQuestionState::Ready:ResearchQuestionState::Blocked;
                q.explanation=reason.empty()?"900 J and 2 g of captured gas; heat a 1 g spot to 900 K in vacuum, then in the gas, and weigh it. The specimen stays whole.":reason;
            }
            const auto cast_reason = phase_blocker(lot,true);
            questions.push_back({"cast_blank","Manufacture cast blank",
                r.cast_evidence ? ResearchQuestionState::Investigated :
                cast_reason.empty() ? ResearchQuestionState::Ready : ResearchQuestionState::Blocked,
                std::nullopt,r.cast_evidence ? "Cast blank stored; composition and qualification unknown." :
                cast_reason.empty() ? "Repeat verified melt cycle in logical mold; bank solid blank after cooldown." : cast_reason,std::nullopt});
            if (r.cast_evidence) for (int i=0;i<4;++i) {
                const auto reason=lens_blocker(lot,i);
                const bool done=r.lens_stages.size()>static_cast<std::size_t>(i);
                char result[200]{};
                if (done && i==0) std::snprintf(result,sizeof(result),"Transmitted %.0f%% through 10 mm (lens needs %.0f%%): %s.",
                    100*r.lens_stages[0].measurement,100*lens_min_transmission,lens_transmission_pass(r.lens_stages[0])?"candidate qualified":"not suitable for a lens");
                else if (done && i==1) std::snprintf(result,sizeof(result),"Lens formed: 20 g of blank became a 12 g lens and 8 g scrap.");
                else if (done && i==2) std::snprintf(result,sizeof(result),"Resolved %.0f px across the field (was %d; needs %d): %s.",
                    r.lens_stages[2].measurement,lens_baseline_px,lens_min_px,lens_qc_pass(r.lens_stages[2])?"QC passed":"QC failed");
                else if (done) std::snprintf(result,sizeof(result),"Lens installed; optical feed now %.0f px wide.",r.lens_stages[2].measurement);
                questions.push_back({lens_question[i],lens_operation[i],
                    done?ResearchQuestionState::Investigated:reason.empty()?ResearchQuestionState::Ready:ResearchQuestionState::Blocked,
                    std::nullopt,done?std::string(result):reason.empty()?"Run the Optical Lens Mk I stage on the seated cast blank.":reason,std::nullopt});
            }
            // Offered once there is a lens to mount the wheel on, on glass known to be clear.
            if (r.filter_coat || (r.cast_evidence && installed_lens() && mounted_filter_count()<filter_band_count && !r.lens_stages.empty() && lens_transmission_pass(r.lens_stages[0]))) {
                const auto reason=coat_blocker(lot);
                questions.push_back({coat_question,coat_operation,
                    r.filter_coat?ResearchQuestionState::Investigated:reason.empty()?ResearchQuestionState::Ready:ResearchQuestionState::Blocked,
                    std::nullopt,r.filter_coat?"Three coated discs turn in the wheel: red, green and blue. Hold still, and you see in full colour.":
                    reason.empty()?"900 J: cut three 5 g discs, coat each with thin films in the vacuum, and fit them.":reason,std::nullopt});
            }
            if (r.cast_evidence) for (int i=0;i<3;++i) {
                const auto reason=filter_blocker(lot,i);
                const bool done=r.filter_stages.size()>static_cast<std::size_t>(i);
                char result[220]{};
                const int band=filter_band_v1(r.source_body_id);
                if (done && i==0) {
                    if (band>=filter_band_count) std::snprintf(result,sizeof(result),"Passes red, green and blue about equally (selectivity %.2f): not a colour filter.",r.filter_stages[0].measurement);
                    else std::snprintf(result,sizeof(result),"Passes %s light best, selectivity %.2f (filter needs %.2f): %s.",filter_band_name[band],
                        r.filter_stages[0].measurement,filter_min_selectivity,filter_screen_pass(r.source_body_id,r.filter_stages[0])?"filter candidate":"too weak for a filter");
                }
                else if (done && i==1) std::snprintf(result,sizeof(result),"Cut a 5 g %s filter disc from the blank.",filter_band_name[band]);
                else if (done) std::snprintf(result,sizeof(result),"%s filter mounted; colour exposures are valid while the probe is stationary.",band==0?"Red":band==1?"Green":"Blue");
                questions.push_back({filter_question[i],filter_operation[i],
                    done?ResearchQuestionState::Investigated:reason.empty()?ResearchQuestionState::Ready:ResearchQuestionState::Blocked,
                    std::nullopt,done?std::string(result):reason.empty()?"Run the Colour Filter Wheel Mk I stage on the seated cast blank.":reason,std::nullopt});
            }
            const auto refine_reason = phase_blocker(lot,false,true);
            questions.push_back({"refine","Separate and refine material",
                r.refinement_evidence ? ResearchQuestionState::Investigated :
                refine_reason.empty() ? ResearchQuestionState::Ready : ResearchQuestionState::Blocked,
                std::nullopt,r.refinement_evidence ? ("Banked "+std::to_string(1000*r.refinement_evidence->balance.retained_kg())+" g refined feed; "+std::to_string(100*r.refinement_evidence->balance.product_purity())+"% modeled target fraction. Residue retained.") :
                refine_reason.empty() ? "Run modeled binary separation at melt; keep both fractions." : refine_reason,std::nullopt});
            if (r.refinement_evidence) for (int i=0;i<4;++i) {
                const auto reason=tray_blocker(lot,i);
                questions.push_back({tray_question[i],tray_operation[i],r.tray_stages.size()>static_cast<std::size_t>(i)?ResearchQuestionState::Investigated:reason.empty()?ResearchQuestionState::Ready:ResearchQuestionState::Blocked,std::nullopt,r.tray_stages.size()>static_cast<std::size_t>(i)?(i==0?(tray_proof_pass(r.tray_stages[0])?"Tray proof passed.":"Tray proof failed."):i==1?"Tray formed.":i==2?(tray_qc_pass(r.tray_stages[2])?"Tray dimensional QC passed.":"Tray dimensional QC failed."):"Auxiliary tray installed."):reason.empty()?"Run the scoped tray recipe stage.":reason,std::nullopt});
            }
            if (r.refinement_evidence) for (int i=0;i<3;++i) {
                const auto reason=link_blocker(lot,i);
                questions.push_back({link_question[i],link_operation[i],r.link_stages.size()>static_cast<std::size_t>(i)?ResearchQuestionState::Investigated:reason.empty()?ResearchQuestionState::Ready:ResearchQuestionState::Blocked,std::nullopt,r.link_stages.size()>static_cast<std::size_t>(i)?(i==0?(link_kind(r.link_stages[0].measurement)==0?"Electrical qualification failed.":"Electrical feed qualified."):i==1?"Electrical part formed.":link_qc_pass(r.link_stages[0].measurement,r.link_stages[2].measurement)?"Electrical QC passed.":"Electrical QC failed."):reason.empty()?"Run scoped electrical component stage at 1 V.":reason,std::nullopt});
            }
            if (r.link_stages.size()==3) for(bool install:{false,true}) {
                const auto reason=drive_blocker(lot,install);
                questions.push_back({install?"install_drive":"qualify_drive",install?"Form and install ground drive":"Test actuator force proxy", (install?r.drive_install.has_value():r.drive_test.has_value())?ResearchQuestionState::Investigated:reason.empty()?ResearchQuestionState::Ready:ResearchQuestionState::Blocked,std::nullopt,reason.empty()?"Scoped ground traction fixture":reason,std::nullopt});
            }
            if (r.link_stages.size()==3 && link_kind(r.link_stages[0].measurement)!=0 &&
                link_qc_pass(r.link_stages[0].measurement,r.link_stages[2].measurement)) for (int i=0;i<3;++i) {
                if (i>0 && !r.thruster_form) break;
                const auto reason=thruster_blocker(lot,i);
                const bool done=i==0?r.thruster_form.has_value():i==1?r.thrust_test.has_value():r.thruster_install.has_value();
                char text[260]{};
                if (i==0 && done) std::snprintf(text,sizeof(text),"Machined a %.0f g nozzle and %.0f g valve; %.1f g of the part became scrap.",
                    1000*0.06,1000*0.03,1000*(r.refinement_evidence->balance.retained_kg()-thruster_part_kg()));
                else if (i==0) std::snprintf(text,sizeof(text),"5 kJ; machine %.0f g of the part into a cold-gas nozzle and valve. Consumes the whole part: it can no longer become a drive, collector or instrument.",1000*thruster_input_kg());
                else if (i==1 && done) {
                    const auto q=thrust_result(r);
                    const double w=runtime_.snapshot().mass_kg*(gravity_measured()?drop_gravity_estimate_mps2():crash_site_gravity_mps2);
                    std::snprintf(text,sizeof(text),"%.0f g pulse: impulse %.2f N s over %.1f ms. Thrust %.0f N, exhaust speed %.0f m/s, flow %.2f kg/s. Weight %.0f N: %s",
                        1000*thrust_test_gas_kg,thrust_test_impulse_ns_v1(r.source_body_id),1000*thrust_test_duration_s_v1(r.source_body_id),
                        q?q->thrust_n:0.0,q?q->exhaust_speed_m_s:0.0,q?q->mass_flow_kg_s:0.0,w,q&&q->exceeds_hover?"it can lift the wreck.":"too weak to lift the wreck.");
                }
                else if (i==1) std::snprintf(text,sizeof(text),"100 J; fire a %.0f g pulse of stored propellant through the nozzle on the fixture and measure impulse and pulse length.",1000*thrust_test_gas_kg);
                else if (done) std::snprintf(text,sizeof(text),"Thruster installed on the wreck. Hop guidance and landing control are not built yet.");
                else std::snprintf(text,sizeof(text),"400 J; mount the tested nozzle and valve on the wreck's propellant line.");
                questions.push_back({thruster_question[i],thruster_operation[i],
                    done?ResearchQuestionState::Investigated:reason.empty()?ResearchQuestionState::Ready:ResearchQuestionState::Blocked,
                    std::nullopt,done||reason.empty()?std::string(text):reason,std::nullopt});
            }
            if (r.link_stages.size()==3) for(int i=0;i<4;++i) {
                const auto reason=collector_blocker(lot,i);
                questions.push_back({collector_questions[i],collector_operations[i],r.solar_stages.size()>static_cast<std::size_t>(i)?ResearchQuestionState::Investigated:reason.empty()?ResearchQuestionState::Ready:ResearchQuestionState::Blocked,std::nullopt,reason.empty()?"Run scoped photovoltaic fixture stage.":reason,std::nullopt});
            }
            for (bool install:{true,false}) {
                if (install && r.link_stages.size()!=3) continue;
                const auto reason=metrology_blocker(lot,install);
                const bool done=install?r.metrology_install.has_value():r.metrology_measure.has_value();
                questions.push_back({install?"install_metrology":"measure_density",install?"Install metrology attachment":"What is the sample's apparent density?",
                    done?ResearchQuestionState::Investigated:reason.empty()?ResearchQuestionState::Ready:ResearchQuestionState::Blocked,
                    std::nullopt,done?"Recorded native metrology evidence":reason.empty()?(install?"Consume qualified conductor into existing fixture; 200 J.":"Measure sphere-proxy volume at 1 cm3 resolution; 50 J."):reason,std::nullopt});
            }
            {
                const auto drop_reason=drop_test_blocker(lot);
                char result[240]{};
                if (r.drop_test_tick) std::snprintf(result,sizeof(result),"Fell %.2f m in %.2f s (timed to 1/30 s): local gravity %.3f +- %.3f m/s2, about %.1f%% of Earth's.",
                    drop_height_m,drop_measured_time_s(),drop_gravity_estimate_mps2(),drop_gravity_uncertainty_mps2(),100.0*drop_gravity_estimate_mps2()/9.80665);
                const auto gas_reason=outgas_test_blocker(lot);
                char gas[240]{};
                if (r.outgas_test_tick) {
                    const double f=outgas_measured_fraction_v1(r.source_body_id);
                    std::snprintf(gas,sizeof(gas),"Released gas equal to %.1f%% of its mass at 373 K: %s",100*f,
                        f>=propellant_min_fraction?"promising propellant feedstock.":f>0?"too little gas to be worth capturing.":"dry; no measurable gas.");
                }
                questions.push_back({"outgas_test","Does it give off gas when heated?",
                    r.outgas_test_tick?ResearchQuestionState::Investigated:gas_reason.empty()?ResearchQuestionState::Ready:ResearchQuestionState::Blocked,
                    std::nullopt,r.outgas_test_tick?std::string(gas):gas_reason.empty()?"200 J; seal the intact specimen, warm it to 373 K and measure the gas it releases. Non-destructive.":gas_reason,std::nullopt});
                const bool crushed=crushed_specimen(r);
                if ((r.outgas_test_tick || r.gas_capture || bakeable_leftovers(r)) && outgas_measured_fraction_v1(r.source_body_id)>=propellant_min_fraction) {
                    const auto cap_reason=gas_capture_blocker(lot);
                    char cap[240]{};
                    const double gas=leftover_gas_kg_v1(r.source_body_id,r.collected_mass_kg,crushed);
                    if (r.gas_capture) std::snprintf(cap,sizeof(cap),"Captured %.1f g of gas into the propellant tank; %.1f g of degassed rock stays in storage.",
                        1000*r.gas_capture->measurement,1000*(r.collected_mass_kg-r.gas_capture->measurement));
                    else std::snprintf(cap,sizeof(cap),crushed?
                        "%.1f kJ over %.0f s: heat the fragments to 373 K in the sealed fixture and bank about %.1f g of gas as propellant. A quarter of their gas escaped when the rock broke.":
                        "%.1f kJ over %.0f s: heat the whole specimen to 373 K in the sealed fixture and bank about %.1f g of gas as propellant.",
                        leftover_energy_j_v1(r.source_body_id,r.collected_mass_kg,crushed)/1000.0,leftover_energy_j_v1(r.source_body_id,r.collected_mass_kg,crushed)/capture_power_w,1000*gas);
                    questions.push_back({"capture_gas",crushed?"Bake its fragments for gas":"Capture its gas as propellant",
                        r.gas_capture?ResearchQuestionState::Investigated:cap_reason.empty()?ResearchQuestionState::Ready:ResearchQuestionState::Blocked,
                        std::nullopt,r.gas_capture||cap_reason.empty()?std::string(cap):cap_reason,std::nullopt});
                }
                questions.push_back({"drop_test","How strong is local gravity?",
                    r.drop_test_tick?ResearchQuestionState::Investigated:drop_reason.empty()?ResearchQuestionState::Ready:ResearchQuestionState::Blocked,
                    std::nullopt,r.drop_test_tick?std::string(result):drop_reason.empty()?"5 J; drop the intact specimen 0.30 m down the fixture guide and time the fall with the optical head.":drop_reason,std::nullopt});
            }
            if (vibration_installed()) {
                const auto tap_reason=tap_test_blocker(lot);
                char result[220]{};
                if (r.tap_test_tick) {
                    const int q=tap_quality_v1(r.source_body_id);
                    std::snprintf(result,sizeof(result),"Rang at %.0f Hz, Q %d: %s. A screen, not proof of strength.",
                        tap_frequency_hz_v1(r.source_body_id),q,q<15?"rings dull, likely internal flaws":q>30?"rings clear, no evidence of large flaws":"inconclusive");
                }
                questions.push_back({"tap_test","How does it ring when tapped?",
                    r.tap_test_tick?ResearchQuestionState::Investigated:tap_reason.empty()?ResearchQuestionState::Ready:ResearchQuestionState::Blocked,
                    std::nullopt,r.tap_test_tick?std::string(result):tap_reason.empty()?"30 J; tap the intact specimen and record ring frequency and decay (Q). Non-destructive.":tap_reason,std::nullopt});
            }
            if (xrf_installed()) {
                const auto scan_reason=xrf_scan_blocker(lot);
                questions.push_back({"scan_xrf","Acquire XRF elemental screening spectrum",
                    r.xrf_scan_tick?ResearchQuestionState::Investigated:scan_reason.empty()?ResearchQuestionState::Ready:ResearchQuestionState::Blocked,
                    std::nullopt,r.xrf_scan_tick?"Recorded qualitative spectrum (versioned channels)":scan_reason.empty()?"150 J; six modeled Ti/Mn/Fe/Ni/Cu/Zn channels, not concentration or compound identity.":scan_reason,std::nullopt});
            }
            if (r.link_stages.size()==3) {
                const auto xrf_reason=xrf_install_blocker(lot);
                questions.push_back({"install_xrf","Install XRF (X-ray fluorescence spectroscopy) prototype",
                    r.xrf_install_tick?ResearchQuestionState::Investigated:xrf_reason.empty()?ResearchQuestionState::Ready:ResearchQuestionState::Blocked,
                    std::nullopt,r.xrf_install_tick?"Modeled XRF module installed; no elemental evidence yet":xrf_reason.empty()?"Commit QC-passed conductor to abstract prototype; 500 J. No real hardware design.":xrf_reason,std::nullopt});
                if (r.xrf_install_tick) {
                    const auto ref_reason=xrf_calibration_blocker(lot);
                    questions.push_back({"calibrate_xrf","Check XRF energy-axis reference",
                        r.xrf_calibration_tick?ResearchQuestionState::Investigated:ref_reason.empty()?ResearchQuestionState::Ready:ResearchQuestionState::Blocked,
                        std::nullopt,r.xrf_calibration_tick?"Synthetic reference check recorded; not concentration calibration":ref_reason.empty()?"Check fictional built-in Fe/Cu reference peaks; 100 J.":ref_reason,std::nullopt});
                }
                const auto vib_reason=vibration_install_blocker(lot);
                questions.push_back({"install_vibration","Build the vibration sensor (tap test)",
                    r.vibration_install_tick?ResearchQuestionState::Investigated:vib_reason.empty()?ResearchQuestionState::Ready:ResearchQuestionState::Blocked,
                    std::nullopt,r.vibration_install_tick?"Vibration sensor installed; tap any intact specimen in Research.":vib_reason.empty()?"Commit QC-passed conductor to a contact transducer; 300 J.":vib_reason,std::nullopt});
                const auto reason=fragment_screen_blocker(lot,true);
                questions.push_back({"install_fragment_screen","Install primitive fragment screen",
                    r.fragment_screen_install_tick?ResearchQuestionState::Investigated:reason.empty()?ResearchQuestionState::Ready:ResearchQuestionState::Blocked,
                    std::nullopt,r.fragment_screen_install_tick?"Recorded screen installation":reason.empty()?"Commit QC-passed conductor to a logical screen attachment; 200 J.":reason,std::nullopt});
            }
            if (r.fragment_screen) {
                questions.push_back({"fragments","Can I separate the fragments?",ResearchQuestionState::Investigated,
                    std::nullopt,"Two particle-size proxy fractions recorded; composition unknown.",std::nullopt});
                for (bool coarse:{false,true}) {
                    const auto reason=fraction_electrical_blocker(lot,coarse);
                    const bool done=r.fraction_electrical[coarse?1:0].has_value();
                    questions.push_back({coarse?"coarse_electrical":"fine_electrical",
                        coarse?"Measure coarse fraction resistance":"Measure fine fraction resistance",
                        done?ResearchQuestionState::Investigated:reason.empty()?ResearchQuestionState::Ready:ResearchQuestionState::Blocked,
                        std::nullopt,done?"Independent packed-bed contact result recorded":reason.empty()?"Modeled 1 V packed-bed contact screening; 25 J. Not bulk conductivity.":reason,std::nullopt});
                    const auto thermal_reason=fraction_electrical_blocker(lot,coarse,true);
                    const bool thermal_done=r.fraction_thermal[coarse?1:0].has_value();
                    questions.push_back({coarse?"coarse_thermal":"fine_thermal",
                        coarse?"Measure coarse fraction heat response":"Measure fine fraction heat response",
                        thermal_done?ResearchQuestionState::Investigated:thermal_reason.empty()?ResearchQuestionState::Ready:ResearchQuestionState::Blocked,
                        std::nullopt,thermal_done?"Independent heat response recorded":thermal_reason.empty()?"10 J modeled heat pulse, 40 J overhead. Apparent temperature rise, not intrinsic heat capacity.":thermal_reason,std::nullopt});
                    const auto compact_reason=fraction_electrical_blocker(lot,coarse,false,true);
                    const bool compact_done=r.fraction_compact_tick[coarse?1:0].has_value();
                    questions.push_back({coarse?"compact_coarse":"compact_fine",coarse?"Compact coarse fraction into test coupon":"Compact fine fraction into test coupon",
                        compact_done?ResearchQuestionState::Investigated:compact_reason.empty()?ResearchQuestionState::Ready:ResearchQuestionState::Blocked,
                        std::nullopt,compact_done?"Coupon banked; original measurements historical":compact_reason.empty()?"100 J modeled compaction; full selected mass retained in new coupon. Coupon properties unknown.":compact_reason,std::nullopt});
                    if (compact_done) {
                        const auto coupon_reason=fraction_electrical_blocker(lot,coarse,false,false,true);
                        const bool coupon_done=r.coupon_electrical[coarse?1:0].has_value();
                        questions.push_back({coarse?"coarse_coupon_electrical":"fine_coupon_electrical",
                            coarse?"Measure coarse coupon contact resistance":"Measure fine coupon contact resistance",
                            coupon_done?ResearchQuestionState::Investigated:coupon_reason.empty()?ResearchQuestionState::Ready:ResearchQuestionState::Blocked,
                            std::nullopt,coupon_done?"Independent coupon response recorded":coupon_reason.empty()?"Modeled 1 V coupon contact screening; 25 J. Geometry and contact effects remain unknown.":coupon_reason,std::nullopt});
                    }
                }
            } else if (fragment_screen_installed()) for (auto& q:questions) if (q.id=="fragments") {
                const auto reason=fragment_screen_blocker(lot,false);
                q.state=reason.empty()?ResearchQuestionState::Ready:ResearchQuestionState::Blocked;
                q.explanation=reason.empty()?"Classify complete fragment lot into modeled fine/coarse fractions; 50 J.":reason;
            }
            if (phase_cycle_ || tray_job_ || bulk_degas_) for (auto& q : questions) if (q.state == ResearchQuestionState::Ready) {
                q.state = ResearchQuestionState::Blocked;
                q.explanation = bulk_degas_ ? "Fixture is baking drilled rock; wait or stop the bake" : "Phase cycle active; wait for cooldown";
            }
            return questions;
        } else if (lot != "MAT-0001" && lot != "MAT-0002") return {};
        return material_research_questions(lot,research_lab_,runtime_,rig_,bench_equipment());
    }
    [[nodiscard]] PrimitiveTestResult run_research_question(const std::string& lot,const std::string& id) {
        try {
            if (phase_cycle_ || tray_job_ || bulk_degas_) return {false,"Fixture process active",std::nullopt};
            if (!research_bench_ && !specimen_research_preview_) for (int i=0;i<4;++i) if (id==tray_question[i]) {
                const auto reason=tray_blocker(lot,i);
                if (!reason.empty()) return {false,reason,std::nullopt};
                tray_job_=TrayJob{i,runtime_.tick(),0};
                return {true,{},std::nullopt};
            }
            if (!research_bench_ && !specimen_research_preview_) for (int i=0;i<3;++i) if (id==link_question[i]) {
                const auto reason=link_blocker(lot,i);
                if (!reason.empty()) return {false,reason,std::nullopt};
                tray_job_=TrayJob{i+4,runtime_.tick(),0};
                return {true,{},std::nullopt};
            }
            if (!research_bench_ && !specimen_research_preview_) for (int i=0;i<3;++i) if (id==thruster_question[i]) {
                const auto reason=thruster_blocker(lot,i);
                if (!reason.empty()) return {false,reason,std::nullopt};
                tray_job_=TrayJob{31+i,runtime_.tick(),0};
                return {true,{},std::nullopt};
            }
            if(id=="qualify_drive" || id=="install_drive") {
                const bool install=id=="install_drive";
                const auto reason=drive_blocker(lot,install);
                if(!reason.empty()) return {false,reason,std::nullopt};
                tray_job_=TrayJob{install?14:13,runtime_.tick(),0};
                return {true,{},std::nullopt};
            }
            if (id==coat_question) {
                const auto reason=coat_blocker(lot);
                if (!reason.empty()) return {false,reason,std::nullopt};
                tray_job_=TrayJob{coat_job_stage,runtime_.tick(),0};
                return {true,{},std::nullopt};
            }
            if (!research_bench_ && !specimen_research_preview_) for (int i=0;i<3;++i) if (id==filter_question[i]) {
                const auto reason=filter_blocker(lot,i);
                if (!reason.empty()) return {false,reason,std::nullopt};
                tray_job_=TrayJob{i+19,runtime_.tick(),0};
                return {true,{},std::nullopt};
            }
            if (!research_bench_ && !specimen_research_preview_) for (int i=0;i<4;++i) if (id==lens_question[i]) {
                const auto reason=lens_blocker(lot,i);
                if (!reason.empty()) return {false,reason,std::nullopt};
                tray_job_=TrayJob{i+15,runtime_.tick(),0};
                return {true,{},std::nullopt};
            }
            for(int i=0;i<4;++i) if(id==collector_questions[i]) {
                const auto reason=collector_blocker(lot,i);
                if (!reason.empty()) return {false,reason,std::nullopt};
                tray_job_=TrayJob{i+9,runtime_.tick(),0};
                return {true,{},std::nullopt};
            }
            if (id=="install_metrology" || id=="measure_density") {
                const bool install=id=="install_metrology";
                const auto reason=metrology_blocker(lot,install);
                if (!reason.empty()) return {false,reason,std::nullopt};
                tray_job_=TrayJob{install?7:8,runtime_.tick(),0};
                return {true,{},std::nullopt};
            }
            if (id=="fine_coupon_electrical" || id=="coarse_coupon_electrical") {
                const bool coarse=id=="coarse_coupon_electrical";
                const auto reason=fraction_electrical_blocker(lot,coarse,false,false,true);
                if (!reason.empty()) return {false,reason,std::nullopt};
                auto& r=specimen_receipts_.at(lot);
                const auto resistance=coupon_resistance_v1(r.source_body_id,coarse);
                auto staged=runtime_;
                staged.consume_stored_energy_j(coupon_electrical_energy_j);
                runtime_=std::move(staged);
                r.coupon_electrical[coarse?1:0]=SpecimenProvenance::FractionElectricalEvidence{runtime_.tick(),resistance};
                return {true,{},std::nullopt};
            }
            if (id=="compact_fine" || id=="compact_coarse") {
                const bool coarse=id=="compact_coarse";
                const auto reason=fraction_electrical_blocker(lot,coarse,false,true);
                if (!reason.empty()) return {false,reason,std::nullopt};
                auto& r=specimen_receipts_.at(lot);
                const auto& f=*r.fragment_screen;
                const double mass=coarse?f.feed_kg-f.fine_kg:f.fine_kg;
                auto staged=runtime_;
                staged.consume_stored_material_kg(coarse?fragment_coarse_lot(lot):fragment_fine_lot(lot),mass);
                staged.add_stored_material_kg(mass,fraction_coupon_lot(lot,coarse));
                staged.consume_stored_energy_j(fraction_compact_energy_j);
                runtime_=std::move(staged);
                r.fraction_compact_tick[coarse?1:0]=runtime_.tick();
                return {true,{},std::nullopt};
            }
            if (id=="fine_thermal" || id=="coarse_thermal") {
                const bool coarse=id=="coarse_thermal";
                const auto reason=fraction_electrical_blocker(lot,coarse,true);
                if (!reason.empty()) return {false,reason,std::nullopt};
                auto& r=specimen_receipts_.at(lot);
                const auto& f=*r.fragment_screen;
                const double mass=coarse?f.feed_kg-f.fine_kg:f.fine_kg;
                const auto rise=fraction_thermal_rise_v1(r.source_body_id,coarse,mass);
                if (!std::isfinite(rise) || rise<=0.0 || rise>2.5) return {false,"Unsupported thermal response",std::nullopt};
                auto staged=runtime_;
                staged.consume_stored_energy_j(fraction_thermal_energy_j);
                runtime_=std::move(staged);
                r.fraction_thermal[coarse?1:0]=SpecimenProvenance::FractionThermalEvidence{runtime_.tick(),rise};
                return {true,{},std::nullopt};
            }
            if (id=="fine_electrical" || id=="coarse_electrical") {
                const bool coarse=id=="coarse_electrical";
                const auto reason=fraction_electrical_blocker(lot,coarse);
                if (!reason.empty()) return {false,reason,std::nullopt};
                auto& r=specimen_receipts_.at(lot);
                const auto resistance=fraction_resistance_v1(r.source_body_id,coarse);
                auto staged=runtime_;
                staged.consume_stored_energy_j(fraction_electrical_energy_j);
                runtime_=std::move(staged);
                r.fraction_electrical[coarse?1:0]=SpecimenProvenance::FractionElectricalEvidence{runtime_.tick(),resistance};
                return {true,{},std::nullopt};
            }
            if (id=="scan_xrf") {
                const auto reason=xrf_scan_blocker(lot);
                if (!reason.empty()) return {false,reason,std::nullopt};
                auto& r=specimen_receipts_.at(lot);
                auto staged=runtime_;
                staged.consume_stored_energy_j(xrf_scan_j);
                runtime_=std::move(staged);
                r.xrf_scan_tick=runtime_.tick();
                r.xrf_scan_model_version=2;
                r.xrf_scan_fragments=!r.crush_trials.empty() && r.crush_trials.back().fractured;
                return {true,{},std::nullopt};
            }
            if (id=="capture_gas" && !research_bench_ && !specimen_research_preview_) {
                const auto reason=gas_capture_blocker(lot);
                if (!reason.empty()) return {false,reason,std::nullopt};
                tray_job_=TrayJob{30,runtime_.tick(),0};
                return {true,{},std::nullopt};
            }
            if (id=="outgas_test") {
                const auto reason=outgas_test_blocker(lot);
                if (!reason.empty()) return {false,reason,std::nullopt};
                auto& r=specimen_receipts_.at(lot);
                auto staged=runtime_;
                staged.consume_stored_energy_j(outgas_test_j);
                runtime_=std::move(staged);
                r.outgas_test_tick=runtime_.tick();
                return {true,{},std::nullopt};
            }
            if (id=="drop_test") {
                const auto reason=drop_test_blocker(lot);
                if (!reason.empty()) return {false,reason,std::nullopt};
                auto& r=specimen_receipts_.at(lot);
                auto staged=runtime_;
                staged.consume_stored_energy_j(drop_test_j);
                runtime_=std::move(staged);
                r.drop_test_tick=runtime_.tick();
                return {true,{},std::nullopt};
            }
            if (id=="install_vibration") {
                const auto reason=vibration_install_blocker(lot);
                if (!reason.empty()) return {false,reason,std::nullopt};
                auto& r=specimen_receipts_.at(lot);
                auto staged=runtime_;
                staged.consume_stored_material_kg(campaign_link_lot(lot),r.refinement_evidence->balance.retained_kg());
                staged.consume_stored_energy_j(vibration_install_j);
                runtime_=std::move(staged);
                r.vibration_install_tick=runtime_.tick();
                release_campaign_crusher();
                return {true,{},std::nullopt};
            }
            if (id=="tap_test") {
                const auto reason=tap_test_blocker(lot);
                if (!reason.empty()) return {false,reason,std::nullopt};
                auto& r=specimen_receipts_.at(lot);
                auto staged=runtime_;
                staged.consume_stored_energy_j(tap_test_j);
                runtime_=std::move(staged);
                r.tap_test_tick=runtime_.tick();
                return {true,{},std::nullopt};
            }
            if (id=="burn") {
                const auto reason=reaction_test_blocker(lot);
                if (!reason.empty()) return {false,reason,std::nullopt};
                auto staged=runtime_;
                staged.consume_stored_energy_j(reaction_test_j);
                staged.consume_stored_material_kg(propellant_lot,reaction_gas_kg);
                runtime_=std::move(staged);
                specimen_receipts_.at(lot).reaction_test_tick=runtime_.tick();
                return {true,{},std::nullopt};
            }
            if (id=="calibrate_xrf") {
                const auto reason=xrf_calibration_blocker(lot);
                if (!reason.empty()) return {false,reason,std::nullopt};
                auto& r=specimen_receipts_.at(lot);
                auto staged=runtime_;
                staged.consume_stored_energy_j(xrf_calibration_j);
                runtime_=std::move(staged);
                r.xrf_calibration_tick=runtime_.tick();
                return {true,{},std::nullopt};
            }
            if (id=="install_xrf") {
                const auto reason=xrf_install_blocker(lot);
                if (!reason.empty()) return {false,reason,std::nullopt};
                auto& r=specimen_receipts_.at(lot);
                auto staged=runtime_;
                staged.consume_stored_material_kg(campaign_link_lot(lot),r.refinement_evidence->balance.retained_kg());
                staged.consume_stored_energy_j(xrf_install_j);
                runtime_=std::move(staged);
                r.xrf_install_tick=runtime_.tick();
                release_campaign_crusher();
                return {true,{},std::nullopt};
            }
            if ((id=="install_fragment_screen" || id=="fragments") && !research_bench_ && !specimen_research_preview_) {
                const bool install=id=="install_fragment_screen";
                const auto reason=fragment_screen_blocker(lot,install);
                if (!reason.empty()) return {false,reason,std::nullopt};
                auto& r=specimen_receipts_.at(lot);
                auto staged=runtime_;
                if (install) {
                    staged.consume_stored_material_kg(campaign_link_lot(lot),r.refinement_evidence->balance.retained_kg());
                    staged.consume_stored_energy_j(fragment_screen_install_j);
                    runtime_=std::move(staged);
                    r.fragment_screen_install_tick=runtime_.tick();
                    release_campaign_crusher();
                } else {
                    const double mass=r.collected_mass_kg;
                    const double fine=fragment_fine_kg_v1(r.source_body_id,mass);
                    if (!std::isfinite(fine) || fine<=0 || fine>=mass)
                        return {false,"Invalid modeled fraction",std::nullopt};
                    staged.consume_stored_material_kg(campaign_fragment_lot(lot),mass);
                    staged.add_stored_material_kg(fine,fragment_fine_lot(lot));
                    staged.add_stored_material_kg(mass-fine,fragment_coarse_lot(lot));
                    staged.consume_stored_energy_j(fragment_screen_test_j);
                    runtime_=std::move(staged);
                    r.fragment_screen=SpecimenProvenance::FragmentScreenEvidence{runtime_.tick(),mass,fine};
                }
                return {true,{},std::nullopt};
            }
            if (id == "bias_pulse" && !research_bench_ && !specimen_research_preview_) {
                const auto reason = bias_pulse_blocker(lot);
                if (!reason.empty()) return {false,reason,std::nullopt};
                auto& receipt = specimen_receipts_.at(lot);
                const auto pulse = campaign_bias_pulse_v1(receipt.source_body_id,runtime_.tick());
                runtime_.consume_stored_energy_j(campaign_bias_pulse_energy_j);
                receipt.bias_pulse = pulse;
                release_campaign_crusher();
                return {true,{},std::nullopt};
            }
            if ((id == "melt" || id == "cast_blank" || id == "refine") && !research_bench_ && !specimen_research_preview_)
                return start_phase_cycle(lot,id == "cast_blank",id == "refine") ? PrimitiveTestResult{true,{},std::nullopt} :
                    PrimitiveTestResult{false,phase_blocker(lot,id == "cast_blank",id == "refine"),std::nullopt};
            for (const auto& question : research_questions(lot)) {
                if (question.id != id) continue;
                if (question.state != ResearchQuestionState::Ready || !question.test)
                    return {false, "Question not ready: " + question.explanation, std::nullopt};
                const bool campaign = !research_bench_ && !specimen_research_preview_;
                if (campaign && *question.test == PrimitiveTest::Crush) specimen_receipts_.at(lot).crush_trials.reserve(2);
                auto result = research_lab_.run(lot,*question.test,runtime_,rig_,
                      campaign ? campaign_equipment(lot) : bench_equipment());
                  if (campaign && result.observation) {
                      auto& r = specimen_receipts_.at(lot);
                        if (result.observation->test == PrimitiveTest::Inspect) {
                          r.optical_inspection_tick = result.observation->tick;
                          r.optical_inspected_mass_kg = result.observation->sample_kg;
                          campaign_optical_lot_.clear();
                          } else if (result.observation->test == PrimitiveTest::Electrical) {
                              r.electrical_tick = result.observation->tick;
                              r.electrical_resistance_ohm = result.observation->measured_resistance_ohm;
                              release_campaign_crusher();
                          } else if (result.observation->test == PrimitiveTest::Thermal) {
                                r.thermal_tick = result.observation->tick;
                                r.thermal_rise_millikelvin = result.observation->thermal_rise_millikelvin;
                                release_campaign_crusher();
                        } else {
                            const bool fractured = result.observation->outcome == PrimitiveOutcome::Fractured;
                            r.crush_trials.push_back({result.observation->tick,*result.observation->applied_force_n,fractured});
                            if (fractured) release_campaign_crusher();
                        }
                  }
                if (specimen_research_preview_ && result.observation &&
                    result.observation->outcome == PrimitiveOutcome::Fractured) {
                    release_preview_crusher();
                }
                return result;
            }
            return {false,"Unknown research question",std::nullopt};
        } catch (const std::exception&) { return {false,"Experiment failed",std::nullopt}; }
    }
    [[nodiscard]] std::size_t intake_receipt_count() const { return specimen_receipts_.size(); }
    [[nodiscard]] std::optional<SpecimenProvenance> specimen_provenance(const std::string& lot) const {
        const auto it = specimen_receipts_.find(lot);
        return it == specimen_receipts_.end() ? std::nullopt : std::optional<SpecimenProvenance>(it->second);
    }

    // The colour of the mark a sample leaves on a white tile (docs/HUNCHES_MK1.md).
    // Metal ores mark it black, plain stone white. Brown can be either, and now and
    // then a dark stone without metal marks it black too. Fixed for each rock.
    [[nodiscard]] std::string streak(const std::string& lot) const {
        const auto r=specimen_provenance(lot);
        if (!r) return {};
        const auto roll=link_hash("streak-v5:"+std::string(material_source_key(r->source_body_id)))/7%100;
        if (campaign_resistance_v1(r->source_body_id)<1000.0) return roll<75 ? "black" : "brown";
        return roll<60 ? "white" : roll<90 ? "brown" : "black";
    }

    [[nodiscard]] std::vector<ScientificKnowledge> research_knowledge() const {
        std::vector<ScientificKnowledge> records;
        for (const auto& lot : research_samples()) {
            auto record = research_lab_.knowledge(lot);
            const auto it = specimen_receipts_.find(lot);
            if (it != specimen_receipts_.end() && it->second.phase_evidence) {
                record.phase_evidence = it->second.phase_evidence;
                ++record.observation_count;
                record.experiment_energy_j += record.phase_evidence->input_j;
                if (it->second.refinement_evidence) {
                    ++record.observation_count;
                    record.experiment_energy_j += it->second.refinement_evidence->cycle.input_j + it->second.refinement_evidence->separation_input_j;
                }
            }
            if (it != specimen_receipts_.end() && it->second.bias_pulse) {
                ++record.observation_count;
                record.experiment_energy_j += campaign_bias_pulse_energy_j;
            }
            records.push_back(std::move(record));
        }
        return records;
    }

    [[nodiscard]] const std::vector<PrimitiveObservation>& research_observations() const {
        return research_lab_.observations();
    }

    [[nodiscard]] double inventory_kg(const std::string& material) const {
        const auto& inv = runtime_.snapshot().material_inventory_kg;
        const auto it = inv.find(material);
        return it == inv.end() ? 0.0 : it->second;
    }
    [[nodiscard]] double storage_used_kg() const { return runtime_.snapshot().storage_used_kg; }
    [[nodiscard]] double storage_capacity_kg() const { return runtime_.snapshot().storage_capacity_kg; }
    [[nodiscard]] double extracted_kg() const { return extracted_kg_; }
    [[nodiscard]] double deposit_remaining_kg() const { return deposit_remaining_kg_; }
    [[nodiscard]] bool has_deposit() const { return has_deposit_; }

    [[nodiscard]] std::string save_json() const {
        if (ground_trial_ticks_>0) return {};
        if (hop_ || (departure_ && !free_flight_)) return {};   // a hop or a launch is session-only; life in orbit is not
        if (outcrop_cut_) return {};  // an active cut is session-only, like a ground trial
        if (bulk_degas_) return {};   // a bake in progress is session-only, like a tray job
        if (strip_) return {};        // a section cut in progress is session-only, like a bake
        if (!campaign_crusher_lot_.empty()) return {};
        if (holding_specimen() || !released_specimen_.empty() || !acquisition_target_.empty()) return {}; // preview carry/withdrawal is not campaign-persistent
        if (research_bench_ || specimen_research_preview_) return {}; // diagnostic journal is not campaign-persistent
        return capture_runtime_json();
    }

    // Explicit versioned diagnostic checkpoint; ordinary campaign load/save
    // remains incompatible. Only the delivered, unrestrained boundary is safe.
    [[nodiscard]] std::string save_research_checkpoint() const {
        if ((!research_bench_ && (!specimen_research_preview_ || !preview_sample_delivered_)) ||
            preview_crusher_seated_ || holding_specimen() || !released_specimen_.empty() ||
            !acquisition_target_.empty() || fix_it_enabled_ || has_deposit_ ||
            !deposits_.empty() || find_body("preview-specimen")) return {};
        try {
            JsonValue checkpoint = JsonValue::make_object();
            checkpoint.set("research_checkpoint_version", JsonValue(research_bench_ ? 2.0 : 1.0));
            if (research_bench_) checkpoint.set("mode", JsonValue(std::string("developer-bench")));
            checkpoint.set("runtime", JsonValue::parse(capture_runtime_json()));
            JsonValue journal = JsonValue::make_array();
            for (const auto& o : research_lab_.observations()) {
                JsonValue entry = JsonValue::make_object();
                entry.set("lot", JsonValue(o.lot_id));
                entry.set("test", JsonValue(std::string(o.test == PrimitiveTest::Inspect ? "inspect" : "crush")));
                entry.set("outcome", JsonValue(std::string(o.outcome == PrimitiveOutcome::Observed ? "observed" :
                    o.outcome == PrimitiveOutcome::Fractured ? "fractured" : "no fracture")));
                entry.set("tick", detail::int64_to_json(o.tick));
                entry.set("mass_kg", JsonValue(o.sample_kg));
                entry.set("energy_j", JsonValue(o.energy_used_j));
                entry.set("force_n", o.applied_force_n ? JsonValue(*o.applied_force_n) : JsonValue());
                entry.set("detail", JsonValue(o.detail));
                entry.set("resulting_lot", JsonValue(o.resulting_lot_id));
                journal.push_back(std::move(entry));
            }
            checkpoint.set("journal", std::move(journal));
            return checkpoint.dump();
        } catch (const std::exception&) { return {}; }
    }

    bool load_research_checkpoint(const std::string& json) {
        if (holding_specimen() || !released_specimen_.empty() || !acquisition_target_.empty() ||
            preview_crusher_seated_ ||
            (!research_bench_ && !specimen_research_preview_ && (runtime_.tick() != 0 || accumulator_ticks_ != 0 ||
                fix_it_enabled_ || !runtime_.static_bodies().empty() || storage_used_kg() != 0.0))) return false;
        try {
            const auto checkpoint = JsonValue::parse(json);
            const auto version = checkpoint.require("research_checkpoint_version").as_double();
            const bool bench = version == 2.0;
            if (bench) {
                if (checkpoint.as_object().size() != 4 ||
                    checkpoint.require("mode").as_string() != "developer-bench") return false;
            } else if (version != 1.0 || checkpoint.as_object().size() != 3) return false;
            if ((research_bench_ && !bench) || (specimen_research_preview_ && bench)) return false;
            const auto runtime_json = checkpoint.require("runtime").dump();
            const auto saved = deserialize_save_game(runtime_json);
            if (saved.probes.size() != 1 || saved.simulation_tick < 0 ||
                !saved.generated_regions.empty() || !saved.lineages.empty()) return false;
            const auto& data = saved.probes.front();
            if (!data.specimen_provenance.empty() || !data.world_deposits.empty() || data.bootstrap_resource_surveyed ||
                data.bootstrap_deposit_remaining_kg || data.bootstrap_extracted_kg) return false;
            for (const auto& b : data.static_bodies)
                if (b.body_id == "preview-specimen" || b.material_id == "opaque-preview-lot" ||
                    b.material_id == "opaque-preview-lot-F") return false;
            PrimitiveMaterialLab lab;
            if (bench) {
                lab.register_sample({"MAT-0001","MAT-0001-F","Irregular opaque solid",500.0});
                lab.register_sample({"MAT-0002","MAT-0002-F","Smooth opaque solid",2000.0});
            } else lab.register_sample({"opaque-preview-lot", "opaque-preview-lot-F", "Opaque solid", 500.0});
            std::vector<PrimitiveObservation> journal;
            std::map<std::string,bool> broken;
            for (const auto& entry : checkpoint.require("journal").as_array()) {
                if (entry.as_object().size() != 9) return false;
                PrimitiveObservation o;
                o.lot_id = entry.require("lot").as_string();
                const auto test = entry.require("test").as_string();
                const auto outcome = entry.require("outcome").as_string();
                if (test != "inspect" && test != "crush") return false;
                if (outcome != "observed" && outcome != "fractured" && outcome != "no fracture") return false;
                o.test = test == "inspect" ? PrimitiveTest::Inspect : PrimitiveTest::Crush;
                o.outcome = outcome == "observed" ? PrimitiveOutcome::Observed :
                    outcome == "fractured" ? PrimitiveOutcome::Fractured : PrimitiveOutcome::NoFracture;
                o.tick = detail::int64_from_json(entry.require("tick"));
                o.sample_kg = entry.require("mass_kg").as_double();
                o.energy_used_j = entry.require("energy_j").as_double();
                const auto& force = entry.require("force_n");
                if (!force.is_null()) o.applied_force_n = force.as_double();
                o.detail = entry.require("detail").as_string();
                o.resulting_lot_id = entry.require("resulting_lot").as_string();
                if (bench) {
                    if (o.lot_id != "MAT-0001" && o.lot_id != "MAT-0002") return false;
                    if (o.sample_kg != (o.lot_id == "MAT-0001" ? .5 : .75) ||
                        (o.applied_force_n && *o.applied_force_n != 1000.0)) return false;
                } else if (o.sample_kg != .42 || (o.applied_force_n &&
                    *o.applied_force_n != 250.0 && *o.applied_force_n != 750.0)) return false;
                broken[o.lot_id] = broken[o.lot_id] || o.outcome == PrimitiveOutcome::Fractured;
                journal.push_back(std::move(o));
                if (journal.size() > (bench ? 4u : 3u)) return false;
            }
            lab.restore_observations(std::move(journal), saved.simulation_tick);
            const auto& inv = data.probe.material_inventory_kg;
            const auto mass = [&](const std::string& lot) {
                const auto it = inv.find(lot);
                return it == inv.end() ? 0.0 : it->second;
            };
            const auto valid_lot = [&](const std::string& lot, double initial) {
                return mass(lot) == (broken[lot] ? 0.0 : initial) &&
                    mass(lot + "-F") == (broken[lot] ? initial : 0.0);
            };
            if (bench ? (!valid_lot("MAT-0001", .5) || !valid_lot("MAT-0002", .75))
                      : !valid_lot("opaque-preview-lot", .42)) return false;
            if (bench && (mass("opaque-preview-lot") != 0 || mass("opaque-preview-lot-F") != 0)) return false;
            if (!bench && (mass("MAT-0001") != 0 || mass("MAT-0001-F") != 0 ||
                mass("MAT-0002") != 0 || mass("MAT-0002-F") != 0)) return false;
            // The ordinary loader already stages all runtime/rig state before
            // commit. The journal has been fully validated before that commit.
            if (!restore_runtime_json(runtime_json)) return false;
            research_lab_ = std::move(lab);
            research_bench_ = bench;
            specimen_research_preview_ = !bench;
            preview_sample_delivered_ = !bench;
            preview_crusher_seated_ = false;
            preview_crusher_load_step_ = 0;
            accumulator_ticks_ = 0;
            return true;
        } catch (const std::exception&) { return false; }
    }

private:
    [[nodiscard]] std::string capture_runtime_json() const {
        SaveGameV1 save;
        save.simulation_tick = runtime_.tick();
        // Save format v3's world facts must survive Godot's native bridge,
        // not vanish when the player uses the actual in-game F5/F6 path.
        save.universe_seed = universe_seed_;
        save.generation_algorithm_version = generation_algorithm_version_;
        save.generated_regions = generated_regions_;
        ProbeSaveData data = capture_probe_save_data(runtime_, rig_);
        for (const auto& [lot,r] : specimen_receipts_) data.specimen_provenance.push_back(r);
        data.experimental_cells=experimental_cells_;
        data.bootstrap_resource_surveyed = has_deposit_;
        if (has_deposit_) {
            data.bootstrap_deposit_remaining_kg = deposit_remaining_kg_;
            data.bootstrap_extracted_kg = extracted_kg_;
        }
        for (const auto& [id, d] : deposits_) {  // #378 G08: world deposits and their surveys
            data.world_deposits.push_back({id, d.deposit.material_id, d.deposit.display_name, d.deposit.remaining_kg,
                                           d.extracted_kg, d.deposit.extraction_kg_per_cycle, d.surveyed});
        }
        for (const auto& [id, c] : caches_)  // mine slice 3
            data.opening_structures.push_back({id, "cache", c.built_tick, cache_capacity_kg(), c.stored});
        for (const auto& [id, tick] : stations_)  // mine slice 4
            data.opening_structures.push_back({id, "station", tick, 0.0, {}});
        for (const auto& [id, tick] : fabricators_)  // mine slice 8
            data.opening_structures.push_back({id, "fabricator", tick, 0.0, {}});
        if (furnace_built_) data.opening_structures.push_back({kSunFurnaceId, "furnace", *furnace_built_, 0.0, {}});
        data.furnace_loads = furnace_loads_;
        data.furnace_tender = tender_;
        data.flyer = flyer_;
        if (wheel_ && wheel_->id == kFlyerId) data.flyer->state = "returning";
        if (departure_ && free_flight_)
            data.orbit = OrbitStay{departure_->start_tick,departure_->plan.gas_kg,departure_->plan.burn_s,departure_->plan.orbit_mps,
                                   *free_flight_,flight_scheme_,stern_found_,latched_,stern_gas_kg_,hauler_,weld_s_,ship_,rock_found_,dock_,works_,voyage_,living_world_saved(),legacy_,new_worlds_saved(),wrecks_,stars_};
        data.salvage = salvage_;
        data.opening_upgrades.assign(upgrades_.begin(), upgrades_.end());
        data.recycler = recycler_;
        data.lab_program = lab_;
        data.neighbour = neighbour_;
        data.rock_readings = readings_;
        data.bulk_degas_batches = bulk_batches_;
        data.flight_core_strips = strips_;
        data.hop_flights = hops_;
        for (const auto& [id, b] : bots_) data.worker_bots.push_back(b);  // mine slice 5
        data.mining_team = team_;
        save.probes.push_back(data);
        return serialize_save_game(save);
    }

public:
    // Replaces the whole simulation state with the save's. Everything is parsed, validated and built into
    // temporaries first; if anything fails, nothing changes and false is returned (never an exception).
    // A save without a recorded deposit restores the no-deposit state rather than keeping the current one.
    bool load_json(const std::string& json) {
        if (ground_trial_ticks_>0) return false;
        if (hop_) return false;   // after a launch, loading is the way back
        if (outcrop_cut_) return false;
        if (bulk_degas_) return false;
        if (strip_) return false;
        if (!campaign_crusher_lot_.empty()) return false;
        if (holding_specimen() || !released_specimen_.empty() || !acquisition_target_.empty()) return false;
        if (research_bench_ || specimen_research_preview_) return false; // diagnostic journal is not a campaign save
        return restore_runtime_json(json);
    }

private:
    bool restore_runtime_json(const std::string& json) {
        try {
            const SaveGameV1 loaded = deserialize_save_game(json);
            if (loaded.probes.empty()) return false;
            // Prepare every v3 campaign region in a temporary BEFORE
            // mutating the live Godot runtime; malformed regions already
            // failed closed in deserialize_save_game().
            std::vector<GeneratedRegionRecord> new_regions = loaded.generated_regions;
            const ProbeSaveData& data = loaded.probes.at(0);
            // Nothing but a hop reaches the far side of the rift.
            if (data.probe.awakening_fragment_v1 && beyond_rift(data.probe.position_m.x, data.probe.position_m.y + kDriveLineToleranceM) &&
                std::none_of(data.hop_flights.begin(), data.hop_flights.end(), [](const HopFlight& h) {
                    return !h.aborted && beyond_rift(h.land_x(), h.land_y()+1e-6); })) return false;
            DamageAwareProbeRuntime new_runtime(restore_probe_runtime(data, loaded.simulation_tick));
            ManipulatorRig new_rig = restore_manipulator_rig(data, collision_guard());
            if (!new_rig.arm(ManipulatorArmId::Port).grasped_target_body_id.empty() ||
                !new_rig.arm(ManipulatorArmId::Starboard).grasped_target_body_id.empty()) return false;
            const bool new_has_deposit =
                data.bootstrap_resource_surveyed && data.bootstrap_deposit_remaining_kg.has_value();
            const double new_remaining = new_has_deposit ? *data.bootstrap_deposit_remaining_kg : 0.0;
            const double new_extracted = data.bootstrap_extracted_kg.value_or(0.0);
            // World deposits come back from the save (the schema guarantees each names a saved body); a save
            // without them restores none, never keeping the current session's deposits or surveys.
            std::map<std::string, WorldDeposit> new_deposits;
            for (const WorldDepositSaveData& w : data.world_deposits) {
                WorldDeposit d;
                for (const StaticSphereBody& body : data.static_bodies) {
                    if (body.body_id == w.body_id) d.deposit.body = body;
                }
                d.deposit.material_id = w.material_id;
                d.deposit.display_name = w.display_name;
                d.deposit.remaining_kg = w.remaining_kg;
                d.deposit.extraction_kg_per_cycle = w.extraction_kg_per_cycle;
                d.extracted_kg = w.extracted_kg;
                d.surveyed = w.surveyed;
                new_deposits.emplace(w.body_id, d);
            }
            std::map<std::string, OpeningCache> new_caches;
            for (const auto& b : data.worker_bots) if (b.built_tick > loaded.simulation_tick) return false;
            for (const auto& r : data.rock_readings) if (r.tick > loaded.simulation_tick) return false;
            std::map<std::string, std::int64_t> new_stations, new_fabricators;
            std::optional<std::int64_t> new_furnace;
            for (const auto& st : data.opening_structures) {
                if (st.built_tick > loaded.simulation_tick) return false;
                if (st.kind == "station") new_stations[st.body_id] = st.built_tick;
                else if (st.kind == "fabricator") new_fabricators[st.body_id] = st.built_tick;
                else if (st.kind == "furnace") new_furnace = st.built_tick;
                else new_caches[st.body_id] = OpeningCache{st.built_tick, st.stored_material_kg};
            }
            std::map<std::string,SpecimenProvenance> new_receipts;
            PrimitiveMaterialLab new_lab;
            std::vector<PrimitiveObservation> observations;
            for (const auto& r : data.specimen_provenance) {
                new_receipts.emplace(r.lot_id,r);
                if (!r.source_radius_m) continue;
                const auto profile = campaign_profile(r);
                new_lab.register_sample(profile);
                if (r.optical_inspection_tick)
                    observations.push_back({r.lot_id,PrimitiveTest::Inspect,PrimitiveOutcome::Observed,
                        *r.optical_inspection_tick,*r.optical_inspected_mass_kg,
                        PrimitiveMaterialLab::inspect_energy_j,std::nullopt,profile.appearance+"; composition unknown",r.lot_id});
                if (r.electrical_tick)
                    observations.push_back({r.lot_id,PrimitiveTest::Electrical,PrimitiveOutcome::Observed,
                        *r.electrical_tick,r.collected_mass_kg,PrimitiveMaterialLab::electrical_energy_j,std::nullopt,
                        PrimitiveMaterialLab::electrical_detail(),r.lot_id,r.electrical_resistance_ohm});
                if (r.thermal_tick)
                    observations.push_back({r.lot_id,PrimitiveTest::Thermal,PrimitiveOutcome::Observed,
                        *r.thermal_tick,r.collected_mass_kg,thermal_test_energy_j(r.collected_mass_kg),std::nullopt,
                        PrimitiveMaterialLab::thermal_detail(),r.lot_id,std::nullopt,r.thermal_rise_millikelvin});
                for (const auto& t : r.crush_trials)
                    observations.push_back({r.lot_id,PrimitiveTest::Crush,
                        t.fractured ? PrimitiveOutcome::Fractured : PrimitiveOutcome::NoFracture,
                        t.tick,r.collected_mass_kg,PrimitiveMaterialLab::crush_energy_j,t.force_n,
                        t.fractured ? "Fractured under applied load; composition and hardness unknown" :
                            "No fracture observed at applied load; higher loads untested",
                        t.fractured ? profile.fragments_lot_id : r.lot_id});
            }
            std::stable_sort(observations.begin(),observations.end(),[](const auto& a,const auto& b){return a.tick<b.tick;});
            new_lab.restore_observations(std::move(observations),loaded.simulation_tick);
            runtime_ = std::move(new_runtime);
            accumulator_ticks_ = 0; // discard prior session fractional wall time at restore
            rig_ = std::move(new_rig);
            specimen_receipts_ = std::move(new_receipts);
            experimental_cells_ = data.experimental_cells;
            research_lab_ = std::move(new_lab);
            pending_specimen_receipt_.reset();
            campaign_optical_lot_.clear();
            release_campaign_crusher();
            has_deposit_ = new_has_deposit;
            deposit_remaining_kg_ = new_remaining;
            extracted_kg_ = new_extracted;
            deposits_ = std::move(new_deposits);
            caches_ = std::move(new_caches);
            stations_ = std::move(new_stations);
            fabricators_ = std::move(new_fabricators);
            upgrades_ = std::set<std::string>(data.opening_upgrades.begin(), data.opening_upgrades.end());
            recycler_ = data.recycler;
            lab_ = data.lab_program;
            neighbour_ = data.neighbour;
            lab_status_.clear();
            recycler_status_.clear();
            readings_ = data.rock_readings;
            furnace_built_ = new_furnace;
            furnace_loads_ = data.furnace_loads;
            tender_ = data.furnace_tender;
            flyer_ = data.flyer;
            flyer_found_.clear();
            salvage_ = data.salvage;
            bulk_batches_ = data.bulk_degas_batches;
            bulk_degas_.reset();
            strips_ = data.flight_core_strips;
            strip_.reset();
            settle_sections();
            last_strip_result_.clear();
            run_.reset();  // a propellant run is session-only
            last_run_result_.clear();
            last_bulk_degas_result_.clear();
            hops_ = data.hop_flights;
            hop_.reset();
            departure_.reset();
            free_flight_.reset();
            flight_command_={}; flight_gas_kgps_=stern_bump_mps_=tow_s_=0.0;
            stern_found_=docking_=latched_=false; stern_gas_kg_=stern_gas_full_kg; hauler_={}; weld_s_=0.0; ship_.reset(); rock_found_=false; dock_={}; works_={}; voyage_={}; wrecks_={}; ring_holds_=false; wreck_lamp_={}; world_={}; world_now_={}; world_eye_={}; world_looking_=false; worlds_={}; stars_={}; new_now_={}; new_eye_={}; legacy_.reset(); digger_.reset(); tug_.reset(); own_wheel_.reset(); station_=false;
            if (data.orbit) {
                const auto& o=*data.orbit;
                departure_=DepartureFlight{{true,o.burn_gas_kg,o.burn_s,o.orbit_mps},o.launch_tick};
                free_flight_=o.flight; flight_scheme_=o.scheme;
                stern_found_=o.stern_found; latched_=o.latched; stern_gas_kg_=o.stern_gas_kg; hauler_=o.hauler; weld_s_=o.weld_s; ship_=o.ship; rock_found_=o.rock_found; works_=o.works; voyage_=o.voyage; wrecks_=o.wrecks; world_=o.world; worlds_=o.worlds; stars_=o.stars; legacy_=o.legacy; station_=false; dock_=o.dock;
            }
            runtime_.set_above_night(free_flight_.has_value());
            runtime_.set_stern_fan_w(docked() ? stern_fan_now_w() : 0.0);
            last_hop_result_.clear();
            bots_.clear();
            wheel_.reset();
            for (const auto& b : data.worker_bots) bots_[b.body_id] = b;
            team_ = data.mining_team;
            pending_bot_.reset();
            universe_seed_ = loaded.universe_seed;
            generation_algorithm_version_ = loaded.generation_algorithm_version;
            generated_regions_ = std::move(new_regions);
            pending_contacts_ = 0;
            // In-progress Fix_It operations are intentionally not persisted yet. A load replaces
            // the authoritative world state, so no executor decision/progress from the old world
            // may run against the restored probe on the next fixed step.
            fix_it_running_ = false;
            fix_it_waiting_ = false;
            fix_it_repair_ = FixItRepairExecutor{};
            fix_it_last_completed_material_consumed_kg_ = 0.0;
            fix_it_total_material_consumed_kg_ = 0.0;
            fix_it_last_decision_.reset();
            fix_it_last_event_.clear();
            fix_it_events_.clear();
            return true;
        } catch (const std::exception&) {
            return false;
        }
    }

public:
    // ------------------------------------------------------------------ configurable input (owner, 2026-11-28)
    // input_binding.hpp already carries the whole remapping system -- a semantic action catalog, two binding
    // slots per action, conflict detection, fail-closed clearing of essential-navigation actions, and versioned
    // JSON persistence -- and no engine has ever called it. The Godot path hardcodes keys in a GDScript match
    // statement instead, so nothing is configurable, and the two layouts have silently diverged: the core's
    // default table is the Unreal audit, where R is camera righting, Y toggles the autopilot and T selects a
    // target, while the Godot first loop uses those same three for scan, tool and arm. Exposing the real system
    // is what makes the mapping configurable; a Godot-shaped default on top of it is what stops the Unreal
    // layout being inherited by surprise.
    [[nodiscard]] bool input_load(const std::string& json_text) {
        // Parse explicitly so a fallback to defaults is reported as a failed restore.
        try {
            bindings_ = everward::simulation::BindingPreferences::from_json(
                everward::simulation::JsonValue::parse(json_text));
            return true;
        } catch (const std::exception&) {
            bindings_ = everward::simulation::default_binding_preferences();
            return false;
        }
    }

    [[nodiscard]] std::string input_dump() const { return bindings_.dump(); }

    // "" when nothing is bound to that input in that context. An unbound key must read as inert rather than be
    // guessed at, which is what keeps it harmless.
    [[nodiscard]] std::string input_resolve(const std::string& context_id,
                                           const std::string& device_id,
                                           const std::string& identifier) const {
        const auto context = input_context_from_id(context_id);
        if (!context) {
            return {};
        }
        const auto device = input_device_or_none(device_id);
        if (!device) {
            return {};   // an unparseable device is not bound to anything, and must not be a crash
        }
        const everward::simulation::PhysicalBinding binding{*device, identifier};
        const auto action = bindings_.resolve(*context, binding);
        return action ? everward::simulation::action_id(*action) : std::string{};
    }

    [[nodiscard]] std::vector<std::string> input_bindings_for(const std::string& action_id) const {
        std::vector<std::string> out;
        const auto action = input_action_or_none(action_id);
        if (!action) {
            return out;
        }
        for (const auto& binding : bindings_.bindings_for(*action)) {
            out.push_back(everward::simulation::device_kind_id(binding.device) + ":" + binding.identifier);
        }
        return out;
    }

    // Returns the outcome and, on a conflict, which action already holds that input, so a remapping screen can
    // say what it collides with instead of refusing without explanation.
    [[nodiscard]] std::pair<std::string, std::string> input_rebind(const std::string& action_id,
                                                                  int slot,
                                                                  const std::string& device_id,
                                                                  const std::string& identifier) {
        if (slot < 0) {
            return {"invalid_slot", {}};
        }
        const auto action = input_action_or_none(action_id);
        const auto device = input_device_or_none(device_id);
        if (!action) {
            return {"unknown_action", {}};
        }
        if (!device) {
            return {"unknown_device", {}};
        }
        if (identifier.empty()) {
            return {"invalid_identifier", {}};
        }
        const everward::simulation::PhysicalBinding binding{*device, identifier};
        const auto outcome = bindings_.rebind(*action, static_cast<std::size_t>(slot), binding);
        switch (outcome.result) {
            case everward::simulation::RebindResult::Applied:
                return {"applied", {}};
            case everward::simulation::RebindResult::InvalidSlot:
                return {"invalid_slot", {}};
            case everward::simulation::RebindResult::Conflict:
                return {"conflict", outcome.conflicting_action
                                        ? everward::simulation::action_id(*outcome.conflicting_action)
                                        : std::string{}};
        }
        return {"invalid_slot", {}};
    }

    [[nodiscard]] std::string input_clear(const std::string& action_id, int slot) {
        if (slot < 0) {
            return "invalid_slot";
        }
        const auto action = input_action_or_none(action_id);
        if (!action) {
            return "unknown_action";
        }
        switch (bindings_.clear_binding(*action, static_cast<std::size_t>(slot))) {
            case everward::simulation::ClearResult::Applied:
                return "applied";
            case everward::simulation::ClearResult::RefusedEssentialNavigation:
                return "refused_essential_navigation";
            case everward::simulation::ClearResult::InvalidSlot:
                return "invalid_slot";
        }
        return "invalid_slot";
    }

    // Everything a controls screen needs, straight from the catalog: the action, its context, the player-legible
    // description that holds whatever key happens to be bound, and whether a remapping UI may leave it unbound.
    [[nodiscard]] std::vector<std::array<std::string, 4>> input_catalog() const {
        std::vector<std::array<std::string, 4>> out;
        for (const auto& descriptor : everward::simulation::semantic_action_catalog()) {
            out.push_back({everward::simulation::action_id(descriptor.action),
                           input_context_id(descriptor.context),
                           descriptor.description,
                           descriptor.essential_navigation ? "essential" : "optional"});
        }
        return out;
    }

private:
    [[nodiscard]] static std::optional<everward::simulation::DeviceKind> input_device_or_none(
        const std::string& id) {
        // input_binding.hpp's device_kind_from_id() throws on anything it does not recognise, and an exception
        // crossing into Godot kills the process rather than failing the call. It is also case-sensitive
        // ("Keyboard", not "keyboard"), which is exactly the kind of mismatch a remapping screen will produce.
        // So: parse here, accept either case, and report the failure as a value.
        std::string lowered;
        lowered.reserve(id.size());
        for (const char c : id) {
            lowered.push_back(static_cast<char>(
                c >= 'A' && c <= 'Z' ? c - 'A' + 'a' : c));
        }
        if (lowered == "keyboard") return everward::simulation::DeviceKind::Keyboard;
        if (lowered == "mousebutton") return everward::simulation::DeviceKind::MouseButton;
        if (lowered == "gamepadbutton") return everward::simulation::DeviceKind::GamepadButton;
        if (lowered == "gamepadaxis") return everward::simulation::DeviceKind::GamepadAxis;
        return std::nullopt;
    }

    [[nodiscard]] static std::optional<everward::simulation::SemanticAction> input_action_or_none(
        const std::string& id) {
        // Same reasoning: action_from_id() throws on an unknown id.
        try {
            return everward::simulation::action_from_id(id);
        } catch (const std::exception&) {
            return std::nullopt;
        }
    }

    [[nodiscard]] static std::string input_context_id(everward::simulation::MappingContext context) {
        switch (context) {
            case everward::simulation::MappingContext::Gameplay: return "gameplay";
            case everward::simulation::MappingContext::Manipulator: return "manipulator";
            case everward::simulation::MappingContext::UI: return "ui";
            case everward::simulation::MappingContext::Development: return "development";
        }
        return "gameplay";
    }

    [[nodiscard]] static std::optional<everward::simulation::MappingContext> input_context_from_id(
        const std::string& id) {
        if (id == "gameplay") return everward::simulation::MappingContext::Gameplay;
        if (id == "manipulator") return everward::simulation::MappingContext::Manipulator;
        if (id == "ui") return everward::simulation::MappingContext::UI;
        if (id == "development") return everward::simulation::MappingContext::Development;
        return std::nullopt;
    }

    everward::simulation::BindingPreferences bindings_ =
        everward::simulation::default_binding_preferences();

    // Hull self-collision plus the registered bodies around the probe, as the Unreal adapter builds it.
    void require_clear_withdrawal(ManipulatorArmId id) const {
        if (!acquisition_target_.empty() && id == acquisition_arm_)
            throw std::runtime_error("cancel acquisition before stowing");
        if (!released_specimen_.empty() && id == released_arm_)
            throw std::runtime_error("withdraw wrist from released specimen before stowing");
    }

    void begin_specimen_withdrawal(ManipulatorArmId id) {
        const auto held=rig_.arm(id).grasped_target_body_id;
        pending_specimen_receipt_.reset();
        rig_.release_grasp(id);
        released_arm_=id;
        released_specimen_=held;
        finish_specimen_withdrawal();
    }

    void finish_specimen_withdrawal() {
        if (released_specimen_.empty()) return;
        const auto body=find_body(released_specimen_);
        if (!body) { released_specimen_.clear(); return; }
        const auto& a=rig_.arm(released_arm_);
        const auto wrist=manipulator_arm_contact_samples(released_arm_,a.deployment_fraction,a.angles).wrist;
        const auto& snap=runtime_.snapshot();
        const auto centre=contact_add(snap.position_m,rotate_local_contact_offset(wrist.center_m,snap.attitude_degrees));
        const auto delta=contact_subtract(centre,body->center_m);
        if (std::hypot(delta.x,delta.y,delta.z) >= wrist.radius_m+body->radius_m)
            released_specimen_.clear();
    }

    [[nodiscard]] bool holding_specimen() const {
        return !rig_.arm(ManipulatorArmId::Port).grasped_target_body_id.empty() ||
               !rig_.arm(ManipulatorArmId::Starboard).grasped_target_body_id.empty();
    }

    [[nodiscard]] ManipulatorRig::SelfCollisionGuard collision_guard() const {
        return [this](ManipulatorArmId id,double fraction,ManipulatorArmAngles a) {
            if (!rig_.arm(id).grasped_target_body_id.empty())
                return make_preview_payload_guard(runtime_,rig_)(id,fraction,a);
            const auto& snap = runtime_.snapshot();
            if (manipulator_pose_intersects_hull(id,fraction,a,ProbeCompoundCollisionEnvelope{}))
                return false;
            // On the basin floor the ground itself is in the arm's reach.
            if (snap.awakening_fragment_v1 && off_spine()) {
                const auto links=manipulator_arm_contact_samples(id,fraction,a);
                if (links.elbow.center_m.z-links.elbow.radius_m<-kHullClearanceM ||
                    links.wrist.center_m.z-links.wrist.radius_m<-kHullClearanceM ||
                    (rig_.arm(id).tool_attached && !tip_above_ground(a,id,fraction))) return false;
            }
            if (!acquisition_target_.empty() && id==acquisition_arm_) {
                const auto target=find_body(acquisition_target_);
                const auto& state=rig_.arm(id);
                if (!target || !state.is_deployed || state.tool_attached ||
                    contact_dot(target->velocity_mps,target->velocity_mps)>1e-12) return false;
                const auto points=manipulator_arm_contact_samples(id,fraction,a);
                const auto world=[&](Vector3d p) {
                    return contact_add(snap.position_m,rotate_local_contact_offset(p,snap.attitude_degrees));
                };
                const auto elbow=contact_subtract(world(points.elbow.center_m),target->center_m);
                const auto wrist=contact_subtract(world(points.wrist.center_m),target->center_m);
                if (std::hypot(elbow.x,elbow.y,elbow.z)<points.elbow.radius_m+target->radius_m)
                    return false;
                if (std::hypot(wrist.x,wrist.y,wrist.z)<points.wrist.radius_m+target->radius_m) {
                    // Wrist contact sphere is a coarse gripper envelope, not
                    // solid metal. Use a hypothetical payload to check the
                    // capture aperture against hull, chamber and other bodies.
                    // The actual specimen stays registered at its world pose.
                    auto staged=rig_;
                    staged.begin_grasp(id,acquisition_target_);
                    return make_preview_payload_guard(runtime_,staged)(id,fraction,a);
                }
                return make_preview_payload_guard(runtime_,rig_)(id,fraction,a);
            }
            if (released_specimen_.empty() || id != released_arm_)
                return !manipulator_pose_intersects_environment(id,fraction,a,
                    ProbeWorldPose{snap.position_m,snap.attitude_degrees},runtime_.static_bodies());
            const auto world = [&](Vector3d p) {
                return contact_add(snap.position_m,rotate_local_contact_offset(p,snap.attitude_degrees));
            };
            const auto& state = rig_.arm(id);
            const auto before = manipulator_arm_contact_samples(id,state.deployment_fraction,state.angles);
            const auto next = manipulator_arm_contact_samples(id,fraction,a);
            const auto distance = [&](Vector3d p,const StaticSphereBody& b) {
                const auto delta=contact_subtract(world(p),b.center_m);
                return std::hypot(delta.x,delta.y,delta.z);
            };
            for (const auto& b : runtime_.static_bodies()) {
                if (distance(next.elbow.center_m,b) < next.elbow.radius_m+b.radius_m) return false;
                const double d=distance(next.wrist.center_m,b);
                const double limit=next.wrist.radius_m+b.radius_m;
                if (d >= limit) continue;
                // Only the releasing wrist may leave its existing overlap,
                // and never move deeper or re-enter after clearing contact.
                const double previous=distance(before.wrist.center_m,b);
                if (b.body_id != released_specimen_ || !std::isfinite(d) ||
                    previous >= limit || !(d > previous)) return false;
            }
            return true;
        };
    }

    static constexpr double kHullClearanceM=1.0;   // the wreck's underside below its centre
    [[nodiscard]] bool tip_above_ground(ManipulatorArmAngles a,ManipulatorArmId id,double fraction=1.0) const {
        return !off_spine() || manipulator_tool_tip_contact_sample(id,fraction,a).center_m.z>-kHullClearanceM+0.05;
    }

    [[nodiscard]] static std::optional<PowerSubsystem> power_subsystem(int s) {
        switch (s) {
            case 0: return PowerSubsystem::Sensors;
            case 1: return PowerSubsystem::Propulsion;
            case 2: return PowerSubsystem::Computation;
            case 3: return PowerSubsystem::Thermal;
            default: return std::nullopt;
        }
    }

    [[nodiscard]] static std::optional<ManipulatorArmId> arm_id(int arm) {
        if (arm == 0) return ManipulatorArmId::Port;
        if (arm == 1) return ManipulatorArmId::Starboard;
        return std::nullopt;
    }

    [[nodiscard]] std::optional<StaticSphereBody> find_body(const std::string& id) const {
        for (const StaticSphereBody& body : runtime_.static_bodies()) {
            if (body.body_id == id) return body;
        }
        return std::nullopt;
    }

    static const char* subsystem_name(PowerSubsystem s) {
        switch (s) {
            case PowerSubsystem::Sensors: return "SENSORS";
            case PowerSubsystem::Propulsion: return "PROPULSION";
            case PowerSubsystem::Computation: return "COMPUTATION";
            case PowerSubsystem::Thermal: return "THERMAL";
        }
        return "UNKNOWN";
    }
    static const char* stage_name(FixItStage s) {
        switch (s) {
            case FixItStage::Repair: return "REPAIR";
            case FixItStage::Replacement: return "REPLACEMENT";
            case FixItStage::Upgrade: return "UPGRADE";
            case FixItStage::Redesign: return "REDESIGN";
            case FixItStage::Evolution: return "EVOLUTION";
        }
        return "UNKNOWN";
    }
    void fix_it_event(std::string line) {
        fix_it_last_event_ = line;
        fix_it_events_.push_back(std::move(line));
        if (fix_it_events_.size() > 64) fix_it_events_.erase(fix_it_events_.begin());
    }
    static std::string kg_breakdown(const std::map<std::string, double>& by_material) {
        std::string out;
        char buf[160];
        for (const auto& [id, kg] : by_material) {
            std::snprintf(buf, sizeof(buf), "%s%s %.2f kg", out.empty() ? "" : ", ", id.c_str(), kg);
            out += buf;
        }
        return out.empty() ? std::string("nothing") : out;
    }

    // FixItRuntimeActor::AdvanceFixIt / ReplanOrStart, on the fixed step.
    bool generic_repair_material(const std::string& lot) const {
        // Unqualified manufactured lots must remain available for explicit
        // qualification; the legacy generic repair draw cannot consume them.
        for (const auto& c:experimental_cells_) for (const auto& role:c.role_lots) if (role==lot) return false;
        // A fitted drill bit is installed tooling, not feedstock (mine slice 2).
        if (lot.starts_with("drill-bit:")) return false;
        return !fragment_screen_reserved(lot) && !solar_reserved(lot) && !battery_reserved(lot) && !refinement_reserved(lot) && !tray_reserved(lot) && !link_reserved(lot) && !lot.starts_with("campaign-cast:");
    }
    void advance_fix_it(double step_s) {
        if (awakening_energy_active() && (runtime_.snapshot().power_allocated_computation_w<25.0 || stored_energy_j()<=0.0)) return;
        char buf[320];
        if (fix_it_running_) {
            const double stored_before = runtime_.snapshot().storage_used_kg;
            fix_it_repair_.advance(runtime_, step_s,[this](const std::string& lot){return generic_repair_material(lot);});
            fix_it_total_material_consumed_kg_ += stored_before - runtime_.snapshot().storage_used_kg;
            const auto& status = fix_it_repair_.status();
            if (status.state == FixItExecutionState::Completed) {
                fix_it_last_completed_material_consumed_kg_ = status.material_consumed_kg;
                fix_it_running_ = false;
                fix_it_waiting_ = false;
                std::snprintf(buf, sizeof(buf), "%s restored to %.0f%%; consumed %.2f kg (%s) and %.0f J.",
                              subsystem_name(status.decision->subsystem), status.decision->target_integrity * 100.0,
                              status.material_consumed_kg, kg_breakdown(status.material_consumed_breakdown_kg).c_str(),
                              status.energy_consumed_j);
                fix_it_event(buf);
            } else if (status.state == FixItExecutionState::Interrupted) {
                fix_it_running_ = false;
                fix_it_waiting_ = true;
                fix_it_event(status.detail);
            }
            return;
        }
        const auto& snap = runtime_.snapshot();
        FixItResources resources;
        resources.material_kg = runtime_.eligible_material_kg([this](const std::string& lot){return generic_repair_material(lot);});
        resources.energy_j = snap.stored_energy_j;
        resources.available_time_s = std::numeric_limits<double>::max();
        fix_it_last_decision_ = FixItPlanner::plan_next(runtime_.component_integrity(), resources);
        if (!fix_it_last_decision_) {
            fix_it_waiting_ = false;
            return;
        }
        const FixItDecision& d = *fix_it_last_decision_;
        if (d.stage != FixItStage::Repair) {
            fix_it_waiting_ = d.stage == FixItStage::Replacement;  // fabrication is not online yet
            return;
        }
        if (resources.material_kg + 1e-9 < d.material_required_kg || snap.stored_energy_j + 1e-6 < d.energy_required_j) {
            fix_it_waiting_ = true;
            return;
        }
        fix_it_repair_.start(d);
        fix_it_running_ = true;
        fix_it_waiting_ = false;
        std::snprintf(buf, sizeof(buf), "%s %.0f%% -> %.0f%% // need %.2f kg, %.0f J, %.1f s // %s",
                      subsystem_name(d.subsystem), d.integrity_before * 100.0, d.target_integrity * 100.0,
                      d.material_required_kg, d.energy_required_j, d.time_required_s, d.reason.c_str());
        fix_it_event(buf);
    }

    // Counts contacts for drain_contact_events and latches surveys from genuine ScanCompleted events (G05: a later
    // cancelled scan or a scan of another target never clears one). Manipulator events are not needed yet.
    void consume_events() {
        for (const DomainEvent& e : runtime_.drain_events()) {
            if (e.type == DomainEventType::Contact) ++pending_contacts_;
            for (auto& [id, d] : deposits_) {
                if (scan_event_completes_survey(e, id)) d.surveyed = true;
            }
        }
        (void)rig_.drain_events();
    }

    [[nodiscard]] ResourceDeposit deposit_at_tool_tip(double remaining_kg) const {
        const ManipulatorArmState& arm = rig_.arm(ManipulatorArmId::Port);
        const ManipulatorArmSample tip =
            manipulator_tool_tip_contact_sample(ManipulatorArmId::Port, arm.deployment_fraction, arm.angles);
        ResourceDeposit deposit;
        deposit.body.body_id = kTarget;
        deposit.body.radius_m = 0.50;
        deposit.body.center_m = {tip.center_m.x + deposit.body.radius_m + tip.radius_m + 0.20, tip.center_m.y,
                                 tip.center_m.z};
        deposit.material_id = "iron_regolith";
        deposit.display_name = "Iron-bearing regolith";
        deposit.remaining_kg = remaining_kg;
        deposit.extraction_kg_per_cycle = 5.0;
        return deposit;
    }

    static constexpr const char* kTarget = "bootstrap-rock";
    // Engine-independent save-v3 world facts. The Godot presentation layer
    // never owns a second mutable atlas. Region activation and construction
    // commands will be exposed as separately tested gameplay actions.
    std::int64_t universe_seed_{0};
    int generation_algorithm_version_{1};
    std::vector<GeneratedRegionRecord> generated_regions_{};
    // Diagnostic equipment proxies are confined to these explicit fixtures.
    // Production contact and visibility integration is still required.
    [[nodiscard]] PrimitiveTestEquipment bench_equipment() const {
        if (specimen_research_preview_) return {preview_sample_delivered_, preview_crusher_seated(), preview_crusher_force_n()};
        return {research_bench_, research_bench_, 1000.0};
    }
    std::string campaign_optical_lot_;
    std::string campaign_crusher_lot_;
    std::optional<PhaseCycle> phase_cycle_;
    std::optional<TrayJob> tray_job_;
    std::int64_t ground_trial_ticks_{};
    int ground_trial_direction_{1};
    // Not saved: saving is refused while any ground trial is active.
    std::optional<double> ground_trial_target_x_;
    static constexpr double kGroundTargetStopM=0.005;
    // Turning on the spot. What is left of the probe is a fragment about 2.2 m square
    // (awakening_wreck_power.glb), not the canonical 15.8 m hull: the drive's rated force
    // acts 0.8 m from its centre against a uniform square's inertia.
    static constexpr double kTurnPulseDeg=15.0;
    static constexpr double kTurnMaxRateDegS=5.0;
    static constexpr double kTurnLeverM=0.8;
    static constexpr double kFragmentWidthM=2.2;
    static constexpr double kSquareToleranceDeg=0.05;
    static constexpr double kDriveLineToleranceM=0.005;
    // Ground under the wreck's centre, matching crash_ground.gd: a narrow rock spine at z 0,
    // one ramp down its right flank, and the level basin floor beyond the talus.
    // Heights are the wreck's own z (its underside is 1.0 m below its centre).
    static constexpr double kFootingLeftM=-0.25,kFootingRightM=0.80;
    bool ground_turn_=false;
    std::optional<double> ground_turn_target_;   // degrees still to turn, unsigned
    double ground_turn_rate_{};                  // deg/s
    std::string last_ground_result_;             // session-only
    static constexpr double kFloorZ=-2.75;
    static constexpr double kBasinGroundZ=kFloorZ-1.0;   // kFloorZ is where the hull rests its middle
    static constexpr double kRampHalfWidthM=1.2;            // for the centre; the rock is wider
    static constexpr double kRampFootM=11.2,kRampBlendM=1.0;
    static constexpr double kTalusFootM=6.4,kRampBankM=5.2;  // floor starts beyond these
    static constexpr double kBasinAftM=-16.0,kBasinForeM=28.0,kBasinRightM=46.0;
    // The rift: lips at y 47.1 and 49.3, both wandering by rift_bend. The wreck is 2.2 m wide, so its centre stops 1.1 m short
    // of either. The floor goes on beyond it (crash_ground.gd draws the same edges).
    static constexpr double kFarFloorM=50.4,kFarFloorRightM=68.0,kFarFloorAftM=-12.0,kFarFloorForeM=26.0;
    static constexpr double kRollingResistance=0.1;
    static constexpr double kDriveEfficiency=0.5;
    static constexpr double kCrestMaxMps=0.15,kFloorMaxMps=0.75;
    static constexpr double kHoldTurnMaxDegS=12.0;
    static constexpr std::int64_t kGroundHoldTicks=500000;
    bool ground_free_=false;                     // held drive; session-only
    int ground_steer_=0;
    [[nodiscard]] static double ramp_grade() {return -kFloorZ/(kRampFootM-kFootingRightM-kRampBlendM);}
    [[nodiscard]] static bool on_ramp(double x,double y) {return y>kFootingRightM && y<kRampFootM && std::abs(x)<=kRampHalfWidthM;}
    [[nodiscard]] static double ramp_slope(double x,double y) {
        if (!on_ramp(x,y)) return 0;
        const double down=y-kFootingRightM,up=kRampFootM-y;
        return -ramp_grade()*std::min({1.0,down/kRampBlendM,up/kRampBlendM});
    }
    // Height of the wreck's centre with its weight on the ground at (x, y); nothing where it has no footing.
    [[nodiscard]] static std::optional<double> ground_level(double x,double y) {
        if (y<=kFootingRightM) return y>=kFootingLeftM ? std::optional<double>(0.0) : std::nullopt;
        if (on_ramp(x,y)) {
            const double g=ramp_grade(),d=y-kFootingRightM,up=kRampFootM-y;
            if (d<kRampBlendM) return -g*d*d/(2*kRampBlendM);
            if (up<kRampBlendM) return kFloorZ+g*up*up/(2*kRampBlendM);
            return -g*(d-kRampBlendM/2);
        }
        if (beyond_rift(x,y) && y<=kFarFloorRightM && x>=kFarFloorAftM && x<=kFarFloorForeM) return kFloorZ;
        if (x<kBasinAftM || x>kBasinForeM || y>kBasinRightM+rift_bend(x) || y<kTalusFootM) return std::nullopt;
        if (y<kRampFootM && std::abs(x)<kRampBankM) return std::nullopt;
        return kFloorZ;
    }
    [[nodiscard]] std::string footing_message() const {
        if (!off_spine()) return std::abs(position().x)<=kRampHalfWidthM && ground_heading().y*ground_trial_direction_>0 ?
            "At the edge of the rock spine: no footing that way." :
            "At the edge of the rock spine: no footing that way. The ramp down is on the right side, at the crash point.";
        const auto p=position();
        if (on_ramp(p.x,p.y)) return "At the edge of the ramp. Steer back to its middle.";
        if (p.y<kRampFootM+0.1) return "Loose talus ahead: too steep to climb. The ramp starts farther out, level with the crash point.";
        if (off_spine() && p.x>kBasinAftM+0.1 && p.x<kBasinForeM-0.1 && (std::abs(p.y-rift_bend(p.x)-kBasinRightM)<0.1 || std::abs(p.y-rift_bend(p.x)-kFarFloorM)<0.1))
            return "The rift: too wide to drive over. A thruster hop could clear it.";
        return "The ground breaks up here: no safe way on. Turn back toward the basin.";
    }
    // Acceleration the drive can give along the hull in this direction. The short crest
    // pulses keep their original level-ground figure; slopes add weight and rolling drag.
    [[nodiscard]] double ground_accel(int direction) const {
        const auto p=position();
        const double full=drive_force()/runtime_.snapshot().mass_kg;
        if (p.y<=kFootingRightM) return full;
        const double grade=ramp_slope(p.x,p.y)*ground_heading().y*direction;
        const double level=std::sqrt(1+grade*grade);
        return std::max(0.0,full-crash_site_gravity_mps2*(grade+kRollingResistance)/level);
    }
    // The canonical hull is only swept along the drive line, where its contacts were authored.
    void use_drive_envelope() {
        const bool turning=ground_turn_ || (ground_free_ && ground_steer_!=0);
        runtime_.set_opening_fragment_envelope(turning || !squared_up() || std::abs(position().y)>kDriveLineToleranceM);
    }
    // Moves along the hull for one step with the wreck kept on the ground.
    bool roll(double speed,double dt) {
        const auto h=ground_heading(),p=position();
        const auto z=ground_level(p.x+speed*h.x*dt,p.y+speed*h.y*dt);
        if (!z || footing_edge(speed*dt)) {
            const auto why=footing_message();
            stop_ground_trial();
            last_ground_result_=why;
            return false;
        }
        if (!runtime_.set_opening_ground_velocity(speed,(*z-p.z)/dt)) {stop_ground_trial(); return false;}
        return true;
    }
    void advance_ground_drive() {
        const double dt=double(kFixedStepTicks)/SimulationClock::TicksPerSecond;
        if (runtime_.snapshot().stored_energy_j<=ground_trial_j) {
            stop_ground_trial();
            last_ground_result_="Stopped: the battery is at its last 400 J. Recharge first.";
            return;
        }
        double used=0;
        if (ground_steer_!=0) {
            const double accel=turn_accel_deg_s2();
            ground_turn_rate_=std::clamp(ground_turn_rate_+ground_steer_*accel*dt,-kHoldTurnMaxDegS,kHoldTurnMaxDegS);
            if (ground_turn_rate_*ground_steer_<0) ground_turn_rate_=ground_steer_*accel*dt;
            const double delta=ground_turn_rate_*dt;
            const double speed=ground_speed();
            if (const auto hit=turn_obstacle(delta); !hit.empty()) {
                stop_ground_trial();
                last_ground_result_="Turn stopped: the hull would swing into "+hit+".";
                return;
            }
            if (!runtime_.turn_opening_ground(delta) || !runtime_.set_opening_ground_velocity(speed)) {stop_ground_trial(); return;}
            used+=drive_force()*kTurnLeverM*std::abs(delta)*std::numbers::pi/180.0/kDriveEfficiency;
        } else ground_turn_rate_=0;
        if (ground_trial_direction_!=0) {
            const double cap=position().y<=kFootingRightM ? kCrestMaxMps : floor_max_mps();
            const double along=std::max(0.0,ground_speed()*ground_trial_direction_);
            const double speed=ground_trial_direction_*std::min(cap,along+ground_accel(ground_trial_direction_)*dt);
            if (!roll(speed,dt)) return;
            used+=drive_force()*std::abs(speed)*dt/kDriveEfficiency;
        } else if (!runtime_.set_opening_ground_velocity(0)) {stop_ground_trial(); return;}
        runtime_.consume_stored_energy_j(used);
    }
    [[nodiscard]] double turn_accel_deg_s2() const {
        const double inertia=runtime_.snapshot().mass_kg*kFragmentWidthM*kFragmentWidthM/6.0;
        return drive_force()*kTurnLeverM/inertia*180.0/std::numbers::pi;
    }
    bool begin_ground_pulse(int direction,int seconds) {
        // Prepay the entire pulse; interruption never refunds it.
        if (!runtime_.set_opening_ground_velocity(0)) return false;
        runtime_.consume_stored_energy_j(ground_trial_j);
        ground_trial_direction_=direction;
        ground_trial_ticks_=seconds*SimulationClock::TicksPerSecond;
        ground_turn_=false;
        last_ground_result_.clear();
        return true;
    }
    bool begin_ground_turn(int direction,double degrees) {
        if (!ground_trial_blocker().empty()) return false;
        runtime_.set_opening_fragment_envelope(true);
        const auto hit=turn_obstacle(direction*0.1);
        runtime_.set_opening_fragment_envelope(false);
        if (!hit.empty()) {
            last_ground_result_="Cannot turn that way: the hull would swing into "+hit+".";
            return false;
        }
        if (!begin_ground_pulse(direction,6)) return false;
        ground_turn_=true;
        ground_turn_target_=degrees;
        ground_turn_rate_=0;
        return true;
    }
    [[nodiscard]] Vector3d ground_heading() const {return rotate_local_contact_offset({1,0,0},attitude());}
    [[nodiscard]] double ground_speed() const {
        // Rounding on a turned heading can read a hair over the drive's limit.
        return std::clamp(contact_dot(velocity(),ground_heading()),-floor_max_mps(),floor_max_mps());
    }
    // Signed distance along the heading to a point on the drive line.
    [[nodiscard]] double ground_offset_to(double target_x) const {
        const auto h=ground_heading();
        return (target_x-position().x)*h.x-position().y*h.y;
    }
    // Would this step carry the centre onto ground that cannot hold it?
    [[nodiscard]] bool footing_edge(double step_m) const {
        const auto p=position(),h=ground_heading();
        return !ground_level(p.x+step_m*h.x,p.y+step_m*h.y) && ground_level(p.x,p.y);
    }
    // The body the hull would swing into with this change of heading, if any. Touching
    // but moving away is allowed, so a turn can always free a resting contact.
    [[nodiscard]] std::string turn_obstacle(double delta) const {
        const auto& s=runtime_.snapshot();
        auto next=s.attitude_degrees;
        next.yaw+=delta;
        for (const auto& body:runtime_.static_bodies())
            for (const auto& sample:s.compound_collision_envelope.samples) {
                const auto gap=[&](const EulerAttitudeDegrees& a) {
                    const auto d=contact_subtract(contact_add(s.position_m,rotate_local_contact_offset(sample.local_center_m,a)),body.center_m);
                    return std::sqrt(contact_dot(d,d))-body.radius_m-sample.radius_m;
                };
                const double after=gap(next);
                if (after<=0 && after<gap(s.attitude_degrees)) return body.body_id;
            }
        return {};
    }
    void advance_ground_turn() {
        const double dt=double(kFixedStepTicks)/SimulationClock::TicksPerSecond;
        ground_turn_rate_=std::min(kTurnMaxRateDegS,ground_turn_rate_+turn_accel_deg_s2()*dt);
        const double step=std::min(*ground_turn_target_,ground_turn_rate_*dt);
        const double delta=ground_trial_direction_*step;
        if (const auto hit=turn_obstacle(delta); !hit.empty()) {
            stop_ground_trial();
            last_ground_result_="Turn stopped: the hull would swing into "+hit+".";
            return;
        }
        if (!runtime_.turn_opening_ground(delta)) {stop_ground_trial(); return;}
        *ground_turn_target_-=step;
        if (*ground_turn_target_<=0) stop_ground_trial();
    }
    void finish_run(const std::string& why) {
        if (!run_) return;
        auto r=*run_;
        run_.reset();
        bool restored=true;
        if (r.charging) for (int i=0;i<4;++i) restored=allocate_power(i,r.load[i]) && restored;
        const double hours=double(runtime_.tick()-r.start_tick)/SimulationClock::TicksPerSecond/3600.0;
        char b[360]; std::snprintf(b,sizeof(b),"%s %d batch%s baked, %d drill pass%s, %d recharge%s; +%.3f kg of gas in %.1f simulated h. Tank: %.3f kg.%s",
            why.c_str(),r.batches,r.batches==1?"":"es",r.passes,r.passes==1?"":"es",r.charges,r.charges==1?"":"s",
            inventory_kg(propellant_lot)-r.start_kg,hours,inventory_kg(propellant_lot),restored?"":" Restore power in Power.");
        last_run_result_=b;
    }
    void advance_propellant_run() {
        if (!run_ || bulk_degas_ || outcrop_cut_) return;
        auto& r=*run_;
        if (inventory_kg(propellant_lot)+1e-9>=r.target_kg) return finish_run("Propellant run complete.");
        const auto& s=runtime_.snapshot();
        if (r.charging) {
            if (run_load_w(current_loads())>0) return finish_run("Propellant run stopped: power was changed by hand.");
            if (s.stored_energy_j<run_charge_target_j()) return;
            for (int i=0;i<4;++i) if (!allocate_power(i,r.load[i])) return finish_run("Propellant run stopped: the runtime refused to restore power.");
            r.charging=false;
            return;  // let one step pass with loads restored, like the player
        }
        const bool have_rock=inventory_kg(bulk_key(r.outcrop))+1e-12>=bulk_degas_batch_kg_v1(r.outcrop);
        const double load=run_load_w(current_loads());
        const double need=have_rock?run_bake_reserve_j(r.outcrop,load):run_drill_reserve_j(load);
        const auto why=have_rock?bulk_degas_blocker(r.outcrop):(r.drill_arm<0?std::string("Out of drilled rock in probe storage"):drill_blocker(r.drill_arm,r.outcrop));
        if (why.empty() && s.stored_energy_j>=need) {
            if (have_rock ? start_bulk_degas(r.outcrop) : start_drill_pass(r.drill_arm,r.outcrop)) {
                (have_rock?r.batches:r.passes)+=1;
                return;
            }
            return finish_run("Propellant run stopped: the start was refused.");
        }
        const bool energy=why.empty() || why.starts_with("Charge to ") || why.ends_with("J of stored energy required");
        if (!energy) return finish_run("Propellant run stopped: "+why+".");
        if (need>s.energy_capacity_j) return finish_run("Propellant run stopped: a batch needs more than a full battery.");
        // Hibernate: isolate every powered circuit until the reserve covers the next step.
        r.load=current_loads();
        for (int i=0;i<4;++i) if (!allocate_power(i,0.0)) return finish_run("Propellant run stopped: load isolation was refused.");
        r.charging=true;
        r.charges+=1;
    }
    void advance_strip(double seconds) {
        if (!strip_) return;
        auto& job=*strip_;
        const auto sec=*strip_section_v1(job.section);
        const auto& s=runtime_.snapshot();
        const auto stop=[&](const char* why){ strip_.reset(); last_strip_result_=std::string("Cut stopped: ")+why+"; the section is still attached and energy already used is lost."; };
        if (!s.computation_operational || s.power_allocated_computation_w<25 || !s.sensors_operational || s.power_allocated_sensors_w<50)
            return stop("CPU or sensor power dropped");
        const auto& port=rig_.arm(ManipulatorArmId::Port);
        if (!port.is_deployed || port.is_stowing || !port.tool_attached) return stop("the port arm stowed or lost its tool");
        const double remaining=sec.energy_j-job.input_j;
        const double work=std::min(strip_power_w*seconds,remaining);
        if (s.stored_energy_j<work) return stop("the battery ran out");
        runtime_.consume_stored_energy_j(work);
        job.input_j=work==remaining?sec.energy_j:job.input_j+work;
        if (job.input_j<sec.energy_j) return;
        auto staged=runtime_;
        if (!staged.strip_opening_mass_kg(sec.mass_kg)) return stop("the wreck refused the mass change");
        runtime_=std::move(staged);
        strips_.push_back({job.section,job.start_tick,runtime_.tick()});
        settle_sections();
        char b[200]; std::snprintf(b,sizeof(b),"Cut free: %s (%.0f kg). It slid down to the basin floor. The wreck now has %.0f kg to lift.",
            sec.name,sec.mass_kg,runtime_.snapshot().mass_kg);
        last_strip_result_=b;
        strip_.reset();
    }
    void advance_bulk_degas(double seconds) {
        if (!bulk_degas_) return;
        auto& job=*bulk_degas_;
        const auto& s=runtime_.snapshot();
        const auto stop=[&](const char* why){ bulk_degas_.reset(); last_bulk_degas_result_=std::string("Bake stopped: ")+why+"; the rock was not degassed and energy already used is lost."; };
        if (!s.computation_operational || s.power_allocated_computation_w<25 || !s.sensors_operational || s.power_allocated_sensors_w<50)
            return stop("CPU or sensor power dropped");
        if (inventory_kg(bulk_key(job.outcrop))+1e-12<bulk_degas_batch_kg_v1(job.outcrop)) return stop("the rock left probe storage");
        const double remaining=job.target_j-job.input_j;
        const double work=std::min(bulk_degas_power_w*seconds,remaining);
        if (s.stored_energy_j<work) return stop("the battery ran out");
        runtime_.consume_stored_energy_j(work);
        job.input_j=work==remaining?job.target_j:job.input_j+work;
        if (job.input_j<job.target_j) return;
        const double gas=bulk_degas_gas_kg_v1(job.outcrop,bulk_degas_batch_kg_v1(job.outcrop));
        const bool assay=!outcrop_measured_gas_fraction(job.outcrop);
        auto staged=runtime_;
        staged.consume_stored_material_kg(bulk_key(job.outcrop),bulk_degas_batch_kg_v1(job.outcrop));
        staged.add_stored_material_kg(gas,propellant_lot);
        staged.add_stored_material_kg(bulk_degas_batch_kg_v1(job.outcrop)-gas,degassed_rock_lot(job.outcrop));
        runtime_=std::move(staged);
        bulk_batches_.push_back({job.outcrop,bulk_degas_batch_kg_v1(job.outcrop),gas,job.target_j,job.start_tick,runtime_.tick()});
        char b[160]; std::snprintf(b,sizeof(b),"Baked %.4g kg of rock: %.1f g of gas went to the propellant tank (now %.1f g).",
            bulk_degas_batch_kg_v1(job.outcrop),1000*gas,1000*inventory_kg(propellant_lot));
        last_bulk_degas_result_=b;
        if (assay) {
            const double f=outgas_measured_fraction_v1(job.outcrop);
            char m[200]; std::snprintf(m,sizeof(m),"Assay bake: this outcrop's rock holds %.1f%% gas (%s). ",100*f,
                f>=propellant_min_fraction?"worth baking":"too dry to bake again");
            last_bulk_degas_result_=m+last_bulk_degas_result_;
        }
        bulk_degas_.reset();
    }
    // Before each fixed step: the velocity that lands the probe exactly on the
    // planned arc (position integration is explicit Euler, so a secant is exact).
    void steer_hop() {
        auto& h=*hop_;
        const double dt=double(kFixedStepTicks)/SimulationClock::TicksPerSecond;
        const Vector3d at=position();
        Vector3d v{};
        if (!h.falling) {
            const double t1=std::min(h.t+dt,h.profile.total_s);
            const auto pt=hop_point_v1(h.profile,t1);
            v={(h.start.x+h.direction*pt.s*h.aim.x-at.x)/dt,(h.start.y+h.direction*pt.s*h.aim.y-at.y)/dt,(h.start.z+pt.z-at.z)/dt};
        } else {
            const double vz=h.fall_vz-h.profile.gravity_mps2*dt;
            v={0.0,0.0,at.z+vz*dt<=h.start.z?(h.start.z-at.z)/dt:vz};
        }
        // Guidance lost power mid-arc (e.g. overheating): the hop aborts and falls.
        if (!runtime_.set_opening_hop_velocity(v) && !h.falling) {
            h.falling=true; h.abort_body="a guidance fault"; h.fall_vz=std::min(0.0,velocity().z);
            runtime_.set_opening_hop_velocity({0,0,0});
        }
    }
    // After each fixed step: contact cuts the hop short (it falls straight
    // down); otherwise it ends on the planned landing point at rest.
    void follow_hop(bool contacted) {
        auto& h=*hop_;
        const double dt=double(kFixedStepTicks)/SimulationClock::TicksPerSecond;
        h.t+=dt;
        const auto finish=[&](bool aborted,double landing_speed,const std::string& text){
            runtime_.set_opening_hop_velocity({0,0,0});
            hops_.push_back({h.start_tick,runtime_.tick(),h.direction,h.start.x,h.profile.distance_m,h.profile.gas_kg,aborted,landing_speed,
                h.heading_deg!=0||h.start.z<-kDriveLineToleranceM?h.start.y:0.0,h.heading_deg});
            runtime_.set_opening_fragment_envelope(false);
            last_hop_result_=text;
            hop_.reset();
        };
        if (contacted) {
            if (h.falling) {
                char b[200]; std::snprintf(b,sizeof(b),"Hop aborted: struck %s, then came to rest on %s %.2f m above the floor.",
                    h.abort_body.c_str(),runtime_.snapshot().last_contact_body_id.c_str(),position().z-h.start.z);
                return finish(true,std::abs(velocity().z),b);
            }
            h.falling=true;
            h.abort_body=runtime_.snapshot().last_contact_body_id;
            h.fall_vz=std::min(0.0,velocity().z);
            return;
        }
        if (h.falling) {
            if (position().z<=h.start.z+1e-12) {
                const double speed=std::abs(velocity().z);
                char b[200]; std::snprintf(b,sizeof(b),"Hop aborted: struck %s and fell to the floor at %.2f m/s, %.2f m from the start. The gas was spent.",
                    h.abort_body.c_str(),speed,std::hypot(position().x-h.start.x,position().y-h.start.y));
                return finish(true,speed,b);
            }
            h.fall_vz=velocity().z;
            return;
        }
        if (h.t+1e-9>=h.profile.total_s) {
            char b[200]; std::snprintf(b,sizeof(b),"Hop complete: %.2f m %s in %.1f s, peak %.2f m, %.2f kg of gas used (tank now %.3f kg).",
                h.profile.distance_m,h.direction>0?"forward":"back",h.profile.total_s,h.profile.peak_m,h.profile.gas_kg,inventory_kg(propellant_lot));
            return finish(false,0.0,b);
        }
    }
    void advance_tray_job(double seconds) {
        if (!tray_job_) return;
        const auto& s=runtime_.snapshot();
        auto& job=*tray_job_;
        if (!can_seat_campaign_crusher(campaign_crusher_lot_) || !s.computation_operational || s.power_allocated_computation_w<25.0) {
            release_campaign_crusher(); return;
        }
        if (job.stage==coat_job_stage) {
            if (!s.sensors_operational || s.power_allocated_sensors_w<50 || campaign_crusher_step_!=0) {release_campaign_crusher();return;}
            const double remaining=coat_work_j-job.input_j;
            const double work=std::min(tray_work_power_w*seconds,remaining);
            if (s.stored_energy_j<work) {release_campaign_crusher();return;}
            runtime_.consume_stored_energy_j(work);
            job.input_j=work==remaining?coat_work_j:job.input_j+work;
            if (job.input_j<coat_work_j) return;
            auto& r=specimen_receipts_.at(campaign_crusher_lot_);
            runtime_.consume_stored_material_kg(campaign_cast_lot(r.lot_id),coat_feed_kg);
            r.filter_coat=TrayStage{job.start_tick,runtime_.tick(),coat_work_j,coat_selectivity};
            release_campaign_crusher();return;
        }
        if (job.stage>=31 && job.stage<=33) {
            const int i=job.stage-31;
            if (!s.sensors_operational || s.power_allocated_sensors_w<50 || campaign_crusher_step_!=0) {release_campaign_crusher();return;}
            const double target=i==0?thruster_form_j:i==1?thrust_test_j:thruster_install_j,remaining=target-job.input_j;
            const double work=std::min(tray_work_power_w*seconds,remaining);
            if (s.stored_energy_j<work) {release_campaign_crusher();return;}
            runtime_.consume_stored_energy_j(work);
            job.input_j=work==remaining?target:job.input_j+work;
            if (job.input_j<target) return;
            auto& r=specimen_receipts_.at(campaign_crusher_lot_);
            auto staged=runtime_;
            if (i==0) {
                const double part=r.refinement_evidence->balance.retained_kg();
                staged.consume_stored_material_kg(campaign_link_lot(r.lot_id),part);
                staged.add_stored_material_kg(thruster_part_kg(),campaign_thruster_lot(r.lot_id));
                staged.add_stored_material_kg(part-thruster_part_kg(),campaign_thruster_scrap_lot(r.lot_id));
                runtime_=std::move(staged);
                r.thruster_form=TrayStage{job.start_tick,runtime_.tick(),target,thruster_part_kg()};
            } else if (i==1) {
                if (inventory_kg(propellant_lot)+1e-12<thrust_test_gas_kg) {release_campaign_crusher();return;}
                staged.consume_stored_material_kg(propellant_lot,thrust_test_gas_kg);
                runtime_=std::move(staged);
                r.thrust_test=TrayStage{job.start_tick,runtime_.tick(),target,
                    thrust_test_impulse_ns_v1(r.source_body_id)/thrust_test_duration_s_v1(r.source_body_id)};
            } else {
                staged.consume_stored_material_kg(campaign_thruster_lot(r.lot_id),thruster_part_kg());
                runtime_=std::move(staged);
                r.thruster_install=TrayStage{job.start_tick,runtime_.tick(),target,0};
            }
            release_campaign_crusher();return;
        }
        if (job.stage==30) {
            if (!s.sensors_operational || s.power_allocated_sensors_w<50 || campaign_crusher_step_!=0) {release_campaign_crusher();return;}
            auto& r=specimen_receipts_.at(campaign_crusher_lot_);
            const bool crushed=crushed_specimen(r);
            const double target=leftover_energy_j_v1(r.source_body_id,r.collected_mass_kg,crushed),remaining=target-job.input_j;
            const double work=std::min(capture_power_w*seconds,remaining);
            if (s.stored_energy_j<work) {release_campaign_crusher();return;}
            runtime_.consume_stored_energy_j(work);
            job.input_j=work==remaining?target:job.input_j+work;
            if (job.input_j<target) return;
            const double gas=leftover_gas_kg_v1(r.source_body_id,r.collected_mass_kg,crushed);
            auto staged=runtime_;
            staged.consume_stored_material_kg(crushed?campaign_fragment_lot(r.lot_id):r.lot_id,gas);
            staged.add_stored_material_kg(gas,propellant_lot);
            runtime_=std::move(staged);
            r.gas_capture=TrayStage{job.start_tick,runtime_.tick(),target,gas};
            release_campaign_crusher();return;
        }
        if (job.stage>=19) {
            const int i=job.stage-19;
            if ((i!=1 && (!s.sensors_operational || s.power_allocated_sensors_w<50)) || campaign_crusher_step_!=0) {release_campaign_crusher();return;}
            const double target=filter_work_j[i],remaining=target-job.input_j;
            const double work=std::min(tray_work_power_w*seconds,remaining);
            if (s.stored_energy_j<work) {release_campaign_crusher();return;}
            runtime_.consume_stored_energy_j(work);
            job.input_j=work==remaining?target:job.input_j+work;
            if (job.input_j<target) return;
            auto& r=specimen_receipts_.at(campaign_crusher_lot_);
            if (i==1 || i==2) {
                auto staged=runtime_;
                if (i==1) {
                    staged.consume_stored_material_kg(campaign_cast_lot(r.lot_id),filter_feed_kg);
                    staged.add_stored_material_kg(filter_feed_kg,campaign_filter_lot(r.lot_id));
                } else staged.consume_stored_material_kg(campaign_filter_lot(r.lot_id),filter_feed_kg);
                runtime_=std::move(staged);
            }
            r.filter_stages.push_back({job.start_tick,runtime_.tick(),target,i==0?filter_selectivity_v1(r.source_body_id):0.0});
            release_campaign_crusher();return;
        }
        if (job.stage>=15) {
            const int i=job.stage-15;
            if ((i!=1 && (!s.sensors_operational || s.power_allocated_sensors_w<50)) || campaign_crusher_step_!=0) {release_campaign_crusher();return;}
            const double target=lens_work_j[i],remaining=target-job.input_j;
            const double work=std::min(tray_work_power_w*seconds,remaining);
            if (s.stored_energy_j<work) {release_campaign_crusher();return;}
            runtime_.consume_stored_energy_j(work);
            job.input_j=work==remaining?target:job.input_j+work;
            if (job.input_j<target) return;
            auto& r=specimen_receipts_.at(campaign_crusher_lot_);
            r.lens_stages.reserve(4);
            if (i==1 || i==3) {
                auto staged=runtime_;
                if (i==1) {
                    staged.consume_stored_material_kg(campaign_cast_lot(r.lot_id),lens_feed_kg);
                    staged.add_stored_material_kg(lens_part_kg,campaign_lens_lot(r.lot_id));
                    staged.add_stored_material_kg(lens_scrap_kg,campaign_lens_scrap_lot(r.lot_id));
                } else staged.consume_stored_material_kg(campaign_lens_lot(r.lot_id),lens_part_kg);
                runtime_=std::move(staged);
            }
            r.lens_stages.push_back({job.start_tick,runtime_.tick(),target,
                i==0?lens_transmission_v1(r.source_body_id):i==2?lens_resolution_px_v1(r.source_body_id):0.0});
            release_campaign_crusher();return;
        }
        if (job.stage>=13) {
            const bool install=job.stage==14;
            if (!s.sensors_operational || s.power_allocated_sensors_w<50 || campaign_crusher_step_!=0) {release_campaign_crusher();return;}
            const double target=install?drive_install_j:drive_test_j,remaining=target-job.input_j;
            const double work=std::min(tray_work_power_w*seconds,remaining);
            if(s.stored_energy_j<work) {release_campaign_crusher();return;}
            runtime_.consume_stored_energy_j(work);
            job.input_j=work==remaining?target:job.input_j+work;
            if(job.input_j<target) return;
            auto& r=specimen_receipts_.at(campaign_crusher_lot_);
            if(install) {
                auto staged=runtime_;
                if(!staged.install_awakening_drive(r.drive_test->measurement)) {release_campaign_crusher();return;}
                staged.consume_stored_material_kg(campaign_link_lot(r.lot_id),r.refinement_evidence->balance.retained_kg());
                runtime_=std::move(staged);
                r.drive_install=TrayStage{job.start_tick,runtime_.tick(),target,0};
            } else r.drive_test=TrayStage{job.start_tick,runtime_.tick(),target,drive_force_proxy_n(r.source_body_id)};
            release_campaign_crusher();return;
        }
        if (job.stage>=9) {
            const int i=job.stage-9;
            if (!s.sensors_operational || s.power_allocated_sensors_w<50 || campaign_crusher_step_!=0) {release_campaign_crusher();return;}
            const double target=collector_work_j[i],remaining=target-job.input_j;
            const double work=std::min(tray_work_power_w*seconds,remaining);
            if (s.stored_energy_j<work) {release_campaign_crusher();return;}
            runtime_.consume_stored_energy_j(work);
            job.input_j=work==remaining?target:job.input_j+work;
            if (job.input_j<target) return;
            auto& r=specimen_receipts_.at(campaign_crusher_lot_);
            r.solar_stages.reserve(4);
            const double mass=r.refinement_evidence->balance.retained_kg();
            if (i==1 || i==3) {
                auto staged=runtime_;
                if(i==1) {
                    staged.consume_stored_material_kg(campaign_link_lot(r.lot_id),mass);
                    staged.add_stored_material_kg(mass,campaign_solar_lot(r.lot_id));
                } else {
                    if(!staged.install_awakening_collector(collector_peak_w(r.solar_stages[2].measurement))) {release_campaign_crusher();return;}
                    staged.consume_stored_material_kg(campaign_solar_lot(r.lot_id),mass);
                }
                runtime_=std::move(staged);
            }
            r.solar_stages.push_back({job.start_tick,runtime_.tick(),target,i==0?collector_voltage_v(r.source_body_id):i==2?collector_qc_v(r.source_body_id):0.0});
            release_campaign_crusher();return;
        }
        if (job.stage>=7) {
            const bool install=job.stage==7;
            if (!s.sensors_operational || s.power_allocated_sensors_w<50.0 || campaign_crusher_step_!=0) {
                release_campaign_crusher(); return;
            }
            const double target=install?metrology_install_j:metrology_measure_j;
            const double remaining=target-job.input_j;
            const double work=std::min(tray_work_power_w*seconds,remaining);
            if (s.stored_energy_j<work) {release_campaign_crusher();return;}
            runtime_.consume_stored_energy_j(work);
            job.input_j=work==remaining?target:job.input_j+work;
            if (job.input_j<target) return;
            auto& r=specimen_receipts_.at(campaign_crusher_lot_);
            if (install) {
                runtime_.consume_stored_material_kg(campaign_link_lot(r.lot_id),r.refinement_evidence->balance.retained_kg());
                r.metrology_install=TrayStage{job.start_tick,runtime_.tick(),target,0};
            } else {
                r.metrology_measure=TrayStage{job.start_tick,runtime_.tick(),target,metrology_volume_cm3(*r.source_radius_m)};
            }
            release_campaign_crusher();
            return;
        }
        const bool electrical=job.stage>=4;
        const auto index=electrical?job.stage-4:job.stage;
        const double target=electrical?link_work_j[index]:tray_work_j[index];
        const double remaining=target-job.input_j;
        const double work=std::min(tray_work_power_w*seconds,remaining);
        if (s.stored_energy_j<work) {release_campaign_crusher();return;}
        runtime_.consume_stored_energy_j(work);
        job.input_j=work==remaining?target:job.input_j+work;
        if (job.input_j<target) return;
        auto& r=specimen_receipts_.at(campaign_crusher_lot_);
        const auto stage=job.stage;
        const double mass=r.refinement_evidence->balance.retained_kg();
        if (electrical) {
            const double measurement=index==0?refined_contact_ohm(r.source_body_id):index==2?link_qc_ohm(r.source_body_id):0.0;
            r.link_stages.reserve(3);
            if (index==1) {
                auto staged=runtime_;
                staged.consume_stored_material_kg(campaign_refined_lot(r.lot_id),mass);
                staged.add_stored_material_kg(mass,campaign_link_lot(r.lot_id));
                runtime_=std::move(staged);
            }
            r.link_stages.push_back({job.start_tick,runtime_.tick(),job.input_j,measurement});
            release_campaign_crusher();
            return;
        }
        const double measurement=stage==0?tray_deflection_mm(r.source_body_id):stage==2?tray_length_mm(r.source_body_id):stage==3?storage_capacity_kg():0.0;
        r.tray_stages.reserve(4);
        if (stage==1 || stage==3) {
            auto staged=runtime_;
            if (stage==1) {
                staged.consume_stored_material_kg(campaign_refined_lot(r.lot_id),mass);
                staged.add_stored_material_kg(mass,campaign_tray_lot(r.lot_id));
            } else {
                staged.consume_stored_material_kg(campaign_tray_lot(r.lot_id),mass);
                staged.extend_storage_capacity_kg(tray_capacity_kg);
            }
            runtime_=std::move(staged);
        }
        r.tray_stages.push_back({job.start_tick,runtime_.tick(),job.input_j,measurement});
        release_campaign_crusher();
    }
    bool casting_{};
    bool refining_{};
    double separation_input_j_{};
    void advance_phase_cycle(double seconds) {
        if (!phase_cycle_) return;
        auto& cycle = *phase_cycle_;
        const auto& s = runtime_.snapshot();
        if (!can_seat_campaign_crusher(campaign_crusher_lot_) || campaign_crusher_step_ != 0 ||
            !s.computation_operational || s.power_allocated_computation_w < 25.0 ||
            !s.thermal_operational || s.power_allocated_thermal_w < thermal_minimum_power_w) cycle.abort();
        // Molten hold is a separate powered separation operation, never a
        // purity award for heating alone. Ideal insulated hold in this model.
        if (refining_ && cycle.cooling && !cycle.aborted && separation_fraction() < 1.0) {
            const auto balance = campaign_refinement_plan(specimen_receipts_.at(campaign_crusher_lot_).source_body_id,cycle.plan.mass_kg);
            const auto remaining = balance.separation_j()-separation_input_j_;
            const auto work = std::min(phase_process_power_w*seconds,remaining);
            if (s.stored_energy_j < work) cycle.abort();
            else {
                runtime_.consume_stored_energy_j(work);
                separation_input_j_ = work == remaining ? balance.separation_j() : separation_input_j_+work;
                return;
            }
        }
        if (cycle.cooling) cycle.cool(seconds);
        else {
            const auto joules = cycle.heat_request(seconds);
            if (s.stored_energy_j < joules) cycle.abort();
            else { runtime_.consume_stored_energy_j(joules); cycle.accept_heat(joules); }
        }
        if (!cycle.finished()) return;
        if (!cycle.aborted) {
            auto& receipt = specimen_receipts_.at(campaign_crusher_lot_);
            const PhaseEvidence evidence{cycle.start_tick,runtime_.tick(),cycle.plan.melts(),cycle.plan.peak_k(),cycle.input_j};
            if (refining_) {
                const auto balance = campaign_refinement_plan(receipt.source_body_id,receipt.collected_mass_kg);
                if (balance.valid() && separation_fraction() == 1.0 &&
                    inventory_kg(receipt.lot_id) == receipt.collected_mass_kg &&
                    !specimen_identity_used("",campaign_refined_lot(receipt.lot_id)) &&
                    !specimen_identity_used("",campaign_residue_lot(receipt.lot_id))) {
                    auto staged = runtime_;
                    staged.consume_stored_material_kg(receipt.lot_id,receipt.collected_mass_kg);
                    staged.add_stored_material_kg(balance.retained_kg(),campaign_refined_lot(receipt.lot_id));
                    staged.add_stored_material_kg(balance.reject_kg(),campaign_residue_lot(receipt.lot_id));
                    runtime_ = std::move(staged);
                    receipt.refinement_evidence = RefinementEvidence{evidence,separation_input_j_,balance};
                }
            } else if (casting_) {
                // Commit both inventory changes together only after full cooldown.
                if (inventory_kg(receipt.lot_id) == receipt.collected_mass_kg &&
                    !specimen_identity_used("",campaign_cast_lot(receipt.lot_id))) {
                    auto staged = runtime_;
                    staged.consume_stored_material_kg(receipt.lot_id,receipt.collected_mass_kg);
                    staged.add_stored_material_kg(receipt.collected_mass_kg,campaign_cast_lot(receipt.lot_id));
                    runtime_ = std::move(staged);
                    receipt.cast_evidence = evidence;
                }
            } else receipt.phase_evidence = evidence;
        }
        phase_cycle_.reset();
        casting_ = false;
        refining_ = false;
        separation_input_j_ = 0;
        release_campaign_crusher();
    }
    int campaign_crusher_step_{};
    [[nodiscard]] static PrimitiveSampleProfile campaign_profile(const SpecimenProvenance& r) {
        const bool mechanical = r.mechanical_model_version == 1;
        return {r.lot_id,mechanical ? campaign_fragment_lot(r.lot_id) : "",
            "Native spherical geometry proxy: diameter " + std::to_string(2.0 * r.source_radius_m.value()) + " m",
            mechanical ? campaign_fracture_threshold_v1(r.source_body_id) : 0.0,mechanical,
            mechanical ? std::optional<double>(campaign_resistance_v1(r.source_body_id)) : std::nullopt,
            mechanical ? std::optional<int>(campaign_heat_capacity_v1(r.source_body_id)) : std::nullopt};
    }
    [[nodiscard]] PrimitiveTestEquipment campaign_equipment(const std::string& lot) const {
        const bool seated = campaign_crusher_lot_ == lot && can_seat_campaign_crusher(lot);
        return {campaign_optical_lot_ == lot && campaign_optics_can_stage(lot),seated,seated ? campaign_crusher_load_n() : 0.0,seated && campaign_crusher_step_ == 0,seated && campaign_crusher_step_ == 0};
    }
    std::map<std::string,SpecimenProvenance> specimen_receipts_;
    std::vector<ExperimentalCell> experimental_cells_;
    std::optional<SpecimenProvenance> pending_specimen_receipt_;
    [[nodiscard]] bool specimen_identity_used(const std::string& id,const std::string& lot,bool ignore_self=false) const {
        if (specimen_receipts_.contains(lot) || inventory_kg(lot) > 0) return true;
        for (const auto& [key,r] : specimen_receipts_) if (r.source_body_id == id) return true;
        for (const auto& [key,d] : deposits_) if (d.deposit.material_id == lot) return true;
        for (const auto& b : runtime_.static_bodies())
            if (b.sample_mass_kg > 0 && b.material_id == lot && (!ignore_self || b.body_id != id)) return true;
        return false;
    }
    PrimitiveMaterialLab research_lab_;
    bool research_bench_{false};
    bool specimen_research_preview_{false};
    bool preview_sample_delivered_{false};
    bool preview_crusher_seated_{false};
    int preview_crusher_load_step_{0};
    [[nodiscard]] bool preview_crusher_can_seat() const {
        if (!specimen_research_preview_ || !preview_sample_delivered_ ||
            holding_specimen() || !acquisition_target_.empty() ||
            !released_specimen_.empty() || inventory_kg("opaque-preview-lot") <= 1e-9)
            return false;
        const auto& port = rig_.arm(ManipulatorArmId::Port);
        const auto& state = runtime_.snapshot();
        return port.is_deployed && !port.is_deploying && !port.is_stowing &&
            port.tool_attached && contact_dot(state.velocity_mps,state.velocity_mps) <= 1e-12;
    }
    DamageAwareProbeRuntime runtime_ = DamageAwareProbeRuntime::make_canonical_ev0001();
    ManipulatorRig rig_;
    std::string acquisition_target_;
    ManipulatorArmId acquisition_arm_{ManipulatorArmId::Port};
    std::string released_specimen_;
    ManipulatorArmId released_arm_{ManipulatorArmId::Port};
    double deposit_remaining_kg_{0.0};
    double extracted_kg_{0.0};
    bool has_deposit_{false};
    std::map<std::string, WorldDeposit> deposits_;
    int pending_contacts_{0};
    std::int64_t accumulator_ticks_{0};
    std::string last_scan_refusal_;
    bool fix_it_enabled_{false};
    bool fix_it_running_{false};
    bool fix_it_waiting_{false};
    FixItRepairExecutor fix_it_repair_{};
    double fix_it_last_completed_material_consumed_kg_{0.0};
    double fix_it_total_material_consumed_kg_{0.0};
    std::optional<FixItDecision> fix_it_last_decision_{};
    std::string fix_it_last_event_;
    std::vector<std::string> fix_it_events_;
};

}  // namespace everward::binding
