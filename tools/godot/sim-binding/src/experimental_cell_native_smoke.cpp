#include "../src/everward_sim_core.hpp"
#ifdef NDEBUG
#undef NDEBUG // Keep test actions active in Release/CI builds.
#endif
#include <cassert>
#include <cmath>
#include <cstdio>
using namespace everward::binding;
int main() {
    SimCore sim;
    assert(sim.toggle_arm(0));
    assert(sim.advance_ticks(5000000));
    assert(sim.arm_info(0).deployed);
    assert(sim.allocate_power(0,50.0));
    assert(sim.allocate_power(2,25.0));
    assert(sim.allocate_power(3,25.0));
    const std::array<std::string,4> roles={"cell-pos","cell-neg","cell-ion","cell-sep"};
    const std::array<std::string,4> bodies={"cell-body-pos","cell-body-neg","cell-body-ion","cell-body-sep"};
    for (int k=0;k<4;++k) {
        assert(sim.set_joint_targets(0,0,0,0));
        assert(sim.advance_ticks(10000000));
        const auto wrist=sim.arm_points(0).at(2);
        assert(sim.add_specimen(bodies[k],wrist.x,wrist.y,wrist.z,.06,roles[k],.42));
        assert(sim.grasp_specimen(0,bodies[k]));
        auto plan=sim.plan_specimen_delivery(0);
        assert(plan && !plan->empty());
        for (const auto& action:*plan) {
            assert(sim.set_joint_targets(0,action.shoulder_degrees,action.elbow_degrees,action.wrist_degrees));
            assert(sim.advance_ticks(10000000));
        }
        assert(sim.deliver_specimen(0));
        assert(sim.stage_campaign_optics(roles[k]));
        assert(sim.run_research_question(roles[k],"inspect").accepted);
    }
    assert(!sim.assemble_experimental_cell(roles));
    assert(sim.attach_tool(0));
    for (const auto& lot:roles) {
        assert(sim.seat_campaign_crusher(lot));
        assert(sim.run_research_question(lot,"electrical").accepted);
        assert(sim.seat_campaign_crusher(lot));
        assert(sim.run_research_question(lot,"thermal").accepted);
        assert(sim.seat_campaign_crusher(lot));
        assert(sim.run_research_question(lot,"bias_pulse").accepted);
    }
    assert(!sim.assemble_experimental_cell({roles[0],roles[0],roles[2],roles[3]}));
    assert(sim.experimental_cells().empty());
    const double before_assembly=sim.stored_energy_j();
    assert(sim.assemble_experimental_cell(roles));
    assert(sim.stored_energy_j()==before_assembly-cell_assembly_energy_j);
    assert(!sim.assemble_experimental_cell(roles));
    const auto id=campaign_cell_lot(roles[0]);
    assert(std::abs(sim.inventory_kg(id)-.08)<1e-9);
    for (const auto& role:roles) assert(std::abs(sim.inventory_kg(role)-.40)<1e-9);
    assert(!sim.run_cell_step(id,"charge"));
    assert(!sim.run_cell_step(id,"measure")); // time-ordered experiment
    auto assembled=sim.save_json();
    assert(!assembled.empty());
    SimCore loaded;
    assert(loaded.load_json(assembled) && loaded.save_json()==assembled);
    const auto profile=cell_response_v1(bodies);
    assert(loaded.advance_ticks(SimCore::kFixedStepTicks));
    const double before_measure=loaded.stored_energy_j();
    assert(loaded.run_cell_step(id,"measure"));
    assert(loaded.stored_energy_j()==before_measure-cell_ocv_test_energy_j);
    assert(loaded.experimental_cells().at(0).open_circuit_v==profile.open_circuit_v);
    assert(loaded.experimental_cells().at(0).internal_resistance_ohm==profile.internal_resistance_ohm);
    assert(!loaded.run_cell_step(id,"measure"));
    for(int i=0;i<2;++i) {
        assert(loaded.advance_ticks(SimCore::kFixedStepTicks));
        const double before_charge=loaded.stored_energy_j();
        assert(loaded.run_cell_step(id,"charge"));
        assert(loaded.stored_energy_j()==before_charge-cell_charge_input_j);
        assert(loaded.experimental_cells()[0].buffered_energy_j==profile.retained_charge_j);
        assert(!loaded.run_cell_step(id,"charge"));
        auto charged_save=loaded.save_json();
        SimCore charged_loaded;
        assert(charged_loaded.load_json(charged_save) && charged_loaded.save_json()==charged_save);
        assert(charged_loaded.experimental_cells()[0].charged);
        assert(loaded.advance_ticks(SimCore::kFixedStepTicks));
        const double energy_before_sink=loaded.stored_energy_j();
        assert(loaded.run_cell_step(id,"discharge"));
        assert(loaded.stored_energy_j()==energy_before_sink); // never recharge probe
        assert(loaded.experimental_cells()[0].buffered_energy_j==0.0);
        assert(loaded.experimental_cells()[0].cycles==i+1);
        assert(!loaded.run_cell_step(id,"discharge"));
    }
    assert(loaded.experimental_cells()[0].cumulative_charge_input_j==400.0);
    assert(loaded.experimental_cells()[0].cumulative_load_output_j==profile.discharge_to_sink_j*2);
    assert(!loaded.run_cell_step(id,"charge"));
    assert(loaded.advance_ticks(SimCore::kFixedStepTicks));
    const double before_thermal=loaded.stored_energy_j();
    assert(loaded.run_cell_step(id,"thermal"));
    assert(loaded.stored_energy_j()==before_thermal-cell_thermal_test_energy_j);
    assert(loaded.experimental_cells()[0].max_temperature_k==profile.max_temperature_k);
    assert(!loaded.run_cell_step(id,"thermal"));
    const auto final_save=loaded.save_json();
    SimCore replay;
    assert(replay.load_json(final_save) && replay.save_json()==final_save);
    const auto& final_cell=replay.experimental_cells().at(0);
    assert(final_cell.cycles==2 && !final_cell.charged && final_cell.thermal_tested);
    assert(cell_candidate_qualified_v1(final_cell)==
        (profile.open_circuit_v>=.5 && profile.internal_resistance_ohm<=65.0 &&
         profile.max_temperature_k<=320.0 && profile.discharge_to_sink_j*2/400.0>=.55));
    auto broken=deserialize_save_game(final_save);
    broken.probes[0].experimental_cells[0].cumulative_load_output_j+=1.0;
    assert(!replay.load_json(serialize_save_game(broken)));
    assert(replay.save_json()==final_save);
    broken=deserialize_save_game(final_save);
    broken.probes[0].experimental_cells[0].last_tick=broken.simulation_tick+1;
    assert(!replay.load_json(serialize_save_game(broken)));
    assert(replay.save_json()==final_save);
    broken=deserialize_save_game(final_save);
    broken.probes[0].experimental_cells[0].role_lots[3]=roles[0];
    assert(!replay.load_json(serialize_save_game(broken)));
    assert(replay.save_json()==final_save);
    std::puts("CELL_NATIVE_PASS");
}
