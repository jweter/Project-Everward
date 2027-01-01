// CHAOS-06 test-only scenario definitions. Included inside the standalone
// CHAOS native runner's anonymous namespace; no game runtime changes.

// Construct a genuine historical envelope without the specified optional key.
JsonValue without_key(const JsonValue& source, const std::string& key) {
    auto result=JsonValue::make_object();
    for(const auto& [name,value]:source.as_object()) if(name!=key) result.set(name,value);
    return result;
}

struct PersistenceState {
    std::string checkpoint;
    std::string after;
    std::int64_t tick=0;
};
using Persistence = std::shared_ptr<PersistenceState>;

void capture_checkpoint(Audit& a, SimCore& s, const Persistence& p) {
    p->checkpoint=s.save_json();
    p->tick=s.tick();
    a.yes("captured",!p->checkpoint.empty());
    a.yes("capture_unchanged",!p->checkpoint.empty() && s.save_json()==p->checkpoint);
}

// Restoring a prior save intentionally rewinds simulated time. Compare the
// full canonical native projection, including all serialized inventory,
// provenance, deposits, equipment and orders, rather than only a mass total.
// A new SimCore must restore it too. Never write a campaign file.
void restore_checkpoint(Audit& a, SimCore& s, const Persistence& p) {
    a.yes("loaded",!p->checkpoint.empty() && s.load_json(p->checkpoint));
    a.eq("restored_tick",static_cast<double>(s.tick()),static_cast<double>(p->tick));
    a.yes("canonical_state",!p->checkpoint.empty() && s.save_json()==p->checkpoint);
    SimCore fresh;
    a.yes("fresh_state",!p->checkpoint.empty() && fresh.load_json(p->checkpoint) && fresh.save_json()==p->checkpoint);
}

void persistence_opening(Case& c) {
    auto& s=c.sim;
    auto p=std::make_shared<PersistenceState>();
    c.add("checkpoint",[&,p](Audit& a){
        a.yes("prepared",s.configure_awakening_energy() &&
            s.add_opening_outcrop(rock_a,1.646,-2.033,-3.801,0.30,1.2) &&
            s.allocate_power(0,50) && s.allocate_power(2,25));
        capture_checkpoint(a,s,p);
    });
    c.add("advance",[&,p](Audit& a){
        a.yes("advanced",s.advance_ticks(20*second) && s.tick()>p->tick && s.save_json()!=p->checkpoint);
        a.yes("source_exists",s.outcrop_info(rock_a).exists);
        p->after=s.save_json();
        a.yes("later_checkpoint",!p->after.empty());
    });
    c.add("restore",[&,p](Audit& a){restore_checkpoint(a,s,p);});
    c.add("repeat",[&,p](Audit& a){
        bool exact=true;
        for (int i=0;i<3;++i) {
            exact=exact && s.advance_ticks(20*second) && s.save_json()==p->after;
            exact=exact && s.load_json(p->checkpoint) && s.save_json()==p->checkpoint;
        }
        a.yes("three_roundtrips",exact);
        a.eq("restored_tick",static_cast<double>(s.tick()),static_cast<double>(p->tick));
        a.eq("source_mass",s.outcrop_info(rock_a).remaining_kg,1.2,mass_tol);
    });
    c.add("legacy_v1",[&,p](Audit& a){
        auto legacy=without_key(JsonValue::parse(p->checkpoint),"generated_regions");
        legacy.replace("save_version",JsonValue(std::int64_t(1)));
        const auto migration=migrate_save_json_to_current(legacy.dump());
        a.yes("migration_chain",migration.applied_target_versions==std::vector<int>{2,3});
        a.yes("loaded",s.load_json(legacy.dump()));
        a.yes("canonical_state",s.save_json()==p->checkpoint);
    });
    c.add("legacy_v2",[&,p](Audit& a){
        auto legacy=JsonValue::parse(p->checkpoint);
        legacy.replace("save_version",JsonValue(std::int64_t(2)));
        const auto migration=migrate_save_json_to_current(legacy.dump());
        a.yes("migration_chain",migration.applied_target_versions==std::vector<int>{3});
        a.yes("loaded",s.load_json(legacy.dump()));
        a.yes("canonical_state",s.save_json()==p->checkpoint);
    });
}

