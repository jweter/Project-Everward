#include "everward/simulation/material_research_questions.hpp"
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
    const auto rig = ManipulatorRig::restore_from_snapshot(port, ManipulatorArmState{});
    PrimitiveTestEquipment eq{true,true,1000.0};
    lab.register_sample({"A","AF","Irregular solid",500.0});
    lab.register_sample({"B","BF","Smooth solid",2000.0});
    int checks=0;
    auto check=[&](bool ok){++checks; assert(ok);};
    auto query=[&](const std::string& lot){return material_research_questions(lot,lab,runtime,rig,eq);};
    auto get=[](const auto& qs,const std::string& id)->MaterialResearchQuestion {
        for(const auto& q:qs) if(q.id==id) return q;
        assert(false); return {};
    };
    using S=ResearchQuestionState;
    check(get(query("A"),"inspect").state==S::Blocked);
    check(get(query("A"),"crush").explanation=="sample not in inventory");
    runtime.add_stored_material_kg(0.5,"A");
    runtime.add_stored_material_kg(0.75,"B");
    runtime.allocate_power(PowerSubsystem::Computation,25.0);
    runtime.allocate_power(PowerSubsystem::Sensors,50.0);
    auto energy=runtime.snapshot().stored_energy_j;
    auto q=query("A");
    check(q.size()==4);
    check(get(q,"inspect").state==S::Ready);
    check(get(q,"crush").state==S::Ready);
    check(get(q,"burn").state==S::FutureInstrument && !get(q,"burn").test);
    check(get(q,"melt").state==S::FutureInstrument && !get(q,"melt").test);
    check(get(q,"crush").explanation==get(query("B"),"crush").explanation);
    check(runtime.snapshot().stored_energy_j==energy && lab.observations().empty());
    eq.visible_in_optics=false;
    check(get(query("A"),"inspect").state==S::Blocked);
    auto refusal=lab.run("A",PrimitiveTest::Inspect,runtime,rig,eq);
    check(!refusal.accepted && refusal.refusal==get(query("A"),"inspect").explanation);
    eq.visible_in_optics=true;
    check(lab.run("A",PrimitiveTest::Inspect,runtime,rig,eq).accepted);
    check(get(query("A"),"inspect").state==S::Investigated);
    check(get(query("B"),"inspect").state==S::Ready);
    check(get(query("A"),"inspect").explanation=="Irregular solid; composition unknown");
    // Identical readiness even when output identity collides and hidden
    // strengths differ. No predicted fracture can leak through the menu.
    runtime.add_stored_material_kg(0.1,"AF");
    runtime.add_stored_material_kg(0.1,"BF");
    check(get(query("A"),"crush").state==S::Blocked);
    check(get(query("A"),"crush").explanation==get(query("B"),"crush").explanation);
    check(!lab.run("B",PrimitiveTest::Crush,runtime,rig,eq).accepted);
    runtime.consume_stored_material_kg("AF",0.1);
    runtime.consume_stored_material_kg("BF",0.1);
    check(lab.run("B",PrimitiveTest::Crush,runtime,rig,eq).accepted);
    q=query("B");
    check(get(q,"crush").state==S::Investigated);
    check(get(q,"crush").observed_force_n==1000.0);
    check(get(q,"higher_load").state==S::Blocked);
    eq.crusher_force_n=1500.0;
    check(get(query("B"),"higher_load").state==S::Ready);
    check(lab.run("B",PrimitiveTest::Crush,runtime,rig,eq).accepted);
    eq.crusher_force_n=500.0;
    check(lab.run("B",PrimitiveTest::Crush,runtime,rig,eq).accepted);
    check(get(query("B"),"crush").observed_force_n==1500.0);
    eq.crusher_force_n=2100.0;
    eq.secured_in_crusher=false;
    check(get(query("B"),"higher_load").state==S::Blocked);
    eq.secured_in_crusher=true;
    check(get(query("B"),"higher_load").state==S::Ready);
    check(lab.run("B",PrimitiveTest::Crush,runtime,rig,eq).accepted);
    q=query("B");
    check(get(q,"crush").state==S::Investigated);
    check(get(q,"crush").observed_force_n==2100.0);
    check(get(q,"fragments").state==S::FutureInstrument);
    check(get(q,"fragments").explanation.find("BF")!=std::string::npos);
    check(q.size()==5);
    runtime.consume_stored_material_kg("BF",0.75);
    check(query("B").size()==4);
    runtime.consume_stored_energy_j(runtime.snapshot().stored_energy_j);
    check(get(query("A"),"crush").state==S::Blocked);
    check(get(query("A"),"inspect").state==S::Investigated);
    check(get(query("missing"),"crush").explanation=="unknown sample");
    check(lab.observations().size()==5);
    std::printf("MATERIAL_RESEARCH_QUESTIONS_PASS checks=%d\n",checks);
}
