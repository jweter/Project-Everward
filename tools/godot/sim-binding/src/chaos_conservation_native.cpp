// CHAOS-05: standalone, test-only native command replay and scoped conservation
// ledgers. Uses the exact same SimCore as the Godot GDExtension. No game saves
// except the explicitly bundled fixture files, and no production code changes.
#include "everward_sim_core.hpp"

#include <cmath>
#include <fstream>
#include <functional>
#include <iostream>
#include <iterator>
#include <map>
#include <memory>
#include <stdexcept>
#include <string>
#include <vector>

using namespace everward::binding;
using namespace everward::simulation;

namespace {
constexpr auto fixed = SimCore::kFixedStepTicks;
constexpr auto second = SimulationClock::TicksPerSecond;
constexpr double mass_tol = 1e-9;
constexpr double energy_tol = 1e-6;
const std::string rock_a = "crash-outcrop-a", rock_b = "crash-outcrop-b";
const std::string cache_id = "crash-cache-a", fab_id = "crash-fab-a", station_id = "crash-station-a";
const std::string bulk_b = "bulk:" + rock_b;
const Vector3d pickup{2.071,-1.578,-3.594};

struct Audit {
    JsonValue rows = JsonValue::make_array();
    bool pass = true;
    void eq(const std::string& id, double actual, double expected, double tol = 0.0) {
        // Nonfinite observations are evidence of a bound failure, not valid
        // JSON numbers. Represent them explicitly and fail closed.
        const bool finite = std::isfinite(actual) && std::isfinite(expected);
        const bool ok = finite && std::abs(actual-expected) <= tol;
        JsonValue row = JsonValue::make_object();
        row.set("id", id);
        row.set("actual", std::isfinite(actual) ? JsonValue(actual) : JsonValue());
        row.set("expected", std::isfinite(expected) ? JsonValue(expected) : JsonValue());
        row.set("tolerance", tol); row.set("ok", ok);
        rows.push_back(std::move(row)); pass = pass && ok;
    }
    void yes(const std::string& id, bool ok) { eq(id, ok ? 1.0 : 0.0, 1.0); }
};

void emit(JsonValue row) {
    // JsonValue's normal representation is pretty-printed. Newlines in string
    // content are escaped by the serializer; strip formatting newlines only.
    auto line = row.dump();
    std::erase(line, '\n');
    std::cout << "CHAOS_CONSERVATION " << line << std::endl;
}
JsonValue event(const char* kind, const std::string& scenario) {
    auto row = JsonValue::make_object();
    row.set("event", kind); row.set("case", scenario);
    return row;
}
JsonValue names(const std::vector<std::string>& list) {
    auto value = JsonValue::make_array();
    for (const auto& item : list) value.push_back(item);
    return value;
}

struct Step { std::string name; std::function<void(Audit&)> action; };
struct Case {
    SimCore sim;
    std::vector<Step> steps;
    void add(std::string name, std::function<void(Audit&)> action) {
        steps.push_back({std::move(name), std::move(action)});
    }
};

// Only fixed repository fixtures may be read. No command-line file names or
// external checkpoint data are accepted, even in explicit replay.
std::string fixture(const char* name) {
    if (std::string_view(name)!="team" && std::string_view(name)!="workers" && std::string_view(name)!="orbit")
        throw std::runtime_error("unrecognized fixture");
    const auto path = std::string("tools/godot/world-spike/earned_eye/") + name + "_save.json";
    std::ifstream input(path, std::ios::binary);
    if (!input) throw std::runtime_error("bundled fixture unavailable");
    input.seekg(0,std::ios::end);
    const auto size=input.tellg();
    if (size<=0 || size>4*1024*1024) throw std::runtime_error("invalid fixture size");
    input.seekg(0);
    std::string data{std::istreambuf_iterator<char>(input), {}};
    if (data.size()!=static_cast<std::size_t>(size)) throw std::runtime_error("fixture read incomplete");
    return data;
}
void load_fixed(SimCore& sim, const char* name) {
    if (!sim.load_json(fixture(name))) throw std::runtime_error("bundled fixture rejected");
}
bool follow(SimCore& sim, double s, double e, double w) {
    const auto path = sim.plan_arm_path(0,s,e,w);
    if (!path || path->size()>100) return false;
    for (auto a:*path) {
        if (!sim.set_joint_targets(0,a.shoulder_degrees,a.elbow_degrees,a.wrist_degrees)
            || !sim.advance_ticks(3*second)) return false;
    }
    return true;
}
bool delivered(SimCore& sim, const std::string& id, double shoulder, double elbow, double wrist) {
    if (sim.arm_info(0).tool_attached && !sim.detach_tool(0)) return false;
    if (!sim.begin_specimen_acquisition(0,id) || !follow(sim,shoulder,elbow,wrist) || !sim.grasp_specimen(0,id)) return false;
    const auto path = sim.plan_specimen_delivery(0);
    if (!path || path->size()>100) return false;
    for (auto a:*path) {
        if (!sim.set_joint_targets(0,a.shoulder_degrees,a.elbow_degrees,a.wrist_degrees)
            || !sim.advance_ticks(3*second)) return false;
    }
    return sim.deliver_specimen(0);
}
bool recharge(SimCore& sim, double j) {
    // Bounded genuine simulation steps; no grants to stored energy.
    for (int i=0;i<900 && sim.stored_energy_j()<j;++i)
        if (!sim.advance_ticks(second)) return false;
    return sim.stored_energy_j()>=j;
}
double stored(const SimCore& s, const std::string& key) {
    const auto c=s.cache_info(cache_id);
    const auto it=c.stored.find(key);
    return it==c.stored.end()?0.0:it->second;
}
double escrow(const SimCore& s, const std::string& key) {
    double kg=0;
    for (const auto& p:s.neighbour().outbox) if (p.key==key) kg+=p.kg;
    return kg;
}
double received(const SimCore& s, const std::string& key) {
    const auto& ledger=s.neighbour().received_kg;
    const auto it=ledger.find(key);
    return it==ledger.end()?0.0:it->second;
}
void cache_bounds(Audit& a, const SimCore& s) {
    const auto c=s.cache_info(cache_id);
    double summed=0;
    bool valid=c.exists && std::isfinite(c.capacity_kg) && c.capacity_kg>=0;
    for (const auto& [key,kg]:c.stored) {valid=valid && !key.empty() && std::isfinite(kg) && kg>=0; summed+=kg;}
    a.yes("cache_bounds",valid && c.stored_kg>=0 && c.stored_kg<=c.capacity_kg+mass_tol);
    a.eq("cache_sum",c.stored_kg,summed,mass_tol);
}
void outcrop_mass(Audit& a,const SimCore& s,double total) {
    const auto o=s.outcrop_info(rock_a);
    a.yes("deposit_bounds",o.exists && o.remaining_kg>=0 && o.extracted_kg>=0);
    a.eq("deposit_mass",o.remaining_kg+o.extracted_kg,total,mass_tol);
}

// Account explicitly for the authored daily exposed-rock renewal: it is
// a source term, not a duplication defect. Only the fresh isolated A node
// is reconciled; no claims about closed-world mass across regeneration.
double weather_only(double remaining,double extracted,std::int64_t from,std::int64_t to) {
    if (extracted<=0) return remaining;
    const auto days=to/kAwakeningLightPeriodTicks-from/kAwakeningLightPeriodTicks;
    const double full=SimCore::full_outcrop_kg(rock_a);
    if (days<=0 || remaining>=full) return remaining;
    return std::min(full,remaining+static_cast<double>(days)*full*SimCore::kRockReturnShare);
}

void mining(Case& c) {
    auto& s=c.sim;
    c.add("prepare",[&](Audit& a){
        const bool ok=s.configure_awakening_energy() &&
            s.add_opening_outcrop(rock_a,1.646,-2.033,-3.801,0.30,1.2) &&
            s.allocate_power(0,50) && s.allocate_power(2,25) && s.toggle_arm(0) &&
            s.advance_ticks(20*second) && s.attach_tool(0) && follow(s,70,60,60);
        a.yes("prepare",ok && s.outcrop_cut_blocker(0,rock_a,pickup).empty());
        outcrop_mass(a,s,1.2);
    });
    c.add("cut_start",[&](Audit& a){
        const auto e=s.stored_energy_j();
        a.yes("accepted",s.start_outcrop_cut(0,rock_a,pickup));
        a.eq("prepaid",e-s.stored_energy_j(),SimCore::kOutcropCutJ,energy_tol);
        a.yes("busy",s.outcrop_job_kind()=="cut"); outcrop_mass(a,s,1.2);
    });
    c.add("cut_duplicate",[&](Audit& a){
        const auto e=s.stored_energy_j();
        a.yes("refused",!s.start_outcrop_cut(0,rock_a,pickup));
        a.eq("no_energy_delta",s.stored_energy_j(),e,energy_tol);
        a.yes("busy",s.outcrop_job_kind()=="cut"); a.yes("busy_save_refused",s.save_json().empty());
    });
    c.add("cut_cancel",[&](Audit& a){
        const auto e=s.stored_energy_j(); auto o=s.outcrop_info(rock_a);
        a.yes("cancelled",s.cancel_outcrop_cut() && s.outcrop_job_kind().empty());
        a.eq("no_refund",s.stored_energy_j(),e,energy_tol);
        a.eq("no_extraction",s.outcrop_info(rock_a).extracted_kg,o.extracted_kg,mass_tol);
        a.yes("no_chip",s.outcrop_info(rock_a).loose_chip.empty()); outcrop_mass(a,s,1.2);
    });
    c.add("cut_retry",[&](Audit& a){
        const auto e=s.stored_energy_j();
        a.yes("accepted",s.start_outcrop_cut(0,rock_a,pickup));
        a.eq("prepaid",e-s.stored_energy_j(),SimCore::kOutcropCutJ,energy_tol);
    });
    c.add("cut_complete",[&](Audit& a){
        auto o=s.outcrop_info(rock_a); const auto kg=s.storage_used_kg();
        a.yes("completed",s.advance_ticks(SimCore::kOutcropCutTicks+fixed) && s.outcrop_job_kind().empty());
        const auto after=s.outcrop_info(rock_a);
        a.eq("extracted",after.extracted_kg-o.extracted_kg,SimCore::kOutcropChipKg,mass_tol);
        a.eq("debit",o.remaining_kg-after.remaining_kg,SimCore::kOutcropChipKg,mass_tol);
        a.eq("no_inventory_credit",s.storage_used_kg(),kg,mass_tol);
        a.yes("loose_unique",after.loose_chip==SimCore::outcrop_chip_id(rock_a,1)); outcrop_mass(a,s,1.2);
    });
    c.add("collect_first",[&](Audit& a){
        const auto kg=s.storage_used_kg(); const auto lot=SimCore::outcrop_chip_lot(rock_a,1);
        a.yes("delivered",delivered(s,SimCore::outcrop_chip_id(rock_a,1),85,60,20));
        a.eq("storage_credit",s.storage_used_kg()-kg,SimCore::kOutcropChipKg,mass_tol);
        a.eq("lot_credit",s.inventory_kg(lot),SimCore::kOutcropChipKg,mass_tol);
        const auto p=s.specimen_provenance(lot);
        a.yes("source_identity",p && material_source_key(p->source_body_id)==rock_a);
        a.yes("no_loose",s.outcrop_info(rock_a).loose_chip.empty());
    });
    c.add("cut_second",[&](Audit& a){
        const auto o=s.outcrop_info(rock_a);
        a.yes("completed",s.attach_tool(0) && follow(s,70,60,60) &&
            s.start_outcrop_cut(0,rock_a,pickup) && s.advance_ticks(SimCore::kOutcropCutTicks+fixed) && s.outcrop_job_kind().empty());
        const auto after=s.outcrop_info(rock_a);
        a.eq("extracted",after.extracted_kg-o.extracted_kg,SimCore::kOutcropChipKg,mass_tol);
        a.yes("loose_unique",after.loose_chip==SimCore::outcrop_chip_id(rock_a,2)); outcrop_mass(a,s,1.2);
    });
    c.add("collect_second",[&](Audit& a){
        const auto kg=s.storage_used_kg();
        const auto lot1=SimCore::outcrop_chip_lot(rock_a,1), lot2=SimCore::outcrop_chip_lot(rock_a,2);
        a.yes("delivered",delivered(s,SimCore::outcrop_chip_id(rock_a,2),85,60,20));
        a.eq("storage_credit",s.storage_used_kg()-kg,SimCore::kOutcropChipKg,mass_tol);
        const auto p=s.specimen_provenance(lot1), q=s.specimen_provenance(lot2);
        a.yes("same_source",p && q && p->source_body_id!=q->source_body_id &&
            material_source_key(p->source_body_id)==rock_a && material_source_key(q->source_body_id)==rock_a);
        a.yes("same_material_property",p && q &&
            campaign_fracture_threshold_v1(p->source_body_id)==campaign_fracture_threshold_v1(q->source_body_id));
        a.eq("first_lot_retained",s.inventory_kg(lot1),SimCore::kOutcropChipKg,mass_tol);
        a.eq("second_lot_credit",s.inventory_kg(lot2),SimCore::kOutcropChipKg,mass_tol);
    });
    c.add("fit_drill",[&](Audit& a){
        // Existing opening test pose. All collection and research are native.
        const auto lot=std::string("awakening-lot-02");
        bool ready=s.grow_opening_outcrop(rock_a,40) &&
            s.add_specimen("second-low",4.391227195517988,-1.25866818744088,-1.5004022108679833,0.06,lot,0.31) &&
            delivered(s,"second-low",40,20,20) && s.stage_campaign_optics(lot) &&
            s.run_research_question(lot,"inspect").accepted && s.attach_tool(0) &&
            s.seat_campaign_crusher(lot) && s.set_campaign_crusher_load(1) &&
            s.run_research_question(lot,"crush").accepted && s.set_campaign_crusher_load(2) &&
            s.run_research_question(lot,"higher_load").accepted && s.release_campaign_crusher();
        const auto kg=s.inventory_kg(lot), total=s.storage_used_kg();
        ready=ready && s.start_drill_bit(lot) && s.advance_ticks(SimCore::kDrillBitTicks+fixed) && follow(s,70,60,60);
        a.yes("fitted",ready && s.fitted_drill_bit()==lot && s.drill_blocker(0,rock_a).empty());
        a.eq("consumed_lot",s.inventory_kg(lot),0,mass_tol);
        a.eq("bit_mass",s.inventory_kg(SimCore::drill_bit_key(lot)),kg,mass_tol);
        a.eq("fit_storage_conserved",s.storage_used_kg(),total,mass_tol);
        outcrop_mass(a,s,40);
    });
    c.add("drill_start",[&](Audit& a){
        const auto e=s.stored_energy_j();
        a.yes("accepted",s.start_drill_pass(0,rock_a));
        a.eq("prepaid",e-s.stored_energy_j(),s.drill_pass_j(s.fitted_drill_bit()),energy_tol);
    });
    c.add("drill_cancel",[&](Audit& a){
        const auto e=s.stored_energy_j(), bulk=s.outcrop_info(rock_a).bulk_stock_kg;
        a.yes("cancelled",s.cancel_outcrop_cut() && s.outcrop_job_kind().empty());
        a.eq("no_refund",s.stored_energy_j(),e,energy_tol);
        a.eq("no_bulk",s.outcrop_info(rock_a).bulk_stock_kg,bulk,mass_tol); outcrop_mass(a,s,40);
    });
    c.add("drill_retry",[&](Audit& a){a.yes("accepted",s.start_drill_pass(0,rock_a));});
    auto complete=[&](Audit& a){
        const auto o=s.outcrop_info(rock_a); const auto storage=s.storage_used_kg();
        const auto tick=s.tick(); const auto bit=s.fitted_drill_bit(); const auto bit_kg=s.inventory_kg(SimCore::drill_bit_key(bit));
        a.yes("completed",s.advance_ticks(s.drill_pass_ticks(bit)+fixed) && s.outcrop_job_kind().empty());
        const auto after=s.outcrop_info(rock_a);
        a.eq("bulk_credit",after.bulk_stock_kg-o.bulk_stock_kg,SimCore::kDrillPassKg,mass_tol);
        a.eq("bulk_key",s.inventory_kg(SimCore::bulk_key(rock_a)),after.bulk_stock_kg,mass_tol);
        // The known single native pass completes after ceil(job/fixed) ticks.
        // Weather happens after work within that tick; account for renewal
        // before and after the debit without using observed mass as its source.
        const auto completion=tick+((s.drill_pass_ticks(bit)+fixed-1)/fixed)*fixed;
        const double before_cut=weather_only(o.remaining_kg,o.extracted_kg,tick,completion-fixed);
        const double expected_remaining=weather_only(before_cut-SimCore::kDrillPassKg,
            o.extracted_kg+SimCore::kDrillPassKg,completion-fixed,s.tick());
        const double weather=expected_remaining-(o.remaining_kg-SimCore::kDrillPassKg);
        a.eq("debit_net_weather",after.remaining_kg,expected_remaining,mass_tol);
        a.eq("renewal_credit",after.remaining_kg+after.extracted_kg-o.remaining_kg-o.extracted_kg,weather,mass_tol);
        a.eq("extracted",after.extracted_kg-o.extracted_kg,SimCore::kDrillPassKg,mass_tol);
        a.eq("storage_credit",s.storage_used_kg()-storage,SimCore::kDrillPassKg,mass_tol);
        a.eq("no_new_specimen",after.cuts,o.cuts);
        a.yes("bit_identity",s.fitted_drill_bit()==bit);
        a.eq("bit_mass",s.inventory_kg(SimCore::drill_bit_key(bit)),bit_kg,mass_tol);
        outcrop_mass(a,s,o.remaining_kg+o.extracted_kg+weather);
    };
    c.add("drill_complete",complete);
    c.add("weather_replenish",[&](Audit& a){
        const auto o=s.outcrop_info(rock_a); const auto t=s.tick(); const auto kg=s.storage_used_kg();
        const auto until=kAwakeningLightPeriodTicks-t%kAwakeningLightPeriodTicks+fixed;
        a.yes("advanced",s.allocate_power(0,0) && s.allocate_power(2,0) && s.advance_ticks(until));
        const auto after=s.outcrop_info(rock_a);
        const auto expected=weather_only(o.remaining_kg,o.extracted_kg,t,s.tick());
        a.yes("day_crossed",s.tick()/kAwakeningLightPeriodTicks>t/kAwakeningLightPeriodTicks);
        a.yes("actually_renewed",expected>o.remaining_kg);
        a.eq("renewed_rock",after.remaining_kg,expected,mass_tol);
        a.eq("extracted_unchanged",after.extracted_kg,o.extracted_kg,mass_tol);
        a.eq("no_inventory_grant",s.storage_used_kg(),kg,mass_tol);
        a.eq("no_new_specimen",after.cuts,o.cuts);
        a.eq("bulk_unchanged",after.bulk_stock_kg,o.bulk_stock_kg,mass_tol);
        outcrop_mass(a,s,expected+o.extracted_kg);
    });
    c.add("recharge_for_second",[&](Audit& a){
        const auto o=s.outcrop_info(rock_a); const auto bit=s.fitted_drill_bit(); const auto t=s.tick();
        const auto target=s.drill_pass_j(bit)+7000.0;
        const bool off=s.allocate_power(0,0) && s.allocate_power(2,0);
        a.yes("recovered",off && recharge(s,target) && s.allocate_power(0,50) && s.allocate_power(2,25));
        a.yes("reserve",s.stored_energy_j()>=target);
        a.eq("no_bulk_credit",s.outcrop_info(rock_a).bulk_stock_kg,o.bulk_stock_kg,mass_tol);
        a.yes("bit_identity",s.fitted_drill_bit()==bit);
        const auto expected=weather_only(o.remaining_kg,o.extracted_kg,t,s.tick());
        a.eq("renewed_rock",s.outcrop_info(rock_a).remaining_kg,expected,mass_tol);
        a.eq("extracted_unchanged",s.outcrop_info(rock_a).extracted_kg,o.extracted_kg,mass_tol);
        outcrop_mass(a,s,expected+o.extracted_kg);
    });
    c.add("drill_again",[&](Audit& a){
        const auto e=s.stored_energy_j();
        a.yes("accepted",s.start_drill_pass(0,rock_a));
        a.eq("prepaid",e-s.stored_energy_j(),s.drill_pass_j(s.fitted_drill_bit()),energy_tol);
    });
    c.add("drill_complete_again",complete);
}

void parcels(Case& c) {
    auto& s=c.sim; load_fixed(s,"team");
    // Ledger follows one material in the cache plus the actual native outbox.
    auto transit=[&](Audit& a,double before,double delta) {
        a.eq("conserved_ledger",stored(s,bulk_b)+escrow(s,bulk_b),before+delta,mass_tol);
        cache_bounds(a,s);
    };
    c.add("fill",[&,transit](Audit& a){
        const auto total=stored(s,bulk_b)+escrow(s,bulk_b), old=received(s,bulk_b);
        const auto cache=s.cache_info(cache_id); const double room=cache.capacity_kg-cache.stored_kg;
        a.yes("accepted",room>=1.0 && s.receive_parcel("chaos05-fill",bulk_b,room));
        a.eq("import_receipt",received(s,bulk_b)-old,room,mass_tol);
        a.eq("full",s.cache_info(cache_id).stored_kg,cache.capacity_kg,mass_tol); transit(a,total,room);
    });
    c.add("send_first",[&,transit](Audit& a){
        const auto before=stored(s,bulk_b)+escrow(s,bulk_b), old=stored(s,bulk_b);
        a.yes("accepted",s.send_parcel("chaos05-first","chaos-peer",bulk_b,1.0));
        a.eq("cache_debit",old-stored(s,bulk_b),1,mass_tol);
        a.eq("escrow",escrow(s,bulk_b),1,mass_tol); transit(a,before,0);
    });
    c.add("fill_again",[&,transit](Audit& a){
        const auto before=stored(s,bulk_b)+escrow(s,bulk_b), old=received(s,bulk_b);
        a.yes("accepted",s.receive_parcel("chaos05-refill",bulk_b,1.0));
        a.eq("import_receipt",received(s,bulk_b)-old,1,mass_tol); transit(a,before,1);
    });
    c.add("return_blocked",[&,transit](Audit& a){
        const auto before=stored(s,bulk_b)+escrow(s,bulk_b);
        a.yes("refused",!s.settle_parcel("chaos05-first",false));
        a.eq("escrow_retained",escrow(s,bulk_b),1,mass_tol);
        a.yes("return_waiting",s.neighbour().outbox.size()==1 && s.neighbour().outbox.front().refused);
        transit(a,before,0);
    });
    c.add("receive_duplicate",[&,transit](Audit& a){
        const auto before=stored(s,bulk_b)+escrow(s,bulk_b), old=received(s,bulk_b);
        a.yes("acknowledged",s.receive_parcel("chaos05-refill",bulk_b,1.0));
        a.eq("no_duplicate_import",received(s,bulk_b),old,mass_tol); transit(a,before,0);
    });
    c.add("send_second",[&,transit](Audit& a){
        const auto before=stored(s,bulk_b)+escrow(s,bulk_b);
        a.yes("accepted",s.send_parcel("chaos05-second","chaos-peer",bulk_b,1.0));
        a.eq("escrow",escrow(s,bulk_b),2,mass_tol); transit(a,before,0);
    });
    c.add("settle_export",[&,transit](Audit& a){
        const auto before=stored(s,bulk_b)+escrow(s,bulk_b), old=stored(s,bulk_b);
        a.yes("accepted",s.settle_parcel("chaos05-second",true));
        a.eq("no_second_debit",stored(s,bulk_b),old,mass_tol);
        a.eq("escrow",escrow(s,bulk_b),1,mass_tol); transit(a,before,-1);
    });
    c.add("return_retry",[&,transit](Audit& a){
        const auto before=stored(s,bulk_b)+escrow(s,bulk_b), old=stored(s,bulk_b);
        a.yes("recovered",s.settle_parcel("chaos05-first",false));
        a.eq("returned_once",stored(s,bulk_b)-old,1,mass_tol);
        a.eq("escrow_empty",escrow(s,bulk_b),0,mass_tol); transit(a,before,0);
    });
    c.add("return_duplicate",[&,transit](Audit& a){
        const auto before=stored(s,bulk_b)+escrow(s,bulk_b);
        a.yes("refused",!s.settle_parcel("chaos05-first",false));
        transit(a,before,0);
    });
}

void manufacture(Case& c) {
    auto& s=c.sim; load_fixed(s,"team");
    static const std::string recipe="sample-changer";
    const auto* spec=SimCore::recipe(recipe);
    if (!spec) throw std::runtime_error("recipe unavailable");
    const auto cost=spec->rock_kg, joules=spec->energy_j; const auto ticks=spec->ticks;
    c.add("prepare",[&](Audit& a){
        a.yes("ready",s.allocate_power(0,50) && s.allocate_power(2,25) && follow(s,75,40,60)
            && s.fabricate_blocker(0,fab_id,recipe,rock_b).empty());
        a.yes("source_proven",s.rock_proven_hard(rock_b));
    });
    auto start=[&,joules](Audit& a) {
        const auto e=s.stored_energy_j(), kg=stored(s,bulk_b);
        a.yes("accepted",s.start_fabricate(0,fab_id,recipe,rock_b));
        a.eq("prepaid",e-s.stored_energy_j(),joules,energy_tol);
        a.eq("no_early_debit",stored(s,bulk_b),kg,mass_tol);
    };
    c.add("start",start);
    c.add("duplicate",[&](Audit& a){
        const auto e=s.stored_energy_j(), kg=stored(s,bulk_b);
        a.yes("refused",!s.start_fabricate(0,fab_id,recipe,rock_b));
        a.eq("no_energy_delta",s.stored_energy_j(),e,energy_tol);
        a.eq("no_mass_delta",stored(s,bulk_b),kg,mass_tol);
    });
    c.add("cancel",[&](Audit& a){
        const auto e=s.stored_energy_j(), kg=stored(s,bulk_b);
        a.yes("cancelled",s.cancel_outcrop_cut() && s.outcrop_job_kind().empty());
        a.eq("no_refund",s.stored_energy_j(),e,energy_tol);
        a.eq("no_debit",stored(s,bulk_b),kg,mass_tol);
        a.yes("no_upgrade",!s.has_upgrade(recipe));
    });
    c.add("retry",start);
    c.add("complete",[&,cost,ticks](Audit& a){
        const auto kg=stored(s,bulk_b), total=s.cache_info(cache_id).stored_kg;
        a.yes("completed",s.advance_ticks(ticks+fixed) && s.outcrop_job_kind().empty() && s.has_upgrade(recipe));
        a.eq("recipe_debit",kg-stored(s,bulk_b),cost,mass_tol);
        a.eq("total_debit",total-s.cache_info(cache_id).stored_kg,cost,mass_tol);
        a.yes("source_proof_retained",s.rock_proven_hard(rock_b));
        cache_bounds(a,s);
    });
    c.add("built_duplicate",[&](Audit& a){
        const auto e=s.stored_energy_j(), kg=stored(s,bulk_b);
        a.yes("refused",!s.start_fabricate(0,fab_id,recipe,rock_b));
        a.eq("no_energy_delta",s.stored_energy_j(),e,energy_tol);
        a.eq("no_mass_delta",stored(s,bulk_b),kg,mass_tol);
    });
}

void bots(Case& c) {
    auto& s=c.sim;
    // A native-validated in-memory derivative of the checked-in worker save:
    // park back at the crash-site station. No items granted and no file saved.
    auto g=deserialize_save_game(fixture("workers"));
    g.probes[0].probe.position_m={0,0,0};
    g.probes[0].probe.attitude_degrees={0,0,0};
    g.probes[0].probe.velocity_mps={0,0,0};
    if (!s.load_json(serialize_save_game(g))) throw std::runtime_error("worker fixture parking rejected");
    static const std::string id="crash-bot-02";
    static const Vector3d dock{3.55,-1.45,-3.65}, cache{3.113,-1.813,-3.65}, stop{6.3,-1.50,-3.65};
    c.add("prepare",[&](Audit& a){
        const bool ready=s.add_opening_outcrop("crash-outcrop-c",6.3,-2.0,-3.8,0.35,40.0) &&
            s.allocate_power(0,50) && s.allocate_power(2,25) && follow(s,65,30,60);
        a.yes("ready",ready && s.bot_build_blocker(0,id,station_id,dock,cache,stop).empty());
        a.yes("probe_bit_exists",!s.fitted_drill_bit().empty() && s.inventory_kg(SimCore::drill_bit_key(s.fitted_drill_bit()))>0);
    });
    auto start=[&](Audit& a) {
        const auto e=s.stored_energy_j(), kg=s.cache_rock_kg();
        a.yes("accepted",s.start_bot_build(0,id,station_id,dock,cache,stop));
        a.eq("prepaid",e-s.stored_energy_j(),SimCore::kBotBuildJ,energy_tol);
        a.eq("no_early_debit",s.cache_rock_kg(),kg,mass_tol);
    };
    c.add("start",start);
    c.add("cancel",[&](Audit& a){
        const auto e=s.stored_energy_j(), kg=s.cache_rock_kg();
        const auto bit=s.fitted_drill_bit(); const auto bit_mass=s.inventory_kg(SimCore::drill_bit_key(bit));
        a.yes("cancelled",s.cancel_outcrop_cut() && s.outcrop_job_kind().empty() && !s.bot_info(id).exists);
        a.eq("no_refund",s.stored_energy_j(),e,energy_tol);
        a.eq("no_debit",s.cache_rock_kg(),kg,mass_tol);
        a.yes("bit_identity",s.fitted_drill_bit()==bit);
        a.eq("bit_mass",s.inventory_kg(SimCore::drill_bit_key(bit)),bit_mass,mass_tol);
    });
    c.add("retry",start);
    c.add("complete",[&](Audit& a){
        const auto kg=s.cache_rock_kg(); const auto bit=s.fitted_drill_bit();
        const auto bit_mass=s.inventory_kg(SimCore::drill_bit_key(bit));
        a.yes("completed",s.advance_ticks(SimCore::kBotBuildTicks+fixed) && s.outcrop_job_kind().empty());
        const auto made=s.bot_info(id);
        a.yes("worker_exists",made.exists && made.bot.kind=="miner");
        a.eq("recipe_debit",kg-s.cache_rock_kg(),SimCore::kBotBuildKg,mass_tol);
        a.yes("probe_bit_identity",!bit.empty() && s.fitted_drill_bit()==bit);
        a.eq("probe_bit_mass",s.inventory_kg(SimCore::drill_bit_key(bit)),bit_mass,mass_tol);
        a.yes("independent_worker_bit",made.exists && made.bot.drill_bit_lot==worker_integral_bit_id(id) && made.bot.drill_bit_lot!=bit);
        a.eq("worker_bit_mass",made.bot.drill_bit_kg,kWorkerIntegralBitKg,mass_tol);
    });
    c.add("built_duplicate",[&](Audit& a){
        const auto e=s.stored_energy_j(), kg=s.cache_rock_kg();
        a.yes("refused",!s.start_bot_build(0,id,station_id,dock,cache,stop));
        a.eq("no_energy_delta",s.stored_energy_j(),e,energy_tol);
        a.eq("no_mass_delta",s.cache_rock_kg(),kg,mass_tol);
    });
}

void power(Case& c) {
    auto& s=c.sim;
    c.add("prepare",[&](Audit& a){
        bool ok=s.configure_awakening_energy();
        s.fit_mark1_solar_arrays(); s.set_solar_star({0,0,1},1e9,0);
        a.yes("ready",ok && s.allocate_power(0,50));
    });
    c.add("balance_step",[&](Audit& a){
        const auto before=s.stored_energy_j(); const auto start=s.tick();
        double draw=0; for(double w:s.power_allocations()) draw+=w;
        a.yes("advanced",s.advance_ticks(fixed));
        const double dt=double(s.tick()-start)/second;
        a.eq("energy_balance",s.stored_energy_j(),before+(s.solar_readout().generation_w-draw)*dt,energy_tol);
    });
    c.add("dark",[&](Audit& a){
        a.yes("advanced",s.advance_ticks(fixed*9600));
        a.eq("no_solar",s.solar_readout().generation_w,0,energy_tol);
    });
    c.add("near_empty_fixture",[&](Audit& a){
        auto g=deserialize_save_game(s.save_json());
        g.probes[0].probe.stored_energy_j=1.0;
        a.yes("loaded",s.load_json(serialize_save_game(g)));
        a.eq("fixture_reserve",s.stored_energy_j(),1,energy_tol);
    });
    c.add("deplete",[&](Audit& a){
        a.yes("advanced",s.advance_ticks(second));
        a.eq("depleted",s.stored_energy_j(),0,energy_tol);
        double draw=0; for(double w:s.power_allocations()) draw+=w;
        a.eq("loads_cleared",draw,0,energy_tol);
    });
    c.add("refuse_power",[&](Audit& a){
        a.yes("refused",!s.allocate_power(2,25));
        a.eq("no_free_energy",s.stored_energy_j(),0,energy_tol);
    });
    c.add("passive_recovery",[&](Audit& a){
        a.yes("advanced",s.advance_ticks(310*second));
        a.yes("charged",s.stored_energy_j()>0 && s.stored_energy_j()<=s.energy_capacity_j());
        double draw=0; for(double w:s.power_allocations()) draw+=w;
        a.eq("loads_stay_off",draw,0,energy_tol);
    });
    c.add("restart_cpu",[&](Audit& a){
        a.yes("accepted",s.allocate_power(2,25));
        a.eq("cpu_w",s.power_allocations()[2],25,energy_tol);
    });
}

void orbit(Case& c) {
    auto& s=c.sim; load_fixed(s,"orbit");
    c.add("prepare",[&](Audit& a){
        a.yes("in_orbit",s.departure_state().in_orbit && s.free_flight().has_value());
        a.yes("undocked",!s.docked());
        a.eq("gas_mirror",s.free_flight()?s.free_flight()->gas_kg:-1,s.inventory_kg(propellant_lot),mass_tol);
    });
    c.add("relaunch_refused",[&](Audit& a){
        const auto gas=s.inventory_kg(propellant_lot), energy=s.stored_energy_j();
        a.yes("refused",!s.start_departure());
        a.eq("no_gas_delta",s.inventory_kg(propellant_lot),gas,mass_tol);
        a.eq("no_energy_delta",s.stored_energy_j(),energy,energy_tol);
        a.yes("in_orbit",s.departure_state().in_orbit);
    });
    c.add("coast",[&](Audit& a){
        const auto gas=s.inventory_kg(propellant_lot);
        s.set_flight_scheme("six-degrees"); s.set_flight_command({});
        a.yes("advanced",s.advance_ticks(fixed));
        a.eq("no_gas_delta",s.inventory_kg(propellant_lot),gas,mass_tol);
        a.eq("gas_mirror",s.free_flight()->gas_kg,s.inventory_kg(propellant_lot),mass_tol);
    });
    c.add("thrust",[&](Audit& a){
        const auto gas=s.inventory_kg(propellant_lot);
        FlightCommand command; command.push[0]=1; s.set_flight_command(command);
        a.yes("advanced",s.advance_ticks(fixed));
        a.eq("burn_mass",gas-s.inventory_kg(propellant_lot),flight_thrust_n[0]*flight_step_s/flight_exhaust_mps,mass_tol);
        a.eq("gas_mirror",s.free_flight()->gas_kg,s.inventory_kg(propellant_lot),mass_tol);
        a.yes("in_orbit",s.departure_state().in_orbit);
    });
    c.add("release",[&](Audit& a){
        const auto gas=s.inventory_kg(propellant_lot); s.set_flight_command({});
        a.yes("advanced",s.advance_ticks(fixed));
        a.eq("no_gas_delta",s.inventory_kg(propellant_lot),gas,mass_tol);
        a.eq("gas_mirror",s.free_flight()->gas_kg,s.inventory_kg(propellant_lot),mass_tol);
        a.yes("in_orbit",s.departure_state().in_orbit);
    });
}
#include "chaos_persistence_cases.hpp"
} // namespace

