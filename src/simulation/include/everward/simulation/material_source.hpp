#pragma once
// Mine slice 2: every sample cut or drilled from one outcrop is the same
// material. Body ids of cut samples are "<outcrop>:cut-NN"; the fictional,
// versioned property models below key on the outcrop, not the individual
// sample, so a tested cut sample tells the player what the outcrop yields.
// Mine slice 4: test portions "<outcrop>:portion-NN", prepared at the research
// station from cache rock, are the same material too.
// A piece that comes loose where a specimen was collected is
// "<specimen>:fresh-NN", the same rock again (docs/ROCK_COMES_BACK_MK1.md).
// Authored specimen ids (without any of these) are unchanged.
#include <string>

namespace everward::simulation {
inline std::string material_source_key(const std::string& source_body_id) {
    auto cut = source_body_id.find(":cut-");
    if (cut == std::string::npos) cut = source_body_id.find(":portion-");
    if (cut == std::string::npos) cut = source_body_id.find(":fresh-");
    return cut == std::string::npos ? source_body_id : source_body_id.substr(0, cut);
}
} // namespace everward::simulation
