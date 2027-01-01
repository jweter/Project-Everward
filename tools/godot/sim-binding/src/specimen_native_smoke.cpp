#define EVERWARD_SIM_TEST_HOOKS
#include "../src/everward_sim_core.hpp"
#include "../src/flyer_check.hpp"
#include "../src/worker_orders_check.hpp"
#include <fstream>
#include <cassert>
#include <cstdio>
using namespace everward::binding;
int main() {
    {
        // Owner playtest lot 11: actual authored separation recipe, not a rounded UI quantity.
        const auto b=campaign_refinement_plan("survey-specimen-01",0.120);
        assert(std::abs(b.retained_kg()-0.0996)<1e-12);
        assert(!tray_feed_eligible(b) && !link_feed_eligible(b));
        const auto why=component_feed_blocker(b,b.retained_kg());
        assert(why.find("99.600 g")!=std::string::npos);
        assert(why.find("100.000")!=std::string::npos);
        assert(why.find("Shortfall: 0.400 g")!=std::string::npos);
        assert(why.find("97.29%")!=std::string::npos);
        // Exact boundary, and one representable step below it, remain distinct.
        const RefinementPlan exact{0.125,0.100,0.09375,0.00625};
        assert(exact.retained_kg()==component_min_feed_kg);
        assert(tray_feed_eligible(exact) && link_feed_eligible(exact));
        assert(component_feed_blocker(exact,exact.retained_kg()).empty());
        auto under=exact;
        under.retained_impurity_kg-=1e-10;
        assert(!tray_feed_eligible(under) && !link_feed_eligible(under));
        assert(component_feed_blocker(under,under.retained_kg()).find("Shortfall")!=std::string::npos);
    }

    {
        using namespace everward::simulation;
        SimCore opening;
        assert(opening.configure_awakening_energy() && !opening.configure_awakening_energy());
        assert(opening.awakening_energy_active() && opening.energy_capacity_j()==120000);
        assert(opening.stored_energy_j()==24000 && opening.solar_readout().generation_w==50);
        assert(opening.power_allocations()[2]==25 && !opening.allocate_power(1,1));
        assert(!opening.set_velocity(1,0,0) && !opening.adjust_attitude(1,0,0));
        opening.fit_mark1_solar_arrays();
        assert(!opening.solar_readout().dorsal_deployed && !opening.solar_readout().ventral_deployed);
        opening.set_solar_star({0,0,1},1e9,0);
        assert(opening.allocate_power(0,50));
        const auto before=opening.stored_energy_j();
        assert(opening.advance_ticks(SimCore::kFixedStepTicks));
        const double dt=static_cast<double>(SimCore::kFixedStepTicks)/SimulationClock::TicksPerSecond;
        assert(std::abs(opening.stored_energy_j()-(before+(opening.solar_readout().generation_w-75)*dt))<1e-8);
        assert(opening.advance_ticks(SimCore::kFixedStepTicks*9600) && opening.solar_readout().generation_w==0);
        const auto dark=opening.save_json();
        assert(!dark.empty());
        SimCore replay;
        assert(replay.load_json(dark) && replay.save_json()==dark && replay.awakening_energy_active());
        assert(!replay.set_velocity(1,0,0));
        assert(opening.advance_ticks(SimCore::kFixedStepTicks*60) && replay.advance_ticks(SimCore::kFixedStepTicks*60));
        assert(std::abs(opening.stored_energy_j()-replay.stored_energy_j())<0.01);
        auto near_empty=deserialize_save_game(dark);
        near_empty.probes[0].probe.stored_energy_j=1.0;
        assert(replay.load_json(serialize_save_game(near_empty)));
        assert(replay.advance_ticks(1000000) && replay.stored_energy_j()==0);
        for (double w:replay.power_allocations()) assert(w==0.0);
        assert(!replay.allocate_power(2,25));
        assert(replay.advance_ticks(310000000) && replay.stored_energy_j()>0);
        for (double w:replay.power_allocations()) assert(w==0.0);
        assert(replay.allocate_power(2,25));
        const auto resumed=replay.save_json();
        assert(replay.load_json(resumed) && replay.save_json()==resumed);
        auto invalid=deserialize_save_game(resumed);
        invalid.probes[0].probe.energy_generation_w=75;
        assert(!replay.load_json(serialize_save_game(invalid)) && replay.save_json()==resumed);
        SimCore legacy;
        assert(!legacy.awakening_energy_active() && legacy.stored_energy_j()==5e8);
        assert(replay.load_json(legacy.save_json()) && !replay.awakening_energy_active());
        std::puts("OPENING_ENERGY_NATIVE_PASS fragment_peak_w=50 capacity_j=120000 reserve_j=24000");
    }
    {
        SimCore bench;
        assert(bench.setup_research_bench());
        assert(bench.allocate_power(0,50.0));
        assert(bench.allocate_power(2,25.0));
        auto knowledge = bench.research_knowledge();
        assert(knowledge.size() == 2 && knowledge[0].observation_count == 0);
        assert(!knowledge[0].optical_observation && !knowledge[0].fracture_at_n);
        assert(bench.run_research_question("MAT-0001","inspect").accepted);
        assert(bench.run_research_question("MAT-0002","crush").accepted);
        assert(bench.run_research_question("MAT-0001","crush").accepted);
        knowledge = bench.research_knowledge();
        assert(knowledge[0].lot_id == "MAT-0001" && knowledge[0].observation_count == 2);
        assert(knowledge[0].fracture_at_n == 1000.0 && knowledge[0].fragment_lot_id == "MAT-0001-F");
        assert(knowledge[0].experiment_energy_j == 110.0 && !knowledge[0].no_fracture_at_n);
        assert(knowledge[1].lot_id == "MAT-0002" && knowledge[1].no_fracture_at_n == 1000.0);
        assert(!knowledge[1].fracture_at_n && !knowledge[1].optical_observation);
        const auto checkpoint = bench.save_research_checkpoint();
        assert(!checkpoint.empty());
        SimCore restored;
        assert(!restored.load_json(checkpoint));
        assert(restored.load_research_checkpoint(checkpoint) && restored.research_bench_active());
        assert(restored.save_research_checkpoint() == checkpoint);
        assert(restored.research_knowledge()[1].no_fracture_at_n == 1000.0);
        assert(restored.inventory_kg("MAT-0001-F") == .5 && restored.inventory_kg("MAT-0002") == .75);
        assert(restored.stored_energy_j() == bench.stored_energy_j());
        assert(!restored.run_research_question("MAT-0002","crush").accepted);
        assert(restored.research_observations().size() == 3);
    }
    for (int arm : {0,1}) {
        SimCore sim;
        assert(sim.toggle_arm(arm));
        assert(sim.advance_ticks(5000000));
        assert(sim.arm_info(arm).deployed);
        const auto wrist = sim.arm_points(arm).at(2);
        assert(sim.add_specimen("sample",wrist.x,wrist.y,wrist.z,.06,"unknown-lot",.42));
        assert(!sim.add_specimen("sample",wrist.x,wrist.y,wrist.z,.06,"unknown-lot",.42));
        assert(sim.add_specimen("far",wrist.x+10,wrist.y,wrist.z,.06,"other",.42));
        assert(!sim.add_specimen("duplicate-lot",wrist.x+15,wrist.y,wrist.z,.06,"unknown-lot",.42));
        assert(sim.research_samples().empty());
        assert(!sim.grasp_specimen(arm,"far"));
        assert(!sim.grasp_specimen(2,"sample"));
        assert(sim.grasp_specimen(arm,"sample"));
        assert(sim.research_samples().empty());
        assert(!sim.stage_campaign_optics("unknown-lot"));
        const auto grasp_tick = sim.tick();
        assert(!sim.grasp_specimen(1-arm,"sample"));
        assert(!sim.move_sphere_body("sample",0,0,0));
        assert(!sim.set_velocity(1,0,0));
        assert(!sim.adjust_attitude(1,0,0));
        assert(sim.save_json().empty());
        assert(!sim.deliver_specimen(arm));
        auto path = sim.plan_specimen_delivery(arm);
        assert(path && !path->empty());
        for (auto a : *path) {
            assert(sim.set_joint_targets(arm,a.shoulder_degrees,a.elbow_degrees,a.wrist_degrees));
            for(int i=0;i<600;i++) {
                assert(sim.advance_ticks(SimCore::kFixedStepTicks));
                assert(sim.held_specimen(arm)=="sample");
                const auto p=sim.body_center("sample");
                assert(p);
                auto d=contact_subtract(*p,sim.arm_points(arm).at(2));
                assert(contact_dot(d,d)<1e-10);
                assert(sim.storage_used_kg()==0);
            }
        }
        assert(sim.deliver_specimen(arm));
        assert(!sim.deliver_specimen(arm));
        assert(!sim.body_center("sample"));
        assert(sim.held_specimen(arm).empty());
        assert(sim.inventory_kg("unknown-lot")==.42);
        auto receipt = sim.specimen_provenance("unknown-lot");
        assert(receipt && receipt->source_body_id == "sample" && receipt->arm == arm);
        assert(receipt->grasp_tick == grasp_tick && receipt->delivery_tick == sim.tick());
        assert(receipt->collected_mass_kg == .42);
        assert(contact_dot(contact_subtract(receipt->collection_position_m,wrist),contact_subtract(receipt->collection_position_m,wrist)) < 1e-12);
        assert(sim.research_knowledge().size() == 1 && sim.research_knowledge()[0].observation_count == 0);
        assert(!sim.run_research_question("unknown-lot","inspect").accepted);
        assert(!sim.stage_campaign_optics("other"));
        assert(sim.allocate_power(0,0.0));
        assert(sim.allocate_power(2,25.0));
        assert(sim.stage_campaign_optics("unknown-lot"));
        const auto before_optics = sim.stored_energy_j();
        assert(!sim.run_research_question("unknown-lot","inspect").accepted);
        assert(sim.stored_energy_j() == before_optics);
        assert(sim.allocate_power(0,50.0));
        const auto observed = sim.run_research_question("unknown-lot","inspect");
        assert(observed.accepted && observed.observation);
        assert(observed.observation->detail.find("0.120000 m") != std::string::npos);
        assert(sim.stored_energy_j() == before_optics-10.0);
        assert(sim.inventory_kg("unknown-lot") == .42);
        assert(!sim.stage_campaign_optics("unknown-lot"));
        assert(!sim.run_research_question("unknown-lot","inspect").accepted);
        assert(!sim.run_research_question("unknown-lot","crush").accepted);
        assert(!sim.add_specimen("sample",wrist.x+10,wrist.y,wrist.z,.06,"new-lot",.42));
        assert(!sim.add_specimen("new-body",wrist.x+10,wrist.y,wrist.z,.06,"unknown-lot",.42));
        const auto save=sim.save_json();
        assert(!save.empty());
        SimCore loaded;
        assert(loaded.load_json(save));
        assert(loaded.inventory_kg("unknown-lot")==.42);
        assert(!loaded.body_center("sample"));
        assert(loaded.save_json() == save);
        assert(loaded.specimen_provenance("unknown-lot")->grasp_tick == grasp_tick);
        assert(!loaded.add_specimen("sample",wrist.x+10,wrist.y,wrist.z,.06,"new-lot",.42));
        assert(!loaded.add_specimen("new-body",wrist.x+10,wrist.y,wrist.z,.06,"unknown-lot",.42));
        assert(loaded.research_knowledge().size() == 1);
        assert(loaded.research_observations().size() == 1);
        assert(loaded.research_knowledge()[0].optical_observation == observed.observation->detail);
        assert(loaded.stored_energy_j() == sim.stored_energy_j());
        assert(!loaded.run_research_question("unknown-lot","inspect").accepted);
        auto invalid_optics = deserialize_save_game(save);
        invalid_optics.probes[0].specimen_provenance[0].optical_inspection_tick = invalid_optics.simulation_tick+1;
        assert(!loaded.load_json(serialize_save_game(invalid_optics)));
        assert(loaded.save_json() == save);
        auto malformed = deserialize_save_game(save);
        malformed.probes[0].specimen_provenance[0].delivery_tick = malformed.simulation_tick+1;
        assert(!loaded.load_json(serialize_save_game(malformed)));
        assert(loaded.save_json() == save);
        malformed = deserialize_save_game(save);
        malformed.probes[0].specimen_provenance.push_back(malformed.probes[0].specimen_provenance[0]);
        assert(!loaded.load_json(serialize_save_game(malformed)));
        assert(loaded.save_json() == save);
        // A second independent physical sample in the same restored session.
        assert(loaded.set_joint_targets(arm,0,0,0));
        assert(loaded.advance_ticks(10000000));
        const auto second = loaded.arm_points(arm).at(2);
        assert(loaded.add_specimen("second-low",second.x,second.y,second.z,.06,"lot-second",.31));
        assert(loaded.grasp_specimen(arm,"second-low"));
        auto second_path = loaded.plan_specimen_delivery(arm);
        assert(second_path && !second_path->empty());
        for (const auto& a : *second_path) {
            assert(loaded.set_joint_targets(arm,a.shoulder_degrees,a.elbow_degrees,a.wrist_degrees));
            assert(loaded.advance_ticks(10000000));
        }
        assert(loaded.deliver_specimen(arm));
        assert(loaded.research_knowledge().size() == 2);
        assert(loaded.stage_campaign_optics("lot-second"));
        assert(loaded.run_research_question("lot-second","inspect").accepted);
        assert(loaded.research_observations().size() == 2);
        assert(std::abs(loaded.storage_used_kg()-.73)<1e-9);
        SimCore both;
        assert(both.load_json(loaded.save_json()));
        assert(both.specimen_provenance("lot-second")->source_body_id == "second-low");
        assert(both.specimen_provenance("unknown-lot")->source_body_id == "sample");
        assert(both.research_observations().size() == 2);
        assert(both.save_json() == loaded.save_json());
        assert(!both.seat_campaign_crusher("unknown-lot")); // no port tool
        if (arm == 1) {
            assert(both.toggle_arm(0));
            assert(both.advance_ticks(5000000));
        }
        assert(both.attach_tool(0));
        assert(!both.run_research_question("unknown-lot","electrical").accepted);
        assert(both.seat_campaign_crusher("unknown-lot"));
        assert(!both.run_research_question("lot-second","electrical").accepted);
        assert(both.set_campaign_crusher_load(1));
        assert(!both.run_research_question("unknown-lot","electrical").accepted);
        assert(both.set_campaign_crusher_load(0));
        const auto before_electrical = both.stored_energy_j();
        auto electrical = both.run_research_question("unknown-lot","electrical");
        assert(electrical.accepted && electrical.observation->measured_resistance_ohm);
        assert(both.stored_energy_j() == before_electrical-5.0);
        assert(both.inventory_kg("unknown-lot") == .42);
        assert(!both.run_research_question("unknown-lot","electrical").accepted);
        assert(both.seat_campaign_crusher("lot-second"));
        auto electrical2 = both.run_research_question("lot-second","electrical");
        assert(electrical2.accepted && electrical2.observation->measured_resistance_ohm == 84.0);
        assert(electrical.observation->measured_resistance_ohm == 883494.0);
        assert(!both.run_research_question("unknown-lot","thermal").accepted);
        assert(both.seat_campaign_crusher("unknown-lot"));
        assert(both.allocate_power(3,0.0));
        const auto before_heat = both.stored_energy_j();
        assert(!both.run_research_question("unknown-lot","thermal").accepted);
        assert(both.stored_energy_j() == before_heat);
        assert(both.allocate_power(3,25.0));
        assert(!both.run_research_question("lot-second","thermal").accepted);
        assert(both.set_campaign_crusher_load(1));
        assert(!both.run_research_question("unknown-lot","thermal").accepted);
        assert(both.set_campaign_crusher_load(0));
        auto heat = both.run_research_question("unknown-lot","thermal");
        assert(heat.accepted && heat.observation->thermal_rise_millikelvin);
        assert(heat.observation->thermal_rise_millikelvin == thermal_rise_mk(campaign_heat_capacity_v1("sample")));
        assert(std::abs(both.stored_energy_j()-(before_heat-425.0))<1e-9);
        assert(both.inventory_kg("unknown-lot") == .42);
        assert(!both.run_research_question("unknown-lot","thermal").accepted);
        assert(both.seat_campaign_crusher("lot-second"));
        auto heat2 = both.run_research_question("lot-second","thermal");
        assert(heat2.accepted && heat2.observation->thermal_rise_millikelvin != heat.observation->thermal_rise_millikelvin);
        assert(std::abs(both.stored_energy_j()-(before_heat-740.0))<1e-9);
        // Genesis III/6: two-polarity contact pulses are independently gated.
        bool saw_bias = false;
        for (const auto& q : both.research_questions("unknown-lot")) if (q.id == "bias_pulse") {
            saw_bias = true;
            assert(q.state == everward::simulation::ResearchQuestionState::Blocked);
        }
        assert(saw_bias && !both.run_research_question("unknown-lot","bias_pulse").accepted);
        assert(both.seat_campaign_crusher("unknown-lot"));
        const double bias_energy_before = both.stored_energy_j();
        const auto bias = both.run_research_question("unknown-lot","bias_pulse");
        assert(bias.accepted && !bias.observation);
        assert(both.stored_energy_j() == bias_energy_before-campaign_bias_pulse_energy_j);
        assert(both.inventory_kg("unknown-lot") == .42);
        const auto pulse = both.specimen_provenance("unknown-lot")->bias_pulse;
        assert(pulse);
        const auto expected_pulse = campaign_bias_pulse_v1("sample",pulse->tick);
        assert(pulse->positive_current_microamp == expected_pulse.positive_current_microamp);
        assert(pulse->negative_current_microamp == expected_pulse.negative_current_microamp);
        assert(pulse->relaxation_millivolt == expected_pulse.relaxation_millivolt);
        assert(!both.specimen_provenance("lot-second")->bias_pulse);
        const auto bias_save = both.save_json();
        assert(!bias_save.empty());
        SimCore bias_reloaded;
        assert(bias_reloaded.load_json(bias_save) && bias_reloaded.save_json() == bias_save);
        assert(bias_reloaded.specimen_provenance("unknown-lot")->bias_pulse);
        const auto before_duplicate = both.stored_energy_j();
        assert(!both.run_research_question("unknown-lot","bias_pulse").accepted);
        assert(both.stored_energy_j() == before_duplicate);
        auto corrupt_bias = deserialize_save_game(bias_save);
        for (auto& r : corrupt_bias.probes[0].specimen_provenance) if (r.lot_id == "unknown-lot")
            r.bias_pulse->negative_current_microamp += 1.0;
        assert(!bias_reloaded.load_json(serialize_save_game(corrupt_bias)));
        assert(bias_reloaded.save_json() == bias_save);
        corrupt_bias = deserialize_save_game(bias_save);
        for (auto& r : corrupt_bias.probes[0].specimen_provenance) if (r.lot_id == "unknown-lot")
            r.bias_pulse->tick = corrupt_bias.simulation_tick + 1;
        assert(!bias_reloaded.load_json(serialize_save_game(corrupt_bias)));
        assert(bias_reloaded.save_json() == bias_save);
        assert(!both.run_research_question("unknown-lot","melt").accepted);
        assert(both.seat_campaign_crusher("unknown-lot"));
        assert(both.run_research_question("unknown-lot","melt").accepted);
        assert(both.advance_ticks(1000000));
        assert(both.phase_cycle() && both.phase_cycle()->input_j > 0);
        assert(!both.set_campaign_crusher_load(1) && !both.detach_tool(0));
        assert(!both.run_research_question("lot-second","crush").accepted);
        assert(both.save_json().empty());
        assert(both.release_campaign_crusher());
        assert(both.phase_cycle() && both.phase_cycle()->aborted);
        assert(both.advance_ticks(5000000));
        assert(!both.phase_cycle() && !both.specimen_provenance("unknown-lot")->phase_evidence);
        assert(both.inventory_kg("unknown-lot") == .42);
        assert(both.seat_campaign_crusher("unknown-lot"));
        assert(both.run_research_question("unknown-lot","melt").accepted);
        assert(both.advance_ticks(1000000));
        assert(both.allocate_power(3,0));
        assert(both.advance_ticks(5000000));
        assert(!both.phase_cycle() && !both.specimen_provenance("unknown-lot")->phase_evidence);
        assert(both.allocate_power(3,25));
        // Compare the same native time interval with and without process heat.
        SimCore control;
        assert(control.load_json(both.save_json()));
        assert(both.seat_campaign_crusher("unknown-lot"));
        assert(both.run_research_question("unknown-lot","melt").accepted);
        assert(both.advance_ticks(300000000) && control.advance_ticks(300000000));
        assert(!both.phase_cycle());
        auto phase = both.specimen_provenance("unknown-lot")->phase_evidence;
        assert(phase && !phase->melted && phase->peak_k == phase_limit_k);
        // Native save intentionally omits sub-tick accumulator; compare to within one fixed step.
        assert(std::abs((control.stored_energy_j()-both.stored_energy_j())-phase->input_j)<10.0);
        assert(!both.run_research_question("unknown-lot","melt").accepted);
        assert(both.seat_campaign_crusher("lot-second"));
        assert(both.run_research_question("lot-second","melt").accepted);
        const auto plan = campaign_phase_plan("second-low",.31);
        const auto plateau_ticks = static_cast<int64_t>((plan.sensible_j()+plan.latent_j()/2)/phase_process_power_w*SimulationClock::TicksPerSecond);
        assert(both.advance_ticks(plateau_ticks));
        assert(both.phase_cycle() && both.phase_cycle()->liquid_fraction() > .45 && both.phase_cycle()->liquid_fraction() < .55);
        assert(std::abs(both.phase_cycle()->temperature_k()-375.0)<1e-8);
        assert(both.advance_ticks(300000000));
        auto melted = both.specimen_provenance("lot-second")->phase_evidence;
        assert(melted && melted->melted && melted->peak_k == 375.0);
        assert(both.inventory_kg("lot-second") == .31);
        assert(!both.phase_cycle());
        assert(both.seat_campaign_crusher("unknown-lot"));
        assert(!both.seat_campaign_crusher("lot-second"));
        assert(!both.set_velocity(1,0,0) && !both.toggle_arm(0));
        assert(!both.set_joint_targets(0,0,0,0));
        assert(both.save_json().empty());
        assert(!both.run_research_question("unknown-lot","crush").accepted);
        assert(both.set_campaign_crusher_load(1));
        const auto before = both.stored_energy_j();
        auto low = both.run_research_question("unknown-lot","crush");
        assert(low.accepted && low.observation->outcome == PrimitiveOutcome::NoFracture);
        assert(both.stored_energy_j() == before-100.0);
        assert(both.inventory_kg("unknown-lot") == .42);
        assert(!both.run_research_question("unknown-lot","higher_load").accepted);
        assert(!both.run_research_question("lot-second","crush").accepted);
        assert(both.release_campaign_crusher());
        const auto negative = both.save_json();
        SimCore resumed;
        assert(resumed.load_json(negative));
        assert(resumed.save_json() == negative);
        assert(resumed.research_observations().size() == 7);
        assert(resumed.seat_campaign_crusher("unknown-lot"));
        assert(resumed.set_campaign_crusher_load(2));
        assert(resumed.detach_tool(0));
        assert(resumed.campaign_crusher_lot().empty());
        assert(!resumed.run_research_question("unknown-lot","higher_load").accepted);
        assert(resumed.attach_tool(0) && resumed.seat_campaign_crusher("unknown-lot"));
        assert(resumed.set_campaign_crusher_load(2));
        const auto high = resumed.run_research_question("unknown-lot","higher_load");
        assert(high.accepted && high.observation->outcome == PrimitiveOutcome::Fractured);
        assert(resumed.campaign_crusher_lot().empty());
        assert(resumed.inventory_kg("unknown-lot") == 0.0);
        assert(resumed.inventory_kg(campaign_fragment_lot("unknown-lot")) == .42);
        assert(resumed.inventory_kg("lot-second") == .31);
        assert(std::abs(resumed.storage_used_kg()-.73)<1e-9);
        assert(resumed.stored_energy_j() == before-200.0);
        assert(!resumed.add_specimen("duplicate-fragment",0,0,0,.06,campaign_fragment_lot("unknown-lot"),.1));
        const auto final_save = resumed.save_json();
        SimCore final_core;
        assert(final_core.load_json(final_save));
        assert(final_core.save_json() == final_save);
        assert(final_core.research_observations().size() == 8);
        assert(final_core.specimen_provenance("lot-second")->phase_evidence->melted);
        auto invalid_phase = deserialize_save_game(final_save);
        invalid_phase.probes[0].specimen_provenance[0].phase_evidence->input_j = 0.0;
        assert(!final_core.load_json(serialize_save_game(invalid_phase)));
        assert(final_core.save_json() == final_save);
        auto invalid_heat = deserialize_save_game(final_save);
        invalid_heat.probes[0].specimen_provenance[0].thermal_rise_millikelvin = 999999;
        assert(!final_core.load_json(serialize_save_game(invalid_heat)));
        assert(final_core.save_json() == final_save);
        auto invalid_electrical = deserialize_save_game(final_save);
        invalid_electrical.probes[0].specimen_provenance[0].electrical_resistance_ohm = 12345.0;
        assert(!final_core.load_json(serialize_save_game(invalid_electrical)));
        assert(final_core.save_json() == final_save);
        auto invalid_crush = deserialize_save_game(final_save);
        for (auto& r : invalid_crush.probes[0].specimen_provenance)
            if (r.lot_id == "unknown-lot") r.crush_trials.back().fractured = false;
        assert(!final_core.load_json(serialize_save_game(invalid_crush)));
        assert(final_core.save_json() == final_save);
        SimCore refine;
        assert(refine.load_json(final_save));
        const auto balance = campaign_refinement_plan("second-low",.31);
        assert(balance.valid() && balance.product_purity() > balance.feed_purity());
        assert(std::abs(balance.retained_kg()+balance.reject_kg()-.31)<1e-12);
        assert(std::abs(balance.recovery()-.95)<1e-12);
        assert(!refine.add_specimen("fake-refine",0,0,0,.06,campaign_refined_lot("lot-second"),.1));
        assert(!refine.run_research_question("unknown-lot","refine").accepted);
        assert(!refine.run_research_question("lot-second","refine").accepted);
        assert(refine.seat_campaign_crusher("lot-second"));
        assert(refine.run_research_question("lot-second","refine").accepted);
        assert(refine.refining() && refine.separation_fraction()==0);
        const auto heat_plan = campaign_phase_plan("second-low",.31);
        const auto partial_ticks = static_cast<int64_t>((heat_plan.target_j()+balance.separation_j()/2)/phase_process_power_w*SimulationClock::TicksPerSecond);
        assert(refine.advance_ticks(partial_ticks));
        assert(refine.phase_cycle() && refine.phase_cycle()->liquid_fraction() > .999);
        assert(refine.separation_fraction() > .45 && refine.separation_fraction() < .55);
        assert(refine.inventory_kg("lot-second")==.31);
        assert(refine.inventory_kg(campaign_refined_lot("lot-second"))==0);
        assert(refine.inventory_kg(campaign_residue_lot("lot-second"))==0);
        assert(refine.save_json().empty());
        assert(refine.release_campaign_crusher() && refine.advance_ticks(300000000));
        assert(!refine.phase_cycle() && !refine.refining());
        assert(!refine.specimen_provenance("lot-second")->refinement_evidence);
        assert(refine.inventory_kg("lot-second")==.31);
        assert(refine.seat_campaign_crusher("lot-second"));
        assert(refine.run_research_question("lot-second","refine").accepted);
        assert(refine.advance_ticks(partial_ticks));
        assert(refine.allocate_power(3,0));
        assert(refine.advance_ticks(300000000));
        assert(!refine.phase_cycle() && !refine.specimen_provenance("lot-second")->refinement_evidence);
        assert(refine.inventory_kg("lot-second")==.31);
        assert(refine.allocate_power(3,25));
        SimCore energy_control;
        const auto retry_save = refine.save_json();
        assert(refine.load_json(retry_save) && energy_control.load_json(retry_save));
        assert(refine.seat_campaign_crusher("lot-second"));
        assert(refine.run_research_question("lot-second","refine").accepted);
        assert(refine.advance_ticks(300000000) && energy_control.advance_ticks(300000000));
        const auto refined = refine.specimen_provenance("lot-second")->refinement_evidence;
        assert(refined && !refine.phase_cycle());
        assert(refined->separation_input_j == balance.separation_j());
        assert(std::abs((energy_control.stored_energy_j()-refine.stored_energy_j())-(heat_plan.target_j()+balance.separation_j()))<10.0);
        assert(refine.inventory_kg("lot-second")==0);
        assert(refine.inventory_kg(campaign_refined_lot("lot-second"))==balance.retained_kg());
        assert(refine.inventory_kg(campaign_residue_lot("lot-second"))==balance.reject_kg());
        assert(std::abs(refine.storage_used_kg()-.73)<1e-9);
        assert(!refine.run_research_question("lot-second","refine").accepted);
        assert(!refine.run_research_question("lot-second","cast_blank").accepted);
        const auto refined_save = refine.save_json();
        SimCore refinement_reload;
        assert(refinement_reload.load_json(refined_save) && refinement_reload.save_json()==refined_save);
        auto invalid_balance = deserialize_save_game(refined_save);
        for (auto& r : invalid_balance.probes[0].specimen_provenance)
            if (r.refinement_evidence) r.refinement_evidence->balance.retained_target_kg += .01;
        assert(!refinement_reload.load_json(serialize_save_game(invalid_balance)));
        assert(refinement_reload.save_json()==refined_save);
        auto invalid_residue = deserialize_save_game(refined_save);
        invalid_residue.probes[0].probe.material_inventory_kg[campaign_residue_lot("lot-second")] += .01;
        assert(!refinement_reload.load_json(serialize_save_game(invalid_residue)));
        auto orphan_ref = deserialize_save_game(refined_save);
        for (auto& r : orphan_ref.probes[0].specimen_provenance) r.refinement_evidence.reset();
        assert(!refinement_reload.load_json(serialize_save_game(orphan_ref)));
        assert(refinement_reload.save_json()==refined_save);
        SimCore electrical_component;
        assert(electrical_component.load_json(refined_save));
        assert(!electrical_component.run_research_question("lot-second","qualify_electrical").accepted);
        assert(!electrical_component.add_specimen("fake-link",0,0,0,.06,campaign_link_lot("lot-second"),.1));
        assert(electrical_component.seat_campaign_crusher("lot-second"));
        for (const auto& q:electrical_component.research_questions("lot-second")) {
            if (q.id=="qualify_electrical") assert(electrical_component.research_work_j("lot-second",q)==100.0);
        }
        assert(!electrical_component.run_research_question("lot-second","form_electrical").accepted);
        assert(electrical_component.run_research_question("lot-second","qualify_electrical").accepted);
        assert(electrical_component.advance_ticks(500000) && electrical_component.tray_job());
        assert(electrical_component.save_json().empty() && !electrical_component.detach_tool(0));
        assert(electrical_component.release_campaign_crusher());
        assert(electrical_component.specimen_provenance("lot-second")->link_stages.empty());
        assert(electrical_component.seat_campaign_crusher("lot-second"));
        assert(electrical_component.run_research_question("lot-second","qualify_electrical").accepted);
        assert(electrical_component.advance_ticks(500000) && electrical_component.allocate_power(2,0));
        assert(electrical_component.advance_ticks(2000000));
        assert(!electrical_component.tray_job() && electrical_component.specimen_provenance("lot-second")->link_stages.empty());
        assert(electrical_component.allocate_power(2,25));
        for(int stage=0;stage<3;++stage) {
            assert(electrical_component.seat_campaign_crusher("lot-second"));
            assert(electrical_component.run_research_question("lot-second",link_question[stage]).accepted);
            assert(electrical_component.advance_ticks(10000000) && !electrical_component.tray_job());
            const auto r=electrical_component.specimen_provenance("lot-second");
            assert(r->link_stages.size()==static_cast<std::size_t>(stage+1));
            assert(r->link_stages.back().energy_j==link_work_j[stage]);
            assert(electrical_component.inventory_kg(campaign_refined_lot("lot-second"))==(stage==0?balance.retained_kg():0));
            assert(electrical_component.inventory_kg(campaign_link_lot("lot-second"))==(stage==0?0:balance.retained_kg()));
            assert(electrical_component.inventory_kg(campaign_residue_lot("lot-second"))==balance.reject_kg());
            assert(std::abs(electrical_component.storage_used_kg()-.73)<1e-9);
            const auto checkpoint=electrical_component.save_json();
            assert(!checkpoint.empty() && electrical_component.load_json(checkpoint) && electrical_component.save_json()==checkpoint);
        }
        const auto lr=electrical_component.specimen_provenance("lot-second");
        assert(link_kind(lr->link_stages[0].measurement)==1 && link_qc_pass(lr->link_stages[0].measurement,lr->link_stages[2].measurement));
        assert(electrical_component.seat_campaign_crusher("lot-second"));
        assert(!electrical_component.run_research_question("lot-second","qualify_tray").accepted);
        assert(!electrical_component.run_research_question("lot-second","inspect_electrical").accepted);
        assert(electrical_component.release_campaign_crusher());
        const auto link_save=electrical_component.save_json();
        {
            // Flight Recovery Mk I slice 1: time an intact specimen's fall to measure local gravity.
            SimCore grav;
            assert(grav.load_json(link_save) && !grav.gravity_measured());
            assert(grav.drop_test_blocker("lot-second")=="Melted specimens are no longer whole");
            assert(grav.drop_test_blocker("unknown-lot")=="Fractured specimens cannot be dropped as one piece");
            grav.release_campaign_crusher();
            grav.detach_tool(arm);
            assert(grav.set_joint_targets(arm,0,0,0) && grav.advance_ticks(10000000));
            const auto p=grav.arm_points(arm).at(2);
            assert(grav.add_specimen("drop-one",p.x,p.y,p.z,.05,"lot-drop",.2));
            assert(grav.grasp_specimen(arm,"drop-one"));
            auto path=grav.plan_specimen_delivery(arm);
            assert(path && !path->empty());
            for (const auto& a:*path) { assert(grav.set_joint_targets(arm,a.shoulder_degrees,a.elbow_degrees,a.wrist_degrees)); assert(grav.advance_ticks(10000000)); }
            assert(grav.deliver_specimen(arm));
            const auto why=grav.drop_test_blocker("lot-drop");
            if(!why.empty()) std::printf("drop blocker: %s\n",why.c_str());
            assert(why.empty());
            const auto e0=grav.stored_energy_j();
            assert(grav.run_research_question("lot-drop","drop_test").accepted);
            assert(std::abs(grav.stored_energy_j()-(e0-drop_test_j))<1e-6 && grav.gravity_measured());
            assert(!grav.run_research_question("lot-drop","drop_test").accepted);
            assert(grav.inventory_kg("lot-drop")>0);  // non-destructive
            const auto dropped=grav.save_json();
            assert(grav.load_json(dropped) && grav.save_json()==dropped && grav.gravity_measured());
            auto forged=deserialize_save_game(dropped);
            for (auto& r:forged.probes[0].specimen_provenance) if (r.lot_id=="lot-second") r.drop_test_tick=forged.simulation_tick;
            assert(!grav.load_json(serialize_save_game(forged)) && grav.save_json()==dropped);
            auto future=deserialize_save_game(dropped);
            for (auto& r:future.probes[0].specimen_provenance) if (r.drop_test_tick) r.drop_test_tick=future.simulation_tick+1;
            assert(!grav.load_json(serialize_save_game(future)) && grav.save_json()==dropped);
            // 0.30 m at 0.12 m/s2 falls in 2.236 s; 30 fps timing reads 2.233 s -> 0.1203 +- 0.0018.
            assert(std::abs(drop_measured_time_s()-67.0/30.0)<1e-12);
            assert(std::abs(drop_gravity_estimate_mps2()-crash_site_gravity_mps2)<=drop_gravity_uncertainty_mps2());
            // Slice 2: outgassing on the same intact specimen; non-destructive.
            const auto g0=grav.stored_energy_j();
            const auto m0=grav.inventory_kg("lot-drop");
            assert(grav.outgas_test_blocker("lot-second")=="Melting already drove off its volatiles");
            assert(grav.run_research_question("lot-drop","outgas_test").accepted);
            assert(std::abs(grav.stored_energy_j()-(g0-outgas_test_j))<1e-6 && grav.inventory_kg("lot-drop")==m0);
            assert(!grav.run_research_question("lot-drop","outgas_test").accepted);
            const auto gassed=grav.save_json();
            assert(grav.load_json(gassed) && grav.save_json()==gassed);
            auto fake=deserialize_save_game(gassed);
            for (auto& r:fake.probes[0].specimen_provenance) if (r.lot_id=="lot-second") r.outgas_test_tick=fake.simulation_tick;
            assert(!grav.load_json(serialize_save_game(fake)) && grav.save_json()==gassed);
            // Playtest reports 11 and 13: a capture that starts must finish, in the dark, on the battery alone.
            double spare=0.0;
            for (const double margin:{0.0,-50.0,50.0}) {
                auto low=deserialize_save_game(gassed);
                low.probes[0].probe.stored_energy_j-=spare==0.0?0.0:spare-margin;
                SimCore night;
                assert(night.load_json(serialize_save_game(low)));
                assert(night.stage_campaign_optics("lot-drop") && night.run_research_question("lot-drop","inspect").accepted);
                night.attach_tool(arm);
                assert(night.seat_campaign_crusher("lot-drop"));
                const double need=night.gas_capture_reserve_j("lot-drop");
                assert(need>capture_energy_j_v1("drop-one",.2));
                if (spare==0.0) { spare=night.stored_energy_j()-need; assert(spare>100.0); continue; }
                if (margin<0.0) {
                    assert(night.gas_capture_blocker("lot-drop").starts_with("Insufficient stored energy. Charge to "));
                    assert(!night.run_research_question("lot-drop","capture_gas").accepted);
                    continue;
                }
                assert(night.run_research_question("lot-drop","capture_gas").accepted);
                for (int i=0;i<200 && night.tray_job();++i) assert(night.advance_ticks(1000000));
                assert(night.specimen_provenance("lot-drop")->gas_capture);
            }
            // The whole 0.25 kg sample of the playtest's rock fits one opening battery with CPU, sensors and heater duty on.
            assert(capture_energy_j_v1("awakening-specimen-08",.25)*(1.0+200.0/capture_power_w)<108000.0);
            // Leftovers: a crushed specimen's fragments still give three quarters of their gas.
            {
                assert(campaign_fracture_threshold_v1("drop-one")<=750.0);
                SimCore bin;
                assert(bin.load_json(gassed));
                assert(bin.stage_campaign_optics("lot-drop") && bin.run_research_question("lot-drop","inspect").accepted);
                bin.attach_tool(arm);
                assert(bin.seat_campaign_crusher("lot-drop"));
                for (int step=1;step<=2 && bin.inventory_kg("lot-drop")>0.0;++step) {
                    assert(bin.set_campaign_crusher_load(step));
                    assert(bin.run_research_question("lot-drop",step==1?"crush":"higher_load").accepted);
                }
                bin.release_campaign_crusher();
                const auto rubble=campaign_fragment_lot("lot-drop");
                assert(bin.inventory_kg("lot-drop")==0.0 && bin.inventory_kg(rubble)==.2);
                assert(bin.gas_capture_blocker("lot-drop")=="Seat the specimen at the fixture");
                assert(bin.specimen_load_blocker("lot-drop").empty() && bin.seat_campaign_crusher("lot-drop"));
                assert(!bin.run_research_question("lot-drop","electrical").accepted && !bin.run_research_question("lot-drop","drop_test").accepted);
                assert(bin.run_research_question("lot-drop","capture_gas").accepted);
                for (int i=0;i<200 && bin.tray_job();++i) assert(bin.advance_ticks(1000000));
                const double gas=.75*capture_gas_kg_v1("drop-one",.2);
                assert(bin.specimen_provenance("lot-drop")->gas_capture->measurement==gas);
                assert(std::abs(bin.inventory_kg(propellant_lot)-gas)<1e-12 && std::abs(bin.inventory_kg(rubble)-(.2-gas))<1e-12);
                assert(!bin.specimen_load_blocker("lot-drop").empty() && !bin.run_research_question("lot-drop","capture_gas").accepted);
                const auto baked=bin.save_json();
                assert(!baked.empty() && bin.load_json(baked) && bin.save_json()==baked);
                auto whole=deserialize_save_game(baked);
                whole.probes[0].probe.material_inventory_kg[rubble]=.2;
                assert(!bin.load_json(serialize_save_game(whole)));
                auto unmeasured=deserialize_save_game(baked);
                for (auto& r:unmeasured.probes[0].specimen_provenance) if (r.lot_id=="lot-drop") r.outgas_test_tick.reset();
                assert(!bin.load_json(serialize_save_game(unmeasured)) && bin.save_json()==baked);
            }
            // Slice 3: capture the 4.3 % gas of lot-drop into the propellant tank (mass conserved).
            {
                const double gas=capture_gas_kg_v1("drop-one",.2), energy=capture_energy_j_v1("drop-one",.2);
                assert(std::abs(gas-.2*0.043)<1e-12);
                assert(grav.gas_capture_blocker("lot-drop")=="Seat the specimen at the fixture");
                assert(grav.stage_campaign_optics("lot-drop") && grav.run_research_question("lot-drop","inspect").accepted);
                grav.attach_tool(arm);
                if (!grav.seat_campaign_crusher("lot-drop")) { std::fprintf(stderr,"seat refused: %s\n",grav.gas_capture_blocker("lot-drop").c_str()); assert(false); }
                const auto why2=grav.gas_capture_blocker("lot-drop");
                if(!why2.empty()) std::printf("capture blocker: %s\n",why2.c_str());
                assert(why2.empty());
                const double before=grav.stored_energy_j();
                assert(grav.run_research_question("lot-drop","capture_gas").accepted);
                assert(grav.save_json().empty());
                for (int i=0;i<200 && grav.tray_job();++i) assert(grav.advance_ticks(50000000));
                assert(!grav.tray_job());
                const auto rr=grav.specimen_provenance("lot-drop");
                assert(rr->gas_capture && rr->gas_capture->measurement==gas && std::abs(rr->gas_capture->energy_j-energy)<1e-6);
                assert(std::abs(grav.inventory_kg(propellant_lot)-gas)<1e-12 && std::abs(grav.inventory_kg("lot-drop")-(.2-gas))<1e-12);
                assert(before-grav.stored_energy_j()>=energy-1e-6);
                assert(!grav.run_research_question("lot-drop","capture_gas").accepted);
                const auto captured=grav.save_json();
                assert(!captured.empty() && grav.load_json(captured) && grav.save_json()==captured);
                auto extra=deserialize_save_game(captured);
                extra.probes[0].probe.material_inventory_kg[propellant_lot]+=0.001;
                assert(!grav.load_json(serialize_save_game(extra)) && grav.save_json()==captured);
                auto kept=deserialize_save_game(captured);
                kept.probes[0].probe.material_inventory_kg["lot-drop"]=.2;
                assert(!grav.load_json(serialize_save_game(kept)) && grav.save_json()==captured);
                // Rock that stayed solid when it was heated still holds its gas, so the
                // game lets it be captured afterwards. A save of that has to load again.
                {
                    assert(!campaign_phase_plan("drop-one",.2).melts());
                    assert(grav.load_json(gassed));
                    assert(grav.stage_campaign_optics("lot-drop") && grav.run_research_question("lot-drop","inspect").accepted);
                    grav.attach_tool(arm);
                    assert(grav.seat_campaign_crusher("lot-drop"));
                    assert(grav.allocate_power(3,25.0));
                    assert(grav.run_research_question("lot-drop","thermal").accepted);
                    (void)grav.seat_campaign_crusher("lot-drop"); // each experiment may hand the sample back
                    assert(grav.run_research_question("lot-drop","melt").accepted);
                    for (int i=0;i<4000 && grav.phase_cycle();++i) assert(grav.advance_ticks(50000000));
                    assert(!grav.phase_cycle() && !grav.specimen_provenance("lot-drop")->phase_evidence->melted);
                    (void)grav.seat_campaign_crusher("lot-drop");
                    assert(grav.run_research_question("lot-drop","capture_gas").accepted);
                    for (int i=0;i<200 && grav.tray_job();++i) assert(grav.advance_ticks(50000000));
                    assert(grav.specimen_provenance("lot-drop")->gas_capture);
                    const auto warm=grav.save_json();
                    assert(!warm.empty() && grav.load_json(warm) && grav.save_json()==warm);
                    // Being heated and giving up gas at the same moment is still refused.
                    auto both=deserialize_save_game(warm);
                    for (auto& r:both.probes[0].specimen_provenance) if (r.lot_id=="lot-drop") {
                        const auto late=r.gas_capture->start_tick+1-r.phase_evidence->end_tick;
                        r.phase_evidence->start_tick+=late; r.phase_evidence->end_tick+=late;
                    }
                    assert(!grav.load_json(serialize_save_game(both)));
                    assert(grav.load_json(captured) && grav.save_json()==captured);
                }
                std::printf("PROPELLANT_NATIVE_PASS gas_g=%.1f energy_kj=%.1f\n",1000*gas,energy/1000);
                // Slice 4C: machine lot-second's QC-passed part into a nozzle and valve,
                // fire it on the fixture with 5 g of the captured gas, then install it.
                {
                    const auto f0=grav.flight_readiness();
                    assert(f0.gravity_measured && f0.blocker==FlightBlocker::BuildThruster && !f0.thruster_built);
                    const auto part=grav.specimen_provenance("lot-second")->refinement_evidence->balance.retained_kg();
                    assert(grav.inventory_kg(campaign_link_lot("lot-second"))==part && part>=thruster_input_kg());
                    assert(grav.thruster_blocker("lot-second",1)=="Machine the nozzle and valve first");
                    assert(grav.thruster_blocker("lot-second",0)=="Seat the lot in the zero-load fixture");
                    assert(!grav.run_research_question("lot-second","form_thruster").accepted);
                    if (!grav.seat_campaign_crusher("lot-second")) { std::fprintf(stderr,"seat refused\n"); assert(false); }
                    const auto why=grav.thruster_blocker("lot-second",0);
                    if (!why.empty()) std::printf("thruster blocker: %s\n",why.c_str());
                    assert(why.empty());
                    bool listed=false;
                    for (const auto& q:grav.research_questions("lot-second")) if (q.id=="form_thruster") listed=q.state==ResearchQuestionState::Ready;
                    assert(listed);
                    const double e0=grav.stored_energy_j();
                    assert(grav.run_research_question("lot-second","form_thruster").accepted);
                    for (int i=0;i<200 && grav.tray_job();++i) assert(grav.advance_ticks(50000000));
                    assert(!grav.tray_job() && e0-grav.stored_energy_j()>=thruster_form_j-1e-6);
                    assert(grav.inventory_kg(campaign_link_lot("lot-second"))==0.0);
                    assert(std::abs(grav.inventory_kg(campaign_thruster_lot("lot-second"))-thruster_part_kg())<1e-12);
                    assert(std::abs(grav.inventory_kg(campaign_thruster_scrap_lot("lot-second"))-(part-thruster_part_kg()))<1e-12);
                    // The part is committed: no drive, collector or instrument from it now.
                    assert(!grav.drive_blocker("lot-second",false).empty() && !grav.collector_blocker("lot-second",0).empty());
                    assert(grav.flight_readiness().blocker==FlightBlocker::TestThruster);
                    const auto formed=grav.save_json();
                    assert(!formed.empty() && grav.load_json(formed) && grav.save_json()==formed);
                    {
                        auto dup=deserialize_save_game(formed);
                        dup.probes[0].probe.material_inventory_kg[campaign_link_lot("lot-second")]=part;
                        assert(!grav.load_json(serialize_save_game(dup)) && grav.save_json()==formed);
                        auto orphan=deserialize_save_game(formed);
                        orphan.probes[0].probe.material_inventory_kg[campaign_thruster_lot("lot-ghost")]=0.09;
                        assert(!grav.load_json(serialize_save_game(orphan)) && grav.save_json()==formed);
                        auto heavy=deserialize_save_game(formed);
                        heavy.probes[0].probe.material_inventory_kg[campaign_thruster_lot("lot-second")]+=0.01;
                        assert(!grav.load_json(serialize_save_game(heavy)) && grav.save_json()==formed);
                    }
                    // Fire test: 5 g pulse of captured gas.
                    grav.release_campaign_crusher();
                    assert(grav.seat_campaign_crusher("lot-second"));
                    const double prop0=grav.inventory_kg(propellant_lot);
                    assert(prop0>=thrust_test_gas_kg);
                    assert(grav.run_research_question("lot-second","test_thruster").accepted);
                    for (int i=0;i<200 && grav.tray_job();++i) assert(grav.advance_ticks(50000000));
                    assert(!grav.tray_job());
                    assert(std::abs(grav.inventory_kg(propellant_lot)-(prop0-thrust_test_gas_kg))<1e-12);
                    const auto rr2=grav.specimen_provenance("lot-second");
                    const double ve=thruster_exhaust_speed_v1(rr2->source_body_id),flow=thruster_mass_flow_v1(rr2->source_body_id);
                    assert(rr2->thrust_test && std::abs(rr2->thrust_test->measurement-ve*flow)<1e-9);
                    const auto f1=grav.flight_readiness();
                    assert(f1.thruster_tested && std::abs(f1.thrust_n-ve*flow)<1e-9 && std::abs(f1.weight_n-2500.0*drop_gravity_estimate_mps2())<1.0);
                    const auto tested=grav.save_json();
                    assert(grav.load_json(tested) && grav.save_json()==tested);
                    {
                        auto refill=deserialize_save_game(tested);
                        refill.probes[0].probe.material_inventory_kg[propellant_lot]=prop0;  // test gas never refunded
                        assert(!grav.load_json(serialize_save_game(refill)) && grav.save_json()==tested);
                        auto forged=deserialize_save_game(tested);
                        for (auto& r:forged.probes[0].specimen_provenance) if (r.thrust_test) r.thrust_test->measurement+=50;
                        assert(!grav.load_json(serialize_save_game(forged)) && grav.save_json()==tested);
                    }
                    grav.release_campaign_crusher();
                    assert(grav.seat_campaign_crusher("lot-second"));
                    if (f1.blocker==FlightBlocker::ThrustBelowWeight) {
                        assert(grav.thruster_blocker("lot-second",2).starts_with("Measured thrust"));
                        assert(!grav.run_research_question("lot-second","install_thruster").accepted);
                        std::printf("THRUSTER_NATIVE_PASS thrust_n=%.0f below weight; install refused\n",f1.thrust_n);
                    } else {
                        assert(f1.blocker==FlightBlocker::InstallThruster && !grav.thruster_installed());
                        // This bench save is not the opening campaign: the mount is refused.
                        assert(grav.thruster_blocker("lot-second",2)=="Opening thruster mount unavailable");
                        assert(!grav.run_research_question("lot-second","install_thruster").accepted);
                        // Test-only opening energy checkpoint, as for the collector/drive journeys:
                        // all evidence above was physically earned; only the opening bus is selected.
                        auto opening_cp=deserialize_save_game(tested);
                        auto& op=opening_cp.probes[0].probe;
                        op.awakening_fragment_v1=true; op.energy_generation_w=0;
                        op.energy_capacity_j=120000; op.stored_energy_j=24000; op.power_allocated_propulsion_w=0;
                        SimCore mount;
                        assert(mount.load_json(serialize_save_game(opening_cp)));
                        assert(mount.seat_campaign_crusher("lot-second"));
                        const auto mwhy=mount.thruster_blocker("lot-second",2);
                        if (!mwhy.empty()) std::fprintf(stderr,"install blocker: %s\n",mwhy.c_str());
                        assert(mwhy.empty());
                        assert(mount.run_research_question("lot-second","install_thruster").accepted);
                        for (int i=0;i<200 && mount.tray_job();++i) assert(mount.advance_ticks(50000000));
                        auto& grav=mount;
                        assert(grav.thruster_installed() && grav.inventory_kg(campaign_thruster_lot("lot-second"))==0.0);
                        const auto f2=grav.flight_readiness();
                        // 3.6 g of gas left cannot hop a 2.5 t wreck: state that, never fly.
                        assert(f2.blocker==FlightBlocker::NotEnoughPropellant && f2.reference_hop_kg>2.0 && f2.range_m<0.001);
                        const auto installed=grav.save_json();
                        assert(grav.load_json(installed) && grav.save_json()==installed && grav.thruster_installed());
                        auto twice=deserialize_save_game(installed);
                        for (auto& r:twice.probes[0].specimen_provenance) if (r.lot_id=="lot-drop") r.thruster_install=r.gas_capture;
                        assert(!grav.load_json(serialize_save_game(twice)) && grav.save_json()==installed);
                        std::printf("THRUSTER_NATIVE_PASS thrust_n=%.0f ve=%.0f installed; hop needs %.2f kg, tank %.1f g\n",
                            f2.thrust_n,f2.exhaust_speed_mps,f2.reference_hop_kg,1000*f2.propellant_kg);
                        // Slice 5C: strip the wreck to a flight core. Generation is off in this opening
                        // checkpoint, so between cuts a test-only save edit tops the battery up to 120 kJ.
                        {
                            const auto charged=[&](const std::string& json){
                                auto g=deserialize_save_game(json); g.probes[0].probe.stored_energy_j=120000;
                                return serialize_save_game(g);
                            };
                            SimCore cut;
                            assert(cut.load_json(charged(installed)) && cut.probe_mass_kg()==opening_wreck_mass_kg);
                            assert(cut.strip_blocker("hull")=="Unknown wreck section");
                            cut.release_campaign_crusher();
                            if (!cut.arm_info(0).deployed) { assert(cut.toggle_arm(0)); for (int i=0;i<4000 && !cut.arm_info(0).deployed;++i) assert(cut.advance_ticks(100000)); }
                            if (cut.arm_info(0).tool_attached) assert(cut.detach_tool(0));
                            assert(cut.strip_blocker("main-engine")=="Deploy the port arm with its tool fitted" && !cut.start_strip("main-engine"));
                            assert(cut.attach_tool(0));
                            const auto why=cut.strip_blocker("main-engine");
                            if (!why.empty()) std::fprintf(stderr,"strip blocker: %s\n",why.c_str());
                            assert(why.empty());
                            // Interrupted cut: energy is spent, the section stays attached, nothing is recorded.
                            double e0=cut.stored_energy_j();
                            assert(cut.start_strip("main-engine") && cut.strip_job());
                            assert(cut.strip_blocker("debris-shield")=="Already cutting a section" && cut.save_json().empty());
                            assert(cut.hop_blocker(1,1.0)=="Finish cutting the wreck section first");
                            assert(cut.advance_ticks(100000000) && cut.strip_job() && cut.stop_strip());
                            assert(!cut.strip_job() && cut.probe_mass_kg()==opening_wreck_mass_kg && cut.strip_records().empty());
                            assert(e0-cut.stored_energy_j()>=strip_power_w*100.0-1e-6);
                            assert(cut.last_strip_result().starts_with("Cut stopped"));
                            double expect=opening_wreck_mass_kg;
                            for (const auto& sec:strip_sections) {
                                assert(cut.load_json(charged(cut.save_json())));
                                if (!cut.arm_info(0).tool_attached) assert(cut.attach_tool(0));
                                const auto w=cut.strip_blocker(sec.id);
                                if (!w.empty()) std::fprintf(stderr,"strip %s: %s\n",sec.id,w.c_str());
                                e0=cut.stored_energy_j();
                                assert(w.empty() && cut.start_strip(sec.id));
                                for (int i=0;i<2000 && cut.strip_job();++i) assert(cut.advance_ticks(1000000));
                                expect-=sec.mass_kg;
                                if (cut.probe_mass_kg()!=expect) std::fprintf(stderr,"%s\n",cut.last_strip_result().c_str());
                                assert(!cut.strip_job() && cut.probe_mass_kg()==expect && cut.section_stripped(sec.id));
                                assert(cut.last_strip_result().starts_with("Cut free: ") && e0-cut.stored_energy_j()>=sec.energy_j-1e-6);
                                assert(cut.strip_blocker(sec.id)=="Already cut free");
                            }
                            assert(cut.probe_mass_kg()==flight_core_mass_kg() && cut.strip_records().size()==3);
                            const auto f3=cut.flight_readiness();
                            assert(std::abs(f3.weight_n-flight_core_mass_kg()*drop_gravity_estimate_mps2())<1.0);
                            assert(f3.reference_hop_kg<f2.reference_hop_kg && f3.blocker==FlightBlocker::NotEnoughPropellant);
                            const auto core=cut.save_json();
                            assert(!core.empty() && core.find("flight_core_v1")!=std::string::npos);
                            SimCore back; assert(back.load_json(core) && back.save_json()==core && back.probe_mass_kg()==flight_core_mass_kg());
                            // Forged saves: mass without the cuts, a cut twice, a cut too short, a cut before the drop test.
                            const auto refused=[&](SaveGameV1 g){ return !back.load_json(serialize_save_game(g)) && back.save_json()==core; };
                            auto light=deserialize_save_game(installed); light.probes[0].probe.mass_kg=1500; assert(refused(light));
                            auto lost=deserialize_save_game(core); lost.probes[0].flight_core_strips.pop_back(); assert(refused(lost));
                            auto dup=deserialize_save_game(core); dup.probes[0].flight_core_strips[2].section_id=dup.probes[0].flight_core_strips[1].section_id; assert(refused(dup));
                            auto quick=deserialize_save_game(core); quick.probes[0].flight_core_strips[0].end_tick=quick.probes[0].flight_core_strips[0].start_tick+1; assert(refused(quick));
                            auto early=deserialize_save_game(core); early.probes[0].flight_core_strips[0].start_tick=0; early.probes[0].flight_core_strips[0].end_tick=std::int64_t(strip_seconds_v1(strip_sections[0])*1e6); assert(refused(early));
                            std::printf("FLIGHT_CORE_NATIVE_PASS mass=%.0f kg thrust_n=%.0f weight_n=%.1f hop_1m %.2f->%.2f kg min_hop %.2f kg tank %.1f g\n",
                                cut.probe_mass_kg(),f3.thrust_n,f3.weight_n,f2.reference_hop_kg,f3.reference_hop_kg,f3.min_hop_kg,1000*f3.propellant_kg);
                            // Slice 5E: the hop destination. Outcrop D sits past arm reach behind the aft
                            // rubble ridge; the flight core hops 0.8 m over it, works D, and hops back.
                            {
                                SimCore dst; assert(dst.load_json(charged(core)));
                                const auto o=dst.position(); const auto att=dst.attitude();
                                const std::string D="crash-outcrop-d", R="crash-ridge-aft";
                                assert(dst.add_opening_outcrop(D,o.x-0.55,o.y-2.00,o.z-3.80,0.30,40.0));
                                assert(dst.add_opening_ridge(R,o.x-6.80,o.y,o.z-2.79,1.30));
                                assert(outgas_measured_fraction_v1(D)>=propellant_min_fraction && !dst.outcrop_measured_gas_fraction(D));
                                // Out of reach from the start pose: the closest tool-tip face gap over the whole joint workspace.
                                double reach=1e9;
                                for (auto id:{ManipulatorArmId::Port,ManipulatorArmId::Starboard})
                                    for (double sh=-90; sh<=90; sh+=3) for (double el=0; el<=150; el+=3) for (double wr=-180; wr<=180; wr+=6) {
                                        const auto t=manipulator_tool_tip_contact_sample(id,1.0,{sh,el,wr});
                                        const auto w=contact_add(o,rotate_local_contact_offset(t.center_m,att));
                                        const auto d=contact_subtract(w,Vector3d{o.x-0.55,o.y-2.00,o.z-3.80});
                                        reach=std::min(reach,std::sqrt(contact_dot(d,d))-0.30-t.radius_m);
                                    }
                                assert(reach>MiningSystem::kGeneration1ToolWorkingReachM);
                                dst.release_campaign_crusher();
                                for (int arm:{0,1}) if (dst.arm_info(arm).deployment_fraction!=0) {
                                    if (dst.arm_info(arm).tool_attached) assert(dst.detach_tool(arm));
                                    assert(dst.toggle_arm(arm));
                                }
                                const auto stowed=[&]{ for (int i=0;i<4000 && (dst.arm_info(0).deployment_fraction!=0 || dst.arm_info(1).deployment_fraction!=0);++i) assert(dst.advance_ticks(100000)); };
                                stowed();
                                const auto plan=dst.hop_plan(0.8); assert(plan.valid);
                                assert(dst.hop_blocker(-1,0.8).starts_with("Need "));          // real gas cannot fund it here
                                dst.test_only_add_propellant_kg(2*plan.gas_kg);
                                const auto partial=dst.hop_blocker(-1,0.4);
                                if (partial!="Flight path or landing site blocked by "+R) std::fprintf(stderr,"partial hop: %s\n",partial.c_str());
                                assert(partial=="Flight path or landing site blocked by "+R && !dst.start_hop(-1,0.4));
                                const auto fly=[&](int dir){
                                    const auto w=dst.hop_blocker(dir,0.8);
                                    if (!w.empty()) std::fprintf(stderr,"dest hop %d: %s\n",dir,w.c_str());
                                    const auto p0=dst.position();
                                    assert(w.empty() && dst.start_hop(dir,0.8));
                                    double top=0.0;
                                    for (int i=0;i<4000 && dst.hop_job();++i) { assert(dst.advance_ticks(10000)); top=std::max(top,dst.position().z-p0.z); }
                                    if (dst.hop_flights().back().aborted) std::fprintf(stderr,"%s\n",dst.last_hop_result().c_str());
                                    assert(!dst.hop_job() && !dst.hop_flights().back().aborted && dst.last_hop_result().starts_with("Hop complete"));
                                    assert(std::abs(dst.position().x-(p0.x+dir*0.8))<1e-6 && std::abs(dst.position().z-p0.z)<1e-9);
                                    return top;
                                };
                                const double peak=fly(-1);
                                // Landed: the port arm reaches D's face; only the bit or the battery can stop a drill pass.
                                assert(dst.toggle_arm(0));
                                for (int i=0;i<4000 && !dst.arm_info(0).deployed;++i) assert(dst.advance_ticks(100000));
                                assert(dst.attach_tool(0));
                                const auto path=dst.plan_arm_path(0,90,90,20); assert(path);
                                for (const auto& a:*path) { assert(dst.set_joint_targets(0,a.shoulder_degrees,a.elbow_degrees,a.wrist_degrees)); assert(dst.advance_ticks(3000000)); }
                                const auto gap=dst.outcrop_tool_gap(D,0);
                                assert(gap && *gap>=-0.02 && *gap<=MiningSystem::kGeneration1ToolWorkingReachM);
                                const auto dw=dst.drill_blocker(0,D);
                                if (!(dw.empty() || dw.starts_with("Grind a drill bit") || dw.starts_with("Charge") || dw=="CPU and optics power required"))
                                    std::fprintf(stderr,"drill at D: %s\n",dw.c_str());
                                assert(dw.empty() || dw.starts_with("Grind a drill bit") || dw.starts_with("Charge") || dw=="CPU and optics power required");
                                assert(dst.detach_tool(0) && dst.toggle_arm(0));
                                stowed();
                                (void)fly(1);
                                assert(std::abs(dst.position().x-o.x)<1e-6 && dst.hop_flights().size()==2);
                                std::printf("HOP_DEST_NATIVE_PASS reach_start=%.3f m gap_at_D=%.3f m hop=0.80 m gas=%.2f kg peak=%.3f m partial=refused back=clear\n",
                                    reach,*gap,plan.gas_kg,peak);
                                // The rift: a hop out on the floor, wherever the hull points.
                                {
                                    // Eight full furnace loads of the basin's two gassiest rocks pay for it.
                                    SimCore basin; assert(basin.load_json(charged(core)));
                                    assert(basin.add_opening_outcrop("crash-crag-f",20.0,40.0,-3.70,0.50,40.0) &&
                                        basin.add_opening_outcrop("crash-crag-g",-9.0,20.5,-3.75,0.45,40.0) &&
                                        basin.add_opening_outcrop("crash-crag-p",18.0,62.0,-3.75,0.46,40.0));
                                    auto far=deserialize_save_game(basin.save_json());
                                    auto& fr=far.probes[0];
                                    auto& fp=fr.probe;
                                    std::int64_t clock=far.simulation_tick+1000000;
                                    fr.opening_structures.push_back({kSunFurnaceId,"furnace",clock,0.0,{}});
                                    fr.static_bodies.push_back({kSunFurnaceId,{17.0,36.5,-3.50},SimCore::kFurnaceHearthM,std::string("furnace:")+kSunFurnaceId,0.0});
                                    fr.static_bodies.push_back({kSunFurnaceDishId,{17.0,34.6,-2.40},SimCore::kFurnaceDishM,"furnace-dish",0.0});
                                    double gas=0.0;
                                    for (int i=0;i<8;++i) {
                                        SunFurnaceLoad l{i<4?"crash-crag-f":"crash-crag-p",9.0,clock,-1};
                                        clock+=static_cast<std::int64_t>((sun_furnace_seconds_left(l,clock)+10.0)*1e6); l.taken_tick=clock;
                                        gas+=sun_furnace_gas_kg(l); fr.furnace_loads.push_back(l);
                                    }
                                    far.simulation_tick=clock;
                                    for (auto& d:fr.world_deposits) {
                                        const double kg=d.body_id=="crash-crag-g"?8.0:d.body_id=="crash-crag-f"||d.body_id=="crash-crag-p"?36.0:0.0;
                                        d.remaining_kg-=kg; d.extracted_kg+=kg;
                                    }
                                    fp.material_inventory_kg[propellant_lot]+=gas; fp.storage_used_kg+=gas;
                                    fp.stored_energy_j=100000;
                                    fp.position_m={3.0,45.7+SimCore::rift_bend(3.0),-2.75}; fp.attitude_degrees={96.0,0,0};
                                    SimCore rift; assert(rift.load_json(serialize_save_game(far)));
                                    assert(rift.allocate_power(0,50.0) && rift.allocate_power(2,25.0) && rift.advance_ticks(100000));
                                    rift.release_campaign_crusher();
                                    for (int i=0;i<4000 && (rift.arm_info(0).stowing || rift.arm_info(1).stowing || rift.arm_info(0).deploying);++i) assert(rift.advance_ticks(100000));
                                    for (int arm:{0,1}) if (rift.arm_info(arm).tool_attached) assert(rift.detach_tool(arm));
                                    for (int arm:{0,1}) if (rift.arm_info(arm).deployment_fraction!=0) assert(rift.toggle_arm(arm));
                                    for (int i=0;i<4000 && (rift.arm_info(0).deployment_fraction!=0 || rift.arm_info(1).deployment_fraction!=0);++i) assert(rift.advance_ticks(100000));
                                    const double need=rift.rift_hop_m(); assert(need>4.5 && need<4.8);
                                    assert(rift.hop_blocker(1,3.0).starts_with("That lands in the rift. Clearing it from here takes 4."));
                                    assert(rift.hop_blocker(-1,4.0).empty() && rift.hop_blocker(1,5.0).starts_with("Hop distance"));
                                    const auto why=rift.hop_blocker(1,4.8); if (!why.empty()) {std::fprintf(stderr,"RIFT %s\n",why.c_str()); std::abort();}
                                    const double tank=rift.inventory_kg(propellant_lot);
                                    assert(rift.start_hop(1,4.8)); double top=-9;
                                    for (int i=0;i<4000 && rift.hop_job();++i) {assert(rift.advance_ticks(10000)); top=std::max(top,rift.position().z);}
                                    const auto at=rift.position();
                                    if (rift.hop_flights().back().aborted) {std::fprintf(stderr,"RIFT %s\n",rift.last_hop_result().c_str()); std::abort();}
                                    assert(rift.rift_crossed() && SimCore::beyond_rift(at.x,at.y) && std::abs(at.z+2.75)<1e-9 && std::abs(at.x-(3.0+4.8*std::cos(96.0*std::numbers::pi/180)))<1e-6);
                                    const auto landed=rift.save_json(); SimCore again; assert(again.load_json(landed) && again.save_json()==landed);
                                    // A save that claims to be over there without the hop is refused.
                                    auto forged=deserialize_save_game(landed);
                                    std::erase_if(forged.probes[0].hop_flights,[](const auto& h){return h.from_y!=0;});
                                    assert(!again.load_json(serialize_save_game(forged)));
                                    if (const char* out=std::getenv("EVERWARD_RIFT_SAVE")) {std::ofstream(out)<<serialize_save_game(far);}
                                    std::printf("RIFT_NATIVE_PASS hop=4.80 m gas=%.2f kg peak=%.2f m %s\n",tank-rift.inventory_kg(propellant_lot),top+2.75,rift.last_hop_result().c_str());
                                    // Salvage: the cut sections of a save from before salvage are on the floor when it loads.
                                    {
                                        const auto must=[](const char* what,const std::string& why){if (!why.empty()) {std::fprintf(stderr,"SALVAGE %s: %s\n",what,why.c_str()); std::abort();}};
                                        const std::string W=salvage_body_id("main-engine");
                                        far.probes[0].probe.material_inventory_kg.erase("bulk:crash-crag-f");
                                        SimCore sv; assert(sv.load_json(serialize_save_game(far)));
                                        for (const auto& sec:strip_sections) {
                                            const auto at=sv.body_center(salvage_body_id(sec.id)); assert(at);
                                            assert(at->z==salvage_hulk_z_m && !sv.tool_work_pose(0,salvage_body_id(sec.id)));
                                        }
                                        const auto fold=[&]{
                                            sv.release_campaign_crusher();
                                            for (int arm:{0,1}) if (sv.arm_info(arm).tool_attached) assert(sv.detach_tool(arm));
                                            for (int arm:{0,1}) if (sv.arm_info(arm).deployment_fraction!=0 && !sv.arm_info(arm).stowing) assert(sv.toggle_arm(arm));
                                            for (int i=0;i<4000 && (sv.arm_info(0).deployment_fraction!=0 || sv.arm_info(1).deployment_fraction!=0);++i) assert(sv.advance_ticks(100000));
                                        };
                                        const auto stand=[&](double x,double y,const std::string& body){
                                            fold();
                                            auto g=deserialize_save_game(sv.save_json());
                                            auto& q=g.probes[0].probe; q.position_m={x,y,-2.75}; q.attitude_degrees={0,0,0}; q.stored_energy_j=100000; q.is_energy_depleted=false;
                                            assert(sv.load_json(serialize_save_game(g)));
                                            assert(sv.allocate_power(0,50.0) && sv.allocate_power(2,25.0) && sv.advance_ticks(100000));
                                            assert(sv.toggle_arm(0));
                                            for (int i=0;i<4000 && !sv.arm_info(0).deployed;++i) assert(sv.advance_ticks(100000));
                                            assert(sv.attach_tool(0));
                                            const auto pose=sv.tool_work_pose(0,body); if (!pose) must("pose","none for "+body);
                                            const auto path=sv.plan_arm_path(0,pose->shoulder_degrees,pose->elbow_degrees,pose->wrist_degrees); assert(path);
                                            for (const auto& j:*path) {assert(sv.set_joint_targets(0,j.shoulder_degrees,j.elbow_degrees,j.wrist_degrees)); assert(sv.advance_ticks(3000000));}
                                        };
                                        const auto job=[&](std::int64_t ticks){assert(sv.advance_ticks(ticks+SimCore::kFixedStepTicks) && sv.outcrop_job_kind().empty());};
                                        const auto o=*sv.body_center(W);
                                        stand(o.x-1.0,o.y+1.8,W);
                                        assert(sv.salvage_blocker(0,"hull")=="Unknown wreck section" && sv.metal_service_blocker(0).starts_with("Bring at least"));
                                        must("cut",sv.salvage_blocker(0,"main-engine"));
                                        assert(sv.start_salvage(0,"main-engine") && sv.outcrop_job_kind()=="salvage" && sv.save_json().empty());
                                        assert(sv.cancel_outcrop_cut() && sv.inventory_kg(salvage_scrap_lot)==0.0);
                                        for (int i=0;i<2;++i) {must("cut",sv.salvage_blocker(0,"main-engine")); assert(sv.start_salvage(0,"main-engine")); job(SimCore::kSalvagePassTicks);}
                                        assert(sv.inventory_kg(salvage_scrap_lot)==12.0 && sv.salvage().left_kg("main-engine")==93.0);
                                        stand(14.0,38.2,kSunFurnaceId);
                                        assert(sv.cast_blocker(0,"road-wheels").starts_with("12 kg of metal required"));
                                        assert(sv.floor_max_mps()==0.75);
                                        for (int i=0;i<2;++i) {
                                            must("load",sv.metal_service_blocker(0));
                                            assert(sv.start_metal_service(0)); job(SimCore::kFurnaceServiceTicks);
                                            const auto* m=sv.salvage().melt(); assert(m && m->kg==6.0);
                                            assert(sv.metal_service_blocker(0).starts_with("Still melting") && sv.furnace_service_blocker(0).starts_with("Metal is in the hearth"));
                                            const double wait=salvage_melt_seconds_left(*m,sv.tick());
                                            assert(wait>9000 && wait<11000 && sv.advance_ticks(static_cast<std::int64_t>((wait-2.0)*1e6)) && !sv.metal_done());
                                            assert(sv.advance_ticks(4000000) && sv.metal_done());
                                            stand(14.0,38.2,kSunFurnaceId);
                                        }
                                        const auto hot=sv.save_json(); assert(!hot.empty());
                                        // Poured without reloading, the hearth is left empty for rock, however much scrap is on board.
                                        {
                                            auto g=deserialize_save_game(hot);
                                            auto& q=g.probes[0]; q.salvage.taken_kg["main-engine"]+=6.0;
                                            q.probe.material_inventory_kg[salvage_scrap_lot]+=6.0; q.probe.storage_used_kg+=6.0;
                                            for (const bool again:{false,true}) {
                                                SimCore pour; assert(pour.load_json(serialize_save_game(g)) && pour.start_metal_service(0,again));
                                                assert(pour.advance_ticks(SimCore::kFurnaceServiceTicks+SimCore::kFixedStepTicks) && pour.outcrop_job_kind().empty());
                                                assert((pour.salvage().melt()!=nullptr)==again && pour.inventory_kg(salvage_scrap_lot)==(again?0.0:6.0));
                                                const auto j=pour.save_json(); SimCore same; assert(same.load_json(j) && same.save_json()==j);
                                            }
                                        }
                                        must("pour",sv.metal_service_blocker(0)); assert(sv.start_metal_service(0)); job(SimCore::kFurnaceServiceTicks);
                                        assert(!sv.salvage().melt() && sv.inventory_kg(salvage_metal_lot)==12.0 && sv.inventory_kg(salvage_scrap_lot)==0.0);
                                        assert(sv.cast_blocker(0,"gas-bottle").starts_with("Build the furnace tender first"));
                                        const auto metal=sv.save_json();
                                        must("cast",sv.cast_blocker(0,"road-wheels")); assert(sv.start_cast(0,"road-wheels")); job(salvage_part("road-wheels")->ticks);
                                        assert(sv.inventory_kg(salvage_metal_lot)==0.0 && sv.floor_max_mps()==road_wheels_max_mps && sv.cast_blocker(0,"road-wheels")=="Already cast and fitted");
                                        const auto fitted=sv.save_json(); SimCore same; assert(same.load_json(fitted) && same.save_json()==fitted && same.salvage()==sv.salvage());
                                        // Departure: each missing thing is named in turn, then one flight to orbital speed.
                                        {
                                            SimCore go; assert(go.load_json(fitted));
                                            assert(go.departure_blocker()=="Cast the launch tank first" && !go.start_departure());
                                            go.test_only_fit_part("launch-tank");
                                            assert(go.departure_blocker()=="Cast the launch nozzle first");
                                            go.test_only_fit_part("launch-nozzle");
                                            const auto plan=go.departure_plan();
                                            assert(plan.valid && plan.gas_kg>200.0 && plan.gas_kg<launch_tank_kg);
                                            assert(go.departure_blocker().starts_with("The launch takes ") && !go.start_departure());
                                            go.test_only_add_propellant_kg(plan.gas_kg);
                                            assert(!go.departure_blocker().empty());   // that is the burn; steering in orbit needs some too
                                            go.test_only_add_propellant_kg(flight_reserve_kg);
                                            if (go.arm_info(0).tool_attached) assert(go.detach_tool(0));
                                            if (go.arm_info(0).deployment_fraction!=0) {
                                                assert(go.departure_blocker()=="Stow both arms");
                                                assert(go.toggle_arm(0));
                                                for (int i=0;i<4000 && go.arm_info(0).deployment_fraction!=0;++i) assert(go.advance_ticks(100000));
                                            }
                                            must("launch",go.departure_blocker());
                                            const double tank=go.inventory_kg("propellant:gas");
                                            assert(go.start_departure() && !go.start_departure() && go.in_flight());
                                            assert(std::abs(go.inventory_kg("propellant:gas")-(tank-plan.gas_kg))<1e-9);
                                            assert(go.save_json().empty() && !go.set_ground_drive(1,0) && !go.hop_blocker(1,1.0).empty());
                                            assert(go.advance_ticks(static_cast<std::int64_t>(plan.burn_s*0.5e6)) && !go.departure_state().in_orbit && go.departure_state().height_m>ascent_rim_m);
                                            assert(go.advance_ticks(static_cast<std::int64_t>(plan.burn_s*0.5e6)+2000000) && go.departure_state().in_orbit);
                                            assert(std::abs(go.departure_state().speed_mps-plan.orbit_mps)<1e-9);
                                            // In orbit the controls are the player's (docs/FREE_FLIGHT_MK1.md), on the gas the launch left.
                                            assert(go.free_flight() && std::abs(go.free_flight()->gas_kg-(tank-plan.gas_kg))<1e-9);
                                            assert(go.set_flight_scheme("six-degrees") && !go.set_flight_scheme("teleport") && go.flight_scheme().id=="six-degrees");
                                            FlightCommand ahead; ahead.push[0]=1.0;
                                            go.set_flight_command(ahead); assert(go.advance_ticks(5000000));
                                            assert(go.flight_gas_kgps()>0.5);
                                            const auto pushed=*go.free_flight(); if (!(pushed.velocity_mps[0]>1.0 && pushed.gas_kg<tank-plan.gas_kg)) {std::fprintf(stderr,"FLIGHT v=%.3f gas=%.2f of %.2f\n",pushed.velocity_mps[0],pushed.gas_kg,tank-plan.gas_kg); std::abort();}
                                            assert(std::abs(go.inventory_kg("propellant:gas")-pushed.gas_kg)<1e-9);
                                            go.set_flight_command({}); assert(go.advance_ticks(10000000) && go.free_flight()->velocity_mps==pushed.velocity_mps && go.flight_gas_kgps()==0.0);
                                            FlightCommand stop; stop.brake=true;
                                            go.set_flight_command(stop); assert(go.advance_ticks(20000000) && std::abs(go.free_flight()->velocity_mps[0])<0.01);
                                            // The sun does not set up here: a whole day of the ground's clock.
                                            for (int i=0;i<30;++i) {
                                                assert(go.advance_ticks(20000000));
                                                assert(go.awakening_irradiance()==1000.0 && go.solar_readout().generation_w>=go.fan_peak());
                                            }
                                            // The basin is still there in the save from before the launch.
                                            assert(go.load_json(fitted) && !go.departure() && go.save_json()==fitted);
                                            std::printf("DEPARTURE_NATIVE_PASS gas=%.0f kg burn=%.0f s orbit=%.0f m/s\n",plan.gas_kg,plan.burn_s,plan.orbit_mps);
                                        }
                                        // Forged: scrap or metal nobody cut, a melt the light could not have done, a part without
                                        // metal, a section that was never cut, one that lies elsewhere, rock and metal together, no furnace.
                                        for (int k=0;k<10;++k) {
                                            auto g=deserialize_save_game(k==2 ? hot : k<2 ? metal : fitted); auto& q=g.probes[0]; auto& inv=q.probe.material_inventory_kg;
                                            auto lies=std::find_if(q.static_bodies.begin(),q.static_bodies.end(),[&](const auto& b){return b.body_id==W;});
                                            if (k==0) {inv[salvage_scrap_lot]+=1; q.probe.storage_used_kg+=1;}
                                            if (k==1) {inv[salvage_metal_lot]+=1; q.probe.storage_used_kg+=1;}
                                            if (k==2) q.salvage.melts.back().taken_tick=q.salvage.melts.back().load_tick+60000000;
                                            if (k==3) q.salvage.parts["gas-bottle"]=g.simulation_tick;
                                            if (k==4) {lies->body_id="wreck-hull"; lies->material_id="wreck:hull";}
                                            if (k==5) lies->center_m.x+=0.5;
                                            if (k==6) q.furnace_loads.push_back({"crash-crag-g",4.0,q.salvage.melts[0].load_tick,-1});
                                            if (k==7) {q.salvage.melts[0].load_tick=0;}
                                            if (k==8) q.salvage.taken_kg["main-engine"]=500;
                                            if (k==9) q.salvage.taken_kg["main-engine"]=130; // steel for the hearth, with no hauler to have cut it
                                            bool loaded=false;
                                            try {loaded=same.load_json(serialize_save_game(g));} catch (const std::exception&) {}
                                            if (loaded) {std::fprintf(stderr,"SALVAGE forged %d loaded\n",k); std::abort();}
                                        }
                                        std::printf("SALVAGE_NATIVE_PASS melt=%.2f MJ wheels=%.2f m/s\n",6*salvage_melt_j_per_kg/1e6,sv.floor_max_mps());
                                    }
                                }
                            }
                        }
                        // Slice 5B: the guided hop. Real gas cannot fund it in this save, so the honest
                        // refusal comes first; then a test-only tank fill flies the native path.
                        {
                            auto& hop=grav;
                            const auto plan=hop.hop_plan(1.0);
                            assert(!plan.valid || hop.hop_blocker(1,1.0).starts_with("Need "));
                            assert(hop.hop_blocker(0,1.0)=="Choose forward or back" && hop.hop_blocker(1,5.0).starts_with("Hop distance must be"));
                            assert(!hop.start_hop(1,1.0) && hop.save_json()==installed);
                            // Injecting a hop record into the save is refused: no gas was captured for it.
                            auto inj=deserialize_save_game(installed);
                            const auto q=thrust_test_result_v1("lot-second",inj.probes[0].probe.mass_kg,drop_gravity_estimate_mps2());
                            if (plan.valid) {
                                inj.probes[0].hop_flights.push_back({1,1+std::int64_t(plan.total_s*1e6)+1,1,0.0,1.0,plan.gas_kg,false,0.0});
                                assert(!hop.load_json(serialize_save_game(inj)) && hop.save_json()==installed);
                            }
                            if (!plan.valid) {
                                assert(hop.hop_blocker(1,0.10).starts_with("This thruster cannot lift"));
                                std::printf("HOP_NATIVE_PASS thrust_n=%.0f cannot clear 10 cm; hop refused\n",f2.thrust_n);
                            } else {
                                hop.release_campaign_crusher();
                                for (int arm:{0,1}) if (hop.arm_info(arm).deployment_fraction!=0) {
                                    if (hop.arm_info(arm).tool_attached) assert(hop.detach_tool(arm));
                                    assert(hop.toggle_arm(arm));
                                }
                                hop.test_only_add_propellant_kg(plan.gas_kg);
                                assert(hop.hop_blocker(1,1.0)=="Stow both arms");
                                for (int i=0;i<4000 && hop.hop_blocker(1,1.0)=="Stow both arms";++i) assert(hop.advance_ticks(100000));
                                assert(hop.flight_readiness().blocker==FlightBlocker::Ready);
                                const auto why=hop.hop_blocker(1,1.0);
                                if (!why.empty()) std::fprintf(stderr,"hop blocker: %s\n",why.c_str());
                                // Either a nearby registered body blocks the arc (honest refusal) or the path is clear.
                                int dir=1;
                                if (!why.empty()) { assert(why.starts_with("Flight path or landing site blocked by ")); dir=-1; }
                                const auto why2=hop.hop_blocker(dir,1.0);
                                if (!why2.empty()) std::fprintf(stderr,"hop blocker back: %s\n",why2.c_str());
                                assert(why2.empty());
                                const auto p0=hop.position();
                                const double gas0=hop.inventory_kg(propellant_lot), e0=hop.stored_energy_j();
                                assert(hop.start_hop(dir,1.0) && hop.hop_job());
                                // Prepaid: gas and the 300 J guidance budget leave before take-off.
                                assert(std::abs(hop.inventory_kg(propellant_lot)-(gas0-plan.gas_kg))<1e-12 && hop.stored_energy_j()<=e0-hop_guidance_j+1e-9);
                                assert(hop.hop_blocker(dir,1.0)=="Already in flight" && !hop.start_hop(dir,1.0));
                                assert(!hop.set_velocity(0,0,0) && hop.save_json().empty() && !hop.toggle_arm(1) && !hop.load_json(installed));
                                double top=0.0;
                                for (int i=0;i<4000 && hop.hop_job();++i) { assert(hop.advance_ticks(10000)); top=std::max(top,hop.position().z-p0.z); }
                                assert(!hop.hop_job() && hop.hop_flights().size()==1);
                                const auto& rec=hop.hop_flights().back();
                                if (rec.aborted) std::fprintf(stderr,"%s\n",hop.last_hop_result().c_str());
                                assert(!rec.aborted && hop.last_hop_result().starts_with("Hop complete"));
                                const auto p1=hop.position();
                                assert(std::abs(p1.x-(p0.x+dir*1.0))<1e-6 && std::abs(p1.z-p0.z)<1e-9 && std::abs(p1.y-p0.y)<1e-9);
                                assert(top>=hop_clearance_m-1e-3 && rec.gas_kg==plan.gas_kg);
                                const auto v=hop.velocity(); assert(v.x==0 && v.y==0 && v.z==0);
                                // The landed save carries the hop; it is refused on load only because the
                                // test-only fill is not backed by captured gas (the cap check counts hops).
                                const auto landed=hop.save_json();
                                assert(!landed.empty() && landed.find("hop_flights_v1")!=std::string::npos);
                                bool refused=false;
                                try { (void)deserialize_save_game(landed); } catch (const std::exception& e) { refused=std::string(e.what())=="hops burned more gas than was captured"; }
                                assert(refused && !hop.load_json(landed));
                                assert(landed.find("\"gas_kg\"")!=std::string::npos && landed.find("\"landing_speed_mps\"")!=std::string::npos);
                                std::printf("HOP_NATIVE_PASS thrust_n=%.0f dir=%d d=1.00 m gas=%.2f kg total=%.2f s peak=%.3f m landed dx=%.6f dz=%.1e\n",
                                    f2.thrust_n,dir,plan.gas_kg,plan.total_s,top,p1.x-p0.x,p1.z-p0.z);
                            }
                        }
                    }
                }
            }
            // In-game sources: specimen 08 ~9 %, outcrop A ~5 % (bulk feedstock), survey specimen dry.
            assert(outgas_measured_fraction_v1("awakening-specimen-08")>=0.09 && outgas_measured_fraction_v1("crash-outcrop-a:portion-01")>=0.05);
            assert(outgas_measured_fraction_v1("survey-specimen-01")==0.0);
            std::printf("GRAVITY_NATIVE_PASS g=%.4f +- %.4f\n",drop_gravity_estimate_mps2(),drop_gravity_uncertainty_mps2());
        }
        {
            // Vibration Sensor Mk I: consumes the QC-passed conductor, then taps intact specimens.
            SimCore vib;
            assert(vib.load_json(link_save) && !vib.vibration_installed());
            assert(!vib.run_research_question("lot-second","install_vibration").accepted && vib.save_json()==link_save);
            assert(vib.seat_campaign_crusher("lot-second"));
            const auto e0=vib.stored_energy_j();
            assert(vib.run_research_question("lot-second","install_vibration").accepted);
            assert(vib.vibration_installed() && vib.stored_energy_j()==e0-vibration_install_j && vib.inventory_kg(campaign_link_lot("lot-second"))==0);
            assert(!vib.run_research_question("lot-second","install_xrf").accepted);
            const auto installed=vib.save_json();
            assert(vib.load_json(installed) && vib.save_json()==installed);
            auto reused=deserialize_save_game(installed);
            for(auto& r:reused.probes[0].specimen_provenance) if(r.vibration_install_tick) r.xrf_install_tick=r.vibration_install_tick;
            assert(!vib.load_json(serialize_save_game(reused)) && vib.save_json()==installed);
            // Melted, refined and fractured lots are refused with a reason.
            assert(vib.tap_test_blocker("lot-second")=="Melted specimens no longer ring as recovered");
            assert(vib.tap_test_blocker("unknown-lot")=="Fractured specimens cannot be tap-tested");
            // An intact receipt: forge a tap on a fresh copy to check the save rules.
            auto forged=deserialize_save_game(installed);
            for(auto& r:forged.probes[0].specimen_provenance) if(r.lot_id=="unknown-lot") r.tap_test_tick=forged.simulation_tick;
            assert(!vib.load_json(serialize_save_game(forged)) && vib.save_json()==installed);
            auto early=deserialize_save_game(installed);
            for(auto& r:early.probes[0].specimen_provenance) if(r.vibration_install_tick) r.tap_test_tick=*r.vibration_install_tick-1;
            assert(!vib.load_json(serialize_save_game(early)) && vib.save_json()==installed);
            // A real tap on a freshly delivered intact specimen.
            vib.release_campaign_crusher();
            vib.detach_tool(arm);  // the earlier conductor route left the tool fitted
            assert(vib.set_joint_targets(arm,0,0,0) && vib.advance_ticks(10000000));
            const auto third=vib.arm_points(arm).at(2);
            assert(vib.add_specimen("third-tap",third.x,third.y,third.z,.05,"lot-tap",.2));
            assert(vib.grasp_specimen(arm,"third-tap"));
            auto tap_path=vib.plan_specimen_delivery(arm);
            assert(tap_path && !tap_path->empty());
            for (const auto& a:*tap_path) { assert(vib.set_joint_targets(arm,a.shoulder_degrees,a.elbow_degrees,a.wrist_degrees)); assert(vib.advance_ticks(10000000)); }
            assert(vib.deliver_specimen(arm));
            const auto blk=vib.tap_test_blocker("lot-tap");
            if(!blk.empty()) std::printf("tap blocker: %s\n",blk.c_str());
            assert(blk.empty());
            const auto e1=vib.stored_energy_j();
            assert(vib.run_research_question("lot-tap","tap_test").accepted);
            assert(std::abs(vib.stored_energy_j()-(e1-tap_test_j))<1e-6 && vib.specimen_provenance("lot-tap")->tap_test_tick);
            assert(!vib.run_research_question("lot-tap","tap_test").accepted);
            const auto tapped=vib.save_json();
            assert(vib.load_json(tapped) && vib.save_json()==tapped);
            // Q follows hidden toughness: a 1000 N source rings clearer than a 350 N one.
            for (const char* id:{"a","b","c","d","e","f","g","h"}) {
                const int q=tap_quality_v1(id);
                const double f=tap_frequency_hz_v1(id);
                assert(q>=3 && q<=52 && f>=1500 && f<=6000 && q==tap_quality_v1(id));
                assert(std::abs(q-(5.0+45.0*std::clamp((campaign_fracture_threshold_v1(id)-350.0)/650.0,0.0,1.0)))<=2.5);
            }
            std::printf("VIBRATION_NATIVE_PASS\n");
        }
        // Classifier consumes an independently earned QC-passed part, not raw material.
        SimCore xrf;
        assert(xrf.load_json(link_save));
        assert(!xrf.xrf_installed());
        const auto xrf_before=xrf.save_json();
        assert(!xrf.run_research_question("lot-second","install_xrf").accepted && xrf.save_json()==xrf_before);
        assert(xrf.seat_campaign_crusher("lot-second"));
        const auto xrf_energy=xrf.stored_energy_j();
        assert(xrf.run_research_question("lot-second","install_xrf").accepted);
        assert(xrf.xrf_installed() && xrf.stored_energy_j()==xrf_energy-xrf_install_j);
        assert(xrf.inventory_kg(campaign_link_lot("lot-second"))==0);
        const auto xrf_saved=xrf.save_json();
        assert(xrf.load_json(xrf_saved) && xrf.save_json()==xrf_saved);
        assert(!xrf.run_research_question("lot-second","install_xrf").accepted && xrf.save_json()==xrf_saved);
        auto reused_xrf=deserialize_save_game(xrf_saved);
        for(auto& r:reused_xrf.probes[0].specimen_provenance) if(r.xrf_install_tick) r.fragment_screen_install_tick=r.xrf_install_tick;
        assert(!xrf.load_json(serialize_save_game(reused_xrf)) && xrf.save_json()==xrf_saved);
        assert(!xrf.xrf_calibrated());
        assert(!xrf.run_research_question("unknown-lot","calibrate_xrf").accepted && xrf.save_json()==xrf_saved);
        assert(xrf.allocate_power(0,0));
        const auto xrf_dark=xrf.save_json();
        assert(!xrf.run_research_question("lot-second","calibrate_xrf").accepted && xrf.save_json()==xrf_dark);
        assert(xrf.load_json(xrf_saved));
        const auto xrf_reference_energy=xrf.stored_energy_j();
        assert(xrf.run_research_question("lot-second","calibrate_xrf").accepted);
        assert(xrf.xrf_calibrated() && xrf.stored_energy_j()==xrf_reference_energy-xrf_calibration_j);
        const auto xrf_checked=xrf.save_json();
        assert(xrf.load_json(xrf_checked) && xrf.save_json()==xrf_checked);
        assert(!xrf.run_research_question("lot-second","calibrate_xrf").accepted && xrf.save_json()==xrf_checked);
        auto invalid_reference=deserialize_save_game(xrf_checked);
        for(auto& r:invalid_reference.probes[0].specimen_provenance) if(r.xrf_calibration_tick) r.xrf_install_tick.reset();
        assert(!xrf.load_json(serialize_save_game(invalid_reference)) && xrf.save_json()==xrf_checked);
        assert(xrf.load_json(xrf_saved));
        assert(!xrf.run_research_question("unknown-lot","scan_xrf").accepted && xrf.save_json()==xrf_saved);
        assert(xrf.load_json(xrf_checked));
        assert(!xrf.run_research_question("lot-second","scan_xrf").accepted && xrf.save_json()==xrf_checked);
        const auto scan_energy=xrf.stored_energy_j(),scan_mass=xrf.storage_used_kg();
        assert(xrf.run_research_question("unknown-lot","scan_xrf").accepted);
        assert(xrf.stored_energy_j()==scan_energy-xrf_scan_j && xrf.storage_used_kg()==scan_mass);
        const auto scanned=xrf.save_json();
        assert(xrf.specimen_provenance("unknown-lot")->xrf_scan_fragments);
        assert(xrf.load_json(scanned) && xrf.save_json()==scanned);
        assert(!xrf.run_research_question("unknown-lot","scan_xrf").accepted && xrf.save_json()==scanned);
        auto bad_scan=deserialize_save_game(scanned);
        for(auto& r:bad_scan.probes[0].specimen_provenance) if(r.xrf_calibration_tick) r.xrf_calibration_tick.reset();
        assert(!xrf.load_json(serialize_save_game(bad_scan)) && xrf.save_json()==scanned);
        assert(xrf.specimen_provenance("unknown-lot")->xrf_scan_model_version==2);
        const auto extended=xrf_counts_v2(xrf.specimen_provenance("unknown-lot")->source_body_id);
        const auto counts=xrf_counts_v1(xrf.specimen_provenance("unknown-lot")->source_body_id);
        assert(extended[2]==counts[0] && extended[4]==counts[1] && extended[5]==counts[2]);
        for(auto n:extended) assert(n>=0 && n<=1000);
        auto legacy=deserialize_save_game(scanned);
        for(auto& r:legacy.probes[0].specimen_provenance) if(r.xrf_scan_tick) r.xrf_scan_model_version=1;
        const auto legacy_json=serialize_save_game(legacy);
        assert(xrf.load_json(legacy_json) && xrf.save_json()==legacy_json);
        assert(xrf.specimen_provenance("unknown-lot")->xrf_scan_model_version==1);
        assert(xrf.load_json(scanned) && xrf.save_json()==scanned);
        auto duplicate_scan=scanned;
        const auto key=duplicate_scan.find("\"xrf_scan_v2\"");
        assert(key!=std::string::npos);
        const auto end=duplicate_scan.find('}',key);
        auto duplicate=duplicate_scan.substr(key,end-key+1);
        duplicate.replace(0,std::string("\"xrf_scan_v2\"").size(),"\"xrf_scan_v1\"");
        duplicate_scan.insert(end+1,","+duplicate);
        assert(!xrf.load_json(duplicate_scan) && xrf.save_json()==scanned);
        std::printf("XRF_V2_NATIVE_PASS Ti=%d Mn=%d Ni=%d\n",extended[0],extended[1],extended[3]);
        std::printf("XRF_SCAN_NATIVE_PASS Fe=%d Cu=%d Zn=%d\n",counts[0],counts[1],counts[2]);
        std::printf("XRF_REFERENCE_NATIVE_PASS\n");
        std::printf("XRF_INSTALL_NATIVE_PASS\n");
        SimCore screen;
        assert(screen.load_json(link_save));
        assert(screen.inventory_kg(campaign_fragment_lot("unknown-lot"))==.42);
        const auto before_screen=screen.save_json();
        assert(!screen.run_research_question("unknown-lot","fragments").accepted);
        assert(!screen.run_research_question("lot-second","install_fragment_screen").accepted);
        assert(screen.save_json()==before_screen);
        assert(screen.seat_campaign_crusher("lot-second"));
        assert(screen.allocate_power(0,0));
        const auto install_reserve=screen.stored_energy_j();
        assert(!screen.run_research_question("lot-second","install_fragment_screen").accepted);
        assert(screen.stored_energy_j()==install_reserve && !screen.fragment_screen_installed());
        assert(screen.allocate_power(0,50));
        assert(screen.run_research_question("lot-second","install_fragment_screen").accepted);
        assert(screen.fragment_screen_installed() && screen.stored_energy_j()==install_reserve-fragment_screen_install_j);
        assert(screen.inventory_kg(campaign_link_lot("lot-second"))==0);
        assert(screen.campaign_crusher_lot().empty());
        assert(!screen.run_research_question("lot-second","install_metrology").accepted);
        assert(!screen.run_research_question("lot-second","install_fragment_screen").accepted);
        const auto before_sort=screen.save_json();
        assert(!before_sort.empty() && screen.load_json(before_sort));
        const auto sort_reserve=screen.stored_energy_j();
        const auto sort_mass=screen.storage_used_kg();
        assert(screen.run_research_question("unknown-lot","fragments").accepted);
        const auto classified=screen.specimen_provenance("unknown-lot")->fragment_screen;
        assert(classified && classified->feed_kg==.42 && classified->fine_kg>0 && classified->fine_kg<.42);
        assert(screen.inventory_kg(campaign_fragment_lot("unknown-lot"))==0);
        assert(screen.inventory_kg(fragment_fine_lot("unknown-lot"))==classified->fine_kg);
        assert(screen.inventory_kg(fragment_coarse_lot("unknown-lot"))==.42-classified->fine_kg);
        assert(std::abs(screen.storage_used_kg()-sort_mass)<1e-9);
        assert(screen.stored_energy_j()==sort_reserve-fragment_screen_test_j);
        assert(!screen.add_specimen("fake-screen",0,0,0,.06,fragment_fine_lot("unknown-lot"),.1));
        const auto sorted=screen.save_json();
        assert(!sorted.empty() && screen.load_json(sorted) && screen.save_json()==sorted);
        assert(!screen.run_research_question("unknown-lot","fragments").accepted && screen.save_json()==sorted);
        const auto electrical_before=screen.save_json();
        assert(!screen.specimen_provenance("unknown-lot")->fraction_electrical[0]);
        assert(!screen.specimen_provenance("unknown-lot")->fraction_electrical[1]);
        assert(screen.allocate_power(0,0));
        const auto dark=screen.save_json();
        assert(!screen.run_research_question("unknown-lot","fine_electrical").accepted && screen.save_json()==dark);
        assert(screen.load_json(electrical_before));
        const auto fraction_energy=screen.stored_energy_j();
        const auto fraction_mass=screen.storage_used_kg();
        assert(screen.run_research_question("unknown-lot","fine_electrical").accepted);
        assert(screen.specimen_provenance("unknown-lot")->fraction_electrical[0]);
        assert(!screen.specimen_provenance("unknown-lot")->fraction_electrical[1]);
        assert(screen.stored_energy_j()==fraction_energy-fraction_electrical_energy_j);
        assert(screen.run_research_question("unknown-lot","coarse_electrical").accepted);
        const auto measured_fractions=screen.save_json();
        assert(screen.stored_energy_j()==fraction_energy-2*fraction_electrical_energy_j && screen.storage_used_kg()==fraction_mass);
        assert(!screen.run_research_question("unknown-lot","fine_electrical").accepted && screen.save_json()==measured_fractions);
        assert(screen.load_json(measured_fractions) && screen.save_json()==measured_fractions);
        auto bad_fraction=deserialize_save_game(measured_fractions);
        for(auto& r:bad_fraction.probes[0].specimen_provenance) if(r.fraction_electrical[0]) r.fraction_electrical[0]->resistance_ohm+=1;
        assert(!screen.load_json(serialize_save_game(bad_fraction)) && screen.save_json()==measured_fractions);
        bad_fraction=deserialize_save_game(measured_fractions);
        for(auto& r:bad_fraction.probes[0].specimen_provenance) if(r.fraction_electrical[1]) r.fraction_electrical[1]->tick=r.fragment_screen->tick-1;
        assert(!screen.load_json(serialize_save_game(bad_fraction)) && screen.save_json()==measured_fractions);
        std::printf("FRACTION_ELECTRICAL_NATIVE_PASS fine_ohm=%.3f coarse_ohm=%.3f\n",screen.specimen_provenance("unknown-lot")->fraction_electrical[0]->resistance_ohm,screen.specimen_provenance("unknown-lot")->fraction_electrical[1]->resistance_ohm);
        assert(!screen.specimen_provenance("unknown-lot")->fraction_thermal[0]);
        assert(!screen.specimen_provenance("unknown-lot")->fraction_thermal[1]);
        const auto heat_before=screen.stored_energy_j();
        assert(screen.run_research_question("unknown-lot","fine_thermal").accepted);
        assert(screen.specimen_provenance("unknown-lot")->fraction_thermal[0]);
        assert(!screen.specimen_provenance("unknown-lot")->fraction_thermal[1]);
        assert(screen.run_research_question("unknown-lot","coarse_thermal").accepted);
        const auto heated=screen.save_json();
        assert(screen.stored_energy_j()==heat_before-2*fraction_thermal_energy_j && screen.storage_used_kg()==fraction_mass);
        assert(!screen.run_research_question("unknown-lot","fine_thermal").accepted && screen.save_json()==heated);
        assert(screen.load_json(heated) && screen.save_json()==heated);
        auto forged_heat=deserialize_save_game(heated);
        for(auto& r:forged_heat.probes[0].specimen_provenance) if(r.fraction_thermal[0]) r.fraction_thermal[0]->rise_k+=0.01;
        assert(!screen.load_json(serialize_save_game(forged_heat)) && screen.save_json()==heated);
        assert(screen.allocate_power(0,0));
        assert(screen.load_json(sorted));
        assert(screen.allocate_power(0,0));
        const auto cold=screen.save_json();
        assert(!screen.run_research_question("unknown-lot","coarse_thermal").accepted && screen.save_json()==cold);
        assert(screen.load_json(heated));
        const auto compact_energy=screen.stored_energy_j();
        assert(screen.run_research_question("unknown-lot","compact_coarse").accepted);
        assert(screen.inventory_kg(fragment_coarse_lot("unknown-lot"))==0);
        assert(screen.inventory_kg(fraction_coupon_lot("unknown-lot",true))==.42-classified->fine_kg);
        assert(screen.inventory_kg(fragment_fine_lot("unknown-lot"))==classified->fine_kg);
        assert(screen.storage_used_kg()==fraction_mass && screen.stored_energy_j()==compact_energy-fraction_compact_energy_j);
        const auto compacted=screen.save_json();
        assert(screen.load_json(compacted) && screen.save_json()==compacted);
        assert(!screen.run_research_question("unknown-lot","compact_coarse").accepted && screen.save_json()==compacted);
        assert(!screen.specimen_provenance("unknown-lot")->coupon_electrical[1]);
        assert(!screen.run_research_question("unknown-lot","fine_coupon_electrical").accepted && screen.save_json()==compacted);
        const auto coupon_energy=screen.stored_energy_j();
        assert(screen.allocate_power(0,0));
        const auto unpowered=screen.save_json();
        assert(!screen.run_research_question("unknown-lot","coarse_coupon_electrical").accepted && screen.save_json()==unpowered);
        assert(screen.load_json(compacted));
        assert(screen.run_research_question("unknown-lot","coarse_coupon_electrical").accepted);
        assert(screen.stored_energy_j()==coupon_energy-coupon_electrical_energy_j && screen.storage_used_kg()==fraction_mass);
        const auto tested_coupon=screen.save_json();
        assert(screen.load_json(tested_coupon) && screen.save_json()==tested_coupon);
        assert(!screen.run_research_question("unknown-lot","coarse_coupon_electrical").accepted && screen.save_json()==tested_coupon);
        auto bad_measurement=deserialize_save_game(tested_coupon);
        for(auto& r:bad_measurement.probes[0].specimen_provenance) if(r.coupon_electrical[1]) r.coupon_electrical[1]->resistance_ohm+=1;
        assert(!screen.load_json(serialize_save_game(bad_measurement)) && screen.save_json()==tested_coupon);
        assert(screen.run_research_question("unknown-lot","compact_fine").accepted);
        assert(screen.run_research_question("unknown-lot","fine_coupon_electrical").accepted);
        assert(screen.storage_used_kg()==fraction_mass && screen.stored_energy_j()==coupon_energy-2*coupon_electrical_energy_j-fraction_compact_energy_j);
        const auto tested_both=screen.save_json();
        assert(screen.load_json(tested_both) && screen.save_json()==tested_both);
        auto premature=deserialize_save_game(tested_both);
        for(auto& r:premature.probes[0].specimen_provenance) if(r.coupon_electrical[0]) r.coupon_electrical[0]->tick=*r.fraction_compact_tick[0]-1;
        assert(!screen.load_json(serialize_save_game(premature)) && screen.save_json()==tested_both);
        std::printf("COUPON_ELECTRICAL_NATIVE_PASS fine_ohm=%.3f coarse_ohm=%.3f\n",screen.specimen_provenance("unknown-lot")->coupon_electrical[0]->resistance_ohm,screen.specimen_provenance("unknown-lot")->coupon_electrical[1]->resistance_ohm);
        assert(screen.load_json(compacted));
        auto bad_coupon=deserialize_save_game(compacted);
        bad_coupon.probes[0].probe.material_inventory_kg[fraction_coupon_lot("unknown-lot",true)]+=.01;
        assert(!screen.load_json(serialize_save_game(bad_coupon)) && screen.save_json()==compacted);
        assert(screen.load_json(sorted));
        assert(!screen.run_research_question("unknown-lot","compact_fine").accepted && screen.save_json()==sorted);
        assert(screen.load_json(heated));
        std::printf("FRACTION_COMPACTION_NATIVE_PASS\n");
        std::printf("FRACTION_THERMAL_NATIVE_PASS fine_k=%.6f coarse_k=%.6f\n",screen.specimen_provenance("unknown-lot")->fraction_thermal[0]->rise_k,screen.specimen_provenance("unknown-lot")->fraction_thermal[1]->rise_k);
        assert(screen.load_json(sorted));
        auto invalid_screen=deserialize_save_game(sorted);
        for(auto& r:invalid_screen.probes[0].specimen_provenance) r.fragment_screen_install_tick.reset();
        assert(!screen.load_json(serialize_save_game(invalid_screen)) && screen.save_json()==sorted);
        invalid_screen=deserialize_save_game(sorted);
        for(auto& r:invalid_screen.probes[0].specimen_provenance) if(r.fragment_screen) r.fragment_screen->fine_kg+=.01;
        assert(!screen.load_json(serialize_save_game(invalid_screen)) && screen.save_json()==sorted);
        invalid_screen=deserialize_save_game(sorted);
        invalid_screen.probes[0].probe.material_inventory_kg[fragment_coarse_lot("unknown-lot")]+=.01;
        assert(!screen.load_json(serialize_save_game(invalid_screen)) && screen.save_json()==sorted);
        std::printf("FRAGMENT_SCREEN_NATIVE_PASS fine_kg=%.6f coarse_kg=%.6f\n",classified->fine_kg,.42-classified->fine_kg);
        auto bad_link=deserialize_save_game(link_save);
        for(auto& r:bad_link.probes[0].specimen_provenance) if(!r.link_stages.empty()) r.link_stages[2].measurement=99;
        assert(!electrical_component.load_json(serialize_save_game(bad_link)) && electrical_component.save_json()==link_save);
        auto orphan_link=deserialize_save_game(link_save);
        for(auto& r:orphan_link.probes[0].specimen_provenance) r.link_stages.clear();
        assert(!electrical_component.load_json(serialize_save_game(orphan_link)) && electrical_component.save_json()==link_save);
        electrical_component.enable_fix_it(true);
        assert(electrical_component.advance_ticks(30000000));
        assert(electrical_component.inventory_kg(campaign_link_lot("lot-second"))==balance.retained_kg());
        // Test-only opening energy checkpoint: the precursor was physically
        // earned above, then the opening bus is selected for the integration test.
        auto solar_checkpoint=deserialize_save_game(link_save);
        auto& opening=solar_checkpoint.probes[0].probe;
        opening.awakening_fragment_v1=true;
        opening.energy_generation_w=0;
        opening.energy_capacity_j=120000;
        opening.stored_energy_j=24000;
        opening.power_allocated_propulsion_w=0;
        SimCore solar;
        assert(solar.load_json(serialize_save_game(solar_checkpoint)));
        assert(solar.collector_peak()==0 && !solar.run_research_question("lot-second","install_collector").accepted);
        assert(!solar.add_specimen("fake-collector",0,0,0,.06,campaign_solar_lot("lot-second"),.1));
        assert(solar.seat_campaign_crusher("lot-second"));
        assert(solar.run_research_question("lot-second","qualify_pv").accepted);
        assert(solar.advance_ticks(250000) && solar.tray_job() && solar.save_json().empty());
        assert(solar.allocate_power(0,0) && solar.advance_ticks(1000000));
        assert(!solar.tray_job() && solar.specimen_provenance("lot-second")->solar_stages.empty());
        assert(solar.inventory_kg(campaign_link_lot("lot-second"))==balance.retained_kg());
        assert(solar.allocate_power(0,50));
        for(int stage=0;stage<4;++stage) {
            assert(solar.seat_campaign_crusher("lot-second"));
            bool found_work=false;
            for (const auto& q:solar.research_questions("lot-second")) if (q.id==collector_questions[stage]) {
                found_work=true;
                assert(solar.research_work_j("lot-second",q)==collector_work_j[stage]);
            }
            assert(found_work);
            assert(solar.run_research_question("lot-second",collector_questions[stage]).accepted);
            assert(solar.advance_ticks(5000000) && !solar.tray_job());
            const auto r=solar.specimen_provenance("lot-second");
            assert(r->solar_stages.size()==static_cast<std::size_t>(stage+1) && r->solar_stages.back().energy_j==collector_work_j[stage]);
            assert(solar.inventory_kg(campaign_link_lot("lot-second"))==(stage==0?balance.retained_kg():0));
            assert(solar.inventory_kg(campaign_solar_lot("lot-second"))==(stage==1||stage==2?balance.retained_kg():0));
            assert(solar.inventory_kg(campaign_residue_lot("lot-second"))==balance.reject_kg());
            assert((solar.collector_peak()>0)==(stage==3));
            const auto save=solar.save_json();
            assert(!save.empty() && solar.load_json(save) && solar.save_json()==save);
        }
        const double peak=solar.collector_peak();
        assert(std::abs(peak-3.92931)<1e-8);
        assert(!solar.run_research_question("lot-second","install_collector").accepted);
        // Opening solar array: one of three mounts used; a second lot can add another.
        assert(solar.installed_collector_count()==1 && solar.collector_peak()==peak);
        // One installed when a collector was rated as a single coupon gives its full power after loading.
        {
            auto older=deserialize_save_game(solar.save_json());
            older.probes[0].probe.awakening_collector_peak_w/=collector_coupons;
            SimCore updated;
            assert(updated.load_json(serialize_save_game(older)) && updated.collector_peak()==peak);
        }
        auto solar_saved=solar.save_json();
        auto invalid_solar=deserialize_save_game(solar_saved);
        invalid_solar.probes[0].probe.awakening_collector_peak_w+=1;
        assert(!solar.load_json(serialize_save_game(invalid_solar)) && solar.save_json()==solar_saved);
        invalid_solar=deserialize_save_game(solar_saved);
        for(auto& r:invalid_solar.probes[0].specimen_provenance) if(!r.solar_stages.empty()) r.solar_stages[2].measurement=0;
        assert(!solar.load_json(serialize_save_game(invalid_solar)) && solar.save_json()==solar_saved);
        for(int i:{0,2,3}) assert(solar.allocate_power(i,0));
        // Advance to peak light then compare a single actual native bus step.
        auto solar_phase=solar.tick()%kAwakeningLightPeriodTicks;
        assert(solar.advance_ticks(kAwakeningLightPeriodTicks-solar_phase));
        const auto reserve=solar.stored_energy_j();
        assert(solar.advance_ticks(SimCore::kFixedStepTicks));
        const double dt=double(SimCore::kFixedStepTicks)/SimulationClock::TicksPerSecond;
        assert(std::abs(solar.stored_energy_j()-reserve-solar.solar_readout().generation_w*dt)<1e-8);
        assert(solar.solar_readout().generation_w>50.0);
        assert(solar.advance_ticks(200000000) && solar.solar_readout().generation_w==0);
        std::printf("COLLECTOR_NATIVE_PASS peak_w=%.5f\n",peak);
        SimCore drive;
        assert(drive.load_json(serialize_save_game(solar_checkpoint)));
        assert(!drive.start_ground_trial(1) && !drive.set_velocity(1,0,0));
        assert(drive.seat_campaign_crusher("lot-second"));
        assert(!drive.run_research_question("lot-second","install_drive").accepted);
        bool drive_work_found=false, install_work_found=false;
        for (const auto& q:drive.research_questions("lot-second")) {
            if (q.id=="qualify_drive") {
                drive_work_found=true;
                assert(drive.research_work_j("lot-second",q)==drive_test_j);
            }
            if(q.id=="install_drive") {
                install_work_found=true;
                assert(drive.research_work_j("lot-second",q)==drive_install_j);
            }
        }
        assert(drive_work_found && install_work_found);
        assert(drive.run_research_question("lot-second","qualify_drive").accepted);
        assert(drive.advance_ticks(2000000));
        assert(drive.specimen_provenance("lot-second")->drive_test->measurement==182);
        assert(drive.drive_force()==0 && !drive.start_ground_trial(1));
        assert(drive.seat_campaign_crusher("lot-second"));
        assert(drive.run_research_question("lot-second","install_drive").accepted);
        assert(drive.advance_ticks(1000000));
        assert(drive.allocate_power(0,0) && drive.advance_ticks(1000000));
        assert(!drive.tray_job() && drive.drive_force()==0 && drive.inventory_kg(campaign_link_lot("lot-second"))==balance.retained_kg());
        assert(drive.allocate_power(0,50) && drive.seat_campaign_crusher("lot-second"));
        assert(drive.run_research_question("lot-second","install_drive").accepted);
        assert(drive.advance_ticks(5000000) && drive.drive_force()==182);
        assert(drive.inventory_kg(campaign_link_lot("lot-second"))==0 && !drive.start_ground_trial(1));
        assert(drive.detach_tool(0)); for(int arm:{0,1}) if(drive.arm_info(arm).deployed) assert(drive.toggle_arm(arm)); assert(drive.advance_ticks(10000000));
        const auto drive_installed=drive.save_json();
        assert(!drive_installed.empty() && drive.load_json(drive_installed) && drive.save_json()==drive_installed);
        assert(!drive.set_velocity(1,0,0) && !drive.adjust_attitude(1,0,0) && !drive.allocate_power(1,1));
        const auto energy_before_trial=drive.stored_energy_j();
        const auto position_before_trial=drive.position();
        std::fprintf(stderr,"Trial blocker: %s\\n",drive.ground_trial_blocker().c_str()); assert(!drive.start_ground_trial(0) && drive.start_ground_trial(1));
        assert(drive.stored_energy_j()==energy_before_trial-ground_trial_j);
        assert(drive.save_json().empty() && !drive.load_json(drive_installed) && !drive.toggle_arm(0));
        assert(drive.advance_ticks(5000000) && !drive.ground_trial_active());
        const auto distance=drive.position().x-position_before_trial.x;
        assert(distance>0.10 && distance<0.21 && drive.velocity().x==0);
        assert(drive.position().y==position_before_trial.y && drive.position().z==position_before_trial.z);
        // José targeted pulse: same 400 J prepaid cost, deterministic brake at the stop point.
        {
            const auto targeted_energy=drive.stored_energy_j();
            const double aim=drive.position().x-0.06;
            assert(!drive.start_ground_trial_to(std::nan("")) && !drive.start_ground_trial_to(drive.position().x+0.004));
            assert(drive.start_ground_trial_to(aim) && drive.ground_trial_targeted());
            assert(drive.stored_energy_j()==targeted_energy-ground_trial_j && drive.save_json().empty());
            assert(drive.advance_ticks(5000000) && !drive.ground_trial_active() && !drive.ground_trial_targeted());
            assert(std::abs(drive.position().x-aim)<=0.0075 && drive.velocity().x==0);
            assert(drive.position().y==position_before_trial.y && drive.position().z==position_before_trial.z);
        }
        assert(drive.start_ground_trial(-1) && drive.advance_ticks(500000));
        assert(drive.allocate_power(0,0) && drive.advance_ticks(1000000) && !drive.ground_trial_active());
        assert(drive.velocity().x==0 && !drive.start_ground_trial(1));
        const auto driven=drive.save_json();
        assert(!driven.empty() && drive.load_json(driven) && drive.save_json()==driven);
        auto forged_drive=deserialize_save_game(driven);
        forged_drive.probes[0].probe.awakening_drive_force_n=183;
        assert(!drive.load_json(serialize_save_game(forged_drive)) && drive.save_json()==driven);
        std::printf("GROUND_DRIVE_NATIVE_PASS force_n=182 displacement_m=%.5f\n",distance);
        // Turning on the spot: same prepaid 400 J, heading saved, drive follows the heading.
        {
            SimCore turn; assert(turn.load_json(drive_installed));
            const auto o=turn.position();
            assert(turn.squared_up() && !turn.start_ground_turn(0) && !turn.start_ground_turn_to(std::nan("")) && !turn.start_ground_turn_to(0.0));
            const auto before=turn.stored_energy_j();
            assert(turn.start_ground_turn(1) && turn.ground_turn_active());
            assert(turn.stored_energy_j()==before-ground_trial_j && turn.save_json().empty() && !turn.load_json(drive_installed));
            assert(!turn.start_ground_trial(1) && !turn.start_ground_turn(-1));
            assert(turn.advance_ticks(7000000) && !turn.ground_turn_active() && turn.velocity().x==0);
            const double pulse=turn.heading_degrees();
            assert(pulse>5.0 && pulse<=15.0+1e-9 && !turn.squared_up());
            assert(turn.position().x==o.x && turn.position().y==o.y && turn.position().z==o.z);
            const auto turned=turn.save_json();
            assert(!turned.empty() && turn.load_json(turned) && turn.save_json()==turned && turn.heading_degrees()==pulse);
            // Forward now carries it to the right as well; never up or down.
            assert(turn.start_ground_trial(1) && turn.advance_ticks(5000000));
            const double dx=turn.position().x-o.x,dy=turn.position().y-o.y;
            assert(dy>0 && std::abs(std::atan2(dy,dx)*180.0/std::numbers::pi-pulse)<1e-6 && turn.position().z==o.z);
            assert(std::hypot(dx,dy)>0.10 && std::hypot(dx,dy)<0.21);
            // A pulse carries as far on any heading as it does on the drive line.
            for (double h=-175.0; h<180.0; h+=12.5) {
                SimCore any; assert(any.load_json(drive_installed));
                while (any.start_ground_turn_to(h)) assert(any.advance_ticks(7000000));
                assert(any.start_ground_trial(1) && any.advance_ticks(5000000));
                assert(std::abs(std::hypot(any.position().x-o.x,any.position().y-o.y)-distance)<1e-6);
            }
            // Left turn, brake part way: it stays where it stopped.
            assert(turn.start_ground_turn(-1) && turn.advance_ticks(2000000) && turn.stop_ground_trial());
            const double part=turn.heading_degrees();
            assert(part<pulse && turn.advance_ticks(3000000) && turn.heading_degrees()==part);
            // Losing sensor power stops a turn, exactly like a drive pulse.
            assert(turn.start_ground_turn(1) && turn.allocate_power(0,0) && turn.advance_ticks(1000000) && !turn.ground_turn_active());
            assert(turn.allocate_power(0,50));
            // Aimed turns reach a heading exactly, over as many pulses as it takes.
            int pulses=0;
            while (turn.start_ground_turn_to(90.0)) {assert(turn.advance_ticks(7000000)); assert(++pulses<20);}
            assert(std::abs(turn.heading_degrees()-90.0)<0.05);
            // Driving off the arm side of the spine stops at its edge, and the next pulse is refused unpaid.
            for (int i=0;i<20 && turn.start_ground_trial(-1);++i) assert(turn.advance_ticks(5000000));
            assert(turn.position().y<-0.2 && turn.position().y>=-0.25 && turn.last_ground_result().find("edge")!=std::string::npos);
            const auto unpaid=turn.stored_energy_j();
            assert(!turn.start_ground_trial(-1) && turn.stored_energy_j()==unpaid);
            // José's aimed pulses bring it back to the drive line, then square.
            for (int i=0;i<20 && turn.start_ground_trial_to(turn.position().x);++i) assert(turn.advance_ticks(5000000));
            assert(std::abs(turn.position().y)<=0.0050001);
            while (turn.start_ground_turn_to(0.0)) {assert(turn.advance_ticks(7000000)); assert(++pulses<40);}
            assert(turn.squared_up());
            std::printf("GROUND_TURN_NATIVE_PASS pulse_deg=%.3f pulses=%d\n",pulse,pulses);
            // The hull cannot swing through a registered body. Turning uses what is left of the
            // wreck (a 2.2 m fragment), not the canonical 15.8 m hull.
            SimCore wall; assert(wall.load_json(drive_installed));
            assert(wall.add_specimen("turn-far",o.x+6.55,o.y+1.95,o.z,0.40,"far-lot",0.1));
            assert(wall.add_specimen("turn-wall",o.x+0.09+0.77*1.415,o.y-0.20+0.638*1.415,o.z+0.2,0.40,"wall-lot",0.1));
            const auto stopped_j=wall.stored_energy_j();
            assert(wall.start_ground_turn(1) && wall.advance_ticks(7000000) && !wall.ground_turn_active());
            assert(wall.heading_degrees()<5.0 && wall.last_ground_result().find("turn-wall")!=std::string::npos);
            assert(wall.stored_energy_j()<stopped_j && !wall.start_ground_turn(1) && wall.start_ground_turn(-1));
        }
        // The ramp: hold to drive down the talus to the basin floor, roam, and climb back.
        {
            SimCore roam; assert(roam.load_json(drive_installed));
            const double dt=0.1;
            // Drives with the controls held until done() or the time runs out.
            const auto hold=[&](int throttle,int steer,double seconds,auto done) {
                for (double t=0; t<seconds && !done(); t+=dt) {
                    if (!roam.set_ground_drive(throttle,steer)) return false;
                    assert(roam.advance_ticks(100000));
                }
                const bool ok=done();
                roam.set_ground_drive(0,0);
                return ok;
            };
            const auto face=[&](double h) {
                for (int i=0;i<4000;++i) {
                    const double off=std::remainder(h-roam.heading_degrees(),360.0);
                    if (std::abs(off)<1.0) {roam.set_ground_drive(0,0); return true;}
                    if (!roam.set_ground_drive(0,off>0?1:-1) || !roam.advance_ticks(33334)) return false;
                }
                return false;
            };
            assert(!roam.set_ground_drive(2,0) && !roam.set_ground_drive(0,-2));
            // Hold and let go: it moves, uses energy with distance, and stops at once.
            const auto e0=roam.stored_energy_j();
            assert(hold(1,0,1.0,[&]{return false;})==false && !roam.ground_trial_active() && roam.velocity().x==0);
            const double crept=roam.position().x;
            assert(crept>0.01 && roam.stored_energy_j()<e0 && e0-roam.stored_energy_j()<400 && roam.position().z==0);
            // Dead-man: with no further commands it stops by itself, and saving works again.
            assert(roam.set_ground_drive(1,0) && roam.save_json().empty() && !roam.toggle_arm(0));
            assert(roam.advance_ticks(2000000) && !roam.ground_trial_active() && !roam.save_json().empty());
            {
                // The drive stops short of the rift, says what it is, and can back away.
                SimCore n; auto f=deserialize_save_game(drive_installed); auto& p=f.probes[0].probe;
                p.position_m={3.0,45.0+SimCore::rift_bend(3.0),-2.75}; p.attitude_degrees={90.0,0,0}; p.stored_energy_j=100000;
                assert(n.load_json(serialize_save_game(f)));
                n.allocate_power(0,50.0); n.allocate_power(2,25.0); n.advance_ticks(100000);
                for (int i=0;i<200 && n.position().y<46.0+SimCore::rift_bend(3.0) && n.set_ground_drive(1,0);++i) n.advance_ticks(100000);
                assert(n.position().y>45.9+SimCore::rift_bend(3.0) && n.position().y<=46.0+SimCore::rift_bend(3.0)+1e-9 && n.last_ground_result().starts_with("The rift"));
                assert(n.set_ground_drive(-1,0) && n.advance_ticks(500000) && n.rift_hop_m()>4.4 && n.rift_hop_m()<4.6);
            }
            // Off the ramp's width there is still no footing at the spine's edge.
            SimCore edge; assert(edge.load_json(drive_installed));
            for (int i=0;i<200;++i) if (edge.set_ground_drive(1,0)) assert(edge.advance_ticks(100000));
            assert(edge.position().x>1.3 && edge.set_ground_drive(0,0));
            while (edge.start_ground_turn_to(90.0)) assert(edge.advance_ticks(7000000));
            for (int i=0;i<200;++i) if (edge.set_ground_drive(1,0)) assert(edge.advance_ticks(100000));
            edge.set_ground_drive(0,0);
            assert(edge.position().y<=0.80 && edge.position().z==0 && edge.last_ground_result().find("ramp")!=std::string::npos);
            // Down the ramp: the height follows the ground at every step.
            assert(face(90.0) && std::abs(roam.position().x)<1.0);
            double last=roam.position().z,steepest=0;
            while (roam.position().y<11.5) {
                const double y=roam.position().y;
                assert(roam.set_ground_drive(1,0) && roam.advance_ticks(100000));
                const auto p=roam.position();
                assert(p.z<=last+1e-12 && p.y>y);
                steepest=std::max(steepest,(last-p.z)/(p.y-y));
                last=p.z;
            }
            assert(roam.set_ground_drive(0,0));
            assert(std::abs(roam.position().z+2.75)<1e-9 && steepest>0.28 && steepest<0.30);
            // The floor is a place: it saves and loads.
            const auto floor=roam.save_json();
            assert(!floor.empty() && roam.load_json(floor) && roam.save_json()==floor);
            // Cast parts at work: the belts run faster on open ground and the tender's jar holds more.
            {
                auto f=deserialize_save_game(floor); auto& p=f.probes[0]; auto clock=f.simulation_tick;
                for (auto& r:p.specimen_provenance) if (r.source_radius_m && r.mechanical_model_version) {r.drop_test_tick=std::max<std::int64_t>(1,r.delivery_tick); break;}
                for (const auto& sec:strip_sections) {const auto from=clock; clock+=static_cast<std::int64_t>(strip_seconds_v1(sec)*1e6)+1; p.flight_core_strips.push_back({sec.id,from,clock}); p.probe.mass_kg-=sec.mass_kg;}
                p.opening_structures.push_back({kSunFurnaceId,"furnace",clock,0.0,{}});
                p.static_bodies.push_back({kSunFurnaceId,{17.0,36.5,-3.50},SimCore::kFurnaceHearthM,std::string("furnace:")+kSunFurnaceId,0.0});
                p.static_bodies.push_back({kSunFurnaceDishId,{17.0,34.6,-2.40},SimCore::kFurnaceDishM,"furnace-dish",0.0});
                p.salvage.taken_kg={{"debris-shield",18.0}};
                for (int i=0;i<3;++i) {
                    SalvageMelt m{6.0,clock,-1};
                    clock+=static_cast<std::int64_t>((salvage_melt_seconds_left(m,clock)+5.0)*1e6); m.taken_tick=clock; p.salvage.melts.push_back(m);
                }
                f.simulation_tick=clock; p.probe.position_m={0.0,24.0,-2.75}; p.probe.attitude_degrees={0,0,0}; p.probe.stored_energy_j=60000; p.probe.velocity_mps={0,0,0};
                const auto fastest=[&](const SaveGameV1& g){
                    SimCore d; if (!d.load_json(serialize_save_game(g))) {std::fprintf(stderr,"WHEELS save refused\n"); (void)deserialize_save_game(serialize_save_game(g)); std::abort();}
                    for (int arm:{0,1}) if (d.arm_info(arm).tool_attached) assert(d.detach_tool(arm));
                    for (int arm:{0,1}) if (d.arm_info(arm).deployment_fraction!=0 && !d.arm_info(arm).stowing) assert(d.toggle_arm(arm));
                    assert(d.allocate_power(0,50.0) && d.allocate_power(2,25.0));
                    for (int i=0;i<4000 && (d.arm_info(0).deployment_fraction!=0 || d.arm_info(1).deployment_fraction!=0);++i) assert(d.advance_ticks(100000));
                    double top=0.0;
                    for (int i=0;i<150;++i) {
                        if (!d.set_ground_drive(1,0)) {std::fprintf(stderr,"WHEELS %s %s\n",d.ground_trial_blocker().c_str(),d.last_ground_result().c_str()); std::abort();}
                        assert(d.advance_ticks(100000)); top=std::max(top,std::hypot(d.velocity().x,d.velocity().y));
                    }
                    return top;
                };
                const double bare=fastest(f);
                p.salvage.parts={{"road-wheels",clock},{"gas-bottle",clock}};
                const double wheels=fastest(f);
                SimCore d; assert(d.load_json(serialize_save_game(f)) && d.tender_jar_max_kg()==gas_bottle_jar_kg);
                if (std::abs(bare-0.75)>1e-6 || std::abs(wheels-road_wheels_max_mps)>1e-6) {std::fprintf(stderr,"WHEELS %.3f %.3f\n",bare,wheels); std::abort();}
                // The launch: refused until tank, nozzle and gas are there, flown once, never saved.
                {
                    auto g=f; auto& q=g.probes[0];
                    SimCore go; assert(go.load_json(serialize_save_game(g)));
                    std::printf("DEPARTURE_WAITS %s | %s\n",go.departure_blocker().c_str(),go.installed_thruster()?"thruster":"no thruster");
                    assert(!go.departure_blocker().empty() && !go.start_departure() && !go.departure());
                    (void)q;
                }
                // The fan array adds its own rating beside the collectors', and only once it is cast.
                {
                    auto g=f; g.probes[0].salvage.parts={{"fan-array",clock}}; g.probes[0].probe.awakening_fan_peak_w=fan_array_peak_w;
                    SimCore with,without; assert(with.load_json(serialize_save_game(g)));
                    g.probes[0].salvage.parts.clear();
                    bool refused=false; try {(void)deserialize_save_game(serialize_save_game(g));} catch(const std::exception&) {refused=true;}
                    assert(refused);
                    g.probes[0].probe.awakening_fan_peak_w=0; assert(without.load_json(serialize_save_game(g)));
                    g.probes[0].salvage.parts={{"fan-array",clock}};
                    refused=false; try {(void)deserialize_save_game(serialize_save_game(g));} catch(const std::exception&) {refused=true;}
                    assert(refused);
                    while (with.awakening_irradiance()<900) assert(with.advance_ticks(1000000) && without.advance_ticks(1000000));
                    const double a=with.stored_energy_j(),b=without.stored_energy_j();
                    assert(with.advance_ticks(1000000) && without.advance_ticks(1000000));
                    const double gain=(with.stored_energy_j()-a)-(without.stored_energy_j()-b);
                    if (gain<0.88*fan_array_peak_w || gain>1.001*fan_array_peak_w || with.fan_peak()!=fan_array_peak_w ||
                        std::abs(with.solar_readout().generation_w-without.solar_readout().generation_w-fan_array_peak_w*with.awakening_irradiance()/1000.0)>1e-9) {std::fprintf(stderr,"FAN %.3f\n",gain); std::abort();}
                    std::printf("FAN_ARRAY_NATIVE_PASS +%.1f W\n",gain);
                }
                std::printf("CAST_PARTS_NATIVE_PASS bare=%.2f wheels=%.2f m/s\n",bare,wheels);
            }
            // The arms work on the level floor; the probe cannot drive until they are stowed.
            assert(roam.toggle_arm(1) && roam.advance_ticks(4000000) && !roam.set_ground_drive(1,0));
            assert(roam.toggle_arm(1) && roam.advance_ticks(4000000));
            // Roam: a turn, a straight, and the 400 J pulses work here too.
            assert(face(0.0));
            const auto r0=roam.position(); const auto rj=roam.stored_energy_j();
            assert(hold(1,0,60,[&]{return roam.position().x>r0.x+5.0;}));
            assert(rj-roam.stored_energy_j()>1000 && rj-roam.stored_energy_j()<4000 && std::abs(roam.position().z+2.75)<1e-9);
            assert(roam.start_ground_trial(-1) && roam.advance_ticks(5000000) && !roam.ground_trial_active());
            // Steering while driving bends the path.
            const double h0=roam.heading_degrees();
            assert(hold(1,1,4,[&]{return false;})==false && roam.heading_degrees()>h0+10);
            // A rock on the floor stops it; the talus beside the ramp is refused.
            assert(face(0.0));
            assert(roam.add_specimen("floor-rock",roam.position().x+3.0,roam.position().y,-2.8,0.5,"rock-lot",0.1));
            for (int i=0;i<150;++i) {roam.set_ground_drive(1,0); assert(roam.advance_ticks(100000));}
            assert(roam.last_ground_result().find("floor-rock")!=std::string::npos);
            assert(roam.last_contact().normal_speed<0.8);
            assert(face(-90.0));
            for (int i=0;i<400;++i) {roam.set_ground_drive(1,0); assert(roam.advance_ticks(100000));}
            assert(roam.position().y>=6.4 && roam.position().y<6.6 && std::abs(roam.position().z+2.75)<1e-9);
            // A recharge at the edge of the talus, then: back out, line up on the foot of the ramp, climb, return to the drive line and square up.
            roam.set_ground_drive(0,0);
            auto charged=deserialize_save_game(roam.save_json());
            charged.probes[0].probe.stored_energy_j=100000;
            assert(roam.load_json(serialize_save_game(charged)));
            assert(hold(-1,0,60,[&]{return roam.position().y>12.0;}) && face(180.0));
            assert(hold(1,0,120,[&]{return roam.position().x<0.1;}) && face(-90.0));
            assert(hold(1,0,240,[&]{return roam.position().y<0.02;}));
            assert(std::abs(roam.position().z)<1e-9);
            for (int i=0;i<20 && roam.start_ground_trial_to(roam.position().x);++i) assert(roam.advance_ticks(5000000));
            while (roam.start_ground_turn_to(0.0)) assert(roam.advance_ticks(7000000));
            assert(roam.squared_up() && std::abs(roam.position().y)<=0.0050001);
            assert(roam.toggle_arm(1));
            std::printf("RAMP_NATIVE_PASS steepest=%.3f\n",steepest);
        }
        // Slice 5E: the aft rubble ridge stops the ground drive short of outcrop D.
        {
            SimCore ridge; assert(ridge.load_json(drive_installed));
            const auto o=ridge.position();
            assert(!ridge.add_opening_ridge("crash-ridge-aft",o.x-6.80,o.y,o.z-1.00,1.30));   // inside the tail
            assert(!ridge.add_opening_ridge("",o.x-6.80,o.y,o.z-2.79,1.30) && !ridge.add_opening_ridge("crash-ridge-aft",o.x-6.80,o.y,o.z-2.79,0.0));
            assert(ridge.add_opening_ridge("crash-ridge-aft",o.x-6.80,o.y,o.z-2.79,1.30));
            assert(!ridge.add_opening_ridge("crash-ridge-aft",o.x-6.80,o.y,o.z-2.79,1.30));     // duplicate
            double west=o.x; int pulses=0;
            // Every pulse the battery allows: the first meets the ridge, the rest only
            // press on it (the contact step settles a few micrometres deeper each time).
            for (; pulses<400 && ridge.start_ground_trial(-1); ++pulses) {
                assert(ridge.advance_ticks(5000000) && !ridge.ground_trial_active());
                west=std::min(west,ridge.position().x);
            }
            const double travel=o.x-west;
            std::fprintf(stderr,"ridge drive travel %.5f after %d pulses (%s)\n",travel,pulses,ridge.ground_trial_blocker().c_str());
            assert(travel>0.10 && travel<0.17 && pulses>1);
            std::printf("RIDGE_DRIVE_NATIVE_PASS stopped_after_m=%.4f pulses=%d\n",travel,pulses);
        }
        SimCore metrology;
        assert(metrology.load_json(link_save));
        assert(!metrology.run_research_question("lot-second","install_metrology").accepted);
        assert(metrology.seat_campaign_crusher("lot-second"));
        bool metrology_work_found=false;
        for (const auto& q:metrology.research_questions("lot-second")) if(q.id=="install_metrology") {
            metrology_work_found=true;
            assert(metrology.research_work_j("lot-second",q)==metrology_install_j);
        }
        assert(metrology_work_found);
        assert(metrology.run_research_question("lot-second","install_metrology").accepted);
        assert(metrology.advance_ticks(500000) && metrology.tray_job());
        assert(metrology.allocate_power(0,0) && metrology.advance_ticks(1000000));
        assert(!metrology.tray_job() && !metrology.metrology_installed());
        assert(metrology.inventory_kg(campaign_link_lot("lot-second"))==balance.retained_kg());
        assert(metrology.allocate_power(0,50) && metrology.seat_campaign_crusher("lot-second"));
        assert(metrology.run_research_question("lot-second","install_metrology").accepted);
        assert(metrology.advance_ticks(3000000) && metrology.metrology_installed());
        assert(metrology.inventory_kg(campaign_link_lot("lot-second"))==0);
        const auto installed_meter=metrology.save_json();
        assert(!installed_meter.empty() && metrology.load_json(installed_meter) && metrology.save_json()==installed_meter);
        assert(metrology.detach_tool(0) && metrology.set_joint_targets(0,0,0,0) && metrology.advance_ticks(10000000));
        const auto meter_wrist=metrology.arm_points(0).at(2);
        assert(metrology.add_specimen("meter-source",meter_wrist.x,meter_wrist.y,meter_wrist.z,.06,"meter-lot",.42));
        assert(metrology.grasp_specimen(0,"meter-source"));
        const auto meter_path=metrology.plan_specimen_delivery(0);
        assert(meter_path && !meter_path->empty());
        for(const auto& a:*meter_path) {
            assert(metrology.set_joint_targets(0,a.shoulder_degrees,a.elbow_degrees,a.wrist_degrees));
            assert(metrology.advance_ticks(10000000));
        }
        assert(metrology.deliver_specimen(0) && metrology.stage_campaign_optics("meter-lot"));
        assert(metrology.run_research_question("meter-lot","inspect").accepted);
        assert(metrology.attach_tool(0) && metrology.seat_campaign_crusher("meter-lot"));
        bool measure_work_found=false;
        for (const auto& q:metrology.research_questions("meter-lot")) if(q.id=="measure_density") {
            measure_work_found=true;
            assert(metrology.research_work_j("meter-lot",q)==metrology_measure_j);
        }
        assert(measure_work_found);
        assert(metrology.run_research_question("meter-lot","measure_density").accepted);
        assert(metrology.advance_ticks(250000) && metrology.tray_job() && metrology.save_json().empty());
        assert(metrology.release_campaign_crusher() && !metrology.specimen_provenance("meter-lot")->metrology_measure);
        assert(metrology.seat_campaign_crusher("meter-lot") && metrology.run_research_question("meter-lot","measure_density").accepted);
        assert(metrology.advance_ticks(1000000) && !metrology.tray_job());
        const auto m=metrology.specimen_provenance("meter-lot")->metrology_measure;
        assert(m && m->measurement==905.0 && m->energy_j==50 && metrology.inventory_kg("meter-lot")==.42);
        assert(metrology.seat_campaign_crusher("meter-lot"));
        assert(!metrology.run_research_question("meter-lot","measure_density").accepted);
        assert(metrology.release_campaign_crusher());
        const auto measured=metrology.save_json();
        assert(!measured.empty() && metrology.load_json(measured) && metrology.save_json()==measured);
        auto forged=deserialize_save_game(measured);
        for(auto& r:forged.probes[0].specimen_provenance) if(r.metrology_measure) r.metrology_measure->measurement=906;
        assert(!metrology.load_json(serialize_save_game(forged)) && metrology.save_json()==measured);
        forged=deserialize_save_game(measured);
        for(auto& r:forged.probes[0].specimen_provenance) r.metrology_install.reset();
        assert(!metrology.load_json(serialize_save_game(forged)) && metrology.save_json()==measured);
        std::puts("METROLOGY_NATIVE_PASS volume_cm3=905");
        SimCore component;
        assert(component.load_json(refined_save));
        const auto capacity = component.storage_capacity_kg();
        assert(!component.run_research_question("lot-second","qualify_tray").accepted);
        assert(component.seat_campaign_crusher("lot-second"));
        assert(!component.run_research_question("lot-second","form_tray").accepted);
        assert(component.run_research_question("lot-second","qualify_tray").accepted);
        assert(component.advance_ticks(500000));
        assert(component.tray_job() && component.tray_job()->input_j>0);
        assert(component.save_json().empty());
        assert(!component.detach_tool(0) && !component.set_campaign_crusher_load(1));
        assert(component.release_campaign_crusher());
        assert(!component.tray_job() && component.specimen_provenance("lot-second")->tray_stages.empty());
        assert(component.inventory_kg(campaign_refined_lot("lot-second"))==balance.retained_kg());
        assert(component.seat_campaign_crusher("lot-second"));
        assert(component.run_research_question("lot-second","qualify_tray").accepted);
        assert(component.advance_ticks(500000));
        assert(component.allocate_power(2,0));
        assert(component.advance_ticks(2000000));
        assert(!component.tray_job() && component.specimen_provenance("lot-second")->tray_stages.empty());
        assert(component.allocate_power(2,25));
        for (int stage=0;stage<4;++stage) {
            assert(component.seat_campaign_crusher("lot-second"));
            assert(component.run_research_question("lot-second",tray_question[stage]).accepted);
            assert(component.advance_ticks(10000000));
            assert(!component.tray_job());
            const auto r=component.specimen_provenance("lot-second");
            assert(r->tray_stages.size()==static_cast<std::size_t>(stage+1));
            assert(r->tray_stages.back().energy_j==tray_work_j[stage]);
            assert(component.inventory_kg(campaign_refined_lot("lot-second"))==(stage==0?balance.retained_kg():0));
            assert(component.inventory_kg(campaign_tray_lot("lot-second"))==(stage==1||stage==2?balance.retained_kg():0));
            assert(component.inventory_kg(campaign_residue_lot("lot-second"))==balance.reject_kg());
            assert(component.storage_capacity_kg()==capacity+(stage==3?tray_capacity_kg:0));
            const auto checkpoint=component.save_json();
            assert(!checkpoint.empty() && component.load_json(checkpoint) && component.save_json()==checkpoint);
        }
        assert(component.tray_installed());
        assert(!component.run_research_question("lot-second","install_tray").accepted);
        assert(std::abs(component.storage_used_kg()+balance.retained_kg()-.73)<1e-9);
        const auto installed_save=component.save_json();
        auto invalid_tray=deserialize_save_game(installed_save);
        for (auto& r:invalid_tray.probes[0].specimen_provenance) if (!r.tray_stages.empty()) r.tray_stages[0].measurement=99;
        assert(!component.load_json(serialize_save_game(invalid_tray)) && component.save_json()==installed_save);
        auto invalid_capacity=deserialize_save_game(installed_save);
        invalid_capacity.probes[0].probe.storage_capacity_kg+=tray_capacity_kg;
        assert(!component.load_json(serialize_save_game(invalid_capacity)) && component.save_json()==installed_save);
        assert(!tray_proof_pass(TrayStage{0,1,100,1.0}));
        assert(!tray_qc_pass(TrayStage{0,1,100,102.0}));
        refinement_reload.enable_fix_it(true);
        assert(refinement_reload.advance_ticks(30000000));
        assert(refinement_reload.inventory_kg(campaign_refined_lot("lot-second"))==balance.retained_kg());
        assert(refinement_reload.inventory_kg(campaign_residue_lot("lot-second"))==balance.reject_kg());
        assert(!refinement_reload.save_json().empty());
        assert(!final_core.add_specimen("fake-output",0,0,0,.06,campaign_cast_lot("lot-second"),.31));
        assert(!final_core.run_research_question("unknown-lot","cast_blank").accepted);
        assert(!final_core.run_research_question("lot-second","cast_blank").accepted);
        assert(final_core.seat_campaign_crusher("lot-second"));
        assert(final_core.run_research_question("lot-second","cast_blank").accepted);
        assert(final_core.casting());
        assert(final_core.advance_ticks(1000000));
        assert(final_core.inventory_kg("lot-second") == .31);
        assert(final_core.inventory_kg(campaign_cast_lot("lot-second")) == 0);
        assert(final_core.save_json().empty());
        assert(final_core.release_campaign_crusher());
        assert(final_core.advance_ticks(5000000));
        assert(!final_core.phase_cycle() && !final_core.casting());
        assert(!final_core.specimen_provenance("lot-second")->cast_evidence);
        assert(final_core.inventory_kg("lot-second") == .31);
        assert(final_core.seat_campaign_crusher("lot-second"));
        assert(final_core.run_research_question("lot-second","cast_blank").accepted);
        assert(final_core.advance_ticks(300000000));
        assert(!final_core.phase_cycle());
        assert(final_core.inventory_kg("lot-second") == 0);
        assert(final_core.inventory_kg(campaign_cast_lot("lot-second")) == .31);
        assert(std::abs(final_core.storage_used_kg()-.73)<1e-9);
        const auto cast = final_core.specimen_provenance("lot-second")->cast_evidence;
        assert(cast && std::abs(cast->input_j-campaign_phase_plan("second-low",.31).target_j())<1e-6);
        assert(!final_core.run_research_question("lot-second","cast_blank").accepted);
        const auto cast_save = final_core.save_json();
        SimCore cast_reload;
        assert(cast_reload.load_json(cast_save) && cast_reload.save_json() == cast_save);
        auto invalid_cast = deserialize_save_game(cast_save);
        invalid_cast.probes[0].probe.material_inventory_kg[campaign_cast_lot("lot-second")] = .62;
        assert(!cast_reload.load_json(serialize_save_game(invalid_cast)));
        assert(cast_reload.save_json() == cast_save);
        auto orphan = deserialize_save_game(cast_save);
        for (auto& r : orphan.probes[0].specimen_provenance) r.cast_evidence.reset();
        assert(!cast_reload.load_json(serialize_save_game(orphan)));
        assert(cast_reload.save_json() == cast_save);
        // Optical Lens Mk I on the cast blank: screen, form (20 g -> 12 g lens + 8 g scrap), QC, install.
        {
            SimCore lens;
            assert(lens.load_json(cast_save));
            assert(lens.optical_resolution_px()==lens_baseline_px && !lens.installed_lens());
            assert(!lens.run_research_question("lot-second","form_lens").accepted);
            assert(!lens.run_research_question("lot-second","qualify_lens").accepted);  // not seated
            for (int stage=0;stage<4;++stage) {
                const double energy=lens.stored_energy_j();
                assert(lens.seat_campaign_crusher("lot-second"));
                assert(lens.lens_blocker("lot-second",stage).empty());
                assert(lens.run_research_question("lot-second",lens_question[stage]).accepted);
                assert(lens.save_json().empty());
                assert(lens.advance_ticks(20000000) && !lens.tray_job());
                const auto r=lens.specimen_provenance("lot-second");
                assert(r->lens_stages.size()==static_cast<std::size_t>(stage+1));
                assert(r->lens_stages.back().energy_j==lens_work_j[stage]);
                assert(lens.stored_energy_j()<energy);
                assert(lens.inventory_kg(campaign_cast_lot("lot-second"))==lens_cast_remaining_kg(.31,stage+1));
                assert(lens.inventory_kg(campaign_lens_lot("lot-second"))==(stage==1||stage==2?lens_part_kg:0.0));
                assert(lens.inventory_kg(campaign_lens_scrap_lot("lot-second"))==(stage>=1?lens_scrap_kg:0.0));
                const auto checkpoint=lens.save_json();
                assert(!checkpoint.empty() && lens.load_json(checkpoint) && lens.save_json()==checkpoint);
            }
            const auto r=lens.specimen_provenance("lot-second");
            assert(r->lens_stages[0].measurement==lens_transmission_v1("second-low") && lens_transmission_pass(r->lens_stages[0]));
            assert(r->lens_stages[2].measurement==lens_resolution_px_v1("second-low") && lens_qc_pass(r->lens_stages[2]));
            assert(lens.installed_lens() && lens.optical_resolution_px()==lens_resolution_px_v1("second-low"));
            assert(std::abs(lens.storage_used_kg()-(.73-lens_part_kg))<1e-9);
            assert(!lens.run_research_question("lot-second","install_lens").accepted);
            const auto lens_save=lens.save_json();
            auto forged=deserialize_save_game(lens_save);
            for (auto& rr:forged.probes[0].specimen_provenance) if (!rr.lens_stages.empty()) rr.lens_stages[2].measurement=479;
            assert(!lens.load_json(serialize_save_game(forged)) && lens.save_json()==lens_save);
            auto duped=deserialize_save_game(lens_save);
            duped.probes[0].probe.material_inventory_kg[campaign_lens_lot("lot-second")]=lens_part_kg;
            assert(!lens.load_json(serialize_save_game(duped)) && lens.save_json()==lens_save);
            auto unspent=deserialize_save_game(lens_save);
            unspent.probes[0].probe.material_inventory_kg[campaign_cast_lot("lot-second")]=.31;
            assert(!lens.load_json(serialize_save_game(unspent)) && lens.save_json()==lens_save);
            assert(!lens_transmission_pass(TrayStage{0,1,50,0.49}) && !lens_qc_pass(TrayStage{0,1,100,239}));
            std::fprintf(stderr,"LENS_NATIVE_PASS transmission=%.2f resolution_px=%.0f\n",r->lens_stages[0].measurement,r->lens_stages[2].measurement);
        {
            // Colour Filter Wheel Mk I from the same blank: before the lens (install refused), then after it.
            SimCore pre;
            assert(pre.load_json(cast_save));
            for (int stage=0;stage<2;++stage) {
                assert(pre.seat_campaign_crusher("lot-second") && pre.filter_blocker("lot-second",stage).empty());
                assert(pre.run_research_question("lot-second",filter_question[stage]).accepted);
                assert(pre.advance_ticks(20000000) && !pre.tray_job());
            }
            assert(pre.seat_campaign_crusher("lot-second"));
            assert(pre.filter_blocker("lot-second",2).starts_with("Install a lens first"));
            assert(!pre.run_research_question("lot-second","install_filter").accepted);
            pre.release_campaign_crusher();
            // Lens after the filter cut still works: the blank keeps 0.31 - 0.005 kg.
            for (int stage=0;stage<4;++stage) {
                assert(pre.seat_campaign_crusher("lot-second"));
                const auto why=pre.lens_blocker("lot-second",stage);
                if(!why.empty()) std::fprintf(stderr,"lens after filter: %s\n",why.c_str());
                assert(why.empty());
                assert(pre.run_research_question("lot-second",lens_question[stage]).accepted);
                assert(pre.advance_ticks(20000000) && !pre.tray_job());
                const auto cp=pre.save_json();
                assert(!cp.empty() && pre.load_json(cp) && pre.save_json()==cp);
            }
            SimCore fw;
            assert(fw.load_json(lens_save) && fw.installed_filters()[2]==nullptr);
            for (int stage=0;stage<3;++stage) {
                const double energy=fw.stored_energy_j();
                assert(fw.seat_campaign_crusher("lot-second"));
                const auto why=fw.filter_blocker("lot-second",stage);
                if(!why.empty()) std::fprintf(stderr,"filter: %s\n",why.c_str());
                assert(why.empty());
                assert(fw.run_research_question("lot-second",filter_question[stage]).accepted);
                assert(fw.save_json().empty());
                assert(fw.advance_ticks(20000000) && !fw.tray_job());
                const auto rr=fw.specimen_provenance("lot-second");
                assert(rr->filter_stages.size()==static_cast<std::size_t>(stage+1) && rr->filter_stages.back().energy_j==filter_work_j[stage]);
                assert(fw.stored_energy_j()<energy);
                assert(std::abs(fw.inventory_kg(campaign_cast_lot("lot-second"))-optical_cast_remaining_kg(.31,4,stage+1))<1e-12);
                assert(fw.inventory_kg(campaign_filter_lot("lot-second"))==(stage==1?filter_feed_kg:0.0));
                const auto cp=fw.save_json();
                assert(!cp.empty() && fw.load_json(cp) && fw.save_json()==cp);
            }
            const auto rr=fw.specimen_provenance("lot-second");
            assert(filter_band_v1("second-low")==2 && rr->filter_stages[0].measurement==filter_selectivity_v1("second-low"));
            assert(fw.installed_filters()[2] && fw.installed_filters()[2]->lot_id=="lot-second" && !fw.installed_filters()[0]);
            assert(!fw.run_research_question("lot-second","install_filter").accepted);
            const auto fsave=fw.save_json();
            auto forged=deserialize_save_game(fsave);
            for (auto& x:forged.probes[0].specimen_provenance) if (!x.filter_stages.empty()) x.filter_stages[0].measurement=0.60;
            assert(!fw.load_json(serialize_save_game(forged)) && fw.save_json()==fsave);
            auto orphan=deserialize_save_game(fsave);
            orphan.probes[0].probe.material_inventory_kg[campaign_filter_lot("lot-second")]=filter_feed_kg;
            assert(!fw.load_json(serialize_save_game(orphan)) && fw.save_json()==fsave);
            auto nolens=deserialize_save_game(fsave);
            for (auto& x:nolens.probes[0].specimen_provenance) if (!x.filter_stages.empty()) x.filter_stages[2].start_tick=x.lens_stages[3].end_tick-1, x.filter_stages[1].end_tick=std::min(x.filter_stages[1].end_tick,x.lens_stages[3].end_tick-1);
            assert(!fw.load_json(serialize_save_game(nolens)) && fw.save_json()==fsave);
            auto unspent=deserialize_save_game(fsave);
            unspent.probes[0].probe.material_inventory_kg[campaign_cast_lot("lot-second")]+=filter_feed_kg;
            assert(!fw.load_json(serialize_save_game(unspent)) && fw.save_json()==fsave);
            // In-game sources: survey-specimen-01 red, awakening-specimen-08 blue; neutral glass fails the screen.
            assert(filter_band_v1("survey-specimen-01")==0 && filter_screen_pass("survey-specimen-01",TrayStage{0,1,40,filter_selectivity_v1("survey-specimen-01")}));
            assert(filter_band_v1("awakening-specimen-08")==2 && filter_screen_pass("awakening-specimen-08",TrayStage{0,1,40,filter_selectivity_v1("awakening-specimen-08")}));
            assert(filter_band_v1("awakening-specimen-29")==3 && !filter_screen_pass("awakening-specimen-29",TrayStage{0,1,40,0.60}));
            std::fprintf(stderr,"FILTER_NATIVE_PASS band=%s selectivity=%.2f\n",filter_band_name[2],rr->filter_stages[0].measurement);
            // Coated glass: one job on the lens's own blank gives all three colours, and nothing before it has to be measured.
            {
                SimCore cg; assert(cg.load_json(lens_save) && !cg.coated_filters() && cg.mounted_filter_count()==0);
                assert(!cg.coat_blocker("lot-second").empty());
                assert(cg.seat_campaign_crusher("lot-second") && cg.coat_blocker("lot-second").empty());
                const double energy=cg.stored_energy_j();
                assert(cg.run_research_question("lot-second",coat_question).accepted && cg.save_json().empty());
                assert(cg.advance_ticks(60000000) && !cg.tray_job());
                assert(cg.stored_energy_j()<energy && cg.coated_filters() && cg.mounted_filter_count()==filter_band_count);
                for (int band=0;band<filter_band_count;++band) assert(cg.filter_selectivity(band)==coat_selectivity);
                assert(std::abs(cg.inventory_kg(campaign_cast_lot("lot-second"))-optical_cast_remaining_kg(.31,4,0,true))<1e-12);
                const auto done=cg.save_json(); assert(!done.empty() && cg.load_json(done) && cg.save_json()==done && cg.coated_filters());
                assert(cg.seat_campaign_crusher("lot-second") && !cg.run_research_question("lot-second",coat_question).accepted);
                auto cheap=deserialize_save_game(done);
                for (auto& x:cheap.probes[0].specimen_provenance) if (x.filter_coat) x.filter_coat->energy_j=1.0;
                bool loaded=false; try {loaded=fw.load_json(serialize_save_game(cheap));} catch (const std::exception&) {}
                assert(!loaded);
                std::fprintf(stderr,"COATED_NATIVE_PASS selectivity=%.2f\n",coat_selectivity);
            }
        }
        }

    }
    for (int arm : {0,1}) {
        SimCore sim;
        assert(sim.toggle_arm(arm));
        assert(sim.advance_ticks(5000000));
        const auto w=sim.arm_points(arm).at(2);
        assert(sim.add_specimen("released",w.x,w.y,w.z,.06,"lot",.42));
        assert(sim.grasp_specimen(arm,"released"));
        assert(sim.release_specimen(arm));
        assert(!sim.toggle_arm(arm));
        assert(!sim.arm_toggle_plan(arm).refusal.empty());
        assert(!sim.set_velocity(1,0,0));
        assert(!sim.move_sphere_body("released",0,0,0));
        assert(sim.save_json().empty());
        assert(!sim.plan_arm_path(arm,20,20,20));
        // An unrelated overlapping body must still block withdrawal.
        assert(sim.add_sphere_body("unrelated",w.x,w.y,w.z,.06));
        assert(sim.set_joint_targets(arm,20,20,20));
        assert(sim.advance_ticks(SimCore::kFixedStepTicks));
        const auto blocked=sim.arm_points(arm).at(2);
        assert(contact_dot(contact_subtract(blocked,w),contact_subtract(blocked,w))<1e-12);
        assert(sim.move_sphere_body("unrelated",w.x+20,w.y,w.z));
        assert(sim.set_joint_targets(arm,20,20,20));
        assert(sim.advance_ticks(SimCore::kFixedStepTicks));
        const auto first=sim.arm_points(arm).at(2);
        const auto separation=contact_subtract(first,w);
        assert(contact_dot(separation,separation)>0);
        assert(sim.set_joint_targets(arm,0,0,0));
        assert(sim.advance_ticks(SimCore::kFixedStepTicks));
        const auto reverse=contact_subtract(sim.arm_points(arm).at(2),w);
        assert(contact_dot(reverse,reverse)>=contact_dot(separation,separation)-1e-12);
        assert(sim.set_joint_targets(arm,20,20,20));
        assert(sim.advance_ticks(10000000));
        const auto a=sim.arm_info(arm).angles;
        assert(a.shoulder_degrees>19.9 && a.elbow_degrees>19.9 && a.wrist_degrees>19.9);
        const auto p=sim.body_center("released");
        assert(p && contact_dot(contact_subtract(*p,w),contact_subtract(*p,w))<1e-12);
        assert(sim.storage_used_kg()==0);
        assert(sim.research_samples().empty());
        assert(!sim.save_json().empty());
        assert(sim.set_joint_targets(arm,0,0,0));
        assert(sim.advance_ticks(10000000));
        const auto after=contact_subtract(sim.arm_points(arm).at(2),w);
        assert(std::sqrt(contact_dot(after,after))>=.18-1e-9);
    }
    for (int arm : {0,1}) {
        // Author the specimen at a separate, reachable pose before moving
        // the actual collecting arm. No registration at the collecting wrist.
        SimCore reference;
        assert(reference.toggle_arm(arm));
        assert(reference.advance_ticks(5000000));
        assert(reference.set_joint_targets(arm,20,20,20));
        assert(reference.advance_ticks(10000000));
        const auto target=reference.arm_points(arm).at(2);
        SimCore sim;
        assert(sim.setup_specimen_research_preview(target.x,target.y,target.z));
        assert(!sim.setup_research_bench());
        assert(!sim.add_specimen("duplicate",target.x,target.y,target.z,.06,"opaque-preview-lot",.42));
        assert(sim.research_samples().empty());
        assert(!sim.seat_preview_crusher());
        assert(!sim.set_preview_crusher_load(1));
        assert(!sim.run_research_question("opaque-preview-lot","inspect").accepted);
        assert(sim.toggle_arm(arm));
        assert(sim.advance_ticks(5000000));
        const auto start=sim.arm_points(arm).at(2);
        assert(std::hypot(start.x-target.x,start.y-target.y,start.z-target.z)>.5);
        assert(!sim.grasp_specimen(arm,"preview-specimen"));
        assert(sim.set_joint_targets(arm,20,20,20));
        assert(sim.advance_ticks(10000000));
        assert(!sim.grasp_specimen(arm,"preview-specimen"));
        assert(!sim.begin_specimen_acquisition(arm,"missing"));
        assert(sim.begin_specimen_acquisition(arm,"preview-specimen"));
        assert(!sim.attach_tool(arm));
        assert(!sim.cancel_specimen_acquisition(1-arm));
        // A different body at the capture point must still prevent arrival.
        assert(sim.add_sphere_body("obstacle",target.x,target.y,target.z,.06));
        assert(!sim.plan_arm_path(arm,20,20,20));
        assert(sim.move_sphere_body("obstacle",target.x+20,target.y,target.z));
        assert(!sim.begin_specimen_acquisition(1-arm,"preview-specimen"));
        assert(!sim.toggle_arm(arm));
        assert(!sim.set_velocity(1,0,0));
        assert(!sim.move_sphere_body("preview-specimen",0,0,0));
        assert(sim.save_json().empty());
        auto approach=sim.plan_arm_path(arm,20,20,20);
        assert(approach && !approach->empty());
        for (const auto& a:*approach) {
            assert(sim.set_joint_targets(arm,a.shoulder_degrees,a.elbow_degrees,a.wrist_degrees));
            assert(sim.advance_ticks(10000000));
        }
        const auto p=sim.body_center("preview-specimen");
        assert(p && contact_dot(contact_subtract(*p,target),contact_subtract(*p,target))<1e-12);
        assert(sim.storage_used_kg()==0);
        assert(sim.grasp_specimen(arm,"preview-specimen"));
        assert(!sim.deliver_specimen(arm));
        const auto delivery=sim.plan_specimen_delivery(arm);
        assert(delivery && !delivery->empty());
        for (const auto& a:*delivery) {
            assert(sim.set_joint_targets(arm,a.shoulder_degrees,a.elbow_degrees,a.wrist_degrees));
            assert(sim.advance_ticks(10000000));
        }
        assert(sim.deliver_specimen(arm));
        assert(sim.inventory_kg("opaque-preview-lot")==.42);
        assert(sim.research_samples() == std::vector<std::string>{"opaque-preview-lot"});
        const auto energy = sim.stored_energy_j();
        const auto optics = sim.power_allocations().at(0);
        assert(sim.allocate_power(0,0));
        assert(!sim.run_research_question("opaque-preview-lot","inspect").accepted);
        assert(sim.research_observations().empty() && sim.stored_energy_j() == energy);
        assert(sim.allocate_power(0,optics));
        assert(!sim.run_research_question("opaque-preview-lot","crush").accepted);
        assert(sim.stored_energy_j() == energy);
        const auto observation = sim.run_research_question("opaque-preview-lot","inspect");
        assert(observation.accepted && observation.observation && observation.observation->sample_kg == .42);
        assert(sim.stored_energy_j() == energy - 10.0);
        assert(!sim.run_research_question("opaque-preview-lot","inspect").accepted);
        assert(sim.research_observations().size() == 1);
        assert(sim.inventory_kg("opaque-preview-lot") == .42);
        assert(!sim.seat_preview_crusher()); // no attached tool
        if (arm == 1) {
            assert(sim.toggle_arm(0));
            assert(sim.advance_ticks(5000000));
        }
        assert(sim.attach_tool(0));
        assert(sim.seat_preview_crusher());
        assert(!sim.seat_preview_crusher());
        assert(!sim.set_velocity(1,0,0) && !sim.adjust_local_velocity(1,0,0) && !sim.adjust_attitude(1,0,0));
        assert(!sim.set_preview_crusher_load(-1) && !sim.set_preview_crusher_load(3));
        assert(!sim.run_research_question("opaque-preview-lot","crush").accepted);
        assert(sim.set_preview_crusher_load(1));
        assert(sim.preview_crusher_force_n() == 250.0);
        assert(sim.preview_crusher_travel_m() == .01);
        assert(sim.detach_tool(0));
        assert(!sim.preview_crusher_seated() && sim.preview_crusher_force_n() == 0.0);
        assert(!sim.run_research_question("opaque-preview-lot","crush").accepted);
        assert(sim.attach_tool(0) && sim.seat_preview_crusher() && sim.set_preview_crusher_load(1));
        assert(sim.save_research_checkpoint().empty()); // loaded fixture is unsafe
        const auto before_crush = sim.stored_energy_j();
        const auto weak = sim.run_research_question("opaque-preview-lot","crush");
        assert(weak.accepted && weak.observation && weak.observation->outcome == PrimitiveOutcome::NoFracture);
        assert(weak.observation->applied_force_n == 250.0);
        assert(sim.stored_energy_j() == before_crush - 100.0);
        assert(sim.inventory_kg("opaque-preview-lot") == .42);
        assert(!sim.run_research_question("opaque-preview-lot","higher_load").accepted);
        assert(sim.release_preview_crusher());
        const auto negative_checkpoint = sim.save_research_checkpoint();
        SimCore resumed;
        assert(resumed.load_research_checkpoint(negative_checkpoint));
        assert(resumed.research_observations().size() == 2);
        assert(resumed.inventory_kg("opaque-preview-lot") == .42);
        assert(resumed.stored_energy_j() == sim.stored_energy_j());
        assert(!resumed.run_research_question("opaque-preview-lot","crush").accepted);
        assert(resumed.seat_preview_crusher() && resumed.set_preview_crusher_load(2));
        assert(resumed.run_research_question("opaque-preview-lot","higher_load").accepted);
        assert(resumed.inventory_kg("opaque-preview-lot-F") == .42);
        assert(sim.seat_preview_crusher() && sim.set_preview_crusher_load(2));
        assert(sim.preview_crusher_travel_m() == .03);
        const auto strong = sim.run_research_question("opaque-preview-lot","higher_load");
        assert(strong.accepted && strong.observation && strong.observation->outcome == PrimitiveOutcome::Fractured);
        assert(strong.observation->applied_force_n == 750.0);
        assert(sim.stored_energy_j() == before_crush - 200.0);
        assert(sim.inventory_kg("opaque-preview-lot") == 0.0);
        assert(sim.inventory_kg("opaque-preview-lot-F") == .42);
        assert(sim.storage_used_kg() == .42);
        assert(!sim.preview_crusher_seated() && !sim.seat_preview_crusher());
        assert(sim.preview_crusher_travel_m() == 0.0);
        assert(!sim.run_research_question("opaque-preview-lot","higher_load").accepted);
        assert(sim.research_observations().size() == 3);
        assert(sim.save_json().empty());
        const auto checkpoint = sim.save_research_checkpoint();
        assert(!checkpoint.empty());
        SimCore restored;
        assert(!restored.load_json(checkpoint));
        assert(restored.load_research_checkpoint(checkpoint));
        assert(restored.save_research_checkpoint() == checkpoint);
        assert(restored.research_observations().size() == 3);
        assert(restored.inventory_kg("opaque-preview-lot-F") == .42);
        assert(restored.stored_energy_j() == sim.stored_energy_j());
        assert(!restored.run_research_question("opaque-preview-lot","higher_load").accepted);
        auto invalid = JsonValue::parse(checkpoint);
        JsonValue wrong_journal = JsonValue::make_array();
        for (auto entry : invalid.require("journal").as_array()) {
            if (entry.require("outcome").as_string() == "fractured")
                entry.set("force_n", JsonValue(250.0));
            wrong_journal.push_back(std::move(entry));
        }
        invalid.set("journal", std::move(wrong_journal));
        assert(!restored.load_research_checkpoint(invalid.dump()));
        assert(restored.save_research_checkpoint() == checkpoint);
        // Wrong envelope version must fail atomically.
        auto malformed = JsonValue::parse(checkpoint);
        malformed.set("research_checkpoint_version", JsonValue(2.0));
        assert(!restored.load_research_checkpoint(malformed.dump()));
        assert(restored.save_research_checkpoint() == checkpoint);
        sim.reset();
        assert(sim.research_samples().empty() && sim.research_observations().empty());

        // Cancellation at the aligned aperture must not trap the wrist.
        SimCore cancel;
        assert(cancel.add_specimen("cancel",target.x,target.y,target.z,.06,"lot",.42));
        assert(cancel.toggle_arm(arm));
        assert(cancel.advance_ticks(5000000));
        assert(cancel.begin_specimen_acquisition(arm,"cancel"));
        assert(cancel.set_joint_targets(arm,20,20,20));
        assert(cancel.advance_ticks(10000000));
        assert(cancel.cancel_specimen_acquisition(arm));
        assert(!cancel.toggle_arm(arm));
        assert(cancel.set_joint_targets(arm,0,0,0));
        assert(cancel.advance_ticks(10000000));
        assert(!cancel.save_json().empty());
        assert(cancel.storage_used_kg()==0);
        const auto cp=cancel.body_center("cancel");
        assert(cp && contact_dot(contact_subtract(*cp,target),contact_subtract(*cp,target))<1e-12);
    }
    // Real acquisition/refinement paths for a failed proof and a failed dimensional QC.
    for (const std::string source : {"tray-candidate-31","tray-candidate-4","electrical-candidate-0","electrical-candidate-3","electrical-candidate-8"}) {
        SimCore candidate;
        assert(candidate.toggle_arm(0) && candidate.advance_ticks(5000000));
        const auto wrist=candidate.arm_points(0).at(2);
        assert(candidate.add_specimen(source,wrist.x,wrist.y,wrist.z,.06,"reject-candidate",.31));
        assert(candidate.grasp_specimen(0,source));
        const auto route=candidate.plan_specimen_delivery(0);
        assert(route && !route->empty());
        for (const auto& a:*route) {
            assert(candidate.set_joint_targets(0,a.shoulder_degrees,a.elbow_degrees,a.wrist_degrees));
            assert(candidate.advance_ticks(10000000));
        }
        assert(candidate.deliver_specimen(0));
        assert(candidate.allocate_power(0,50) && candidate.allocate_power(2,25) && candidate.allocate_power(3,25));
        assert(candidate.stage_campaign_optics("reject-candidate"));
        assert(candidate.run_research_question("reject-candidate","inspect").accepted);
        assert(candidate.attach_tool(0) && candidate.seat_campaign_crusher("reject-candidate"));
        assert(candidate.run_research_question("reject-candidate","thermal").accepted);
        for (const auto* op:{"melt","refine"}) {
            assert(candidate.seat_campaign_crusher("reject-candidate"));
            assert(candidate.run_research_question("reject-candidate",op).accepted);
            assert(candidate.advance_ticks(300000000));
        }
        if (source.starts_with("electrical-candidate")) {
            const auto mass=candidate.inventory_kg(campaign_refined_lot("reject-candidate"));
            assert(candidate.seat_campaign_crusher("reject-candidate"));
            assert(candidate.run_research_question("reject-candidate","qualify_electrical").accepted);
            assert(candidate.advance_ticks(2000000));
            const auto resistance=candidate.specimen_provenance("reject-candidate")->link_stages[0].measurement;
            if(source=="electrical-candidate-0") {
                assert(link_kind(resistance)==0);
                assert(candidate.seat_campaign_crusher("reject-candidate"));
                assert(!candidate.run_research_question("reject-candidate","form_electrical").accepted);
                assert(candidate.release_campaign_crusher());
                assert(candidate.inventory_kg(campaign_refined_lot("reject-candidate"))==mass);
            } else {
                assert(link_kind(resistance)==2);
                for(const auto* op:{"form_electrical","inspect_electrical"}) {
                    assert(candidate.seat_campaign_crusher("reject-candidate"));
                    assert(candidate.run_research_question("reject-candidate",op).accepted);
                    assert(candidate.advance_ticks(10000000));
                }
                const auto qc=candidate.specimen_provenance("reject-candidate")->link_stages[2].measurement;
                assert(link_qc_pass(resistance,qc)==(source=="electrical-candidate-3"));
                assert(candidate.inventory_kg(campaign_link_lot("reject-candidate"))==mass);
            }
            const auto checkpoint=candidate.save_json();
            assert(!checkpoint.empty() && candidate.load_json(checkpoint) && candidate.save_json()==checkpoint);
            continue;
        }
        const auto capacity=candidate.storage_capacity_kg();
        assert(candidate.seat_campaign_crusher("reject-candidate"));
        assert(candidate.run_research_question("reject-candidate","qualify_tray").accepted);
        assert(candidate.advance_ticks(2000000));
        const auto proof=candidate.specimen_provenance("reject-candidate")->tray_stages[0];
        if (source=="tray-candidate-31") {
            assert(!tray_proof_pass(proof));
            assert(candidate.seat_campaign_crusher("reject-candidate"));
            assert(!candidate.run_research_question("reject-candidate","form_tray").accepted);
            assert(candidate.inventory_kg(campaign_refined_lot("reject-candidate"))>0);
        } else {
            assert(tray_proof_pass(proof));
            for (const auto* op:{"form_tray","inspect_tray"}) {
                assert(candidate.seat_campaign_crusher("reject-candidate"));
                assert(candidate.run_research_question("reject-candidate",op).accepted);
                assert(candidate.advance_ticks(10000000));
            }
            assert(!tray_qc_pass(candidate.specimen_provenance("reject-candidate")->tray_stages[2]));
            assert(candidate.seat_campaign_crusher("reject-candidate"));
            assert(!candidate.run_research_question("reject-candidate","install_tray").accepted);
            assert(candidate.inventory_kg(campaign_tray_lot("reject-candidate"))>0);
        }
        assert(candidate.storage_capacity_kg()==capacity);
        assert(candidate.release_campaign_crusher());
        const auto rejected_save=candidate.save_json();
        assert(!rejected_save.empty() && candidate.load_json(rejected_save) && candidate.save_json()==rejected_save);
    }

    {
        // Mine slice 1: crash-site outcrop cutting. Same poses as crash_site.gd.
        using namespace everward::simulation;
        SimCore site;
        assert(!site.add_opening_outcrop("crash-outcrop-a",1.646,-2.033,-3.801,0.30,1.2)); // opening only
        assert(site.configure_awakening_energy());
        assert(site.add_opening_outcrop("crash-outcrop-a",1.646,-2.033,-3.801,0.30,1.2));
        assert(!site.add_opening_outcrop("crash-outcrop-a",1.646,-2.033,-3.801,0.30,1.2));
        assert(!site.add_deposit("fake",3,3,3,0.2,"outcrop:fake","x",1.0,0.1));
        assert(!site.evaluate_mine("crash-outcrop-a").accepted && !site.mine_deposit("crash-outcrop-a").accepted);
        const Vector3d pickup{2.071,-1.578,-3.594};
        assert(site.outcrop_cut_blocker(0,"crash-outcrop-a",pickup)=="Deploy the arm");
        assert(site.allocate_power(0,50) && site.allocate_power(2,25));
        assert(site.toggle_arm(0) && site.advance_ticks(20000000) && site.attach_tool(0));
        const auto follow=[&](double s,double e,double w) {
            const auto path=site.plan_arm_path(0,s,e,w);
            if (!path) { const auto c=site.arm_info(0).angles; std::fprintf(stderr,"FOLLOW no path to %g %g %g from %g %g %g\n",s,e,w,c.shoulder_degrees,c.elbow_degrees,c.wrist_degrees); }
            assert(path);
            for (const auto& a:*path) {
                assert(site.set_joint_targets(0,a.shoulder_degrees,a.elbow_degrees,a.wrist_degrees));
                assert(site.advance_ticks(3000000));
            }
        };
        follow(70,60,60);
        assert(site.outcrop_cut_blocker(0,"crash-outcrop-a",pickup).empty());
        assert(site.outcrop_cut_blocker(0,"crash-outcrop-a",{1.646,-2.033,-3.801})=="Pickup point is not at the outcrop");
        // Interrupted cut: energy spent, nothing produced.
        double before=site.stored_energy_j();
        assert(site.start_outcrop_cut(0,"crash-outcrop-a",pickup) && !site.start_outcrop_cut(0,"crash-outcrop-a",pickup));
        assert(site.stored_energy_j()<=before-SimCore::kOutcropCutJ && site.save_json().empty());
        assert(site.advance_ticks(1000000) && site.detach_tool(0) && site.advance_ticks(SimCore::kFixedStepTicks));
        auto info=site.outcrop_info("crash-outcrop-a");
        assert(!info.cutting && info.cuts==0 && info.remaining_kg==1.2 && info.loose_chip.empty());
        assert(site.last_outcrop_result().find("not refunded")!=std::string::npos);
        // Full cut.
        assert(site.attach_tool(0) && site.outcrop_cut_blocker(0,"crash-outcrop-a",pickup).empty());
        const auto start=site.tick();
        assert(site.start_outcrop_cut(0,"crash-outcrop-a",pickup));
        assert(site.advance_ticks(SimCore::kOutcropCutTicks-2*SimCore::kFixedStepTicks));
        assert(site.outcrop_info("crash-outcrop-a").cutting);
        assert(site.advance_ticks(3*SimCore::kFixedStepTicks));
        info=site.outcrop_info("crash-outcrop-a");
        assert(!info.cutting && info.cuts==1 && std::abs(info.remaining_kg-1.1)<1e-12 && info.loose_chip=="crash-outcrop-a:cut-01");
        assert(site.tick()-start>=SimCore::kOutcropCutTicks && site.storage_used_kg()==0.0);
        assert(site.outcrop_cut_blocker(0,"crash-outcrop-a",pickup)=="Collect the loose cut sample first");
        const auto saved=site.save_json();
        SimCore again;
        assert(!saved.empty() && again.load_json(saved) && again.save_json()==saved);
        assert(again.outcrop_info("crash-outcrop-a").loose_chip=="crash-outcrop-a:cut-01");
        assert(!again.mine_deposit("crash-outcrop-a").accepted);
        // Gripper pickup through the ordinary acquisition rules.
        assert(site.detach_tool(0) && site.begin_specimen_acquisition(0,"crash-outcrop-a:cut-01"));
        follow(85,60,20);
        assert(site.grasp_specimen(0,"crash-outcrop-a:cut-01"));
        const auto delivery=site.plan_specimen_delivery(0);
        assert(delivery);
        for (const auto& a:*delivery) {
            assert(site.set_joint_targets(0,a.shoulder_degrees,a.elbow_degrees,a.wrist_degrees));
            assert(site.advance_ticks(3000000));
        }
        assert(site.deliver_specimen(0));
        const auto receipt=site.specimen_provenance("crash-outcrop-a-cut-01");
        assert(receipt && receipt->source_body_id=="crash-outcrop-a:cut-01" && receipt->collected_mass_kg==SimCore::kOutcropChipKg);
        assert(site.outcrop_info("crash-outcrop-a").loose_chip.empty());
        const auto banked=site.save_json();
        SimCore third;
        assert(!banked.empty() && third.load_json(banked) && third.save_json()==banked);
        assert(third.specimen_provenance("crash-outcrop-a-cut-01"));

        // Mine slice 2: drill bit from a hard lot, then bulk drilling.
        assert(site.grow_opening_outcrop("crash-outcrop-a",40.0) && !site.grow_opening_outcrop("crash-outcrop-a",40.0));
        info=site.outcrop_info("crash-outcrop-a");
        assert(std::abs(info.remaining_kg+info.extracted_kg-40.0)<1e-9 && info.cuts==1);
        assert(site.drill_blocker(0,"crash-outcrop-a")=="Grind a drill bit from a hard lot first");
        assert(site.drill_bit_blocker("crash-outcrop-a-cut-01")=="Needs a crush test with no fracture at 250 N or more");
        // Same source poses as recovery_panel.gd SOURCES "second-low" (fracture threshold above 750 N).
        assert(site.add_specimen("second-low",4.391227195517988,-1.25866818744088,-1.5004022108679833,0.06,"awakening-lot-02",0.31));
        assert(site.begin_specimen_acquisition(0,"second-low"));
        follow(40,20,20);
        assert(site.grasp_specimen(0,"second-low"));
        const auto back=site.plan_specimen_delivery(0);
        assert(back);
        for (const auto& a:*back) {
            assert(site.set_joint_targets(0,a.shoulder_degrees,a.elbow_degrees,a.wrist_degrees));
            assert(site.advance_ticks(3000000));
        }
        assert(site.deliver_specimen(0));
        assert(site.drill_bit_blocker("awakening-lot-02")=="Needs a crush test with no fracture at 250 N or more");
        assert(site.stage_campaign_optics("awakening-lot-02") && site.run_research_question("awakening-lot-02","inspect").accepted);
        assert(site.attach_tool(0));
        assert(site.seat_campaign_crusher("awakening-lot-02") && site.set_campaign_crusher_load(1));
        assert(site.run_research_question("awakening-lot-02","crush").accepted);
        {
            // Rock that only stood 250 N still makes a bit, at half the speed.
            assert(site.release_campaign_crusher());
            const auto held=site.save_json();
            SimCore soft;
            assert(!held.empty() && soft.load_json(held));
            assert(soft.drill_bit_blocker("awakening-lot-02").empty() && soft.start_drill_bit("awakening-lot-02"));
            assert(soft.advance_ticks(SimCore::kDrillBitTicks+SimCore::kFixedStepTicks) && soft.fitted_drill_bit()=="awakening-lot-02");
            assert(soft.soft_bit("awakening-lot-02") && soft.drill_pass_ticks("awakening-lot-02")==2*SimCore::kDrillPassTicks);
            assert(soft.drill_pass_j("awakening-lot-02")==SimCore::kDrillPassJ);
            const auto fitted=soft.save_json();
            SimCore again;
            assert(!fitted.empty() && again.load_json(fitted) && again.save_json()==fitted && again.soft_bit("awakening-lot-02"));
            assert(site.seat_campaign_crusher("awakening-lot-02"));
        }
        assert(site.set_campaign_crusher_load(2));
        const auto hard=site.run_research_question("awakening-lot-02","higher_load");
        assert(hard.accepted && hard.observation->outcome==PrimitiveOutcome::NoFracture);
        assert(site.release_campaign_crusher());
        assert(site.drill_bit_blocker("awakening-lot-02").empty());
        assert(site.start_drill_bit("awakening-lot-02") && site.outcrop_job_kind()=="bit");
        assert(site.advance_ticks(SimCore::kDrillBitTicks+SimCore::kFixedStepTicks));
        assert(site.fitted_drill_bit()=="awakening-lot-02" && site.inventory_kg("awakening-lot-02")==0.0);
        assert(site.inventory_kg(SimCore::drill_bit_key("awakening-lot-02"))==0.31 && !site.soft_bit("awakening-lot-02"));
        assert(site.drill_bit_blocker("awakening-lot-02")=="A drill bit is already fitted");
        follow(70,60,60);
        assert(site.drill_blocker(0,"crash-outcrop-a").empty());
        before=site.stored_energy_j();
        assert(site.start_drill_pass(0,"crash-outcrop-a") && site.outcrop_info("crash-outcrop-a").drilling);
        assert(site.stored_energy_j()<=before-SimCore::kDrillPassJ && site.save_json().empty());
        assert(site.advance_ticks(SimCore::kDrillPassTicks+SimCore::kFixedStepTicks));
        info=site.outcrop_info("crash-outcrop-a");
        assert(!info.drilling && std::abs(info.drilled_kg-SimCore::kDrillPassKg)<1e-9 && info.cuts==1);
        assert(std::abs(info.bulk_stock_kg-SimCore::kDrillPassKg)<1e-9 && info.next_chip=="crash-outcrop-a:cut-02");
        // Interrupted pass: energy spent, nothing produced.
        assert(site.start_drill_pass(0,"crash-outcrop-a") && site.advance_ticks(1000000) && site.detach_tool(0));
        assert(site.advance_ticks(SimCore::kFixedStepTicks) && site.outcrop_job_kind().empty());
        assert(std::abs(site.outcrop_info("crash-outcrop-a").bulk_stock_kg-SimCore::kDrillPassKg)<1e-9);
        // Cut samples and drilled rock share one material identity.
        assert(material_source_key("crash-outcrop-a:cut-07")=="crash-outcrop-a");
        assert(campaign_fracture_threshold_v1("crash-outcrop-a:cut-01")==campaign_fracture_threshold_v1("crash-outcrop-a:cut-09"));
        const auto drilled=site.save_json();
        SimCore fourth;
        assert(!drilled.empty() && fourth.load_json(drilled) && fourth.save_json()==drilled);
        assert(fourth.fitted_drill_bit()=="awakening-lot-02");
        auto forged=deserialize_save_game(drilled);
        forged.probes[0].probe.material_inventory_kg["bulk:crash-outcrop-a"]=50.0;
        assert(!fourth.load_json(serialize_save_game(forged)));
        forged=deserialize_save_game(drilled);
        forged.probes[0].probe.material_inventory_kg["drill-bit:crash-outcrop-a-cut-01"]=0.1;
        forged.probes[0].probe.material_inventory_kg.erase("crash-outcrop-a-cut-01");
        assert(!fourth.load_json(serialize_save_game(forged)));
        assert(fourth.save_json()==drilled);
        {
            // Outcrop E on the basin floor: the port arm finds its own pose wherever the wreck parks.
            const std::string E="crash-outcrop-e";
            const Vector3d rock{8.0,11.0,-3.80};
            SimCore up; assert(up.load_json(drilled));
            if (up.arm_info(0).tool_attached) assert(up.detach_tool(0));
            assert(up.toggle_arm(0) && up.advance_ticks(10000000));
            assert(up.add_opening_outcrop(E,rock.x,rock.y,rock.z,0.35,40.0));
            assert(!up.tool_work_pose(0,E));   // out of reach from the spine
            const auto parked=[&](double x,double y,double z,double yaw) {
                auto g=deserialize_save_game(up.save_json());
                g.probes[0].probe.position_m={x,y,z};
                g.probes[0].probe.attitude_degrees={yaw,0,0};
                g.probes[0].probe.stored_energy_j=100000;
                SimCore s; assert(s.load_json(serialize_save_game(g)));
                return s.save_json();
            };
            const auto ground_clear=[](const SimCore& s) {
                for (const auto& p:s.arm_points(0)) if (p.z<-3.75) return false;
                return true;
            };
            // Side by side, turned, near, far along the hull.
            // {metres ahead of the hull's centre, metres to its left, heading}
            const double beside[][3]={{3.0,1.6,0.0},{2.0,1.5,0.0},{4.2,1.4,12.0},{3.0,2.0,90.0},{2.6,1.3,180.0},{3.6,1.8,-60.0}};
            int worked=0;
            for (const auto& b:beside) {
                const double h=b[2]*std::numbers::pi/180.0;
                const double a[3]={rock.x-b[0]*std::cos(h)-b[1]*std::sin(h),rock.y-b[0]*std::sin(h)+b[1]*std::cos(h),b[2]};
                SimCore s; assert(s.load_json(parked(a[0],a[1],-2.75,a[2])));
                assert(s.toggle_arm(0) && s.advance_ticks(4000000) && s.attach_tool(0));
                const auto pose=s.tool_work_pose(0,E);
                if (!pose) {std::fprintf(stderr,"no pose at %.1f %.1f %.0f\n",a[0],a[1],a[2]); assert(false);}
                const auto path=s.plan_arm_path(0,pose->shoulder_degrees,pose->elbow_degrees,pose->wrist_degrees);
                assert(path);
                for (const auto& w:*path) {
                    assert(s.set_joint_targets(0,w.shoulder_degrees,w.elbow_degrees,w.wrist_degrees));
                    for (int i=0;i<40;++i) assert(s.advance_ticks(100000) && ground_clear(s));
                }
                const auto gap=s.outcrop_tool_gap(E,0);
                assert(gap && *gap>=0.0 && *gap<0.10 && s.drill_blocker(0,E).empty());
                assert(s.start_drill_pass(0,E) && s.advance_ticks(SimCore::kDrillPassTicks+SimCore::kFixedStepTicks));
                assert(std::abs(s.inventory_kg("bulk:"+E)-SimCore::kDrillPassKg)<1e-9);
                const auto kept=s.save_json(); assert(!kept.empty() && s.load_json(kept) && s.save_json()==kept);
                ++worked;
            }
            // Too far away, the wrong side, and on the slope of the ramp.
            SimCore off; assert(off.load_json(parked(8.0,15.5,-2.75,0.0)) && !off.tool_work_pose(0,E));
            assert(off.load_json(parked(5.0,9.4,-2.75,0.0)) && !off.tool_work_pose(0,E));
            const double mid=-(2.75/9.4)*(6.0-0.80-0.5);
            assert(off.load_json(parked(0.0,6.0,mid,90.0)) && !off.toggle_arm(0) && !off.tool_work_pose(0,E));
            {
                // Sun furnace: placed from where the wreck stands, bakes while it is away.
                auto g=deserialize_save_game(up.save_json());
                auto& pr=g.probes[0];
                pr.probe.position_m={14.0,22.0,-2.75}; pr.probe.attitude_degrees={30.0,0,0}; pr.probe.stored_energy_j=100000;
                for (auto& d:pr.world_deposits) if (d.body_id==E) {d.remaining_kg-=14.0; d.extracted_kg+=14.0;}
                pr.probe.material_inventory_kg["bulk:"+E]+=5.0; pr.probe.storage_used_kg+=5.0;
                SimCore s; assert(s.load_json(serialize_save_game(g)));
                assert(s.furnace_service_blocker(0)=="Build the furnace first");
                assert(s.toggle_arm(0) && s.advance_ticks(4000000) && s.attach_tool(0));
                const auto reach=[&]() {
                    const auto pose=s.tool_work_pose(0,kSunFurnaceId); assert(pose);
                    const auto path=s.plan_arm_path(0,pose->shoulder_degrees,pose->elbow_degrees,pose->wrist_degrees); assert(path);
                    for (const auto& w:*path) {assert(s.set_joint_targets(0,w.shoulder_degrees,w.elbow_degrees,w.wrist_degrees)); assert(s.advance_ticks(4000000));}
                };
                reach();
                assert(s.furnace_build_blocker(0).starts_with("8 kg of drilled rock required"));
                g=deserialize_save_game(s.save_json());
                const double more=11.5-g.probes[0].probe.material_inventory_kg["bulk:"+E];
                g.probes[0].probe.material_inventory_kg["bulk:"+E]+=more; g.probes[0].probe.storage_used_kg+=more;
                assert(s.load_json(serialize_save_game(g)));
                const double bulk=s.probe_bulk_kg();
                {const auto why=s.furnace_build_blocker(0); if (!why.empty()) {std::fprintf(stderr,"FURNACE %s\n",why.c_str()); std::abort();}}
                assert(s.start_furnace_build(0) && s.outcrop_job_kind()=="furnace" && s.advance_ticks(SimCore::kFurnaceBuildTicks+SimCore::kFixedStepTicks));
                assert(s.furnace_built() && std::abs(s.probe_bulk_kg()-(bulk-8.0))<1e-9 && s.furnace_site_blocker().starts_with("The wreck had foil"));
                assert(s.furnace_next_rock()==E && s.start_furnace_service(0) && s.advance_ticks(SimCore::kFurnaceServiceTicks+SimCore::kFixedStepTicks));
                const auto* in=s.furnace_load(); assert(in && in->outcrop_id==E && in->rock_kg<=sun_furnace_max_load_kg);
                const double kg=in->rock_kg,wait=sun_furnace_seconds_left(*in,s.tick());
                assert(s.furnace_service_blocker(0).starts_with("Still baking"));
                const auto kept=s.save_json(); SimCore copy; assert(copy.load_json(kept) && copy.save_json()==kept);
                // The wait it promises is the wait it takes, whether stepped or jumped, and night adds nothing.
                assert(s.advance_ticks(static_cast<std::int64_t>((wait-2.0)*1e6)) && !s.furnace_done());
                assert(s.advance_ticks(4000000) && s.furnace_done());
                assert(std::abs(sun_furnace_heat_j(0,600000000)-360000.0)<1e-6 && sun_furnace_heat_j(150000000,450000000)==0.0);
                {double sum=0; for (std::int64_t t=0;t<600000000;t+=100000) sum+=sun_furnace_heat_w(t)*0.1; assert(std::abs(sum-360000.0)<200.0);}
                // It baked with the battery flat and the wreck asleep; now collect.
                g=deserialize_save_game(s.save_json()); g.probes[0].probe.stored_energy_j=60000; g.probes[0].probe.is_energy_depleted=false;
                assert(s.load_json(serialize_save_game(g)));
                s.allocate_power(0,50.0); s.allocate_power(2,25.0); s.advance_ticks(100000);
                const double tank=s.inventory_kg("propellant:gas");
                {const auto why=s.furnace_service_blocker(0); if (!why.empty()) {std::fprintf(stderr,"SERVICE %s\n",why.c_str()); std::abort();}}
                assert(s.start_furnace_service(0) && s.advance_ticks(SimCore::kFurnaceServiceTicks+SimCore::kFixedStepTicks));
                assert(std::abs(s.inventory_kg("propellant:gas")-tank-kg*outgas_measured_fraction_v1(E))<1e-9);
                std::printf("SUN_FURNACE %s | wait=%.0f s\n",s.last_outcrop_result().c_str(),wait);
                const auto taken=s.save_json(); assert(copy.load_json(taken) && copy.save_json()==taken);
                // Forged: gas before the light could bake it, rock never drilled, no furnace, a future load.
                for (int k=0;k<4;++k) {
                    auto f=deserialize_save_game(taken);
                    auto& p=f.probes[0];
                    if (k==0) p.furnace_loads[0].taken_tick=p.furnace_loads[0].load_tick+60000000;
                    else if (k==1) p.furnace_loads[0].outcrop_id="crash-crag-z";
                    else if (k==2) std::erase_if(p.opening_structures,[](const auto& st){return st.kind=="furnace";});
                    else f.simulation_tick=p.furnace_loads[0].load_tick-1;
                    bool loaded=false;
                    try {loaded=copy.load_json(serialize_save_game(f));} catch (const std::exception&) {}
                    assert(!loaded);
                }
                // Not on the spine, the ramp or beside its foot.
                for (const auto& at:{Vector3d{0,0,0},Vector3d{-3.0,14.0,-2.75}}) {
                    SimCore n; auto f=deserialize_save_game(up.save_json()); f.probes[0].probe.position_m=at;
                    assert(n.load_json(serialize_save_game(f)) && !n.furnace_site_blocker().empty());
                }
                std::printf("SUN_FURNACE_NATIVE_PASS\n");
                {
                    // Furnace tender: built from rock on board, then it keeps the furnace going alone.
                    assert(!s.tender() && s.tender_rock_blocker(E)=="Build the tender first");
                    assert(s.tender_build_blocker(0).starts_with("3 kg of drilled rock required"));
                    auto b=deserialize_save_game(s.save_json());
                    {auto& p=b.probes[0]; const double add=3.5-s.probe_bulk_kg();
                     for (auto& d:p.world_deposits) if (d.body_id==E) {d.remaining_kg-=add; d.extracted_kg+=add;}
                     p.probe.material_inventory_kg["bulk:"+E]+=add; p.probe.storage_used_kg+=add; p.probe.stored_energy_j=60000;}
                    assert(s.load_json(serialize_save_game(b)));
                    {
                        // Building uses up rock with no known gas first, however little there is of it.
                        const std::string A="crash-outcrop-a";
                        auto two=deserialize_save_game(s.save_json());
                        auto& p=two.probes[0];
                        for (auto& d:p.world_deposits) if (d.body_id==A) {d.remaining_kg-=3.2; d.extracted_kg+=3.2;}
                        p.probe.material_inventory_kg["bulk:"+A]+=3.2; p.probe.storage_used_kg+=3.2;
                        SimCore pick; assert(pick.load_json(serialize_save_game(two)));
                        assert(pick.outcrop_measured_gas_fraction(E) && !pick.outcrop_measured_gas_fraction(A));
                        const double gassy=pick.inventory_kg("bulk:"+E),plain=pick.inventory_kg("bulk:"+A);
                        assert(gassy>plain && pick.start_tender_build(0) && pick.advance_ticks(SimCore::kTenderBuildTicks+SimCore::kFixedStepTicks) && pick.tender());
                        assert(std::abs(pick.inventory_kg("bulk:"+E)-gassy)<1e-9 && std::abs(pick.inventory_kg("bulk:"+A)-(plain-3.0))<1e-9);
                    }
                    const double rock=s.probe_bulk_kg();
                    {const auto why=s.tender_build_blocker(0); if (!why.empty()) {std::fprintf(stderr,"TENDER %s\n",why.c_str()); std::abort();}}
                    assert(s.start_tender_build(0) && s.outcrop_job_kind()=="furnace_tender" && s.advance_ticks(SimCore::kTenderBuildTicks+SimCore::kFixedStepTicks));
                    if (!s.tender()) {std::fprintf(stderr,"TENDER %s\n",s.last_outcrop_result().c_str()); std::abort();}
                    assert(std::abs(s.probe_bulk_kg()-(rock-3.0))<1e-9 && !s.tender()->working);
                    assert(s.tender_build_blocker(0)=="The tender is already built" && !s.send_tender("crash-crag-z"));
                    {const auto r=s.tender_route(E); std::printf("TENDER_ROUTE %.2f m %s\n",r.length_m,r.blocker.c_str());}
                    // A crag nobody has measured can turn out dry. The first load shows it, with the next one already on
                    // the tender: it tips that out and stops, free to go to another crag.
                    {
                        const std::string dry="crash-crag-h";
                        assert(outgas_measured_fraction_v1(dry)<propellant_min_fraction);
                        SimCore d; assert(d.load_json(s.save_json()) && d.add_opening_outcrop(dry,16.0,16.0,-3.75,0.50,40.0));
                        if (!d.send_tender(dry)) {std::fprintf(stderr,"TENDER dry %s\n",d.tender_rock_blocker(dry).c_str()); std::abort();}
                        const auto baking=[&] {return d.furnace_load() && d.furnace_load()->outcrop_id==dry && d.tender()->state=="docked";};
                        for (int i=0;i<12000 && !baking();++i) d.advance_ticks(1000000);
                        assert(baking());
                        auto g=deserialize_save_game(d.save_json());
                        const double more=furnace_tender_cargo_kg-g.probes[0].furnace_tender->cargo_kg;
                        g.probes[0].furnace_tender->cargo_kg+=more;
                        for (auto& w:g.probes[0].world_deposits) if (w.body_id==dry) {w.remaining_kg-=more; w.extracted_kg+=more;}
                        assert(d.load_json(serialize_save_game(g)));
                        for (int i=0;i<12000 && d.tender()->working;++i) d.advance_ticks(1000000);
                        if (d.tender()->working || d.tender()->cargo_kg>1e-9 || !d.tender()->status.starts_with("This rock is dry") || !d.tender_rock_blocker(E).empty()) {
                            std::fprintf(stderr,"TENDER dry %s: %s, carrying %.2f, next: %s\n",dry.c_str(),d.tender()->status.c_str(),d.tender()->cargo_kg,d.tender_rock_blocker(E).c_str()); std::abort();
                        }
                        const auto kept=d.save_json(); SimCore again; assert(again.load_json(kept) && again.save_json()==kept);
                        std::printf("TENDER_DRY %s %s\n",dry.c_str(),d.tender()->status.c_str());
                    }
                    check_tender_orders(s.save_json());
                    check_tender_drive(s.save_json());
                    assert(!s.tender_rocks().empty() && s.tender_rocks()[0]==E && s.send_tender(E));
                    // The wreck goes away and lies dark. The tender works from sunlight alone.
                    b=deserialize_save_game(s.save_json());
                    b.probes[0].probe.position_m={-14.0,30.0,-2.75};
                    assert(s.load_json(serialize_save_game(b)));
                    std::set<std::string> seen;
                    std::string mid;
                    const std::size_t before=s.furnace_loads().size();
                    double held=0.0;
                    for (int i=0;i<12*1200;++i) {
                        assert(s.advance_ticks(1000000));
                        const auto& t=*s.tender();
                        if (seen.insert(t.state).second) {
                            // Saved in every state it passes through, it comes back identical.
                            const auto j=s.save_json();
                            if (!copy.load_json(j) || copy.save_json()!=j) {std::fprintf(stderr,"TENDER save %s\n",t.state.c_str()); std::abort();}
                            if (t.state=="to_dock") mid=j;
                        }
                        double cut=0.0;
                        for (const auto& l:s.furnace_loads()) cut+=l.rock_kg;
                        held=std::max(held,t.cargo_kg);
                        if (i%1200==0) std::printf("TENDER_DAY %d loads=%zu jar=%.2f battery=%.0f %s\n",i/600,s.furnace_loads().size(),s.tender_jar_kg(),t.battery_j,t.status.c_str());
                    }
                    assert(seen.size()==5 && std::abs(held-3.0)<1e-9 && s.furnace_loads().size()>before+3 && s.tender_jar_kg()>0.6);
                    double jar=0.0; for (const auto& l:s.furnace_loads()) if (l.by_tender) jar+=l.rock_kg*outgas_measured_fraction_v1(l.outcrop_id);
                    assert(std::abs(jar-s.tender_jar_kg())<1e-9 && s.tender_jar_kg()<=furnace_tender_jar_kg);
                    // Its gas is not on board until the wreck comes back for it.
                    const double before_tank=s.inventory_kg("propellant:gas");
                    assert(s.recall_tender()); assert(!s.recall_tender());
                    b=deserialize_save_game(s.save_json());
                    b.probes[0].probe.position_m={14.0,22.0,-2.75}; b.probes[0].probe.stored_energy_j=60000; b.probes[0].probe.is_energy_depleted=false;
                    if (!s.load_json(serialize_save_game(b))) {std::fprintf(stderr,"TENDER return refused\n"); std::abort();}
                    s.allocate_power(0,50.0); s.allocate_power(2,25.0); s.advance_ticks(100000);
                    for (int i=0;i<600 && s.tender()->state!="docked";++i) s.advance_ticks(1000000);
                    assert(s.tender()->state=="docked");
                    {const auto why=s.furnace_service_blocker(0); if (!why.empty()) {std::fprintf(stderr,"JAR %s\n",why.c_str()); std::abort();}}
                    // With room for only part of it, one visit takes the loads that fit and the rest keeps in the jar.
                    {
                        auto f=deserialize_save_game(s.save_json());
                        f.probes[0].probe.storage_capacity_kg=f.probes[0].probe.storage_used_kg+0.6*jar;
                        SimCore tight; assert(tight.load_json(serialize_save_game(f)));
                        tight.allocate_power(0,50.0); tight.allocate_power(2,25.0); tight.advance_ticks(100000);
                        const double fits=tight.jar_collect_kg();
                        assert(fits>0.0 && fits<=0.6*jar+1e-9 && tight.furnace_service_blocker(0).empty() && tight.start_furnace_service(0));
                        assert(tight.advance_ticks(SimCore::kFurnaceServiceTicks+SimCore::kFixedStepTicks));
                        assert(std::abs(tight.tender_jar_kg()-(jar-fits))<1e-9 || tight.tender_jar_kg()>jar-fits);   // a finished bake may have joined it
                        assert(!tight.furnace_done());
                        const auto j=tight.save_json(); assert(copy.load_json(j) && copy.save_json()==j);
                        std::printf("JAR_PART_PASS %s\n",tight.last_outcrop_result().c_str());
                    }
                    assert(s.start_furnace_service(0) && s.advance_ticks(SimCore::kFurnaceServiceTicks+SimCore::kFixedStepTicks));
                    assert(s.tender_jar_kg()==0.0 && s.inventory_kg("propellant:gas")>=before_tank+jar-1e-9);
                    std::printf("TENDER_COLLECT %s\n",s.last_outcrop_result().c_str());
                    const auto after=s.save_json(); assert(copy.load_json(after) && copy.save_json()==after);
                    // Forged: rock it never cut, off its route, no body, gas nobody took, a tank filled from the jar, another crag.
                    for (int k=0;k<7;++k) {
                        auto f=deserialize_save_game(mid);
                        auto& p=f.probes[0]; auto& t=*p.furnace_tender;
                        auto self=std::find_if(p.static_bodies.begin(),p.static_bodies.end(),[](const auto& x){return x.body_id==kFurnaceTenderId;});
                        if (k==0) for (auto& d:p.world_deposits) {if (d.body_id==E) {d.remaining_kg+=d.extracted_kg-2.0; d.extracted_kg=2.0;}}
                        if (k==1) self->center_m.x+=0.5;
                        if (k==2) p.static_bodies.erase(self);
                        if (k==3) p.furnace_tender.reset();
                        if (k==4) {p.probe.material_inventory_kg["propellant:gas"]+=0.2; p.probe.storage_used_kg+=0.2;}
                        if (k==5) t.outcrop_id="crash-outcrop-a";
                        if (k==6) t.battery_j=20000;
                        bool loaded=false;
                        try {loaded=copy.load_json(serialize_save_game(f));} catch (const std::exception&) {}
                        if (loaded) {std::fprintf(stderr,"TENDER forged %d loaded\n",k); std::abort();}
                    }
                    std::printf("TENDER_NATIVE_PASS\n");
                    // Sled (docs/DEPARTURE_MK1.md): cast from wreck metal, it lets the tender bring a full hearth at once.
                    auto g=deserialize_save_game(after); auto& p=g.probes[0]; auto clock=g.simulation_tick;
                    for (auto& r:p.specimen_provenance) if (r.source_radius_m && r.mechanical_model_version) {r.drop_test_tick=std::max<std::int64_t>(1,r.delivery_tick); break;}
                    for (const auto& sec:strip_sections) {const auto from=clock; clock+=static_cast<std::int64_t>(strip_seconds_v1(sec)*1e6)+1; p.flight_core_strips.push_back({sec.id,from,clock}); p.probe.mass_kg-=sec.mass_kg;}
                    p.salvage.taken_kg={{"debris-shield",24.0}};
                    if (!p.furnace_loads.empty() && p.furnace_loads.back().taken_tick<0) p.furnace_loads.pop_back();
                    for (int i=0;i<4;++i) {
                        SalvageMelt m{6.0,clock,-1};
                        clock+=static_cast<std::int64_t>((salvage_melt_seconds_left(m,clock)+5.0)*1e6); m.taken_tick=clock; p.salvage.melts.push_back(m);
                    }
                    p.salvage.parts={{"tender-sled",clock}};
                    g.simulation_tick=clock; p.probe.position_m={-14.0,30.0,-2.75};
                    p.furnace_tender->battery_j=furnace_tender_battery_j; p.furnace_tender->cargo_kg=0.0;
                    SimCore sled;
                    if (!sled.load_json(serialize_save_game(g))) {std::fprintf(stderr,"SLED save refused\n"); (void)deserialize_save_game(serialize_save_game(g)); std::abort();}
                    assert(sled.tender_cargo_max_kg()==tender_sled_cargo_kg);
                    assert(sled.add_opening_outcrop(kIceSeamId,-3.0,30.0,-3.75,0.55,ice_seam_kg));
                    if (!sled.send_tender(kIceSeamId)) {std::fprintf(stderr,"SLED %s\n",sled.tender_rock_blocker(kIceSeamId).c_str()); std::abort();}
                    // Called home with a crag's rock on board and sent to the ice instead, it tips that rock out and goes.
                    // Holding on to it once left the way to the launch without a next step.
                    {
                        auto f=g; auto& q=f.probes[0]; q.furnace_tender->cargo_kg=1.0;
                        assert(q.furnace_tender->outcrop_id==E && !q.furnace_tender->working);
                        for (auto& d:q.world_deposits) if (d.body_id==E) {d.remaining_kg-=1.0; d.extracted_kg+=1.0;}
                        SimCore other;
                        assert(other.load_json(serialize_save_game(f)) && other.add_opening_outcrop(kIceSeamId,-3.0,30.0,-3.75,0.55,ice_seam_kg));
                        assert(other.tender()->state=="docked" && other.tender()->cargo_kg==1.0);
                        const auto rocks=other.tender_rocks();
                        assert(std::find(rocks.begin(),rocks.end(),std::string(kIceSeamId))!=rocks.end());
                        assert(other.send_tender(kIceSeamId) && other.tender()->cargo_kg==0.0 && other.tender()->working);
                        const auto j=other.save_json(); assert(copy.load_json(j) && copy.save_json()==j);
                        // Sent back to the same rock it keeps its load.
                        SimCore same; assert(same.load_json(serialize_save_game(f)) && same.send_tender(E) && same.tender()->cargo_kg==1.0);
                    }
                    double most=0.0;
                    for (int i=0;i<12*600;++i) {
                        assert(sled.advance_ticks(1000000));
                        if (sled.tender()->cargo_kg>most+1e-9) {
                            most=sled.tender()->cargo_kg;
                            const auto j=sled.save_json(); assert(copy.load_json(j) && copy.save_json()==j);
                        }
                    }
                    if (std::abs(most-tender_sled_cargo_kg)>1e-9) {std::fprintf(stderr,"SLED most=%.2f left=%.1f %s\n",most,sled.outcrop_info(kIceSeamId).remaining_kg,sled.tender()->status.c_str()); std::abort();}
                    // In twelve light cycles with one dish it has carried and baked ice, not just moved rock.
                    assert(std::any_of(sled.furnace_loads().begin(),sled.furnace_loads().end(),[](const auto& l){return l.outcrop_id==kIceSeamId;}));
                    // Forged: a sled's worth of rock on a tender that has no sled.
                    {
                        auto f=deserialize_save_game(sled.save_json()); f.probes[0].salvage.parts.clear(); f.probes[0].furnace_tender->cargo_kg=tender_sled_cargo_kg;
                        bool loaded=false; try {loaded=copy.load_json(serialize_save_game(f));} catch (const std::exception&) {}
                        assert(!loaded);
                    }
                    // Departure readiness names the next thing missing and never lets a launch start without it.
                    assert(!sled.departure_blocker().empty() && !sled.departure_plan().valid==!(sled.installed_thruster() && sled.gravity_measured()));
                    std::printf("DEPARTURE_NATIVE %s\n",sled.departure_blocker().c_str());
                    std::printf("TENDER_SLED_NATIVE_PASS most=%.1f kg\n",most);
                    // Flyer (docs/FLYER_MK1.md): back at the furnace with the rest of the metal and ice gas in the jar.
                    {
                        if (sled.tender()->working) assert(sled.recall_tender());
                        for (int i=0;i<1200 && sled.tender()->state!="docked";++i) sled.advance_ticks(1000000);
                        auto f=deserialize_save_game(sled.save_json()); auto& q=f.probes[0].probe;
                        q.position_m={14.0,22.0,-2.75}; q.stored_energy_j=60000; q.is_energy_depleted=false;
                        q.material_inventory_kg[salvage_metal_lot]+=12.0; q.storage_used_kg+=12.0;
                        // A charge of ice the tender has baked and put by.
                        auto& loads=f.probes[0].furnace_loads; auto now=f.simulation_tick;
                        if (!loads.empty() && loads.back().taken_tick<0) loads.pop_back();
                        SunFurnaceLoad ice{kIceSeamId,5.0,now,-1,true};
                        now+=static_cast<std::int64_t>((sun_furnace_seconds_left(ice,now)+5.0)*1e6); ice.taken_tick=now; loads.push_back(ice);
                        now+=kAwakeningLightPeriodTicks-now%kAwakeningLightPeriodTicks;   // noon
                        f.simulation_tick=now;
                        SimCore ready;
                        if (!ready.load_json(serialize_save_game(f))) {std::fprintf(stderr,"FLYER save refused\n"); std::abort();}
                        ready.allocate_power(0,50.0); ready.allocate_power(2,25.0); ready.advance_ticks(100000);
                        check_flyer(ready.save_json());
                    }
                }
            }
            // The floor stops the arm: straight down is refused by the same guard the planner uses.
            assert(off.load_json(parked(7.0,12.8,-2.75,0.0)) && off.toggle_arm(0) && off.advance_ticks(4000000));
            assert(!off.plan_arm_path(0,90,0,0));
            // Its gas makes it worth the trip.
            assert(outgas_measured_fraction_v1(E)>1.5*outgas_measured_fraction_v1("crash-outcrop-a"));
            std::printf("FLOOR_ARM_NATIVE_PASS parked=%d gas=%.3f\n",worked,outgas_measured_fraction_v1(E));
        }
        {
            // Flight Recovery Mk I slice 5A: bake drilled outcrop rock for propellant.
            SimCore bake;
            assert(bake.load_json(drilled));
            const std::string A="crash-outcrop-a", cut="crash-outcrop-a-cut-01";
            assert(std::abs(bake.inventory_kg("bulk:"+A)-SimCore::kDrillPassKg)<1e-12);
            // Slice 5E: unmeasured rock may be assay-baked (only the battery stops it here); a run may not.
            assert(bake.bulk_degas_blocker(A).starts_with("Charge to ") && !bake.start_bulk_degas(A));
            assert(bake.propellant_run_blocker(A,0.01)=="Bake one batch by hand first: it measures this outcrop's gas");
            assert(bake.bulk_degas_blocker("crash-outcrop-z")=="Not a registered outcrop");
            const auto ow=bake.outgas_test_blocker(cut);
            if (!ow.empty()) std::fprintf(stderr,"outgas blocker: %s\n",ow.c_str());
            assert(ow.empty() && bake.run_research_question(cut,"outgas_test").accepted);
            assert(bake.outcrop_measured_gas_fraction(A) && *bake.outcrop_measured_gas_fraction(A)==outgas_measured_fraction_v1(A));
            // The cache hands over rock known to hold gas first, and otherwise the largest stock.
            assert(bake.cache_take_key({{"bulk:"+A,9.5},{"bulk:crash-outcrop-b",35.4}})=="bulk:"+A);
            assert(bake.cache_take_key({{"bulk:crash-outcrop-b",35.4},{"bulk:crash-outcrop-c",40.0}})=="bulk:crash-outcrop-c");
            assert(bake.cache_take_key({}).empty());
            bake.set_solar_star({0,0,1},1e9,0);
            const auto charge=[&](double j){
                assert(bake.allocate_power(0,0));
                for (int guard=0; bake.stored_energy_j()<j; ++guard) { assert(guard<4000); assert(bake.advance_ticks(10000000)); }
                assert(bake.allocate_power(0,50) && bake.allocate_power(2,25));
            };
            const double need=bulk_degas_energy_j_v1(A,bulk_degas_batch_kg);
            charge(bake.bulk_degas_reserve_j(A)+1000.0);
            const auto bw=bake.bulk_degas_blocker(A);
            if (!bw.empty()) std::fprintf(stderr,"bake blocker: %s\n",bw.c_str());
            // Interrupted bake: energy spent, rock unchanged, no batch.
            assert(bake.start_bulk_degas(A) && bake.bulk_degas_job() && !bake.start_bulk_degas(A));
            assert(bake.save_json().empty() && !bake.load_json(drilled));
            assert(!bake.run_research_question(cut,"outgas_test").accepted && !bake.drill_blocker(0,A).empty());
            assert(!bake.seat_campaign_crusher(cut));
            const double e_mid=bake.stored_energy_j();
            assert(bake.advance_ticks(10000000) && bake.bulk_degas_job());
            assert(bake.stop_bulk_degas() && !bake.bulk_degas_job() && bake.bulk_degas_batches().empty());
            assert(bake.stored_energy_j()<e_mid+1e-6 && std::abs(bake.inventory_kg("bulk:"+A)-SimCore::kDrillPassKg)<1e-12);
            assert(bake.inventory_kg(propellant_lot)==0.0 && bake.last_bulk_degas_result().starts_with("Bake stopped"));
            // Full bake.
            assert(bake.allocate_power(0,0) && bake.allocate_power(0,50));
            assert(bake.bulk_degas_reserve_j(A)>need && bake.bulk_degas_reserve_j(A)<bake.energy_capacity_j());
            if (bake.stored_energy_j()>=bake.bulk_degas_reserve_j(A)) assert(bake.bulk_degas_blocker(A).empty());
            charge(bake.bulk_degas_reserve_j(A)+1000.0);
            const double gas0=bake.inventory_kg(propellant_lot);
            assert(bake.start_bulk_degas(A));
            int steps=0;
            for (; steps<4000 && bake.bulk_degas_job(); ++steps) {
                assert(bake.advance_ticks(10000000));
            }
            if (bake.bulk_degas_batches().empty()) std::fprintf(stderr,"bake result: %s\n",bake.last_bulk_degas_result().c_str());
            assert(!bake.bulk_degas_job() && bake.bulk_degas_batches().size()==1);
            const auto& b=bake.bulk_degas_batches()[0];
            const double gas=bulk_degas_gas_kg_v1(A,bulk_degas_batch_kg);
            assert(b.outcrop_id==A && b.rock_kg==bulk_degas_batch_kg && b.gas_kg==gas && b.energy_j==need);
            assert(double(b.end_tick-b.start_tick)/SimulationClock::TicksPerSecond+1e-9>=bulk_degas_seconds_v1(A,bulk_degas_batch_kg));
            assert(std::abs(bake.inventory_kg("bulk:"+A)-(SimCore::kDrillPassKg-bulk_degas_batch_kg))<1e-12);
            assert(std::abs(bake.inventory_kg(propellant_lot)-gas0-gas)<1e-12);
            assert(std::abs(bake.inventory_kg(degassed_rock_lot(A))-(bulk_degas_batch_kg-gas))<1e-12);
            assert(bake.bulk_degas_blocker(A).starts_with("Charge to"));  // rock left; battery drained
            const auto baked=bake.save_json();
            {
                // Slice 5E assay bake: the same rock baked without an outgas test measures its own gas.
                SimCore assay; assert(assay.load_json(drilled) && !assay.outcrop_measured_gas_fraction(A));
                assay.set_solar_star({0,0,1},1e9,0);
                assert(assay.allocate_power(0,50) && assay.allocate_power(2,25));
                const double target=assay.bulk_degas_reserve_j(A)+1000.0;
                assert(assay.allocate_power(0,0));
                for (int guard=0; assay.stored_energy_j()<target; ++guard) { assert(guard<4000); assert(assay.advance_ticks(10000000)); }
                assert(assay.allocate_power(0,50) && assay.allocate_power(2,25));
                const auto w=assay.bulk_degas_blocker(A);
                if (!w.empty()) std::fprintf(stderr,"assay blocker: %s\n",w.c_str());
                assert(w.empty() && assay.start_bulk_degas(A));
                for (int i=0;i<4000 && assay.bulk_degas_job();++i) assert(assay.advance_ticks(10000000));
                char want[96]; std::snprintf(want,sizeof(want),"Assay bake: this outcrop's rock holds %.1f%% gas (worth baking). ",100*outgas_measured_fraction_v1(A));
                if (!assay.last_bulk_degas_result().starts_with(want)) std::fprintf(stderr,"assay: %s\n",assay.last_bulk_degas_result().c_str());
                assert(assay.bulk_degas_batches().size()==1 && assay.last_bulk_degas_result().starts_with(want));
                assert(assay.outcrop_measured_gas_fraction(A) && *assay.outcrop_measured_gas_fraction(A)==outgas_measured_fraction_v1(A));
                const auto saved=assay.save_json();
                SimCore again; assert(!saved.empty() && again.load_json(saved) && again.save_json()==saved && again.outcrop_measured_gas_fraction(A));
                std::printf("ASSAY_BAKE_NATIVE_PASS fraction=%.3f gas_g=%.1f restored=yes\n",outgas_measured_fraction_v1(A),1000*assay.bulk_degas_batches()[0].gas_kg);
            }
            assert(!baked.empty() && bake.load_json(baked) && bake.save_json()==baked && bake.bulk_degas_batches().size()==1);
            {
                auto f=deserialize_save_game(baked);
                f.probes[0].probe.material_inventory_kg[propellant_lot]+=0.001;    // gas from nowhere
                assert(!bake.load_json(serialize_save_game(f)) && bake.save_json()==baked);
                f=deserialize_save_game(baked);
                f.probes[0].probe.material_inventory_kg[degassed_rock_lot(A)]+=0.1;  // rock from nowhere
                assert(!bake.load_json(serialize_save_game(f)) && bake.save_json()==baked);
                f=deserialize_save_game(baked);
                f.probes[0].bulk_degas_batches[0].gas_kg*=2;                        // inflated yield
                assert(!bake.load_json(serialize_save_game(f)) && bake.save_json()==baked);
                f=deserialize_save_game(baked);
                f.probes[0].bulk_degas_batches.push_back(f.probes[0].bulk_degas_batches[0]);  // overlapping duplicate
                assert(!bake.load_json(serialize_save_game(f)) && bake.save_json()==baked);
                f=deserialize_save_game(baked);
                for (auto& r:f.probes[0].specimen_provenance) r.outgas_test_tick.reset();   // slice 5E: the bake itself is the assay
                assert(bake.load_json(serialize_save_game(f)) && bake.outcrop_measured_gas_fraction(A) && bake.load_json(baked) && bake.save_json()==baked);
                {
                    // A dry outcrop may be assay-baked once; a second batch after that measurement is refused.
                    const std::string dry="crash-outcrop-b";
                    assert(!bulk_degas_worthwhile_v1(dry));
                    auto g=deserialize_save_game(baked);
                    auto dep=*std::find_if(g.probes[0].world_deposits.begin(),g.probes[0].world_deposits.end(),[&](const auto& w){return w.body_id==A;});
                    dep.body_id=dry; dep.material_id="outcrop:"+dry; g.probes[0].world_deposits.push_back(dep);
                    auto body=*std::find_if(g.probes[0].static_bodies.begin(),g.probes[0].static_bodies.end(),[&](const auto& w){return w.body_id==A;});
                    body.body_id=dry; body.center_m.x+=20.0; g.probes[0].static_bodies.push_back(body);
                    auto b2=g.probes[0].bulk_degas_batches[0];
                    b2.outcrop_id=dry; b2.gas_kg=bulk_degas_gas_kg_v1(dry,b2.rock_kg); b2.energy_j=bulk_degas_energy_j_v1(dry,b2.rock_kg);
                    const auto span=std::int64_t(bulk_degas_seconds_v1(dry,b2.rock_kg)*SimulationClock::TicksPerSecond)+1;
                    b2.start_tick=g.probes[0].bulk_degas_batches[0].end_tick; b2.end_tick=b2.start_tick+span;
                    g.probes[0].bulk_degas_batches.push_back(b2);
                    auto b3=b2; b3.start_tick=b2.end_tick; b3.end_tick=b3.start_tick+span;
                    g.probes[0].bulk_degas_batches.push_back(b3);
                    std::string why;
                    try { (void)deserialize_save_game(serialize_save_game(g)); } catch (const std::exception& e) { why=e.what(); }
                    if (why!="bulk degassing a measured dry outcrop") std::fprintf(stderr,"dry forgery: %s\n",why.c_str());
                    assert(why=="bulk degassing a measured dry outcrop");
                    assert(!bake.load_json(serialize_save_game(g)) && bake.save_json()==baked);
                }
                f=deserialize_save_game(baked);
                f.probes[0].bulk_degas_batches[0].end_tick=f.probes[0].bulk_degas_batches[0].start_tick+1;  // too fast
                assert(!bake.load_json(serialize_save_game(f)) && bake.save_json()==baked);
                f=deserialize_save_game(baked);
                f.probes[0].probe.material_inventory_kg["bulk:"+A]=SimCore::kDrillPassKg;  // baked rock re-appears
                assert(!bake.load_json(serialize_save_game(f)) && bake.save_json()==baked);
            }
            const auto fr=bake.flight_readiness();
            std::printf("BULK_DEGAS_NATIVE_PASS batch_gas_g=%.1f energy_kj=%.1f seconds=%.0f tank_g=%.1f\n",
                1000*gas,need/1000,double(b.end_tick-b.start_tick)/SimulationClock::TicksPerSecond,1000*fr.propellant_kg);
            // Slice 5D: the unattended propellant run (drill -> bake -> hibernate and recharge).
            {
                const double tank0=bake.inventory_kg(propellant_lot);
                assert(bake.propellant_run_blocker(A,tank0)=="The tank already holds that much gas");
                assert(bake.propellant_run_blocker(A,-1)=="Choose how much gas to bank");
                assert(bake.propellant_run_blocker("crash-outcrop-z",1)=="Not a registered outcrop");
                for (int arm:{0,1}) if (bake.arm_info(arm).tool_attached) assert(bake.detach_tool(arm));
                // No arm at the face: only the 0.25 kg in storage counts.
                const auto why0=bake.propellant_run_blocker(A,tank0+2*gas);
                if (!why0.starts_with("Only ")) std::fprintf(stderr,"run blocker: %s\n",why0.c_str());
                assert(why0.starts_with("Only ") && why0.find("put an arm at the face")!=std::string::npos);
                assert(bake.propellant_run_blocker(A,tank0+gas).empty());
                assert(bake.attach_tool(0));
                const auto why=bake.propellant_run_blocker(A,tank0+4*gas);
                if (!why.empty()) std::fprintf(stderr,"run blocker: %s (drill: %s)\n",why.c_str(),bake.drill_blocker(0,A).c_str());
                assert(why.empty());
                const auto loads=bake.power_allocations();
                const double rock0=bake.outcrop_info(A).drilled_kg;
                const auto batches0=bake.bulk_degas_batches().size();
                const auto t0=bake.tick();
                assert(bake.start_propellant_run(A,tank0+4*gas) && bake.propellant_run());
                assert(bake.propellant_run_blocker(A,1)=="A propellant run is already active" && !bake.start_propellant_run(A,1));
                bool saw_charge=false, saved_mid=false;
                for (int guard=0; bake.propellant_run(); ++guard) {
                    assert(guard<200000);
                    assert(bake.advance_ticks(10000000));
                    if (bake.propellant_run() && bake.propellant_run()->charging) {
                        saw_charge=true;
                        for (double w:bake.power_allocations()) assert(w==0.0);
                        if (!saved_mid) { const auto mid=bake.save_json(); assert(!mid.empty()); saved_mid=true; }
                    }
                }
                const auto& res=bake.last_propellant_run_result();
                if (!res.starts_with("Propellant run complete.")) std::fprintf(stderr,"%s\n",res.c_str());
                assert(res.starts_with("Propellant run complete.") && saw_charge && saved_mid);
                assert(std::abs(bake.inventory_kg(propellant_lot)-(tank0+4*gas))<1e-9);
                assert(bake.bulk_degas_batches().size()==batches0+4);
                assert(std::abs(bake.outcrop_info(A).drilled_kg-(rock0+2*SimCore::kDrillPassKg))<1e-9);
                assert(bake.power_allocations()==loads);
                const double hours=double(bake.tick()-t0)/SimulationClock::TicksPerSecond/3600.0;
                // Real gas, real batches: the save loads with no test hook.
                const auto banked=bake.save_json();
                SimCore back; assert(!banked.empty() && back.load_json(banked) && back.save_json()==banked);
                // A hand power change while charging ends the run and keeps the change.
                const double tank1=bake.inventory_kg(propellant_lot);
                assert(bake.start_propellant_run(A,tank1+2*gas));
                for (int guard=0; bake.propellant_run() && !bake.propellant_run()->charging; ++guard) { assert(guard<20000); assert(bake.advance_ticks(10000000)); }
                assert(bake.propellant_run() && bake.propellant_run()->charging);
                assert(bake.allocate_power(2,25) && bake.advance_ticks(10000000) && !bake.propellant_run());
                assert(bake.last_propellant_run_result().starts_with("Propellant run stopped: power was changed by hand."));
                assert(bake.power_allocations()[2]==25);
                // Stop while charging restores the loads it isolated; loading a save ends a run.
                assert(bake.allocate_power(0,loads[0]));
                if (!bake.propellant_run_blocker(A,bake.inventory_kg(propellant_lot)+gas).empty())
                    std::fprintf(stderr,"run blocker 2: %s\n",bake.propellant_run_blocker(A,bake.inventory_kg(propellant_lot)+gas).c_str());
                assert(bake.start_propellant_run(A,bake.inventory_kg(propellant_lot)+gas));
                for (int guard=0; bake.propellant_run() && !bake.propellant_run()->charging; ++guard) { assert(guard<20000); assert(bake.advance_ticks(10000000)); }
                if (bake.propellant_run()) {
                    assert(bake.stop_propellant_run() && !bake.propellant_run() && bake.power_allocations()==loads);
                    assert(bake.last_propellant_run_result().starts_with("Propellant run stopped by command."));
                }
                assert(bake.start_propellant_run(A,bake.inventory_kg(propellant_lot)+gas) && bake.load_json(banked) && !bake.propellant_run());
                std::printf("PROPELLANT_RUN_NATIVE_PASS batches=4 passes=2 gas_g=%.1f sim_h=%.2f restored=yes save=real\n",4000*gas,hours);
            }
        }
        // Fix_It repairs never consume the fitted drill bit (Codex review on #665).
        SimCore repair;
        assert(repair.load_json(drilled));
        repair.enable_fix_it(true);
        assert(repair.advance_ticks(30000000));
        assert(repair.inventory_kg(SimCore::drill_bit_key("awakening-lot-02"))==0.31);
        const auto repaired=repair.save_json();
        SimCore reloaded;
        assert(!repaired.empty() && reloaded.load_json(repaired));

        // Mine slice 3: storage cache built from drilled rock (same site as crash_site.gd CACHE).
        site.set_solar_star({0,0,1},1e9,0);
        assert(site.attach_tool(0));
        const auto recharge=[&](double j){
            assert(site.allocate_power(0,0));
            for (int guard=0; site.stored_energy_j()<j; ++guard) {
                if (guard>2000) { std::fprintf(stderr,"RECHARGE stuck at %f J\n",site.stored_energy_j()); std::abort(); }
                assert(site.advance_ticks(10000000));
            }
            assert(site.allocate_power(0,50) && site.allocate_power(2,25));
        };
        while (site.outcrop_info("crash-outcrop-a").bulk_stock_kg<6.0-1e-9) {
            recharge(SimCore::kDrillPassJ+5000.0);  // plus 60 s of CPU and optics load
            assert(site.drill_blocker(0,"crash-outcrop-a").empty());
            assert(site.start_drill_pass(0,"crash-outcrop-a") && site.advance_ticks(SimCore::kDrillPassTicks+SimCore::kFixedStepTicks));
        }
        const Vector3d cache{2.737,-2.095,-3.845};
        assert(site.cache_build_blocker(0,"crash-cache-a",{1.646,-2.033,-3.801},0.30)=="Cache site is obstructed");
        follow(55,60,40);
        recharge(SimCore::kCacheBuildJ+5000.0);
        assert(std::abs(*site.tool_gap_to(0,cache,0.30)-0.03)<0.005);
        assert(site.cache_build_blocker(0,"crash-cache-a",cache,0.30).empty());
        assert(site.cache_transfer_blocker(0,"crash-cache-a",true)=="No cache built");
        assert(site.start_cache_build(0,"crash-cache-a",cache,0.30) && site.outcrop_job_kind()=="build" && site.save_json().empty());
        assert(site.advance_ticks(SimCore::kCacheBuildTicks+SimCore::kFixedStepTicks));
        auto cinfo=site.cache_info("crash-cache-a");
        assert(cinfo.exists && cinfo.stored_kg==0.0 && cinfo.tool_gap_m>=0.0);
        assert(std::abs(site.outcrop_info("crash-outcrop-a").bulk_stock_kg-1.0)<1e-9);
        assert(site.cache_build_blocker(0,"crash-cache-a",cache,0.30)=="Cache already built");
        recharge(2000.0);
        assert(site.start_cache_transfer(0,"crash-cache-a",true) && site.advance_ticks(SimCore::kCacheTransferTicks+SimCore::kFixedStepTicks));
        cinfo=site.cache_info("crash-cache-a");
        assert(std::abs(cinfo.stored_kg-1.0)<1e-9 && site.outcrop_info("crash-outcrop-a").bulk_stock_kg<1e-9);
        assert(site.cache_transfer_blocker(0,"crash-cache-a",true)=="No drilled rock in probe storage");
        // Interrupted transfer moves nothing.
        assert(site.start_cache_transfer(0,"crash-cache-a",false) && site.advance_ticks(1000000) && site.detach_tool(0));
        assert(site.advance_ticks(SimCore::kFixedStepTicks) && std::abs(site.cache_info("crash-cache-a").stored_kg-1.0)<1e-9);
        assert(site.attach_tool(0));
        const auto cached=site.save_json();
        SimCore fifth;
        assert(!cached.empty() && fifth.load_json(cached) && fifth.save_json()==cached);
        assert(std::abs(fifth.cache_info("crash-cache-a").stored_kg-1.0)<1e-9);
        auto bad=deserialize_save_game(cached);
        bad.probes[0].opening_structures[0].stored_material_kg["bulk:crash-outcrop-a"]=50.0;
        assert(!fifth.load_json(serialize_save_game(bad)));
        bad=deserialize_save_game(cached);
        std::erase_if(bad.probes[0].static_bodies,[](const auto& b){return b.body_id=="crash-cache-a";});
        assert(!fifth.load_json(serialize_save_game(bad)));
        assert(fifth.save_json()==cached);
        recharge(2000.0);
        assert(site.start_cache_transfer(0,"crash-cache-a",false) && site.advance_ticks(SimCore::kCacheTransferTicks+SimCore::kFixedStepTicks));
        assert(site.cache_info("crash-cache-a").stored_kg<1e-9 && std::abs(site.outcrop_info("crash-outcrop-a").bulk_stock_kg-1.0)<1e-9);

        // Mine slice 4: research station built from cache rock (same site as crash_site.gd STATION).
        const Vector3d station{3.153,-1.294,-3.746};
        const Vector3d bench{3.263,-1.355,-3.332};
        assert(site.station_build_blocker(0,"crash-station-a",station,0.25)=="8 kg of rock in the cache required");
        while (site.outcrop_info("crash-outcrop-a").bulk_stock_kg<9.0-1e-9) {
            recharge(SimCore::kDrillPassJ+5000.0);
            follow(70,60,60);
            assert(site.drill_blocker(0,"crash-outcrop-a").empty());
            assert(site.start_drill_pass(0,"crash-outcrop-a") && site.advance_ticks(SimCore::kDrillPassTicks+SimCore::kFixedStepTicks));
        }
        follow(55,60,40);
        while (site.probe_bulk_kg()>1e-9) {
            recharge(2000.0);
            assert(site.cache_transfer_blocker(0,"crash-cache-a",true).empty());
            assert(site.start_cache_transfer(0,"crash-cache-a",true) && site.advance_ticks(SimCore::kCacheTransferTicks+SimCore::kFixedStepTicks));
        }
        assert(std::abs(site.cache_info("crash-cache-a").stored_kg-9.0)<1e-9);
        follow(65,30,60);
        recharge(SimCore::kStationBuildJ+8000.0);
        assert(site.station_build_blocker(0,"crash-station-a",station,0.25).empty());
        assert(site.portion_blocker(0,"crash-station-a",bench)=="No research station built");
        assert(site.start_station_build(0,"crash-station-a",station,0.25) && site.outcrop_job_kind()=="station" && site.save_json().empty());
        assert(site.advance_ticks(SimCore::kStationBuildTicks+SimCore::kFixedStepTicks));
        auto sinfo=site.station_info("crash-station-a");
        assert(sinfo.exists && sinfo.tool_gap_m>=0.0 && std::abs(sinfo.cache_rock_kg-1.0)<1e-9);
        assert(sinfo.source_outcrop=="crash-outcrop-a" && sinfo.portions==0 && sinfo.next_portion=="crash-outcrop-a:portion-01");
        assert(site.station_build_blocker(0,"crash-station-a",station,0.25)=="Research station already built");
        recharge(2000.0);
        assert(site.portion_blocker(0,"crash-station-a",station)=="Pickup point is not at the station");
        assert(site.portion_blocker(0,"crash-station-a",bench).empty());
        // Interrupted preparation uses no rock.
        assert(site.start_portion(0,"crash-station-a",bench) && site.outcrop_job_kind()=="portion" && site.advance_ticks(1000000));
        assert(site.detach_tool(0) && site.advance_ticks(SimCore::kFixedStepTicks) && site.outcrop_job_kind().empty());
        assert(std::abs(site.station_info("crash-station-a").cache_rock_kg-1.0)<1e-9 && site.station_info("crash-station-a").portions==0);
        assert(site.attach_tool(0));
        recharge(2000.0);
        {
            // A large sample holds enough rock for one part; it saves and loads.
            SimCore big;
            assert(big.load_json(site.save_json()));
            if (big.arm_info(0).deployment_fraction==0) assert(big.toggle_arm(0) && big.advance_ticks(4000000));
            if (!big.arm_info(0).tool_attached) assert(big.attach_tool(0));
            const auto why=big.portion_blocker(0,"crash-station-a",bench,{},true);
            if (!why.empty()) { std::fprintf(stderr,"LARGE %s\n",why.c_str()); std::abort(); }
            assert(big.start_portion(0,"crash-station-a",bench,{},true) && big.advance_ticks(SimCore::kPortionTicks+SimCore::kFixedStepTicks));
            assert(std::abs(big.station_info("crash-station-a").cache_rock_kg-0.7)<1e-9 && big.station_info("crash-station-a").portions==1);
            const auto large=big.save_json();
            SimCore again;
            assert(!large.empty() && again.load_json(large) && again.save_json()==large);
            auto forged=deserialize_save_game(large);
            for (auto& b:forged.probes[0].static_bodies) if (b.body_id=="crash-outcrop-a:portion-01") b.sample_mass_kg=0.2;
            assert(!again.load_json(serialize_save_game(forged)));
        }
        assert(site.start_portion(0,"crash-station-a",bench) && site.advance_ticks(SimCore::kPortionTicks+SimCore::kFixedStepTicks));
        sinfo=site.station_info("crash-station-a");
        assert(sinfo.portions==1 && sinfo.loose_portion=="crash-outcrop-a:portion-01" && std::abs(sinfo.cache_rock_kg-0.9)<1e-9);
        assert(site.portion_blocker(0,"crash-station-a",bench)=="Collect the loose test portion first");
        // Same material as the outcrop it came from.
        assert(everward::simulation::material_source_key("crash-outcrop-a:portion-01")=="crash-outcrop-a");
        const auto stationed=site.save_json();
        SimCore sixth;
        assert(!stationed.empty() && sixth.load_json(stationed) && sixth.save_json()==stationed);
        assert(sixth.station_info("crash-station-a").exists && sixth.station_info("crash-station-a").loose_portion=="crash-outcrop-a:portion-01");
        auto forged_station=deserialize_save_game(stationed);
        std::erase_if(forged_station.probes[0].opening_structures,[](const auto& st){return st.kind=="cache";});
        std::erase_if(forged_station.probes[0].static_bodies,[](const auto& b){return b.body_id=="crash-cache-a";});
        assert(!sixth.load_json(serialize_save_game(forged_station)));
        forged_station=deserialize_save_game(stationed);
        for (auto& b:forged_station.probes[0].static_bodies) if (b.body_id=="crash-outcrop-a:portion-01") b.sample_mass_kg=0.5;
        assert(!sixth.load_json(serialize_save_game(forged_station)));
        assert(sixth.save_json()==stationed);

        // Mine slice 5: mining bot built at the station (same route as crash_site.gd BOT).
        const Vector3d dock{2.86,-2.93,-3.65}, cache_stop{2.80,-2.53,-3.65}, outcrop_stop{1.70,-2.49,-3.65};
        // Bank the loose portion first so the bench is clear (not required by the bot).
        assert(site.bot_build_blocker(0,"crash-bot-01","crash-station-a",dock,cache_stop,outcrop_stop)=="4 kg of rock in the cache required");
        while (site.outcrop_info("crash-outcrop-a").bulk_stock_kg<4.0-1e-9) {
            recharge(SimCore::kDrillPassJ+5000.0);
            follow(70,60,60);
            assert(site.start_drill_pass(0,"crash-outcrop-a") && site.advance_ticks(SimCore::kDrillPassTicks+SimCore::kFixedStepTicks));
        }
        follow(55,60,40);
        while (site.probe_bulk_kg()>1e-9) {
            recharge(2000.0);
            assert(site.start_cache_transfer(0,"crash-cache-a",true) && site.advance_ticks(SimCore::kCacheTransferTicks+SimCore::kFixedStepTicks));
        }
        follow(65,30,60);
        recharge(SimCore::kBotBuildJ+12000.0);
        assert(site.bot_build_blocker(0,"crash-bot-01","crash-station-a",{2.737,-2.095,-3.6},cache_stop,outcrop_stop).starts_with("Dock: Route is blocked by crash-cache-a"));
        assert(site.bot_build_blocker(0,"crash-bot-01","crash-station-a",dock,cache_stop,{1.70,-2.9,-3.65})=="Outcrop stop is not at the outcrop");
        {
            const auto blk=site.bot_build_blocker(0,"crash-bot-01","crash-station-a",dock,cache_stop,outcrop_stop);
            if (!blk.empty()) { std::fprintf(stderr,"BOT BLOCKER %s\n",blk.c_str()); std::abort(); }
        }
        const auto probe_bit=site.fitted_drill_bit();
        const double bit_kg=site.inventory_kg("drill-bit:"+probe_bit);
        const auto bit=worker_integral_bit_id("crash-bot-01");
        const double rock_before=site.station_info("crash-station-a").cache_rock_kg;
        assert(site.start_bot_build(0,"crash-bot-01","crash-station-a",dock,cache_stop,outcrop_stop));
        assert(site.detach_tool(0) && site.advance_ticks(SimCore::kFixedStepTicks));
        assert(site.outcrop_job_kind().empty() && !site.bot_info("crash-bot-01").exists);
        assert(site.station_info("crash-station-a").cache_rock_kg==rock_before &&
               site.fitted_drill_bit()==probe_bit && site.inventory_kg("drill-bit:"+probe_bit)==bit_kg);
        assert(site.attach_tool(0));
        recharge(SimCore::kBotBuildJ+12000.0);
        follow(65,30,60);
        assert(site.start_bot_build(0,"crash-bot-01","crash-station-a",dock,cache_stop,outcrop_stop) && site.outcrop_job_kind()=="bot");
        assert(site.advance_ticks(SimCore::kBotBuildTicks+SimCore::kFixedStepTicks));
        auto binfo=site.bot_info("crash-bot-01");
        assert(binfo.exists && binfo.bot.state=="docked" && binfo.bot.battery_j==0.0 && binfo.bot.drill_bit_lot==bit);
        assert(site.fitted_drill_bit()==probe_bit && site.inventory_kg("drill-bit:"+probe_bit)==bit_kg);
        assert(binfo.bot.drill_bit_kg==kWorkerIntegralBitKg && bit!=probe_bit);
        assert(std::abs(site.station_info("crash-station-a").cache_rock_kg-(rock_before-4.0))<1e-9);
        assert(site.drill_blocker(0,"crash-outcrop-a")!="Grind a drill bit from a hard lot first");
        const auto bot_saved=site.save_json();
        SimCore seventh;
        assert(!bot_saved.empty() && seventh.load_json(bot_saved) && seventh.save_json()==bot_saved);
        // Work: charge, drive, drill twice, unload into the cache.
        const double cache_before=site.cache_info("crash-cache-a").stored_kg;
        const double extracted_before=site.outcrop_info("crash-outcrop-a").extracted_kg;
        assert(site.set_bot_working("crash-bot-01",true));
        std::string mid_save;
        for (int guard=0; site.cache_info("crash-cache-a").stored_kg<cache_before+1.0-1e-9; ++guard) {
            if (guard>4000) { std::fprintf(stderr,"BOT stuck: %s %s\n",site.bot_info("crash-bot-01").bot.state.c_str(),site.bot_info("crash-bot-01").bot.status.c_str()); std::abort(); }
            assert(site.advance_ticks(1000000));
            if (mid_save.empty() && site.bot_info("crash-bot-01").bot.state=="drilling") mid_save=site.save_json();
        }
        assert(!mid_save.empty());
        assert(std::abs(site.outcrop_info("crash-outcrop-a").extracted_kg-(extracted_before+1.0))<1e-9);
        // A save taken mid-pass restores the pass and replays identically.
        SimCore eighth;
        assert(eighth.load_json(mid_save) && eighth.save_json()==mid_save && eighth.bot_info("crash-bot-01").bot.state=="drilling");
        auto forged_bot=deserialize_save_game(mid_save);
        forged_bot.probes[0].worker_bots[0].cargo_kg=1.0;
        forged_bot.probes[0].worker_bots[0].battery_j=99999.0;
        assert(!eighth.load_json(serialize_save_game(forged_bot)));
        forged_bot=deserialize_save_game(mid_save);
        forged_bot.probes[0].worker_bots[0].drill_bit_kg=0.2;
        assert(!eighth.load_json(serialize_save_game(forged_bot)));
        forged_bot=deserialize_save_game(mid_save);
        forged_bot.probes[0].worker_bots[0].drill_bit_lot=worker_integral_bit_id("crash-bot-02");
        assert(!eighth.load_json(serialize_save_game(forged_bot)));
        forged_bot=deserialize_save_game(mid_save);
        forged_bot.probes[0].worker_bots[0].drill_bit_lot=probe_bit;
        forged_bot.probes[0].worker_bots[0].drill_bit_kg=bit_kg;
        assert(!eighth.load_json(serialize_save_game(forged_bot)));
        // A miner from before they had drills of their own holds the probe's bit: the probe gets it back, once.
        forged_bot=deserialize_save_game(mid_save);
        forged_bot.probes[0].worker_bots[0].drill_bit_lot=probe_bit;
        forged_bot.probes[0].worker_bots[0].drill_bit_kg=bit_kg;
        forged_bot.probes[0].probe.material_inventory_kg.erase("drill-bit:"+probe_bit);
        forged_bot.probes[0].probe.storage_used_kg-=bit_kg;
        {
            SimCore old;
            assert(old.load_json(serialize_save_game(forged_bot)) && old.fitted_drill_bit().empty());
            assert(old.reclaim_drill_bit() && !old.reclaim_drill_bit());
            assert(old.fitted_drill_bit()==probe_bit && old.bot_info("crash-bot-01").bot.drill_bit_lot==bit);
            const auto j=old.save_json(); assert(eighth.load_json(j) && eighth.save_json()==j);
            std::printf("BIT_RECLAIM_PASS\n");
        }
        // Stop: it goes home and parks.
        assert(site.set_bot_working("crash-bot-01",false));
        for (int guard=0; site.bot_info("crash-bot-01").bot.state!="docked"; ++guard) {
            assert(guard<400);
            assert(site.advance_ticks(1000000));
        }
        const auto parked=site.bot_info("crash-bot-01");
        assert(std::abs(parked.position.x-dock.x)<1e-9 && std::abs(parked.position.y-dock.y)<1e-9 && !parked.bot.working);
        std::printf("BOT_NATIVE_PASS battery_j=%.1f cargo_kg=%.2f cache_kg=%.2f\n",parked.bot.battery_j,parked.bot.cargo_kg,site.cache_info("crash-cache-a").stored_kg);

        // Mine slice 6: survey bot (same route and site as crash_site.gd SCOUT).
        const Vector3d sdock{3.75,-2.20,-3.65}, scache{3.07,-2.40,-3.65}, sstop{5.153,-3.635,-3.65}, bsite{5.6,-3.9,-3.80};
        const std::string bid="crash-outcrop-b";
        // Let the miner refill the cache to cover the chassis.
        assert(site.set_bot_working("crash-bot-01",true));
        for (int guard=0; site.cache_info("crash-cache-a").stored_kg<SimCore::kScoutBuildKg+0.2; ++guard) {
            assert(guard<20000);
            recharge(60000.0);
            assert(site.advance_ticks(1000000));
        }
        assert(site.set_bot_working("crash-bot-01",false));
        for (int guard=0; site.bot_info("crash-bot-01").bot.state!="docked"; ++guard) { assert(guard<400); assert(site.advance_ticks(1000000)); }
        recharge(SimCore::kScoutBuildJ+20000.0);
        assert(site.scout_build_blocker(0,"crash-scout-01","crash-station-a",sdock,scache,sstop,bid,bsite,0.35*3.0)=="Invalid survey site");
        assert(site.scout_build_blocker(0,"crash-scout-01","crash-station-a",sdock,scache,sstop,"crash-outcrop-a",bsite,0.35)=="Survey site already known");
        assert(site.scout_build_blocker(0,"crash-scout-01","crash-station-a",sdock,scache,{5.0,-3.0,-3.65},bid,bsite,0.35)=="Survey stop is not at the survey site");
        {
            const auto blk=site.scout_build_blocker(0,"crash-scout-01","crash-station-a",sdock,scache,sstop,bid,bsite,0.35);
            if (!blk.empty()) { std::fprintf(stderr,"SCOUT BLOCKER %s\n",blk.c_str()); std::abort(); }
        }
        const double rock_scout=site.station_info("crash-station-a").cache_rock_kg;
        assert(site.start_scout_build(0,"crash-scout-01","crash-station-a",sdock,scache,sstop,bid,bsite,0.35) && site.outcrop_job_kind()=="bot");
        assert(site.advance_ticks(SimCore::kScoutBuildTicks+SimCore::kFixedStepTicks));
        auto sc=site.bot_info("crash-scout-01");
        assert(sc.exists && sc.bot.kind=="surveyor" && sc.bot.state=="docked" && sc.bot.drill_bit_lot.empty() && !site.site_found(sc.bot));
        assert(std::abs(site.station_info("crash-station-a").cache_rock_kg-(rock_scout-SimCore::kScoutBuildKg))<1e-9);
        assert(!site.outcrop_info(bid).exists);
        const auto scout_saved=site.save_json();
        SimCore ninth;
        assert(!scout_saved.empty() && ninth.load_json(scout_saved) && ninth.save_json()==scout_saved);
        // A forged save cannot pretend the site is already found.
        auto forged_scout=deserialize_save_game(scout_saved);
        forged_scout.probes[0].worker_bots[1].cargo_kg=0.5;
        assert(!ninth.load_json(serialize_save_game(forged_scout)));
        // Send it: charge, drive, survey, core, unload, park.
        // Outcrop A no longer runs dry for good, so the bot is called in while the cache has room.
        {
            auto room=deserialize_save_game(site.save_json());
            for (auto& st:room.probes[0].opening_structures) if (st.kind=="cache") st.stored_material_kg.at("bulk:crash-outcrop-a")-=2.0;
            assert(site.load_json(serialize_save_game(room)));
        }
        site.set_bot_working("crash-bot-01",true);
        for (int guard=0; guard<4000 && !(site.bot_info("crash-bot-01").bot.state=="docked" && site.bot_info("crash-bot-01").bot.cargo_kg<=1e-9); ++guard) {
            if (site.bot_info("crash-bot-01").bot.cargo_kg<=1e-9) site.set_bot_working("crash-bot-01",false);
            assert(site.advance_ticks(everward::simulation::SimulationClock::TicksPerSecond));
        }
        site.set_bot_working("crash-bot-01",false);
        const double cache_pre=site.cache_info("crash-cache-a").stored_kg;
        recharge(80000.0);
        assert(site.set_bot_working("crash-scout-01",true));
        std::string survey_save;
        for (int guard=0; !(site.bot_info("crash-scout-01").bot.state=="docked" && site.site_found(site.bot_info("crash-scout-01").bot)); ++guard) {
            if (guard>2000) { std::fprintf(stderr,"SCOUT stuck: %s %s\n",site.bot_info("crash-scout-01").bot.state.c_str(),site.bot_info("crash-scout-01").bot.status.c_str()); std::abort(); }
            assert(site.advance_ticks(10*everward::simulation::SimulationClock::TicksPerSecond));
            if (survey_save.empty() && site.bot_info("crash-scout-01").bot.state=="surveying") survey_save=site.save_json();
        }
        assert(!survey_save.empty());
        sc=site.bot_info("crash-scout-01");
        assert(!sc.bot.working && sc.bot.cargo_kg==0.0 && std::abs(sc.position.x-sdock.x)<1e-9);
        const auto binfo2=site.outcrop_info(bid);
        assert(std::abs(binfo2.remaining_kg-(everward::simulation::kSurveySiteKg-0.5))<1e-9 && std::abs(binfo2.extracted_kg-0.5)<1e-9);
        assert(std::abs(site.cache_info("crash-cache-a").stored_kg-std::min(site.cache_info("crash-cache-a").capacity_kg,cache_pre+0.5))<1e-9);
        assert(!site.set_bot_working("crash-scout-01",true) && site.bot_info("crash-scout-01").bot.status.starts_with("Survey done"));
        // B is a different material: hard enough for a drill bit.
        assert(everward::simulation::campaign_fracture_threshold_v1(bid)>=750.0);
        // The station prepares a portion of the chosen rock.
        follow(65,30,60);
        recharge(5000.0);
        auto st=site.station_info("crash-station-a");
        assert(st.rock_cache_kg.at(bid)==0.5 && st.rock_portions.at(bid)==0);
        if (!st.loose_portion.empty()) {
            // Clear the bench by removing the loose portion the way Acquire would is out of scope here; check the gate only.
            assert(site.portion_blocker(0,"crash-station-a",bench,bid)=="Collect the loose test portion first");
        }
        // Saves: mid-survey restores identically; a forged site position or mass is refused.
        SimCore tenth;
        assert(tenth.load_json(survey_save) && tenth.save_json()==survey_save && tenth.bot_info("crash-scout-01").bot.state=="surveying");
        const auto found_save=site.save_json();
        assert(tenth.load_json(found_save) && tenth.save_json()==found_save);
        auto forged_site=deserialize_save_game(found_save);
        for (auto& b:forged_site.probes[0].worker_bots) if (b.kind=="surveyor") b.site_m.x+=0.5;
        assert(!tenth.load_json(serialize_save_game(forged_site)));
        forged_site=deserialize_save_game(found_save);
        for (auto& d:forged_site.probes[0].world_deposits) if (d.body_id==bid) d.remaining_kg+=10.0;
        assert(!tenth.load_json(serialize_save_game(forged_site)));
        // Mine slice 7: send the mining bot to outcrop B (stop on B's far side
        // from the scout's routes, verified clear here).
        const Vector3d mstop_b{5.45,-3.40,-3.65};
        assert(site.bot_target_blocker("crash-bot-01",bid,{5.0,-3.0,-3.65})=="Outcrop stop is not at the outcrop");
        assert(site.bot_target_blocker("crash-bot-01","nowhere",mstop_b)=="No such outcrop");
        {
            const auto blk=site.bot_target_blocker("crash-bot-01",bid,mstop_b);
            if (!blk.empty()) { std::fprintf(stderr,"TARGET BLOCKER %s\n",blk.c_str()); std::abort(); }
        }
        assert(site.set_bot_target("crash-bot-01",bid,mstop_b) && site.bot_info("crash-bot-01").bot.outcrop_id==bid);
        const auto retargeted=site.save_json();
        SimCore eleventh;
        assert(eleventh.load_json(retargeted) && eleventh.save_json()==retargeted);
        const double b_ex=site.outcrop_info(bid).extracted_kg, b_cached=site.station_info("crash-station-a").rock_cache_kg.at(bid);
        recharge(80000.0);
        assert(site.set_bot_working("crash-bot-01",true));
        for (int guard=0; site.station_info("crash-station-a").rock_cache_kg.at(bid)<b_cached+1.0-1e-9; ++guard) {
            if (guard>3000) { std::fprintf(stderr,"MINER-B stuck: %s %s\n",site.bot_info("crash-bot-01").bot.state.c_str(),site.bot_info("crash-bot-01").bot.status.c_str()); std::abort(); }
            assert(site.advance_ticks(10*everward::simulation::SimulationClock::TicksPerSecond));
        }
        assert(std::abs(site.outcrop_info(bid).extracted_kg-(b_ex+1.0))<1e-9);
        assert(site.bot_target_blocker("crash-bot-01","crash-outcrop-a",outcrop_stop)=="Stop the mining bot and let it park empty first");
        assert(site.set_bot_working("crash-bot-01",false));
        for (int guard=0; site.bot_info("crash-bot-01").bot.state!="docked"; ++guard) { assert(guard<400); assert(site.advance_ticks(10*everward::simulation::SimulationClock::TicksPerSecond)); }
        // Worker Orders and Worker Drive Mk I, on copies of this site.
        if (site.bot_info("crash-bot-01").bot.cargo_kg<=1e-9) {
            check_miner_orders(site.save_json(),"crash-bot-01");
            check_worker_drive(site.save_json(),"crash-bot-01",bid);
        }
        // Back to A once parked (empty after any unload on the way home).
        if (site.bot_info("crash-bot-01").bot.cargo_kg<=1e-9) assert(site.set_bot_target("crash-bot-01","crash-outcrop-a",outcrop_stop));

        // Mine slice 8: fabricator and upgrades from proven-hard rock
        // (same site and poses as crash_site.gd FAB, STATION bench).
        const auto bank=[&](const std::string& id){
            if (site.arm_info(0).tool_attached) assert(site.detach_tool(0));
            assert(site.begin_specimen_acquisition(0,id));
            follow(75,30,0);
            assert(site.grasp_specimen(0,id));
            const auto path=site.plan_specimen_delivery(0);
            assert(path);
            for (const auto& a:*path) {
                assert(site.set_joint_targets(0,a.shoulder_degrees,a.elbow_degrees,a.wrist_degrees));
                assert(site.advance_ticks(3000000));
            }
            assert(site.deliver_specimen(0));
            assert(site.attach_tool(0));
        };
        const Vector3d fab{2.451,-1.324,-3.773};
        assert(site.station_info("crash-station-a").loose_portion=="crash-outcrop-a:portion-01");
        bank("crash-outcrop-a:portion-01");
        follow(65,30,60);
        recharge(3000.0);
        {
            const auto blk=site.portion_blocker(0,"crash-station-a",bench,bid);
            if (!blk.empty()) { std::fprintf(stderr,"PORTION-B BLOCKER %s\n",blk.c_str()); std::abort(); }
        }
        assert(site.start_portion(0,"crash-station-a",bench,bid) && site.advance_ticks(SimCore::kPortionTicks+SimCore::kFixedStepTicks));
        const auto bport=SimCore::portion_id(bid,1), blot=SimCore::portion_lot(bid,1);
        assert(site.station_info("crash-station-a").loose_portion==bport);
        bank(bport);
        assert(site.specimen_provenance(blot) && material_source_key(site.specimen_provenance(blot)->source_body_id)==bid);
        assert(!site.rock_proven_hard(bid));
        // Fill the cache so the fabricator can be built (6 kg) plus recipes.
        assert(site.set_bot_target("crash-bot-01","crash-outcrop-a",outcrop_stop) || site.bot_info("crash-bot-01").bot.outcrop_id=="crash-outcrop-a");
        assert(site.set_bot_working("crash-bot-01",true));
        for (int guard=0; site.station_info("crash-station-a").cache_rock_kg<SimCore::kFabBuildKg+0.5; ++guard) {
            assert(guard<40000);
            recharge(60000.0);
            assert(site.advance_ticks(1000000));
        }
        assert(site.set_bot_working("crash-bot-01",false));
        for (int guard=0; site.bot_info("crash-bot-01").bot.state!="docked"; ++guard) { assert(guard<400); assert(site.advance_ticks(1000000)); }
        follow(75,40,60);
        recharge(SimCore::kFabBuildJ+8000.0);
        assert(site.fabricator_build_blocker(0,"crash-fab-a",{3.153,-1.294,-3.746},0.25)=="Fabricator site is obstructed");
        {
            const auto blk=site.fabricator_build_blocker(0,"crash-fab-a",fab,0.25);
            if (!blk.empty()) { std::fprintf(stderr,"FAB BLOCKER %s gap=%f\n",blk.c_str(),site.tool_gap_to(0,fab,0.25).value_or(-1)); std::abort(); }
        }
        const double rock_fab=site.station_info("crash-station-a").cache_rock_kg;
        assert(site.start_fabricator_build(0,"crash-fab-a",fab,0.25) && site.outcrop_job_kind()=="fabricator" && site.save_json().empty());
        assert(site.advance_ticks(SimCore::kFabBuildTicks+SimCore::kFixedStepTicks));
        assert(site.fabricator_exists("crash-fab-a") && site.outcrop_tool_gap("crash-fab-a",0));
        assert(std::abs(site.station_info("crash-station-a").cache_rock_kg-(rock_fab-SimCore::kFabBuildKg))<1e-9);
        assert(site.fabricator_build_blocker(0,"crash-fab-a",fab,0.25)=="Fabricator already built");
        // Recipes are refused until a lot of the rock survives the 750 N crush.
        recharge(4000.0);
        assert(site.fabricate_blocker(0,"crash-fab-a","cache-wall",bid).starts_with("Prove the rock hard first"));
        assert(site.fabricate_blocker(0,"crash-fab-a","nonsense",bid)=="Unknown recipe");
        // Outcrop A is brittle (fractures below 750 N): never proven hard.
        assert(everward::simulation::campaign_fracture_threshold_v1("crash-outcrop-a")<750.0);
        assert(site.detach_tool(0));
        assert(site.stage_campaign_optics(blot) && site.run_research_question(blot,"inspect").accepted);
        assert(site.attach_tool(0));
        assert(site.seat_campaign_crusher(blot) && site.set_campaign_crusher_load(1));
        assert(site.run_research_question(blot,"crush").accepted);
        assert(site.set_campaign_crusher_load(2));
        const auto bhard=site.run_research_question(blot,"higher_load");
        assert(bhard.accepted && bhard.observation->outcome==PrimitiveOutcome::NoFracture);
        assert(site.release_campaign_crusher());
        assert(site.rock_proven_hard(bid) && !site.rock_proven_hard("crash-outcrop-a"));
        assert(site.fabricate_blocker(0,"crash-fab-a","cache-wall","crash-outcrop-a").starts_with("Prove the rock hard first"));
        // B rock in the cache: the miner hauls more of it.
        assert(site.set_bot_target("crash-bot-01",bid,mstop_b));
        assert(site.set_bot_working("crash-bot-01",true));
        for (int guard=0; site.station_info("crash-station-a").rock_cache_kg.at(bid)<3.0+1e-9; ++guard) {
            assert(guard<40000);
            recharge(60000.0);
            assert(site.advance_ticks(1000000));
        }
        assert(site.set_bot_working("crash-bot-01",false));
        for (int guard=0; site.bot_info("crash-bot-01").bot.state!="docked"; ++guard) { assert(guard<400); assert(site.advance_ticks(1000000)); }
        follow(75,40,60);
        // Cache wall: 2 kg of B rock -> cache holds 45 kg.
        recharge(5000.0);
        {
            const auto blk=site.fabricate_blocker(0,"crash-fab-a","cache-wall",bid);
            if (!blk.empty()) { std::fprintf(stderr,"WALL BLOCKER %s\n",blk.c_str()); std::abort(); }
        }
        const double b_rock=site.station_info("crash-station-a").rock_cache_kg.at(bid);
        // Interrupted: energy spent, no rock used, no upgrade.
        assert(site.start_fabricate(0,"crash-fab-a","cache-wall",bid) && site.outcrop_job_kind()=="fabricate" && site.advance_ticks(1000000));
        assert(site.detach_tool(0) && site.advance_ticks(SimCore::kFixedStepTicks) && site.outcrop_job_kind().empty());
        assert(!site.has_upgrade("cache-wall") && site.station_info("crash-station-a").rock_cache_kg.at(bid)==b_rock);
        assert(site.attach_tool(0));
        recharge(5000.0);
        assert(site.start_fabricate(0,"crash-fab-a","cache-wall",bid) && site.advance_ticks(90*everward::simulation::SimulationClock::TicksPerSecond+SimCore::kFixedStepTicks));
        assert(site.has_upgrade("cache-wall") && site.cache_info("crash-cache-a").capacity_kg==45.0);
        assert(std::abs(site.station_info("crash-station-a").rock_cache_kg.at(bid)-(b_rock-2.0))<1e-9);
        assert(site.fabricate_blocker(0,"crash-fab-a","cache-wall",bid)=="The cache wall is already raised");
        // Hard-face the parked miner; the probe still has its independent bit.
        assert(site.fitted_drill_bit()==probe_bit && site.facing_target_bit()==bit);
        recharge(4000.0);
        {
            const auto blk=site.fabricate_blocker(0,"crash-fab-a","hard-faced-bit",bid);
            if (!blk.empty()) { std::fprintf(stderr,"FACE BLOCKER %s\n",blk.c_str()); std::abort(); }
        }
        assert(site.start_fabricate(0,"crash-fab-a","hard-faced-bit",bid) && site.advance_ticks(60*everward::simulation::SimulationClock::TicksPerSecond+SimCore::kFixedStepTicks));
        assert(site.has_upgrade("hard-faced-bit:"+bit) && site.drill_pass_j(bit)==SimCore::kHardFacedPassJ);
        assert(site.facing_target_bit()==probe_bit && !site.hard_faced(probe_bit));
        const auto fabbed=site.save_json();
        SimCore twelfth;
        assert(!fabbed.empty() && twelfth.load_json(fabbed) && twelfth.save_json()==fabbed);
        assert(twelfth.has_upgrade("cache-wall") && twelfth.cache_info("crash-cache-a").capacity_kg==45.0);
        // Forged saves: an upgrade without a fabricator, a wall at the old
        // capacity, an unfitted bit, or without hard proof are refused.
        auto fx=deserialize_save_game(fabbed);
        std::erase_if(fx.probes[0].opening_structures,[](const auto& st){return st.kind=="fabricator";});
        std::erase_if(fx.probes[0].static_bodies,[](const auto& b){return b.body_id=="crash-fab-a";});
        assert(!twelfth.load_json(serialize_save_game(fx)));
        fx=deserialize_save_game(fabbed);
        for (auto& st:fx.probes[0].opening_structures) if (st.kind=="cache") st.capacity_kg=30.0;
        assert(!twelfth.load_json(serialize_save_game(fx)));
        fx=deserialize_save_game(fabbed);
        fx.probes[0].opening_upgrades.push_back("hard-faced-bit:no-such-lot");
        assert(!twelfth.load_json(serialize_save_game(fx)));
        fx=deserialize_save_game(fabbed);
        for (auto& r:fx.probes[0].specimen_provenance) if (r.lot_id==blot) for (auto& t:r.crush_trials) t.fractured=true;
        assert(!twelfth.load_json(serialize_save_game(fx)));
        assert(twelfth.load_json(fabbed) && twelfth.save_json()==fabbed);
        // Strong press and reaction cell (docs/STRONG_PRESS_AND_REACTION_CELL_MK1.md),
        // on a copy: the rest of this campaign keeps its rock and its specimen.
        {
            const auto kept=site.save_json();
            assert(!kept.empty());
            const auto question=[&](const char* id) {
                for (const auto& q:site.research_questions(blot)) if (q.id==id) return q;
                std::fprintf(stderr,"NO QUESTION %s\n",id); std::abort();
            };
            assert(question("higher_load").state==ResearchQuestionState::Blocked && question("higher_load").explanation.find("strong press")!=std::string::npos);
            assert(question("burn").state==ResearchQuestionState::FutureInstrument);
            assert(!site.run_research_question(blot,"burn").accepted);
            assert(site.seat_campaign_crusher(blot) && !site.set_campaign_crusher_load(3));
            if (!site.specimen_provenance(blot)->electrical_tick) assert(site.run_research_question(blot,"electrical").accepted);
            site.release_campaign_crusher();
            assert(site.set_bot_working("crash-bot-01",true));
            for (int guard=0; site.station_info("crash-station-a").rock_cache_kg.at(bid)<2.5+1e-9; ++guard) {
                assert(guard<40000);
                recharge(60000.0);
                assert(site.advance_ticks(1000000));
            }
            assert(site.set_bot_working("crash-bot-01",false));
            for (int guard=0; site.bot_info("crash-bot-01").bot.state!="docked"; ++guard) { assert(guard<400); assert(site.advance_ticks(1000000)); }
            for (const char* part:{"strong-press","reaction-cell"}) {
                recharge(5000.0);
                const auto blk=site.fabricate_blocker(0,"crash-fab-a",part,bid);
                if (!blk.empty()) { std::fprintf(stderr,"LAB PART BLOCKER %s\n",blk.c_str()); std::abort(); }
                assert(site.start_fabricate(0,"crash-fab-a",part,bid) && site.advance_ticks(90*everward::simulation::SimulationClock::TicksPerSecond+SimCore::kFixedStepTicks));
                assert(site.has_upgrade(part) && site.fabricate_blocker(0,"crash-fab-a",part,bid).ends_with("already fitted"));
            }
            recharge(5000.0);
            // The reaction test: 2 g of gas, and the specimen stays whole.
            assert(question("burn").explanation=="Needs 2 g of captured gas in the tank");
            // Exactly one test of gas: a save refuses gas that nobody captured.
            site.test_only_add_propellant_kg(everward::simulation::reaction_gas_kg);
            const double whole=site.inventory_kg(blot), gas=site.inventory_kg("propellant:gas"), charge=site.stored_energy_j();
            assert(question("burn").state==ResearchQuestionState::Ready && site.run_research_question(blot,"burn").accepted);
            assert(site.inventory_kg(blot)==whole && std::abs(gas-site.inventory_kg("propellant:gas")-0.002)<1e-12);
            assert(std::abs(charge-site.stored_energy_j()-everward::simulation::reaction_test_j)<1e-6);
            assert(question("burn").state==ResearchQuestionState::Investigated && !site.run_research_question(blot,"burn").accepted);
            // B conducts, so it takes up oxygen and warms; an inert insulator does neither.
            const auto metal=everward::simulation::reaction_reading_v1(bid,true);
            assert(metal.gain_mg>=40.0 && metal.heat_j>0.0 && metal.onset_k>=550.0 && metal.onset_k<everward::simulation::reaction_peak_k);
            int inert=0;
            for (int i=0;i<40;++i) {
                const auto x=everward::simulation::reaction_reading_v1("reaction-probe-"+std::to_string(i),false);
                assert(x.gain_mg==0.0 ? x.heat_j==0.0 && x.onset_k==0.0 : x.gain_mg>=5.0 && x.gain_mg<=30.0);
                inert+=x.gain_mg==0.0;
            }
            assert(inert>10 && inert<35);
            // This gas was conjured, and a save refuses a test nobody captured the
            // gas for. test_outcrop_mining.gd saves and loads an honest one.
            SimCore again;
            assert(!again.load_json(site.save_json()));
            // 1500 N breaks what 750 N could not, and the rock stays proven hard.
            assert(site.seat_campaign_crusher(blot) && site.set_campaign_crusher_load(3) && site.campaign_crusher_load_n()==1500.0);
            assert(question("higher_load").state==ResearchQuestionState::Ready);
            const auto broke=site.run_research_question(blot,"higher_load");
            assert(broke.accepted && broke.observation->outcome==PrimitiveOutcome::Fractured && *broke.observation->applied_force_n==1500.0);
            assert(site.inventory_kg(blot)==0.0 && std::abs(site.inventory_kg("campaign-fragments:"+blot)-whole)<1e-12);
            assert(site.rock_proven_hard(bid));
            auto broken=site.save_json();
            const auto tick=broken.find("\"reaction_test_v1\"");
            assert(tick!=std::string::npos);
            broken.erase(tick,broken.find_first_of(",}",tick)-tick+(broken[broken.find_first_of(",}",tick)]==','));
            if (!again.load_json(broken)) {
                try { (void)deserialize_save_game(broken); } catch (const std::exception& e) { std::fprintf(stderr,"PRESSED SAVE %s\n",e.what()); }
                std::abort();
            }
            // The load cannot be in a save without the press that made it.
            auto forged=deserialize_save_game(again.save_json());
            std::erase(forged.probes[0].opening_upgrades,std::string("strong-press"));
            assert(!again.load_json(serialize_save_game(forged)));
            assert(site.load_json(kept) && site.save_json()==kept);
        }
        // The hard-faced miner drills cheaper passes.
        const double before_b=site.station_info("crash-station-a").rock_cache_kg.at(bid);
        recharge(80000.0);
        assert(site.set_bot_working("crash-bot-01",true));
        bool saw_short=false;
        for (int guard=0; site.station_info("crash-station-a").rock_cache_kg.at(bid)<before_b+1.0-1e-9; ++guard) {
            assert(guard<3000);
            assert(site.advance_ticks(10*everward::simulation::SimulationClock::TicksPerSecond));
            const auto& mb=site.bot_info("crash-bot-01").bot;
            if (mb.state=="drilling") { assert(mb.job_ticks_left<=SimCore::kHardFacedPassTicks); saw_short=true; }
        }
        assert(saw_short);
        assert(site.set_bot_working("crash-bot-01",false));
        for (int guard=0; site.bot_info("crash-bot-01").bot.state!="docked"; ++guard) { assert(guard<400); assert(site.advance_ticks(1000000)); }
        // Mine slice 10: the survey bot goes farther and finds outcrop C
        // (same site and stops as crash_site.gd SCOUT["next_site"], BOT["c_stop"]).
        const std::string cid="crash-outcrop-c";
        const Vector3d csite{6.3,-2.0,-3.80}, cstop{5.784,-2.064,-3.65}, mstop_c{6.3,-2.52,-3.65};
        assert(site.scout_site_blocker("crash-scout-01",bid,bsite,0.35,sstop)=="Survey site already known");
        assert(site.scout_site_blocker("crash-scout-01",cid,csite,0.35,{5.0,-2.0,-3.65})=="Survey stop is not at the survey site");
        {
            const auto blk=site.scout_site_blocker("crash-scout-01",cid,csite,0.35,cstop);
            if (!blk.empty()) { std::fprintf(stderr,"C SITE BLOCKER %s\n",blk.c_str()); std::abort(); }
        }
        assert(site.set_scout_site("crash-scout-01",cid,csite,0.35,cstop) && !site.site_found(site.bot_info("crash-scout-01").bot));
        assert(site.scout_site_blocker("crash-scout-01",cid,csite,0.35,cstop)=="Finish the current survey first");
        const auto c_set=site.save_json();
        SimCore thirteenth;
        assert(!c_set.empty() && thirteenth.load_json(c_set) && thirteenth.save_json()==c_set);
        const double c_cache_pre=site.cache_info("crash-cache-a").stored_kg;
        recharge(80000.0);
        assert(site.set_bot_working("crash-scout-01",true));
        for (int guard=0; !(site.bot_info("crash-scout-01").bot.state=="docked" && site.site_found(site.bot_info("crash-scout-01").bot)); ++guard) {
            if (guard>3000) { std::fprintf(stderr,"SCOUT-C stuck: %s %s\n",site.bot_info("crash-scout-01").bot.state.c_str(),site.bot_info("crash-scout-01").bot.status.c_str()); std::abort(); }
            assert(site.advance_ticks(10*everward::simulation::SimulationClock::TicksPerSecond));
        }
        const auto c_info=site.outcrop_info(cid);
        assert(c_info.exists && std::abs(c_info.remaining_kg-(everward::simulation::kSurveySiteKg-0.5))<1e-9);
        assert(std::abs(site.cache_info("crash-cache-a").stored_kg-(c_cache_pre+0.5))<1e-9);
        assert(std::abs(site.station_info("crash-station-a").rock_cache_kg.at(cid)-0.5)<1e-9);
        // C is a hard insulator: unlike conductive B and brittle A.
        assert(everward::simulation::campaign_fracture_threshold_v1(cid)>=750.0);
        assert(everward::simulation::campaign_resistance_v1(cid)>1e5 && everward::simulation::campaign_resistance_v1(bid)<1e3);
        // The mining bot can work C too.
        {
            const auto blk=site.bot_target_blocker("crash-bot-01",cid,mstop_c);
            if (!blk.empty()) { std::fprintf(stderr,"MINER-C BLOCKER %s\n",blk.c_str()); std::abort(); }
        }
        assert(site.set_bot_target("crash-bot-01",cid,mstop_c));
        recharge(80000.0);
        assert(site.set_bot_working("crash-bot-01",true));
        for (int guard=0; site.station_info("crash-station-a").rock_cache_kg.at(cid)<1.5-1e-9; ++guard) {
            if (guard>3000) { std::fprintf(stderr,"MINER-C stuck: %s %s\n",site.bot_info("crash-bot-01").bot.state.c_str(),site.bot_info("crash-bot-01").bot.status.c_str()); std::abort(); }
            assert(site.advance_ticks(10*everward::simulation::SimulationClock::TicksPerSecond));
        }
        assert(site.set_bot_working("crash-bot-01",false));
        for (int guard=0; site.bot_info("crash-bot-01").bot.state!="docked"; ++guard) { assert(guard<400); assert(site.advance_ticks(1000000)); }
        // Mine slice 11: the insulated charging lead needs rock that is hard
        // AND insulating. B is hard but conducts; C is both.
        assert(site.fabricate_blocker(0,"crash-fab-a","insulated-lead",bid).starts_with("Prove the rock insulating first"));
        assert(site.fabricate_blocker(0,"crash-fab-a","insulated-lead",cid).starts_with("Prove the rock hard first"));
        follow(65,30,60);
        recharge(3000.0);
        assert(site.start_portion(0,"crash-station-a",bench,cid) && site.advance_ticks(SimCore::kPortionTicks+SimCore::kFixedStepTicks));
        const auto clot=SimCore::portion_lot(cid,1);
        bank(SimCore::portion_id(cid,1));
        assert(site.detach_tool(0));
        assert(site.stage_campaign_optics(clot) && site.run_research_question(clot,"inspect").accepted);
        assert(site.attach_tool(0));
        assert(site.seat_campaign_crusher(clot) && site.set_campaign_crusher_load(1));
        assert(site.run_research_question(clot,"crush").accepted);
        assert(site.set_campaign_crusher_load(2));
        assert(site.run_research_question(clot,"higher_load").observation->outcome==PrimitiveOutcome::NoFracture);
        assert(site.rock_proven_hard(cid) && !site.rock_proven_insulator(cid));
        assert(site.set_campaign_crusher_load(0));
        const auto cel=site.run_research_question(clot,"electrical");
        assert(cel.accepted && *cel.observation->measured_resistance_ohm>=SimCore::kInsulatorOhm);
        assert(site.rock_proven_insulator(cid) && !site.rock_proven_insulator(bid));
        follow(75,40,60);
        recharge(4000.0);
        {
            const auto blk=site.fabricate_blocker(0,"crash-fab-a","insulated-lead",cid);
            if (!blk.empty()) { std::fprintf(stderr,"LEAD BLOCKER %s\n",blk.c_str()); std::abort(); }
        }
        assert(site.bot_charge_w()==SimCore::kBotChargeW);
        const double c_rock=site.station_info("crash-station-a").rock_cache_kg.at(cid);
        assert(site.start_fabricate(0,"crash-fab-a","insulated-lead",cid) && site.advance_ticks(60*everward::simulation::SimulationClock::TicksPerSecond+SimCore::kFixedStepTicks));
        assert(site.has_upgrade("insulated-lead") && site.bot_charge_w()==SimCore::kInsulatedChargeW);
        assert(std::abs(site.station_info("crash-station-a").rock_cache_kg.at(cid)-(c_rock-1.0))<1e-9);
        assert(site.fabricate_blocker(0,"crash-fab-a","insulated-lead",cid)=="The charging lead is already insulated");
        {
            // Forged: the lead without an insulating measurement is refused.
            const auto led=site.save_json();
            SimCore check;
            assert(!led.empty() && check.load_json(led) && check.save_json()==led);
            auto fl=deserialize_save_game(led);
            for (auto& r:fl.probes[0].specimen_provenance) if (r.lot_id==clot) r.electrical_resistance_ohm=100.0;
            assert(!check.load_json(serialize_save_game(fl)));
        }
        // The docked, working miner now charges at 80 W.
        {
            recharge(80000.0);
            assert(site.set_bot_working("crash-bot-01",true));
            const double b0=site.bot_info("crash-bot-01").bot.battery_j;
            assert(site.advance_ticks(SimCore::kFixedStepTicks*10));
            const double b1=site.bot_info("crash-bot-01").bot.battery_j;
            const double dt=static_cast<double>(SimCore::kFixedStepTicks*10)/everward::simulation::SimulationClock::TicksPerSecond;
            assert(b1<=b0+SimCore::kInsulatedChargeW*dt+1e-6);
            assert(site.set_bot_working("crash-bot-01",false));
            for (int guard=0; site.bot_info("crash-bot-01").bot.state!="docked"; ++guard) { assert(guard<400); assert(site.advance_ticks(1000000)); }
        }
        std::printf("INSULATED_LEAD_NATIVE_PASS c_ohm=%.0f charge_w=%.0f\n",*cel.observation->measured_resistance_ohm,site.bot_charge_w());
        // Mine slice 12: a second mining bot, built at the station with its
        // own dock and stops (crash_site.gd BOT2), starts at outcrop C.
        {
            const Vector3d dock2{3.55,-1.45,-3.65}, cache2{3.113,-1.813,-3.65}, cstop2{6.3,-1.50,-3.65};
            follow(65,30,60);
            recharge(SimCore::kBotBuildJ+12000.0);
            assert(site.fitted_drill_bit()==probe_bit);
            assert(site.bot_build_blocker(0,"crash-bot-02","crash-station-a",dock2,cache2,{6.3,-1.2,-3.65})=="Outcrop stop is not at the outcrop");
            {
                const auto blk=site.bot_build_blocker(0,"crash-bot-02","crash-station-a",dock2,cache2,cstop2);
                if (!blk.empty()) { std::fprintf(stderr,"BOT2 BLOCKER %s\n",blk.c_str()); std::abort(); }
            }
            assert(site.start_bot_build(0,"crash-bot-02","crash-station-a",dock2,cache2,cstop2) && site.advance_ticks(SimCore::kBotBuildTicks+SimCore::kFixedStepTicks));
            const auto b2=site.bot_info("crash-bot-02");
            assert(b2.exists && b2.bot.kind=="miner" && b2.bot.outcrop_id==cid && b2.bot.drill_bit_lot==worker_integral_bit_id("crash-bot-02") && b2.bot.drill_bit_kg==kWorkerIntegralBitKg && site.fitted_drill_bit()==probe_bit && site.inventory_kg("drill-bit:"+probe_bit)==bit_kg);
            assert(site.bot_build_blocker(0,"crash-bot-03","crash-station-a",{3.9,-1.6,-3.65},cache2,cstop2)=="Two mining bots at the crash site for now");
            const auto two=site.save_json();
            SimCore check2;
            assert(!two.empty() && check2.load_json(two) && check2.save_json()==two);
            // Both miners work C at once from their own stops.
            const double c0=site.station_info("crash-station-a").rock_cache_kg.at(cid);
            const double x0=site.outcrop_info(cid).extracted_kg;
            // Make room in the cache first: it may be nearly full.
            recharge(80000.0);
            assert(site.set_bot_working("crash-bot-01",true) && site.set_bot_working("crash-bot-02",true));
            bool both=false;
            for (int guard=0; site.outcrop_info(cid).extracted_kg<x0+2.0-1e-9; ++guard) {
                if (guard>6000) { std::fprintf(stderr,"TWO MINERS stuck: %s / %s\n",site.bot_info("crash-bot-01").bot.status.c_str(),site.bot_info("crash-bot-02").bot.status.c_str()); std::abort(); }
                assert(site.advance_ticks(5*everward::simulation::SimulationClock::TicksPerSecond));
                both=both || (site.bot_info("crash-bot-01").bot.state=="drilling" && site.bot_info("crash-bot-02").bot.state=="drilling");
            }
            if (!both) { std::fprintf(stderr,"TWO never drilled together\n"); std::abort(); }
            (void)c0;
            assert(site.set_bot_working("crash-bot-01",false) && site.set_bot_working("crash-bot-02",false));
            for (int guard=0; site.bot_info("crash-bot-01").bot.state!="docked" || site.bot_info("crash-bot-02").bot.state!="docked"; ++guard) { assert(guard<600); assert(site.advance_ticks(1000000)); }
            const auto parked=site.save_json();
            check_mining_team(parked,cid,bid,{5.45,-3.40,-3.65});
            assert(!parked.empty() && check2.load_json(parked) && check2.save_json()==parked);
            // Forged: two miners on one bit are refused.
            auto f2=deserialize_save_game(parked);
            for (auto& b:f2.probes[0].worker_bots) if (b.body_id=="crash-bot-02") b.drill_bit_lot=site.bot_info("crash-bot-01").bot.drill_bit_lot;
            assert(!check2.load_json(serialize_save_game(f2)));
            std::printf("SECOND_MINER_NATIVE_PASS c_extracted=%.2f\n",site.outcrop_info(cid).extracted_kg);
        }
        // Mine slice 13: hard rock plates widen the miners' trays to 1.5 kg.
        {
            follow(75,40,60);
            recharge(5000.0);
            assert(site.bot_cargo_kg(site.bot_info("crash-bot-02").bot)==SimCore::kBotCargoKg);
            {
                const auto blk=site.fabricate_blocker(0,"crash-fab-a","wide-tray",cid);
                if (!blk.empty()) { std::fprintf(stderr,"TRAY BLOCKER %s\n",blk.c_str()); std::abort(); }
            }
            assert(site.fabricate_blocker(0,"crash-fab-a","wide-tray","crash-outcrop-a").starts_with("Prove the rock hard first"));
            const double c_rock=site.station_info("crash-station-a").rock_cache_kg.at(cid);
            assert(site.start_fabricate(0,"crash-fab-a","wide-tray",cid) && site.advance_ticks(90*everward::simulation::SimulationClock::TicksPerSecond+SimCore::kFixedStepTicks));
            assert(site.has_upgrade("wide-tray") && std::abs(site.station_info("crash-station-a").rock_cache_kg.at(cid)-(c_rock-1.5))<1e-9);
            assert(site.fabricate_blocker(0,"crash-fab-a","wide-tray",cid)=="The cargo trays are already widened");
            assert(site.bot_cargo_kg(site.bot_info("crash-bot-02").bot)==SimCore::kWideTrayKg);
            assert(site.bot_cargo_kg(site.bot_info("crash-scout-01").bot)==SimCore::kBotCargoKg);
            // Make room: the arm takes rock loads back out of a nearly full cache.
            follow(55,60,40);
            for (int guard=0; site.cache_info("crash-cache-a").stored_kg>site.cache_info("crash-cache-a").capacity_kg-4.0; ++guard) {
                assert(guard<10);
                recharge(3000.0);
                const auto blk=site.cache_transfer_blocker(0,"crash-cache-a",false);
                if (!blk.empty()) { std::fprintf(stderr,"TAKE BLOCKER %s\n",blk.c_str()); std::abort(); }
                assert(site.start_cache_transfer(0,"crash-cache-a",false) && site.advance_ticks(SimCore::kCacheTransferTicks+SimCore::kFixedStepTicks));
            }
            // The second bot now fills a 1.5 kg tray before it heads to the cache.
            recharge(80000.0);
            // Rock carried home goes into a full cache when the cache has less of it, and only then.
            SimCore carrier;
            assert(carrier.load_json(site.save_json()));
            if (carrier.probe_bulk_kg()<0.5) assert(carrier.start_cache_transfer(0,"crash-cache-a",false) &&
                carrier.advance_ticks(SimCore::kCacheTransferTicks+SimCore::kFixedStepTicks));
            for (const bool scarce:{true,false}) {
                auto brim=deserialize_save_game(carrier.save_json());
                auto& pr=brim.probes[0];
                const std::string mine=carrier.probe_bulk_key(), other=mine=="bulk:"+bid?"bulk:crash-outcrop-a":"bulk:"+bid;
                const double load=std::min(SimCore::kCacheTransferKg,carrier.probe_bulk_kg());
                assert(load>0.5);
                for (auto& d:pr.world_deposits) if ("bulk:"+d.body_id==mine || "bulk:"+d.body_id==other) d.extracted_kg+=100.0;
                for (auto& st:pr.opening_structures) if (st.kind=="cache")
                    st.stored_material_kg={{mine,scarce?5.0:st.capacity_kg-5.0},{other,scarce?st.capacity_kg-5.0:5.0}};
                SimCore packed;
                assert(packed.load_json(serialize_save_game(brim)));
                assert(packed.cache_takes_load("crash-cache-a")==scarce);
                if (!scarce) { assert(packed.cache_transfer_blocker(0,"crash-cache-a",true)=="Cache is full"); continue; }
                assert(packed.start_cache_transfer(0,"crash-cache-a",true) && packed.advance_ticks(SimCore::kCacheTransferTicks+SimCore::kFixedStepTicks));
                const auto after=packed.cache_info("crash-cache-a");
                assert(std::abs(after.stored_kg-after.capacity_kg)<1e-9 && std::abs(after.stored.at(mine)-(5.0+load))<1e-9);
                SimCore again;
                assert(again.load_json(packed.save_json()));
            }
            assert(site.set_bot_working("crash-bot-02",true));
            double most=0.0;
            std::string full;
            for (int guard=0; most<SimCore::kWideTrayKg-1e-9; ++guard) {
                if (guard>4000) { std::fprintf(stderr,"TRAY stuck: %s %s cargo %.2f cache %.2f/%.2f probe bulk %.2f\n",site.bot_info("crash-bot-02").bot.state.c_str(),site.bot_info("crash-bot-02").bot.status.c_str(),site.bot_info("crash-bot-02").bot.cargo_kg,site.cache_info("crash-cache-a").stored_kg,site.cache_info("crash-cache-a").capacity_kg,site.probe_bulk_kg()); std::abort(); }
                assert(site.advance_ticks(5*everward::simulation::SimulationClock::TicksPerSecond));
                most=std::max(most,site.bot_info("crash-bot-02").bot.cargo_kg);
                if (full.empty() && most>1.0+1e-9) full=site.save_json();
            }
            assert(std::abs(most-SimCore::kWideTrayKg)<1e-9 && !full.empty());
            SimCore check3;
            assert(check3.load_json(full) && check3.save_json()==full);
            // A full cache: a load of scarcer rock pushes some of the most plentiful kind out,
            // and the miner of the plentiful kind tips its load out, so it is not parked with it.
            for (const bool scarce:{true,false}) {
                auto crowded=deserialize_save_game(full);
                auto& pr=crowded.probes[0];
                const std::string mine="bulk:"+site.bot_info("crash-bot-02").bot.outcrop_id, other="bulk:crash-outcrop-a";
                assert(mine!=other);
                for (auto& d:pr.world_deposits) if ("bulk:"+d.body_id==mine || "bulk:"+d.body_id==other) d.extracted_kg+=100.0;
                for (auto& st:pr.opening_structures) if (st.kind=="cache") {
                    st.stored_material_kg.clear();
                    st.stored_material_kg[mine]=scarce?5.0:st.capacity_kg-5.0;
                    st.stored_material_kg[other]=scarce?st.capacity_kg-5.0:5.0;
                }
                SimCore packed;
                assert(packed.load_json(serialize_save_game(crowded)));
                const double cap=packed.cache_info("crash-cache-a").capacity_kg;
                const auto kg=[&](const std::string& k){ const auto c=packed.cache_info("crash-cache-a"); return c.stored.at(k); };
                for (int guard=0; packed.bot_info("crash-bot-02").bot.cargo_kg>0.0; ++guard) { assert(guard<4000); assert(packed.advance_ticks(1000000)); }
                assert(std::abs(packed.cache_info("crash-cache-a").stored_kg-cap)<1e-9);
                if (scarce) assert(std::abs(kg(mine)-6.5)<1e-9 && packed.bot_info("crash-bot-02").bot.working);
                else assert(std::abs(kg(other)-5.0)<1e-9 && !packed.bot_info("crash-bot-02").bot.working && packed.bot_info("crash-bot-02").bot.status.starts_with("Cache full"));
                assert(!packed.save_json().empty() && check3.load_json(packed.save_json()));
            }
            // Forged: a 1.5 kg load without the widened tray is refused.
            auto ft=deserialize_save_game(full);
            std::erase(ft.probes[0].opening_upgrades,std::string("wide-tray"));
            assert(!check3.load_json(serialize_save_game(ft)));
            assert(site.set_bot_working("crash-bot-02",false));
            for (int guard=0; site.bot_info("crash-bot-02").bot.state!="docked"; ++guard) { assert(guard<600); assert(site.advance_ticks(1000000)); }
            std::printf("WIDE_TRAY_NATIVE_PASS most=%.2f\n",most);
        }
        // Basin survey and the eye's scan mirror: a lens finds crag G, the
        // mirror's extra detail finds crag F, and F's crystal makes the fine stage.
        {
            const std::string A="crash-outcrop-a",F="crash-crag-f",G="crash-crag-g";
            SimCore keep; assert(keep.load_json(site.save_json()));
            const auto blank=[&](const std::string& lot) {
                const auto ask=[&](const char* q,bool seated) {
                    recharge(60000.0);
                    assert(site.allocate_power(3,25.0));
                    if (seated) assert(site.seat_campaign_crusher(lot));
                    const auto out=site.run_research_question(lot,q);
                    if (!out.accepted) { std::fprintf(stderr,"%s %s refused: %s\n",lot.c_str(),q,out.refusal.c_str()); std::abort(); }
                    for (int guard=0; site.phase_cycle() || site.tray_job(); ++guard) { assert(guard<900); assert(site.advance_ticks(1000000)); }
                };
                assert(site.set_campaign_crusher_load(0) || true);
                ask("thermal",true);
                ask("melt",true);
                ask("cast_blank",true);
            };
            // Free the bench rock: portion A-02 becomes a lens.
            follow(65,30,60);
            recharge(3000.0);
            assert(site.start_portion(0,"crash-station-a",bench,A) && site.advance_ticks(SimCore::kPortionTicks+SimCore::kFixedStepTicks));
            const int n=site.station_info("crash-station-a").rock_portions.at(A);
            const auto alot=SimCore::portion_lot(A,n);
            bank(SimCore::portion_id(A,n));
            assert(site.detach_tool(0) && site.stage_campaign_optics(alot) && site.run_research_question(alot,"inspect").accepted && site.attach_tool(0));
            assert(site.fabricate_blocker(0,"crash-fab-a","scan-mirror",bid)=="Install Lens Mk I first: the mirror steps its image");
            blank(alot);
            for (int stage=0;stage<4;++stage) {
                recharge(20000.0);
                assert(site.seat_campaign_crusher(alot) && site.run_research_question(alot,lens_question[stage]).accepted);
                assert(site.advance_ticks(20000000) && !site.tray_job());
            }
            const double lens=lens_resolution_px_v1(A);
            assert(site.eye_feed_px(false)==lens && site.eye_feed_px(true)==lens);
            const auto stand=[&](double x,double y,double z) {
                auto g=deserialize_save_game(site.save_json());
                g.probes[0].probe.position_m={x,y,z};
                assert(site.load_json(serialize_save_game(g)));
            };
            const auto survey=[&] {
                recharge(6000.0);
                for (int guard=0; site.awakening_irradiance()<SimCore::kSurveyMinIrradiance; ++guard) { assert(guard<4000); assert(site.advance_ticks(10000000)); }
                recharge(6000.0);
                const auto why=site.basin_survey_blocker();
                if (!why.empty()) { std::fprintf(stderr,"SURVEY BLOCKER %s\n",why.c_str()); std::abort(); }
                const double j=site.stored_energy_j();
                assert(site.start_basin_survey() && site.outcrop_job_kind()=="survey" && site.stored_energy_j()<=j-SimCore::kSiteSurveyJ+1e-6);
                assert(site.save_json().empty() && !site.start_basin_survey());
                assert(site.advance_ticks(SimCore::kSiteSurveyTicks+SimCore::kFixedStepTicks) && site.outcrop_job_kind().empty());
                return site.last_outcrop_result();
            };
            // From the crash point nothing is close enough; from the ramp's foot G is, F is not.
            assert(survey().find("nothing new within")!=std::string::npos && !site.outcrop_info(G).exists);
            if (site.arm_info(0).tool_attached) assert(site.detach_tool(0));
            follow(0,0,0);
            assert(site.toggle_arm(0) && site.advance_ticks(10000000));
            stand(0.0,12.0,-2.75);
            const auto first=survey();
            assert(first.find("Crag G")!=std::string::npos && first.find("Crag F")==std::string::npos);
            assert(site.outcrop_info(G).exists && site.outcrop_info(G).remaining_kg==40.0 && !site.outcrop_info(F).exists);
            stand(0.0,0.0,0.0);
            assert(site.toggle_arm(0) && site.advance_ticks(4000000) && site.attach_tool(0));
            follow(75,40,60);
            recharge(9000.0);
            { const auto blk=site.fabricate_blocker(0,"crash-fab-a","scan-mirror",bid);
              if (!blk.empty()) { std::fprintf(stderr,"MIRROR BLOCKER %s\n",blk.c_str()); std::abort(); } }
            assert(site.fabricate_blocker(0,"crash-fab-a","fine-scan",cid).find("Prove the crystal clear")!=std::string::npos);
            assert(site.start_fabricate(0,"crash-fab-a","scan-mirror",bid) && site.advance_ticks(120*everward::simulation::SimulationClock::TicksPerSecond+SimCore::kFixedStepTicks));
            assert(site.has_upgrade("scan-mirror") && site.eye_feed_px(false)==3*lens && site.eye_feed_px(true)==1.5*lens);
            const auto mirrored=site.save_json();
            SimCore again; assert(again.load_json(mirrored) && again.save_json()==mirrored);
            // Forged: the fine stage without proven crystal.
            auto fx=deserialize_save_game(mirrored);
            fx.probes[0].opening_upgrades.push_back("fine-scan");
            assert(!again.load_json(serialize_save_game(fx)));
            assert(site.detach_tool(0)); follow(0,0,0); assert(site.toggle_arm(0) && site.advance_ticks(10000000));
            stand(0.0,12.0,-2.75);
            assert(survey().find("Crag F")!=std::string::npos && site.outcrop_info(F).exists);
            // The arm reaches both crags from beside them.
            for (const auto& s:SimCore::basin_sites()) {
                if (SimCore::beyond_rift(s.center.x,s.center.y)) continue;   // no save stands there without a hop
                if (s.id==std::string(kIceSeamId)) continue;   // found, and reached, only in full colour (below)
                if (s.buried) {   // only the flyer finds it (docs/FLYER_MK1.md); the arm reaches it all the same
                    assert(!site.outcrop_info(s.id).exists);
                    auto g=deserialize_save_game(site.save_json()); g.probes[0].probe.position_m={s.center.x-3.0,s.center.y+1.7,-2.75};
                    SimCore low; assert(low.load_json(serialize_save_game(g)) && low.add_opening_outcrop(s.id,s.center.x,s.center.y,s.center.z,s.radius_m,s.kg));
                    assert(low.tool_work_pose(0,s.id));
                    continue;
                }
                stand(s.center.x-3.0,s.center.y+1.7,-2.75);
                assert(site.tool_work_pose(0,s.id));
            }
            stand(0.0,0.0,0.0);
            // Test-only haul: three drilled passes of F go straight into the cache.
            { auto g=deserialize_save_game(site.save_json());
              for (auto& d:g.probes[0].world_deposits) if (d.body_id==F) { d.remaining_kg-=1.5; d.extracted_kg+=1.5; }
              for (auto& st:g.probes[0].opening_structures) if (st.kind=="cache") st.stored_material_kg["bulk:"+F]=1.5;
              if (!site.load_json(serialize_save_game(g))) { std::fprintf(stderr,"HAUL save refused\n"); std::abort(); } }
            assert(site.toggle_arm(0) && site.advance_ticks(4000000) && site.attach_tool(0));
            follow(65,30,60);
            recharge(3000.0);
            assert(site.start_portion(0,"crash-station-a",bench,F) && site.advance_ticks(SimCore::kPortionTicks+SimCore::kFixedStepTicks));
            const auto flot=SimCore::portion_lot(F,1);
            bank(SimCore::portion_id(F,1));
            assert(site.detach_tool(0) && site.stage_campaign_optics(flot) && site.run_research_question(flot,"inspect").accepted && site.attach_tool(0));
            assert(site.seat_campaign_crusher(flot) && site.set_campaign_crusher_load(1) && site.run_research_question(flot,"crush").accepted);
            assert(site.set_campaign_crusher_load(2) && site.run_research_question(flot,"higher_load").observation->outcome==PrimitiveOutcome::NoFracture);
            assert(site.set_campaign_crusher_load(0) && site.run_research_question(flot,"electrical").accepted);
            blank(flot);
            recharge(20000.0);
            assert(site.seat_campaign_crusher(flot) && site.run_research_question(flot,lens_question[0]).accepted && site.advance_ticks(20000000));
            assert(site.rock_proven_clear(F) && !site.rock_proven_clear(cid));
            follow(75,40,60);
            recharge(12000.0);
            { const auto blk=site.fabricate_blocker(0,"crash-fab-a","fine-scan",F);
              if (!blk.empty()) { std::fprintf(stderr,"FINE BLOCKER %s\n",blk.c_str()); std::abort(); } }
            assert(site.start_fabricate(0,"crash-fab-a","fine-scan",F) && site.advance_ticks(150*everward::simulation::SimulationClock::TicksPerSecond+SimCore::kFixedStepTicks));
            assert(site.has_upgrade("fine-scan") && site.eye_feed_px(false)==1920.0 && site.eye_feed_px(true)==960.0);
            const auto fine=site.save_json();
            assert(again.load_json(fine) && again.save_json()==fine);
            // Rock light: F's own glass becomes the first filter, then rocks can be read from afar.
            {
                const std::string H="crash-crag-h",J="crash-crag-j";
                assert(site.rock_reading_blocker("crash-crag-z")=="Find the rock first");
                assert(site.rock_reading_blocker(F).starts_with("Mount a colour filter first"));
                for (int stage=0;stage<3;++stage) {
                    recharge(20000.0);
                    const bool seated=site.seat_campaign_crusher(flot);
                    const auto why=std::string(seated?"seated: ":"not seated: ")+site.filter_blocker(flot,stage);
                    if (!seated || !site.run_research_question(flot,filter_question[stage]).accepted) { std::fprintf(stderr,"FILTER %d %s\n",stage,why.c_str()); std::abort(); }
                    assert(site.advance_ticks(20000000) && !site.tray_job());
                }
                assert(site.mounted_filter_count()==1);
                assert(site.detach_tool(0)); follow(0,0,0); assert(site.toggle_arm(0) && site.advance_ticks(10000000));
                stand(0.0,12.0,-2.75);
                survey();
                assert(site.outcrop_info(H).exists && site.outcrop_info(J).exists);
                // In shades of grey the ice seam looks like pale ground (docs/DEPARTURE_MK1.md).
                assert(!site.outcrop_info(kIceSeamId).exists);
                const auto read=[&](const std::string& rock) {
                    for (int guard=0; site.awakening_irradiance()<SimCore::kSurveyMinIrradiance; ++guard) { assert(guard<4000); assert(site.advance_ticks(10000000)); }
                    recharge(3000.0);
                    const auto why=site.rock_reading_blocker(rock);
                    if (!why.empty()) { std::fprintf(stderr,"READ BLOCKER %s\n",why.c_str()); std::abort(); }
                    const double before=site.stored_energy_j();
                    assert(site.start_rock_reading(rock) && site.outcrop_job_kind()=="reading" && site.stored_energy_j()<=before-349.0 && site.save_json().empty());
                    assert(site.advance_ticks(6*everward::simulation::SimulationClock::TicksPerSecond+SimCore::kFixedStepTicks) && site.outcrop_job_kind().empty());
                    return *site.rock_reading(rock);
                };
                assert(site.rock_reading_blocker(A).starts_with("The rock spine hides it"));
                for (const auto& rock:{H,J,F}) {
                    const auto r=read(rock);
                    std::printf("ROCK_LIGHT %s px=%d gas=%.3f+-%.3f clear=%.2f+-%.2f :: %s\n",rock.c_str(),r.pixels,r.gas,r.gas_error,r.clear,r.clear_error,rock_light_words(r).c_str());
                    assert(std::abs(r.gas-volatile_fraction_v1(rock))<=r.gas_error+1e-9 && std::abs(r.clear-lens_transmission_v1(rock))<=r.clear_error+1e-9);
                }
                // The dry decoy is told apart from the prize without driving to either.
                assert(rock_light_verdict(site.rock_reading(H)->gas,site.rock_reading(H)->gas_error,propellant_min_fraction)==-1);
                assert(rock_light_verdict(site.rock_reading(F)->gas,site.rock_reading(F)->gas_error,propellant_min_fraction)==1);
                // The same look again teaches nothing; a closer one is sharper.
                assert(site.rock_reading_blocker(F).starts_with("This would be no sharper"));
                const auto far=*site.rock_reading(F);
                stand(20.0-3.0,40.0+1.7,-2.75);
                const auto near=read(F);
                assert(near.pixels>far.pixels && near.gas_error<far.gas_error);
                const auto kept=site.save_json();
                assert(again.load_json(kept) && again.save_json()==kept && *again.rock_reading(F)==near);
                // Forged: more colours than filters, a reading from the future, an unknown rock.
                for (int k=0;k<3;++k) {
                    auto g=deserialize_save_game(kept);
                    auto& r=g.probes[0].rock_readings[0];
                    if (k==0) r.bands=2; else if (k==1) r.tick=g.simulation_tick+1; else r.rock="crash-crag-z";
                    bool loaded=false;
                    try { loaded=again.load_json(serialize_save_game(g)); } catch (const std::exception&) {}
                    assert(!loaded);
                }
                // Losing the optics spoils it: nothing recorded, energy gone.
                stand(-9.0,33.0,-2.75);
                survey();
                recharge(3000.0);
                assert(site.start_rock_reading("crash-crag-k") && site.allocate_power(2,0.0));
                assert(site.advance_ticks(SimCore::kFixedStepTicks*2) && site.outcrop_job_kind().empty());
                assert(site.last_outcrop_result().starts_with("Reading interrupted") && !site.rock_reading("crash-crag-k"));
                std::printf("ROCK_LIGHT_NATIVE_PASS\n");
                // True colour (docs/COLOUR_FILTER_WHEEL_MK1.md): blue glass is on the near floor,
                // red only beyond the rift. Both go through the ordinary bench route.
                const std::string K="crash-crag-k",U="crash-crag-u";
                assert(site.outcrop_info(U).exists && site.site_appearance(U).ends_with("tinted red") && site.site_appearance(K).ends_with("tinted blue"));
                for (const auto& c:SimCore::basin_sites())
                    assert(!(filter_band_v1(c.id)==0 && filter_selectivity_v1(c.id)>=filter_min_selectivity) || SimCore::beyond_rift(c.center.x,c.center.y));
                stand(0.0,0.0,0.0);
                for (const auto& [rock,band]:std::vector<std::pair<std::string,int>>{{K,2},{U,0}}) {
                    // Test-only haul, as for F above: one drilled pass goes straight into the cache.
                    auto g=deserialize_save_game(site.save_json());
                    for (auto& d:g.probes[0].world_deposits) if (d.body_id==rock) { d.remaining_kg-=0.5; d.extracted_kg+=0.5; }
                    for (auto& st:g.probes[0].opening_structures) if (st.kind=="cache") st.stored_material_kg["bulk:"+rock]=0.5;
                    if (!site.load_json(serialize_save_game(g))) { std::fprintf(stderr,"HAUL %s refused\n",rock.c_str()); std::abort(); }
                    if (site.arm_info(0).deployment_fraction==0) assert(site.toggle_arm(0) && site.advance_ticks(4000000));
                    if (!site.arm_info(0).tool_attached) assert(site.attach_tool(0));
                    follow(65,30,60);
                    recharge(3000.0);
                    assert(site.start_portion(0,"crash-station-a",bench,rock) && site.advance_ticks(SimCore::kPortionTicks+SimCore::kFixedStepTicks));
                    const auto lot=SimCore::portion_lot(rock,1);
                    bank(SimCore::portion_id(rock,1));
                    assert(site.detach_tool(0) && site.stage_campaign_optics(lot) && site.run_research_question(lot,"inspect").accepted && site.attach_tool(0));
                    blank(lot);
                    for (int stage=0;stage<3;++stage) {
                        recharge(20000.0);
                        assert(site.seat_campaign_crusher(lot));
                        const auto why=site.filter_blocker(lot,stage);
                        if (!why.empty()) { std::fprintf(stderr,"FILTER %s %d %s\n",rock.c_str(),stage,why.c_str()); std::abort(); }
                        assert(site.run_research_question(lot,filter_question[stage]).accepted && site.advance_ticks(20000000) && !site.tray_job());
                    }
                    assert(site.installed_filters()[band] && site.installed_filters()[band]->lot_id==lot);
                }
                assert(site.mounted_filter_count()==3);
                {
                    // Ice seam: full colour tells it from the ground, and it holds a launch's worth of gas.
                    SimCore ice; assert(ice.load_json(site.save_json()));
                    // Drive with the arm stowed, as the game requires.
                    assert(ice.detach_tool(0));
                    const auto home=ice.plan_arm_path(0,0,0,0); assert(home);
                    for (const auto& q:*home) assert(ice.set_joint_targets(0,q.shoulder_degrees,q.elbow_degrees,q.wrist_degrees) && ice.advance_ticks(3000000));
                    assert(ice.toggle_arm(0) && ice.advance_ticks(10000000));
                    auto g=deserialize_save_game(ice.save_json());
                    g.probes[0].probe.position_m={0.0,12.0,-2.75}; g.probes[0].probe.stored_energy_j=60000;
                    assert(ice.load_json(serialize_save_game(g)));
                    while (ice.awakening_irradiance()<400.0) assert(ice.advance_ticks(10000000));
                    if (!ice.start_basin_survey()) {std::fprintf(stderr,"SEAM %s\n",ice.basin_survey_blocker().c_str()); std::abort();}
                    assert(ice.advance_ticks(SimCore::kSiteSurveyTicks+SimCore::kFixedStepTicks));
                    const auto seam=ice.outcrop_info(kIceSeamId);
                    assert(seam.exists && seam.remaining_kg==ice_seam_kg);
                    assert(ice_seam_kg*volatile_fraction_v1(kIceSeamId)>=400.0);
                    assert(ice.last_outcrop_result().find("an ice seam")!=std::string::npos);
                    auto beside=deserialize_save_game(ice.save_json());
                    // The arm reaches it from beside it, like any crag.
                    beside.probes[0].probe.position_m={-6.0,31.7,-2.75};
                    assert(ice.load_json(serialize_save_game(beside)) && ice.tool_work_pose(0,kIceSeamId));
                    const auto j=ice.save_json();
                    assert(!j.empty() && again.load_json(j) && again.save_json()==j);
                    std::printf("ICE_SEAM_NATIVE_PASS kg=%.0f gas=%.2f\n",seam.remaining_kg,volatile_fraction_v1(kIceSeamId));
                }
                const auto colour=site.save_json();
                assert(!colour.empty() && again.load_json(colour) && again.save_json()==colour);
                if (const char* out=std::getenv("EVERWARD_COLOUR_SAVE")) std::ofstream(out)<<colour;
                std::printf("TRUE_COLOUR_NATIVE_PASS bands=3\n");
            }
            std::printf("SCAN_MIRROR_NATIVE_PASS lens=%.0f mirror=%.0f fine=1920 survey_m=%.0f\n",lens,3*lens,site.survey_range_m());
            assert(site.load_json(keep.save_json()));
        }
        // Fix_It slice 2: hard-rock bearings free the seized starboard arm,
        // and every arm job then takes two thirds of the time.
        {
            follow(75,40,60);
            recharge(20000.0);
            const auto rock=site.station_info("crash-station-a").rock_cache_kg.at(cid)>=2.0 ? cid : bid;
            const auto blk=site.fabricate_blocker(0,"crash-fab-a","starboard-arm",rock);
            if (!blk.empty()) { std::fprintf(stderr,"ARM BLOCKER %s\n",blk.c_str()); std::abort(); }
            const double before=site.station_info("crash-station-a").rock_cache_kg.at(rock);
            assert(!site.starboard_arm_repaired() && std::abs(site.arm_job_seconds(SimCore::kDrillPassTicks)-60.0)<1e-9);
            assert(site.start_fabricate(0,"crash-fab-a","starboard-arm",rock) && site.advance_ticks(120*everward::simulation::SimulationClock::TicksPerSecond+SimCore::kFixedStepTicks));
            assert(site.starboard_arm_repaired());
            const auto left=site.station_info("crash-station-a").rock_cache_kg;
            assert(std::abs((left.contains(rock) ? left.at(rock) : 0.0)-(before-2.0))<1e-9);
            assert(site.fabricate_blocker(0,"crash-fab-a","starboard-arm",rock)=="The starboard arm is already repaired");
            assert(std::abs(site.arm_job_seconds(SimCore::kDrillPassTicks)-40.0)<0.01);
            const auto fixed=site.save_json();
            SimCore check3;
            assert(!fixed.empty() && check3.load_json(fixed) && check3.save_json()==fixed && check3.starboard_arm_repaired());
            // Forged: a repaired arm with no fabricator is refused.
            auto fa=deserialize_save_game(fixed);
            std::erase_if(fa.probes[0].opening_structures,[](const auto& st){return st.kind=="fabricator";});
            assert(!check3.load_json(serialize_save_game(fa)));
            std::printf("STARBOARD_ARM_NATIVE_PASS drill_pass_s=%.1f\n",site.arm_job_seconds(SimCore::kDrillPassTicks));
        }
        const auto c_found=site.save_json();
        SimCore fourteenth;
        assert(!c_found.empty() && fourteenth.load_json(c_found) && fourteenth.save_json()==c_found);
        auto fc=deserialize_save_game(c_found);
        for (auto& d:fc.probes[0].world_deposits) if (d.body_id==cid) d.remaining_kg=kSurveySiteKg+3.0;
        assert(!fourteenth.load_json(serialize_save_game(fc)));
        std::printf("OUTCROP_C_NATIVE_PASS c_remaining=%.2f c_cached=%.2f\n",site.outcrop_info(cid).remaining_kg,site.station_info("crash-station-a").rock_cache_kg.at(cid));
        std::printf("FAB_NATIVE_PASS upgrades=%zu cache_capacity=%.0f\n",site.upgrades().size(),site.cache_info("crash-cache-a").capacity_kg);
        std::printf("MINER_B_NATIVE_PASS b_extracted=%.2f\n",site.outcrop_info(bid).extracted_kg);
        std::printf("SCOUT_NATIVE_PASS site=%s remaining=%.2f cache_kg=%.2f\n",bid.c_str(),binfo2.remaining_kg,site.cache_info("crash-cache-a").stored_kg);
    }
    std::puts("SPECIMEN_NATIVE_PASS both_arms=2 mass=0.42 save_roundtrip=pass starboard_arm=pass crush=pass journal_checkpoint=pass provenance=pass campaign_optics=pass campaign_crush=pass electrical=pass thermal=pass phase=pass casting=pass refinement=pass tray=pass electrical_component=pass outcrop_cut=pass outcrop_drill=pass storage_cache=pass research_station=pass mining_bot=pass survey_bot=pass miner_retarget=pass fabricator=pass outcrop_c=pass insulated_lead=pass second_miner=pass wide_tray=pass");
}