int main(int argc,char** argv) {
    try {
        if (argc!=5 || std::string_view(argv[1])!="--case" || std::string_view(argv[3])!="--plan")
            throw std::runtime_error("expected --case ID --plan COMMA_SEPARATED_ACTIONS");
        const std::string id=argv[2], raw=argv[4];
        if (raw.empty() || raw.size()>1024) throw std::runtime_error("invalid plan");
        Case c;
        if (id=="mining") mining(c); else if (id=="parcels") parcels(c);
        else if (id=="manufacture") manufacture(c); else if (id=="bots") bots(c);
        else if (id=="power") power(c); else if (id=="orbit") orbit(c);
        else if (id=="persistence-opening") persistence_opening(c);
        else if (id=="persistence-busy") persistence_busy(c);
        else if (id=="persistence-workers") persistence_workers(c);
        else if (id=="persistence-parcels") persistence_parcels(c);
        else if (id=="persistence-orbit") persistence_orbit(c);
        else if (id=="persistence-corrupt") persistence_corrupt(c);
        else throw std::runtime_error("unknown case");
        std::vector<std::string> plan;
        for (std::size_t at=0; at<=raw.size();) {
            auto end=raw.find(',',at); if (end==std::string::npos) end=raw.size();
            plan.push_back(raw.substr(at,end-at));
            if (plan.size()>c.steps.size() || plan.back()!=c.steps[plan.size()-1].name)
                throw std::runtime_error("plan must be a nonempty canonical action prefix");
            if (end==raw.size()) break;
            at=end+1;
        }
        auto start=event("start",id); start.set("plan",names(plan)); emit(std::move(start));
        int done=0, failed=0;
        for (const auto& name:plan) {
            auto attempt=event("attempt",id); attempt.set("action",name); attempt.set("index",std::int64_t(done));
            attempt.set("tick",c.sim.tick()); emit(std::move(attempt));
            Audit a; c.steps[done].action(a);
            const auto energy=c.sim.stored_energy_j(), energy_capacity=c.sim.energy_capacity_j();
            const auto storage=c.sim.storage_used_kg(), storage_capacity=c.sim.storage_capacity_kg();
            a.yes("energy_bounds",std::isfinite(energy) && std::isfinite(energy_capacity) && energy_capacity>=0 && energy>=0 && energy<=energy_capacity+energy_tol);
            a.yes("storage_bounds",std::isfinite(storage) && std::isfinite(storage_capacity) && storage_capacity>=0 && storage>=0 && storage<=storage_capacity+mass_tol);
            auto result=event("result",id); result.set("action",name); result.set("index",std::int64_t(done));
            result.set("tick",c.sim.tick()); result.set("checks",std::move(a.rows)); result.set("ok",a.pass);
            result.set("energy_j",std::isfinite(energy)?JsonValue(energy):JsonValue());
            result.set("energy_capacity_j",std::isfinite(energy_capacity)?JsonValue(energy_capacity):JsonValue());
            result.set("storage_kg",std::isfinite(storage)?JsonValue(storage):JsonValue());
            result.set("storage_capacity_kg",std::isfinite(storage_capacity)?JsonValue(storage_capacity):JsonValue());
            result.set("job",c.sim.outcrop_job_kind()); result.set("detail",c.sim.last_outcrop_result());
            emit(std::move(result)); ++done;
            if (!a.pass) {failed=1;break;}
        }
        auto end=event("end",id); end.set("completed",std::int64_t(done)); end.set("failed",std::int64_t(failed)); emit(std::move(end));
        return failed?1:0;
    } catch (const std::exception& e) {
        std::cerr << "CHAOS_CONSERVATION_REFUSED " << e.what() << '\n'; return 2;
    }
}
