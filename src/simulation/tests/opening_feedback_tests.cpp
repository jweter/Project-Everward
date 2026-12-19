#ifdef NDEBUG
#undef NDEBUG
#endif
#include "everward/simulation/opening_feedback.hpp"

#include <cassert>
#include <iostream>

using namespace everward::simulation;

int main() {
    assert(opening_critical_reserve_j(120000) == 12000);
    assert(opening_critical_reserve_j(120064.5) > 12001);
    assert(opening_reserve_band(0, 120000) == ReserveBand::Empty);
    assert(opening_reserve_band(12000, 120000) == ReserveBand::Critical);
    assert(opening_reserve_band(12001, 120000) == ReserveBand::Normal);
    assert(opening_reserve_band(12001, 120064.5) == ReserveBand::Critical);

    OpeningFeedback listener;
    AudioMixSettings mix;
    mix.master.volume = 0.8;
    mix.bus(AudioBus::Interface).muted = true;
    mix.bus(AudioBus::EssentialAlerts).volume = 0.5;
    OpeningReadout state;
    state.target = 0.75;
    state.fraction = 0.2;
    assert(!listener.observe(state, mix));
    state.eye_online = true;
    const auto eye = listener.observe(state, mix);
    assert(eye && eye->name == "eye" && !eye->delivery.audible);
    assert(eye->delivery.bus == AudioBus::Interface);
    mix.bus(AudioBus::Interface).muted = false;
    assert(!listener.observe(state, mix));
    state.eye_online = false;
    assert(!listener.observe(state, mix));
    state.eye_online = true;
    assert(!listener.observe(state, mix)); // same tick and identity
    state.holding = true;
    const auto grasp = listener.observe(state, mix);
    assert(grasp && grasp->name == "grasp");
    state.holding = false;
    assert(!listener.observe(state, mix)); // release is not delivery
    ++state.receipts;
    const auto intake = listener.observe(state, mix);
    assert(intake && intake->name == "intake");
    state.recovery_blocked = true;
    const auto interrupted = listener.observe(state, mix);
    assert(interrupted && interrupted->name == "interrupted");
    state.tick = 16667;
    assert(!listener.observe(state, mix));

    // A genuine reserve transition outranks other interface events and remains
    // readable even with no imaging or mechanical perception.
    state.eye_online = false;
    state.reserve = ReserveBand::Critical;
    state.fraction = 0.1;
    auto critical = listener.observe(state, mix);
    assert(critical && critical->delivery.bus == AudioBus::EssentialAlerts);
    assert(critical->delivery.audible && critical->delivery.gain == 0.4);
    assert(critical->event.event_id == "EV-0001:opening:critical:16667");
    assert(critical->event.simulation_tick == state.tick);
    assert(critical->delivery.text_equivalent == reserve_warning(state.reserve));
    assert(!listener.observe(state, mix));
    mix.master.muted = true;
    state.reserve = ReserveBand::Empty;
    state.hibernating = true;
    state.fraction = 0;
    auto empty = listener.observe(state, mix);
    assert(empty && !empty->delivery.audible && empty->delivery.text_equivalent_required);
    assert(empty->delivery.text_equivalent == reserve_warning(state.reserve));
    state.reserve = ReserveBand::Critical;
    state.fraction = 0.01;
    assert(!listener.observe(state, mix)); // dawn does not replay a downward warning
    state.tick++;
    state.reserve = ReserveBand::Normal;
    state.fraction = 0.50;
    state.target = 0.50;
    assert(!listener.observe(state, mix)); // changing a target isn't charging
    state.target = 0.75;
    assert(!listener.observe(state, mix));
    state.fraction = 0.76;
    auto charged = listener.observe(state, mix);
    assert(charged && charged->name == "charged" && !charged->delivery.audible);
    mix.master.muted = false;
    assert(!listener.observe(state, mix));

    OpeningFeedback replay;
    state.tick = 0;
    assert(!listener.observe(state, mix));
    assert(!replay.observe(state, mix));
    state.tick = 16667;
    state.reserve = ReserveBand::Critical;
    auto again = replay.observe(state, mix);
    assert(again && again->event.stable_audio_seed == critical->event.stable_audio_seed);
    assert(again->event.event_id == critical->event.event_id);
    const auto rewound = listener.observe(state, mix);
    assert(rewound && rewound->event.event_id == again->event.event_id);
    std::cout << "Opening feedback tests passed\n";
    return 0;
}
