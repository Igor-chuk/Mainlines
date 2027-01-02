// Canonical, versioned little-endian wire words; neither ABI padding nor pointers are serialized.
struct Wire {
 std::vector<uint32_t> v{};size_t p=0;bool read=false,ok=true;
 uint32_t word(uint32_t n){if(!read){v.push_back(n);return n;}if(p>=v.size()){ok=false;return 0;}return v[p++];}
 template<typename T> void scalar(T &n){if constexpr(std::is_same_v<T,bool>){auto a=word(n?1:0);if(a>1)ok=false;n=a==1;}
 else if constexpr(sizeof(T)==8){uint64_t u;std::memcpy(&u,&n,8);auto lo=word(uint32_t(u)),hi=word(uint32_t(u>>32));u=uint64_t(lo)|(uint64_t(hi)<<32);std::memcpy(&n,&u,8);
 if constexpr(std::is_floating_point_v<T>)if(!std::isfinite(n))ok=false;}
 else{auto a=word(uint32_t(n));std::memcpy(&n,&a,4);}}
 template<typename... T>void all(T&...args){(scalar(args),...);}
 void state(Sim&s){
 auto magic=word(0x4d4c5303),version=word(3),map=word(layout+(adaptation?256:0));if(magic!=0x4d4c5303||(version!=2&&version!=3)||map!=uint32_t(layout+(adaptation?256:0)))ok=false;
 // Store full user alignment words in custom saves/network. Even equally long different designs must never accept a snapshot.
 if(is_custom(layout)){auto&d=customs[layout-BASE_MAP];auto&r=d.route;auto same=[&](int n){if(word(uint32_t(n))!=uint32_t(n))ok=false;};
 same(r.n);same(r.gauge);same(r.power);same(r.region);for(int i=0;i<r.n;i++){same(r.nodes[i]);if(i){same(r.legs[i-1]);same(d.bends[i-1]);}}}
 all(s.tick,s.driver,s.weather,s.route,s.refused,s.emergency,s.conflicts,s.collisions,s.stops,s.dwell_seconds,s.start_minute,s.demand,s.freight_load,s.freight_wagons,s.guest,s.finished,s.generated,s.boarded,s.seed);
 for(int i=0;i<active_stops;i++)for(int j=0;j<active_stops;j++)scalar(s.queued[i][j]);
 for(auto &row:s.riders)for(int j=0;j<active_stops;j++)scalar(row[j]);
 for(auto&t:s.tr){all(t.s,t.prev,t.v,t.prev_v,t.mass,t.len,t.acc,t.pressure,t.odo,t.kind,t.traction,t.brake,t.target,t.served,t.missed,t.last_grade,t.lap,t.safety,t.motor,t.trip_odo,t.trip_speed,t.trip_stop_distance,t.manual_emergency,t.door_mask,t.door_motion,t.door_position);
 for(auto*arr:{&t.tilt,&t.prev_tilt,&t.tilt_rate})for(auto&i:*arr)scalar(i);
 all(t.ai,t.doors,t.side,t.scheduled,t.atstop,t.dwell,t.due,t.depart,t.late_ticks);}
 if(version==3)all(s.live_weather,s.events,s.hold_used,s.handling,s.world_random,s.wet,s.snow,s.weather_changes,s.event_count,s.incident,s.incident_train,s.weather_next,s.event_next,s.incident_until,s.job_train,s.job_phase,s.job_origin,s.job_dest,s.job_elapsed,s.job_duration,s.job_transfers);
 else{s.wet=s.weather==1?1.:0.;s.snow=s.weather==2?1.:0.;}
 }
};
bool valid_state(const Sim&s){
 if(s.tick<0||s.tick>(int64_t(1)<<43)||s.driver < -1||s.driver>=N||s.guest < -1||s.guest>=N||(s.guest>=0&&s.guest==s.driver)||s.weather<0||s.weather>2||s.stops<3||s.stops>=(1<<active_stops)||__builtin_popcount(unsigned(s.stops))<2||s.start_minute<0||s.start_minute>1439||s.dwell_seconds<5||s.dwell_seconds>90||s.demand<0||s.demand>2||s.freight_load<10||s.freight_load>100||s.freight_wagons<0||s.freight_wagons>9||s.finished<0||s.generated<0||s.boarded<0)return false;
 if(s.wet<0||s.wet>1||s.snow<0||s.snow>1||s.incident<0||s.incident>2||s.incident_train < -1||s.incident_train>=N||s.weather_changes<0||s.weather_next<0||s.event_next<0||s.incident_until<0||s.event_count<0||s.job_train< -1||s.job_train>=N||s.job_phase<0||s.job_phase>3||s.job_elapsed<0||s.job_duration<0||s.job_elapsed>s.job_duration||s.job_duration>60*40||s.job_transfers<0||s.job_transfers>2)return false;
 if(s.job_phase){if(s.job_train<0||s.job_origin<0||s.job_origin>=active_stops||s.job_dest<0||s.job_dest>=active_stops||s.job_dest==s.job_origin||!freight_kind(s.tr[s.job_train].kind)||s.freight_wagons==0|| (s.handling?(s.job_phase==3||s.job_duration<=0||s.job_elapsed>=s.job_duration):false))return false;}
 else if(s.job_train!=-1||s.handling)return false;
 int64_t total=s.finished;for(auto&r:s.queued)for(auto n:r){if(n<0||n>96)return false;total+=n;}for(auto&r:s.riders)for(auto n:r){if(n<0||n>(is_highspeed(layout)?604:regional_default()?794:360))return false;total+=n;}if(total!=s.generated)return false;
 int choice=1,pax=is_highspeed(layout)?s.tr[0].kind:(regional_kind(s.tr[0].kind)?s.tr[0].kind:0);if(is_highspeed(layout)&&(!highspeed_kind(pax)||compatibility(pax)))return false;if(!is_highspeed(layout)&&pax!=0&&!regional_selectable(pax))return false;for(auto&t:s.tr)if(t.kind==3)choice=3;
 for(int i=0;i<N;i++){const auto&t=s.tr[i];// Exact prior regional freight slot (and mixed connector roster) remains loadable,
 // including a player-controlled freight job. New scenarios never choose it.
 bool legacy=t.kind==roster013(i,choice,pax);
 if((t.kind!=roster_for(i,choice,pax)&&!legacy)||t.s<0||t.s>=L||t.prev<0||t.prev>=L||t.v<0||t.v>150||t.prev_v<0||t.prev_v>150||t.mass<100000||t.mass>1500000||t.len<(t.kind==3?36.:39.)||t.len>(is_highspeed(layout)||layout==4?280.:174.)||t.traction<0||t.traction>8||t.brake<0||t.brake>7||t.target<0||t.target>=active_stops||t.last_grade<0||t.last_grade>=active_stops||t.safety<0||t.safety>6||t.door_position<0||t.door_position>54||t.door_motion<0||t.door_motion>54||t.pressure<0||t.pressure>1.001)return false;}return true;
}
static std::vector<uint32_t> outgoing,incoming;
static size_t received=0;
int64_t wire_op(int64_t op,int64_t a){
 if(op==200){Wire w;w.state(sim);outgoing=std::move(w.v);return outgoing.size();}
 if(op==201)return a>=0&&size_t(a)<outgoing.size()?int64_t(outgoing[a]):-1;
 if(op==202){Wire w;w.state(sim);if(a!=int64_t(w.v.size())&&a!=int64_t(w.v.size())-26)return 0;incoming.assign(a,0);received=0;return 1;}
 if(op==203){size_t i=uint64_t(a)>>32;if(i!=received||i>=incoming.size())return 0;incoming[i]=uint32_t(a);received++;return 1;}
 if(op==204){if(!received||received!=incoming.size())return 0;Wire w;w.read=true;w.v.swap(incoming);received=0;Sim candidate{};w.state(candidate);if(!w.ok||w.p!=w.v.size()||!valid_state(candidate))return 0;
 freight_selection=1;passenger_selection=is_highspeed(layout)||regional_kind(candidate.tr[0].kind)?candidate.tr[0].kind:0;for(auto&t:candidate.tr)if(t.kind==3)freight_selection=3;legacy_service=(!adaptation&&layout==7);for(int i=0;i<N;i++)if(candidate.tr[i].kind!=roster(i))legacy_service=true;sim=candidate;const auto c=sim.conflicts;occupy();sim.conflicts=c;return 1;}
 return -1;
}
