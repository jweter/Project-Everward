#include "everward/simulation/primitive_material_lab.hpp"
#undef NDEBUG
#include <cassert>
#include <cstdio>
#include <limits>

using namespace everward::simulation;

int main() {
    PrimitiveMaterialLab lab;
    auto runtime = DamageAwareProbeRuntime::make_canonical_ev0001();
    ManipulatorArmState port;
    port.is_deployed = true;
    port.deployment_fraction = 1.0;
    port.tool_attached = true;
    auto rig = ManipulatorRig::restore_from_snapshot(port, ManipulatorArmState{});
    auto no_tool = ManipulatorRig::restore_from_snapshot(ManipulatorArmState{}, ManipulatorArmState{});
    lab.register_sample({"MAT-0001","MAT-0001-F","Irregular opaque solid",500.0});
    lab.register_sample({"MAT-0002","MAT-0002-F","Smooth opaque solid",2000.0});
    const auto initial = runtime.snapshot().stored_energy_j;
    int checks = 0;
    auto check = [&](bool ok) { ++checks; assert(ok); };
    PrimitiveTestEquipment equipped{true,true,1000.0};
    check(!lab.run("MAT-0001",PrimitiveTest::Inspect,runtime,rig,equipped).accepted);
    check(runtime.snapshot().storage_used_kg == 0.0);
    check(lab.observations().empty());
    runtime.add_stored_material_kg(0.5,"MAT-0001");
    runtime.add_stored_material_kg(0.75,"MAT-0002");
    runtime.allocate_power(PowerSubsystem::Sensors,0.0);
    check(!lab.run("MAT-0001",PrimitiveTest::Inspect,runtime,rig,equipped).accepted);
    check(runtime.snapshot().stored_energy_j == initial);
    runtime.allocate_power(PowerSubsystem::Sensors,50.0);
    runtime.allocate_power(PowerSubsystem::Computation,25.0);
    check(!lab.run("MAT-0001",PrimitiveTest::Inspect,runtime,rig,{false,true,1000.0}).accepted);
    auto observed = lab.run("MAT-0001",PrimitiveTest::Inspect,runtime,rig,equipped);
    check(observed.accepted && observed.observation->outcome == PrimitiveOutcome::Observed);
    check(observed.observation->detail == "Irregular opaque solid; composition unknown");
    check(!observed.observation->applied_force_n.has_value());
    check(runtime.snapshot().stored_energy_j == initial - PrimitiveMaterialLab::inspect_energy_j);
    check(runtime.material_inventory_kg().at("MAT-0001") == 0.5);
    check(!lab.run("MAT-0001",PrimitiveTest::Crush,runtime,no_tool,equipped).accepted);
    check(!lab.run("MAT-0001",PrimitiveTest::Crush,runtime,rig,{true,false,1000.0}).accepted);
    check(!lab.run("MAT-0001",PrimitiveTest::Crush,runtime,rig,{true,true,std::numeric_limits<double>::quiet_NaN()}).accepted);
    check(lab.observations().size() == 1);
    auto failed = lab.run("MAT-0002",PrimitiveTest::Crush,runtime,rig,equipped);
    check(failed.accepted && failed.observation->outcome == PrimitiveOutcome::NoFracture);
    check(failed.observation->applied_force_n == 1000.0);
    check(failed.observation->detail.find("higher loads untested") != std::string::npos);
    check(runtime.material_inventory_kg().at("MAT-0002") == 0.75);
    check(runtime.snapshot().stored_energy_j == initial - PrimitiveMaterialLab::inspect_energy_j - PrimitiveMaterialLab::crush_energy_j);
    auto crushed = lab.run("MAT-0001",PrimitiveTest::Crush,runtime,rig,equipped);
    check(crushed.accepted && crushed.observation->outcome == PrimitiveOutcome::Fractured);
    check(crushed.observation->resulting_lot_id == "MAT-0001-F");
    check(!runtime.material_inventory_kg().contains("MAT-0001"));
    check(runtime.material_inventory_kg().at("MAT-0001-F") == 0.5);
    check(runtime.snapshot().storage_used_kg == 1.25);
    check(!lab.run("MAT-0001",PrimitiveTest::Crush,runtime,rig,equipped).accepted);
    check(lab.observations().size() == 3);
    check(runtime.snapshot().stored_energy_j == initial - PrimitiveMaterialLab::inspect_energy_j - 2*PrimitiveMaterialLab::crush_energy_j);
    runtime.allocate_power(PowerSubsystem::Computation,0.0);
    check(!lab.run("MAT-0002",PrimitiveTest::Crush,runtime,rig,equipped).accepted);
    runtime.allocate_power(PowerSubsystem::Computation,25.0);
    runtime.consume_stored_energy_j(runtime.snapshot().stored_energy_j);
    check(!lab.run("MAT-0002",PrimitiveTest::Crush,runtime,rig,equipped).accepted);
    check(lab.observations().size() == 3);
    check(runtime.snapshot().storage_used_kg == 1.25);
    bool duplicate = false;
    try { lab.register_sample({"MAT-0003","MAT-0001-F","solid",10.0}); }
    catch (const std::invalid_argument&) { duplicate = true; }
    check(duplicate);
    // Full hold can be transformed without increasing total cargo; a
    // preexisting destination lot must not merge evidence from two samples.
    PrimitiveMaterialLab full_lab;
    full_lab.register_sample({"MAT-0001","MAT-0001-F","Irregular opaque solid",500.0});
    auto full = DamageAwareProbeRuntime::make_canonical_ev0001();
    full.allocate_power(PowerSubsystem::Computation,25.0);
    full.add_stored_material_kg(0.5,"MAT-0001");
    full.add_stored_material_kg(0.5,"MAT-0001-F");
    full.add_stored_material_kg(499.0,"other");
    const auto full_energy = full.snapshot().stored_energy_j;
    check(!full_lab.run("MAT-0001",PrimitiveTest::Crush,full,rig,equipped).accepted);
    check(full.snapshot().storage_used_kg == 500.0 && full.snapshot().stored_energy_j == full_energy);
    check(full_lab.observations().empty());
    full.consume_stored_material_kg("MAT-0001-F",0.5);
    full.add_stored_material_kg(0.5,"other");
    auto full_crush = full_lab.run("MAT-0001",PrimitiveTest::Crush,full,rig,equipped);
    check(full_crush.accepted && full.snapshot().storage_used_kg == 500.0);
    check(full.material_inventory_kg().at("MAT-0001-F") == 0.5);
    check(full.material_inventory_kg().at("other") == 499.5);
    check(full_lab.observations().size() == 1);
    check(!full_lab.run("MAT-0002",PrimitiveTest::Inspect,full,rig,equipped).accepted);
    bool invalid = false;
    try { lab.register_sample({"MAT-0004","MAT-0004-F","solid",-1.0}); }
    catch (const std::invalid_argument&) { invalid = true; }
    check(invalid);
    std::printf("PRIMITIVE_MATERIAL_LAB_PASS checks=%d\n",checks);
}
