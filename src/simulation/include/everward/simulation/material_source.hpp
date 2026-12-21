#pragma once
// Mine slice 2: every sample cut or drilled from one outcrop is the same
// material. Body ids of cut samples are "<outcrop>:cut-NN"; the fictional,
// versioned property models below key on the outcrop, not the individual
// sample, so a tested cut sample tells the player what the outcrop yields.
// Authored specimen ids (no ":cut-") are unchanged.
#include <string>

namespace everward::simulation {
inline std::string material_source_key(const std::string& source_body_id) {
    const auto cut = source_body_id.find(":cut-");
    return cut == std::string::npos ? source_body_id : source_body_id.substr(0, cut);
}
} // namespace everward::simulation
