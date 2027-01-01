// CHAOS-11: actual native bounded team and synchronous peer parcel soak.
// No game changes, arbitrary fixture paths, socket traffic or on-disk saves.
#include "everward_sim_core.hpp"
#include <array>
#include <charconv>
#include <cmath>
#include <fstream>
#include <iostream>
#include <set>
#include <string>

using namespace everward::binding;
using namespace everward::simulation;
namespace {
constexpr std::int64_t epoch_ticks=1800*SimCore::kFixedStepTicks;
constexpr std::size_t max_save=4*1024*1024;
constexpr double tol=1e-7;
const std::string cache="crash-cache-a", rock="crash-outcrop-b", material="bulk:"+rock;
const std::array<std::string,3> bots={"crash-bot-01","crash-bot-02","crash-scout-01"};
const std::array<std::string,3> rocks={"crash-outcrop-a","crash-outcrop-b","crash-outcrop-c"};

std::string fixture() {
    std::ifstream in("tools/godot/world-spike/earned_eye/team_save.json",std::ios::binary);
    if (!in) throw std::runtime_error("fixture unavailable");
    in.seekg(0,std::ios::end);
    auto n=in.tellg();
    if (n<=0 || n>static_cast<std::streamoff>(max_save)) throw std::runtime_error("fixture size");
    in.seekg(0);
    std::string data(static_cast<std::size_t>(n),'\0');
    in.read(data.data(),static_cast<std::streamsize>(n));
    if (in.gcount()!=n || in.peek()!=std::char_traits<char>::eof()) throw std::runtime_error("fixture read");
    return data;
}
bool bounds(double v,double cap) { return std::isfinite(v)&&std::isfinite(cap)&&v>=-tol&&cap>=0&&v<=cap+tol; }
bool equal(double a,double b) { return std::isfinite(a)&&std::isfinite(b)&&std::abs(a-b)<=tol; }
void emit(JsonValue j) {
    auto line=j.dump(); std::erase(line,'\n');
    std::cout<<"CHAOS_SOAK "<<line<<std::endl;
}
JsonValue row(const char* event) { auto j=JsonValue::make_object();j.set("event",event);return j; }
void num(JsonValue& j,const char* key,double value) {j.set(key,std::isfinite(value)?JsonValue(value):JsonValue());}
struct Audit {
    JsonValue data=JsonValue::make_object();
    int fails=0;
    void check(const char* name,bool ok){data.set(name,ok);if(!ok)++fails;}
};
double stock(const SimCore& s,const std::string& key) {
    auto c=s.cache_info(cache);auto it=c.stored.find(key);
    return it==c.stored.end()?0.:it->second;
}
double received(const SimCore& s,const std::string& key) {
    auto& m=s.neighbour().received_kg;auto i=m.find(key);return i==m.end()?0.:i->second;
}
bool cache_ok(const SimCore& s) {
    auto c=s.cache_info(cache);double sum=0.;
    if (!c.exists||!bounds(c.stored_kg,c.capacity_kg)) return false;
    for (const auto& [key,kg]:c.stored) {if(key.empty()||!bounds(kg,c.capacity_kg))return false;sum+=kg;}
    return equal(sum,c.stored_kg);
}
double network_mass(const SimCore& a,const SimCore& b) {
    // At an unsettled told/accepted transfer the outbox is a claim, not a
    // second physical mass. Compare only settled boundaries here.
    return a.cache_info(cache).stored_kg+b.cache_info(cache).stored_kg;
}
bool transfer(SimCore& a,SimCore& b,const std::string& id,const std::string& key,double kg) {
    const auto before=network_mass(a,b),src=stock(a,key),dst=stock(b,key),receipt=received(b,key);
    return a.send_parcel(id,"chaos-peer",key,kg) &&
        !a.send_parcel(id,"chaos-peer",key,kg) &&
        equal(stock(a,key),src-kg) && a.tell_parcel(id) && !a.take_back_parcel(id) &&
        b.receive_parcel(id,key,kg) && equal(stock(b,key),dst+kg) &&
        equal(received(b,key),receipt+kg) &&
        b.receive_parcel(id,key,kg) && equal(stock(b,key),dst+kg) &&
        equal(received(b,key),receipt+kg) &&
        a.settle_parcel(id,true) && !a.settle_parcel(id,true) &&
        a.neighbour().outbox.empty() && equal(network_mass(a,b),before);
}
bool pressure(SimCore& a,SimCore& b) {
    const std::string first="bulk:crash-outcrop-a";
    const double base=network_mass(a,b),fill1=stock(a,first);
    if (!transfer(a,b,"chaos-fill-a",first,fill1)) return false;
    const double fill2=b.parcel_room_kg(material);
    if (fill2<parcel_min_kg||!transfer(a,b,"chaos-fill-b",material,fill2))return false;
    const auto before=stock(a,material), dst=stock(b,material), ledger=received(b,material);
    if (!a.send_parcel("chaos-refused","chaos-peer",material,.5)||
         !a.tell_parcel("chaos-refused")||b.receive_parcel("chaos-refused",material,.5)||
         !equal(stock(b,material),dst)||!equal(received(b,material),ledger)||
         !a.settle_parcel("chaos-refused",false)||!equal(stock(a,material),before)||
         a.settle_parcel("chaos-refused",false))return false;
    return transfer(b,a,"chaos-back-a",first,fill1)&&transfer(b,a,"chaos-back-b",material,fill2)&&equal(network_mass(a,b),base);
}
bool cancel(SimCore& a,const std::string& id) {
    auto before=stock(a,material);
    return a.send_parcel(id,"chaos-peer",material,.5)&&a.take_back_parcel(id)&&
        !a.take_back_parcel(id)&&a.neighbour().outbox.empty()&&equal(stock(a,material),before);
}
bool checkpoint(SimCore& s,std::size_t& largest,bool reload) {
    const auto data=s.save_json();
    largest=std::max(largest,data.size());
    return !data.empty()&&data.size()<=max_save&&(!reload||(s.load_json(data)&&s.save_json()==data));
}
bool changed(const SimCore::BotInfo& a,const SimCore::BotInfo& b) {
    return a.bot.state!=b.bot.state || !equal(a.bot.cargo_kg,b.bot.cargo_kg) ||
        !equal(a.position.x,b.position.x)||!equal(a.position.y,b.position.y)||!equal(a.position.z,b.position.z);
}
}
int main(int argc,char** argv) {
    try {
        int epochs=0;
        if(argc!=3||std::string_view(argv[1])!="--epochs")return 2;
        const std::string_view raw(argv[2]);
        auto [ptr,ec]=std::from_chars(raw.data(),raw.data()+raw.size(),epochs);
        if(ec!=std::errc{}||ptr!=raw.data()+raw.size()||epochs<1||epochs>120)return 2;
        SimCore fleet,left,right;
        auto data=fixture();
        if(!fleet.load_json(data)||!left.load_json(data)||!right.load_json(data))return 2;
        // Team commands and an attempted independent survey; this fixture's
        // already-completed survey may legitimately refuse further work.
        if(!fleet.set_team_member(bots[0],true)||!fleet.set_team_member(bots[1],true)||
           !fleet.set_team_want(rocks[2],8.0)||!fleet.set_team_want(rocks[1],15.0)||
           !fleet.set_team_working(true))return 2;
        fleet.set_bot_working(bots[2],true);
        const auto initial_tick=fleet.tick();const auto bit=fleet.fitted_drill_bit();
        std::array<SimCore::BotInfo,3> initial;
        std::array<double,3> extracted{};
        for (std::size_t i=0;i<3;++i){initial[i]=fleet.bot_info(bots[i]);extracted[i]=fleet.outcrop_info(rocks[i]).extracted_kg;}
        const double mass=network_mass(left,right);
        auto start=row("start");start.set("schema","everward.chaos-soak/1");start.set("epochs",std::int64_t(epochs));start.set("tick",initial_tick);
        num(start,"network_kg",mass);num(start,"extracted_kg",extracted[0]+extracted[1]+extracted[2]);emit(start);
        int done=0,failures=0,total_moved=0;
        for(int i=0;i<epochs;++i){
            Audit audit;
            std::array<SimCore::BotInfo,3> prev;
            for(std::size_t j=0;j<3;++j)prev[j]=fleet.bot_info(bots[j]);
            bool commands=true;
            if(i%10==5)commands=fleet.set_team_working(false);
            if(i%10==6)commands=fleet.set_team_working(true);
            audit.check("advance",commands&&fleet.advance_ticks(epoch_ticks)&&fleet.tick()==initial_tick+(i+1)*epoch_ticks);
            int moved=0;bool identities=fleet.fitted_drill_bit()==bit&&fleet.team().members==std::set<std::string>{bots[0],bots[1]};
            bool worker_bounds=true,source_bounds=fleet.rock_proven_hard(rock);
            double sum_extracted=0.;
            for(std::size_t j=0;j<3;++j){
                auto b=fleet.bot_info(bots[j]);const auto& w=b.bot;
                if(changed(prev[j],b))++moved;
                identities=identities&&initial[j].exists&&b.exists&&fleet.body_center(bots[j]).has_value()&&w.body_id==bots[j]&&w.kind==initial[j].bot.kind&&
                    w.drill_bit_lot==initial[j].bot.drill_bit_lot&&equal(w.drill_bit_kg,initial[j].bot.drill_bit_kg)&&
                    (j==2||(!w.drill_bit_lot.empty()&&w.drill_bit_kg>0.));
                worker_bounds=worker_bounds&&bounds(w.battery_j,SimCore::kBotBatteryJ)&&bounds(w.cargo_kg,fleet.bot_cargo_kg(w))&&
                    worker_bot_state_valid(w.state)&&std::isfinite(b.position.x)&&std::isfinite(b.position.y)&&std::isfinite(b.position.z);
                auto o=fleet.outcrop_info(rocks[j]);
                source_bounds=source_bounds&&o.exists&&bounds(o.remaining_kg,SimCore::full_outcrop_kg(rocks[j]))&&
                    std::isfinite(o.extracted_kg)&&o.extracted_kg>=-tol&&o.extracted_kg>=extracted[j]-tol;
                extracted[j]=o.extracted_kg;sum_extracted+=o.extracted_kg;
            }
            total_moved+=moved;
            audit.check("worker_identity",identities);audit.check("worker_bounds",worker_bounds);
            audit.check("source_bounds",source_bounds);
            audit.check("probe_bounds",equal(fleet.energy_capacity_j(),120000.)&&bounds(fleet.stored_energy_j(),fleet.energy_capacity_j())&&bounds(fleet.storage_used_kg(),fleet.storage_capacity_kg()));
            audit.check("cache_bounds",equal(fleet.cache_info(cache).capacity_kg,45.)&&cache_ok(fleet)&&cache_ok(left)&&cache_ok(right));
            const bool pressure_ok=i!=0||pressure(left,right);
            audit.check("backpressure",pressure_ok);
            // Alternate successfully delivered parcels, not the epoch index:
            // every fourth epoch cancels, so naive parity would drain one peer.
            const bool from_left=(i-i/4)%2==0;
            auto& src=from_left?left:right;auto& dst=from_left?right:left;
            const bool is_cancel=i%4==3;
            const std::string id="chaos-epoch-"+std::to_string(i);
            const bool exchange=is_cancel?cancel(src,id):transfer(src,dst,id,material,.5);
            audit.check("network_transaction",exchange);
            audit.check("network_mass",equal(network_mass(left,right),mass)&&left.neighbour().outbox.empty()&&right.neighbour().outbox.empty()&&
                        left.neighbour().taken.size()<=parcel_ids_kept&&right.neighbour().taken.size()<=parcel_ids_kept&&cache_ok(left)&&cache_ok(right));
            std::size_t size=0;
            const bool fleet_save=checkpoint(fleet,size,false);
            const bool left_save=checkpoint(left,size,true),right_save=checkpoint(right,size,true);
            audit.check("save_bounds",fleet_save&&left_save&&right_save);
            audit.check("activity",i+1<epochs||total_moved>0);
            auto result=row("epoch");result.set("index",std::int64_t(i));result.set("tick",fleet.tick());result.set("moved",std::int64_t(moved));
            num(result,"extracted_kg",sum_extracted);auto c=fleet.cache_info(cache);
            num(result,"cache_kg",c.stored_kg);num(result,"cache_capacity",c.capacity_kg);
            num(result,"energy_j",fleet.stored_energy_j());num(result,"energy_capacity",fleet.energy_capacity_j());
            num(result,"network_kg",network_mass(left,right));result.set("save_bytes",std::int64_t(size));
            result.set("delivered",std::int64_t(exchange&&!is_cancel?1:0));result.set("backpressure",i==0&&pressure_ok);
            result.set("sender",from_left?"left":"right");
            result.set("audits",std::move(audit.data));emit(result);++done;
            failures=audit.fails;if(failures)break;
        }
        auto end=row("end");end.set("epochs",std::int64_t(done));end.set("failures",std::int64_t(failures));emit(end);
        return failures?1:0;
    } catch(const std::exception& e){std::cerr<<"CHAOS_SOAK_REFUSED "<<e.what()<<'\n';return 2;}
}
