#include "../src/everward_sim_core.hpp"
#ifdef NDEBUG
#undef NDEBUG // Keep test actions active in Release/CI builds.
#endif
#include <cassert>
#include <cmath>
#include <cstdio>
using namespace everward::binding;
void test_cell(bool qualified) {
    SimCore sim;
    assert(sim.toggle_arm(0));
    assert(sim.advance_ticks(5000000));
    assert(sim.arm_info(0).deployed);
    assert(sim.allocate_power(0,50.0));
    assert(sim.allocate_power(2,25.0));
    assert(sim.allocate_power(3,25.0));
    const std::array<std::string,4> roles={"cell-pos","cell-neg","cell-ion","cell-sep"};
    const std::array<std::string,4> bodies={"cast-source","awakening-specimen-08","cell-body-ion",qualified?"cell-body-sep-1":"survey-specimen-01"};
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
    const auto profile=cell_response_v2(bodies);
    // Every reading follows from the specimens' own tests; the order of the electrodes gives the sign.
    assert(profile.open_circuit_v>=1.0 && cell_response_v2({bodies[1],bodies[0],bodies[2],bodies[3]}).open_circuit_v==0.0);
    // A cell sealed under the older rule keeps the older readings.
    {
        auto older=deserialize_save_game(assembled);
        older.probes[0].experimental_cells[0].response_model=1;
        SimCore old_cell;
        assert(old_cell.load_json(serialize_save_game(older)) && old_cell.advance_ticks(SimCore::kFixedStepTicks));
        assert(old_cell.run_cell_step(id,"measure"));
        assert(old_cell.experimental_cells().at(0).open_circuit_v==cell_response_v1(bodies).open_circuit_v);
        const auto kept=old_cell.save_json();
        assert(old_cell.load_json(kept) && old_cell.save_json()==kept && old_cell.experimental_cells().at(0).response_model==1);
    }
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
    assert(cell_candidate_qualified_v1(final_cell)==qualified);
    assert(!replay.manufacture_battery(id,"missing","missing"));
    assert(!replay.run_cell_step(id,"install_battery"));
    if (!qualified) return;
    // Acquire both electrical parts through the real physical intake pipeline.
    assert(replay.detach_tool(0));
    const std::array<std::string,2> part_sources{"second-low","electrical-candidate-3"};
    const std::array<std::string,2> part_lots{"pack-conductor","pack-insulator"};
    for (int k=0;k<2;++k) {
        assert(replay.set_joint_targets(0,0,0,0) && replay.advance_ticks(10000000));
        const auto wrist=replay.arm_points(0).at(2);
        assert(replay.add_specimen(part_sources[k],wrist.x,wrist.y,wrist.z,.06,part_lots[k],.31));
        assert(replay.grasp_specimen(0,part_sources[k]));
        const auto path=replay.plan_specimen_delivery(0);
        assert(path && !path->empty());
        for (const auto& step:*path) {
            assert(replay.set_joint_targets(0,step.shoulder_degrees,step.elbow_degrees,step.wrist_degrees));
            assert(replay.advance_ticks(10000000));
        }
        assert(replay.deliver_specimen(0));
        assert(replay.stage_campaign_optics(part_lots[k]));
        assert(replay.run_research_question(part_lots[k],"inspect").accepted);
    }
    assert(replay.attach_tool(0));
    for(const auto& lot:part_lots) {
        assert(replay.seat_campaign_crusher(lot));
        assert(replay.run_research_question(lot,"thermal").accepted);
        for(const auto* op:{"melt","refine","qualify_electrical","form_electrical","inspect_electrical"}) {
            assert(replay.seat_campaign_crusher(lot));
            assert(replay.run_research_question(lot,op).accepted);
            assert(replay.advance_ticks(300000000));
        }
    }
    const auto conductor=campaign_link_lot(part_lots[0]), insulator=campaign_link_lot(part_lots[1]);
    const double mass=0.08+replay.inventory_kg(conductor)+replay.inventory_kg(insulator);
    const double before=replay.stored_energy_j(),capacity=replay.energy_capacity_j();
    const double storage=replay.storage_used_kg();
    assert(!replay.manufacture_battery(id,insulator,conductor));
    assert(!replay.manufacture_battery(id,conductor,conductor));
    assert(replay.stored_energy_j()==before);
    assert(replay.manufacture_battery(id,conductor,insulator));
    assert(replay.stored_energy_j()==before-battery_pack_work_j);
    assert(replay.energy_capacity_j()==capacity);
    assert(replay.inventory_kg(id)==0 && replay.inventory_kg(conductor)==0 && replay.inventory_kg(insulator)==0);
    const auto module=campaign_battery_lot(id);
    assert(replay.inventory_kg(module)==mass && std::abs(replay.storage_used_kg()-storage)<1e-9);
    assert(!replay.manufacture_battery(id,conductor,insulator) && !replay.run_cell_step(id,"install_battery"));
    const auto banked=replay.save_json();
    assert(!banked.empty() && replay.load_json(banked) && replay.save_json()==banked);
    assert(replay.advance_ticks(SimCore::kFixedStepTicks));
    assert(replay.allocate_power(2,0));
    assert(!replay.run_cell_step(id,"install_battery"));
    assert(replay.allocate_power(2,25));
    const auto install_energy=replay.stored_energy_j();
    const auto added=battery_capacity_v2(replay.experimental_cells()[0]);
    assert(replay.run_cell_step(id,"install_battery"));
    assert(replay.energy_capacity_j()==capacity+added);
    assert(added>50000.0); // an upgrade the player can feel: the probe wakes with 120 kJ
    // A module installed when it added next to nothing is brought up to date on loading.
    {
        auto older=deserialize_save_game(replay.save_json());
        older.probes[0].probe.energy_capacity_j=capacity+battery_capacity_v1(replay.experimental_cells()[0]);
        SimCore updated;
        assert(updated.load_json(serialize_save_game(older)) && updated.energy_capacity_j()==capacity+added);
    }
    assert(replay.stored_energy_j()==install_energy-battery_install_work_j);
    assert(replay.inventory_kg(module)==0 && std::abs(replay.storage_used_kg()+mass-storage)<1e-9);
    assert(!replay.run_cell_step(id,"install_battery"));
    const auto installed=replay.save_json();
    assert(!installed.empty() && replay.load_json(installed) && replay.save_json()==installed);
    auto bad=deserialize_save_game(installed);
    bad.probes[0].probe.energy_capacity_j+=1.0;
    assert(!replay.load_json(serialize_save_game(bad)) && replay.save_json()==installed);
    bad=deserialize_save_game(installed);
    bad.probes[0].experimental_cells[0].conductor_lot=insulator;
    assert(!replay.load_json(serialize_save_game(bad)) && replay.save_json()==installed);
    bad=deserialize_save_game(installed);
    bad.probes[0].experimental_cells[0].installed_tick=bad.simulation_tick+1;
    assert(!replay.load_json(serialize_save_game(bad)) && replay.save_json()==installed);
    // Test-only near-full checkpoint: the ordinary power integrator must
    // actually charge above the previous capacity, then supply a native load.
    auto full=deserialize_save_game(installed);
    full.probes[0].probe.stored_energy_j=capacity;
    assert(replay.load_json(serialize_save_game(full)));
    assert(replay.allocate_power(0,0) && replay.allocate_power(2,0) && replay.allocate_power(3,0));
    assert(replay.advance_ticks(10000000));
    assert(replay.stored_energy_j()>capacity && replay.stored_energy_j()<=capacity+added);
    const double charged=replay.stored_energy_j();
    assert(replay.allocate_power(0,50) && replay.allocate_power(2,25) && replay.allocate_power(3,25));
    assert(replay.advance_ticks(10000000));
    assert(replay.stored_energy_j()<charged);
    replay.enable_fix_it(true);
    assert(replay.advance_ticks(30000000));
    assert(!replay.save_json().empty());
    std::printf("BATTERY_NATIVE_PASS capacity_added_j=%.2f module_mass_kg=%.6f\n",added,mass);
}
int main() {
    test_cell(false);
    test_cell(true);
    std::puts("CELL_NATIVE_PASS");
}