void persistence_busy(Case& c) {
    auto& s=c.sim;
    auto p=std::make_shared<PersistenceState>();
    c.add("checkpoint",[&,p](Audit& a){
        a.yes("prepared",s.configure_awakening_energy() &&
            s.add_opening_outcrop(rock_a,1.646,-2.033,-3.801,0.30,1.2) &&
            s.allocate_power(0,50) && s.allocate_power(2,25) && s.toggle_arm(0) &&
            s.advance_ticks(20*second) && s.attach_tool(0) && follow(s,70,60,60) &&
            s.outcrop_cut_blocker(0,rock_a,pickup).empty());
        capture_checkpoint(a,s,p);
    });
    c.add("start",[&](Audit& a){
        const auto before=s.stored_energy_j();
        a.yes("accepted",s.start_outcrop_cut(0,rock_a,pickup));
        a.eq("prepaid",before-s.stored_energy_j(),SimCore::kOutcropCutJ,energy_tol);
    });
    c.add("busy_refusal",[&,p](Audit& a){
        const auto e=s.stored_energy_j(),kg=s.storage_used_kg();
        const auto t=s.tick(); const auto o=s.outcrop_info(rock_a);
        const auto job=s.outcrop_job_kind();
        a.yes("save_refused",s.save_json().empty());
        a.yes("load_refused",!s.load_json(p->checkpoint));
        a.yes("job_retained",!job.empty() && s.outcrop_job_kind()==job);
        a.eq("energy_unchanged",s.stored_energy_j(),e,energy_tol);
        a.eq("inventory_unchanged",s.storage_used_kg(),kg,mass_tol);
        a.eq("deposit_unchanged",s.outcrop_info(rock_a).remaining_kg,o.remaining_kg,mass_tol);
        a.eq("tick_unchanged",static_cast<double>(s.tick()),static_cast<double>(t));
    });
    c.add("cancel",[&](Audit& a){
        const auto e=s.stored_energy_j();
        a.yes("cancelled",s.cancel_outcrop_cut() && s.outcrop_job_kind().empty());
        a.eq("no_refund",s.stored_energy_j(),e,energy_tol);
        a.eq("no_extraction",s.outcrop_info(rock_a).extracted_kg,0,mass_tol);
        a.yes("save_allowed",!s.save_json().empty());
    });
    c.add("restore_before_cut",[&,p](Audit& a){restore_checkpoint(a,s,p);});
    auto cut=[&](Audit& a){
        a.yes("completed",s.start_outcrop_cut(0,rock_a,pickup) &&
            s.advance_ticks(SimCore::kOutcropCutTicks+fixed) && s.outcrop_job_kind().empty());
        const auto o=s.outcrop_info(rock_a);
        a.eq("one_extraction",o.extracted_kg,SimCore::kOutcropChipKg,mass_tol);
        a.yes("one_loose_chip",o.loose_chip==SimCore::outcrop_chip_id(rock_a,1));
        a.eq("mass_balance",o.remaining_kg+o.extracted_kg,1.2,mass_tol);
    };
    c.add("cut_collect",[&,p,cut](Audit& a){
        cut(a);
        a.yes("delivered",delivered(s,SimCore::outcrop_chip_id(rock_a,1),85,60,20));
        const auto lot=SimCore::outcrop_chip_lot(rock_a,1);
        a.eq("one_lot",s.inventory_kg(lot),SimCore::kOutcropChipKg,mass_tol);
        const auto proof=s.specimen_provenance(lot);
        a.yes("source_identity",proof && material_source_key(proof->source_body_id)==rock_a);
        p->after=s.save_json(); a.yes("saved_after",!p->after.empty());
    });
    c.add("restore_again",[&,p](Audit& a){restore_checkpoint(a,s,p);});
    c.add("collect_again",[&,p,cut](Audit& a){
        cut(a);
        a.yes("delivered",delivered(s,SimCore::outcrop_chip_id(rock_a,1),85,60,20));
        const auto lot=SimCore::outcrop_chip_lot(rock_a,1);
        a.eq("one_lot",s.inventory_kg(lot),SimCore::kOutcropChipKg,mass_tol);
        a.yes("exact_reproduced_state",!p->after.empty() && s.save_json()==p->after);
    });
}

