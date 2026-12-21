#undef NDEBUG
#include <cassert>
#include "everward/simulation/material_reports.hpp"

using namespace everward::simulation;

int main() {
    PrimitiveObservation first{};
    first.lot_id = "lot-a";
    first.test = PrimitiveTest::Crush;
    first.outcome = PrimitiveOutcome::NoFracture;
    first.tick = 5;
    first.sample_kg = 0.1;
    first.energy_used_j = 100;
    first.applied_force_n = 10;
    first.detail = "No fracture observed";
    first.resulting_lot_id = "lot-a";
    auto other = first;
    other.lot_id = "lot-b";
    auto second = first;
    second.tick = 6;
    second.applied_force_n = 20;
    const std::vector<PrimitiveObservation> journal{first, other, second};
    const auto result = material_reports(journal, "lot-a");
    const auto restored = JsonValue::parse(result.dump());
    const auto& rows = restored.require("reports").as_array();
    assert(rows.size() == 2);
    assert(rows[0].require("report_id").as_string() == "1");
    assert(rows[1].require("report_id").as_string() == "3");
    assert(rows[1].require("applied_force_n").as_double() == 20);
    assert(rows[0].require("resistance_ohm").is_null());
    assert(rows[0].require("uncertainty").is_null());
    assert(rows[0].require("outcome").as_string() == "no_fracture");
    assert(material_reports(journal, "missing").require("reports").as_array().empty());
    auto electrical = first;
    electrical.test = PrimitiveTest::Electrical;
    electrical.outcome = PrimitiveOutcome::Observed;
    electrical.applied_force_n.reset();
    electrical.measured_resistance_ohm = 10;
    const auto electrical_report = material_reports({electrical}, "lot-a");
    assert(electrical_report.require("reports").as_array()[0].require("resistance_ohm").as_double() == 10);
    assert(electrical_report.require("reports").as_array()[0].require("applied_force_n").is_null());
    return 0;
}
