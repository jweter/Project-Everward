#undef NDEBUG
#include <cassert>
#include <cmath>
#include <limits>
#include "everward/simulation/thruster_fabrication.hpp"
using namespace everward::simulation;
int main() {
    for (auto evidence : {ThrusterFeedEvidence::CastBlank, ThrusterFeedEvidence::QcPassedPart}) {
        const auto p = plan_thruster_fabrication_v1(evidence, 0.10, 5000);
        assert(p);
        assert(std::abs(p->input_kg - p->nozzle_kg - p->valve_kg - p->scrap_kg) < 1e-12);
        assert(p->energy_j == 5000);
        assert(!plan_thruster_fabrication_v1(evidence, 0.099, 5000));
        assert(!plan_thruster_fabrication_v1(evidence, 0.10, 4999));
        assert(!plan_thruster_fabrication_v1(evidence, std::numeric_limits<double>::infinity(), 5000));
        assert(!plan_thruster_fabrication_v1(evidence, 0.10, std::numeric_limits<double>::quiet_NaN()));
    }
    assert(!plan_thruster_fabrication_v1(ThrusterFeedEvidence::Unqualified, 1, 10000));
    return 0;
}
