#undef NDEBUG
#include "everward/simulation/thrust_qualification.hpp"
#include <cassert>
#include <cmath>
#include <limits>
using everward::simulation::qualify_thrust_v1;
int main() {
    const auto result = qualify_thrust_v1(900.0, 900.0 / 700.0, 2.0, 2500.0, 0.12);
    assert(result);
    assert(std::abs(result->thrust_n - 450.0) < 1e-9);
    assert(std::abs(result->exhaust_speed_m_s - 700.0) < 1e-9);
    assert(std::abs(result->mass_flow_kg_s - 450.0 / 700.0) < 1e-9);
    assert(result->exceeds_hover);
    assert(!qualify_thrust_v1(300.0, 1.0, 1.0, 2500.0, 0.12)->exceeds_hover);
    assert(!qualify_thrust_v1(299.0, 1.0, 1.0, 2500.0, 0.12)->exceeds_hover);
    assert(!qualify_thrust_v1(1.0, 0.0, 1.0, 2500.0, 0.12));
    assert(!qualify_thrust_v1(1.0, 1.0, -1.0, 2500.0, 0.12));
    assert(!qualify_thrust_v1(1.0, 1.0, 1.0, 0.0, 0.12));
    assert(!qualify_thrust_v1(1.0, 1.0, 1.0, 2500.0, 0.0));
    assert(!qualify_thrust_v1(std::numeric_limits<double>::quiet_NaN(), 1.0, 1.0, 2500.0, 0.12));
    assert(!qualify_thrust_v1(1.0, 1.0, 1.0, 2500.0, std::numeric_limits<double>::infinity()));
    return 0;
}
