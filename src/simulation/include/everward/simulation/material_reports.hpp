#pragma once
#include "everward/simulation/primitive_material_lab.hpp"
#include "everward/simulation/json_value.hpp"

namespace everward::simulation {

// LAB-01a: deterministic, read-only report projection of the existing saved
// observation journal. IDs are stable within an append-only campaign journal.
// No hidden sample profile or invented measurement is exposed.
[[nodiscard]] inline JsonValue material_reports(const std::vector<PrimitiveObservation>& journal,
                                                const std::string& lot_id) {
    auto root = JsonValue::make_object();
    root.set("schema_version", std::int64_t{1});
    root.set("sample_id", lot_id);
    auto reports = JsonValue::make_array();
    for (std::size_t i = 0; i < journal.size(); ++i) {
        const auto& o = journal[i];
        if (o.lot_id != lot_id) continue;
        auto report = JsonValue::make_object();
        report.set("report_id", std::to_string(i + 1));
        report.set("tick", o.tick);
        report.set("sample_mass_kg", o.sample_kg);
        report.set("energy_used_j", o.energy_used_j);
        report.set("resulting_lot_id", o.resulting_lot_id);
        report.set("interpretation", o.detail);
        report.set("calibration_status", "not characterized");
        report.set("uncertainty", JsonValue{});
        switch (o.test) {
            case PrimitiveTest::Inspect: report.set("method", "optical_inspection"); break;
            case PrimitiveTest::Crush: report.set("method", "crush"); break;
            case PrimitiveTest::Electrical: report.set("method", "two_terminal_resistance"); break;
            case PrimitiveTest::Thermal: report.set("method", "controlled_heat_pulse"); break;
            default: throw std::invalid_argument("unknown report method");
        }
        switch (o.outcome) {
            case PrimitiveOutcome::Observed: report.set("outcome", "observed"); break;
            case PrimitiveOutcome::Fractured: report.set("outcome", "fractured"); break;
            case PrimitiveOutcome::NoFracture: report.set("outcome", "no_fracture"); break;
            default: throw std::invalid_argument("unknown report outcome");
        }
        report.set("applied_force_n", o.applied_force_n ? JsonValue(*o.applied_force_n) : JsonValue{});
        report.set("resistance_ohm", o.measured_resistance_ohm ? JsonValue(*o.measured_resistance_ohm) : JsonValue{});
        report.set("temperature_rise_millikelvin", o.thermal_rise_millikelvin ?
            JsonValue(static_cast<std::int64_t>(*o.thermal_rise_millikelvin)) : JsonValue{});
        reports.push_back(std::move(report));
    }
    root.set("reports", std::move(reports));
    return root;
}

} // namespace everward::simulation