void persistence_workers(Case& c) {
    auto& s=c.sim; load_fixed(s,"workers");
    auto p=std::make_shared<PersistenceState>();
    const std::string miner="crash-bot-01", scout="crash-scout-01";
    auto identity=[&,miner,scout](Audit& a){
        const auto m=s.bot_info(miner), survey=s.bot_info(scout);
        a.yes("workers_retained",m.exists && survey.exists && m.bot.kind=="miner" && survey.bot.kind=="surveyor");
        const auto bit=s.fitted_drill_bit();
        a.yes("probe_bit_retained",!bit.empty() && s.inventory_kg(SimCore::drill_bit_key(bit))>0);
        a.yes("worker_bit_retained",m.exists && !m.bot.drill_bit_lot.empty() && m.bot.drill_bit_kg>0);
        a.yes("source_proven",s.rock_proven_hard(rock_b));
        a.yes("upgrades_retained",s.has_upgrade("fine-scan") && s.has_upgrade("wide-tray"));
        a.yes("source_exists",s.outcrop_info(rock_b).exists);
    };
    c.add("checkpoint",[&,p,identity](Audit& a){
        capture_checkpoint(a,s,p); identity(a);
    });
    c.add("mutate_orders",[&,p,miner](Audit& a){
        auto orders=s.worker_orders(miner);
        orders.keep_kg=orders.keep_kg==2.0?3.0:2.0;
        a.yes("orders_changed",s.set_worker_orders(miner,orders) && s.worker_orders(miner).keep_kg==orders.keep_kg);
        a.yes("state_changed",s.save_json()!=p->checkpoint);
    });
    c.add("restore",[&,p,identity](Audit& a){restore_checkpoint(a,s,p); identity(a);});
    c.add("repeat",[&,p,identity,miner](Audit& a){
        bool exact=true;
        for(int i=0;i<3;++i){
            auto orders=s.worker_orders(miner); orders.keep_kg=orders.keep_kg==2.0?3.0:2.0;
            exact=exact && s.set_worker_orders(miner,orders) && s.load_json(p->checkpoint) && s.save_json()==p->checkpoint;
        }
        a.yes("three_roundtrips",exact); identity(a);
    });
}

void persistence_parcels(Case& c) {
    auto& s=c.sim; load_fixed(s,"team");
    auto p=std::make_shared<PersistenceState>();
    c.add("checkpoint",[&,p](Audit& a){
        const auto room=s.parcel_room_kg(bulk_b);
        a.yes("filled",room>=1 && s.receive_parcel("chaos06-fill",bulk_b,room));
        a.yes("sent",s.send_parcel("chaos06-return","chaos-peer",bulk_b,1.0));
        a.yes("refilled",s.receive_parcel("chaos06-refill",bulk_b,1.0));
        a.yes("return_blocked",!s.settle_parcel("chaos06-return",false));
        a.eq("escrow",escrow(s,bulk_b),1,mass_tol);
        capture_checkpoint(a,s,p);
    });
    auto settle=[&](Audit& a){
        const auto before=stored(s,bulk_b)+escrow(s,bulk_b), old=received(s,bulk_b);
        a.yes("duplicate_ack",s.receive_parcel("chaos06-refill",bulk_b,1.0));
        a.eq("no_duplicate_import",received(s,bulk_b),old,mass_tol);
        a.yes("room_and_return",s.send_parcel("chaos06-export","chaos-peer",bulk_b,1.0) &&
            s.settle_parcel("chaos06-export",true) && s.settle_parcel("chaos06-return",false));
        a.yes("duplicate_return_refused",!s.settle_parcel("chaos06-return",false));
        a.eq("escrow_empty",escrow(s,bulk_b),0,mass_tol);
        a.eq("ledger",stored(s,bulk_b)+escrow(s,bulk_b),before-1,mass_tol);
    };
    c.add("settle",[&,p,settle](Audit& a){settle(a);p->after=s.save_json();a.yes("saved_after",!p->after.empty());});
    c.add("restore",[&,p](Audit& a){
        restore_checkpoint(a,s,p);
        a.yes("blocked_return_retained",s.neighbour().outbox.size()==1 && s.neighbour().outbox.front().refused);
        a.eq("escrow",escrow(s,bulk_b),1,mass_tol);
    });
    c.add("settle_again",[&,p,settle](Audit& a){
        settle(a); a.yes("exact_reproduced_state",!p->after.empty() && s.save_json()==p->after);
    });
}

