// Fictional game-world events only. Not a railway procedure or data about real freight movement.
constexpr int64_t SECOND=60;
uint32_t mix_game_seed(uint32_t s){s^=s<<13;s^=s>>17;s^=s<<5;return s?s:0x79cb16f1u;}
uint32_t draw_world(){sim.world_random=mix_game_seed(sim.world_random);return sim.world_random;}
void set_weather_game(int n,bool initial){
 sim.weather=n;
 if(initial||!sim.live_weather){sim.wet=n==1?1.:0.;sim.snow=n==2?1.:0.;}
}
double surface_adhesion(){
 if(!sim.live_weather)return sim.weather==2?.59:sim.weather==1?.76:1.;
 return clamp(1.-.24*sim.wet-.41*sim.snow,.53,1.);
}
bool transfer_active(int i){return sim.job_train==i&&sim.handling;}
double job_mass(double payload){return (sim.job_train>=0&&sim.tr[sim.job_train].kind==3?276000.:288000.)+wagons()*(8400.+566.*payload);}
bool begin_job(int i){
 if(sim.job_train!=i||i<0||i>=N||sim.handling||(sim.job_phase!=1&&sim.job_phase!=2))return false;
 auto&t=sim.tr[i];int target=sim.job_phase==1?sim.job_origin:sim.job_dest;
 if(!freight_kind(t.kind)||t.safety!=NORMAL||t.manual_emergency||t.v>.025||st_here(t)!=target)return false;
 sim.handling=true;sim.job_elapsed=0;sim.job_duration=60*(8+3*wagons());
 t.traction=0;t.brake=5;t.atstop=true;return true;
}
void live_tick(){
 if(sim.live_weather){
  if(sim.tick>=sim.weather_next){
   const uint32_t r=draw_world();
   int next=int((r>>12)%3);if(next==sim.weather)next=(next+1)%3;
   set_weather_game(next,false);sim.weather_changes++;
   sim.weather_next=sim.tick+SECOND*(130+int(draw_world()%110));
  }
  // Persistent surface state: rain wets quickly, clear/dry air takes longer. Snow
  // accumulates and later melts; transition never instantaneously restores grip.
  sim.wet=clamp(sim.wet+((sim.weather==1?1.:0.)-sim.wet)*H/(sim.weather==1?17.:105.),0.,1.);
  sim.snow=clamp(sim.snow+((sim.weather==2?1.:0.)-sim.snow)*H/(sim.weather==2?24.:155.),0.,1.);
 }
 if(sim.events){
  if(sim.incident&&sim.tick>=sim.incident_until){sim.incident=0;sim.incident_train=-1;}
  if(sim.tick>=sim.event_next&&!sim.incident){
   int i=int(draw_world()%N);for(int k=0;k<N&&!enabled_train(i);k++)i=(i+1)%N;
   if(enabled_train(i)){
    sim.event_count++;sim.incident_train=i;sim.incident=(sim.event_count%2)?1:2;
    sim.incident_until=sim.tick+SECOND*(48+int(draw_world()%32));sim.hold_used=false;
   }
   sim.event_next=sim.tick+SECOND*(145+int(draw_world()%125));
  }
 }
 if(!sim.handling)return;
 const int i=sim.job_train;auto&t=sim.tr[i];if(t.safety!=NORMAL||t.v>.025)return;t.traction=0;t.brake=5;t.motor=0;
 sim.job_elapsed++;
 const double p=std::min(1.,double(sim.job_elapsed)/sim.job_duration);
 const double cargo=sim.freight_load*(sim.job_phase==1?p:1.-p);
 t.mass=job_mass(cargo);
 if(sim.job_elapsed>=sim.job_duration){sim.handling=false;sim.job_phase++;sim.job_transfers++;t.mass=job_mass(sim.job_phase==2?sim.freight_load:0.);}
}
double incident_force(int i){
 // Game approximation: wet/snowy rails reduce available pull as well as brake response.
 const double grip=sim.live_weather?1.-.28*(1.-surface_adhesion()):1.;
 return grip*(sim.incident==1&&sim.incident_train==i?.78:1.);
}
int delay_arrival(int i){
 if(sim.incident!=2||sim.incident_train!=i||sim.hold_used)return 0;
 sim.hold_used=true;return 60*(7+int(draw_world()%12));
}
int64_t living_op(int64_t op,int64_t a){
 if(op==254){if(sim.tick!=0||a<0||a>3)return 0;sim.live_weather=(a&1)!=0;sim.events=(a&2)!=0;
  sim.world_random=mix_game_seed(sim.seed^0x9e3779b9u);sim.weather_next=SECOND*(95+int(draw_world()%65));sim.event_next=SECOND*(72+int(draw_world()%55));return 1;}
 if(op==255)return std::llround(surface_adhesion()*1000.);
 if(op==256)return std::llround(sim.wet*1000.);
 if(op==257)return std::llround(sim.snow*1000.);
 if(op==258)return sim.incident;
 if(op==259)return sim.incident_train;
 if(op==260){
  if(a<0||a>=65536)return 0;int i=a&255,dst=(a>>8)-1;
  if(sim.tick||i>=N||!enabled_train(i)||!freight_kind(sim.tr[i].kind)||wagons()==0||sim.job_phase||dst>=active_stops||dst==spawn_station[i])return 0;
  auto&t=sim.tr[i];sim.job_train=i;sim.job_origin=spawn_station[i];sim.job_dest=dst>=0?dst:next_stop(sim.job_origin,t.kind);sim.job_phase=1;t.mass=job_mass(0.);return 1;}
 if(op==261)return sim.job_train;
 if(op==262)return a==sim.driver&&begin_job(int(a));
 if(op==263)return sim.job_phase;
 if(op==264)return sim.job_origin;
 if(op==265)return sim.job_dest;
 if(op==266)return sim.handling;
 if(op==267)return sim.job_duration>0?std::llround(1000.*sim.job_elapsed/sim.job_duration):0;
 if(op==268)return sim.job_train<0?0:std::llround(1000.*(sim.tr[sim.job_train].mass-job_mass(0.))/(wagons()*566.*100.));
 if(op==269)return sim.weather_changes;
 if(op==270)return sim.event_count;
 if(op==271)return sim.hold_used;
 if(op==272)return sim.job_transfers;
 if(op==273)return (sim.live_weather?1:0)|(sim.events?2:0);
 return 0;
}
