#include "everward/simulation/bulk_degassing.hpp"
#include "everward/simulation/cold_gas_thruster.hpp"
#include <cassert>
#include <cmath>
#include <cstdio>
using namespace everward::simulation;
int main() {
    const std::string a = "crash-outcrop-a";
    // Outcrop A is the opening's gas-rich outcrop; B is dry.
    assert(bulk_degas_worthwhile_v1(a) && !bulk_degas_worthwhile_v1("crash-outcrop-b"));
    const double gas = bulk_degas_gas_kg_v1(a, bulk_degas_batch_kg);
    assert(std::abs(gas - bulk_degas_batch_kg * outgas_measured_fraction_v1(a)) < 1e-15 && gas > 0.01);
    // Same energy model as specimen capture, linear in mass.
    assert(std::abs(bulk_degas_energy_j_v1(a, 1.0) - 4 * bulk_degas_energy_j_v1(a, 0.25)) < 1e-9);
    assert(std::abs(bulk_degas_energy_j_v1(a, 0.25) - capture_energy_j_v1(a, 0.25)) < 1e-12);
    assert(std::abs(bulk_degas_seconds_v1(a, 0.25) * bulk_degas_power_w - bulk_degas_energy_j_v1(a, 0.25)) < 1e-9);
    // Cut samples share their outcrop's chemistry.
    assert(bulk_degas_gas_kg_v1(a + ":cut-1", bulk_degas_batch_kg) == gas);
    assert(degassed_reserved(degassed_rock_lot(a)) && !degassed_reserved("bulk:" + a));
    // Budget fact the design note quotes: all 40 kg of outcrop A is short of a 1 m hop.
    const double all_a = bulk_degas_gas_kg_v1(a, 40.0);
    assert(all_a < hop_propellant_kg_v1(1.0, 2500.0, 666.0, 0.12));
    assert(bulk_degas_energy_j_v1(a, bulk_degas_batch_kg) + 75.0 * bulk_degas_seconds_v1(a, bulk_degas_batch_kg) < 120000.0);
    // Every opening outcrop's batch, heat plus running load, fits the 120 kJ battery.
    for (const std::string id : {"a", "d", "e"}) {
        const std::string o = "crash-outcrop-" + id;
        const double kg = bulk_degas_batch_kg_v1(o);
        assert(kg == (id == "e" ? bulk_degas_batch_kg / 2 : bulk_degas_batch_kg));
        assert(bulk_degas_energy_j_v1(o, kg) + 75.0 * bulk_degas_seconds_v1(o, kg) < 120000.0);
    }
    std::printf("BULK_DEGAS_UNIT_OK batch_gas_g=%.1f batch_kj=%.1f all_A_kg=%.2f\n",
        1000 * gas, bulk_degas_energy_j_v1(a, bulk_degas_batch_kg) / 1000, all_a);
}
