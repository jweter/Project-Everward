#pragma once
#include "everward/simulation/docking.hpp"
#include "everward/simulation/digger_drive.hpp"
#include "everward/simulation/material_source.hpp"
#include "everward/simulation/thermal_research.hpp"
#include "everward/simulation/phase_research.hpp"
#include "everward/simulation/refinement_research.hpp"
#include "everward/simulation/tray_component.hpp"
#include "everward/simulation/lens_component.hpp"
#include "everward/simulation/local_gravity.hpp"
#include "everward/simulation/propellant_source.hpp"
#include "everward/simulation/reaction_test.hpp"
#include "everward/simulation/cold_gas_thruster.hpp"
#include "everward/simulation/bulk_degassing.hpp"
#include "everward/simulation/sun_furnace.hpp"
#include "everward/simulation/furnace_tender.hpp"
#include "everward/simulation/worker_drive.hpp"
#include "everward/simulation/worker_team.hpp"
#include "everward/simulation/worker_orders.hpp"
#include "everward/simulation/salvage.hpp"
#include "everward/simulation/hop_flight.hpp"
#include "everward/simulation/flight_core.hpp"
#include "everward/simulation/colour_filter_component.hpp"
#include "everward/simulation/electrical_component.hpp"
#include "everward/simulation/electrochemical_cell.hpp"
#include "everward/simulation/recycling.hpp"
#include "everward/simulation/lab_program.hpp"
#include "everward/simulation/neighbour.hpp"
#include <set>
#include <tuple>

// Deterministic, versioned save/load for the engine-independent simulation
// state, per docs/SAVE_FORMAT.md. This is a first-prototype slice: it
// covers exactly the state that exists today (the single canonical EV-0001
// probe's physical/energy/thermal/storage/scan state, component integrity,
// registered physical targets, an installed software policy, target
// selection, both manipulator arms' deploy/joint/tool/grasp state, the
// repeatable restoration-objective cycle, and that cycle's progression
// reward). The
// many other top-level categories docs/SAVE_FORMAT.md anticipates
// (infrastructure, civilizations, ...) do not exist in the simulation yet
// and are therefore not represented here; adding them is a later, explicit
// schema version rather than something this slice should invent ahead of
// the mechanics that would give them meaning.
//
// Save data is untrusted input once it leaves this process (a player can
// hand-edit the human-inspectable JSON), so every read path below fails
// with a clear std::runtime_error on a missing/malformed/out-of-range
// field rather than silently substituting a default -- matching
// docs/SAVE_FORMAT.md's "unknown or unsupported ... fail clearly" rule and
// this codebase's existing fail-closed conventions.
//
// Schema version 3 preserves player-built storage sheds as region-local,
// stable-identity infrastructure rather than regenerating them as terrain.
// The v2 -> v3 migration adds an empty structures array to all older regions.
// Schema version 2 (issue #270) adds generated_regions: the persisted
// observation/modification delta for procedurally-identified regions, per
// generated_region.hpp's LoadedRegion rule. Every prior addition to this
// schema (planetary_body, material_inventory_kg, target_knowledge,
// lineages, ...) stayed backward-compatible in place as an absent-tolerant
// additive v1 field specifically because its absence had one unambiguous,
// invariant-preserving reading. generated_regions has no such reading --
// "absent" and "no regions have ever been persisted" happen to coincide
// today, but the field's own validation (region_id must match its
// coordinate, every referenced body_id must exist in that region's
// deterministic baseline) is exactly the kind of new invariant this
// project's migration framework exists to gate through an explicit version
// bump rather than silently folding into the v1 parser.

#include "everward/simulation/generated_region.hpp"
#include "everward/simulation/great_visit.hpp"
#include "everward/simulation/impact_damage.hpp"
#include "everward/simulation/json_value.hpp"
#include "everward/simulation/change_of_body.hpp"
#include "everward/simulation/far_family_save.hpp"
#include "everward/simulation/manipulator.hpp"
#include "everward/simulation/material_intake_layout.hpp"
#include "everward/simulation/material_processing.hpp"
#include "everward/simulation/objective_cycle.hpp"
#include "everward/simulation/probe_lineage.hpp"
#include "everward/simulation/progression_reward.hpp"
#include "everward/simulation/rock_light.hpp"
#include "everward/simulation/software_policy.hpp"

#include <cmath>
#include <cstdint>
#include <limits>
#include <map>
#include <optional>
#include <stdexcept>
#include <string>
#include <unordered_map>
#include <unordered_set>
#include <utility>
#include <vector>

namespace everward::simulation {

inline constexpr int kSaveFormatVersion = 3;

// Issue #378 G08 (Godot path G3): a mineable deposit placed in the world, beyond the single bootstrap deposit. Its
// body (position, radius, material) is already persisted in static_bodies; this record carries the resource state
// that lives outside the runtime: what is left, what was taken, how fast it yields, and whether a genuine
// ScanCompleted event surveyed it.
struct WorldDepositSaveData {
    std::string body_id;
    std::string material_id;
    std::string display_name;
    double remaining_kg{0.0};
    double extracted_kg{0.0};
    double extraction_kg_per_cycle{5.0};
    bool surveyed{false};
};

// Mine slice 3: a structure the probe built at the crash site (first kind:
// "cache", a rubble-walled storage bin). Its collision sphere lives in
// static_bodies under the same id. Additive field, written only when
// non-empty, so older saves keep serializing byte-identically.
struct OpeningStructureSaveData {
    std::string body_id;
    std::string kind;
    std::int64_t built_tick{0};
    double capacity_kg{0.0};
    std::map<std::string, double> stored_material_kg{};
};
inline constexpr double kOpeningCacheCapacityKg = 30.0;
// Mine slice 8: kind "fabricator" (capacity 0, nothing stored), built after a
// station. Fabricated upgrades are listed in ProbeSaveData::opening_upgrades.
inline constexpr double kOpeningCacheWallKg = 15.0;       // "cache-wall" adds this capacity
inline constexpr double kOpeningInsulatorOhm = 1.0e4;     // "insulated-lead" proof (mine slice 11)
// Mine slice 4: kind "station", a research station built from cache rock. It
// stores nothing (capacity 0) and prepares test portions "<outcrop>:portion-NN".
inline constexpr double kOpeningPortionKg = 0.10;
// A large sample from the research station: enough rock for one made part.
inline constexpr double kOpeningLargePortionKg = 0.30;
inline bool opening_portion_mass(double kg) { return kg==kOpeningPortionKg || kg==kOpeningLargePortionKg; }

// Mine slice 5: the first worker bot, a small tracked miner built at the
// research station. It drives a fixed route (dock -> outcrop -> cache),
// drills with its own drill bit, carries bulk rock to the cache and charges
// from the probe battery at its dock. Its collision sphere lives in
// static_bodies under the same id ("bot:<id>"). Additive field, written only
// when a bot exists. Provisional constants.
// Integrated cutting head: 100 g of the miner's existing 4 kg build cost.
inline constexpr double kWorkerIntegralBitKg = 0.10;
inline std::string worker_integral_bit_id(const std::string& body_id) { return "bot-bit:" + body_id; }
struct WorkerBotSaveData {
    std::string body_id;
    std::string kind;              // "miner"
    std::int64_t built_tick{0};
    std::string drill_bit_lot;     // unique integral bit ID, or a legacy transferred specimen lot
    double drill_bit_kg{0.0};
    std::string outcrop_id;
    std::string cache_id;
    Vector3d dock_m{};
    Vector3d cache_point_m{};
    Vector3d outcrop_point_m{};
    std::string state;             // docked | to_outcrop | drilling | to_cache | unloading | to_dock
    bool working{false};
    double battery_j{0.0};
    double cargo_kg{0.0};          // bulk:<outcrop_id> rock it carries
    std::int64_t job_ticks_left{0};
    std::string status;
    // Mine slice 6: a "surveyor" drives to one survey site instead of
    // mining. outcrop_id names the site's outcrop, which exists only once the
    // surveyor has found it. Written only for surveyors.
    Vector3d site_m{};
    double site_radius_m{0.0};
    WorkerOrders orders{};         // Worker Orders Mk I: written only when the player has given some
    // Worker Drive Mk I: crumbs back to where the player took over, the corners of
    // a route the player showed it, and how far along that route it stands.
    WorkerTrail trail{};
    std::vector<Vector3d> via_m{};
    double route_s_m{0.0};
    std::string next_rock{};       // Far Mining Mk I: where it goes once it is home and empty
    std::string giving_way_to{};   // the worker it backs up for, until that one is past
};
inline constexpr double kWorkerBotBatteryJ = 12000.0;
inline constexpr double kSurveySiteKg = 40.0;       // rock in a newly found outcrop
inline constexpr double kSurveyCoreKg = 0.50;       // core the surveyor brings back
inline constexpr double kWorkerBotCargoKg = 1.0;
inline constexpr double kWorkerBotWideTrayKg = 1.5;          // "wide-tray" upgrade (mine slice 13)
inline constexpr const char* track_rollers_upgrade = "track-rollers";  // Far Mining Mk I
inline constexpr double kWorkerBotRadiusM = 0.12;
inline constexpr int kWorkerBotMaxMiners = 2;             // mine slice 12: a second miner
[[nodiscard]] inline bool worker_bot_state_valid(const std::string& s) {
    return s == "docked" || s == "to_outcrop" || s == "drilling" || s == "to_cache" || s == "unloading" || s == "to_dock" ||
           s == "surveying" || s == "retracing";
}

// An intake receipt, earned by physical transport. Coordinates are native
// world-frame metres at grasp, not the later intake position.
struct SpecimenProvenance {
    std::string lot_id;
    std::string source_body_id;
    Vector3d collection_position_m{};
    std::int64_t grasp_tick{};
    std::int64_t delivery_tick{};
    int arm{};
    double collected_mass_kg{};
    // New physical specimens have a native geometry proxy. Old receipts
    // without this field are not silently assigned an optical measurement.
    std::optional<double> source_radius_m;
    std::optional<std::int64_t> optical_inspection_tick;
    std::optional<double> optical_inspected_mass_kg;
    // Versioned fictional mechanical response, not an identified material.
    int mechanical_model_version{};
    struct CrushTrial { std::int64_t tick{}; double force_n{}; bool fractured{}; };
    std::vector<CrushTrial> crush_trials;
    std::optional<std::int64_t> electrical_tick;
    std::optional<double> electrical_resistance_ohm;
    std::optional<std::int64_t> thermal_tick;
    std::optional<int> thermal_rise_millikelvin;
    std::optional<PhaseEvidence> phase_evidence;
    std::optional<PhaseEvidence> cast_evidence;
    std::optional<RefinementEvidence> refinement_evidence;
    std::vector<TrayStage> tray_stages;
    std::vector<TrayStage> link_stages;
    // Diagnostic two-polarity contact pulse, NOT electrolyte, electrode or
    // rechargeable-cell qualification. The model and the evidence are versioned.
    struct BiasPulseEvidence {
        std::int64_t tick{};
        double positive_current_microamp{};
        double negative_current_microamp{};
        double relaxation_millivolt{};
    };
    std::optional<BiasPulseEvidence> bias_pulse;
    std::optional<TrayStage> metrology_install, metrology_measure;
    std::optional<std::int64_t> fragment_screen_install_tick;
    std::optional<std::int64_t> xrf_install_tick, xrf_calibration_tick, xrf_scan_tick;
    // Flight Recovery Mk I slice 1: timed drop of this intact specimen (drop_test_v1).
    std::optional<std::int64_t> drop_test_tick;
    // Flight Recovery Mk I slice 2: headspace outgassing test (outgas_test_v1).
    std::optional<std::int64_t> outgas_test_tick;
    // Slice 3: the whole specimen heated in the sealed fixture; measurement = gas kg (gas_capture_v1).
    std::optional<TrayStage> gas_capture;
    // Vibration Sensor Mk I (docs/VIBRATION_SENSOR_MK1.md): conductor consumed
    // into the transducer, and the non-destructive tap test on this specimen.
    std::optional<std::int64_t> vibration_install_tick, tap_test_tick;
    // Reaction Cell Mk I: a hot spot in vacuum, then in rock gas (reaction_test_v1).
    std::optional<std::int64_t> reaction_test_tick;
    bool xrf_scan_fragments{};
    int xrf_scan_model_version{1};
    struct FragmentScreenEvidence { std::int64_t tick{}; double feed_kg{}, fine_kg{}; };
    std::optional<FragmentScreenEvidence> fragment_screen;
    struct FractionElectricalEvidence { std::int64_t tick{}; double resistance_ohm{}; };
    std::array<std::optional<FractionElectricalEvidence>,2> fraction_electrical{};
    struct FractionThermalEvidence { std::int64_t tick{}; double rise_k{}; };
    std::array<std::optional<FractionThermalEvidence>,2> fraction_thermal{};
    std::array<std::optional<std::int64_t>,2> fraction_compact_tick{};
    std::array<std::optional<FractionElectricalEvidence>,2> coupon_electrical{};
    std::vector<TrayStage> solar_stages;
    std::optional<TrayStage> drive_test, drive_install;
    // Flight Recovery Mk I slice 4C: nozzle and valve machined from this lot's
    // QC-passed part (measurement = part kg), its fixture fire test
    // (measurement = thrust N) and installation (measurement 0).
    std::optional<TrayStage> thruster_form, thrust_test, thruster_install;
    // Optical Lens Mk I stages on this lot's cast blank (lens_v1). Absent on older saves.
    std::vector<TrayStage> lens_stages;
    // Colour Filter Wheel Mk I stages on the same cast blank (filter_v1). Absent on older saves.
    std::vector<TrayStage> filter_stages;
    // Three coated discs cut from the same blank (coat_v1). Absent on older saves.
    std::optional<TrayStage> filter_coat;
};
// Fictional coupon response at 1000 W/m², matched 10 ohm test load.
// Zero response is a real negative result. No chemical identity inferred.
inline constexpr std::array<double,4> collector_work_j{100,400,100,100};
inline constexpr std::array<const char*,4> collector_questions{"qualify_pv","form_collector","inspect_collector","install_collector"};
inline constexpr std::array<const char*,4> collector_operations{"photovoltaic screening","collector forming","collector load QC","collector installation"};
inline double collector_voltage_v(const std::string& source_id) {
    const std::string source=material_source_key(source_id);
    const auto h=link_hash("pv-v1:"+source);
    return h%5==0?0.0:2.0+double(h%41)/10.0;
}
inline double collector_qc_v(const std::string& source_id) {
    const std::string source=material_source_key(source_id);
    return link_hash("pv-load-v1:"+source)%5==0?0.0:collector_voltage_v(source)*0.9;
}
// The load test measures one coupon across 10 ohm. The collector is a panel of
// such coupons from the same lot, which brings the best rock to the rated 8 W.
inline constexpr double collector_coupons=2.75;
inline double collector_peak_w(double voltage) {return collector_coupons*voltage*voltage/10.0;}
inline std::string campaign_solar_lot(const std::string& lot) {return "campaign-solar:"+lot;}
inline bool solar_reserved(const std::string& lot) {return lot.starts_with("campaign-solar:");}
inline constexpr double drive_test_j=100.0,drive_install_j=400.0,ground_trial_j=400.0;
inline double drive_force_proxy_n(const std::string& source_id) {
    const std::string source=material_source_key(source_id);return 100.0+link_hash("drive-v1:"+source)%101;}
inline constexpr double metrology_install_j=200.0, metrology_measure_j=50.0;
// Sphere proxy volume rounded to 1 cm^3. Not an assay of porosity or composition.
inline double metrology_volume_cm3(double radius_m) {
    return std::round((4.0/3.0)*3.14159265358979323846*radius_m*radius_m*radius_m*1e6);
}
inline bool metrology_radius_supported(double radius_m) {
    return std::isfinite(radius_m) && radius_m>=0.01 && radius_m<=0.15;
}
inline constexpr double campaign_crusher_force_n(int step) { return step == 1 ? 250.0 : step == 2 ? 750.0 : step == 3 ? 1500.0 : 0.0; }
inline std::string campaign_cast_lot(const std::string& lot) { return "campaign-cast:" + lot; }
inline std::string campaign_fragment_lot(const std::string& lot) { return "campaign-fragments:" + lot; }
// Fictional two-bin screen model, not a spatial particle solver or composition assay.
inline constexpr double fragment_screen_install_j=200.0, fragment_screen_test_j=50.0;
inline constexpr double xrf_install_j=500.0, xrf_calibration_j=100.0;
// Synthetic reference check, not a certified concentration calibration.
inline constexpr std::array<double,2> xrf_reference_kev{6.40,8.05};
inline constexpr double xrf_scan_j=150.0;
inline constexpr std::array<double,3> xrf_line_kev{6.40,8.05,8.64};
inline constexpr std::array<const char*,3> xrf_line_element{"Fe","Cu","Zn"};
// Fictional deterministic three-channel response, not a calibrated composition model.
inline std::array<int,3> xrf_counts_v1(const std::string& source_id) {
    const std::string source=material_source_key(source_id);
    std::array<int,3> counts{};
    for (std::size_t i=0;i<counts.size();++i) {
        const auto h=link_hash(std::string("xrf-channel-v1:")+xrf_line_element[i]+":"+source);
        counts[i]=h%3==0?int(h%16):100+int(h%901);
    }
    return counts;
}
// V2 keeps the old three diagnostic counts unchanged and adds independent channels.
inline constexpr std::array<double,6> xrf_line_kev_v2{4.51,5.90,6.40,7.48,8.05,8.64};
inline constexpr std::array<const char*,6> xrf_line_element_v2{"Ti","Mn","Fe","Ni","Cu","Zn"};
inline std::array<int,6> xrf_counts_v2(const std::string& source_id) {
    const std::string source=material_source_key(source_id);
    const auto legacy=xrf_counts_v1(source);
    std::array<int,6> counts{0,0,legacy[0],0,legacy[1],legacy[2]};
    for (std::size_t i:{std::size_t{0},std::size_t{1},std::size_t{3}}) {
        const auto h=link_hash(std::string("xrf-channel-v2:")+xrf_line_element_v2[i]+":"+source);
        counts[i]=h%3==0?int(h%16):100+int(h%901);
    }
    return counts;
}
inline std::string fragment_fine_lot(const std::string& lot) { return "campaign-sieve-fine:"+lot; }
inline std::string fragment_coarse_lot(const std::string& lot) { return "campaign-sieve-coarse:"+lot; }
inline std::string fraction_coupon_lot(const std::string& lot,bool coarse) { return std::string(coarse?"campaign-coupon-coarse:":"campaign-coupon-fine:")+lot; }
inline constexpr double fraction_compact_energy_j=100.0;
inline bool fragment_screen_reserved(const std::string& lot) {
    return lot.starts_with("campaign-sieve-fine:") || lot.starts_with("campaign-sieve-coarse:") || lot.starts_with("campaign-coupon-fine:") || lot.starts_with("campaign-coupon-coarse:");
}
inline double fragment_fine_kg_v1(const std::string& source_id,double mass) {
    const std::string source=material_source_key(source_id);
    return mass*static_cast<double>(25+link_hash("sieve-v1:"+source)%51)/100.0;
}
// Fictional standardized packed-bed contact screening, independent by fraction.
inline constexpr double fraction_electrical_energy_j=25.0;
inline double fraction_resistance_v1(const std::string& source_id,bool coarse) {
    const std::string source=material_source_key(source_id);
    const auto h=link_hash(std::string("packed-bed-v1:")+(coarse?"coarse:":"fine:")+source);
    return h%2==0 ? 20.0+double(h%181) : 1000.0+double(h%99001);
}
// Versioned fictional lumped thermal response: 10 J deposited, 40 J fixture overhead.
// Restrict feed mass to at least 10 g (maximum modeled rise 2.5 K).
inline constexpr double fraction_thermal_energy_j=50.0, fraction_heat_pulse_j=10.0, fraction_thermal_min_kg=0.01;
inline double fraction_thermal_rise_v1(const std::string& source_id,bool coarse,double mass) {
    const std::string source=material_source_key(source_id);
    const auto h=link_hash(std::string("fraction-heat-v1:")+(coarse?"coarse:":"fine:")+source);
    const double effective_response=400.0+double(h%601);
    return fraction_heat_pulse_j/(mass*effective_response);
}
// Separate versioned compacted-coupon contact response, not inherited powder data.
inline constexpr double coupon_electrical_energy_j=25.0;
inline double coupon_resistance_v1(const std::string& source_id,bool coarse) {
    const std::string source=material_source_key(source_id);
    const auto h=link_hash(std::string("coupon-contact-v1:")+(coarse?"coarse:":"fine:")+source);
    return h%2==0 ? 20.0+double(h%181) : 1000.0+double(h%99001);
}
// Provisional fictional two-terminal response, not bulk material conductivity.
inline double campaign_resistance_v1(const std::string& source_id) {
    const std::string source=material_source_key(source_id);
    std::uint32_t h = 2166136261u;
    for (unsigned char c : std::string("electrical-v1:") + source) { h ^= c; h *= 16777619u; }
    return h % 2u == 0 ? 10.0 + static_cast<double>(h % 91u) : 100000.0 + static_cast<double>(h % 900001u);
}
inline constexpr double campaign_bias_pulse_energy_j = 20.0;
// Independent, fixed-seed fictional interface-response model. Current values
// include contact and polarization effects: never infer ionic conductivity,
// cell voltage, electrode chemistry or storage capacity from this screening.
inline SpecimenProvenance::BiasPulseEvidence campaign_bias_pulse_v1(
    const std::string& source_id, std::int64_t tick) {
    const std::string source=material_source_key(source_id);
    std::uint32_t h = 2166136261u;
    for (unsigned char c : std::string("bias-pulse-v1:") + source) { h ^= c; h *= 16777619u; }
    return {tick,
        50.0 + static_cast<double>(h % 451u),
        -(40.0 + static_cast<double>((h >> 9) % 401u)),
        static_cast<double>((h >> 18) % 301u) / 10.0};
}
// How four specimens work together as a cell, from what the resistance and bias
// tests measured on each: every reading here can be worked out beforehand.
// - Voltage: the two electrodes keep different voltages after a bias pulse, and
//   the cell gives the difference. The positive one keeps more.
// - Resistance: both electrodes carry the current; the electrolyte adds more the
//   less current it let through in its weaker direction.
// - Leak: an electrolyte or separator that passes electrons drains the charge.
inline constexpr double cell_conductor_max_ohm = 1000.0;
inline CellResponseV1 cell_response_v2(const std::array<std::string,4>& sources) {
    std::array<double,4> ohm{}, keeps_mv{}, weaker_ua{};
    for (std::size_t i=0;i<4;++i) {
        const auto pulse=campaign_bias_pulse_v1(sources[i],0);
        ohm[i]=campaign_resistance_v1(sources[i]);
        keeps_mv[i]=pulse.relaxation_millivolt;
        weaker_ua[i]=std::min(pulse.positive_current_microamp,-pulse.negative_current_microamp);
    }
    const auto carries=[&](std::size_t i){ return ohm[i]<cell_conductor_max_ohm; };
    const auto electrode=[&](std::size_t i){ return carries(i)?ohm[i]/8.0:25.0; };
    const double volts=std::max(0.0,std::round(10.0*(keeps_mv[0]-keeps_mv[1]))/100.0);
    const double inner=electrode(0)+electrode(1)+4000.0/weaker_ua[2];
    const double retained=170.0-(carries(2)?50.0:0.0)-(carries(3)?70.0:0.0);
    return {volts,inner,retained,retained-20.0-0.2*std::min(inner,100.0),295.0+0.35*inner};
}
inline CellResponseV1 cell_response(int model,const std::array<std::string,4>& sources) {
    return model==1?cell_response_v1(sources):cell_response_v2(sources);
}
inline double campaign_fracture_threshold_v1(const std::string& source_id) {
    const std::string source=material_source_key(source_id);
    // Stable across platforms and reloads; unsigned arithmetic is intentional.
    std::uint32_t h = 2166136261u;
    for (unsigned char c : source) { h ^= c; h *= 16777619u; }
    return 350.0 + static_cast<double>(h % 651u);
}
// What a test of this rock would really find.
inline bool rock_proof_true(const std::string& rock, const std::string& proof) {
    if (rock.empty() || rock.size() > 64 || rock.find(':') != std::string::npos) return false;
    if (proof == "hard") return campaign_fracture_threshold_v1(rock) > campaign_crusher_force_n(2);
    if (proof == "insulator") return campaign_resistance_v1(rock) >= kOpeningInsulatorOhm;
    if (proof == "clear") return lens_transmission_v1(rock) >= scan_crystal_min_transmission;
    return false;
}
inline bool rock_proofs_true(const RockProofs& proofs) {
    return proofs.size() <= neighbour_most_rocks && std::all_of(proofs.begin(), proofs.end(), [](const auto& e) {
        return !e.second.empty() && std::all_of(e.second.begin(), e.second.end(), [&](const auto& p) { return rock_proof_true(e.first, p); });
    });
}
inline constexpr double vibration_install_j=300.0, tap_test_j=30.0;
inline std::uint32_t tap_hash_v1(const std::string& salt,const std::string& source_id) {
    std::uint32_t h = 2166136261u;
    for (unsigned char c : salt+material_source_key(source_id)) { h ^= c; h *= 16777619u; }
    return h;
}
// Dominant ring frequency: size, shape and stiffness together; not an identity.
inline double tap_frequency_hz_v1(const std::string& source_id) {
    return 1500.0 + static_cast<double>(tap_hash_v1("tap-frequency-v1:",source_id) % 4501u);
}
// Quality factor rises with hidden toughness (350-1000 N -> 5-50), +-2 scatter.
inline int tap_quality_v1(const std::string& source_id) {
    const double t=std::clamp((campaign_fracture_threshold_v1(source_id)-350.0)/650.0,0.0,1.0);
    const int jitter=static_cast<int>(tap_hash_v1("tap-quality-v1:",source_id)%5u)-2;
    return std::clamp(static_cast<int>(std::lround(5.0+45.0*t))+jitter,3,52);
}

// A single probe's persisted state. Grouped separately from the top-level
// SaveGameV1 envelope so it can be captured from / restored onto a
// DamageAwareProbeRuntime without going through JSON when that is useful
// (e.g. a future in-memory "load checkpoint" path).
struct ProbeSaveData {
    ProbeStateSnapshot probe{};
    ComponentIntegritySnapshot integrity{};
    std::vector<StaticSphereBody> static_bodies{};
    // Slice 9 foundation: the registered planetary body, if any, that the
    // probe's gravity/surface-contact integration reacts to (see core.hpp's
    // set_planetary_body). Additive v1 field: absent on every save captured
    // before this existed, read back as nullopt rather than requiring a
    // schema migration -- matching material_inventory_kg's precedent below.
    std::optional<SphericalPlanetaryBody> planetary_body{};
    std::optional<SoftwarePolicy> policy{};
    std::string selected_target_id{};
    // A scan-completion receipt is a durable player discovery, not a new
    // source of scientific truth. This advisory pointer may refer to a body
    // collected/removed after scanning; validate against target_knowledge
    // (which survives body removal), NOT the live static-body registry.
    // Optional on earlier saves; empty means no retained completion receipt.
    std::string last_completed_scan_target_id{};
    // The bootstrap mining survey is earned by an actual ScanCompleted
    // event for the bootstrap deposit. Do not infer it from partial scan
    // confidence or the last selected body after loading.
    bool bootstrap_resource_surveyed = false;
    // Issue #378 G08: the bootstrap deposit's remaining mass and the total already extracted
    // live outside DamageAwareProbeRuntime (the Unreal adapter's mining bridge). Without them a
    // save/load pair desyncs the deposit from the restored inventory: loading an older save
    // kept the later, smaller deposit, and a fresh session started the deposit full again while
    // the inventory came back, which duplicates material. Additive v2 fields: absent (or null)
    // on every save captured before this existed and read back as nullopt, meaning "not
    // recorded" -- the caller keeps its own value rather than inventing one.
    std::optional<double> bootstrap_deposit_remaining_kg{};
    std::optional<double> bootstrap_extracted_kg{};
    // Issue #378 G08: world deposits (see WorldDepositSaveData). Additive v2 field: absent on every save captured
    // before this existed and read back as empty. Each record must name a body in static_bodies; loading fails closed
    // on a missing body, a duplicate id or an invalid amount instead of resuming with an inconsistent world.
    std::vector<WorldDepositSaveData> world_deposits{};
    std::vector<OpeningStructureSaveData> opening_structures{};
    std::vector<WorkerBotSaveData> worker_bots{};
    // Worker Teams Mk I. Additive, written only once there is something to keep.
    WorkerTeam mining_team{};
    // Mine slice 8: fabricated upgrades ("cache-wall", "hard-faced-bit:<lot>").
    // Additive field, written only when non-empty.
    std::vector<std::string> opening_upgrades{};
    // Recycler Mk I: its orders, the lot in its jaws and every lot it has taken. Additive, written only when used.
    Recycler recycler{};
    // Laboratory Mk I: the program of its sample changer. Additive, written only when used.
    LabProgram lab_program{};
    // Teach and Send Mk I: what the other player taught, gave and is still owed. Additive, written only when used.
    Neighbour neighbour{};
    // Best light reading of each rock (rock_light.hpp). Additive, written only when non-empty.
    std::vector<RockLightReading> rock_readings{};
    // Flight Recovery Mk I slice 5A: drilled rock baked for propellant, one
    // record per finished batch. Additive field, written only when non-empty.
    std::vector<BulkDegasBatch> bulk_degas_batches{};
    // Loads baked in the sun furnace, in order. Additive, written only when non-empty.
    std::vector<SunFurnaceLoad> furnace_loads{};
    std::optional<FurnaceTender> furnace_tender{};
    std::optional<Flyer> flyer{};
    std::optional<OrbitStay> orbit{};   // Docking Mk I: the probe is up there, not on the ground
    // Scrap cut from the wreck's fallen sections, and what became of it. Additive, written only when used.
    Salvage salvage{};
    std::vector<HopFlight> hop_flights{};   // Flight Recovery Mk I slice 5B
    std::vector<StripRecord> flight_core_strips{};   // slice 5C
    // Absent on older saves: no recorded acquisition receipts, not invented history.
    std::vector<SpecimenProvenance> specimen_provenance{};
    // Additive Genesis III/7 records. Absent on legacy campaign saves.
    std::vector<ExperimentalCell> experimental_cells{};
    // ManipulatorRig is not composed inside DamageAwareProbeRuntime (see
    // manipulator.hpp's header comment), so it is captured/restored here as
    // plain arm state rather than as a whole ManipulatorRig -- the rig's
    // SelfCollisionGuard is presentation-adjacent wiring the caller supplies
    // when reconstructing the rig, not persisted state.
    ManipulatorArmState port_manipulator_arm{};
    ManipulatorArmState starboard_manipulator_arm{};
    // Phase 2 first-loop step 9 (objective_cycle.hpp): the repeatable
    // objective that follows starter restoration. Additive v1 field: absent
    // entirely on a save captured before this existed, read back as a fresh
    // Idle cycle (0 completed) -- the one unambiguous reading of "never
    // triggered" -- rather than requiring a schema migration, matching
    // material_inventory_kg's precedent above.
    RestorationObjectiveCycle restoration_objective_cycle{};
    // Phase 2 first-loop progression slice (progression_reward.hpp): how
    // many of restoration_objective_cycle's completions have already been
    // paid into probe.material_inventory_kg. Additive v1 field: absent
    // entirely on a save captured before this existed, read back as a
    // fresh ProgressionRewardState (0 rewarded) -- the one unambiguous
    // reading of "no reward has ever been paid out" -- rather than
    // requiring a schema migration, matching restoration_objective_cycle's
    // precedent above.
    ProgressionRewardState restoration_reward{};
    // Issue #356 (Slice 13): the one in-flight material-processing/
    // fabrication job, if any. Additive v1 field: absent entirely on a save
    // captured before this system existed, read back as a fresh Idle job
    // (no job was ever running) -- the one unambiguous reading of "never
    // started" -- rather than requiring a schema migration, matching
    // restoration_objective_cycle's precedent above. Recipes themselves are
    // not persisted (they are code-defined constants re-registered at
    // startup, exactly like fix_it.hpp's canonical_generation1_policy()),
    // only the job's progress against whichever recipe_id it names.
    MaterialProcessingJobStatus material_processing_job{};
};

// A completion receipt is a presentation bookmark, never authority to
// synthesize data. Validate against persisted scientific knowledge, not
// the physical-body registry: collected samples intentionally keep their
// observations after the object has been removed from the scene.
[[nodiscard]] inline std::string validated_completed_scan_receipt_target_id(
        const ProbeSaveData& data) {
    if (data.last_completed_scan_target_id.empty()) {
        return {};
    }
    const auto entry = data.probe.target_knowledge.find(data.last_completed_scan_target_id);
    if (entry == data.probe.target_knowledge.end() ||
        entry->second.level == KnowledgeLevel::Unknown) {
        return {};
    }
    return data.last_completed_scan_target_id;
}

struct SaveGameV1 {
    int save_version{kSaveFormatVersion};
    std::int64_t simulation_tick{0};
    // Stable deterministic identity for the generated campaign. Version 1
    // persists the seed and generator version before broader generated-region
    // persistence exists, so future world reconstruction has an authoritative
    // identity rather than depending on presentation/runtime defaults.
    std::int64_t universe_seed{0};
    int generation_algorithm_version{1};
    std::vector<ProbeSaveData> probes{};
    // Additive v1 field: docs/SAVE_FORMAT.md's "parent/successor lineage
    // records" category. probe_lineage.hpp's validator already existed
    // data-only (no manufacturing/evolution rules) before this field did;
    // persisting it here only records lineage facts an authoritative
    // successor mechanic has already created, matching this field's own
    // fail-closed validation against the save's persisted probe_ids in
    // save_game_from_json below. Absent entirely on every save captured
    // before this field existed, read back as empty rather than requiring a
    // schema migration -- matching material_inventory_kg's precedent above.
    std::vector<ProbeLineageRecord> lineages{};
    // Schema version 2 field (see this file's header comment): the
    // persisted observation/modification delta for every procedurally-
    // identified region a player has actually visited/observed/modified.
    // Unlike the fields above, a save captured before this field existed is
    // not read as "empty" implicitly -- it is migrated explicitly by
    // migrate_v1_generated_regions_to_v2 below, so this field is always
    // present (possibly empty) by the time save_game_from_json returns.
    // Schema v3 additionally requires each region's structures array,
    // explicitly migrated from empty v2 infrastructure for old saves.
    std::vector<GeneratedRegionRecord> generated_regions{};
};

namespace detail {

[[nodiscard]] inline JsonValue vector3d_to_json(const Vector3d& value) {
    JsonValue object = JsonValue::make_object();
    object.set("x", JsonValue(value.x));
    object.set("y", JsonValue(value.y));
    object.set("z", JsonValue(value.z));
    return object;
}

[[nodiscard]] inline Vector3d vector3d_from_json(const JsonValue& value) {
    Vector3d out;
    out.x = value.require("x").as_double();
    out.y = value.require("y").as_double();
    out.z = value.require("z").as_double();
    return out;
}

inline JsonValue worker_orders_to_json(const WorkerOrders& o) {
    JsonValue e = JsonValue::make_object();
    e.set("keep_kg", JsonValue(o.keep_kg));
    e.set("stop_when_met", JsonValue(o.stop_when_met));
    e.set("probe_reserve_j", JsonValue(o.probe_reserve_j));
    if (o.resting) e.set("resting", JsonValue(true));
    return e;
}
inline JsonValue worker_way_to_json(const std::vector<Vector3d>& way) {
    JsonValue out = JsonValue::make_array();
    for (const auto& p : way) out.push_back(vector3d_to_json(p));
    return out;
}
inline std::vector<Vector3d> worker_way_from_json(const JsonValue& e) {
    std::vector<Vector3d> way;
    for (const auto& p : e.as_array()) {
        way.push_back(vector3d_from_json(p));
        if (!std::isfinite(way.back().x) || !std::isfinite(way.back().y) || !std::isfinite(way.back().z)) throw std::runtime_error("invalid worker way");
    }
    if (way.empty() || way.size() > worker_trail_max) throw std::runtime_error("invalid worker way");
    return way;
}
inline WorkerOrders worker_orders_from_json(const JsonValue& e) {
    WorkerOrders o{e.require("keep_kg").as_double(), e.require("stop_when_met").as_bool(), e.require("probe_reserve_j").as_double()};
    if (const JsonValue* r = e.find("resting")) o.resting = r->as_bool();
    if (!worker_orders_valid(o)) throw std::runtime_error("invalid worker orders");
    return o;
}

// JsonValue numbers are doubles, which cannot represent every std::int64_t
// exactly above 2^53 (ticks are a microsecond-resolution counter, so a
// long-running campaign is not a purely theoretical way to reach that
// range). Tick fields are therefore encoded as decimal strings instead of
// JSON numbers so serialize -> parse round-trips them exactly regardless of
// magnitude.
[[nodiscard]] inline JsonValue int64_to_json(std::int64_t value) {
    return JsonValue(std::to_string(value));
}

[[nodiscard]] inline std::int64_t int64_from_json(const JsonValue& value) {
    const std::string& text = value.as_string();
    std::size_t consumed = 0;
    long long parsed = 0;
    try {
        parsed = std::stoll(text, &consumed);
    } catch (const std::exception&) {
        throw std::runtime_error("save data integer field is not a valid integer: " + text);
    }
    if (consumed != text.size()) {
        throw std::runtime_error("save data integer field is not a valid integer: " + text);
    }
    return static_cast<std::int64_t>(parsed);
}

[[nodiscard]] inline JsonValue attitude_to_json(const EulerAttitudeDegrees& value) {
    JsonValue object = JsonValue::make_object();
    object.set("yaw", JsonValue(value.yaw));
    object.set("pitch", JsonValue(value.pitch));
    object.set("roll", JsonValue(value.roll));
    return object;
}

[[nodiscard]] inline EulerAttitudeDegrees attitude_from_json(const JsonValue& value) {
    EulerAttitudeDegrees out;
    out.yaw = value.require("yaw").as_double();
    out.pitch = value.require("pitch").as_double();
    out.roll = value.require("roll").as_double();
    return out;
}

[[nodiscard]] inline std::string power_subsystem_to_string(PowerSubsystem subsystem) {
    switch (subsystem) {
        case PowerSubsystem::Sensors: return "sensors";
        case PowerSubsystem::Propulsion: return "propulsion";
        case PowerSubsystem::Computation: return "computation";
        case PowerSubsystem::Thermal: return "thermal";
    }
    throw std::invalid_argument("unknown PowerSubsystem value");
}

[[nodiscard]] inline PowerSubsystem power_subsystem_from_string(const std::string& value) {
    if (value == "sensors") return PowerSubsystem::Sensors;
    if (value == "propulsion") return PowerSubsystem::Propulsion;
    if (value == "computation") return PowerSubsystem::Computation;
    if (value == "thermal") return PowerSubsystem::Thermal;
    throw std::runtime_error("unknown power subsystem in save data: " + value);
}

[[nodiscard]] inline std::string policy_condition_kind_to_string(PolicyConditionKind kind) {
    switch (kind) {
        case PolicyConditionKind::EnergyFractionBelow: return "energy_fraction_below";
        case PolicyConditionKind::EnergyFractionAbove: return "energy_fraction_above";
        case PolicyConditionKind::TemperatureAboveKelvin: return "temperature_above_kelvin";
        case PolicyConditionKind::TemperatureBelowKelvin: return "temperature_below_kelvin";
    }
    throw std::invalid_argument("unknown PolicyConditionKind value");
}

[[nodiscard]] inline PolicyConditionKind policy_condition_kind_from_string(const std::string& value) {
    if (value == "energy_fraction_below") return PolicyConditionKind::EnergyFractionBelow;
    if (value == "energy_fraction_above") return PolicyConditionKind::EnergyFractionAbove;
    if (value == "temperature_above_kelvin") return PolicyConditionKind::TemperatureAboveKelvin;
    if (value == "temperature_below_kelvin") return PolicyConditionKind::TemperatureBelowKelvin;
    throw std::runtime_error("unknown policy condition kind in save data: " + value);
}

[[nodiscard]] inline std::string policy_action_kind_to_string(PolicyActionKind kind) {
    switch (kind) {
        case PolicyActionKind::SetPowerAllocation: return "set_power_allocation";
    }
    throw std::invalid_argument("unknown PolicyActionKind value");
}

[[nodiscard]] inline PolicyActionKind policy_action_kind_from_string(const std::string& value) {
    if (value == "set_power_allocation") return PolicyActionKind::SetPowerAllocation;
    throw std::runtime_error("unknown policy action kind in save data: " + value);
}

[[nodiscard]] inline JsonValue static_body_to_json(const StaticSphereBody& body) {
    JsonValue object = JsonValue::make_object();
    object.set("body_id", JsonValue(body.body_id));
    object.set("center_m", vector3d_to_json(body.center_m));
    object.set("radius_m", JsonValue(body.radius_m));
    object.set("material_id", JsonValue(body.material_id));
    object.set("sample_mass_kg", JsonValue(body.sample_mass_kg));
    object.set("velocity_mps", vector3d_to_json(body.velocity_mps));
    return object;
}

[[nodiscard]] inline StaticSphereBody static_body_from_json(const JsonValue& value) {
    StaticSphereBody body;
    body.body_id = value.require("body_id").as_string();
    body.center_m = vector3d_from_json(value.require("center_m"));
    body.radius_m = value.require("radius_m").as_double();
    // Additive v1 field: a save captured before Slice 11's composition
    // classification existed has no entry for it. Absence reads back as "no
    // known composition" (empty), the same reading a plain reference body
    // with no material_id has always had -- no schema migration required.
    if (const JsonValue* material_id = value.find("material_id")) {
        body.material_id = material_id->as_string();
    }
    // Additive v1 field (Slice 12 "sampleable object/material"): a save
    // captured before manipulator collection existed has no entry for it.
    // Absence reads back as 0.0, the same "not manipulator-collectible"
    // reading every pre-existing reference/deposit body has always had -- no
    // schema migration required.
    if (const JsonValue* sample_mass_kg = value.find("sample_mass_kg")) {
        body.sample_mass_kg = sample_mass_kg->as_double();
    }
    if (const JsonValue* velocity_mps = value.find("velocity_mps")) {
        body.velocity_mps = vector3d_from_json(*velocity_mps);
    }
    return body;
}

[[nodiscard]] inline JsonValue planetary_body_to_json(const SphericalPlanetaryBody& body) {
    JsonValue object = JsonValue::make_object();
    object.set("body_id", JsonValue(body.body_id));
    object.set("center_m", vector3d_to_json(body.center_m));
    object.set("radius_m", JsonValue(body.radius_m));
    object.set("velocity_mps", vector3d_to_json(body.velocity_mps));
    object.set(
        "gravitational_parameter_m3_s2",
        JsonValue(body.gravitational_parameter_m3_s2));
    return object;
}

[[nodiscard]] inline SphericalPlanetaryBody planetary_body_from_json(const JsonValue& value) {
    SphericalPlanetaryBody body;
    body.body_id = value.require("body_id").as_string();
    body.center_m = vector3d_from_json(value.require("center_m"));
    body.radius_m = value.require("radius_m").as_double();
    body.velocity_mps = vector3d_from_json(value.require("velocity_mps"));
    body.gravitational_parameter_m3_s2 =
        value.require("gravitational_parameter_m3_s2").as_double();
    return body;
}

[[nodiscard]] inline JsonValue manipulator_arm_angles_to_json(const ManipulatorArmAngles& angles) {
    JsonValue object = JsonValue::make_object();
    object.set("shoulder_degrees", JsonValue(angles.shoulder_degrees));
    object.set("elbow_degrees", JsonValue(angles.elbow_degrees));
    object.set("wrist_degrees", JsonValue(angles.wrist_degrees));
    return object;
}

[[nodiscard]] inline ManipulatorArmAngles manipulator_arm_angles_from_json(const JsonValue& value) {
    ManipulatorArmAngles angles;
    angles.shoulder_degrees = value.require("shoulder_degrees").as_double();
    angles.elbow_degrees = value.require("elbow_degrees").as_double();
    angles.wrist_degrees = value.require("wrist_degrees").as_double();
    return angles;
}

[[nodiscard]] inline JsonValue manipulator_arm_state_to_json(const ManipulatorArmState& state) {
    JsonValue object = JsonValue::make_object();
    object.set("is_deployed", JsonValue(state.is_deployed));
    object.set("is_deploying", JsonValue(state.is_deploying));
    object.set("is_stowing", JsonValue(state.is_stowing));
    object.set("deployment_fraction", JsonValue(state.deployment_fraction));
    object.set("angles", manipulator_arm_angles_to_json(state.angles));
    object.set("commanded_angles", manipulator_arm_angles_to_json(state.commanded_angles));
    object.set("tool_attached", JsonValue(state.tool_attached));
    object.set("grasped_target_body_id", JsonValue(state.grasped_target_body_id));
    return object;
}

[[nodiscard]] inline ManipulatorArmState manipulator_arm_state_from_json(const JsonValue& value) {
    ManipulatorArmState state;
    state.is_deployed = value.require("is_deployed").as_bool();
    state.is_deploying = value.require("is_deploying").as_bool();
    state.is_stowing = value.require("is_stowing").as_bool();
    state.deployment_fraction = value.require("deployment_fraction").as_double();
    state.angles = manipulator_arm_angles_from_json(value.require("angles"));
    state.commanded_angles = manipulator_arm_angles_from_json(value.require("commanded_angles"));
    state.tool_attached = value.require("tool_attached").as_bool();
    state.grasped_target_body_id = value.require("grasped_target_body_id").as_string();
    return state;
}

[[nodiscard]] inline JsonValue policy_rule_to_json(const SoftwarePolicyRule& rule) {
    JsonValue object = JsonValue::make_object();
    object.set("id", JsonValue(rule.id));
    object.set("condition", JsonValue(policy_condition_kind_to_string(rule.condition)));
    object.set("threshold", JsonValue(rule.threshold));
    object.set("action", JsonValue(policy_action_kind_to_string(rule.action)));
    object.set("subsystem", JsonValue(power_subsystem_to_string(rule.subsystem)));
    object.set("action_watts", JsonValue(rule.action_watts));
    return object;
}

[[nodiscard]] inline SoftwarePolicyRule policy_rule_from_json(const JsonValue& value) {
    SoftwarePolicyRule rule;
    rule.id = value.require("id").as_string();
    rule.condition = policy_condition_kind_from_string(value.require("condition").as_string());
    rule.threshold = value.require("threshold").as_double();
    rule.action = policy_action_kind_from_string(value.require("action").as_string());
    rule.subsystem = power_subsystem_from_string(value.require("subsystem").as_string());
    rule.action_watts = value.require("action_watts").as_double();
    return rule;
}

[[nodiscard]] inline JsonValue policy_to_json(const SoftwarePolicy& policy) {
    JsonValue object = JsonValue::make_object();
    object.set("id", JsonValue(policy.id));
    object.set("enabled", JsonValue(policy.enabled));
    JsonValue rules = JsonValue::make_array();
    for (const auto& rule : policy.rules) {
        rules.push_back(policy_rule_to_json(rule));
    }
    object.set("rules", std::move(rules));
    return object;
}

[[nodiscard]] inline SoftwarePolicy policy_from_json(const JsonValue& value) {
    SoftwarePolicy policy;
    policy.id = value.require("id").as_string();
    policy.enabled = value.require("enabled").as_bool();
    for (const auto& rule_value : value.require("rules").as_array()) {
        policy.rules.push_back(policy_rule_from_json(rule_value));
    }
    return policy;
}

[[nodiscard]] inline std::string restoration_objective_cycle_state_to_string(
        RestorationObjectiveCycleState state) {
    switch (state) {
        case RestorationObjectiveCycleState::Idle: return "idle";
        case RestorationObjectiveCycleState::Active: return "active";
        case RestorationObjectiveCycleState::Completed: return "completed";
    }
    throw std::invalid_argument("unknown RestorationObjectiveCycleState value");
}

[[nodiscard]] inline RestorationObjectiveCycleState restoration_objective_cycle_state_from_string(
        const std::string& value) {
    if (value == "idle") return RestorationObjectiveCycleState::Idle;
    if (value == "active") return RestorationObjectiveCycleState::Active;
    if (value == "completed") return RestorationObjectiveCycleState::Completed;
    throw std::runtime_error("unknown restoration_objective_cycle state: " + value);
}

[[nodiscard]] inline JsonValue restoration_objective_cycle_to_json(const RestorationObjectiveCycle& cycle) {
    JsonValue object = JsonValue::make_object();
    object.set("state", JsonValue(restoration_objective_cycle_state_to_string(cycle.state)));
    object.set("completed_cycles", JsonValue(static_cast<std::int64_t>(cycle.completed_cycles)));
    object.set("damage_observed_this_cycle", JsonValue(cycle.damage_observed_this_cycle));
    return object;
}

[[nodiscard]] inline RestorationObjectiveCycle restoration_objective_cycle_from_json(const JsonValue& value) {
    RestorationObjectiveCycle cycle;
    cycle.state = restoration_objective_cycle_state_from_string(value.require("state").as_string());
    const std::int64_t completed_cycles = value.require("completed_cycles").as_int64();
    if (completed_cycles < 0) {
        throw std::runtime_error("restoration_objective_cycle completed_cycles must not be negative");
    }
    cycle.completed_cycles = static_cast<std::uint32_t>(completed_cycles);
    cycle.damage_observed_this_cycle = value.require("damage_observed_this_cycle").as_bool();
    return cycle;
}

[[nodiscard]] inline JsonValue progression_reward_state_to_json(const ProgressionRewardState& state) {
    JsonValue object = JsonValue::make_object();
    object.set("rewarded_cycles", JsonValue(static_cast<std::int64_t>(state.rewarded_cycles)));
    return object;
}

[[nodiscard]] inline ProgressionRewardState progression_reward_state_from_json(const JsonValue& value) {
    ProgressionRewardState state;
    const std::int64_t rewarded_cycles = value.require("rewarded_cycles").as_int64();
    if (rewarded_cycles < 0) {
        throw std::runtime_error("progression_reward rewarded_cycles must not be negative");
    }
    state.rewarded_cycles = static_cast<std::uint32_t>(rewarded_cycles);
    return state;
}

[[nodiscard]] inline std::string material_processing_stage_to_string(MaterialProcessingStage stage) {
    switch (stage) {
        case MaterialProcessingStage::Processing: return "processing";
        case MaterialProcessingStage::Fabrication: return "fabrication";
    }
    throw std::invalid_argument("unknown MaterialProcessingStage value");
}

[[nodiscard]] inline MaterialProcessingStage material_processing_stage_from_string(const std::string& value) {
    if (value == "processing") return MaterialProcessingStage::Processing;
    if (value == "fabrication") return MaterialProcessingStage::Fabrication;
    throw std::runtime_error("unknown material processing stage in save data: " + value);
}

[[nodiscard]] inline std::string material_processing_job_state_to_string(MaterialProcessingJobState state) {
    switch (state) {
        case MaterialProcessingJobState::Idle: return "idle";
        case MaterialProcessingJobState::Running: return "running";
        case MaterialProcessingJobState::Completed: return "completed";
        case MaterialProcessingJobState::Interrupted: return "interrupted";
    }
    throw std::invalid_argument("unknown MaterialProcessingJobState value");
}

[[nodiscard]] inline MaterialProcessingJobState material_processing_job_state_from_string(const std::string& value) {
    if (value == "idle") return MaterialProcessingJobState::Idle;
    if (value == "running") return MaterialProcessingJobState::Running;
    if (value == "completed") return MaterialProcessingJobState::Completed;
    if (value == "interrupted") return MaterialProcessingJobState::Interrupted;
    throw std::runtime_error("unknown material processing job state in save data: " + value);
}

[[nodiscard]] inline JsonValue material_processing_job_status_to_json(const MaterialProcessingJobStatus& status) {
    JsonValue object = JsonValue::make_object();
    object.set("state", JsonValue(material_processing_job_state_to_string(status.state)));
    object.set("recipe_id", JsonValue(status.recipe_id));
    object.set("stage", JsonValue(material_processing_stage_to_string(status.stage)));
    object.set("elapsed_s", JsonValue(status.elapsed_s));
    object.set("material_consumed_kg", JsonValue(status.material_consumed_kg));
    object.set("energy_consumed_j", JsonValue(status.energy_consumed_j));
    return object;
}

[[nodiscard]] inline MaterialProcessingJobStatus material_processing_job_status_from_json(const JsonValue& value) {
    MaterialProcessingJobStatus status;
    status.state = material_processing_job_state_from_string(value.require("state").as_string());
    status.recipe_id = value.require("recipe_id").as_string();
    status.stage = material_processing_stage_from_string(value.require("stage").as_string());
    status.elapsed_s = value.require("elapsed_s").as_double();
    status.material_consumed_kg = value.require("material_consumed_kg").as_double();
    status.energy_consumed_j = value.require("energy_consumed_j").as_double();
    if (!std::isfinite(status.elapsed_s) || status.elapsed_s < 0.0 ||
        !std::isfinite(status.material_consumed_kg) || status.material_consumed_kg < 0.0 ||
        !std::isfinite(status.energy_consumed_j) || status.energy_consumed_j < 0.0) {
        throw std::runtime_error("material_processing_job progress fields must be finite and non-negative");
    }
    return status;
}

[[nodiscard]] inline std::string knowledge_level_to_string(KnowledgeLevel level) {
    switch (level) {
        case KnowledgeLevel::Unknown: return "unknown";
        case KnowledgeLevel::Observed: return "observed";
        case KnowledgeLevel::Characterized: return "characterized";
    }
    throw std::invalid_argument("unknown KnowledgeLevel value");
}

[[nodiscard]] inline KnowledgeLevel knowledge_level_from_string(const std::string& value) {
    if (value == "unknown") return KnowledgeLevel::Unknown;
    if (value == "observed") return KnowledgeLevel::Observed;
    if (value == "characterized") return KnowledgeLevel::Characterized;
    throw std::runtime_error("unknown knowledge level in save data: " + value);
}

[[nodiscard]] inline JsonValue target_knowledge_state_to_json(const TargetKnowledgeState& state) {
    JsonValue object = JsonValue::make_object();
    object.set("target_id", JsonValue(state.target_id));
    object.set("level", JsonValue(knowledge_level_to_string(state.level)));
    object.set("passive_observation_s", JsonValue(state.passive_observation_s));
    object.set("active_scan_s", JsonValue(state.active_scan_s));
    object.set("confidence", JsonValue(state.confidence));
    object.set("best_instrument_resolution", JsonValue(state.best_instrument_resolution));
    object.set("classification", JsonValue(state.classification));
    return object;
}

[[nodiscard]] inline TargetKnowledgeState target_knowledge_state_from_json(const JsonValue& value) {
    TargetKnowledgeState state;
    state.target_id = value.require("target_id").as_string();
    state.level = knowledge_level_from_string(value.require("level").as_string());
    state.passive_observation_s = value.require("passive_observation_s").as_double();
    state.active_scan_s = value.require("active_scan_s").as_double();
    state.confidence = value.require("confidence").as_double();
    state.best_instrument_resolution = value.require("best_instrument_resolution").as_double();
    state.classification = value.require("classification").as_string();
    return state;
}

[[nodiscard]] inline JsonValue probe_state_to_json(const ProbeStateSnapshot& state) {
    JsonValue object = JsonValue::make_object();
    object.set("probe_id", JsonValue(state.probe_id));
    object.set("generation", JsonValue(static_cast<std::int64_t>(state.generation)));
    object.set("position_m", vector3d_to_json(state.position_m));
    object.set("velocity_mps", vector3d_to_json(state.velocity_mps));
    object.set("attitude_degrees", attitude_to_json(state.attitude_degrees));
    object.set("mass_kg", JsonValue(state.mass_kg));
    object.set("collision_envelope_radius_m", JsonValue(state.collision_envelope_radius_m));
    object.set("has_contact_history", JsonValue(state.has_contact_history));
    object.set("last_contact_body_id", JsonValue(state.last_contact_body_id));
    object.set("last_contact_point_m", vector3d_to_json(state.last_contact_point_m));
    object.set("last_contact_surface_normal", vector3d_to_json(state.last_contact_surface_normal));
    object.set(
        "last_contact_relative_velocity_mps",
        vector3d_to_json(state.last_contact_relative_velocity_mps));
    object.set("last_contact_normal_speed_mps", JsonValue(state.last_contact_normal_speed_mps));
    object.set("last_contact_tick", int64_to_json(state.last_contact_tick));
    object.set("stored_energy_j", JsonValue(state.stored_energy_j));
    object.set("energy_capacity_j", JsonValue(state.energy_capacity_j));
    object.set("energy_generation_w", JsonValue(state.energy_generation_w));
    if (state.awakening_fragment_v1) object.set("awakening_fragment_v1",JsonValue(true));
    if (state.awakening_drive_force_n!=0) object.set("awakening_drive_force_n",JsonValue(state.awakening_drive_force_n));
    if (state.awakening_fan_peak_w!=0) object.set("awakening_fan_peak_w",JsonValue(state.awakening_fan_peak_w));
    if (state.awakening_collector_peak_w!=0) object.set("awakening_collector_peak_w",JsonValue(state.awakening_collector_peak_w));
    object.set("is_energy_depleted", JsonValue(state.is_energy_depleted));
    object.set("temperature_k", JsonValue(state.temperature_k));
    object.set("thermal_capacity_j_per_k", JsonValue(state.thermal_capacity_j_per_k));
    object.set("ambient_temperature_k", JsonValue(state.ambient_temperature_k));
    object.set("passive_cooling_w_per_k", JsonValue(state.passive_cooling_w_per_k));
    object.set("max_operating_temperature_k", JsonValue(state.max_operating_temperature_k));
    object.set("is_overheated", JsonValue(state.is_overheated));
    object.set("storage_used_kg", JsonValue(state.storage_used_kg));
    object.set("storage_capacity_kg", JsonValue(state.storage_capacity_kg));
    {
        JsonValue inventory = JsonValue::make_object();
        for (const auto& [material_id, kilograms] : state.material_inventory_kg) {
            inventory.set(material_id, JsonValue(kilograms));
        }
        object.set("material_inventory_kg", std::move(inventory));
    }
    {
        JsonValue knowledge = JsonValue::make_object();
        for (const auto& [target_id, target_state] : state.target_knowledge) {
            knowledge.set(target_id, target_knowledge_state_to_json(target_state));
        }
        object.set("target_knowledge", std::move(knowledge));
    }
    object.set("can_scan", JsonValue(state.can_scan));
    object.set("can_thrust", JsonValue(state.can_thrust));
    object.set("sensors_operational", JsonValue(state.sensors_operational));
    object.set("propulsion_operational", JsonValue(state.propulsion_operational));
    object.set("computation_operational", JsonValue(state.computation_operational));
    object.set("thermal_operational", JsonValue(state.thermal_operational));
    object.set("is_scanning", JsonValue(state.is_scanning));
    object.set("active_scan_target_id", JsonValue(state.active_scan_target_id));
    object.set("scan_remaining_s", JsonValue(state.scan_remaining_s));
    object.set("power_capacity_w", JsonValue(state.power_capacity_w));
    object.set("power_allocated_sensors_w", JsonValue(state.power_allocated_sensors_w));
    object.set("power_allocated_propulsion_w", JsonValue(state.power_allocated_propulsion_w));
    object.set("power_allocated_computation_w", JsonValue(state.power_allocated_computation_w));
    object.set("power_allocated_thermal_w", JsonValue(state.power_allocated_thermal_w));
    return object;
}

// Fields intentionally not round-tripped: compound_collision_envelope is a
// fixed shape constant on ProbeStateSnapshot (not per-save state), and
// is_energy_depleted/is_overheated/can_scan/can_thrust are re-derived below
// rather than trusted verbatim from the save, since they are the very
// invariants restore_from_snapshot exists to protect against a hand-edited
// contradiction (e.g. can_scan=true with sensors_operational=false).
[[nodiscard]] inline ProbeStateSnapshot probe_state_from_json(const JsonValue& value) {
    ProbeStateSnapshot state;
    state.probe_id = value.require("probe_id").as_string();
    const std::int64_t generation = value.require("generation").as_int64();
    if (generation < 0 || generation > static_cast<std::int64_t>(std::numeric_limits<std::uint32_t>::max())) {
        throw std::runtime_error("generation out of range for a 32-bit generation counter");
    }
    state.generation = static_cast<std::uint32_t>(generation);
    state.position_m = vector3d_from_json(value.require("position_m"));
    state.velocity_mps = vector3d_from_json(value.require("velocity_mps"));
    state.attitude_degrees = attitude_from_json(value.require("attitude_degrees"));
    state.mass_kg = value.require("mass_kg").as_double();
    state.collision_envelope_radius_m = value.require("collision_envelope_radius_m").as_double();
    state.has_contact_history = value.require("has_contact_history").as_bool();
    state.last_contact_body_id = value.require("last_contact_body_id").as_string();
    state.last_contact_point_m = vector3d_from_json(value.require("last_contact_point_m"));
    state.last_contact_surface_normal = vector3d_from_json(value.require("last_contact_surface_normal"));
    state.last_contact_relative_velocity_mps =
        vector3d_from_json(value.require("last_contact_relative_velocity_mps"));
    state.last_contact_normal_speed_mps = value.require("last_contact_normal_speed_mps").as_double();
    state.last_contact_tick = int64_from_json(value.require("last_contact_tick"));
    state.stored_energy_j = value.require("stored_energy_j").as_double();
    state.energy_capacity_j = value.require("energy_capacity_j").as_double();
    state.energy_generation_w = value.require("energy_generation_w").as_double();
    if (const auto* v=value.find("awakening_fragment_v1")) state.awakening_fragment_v1=v->as_bool();
    if (const auto* v=value.find("awakening_drive_force_n")) state.awakening_drive_force_n=v->as_double();
    if (const auto* v=value.find("awakening_fan_peak_w")) state.awakening_fan_peak_w=v->as_double();
    if (const auto* v=value.find("awakening_collector_peak_w")) state.awakening_collector_peak_w=v->as_double();
    state.temperature_k = value.require("temperature_k").as_double();
    state.thermal_capacity_j_per_k = value.require("thermal_capacity_j_per_k").as_double();
    state.ambient_temperature_k = value.require("ambient_temperature_k").as_double();
    state.passive_cooling_w_per_k = value.require("passive_cooling_w_per_k").as_double();
    state.max_operating_temperature_k = value.require("max_operating_temperature_k").as_double();
    state.storage_used_kg = value.require("storage_used_kg").as_double();
    state.storage_capacity_kg = value.require("storage_capacity_kg").as_double();
    // Additive v1 field: a save captured before material_inventory_kg existed
    // has no entry for it. Rather than bumping save_version for a field whose
    // absence has one unambiguous, invariant-preserving reading, infer a
    // single "raw_regolith" entry covering the entire already-restored
    // storage_used_kg (or no entry at all when nothing is stored), so
    // restore_from_snapshot's sum-must-equal-storage_used_kg check below
    // still holds for pre-existing saves without a schema migration.
    if (const JsonValue* inventory = value.find("material_inventory_kg")) {
        for (const auto& [material_id, kilograms] : inventory->as_object()) {
            state.material_inventory_kg[material_id] = kilograms.as_double();
        }
    } else if (state.storage_used_kg > 0.0) {
        state.material_inventory_kg["raw_regolith"] = state.storage_used_kg;
    }
    // Additive v1 field: absent entirely on any save captured before Slice
    // 11's science-knowledge wiring existed, read back as an empty map
    // (nothing was ever observed) rather than requiring a schema migration.
    if (const JsonValue* knowledge = value.find("target_knowledge")) {
        for (const auto& [target_id, target_state] : knowledge->as_object()) {
            state.target_knowledge[target_id] = target_knowledge_state_from_json(target_state);
        }
    }
    state.sensors_operational = value.require("sensors_operational").as_bool();
    state.propulsion_operational = value.require("propulsion_operational").as_bool();
    state.computation_operational = value.require("computation_operational").as_bool();
    state.thermal_operational = value.require("thermal_operational").as_bool();
    state.is_scanning = value.require("is_scanning").as_bool();
    state.active_scan_target_id = value.require("active_scan_target_id").as_string();
    state.scan_remaining_s = value.require("scan_remaining_s").as_double();
    state.power_capacity_w = value.require("power_capacity_w").as_double();
    state.power_allocated_sensors_w = value.require("power_allocated_sensors_w").as_double();
    state.power_allocated_propulsion_w = value.require("power_allocated_propulsion_w").as_double();
    state.power_allocated_computation_w = value.require("power_allocated_computation_w").as_double();
    state.power_allocated_thermal_w = value.require("power_allocated_thermal_w").as_double();

    // Re-derive rather than trust verbatim (see comment above).
    state.is_energy_depleted = state.stored_energy_j <= 0.0;
    state.is_overheated = state.temperature_k >= state.max_operating_temperature_k;
    const bool locked_out = state.is_overheated || state.is_energy_depleted;
    state.can_scan = !locked_out && state.sensors_operational;
    state.can_thrust = !locked_out && state.propulsion_operational && !state.awakening_fragment_v1;
    return state;
}

[[nodiscard]] inline JsonValue component_integrity_to_json(const ComponentIntegritySnapshot& integrity) {
    JsonValue object = JsonValue::make_object();
    object.set("sensors", JsonValue(integrity.sensors));
    object.set("propulsion", JsonValue(integrity.propulsion));
    object.set("computation", JsonValue(integrity.computation));
    object.set("thermal", JsonValue(integrity.thermal));
    return object;
}

[[nodiscard]] inline ComponentIntegritySnapshot component_integrity_from_json(const JsonValue& value) {
    ComponentIntegritySnapshot integrity;
    integrity.sensors = value.require("sensors").as_double();
    integrity.propulsion = value.require("propulsion").as_double();
    integrity.computation = value.require("computation").as_double();
    integrity.thermal = value.require("thermal").as_double();
    return integrity;
}

[[nodiscard]] inline JsonValue lineage_record_to_json(const ProbeLineageRecord& record) {
    JsonValue object = JsonValue::make_object();
    object.set("probe_id", JsonValue(record.probe_id));
    object.set("lineage_id", JsonValue(record.lineage_id));
    object.set("parent_probe_id", JsonValue(record.parent_probe_id));
    object.set("generation", JsonValue(static_cast<std::int64_t>(record.generation)));
    return object;
}

[[nodiscard]] inline ProbeLineageRecord lineage_record_from_json(const JsonValue& value) {
    ProbeLineageRecord record;
    record.probe_id = value.require("probe_id").as_string();
    record.lineage_id = value.require("lineage_id").as_string();
    record.parent_probe_id = value.require("parent_probe_id").as_string();
    const std::int64_t generation = value.require("generation").as_int64();
    if (generation < std::numeric_limits<int>::min() ||
        generation > std::numeric_limits<int>::max()) {
        throw std::runtime_error("lineage generation out of range for a 32-bit counter");
    }
    record.generation = static_cast<int>(generation);
    return record;
}

[[nodiscard]] inline JsonValue region_coordinate_to_json(const RegionCoordinate& coordinate) {
    JsonValue object = JsonValue::make_object();
    object.set("x", int64_to_json(coordinate.x));
    object.set("y", int64_to_json(coordinate.y));
    object.set("z", int64_to_json(coordinate.z));
    return object;
}

[[nodiscard]] inline RegionCoordinate region_coordinate_from_json(const JsonValue& value) {
    RegionCoordinate coordinate;
    coordinate.x = int64_from_json(value.require("x"));
    coordinate.y = int64_from_json(value.require("y"));
    coordinate.z = int64_from_json(value.require("z"));
    return coordinate;
}

[[nodiscard]] inline JsonValue region_modification_to_json(const RegionEntityModificationRecord& modification) {
    JsonValue object = JsonValue::make_object();
    object.set("body_id", JsonValue(modification.body_id));
    object.set("removed", JsonValue(modification.removed));
    object.set(
        "remaining_sample_mass_kg",
        modification.remaining_sample_mass_kg.has_value() ? JsonValue(*modification.remaining_sample_mass_kg)
                                                            : JsonValue());
    return object;
}

[[nodiscard]] inline RegionEntityModificationRecord region_modification_from_json(const JsonValue& value) {
    RegionEntityModificationRecord modification;
    modification.body_id = value.require("body_id").as_string();
    modification.removed = value.require("removed").as_bool();
    const JsonValue& remaining = value.require("remaining_sample_mass_kg");
    if (!remaining.is_null()) {
        modification.remaining_sample_mass_kg = remaining.as_double();
    }
    return modification;
}

[[nodiscard]] inline JsonValue region_structure_to_json(const RegionStructureRecord& structure) {
    JsonValue object = JsonValue::make_object();
    object.set("structure_id", JsonValue(structure.structure_id));
    object.set("kind", JsonValue(structure.kind));
    object.set("local_position_m", vector3d_to_json(structure.local_position_m));
    object.set("storage_capacity_kg", JsonValue(structure.storage_capacity_kg));
    JsonValue materials = JsonValue::make_object();
    for (const auto& [material_id, kilograms] : structure.stored_material_kg) {
        materials.set(material_id, JsonValue(kilograms));
    }
    object.set("stored_material_kg", std::move(materials));
    return object;
}

[[nodiscard]] inline RegionStructureRecord region_structure_from_json(const JsonValue& value) {
    RegionStructureRecord structure;
    structure.structure_id = value.require("structure_id").as_string();
    structure.kind = value.require("kind").as_string();
    structure.local_position_m = vector3d_from_json(value.require("local_position_m"));
    structure.storage_capacity_kg = value.require("storage_capacity_kg").as_double();
    for (const auto& [material_id, kilograms] : value.require("stored_material_kg").as_object()) {
        if (!structure.stored_material_kg.emplace(material_id, kilograms.as_double()).second) {
            throw std::runtime_error("duplicate structure material: " + material_id);
        }
    }
    return structure;
}

[[nodiscard]] inline JsonValue generated_region_record_to_json(const GeneratedRegionRecord& region) {
    JsonValue object = JsonValue::make_object();
    object.set("region_id", JsonValue(region.region_id));
    object.set("coordinate", region_coordinate_to_json(region.coordinate));
    JsonValue observations = JsonValue::make_object();
    for (const auto& [entity_id, knowledge] : region.observations) {
        observations.set(entity_id, target_knowledge_state_to_json(knowledge));
    }
    object.set("observations", std::move(observations));
    JsonValue modifications = JsonValue::make_array();
    for (const auto& modification : region.modifications) {
        modifications.push_back(region_modification_to_json(modification));
    }
    object.set("modifications", std::move(modifications));
    JsonValue structures = JsonValue::make_array();
    for (const auto& structure : region.structures) {
        structures.push_back(region_structure_to_json(structure));
    }
    object.set("structures", std::move(structures));
    return object;
}

[[nodiscard]] inline GeneratedRegionRecord generated_region_record_from_json(const JsonValue& value) {
    GeneratedRegionRecord region;
    region.region_id = value.require("region_id").as_string();
    region.coordinate = region_coordinate_from_json(value.require("coordinate"));
    for (const auto& [entity_id, knowledge_value] : value.require("observations").as_object()) {
        region.observations.emplace(entity_id, target_knowledge_state_from_json(knowledge_value));
    }
    for (const auto& modification_value : value.require("modifications").as_array()) {
        region.modifications.push_back(region_modification_from_json(modification_value));
    }
    for (const auto& structure_value : value.require("structures").as_array()) {
        region.structures.push_back(region_structure_from_json(structure_value));
    }
    return region;
}
// The worlds round one sun, and what was done on them.
inline JsonValue new_worlds_to_json(const NewWorlds& n) {
    const auto list = [](const auto& v) {JsonValue a = JsonValue::make_array(); for (const double x : v) a.push_back(JsonValue(x)); return a;};
    JsonValue c = JsonValue::make_object(), all = JsonValue::make_array();
    c.set("version", int64_to_json(new_worlds_version)); c.set("seed", int64_to_json(n.seed)); c.set("found", int64_to_json(n.found));
    c.set("stage", JsonValue(n.stage)); c.set("at", int64_to_json(n.at)); c.set("left_s", JsonValue(n.left_s)); c.set("aboard", int64_to_json(n.aboard));
    c.set("site", int64_to_json(n.site)); c.set("lander", JsonValue(n.lander)); c.set("fall_s", JsonValue(n.fall_s));
    c.set("paid_own_kg", JsonValue(n.paid_own_kg)); c.set("paid_dock_kg", JsonValue(n.paid_dock_kg));
    for (std::size_t i = 0; i < n.worlds.size(); ++i) {   // only those somebody has been to
        const auto& w = n.worlds[i];
        if (w.visits == 0) continue;
        JsonValue x = JsonValue::make_object(), sites = JsonValue::make_array();
        x.set("world", int64_to_json(static_cast<std::int64_t>(i))); x.set("name", JsonValue(w.name)); x.set("visits", int64_to_json(w.visits));
        for (std::size_t k = 0; k < w.sites.size(); ++k) {
            const auto& q = w.sites[k];
            if (!q.down) continue;
            JsonValue y = JsonValue::make_object();
            y.set("site", int64_to_json(static_cast<std::int64_t>(k)));
            y.set("rover", list(std::array<double, 3>{q.rover.x, q.rover.z, q.rover.yaw})); y.set("lamp", JsonValue(q.rover.lamp));
            y.set("readings", list(q.readings)); y.set("sights", list(q.sights));
            if (const auto& g = q.grow; g.any()) {
                JsonValue v = JsonValue::make_object(), asked = JsonValue::make_array();
                for (const auto& a : g.samples) asked.push_back(list(a));
                v.set("samples", std::move(asked)); v.set("packs", int64_to_json(g.packs)); v.set("step", int64_to_json(g.step));
                if (g.sown()) { v.set("began", int64_to_json(g.began)); v.set("cells", JsonValue(grow_to_text(g.cells))); }
                if (g.sick_lost > 0) v.set("sick", list(std::array<double, 3>{static_cast<double>(g.sick_step), static_cast<double>(g.sick_kind), static_cast<double>(g.sick_lost)}));
                y.set("grow", std::move(v));
            }
            if (const auto& g = q.sea; g.any()) {
                JsonValue v = JsonValue::make_object(), asked = JsonValue::make_array(); const auto& d = g.diver;
                v.set("diver", list(std::array<double, 4>{d.x, d.y, d.z, d.yaw})); v.set("in", JsonValue(d.in));
                for (const auto& a : g.samples) asked.push_back(list(a));
                v.set("samples", std::move(asked)); v.set("packs", int64_to_json(g.packs)); v.set("step", int64_to_json(g.step));
                if (g.sown()) { v.set("began", int64_to_json(g.began)); v.set("blooms", int64_to_json(g.blooms)); v.set("cells", JsonValue(grow_to_text(g.cells))); }
                y.set("sea", std::move(v));
            }
            if (!q.mills.at.empty()) {
                JsonValue v = JsonValue::make_object(), at = JsonValue::make_array();
                for (const auto& m : q.mills.at) at.push_back(list(std::array<double, 2>{m.x, m.z}));
                v.set("at", std::move(at)); v.set("from", int64_to_json(q.mills.from)); y.set("mills", std::move(v));
            }
            sites.push_back(std::move(y));
        }
        if (const auto& h = w.warm; h.any()) {
            JsonValue v = JsonValue::make_object();
            v.set("step", int64_to_json(h.step)); v.set("air", list(std::array<double, 3>{h.rods, h.freed, h.thaw})); v.set("open", JsonValue(h.open));
            if (h.risen > 0) v.set("risen", int64_to_json(h.risen));
            x.set("warm", std::move(v));
        }
        x.set("sites", std::move(sites));
        if (std::any_of(w.sites.begin(), w.sites.end(), [](const auto& q) { return q.scanned > 0.0; })) x.set("scanned", list(std::array<double, new_site_count>{w.sites[0].scanned, w.sites[1].scanned, w.sites[2].scanned}));
        if (w.chart.any()) x.set("chart", JsonValue(chart_to_text(w.chart)));
        all.push_back(std::move(x));
    }
    c.set("worlds", std::move(all));
    JsonValue houses = JsonValue::make_array();
    for (std::size_t p = 0; p < colony_count; ++p) if (const auto& q = n.colonies[p]; q.any()) {
        JsonValue y = JsonValue::make_object();
        y.set("people", JsonValue(std::string(species_v1[p].id))); y.set("look_s", list(q.look_s)); y.set("hear_s", list(q.hear_s)); y.set("answered", JsonValue(q.answered));
        houses.push_back(std::move(y));
    }
    if (!houses.as_array().empty()) c.set("colonies", std::move(houses));
    if (const auto& k = n.kin; k.any()) {
        JsonValue y = JsonValue::make_object();
        y.set("version", int64_to_json(kin_version)); y.set("look_s", list(k.look_s)); y.set("greeted", int64_to_json(k.greeted)); y.set("wrong", int64_to_json(k.wrong)); y.set("answered", JsonValue(k.answered)); y.set("star", int64_to_json(k.star));
        c.set("kin", std::move(y));
    }
    return c;
}
inline NewWorlds new_worlds_from_json(const JsonValue& c) {
    NewWorlds n;
    const auto from = [](const JsonValue& where, const char* key, auto& v) {
        const auto& a = where.require(key).as_array();
        if (a.size() != v.size()) throw std::runtime_error("invalid orbit");
        for (std::size_t i = 0; i < v.size(); ++i) v[i] = a[i].as_double();
    };
    const auto whole = [](const JsonValue& v, std::int64_t least, std::int64_t most) {
        const auto x = int64_from_json(v);
        if (x < least || x > most) throw std::runtime_error("invalid new worlds");
        return x;
    };
    whole(c.require("version"), new_worlds_version, new_worlds_version);
    n.seed = whole(c.require("seed"), 1, INT64_MAX); n.found = static_cast<int>(whole(c.require("found"), 0, static_cast<std::int64_t>(new_world_count)));
    n.stage = c.require("stage").as_string(); n.at = static_cast<int>(whole(c.require("at"), -1, static_cast<std::int64_t>(new_world_count) - 1)); n.left_s = c.require("left_s").as_double();
    n.aboard = static_cast<int>(whole(c.require("aboard"), 0, static_cast<std::int64_t>(new_site_count))); n.site = static_cast<int>(whole(c.require("site"), -1, static_cast<std::int64_t>(new_site_count) - 1));
    n.lander = c.require("lander").as_string(); n.fall_s = c.require("fall_s").as_double();
    n.paid_own_kg = c.require("paid_own_kg").as_double(); n.paid_dock_kg = c.require("paid_dock_kg").as_double();
    for (const auto& x : c.require("worlds").as_array()) {
        auto& w = n.worlds[static_cast<std::size_t>(whole(x.require("world"), 0, static_cast<std::int64_t>(new_world_count) - 1))];
        if (w.visits != 0) throw std::runtime_error("invalid new worlds");
        w.name = x.require("name").as_string(); w.visits = static_cast<int>(whole(x.require("visits"), 1, 100000));
        for (const auto& y : x.require("sites").as_array()) {
            auto& q = w.sites[static_cast<std::size_t>(whole(y.require("site"), 0, static_cast<std::int64_t>(new_site_count) - 1))];
            if (q.down) throw std::runtime_error("invalid new worlds");
            q.down = true;
            std::array<double, 3> at{}; from(y, "rover", at); q.rover.x = at[0]; q.rover.z = at[1]; q.rover.yaw = at[2]; q.rover.lamp = y.require("lamp").as_bool();
            from(y, "readings", q.readings); from(y, "sights", q.sights);
            if (const JsonValue* v = y.find("mills")) {
                for (const auto& a : v->require("at").as_array()) { const auto& two = a.as_array(); if (two.size() != 2 || q.mills.at.size() >= static_cast<std::size_t>(warm_mills_most)) throw std::runtime_error("invalid mills"); q.mills.at.push_back({two[0].as_double(), two[1].as_double()}); }
                q.mills.from = whole(v->require("from"), 0, INT64_MAX / 1000);
                if (q.mills.at.empty()) throw std::runtime_error("invalid mills");
            }
            if (const JsonValue* v = y.find("grow")) {
                auto& g = q.grow;
                const auto& asked = v->require("samples").as_array();
                if (asked.empty() || asked.size() > static_cast<std::size_t>(grow_samples)) throw std::runtime_error("invalid growth");
                for (const auto& a : asked) { const auto& two = a.as_array(); if (two.size() != 2) throw std::runtime_error("invalid growth"); g.samples.push_back({two[0].as_double(), two[1].as_double()}); }
                g.packs = static_cast<int>(whole(v->require("packs"), 0, grow_packs_most)); g.step = whole(v->require("step"), 0, INT64_MAX / 1000);
                if (const JsonValue* cells = v->find("cells")) { g.began = whole(v->require("began"), 0, g.step); if (!grow_from_text(cells->as_string(), g.cells)) throw std::runtime_error("invalid growth"); }
                if (v->find("sick")) { std::array<double, 3> a{}; from(*v, "sick", a); for (const double d : a) if (!(std::abs(d) < 1e12)) throw std::runtime_error("invalid growth"); g.sick_step = static_cast<std::int64_t>(a[0]); g.sick_kind = static_cast<int>(a[1]); g.sick_lost = static_cast<int>(a[2]); }
            }
            if (const JsonValue* v = y.find("sea")) {
                auto& g = q.sea; auto& d = g.diver; std::array<double, 4> here{}; from(*v, "diver", here);
                d.made = true; d.x = here[0]; d.y = here[1]; d.z = here[2]; d.yaw = here[3]; d.in = v->require("in").as_bool();
                for (const auto& a : v->require("samples").as_array()) { const auto& two = a.as_array(); if (two.size() != 2 || g.samples.size() >= static_cast<std::size_t>(grow_samples)) throw std::runtime_error("invalid sea"); g.samples.push_back({two[0].as_double(), two[1].as_double()}); }
                g.packs = static_cast<int>(whole(v->require("packs"), 0, grow_packs_most)); g.step = whole(v->require("step"), 0, INT64_MAX / 1000);
                if (const JsonValue* cells = v->find("cells")) { g.began = whole(v->require("began"), 0, g.step); g.blooms = static_cast<int>(whole(v->require("blooms"), 0, 1000000)); if (!grow_from_text(cells->as_string(), g.cells)) throw std::runtime_error("invalid sea"); }
            }
        }
        if (const JsonValue* v = x.find("warm")) {
            std::array<double, 3> a{}; from(*v, "air", a);
            w.warm.step = whole(v->require("step"), 1, INT64_MAX / 1000); w.warm.rods = a[0]; w.warm.freed = a[1]; w.warm.thaw = a[2]; w.warm.open = v->require("open").as_bool();
            if (const JsonValue* r = v->find("risen")) w.warm.risen = static_cast<int>(whole(*r, 1, warm_rise_min));
        }
        if (const JsonValue* t = x.find("chart")) if (!chart_from_text(t->as_string(), w.chart) || !w.chart.any()) throw std::runtime_error("invalid chart");
        if (x.find("scanned")) { std::array<double, new_site_count> a{}; from(x, "scanned", a); for (std::size_t k = 0; k < a.size(); ++k) w.sites[k].scanned = a[k]; }
    }
    if (const JsonValue* all = c.find("colonies")) for (const auto& y : all->as_array()) {
        std::size_t p = 0;
        while (p < colony_count && y.require("people").as_string() != species_v1[p].id) ++p;
        if (p == colony_count || n.colonies[p].any()) throw std::runtime_error("invalid lost colony");
        auto& q = n.colonies[p];
        from(y, "look_s", q.look_s); from(y, "hear_s", q.hear_s); q.answered = y.require("answered").as_bool();
        if (!q.any()) throw std::runtime_error("invalid lost colony");
    }
    if (const JsonValue* y = c.find("kin")) {
        auto& k = n.kin;
        whole(y->require("version"), kin_version, kin_version);
        from(*y, "look_s", k.look_s); k.greeted = static_cast<int>(whole(y->require("greeted"), 0, 1000)); k.wrong = static_cast<int>(whole(y->require("wrong"), 0, 999)); k.answered = y->require("answered").as_bool(); k.star = static_cast<int>(whole(y->require("star"), -1, 255));
        if (!k.any()) throw std::runtime_error("invalid people");
    }
    return n;
}
// Other stars (docs/OTHER_STARS_MK1.md): each keeps the worlds it has, but for the one the ship is at.
inline JsonValue star_way_to_json(const StarWay& w) {
    JsonValue c = JsonValue::make_object(), all = JsonValue::make_array();
    c.set("version", int64_to_json(star_way_version)); c.set("sail", int64_to_json(w.sail)); c.set("sail_own_kg", JsonValue(w.sail_own_kg)); c.set("sail_dock_kg", JsonValue(w.sail_dock_kg));
    c.set("stage", JsonValue(w.stage)); c.set("at", int64_to_json(w.at)); c.set("to", int64_to_json(w.to)); c.set("left_s", JsonValue(w.left_s)); c.set("trip_ly", JsonValue(w.trip_ly)); c.set("trip_share", JsonValue(w.trip_share));
    c.set("years", JsonValue(w.years)); c.set("stone_kg", JsonValue(w.stone_kg)); c.set("ours_left_year", JsonValue(w.ours_left_year));
    if (w.ours.any()) c.set("ours", new_worlds_to_json(w.ours));
    for (const auto& s : w.stars) {
        JsonValue x = JsonValue::make_object(), at = JsonValue::make_array();
        for (const auto v : {s.sector.x, s.sector.y, s.sector.z, static_cast<std::int64_t>(s.slot)}) at.push_back(int64_to_json(v));
        x.set("star", std::move(at)); x.set("dips", int64_to_json(s.dips)); x.set("visits", int64_to_json(s.visits)); x.set("name", JsonValue(s.name)); x.set("left_year", JsonValue(s.left_year));
        if (s.worlds.any()) x.set("worlds", new_worlds_to_json(s.worlds));
        all.push_back(std::move(x));
    }
    c.set("stars", std::move(all));
    return c;
}
inline StarWay star_way_from_json(const JsonValue& c) {
    StarWay w;
    const auto whole = [](const JsonValue& v, std::int64_t least, std::int64_t most) { const auto x = int64_from_json(v); if (x < least || x > most) throw std::runtime_error("invalid stars"); return x; };
    whole(c.require("version"), star_way_version, star_way_version);
    w.sail = static_cast<int>(whole(c.require("sail"), 0, sail_parts)); w.sail_own_kg = c.require("sail_own_kg").as_double(); w.sail_dock_kg = c.require("sail_dock_kg").as_double();
    w.stage = c.require("stage").as_string(); w.at = static_cast<int>(whole(c.require("at"), -1, stars_most)); w.to = static_cast<int>(whole(c.require("to"), -1, stars_most));
    w.left_s = c.require("left_s").as_double(); w.trip_ly = c.require("trip_ly").as_double(); w.trip_share = c.require("trip_share").as_double(); w.years = c.require("years").as_double(); w.stone_kg = c.require("stone_kg").as_double(); w.ours_left_year = c.require("ours_left_year").as_double();
    if (const JsonValue* v = c.find("ours")) w.ours = new_worlds_from_json(*v);
    for (const auto& x : c.require("stars").as_array()) {
        const auto& at = x.require("star").as_array();
        if (at.size() != 4 || w.stars.size() >= stars_most) throw std::runtime_error("invalid stars");
        StarPlace p;
        p.sector = {whole(at[0], -new_star_reach, new_star_reach), whole(at[1], -new_star_reach, new_star_reach), whole(at[2], -new_star_reach, new_star_reach)}; p.slot = static_cast<unsigned>(whole(at[3], 0, 1000000));
        p.dips = static_cast<int>(whole(x.require("dips"), 0, star_dips_most)); p.visits = static_cast<int>(whole(x.require("visits"), 0, 100000)); p.name = x.require("name").as_string(); p.left_year = x.require("left_year").as_double();
        if (const JsonValue* v = x.find("worlds")) p.worlds = new_worlds_from_json(*v);
        w.stars.push_back(std::move(p));
    }
    return w;
}

} // namespace detail

[[nodiscard]] inline JsonValue probe_save_data_to_json(const ProbeSaveData& data) {
    JsonValue object = JsonValue::make_object();
    object.set("probe", detail::probe_state_to_json(data.probe));
    object.set("integrity", detail::component_integrity_to_json(data.integrity));
    JsonValue static_bodies = JsonValue::make_array();
    for (const auto& body : data.static_bodies) {
        static_bodies.push_back(detail::static_body_to_json(body));
    }
    object.set("static_bodies", std::move(static_bodies));
    object.set(
        "planetary_body",
        data.planetary_body.has_value() ? detail::planetary_body_to_json(*data.planetary_body)
                                         : JsonValue());
    object.set("policy", data.policy.has_value() ? detail::policy_to_json(*data.policy) : JsonValue());
    object.set("selected_target_id", JsonValue(data.selected_target_id));
    object.set("last_completed_scan_target_id", JsonValue(data.last_completed_scan_target_id));
    object.set("bootstrap_resource_surveyed", JsonValue(data.bootstrap_resource_surveyed));
    object.set(
        "bootstrap_deposit_remaining_kg",
        data.bootstrap_deposit_remaining_kg.has_value()
            ? JsonValue(*data.bootstrap_deposit_remaining_kg)
            : JsonValue());
    object.set(
        "bootstrap_extracted_kg",
        data.bootstrap_extracted_kg.has_value() ? JsonValue(*data.bootstrap_extracted_kg) : JsonValue());
    JsonValue world_deposits = JsonValue::make_array();
    for (const auto& deposit : data.world_deposits) {
        JsonValue entry = JsonValue::make_object();
        entry.set("body_id", JsonValue(deposit.body_id));
        entry.set("material_id", JsonValue(deposit.material_id));
        entry.set("display_name", JsonValue(deposit.display_name));
        entry.set("remaining_kg", JsonValue(deposit.remaining_kg));
        entry.set("extracted_kg", JsonValue(deposit.extracted_kg));
        entry.set("extraction_kg_per_cycle", JsonValue(deposit.extraction_kg_per_cycle));
        entry.set("surveyed", JsonValue(deposit.surveyed));
        world_deposits.push_back(std::move(entry));
    }
    object.set("world_deposits", std::move(world_deposits));
    if (!data.opening_structures.empty()) {
        JsonValue structures = JsonValue::make_array();
        for (const auto& st : data.opening_structures) {
            JsonValue entry = JsonValue::make_object();
            entry.set("body_id", JsonValue(st.body_id));
            entry.set("kind", JsonValue(st.kind));
            entry.set("built_tick", detail::int64_to_json(st.built_tick));
            entry.set("capacity_kg", JsonValue(st.capacity_kg));
            JsonValue stored = JsonValue::make_object();
            for (const auto& [key, kg] : st.stored_material_kg) stored.set(key, JsonValue(kg));
            entry.set("stored_material_kg", std::move(stored));
            structures.push_back(std::move(entry));
        }
        object.set("opening_structures", std::move(structures));
    }
    if (!data.rock_readings.empty()) {
        JsonValue readings = JsonValue::make_array();
        for (const auto& r : data.rock_readings) {
            JsonValue e = JsonValue::make_object();
            e.set("rock", JsonValue(r.rock));
            e.set("tick", detail::int64_to_json(r.tick));
            e.set("bands", JsonValue(static_cast<double>(r.bands)));
            e.set("pixels", JsonValue(static_cast<double>(r.pixels)));
            readings.push_back(std::move(e));
        }
        object.set("rock_readings", std::move(readings));
    }
    if (!data.furnace_loads.empty()) {
        JsonValue loads = JsonValue::make_array();
        for (const auto& l : data.furnace_loads) {
            JsonValue e = JsonValue::make_object();
            e.set("outcrop_id", JsonValue(l.outcrop_id));
            e.set("rock_kg", JsonValue(l.rock_kg));
            e.set("load_tick", detail::int64_to_json(l.load_tick));
            if (l.taken_tick >= 0) e.set("taken_tick", detail::int64_to_json(l.taken_tick));
            if (l.by_tender) e.set("by_tender", JsonValue(true));
            if (l.collected_tick >= 0) e.set("collected_tick", detail::int64_to_json(l.collected_tick));
            loads.push_back(std::move(e));
        }
        object.set("furnace_v1", std::move(loads));
    }
    if (data.furnace_tender) {
        const auto& t = *data.furnace_tender;
        JsonValue e = JsonValue::make_object();
        e.set("built_tick", detail::int64_to_json(t.built_tick));
        e.set("outcrop_id", JsonValue(t.outcrop_id));
        e.set("dock_m", detail::vector3d_to_json(t.dock_m));
        e.set("via_m", detail::vector3d_to_json(t.via_m));
        e.set("stop_m", detail::vector3d_to_json(t.stop_m));
        e.set("state", JsonValue(t.state));
        e.set("working", JsonValue(t.working));
        e.set("battery_j", JsonValue(t.battery_j));
        e.set("cargo_kg", JsonValue(t.cargo_kg));
        e.set("job_ticks_left", detail::int64_to_json(t.job_ticks_left));
        e.set("status", JsonValue(t.status));
        if (!worker_orders_default(t.orders)) e.set("orders", detail::worker_orders_to_json(t.orders));
        if (!t.trail.empty()) e.set("trail_m", detail::worker_way_to_json(t.trail));
        object.set("furnace_tender_v1", std::move(e));
    }
    if (data.orbit) {
        const auto& o = *data.orbit;
        JsonValue e = JsonValue::make_object();
        const auto list = [](const auto& v) {JsonValue a = JsonValue::make_array(); for (const double x : v) a.push_back(JsonValue(x)); return a;};
        e.set("launch_tick", detail::int64_to_json(o.launch_tick));
        e.set("burn_gas_kg", JsonValue(o.burn_gas_kg)); e.set("burn_s", JsonValue(o.burn_s)); e.set("orbit_mps", JsonValue(o.orbit_mps));
        e.set("position_m", list(o.flight.position_m)); e.set("velocity_mps", list(o.flight.velocity_mps));
        e.set("attitude", list(o.flight.attitude)); e.set("rate_rps", list(o.flight.rate_rps));
        e.set("gas_kg", JsonValue(o.flight.gas_kg));
        e.set("scheme", JsonValue(std::string(flight_schemes[o.scheme].id)));
        e.set("stern_found", JsonValue(o.stern_found)); e.set("latched", JsonValue(o.latched));
        e.set("stern_gas_kg", JsonValue(o.stern_gas_kg));
        const auto& h = o.hauler;
        if (h.ordered || h.trips > 0 || h.state != "docked" || h.gas_kg > 0.0) {
            JsonValue c = JsonValue::make_object();
            c.set("state", JsonValue(h.state)); c.set("cargo", JsonValue(h.cargo));
            c.set("ordered", JsonValue(h.ordered)); c.set("keep_going", JsonValue(h.keep_going));
            c.set("gas_kg", JsonValue(h.gas_kg)); c.set("hold_kg", JsonValue(h.hold_kg)); c.set("bay_plate_kg", JsonValue(h.bay_plate_kg));
            c.set("jar_drawn_kg", JsonValue(h.jar_drawn_kg)); c.set("burned_kg", JsonValue(h.burned_kg));
            c.set("arrive_s", JsonValue(h.arrive_s)); c.set("trips", detail::int64_to_json(h.trips));
            if (h.rock_kg > 0.0) c.set("rock_kg", JsonValue(h.rock_kg));
            if (h.vented_kg > 0.0) c.set("vented_kg", JsonValue(h.vented_kg));
            e.set("hauler", std::move(c));
        }
        if (o.weld_s > 0.0) e.set("weld_s", JsonValue(o.weld_s));
        if (o.ship) {   // its gas is the probe's own
            JsonValue c = JsonValue::make_object();
            c.set("position_m", list(o.ship->position_m)); c.set("velocity_mps", list(o.ship->velocity_mps));
            c.set("attitude", list(o.ship->attitude)); c.set("rate_rps", list(o.ship->rate_rps));
            c.set("rock_found", JsonValue(o.rock_found));
            e.set("ship", std::move(c));
        }
        if (const auto& k = o.dock; k.working || k.print_s > 0.0) {
            JsonValue c = JsonValue::make_object();
            c.set("working", JsonValue(k.working)); c.set("print_s", JsonValue(k.print_s));
            c.set("pieces", detail::int64_to_json(k.pieces)); c.set("piece_s", JsonValue(k.piece_s));
            c.set("gas_kg", JsonValue(k.gas_kg)); c.set("iron_kg", JsonValue(k.iron_kg));
            c.set("given_gas_kg", JsonValue(k.given_gas_kg)); c.set("given_iron_kg", JsonValue(k.given_iron_kg));
            e.set("dock", std::move(c));
        }
        if (const auto& w = o.works; w.cost_iron_kg() > 0.0 || w.order > 0) {
            JsonValue c = JsonValue::make_object();
            c.set("making", JsonValue(w.making)); c.set("make_s", JsonValue(w.make_s));
            c.set("diggers", detail::int64_to_json(w.diggers)); c.set("order", detail::int64_to_json(static_cast<std::int64_t>(w.order)));
            c.set("surveying", JsonValue(w.surveying));
            c.set("paid_iron_kg", JsonValue(w.paid_iron_kg)); c.set("paid_gas_kg", JsonValue(w.paid_gas_kg));
            JsonValue seen = JsonValue::make_array(), probes = JsonValue::make_array();
            for (const bool s : w.seen) seen.push_back(JsonValue(s));
            for (const auto& p : w.probes) {
                JsonValue q = JsonValue::make_object();
                q.set("at", detail::int64_to_json(p.at)); q.set("to", detail::int64_to_json(p.to)); q.set("left_s", JsonValue(p.left_s));
                probes.push_back(std::move(q));
            }
            c.set("seen", std::move(seen)); c.set("probes", std::move(probes));
            if (!w.freighters.empty()) {
                JsonValue ships = JsonValue::make_array(), trips = JsonValue::make_array();
                for (const auto& f : w.freighters) {
                    JsonValue q = JsonValue::make_object();
                    q.set("bound", detail::int64_to_json(f.bound)); q.set("leg", detail::int64_to_json(static_cast<std::int64_t>(f.leg)));
                    q.set("body", detail::int64_to_json(f.body)); q.set("left_s", JsonValue(f.left_s));
                    ships.push_back(std::move(q));
                }
                for (const auto n : w.trips) trips.push_back(detail::int64_to_json(n));
                c.set("freighters", std::move(ships)); c.set("trips", std::move(trips)); c.set("engine", JsonValue(w.engine));
            }
            if (const auto& n = w.child; n.begun()) {
                JsonValue q = JsonValue::make_object();
                q.set("better", JsonValue(n.better)); q.set("task", JsonValue(n.task)); q.set("name", JsonValue(n.name));
                q.set("pieces", detail::int64_to_json(n.pieces)); q.set("piece_s", JsonValue(n.piece_s));
                q.set("awake", JsonValue(n.awake)); q.set("gone_s", JsonValue(n.gone_s)); q.set("version", detail::int64_to_json(n.version));
                c.set("successor", std::move(q));
            }
            if (const auto& f = w.family; !f.children.empty()) c.set("family", far_family_to_json(f));
            if (const auto& n = w.body; n.begun()) {
                JsonValue q = JsonValue::make_object();
                q.set("better", JsonValue(n.better)); q.set("task", JsonValue(n.task)); q.set("name", JsonValue(n.name)); q.set("version", detail::int64_to_json(n.version));
                c.set("body", std::move(q));
            }
            if (!w.designs.empty()) {
                JsonValue all = JsonValue::make_array();
                for (const auto& n : w.designs) {
                    JsonValue q = JsonValue::make_object();
                    q.set("name", JsonValue(n.name)); q.set("better", JsonValue(n.better)); q.set("from", detail::int64_to_json(n.from));
                    all.push_back(std::move(q));
                }
                c.set("designs", std::move(all));
            }
            if (const auto& f = w.factory; f.built) {
                JsonValue q = JsonValue::make_object(), routes = JsonValue::make_array();
                for (const int n : f.routes) routes.push_back(detail::int64_to_json(n));
                q.set("working", JsonValue(f.working)); q.set("diggers", detail::int64_to_json(f.diggers)); q.set("probes", detail::int64_to_json(f.probes));
                q.set("silos", detail::int64_to_json(w.silos)); q.set("silos_to_keep", detail::int64_to_json(f.silos));
                q.set("routes", std::move(routes));
                c.set("factory", std::move(q));
            }
            if (const auto& y = w.yard; !y.plain()) {
                // Each slot says which design fills it, so that other designs, and ships of other
                // families, can come later without a change to what is written here.
                JsonValue q = JsonValue::make_object(), ship = JsonValue::make_object(), parts = JsonValue::make_array();
                for (std::size_t i = 0; i < yard_modules; ++i) if (y.on[i]) {
                    JsonValue p = JsonValue::make_object();
                    p.set("slot", JsonValue(std::string(yard_plan[i].id))); p.set("design", JsonValue(static_cast<double>(yard_design)));
                    parts.push_back(std::move(p));
                }
                ship.set("family", JsonValue(std::string(yard_family))); ship.set("name", JsonValue(y.name)); ship.set("parts", std::move(parts));
                q.set("bot", JsonValue(y.bot)); q.set("ship", std::move(ship)); q.set("next", JsonValue(std::string(yard_id(y.next))));
                q.set("making", JsonValue(std::string(yard_id(y.making)))); q.set("make_s", JsonValue(y.make_s));
                const auto drawing = [](const ShipDrawing& d) {
                    JsonValue e = JsonValue::make_object(), body = JsonValue::make_array(), outside = JsonValue::make_array();
                    for (const auto& id : d.body) body.push_back(JsonValue(id));
                    for (const auto& f : d.outside) {
                        JsonValue p = JsonValue::make_object();
                        p.set("on", JsonValue(static_cast<double>(f.on))); p.set("row", JsonValue(static_cast<double>(f.row)));
                        p.set("side", JsonValue(std::string(drawing_sides[static_cast<std::size_t>(f.side)]))); p.set("part", JsonValue(f.part));
                        outside.push_back(std::move(p));
                    }
                    e.set("name", JsonValue(d.name)); e.set("size", JsonValue(d.size)); e.set("body", std::move(body)); e.set("outside", std::move(outside));
                    if (d.form != "line") e.set("form", JsonValue(d.form));
                    return e;
                };
                if (!y.drawings.empty()) {
                    JsonValue all = JsonValue::make_array();
                    for (const auto& d : y.drawings) all.push_back(drawing(d));
                    q.set("drawings", std::move(all));
                }
                const auto ship_of_own = [&drawing](const OwnShip& s) {
                    JsonValue e = JsonValue::make_object();
                    const auto list = [&e](const char* key, const auto& values) { JsonValue a = JsonValue::make_array(); for (const double v : values) a.push_back(JsonValue(v)); e.set(key, std::move(a)); };
                    const auto version = [](JsonValue& to, int major, int minor, double since_s) { to.set("major", JsonValue(static_cast<double>(major))); to.set("minor", JsonValue(static_cast<double>(minor))); to.set("since_s", JsonValue(since_s)); };
                    e.set("drawing", drawing(s.drawing)); list("position_m", s.at.position_m); list("velocity_mps", s.at.velocity_mps);
                    list("attitude", s.at.attitude); list("rate_rps", s.at.rate_rps);
                    e.set("gas_kg", JsonValue(s.at.gas_kg)); e.set("tow_s", JsonValue(s.tow_s)); e.set("best_s", JsonValue(s.best_s));
                    version(e, s.major, s.minor, s.since_s);
                    if (s.from) { list("from_m", s.from->position_m); list("from_attitude", s.from->attitude); }
                    if (!s.past.empty()) {
                        JsonValue past = JsonValue::make_array();
                        for (const auto& c : s.past) { JsonValue k = JsonValue::make_object(); k.set("drawing", drawing(c.drawing)); k.set("best_s", JsonValue(c.best_s)); version(k, c.major, c.minor, c.since_s); past.push_back(std::move(k)); }
                        e.set("past", std::move(past));
                    }
                    return e;
                };
                if (y.berth) {
                    JsonValue e = JsonValue::make_object();
                    e.set("drawing", drawing(y.berth->drawing)); e.set("done_s", JsonValue(y.berth->done_s));
                    if (y.berth->was) e.set("was", ship_of_own(*y.berth->was));
                    q.set("berth", std::move(e));
                }
                if (y.swarm) {
                    const auto& s = *y.swarm;
                    JsonValue e = JsonValue::make_object();
                    e.set("drawing", drawing(s.drawing)); e.set("count", JsonValue(static_cast<double>(s.count))); e.set("done_s", JsonValue(s.done_s)); e.set("gas_kg", JsonValue(s.gas_kg));
                    e.set("stage", JsonValue(s.stage)); e.set("tilt_deg", JsonValue(s.tilt_deg)); e.set("age_s", JsonValue(s.age_s)); e.set("left_s", JsonValue(s.left_s));
                    q.set("swarm", std::move(e));
                }
                if (y.lent_kg > 0.0) q.set("lent_kg", JsonValue(y.lent_kg));
                if (!y.ships.empty()) {
                    JsonValue all = JsonValue::make_array();
                    for (const auto& s : y.ships) all.push_back(ship_of_own(s));
                    q.set("ships", std::move(all));
                }
                if (std::any_of(y.practice.begin(), y.practice.end(), [](double p) { return p > 0.0; })) {
                    JsonValue e = JsonValue::make_object();
                    for (std::size_t i = 0; i < drawing_part_count; ++i) if (y.practice[i] > 0.0) e.set(std::string(drawing_parts[i].id), JsonValue(y.practice[i]));
                    q.set("practice", std::move(e));
                }
                if (!y.ships.empty() || y.tanked_kg > 0.0) q.set("tanked_kg", JsonValue(y.tanked_kg));
                c.set("yard", std::move(q));
            }
            if (const auto& n = w.center; n.level > 0) {
                JsonValue q = JsonValue::make_object(), done = JsonValue::make_array();
                for (const int k : n.done) done.push_back(detail::int64_to_json(k));
                q.set("level", detail::int64_to_json(n.level)); q.set("done", std::move(done)); q.set("study", detail::int64_to_json(n.study));
                q.set("study_s", JsonValue(n.study_s)); q.set("keeps", JsonValue(n.keeps));
                c.set("center", std::move(q));
            }
            if (const auto& l = w.list; !l.plain()) {
                JsonValue q = JsonValue::make_object(), all = JsonValue::make_array();
                for (const auto& x : l.what) all.push_back(JsonValue(x));
                q.set("what", std::move(all)); q.set("working", JsonValue(l.working));
                c.set("build_list", std::move(q));
            }
            if (const auto& t = w.station; t.out() > 0) {
                JsonValue q = JsonValue::make_object(), all = JsonValue::make_array();
                for (const int k : t.modules) all.push_back(JsonValue(std::string(station_kinds[static_cast<std::size_t>(k)])));
                q.set("modules", std::move(all));
                if (t.adrift >= 0) { q.set("adrift", JsonValue(std::string(station_kinds[static_cast<std::size_t>(t.adrift)]))); q.set("tow_s", JsonValue(t.tow_s)); }
                if (t.foundry_kg > 0.0) q.set("foundry_kg", JsonValue(t.foundry_kg));
                if (t.count(4) > 0) {
                    JsonValue sun = JsonValue::make_object();
                    sun.set("collectors", detail::int64_to_json(t.collectors)); sun.set("spin_s", JsonValue(t.spin_s));
                    sun.set("spinning", JsonValue(t.spinning)); sun.set("light", JsonValue(std::string(light_jobs[static_cast<std::size_t>(t.light)])));
                    if (const auto& flock = t.swarm; flock.out() > 0) {
                        JsonValue far = JsonValue::make_object(), yards = JsonValue::make_array();
                        for (const auto& y : flock.yards) {
                            JsonValue e = JsonValue::make_object();
                            e.set("stone", JsonValue(std::string(y.at().id))); e.set("way_s", JsonValue(y.way_s)); e.set("yards_kg", JsonValue(y.yards_kg));
                            e.set("mirrors_kg", JsonValue(y.mirrors_kg)); e.set("copying", JsonValue(y.copying));
                            if (y.fins_kg > 0.0 || y.finning) { e.set("fins_kg", JsonValue(y.fins_kg)); e.set("finning", JsonValue(y.finning)); }
                            if (y.lens_kg > 0.0) e.set("lens_kg", JsonValue(y.lens_kg));
                            yards.push_back(std::move(e));
                        }
                        far.set("seed", JsonValue(flock.seed)); far.set("yards", std::move(yards));
                        if (flock.lens_paid() > 0) { far.set("lens", detail::int64_to_json(flock.lens)); far.set("lens_s", JsonValue(flock.lens_s)); }
                        sun.set("swarm", std::move(far));
                    }
                    if (const auto& y = t.great; y.out() > 0) {
                        JsonValue great = JsonValue::make_object(), ships = JsonValue::make_array();
                        for (const auto& s : y.ships) {
                            JsonValue e = JsonValue::make_object(), built = JsonValue::make_array(), orders = JsonValue::make_array();
                            for (const int k : s.built) built.push_back(JsonValue(k < 0 ? std::string() : std::string(great_kinds[static_cast<std::size_t>(k)].id)));
                            for (const auto& o : s.orders) {
                                JsonValue one = JsonValue::make_object();
                                one.set("at", detail::int64_to_json(o.at)); one.set("kind", JsonValue(std::string(great_kinds[static_cast<std::size_t>(o.kind)].id)));
                                orders.push_back(std::move(one));
                            }
                            e.set("form", JsonValue(std::string(great_forms[static_cast<std::size_t>(s.form)].id))); e.set("way_s", JsonValue(s.way_s));
                            if (s.visited) e.set("visited", JsonValue(true));
                            if (s.landed) e.set("landed", JsonValue(true));
                            if (s.sailed) e.set("sailed", JsonValue(true));
                            e.set("built", std::move(built)); e.set("orders", std::move(orders)); e.set("work", JsonValue(s.work));
                            e.set("name", JsonValue(s.name)); e.set("home_s", JsonValue(s.home_s));
                            ships.push_back(std::move(e));
                        }
                        great.set("heart", JsonValue(y.heart)); great.set("ships", std::move(ships));
                        if (y.away >= 0) great.set("away", detail::int64_to_json(y.away));
                        sun.set("great", std::move(great));
                    }
                    q.set("sun", std::move(sun));
                }
                c.set("station", std::move(q));
            }
            if (w.hauled_heavy_kg > 0.0) c.set("hauled_heavy_kg", JsonValue(w.hauled_heavy_kg));
            if (std::any_of(w.spots.begin(), w.spots.end(), [](const auto& s) { return way_set(s.at) || way_set(s.spot); })) {
                JsonValue spots = JsonValue::make_array();
                for (const auto& s : w.spots) for (const auto& way : {s.at, s.spot}) for (const double x : way) spots.push_back(JsonValue(x));
                c.set("spots", std::move(spots));
            }
            e.set("works", std::move(c));
        }
        if (o.legacy) {
            JsonValue c = JsonValue::make_object();
            c.set("position_m", list(o.legacy->at.position_m)); c.set("attitude", list(o.legacy->at.attitude));
            c.set("gas_kg", JsonValue(o.legacy->gas_kg)); c.set("digs", JsonValue(o.legacy->digs));
            if (o.legacy->first) c.set("first", JsonValue(true));
            e.set("legacy", std::move(c));
        }
        if (const auto& v = o.voyage; v.any()) {
            JsonValue c = JsonValue::make_object(), been = JsonValue::make_array(), dug = JsonValue::make_array();
            c.set("at", detail::int64_to_json(v.at)); c.set("to", detail::int64_to_json(v.to)); c.set("left_s", JsonValue(v.left_s));
            c.set("road", list(v.road)); c.set("side", list(v.side)); c.set("reached", JsonValue(v.reached)); c.set("relief_s", JsonValue(v.relief_s));
            for (const bool b : v.been) been.push_back(JsonValue(b));
            for (const double kg : v.dug_kg) dug.push_back(JsonValue(kg));
            c.set("been", std::move(been)); c.set("dug_kg", std::move(dug));
            e.set("voyage", std::move(c));
        }
        if (const auto& w = o.world; w.any()) {
            JsonValue c = JsonValue::make_object(), notes = JsonValue::make_array(), readings = JsonValue::make_array(), seasons = JsonValue::make_array();
            c.set("light_s", JsonValue(w.light_s)); c.set("stage", JsonValue(w.stage)); c.set("left_s", JsonValue(w.left_s));
            c.set("lander", JsonValue(w.lander)); c.set("fall_s", JsonValue(w.fall_s)); c.set("crossings", detail::int64_to_json(w.crossings));
            c.set("paid_own_kg", JsonValue(w.paid_own_kg)); c.set("paid_dock_kg", JsonValue(w.paid_dock_kg)); c.set("name", JsonValue(w.name));
            c.set("rover", list(std::array<double, 3>{w.rover.x, w.rover.z, w.rover.yaw})); c.set("lamp", JsonValue(w.rover.lamp));
            for (const auto& n : w.notes) for (const double s : {n.look_s, n.habit_s, n.cold_s}) notes.push_back(JsonValue(s));
            for (const double r : w.readings) readings.push_back(JsonValue(r));
            for (const bool b : w.seasons) seasons.push_back(JsonValue(b));
            c.set("notes", std::move(notes)); c.set("readings", std::move(readings)); c.set("seasons", std::move(seasons));
            if (w.met()) {
                JsonValue m = JsonValue::make_object(), answers = JsonValue::make_array(), asked = JsonValue::make_array(), made = JsonValue::make_array();
                for (const auto& n : w.notes) answers.push_back(JsonValue(n.answer_s));
                for (const bool b : w.asked) asked.push_back(JsonValue(b));
                for (const double s : w.made_s) made.push_back(JsonValue(s));
                m.set("answers", std::move(answers)); m.set("asked", std::move(asked)); m.set("made", std::move(made)); m.set("wear", JsonValue(w.wear));
                m.set("own_kg", JsonValue(w.idea_own_kg)); m.set("dock_kg", JsonValue(w.idea_dock_kg));
                if (w.bodied()) {
                    JsonValue b = JsonValue::make_object(), want = JsonValue::make_array(), work = JsonValue::make_array(), kin = JsonValue::make_array();
                    for (const bool x : w.body_asked) want.push_back(JsonValue(x));
                    for (const double x : w.body_s) work.push_back(JsonValue(x));
                    for (const double x : w.kin) kin.push_back(JsonValue(x));
                    b.set("asked", std::move(want)); b.set("made", std::move(work)); b.set("kin", std::move(kin)); b.set("in", detail::int64_to_json(w.body.kind));
                    if (w.in_body()) b.set("at", list(std::array<double, 5>{w.body.x, w.body.y, w.body.z, w.body.yaw, w.body.whole}));
                    m.set("bodies", std::move(b));
                }
                c.set("met", std::move(m));
            }
            e.set("world", std::move(c));
        }
        if (const auto& w = o.wrecks; w.any()) {
            JsonValue c = JsonValue::make_object(), look = JsonValue::make_object(), answered = JsonValue::make_array();
            for (std::size_t i = 0; i < wreck_trace_count; ++i) {
                if (w.look_s[i] > 0.0) look.set(std::string(wreck_traces[i].id), JsonValue(w.look_s[i]));
                if (w.answered[i]) answered.push_back(JsonValue(std::string(wreck_traces[i].id)));
            }
            c.set("look_s", std::move(look)); c.set("answered", std::move(answered));
            if (const auto& r = w.ring; r.asked) {
                JsonValue q = JsonValue::make_object();
                q.set("own_kg", JsonValue(r.own_kg)); q.set("dock_kg", JsonValue(r.dock_kg)); q.set("made_s", JsonValue(r.made_s));
                q.set("temp_k", JsonValue(r.temp_k)); q.set("dropped", JsonValue(r.dropped)); q.set("held_s", JsonValue(r.held_s));
                c.set("ring", std::move(q));
            }
            e.set("wrecks", std::move(c));
        }
        if (const auto& n = o.worlds; n.any()) {
            e.set("new_worlds", detail::new_worlds_to_json(n));
        }
        if (o.stars.any()) e.set("stars", detail::star_way_to_json(o.stars));
        object.set("orbit_v1", std::move(e));
    }
    if (data.flyer) {
        const auto& f = *data.flyer;
        JsonValue e = JsonValue::make_object();
        e.set("built_tick", detail::int64_to_json(f.built_tick));
        e.set("pad_m", detail::vector3d_to_json(f.pad_m));
        e.set("velocity_mps", detail::vector3d_to_json(f.velocity_mps));
        e.set("gas_kg", JsonValue(f.gas_kg));
        e.set("jar_drawn_kg", JsonValue(f.jar_drawn_kg));
        e.set("state", JsonValue(f.state));
        e.set("row", detail::int64_to_json(static_cast<std::int64_t>(f.row)));
        e.set("ordered", JsonValue(f.ordered));
        e.set("status", JsonValue(f.status));
        object.set("flyer_v1", std::move(e));
    }
    if (!data.salvage.empty()) {
        JsonValue e = JsonValue::make_object(), taken = JsonValue::make_object(), melts = JsonValue::make_array(), parts = JsonValue::make_object();
        for (const auto& [id, kg] : data.salvage.taken_kg) taken.set(id, JsonValue(kg));
        for (const auto& m : data.salvage.melts) {
            JsonValue x = JsonValue::make_object();
            x.set("kg", JsonValue(m.kg));
            x.set("load_tick", detail::int64_to_json(m.load_tick));
            if (m.taken_tick >= 0) x.set("taken_tick", detail::int64_to_json(m.taken_tick));
            melts.push_back(std::move(x));
        }
        for (const auto& [id, tick] : data.salvage.parts) parts.set(id, detail::int64_to_json(tick));
        e.set("taken_kg", std::move(taken));
        e.set("melts", std::move(melts));
        e.set("parts", std::move(parts));
        object.set("salvage_v1", std::move(e));
    }
    if (!data.lab_program.empty()) {
        const auto& p = data.lab_program;
        JsonValue e = JsonValue::make_object(), tests = JsonValue::make_array(), kept = JsonValue::make_array();
        for (const auto& id : p.tests) tests.push_back(JsonValue(id));
        for (const auto& lot : p.kept) kept.push_back(JsonValue(lot));
        e.set("working", JsonValue(p.working));
        e.set("tests", std::move(tests));
        e.set("kept", std::move(kept));
        e.set("last_tick", detail::int64_to_json(p.last_tick));
        e.set("reports", detail::int64_to_json(p.reports));
        if (p.cut) e.set("cut", JsonValue(true));
        if (p.fetch) e.set("fetch", JsonValue(true));
        if (p.project) {
            JsonValue want = JsonValue::make_object(), jobs = JsonValue::make_array(), spare = JsonValue::make_array();
            for (const auto& job : p.jobs) {
                JsonValue j = JsonValue::make_object();
                j.set("lot", JsonValue(job.lot));
                j.set("test", JsonValue(job.test));
                jobs.push_back(std::move(j));
            }
            for (const auto& lot : p.spare) spare.push_back(JsonValue(lot));
            want.set("jobs", std::move(jobs));
            want.set("spare", std::move(spare));
            e.set("project", std::move(want));
        }
        object.set("lab_program_v1", std::move(e));
    }
    if (!data.recycler.empty()) {
        JsonValue e = JsonValue::make_object(), queue = JsonValue::make_array(), taken = JsonValue::make_array();
        for (const auto& lot : data.recycler.queue) queue.push_back(JsonValue(lot));
        for (const auto& t : data.recycler.taken) {
            JsonValue r = JsonValue::make_object();
            r.set("lot", JsonValue(t.lot));
            r.set("kg", JsonValue(t.kg));
            r.set("tick", detail::int64_to_json(t.tick));
            taken.push_back(std::move(r));
        }
        e.set("automatic", JsonValue(data.recycler.automatic));
        e.set("queue", std::move(queue));
        e.set("lot", JsonValue(data.recycler.lot));
        e.set("done_j", JsonValue(data.recycler.done_j));
        e.set("taken", std::move(taken));
        object.set("recycler_v1", std::move(e));
    }
    if (!data.neighbour.empty()) {
        const auto& n = data.neighbour;
        JsonValue e = JsonValue::make_object(), taught = JsonValue::make_array(), proofs = JsonValue::make_object(),
            received = JsonValue::make_object(), taken = JsonValue::make_array(), outbox = JsonValue::make_array();
        for (const auto& id : n.taught) taught.push_back(JsonValue(id));
        for (const auto& [rock, known] : n.proofs) {
            JsonValue list = JsonValue::make_array();
            for (const auto& proof : known) list.push_back(JsonValue(proof));
            proofs.set(rock, std::move(list));
        }
        for (const auto& [key, kg] : n.received_kg) received.set(key, JsonValue(kg));
        for (const auto& id : n.taken) taken.push_back(JsonValue(id));
        for (const auto& p : n.outbox) {
            JsonValue r = JsonValue::make_object();
            r.set("id", JsonValue(p.id));
            r.set("to", JsonValue(p.to));
            r.set("key", JsonValue(p.key));
            r.set("kg", JsonValue(p.kg));
            r.set("refused", JsonValue(p.refused));
            r.set("told", JsonValue(p.told));
            outbox.push_back(std::move(r));
        }
        e.set("taught", std::move(taught));
        e.set("proofs", std::move(proofs));
        e.set("received_kg", std::move(received));
        e.set("taken", std::move(taken));
        e.set("outbox", std::move(outbox));
        if (n.lent_s > 0.0) e.set("lent_s", JsonValue(n.lent_s));
        object.set("neighbour_v1", std::move(e));
    }
    if (!data.opening_upgrades.empty()) {
        JsonValue upgrades = JsonValue::make_array();
        for (const auto& u : data.opening_upgrades) upgrades.push_back(JsonValue(u));
        object.set("opening_upgrades", std::move(upgrades));
    }
    if (!data.bulk_degas_batches.empty()) {
        JsonValue batches = JsonValue::make_array();
        for (const auto& b : data.bulk_degas_batches) {
            JsonValue e = JsonValue::make_object();
            e.set("outcrop_id", JsonValue(b.outcrop_id));
            e.set("rock_kg", JsonValue(b.rock_kg));
            e.set("gas_kg", JsonValue(b.gas_kg));
            e.set("energy_j", JsonValue(b.energy_j));
            e.set("start_tick", detail::int64_to_json(b.start_tick));
            e.set("end_tick", detail::int64_to_json(b.end_tick));
            batches.push_back(std::move(e));
        }
        object.set("bulk_degas_v1", std::move(batches));
    }
    if (!data.hop_flights.empty()) {
        JsonValue hops = JsonValue::make_array();
        for (const auto& h : data.hop_flights) {
            JsonValue e = JsonValue::make_object();
            e.set("start_tick", detail::int64_to_json(h.start_tick));
            e.set("end_tick", detail::int64_to_json(h.end_tick));
            e.set("direction", JsonValue(static_cast<double>(h.direction)));
            e.set("from_x", JsonValue(h.from_x));
            e.set("distance_m", JsonValue(h.distance_m));
            e.set("gas_kg", JsonValue(h.gas_kg));
            e.set("aborted", JsonValue(h.aborted));
            e.set("landing_speed_mps", JsonValue(h.landing_speed_mps));
            // Additive: absent means a hop along the drive line, as before.
            if (h.from_y != 0 || h.heading_deg != 0) {
                e.set("from_y", JsonValue(h.from_y));
                e.set("heading_deg", JsonValue(h.heading_deg));
            }
            hops.push_back(std::move(e));
        }
        object.set("hop_flights_v1", std::move(hops));
    }
    if (!data.flight_core_strips.empty()) {
        JsonValue cuts = JsonValue::make_array();
        for (const auto& r : data.flight_core_strips) {
            JsonValue e = JsonValue::make_object();
            e.set("section_id", JsonValue(r.section_id));
            e.set("start_tick", detail::int64_to_json(r.start_tick));
            e.set("end_tick", detail::int64_to_json(r.end_tick));
            cuts.push_back(std::move(e));
        }
        object.set("flight_core_v1", std::move(cuts));
    }
    if (!data.worker_bots.empty()) {
        JsonValue bots = JsonValue::make_array();
        for (const auto& b : data.worker_bots) {
            JsonValue entry = JsonValue::make_object();
            entry.set("body_id", JsonValue(b.body_id));
            entry.set("kind", JsonValue(b.kind));
            entry.set("built_tick", detail::int64_to_json(b.built_tick));
            entry.set("drill_bit_lot", JsonValue(b.drill_bit_lot));
            entry.set("drill_bit_kg", JsonValue(b.drill_bit_kg));
            entry.set("outcrop_id", JsonValue(b.outcrop_id));
            entry.set("cache_id", JsonValue(b.cache_id));
            entry.set("dock_m", detail::vector3d_to_json(b.dock_m));
            entry.set("cache_point_m", detail::vector3d_to_json(b.cache_point_m));
            entry.set("outcrop_point_m", detail::vector3d_to_json(b.outcrop_point_m));
            entry.set("state", JsonValue(b.state));
            entry.set("working", JsonValue(b.working));
            entry.set("battery_j", JsonValue(b.battery_j));
            entry.set("cargo_kg", JsonValue(b.cargo_kg));
            entry.set("job_ticks_left", detail::int64_to_json(b.job_ticks_left));
            entry.set("status", JsonValue(b.status));
            if (b.kind == "surveyor") {
                entry.set("site_m", detail::vector3d_to_json(b.site_m));
                entry.set("site_radius_m", JsonValue(b.site_radius_m));
            }
            if (!worker_orders_default(b.orders)) entry.set("orders", detail::worker_orders_to_json(b.orders));
            if (!b.trail.empty()) entry.set("trail_m", detail::worker_way_to_json(b.trail));
            if (!b.via_m.empty()) {
                entry.set("via_m", detail::worker_way_to_json(b.via_m));
                entry.set("route_s_m", JsonValue(b.route_s_m));
            }
            if (!b.next_rock.empty()) entry.set("next_rock", JsonValue(b.next_rock));
            if (!b.giving_way_to.empty()) entry.set("giving_way_to", JsonValue(b.giving_way_to));
            bots.push_back(std::move(entry));
        }
        object.set("worker_bots", std::move(bots));
    }
    if (!worker_team_empty(data.mining_team)) {
        const auto& t = data.mining_team;
        JsonValue e = JsonValue::make_object(), members = JsonValue::make_array(), want = JsonValue::make_object(), routes = JsonValue::make_object();
        for (const auto& id : t.members) members.push_back(JsonValue(id));
        for (const auto& [id, kg] : t.want) want.set(id, JsonValue(kg));
        for (const auto& [id, ways] : t.routes) {
            JsonValue list = JsonValue::make_array();
            for (const auto& r : ways) list.push_back(detail::worker_way_to_json(r.way));
            routes.set(id, std::move(list));
        }
        e.set("working", JsonValue(t.working)); e.set("members", std::move(members));
        if (!t.full.empty()) {
            JsonValue full = JsonValue::make_array();
            for (const auto& id : t.full) full.push_back(JsonValue(id));
            e.set("full", std::move(full));
        }
        e.set("want", std::move(want)); e.set("routes", std::move(routes));
        object.set("mining_team_v1", std::move(e));
    }
    if (!data.specimen_provenance.empty()) {
        JsonValue receipts = JsonValue::make_array();
        for (const auto& r : data.specimen_provenance) {
            JsonValue e = JsonValue::make_object();
            e.set("lot_id", JsonValue(r.lot_id));
            e.set("source_body_id", JsonValue(r.source_body_id));
            e.set("collection_position_m", detail::vector3d_to_json(r.collection_position_m));
            e.set("grasp_tick", detail::int64_to_json(r.grasp_tick));
            e.set("delivery_tick", detail::int64_to_json(r.delivery_tick));
            e.set("arm", JsonValue(static_cast<double>(r.arm)));
            e.set("collected_mass_kg", JsonValue(r.collected_mass_kg));
            if (r.source_radius_m) e.set("source_radius_m",JsonValue(*r.source_radius_m));
            if (r.optical_inspection_tick) e.set("optical_inspection_tick",detail::int64_to_json(*r.optical_inspection_tick));
            if (r.optical_inspected_mass_kg) e.set("optical_inspected_mass_kg",JsonValue(*r.optical_inspected_mass_kg));
            if (r.mechanical_model_version) {
                e.set("mechanical_model_version",JsonValue(static_cast<double>(r.mechanical_model_version)));
                JsonValue trials = JsonValue::make_array();
                for (const auto& t : r.crush_trials) {
                    JsonValue trial = JsonValue::make_object();
                    trial.set("tick",detail::int64_to_json(t.tick));
                    trial.set("force_n",JsonValue(t.force_n));
                    trial.set("fractured",JsonValue(t.fractured));
                    trials.push_back(std::move(trial));
                }
                e.set("crush_trials",std::move(trials));
            }
            if (r.fragment_screen_install_tick) e.set("fragment_screen_install_v1",detail::int64_to_json(*r.fragment_screen_install_tick));
            if (r.xrf_install_tick) e.set("xrf_install_v1",detail::int64_to_json(*r.xrf_install_tick));
            if (r.drop_test_tick) e.set("drop_test_v1",detail::int64_to_json(*r.drop_test_tick));
            if (r.outgas_test_tick) e.set("outgas_test_v1",detail::int64_to_json(*r.outgas_test_tick));
            if (r.gas_capture) {
                JsonValue v=JsonValue::make_object();
                v.set("start_tick",detail::int64_to_json(r.gas_capture->start_tick));
                v.set("end_tick",detail::int64_to_json(r.gas_capture->end_tick));
                v.set("energy_j",JsonValue(r.gas_capture->energy_j));
                v.set("measurement",JsonValue(r.gas_capture->measurement));
                e.set("gas_capture_v1",std::move(v));
            }
            if (r.vibration_install_tick) e.set("vibration_install_v1",detail::int64_to_json(*r.vibration_install_tick));
            if (r.tap_test_tick) e.set("tap_test_v1",detail::int64_to_json(*r.tap_test_tick));
            if (r.reaction_test_tick) e.set("reaction_test_v1",detail::int64_to_json(*r.reaction_test_tick));
            if (r.xrf_calibration_tick) e.set("xrf_calibration_v1",detail::int64_to_json(*r.xrf_calibration_tick));
            if (r.xrf_scan_tick) {
                JsonValue v=JsonValue::make_object();
                v.set("tick",detail::int64_to_json(*r.xrf_scan_tick));
                v.set("scope",JsonValue(std::string(r.xrf_scan_fragments?"fragments":"intact")));
                e.set(r.xrf_scan_model_version==2?"xrf_scan_v2":"xrf_scan_v1",std::move(v));
            }
            if (r.fragment_screen) {
                JsonValue v=JsonValue::make_object();
                v.set("tick",detail::int64_to_json(r.fragment_screen->tick));
                v.set("feed_kg",JsonValue(r.fragment_screen->feed_kg));
                v.set("fine_kg",JsonValue(r.fragment_screen->fine_kg));
                e.set("fragment_screen_v1",std::move(v));
            }
            for (std::size_t i=0;i<2;++i) if (r.fraction_electrical[i]) {
                const auto& f=*r.fraction_electrical[i];
                JsonValue v=JsonValue::make_object();
                v.set("tick",detail::int64_to_json(f.tick));
                v.set("resistance_ohm",JsonValue(f.resistance_ohm));
                e.set(i==0?"fine_electrical_v1":"coarse_electrical_v1",std::move(v));
            }
            for (std::size_t i=0;i<2;++i) if (r.fraction_thermal[i]) {
                const auto& f=*r.fraction_thermal[i];
                JsonValue v=JsonValue::make_object();
                v.set("tick",detail::int64_to_json(f.tick));
                v.set("rise_k",JsonValue(f.rise_k));
                e.set(i==0?"fine_thermal_v1":"coarse_thermal_v1",std::move(v));
            }
            for (std::size_t i=0;i<2;++i) if (r.fraction_compact_tick[i])
                e.set(i==0?"fine_compact_v1":"coarse_compact_v1",detail::int64_to_json(*r.fraction_compact_tick[i]));
            for (std::size_t i=0;i<2;++i) if (r.coupon_electrical[i]) {
                const auto& f=*r.coupon_electrical[i];
                JsonValue v=JsonValue::make_object();
                v.set("tick",detail::int64_to_json(f.tick));
                v.set("resistance_ohm",JsonValue(f.resistance_ohm));
                e.set(i==0?"fine_coupon_electrical_v1":"coarse_coupon_electrical_v1",std::move(v));
            }
            if (r.electrical_tick) e.set("electrical_tick",detail::int64_to_json(*r.electrical_tick));
            if (r.electrical_resistance_ohm) e.set("electrical_resistance_ohm",JsonValue(*r.electrical_resistance_ohm));
            for (const auto& [key,stage]:std::array<std::pair<const char*,const std::optional<TrayStage>*>,7>{{
                {"drive_test_v1",&r.drive_test},{"drive_install_v1",&r.drive_install},
                {"thruster_form_v1",&r.thruster_form},{"thrust_test_v1",&r.thrust_test},{"thruster_install_v1",&r.thruster_install},
                {"metrology_install_v1",&r.metrology_install},{"metrology_measure_v1",&r.metrology_measure}}}) {
                if (!*stage) continue;
                const auto& m=**stage;
                JsonValue v=JsonValue::make_object();
                v.set("start_tick",detail::int64_to_json(m.start_tick));
                v.set("end_tick",detail::int64_to_json(m.end_tick));
                v.set("energy_j",JsonValue(m.energy_j));
                v.set("measurement",JsonValue(m.measurement));
                e.set(key,std::move(v));
            }
            if (!r.solar_stages.empty()) {
                JsonValue stages=JsonValue::make_array();
                for(const auto& s:r.solar_stages) {
                    JsonValue v=JsonValue::make_object();
                    v.set("start_tick",detail::int64_to_json(s.start_tick));
                    v.set("end_tick",detail::int64_to_json(s.end_tick));
                    v.set("energy_j",JsonValue(s.energy_j));
                    v.set("measurement",JsonValue(s.measurement));
                    stages.push_back(std::move(v));
                }
                e.set("collector_v1",std::move(stages));
            }
            if (r.bias_pulse) {
                JsonValue v = JsonValue::make_object();
                v.set("model_version",JsonValue(1.0));
                v.set("tick",detail::int64_to_json(r.bias_pulse->tick));
                v.set("positive_current_microamp",JsonValue(r.bias_pulse->positive_current_microamp));
                v.set("negative_current_microamp",JsonValue(r.bias_pulse->negative_current_microamp));
                v.set("relaxation_millivolt",JsonValue(r.bias_pulse->relaxation_millivolt));
                e.set("electrochemical_bias_v1",std::move(v));
            }
            if (r.thermal_tick) e.set("thermal_tick",detail::int64_to_json(*r.thermal_tick));
            if (r.thermal_rise_millikelvin) e.set("thermal_rise_millikelvin",JsonValue(static_cast<double>(*r.thermal_rise_millikelvin)));
            if (r.phase_evidence) {
                const auto& phase = *r.phase_evidence;
                JsonValue v = JsonValue::make_object();
                v.set("start_tick",detail::int64_to_json(phase.start_tick));
                v.set("end_tick",detail::int64_to_json(phase.end_tick));
                v.set("melted",JsonValue(phase.melted));
                v.set("peak_k",JsonValue(phase.peak_k));
                v.set("input_j",JsonValue(phase.input_j));
                e.set("phase_v1",std::move(v));
            }
            if (r.cast_evidence) {
                const auto& c = *r.cast_evidence;
                JsonValue v = JsonValue::make_object();
                v.set("start_tick",detail::int64_to_json(c.start_tick));
                v.set("end_tick",detail::int64_to_json(c.end_tick));
                v.set("input_j",JsonValue(c.input_j));
                e.set("cast_v1",std::move(v));
            }
            if (r.refinement_evidence) {
                const auto& ref = *r.refinement_evidence;
                JsonValue v = JsonValue::make_object();
                v.set("start_tick",detail::int64_to_json(ref.cycle.start_tick));
                v.set("end_tick",detail::int64_to_json(ref.cycle.end_tick));
                v.set("heat_j",JsonValue(ref.cycle.input_j));
                v.set("separation_j",JsonValue(ref.separation_input_j));
                v.set("feed_target_kg",JsonValue(ref.balance.feed_target_kg));
                v.set("retained_target_kg",JsonValue(ref.balance.retained_target_kg));
                v.set("retained_impurity_kg",JsonValue(ref.balance.retained_impurity_kg));
                e.set("refinement_v1",std::move(v));
            }
            if (!r.tray_stages.empty()) {
                JsonValue stages = JsonValue::make_array();
                for (const auto& s : r.tray_stages) {
                    JsonValue v = JsonValue::make_object();
                    v.set("start_tick",detail::int64_to_json(s.start_tick));
                    v.set("end_tick",detail::int64_to_json(s.end_tick));
                    v.set("energy_j",JsonValue(s.energy_j));
                    v.set("measurement",JsonValue(s.measurement));
                    stages.push_back(std::move(v));
                }
                e.set("tray_v1",std::move(stages));
            }
            if (!r.lens_stages.empty()) {
                JsonValue stages = JsonValue::make_array();
                for (const auto& s : r.lens_stages) {
                    JsonValue v = JsonValue::make_object();
                    v.set("start_tick",detail::int64_to_json(s.start_tick));
                    v.set("end_tick",detail::int64_to_json(s.end_tick));
                    v.set("energy_j",JsonValue(s.energy_j));
                    v.set("measurement",JsonValue(s.measurement));
                    stages.push_back(std::move(v));
                }
                e.set("lens_v1",std::move(stages));
            }
            if (!r.filter_stages.empty()) {
                JsonValue stages = JsonValue::make_array();
                for (const auto& s : r.filter_stages) {
                    JsonValue v = JsonValue::make_object();
                    v.set("start_tick",detail::int64_to_json(s.start_tick));
                    v.set("end_tick",detail::int64_to_json(s.end_tick));
                    v.set("energy_j",JsonValue(s.energy_j));
                    v.set("measurement",JsonValue(s.measurement));
                    stages.push_back(std::move(v));
                }
                e.set("filter_v1",std::move(stages));
            }
            if (r.filter_coat) {
                JsonValue v = JsonValue::make_object();
                v.set("start_tick",detail::int64_to_json(r.filter_coat->start_tick));
                v.set("end_tick",detail::int64_to_json(r.filter_coat->end_tick));
                v.set("energy_j",JsonValue(r.filter_coat->energy_j));
                e.set("coat_v1",std::move(v));
            }
            if (!r.link_stages.empty()) {
                JsonValue stages=JsonValue::make_array();
                for (const auto& s:r.link_stages) {
                    JsonValue v=JsonValue::make_object();
                    v.set("start_tick",detail::int64_to_json(s.start_tick));
                    v.set("end_tick",detail::int64_to_json(s.end_tick));
                    v.set("energy_j",JsonValue(s.energy_j));
                    v.set("measurement",JsonValue(s.measurement));
                    stages.push_back(std::move(v));
                }
                e.set("electrical_component_v1",std::move(stages));
            }
            receipts.push_back(std::move(e));
        }
        object.set("specimen_provenance", std::move(receipts));
    }
    if (!data.experimental_cells.empty()) {
        JsonValue cells = JsonValue::make_array();
        for (const auto& c : data.experimental_cells) {
            JsonValue e = JsonValue::make_object();
            e.set("version",JsonValue(static_cast<double>(c.response_model)));
            e.set("lot",JsonValue(c.lot_id));
            JsonValue roles = JsonValue::make_array();
            for (const auto& name : c.role_lots) roles.push_back(JsonValue(name));
            e.set("roles",std::move(roles));
            e.set("assembled_tick",detail::int64_to_json(c.assembled_tick));
            e.set("measured_tick",detail::int64_to_json(c.measured_tick));
            e.set("last_tick",detail::int64_to_json(c.last_tick));
            e.set("cycles",JsonValue(static_cast<double>(c.cycles)));
            e.set("charged",JsonValue(c.charged));
            e.set("thermal_tested",JsonValue(c.thermal_tested));
            e.set("ocv_v",JsonValue(c.open_circuit_v));
            e.set("internal_ohm",JsonValue(c.internal_resistance_ohm));
            e.set("buffered_j",JsonValue(c.buffered_energy_j));
            e.set("charge_input_j",JsonValue(c.cumulative_charge_input_j));
            e.set("load_output_j",JsonValue(c.cumulative_load_output_j));
            e.set("peak_k",JsonValue(c.max_temperature_k));
            if (c.module_tick) {
                JsonValue m=JsonValue::make_object();
                m.set("conductor",JsonValue(c.conductor_lot));
                m.set("insulator",JsonValue(c.insulator_lot));
                m.set("manufactured_tick",detail::int64_to_json(c.module_tick));
                m.set("installed_tick",detail::int64_to_json(c.installed_tick));
                m.set("mass_kg",JsonValue(c.module_mass_kg));
                m.set("base_capacity_j",JsonValue(c.base_capacity_j));
                e.set("battery_module_v1",std::move(m));
            }
            cells.push_back(std::move(e));
        }
        object.set("experimental_cells_v1",std::move(cells));
    }
    object.set("port_manipulator_arm", detail::manipulator_arm_state_to_json(data.port_manipulator_arm));
    object.set(
        "starboard_manipulator_arm",
        detail::manipulator_arm_state_to_json(data.starboard_manipulator_arm));
    object.set(
        "restoration_objective_cycle",
        detail::restoration_objective_cycle_to_json(data.restoration_objective_cycle));
    object.set(
        "restoration_reward",
        detail::progression_reward_state_to_json(data.restoration_reward));
    object.set(
        "material_processing_job",
        detail::material_processing_job_status_to_json(data.material_processing_job));
    return object;
}

[[nodiscard]] inline ProbeSaveData probe_save_data_from_json(const JsonValue& value) {
    ProbeSaveData data;
    data.probe = detail::probe_state_from_json(value.require("probe"));
    // What the recycler took is put back on the shelf while the rest of the save is
    // checked: every ledger below then proves that the lot existed and weighed that
    // much. It is taken off again at the end.
    if (const JsonValue* e = value.find("recycler_v1")) {
        auto& r = data.recycler;
        r.automatic = e->require("automatic").as_bool();
        r.lot = e->require("lot").as_string();
        r.done_j = e->require("done_j").as_double();
        std::set<std::string> seen;
        for (const auto& q : e->require("queue").as_array()) {
            r.queue.push_back(q.as_string());
            if (r.queue.back().empty() || !seen.insert(r.queue.back()).second) throw std::runtime_error("invalid recycler queue");
        }
        auto& stock = data.probe.material_inventory_kg;
        std::int64_t last = 0;
        for (const auto& t : e->require("taken").as_array()) {
            RecycledLot x{t.require("lot").as_string(), t.require("kg").as_double(), detail::int64_from_json(t.require("tick"))};
            if (!std::isfinite(x.kg) || x.kg <= 0.0 || x.kg > recycler_max_lot_kg || x.tick < last || stock.contains(x.lot))
                throw std::runtime_error("invalid recycler ledger");
            last = x.tick;
            stock[x.lot] = x.kg;
            r.taken.push_back(std::move(x));
        }
    }
    data.integrity = detail::component_integrity_from_json(value.require("integrity"));
    for (const auto& body_value : value.require("static_bodies").as_array()) {
        data.static_bodies.push_back(detail::static_body_from_json(body_value));
    }
    // Additive v1 field (see ProbeSaveData's comment): absent entirely on a
    // save captured before this field existed, and null on any save (old or
    // new) with no planetary body registered -- both read back as nullopt.
    if (const JsonValue* planetary_value = value.find("planetary_body")) {
        if (!planetary_value->is_null()) {
            data.planetary_body = detail::planetary_body_from_json(*planetary_value);
        }
    }
    const JsonValue& policy_value = value.require("policy");
    if (!policy_value.is_null()) {
        data.policy = detail::policy_from_json(policy_value);
    }
    data.selected_target_id = value.require("selected_target_id").as_string();
    // Additive fields: older version-2 saves have neither. This is
    // deliberately not interpreted as proof a scan completed.
    if (const JsonValue* completed = value.find("last_completed_scan_target_id")) {
        data.last_completed_scan_target_id = completed->as_string();
    }
    if (const JsonValue* surveyed = value.find("bootstrap_resource_surveyed")) {
        data.bootstrap_resource_surveyed = surveyed->as_bool();
    }
    for (const auto& [key, target] :
         {std::pair<const char*, std::optional<double>*>{
              "bootstrap_deposit_remaining_kg", &data.bootstrap_deposit_remaining_kg},
          std::pair<const char*, std::optional<double>*>{
              "bootstrap_extracted_kg", &data.bootstrap_extracted_kg}}) {
        const JsonValue* field = value.find(key);
        if (field == nullptr || field->is_null()) {
            continue;  // older save: not recorded
        }
        const double kilograms = field->as_double();
        if (!std::isfinite(kilograms) || kilograms < 0.0) {
            throw std::runtime_error(std::string(key) + " must be finite and non-negative");
        }
        *target = kilograms;
    }
    if (const JsonValue* deposits = value.find("world_deposits")) {
        for (const auto& entry : deposits->as_array()) {
            WorldDepositSaveData deposit;
            deposit.body_id = entry.require("body_id").as_string();
            deposit.material_id = entry.require("material_id").as_string();
            deposit.display_name = entry.require("display_name").as_string();
            deposit.remaining_kg = entry.require("remaining_kg").as_double();
            deposit.extracted_kg = entry.require("extracted_kg").as_double();
            deposit.extraction_kg_per_cycle = entry.require("extraction_kg_per_cycle").as_double();
            deposit.surveyed = entry.require("surveyed").as_bool();
            if (deposit.body_id.empty() || deposit.material_id.empty()) {
                throw std::runtime_error("world deposit needs a body_id and a material_id");
            }
            if (!std::isfinite(deposit.remaining_kg) || deposit.remaining_kg < 0.0 ||
                !std::isfinite(deposit.extracted_kg) || deposit.extracted_kg < 0.0 ||
                !std::isfinite(deposit.extraction_kg_per_cycle) || deposit.extraction_kg_per_cycle <= 0.0) {
                throw std::runtime_error("world deposit " + deposit.body_id + " has an invalid amount");
            }
            for (const auto& earlier : data.world_deposits) {
                if (earlier.body_id == deposit.body_id) {
                    throw std::runtime_error("duplicate world deposit " + deposit.body_id);
                }
            }
            bool has_body = false;
            for (const auto& body : data.static_bodies) has_body = has_body || body.body_id == deposit.body_id;
            if (!has_body) {
                throw std::runtime_error("world deposit " + deposit.body_id + " has no saved body");
            }
            data.world_deposits.push_back(std::move(deposit));
        }
    }
    if (const JsonValue* readings = value.find("rock_readings")) {
        // Only the conditions are stored: the values follow from them, so none can be forged.
        for (const auto& e : readings->as_array()) {
            const auto rock = e.require("rock").as_string();
            const auto tick = detail::int64_from_json(e.require("tick"));
            const double bands = e.require("bands").as_double(), pixels = e.require("pixels").as_double();
            if (tick < 0 || !(bands >= 1 && bands <= 3) || bands != std::floor(bands) || !(pixels >= rock_light_min_px && pixels <= scan_max_px) || pixels != std::floor(pixels) ||
                std::none_of(data.world_deposits.begin(), data.world_deposits.end(), [&](const auto& d) { return d.body_id == rock; }) ||
                std::any_of(data.rock_readings.begin(), data.rock_readings.end(), [&](const auto& r) { return r.rock == rock; }))
                throw std::runtime_error("invalid rock reading");
            data.rock_readings.push_back(rock_light_reading_v1(rock, tick, static_cast<int>(bands), static_cast<int>(pixels)));
        }
    }
    if (const JsonValue* e = value.find("neighbour_v1")) {
        auto& n = data.neighbour;
        const auto cargo = [](const std::string& key) { return key == salvage_metal_lot || key == parcel_charge || parcel_dock(key) || (key.starts_with("bulk:") && key.size() > 5 && key.size() < 72); };
        for (const auto& id : e->require("taught").as_array())
            if (!lesson_known(id.as_string()) || !n.taught.insert(id.as_string()).second) throw std::runtime_error("invalid lesson");
        for (const auto& [rock, known] : e->require("proofs").as_object())
            for (const auto& proof : known.as_array())
                if (!n.proofs[rock].insert(proof.as_string()).second) throw std::runtime_error("invalid lesson");
        if (!rock_proofs_true(n.proofs) || n.taught.empty() != n.proofs.empty()) throw std::runtime_error("a lesson this world does not bear out");
        for (const auto& [key, kg] : e->require("received_kg").as_object()) {
            if (!cargo(key) || !std::isfinite(kg.as_double()) || kg.as_double() <= 0.0) throw std::runtime_error("invalid received material");
            n.received_kg[key] = kg.as_double();
        }
        for (const auto& id : e->require("taken").as_array()) {
            n.taken.push_back(id.as_string());
            if (!parcel_name_valid(n.taken.back()) || n.taken.size() > parcel_ids_kept) throw std::runtime_error("invalid parcel record");
        }
        if (const JsonValue* lent = e->find("lent_s")) n.lent_s = lent->as_double();
        if (!std::isfinite(n.lent_s) || n.lent_s < 0.0) throw std::runtime_error("invalid study time");
        std::set<std::string> sent;
        for (const auto& o : e->require("outbox").as_array()) {
            Parcel p{o.require("id").as_string(), o.require("to").as_string(), o.require("key").as_string(), o.require("kg").as_double(), o.require("refused").as_bool(), true};
            if (const JsonValue* told = o.find("told")) p.told = told->as_bool();
            if (!parcel_name_valid(p.id) || !parcel_name_valid(p.to) || !cargo(p.key) || !std::isfinite(p.kg) || p.kg < parcel_min_kg - 1e-9 ||
                p.kg > parcel_max_kg + 1e-9 || !sent.insert(p.id).second || sent.size() > parcel_most_waiting)
                throw std::runtime_error("invalid parcel");
            n.outbox.push_back(std::move(p));
        }
    }
    if (const JsonValue* upgrades = value.find("opening_upgrades")) {
        for (const auto& u : upgrades->as_array()) {
            const auto id = u.as_string();
            const bool ok = id == "cache-wall" || id == "insulated-lead" || id == "starboard-arm" || id == "wide-tray" || id == track_rollers_upgrade || id == "scan-mirror" || id == "fine-scan" || id == "strong-press" || id == "reaction-cell" || id == recycler_upgrade || id == sample_changer_upgrade || (id.starts_with("hard-faced-bit:") && id.size() > 15);
            if (!ok || std::find(data.opening_upgrades.begin(), data.opening_upgrades.end(), id) != data.opening_upgrades.end())
                throw std::runtime_error("invalid opening upgrade");
            data.opening_upgrades.push_back(id);
        }
    }
    if (const JsonValue* loads = value.find("furnace_v1")) {
        for (const auto& e : loads->as_array()) {
            SunFurnaceLoad l{e.require("outcrop_id").as_string(), e.require("rock_kg").as_double(),
                             detail::int64_from_json(e.require("load_tick")), -1};
            if (const JsonValue* taken = e.find("taken_tick")) {
                l.taken_tick = detail::int64_from_json(*taken);
                if (l.taken_tick < 0) throw std::runtime_error("invalid furnace load");
            }
            if (const JsonValue* by = e.find("by_tender")) l.by_tender = by->as_bool();
            if (const JsonValue* got = e.find("collected_tick")) {
                l.collected_tick = detail::int64_from_json(*got);
                if (l.collected_tick < 0) throw std::runtime_error("invalid furnace load");
            }
            // One load at a time, and none comes out before the light that fell could have baked it.
            if (!data.furnace_loads.empty() &&
                (data.furnace_loads.back().taken_tick < 0 || l.load_tick < data.furnace_loads.back().taken_tick))
                throw std::runtime_error("invalid furnace load");
            data.furnace_loads.push_back(std::move(l));
        }
    }
    if (const JsonValue* e = value.find("furnace_tender_v1")) {
        FurnaceTender t;
        t.built_tick = detail::int64_from_json(e->require("built_tick"));
        t.outcrop_id = e->require("outcrop_id").as_string();
        t.dock_m = detail::vector3d_from_json(e->require("dock_m"));
        t.via_m = detail::vector3d_from_json(e->require("via_m"));
        t.stop_m = detail::vector3d_from_json(e->require("stop_m"));
        t.state = e->require("state").as_string();
        t.working = e->require("working").as_bool();
        t.battery_j = e->require("battery_j").as_double();
        t.cargo_kg = e->require("cargo_kg").as_double();
        t.job_ticks_left = detail::int64_from_json(e->require("job_ticks_left"));
        t.status = e->require("status").as_string();
        if (const JsonValue* o = e->find("orders")) t.orders = detail::worker_orders_from_json(*o);
        if (const JsonValue* w = e->find("trail_m")) t.trail = detail::worker_way_from_json(*w);
        if (!furnace_tender_valid(t, tender_sled_cargo_kg)) throw std::runtime_error("invalid furnace tender");
        data.furnace_tender = std::move(t);
    }
    if (const JsonValue* e = value.find("orbit_v1")) {
        OrbitStay o;
        const auto from = [](const JsonValue& where, const char* key, auto& v) {
            const auto& a = where.require(key).as_array();
            if (a.size() != v.size()) throw std::runtime_error("invalid orbit");
            for (std::size_t i = 0; i < v.size(); ++i) v[i] = a[i].as_double();
        };
        const auto list = [&](const char* key, auto& v) {from(*e, key, v);};
        o.launch_tick = detail::int64_from_json(e->require("launch_tick"));
        o.burn_gas_kg = e->require("burn_gas_kg").as_double(); o.burn_s = e->require("burn_s").as_double(); o.orbit_mps = e->require("orbit_mps").as_double();
        list("position_m", o.flight.position_m); list("velocity_mps", o.flight.velocity_mps);
        list("attitude", o.flight.attitude); list("rate_rps", o.flight.rate_rps);
        o.flight.gas_kg = e->require("gas_kg").as_double();
        const auto scheme = e->require("scheme").as_string();
        o.scheme = flight_schemes.size();
        for (std::size_t i = 0; i < flight_schemes.size(); ++i) if (flight_schemes[i].id == scheme) o.scheme = i;
        o.stern_found = e->require("stern_found").as_bool(); o.latched = e->require("latched").as_bool();
        o.stern_gas_kg = e->require("stern_gas_kg").as_double();
        if (const JsonValue* c = e->find("hauler")) {
            auto& h = o.hauler;
            h.state = c->require("state").as_string(); h.cargo = c->require("cargo").as_string();
            h.ordered = c->require("ordered").as_bool(); h.keep_going = c->require("keep_going").as_bool();
            h.gas_kg = c->require("gas_kg").as_double(); h.hold_kg = c->require("hold_kg").as_double(); h.bay_plate_kg = c->require("bay_plate_kg").as_double();
            h.jar_drawn_kg = c->require("jar_drawn_kg").as_double(); h.burned_kg = c->require("burned_kg").as_double();
            h.arrive_s = c->require("arrive_s").as_double(); h.trips = detail::int64_from_json(c->require("trips"));
            if (const JsonValue* w = c->find("rock_kg")) h.rock_kg = w->as_double();
            if (const JsonValue* w = c->find("vented_kg")) h.vented_kg = w->as_double();
        }
        if (const JsonValue* w = e->find("weld_s")) o.weld_s = w->as_double();
        if (const JsonValue* c = e->find("ship")) {
            auto& s = o.ship.emplace();
            from(*c, "position_m", s.position_m); from(*c, "velocity_mps", s.velocity_mps);
            from(*c, "attitude", s.attitude); from(*c, "rate_rps", s.rate_rps);
            s.gas_kg = o.flight.gas_kg;
            o.rock_found = c->require("rock_found").as_bool();
        }
        if (const JsonValue* c = e->find("dock")) {
            auto& k = o.dock;
            k.working = c->require("working").as_bool(); k.print_s = c->require("print_s").as_double();
            const auto pieces = detail::int64_from_json(c->require("pieces"));
            if (pieces < 0 || pieces > dock_pieces) throw std::runtime_error("invalid dock");
            k.pieces = static_cast<int>(pieces); k.piece_s = c->require("piece_s").as_double();
            k.gas_kg = c->require("gas_kg").as_double(); k.iron_kg = c->require("iron_kg").as_double();
            k.given_gas_kg = c->require("given_gas_kg").as_double(); k.given_iron_kg = c->require("given_iron_kg").as_double();
        }
        if (const JsonValue* c = e->find("works")) {
            auto& w = o.works;
            const auto small = [](const JsonValue& v) {
                const auto n = detail::int64_from_json(v);
                if (n < -1 || n > 100) throw std::runtime_error("invalid dock works");
                return static_cast<int>(n);
            };
            w.making = c->require("making").as_string(); w.make_s = c->require("make_s").as_double();
            w.diggers = small(c->require("diggers"));
            const int order = small(c->require("order"));
            if (order < 0 || c->require("seen").as_array().size() != w.seen.size()) throw std::runtime_error("invalid dock works");
            w.order = static_cast<std::size_t>(order); w.surveying = c->require("surveying").as_bool();
            w.paid_iron_kg = c->require("paid_iron_kg").as_double(); w.paid_gas_kg = c->require("paid_gas_kg").as_double();
            for (std::size_t i = 0; i < w.seen.size(); ++i) w.seen[i] = c->require("seen").as_array()[i].as_bool();
            for (const auto& q : c->require("probes").as_array())
                w.probes.push_back({small(q.require("at")), small(q.require("to")), q.require("left_s").as_double()});
            if (const JsonValue* ships = c->find("freighters")) {
                for (const auto& q : ships->as_array())
                    w.freighters.push_back({small(q.require("bound")), static_cast<FreightLeg>(small(q.require("leg"))), small(q.require("body")), q.require("left_s").as_double()});
                const auto& trips = c->require("trips").as_array();
                if (trips.size() != w.trips.size()) throw std::runtime_error("invalid dock works");
                for (std::size_t i = 0; i < trips.size(); ++i) w.trips[i] = detail::int64_from_json(trips[i]);
                w.engine = c->require("engine").as_bool();
            }
            if (const JsonValue* q = c->find("successor")) {
                w.child = {q->require("better").as_string(), q->require("task").as_string(), q->require("name").as_string(), small(q->require("pieces")),
                    q->require("piece_s").as_double(), q->require("awake").as_bool(), q->require("gone_s").as_double()};
                if (const JsonValue* v = q->find("version")) w.child.version = small(*v);
                if (!w.child.begun()) throw std::runtime_error("invalid successor");
            }
            if (const JsonValue* q = c->find("family")) w.family = far_family_from_json(*q);
            else if (w.child.gone_s >= 0.0) far_leave(w.family, w.child.better, w.child.task, w.child.name, -1, -1);   // it left before anybody wrote home
            if (const JsonValue* q = c->find("body")) {
                w.body = {q->require("better").as_string(), q->require("task").as_string(), q->require("name").as_string(), successor_pieces, 0.0, true, -1.0};
                if (const JsonValue* v = q->find("version")) w.body.version = small(*v);
                if (!w.body.begun()) throw std::runtime_error("invalid new body");
            }
            if (const JsonValue* all = c->find("designs"))
                for (const auto& q : all->as_array()) w.designs.push_back({q.require("name").as_string(), q.require("better").as_string(), small(q.require("from"))});
            else designs_fill(w);     // it was saved before designs had numbers
            if (const JsonValue* q = c->find("factory")) {
                const auto& routes = q->require("routes").as_array();
                if (routes.size() != w.factory.routes.size()) throw std::runtime_error("invalid factory");
                w.factory.built = true; w.factory.working = q->require("working").as_bool();
                w.factory.diggers = small(q->require("diggers")); w.factory.probes = small(q->require("probes"));
                w.factory.silos = small(q->require("silos_to_keep")); w.silos = o.dock.silos = small(q->require("silos"));
                for (std::size_t i = 0; i < routes.size(); ++i) w.factory.routes[i] = small(routes[i]);
            }
            if (const JsonValue* q = c->find("build_list")) {
                const auto& all = q->require("what").as_array();
                if (all.size() > build_list_most) throw std::runtime_error("invalid build list");
                for (const auto& x : all) w.list.what.push_back(x.as_string());
                w.list.working = q->require("working").as_bool();
            }
            if (const JsonValue* q = c->find("yard")) {
                auto& y = w.yard;
                const auto part = [](const std::string& id) {
                    const int n = yard_part(id);
                    if (n == yard_none && !id.empty()) throw std::runtime_error("invalid shipyard");
                    return n;
                };
                y.bot = q->require("bot").as_bool();
                const JsonValue& ship = q->require("ship");
                if (ship.require("family").as_string() != yard_family) throw std::runtime_error("invalid shipyard");
                for (const auto& p : ship.require("parts").as_array()) {
                    const int n = part(p.require("slot").as_string());
                    if (n < 0 || p.require("design").as_double() != yard_design || y.on[static_cast<std::size_t>(n)]) throw std::runtime_error("invalid shipyard");
                    y.on[static_cast<std::size_t>(n)] = true;
                }
                y.next = part(q->require("next").as_string()); y.making = part(q->require("making").as_string());
                y.make_s = q->require("make_s").as_double(); y.name = ship.require("name").as_string();
                const auto drawing = [](const JsonValue& e) {
                    const auto whole = [](const JsonValue& v) {
                        const double x = v.as_double();
                        if (!(x >= 0.0 && x < 1000.0) || x != std::floor(x)) throw std::runtime_error("invalid ship drawing");
                        return static_cast<int>(x);
                    };
                    ShipDrawing d; d.name = e.require("name").as_string(); d.size = e.require("size").as_double();
                    for (const auto& id : e.require("body").as_array()) d.body.push_back(id.as_string());
                    for (const auto& p : e.require("outside").as_array()) {
                        const auto side = std::find(drawing_sides.begin(), drawing_sides.end(), p.require("side").as_string());
                        if (side == drawing_sides.end()) throw std::runtime_error("invalid ship drawing");
                        d.outside.push_back({whole(p.require("on")), whole(p.require("row")), static_cast<int>(side - drawing_sides.begin()), p.require("part").as_string()});
                    }
                    if (const JsonValue* v = e.find("form")) d.form = v->as_string();
                    return d;
                };
                if (const JsonValue* all = q->find("drawings")) for (const auto& e : all->as_array()) y.drawings.push_back(drawing(e));
                const auto ship_of_own = [&drawing](const JsonValue& e) {
                    auto d = drawing(e.require("drawing"));
                    if (!drawing_refused(d).empty()) throw std::runtime_error("invalid ship of one's own");
                    const auto list = [&e](const char* key, auto& values) {
                        const auto& a = e.require(key).as_array();
                        if (a.size() != values.size()) throw std::runtime_error("invalid ship of one's own");
                        for (std::size_t i = 0; i < values.size(); ++i) values[i] = a[i].as_double();
                    };
                    const auto version = [](const JsonValue& from, int& major, int& minor, double& since_s) {
                        const double a = from.require("major").as_double(), b = from.require("minor").as_double();
                        if (!(a >= 1.0 && a < 10000.0 && b >= 0.0 && b < 10000.0) || a != std::floor(a) || b != std::floor(b)) throw std::runtime_error("invalid ship version");
                        major = static_cast<int>(a); minor = static_cast<int>(b); since_s = from.require("since_s").as_double();
                    };
                    FlightState at; list("position_m", at.position_m); list("velocity_mps", at.velocity_mps); list("attitude", at.attitude); list("rate_rps", at.rate_rps);
                    at.gas_kg = e.require("gas_kg").as_double();
                    auto s = own_ship(d, at); s.tow_s = e.require("tow_s").as_double(); s.best_s = e.require("best_s").as_double();
                    if (e.find("major")) version(e, s.major, s.minor, s.since_s);
                    if (e.find("from_m")) { s.from.emplace(); list("from_m", s.from->position_m); list("from_attitude", s.from->attitude); }
                    if (const JsonValue* past = e.find("past")) for (const auto& k : past->as_array()) { ShipChapter c; c.drawing = drawing(k.require("drawing")); c.best_s = k.require("best_s").as_double(); version(k, c.major, c.minor, c.since_s); s.past.push_back(std::move(c)); }
                    return s;
                };
                if (const JsonValue* e = q->find("berth")) {
                    auto d = drawing(e->require("drawing"));
                    if (!drawing_refused(d).empty()) throw std::runtime_error("invalid ship in the berth");   // it has no numbers
                    std::optional<OwnShip> was;
                    if (const JsonValue* w_ = e->find("was")) was = ship_of_own(*w_);
                    y.berth = berth_for(d, e->require("done_s").as_double(), std::move(was));
                }
                if (const JsonValue* all = q->find("ships")) {
                    for (const auto& e : all->as_array()) y.ships.push_back(ship_of_own(e));
                    if (y.ships.empty()) throw std::runtime_error("invalid shipyard");
                    q->require("tanked_kg");
                }
                if (const JsonValue* v = q->find("tanked_kg")) y.tanked_kg = v->as_double();
                if (const JsonValue* v = q->find("lent_kg")) y.lent_kg = v->as_double();
                if (const JsonValue* e = q->find("swarm")) {
                    auto d = drawing(e->require("drawing"));
                    const double many = e->require("count").as_double();
                    if (!swarm_refused(d).empty() || !(many >= 1.0 && many <= swarm_most) || many != std::floor(many)) throw std::runtime_error("invalid swarm");
                    auto s = swarm_for(d, static_cast<int>(many));
                    s.done_s = e->require("done_s").as_double(); s.gas_kg = e->require("gas_kg").as_double(); s.stage = e->require("stage").as_string();
                    s.tilt_deg = e->require("tilt_deg").as_double(); s.age_s = e->require("age_s").as_double(); s.left_s = e->require("left_s").as_double();
                    y.swarm = std::move(s);
                }
                if (const JsonValue* e = q->find("practice")) {
                    for (std::size_t i = 0; i < drawing_part_count; ++i) if (const JsonValue* v = e->find(std::string(drawing_parts[i].id))) y.practice[i] = v->as_double();
                } else {                                   // a game from before the yard kept count
                    for (const auto& s : y.ships) y.practise(s.drawing, nullptr, 1.0);
                    if (y.berth && y.berth->ready()) y.practise(y.berth->drawing, nullptr, 1.0);
                    if (y.swarm && y.swarm->ready()) y.practise(y.swarm->drawing, nullptr, y.swarm->count);
                }
                if (y.plain()) throw std::runtime_error("invalid shipyard");
                o.dock.holds = y.holds();
            }
            if (const JsonValue* q = c->find("center")) {
                auto& n = w.center;
                const auto& done = q->require("done").as_array();
                if (done.size() != n.done.size()) throw std::runtime_error("invalid control center");
                n.level = small(q->require("level")); n.study = small(q->require("study")); n.study_s = q->require("study_s").as_double(); n.keeps = q->require("keeps").as_bool();
                for (std::size_t i = 0; i < done.size(); ++i) n.done[i] = small(done[i]);
                if (n.level < 1 || !center_valid(n)) throw std::runtime_error("invalid control center");
                o.dock.stores = n.stores();
            }
            if (const JsonValue* q = c->find("station")) {
                auto& t = w.station;
                const auto& all = q->require("modules").as_array();
                if (all.size() > static_cast<std::size_t>(station_places_most)) throw std::runtime_error("invalid station");
                for (const auto& k : all) t.modules.push_back(station_kind(k.as_string()));
                if (const JsonValue* k = q->find("adrift")) { t.adrift = station_kind(k->as_string()); t.tow_s = q->require("tow_s").as_double(); if (t.adrift < 0) throw std::runtime_error("invalid station"); }
                if (const JsonValue* k = q->find("foundry_kg")) t.foundry_kg = k->as_double();
                if (const JsonValue* sun = q->find("sun")) {
                    const auto job = sun->require("light").as_string();
                    const auto at = std::find(light_jobs.begin(), light_jobs.end(), job);
                    if (t.count(4) < 1 || at == light_jobs.end()) throw std::runtime_error("invalid sun collectors");
                    t.light = static_cast<int>(at - light_jobs.begin()); t.collectors = small(sun->require("collectors"));
                    t.spin_s = sun->require("spin_s").as_double(); t.spinning = sun->require("spinning").as_bool();
                    if (const JsonValue* far = sun->find("swarm")) {
                        const auto& yards = far->require("yards").as_array();
                        if (yards.size() > sun_stones.size()) throw std::runtime_error("invalid star swarm");
                        t.swarm.seed = far->require("seed").as_bool();
                        for (const auto& e : yards)
                            t.swarm.yards.push_back({sun_stone(e.require("stone").as_string()), e.require("way_s").as_double(), e.require("yards_kg").as_double(), e.require("mirrors_kg").as_double(), e.require("copying").as_bool(),
                                e.find("fins_kg") ? e.require("fins_kg").as_double() : 0.0, e.find("fins_kg") && e.require("finning").as_bool(), e.find("lens_kg") ? e.require("lens_kg").as_double() : 0.0});
                        if (far->find("lens")) { t.swarm.lens = small(far->require("lens")); t.swarm.lens_s = far->require("lens_s").as_double(); }
                        if (t.swarm.out() < 1) throw std::runtime_error("invalid star swarm");
                    }
                    if (const JsonValue* great = sun->find("great")) {
                        const auto& ships = great->require("ships").as_array();
                        if (ships.size() > great_forms.size()) throw std::runtime_error("invalid great ship");
                        t.great.heart = great->require("heart").as_bool();
                        for (const auto& e : ships) {
                            GreatShip s(great_form(e.require("form").as_string()));
                            s.way_s = e.require("way_s").as_double(); s.work = e.require("work").as_double();
                            s.name = e.require("name").as_string(); s.home_s = e.require("home_s").as_double();
                            const auto& built = e.require("built").as_array(); const auto& orders = e.require("orders").as_array();
                            if (s.form < 0 || built.size() != s.built.size() || orders.size() > s.built.size()) throw std::runtime_error("invalid great ship");
                            for (std::size_t i = 0; i < built.size(); ++i) {
                                const auto id = built[i].as_string();
                                s.built[i] = great_kind(id);
                                if (!id.empty() && s.built[i] < 0) throw std::runtime_error("invalid great ship");
                            }
                            for (const auto& o : orders) s.orders.push_back({small(o.require("at")), great_kind(o.require("kind").as_string())});
                            if (const JsonValue* v = e.find("visited")) s.visited = v->as_bool();
                            if (const JsonValue* v = e.find("landed")) s.landed = v->as_bool();
                            if (const JsonValue* v = e.find("sailed")) s.sailed = v->as_bool();
                            t.great.ships.push_back(std::move(s));
                        }
                        if (const JsonValue* v = great->find("away")) { t.great.away = small(*v); if (t.great.away < 0) throw std::runtime_error("invalid great ship"); }
                        if (t.great.out() < 1) throw std::runtime_error("invalid great ship");
                    }
                } else if (t.count(4) > 0) throw std::runtime_error("invalid sun collectors");
                if (t.out() < 1 || !station_valid(t)) throw std::runtime_error("invalid station");
            }
            if (const JsonValue* q = c->find("hauled_heavy_kg")) w.hauled_heavy_kg = q->as_double();
            if (const JsonValue* q = c->find("spots")) {
                const auto& x = q->as_array();
                if (x.size() != w.spots.size() * 6) throw std::runtime_error("invalid digger");
                for (std::size_t i = 0; i < x.size(); ++i) (i % 6 < 3 ? w.spots[i / 6].at : w.spots[i / 6].spot)[i % 3] = x[i].as_double();
                if (!digger_spots_valid(w)) throw std::runtime_error("a digger is where it cannot be");
            }
        }
        if (const JsonValue* c = e->find("legacy")) {
            auto& l = o.legacy.emplace();
            from(*c, "position_m", l.at.position_m); from(*c, "attitude", l.at.attitude);
            l.gas_kg = c->require("gas_kg").as_double(); l.digs = c->require("digs").as_bool();
            if (const JsonValue* f = c->find("first")) l.first = f->as_bool();
        }
        if (const JsonValue* c = e->find("voyage")) {
            auto& v = o.voyage;
            const auto place = [&](const char* key) {
                const auto n = detail::int64_from_json(c->require(key));
                if (n < voyage_nowhere || n >= static_cast<std::int64_t>(orbit_bodies.size())) throw std::runtime_error("invalid voyage");
                return static_cast<int>(n);
            };
            v.at = place("at"); v.to = place("to"); v.left_s = c->require("left_s").as_double();
            from(*c, "road", v.road); from(*c, "side", v.side); v.reached = c->require("reached").as_bool(); v.relief_s = c->require("relief_s").as_double();
            const auto& been = c->require("been").as_array();
            if (been.size() != v.been.size()) throw std::runtime_error("invalid voyage");
            for (std::size_t i = 0; i < been.size(); ++i) v.been[i] = been[i].as_bool();
            from(*c, "dug_kg", v.dug_kg);
        }
        if (const JsonValue* c = e->find("world")) {
            auto& w = o.world;
            w.light_s = c->require("light_s").as_double(); w.stage = c->require("stage").as_string(); w.left_s = c->require("left_s").as_double();
            w.lander = c->require("lander").as_string(); w.fall_s = c->require("fall_s").as_double();
            const auto n = detail::int64_from_json(c->require("crossings"));
            if (n < 0 || n > 100000) throw std::runtime_error("invalid living world");
            w.crossings = static_cast<int>(n);
            w.paid_own_kg = c->require("paid_own_kg").as_double(); w.paid_dock_kg = c->require("paid_dock_kg").as_double(); w.name = c->require("name").as_string();
            std::array<double, 3> at{}; from(*c, "rover", at); w.rover.x = at[0]; w.rover.z = at[1]; w.rover.yaw = at[2]; w.rover.lamp = c->require("lamp").as_bool();
            const auto& notes = c->require("notes").as_array(); const auto& seasons = c->require("seasons").as_array();
            if (notes.size() != 3 * w.notes.size() || seasons.size() != w.seasons.size() || !w.any()) throw std::runtime_error("invalid living world");
            for (std::size_t i = 0; i < notes.size(); ++i) { auto& k = w.notes[i / 3]; (i % 3 == 0 ? k.look_s : i % 3 == 1 ? k.habit_s : k.cold_s) = notes[i].as_double(); }
            for (std::size_t i = 0; i < seasons.size(); ++i) w.seasons[i] = seasons[i].as_bool();
            from(*c, "readings", w.readings);
            if (const JsonValue* m = c->find("met")) {
                const auto& answers = m->require("answers").as_array(); const auto& asked = m->require("asked").as_array();
                if (answers.size() != w.notes.size() || asked.size() != w.asked.size()) throw std::runtime_error("invalid living world");
                for (std::size_t i = 0; i < answers.size(); ++i) { w.notes[i].answer_s = answers[i].as_double(); w.asked[i] = asked[i].as_bool(); }
                from(*m, "made", w.made_s); w.wear = m->require("wear").as_double();
                w.idea_own_kg = m->require("own_kg").as_double(); w.idea_dock_kg = m->require("dock_kg").as_double();
                if (!w.met()) throw std::runtime_error("invalid living world");
                if (const JsonValue* b = m->find("bodies")) {
                    const auto& want = b->require("asked").as_array(); if (want.size() != w.body_asked.size()) throw std::runtime_error("invalid living world");
                    for (std::size_t i = 0; i < want.size(); ++i) w.body_asked[i] = want[i].as_bool();
                    from(*b, "made", w.body_s); from(*b, "kin", w.kin);
                    const auto in = detail::int64_from_json(b->require("in")); if (in < -1 || in >= static_cast<std::int64_t>(world_kinds) || !w.bodied()) throw std::runtime_error("invalid living world");
                    if (in >= 0) { std::array<double, 5> at{}; from(*b, "at", at); w.body = {static_cast<int>(in), at[0], at[1], at[2], at[3], 0.0, 0.0, at[4]}; }
                }
            }
        }
        if (const JsonValue* c = e->find("wrecks")) {
            auto& w = o.wrecks;
            const auto& look = c->require("look_s"); const auto& answered = c->require("answered").as_array();
            std::size_t known = 0;
            for (std::size_t i = 0; i < wreck_trace_count; ++i) {
                if (const JsonValue* s = look.find(std::string(wreck_traces[i].id))) { w.look_s[i] = s->as_double(); ++known; }
                for (const auto& a : answered) if (a.as_string() == wreck_traces[i].id) w.answered[i] = true;
            }
            if (!w.any() || known != look.as_object().size() || static_cast<std::ptrdiff_t>(answered.size()) != std::count(w.answered.begin(), w.answered.end(), true)) throw std::runtime_error("invalid old wrecks");
            if (const JsonValue* q = c->find("ring")) {
                auto& r = w.ring; r.asked = true;
                r.own_kg = q->require("own_kg").as_double(); r.dock_kg = q->require("dock_kg").as_double(); r.made_s = q->require("made_s").as_double();
                r.temp_k = q->require("temp_k").as_double(); r.dropped = q->require("dropped").as_bool(); r.held_s = q->require("held_s").as_double();
            }
        }
        if (const JsonValue* c = e->find("new_worlds")) o.worlds = detail::new_worlds_from_json(*c);
        if (const JsonValue* c = e->find("stars")) o.stars = detail::star_way_from_json(*c);
        if (o.legacy && (!o.ship || rock_gap_m(o.legacy->at) < -1e-3 || (o.voyage.home() && legacy_touch(*o.ship, o.legacy->at).gap_m < -1e-3))) throw std::runtime_error("invalid old body");
        if (!out_valid(o.works.station.great, o.works.yard.ships, o.worlds.there()) || (o.works.yard.berth && o.works.yard.berth->was && o.works.yard.berth->was->from)) throw std::runtime_error("invalid ship out at another world");
        if (!orbit_valid(o) || (o.ship && !o.voyage.under_way() && (place_gap_m(*o.ship, o.voyage.at) < -1e-3 || (o.voyage.at < 0 && dock_touch(*o.ship, dock_standing(o.dock)).gap_m < -1e-3) || (o.voyage.at < 0 && o.works.yard.paid(yard_bot) && yard_touch(*o.ship).gap_m < -1e-3)))) throw std::runtime_error("invalid orbit");
        data.orbit = std::move(o);
    }
    if (const JsonValue* e = value.find("flyer_v1")) {
        Flyer f;
        f.built_tick = detail::int64_from_json(e->require("built_tick"));
        f.pad_m = detail::vector3d_from_json(e->require("pad_m"));
        f.velocity_mps = detail::vector3d_from_json(e->require("velocity_mps"));
        f.gas_kg = e->require("gas_kg").as_double();
        f.jar_drawn_kg = e->require("jar_drawn_kg").as_double();
        f.state = e->require("state").as_string();
        const auto row = detail::int64_from_json(e->require("row"));
        if (row < 0) throw std::runtime_error("invalid flyer");
        f.row = static_cast<std::size_t>(row);
        f.ordered = e->require("ordered").as_bool();
        f.status = e->require("status").as_string();
        if (!flyer_valid(f)) throw std::runtime_error("invalid flyer");
        data.flyer = std::move(f);
    }
    if (const JsonValue* e = value.find("salvage_v1")) {
        for (const auto& [id, kg] : e->require("taken_kg").as_object()) {
            const double amount = kg.as_double();
            const auto section = strip_section_v1(id);
            if (!section || !std::isfinite(amount) || amount <= 0.0 || amount > section->mass_kg + 1e-9) throw std::runtime_error("invalid salvage");
            data.salvage.taken_kg[id] = amount;
        }
        for (const auto& x : e->require("melts").as_array()) {
            SalvageMelt m{x.require("kg").as_double(), detail::int64_from_json(x.require("load_tick")), -1};
            if (const JsonValue* taken = x.find("taken_tick")) {
                m.taken_tick = detail::int64_from_json(*taken);
                if (m.taken_tick < 0) throw std::runtime_error("invalid salvage melt");
            }
            if (!data.salvage.melts.empty() &&
                (data.salvage.melts.back().taken_tick < 0 || m.load_tick < data.salvage.melts.back().taken_tick))
                throw std::runtime_error("invalid salvage melt");
            data.salvage.melts.push_back(m);
        }
        for (const auto& [id, tick] : e->require("parts").as_object()) {
            const auto at = detail::int64_from_json(tick);
            if (!salvage_part(id) || at < 0) throw std::runtime_error("invalid salvage part");
            data.salvage.parts[id] = at;
        }
        for (const auto& m : data.salvage.melts) if (!salvage_melt_valid(m, data.salvage)) throw std::runtime_error("invalid salvage melt");
    }
    // Checked here because the mirrors that baked a load are read after it.
    for (const auto& l : data.furnace_loads)
        if (!sun_furnace_load_valid(l, data.salvage.mirrors())) throw std::runtime_error("invalid furnace load");
    if (const JsonValue* batches = value.find("bulk_degas_v1")) {
        for (const auto& e : batches->as_array()) {
            BulkDegasBatch b;
            b.outcrop_id = e.require("outcrop_id").as_string();
            b.rock_kg = e.require("rock_kg").as_double();
            b.gas_kg = e.require("gas_kg").as_double();
            b.energy_j = e.require("energy_j").as_double();
            b.start_tick = detail::int64_from_json(e.require("start_tick"));
            b.end_tick = detail::int64_from_json(e.require("end_tick"));
            // Exact, recomputed values only: a batch is the fixture's drill-pass
            // load at the outcrop's measured fraction and the capture energy model.
            const double min_ticks = bulk_degas_seconds_v1(b.outcrop_id, bulk_degas_batch_kg_v1(b.outcrop_id)) * SimulationClock::TicksPerSecond;
            if (b.rock_kg != bulk_degas_batch_kg_v1(b.outcrop_id) || b.gas_kg != bulk_degas_gas_kg_v1(b.outcrop_id, b.rock_kg) ||
                b.energy_j != bulk_degas_energy_j_v1(b.outcrop_id, b.rock_kg) ||
                b.start_tick < 0 || static_cast<double>(b.end_tick - b.start_tick) + 1.0 < min_ticks ||
                (!data.bulk_degas_batches.empty() && b.start_tick < data.bulk_degas_batches.back().end_tick))
                throw std::runtime_error("invalid bulk degassing batch");
            data.bulk_degas_batches.push_back(std::move(b));
        }
    }
    if (const JsonValue* hops = value.find("hop_flights_v1")) {
        for (const auto& e : hops->as_array()) {
            HopFlight h;
            h.start_tick = detail::int64_from_json(e.require("start_tick"));
            h.end_tick = detail::int64_from_json(e.require("end_tick"));
            const double dir = e.require("direction").as_double();
            h.direction = dir == 1.0 ? 1 : dir == -1.0 ? -1 : 0;
            h.from_x = e.require("from_x").as_double();
            h.distance_m = e.require("distance_m").as_double();
            h.gas_kg = e.require("gas_kg").as_double();
            h.aborted = e.require("aborted").as_bool();
            h.landing_speed_mps = e.require("landing_speed_mps").as_double();
            if (const JsonValue* y = e.find("from_y")) h.from_y = y->as_double();
            if (const JsonValue* a = e.find("heading_deg")) h.heading_deg = a->as_double();
            if (!std::isfinite(h.from_y) || !std::isfinite(h.heading_deg) || std::abs(h.heading_deg) > 360.0)
                throw std::runtime_error("invalid hop heading");
            if (h.direction == 0 || !std::isfinite(h.from_x) || !std::isfinite(h.distance_m) ||
                h.distance_m < hop_min_m - 1e-12 || h.distance_m > hop_max_m + 1e-12 || !std::isfinite(h.gas_kg) || !(h.gas_kg > 0) ||
                !std::isfinite(h.landing_speed_mps) || h.landing_speed_mps < 0 || (!h.aborted && h.landing_speed_mps != 0) ||
                h.start_tick < 0 || h.end_tick <= h.start_tick ||
                (!data.hop_flights.empty() && h.start_tick < data.hop_flights.back().end_tick))
                throw std::runtime_error("invalid hop flight");
            data.hop_flights.push_back(std::move(h));
        }
    }
    if (const JsonValue* cuts = value.find("flight_core_v1")) {
        for (const auto& e : cuts->as_array()) {
            StripRecord r;
            r.section_id = e.require("section_id").as_string();
            r.start_tick = detail::int64_from_json(e.require("start_tick"));
            r.end_tick = detail::int64_from_json(e.require("end_tick"));
            const auto sec = strip_section_v1(r.section_id);
            const bool dup = std::any_of(data.flight_core_strips.begin(), data.flight_core_strips.end(),
                [&](const auto& x){ return x.section_id == r.section_id; });
            if (!sec || dup || r.start_tick < 0 ||
                static_cast<double>(r.end_tick - r.start_tick) + 1.0 < strip_seconds_v1(*sec) * SimulationClock::TicksPerSecond ||
                (!data.flight_core_strips.empty() && r.start_tick < data.flight_core_strips.back().end_tick))
                throw std::runtime_error("invalid flight core cut");
            data.flight_core_strips.push_back(std::move(r));
        }
    }
    const bool cache_wall = std::find(data.opening_upgrades.begin(), data.opening_upgrades.end(), "cache-wall") != data.opening_upgrades.end();
    if (const JsonValue* structures = value.find("opening_structures")) {
        for (const auto& entry : structures->as_array()) {
            OpeningStructureSaveData st;
            st.body_id = entry.require("body_id").as_string();
            st.kind = entry.require("kind").as_string();
            st.built_tick = detail::int64_from_json(entry.require("built_tick"));
            st.capacity_kg = entry.require("capacity_kg").as_double();
            double total = 0.0;
            for (const auto& [key, kg] : entry.require("stored_material_kg").as_object()) {
                const double amount = kg.as_double();
                if (!key.starts_with("bulk:") || !std::isfinite(amount) || amount <= 0.0)
                    throw std::runtime_error("invalid opening structure inventory");
                st.stored_material_kg[key] = amount;
                total += amount;
            }
            const bool cache = st.kind == "cache" &&
                st.capacity_kg == kOpeningCacheCapacityKg + (cache_wall ? kOpeningCacheWallKg : 0.0);
            const bool station = st.kind == "station" && st.capacity_kg == 0.0 && st.stored_material_kg.empty();
            const bool fabricator = st.kind == "fabricator" && st.capacity_kg == 0.0 && st.stored_material_kg.empty();
            const bool furnace = st.kind == "furnace" && st.body_id == kSunFurnaceId && st.capacity_kg == 0.0 && st.stored_material_kg.empty() &&
                std::any_of(data.static_bodies.begin(), data.static_bodies.end(), [](const auto& b) { return b.body_id == kSunFurnaceDishId; });
            if ((!cache && !station && !fabricator && !furnace) || total > st.capacity_kg + 1e-9 || st.built_tick < 0)
                throw std::runtime_error("invalid opening structure");
            if (fabricator && (std::none_of(data.opening_structures.begin(), data.opening_structures.end(),
                    [&](const auto& c){ return c.kind == "station" && c.built_tick <= st.built_tick; }) ||
                std::any_of(data.opening_structures.begin(), data.opening_structures.end(),
                    [&](const auto& c){ return c.kind == "fabricator"; })))
                throw std::runtime_error("fabricator without an earlier station");
            // A station is built from cache rock, so a cache must predate it.
            if (station && std::none_of(data.opening_structures.begin(), data.opening_structures.end(),
                    [&](const auto& c){ return c.kind == "cache" && c.built_tick <= st.built_tick; }))
                throw std::runtime_error("research station without an earlier cache");
            bool has_body = false;
            for (const auto& body : data.static_bodies)
                has_body = has_body || (body.body_id == st.body_id && body.sample_mass_kg == 0.0 &&
                                        body.material_id == st.kind + ":" + st.body_id);
            for (const auto& earlier : data.opening_structures)
                if (earlier.body_id == st.body_id) has_body = false;
            for (const auto& d : data.world_deposits)
                if (d.body_id == st.body_id) has_body = false;
            if (!has_body) throw std::runtime_error("opening structure " + st.body_id + " has no saved body");
            data.opening_structures.push_back(std::move(st));
        }
    }
    if (const JsonValue* bots = value.find("worker_bots")) {
        for (const auto& entry : bots->as_array()) {
            WorkerBotSaveData b;
            b.body_id = entry.require("body_id").as_string();
            b.kind = entry.require("kind").as_string();
            b.built_tick = detail::int64_from_json(entry.require("built_tick"));
            b.drill_bit_lot = entry.require("drill_bit_lot").as_string();
            b.drill_bit_kg = entry.require("drill_bit_kg").as_double();
            b.outcrop_id = entry.require("outcrop_id").as_string();
            b.cache_id = entry.require("cache_id").as_string();
            b.dock_m = detail::vector3d_from_json(entry.require("dock_m"));
            b.cache_point_m = detail::vector3d_from_json(entry.require("cache_point_m"));
            b.outcrop_point_m = detail::vector3d_from_json(entry.require("outcrop_point_m"));
            b.state = entry.require("state").as_string();
            b.working = entry.require("working").as_bool();
            b.battery_j = entry.require("battery_j").as_double();
            b.cargo_kg = entry.require("cargo_kg").as_double();
            b.job_ticks_left = detail::int64_from_json(entry.require("job_ticks_left"));
            b.status = entry.require("status").as_string();
            const bool surveyor = b.kind == "surveyor";
            if (surveyor) {
                b.site_m = detail::vector3d_from_json(entry.require("site_m"));
                b.site_radius_m = entry.require("site_radius_m").as_double();
            }
            if (const JsonValue* o = entry.find("orders")) b.orders = detail::worker_orders_from_json(*o);
            if (surveyor && (b.orders.keep_kg != 0.0 || b.orders.stop_when_met)) throw std::runtime_error("invalid worker orders");
            if (const JsonValue* w = entry.find("trail_m")) b.trail = detail::worker_way_from_json(*w);
            if (const JsonValue* w = entry.find("next_rock")) {
                b.next_rock = w->as_string();
                if (surveyor || std::none_of(data.world_deposits.begin(), data.world_deposits.end(), [&](const auto& d) { return d.body_id == b.next_rock; }))
                    throw std::runtime_error("invalid worker order");
            }
            if (const JsonValue* w = entry.find("giving_way_to")) b.giving_way_to = w->as_string();
            if (const JsonValue* w = entry.find("via_m")) {
                b.via_m = detail::worker_way_from_json(*w);
                b.route_s_m = entry.require("route_s_m").as_double();
                double length = worker_leg_m(b.dock_m, b.cache_point_m) + worker_leg_m(b.via_m.back(), b.outcrop_point_m) + worker_leg_m(b.cache_point_m, b.via_m.front());
                for (std::size_t i = 1; i < b.via_m.size(); ++i) length += worker_leg_m(b.via_m[i - 1], b.via_m[i]);
                if (surveyor || !std::isfinite(b.route_s_m) || b.route_s_m < 0.0 || b.route_s_m > length + 1e-6) throw std::runtime_error("invalid worker route");
                for (const auto& p : b.via_m) if (p.z != b.dock_m.z) throw std::runtime_error("invalid worker route");
            }
            if (!worker_trail_valid(b.trail, b.dock_m.z) || (b.state == "retracing") != !b.trail.empty()) throw std::runtime_error("invalid worker trail");
            const auto finite = [](const Vector3d& v) { return std::isfinite(v.x) && std::isfinite(v.y) && std::isfinite(v.z); };
            const auto dist = [](const Vector3d& p, const Vector3d& q) {
                return std::sqrt((p.x - q.x) * (p.x - q.x) + (p.y - q.y) * (p.y - q.y) + (p.z - q.z) * (p.z - q.z));
            };
            if ((b.kind != "miner" && !surveyor) || b.body_id.empty() || b.body_id.find(':') != std::string::npos || b.built_tick < 0 ||
                !worker_bot_state_valid(b.state) || !std::isfinite(b.battery_j) || b.battery_j < 0.0 ||
                b.battery_j > kWorkerBotBatteryJ + 1e-9 || !std::isfinite(b.cargo_kg) || b.cargo_kg < 0.0 ||
                b.cargo_kg > (std::find(data.opening_upgrades.begin(), data.opening_upgrades.end(), "wide-tray") != data.opening_upgrades.end() &&
                              !surveyor ? kWorkerBotWideTrayKg : kWorkerBotCargoKg) + 1e-9 || b.job_ticks_left < 0 ||
                ((b.state == "drilling" || b.state == "unloading" || b.state == "surveying") != (b.job_ticks_left > 0)) ||
                !finite(b.dock_m) || !finite(b.cache_point_m) || !finite(b.outcrop_point_m) ||
                (!surveyor && (b.state == "surveying" || !std::isfinite(b.drill_bit_kg) || b.drill_bit_kg <= 0.0)) ||
                (surveyor && (b.state == "drilling" || !b.drill_bit_lot.empty() || b.drill_bit_kg != 0.0 ||
                              b.outcrop_id.empty() || b.outcrop_id.find(':') != std::string::npos ||
                              !finite(b.site_m) || !std::isfinite(b.site_radius_m) || b.site_radius_m < 0.15 ||
                              b.site_radius_m > 0.5 || b.cargo_kg > kSurveyCoreKg + 1e-9 ||
                              dist(b.outcrop_point_m, b.site_m) - b.site_radius_m - kWorkerBotRadiusM < 0.0 ||
                              dist(b.outcrop_point_m, b.site_m) - b.site_radius_m - kWorkerBotRadiusM > 0.10 + 1e-9)))
                throw std::runtime_error("invalid worker bot");
            bool has_body = false;
            for (const auto& body : data.static_bodies)
                has_body = has_body || (body.body_id == b.body_id && body.sample_mass_kg == 0.0 &&
                                        body.radius_m == kWorkerBotRadiusM && body.material_id == "bot:" + b.body_id);
            int same_kind = 0;
            for (const auto& earlier : data.worker_bots) {
                if (earlier.kind == b.kind) ++same_kind;
                if (earlier.body_id == b.body_id || (!surveyor && earlier.drill_bit_lot == b.drill_bit_lot)) has_body = false;
            }
            if (same_kind >= (surveyor ? 1 : kWorkerBotMaxMiners)) has_body = false;
            for (const auto& st : data.opening_structures) if (st.body_id == b.body_id) has_body = false;
            const bool has_cache = std::any_of(data.opening_structures.begin(), data.opening_structures.end(),
                [&](const auto& st){ return st.kind == "cache" && st.body_id == b.cache_id && st.built_tick <= b.built_tick; });
            const bool has_station = std::any_of(data.opening_structures.begin(), data.opening_structures.end(),
                [&](const auto& st){ return st.kind == "station" && st.built_tick <= b.built_tick; });
            const auto site = std::find_if(data.world_deposits.begin(), data.world_deposits.end(),
                [&](const auto& d){ return d.body_id == b.outcrop_id && d.material_id == "outcrop:" + b.outcrop_id; });
            // A surveyor's outcrop exists only once found; then it must be
            // the surveyed site, and the surveyor cannot still be on its way
            // to an unfound one with rock aboard.
            bool has_outcrop = site != data.world_deposits.end();
            if (surveyor) {
                if (has_outcrop) {
                    const auto body = std::find_if(data.static_bodies.begin(), data.static_bodies.end(),
                        [&](const auto& sb){ return sb.body_id == b.outcrop_id; });
                    has_outcrop = body != data.static_bodies.end() && dist(body->center_m, b.site_m) <= 1e-9 &&
                                  std::abs(body->radius_m - b.site_radius_m) <= 1e-12 &&
                                  // Rock comes back, so more can have been taken than one outcrop holds.
                                  site->remaining_kg <= kSurveySiteKg + 1e-6 &&
                                  site->remaining_kg + site->extracted_kg >= kSurveySiteKg - 1e-6;
                } else {
                    has_outcrop = b.cargo_kg == 0.0 && b.state != "to_cache" && b.state != "unloading";
                    for (const auto& body : data.static_bodies) if (body.body_id == b.outcrop_id) has_outcrop = false;
                }
            }
            if (!has_body || !has_cache || !has_station || !has_outcrop)
                throw std::runtime_error("worker bot " + b.body_id + " has no saved body, cache, station or outcrop");
            data.worker_bots.push_back(std::move(b));
        }
    }
    if (const JsonValue* e = value.find("mining_team_v1")) {
        auto& t = data.mining_team;
        t.working = e->require("working").as_bool();
        for (const auto& id : e->require("members").as_array()) t.members.insert(id.as_string());
        for (const auto& [id, kg] : e->require("want").as_object()) t.want[id] = kg.as_double();
        if (const JsonValue* full = e->find("full")) for (const auto& id : full->as_array()) t.full.insert(id.as_string());
        for (const auto& [id, list] : e->require("routes").as_object())
            for (const auto& way : list.as_array()) t.routes[id].push_back({detail::worker_way_from_json(way)});
        if (!worker_team_valid(t)) throw std::runtime_error("invalid mining team");
        for (const auto& id : t.members)
            if (std::none_of(data.worker_bots.begin(), data.worker_bots.end(), [&](const auto& b) { return b.body_id == id && b.kind == "miner"; }))
                throw std::runtime_error("mining team member is no mining bot");
    }
    if (const auto* receipts = value.find("specimen_provenance")) {
        std::unordered_set<std::string> lots, bodies;
        for (const auto& e : receipts->as_array()) {
            SpecimenProvenance r;
            r.lot_id = e.require("lot_id").as_string();
            r.source_body_id = e.require("source_body_id").as_string();
            r.collection_position_m = detail::vector3d_from_json(e.require("collection_position_m"));
            r.grasp_tick = detail::int64_from_json(e.require("grasp_tick"));
            r.delivery_tick = detail::int64_from_json(e.require("delivery_tick"));
            const auto arm = e.require("arm").as_double();
            r.collected_mass_kg = e.require("collected_mass_kg").as_double();
            if (r.lot_id.empty() || r.source_body_id.empty() ||
                !lots.insert(r.lot_id).second || !bodies.insert(r.source_body_id).second ||
                (arm != 0.0 && arm != 1.0) || r.grasp_tick < 0 || r.delivery_tick < r.grasp_tick ||
                !std::isfinite(r.collected_mass_kg) || r.collected_mass_kg <= 0 ||
                !std::isfinite(r.collection_position_m.x) || !std::isfinite(r.collection_position_m.y) ||
                !std::isfinite(r.collection_position_m.z))
                throw std::runtime_error("invalid specimen acquisition receipt");
            if (const auto* radius = e.find("source_radius_m")) {
                r.source_radius_m = radius->as_double();
                if (!std::isfinite(*r.source_radius_m) || *r.source_radius_m <= 0.0 || *r.source_radius_m > kIntakeCaptureRadiusM)
                    throw std::runtime_error("invalid specimen source radius");
            }
            if (const auto* t = e.find("optical_inspection_tick")) r.optical_inspection_tick = detail::int64_from_json(*t);
            if (const auto* m = e.find("optical_inspected_mass_kg")) r.optical_inspected_mass_kg = m->as_double();
            if (r.optical_inspection_tick.has_value() != r.optical_inspected_mass_kg.has_value() ||
                (r.optical_inspection_tick && (!r.source_radius_m || *r.optical_inspection_tick < r.delivery_tick ||
                  !std::isfinite(*r.optical_inspected_mass_kg) || *r.optical_inspected_mass_kg <= 0 ||
                  *r.optical_inspected_mass_kg != r.collected_mass_kg)))
                throw std::runtime_error("invalid specimen optical evidence");
            if (const auto* model = e.find("mechanical_model_version")) {
                if (model->as_double() != 1.0 || !r.source_radius_m ||
                    r.lot_id.starts_with("campaign-fragments:"))
                    throw std::runtime_error("invalid mechanical model");
                r.mechanical_model_version = 1;
                double previous_force = 0.0;
                auto previous_tick = r.optical_inspection_tick.value_or(r.delivery_tick);
                bool fractured = false;
                for (const auto& t : e.require("crush_trials").as_array()) {
                    SpecimenProvenance::CrushTrial trial{detail::int64_from_json(t.require("tick")),
                        t.require("force_n").as_double(),t.require("fractured").as_bool()};
                    if (!r.optical_inspection_tick || fractured || trial.tick < previous_tick ||
                        (trial.force_n != campaign_crusher_force_n(1) && trial.force_n != campaign_crusher_force_n(2) &&
                            (trial.force_n != campaign_crusher_force_n(3) || std::find(data.opening_upgrades.begin(),data.opening_upgrades.end(),"strong-press")==data.opening_upgrades.end())) ||
                        trial.force_n <= previous_force ||
                        trial.fractured != (trial.force_n >= campaign_fracture_threshold_v1(r.source_body_id)))
                        throw std::runtime_error("invalid specimen crush evidence");
                    previous_force = trial.force_n;
                    previous_tick = trial.tick;
                    fractured = trial.fractured;
                    r.crush_trials.push_back(trial);
                }
                const auto fragment = campaign_fragment_lot(r.lot_id);
                const auto& inv = data.probe.material_inventory_kg;
                auto mass = [&](const std::string& key) { auto it = inv.find(key); return it == inv.end() ? 0.0 : it->second; };
                if (fractured ? (mass(r.lot_id) != 0.0 || mass(fragment) > r.collected_mass_kg) : mass(fragment) != 0.0)
                    throw std::runtime_error("invalid specimen fragment inventory");
                for (const auto& b : data.static_bodies)
                    if (b.sample_mass_kg > 0 && b.material_id == fragment)
                        throw std::runtime_error("fragment lot collides with world body");
                for (const auto& d : data.world_deposits)
                    if (d.material_id == fragment) throw std::runtime_error("fragment lot collides with deposit");
            } else if (e.find("crush_trials")) throw std::runtime_error("mechanical evidence without model");
            if (const auto* t = e.find("electrical_tick")) r.electrical_tick = detail::int64_from_json(*t);
            if (const auto* v = e.find("electrical_resistance_ohm")) r.electrical_resistance_ohm = v->as_double();
            if (r.electrical_tick.has_value() != r.electrical_resistance_ohm.has_value() ||
                (r.electrical_tick && (r.mechanical_model_version != 1 || !r.optical_inspection_tick ||
                    *r.electrical_tick < *r.optical_inspection_tick ||
                    *r.electrical_resistance_ohm != campaign_resistance_v1(r.source_body_id))))
                throw std::runtime_error("invalid electrical evidence");
            for (const auto& trial : r.crush_trials)
                if (trial.fractured && r.electrical_tick && *r.electrical_tick > trial.tick)
                    throw std::runtime_error("electrical evidence after fracture");
            if (const auto* t = e.find("thermal_tick")) r.thermal_tick = detail::int64_from_json(*t);
            if (const auto* v = e.find("thermal_rise_millikelvin")) {
                const auto rise = v->as_double();
                if (rise != thermal_rise_mk(campaign_heat_capacity_v1(r.source_body_id)))
                    throw std::runtime_error("invalid thermal rise");
                r.thermal_rise_millikelvin = static_cast<int>(rise);
            }
            if (r.thermal_tick.has_value() != r.thermal_rise_millikelvin.has_value() ||
                (r.thermal_tick && (r.mechanical_model_version != 1 || !r.optical_inspection_tick ||
                    *r.thermal_tick < *r.optical_inspection_tick)))
                throw std::runtime_error("invalid thermal evidence");
            for (const auto& trial : r.crush_trials)
                if (trial.fractured && r.thermal_tick && *r.thermal_tick > trial.tick)
                    throw std::runtime_error("thermal evidence after fracture");
            if (const auto* v = e.find("electrochemical_bias_v1")) {
                SpecimenProvenance::BiasPulseEvidence pulse{
                    detail::int64_from_json(v->require("tick")),
                    v->require("positive_current_microamp").as_double(),
                    v->require("negative_current_microamp").as_double(),
                    v->require("relaxation_millivolt").as_double()};
                const auto expected = campaign_bias_pulse_v1(r.source_body_id,pulse.tick);
                if (v->require("model_version").as_double() != 1.0 ||
                    !r.electrical_tick || !r.thermal_tick || r.mechanical_model_version != 1 ||
                    pulse.tick < *r.electrical_tick || pulse.tick < *r.thermal_tick ||
                    pulse.positive_current_microamp != expected.positive_current_microamp ||
                    pulse.negative_current_microamp != expected.negative_current_microamp ||
                    pulse.relaxation_millivolt != expected.relaxation_millivolt)
                    throw std::runtime_error("invalid electrochemical bias evidence");
                for (const auto& trial : r.crush_trials)
                    if (trial.fractured && pulse.tick > trial.tick)
                        throw std::runtime_error("bias pulse after fracture");
                r.bias_pulse = pulse;
            }
            if (const auto* v = e.find("phase_v1")) {
                PhaseEvidence phase{detail::int64_from_json(v->require("start_tick")),
                    detail::int64_from_json(v->require("end_tick")),v->require("melted").as_bool(),
                    v->require("peak_k").as_double(),v->require("input_j").as_double()};
                const auto plan = campaign_phase_plan(r.source_body_id,r.collected_mass_kg);
                if (!r.thermal_tick || phase.start_tick < *r.thermal_tick ||
                    phase.end_tick <= phase.start_tick ||
                    phase.melted != plan.melts() || phase.peak_k != plan.peak_k() ||
                    !std::isfinite(phase.input_j) || std::abs(phase.input_j-plan.target_j()) > 1e-6 ||
                    static_cast<double>(phase.end_tick-phase.start_tick)/SimulationClock::TicksPerSecond + 0.1 <
                        plan.target_j()/phase_process_power_w + plan.target_j()/phase_rejection_w)
                    throw std::runtime_error("invalid phase cycle evidence");
                for (const auto& trial : r.crush_trials)
                    if (trial.fractured && phase.end_tick > trial.tick)
                        throw std::runtime_error("phase evidence after fracture");
                r.phase_evidence = phase;
            }
            if (r.lot_id.starts_with("campaign-cast:") || salvage_reserved(r.lot_id) || battery_reserved(r.lot_id) || refinement_reserved(r.lot_id) || tray_reserved(r.lot_id) || link_reserved(r.lot_id) || solar_reserved(r.lot_id) || fragment_screen_reserved(r.lot_id) || lens_reserved(r.lot_id) || propellant_reserved(r.lot_id) || filter_reserved(r.lot_id)) throw std::runtime_error("reserved cast identity");
            if (const auto* v = e.find("cast_v1")) {
                const auto plan = campaign_phase_plan(r.source_body_id,r.collected_mass_kg);
                PhaseEvidence c{detail::int64_from_json(v->require("start_tick")),
                    detail::int64_from_json(v->require("end_tick")),true,plan.peak_k(),v->require("input_j").as_double()};
                const auto& inv = data.probe.material_inventory_kg;
                const auto output = inv.find(campaign_cast_lot(r.lot_id));
                const auto raw = inv.find(r.lot_id);
                if (!r.phase_evidence || !r.phase_evidence->melted || !r.crush_trials.empty() && r.crush_trials.back().fractured ||
                    c.start_tick < r.phase_evidence->end_tick || c.end_tick <= c.start_tick ||
                    !std::isfinite(c.input_j) || std::abs(c.input_j-plan.target_j()) > 1e-6 ||
                    static_cast<double>(c.end_tick-c.start_tick)/SimulationClock::TicksPerSecond + 0.1 <
                        plan.target_j()/phase_process_power_w + plan.target_j()/phase_rejection_w ||
                    (raw != inv.end() && raw->second != 0.0) || output == inv.end() ||
                    std::abs(output->second - optical_cast_remaining_kg(r.collected_mass_kg,
                        e.find("lens_v1") != nullptr && e.find("lens_v1")->is_array() ? e.find("lens_v1")->as_array().size() : 0,
                        e.find("filter_v1") != nullptr && e.find("filter_v1")->is_array() ? e.find("filter_v1")->as_array().size() : 0,
                        e.find("coat_v1") != nullptr)) > 1e-12)
                    throw std::runtime_error("invalid cast provenance or inventory");
                for (const auto& t : r.crush_trials) if (t.tick > c.start_tick) throw std::runtime_error("crush after cast start");
                if (const auto* lens = e.find("lens_v1")) {
                    if (!lens->is_array() || lens->as_array().empty() || lens->as_array().size() > 4 ||
                        r.collected_mass_kg < lens_feed_kg) throw std::runtime_error("invalid lens lineage");
                    auto previous = c.end_tick;
                    for (const auto& entry : lens->as_array()) {
                        const auto i = r.lens_stages.size();
                        TrayStage s{detail::int64_from_json(entry.require("start_tick")),
                            detail::int64_from_json(entry.require("end_tick")),entry.require("energy_j").as_double(),
                            entry.require("measurement").as_double()};
                        const double expected = i == 0 ? lens_transmission_v1(r.source_body_id) :
                            i == 2 ? lens_resolution_px_v1(r.source_body_id) : 0.0;
                        if (s.start_tick < previous || s.end_tick <= s.start_tick ||
                            double(s.end_tick-s.start_tick)/SimulationClock::TicksPerSecond + 0.02 < lens_work_j[i]/tray_work_power_w ||
                            s.energy_j != lens_work_j[i] || s.measurement != expected ||
                            (i > 0 && !lens_transmission_pass(r.lens_stages[0])) ||
                            (i == 3 && !lens_qc_pass(r.lens_stages[2])))
                            throw std::runtime_error("invalid lens stage");
                        previous = s.end_tick;
                        r.lens_stages.push_back(s);
                    }
                    const auto count = r.lens_stages.size();
                    const auto part = inv.find(campaign_lens_lot(r.lot_id));
                    const auto scrap = inv.find(campaign_lens_scrap_lot(r.lot_id));
                    const double part_kg = part == inv.end() ? 0.0 : part->second;
                    const double scrap_kg = scrap == inv.end() ? 0.0 : scrap->second;
                    if (part_kg != (count >= 2 && count < 4 ? lens_part_kg : 0.0) ||
                        scrap_kg != (count >= 2 ? lens_scrap_kg : 0.0))
                        throw std::runtime_error("invalid lens inventory");
                }
                if (const auto* filter = e.find("filter_v1")) {
                    if (!filter->is_array() || filter->as_array().empty() || filter->as_array().size() > 3)
                        throw std::runtime_error("invalid filter lineage");
                    for (const auto& entry : filter->as_array()) {
                        const auto i = r.filter_stages.size();
                        TrayStage s{detail::int64_from_json(entry.require("start_tick")),detail::int64_from_json(entry.require("end_tick")),
                            entry.require("energy_j").as_double(),entry.require("measurement").as_double()};
                        const auto prev = i == 0 ? c.end_tick : r.filter_stages.back().end_tick;
                        const double expected = i == 0 ? filter_selectivity_v1(r.source_body_id) : 0.0;
                        if (s.start_tick < prev || s.end_tick <= s.start_tick ||
                            double(s.end_tick-s.start_tick)/SimulationClock::TicksPerSecond + 0.02 < filter_work_j[i]/tray_work_power_w ||
                            s.energy_j != filter_work_j[i] || s.measurement != expected ||
                            (i > 0 && !filter_screen_pass(r.source_body_id,r.filter_stages[0])))
                            throw std::runtime_error("invalid filter stage");
                        r.filter_stages.push_back(s);
                    }
                    const auto part = inv.find(campaign_filter_lot(r.lot_id));
                    const double part_kg = part == inv.end() ? 0.0 : part->second;
                    if (part_kg != (r.filter_stages.size() == 2 ? filter_feed_kg : 0.0))
                        throw std::runtime_error("invalid filter inventory");
                }
                if (const auto* coat = e.find("coat_v1")) {
                    const TrayStage s{detail::int64_from_json(coat->require("start_tick")),detail::int64_from_json(coat->require("end_tick")),
                        coat->require("energy_j").as_double(),coat_selectivity};
                    if (s.start_tick < c.end_tick || s.end_tick <= s.start_tick || s.energy_j != coat_work_j || r.collected_mass_kg < coat_feed_kg ||
                        double(s.end_tick-s.start_tick)/SimulationClock::TicksPerSecond + 0.02 < coat_work_j/tray_work_power_w ||
                        r.lens_stages.empty() || !lens_transmission_pass(r.lens_stages[0]))
                        throw std::runtime_error("invalid filter coating");
                    r.filter_coat = s;
                }
                if (r.electrical_tick && *r.electrical_tick > c.start_tick) throw std::runtime_error("electrical evidence after cast start");
                r.cast_evidence = c;
            }
            if (const auto* v = e.find("refinement_v1")) {
                const auto plan = campaign_phase_plan(r.source_body_id,r.collected_mass_kg);
                const auto balance = campaign_refinement_plan(r.source_body_id,r.collected_mass_kg);
                PhaseEvidence c{detail::int64_from_json(v->require("start_tick")),
                    detail::int64_from_json(v->require("end_tick")),true,plan.peak_k(),v->require("heat_j").as_double()};
                const auto work = v->require("separation_j").as_double();
                const auto& inv = data.probe.material_inventory_kg;
                const auto retained = inv.find(campaign_refined_lot(r.lot_id));
                const auto residue = inv.find(campaign_residue_lot(r.lot_id));
                const auto raw = inv.find(r.lot_id);
                if (!balance.valid() || !r.phase_evidence || !r.phase_evidence->melted || r.cast_evidence ||
                    (!r.crush_trials.empty() && r.crush_trials.back().fractured) ||
                    c.start_tick < r.phase_evidence->end_tick || c.end_tick <= c.start_tick ||
                    !std::isfinite(c.input_j) || std::abs(c.input_j-plan.target_j()) > 1e-6 ||
                    !std::isfinite(work) || std::abs(work-balance.separation_j()) > 1e-6 ||
                    v->require("feed_target_kg").as_double() != balance.feed_target_kg ||
                    v->require("retained_target_kg").as_double() != balance.retained_target_kg ||
                    v->require("retained_impurity_kg").as_double() != balance.retained_impurity_kg ||
                    static_cast<double>(c.end_tick-c.start_tick)/SimulationClock::TicksPerSecond + 0.1 <
                        (plan.target_j()+balance.separation_j())/phase_process_power_w + plan.target_j()/phase_rejection_w ||
                    (raw != inv.end() && raw->second != 0.0) ||
                      (e.find("tray_v1") == nullptr && e.find("electrical_component_v1") == nullptr && (retained == inv.end() || retained->second != balance.retained_kg())) ||
                    residue == inv.end() || residue->second != balance.reject_kg())
                    throw std::runtime_error("invalid refinement provenance or inventory");
                for (const auto& t : r.crush_trials) if (t.tick > c.start_tick) throw std::runtime_error("crush after refinement start");
                if (r.electrical_tick && *r.electrical_tick > c.start_tick) throw std::runtime_error("electrical evidence after refinement start");
                r.refinement_evidence = RefinementEvidence{c,work,balance};
            }
            if (const auto* v = e.find("tray_v1")) {
                if (!r.refinement_evidence || !tray_feed_eligible(r.refinement_evidence->balance) ||
                    v->as_array().empty() || v->as_array().size()>4) throw std::runtime_error("invalid tray lineage");
                auto previous = r.refinement_evidence->cycle.end_tick;
                for (const auto& entry : v->as_array()) {
                    const auto i=r.tray_stages.size();
                    TrayStage s{detail::int64_from_json(entry.require("start_tick")),
                        detail::int64_from_json(entry.require("end_tick")),entry.require("energy_j").as_double(),
                        entry.require("measurement").as_double()};
                    if (s.start_tick<previous || s.end_tick<=s.start_tick ||
                        static_cast<double>(s.end_tick-s.start_tick)/SimulationClock::TicksPerSecond+0.02<tray_work_j[i]/tray_work_power_w ||
                        s.energy_j!=tray_work_j[i] || !std::isfinite(s.measurement) ||
                        (i==0 && s.measurement!=tray_deflection_mm(r.source_body_id)) ||
                        (i==1 && (s.measurement!=0 || !tray_proof_pass(r.tray_stages[0]))) ||
                        (i==2 && s.measurement!=tray_length_mm(r.source_body_id)) ||
                        (i==3 && (s.measurement<0 || !tray_qc_pass(r.tray_stages[2]) ||
                            data.probe.storage_capacity_kg!=s.measurement+tray_capacity_kg)))
                        throw std::runtime_error("invalid tray stage");
                    previous=s.end_tick;
                    r.tray_stages.push_back(s);
                }
                const auto& inv=data.probe.material_inventory_kg;
                const auto kg=[&](const std::string& lot) {const auto it=inv.find(lot);return it==inv.end()?0.0:it->second;};
                const double mass=r.refinement_evidence->balance.retained_kg();
                const auto count=r.tray_stages.size();
                if (kg(campaign_refined_lot(r.lot_id))!=(count<2?mass:0.0) ||
                    kg(campaign_tray_lot(r.lot_id))!=(count>=2 && count<4?mass:0.0))
                    throw std::runtime_error("invalid tray mass ledger");
            }
            if (const auto* v=e.find("electrical_component_v1")) {
                if (!r.refinement_evidence || !r.tray_stages.empty() || !link_feed_eligible(r.refinement_evidence->balance) ||
                    v->as_array().empty() || v->as_array().size()>3) throw std::runtime_error("invalid electrical component lineage");
                auto previous=r.refinement_evidence->cycle.end_tick;
                for (const auto& entry:v->as_array()) {
                    const auto i=r.link_stages.size();
                    TrayStage s{detail::int64_from_json(entry.require("start_tick")),
                        detail::int64_from_json(entry.require("end_tick")),entry.require("energy_j").as_double(),
                        entry.require("measurement").as_double()};
                    if (s.start_tick<previous || s.end_tick<=s.start_tick ||
                        static_cast<double>(s.end_tick-s.start_tick)/SimulationClock::TicksPerSecond+0.02<link_work_j[i]/tray_work_power_w ||
                        s.energy_j!=link_work_j[i] || !std::isfinite(s.measurement) ||
                        (i==0 && s.measurement!=refined_contact_ohm(r.source_body_id)) ||
                        (i==1 && (s.measurement!=0 || link_kind(r.link_stages[0].measurement)==0)) ||
                        (i==2 && s.measurement!=link_qc_ohm(r.source_body_id)))
                        throw std::runtime_error("invalid electrical component stage");
                    previous=s.end_tick;
                    r.link_stages.push_back(s);
                }
                const auto& inv=data.probe.material_inventory_kg;
                const auto kg=[&](const std::string& lot){const auto it=inv.find(lot);return it==inv.end()?0.0:it->second;};
                const double mass=r.refinement_evidence->balance.retained_kg();
                if (kg(campaign_refined_lot(r.lot_id))!=(r.link_stages.size()==1?mass:0.0) ||
                    (r.link_stages.size()<2 && kg(campaign_link_lot(r.lot_id))!=0.0))
                    throw std::runtime_error("invalid electrical component mass ledger");
            }
            for (auto [key,dst,work]:std::array<std::tuple<const char*,std::optional<TrayStage>*,double>,7>{{
                {"drive_test_v1",&r.drive_test,drive_test_j},{"drive_install_v1",&r.drive_install,drive_install_j},
                {"thruster_form_v1",&r.thruster_form,thruster_form_j},{"thrust_test_v1",&r.thrust_test,thrust_test_j},
                {"thruster_install_v1",&r.thruster_install,thruster_install_j},
                {"metrology_install_v1",&r.metrology_install,metrology_install_j},
                {"metrology_measure_v1",&r.metrology_measure,metrology_measure_j}}}) {
                if (const auto* v=e.find(key)) {
                    TrayStage m{detail::int64_from_json(v->require("start_tick")),
                        detail::int64_from_json(v->require("end_tick")),v->require("energy_j").as_double(),v->require("measurement").as_double()};
                    if (m.end_tick<=m.start_tick || m.start_tick<r.delivery_tick ||
                        double(m.end_tick-m.start_tick)/SimulationClock::TicksPerSecond+0.02<work/tray_work_power_w ||
                        m.energy_j!=work || !std::isfinite(m.measurement))
                        throw std::runtime_error("invalid metrology timing/work");
                    *dst=m;
                }
            }
            if (const auto* v=e.find("xrf_install_v1")) {
                const auto tick=detail::int64_from_json(*v);
                if (r.link_stages.size()!=3 || !r.refinement_evidence ||
                    link_kind(r.link_stages[0].measurement)!=1 ||
                    !link_qc_pass(r.link_stages[0].measurement,r.link_stages[2].measurement) ||
                    tick<=0 || tick<r.link_stages[2].end_tick)
                    throw std::runtime_error("invalid XRF installation");
                r.xrf_install_tick=tick;
            }
            if (const auto* v=e.find("drop_test_v1")) {
                const auto tick=detail::int64_from_json(*v);
                if (!r.source_radius_m || !r.mechanical_model_version || tick<=0 || tick<r.delivery_tick ||
                    (!r.crush_trials.empty() && r.crush_trials.back().fractured && tick>r.crush_trials.back().tick) ||
                    (r.phase_evidence && r.phase_evidence->melted && tick>r.phase_evidence->start_tick))
                    throw std::runtime_error("invalid drop test");
                r.drop_test_tick=tick;
            }
            if (const auto* v=e.find("outgas_test_v1")) {
                const auto tick=detail::int64_from_json(*v);
                if (!r.source_radius_m || !r.mechanical_model_version || tick<=0 || tick<r.delivery_tick ||
                    (!r.crush_trials.empty() && r.crush_trials.back().fractured && tick>r.crush_trials.back().tick) ||
                    (r.phase_evidence && r.phase_evidence->melted && tick>r.phase_evidence->start_tick))
                    throw std::runtime_error("invalid outgassing test");
                r.outgas_test_tick=tick;
            }
            if (const auto* v=e.find("gas_capture_v1")) {
                TrayStage s{detail::int64_from_json(v->require("start_tick")),detail::int64_from_json(v->require("end_tick")),
                    v->require("energy_j").as_double(),v->require("measurement").as_double()};
                // A crushed specimen gives the gas left in its fragments, once the gas of its
                // rock is known; which sample measured that is checked when all are read.
                const bool crushed=!r.crush_trials.empty() && r.crush_trials.back().fractured;
                const double energy=leftover_energy_j_v1(r.source_body_id,r.collected_mass_kg,crushed);
                const double gas=leftover_gas_kg_v1(r.source_body_id,r.collected_mass_kg,crushed);
                const auto raw=data.probe.material_inventory_kg.find(crushed?campaign_fragment_lot(r.lot_id):r.lot_id);
                const double raw_kg=raw==data.probe.material_inventory_kg.end()?0.0:raw->second;
                if ((!r.outgas_test_tick && !crushed) || (r.outgas_test_tick && s.start_tick<*r.outgas_test_tick) || s.end_tick<=s.start_tick ||
                    (crushed && e.find("fragment_screen_v1")) || outgas_measured_fraction_v1(r.source_body_id)<propellant_min_fraction ||
                    std::abs(s.energy_j-energy)>1e-6 || s.measurement!=gas ||
                    double(s.end_tick-s.start_tick)/SimulationClock::TicksPerSecond+0.02<energy/capture_power_w ||
                    (!r.crush_trials.empty() && r.crush_trials.back().tick>s.start_tick) ||
                    // Rock that was heated and stayed solid still holds its gas, so only a
                    // melt, or heating during the capture itself, rules the capture out.
                    (r.phase_evidence && r.phase_evidence->start_tick<s.end_tick &&
                        (r.phase_evidence->melted || r.phase_evidence->end_tick>s.start_tick)) ||
                    raw_kg>r.collected_mass_kg-gas+1e-12)
                    throw std::runtime_error("invalid gas capture");
                r.gas_capture=s;
            }
            if (const auto* v=e.find("vibration_install_v1")) {
                const auto tick=detail::int64_from_json(*v);
                if (r.link_stages.size()!=3 || !r.refinement_evidence ||
                    link_kind(r.link_stages[0].measurement)!=1 ||
                    !link_qc_pass(r.link_stages[0].measurement,r.link_stages[2].measurement) ||
                    tick<=0 || tick<r.link_stages[2].end_tick)
                    throw std::runtime_error("invalid vibration sensor installation");
                r.vibration_install_tick=tick;
            }
            if (const auto* v=e.find("tap_test_v1")) {
                const auto tick=detail::int64_from_json(*v);
                if (!r.source_radius_m || !r.mechanical_model_version || tick<=0 || tick<r.delivery_tick ||
                    (!r.crush_trials.empty() && r.crush_trials.back().fractured && tick>r.crush_trials.back().tick) ||
                    (r.phase_evidence && r.phase_evidence->melted && tick>r.phase_evidence->start_tick))
                    throw std::runtime_error("invalid tap test");
                r.tap_test_tick=tick;
            }
            if (const auto* v=e.find("reaction_test_v1")) {
                const auto tick=detail::int64_from_json(*v);
                if (!r.source_radius_m || !r.mechanical_model_version || !r.electrical_tick || tick<*r.electrical_tick || tick<r.delivery_tick ||
                    (!r.crush_trials.empty() && r.crush_trials.back().fractured && tick>r.crush_trials.back().tick) ||
                    std::find(data.opening_upgrades.begin(),data.opening_upgrades.end(),"reaction-cell")==data.opening_upgrades.end())
                    throw std::runtime_error("invalid reaction test");
                r.reaction_test_tick=tick;
            }
            if (const auto* v=e.find("xrf_calibration_v1")) {
                const auto tick=detail::int64_from_json(*v);
                if (!r.xrf_install_tick || tick<*r.xrf_install_tick)
                    throw std::runtime_error("XRF reference check without installation");
                r.xrf_calibration_tick=tick;
            }
            if (const auto* v=e.find("fragment_screen_install_v1")) {
                const auto tick=detail::int64_from_json(*v);
                if (r.link_stages.size()!=3 || !r.refinement_evidence ||
                    link_kind(r.link_stages[0].measurement)!=1 ||
                    !link_qc_pass(r.link_stages[0].measurement,r.link_stages[2].measurement) ||
                    tick<r.link_stages[2].end_tick)
                    throw std::runtime_error("invalid fragment screen installation");
                r.fragment_screen_install_tick=tick;
            }
            if (const auto* v=e.find("fragment_screen_v1")) {
                SpecimenProvenance::FragmentScreenEvidence f{detail::int64_from_json(v->require("tick")),
                    v->require("feed_kg").as_double(),v->require("fine_kg").as_double()};
                if (r.crush_trials.empty() || !r.crush_trials.back().fractured ||
                    f.tick<r.crush_trials.back().tick || f.feed_kg!=r.collected_mass_kg ||
                    !std::isfinite(f.fine_kg) || f.fine_kg<=0.0 || f.fine_kg>=f.feed_kg ||
                    f.fine_kg!=fragment_fine_kg_v1(r.source_body_id,f.feed_kg))
                    throw std::runtime_error("invalid fragment classification evidence");
                const auto& inv=data.probe.material_inventory_kg;
                const auto kg=[&](const std::string& lot){const auto it=inv.find(lot);return it==inv.end()?0.0:it->second;};
                if (kg(campaign_fragment_lot(r.lot_id))!=0.0)
                    throw std::runtime_error("fragment screen mass ledger");
                for (std::size_t i=0;i<2;++i) {
                    const double mass=i==0?f.fine_kg:f.feed_kg-f.fine_kg;
                    const auto input=i==0?fragment_fine_lot(r.lot_id):fragment_coarse_lot(r.lot_id);
                    const auto output=fraction_coupon_lot(r.lot_id,i==1);
                    const bool compact=e.find(i==0?"fine_compact_v1":"coarse_compact_v1")!=nullptr;
                    if (kg(input)!=(compact?0.0:mass) || kg(output)!=(compact?mass:0.0))
                        throw std::runtime_error("fraction processing mass ledger");
                }
                r.fragment_screen=f;
            }
            for (std::size_t i=0;i<2;++i) if (const auto* v=e.find(i==0?"fine_electrical_v1":"coarse_electrical_v1")) {
                SpecimenProvenance::FractionElectricalEvidence f{detail::int64_from_json(v->require("tick")),v->require("resistance_ohm").as_double()};
                if (!r.fragment_screen || f.tick<r.fragment_screen->tick ||
                    !std::isfinite(f.resistance_ohm) || f.resistance_ohm!=fraction_resistance_v1(r.source_body_id,i==1))
                    throw std::runtime_error("invalid independent fraction electrical evidence");
                r.fraction_electrical[i]=f;
            }
            for (std::size_t i=0;i<2;++i) if (const auto* v=e.find(i==0?"fine_thermal_v1":"coarse_thermal_v1")) {
                SpecimenProvenance::FractionThermalEvidence f{detail::int64_from_json(v->require("tick")),v->require("rise_k").as_double()};
                if (!r.fragment_screen || f.tick<r.fragment_screen->tick)
                    throw std::runtime_error("fraction thermal evidence before classification");
                const auto& screen=*r.fragment_screen;
                const double mass=i==0?screen.fine_kg:screen.feed_kg-screen.fine_kg;
                if (mass<fraction_thermal_min_kg || !std::isfinite(f.rise_k) ||
                    f.rise_k!=fraction_thermal_rise_v1(r.source_body_id,i==1,mass))
                    throw std::runtime_error("invalid fraction thermal evidence");
                r.fraction_thermal[i]=f;
            }
            for (std::size_t i=0;i<2;++i) if (const auto* v=e.find(i==0?"fine_compact_v1":"coarse_compact_v1")) {
                const auto tick=detail::int64_from_json(*v);
                if (!r.fragment_screen || !r.fraction_electrical[i] || !r.fraction_thermal[i] ||
                    tick<r.fraction_electrical[i]->tick || tick<r.fraction_thermal[i]->tick)
                    throw std::runtime_error("fraction processing without characterization");
                r.fraction_compact_tick[i]=tick;
            }
            for (std::size_t i=0;i<2;++i) if (const auto* v=e.find(i==0?"fine_coupon_electrical_v1":"coarse_coupon_electrical_v1")) {
                SpecimenProvenance::FractionElectricalEvidence f{detail::int64_from_json(v->require("tick")),v->require("resistance_ohm").as_double()};
                if (!r.fraction_compact_tick[i] || f.tick<*r.fraction_compact_tick[i] ||
                    !std::isfinite(f.resistance_ohm) || f.resistance_ohm!=coupon_resistance_v1(r.source_body_id,i==1))
                    throw std::runtime_error("invalid coupon electrical evidence");
                r.coupon_electrical[i]=f;
            }
            if (e.find("xrf_scan_v1") && e.find("xrf_scan_v2"))
                throw std::runtime_error("duplicate XRF scan model");
            if (const auto* v=e.find("xrf_scan_v2")?e.find("xrf_scan_v2"):e.find("xrf_scan_v1")) {
                r.xrf_scan_model_version=e.find("xrf_scan_v2")?2:1;
                const auto tick=detail::int64_from_json(v->require("tick"));
                const auto scope=v->require("scope").as_string();
                const bool fractured=!r.crush_trials.empty() && r.crush_trials.back().fractured;
                if (!r.source_radius_m || !r.mechanical_model_version || tick<r.delivery_tick ||
                    (scope!="intact" && scope!="fragments") ||
                    (scope=="fragments" && (!fractured || tick<r.crush_trials.back().tick)) ||
                    (scope=="intact" && fractured && tick>r.crush_trials.back().tick) ||
                    (r.fragment_screen && tick>r.fragment_screen->tick) ||
                    (r.phase_evidence && r.phase_evidence->melted && tick>r.phase_evidence->start_tick))
                    throw std::runtime_error("invalid XRF specimen scope");
                r.xrf_scan_tick=tick;
                r.xrf_scan_fragments=scope=="fragments";
            }
            if (r.drive_test && (r.link_stages.size()!=3 || !r.refinement_evidence ||
                link_kind(r.link_stages[0].measurement)!=1 ||
                !link_qc_pass(r.link_stages[0].measurement,r.link_stages[2].measurement) ||
                r.drive_test->start_tick<r.link_stages[2].end_tick ||
                r.drive_test->measurement!=drive_force_proxy_n(r.source_body_id)))
                throw std::runtime_error("invalid drive qualification");
            if (r.drive_install && (!r.drive_test || r.drive_test->measurement<125 ||
                r.drive_install->start_tick<r.drive_test->end_tick || r.drive_install->measurement!=0))
                throw std::runtime_error("invalid drive installation");
            if (r.thruster_form && (r.link_stages.size()!=3 || !r.refinement_evidence ||
                link_kind(r.link_stages[0].measurement)==0 ||
                !link_qc_pass(r.link_stages[0].measurement,r.link_stages[2].measurement) ||
                r.refinement_evidence->balance.retained_kg()+1e-12<thruster_input_kg() ||
                r.thruster_form->start_tick<r.link_stages[2].end_tick ||
                r.thruster_form->measurement!=thruster_part_kg()))
                throw std::runtime_error("invalid thruster fabrication");
            if (r.thrust_test && (!r.thruster_form || r.thrust_test->start_tick<r.thruster_form->end_tick ||
                std::abs(r.thrust_test->measurement-thrust_test_impulse_ns_v1(r.source_body_id)/thrust_test_duration_s_v1(r.source_body_id))>1e-9))
                throw std::runtime_error("invalid thrust qualification");
            if (r.thruster_install && (!r.thrust_test || r.thruster_install->start_tick<r.thrust_test->end_tick ||
                r.thruster_install->measurement!=0.0))
                throw std::runtime_error("invalid thruster installation");
            if (r.metrology_install && (r.link_stages.size()!=3 ||
                link_kind(r.link_stages[0].measurement)!=1 ||
                !link_qc_pass(r.link_stages[0].measurement,r.link_stages[2].measurement) ||
                r.metrology_install->start_tick<r.link_stages[2].end_tick ||
                r.metrology_install->measurement!=0.0))
                throw std::runtime_error("invalid instrument installation");
            if (r.metrology_measure) {
                const auto& m=*r.metrology_measure;
                if (!r.source_radius_m || !metrology_radius_supported(*r.source_radius_m) || !r.optical_inspection_tick ||
                    m.start_tick<*r.optical_inspection_tick || m.measurement!=metrology_volume_cm3(*r.source_radius_m))
                    throw std::runtime_error("invalid metrology evidence");
                for (const auto& trial:r.crush_trials)
                    if (trial.fractured && trial.tick<m.end_tick) throw std::runtime_error("metrology after fracture");
                if (r.phase_evidence && r.phase_evidence->start_tick<m.end_tick)
                    throw std::runtime_error("metrology after phase processing");
            }
            if (const auto* v=e.find("collector_v1")) {
                if (r.link_stages.size()!=3 || !r.refinement_evidence ||
                    link_kind(r.link_stages[0].measurement)!=1 ||
                    !link_qc_pass(r.link_stages[0].measurement,r.link_stages[2].measurement) ||
                    v->as_array().empty() || v->as_array().size()>4)
                    throw std::runtime_error("invalid collector lineage");
                auto previous=r.link_stages[2].end_tick;
                for (const auto& entry:v->as_array()) {
                    const auto i=r.solar_stages.size();
                    TrayStage s{detail::int64_from_json(entry.require("start_tick")),
                        detail::int64_from_json(entry.require("end_tick")),entry.require("energy_j").as_double(),
                        entry.require("measurement").as_double()};
                    const double expected=i==0?collector_voltage_v(r.source_body_id):i==2?collector_qc_v(r.source_body_id):0.0;
                    if (s.start_tick<previous || s.end_tick<=s.start_tick ||
                        double(s.end_tick-s.start_tick)/SimulationClock::TicksPerSecond+0.02<collector_work_j[i]/tray_work_power_w ||
                        s.energy_j!=collector_work_j[i] || s.measurement!=expected ||
                        (i>0 && r.solar_stages[0].measurement<=0) ||
                        (i==3 && r.solar_stages[2].measurement<=0))
                        throw std::runtime_error("invalid collector stage");
                    previous=s.end_tick;
                    r.solar_stages.push_back(s);
                }
            }
            r.arm = static_cast<int>(arm);
            for (const auto& b : data.static_bodies)
                if (b.body_id == r.source_body_id || (b.sample_mass_kg > 0 && b.material_id == r.lot_id))
                    throw std::runtime_error("acquired specimen still exists in world");
            for (const auto& d : data.world_deposits)
                if (d.material_id == r.lot_id) throw std::runtime_error("specimen lot collides with deposit");
            const auto it = data.probe.material_inventory_kg.find(r.lot_id);
            if (it != data.probe.material_inventory_kg.end() && it->second > r.collected_mass_kg)
                throw std::runtime_error("specimen inventory exceeds collected mass");
            data.specimen_provenance.push_back(std::move(r));
        }
        for (const auto& r : data.specimen_provenance)
            if (r.mechanical_model_version && lots.contains(campaign_fragment_lot(r.lot_id)))
                throw std::runtime_error("fragment lot collides with specimen");
    }
    if (const auto* entries = value.find("experimental_cells_v1")) {
        std::set<std::string> cell_ids, used_roles, used_parts;
        bool installed=false;
        auto inventory = [&](const std::string& key)->double {
            const auto it=data.probe.material_inventory_kg.find(key);
            return it==data.probe.material_inventory_kg.end()?0.0:it->second;
        };
        for (const auto& e : entries->as_array()) {
            ExperimentalCell c;
            const double version=e.require("version").as_double();
            if (version!=1.0 && version!=2.0)
                throw std::runtime_error("unsupported experimental cell version");
            c.response_model=static_cast<int>(version);
            c.lot_id=e.require("lot").as_string();
            const auto& roles=e.require("roles").as_array();
            if (roles.size()!=4) throw std::runtime_error("experimental cell requires four lots");
            std::array<std::string,4> sources;
            for (std::size_t i=0;i<4;++i) {
                c.role_lots[i]=roles[i].as_string();
                if (!used_roles.insert(c.role_lots[i]).second)
                    throw std::runtime_error("experimental cell duplicates a specimen role");
                const auto it=std::find_if(data.specimen_provenance.begin(),data.specimen_provenance.end(),
                    [&](const auto& r){return r.lot_id==c.role_lots[i];});
                if (it==data.specimen_provenance.end() || !it->bias_pulse ||
                    it->phase_evidence || it->cast_evidence || it->refinement_evidence ||
                    !it->crush_trials.empty() && it->crush_trials.back().fractured ||
                    it->collected_mass_kg < cell_component_mass_kg ||
                    std::abs(inventory(c.role_lots[i])-(it->collected_mass_kg-cell_component_mass_kg))>1e-7)
                    throw std::runtime_error("cell role lacks retained measured physical material");
                sources[i]=it->source_body_id;
            }
            if (c.lot_id != campaign_cell_lot(c.role_lots[0]) || !cell_ids.insert(c.lot_id).second ||
                std::abs(inventory(c.lot_id)-(e.find("battery_module_v1")?0.0:4.0*cell_component_mass_kg))>1e-8)
                throw std::runtime_error("experimental cell material ledger inconsistent");
            c.assembled_tick=detail::int64_from_json(e.require("assembled_tick"));
            c.measured_tick=detail::int64_from_json(e.require("measured_tick"));
            c.last_tick=detail::int64_from_json(e.require("last_tick"));
            const auto n=e.require("cycles").as_double();
            if (n!=0.0 && n!=1.0 && n!=2.0) throw std::runtime_error("invalid cell cycle count");
            c.cycles=static_cast<int>(n);
            c.charged=e.require("charged").as_bool();
            c.thermal_tested=e.require("thermal_tested").as_bool();
            c.open_circuit_v=e.require("ocv_v").as_double();
            c.internal_resistance_ohm=e.require("internal_ohm").as_double();
            c.buffered_energy_j=e.require("buffered_j").as_double();
            c.cumulative_charge_input_j=e.require("charge_input_j").as_double();
            c.cumulative_load_output_j=e.require("load_output_j").as_double();
            c.max_temperature_k=e.require("peak_k").as_double();
            const auto response=cell_response(c.response_model,sources);
            std::int64_t last_pulse=0;
            for (const auto& role:c.role_lots)
                for (const auto& r:data.specimen_provenance)
                    if (role==r.lot_id) last_pulse=std::max(last_pulse,r.bias_pulse->tick);
            const bool measured=c.measured_tick!=0;
            if (c.assembled_tick < last_pulse || c.last_tick < c.assembled_tick ||
                c.measured_tick < 0 || (measured && c.measured_tick < c.assembled_tick) ||
                c.last_tick < c.measured_tick || (c.cycles>0 || c.charged || c.thermal_tested) && !measured ||
                c.charged && c.cycles>=2 || c.thermal_tested && (c.cycles!=2 || c.charged) ||
                c.open_circuit_v!=(measured?response.open_circuit_v:0.0) ||
                c.internal_resistance_ohm!=(measured?response.internal_resistance_ohm:0.0) ||
                c.buffered_energy_j!=(c.charged?response.retained_charge_j:0.0) ||
                c.cumulative_charge_input_j!=cell_charge_input_j*(c.cycles+(c.charged?1:0)) ||
                c.cumulative_load_output_j!=response.discharge_to_sink_j*c.cycles ||
                c.max_temperature_k!=(c.thermal_tested?response.max_temperature_k:0.0))
                throw std::runtime_error("invalid electrochemical cell evidence");
            if (const auto* m=e.find("battery_module_v1")) {
                c.conductor_lot=m->require("conductor").as_string();
                c.insulator_lot=m->require("insulator").as_string();
                c.module_tick=detail::int64_from_json(m->require("manufactured_tick"));
                c.installed_tick=detail::int64_from_json(m->require("installed_tick"));
                c.module_mass_kg=m->require("mass_kg").as_double();
                c.base_capacity_j=m->require("base_capacity_j").as_double();
                double mass=4.0*cell_component_mass_kg;
                int kind=1;
                for (const auto& part:{c.conductor_lot,c.insulator_lot}) {
                    if (!used_parts.insert(part).second) throw std::runtime_error("reused battery part");
                    const auto it=std::find_if(data.specimen_provenance.begin(),data.specimen_provenance.end(),
                        [&](const auto& r){return campaign_link_lot(r.lot_id)==part;});
                    if (it==data.specimen_provenance.end() || !it->refinement_evidence || it->link_stages.size()!=3 ||
                        link_kind(it->link_stages[0].measurement)!=kind++ ||
                        !link_qc_pass(it->link_stages[0].measurement,it->link_stages[2].measurement) ||
                        it->link_stages[2].end_tick>=c.module_tick || inventory(part)!=0.0)
                        throw std::runtime_error("battery part evidence invalid");
                    mass+=it->refinement_evidence->balance.retained_kg();
                }
                if (c.installed_tick && data.probe.energy_capacity_j==c.base_capacity_j+battery_capacity_v1(c))
                    data.probe.energy_capacity_j=c.base_capacity_j+battery_capacity_v2(c);
                if (!cell_candidate_qualified_v1(c) || c.module_tick<=c.last_tick ||
                    c.module_mass_kg!=mass || c.installed_tick<0 ||
                    (c.installed_tick && c.installed_tick<=c.module_tick) ||
                    inventory(campaign_battery_lot(c.lot_id))!=(c.installed_tick?0.0:mass) ||
                    (!c.installed_tick && c.base_capacity_j!=0.0) ||
                    (c.installed_tick && (installed || !std::isfinite(c.base_capacity_j) || c.base_capacity_j<=0 ||
                        data.probe.energy_capacity_j!=c.base_capacity_j+battery_capacity_v2(c))))
                    throw std::runtime_error("invalid battery module ledger");
                if (c.installed_tick) installed=true;
            }
            data.experimental_cells.push_back(c);
        }
    }
    std::optional<std::int64_t> instrument_tick;
    for (const auto& r:data.specimen_provenance) if (r.metrology_install) {
        if (instrument_tick) throw std::runtime_error("duplicate metrology instrument");
        instrument_tick=r.metrology_install->end_tick;
    }
    for (const auto& r:data.specimen_provenance) if (r.metrology_measure &&
        (!instrument_tick || r.metrology_measure->start_tick<*instrument_tick))
        throw std::runtime_error("measurement without installed instrument");
    std::optional<std::int64_t> xrf_tick,xrf_ref_tick;
    for (const auto& r:data.specimen_provenance) if (r.xrf_install_tick) {
        if (xrf_tick) throw std::runtime_error("duplicate XRF installation");
        xrf_tick=r.xrf_install_tick;
        xrf_ref_tick=r.xrf_calibration_tick;
    }
    for (const auto& r:data.specimen_provenance) if (r.xrf_scan_tick &&
        (!xrf_ref_tick || *r.xrf_scan_tick<*xrf_ref_tick))
        throw std::runtime_error("XRF scan without prior reference check");
    std::optional<std::int64_t> vibration_tick;
    for (const auto& r:data.specimen_provenance) if (r.vibration_install_tick) {
        if (vibration_tick) throw std::runtime_error("duplicate vibration sensor installation");
        vibration_tick=r.vibration_install_tick;
    }
    for (const auto& r:data.specimen_provenance) if (r.tap_test_tick && (!vibration_tick || *r.tap_test_tick<*vibration_tick))
        throw std::runtime_error("tap test without installed vibration sensor");
    std::optional<std::int64_t> screen_tick;
    for (const auto& r:data.specimen_provenance) if (r.fragment_screen_install_tick) {
        if (screen_tick) throw std::runtime_error("duplicate fragment screen");
        screen_tick=r.fragment_screen_install_tick;
    }
    for (const auto& r:data.specimen_provenance) if (r.fragment_screen &&
        (!screen_tick || r.fragment_screen->tick<*screen_tick))
        throw std::runtime_error("fragment classification without installed screen");
    // Mine slice 4: every test portion (loose or banked) was cache rock, so
    // its mass counts against what the outcrop gave up.
    const auto portion_kg=[&](const std::string& outcrop) {
        const auto prefix=outcrop+":portion-";
        std::unordered_map<std::string,double> seen;
        for (const auto& b:data.static_bodies) if (b.body_id.starts_with(prefix)) seen[b.body_id]=b.sample_mass_kg;
        for (const auto& r:data.specimen_provenance) if (r.source_body_id.starts_with(prefix)) seen[r.source_body_id]=r.collected_mass_kg;
        double kg=0.0;
        for (const auto& [id,mass]:seen) kg+=mass;
        return kg;
    };
    // Mine slice 5: rock a worker bot carries came out of its outcrop too.
    const auto bot_cargo_kg=[&](const std::string& outcrop) {
        double kg=0.0;
        for (const auto& b:data.worker_bots) if (b.outcrop_id==outcrop) kg+=b.cargo_kg;
        return kg;
    };
    // Slice 5A: rock baked for propellant left its outcrop too.
    const auto baked_kg=[&](const std::string& outcrop) {
        double kg=0.0;
        for (const auto& b:data.bulk_degas_batches) if (b.outcrop_id==outcrop) kg+=b.rock_kg;
        for (const auto& l:data.furnace_loads) if (l.outcrop_id==outcrop) kg+=l.rock_kg;
        if (data.furnace_tender && data.furnace_tender->outcrop_id==outcrop) kg+=data.furnace_tender->cargo_kg;
        return kg;
    };
    // Teach and Send Mk I: rock the other player gave counts beside what this outcrop
    // gave up; rock on its way to them is still ours, and cannot be here as well.
    const auto had_kg=[&](const auto& d) {
        const auto key="bulk:"+d.body_id;
        return d.extracted_kg+data.neighbour.given_kg(key)-data.neighbour.away_kg(key);
    };
    for (const auto& p:data.neighbour.outbox) if (p.key.starts_with("bulk:") &&
        std::none_of(data.world_deposits.begin(),data.world_deposits.end(),[&](const auto& d){
            return "bulk:"+d.body_id==p.key && d.material_id=="outcrop:"+d.body_id && had_kg(d)>=-1e-9;}))
        throw std::runtime_error("a parcel of rock nobody dug");
    for (const auto& d:data.world_deposits) if (d.material_id=="outcrop:"+d.body_id && bot_cargo_kg(d.body_id)>had_kg(d)+1e-9)
        throw std::runtime_error("worker bot cargo without its outcrop");
    // A bot's bit is the whole intact mass of one hard lot, like a fitted bit.
    // Mine slice 8: upgrades need a fabricator and a rock proven hard (a
    // banked outcrop lot that survived the 750 N crush); a hard-faced bit is
    // the probe's fitted bit or a miner's bit.
    const auto mounted_filters=std::count_if(data.specimen_provenance.begin(),data.specimen_provenance.end(),[](const auto& r){return r.filter_stages.size()==3;});
    const bool coated_filters=std::any_of(data.specimen_provenance.begin(),data.specimen_provenance.end(),[](const auto& r){return r.filter_coat.has_value();});
    for (const auto& r:data.rock_readings) if (r.bands>(coated_filters?filter_band_count:mounted_filters)) throw std::runtime_error("rock reading in more colours than the filters mounted");
    if (!data.opening_upgrades.empty()) {
        const bool fab=std::any_of(data.opening_structures.begin(),data.opening_structures.end(),[](const auto& st){return st.kind=="fabricator";});
        // Outcrops with a banked lot that survived the 750 N crush, and with a
        // banked lot that measured as an insulator at 1 V.
        std::set<std::string> hard_src, insulating_src, clear_src;
        for (const auto& r:data.specimen_provenance) {
            const auto src=material_source_key(r.source_body_id);
            if (std::none_of(data.world_deposits.begin(),data.world_deposits.end(),[&](const auto& d){return d.body_id==src && d.material_id=="outcrop:"+src;}))
                continue;
            if (std::any_of(r.crush_trials.begin(),r.crush_trials.end(),[](const auto& t){return !t.fractured && t.force_n>=campaign_crusher_force_n(2);}))
                hard_src.insert(src);
            if (r.electrical_resistance_ohm && *r.electrical_resistance_ohm>=kOpeningInsulatorOhm) insulating_src.insert(src);
            if (!r.lens_stages.empty() && r.lens_stages[0].measurement>=scan_crystal_min_transmission) clear_src.insert(src);
        }
        // What the other player taught stands in for the pupil's own test.
        for (const auto& [rock,known]:data.neighbour.proofs) {
            if (std::none_of(data.world_deposits.begin(),data.world_deposits.end(),[&](const auto& d){return d.body_id==rock && d.material_id=="outcrop:"+rock;}))
                continue;
            if (known.contains("hard")) hard_src.insert(rock);
            if (known.contains("insulator")) insulating_src.insert(rock);
            if (known.contains("clear")) clear_src.insert(rock);
        }
        const bool hard=!hard_src.empty();
        const bool insulating=std::any_of(hard_src.begin(),hard_src.end(),[&](const auto& s){return insulating_src.contains(s);});
        const bool needs_hard=std::any_of(data.opening_upgrades.begin(),data.opening_upgrades.end(),[](const auto& u){return u!="insulated-lead";});
        if (std::find(data.opening_upgrades.begin(),data.opening_upgrades.end(),"wide-tray")!=data.opening_upgrades.end() &&
            std::none_of(data.worker_bots.begin(),data.worker_bots.end(),[](const auto& b){return b.kind=="miner";}))
            throw std::runtime_error("wide tray without a mining bot");
        if (std::find(data.opening_upgrades.begin(),data.opening_upgrades.end(),track_rollers_upgrade)!=data.opening_upgrades.end() &&
            std::none_of(data.worker_bots.begin(),data.worker_bots.end(),[](const auto& b){return b.kind=="miner";}))
            throw std::runtime_error("track rollers without a mining bot");
        if (!fab || (needs_hard && !hard)) throw std::runtime_error("upgrade without a fabricator or hard rock");
        for (const auto& u:data.opening_upgrades) {
            if (u=="wide-tray" || u==track_rollers_upgrade || u=="strong-press" || u=="reaction-cell" || u==recycler_upgrade || u==sample_changer_upgrade) continue;  // checked above
            if (u=="scan-mirror") {
                if (std::none_of(data.specimen_provenance.begin(),data.specimen_provenance.end(),[](const auto& r){return r.lens_stages.size()==4;}))
                    throw std::runtime_error("scan mirror without an installed lens");
                continue;
            }
            if (u=="fine-scan") {
                const bool crystal=std::any_of(clear_src.begin(),clear_src.end(),[&](const auto& src){
                    return hard_src.contains(src) && insulating_src.contains(src);});
                if (!crystal || std::find(data.opening_upgrades.begin(),data.opening_upgrades.end(),"scan-mirror")==data.opening_upgrades.end())
                    throw std::runtime_error("fine stage without a scan mirror or proven crystal");
                continue;
            }
            if (u=="insulated-lead") {
                if (!insulating || data.worker_bots.empty()) throw std::runtime_error("insulated lead without hard insulating rock or a bot");
                continue;
            }
            if (u=="starboard-arm") continue;  // fabricator and hard rock checked above
            if (u=="cache-wall") {
                if (std::none_of(data.opening_structures.begin(),data.opening_structures.end(),[](const auto& st){return st.kind=="cache";}))
                    throw std::runtime_error("cache wall without a cache");
                continue;
            }
            const auto lot=u.substr(15);
            const auto fitted=data.probe.material_inventory_kg.find("drill-bit:"+lot);
            const bool on_probe=fitted!=data.probe.material_inventory_kg.end() && fitted->second>0.0;
            const bool on_bot=std::any_of(data.worker_bots.begin(),data.worker_bots.end(),[&](const auto& b){return b.kind=="miner" && b.drill_bit_lot==lot;});
            if (!on_probe && !on_bot) throw std::runtime_error("hard-faced bit that is not fitted");
        }
    }
    for (const auto& b:data.worker_bots) {
        if (b.kind=="surveyor") continue;  // carries no bit
        if (b.drill_bit_lot.starts_with("bot-bit:")) {
            if (b.drill_bit_lot != worker_integral_bit_id(b.body_id) ||
                std::abs(b.drill_bit_kg-kWorkerIntegralBitKg)>1e-9)
                throw std::runtime_error("invalid integral worker bit");
            continue;
        }
        const auto r=std::find_if(data.specimen_provenance.begin(),data.specimen_provenance.end(),
            [&](const auto& p){return p.lot_id==b.drill_bit_lot;});
        const auto lot=data.probe.material_inventory_kg.find(b.drill_bit_lot);
        const auto fitted=data.probe.material_inventory_kg.find("drill-bit:"+b.drill_bit_lot);
        if (r==data.specimen_provenance.end() || std::abs(b.drill_bit_kg-r->collected_mass_kg)>1e-9 ||
            (lot!=data.probe.material_inventory_kg.end() && lot->second!=0.0) ||
            (fitted!=data.probe.material_inventory_kg.end() && fitted->second!=0.0) ||
            std::none_of(r->crush_trials.begin(),r->crush_trials.end(),[](const auto& t){
                return !t.fractured && t.force_n>=campaign_crusher_force_n(1);}))
            throw std::runtime_error("invalid worker bot drill bit");
    }
    for (const auto& b:data.static_bodies) if (b.body_id.find(":portion-")!=std::string::npos) {
        const auto outcrop=b.body_id.substr(0,b.body_id.find(":portion-"));
        if (!opening_portion_mass(b.sample_mass_kg) || b.material_id!=outcrop+"-portion-"+b.body_id.substr(b.body_id.find(":portion-")+9))
            throw std::runtime_error("invalid test portion");
    }
    for (const auto& r:data.specimen_provenance) if (r.source_body_id.find(":portion-")!=std::string::npos &&
        !opening_portion_mass(r.collected_mass_kg)) throw std::runtime_error("invalid test portion");
    for (const auto& d:data.world_deposits) if (d.material_id=="outcrop:"+d.body_id && portion_kg(d.body_id)>0.0) {
        double rock=portion_kg(d.body_id);
        const auto key="bulk:"+d.body_id;
        const auto it=data.probe.material_inventory_kg.find(key);
        if (it!=data.probe.material_inventory_kg.end()) rock+=it->second;
        for (const auto& st:data.opening_structures) {
            const auto c=st.stored_material_kg.find(key);
            if (c!=st.stored_material_kg.end()) rock+=c->second;
        }
        rock+=bot_cargo_kg(d.body_id)+baked_kg(d.body_id);
        if (rock>had_kg(d)+1e-9) throw std::runtime_error("test portions without their outcrop");
    }
    // Mine slice 2: a fitted drill bit is the whole intact mass of one hard
    // lot, and drilled bulk rock never exceeds what its outcrop gave up.
    int bits=0;
    for (const auto& [key,mass]:data.probe.material_inventory_kg) {
        if (key.starts_with("drill-bit:") && mass>0.0) {
            const auto lot=key.substr(10);
            const auto r=std::find_if(data.specimen_provenance.begin(),data.specimen_provenance.end(),
                [&](const auto& p){return p.lot_id==lot;});
            const auto it=data.probe.material_inventory_kg.find(lot);
            if (++bits>1 || r==data.specimen_provenance.end() || std::abs(mass-r->collected_mass_kg)>1e-9 ||
                (it!=data.probe.material_inventory_kg.end() && it->second!=0.0) ||
                std::none_of(r->crush_trials.begin(),r->crush_trials.end(),[](const auto& t){
                    return !t.fractured && t.force_n>=campaign_crusher_force_n(1);}))
                throw std::runtime_error("invalid drill bit");
        }
        if (key.starts_with("bulk:") && mass>0.0) {
            const auto id=key.substr(5);
            const auto d=std::find_if(data.world_deposits.begin(),data.world_deposits.end(),
                [&](const auto& w){return w.body_id==id && w.material_id=="outcrop:"+id;});
            double cached=0.0;
            for (const auto& st:data.opening_structures) {
                const auto c=st.stored_material_kg.find(key);
                if (c!=st.stored_material_kg.end()) cached+=c->second;
            }
            if (d==data.world_deposits.end() || mass+cached+portion_kg(id)+bot_cargo_kg(id)+baked_kg(id)>had_kg(*d)+1e-9)
                throw std::runtime_error("bulk rock without its outcrop");
        }
    }
    // Rock in a cache must come from a registered outcrop too.
    for (const auto& st:data.opening_structures) for (const auto& [key,kg]:st.stored_material_kg) {
        if (key==reclaimed_rock_key) {
            double back=0.0;
            for (const auto& other:data.opening_structures)
                if (const auto c=other.stored_material_kg.find(key); c!=other.stored_material_kg.end()) back+=c->second;
            if (back>data.recycler.taken_kg()*recycler_yield+1e-9) throw std::runtime_error("reclaimed rock nobody recycled");
            continue;
        }
        const auto id=key.substr(5);
        const auto d=std::find_if(data.world_deposits.begin(),data.world_deposits.end(),
            [&](const auto& w){return w.body_id==id && w.material_id=="outcrop:"+id;});
        const auto it=data.probe.material_inventory_kg.find(key);
        double total=it==data.probe.material_inventory_kg.end()?0.0:it->second;
        for (const auto& other:data.opening_structures) {
            const auto c=other.stored_material_kg.find(key);
            if (c!=other.stored_material_kg.end()) total+=c->second;
        }
        if (d==data.world_deposits.end() || total+portion_kg(id)+bot_cargo_kg(id)+baked_kg(id)>had_kg(*d)+1e-9)
            throw std::runtime_error("cached rock without its outcrop");
    }
    for (const auto& [lot,mass]:data.probe.material_inventory_kg) if (fragment_screen_reserved(lot)) {
        if (!std::any_of(data.specimen_provenance.begin(),data.specimen_provenance.end(),[&](const auto& r){
            return r.fragment_screen && (fragment_fine_lot(r.lot_id)==lot || fragment_coarse_lot(r.lot_id)==lot ||
                (r.fraction_compact_tick[0] && fraction_coupon_lot(r.lot_id,false)==lot) ||
                (r.fraction_compact_tick[1] && fraction_coupon_lot(r.lot_id,true)==lot));
        })) throw std::runtime_error("orphan fragment classification output");
    }
    for (const auto& r:data.specimen_provenance) {
        if (r.link_stages.size()<2) continue;
        const auto lot=campaign_link_lot(r.lot_id);
        bool consumed=r.metrology_install.has_value();
        if (r.xrf_install_tick) {if (consumed) throw std::runtime_error("XRF precursor reused"); consumed=true;}
        if (r.vibration_install_tick) {if (consumed) throw std::runtime_error("vibration sensor precursor reused"); consumed=true;}
        if (r.fragment_screen_install_tick) {if (consumed) throw std::runtime_error("fragment screen precursor reused"); consumed=true;}
        if (r.drive_install) {if (consumed) throw std::runtime_error("drive precursor reused"); consumed=true;}
        if (r.thruster_form) {if (consumed) throw std::runtime_error("thruster precursor reused"); consumed=true;}
        if (r.solar_stages.size()>=2) {
            if (consumed) throw std::runtime_error("collector precursor reused");
            consumed=true;
        }
        for (const auto& c:data.experimental_cells)
            if (c.module_tick && (c.conductor_lot==lot || c.insulator_lot==lot)) {
                if (consumed) throw std::runtime_error("electrical part reused");
                consumed=true;
            }
        const auto it=data.probe.material_inventory_kg.find(lot);
        const double kg=it==data.probe.material_inventory_kg.end()?0.0:it->second;
        if (kg!=(consumed?0.0:r.refinement_evidence->balance.retained_kg()))
            throw std::runtime_error("electrical part inventory inconsistent");
    }
    double installed_drive=0;
    for(const auto& r:data.specimen_provenance) if(r.drive_install) {
        if (installed_drive!=0 || !data.probe.awakening_fragment_v1) throw std::runtime_error("invalid drive mount");
        installed_drive=r.drive_test->measurement;
    }
    if (data.probe.awakening_drive_force_n!=installed_drive) throw std::runtime_error("drive rating lacks receipt");
    if (data.probe.awakening_fragment_v1 && (data.probe.velocity_mps.x!=0 || data.probe.velocity_mps.y!=0 || data.probe.velocity_mps.z!=0))
        throw std::runtime_error("opening save must be stationary");
    double installed_collector_peak=0;
    int installed_collectors=0;
    for(const auto& r:data.specimen_provenance) {
        if (r.solar_stages.size()<2) continue;
        const auto it=data.probe.material_inventory_kg.find(campaign_solar_lot(r.lot_id));
        const double kg=it==data.probe.material_inventory_kg.end()?0.0:it->second;
        if (kg!=(r.solar_stages.size()==4?0.0:r.refinement_evidence->balance.retained_kg()))
            throw std::runtime_error("collector mass ledger");
        if (r.solar_stages.size()==4) {
            if (++installed_collectors>kAwakeningCollectorMounts || !data.probe.awakening_fragment_v1) throw std::runtime_error("duplicate or unavailable collector mount");
            installed_collector_peak+=collector_peak_w(r.solar_stages[2].measurement);
        }
    }
    // Summed in receipt order; installation order can differ, so allow rounding.
    // Collectors installed before Dec 26 2026 were rated as a single coupon: bring them up to date.
    if (installed_collector_peak>0.0 && std::abs(data.probe.awakening_collector_peak_w*collector_coupons-installed_collector_peak)<=1e-9)
        data.probe.awakening_collector_peak_w=installed_collector_peak;
    if (std::abs(data.probe.awakening_collector_peak_w-installed_collector_peak)>1e-9) throw std::runtime_error("collector rating lacks receipt");
    for (const auto& [lot,mass]:data.probe.material_inventory_kg) {
        if (!solar_reserved(lot)) continue;
        if (!std::any_of(data.specimen_provenance.begin(),data.specimen_provenance.end(),[&](const auto& r){
            return r.solar_stages.size()>=2 && r.solar_stages.size()<4 && campaign_solar_lot(r.lot_id)==lot;
        })) throw std::runtime_error("orphan collector");
    }
    for (const auto& [lot,mass]:data.probe.material_inventory_kg)
        if (lot.starts_with("campaign-battery:")) {
            const bool known=std::any_of(data.experimental_cells.begin(),data.experimental_cells.end(),
                [&](const auto& c){return c.module_tick && !c.installed_tick && campaign_battery_lot(c.lot_id)==lot;});
            if (!known) throw std::runtime_error("orphan battery module");
        }
    for (const auto& [lot,mass] : data.probe.material_inventory_kg)
        if (lot.starts_with("campaign-cell:")) {
            const bool known=std::any_of(data.experimental_cells.begin(),data.experimental_cells.end(),
                [&](const auto& c){return c.lot_id==lot;});
            if (!known) throw std::runtime_error("orphan electrochemical cell inventory");
        }
    for (const auto& [lot,mass] : data.probe.material_inventory_kg) {
        if (!lot.starts_with("campaign-cast:")) continue;
        bool known = false;
        for (const auto& r : data.specimen_provenance)
            if (r.cast_evidence && campaign_cast_lot(r.lot_id) == lot) known = true;
        if (!known) throw std::runtime_error("cast inventory without provenance");
    }
    for (const auto& r : data.specimen_provenance) {
        if (!r.gas_capture || r.outgas_test_tick) continue;
        const auto rock=material_source_key(r.source_body_id);
        const bool measured=std::any_of(data.specimen_provenance.begin(),data.specimen_provenance.end(),[&](const auto& o){
                return o.outgas_test_tick && *o.outgas_test_tick<=r.gas_capture->start_tick && material_source_key(o.source_body_id)==rock;})
            || std::any_of(data.bulk_degas_batches.begin(),data.bulk_degas_batches.end(),[&](const auto& b){
                return b.outcrop_id==rock && b.end_tick<=r.gas_capture->start_tick;})
            || std::any_of(data.furnace_loads.begin(),data.furnace_loads.end(),[&](const auto& l){
                return l.outcrop_id==rock && l.taken_tick>=0 && l.taken_tick<=r.gas_capture->start_tick;});
        if (!measured) throw std::runtime_error("fragments baked before their gas was measured");
    }
    std::size_t installed_lenses = 0;
    for (const auto& r : data.specimen_provenance) if (r.lens_stages.size() == 4) ++installed_lenses;
    if (installed_lenses > 1) throw std::runtime_error("duplicate lens installation");
    {
        double captured=0.0;
        for (const auto& r : data.specimen_provenance) if (r.gas_capture) captured+=r.gas_capture->measurement;
        for (const auto& r : data.specimen_provenance) if (r.thrust_test) captured-=thrust_test_gas_kg;
        for (const auto& r : data.specimen_provenance) if (r.reaction_test_tick) captured-=reaction_gas_kg;
        for (const auto& b : data.bulk_degas_batches) captured+=b.gas_kg;
        for (const auto& l : data.furnace_loads) if (sun_furnace_gas_on_board(l)) captured+=sun_furnace_gas_kg(l);
        for (const auto& h : data.hop_flights) captured-=h.gas_kg;
        if (data.orbit) captured+=stern_gas_full_kg-data.orbit->stern_gas_kg-data.orbit->burn_gas_kg;
        // The hauler took gas from the jar and the probe; what it has not burned or brought is its own.
        if (data.orbit) {
            const auto& h=data.orbit->hauler;
            captured+=h.jar_drawn_kg-h.burned_kg-h.gas_kg-(h.cargo=="gas" ? h.hold_kg : 0.0)+rock_ice_share*h.rock_kg+voyage_got(data.orbit->voyage).ice-h.vented_kg;
            captured+=data.orbit->dock.given_gas_kg-data.orbit->works.paid_gas_kg;
            if (data.orbit->legacy) captured+=successor_gas_kg-data.orbit->legacy->gas_kg;   // one tank for another
        }
        if (captured < -1e-12) throw std::runtime_error("hops burned more gas than was captured");
        for (const auto& [lot,mass] : data.probe.material_inventory_kg) {
            if (!propellant_reserved(lot)) continue;
            if (lot!=propellant_lot || !std::isfinite(mass) || mass<0.0 || mass>captured+1e-12)
                throw std::runtime_error("propellant exceeds captured gas");
        }
    }
    // Slice 5A: every baked batch names a registered outcrop whose own sample
    // was outgas-tested before baking began, and degassed rock never exceeds
    // what those batches left behind.
    // Slice 5E: the first batch of an unmeasured outcrop is its assay bake and
    // may be any fraction; every batch after a measurement must be worth baking.
    for (std::size_t i=0;i<data.bulk_degas_batches.size();++i) {
        const auto& b=data.bulk_degas_batches[i];
        const bool outcrop=std::any_of(data.world_deposits.begin(),data.world_deposits.end(),
            [&](const auto& w){return w.body_id==b.outcrop_id && w.material_id=="outcrop:"+b.outcrop_id;});
        const bool tested=std::any_of(data.specimen_provenance.begin(),data.specimen_provenance.end(),[&](const auto& r){
            return material_source_key(r.source_body_id)==b.outcrop_id && r.outgas_test_tick && *r.outgas_test_tick<=b.start_tick;});
        const bool baked_before=std::any_of(data.bulk_degas_batches.begin(),data.bulk_degas_batches.begin()+static_cast<std::ptrdiff_t>(i),
            [&](const auto& e){return e.outcrop_id==b.outcrop_id;});
        if (!outcrop) throw std::runtime_error("bulk degassing without a registered outcrop");
        if ((tested || baked_before) && !bulk_degas_worthwhile_v1(b.outcrop_id))
            throw std::runtime_error("bulk degassing a measured dry outcrop");
    }
    // A tender stands on its own route beside its furnace, and only it can fill the jar.
    {
        const auto body=[&](const std::string& id){return std::find_if(data.static_bodies.begin(),data.static_bodies.end(),[&](const auto& b){return b.body_id==id;});};
        const auto end=data.static_bodies.end();
        if ((body(kFurnaceTenderId)!=end)!=data.furnace_tender.has_value()) throw std::runtime_error("furnace tender without its body");
        if (data.furnace_tender) {
            const auto& t=*data.furnace_tender;
            const auto hearth=body(kSunFurnaceId),dish=body(kSunFurnaceDishId),self=body(kFurnaceTenderId);
            const auto built=std::find_if(data.opening_structures.begin(),data.opening_structures.end(),[](const auto& st){return st.kind=="furnace";});
            // Driven away by hand, it is its first crumb that lies on the route, and it stands near the last one.
            const auto off_leg=[&](const Vector3d& a,const Vector3d& b){
                const auto at=t.trail.empty() ? self->center_m : t.trail.front();
                const double dx=b.x-a.x,dy=b.y-a.y,ll=dx*dx+dy*dy;
                const double u=ll<=0.0?0.0:std::clamp(((at.x-a.x)*dx+(at.y-a.y)*dy)/ll,0.0,1.0);
                return std::hypot(at.x-a.x-u*dx,at.y-a.y-u*dy);
            };
            bool ok=hearth!=end && dish!=end && built!=data.opening_structures.end() && built->built_tick<=t.built_tick &&
                self->material_id==std::string("bot:")+kFurnaceTenderId && self->radius_m==furnace_tender_radius_m && self->sample_mass_kg==0.0 &&
                self->center_m.z==furnace_tender_z_m && (t.trail.empty() || worker_leg_m(self->center_m,t.trail.back())<=3.0*worker_crumb_m);
            if (ok) {
                const auto dock=furnace_tender_dock(hearth->center_m,dish->center_m);
                ok=furnace_tender_leg_m(dock,t.dock_m)<=1e-9 && std::min(off_leg(t.dock_m,t.via_m),off_leg(t.via_m,t.stop_m))<=1e-6;
            }
            if (ok && !t.outcrop_id.empty()) {
                const auto from=std::find_if(data.world_deposits.begin(),data.world_deposits.end(),
                    [&](const auto& w){return w.body_id==t.outcrop_id && w.material_id=="outcrop:"+t.outcrop_id;});
                const auto rock=body(t.outcrop_id);
                ok=from!=data.world_deposits.end() && rock!=end && baked_kg(t.outcrop_id)<=had_kg(*from)+1e-9 &&
                    std::abs(furnace_tender_leg_m(t.stop_m,rock->center_m)-rock->radius_m-furnace_tender_radius_m-furnace_tender_stop_gap_m)<=1e-6;
            }
            if (!ok) throw std::runtime_error("furnace tender off its route or without its rock");
        }
        for (const auto& l:data.furnace_loads) if (l.by_tender && (!data.furnace_tender || l.taken_tick<data.furnace_tender->built_tick))
            throw std::runtime_error("gas taken by a tender that was not built");
        if (data.furnace_tender && !data.salvage.parts.contains("tender-sled") && data.furnace_tender->cargo_kg>furnace_tender_cargo_kg+1e-9)
            throw std::runtime_error("furnace tender over its load");
        // Nobody is in orbit without a launch: its two parts, its gas, and the time it takes.
        if (data.orbit) {
            const auto& o=*data.orbit;
            const auto tank=data.probe.material_inventory_kg.find(propellant_lot);
            if (!data.salvage.parts.contains("launch-tank") || !data.salvage.parts.contains("launch-nozzle")) throw std::runtime_error("in orbit without a launch");
            if (o.launch_tick<std::max(data.salvage.parts.at("launch-tank"),data.salvage.parts.at("launch-nozzle"))) throw std::runtime_error("launched before its parts were cast");
            if (std::abs((tank==data.probe.material_inventory_kg.end()?0.0:tank->second)-o.flight.gas_kg)>1e-6) throw std::runtime_error("the tank and the flight disagree");
        }
        // The flyer is cast from metal, and burns only gas the jar really held.
        const auto craft=body(kFlyerId);
        if ((craft!=end)!=data.flyer.has_value() || data.flyer.has_value()!=data.salvage.parts.contains("flyer")) throw std::runtime_error("flyer without its body or its casting");
        const double drawn=(data.flyer ? data.flyer->jar_drawn_kg : 0.0)+(data.orbit ? data.orbit->hauler.jar_drawn_kg : 0.0);
        if (data.flyer) {
            const auto hearth=body(kSunFurnaceId);
            const auto& f=*data.flyer;
            if (hearth==end || craft->material_id!=std::string("bot:")+kFlyerId || craft->radius_m!=flyer_radius_m || craft->sample_mass_kg!=0.0 ||
                f.built_tick!=data.salvage.parts.at("flyer") || worker_leg_m(f.pad_m,hearth->center_m)>8.0 ||
                (f.state=="parked" && (worker_leg_m(craft->center_m,f.pad_m)>0.36 || craft->center_m.z!=f.pad_m.z)) ||
                craft->center_m.z<f.pad_m.z-1e-9 || craft->center_m.z>flyer_ceiling_z_m+2.0) throw std::runtime_error("flyer out of place");
            if (drawn>furnace_jar_kg(data.furnace_loads)+1e-9) throw std::runtime_error("flyer burned gas that was never made");
        }
        if (drawn>furnace_jar_kg(data.furnace_loads)+1e-9) throw std::runtime_error("the hauler took gas that was never made");
        if (furnace_jar_kg(data.furnace_loads)-drawn>data.salvage.jar_max_kg(furnace_tender_jar_kg)+1e-9) throw std::runtime_error("furnace jar over its size");
    }
    // Furnace loads need a furnace built first and rock its outcrop really gave
    // up; after a measurement only rock worth baking goes in.
    if (!data.furnace_loads.empty()) {
        const auto built=std::find_if(data.opening_structures.begin(),data.opening_structures.end(),[](const auto& st){return st.kind=="furnace";});
        for (std::size_t i=0;i<data.furnace_loads.size();++i) {
            const auto& l=data.furnace_loads[i];
            const auto from=std::find_if(data.world_deposits.begin(),data.world_deposits.end(),
                [&](const auto& w){return w.body_id==l.outcrop_id && w.material_id=="outcrop:"+l.outcrop_id;});
            const bool known=std::any_of(data.specimen_provenance.begin(),data.specimen_provenance.end(),[&](const auto& r){
                    return material_source_key(r.source_body_id)==l.outcrop_id && r.outgas_test_tick && *r.outgas_test_tick<=l.load_tick;}) ||
                std::any_of(data.furnace_loads.begin(),data.furnace_loads.begin()+static_cast<std::ptrdiff_t>(i),[&](const auto& e){return e.outcrop_id==l.outcrop_id;});
            if (built==data.opening_structures.end() || l.load_tick<built->built_tick || from==data.world_deposits.end() ||
                baked_kg(l.outcrop_id)>had_kg(*from)+1e-9 || (known && !bulk_degas_worthwhile_v1(l.outcrop_id)))
                throw std::runtime_error("furnace load without its furnace or rock");
        }
    }
    // A fallen section lies where a cut section can come to rest, and scrap, metal
    // and cast parts never exceed what was cut, melted and poured before them.
    {
        const auto& sv=data.salvage;
        // Metal the other player gave melts nothing here, but it can be cast.
        const double metal_given=data.neighbour.given_kg(salvage_metal_lot), metal_kg=sv.metal_kg()+metal_given-data.neighbour.away_kg(salvage_metal_lot);
        const auto cut=[&](const std::string& id){return std::any_of(data.flight_core_strips.begin(),data.flight_core_strips.end(),[&](const auto& c){return c.section_id==id;});};
        for (const auto& b:data.static_bodies) {
            if (!b.body_id.starts_with("wreck-") && !b.material_id.starts_with("wreck:")) continue;
            const auto id=salvage_section_of(b.body_id);
            if (id.empty() || !cut(id) || b.material_id!=salvage_material_id(id) || b.radius_m!=salvage_hulk_radius_m || b.sample_mass_kg!=0.0 ||
                b.center_m.z!=salvage_hulk_z_m || std::none_of(salvage_rests.begin(),salvage_rests.end(),[&](const auto& r){return r.x==b.center_m.x && r.y==b.center_m.y;}))
                throw std::runtime_error("fallen section out of place");
        }
        for (const auto& [id,kg]:sv.taken_kg) if (!cut(id)) throw std::runtime_error("scrap from a section still on the wreck");
        const auto built=std::find_if(data.opening_structures.begin(),data.opening_structures.end(),[](const auto& st){return st.kind=="furnace";});
        if ((!sv.melts.empty() || !sv.parts.empty()) && built==data.opening_structures.end()) throw std::runtime_error("metal without a furnace");
        for (const auto& m:sv.melts) {
            if (m.load_tick<built->built_tick) throw std::runtime_error("metal without a furnace");
            // One thing in the hearth at a time.
            for (const auto& l:data.furnace_loads)
                if ((m.taken_tick<0 || l.load_tick<m.taken_tick) && (l.taken_tick<0 || m.load_tick<l.taken_tick)) throw std::runtime_error("metal and rock in the hearth together");
        }
        for (const auto& [id,tick]:sv.parts) {
            double poured=metal_given;
            for (const auto& m:sv.melts) if (m.taken_tick>=0 && m.taken_tick<=tick) poured+=m.kg;
            for (const auto& [other,at]:sv.parts) if (at<=tick) poured-=salvage_part(other)->metal_kg;
            if (tick<built->built_tick || poured < -1e-9) throw std::runtime_error("cast part without its metal");
        }
        if (data.probe.awakening_fan_peak_w!=(sv.parts.contains("fan-array") ? fan_array_peak_w : 0.0)) throw std::runtime_error("fan array rating lacks its casting");
        const double plates=data.orbit ? orbit_plate_kg(*data.orbit) : 0.0;
        if (sv.beyond_melting_kg()>plates+1e-9) throw std::runtime_error("more scrap than the hearth can melt");
        if (sv.scrap_kg()-plates < -1e-9 || metal_kg < -1e-9) throw std::runtime_error("more metal than was cut");
        for (const auto& [lot,mass]:data.probe.material_inventory_kg) {
            if (!salvage_reserved(lot) || mass==0.0) continue;
            const double most=lot==salvage_scrap_lot ? sv.scrap_kg()-plates : lot==salvage_metal_lot ? metal_kg : 0.0;
            if (!std::isfinite(mass) || mass<0.0 || mass>most+1e-9) throw std::runtime_error("scrap or metal nobody cut");
        }
    }
    // Slice 5B: every hop was flown by the installed thruster after gravity was
    // measured, prepaid exactly the guided-hop gas, and a full hop lasted its plan.
    if (!data.hop_flights.empty()) {
        const SpecimenProvenance* mount=nullptr;
        bool dropped=false;
        for (const auto& r : data.specimen_provenance) {
            if (r.thruster_install && r.thrust_test) mount=&r;
            if (r.drop_test_tick) dropped=true;
        }
        if (!mount || !dropped || !data.probe.awakening_fragment_v1) throw std::runtime_error("hop without an installed thruster");
        for (const auto& h : data.hop_flights) {
            // The wreck's mass when this hop flew: today's plus every section cut after it.
            double mass=data.probe.mass_kg;
            for (const auto& c : data.flight_core_strips) if (c.end_tick>h.start_tick) mass+=strip_section_v1(c.section_id)->mass_kg;
            const auto q=thrust_test_result_v1(mount->source_body_id,mass,drop_gravity_estimate_mps2());
            const auto p=q?hop_profile_v1(h.distance_m,q->thrust_n,q->mass_flow_kg_s,mass,drop_gravity_estimate_mps2()):HopProfile{};
            if (!p.valid || h.gas_kg!=p.gas_kg || (!h.aborted && static_cast<double>(h.end_tick-h.start_tick)+1.0<p.total_s*SimulationClock::TicksPerSecond))
                throw std::runtime_error("hop gas or duration does not match its plan");
        }
    }
    // Slice 5C: the opening wreck weighs its original mass less exactly the
    // sections cut free, each cut after gravity was measured and never mid-hop.
    if (data.probe.awakening_fragment_v1) {
        double expected=opening_wreck_mass_kg;
        for (const auto& c : data.flight_core_strips) expected-=strip_section_v1(c.section_id)->mass_kg;
        if (data.probe.mass_kg!=expected) throw std::runtime_error("opening wreck mass does not match its cut sections");
    } else if (!data.flight_core_strips.empty()) throw std::runtime_error("flight core cuts outside the opening");
    if (!data.flight_core_strips.empty()) {
        std::optional<std::int64_t> dropped;
        for (const auto& r : data.specimen_provenance) if (r.drop_test_tick && (!dropped || *r.drop_test_tick<*dropped)) dropped=r.drop_test_tick;
        for (const auto& c : data.flight_core_strips) {
            if (!dropped || c.start_tick<*dropped) throw std::runtime_error("flight core cut before gravity was measured");
            for (const auto& h : data.hop_flights)
                if (c.start_tick<h.end_tick && h.start_tick<c.end_tick) throw std::runtime_error("flight core cut during a hop");
        }
    }
    for (const auto& [lot,mass] : data.probe.material_inventory_kg) {
        if (!degassed_reserved(lot)) continue;
        double left=0.0;
        for (const auto& b : data.bulk_degas_batches) if (degassed_rock_lot(b.outcrop_id)==lot) left+=b.rock_kg-b.gas_kg;
        if (!std::isfinite(mass) || mass<0.0 || mass>left+1e-9) throw std::runtime_error("degassed rock without its batches");
    }
    {
        std::array<bool,filter_band_count> filled{};
        std::optional<std::int64_t> lens_installed_tick;
        for (const auto& r : data.specimen_provenance) if (r.lens_stages.size() == 4) lens_installed_tick = r.lens_stages[3].end_tick;
        int coats = 0;
        for (const auto& r : data.specimen_provenance) if (r.filter_coat) {
            if (!lens_installed_tick || r.filter_coat->start_tick < *lens_installed_tick) throw std::runtime_error("filter installed without a lens");
            if (++coats > 1) throw std::runtime_error("filters coated twice");
        }
        for (const auto& r : data.specimen_provenance) {
            if (r.filter_stages.size() < 3) continue;
            const int band = filter_band_v1(r.source_body_id);
            if (!lens_installed_tick || r.filter_stages[2].start_tick < *lens_installed_tick)
                throw std::runtime_error("filter installed without a lens");
            if (band >= filter_band_count || filled[band]) throw std::runtime_error("duplicate filter band");
            filled[band] = true;
        }
    }
    for (const auto& [lot,mass] : data.probe.material_inventory_kg) {
        if (!filter_reserved(lot)) continue;
        bool known = false;
        for (const auto& r : data.specimen_provenance)
            if (r.filter_stages.size() == 2 && campaign_filter_lot(r.lot_id) == lot) known = true;
        if (!known) throw std::runtime_error("orphan filter inventory");
    }
    for (const auto& [lot,mass] : data.probe.material_inventory_kg) {
        if (!lens_reserved(lot)) continue;
        bool known = false;
        for (const auto& r : data.specimen_provenance)
            if (r.lens_stages.size() >= 2 && (campaign_lens_lot(r.lot_id) == lot || campaign_lens_scrap_lot(r.lot_id) == lot)) known = true;
        if (!known) throw std::runtime_error("orphan lens inventory");
    }
    for (const auto& [lot,mass] : data.probe.material_inventory_kg) {
        if (!refinement_reserved(lot)) continue;
        bool known = false;
        for (const auto& r : data.specimen_provenance)
            if (r.refinement_evidence && (campaign_refined_lot(r.lot_id) == lot || campaign_residue_lot(r.lot_id) == lot)) known = true;
        if (!known) throw std::runtime_error("refinement inventory without provenance");
    }
    {
        std::size_t installed_thrusters=0;
        const auto kg=[&](const std::string& lot){const auto it=data.probe.material_inventory_kg.find(lot);return it==data.probe.material_inventory_kg.end()?0.0:it->second;};
        for (const auto& r:data.specimen_provenance) {
            if (r.thruster_install && (++installed_thrusters>1 || !data.probe.awakening_fragment_v1))
                throw std::runtime_error("duplicate or unavailable thruster mount");
            const double part=r.thruster_form && !r.thruster_install?thruster_part_kg():0.0;
            const double scrap=r.thruster_form?r.refinement_evidence->balance.retained_kg()-thruster_part_kg():0.0;
            if (std::abs(kg(campaign_thruster_lot(r.lot_id))-part)>1e-12 || std::abs(kg(campaign_thruster_scrap_lot(r.lot_id))-scrap)>1e-12)
                throw std::runtime_error("thruster mass ledger");
        }
        for (const auto& [lot,mass]:data.probe.material_inventory_kg) {
            if (!thruster_reserved(lot)) continue;
            if (!std::any_of(data.specimen_provenance.begin(),data.specimen_provenance.end(),[&](const auto& r){
                return r.thruster_form && (campaign_thruster_lot(r.lot_id)==lot || campaign_thruster_scrap_lot(r.lot_id)==lot);
            })) throw std::runtime_error("orphan thruster inventory");
        }
    }
    std::size_t installed_trays=0;
    for (const auto& r:data.specimen_provenance) if (r.tray_stages.size()==4) ++installed_trays;
    if (installed_trays>1) throw std::runtime_error("duplicate tray installation");
    for (const auto& [lot,mass]:data.probe.material_inventory_kg) {
        if (!tray_reserved(lot)) continue;
        bool known=false;
        for (const auto& r:data.specimen_provenance)
            if (r.tray_stages.size()>=2 && r.tray_stages.size()<4 && campaign_tray_lot(r.lot_id)==lot) known=true;
        if (!known) throw std::runtime_error("orphan tray inventory");
    }
    for (const auto& [lot,mass]:data.probe.material_inventory_kg) {
        if (!link_reserved(lot)) continue;
        bool known=false;
        for (const auto& r:data.specimen_provenance)
            if (r.link_stages.size()>=2 && campaign_link_lot(r.lot_id)==lot) known=true;
        if (!known) throw std::runtime_error("orphan electrical component inventory");
    }
    for (const auto& b : data.static_bodies)
        if (b.material_id.starts_with("campaign-cast:") || salvage_reserved(b.material_id) || refinement_reserved(b.material_id) || tray_reserved(b.material_id) || link_reserved(b.material_id) || battery_reserved(b.material_id) || solar_reserved(b.material_id) || fragment_screen_reserved(b.material_id) || lens_reserved(b.material_id) || propellant_reserved(b.material_id) || thruster_reserved(b.material_id) || degassed_reserved(b.material_id) || filter_reserved(b.material_id)) throw std::runtime_error("cast identity in world");
    for (const auto& d : data.world_deposits)
        if (d.material_id.starts_with("campaign-cast:") || salvage_reserved(d.material_id) || refinement_reserved(d.material_id) || tray_reserved(d.material_id) || link_reserved(d.material_id) || battery_reserved(d.material_id) || solar_reserved(d.material_id) || fragment_screen_reserved(d.material_id) || lens_reserved(d.material_id) || propellant_reserved(d.material_id) || thruster_reserved(d.material_id) || degassed_reserved(d.material_id) || filter_reserved(d.material_id)) throw std::runtime_error("cast identity in deposit");
    data.port_manipulator_arm =
        detail::manipulator_arm_state_from_json(value.require("port_manipulator_arm"));
    data.starboard_manipulator_arm =
        detail::manipulator_arm_state_from_json(value.require("starboard_manipulator_arm"));
    // Additive v1 field (see ProbeSaveData's comment): absent entirely on a
    // save captured before this cycle existed, read back as a fresh Idle
    // cycle (default-constructed) rather than requiring a schema migration.
    if (const JsonValue* cycle_value = value.find("restoration_objective_cycle")) {
        data.restoration_objective_cycle = detail::restoration_objective_cycle_from_json(*cycle_value);
    }
    // Additive v1 field (see ProbeSaveData's comment): absent entirely on a
    // save captured before this reward state existed, read back as a
    // fresh ProgressionRewardState (0 rewarded) rather than requiring a
    // schema migration.
    if (const JsonValue* reward_value = value.find("restoration_reward")) {
        data.restoration_reward = detail::progression_reward_state_from_json(*reward_value);
    }
    // Additive v1 field (see ProbeSaveData's comment): absent entirely on a
    // save captured before this job existed, read back as a fresh Idle job
    // (default-constructed) rather than requiring a schema migration.
    if (const JsonValue* job_value = value.find("material_processing_job")) {
        data.material_processing_job = detail::material_processing_job_status_from_json(*job_value);
    }
    if (const JsonValue* e = value.find("lab_program_v1")) {
        auto& p = data.lab_program;
        p.working = e->require("working").as_bool();
        for (const auto& id : e->require("tests").as_array()) p.tests.push_back(id.as_string());
        for (const auto& lot : e->require("kept").as_array()) p.kept.push_back(lot.as_string());
        p.last_tick = detail::int64_from_json(e->require("last_tick"));
        p.reports = detail::int64_from_json(e->require("reports"));
        if (const auto* v = e->find("cut")) p.cut = v->as_bool();
        if (const auto* v = e->find("fetch")) p.fetch = v->as_bool();
        if (const auto* v = e->find("project")) {
            p.project = true;
            for (const auto& j : v->require("jobs").as_array()) p.jobs.push_back({j.require("lot").as_string(), j.require("test").as_string()});
            for (const auto& lot : v->require("spare").as_array()) p.spare.push_back(lot.as_string());
        }
        const auto distinct = [](const auto& list) { return std::set<std::string>(list.begin(), list.end()).size() == list.size(); };
        if (std::find(data.opening_upgrades.begin(), data.opening_upgrades.end(), sample_changer_upgrade) == data.opening_upgrades.end() ||
            !std::all_of(p.tests.begin(), p.tests.end(), lab_test_known) || !distinct(p.tests) || !distinct(p.kept) ||
            p.last_tick < 0 || p.reports < 0 || (p.working && p.tests.empty() && !p.project) ||
            !std::all_of(p.jobs.begin(), p.jobs.end(), [](const auto& j) { return lab_test_known(j.test); }) || !distinct(p.spare) || (p.fetch && !p.cut))
            throw std::runtime_error("invalid laboratory program");
    }
    if (!data.recycler.empty()) {
        const auto& r = data.recycler;
        if (std::find(data.opening_upgrades.begin(), data.opening_upgrades.end(), recycler_upgrade) == data.opening_upgrades.end())
            throw std::runtime_error("recycler orders without a recycler");
        for (const auto& t : r.taken) {
            const auto root = recycle_root(t.lot);
            const bool known = std::any_of(data.specimen_provenance.begin(), data.specimen_provenance.end(), [&](const auto& p) {
                return p.lot_id == root && (t.lot != root || t.kg < p.collected_mass_kg); });
            const bool cell = std::any_of(data.experimental_cells.begin(), data.experimental_cells.end(),
                [&](const auto& c) { return c.lot_id == t.lot && cell_failed(c); });
            const bool is_cell = t.lot.starts_with("campaign-cell:");
            if (is_cell ? !cell : !known) throw std::runtime_error("recycled lot without a history");
            data.probe.material_inventory_kg.erase(t.lot);
        }
        const auto held = data.probe.material_inventory_kg.find(r.lot);
        if (!std::isfinite(r.done_j) || r.done_j < 0.0 ||
            (r.lot.empty() ? r.done_j != 0.0 : held == data.probe.material_inventory_kg.end() || r.done_j > recycler_need_j(held->second)))
            throw std::runtime_error("invalid recycler job");
    }
    return data;
}

// Reads every field this schema version writes, then requires the parsed
// value to carry no other top-level keys. This makes an unrecognized
// top-level field (most plausibly a save written by a newer save_version
// this build does not know how to migrate) fail loudly at the version
// check below rather than being silently ignored.
[[nodiscard]] inline JsonValue save_game_to_json(const SaveGameV1& save) {
    JsonValue object = JsonValue::make_object();
    object.set("save_version", JsonValue(static_cast<std::int64_t>(save.save_version)));
    object.set("simulation_tick", detail::int64_to_json(save.simulation_tick));
    object.set("universe_seed", detail::int64_to_json(save.universe_seed));
    object.set("generation_algorithm_version", JsonValue(static_cast<std::int64_t>(save.generation_algorithm_version)));
    JsonValue probes = JsonValue::make_array();
    for (const auto& probe : save.probes) {
        probes.push_back(probe_save_data_to_json(probe));
    }
    object.set("probes", std::move(probes));
    JsonValue lineages = JsonValue::make_array();
    for (const auto& record : save.lineages) {
        lineages.push_back(detail::lineage_record_to_json(record));
    }
    object.set("lineages", std::move(lineages));
    JsonValue generated_regions = JsonValue::make_array();
    for (const auto& region : save.generated_regions) {
        generated_regions.push_back(detail::generated_region_record_to_json(region));
    }
    object.set("generated_regions", std::move(generated_regions));
    return object;
}

[[nodiscard]] inline SaveGameV1 save_game_from_json(const JsonValue& value) {
    const std::int64_t save_version = value.require("save_version").as_int64();
    if (save_version != kSaveFormatVersion) {
        throw std::runtime_error(
            "unsupported save_version " + std::to_string(save_version) +
            " (this build supports version " + std::to_string(kSaveFormatVersion) + " only)");
    }
    SaveGameV1 save;
    save.save_version = static_cast<int>(save_version);
    save.simulation_tick = detail::int64_from_json(value.require("simulation_tick"));
    save.universe_seed = detail::int64_from_json(value.require("universe_seed"));
    const std::int64_t generation_algorithm_version =
        value.require("generation_algorithm_version").as_int64();
    if (generation_algorithm_version < 1 ||
        generation_algorithm_version > static_cast<std::int64_t>(std::numeric_limits<int>::max())) {
        throw std::runtime_error("generation_algorithm_version must be a positive supported integer");
    }
    save.generation_algorithm_version = static_cast<int>(generation_algorithm_version);

    // Stable IDs are campaign identity, not presentation labels. Reject an
    // empty or duplicated probe ID at the persistence boundary so a future
    // lineage/player/infrastructure record can never ambiguously reference
    // one of several loaded bodies with the same identity.
    std::unordered_set<std::string> probe_ids;
    for (const auto& probe_value : value.require("probes").as_array()) {
        ProbeSaveData probe = probe_save_data_from_json(probe_value);
        if (probe.probe.probe_id.empty()) {
            throw std::runtime_error("persisted probe_id must not be empty");
        }
        if (!probe_ids.insert(probe.probe.probe_id).second) {
            throw std::runtime_error(
                "duplicate persisted probe_id: " + probe.probe.probe_id);
        }
        for (const auto& b : probe.bulk_degas_batches)
            if (b.end_tick > save.simulation_tick) throw std::runtime_error("future bulk degassing batch");
        for (const auto& l : probe.furnace_loads)
            if (l.load_tick > save.simulation_tick || l.taken_tick > save.simulation_tick || l.collected_tick > save.simulation_tick) throw std::runtime_error("future furnace load");
        if (probe.orbit && probe.orbit->launch_tick+static_cast<std::int64_t>(probe.orbit->burn_s*SimulationClock::TicksPerSecond) > save.simulation_tick) throw std::runtime_error("in orbit before the launch was over");
        if (probe.orbit) {   // a finished dock digs no faster than it can
            const auto& k=probe.orbit->dock;
            const auto& w=probe.orbit->works;
            const double there=static_cast<double>(save.simulation_tick-probe.orbit->launch_tick)/SimulationClock::TicksPerSecond;
            const double most=dig_most_kgps(w,dock_dig_kgps+(probe.orbit->legacy ? legacy_dig_kgps : 0.0))*there;
            if (freight_busy_s(w)>static_cast<double>(w.freighters.size())*there*w.center.freight_gain()+1e-3) throw std::runtime_error("the freighters flew more trips than they had time for");
            if (w.station.foundry_kg>foundry_share*w.station.count(0)*most+1e-6) throw std::runtime_error("the foundry found more than was dug");
            if (w.station.out()*module_make_s/works_pace_most(w)>there+1e-3) throw std::runtime_error("the station is older than its dock");
            if (probe.neighbour.lent_s>(taught_study_pace-1.0)*there+1e-3 || center_least_s(w.center,works_pace_most(w),w.study_pace_most(),probe.neighbour.lent_s)>there+1e-3) throw std::runtime_error("the control center is older than its dock");
            if (w.station.collectors*collector_make_s+std::max(0.0,w.station.spin_s)>there*w.station.count(4)+1e-3) throw std::runtime_error("the sun collectors are older than their dock");
            if (w.station.swarm.out()*seed_make_s/works_pace_most(w)>there+1e-3 || swarm_least_s(w.station.swarm)>there+1.0 || w.station.swarm.lens_paid()*lens_make_s-w.station.swarm.lens_s>there+1.0) throw std::runtime_error("the star swarm is older than its dock");
            if (const auto& f = probe.orbit->stars; f.asleep() && f.trip_share > (f.at < 0 || f.to < 0 ? beam_sail_share(w.station.swarm.lens) : sail_light_share) * (1.0 + 1e-9)) throw std::runtime_error("no beam pushes a sail that fast");
            if (w.station.great.out()*heart_make_s/works_pace_most(w)+great_least_s(w.station.great)>there+1.0) throw std::runtime_error("the great ships are older than their dock");
            if (w.family.clock_s>there+1e-3) throw std::runtime_error("the family left before there was a dock");
            if ((w.child.pieces+w.body.pieces+successor_pieces*w.gone_before())*successor_piece_s+w.child.piece_s+std::max(0.0,w.child.gone_s)>there+1e-3) throw std::runtime_error("the successor is older than its dock");
            if (w.yard.least_s()>there+1e-3) throw std::runtime_error("the yard built more than it had time for");
            const auto fetched=freight_got(w);
            // What it made was partly paid from its own stores.
            // What the other player sent was not dug here; what was sent to them was.
            const auto& n=probe.neighbour;
            const double gas=n.away_kg(parcel_dock_gas)-n.given_kg(parcel_dock_gas)+k.gas_kg+k.given_gas_kg+w.cost_gas_kg()-w.paid_gas_kg, iron=n.away_kg(parcel_dock_iron)-n.given_kg(parcel_dock_iron)+k.iron_kg+k.given_iron_kg+w.cost_iron_kg()-w.paid_iron_kg+probe.orbit->world.paid_dock_kg+probe.orbit->world.idea_dock_kg+probe.orbit->worlds.paid_dock_kg+probe.orbit->wrecks.ring.dock_kg+probe.orbit->stars.dock_kg();
            if (gas>dig_ice_most*most+fetched.ice+w.family.got_gas_kg+1e-6 || iron>(dig_iron_most+w.yard.refined())*most+fetched.iron+w.family.got_iron_kg+1e-6 || gas+iron>(rock_ice_share+rock_iron_share+w.yard.refined())*most+fetched.ice+fetched.iron+w.family.got_gas_kg+w.family.got_iron_kg+1e-6) throw std::runtime_error("the dock dug more than it had time for");
        }
        // What grows where the ship is keeps the time. Round other stars it waits for somebody to come back.
        const auto living = [&](const NewWorlds& all, bool here) {
            for (const auto& w : all.worlds) for (const auto& s : w.sites) if (s.grow.any()) {
                const auto now = grow_step_at(static_cast<double>(save.simulation_tick)/SimulationClock::TicksPerSecond);
                const auto& lived = probe.orbit->world;
                if (s.grow.step > now || (here && s.grow.step < now - 1)) throw std::runtime_error("what grows has another clock");
                if (s.grow.sown() && !lived.read()) throw std::runtime_error("seed that nobody could have written");
                for (const auto& c : s.grow.cells) if ((c.at(seed_moss) > 0.0 || c.at(seed_grass) > 0.0 || c.wood() > 0.0) && lived.readings[2] < world_read_s) throw std::runtime_error("seed that nobody could have written");
            }
            for (std::size_t i = 0; i < all.worlds.size(); ++i) for (std::size_t k = 0; k < new_site_count; ++k) if (const auto& g = all.worlds[i].sites[k].sea; g.any()) {
                const auto& lived = probe.orbit->world; const auto now = grow_step_at(static_cast<double>(save.simulation_tick)/SimulationClock::TicksPerSecond);
                if (g.step > now || (here && g.step < now - 1)) throw std::runtime_error("a sea has another clock");
                if (g.diver.in && (static_cast<int>(i) != all.at || static_cast<int>(k) != all.site)) throw std::runtime_error("nobody is in that diver");
                bool kelp = false, reef = false, swim = false;
                for (const auto& c : g.cells) { kelp = kelp || c.v[sea_kelp]; reef = reef || c.v[sea_reef]; swim = swim || c.v[sea_swimmers]; }
                if ((g.sown() && !lived.read()) || (g.sown() && lived.readings[1] < world_read_s) || (kelp && lived.readings[2] < world_read_s) || (reef && !lived.looked(4)) || (swim && !lived.looked(2))) throw std::runtime_error("seed that nobody could have written");
            }
        };
        if (probe.orbit) { living(probe.orbit->worlds, true); living(probe.orbit->stars.ours, false); for (const auto& x : probe.orbit->stars.stars) living(x.worlds, false); }
        if (probe.furnace_tender && probe.furnace_tender->built_tick > save.simulation_tick) throw std::runtime_error("future furnace tender");
        for (const auto& m : probe.salvage.melts)
            if (m.load_tick > save.simulation_tick || m.taken_tick > save.simulation_tick) throw std::runtime_error("future metal");
        for (const auto& [id, tick] : probe.salvage.parts) if (tick > save.simulation_tick) throw std::runtime_error("future cast part");
        for (const auto& h : probe.hop_flights)
            if (h.end_tick > save.simulation_tick) throw std::runtime_error("future hop flight");
        for (const auto& c : probe.flight_core_strips)
            if (c.end_tick > save.simulation_tick) throw std::runtime_error("future flight core cut");
        for (const auto& r : probe.specimen_provenance) {
            if (r.delivery_tick > save.simulation_tick ||
                (r.optical_inspection_tick && *r.optical_inspection_tick > save.simulation_tick))
                throw std::runtime_error("future specimen receipt or observation");
            if (r.electrical_tick && *r.electrical_tick > save.simulation_tick) throw std::runtime_error("future electrical evidence");
            if (r.thermal_tick && *r.thermal_tick > save.simulation_tick) throw std::runtime_error("future thermal evidence");
            if ((r.drive_test && r.drive_test->end_tick>save.simulation_tick) || (r.drive_install && r.drive_install->end_tick>save.simulation_tick)) throw std::runtime_error("future drive evidence");
            for (const auto& t:r.solar_stages) if (t.end_tick>save.simulation_tick) throw std::runtime_error("future collector evidence");
            if ((r.metrology_install && r.metrology_install->end_tick>save.simulation_tick) ||
                (r.metrology_measure && r.metrology_measure->end_tick>save.simulation_tick))
                throw std::runtime_error("future metrology evidence");
            if (r.xrf_install_tick && *r.xrf_install_tick>save.simulation_tick) throw std::runtime_error("future XRF installation");
            if (r.drop_test_tick && *r.drop_test_tick>save.simulation_tick) throw std::runtime_error("future drop test");
            if (r.outgas_test_tick && *r.outgas_test_tick>save.simulation_tick) throw std::runtime_error("future outgassing test");
            if (r.gas_capture && r.gas_capture->end_tick>save.simulation_tick) throw std::runtime_error("future gas capture");
            for (const auto* t:{&r.thruster_form,&r.thrust_test,&r.thruster_install})
                if (*t && (*t)->end_tick>save.simulation_tick) throw std::runtime_error("future thruster evidence");
            if (r.vibration_install_tick && *r.vibration_install_tick>save.simulation_tick) throw std::runtime_error("future vibration sensor installation");
            if (r.tap_test_tick && *r.tap_test_tick>save.simulation_tick) throw std::runtime_error("future tap test");
            if (r.reaction_test_tick && *r.reaction_test_tick>save.simulation_tick) throw std::runtime_error("future reaction test");
            if (r.xrf_calibration_tick && *r.xrf_calibration_tick>save.simulation_tick) throw std::runtime_error("future XRF reference check");
            if (r.xrf_scan_tick && *r.xrf_scan_tick>save.simulation_tick) throw std::runtime_error("future XRF scan");
            if ((r.fragment_screen_install_tick && *r.fragment_screen_install_tick>save.simulation_tick) ||
                (r.fragment_screen && r.fragment_screen->tick>save.simulation_tick))
                throw std::runtime_error("future fragment screen evidence");
            for (const auto& f:r.fraction_electrical) if (f && f->tick>save.simulation_tick)
                throw std::runtime_error("future fraction electrical evidence");
            for (const auto& f:r.fraction_thermal) if (f && f->tick>save.simulation_tick)
                throw std::runtime_error("future fraction thermal evidence");
            for (const auto& tick:r.fraction_compact_tick) if (tick && *tick>save.simulation_tick)
                throw std::runtime_error("future fraction processing evidence");
            for (const auto& f:r.coupon_electrical) if (f && f->tick>save.simulation_tick)
                throw std::runtime_error("future coupon electrical evidence");
            if (r.bias_pulse && r.bias_pulse->tick > save.simulation_tick) throw std::runtime_error("future electrochemical bias evidence");
            if (r.bias_pulse && r.phase_evidence && r.bias_pulse->tick > r.phase_evidence->start_tick)
                throw std::runtime_error("electrochemical bias after phase processing");
            for (const auto& t:r.link_stages) if (t.end_tick>save.simulation_tick) throw std::runtime_error("future electrical component evidence");
            for (const auto& t:r.tray_stages) if (t.end_tick>save.simulation_tick) throw std::runtime_error("future tray evidence");
            for (const auto& t:r.lens_stages) if (t.end_tick>save.simulation_tick) throw std::runtime_error("future lens evidence");
            for (const auto& t:r.filter_stages) if (t.end_tick>save.simulation_tick) throw std::runtime_error("future filter evidence");
            if (r.filter_coat && r.filter_coat->end_tick>save.simulation_tick) throw std::runtime_error("future filter evidence");
            if (r.refinement_evidence && r.refinement_evidence->cycle.end_tick > save.simulation_tick) throw std::runtime_error("future refinement evidence");
            if (r.cast_evidence && r.cast_evidence->end_tick > save.simulation_tick) throw std::runtime_error("future cast evidence");
            if (r.phase_evidence && r.phase_evidence->end_tick > save.simulation_tick) throw std::runtime_error("future phase evidence");
            for (const auto& t : r.crush_trials)
                if (t.tick > save.simulation_tick) throw std::runtime_error("future crush evidence");
        }
        for (const auto& c:probe.experimental_cells)
            if (c.last_tick>save.simulation_tick || c.assembled_tick>save.simulation_tick || c.module_tick>save.simulation_tick || c.installed_tick>save.simulation_tick)
                throw std::runtime_error("future electrochemical cell evidence");
        save.probes.push_back(std::move(probe));
    }

    // Additive v1 field (see SaveGameV1's comment): absent entirely on a
    // save captured before lineage records existed, read back as empty.
    // Validated fail-closed against this same save's persisted probe_ids
    // rather than trusted verbatim, since hand-edited JSON could otherwise
    // reference a probe that was never actually persisted.
    if (const JsonValue* lineages_value = value.find("lineages")) {
        for (const auto& lineage_value : lineages_value->as_array()) {
            save.lineages.push_back(detail::lineage_record_from_json(lineage_value));
        }
        validate_probe_lineages(save.lineages, probe_ids);
    }

    // Version 2 generated_regions and version 3 per-region structures:
    // always present by this point, since migrate_save_json_to_current
    // has already applied both explicit migrations to any
    // legacy save that lacked it. Required (not absent-tolerant) so a
    // current-version file that is missing it fails clearly rather than
    // silently losing region state.
    for (const auto& region_value : value.require("generated_regions").as_array()) {
        save.generated_regions.push_back(detail::generated_region_record_from_json(region_value));
    }
    validate_generated_regions(save.generated_regions, save.universe_seed, save.generation_algorithm_version);
    return save;
}

[[nodiscard]] inline std::string serialize_save_game(const SaveGameV1& save) {
    return save_game_to_json(save).dump();
}

// Ordered migration boundary for campaign saves. v1 was the first persisted
// schema, with an empty production registry; v2 (issue #270) added
// generated regions and v3 adds player-built structure records to each
// region with an explicit no-loss v2->v3 migration. Later schema bumps
// register their own explicit,
// deterministic, contiguous vN -> vN+1 transforms with fixture coverage
// rather than teaching the normal parser to silently accept historical
// shapes.
using SaveMigrationTransform = JsonValue (*)(const JsonValue&);

struct SaveMigrationStep {
    int source_version{0};
    int target_version{0};
    SaveMigrationTransform transform{nullptr};
};

struct SaveMigrationResult {
    int source_version{kSaveFormatVersion};
    int target_version{kSaveFormatVersion};
    std::vector<int> applied_target_versions{};
    std::string canonical_json{};
};

[[nodiscard]] inline SaveMigrationResult apply_ordered_save_migrations(
        JsonValue value,
        int target_version,
        const std::vector<SaveMigrationStep>& steps) {
    const std::int64_t raw_source_version = value.require("save_version").as_int64();
    if (raw_source_version < 1 ||
        raw_source_version > static_cast<std::int64_t>(std::numeric_limits<int>::max())) {
        throw std::runtime_error(
            "unsupported legacy save_version " + std::to_string(raw_source_version) +
            " (no explicit migration path is registered)");
    }

    const int source_version = static_cast<int>(raw_source_version);
    if (target_version < source_version) {
        throw std::runtime_error(
            "cannot migrate save_version " + std::to_string(source_version) +
            " backward to " + std::to_string(target_version));
    }

    std::vector<const SaveMigrationStep*> by_source(
        static_cast<std::size_t>(target_version + 1), nullptr);
    for (const auto& step : steps) {
        if (step.source_version < 1 || step.target_version != step.source_version + 1) {
            throw std::runtime_error(
                "save migration steps must be contiguous vN -> vN+1 transforms");
        }
        if (step.transform == nullptr) {
            throw std::runtime_error("save migration step has no transform");
        }
        if (step.source_version <= target_version) {
            auto*& slot = by_source.at(static_cast<std::size_t>(step.source_version));
            if (slot != nullptr) {
                throw std::runtime_error(
                    "duplicate save migration registered from version " +
                    std::to_string(step.source_version));
            }
            slot = &step;
        }
    }

    std::vector<int> applied_target_versions;
    int current_version = source_version;
    while (current_version < target_version) {
        if (current_version >= static_cast<int>(by_source.size()) ||
            by_source[static_cast<std::size_t>(current_version)] == nullptr) {
            throw std::runtime_error(
                "no explicit save migration registered from version " +
                std::to_string(current_version));
        }

        const SaveMigrationStep& step =
            *by_source[static_cast<std::size_t>(current_version)];
        JsonValue migrated = step.transform(value);
        const std::int64_t migrated_version =
            migrated.require("save_version").as_int64();
        if (migrated_version != step.target_version) {
            throw std::runtime_error(
                "save migration from version " + std::to_string(step.source_version) +
                " did not produce declared target version " +
                std::to_string(step.target_version));
        }

        value = std::move(migrated);
        current_version = step.target_version;
        applied_target_versions.push_back(current_version);
    }

    return SaveMigrationResult{
        source_version,
        target_version,
        std::move(applied_target_versions),
        value.dump(),
    };
}

// v1 -> v2 (issue #270): adds generated_regions. A genuine legacy v1 save
// has no such key at all; inject an empty array rather than requiring one,
// since no generated-region state could possibly have existed under v1 (the
// field itself did not exist). Guarded by find() rather than unconditional
// set() because JsonValue::set() always appends a new key instead of
// upserting an existing one -- this build's own writer (save_game_to_json)
// already emits "generated_regions" unconditionally, so a JSON value that
// happens to already carry the key (never true for a real legacy save, but
// true of e.g. a test fixture built by re-serializing an in-memory
// SaveGameV1 that explicitly set save_version back to 1) is left alone
// rather than gaining a duplicate key.
[[nodiscard]] inline JsonValue migrate_v1_generated_regions_to_v2(const JsonValue& source) {
    JsonValue migrated = source;
    migrated.replace("save_version", JsonValue(static_cast<std::int64_t>(2)));
    if (migrated.find("generated_regions") == nullptr) {
        migrated.set("generated_regions", JsonValue::make_array());
    }
    return migrated;
}

// v2 -> v3: introduced region-local player construction records. Old
// generated_regions are not discarded/reseeded: append an empty structures
// array to each existing region, retaining every observation, extraction
// delta and stable region_id. A malformed v2 regions field still fails
// closed rather than being silently replaced by an empty list.
[[nodiscard]] inline JsonValue migrate_v2_structures_to_v3(const JsonValue& source) {
    JsonValue migrated = source;
    migrated.replace("save_version", JsonValue(static_cast<std::int64_t>(3)));
    JsonValue regions = JsonValue::make_array();
    for (const auto& original : source.require("generated_regions").as_array()) {
        JsonValue region = original;
        if (region.find("structures") == nullptr) {
            region.set("structures", JsonValue::make_array());
        }
        regions.push_back(std::move(region));
    }
    migrated.replace("generated_regions", std::move(regions));
    return migrated;
}

[[nodiscard]] inline const std::vector<SaveMigrationStep>& registered_save_migrations() {
    static const std::vector<SaveMigrationStep> kRegisteredMigrations{
        SaveMigrationStep{1, 2, &migrate_v1_generated_regions_to_v2},
        SaveMigrationStep{2, 3, &migrate_v2_structures_to_v3},
    };
    return kRegisteredMigrations;
}

[[nodiscard]] inline SaveMigrationResult migrate_save_json_to_current(const std::string& text) {
    JsonValue value = JsonValue::parse(text);
    const std::int64_t source_version = value.require("save_version").as_int64();

    if (source_version > kSaveFormatVersion) {
        throw std::runtime_error(
            "unsupported future save_version " + std::to_string(source_version) +
            " (this build supports version " + std::to_string(kSaveFormatVersion) + ")");
    }

    return apply_ordered_save_migrations(
        std::move(value),
        kSaveFormatVersion,
        registered_save_migrations());
}

[[nodiscard]] inline SaveGameV1 deserialize_save_game(const std::string& text) {
    const SaveMigrationResult migrated = migrate_save_json_to_current(text);
    return save_game_from_json(JsonValue::parse(migrated.canonical_json));
}

// Bridges the persisted schema to the live runtime. capture_probe_save_data
// reads only through DamageAwareProbeRuntime's (and, for the manipulator
// arms, ManipulatorRig's) existing public accessors; restore_probe_runtime
// and restore_manipulator_rig write only through SimulationCore/
// ImpactDamageModel/ManipulatorRig's dedicated restore_from_snapshot
// factories plus the same validated mutators (add_static_sphere_body,
// install_policy, select_target) live gameplay uses, so restored state
// carries nothing that could not have been reached by legitimate play.
//
// ManipulatorRig is not composed inside DamageAwareProbeRuntime today (see
// manipulator.hpp), so it is captured/restored as a separate optional
// parameter/function rather than folded into the runtime bridge above --
// matching how a caller (e.g. the Unreal adapter) already holds both
// objects side by side rather than one owning the other.
[[nodiscard]] inline ProbeSaveData capture_probe_save_data(
        const DamageAwareProbeRuntime& runtime,
        const ManipulatorRig& manipulator_rig = ManipulatorRig{},
        const RestorationObjectiveCycle& restoration_objective_cycle = RestorationObjectiveCycle{},
        const ProgressionRewardState& restoration_reward = ProgressionRewardState{},
        const MaterialProcessingJobStatus& material_processing_job = MaterialProcessingJobStatus{}) {
    ProbeSaveData data;
    data.probe = runtime.snapshot();
    data.integrity = runtime.component_integrity();
    data.static_bodies = runtime.static_bodies();
    data.planetary_body = runtime.planetary_body();
    if (const SoftwarePolicy* active = runtime.active_policy(); active != nullptr) {
        data.policy = *active;
    }
    const TargetSelectionStatus selection = runtime.selected_target_status();
    if (selection.has_selection) {
        data.selected_target_id = selection.body_id;
    }
    data.port_manipulator_arm = manipulator_rig.arm(ManipulatorArmId::Port);
    data.starboard_manipulator_arm = manipulator_rig.arm(ManipulatorArmId::Starboard);
    data.restoration_objective_cycle = restoration_objective_cycle;
    data.restoration_reward = restoration_reward;
    data.material_processing_job = material_processing_job;
    return data;
}

[[nodiscard]] inline DamageAwareProbeRuntime restore_probe_runtime(
        const ProbeSaveData& data,
        std::int64_t simulation_tick) {
    SimulationCore core = SimulationCore::restore_from_snapshot(data.probe, simulation_tick);
    ImpactDamageModel damage = ImpactDamageModel::restore_from_snapshot(
        data.integrity, data.probe.has_contact_history, data.probe.last_contact_tick);
    DamageAwareProbeRuntime runtime =
        DamageAwareProbeRuntime::restore_from_snapshot(ProbeRuntime(std::move(core)), std::move(damage));

    for (const auto& body : data.static_bodies) {
        runtime.add_static_sphere_body(body);
    }
    if (data.planetary_body.has_value()) {
        runtime.set_planetary_body(*data.planetary_body);
    }
    if (data.policy.has_value()) {
        runtime.install_policy(*data.policy);
    }
    if (!data.selected_target_id.empty()) {
        runtime.select_target(data.selected_target_id);
    }
    return runtime;
}

// self_collision_guard is not persisted (see ProbeSaveData's comment): pass
// the same guard the caller would otherwise construct the rig with (e.g.
// manipulator_hull_contact.hpp's hull-aware guard), or omit it for a
// default-constructed rig with no guard, matching ManipulatorRig's own
// default-construction behavior.
[[nodiscard]] inline ManipulatorRig restore_manipulator_rig(
        const ProbeSaveData& data,
        ManipulatorRig::SelfCollisionGuard self_collision_guard = ManipulatorRig::SelfCollisionGuard{}) {
    return ManipulatorRig::restore_from_snapshot(
        data.port_manipulator_arm, data.starboard_manipulator_arm, std::move(self_collision_guard));
}

} // namespace everward::simulation
