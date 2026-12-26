#pragma once

#include "everward/simulation/primitive_material_lab.hpp"

#include <optional>
#include <string>
#include <vector>

namespace everward::simulation {

enum class ResearchQuestionState { Ready, Blocked, Investigated, FutureInstrument };

struct MaterialResearchQuestion {
    std::string id;
    std::string question;
    ResearchQuestionState state{};
    std::optional<PrimitiveTest> test;
    std::string explanation;
    std::optional<double> observed_force_n;
};

// Read-only catalog: takes the live lab, runtime and trusted equipment
// observations, not hidden material profiles or a second inventory account.
// "Investigated" means tested under recorded conditions, never a universal
// conclusion. Ready is a snapshot; execution always rechecks the lab gate.
[[nodiscard]] inline std::vector<MaterialResearchQuestion> material_research_questions(
    const std::string& lot_id, const PrimitiveMaterialLab& lab,
    const DamageAwareProbeRuntime& runtime, const ManipulatorRig& rig,
    const PrimitiveTestEquipment& equipment) {
    std::vector<MaterialResearchQuestion> questions;
    const PrimitiveObservation* visual = nullptr;
    const PrimitiveObservation* strongest_negative = nullptr;
    const PrimitiveObservation* fractured = nullptr;
    for (const auto& entry : lab.observations()) {
        if (entry.lot_id != lot_id) continue;
        if (entry.test == PrimitiveTest::Inspect) visual = &entry;
        if (entry.outcome == PrimitiveOutcome::Fractured) fractured = &entry;
        if (entry.outcome == PrimitiveOutcome::NoFracture && entry.applied_force_n &&
            (!strongest_negative || *entry.applied_force_n > *strongest_negative->applied_force_n))
            strongest_negative = &entry;
    }
    const auto inspect_block = lab.blocker(lot_id, PrimitiveTest::Inspect, runtime, rig, equipment);
    questions.push_back({"inspect", "What does it look like?",
        visual ? ResearchQuestionState::Investigated :
            inspect_block.empty() ? ResearchQuestionState::Ready : ResearchQuestionState::Blocked,
        PrimitiveTest::Inspect,
        visual ? visual->detail : inspect_block.empty() ? "Inspect the visible sample." : inspect_block,
        std::nullopt});

    const auto crush_block = lab.blocker(lot_id, PrimitiveTest::Crush, runtime, rig, equipment);
    if (fractured) {
        questions.push_back({"crush", "Can I crush it?", ResearchQuestionState::Investigated,
            PrimitiveTest::Crush, fractured->detail, fractured->applied_force_n});
        const auto& inv = runtime.material_inventory_kg();
        const auto remaining = inv.find(fractured->resulting_lot_id);
        if (remaining != inv.end() && remaining->second > 1e-9)
            questions.push_back({"fragments", "Can I separate the fragments?",
                ResearchQuestionState::FutureInstrument, std::nullopt,
                "Investigate recovered fragment lot " + fractured->resulting_lot_id +
                    ": a fragment screen sorts them by size. Build one from a QC-passed conductor.", std::nullopt});
    } else if (strongest_negative) {
        questions.push_back({"crush", "Can I crush it?", ResearchQuestionState::Investigated,
            PrimitiveTest::Crush, strongest_negative->detail, strongest_negative->applied_force_n});
        const bool higher = equipment.crusher_force_n > *strongest_negative->applied_force_n;
        const bool ready = higher && crush_block.empty();
        questions.push_back({"higher_load", "Can I apply more force?",
            ready ? ResearchQuestionState::Ready : ResearchQuestionState::Blocked,
            PrimitiveTest::Crush,
            !crush_block.empty() ? crush_block :
                higher ? "Test at the newly available higher load." :
                "A higher verified force is required; the existing result is bounded.",
            strongest_negative->applied_force_n});
    } else {
        questions.push_back({"crush", "Can I crush it?",
            crush_block.empty() ? ResearchQuestionState::Ready : ResearchQuestionState::Blocked,
            PrimitiveTest::Crush,
            crush_block.empty() ? "Apply the available verified load." : crush_block,
            std::nullopt});
    }
    // Conceptual research opportunities, not executable actions. No sample
    // phase, flammability, atmosphere or melting point is guessed here.
    questions.push_back({"burn", "Can I burn it?", ResearchQuestionState::FutureInstrument,
        std::nullopt, "Requires controlled heating, a suitable oxidizing environment and a reaction observation method.", std::nullopt});
    questions.push_back({"melt", "Can I melt it?", ResearchQuestionState::FutureInstrument,
        std::nullopt, "Requires controlled heating and a way to observe phase change.", std::nullopt});
    return questions;
}

} // namespace everward::simulation
