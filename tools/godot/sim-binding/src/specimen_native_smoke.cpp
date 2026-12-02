#include "../src/everward_sim_core.hpp"
#include <cassert>
#include <cstdio>
using namespace everward::binding;
int main() {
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
        assert(loaded.add_specimen("second",second.x,second.y,second.z,.06,"lot-second",.31));
        assert(loaded.grasp_specimen(arm,"second"));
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
        assert(both.specimen_provenance("lot-second")->source_body_id == "second");
        assert(both.specimen_provenance("unknown-lot")->source_body_id == "sample");
        assert(both.research_observations().size() == 2);
        assert(both.save_json() == loaded.save_json());
        assert(!both.seat_campaign_crusher("unknown-lot")); // no port tool
        if (arm == 1) {
            assert(both.toggle_arm(0));
            assert(both.advance_ticks(5000000));
        }
        assert(both.attach_tool(0));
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
        assert(resumed.research_observations().size() == 3);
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
        assert(final_core.research_observations().size() == 4);
        auto invalid_crush = deserialize_save_game(final_save);
        for (auto& r : invalid_crush.probes[0].specimen_provenance)
            if (r.lot_id == "unknown-lot") r.crush_trials.back().fractured = false;
        assert(!final_core.load_json(serialize_save_game(invalid_crush)));
        assert(final_core.save_json() == final_save);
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
    std::puts("SPECIMEN_NATIVE_PASS both_arms=2 mass=0.42 save_roundtrip=pass crush=pass journal_checkpoint=pass provenance=pass campaign_optics=pass campaign_crush=pass");
}