void persistence_orbit(Case& c) {
    auto& s=c.sim; load_fixed(s,"orbit");
    auto p=std::make_shared<PersistenceState>();
    c.add("checkpoint",[&,p](Audit& a){
        s.set_flight_scheme("six-degrees"); s.set_flight_command({});
        a.yes("in_orbit",s.departure_state().in_orbit && s.free_flight().has_value());
        capture_checkpoint(a,s,p);
    });
    auto burn=[&](Audit& a){
        const auto gas=s.inventory_kg(propellant_lot);
        FlightCommand command; command.push[0]=1; s.set_flight_command(command);
        a.yes("advanced",s.advance_ticks(fixed)); s.set_flight_command({});
        a.eq("burn_mass",gas-s.inventory_kg(propellant_lot),flight_thrust_n[0]*flight_step_s/flight_exhaust_mps,mass_tol);
        a.yes("in_orbit",s.departure_state().in_orbit && s.free_flight().has_value());
        a.eq("gas_mirror",s.free_flight()?s.free_flight()->gas_kg:-1,s.inventory_kg(propellant_lot),mass_tol);
    };
    c.add("burn",[&,p,burn](Audit& a){burn(a);p->after=s.save_json();a.yes("saved_after",!p->after.empty());});
    c.add("restore",[&,p](Audit& a){
        restore_checkpoint(a,s,p); a.yes("in_orbit",s.departure_state().in_orbit && s.free_flight().has_value());
    });
    c.add("burn_again",[&,p,burn](Audit& a){
        burn(a); a.yes("exact_reproduced_state",!p->after.empty() && s.save_json()==p->after);
    });
}

void persistence_corrupt(Case& c) {
    auto& s=c.sim; load_fixed(s,"workers");
    auto p=std::make_shared<PersistenceState>();
    c.add("checkpoint",[&,p](Audit& a){
        capture_checkpoint(a,s,p);
        const auto data=deserialize_save_game(p->checkpoint);
        a.yes("rich_fixture",!data.probes.empty() && !data.probes[0].worker_bots.empty() &&
            !data.probes[0].world_deposits.empty() && !data.probes[0].specimen_provenance.empty() &&
            !data.probes[0].probe.material_inventory_kg.empty());
    });
    auto reject=[&,p](Audit& a,const std::string& bad){
        a.yes("mutation_distinct",bad!=p->checkpoint);
        a.yes("rejected",!s.load_json(bad));
        a.yes("live_unchanged",s.save_json()==p->checkpoint);
        a.eq("tick_unchanged",static_cast<double>(s.tick()),static_cast<double>(p->tick));
        SimCore fresh;
        const auto before=fresh.save_json();
        a.yes("fresh_rejected",!fresh.load_json(bad) && fresh.save_json()==before);
    };
    c.add("truncated",[&,p,reject](Audit& a){reject(a,p->checkpoint.substr(0,p->checkpoint.size()/2));});
    c.add("missing_envelope",[reject](Audit& a){reject(a,"{}");});
    c.add("missing_regions",[p,reject](Audit& a){reject(a,without_key(JsonValue::parse(p->checkpoint),"generated_regions").dump());});
    auto mutated=[p,reject](Audit& a,const std::function<void(SaveGameV1&)>& change){
        auto state=deserialize_save_game(p->checkpoint); change(state); reject(a,serialize_save_game(state));
    };
    c.add("future_version",[mutated](Audit& a){mutated(a,[](auto& z){z.save_version=kSaveFormatVersion+1;});});
    c.add("duplicate_probe",[mutated](Audit& a){mutated(a,[](auto& z){z.probes.push_back(z.probes.front());});});
    c.add("negative_energy",[mutated](Audit& a){mutated(a,[](auto& z){z.probes.front().probe.stored_energy_j=-1;});});
    c.add("negative_inventory",[mutated](Audit& a){mutated(a,[](auto& z){z.probes.front().probe.material_inventory_kg.begin()->second=-1;});});
    c.add("duplicate_deposit",[mutated](Audit& a){mutated(a,[](auto& z){auto& v=z.probes.front().world_deposits;v.push_back(v.front());});});
    c.add("future_worker",[mutated](Audit& a){mutated(a,[](auto& z){z.probes.front().worker_bots.front().built_tick=z.simulation_tick+1;});});
    c.add("future_proof",[mutated](Audit& a){mutated(a,[](auto& z){z.probes.front().specimen_provenance.front().delivery_tick=z.simulation_tick+1;});});
    c.add("duplicate_worker",[mutated](Audit& a){mutated(a,[](auto& z){auto& v=z.probes.front().worker_bots;v.push_back(v.front());});});
    c.add("restore_valid",[&,p](Audit& a){restore_checkpoint(a,s,p);});
    c.add("recover",[&,p](Audit& a){
        a.yes("still_playable",s.advance_ticks(fixed) && !s.save_json().empty() && s.tick()>p->tick);
    });
}
