#pragma once
// Remembers the last few answers of a pure function of doubles. The screens ask the
// same long search again every drawn frame; the answer is the very same bits, so
// nothing about the simulation, its saves or its order of events depends on it.
#include <array>
#include <cstddef>

namespace everward::simulation {
template <class Answer, std::size_t In, std::size_t Kept = 8>
class LastAnswers {
public:
    template <class Work>
    Answer operator()(const std::array<double, In>& asked, Work&& work) {
        for (std::size_t i = 0; i < held_; ++i) if (asked_[i] == asked) return answer_[i];
        const Answer fresh = work();
        asked_[next_] = asked;
        answer_[next_] = fresh;
        next_ = (next_ + 1) % Kept;
        if (held_ < Kept) ++held_;
        return fresh;
    }
private:
    std::array<std::array<double, In>, Kept> asked_{};
    std::array<Answer, Kept> answer_{};
    std::size_t next_{}, held_{};
};
}  // namespace everward::simulation
