#pragma once

#include "everward/simulation/audio_silence_policy.hpp"

#include <optional>
#include <string>
#include <utility>

namespace everward::simulation {

// A presentation cursor, never serialized with the campaign. Sample the real
// opening after a command or tick. A newly attached/restored listener only
// establishes a baseline. Persistent warnings are also available without sound.
enum class ReserveBand { Normal, Critical, Empty };

[[nodiscard]] inline double opening_critical_reserve_j(double capacity) noexcept {
    return 0.1 * capacity;
}

[[nodiscard]] inline ReserveBand opening_reserve_band(double joules, double capacity) noexcept {
    if (joules <= 0.0) return ReserveBand::Empty;
    return joules <= opening_critical_reserve_j(capacity) ? ReserveBand::Critical : ReserveBand::Normal;
}

[[nodiscard]] inline const char* reserve_warning(ReserveBand band) noexcept {
    if (band == ReserveBand::Empty) return "Battery empty. Loads isolated.";
    if (band == ReserveBand::Critical) return "Critical reserve (10% or less).";
    return "";
}

struct OpeningReadout {
    std::int64_t tick{};
    ReserveBand reserve{};
    bool eye_online{};
    bool holding{};
    std::size_t receipts{};
    bool recovery_blocked{}; // The recovery controller's refusal, not a collision.
    bool hibernating{};
    double fraction{};
    double target{};
};

struct OpeningCue {
    std::string name;
    AudioEventEnvelope event;
    AudioDelivery delivery;
};

class OpeningFeedback {
public:
    [[nodiscard]] std::optional<OpeningCue> observe(const OpeningReadout& now, const AudioMixSettings& mix) {
        const auto before = std::exchange(previous_, now);
        // Only the current tick can repeat. Bound memory even over a long campaign.
        if (!before || now.tick != before->tick) gate_ = AudioEventGate{};
        if (!before || now.tick < before->tick || now.tick < 0) return std::nullopt;

        // One short cue per observation, with power loss taking priority over
        // confirmations. Even muted observations consume their transition.
        if (now.reserve == ReserveBand::Empty && before->reserve != ReserveBand::Empty)
            return cue(now, mix, "empty", reserve_warning(now.reserve));
        if (now.reserve == ReserveBand::Critical && before->reserve == ReserveBand::Normal)
            return cue(now, mix, "critical", reserve_warning(now.reserve));
        if (now.hibernating && before->hibernating && now.target == before->target &&
            now.target > 0.0 && now.target <= 1.0 && before->fraction < now.target && now.fraction >= now.target)
            return cue(now, mix, "charged");
        if (!now.eye_online) return std::nullopt;
        if (!before->eye_online) return cue(now, mix, "eye");
        if (now.recovery_blocked && !before->recovery_blocked) return cue(now, mix, "interrupted");
        if (now.receipts > before->receipts) return cue(now, mix, "intake");
        if (now.holding && !before->holding) return cue(now, mix, "grasp");
        return std::nullopt;
    }

private:
    // These are interface receipts only. They confer no mechanical perception.
    [[nodiscard]] std::optional<OpeningCue> cue(const OpeningReadout& now, const AudioMixSettings& mix,
                                              const std::string& name, const std::string& warning = {}) {
        AudioEventEnvelope event;
        event.source_entity_id = "EV-0001";
        event.simulation_tick = now.tick;
        event.event_id = event.source_entity_id + ":opening:" + name + ":" + std::to_string(now.tick);
        // FNV-1a over the stable ASCII identity. Keep it representable as a Godot int.
        std::uint32_t seed = 2166136261u;
        for (unsigned char byte : event.event_id) seed = (seed ^ byte) * 16777619u;
        event.stable_audio_seed = seed;
        event.action = warning.empty() ? AudioEventAction::MenuConfirmation : AudioEventAction::EssentialAlert;
        event.bypass_perception_gate = true;
        const AudioPerceptionState gen1{};
        if (gate_.admit(event, gen1) != AudioEventAdmission::Admitted) return std::nullopt;
        return OpeningCue{name, event, apply_silence_policy(mix.deliver(event, warning), gen1)};
    }

    std::optional<OpeningReadout> previous_;
    AudioEventGate gate_;
};

} // namespace everward::simulation
