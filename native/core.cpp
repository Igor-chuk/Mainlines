// Mainlines blocking rail authority – standard C++17, no engine dependencies.
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <limits>
#include <cstring>
#include <vector>
#include <type_traits>
#include <numeric>
#include <functional>
#include <ctime>
#include <atomic>
#if defined(_WIN32)
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#endif
namespace ml {
constexpr double pi=3.141592653589793, A=1400.,R=260.,H=1./60., INF=1e12;
constexpr int N=3,MAX_ST=24,MAX_BLOCKS=400;int NB=32;
double L=2*A+2*pi*R, BL=L/NB, SPLIT=4*BL, MERGE=9*BL;
int layout=0,side_b=4,side_e=9;
double stations[MAX_ST]={166.,7*BL+40.,A+pi*R+675.};
#include "moscow_line.h"
#include "atlas_line.h"
double wrap(double a){a=std::fmod(a,L); return a<0?a+L:a;}
double gap(double a,double b){return wrap(b-a);}
double clamp(double x,double lo,double hi){return std::max(lo,std::min(hi,x));}
int blk(double s){return std::min(NB-1,int(wrap(s)/BL));}
int key(double s,bool siding){int b=blk(s);return (siding&&b>=side_b&&b<side_e)?NB+b:b;}
struct Pt{double x,y,z,yaw;};
double height(double s){if(layout>=2){auto p=atlas.at(s);double a=atlas_region==3?8.:atlas_region==0?3.:2.;
 return 1.5+a*(.52+.28*std::sin(p.x*.00081+p.z*.00026)+.2*std::cos(p.z*.00066))+.42*std::sin(p.x*.0021-p.z*.0013);}
 return 1.7*std::sin(2*pi*s/L)+.55*std::sin(6*pi*s/L);}
double grade(double s){return 1.7*(2*pi/L)*std::cos(2*pi*s/L)+.55*(6*pi/L)*std::cos(6*pi*s/L);}
double offset(double s){if(s<=SPLIT||s>=MERGE)return 0;auto m=clamp(std::min(s-SPLIT,MERGE-s)/96.,0,1);return 8*m*m*(3-2*m);}
Pt pose(double s,bool side){s=wrap(s);double x,z,t;
 if(layout>=2){auto p=atlas.at(s),vec=atlas.at(s+.4)-atlas.at(s-.4);x=p.x;z=p.z;t=std::atan2(vec.x,-vec.z);}
 else if(layout){auto p=city().at(s),tangent=city().at(s+.4)-city().at(s-.4);x=p.x;z=p.z;t=std::atan2(tangent.x,-tangent.z);}
 else if(s<A){x=0;z=-s;t=0;}else if(s<A+pi*R){t=(s-A)/R;x=R*(1-std::cos(t));z=-A-R*std::sin(t);}
 else if(s<2*A+pi*R){t=pi;x=2*R;z=-A+s-A-pi*R;}
 else{double f=(s-2*A-pi*R)/R;t=pi+f;x=R*(1+std::cos(f));z=R*std::sin(f);}
 if(side){x+=std::cos(t)*offset(s);z+=std::sin(t)*offset(s);const double d=(offset(s+.02)-offset(s-.02))/.04;t+=std::atan(d);}
 return{x,height(s),z,t}; // forward (sin(yaw),0,-cos(yaw)); visual rotation -yaw
}
// Smooth the bank at tangent entrances and through the eased turnout. Positive is right hand.
double curvature(double s,bool side){double d=pose(s+14,side).yaw-pose(s-14,side).yaw;return std::atan2(std::sin(d),std::cos(d))/28.;}
double bank(double s,bool side){return clamp(std::atan(15.*15.*curvature(s,side)/9.81),-.09,.09);}
constexpr int NC=12;
constexpr double IV_CARS[]={23.8,22.8,22.8,22.8,22.8,23.8};
constexpr int IV_N=6;
// Native dimensions in metres; sub-unit axes from scaled reference elevations.
constexpr double PL_CARS[]={20.500,17.125,17.125,20.500};
constexpr double BY_CARS[]={20.480,17.440,17.570,20.480,20.760,17.440,20.330};
constexpr double UA_CARS[]={20.425,26.696,26.696,26.696,26.696,26.696,26.696,26.696,20.425};
constexpr double ES_CARS[]={26.031,24.8,24.8,24.8,26.031};
int wagons();
int car_count(int kind){return freight_kind(kind)?2+wagons():kind==2?IV_N:kind==4?10:kind==5?8:kind==6?4:kind==7?7:kind==8?9:5;}
double unit_length(int kind,int j){return freight_kind(kind)?(j<2?(kind==3?18.15:20.):14.6):kind==2?IV_CARS[j]:kind==4?(j==0||j==9?26.195:24.75):kind==5?(j==0||j==7?26.25:24.75):kind==6?PL_CARS[j]:kind==7?BY_CARS[j]:kind==8?UA_CARS[j]:ES_CARS[j];}
double unit_back(int kind,int j){double s=unit_length(kind,j)*.5;for(int k=0;k<j;k++)s+=unit_length(kind,k);return s;}
// Door centre from the outer coupling axis or the start of an intermediate unit.
// Shared by visual stock and authority; door index increases in running direction.
constexpr double HEAD_DOORS[]={9.03,19.62}, MID_DOORS[]={6.55,18.22};
int sapsan_doors(int j){return j==0||j==9||j==4?1:j==5?0:2;}
int door_count(int kind){return freight_kind(kind)?0:kind==4?15:kind==5?13:kind==7?7:kind==8?16:car_count(kind)*2;}
double train_mass(int kind){return kind==6?134300.:kind==7?285000.:kind==8?560000.:kind==5?510000.:kind==4?638000.:kind==3?601000.:kind==1?613000.:kind==2?342000.:260200.;}
double train_length(int kind){return kind==6?75.250:kind==7?134.500:kind==8?227.722:kind==5?201.0:kind==4?250.39:kind==3?109.3:kind==1?113.:kind==2?138.8:126.462;}
int passenger_capacity(int kind){return kind==4?604:kind==5?452:kind==6?423:kind==7?794:kind==8?609:360;}
int regional_door_count(int kind,int j){return kind==7?1:kind==8&&(j==0||j==8)?1:2;}
double regional_door_local(int kind,int j,int k){
 double len=unit_length(kind,j);
 if(kind==6){if(j==0)return k==0?10.10:17.02;if(j==3)return len-(k==0?17.02:10.10);return k==0?3.15:13.97;}
 if(kind==7){constexpr double x[]={13.56,12.17,12.18,8.30,12.33,5.25,6.92};return x[j];}
 // The head has a traction-equipment section ahead of its rear passenger room.
 if(j==0)return len-6.02;if(j==8)return 6.02;return k==0?1.88:len-1.88;
}
double door_back(int n,int kind=0){
 if(regional_kind(kind)){for(int j=0;j<car_count(kind);j++){int count=regional_door_count(kind,j);if(n>=count){n-=count;continue;}
  return unit_back(kind,j)-unit_length(kind,j)*.5+regional_door_local(kind,j,n);}return -1.;}
 if(kind==4){for(int j=0;j<10;j++){int count=sapsan_doors(j);if(n>=count){n-=count;continue;}
  double base=unit_back(kind,j)-unit_length(kind,j)*.5;
  if(j==0)return base+8.83;
  if(j==9)return base+unit_length(kind,j)-8.83;
  return base+(n==0?1.825:22.925);}return -1.;}
 if(kind==5){for(int j=0;j<8;j++){int count=(j==0||j==7||j==4)?1:2;if(n>=count){n-=count;continue;}
  double base=unit_back(kind,j)-unit_length(kind,j)*.5;
  if(j==0)return base+9.65;
  if(j==7)return base+unit_length(kind,j)-9.65;
  return base+(n==0?1.95:22.80);}return -1.;}
 int j=n/2,k=n%2;double len=unit_length(kind,j),base=unit_back(kind,j)-len*.5;
 if(kind==2){constexpr double hd[]={10.95,19.65},mid[]={5.30,17.50};return base+(j==0?hd[k]:j==IV_N-1?len-hd[1-k]:mid[k]);}
 return base+(j==0?HEAD_DOORS[k]:j==4?len-HEAD_DOORS[1-k]:MID_DOORS[k]);}


constexpr double NTL[9]={0,.025,.07,.14,.24,.39,.57,.78,1.};
double curve_acc(double k){return 9.81*.90*std::abs(k);}
double davis_acc(int kind,double v){
 // Authored test consists in SI, A + B*v + C*v^2 / mass.
 if(kind==5)return .005+.00025*v+.000011*v*v;
 if(kind==4)return .006+.00032*v+.000020*v*v;
 if(kind==6)return .014+.00092*v+.000103*v*v;
 if(kind==7)return .011+.00070*v+.000070*v*v;
 if(kind==8)return .007+.00039*v+.000035*v*v;
 return freight_kind(kind)?(.0145+.0009*v+.000065*v*v):(.0165+.00118*v+.00015*v*v);
}
double rated_force(int kind,int notch,double v){
 // Regional game force curves use published nominal power and approximate
 // starting acceleration, not copies of actual train protection equipment.
 if(kind==6)return NTL[notch]*std::min(161000.,2.e6/std::max(1.,v))*clamp((44.444-v)/2.5,0.,1.);
 if(kind==7)return NTL[notch]*std::min(300000.,3.9e6/std::max(1.,v))*clamp((55.556-v)/3.,0.,1.);
 if(kind==8)return NTL[notch]*std::min(335000.,4.e6/std::max(1.,v))*clamp((44.444-v)/3.,0.,1.);
 // Retain the verified generic force-to-mass model as geometry/formation changes.
 if(kind==5){double fade=clamp((100.-v)/2.0,0.,1.);return NTL[notch]*std::min(350000.,10.e6/std::max(1.,v))*fade;}
 if(kind==4){double fade=clamp((69.444-v)/2.0,0.,1.);return NTL[notch]*std::min(328000.,8.e6/std::max(1.,v))*fade;}
 if(kind==2){double fade=clamp((44.45-v)/5.,0.,1.);return NTL[notch]*std::min(train_mass(kind)*1.025,5.15e6/std::max(1.,v))*fade;}
 if(kind==3){double fade=clamp((27.78-v)/3.,0.,1.);return NTL[notch]*std::min(550000.,3.55e6/std::max(1.,v))*fade;}
 double scale=kind==1?(613000./386000.):(260200./128000.);
 double power=(kind==1?1.85e6:1.55e6)*scale,force=(kind==1?208000.:148000.)*scale;
 const double fade=clamp(((kind==1?30.:44.)-v)/(kind==1?4.:6.),0.,1.);
 return NTL[notch]*std::min(force,power/std::max(1.,v))*fade;
}
enum Safety:int {NORMAL=0,TRIPPED=1,AWAIT_ACK=2,AWAIT_SET=3,AWAIT_RELEASE=4,WAIT_CLEAR=5,COLLISION=6};
struct Train{double s=0,prev=0,v=0,prev_v=0,mass=0,len=0,acc=0,pressure=0,odo=0;
 int kind=0,traction=0,brake=0,target=0,served=0,missed=0,last_grade=0,lap=0,safety=NORMAL;
 double motor=0,trip_odo=0,trip_speed=0,trip_stop_distance=0;bool manual_emergency=false;int door_mask=0,door_motion=0,door_position=0;
 std::array<double,NC> tilt{},prev_tilt{},tilt_rate{};
 bool ai=true,doors=false,side=false,scheduled=true,atstop=false;int dwell=0;int64_t due=0,depart=0,late_ticks=0;};
struct Sim{std::array<Train,N> tr{};int64_t tick=0;int driver=-1,weather=0,route=0,refused=0,emergency=0,conflicts=0;int owner[2*MAX_BLOCKS]{};int collisions=0;
 int stops=7,dwell_seconds=5,start_minute=462,demand=1,freight_load=100,freight_wagons=5,guest=-1;
 int queued[MAX_ST][MAX_ST]{},riders[N][MAX_ST]{},finished=0,generated=0,boarded=0;
 uint32_t seed=417;
 bool live_weather=false,events=false,hold_used=false,handling=false;
 uint32_t world_random=417;
 double wet=0.,snow=0.;
 int weather_changes=0,event_count=0,incident=0,incident_train=-1;
 int64_t weather_next=0,event_next=0,incident_until=0;
 int job_train=-1,job_phase=0,job_origin=-1,job_dest=-1,job_elapsed=0,job_duration=0,job_transfers=0;
 };
Sim sim;
int wagons(){return sim.freight_wagons;}
double consist_mass(int n,int load,int kind=1){return (kind==3?276000.:288000.)+n*(8400.+566.*load);}
constexpr int D=300;
int st_here(const Train&t){for(int j=0;j<active_stops;j++){double e=std::fabs(wrap(t.s-stations[j]+.5*L)-.5*L);if(e<=7.)return j;}return -1;}
double signed_gap(double from,double to){return wrap(to-from+.5*L)-.5*L;}
double platform_tail(){return is_highspeed(layout)?-285.:layout==4?-250.:-145.;}
int platform_for(const Train&t){
 for(int j=0;j<active_stops;j++){
   // On the branch the middle station has a platform on its outside.
   if(j==station_side && t.side && offset(stations[j])<7.9)continue;
   if(freight_kind(t.kind)){double a=signed_gap(stations[j],t.s-3.0);if(a>=platform_tail()&&a<=29.)return j;}
   else for(int n=0;n<door_count(t.kind);n++){double a=signed_gap(stations[j],t.s-door_back(n,t.kind));if(a>=platform_tail()&&a<=29.)return j;}
 }return -1;
}
int platform_mask(const Train&t){int p=platform_for(t);if(p<0||freight_kind(t.kind))return 0;int mask=0;
 for(int n=0;n<door_count(t.kind);n++){double a=signed_gap(stations[p],t.s-door_back(n,t.kind));
   if(a>=platform_tail()&&a<=29.)mask|=1<<n;}return mask;}
void close_doors(Train&t){if(t.doors)t.door_motion=t.door_position;t.doors=false;t.door_mask=0;}
bool open_doors(Train&t){if(freight_kind(t.kind)||t.v>.08)return false;t.door_mask=platform_mask(t);t.doors=t.door_mask!=0;if(t.doors)t.door_motion=54-t.door_position;return t.doors;}
void occupy(){
 std::fill(std::begin(sim.owner),std::end(sim.owner),-1);
 for(int i=0;i<N;i++){if(!enabled_train(i))continue;const auto&t=sim.tr[i];for(double d=0;d<t.len+4;d+=3){int k=key(t.s-std::min(d,t.len),t.side);if(sim.owner[k]!=-1&&sim.owner[k]!=i)sim.conflicts++;sim.owner[k]=i;}}
}
bool effective_side(int id,double x){auto&t=sim.tr[id];if(blk(t.s)>=side_b&&blk(t.s)<=side_e)return t.side;
 if(gap(t.s,SPLIT)<gap(t.s,x)+.01)return t.ai?(id==1):sim.route!=0;
 return t.side;}
int aspect(int id,int ahead){auto&t=sim.tr[id];int b=blk(t.s);
 for(int d=ahead;d<=ahead+1;d++){double s=wrap((b+d+.5)*BL);int o=sim.owner[key(s,effective_side(id,s))];if(o>=0&&o!=id)return d==ahead?0:1;}
 return 2;}
double red_distance(int id){const auto&t=sim.tr[id];int b=blk(t.s);
 for(int d=1;d<=NB;d++){double center=wrap((b+d+.5)*BL);int o=sim.owner[key(center,effective_side(id,center))];if(o>=0&&o!=id)return std::max(0.,gap(t.s,(b+d)*BL)-.8);}
 return INF;}
double clearance(int id) {
 const auto&t=sim.tr[id];double best=INF;
 for(int j=0;j<N;j++)if(j!=id&&enabled_train(j)) {
   const auto&u=sim.tr[j];double ahead=gap(t.s,u.s-u.len);
   if(ahead>150.)continue;
   const auto p=pose(t.s+ahead,t.side),r=pose(u.s-u.len,u.side);
   if(std::hypot(p.x-r.x,p.z-r.z)<2.9) best=std::min(best,ahead-.18);
 }
 return std::max(0.,best);
}
bool current_has_other(int id) {
 const auto&t=sim.tr[id];int section=key(t.s,t.side);
 for(int j=0;j<N;j++)if(j!=id&&enabled_train(j)){const auto&u=sim.tr[j];
 for(double d=0;d<u.len+3;d+=3) if(key(u.s-std::min(d,u.len),u.side)==section)return true;}
 return false;
}
double train_curvature(const Train&t){return (curvature(t.s,t.side)+curvature(t.s-t.len*.5,t.side)+curvature(t.s-t.len,t.side))/3.;}
double train_grade(const Train&t){return (height(t.s)-height(t.s-t.len))/t.len;}
void body_suspension(Train&t){
 int n=car_count(t.kind);
 for(int j=0;j<n;j++){
   double back=unit_back(t.kind,j);
   double s=t.s-back,k=curvature(s,t.side),a=t.v*t.v*k-9.81*std::sin(bank(s,t.side));
   double wanted=clamp(-a*(freight_kind(t.kind)?.013:.024),-.055,.055);
   t.prev_tilt[j]=t.tilt[j];
   // Damped torsional suspension, no discontinuity at turnout/curve entry.
   double acc=10.*(wanted-t.tilt[j])-5.4*t.tilt_rate[j];
   t.tilt_rate[j]+=acc*H;t.tilt[j]+=t.tilt_rate[j]*H;
 }
}
int nearest_next(double s,int kind){int j=-1;for(int k=0;k<active_stops;k++)if((freight_kind(kind)||(sim.stops&(1<<k)))&&(j<0||gap(s,stations[k])<gap(s,stations[j])))j=k;return j;}
double limit(const Train&t){int b=blk(t.s);if(is_highspeed(layout)&&highspeed_kind(t.kind)){
 if(b>=side_b&&b<side_e&&t.side)return 18.;
 return clamp(std::sqrt(1.05/std::max(.00008,std::abs(train_curvature(t)))),12.,layout==22&&t.kind==5?100.:69.444);}
 if(layout>=2){if(b>=side_b&&b<side_e&&t.side)return 13.;
 return clamp(std::sqrt(1.05/std::max(.0003,std::abs(train_curvature(t)))),12.,freight_kind(t.kind)?24.:34.);}if(b>=side_b&&b<side_e&&t.side)return freight_kind(t.kind)?12.:13.;if((b>=10&&b<=15)||(b>=26))return freight_kind(t.kind)?15.:20.;return freight_kind(t.kind)?17.:25.;}
int next_stop(int from,int kind){for(int n=1;n<=active_stops;n++){int k=(from+n)%active_stops;if(freight_kind(kind)||((sim.stops>>k)&1))return k;}return (from+1)%active_stops;}
void ai_duty(int i){
 auto&t=sim.tr[i];t.ai=true;
 if(freight_kind(t.kind)){t.scheduled=(i==sim.job_train&&sim.job_phase==2);
  if(t.scheduled)t.target=sim.job_dest;
  else if(!sim.handling){t.atstop=false;t.dwell=0;}
 }else{t.scheduled=true;t.target=t.atstop?next_stop(t.last_grade,t.kind):nearest_next(t.s,t.kind);}
}
bool has_pax_service(){for(int i=0;i<N;i++)if(enabled_train(i)&&!freight_kind(roster(i)))return true;return false;}
void seed_demand(){if(!has_pax_service())return;for(int j=0;j<active_stops;j++)for(int k=0;k<active_stops;k++)if(j!=k){sim.queued[j][k]=sim.demand*(2+int((sim.seed+j*3+k)%7));sim.generated+=sim.queued[j][k];}}
void passengers_tick(){
 if(!has_pax_service())return;
 if(sim.demand && sim.tick%(300/sim.demand)==0){
  sim.seed=1664525u*sim.seed+1013904223u;int from=int((sim.seed>>8)%active_stops),to=(from+1+int((sim.seed>>20)%(active_stops-1)))%active_stops;
  if(sim.queued[from][to]<96){sim.queued[from][to]++;sim.generated++;}
 }
 if(sim.tick%18!=0)return;
 for(int i=0;i<N;i++){auto&t=sim.tr[i];if(freight_kind(t.kind)||t.v>.08||!t.doors||t.door_position!=54||!t.door_mask)continue;
 int k=platform_for(t);if(k<0||!(sim.stops&(1<<k)))continue;int slots=std::min(5,__builtin_popcount(unsigned(t.door_mask)));
 while(slots-->0){int &off=sim.riders[i][k];if(off){off--;sim.finished++;continue;}
 int to=k;for(int off=1;off<active_stops;off++){int cand=(k+off)%active_stops;if((sim.stops&(1<<cand))&&sim.queued[k][cand]){to=cand;break;}}
 if(!(sim.stops&(1<<to))||!sim.queued[k][to]||std::accumulate(sim.riders[i],sim.riders[i]+active_stops,0)>=passenger_capacity(t.kind))break;
 sim.queued[k][to]--;sim.riders[i][to]++;sim.boarded++;}
 t.mass=train_mass(t.kind)+75*std::accumulate(sim.riders[i],sim.riders[i]+active_stops,0);
 }}
int64_t leg_ticks(const Train&t,int from,int to){if(highspeed_kind(t.kind))return std::llround((gap(stations[from],stations[to])/(t.kind==5&&layout==22?44.5:35.)+72.)*60.);return std::llround((gap(stations[from],stations[to])/(freight_kind(t.kind)?10.7:14.5)+(freight_kind(t.kind)?22.:18.))*60.);}
void reset(){legacy_service=false;sim=Sim{};sim.stops=(1<<active_stops)-1;seed_demand();for(int i=0;i<N;i++){auto&t=sim.tr[i];int home=spawn_station[i];t.kind=roster(i);t.mass=train_mass(t.kind);t.len=train_length(t.kind);t.s=stations[home];t.prev=t.s;t.side=i==1;t.scheduled=!freight_kind(t.kind);t.brake=5;t.pressure=1;t.atstop=true;t.dwell=960+i*120;t.depart=t.dwell;if(!freight_kind(t.kind)&&enabled_train(i))open_doors(t);t.door_position=t.doors?54:0;t.door_motion=0;t.target=(home+1)%active_stops;t.last_grade=home;t.due=t.depart+leg_ticks(t,home,t.target);}occupy();}

bool stopped(const Train&t){return t.v<.08;}
bool switch_available(){for(auto&t:sim.tr){double d=gap(t.s,SPLIT);if(d<90)return false;double aft=gap(SPLIT,t.s);if(aft<t.len+6)return false;}return true;}
#include "living_world.h"
double adhesive(){return surface_adhesion();}
void contacts(){
 // Swept longitudinal coupler contact using old and proposed positions. At impact,
 // a perfectly inelastic game contact conserves momentum; both trains brake.
 // This is a safe simulated stop outcome, not derailment or operational modeling.
 for(int pass=0;pass<2;pass++)for(int i=0;i<N;i++)for(int j=0;j<N;j++)if(i!=j&&enabled_train(i)&&enabled_train(j)){
   Train&a=sim.tr[i];Train&b=sim.tr[j];
   double da=gap(a.prev,a.s),db=gap(b.prev,b.s);
   double g=signed_gap(a.prev,b.prev-b.len)-.18;
   if(g<-.005||g>da-db+.000001||da<db+.000001)continue;
   double f=clamp(g/(da-db),0.,1.);
   auto pa=pose(a.prev+da*f,a.side),pb=pose(b.prev+db*f-b.len,b.side);
   if(std::hypot(pa.x-pb.x,pa.z-pb.z)>2.90)continue;
   double va=a.prev_v+(a.v-a.prev_v)*f,vb=b.prev_v+(b.v-b.prev_v)*f;
   double common=std::max(0.,(a.mass*va+b.mass*vb)/(a.mass+b.mass));
   double tail=common*H*(1.-f);
   // No discontinuous position changes: only integrate up to impact and then jointly.
   double na=da*f+tail,nb=db*f+tail;
   a.s=wrap(a.prev+na);b.s=wrap(b.prev+nb);a.odo+=na-da;b.odo+=nb-db;
   a.v=b.v=common;
   if(a.safety!=COLLISION||b.safety!=COLLISION)sim.collisions++;
   for(Train*t:{&a,&b}){t->safety=COLLISION;t->traction=0;t->motor=0;t->atstop=false;close_doors(*t);}
 }
}
void step(){
 sim.tick++;live_tick();occupy();
 for(int i=0;i<N;i++){
 auto&t=sim.tr[i];if(!enabled_train(i))continue;if(t.door_motion>0){t.door_motion--;t.door_position+=t.doors?1:-1;}t.prev=t.s;t.prev_v=t.v;double old=t.s, dst=gap(t.s,stations[t.target]);double red=red_distance(i);
 if(t.atstop&&!transfer_active(i)&&!(t.ai&&i==sim.job_train&&sim.job_phase==2&&t.last_grade==sim.job_dest)){if(t.dwell>0)t.dwell--;if(t.ai&&t.dwell==0){close_doors(t);t.atstop=false;}else if(t.dwell==0&&!t.doors&&t.traction>0){t.atstop=false;}}
 if(t.safety!=NORMAL||t.manual_emergency)t.traction=0;
 if(t.ai&&t.safety==NORMAL&&!t.manual_emergency){
 double stop=std::min(t.scheduled?dst:INF,red-2.);
 double bnom=(freight_kind(t.kind)?.24:.42)*adhesive();
 // Feedforward braking plus bounded velocity error; asymptotic low-speed approach.
 double desired=std::min(limit(t)*.87,std::min(std::sqrt(std::max(0.,2*bnom*(stop-.42))),std::max(0.,(stop-.4)*.52)));
 if(t.atstop||t.doors||t.door_motion>0||transfer_active(i))desired=0.;
 if(desired<.16){t.brake=6;t.traction=0;}
 else if(t.v>desired-.05){t.traction=0;
 double feed=(desired<limit(t)*.87-.05)?bnom:0;
 t.brake=int(clamp(std::round(7.*(feed+.85*(t.v-desired))/((freight_kind(t.kind)?.76:1.08)*adhesive())),0,7));}
 else{t.brake=0;double resistance=davis_acc(t.kind,t.v)+curve_acc(train_curvature(t))+9.81*train_grade(t);
 double requested=t.mass*std::max(0.,resistance+(desired-t.v)*.62);
 int notch=1;while(notch<8 && rated_force(t.kind,notch,t.v)*incident_force(i)<requested)++notch;
 t.traction=notch;}
 }
 bool permitted=t.safety==WAIT_CLEAR&&!current_has_other(i)&&red_distance(i)>4.&&clearance(i)>40.;
 // Emergency is a separate, faster response from routine service braking. These
 // are authored simulator accelerations, not measured protection or brake settings.
 bool emergency=(t.safety!=NORMAL&&!permitted)||t.manual_emergency;
 double p=emergency?1.:(permitted?0.:t.brake/7.);
 double tau=p>t.pressure?(emergency?(freight_kind(t.kind)?.55:.23):(freight_kind(t.kind)?1.9:.48)):(freight_kind(t.kind)?2.4:.73);
 t.pressure+=(p-t.pressure)*(1-std::exp(-H/tau));
 const double requested=(t.doors||t.door_motion>0||t.atstop||t.brake>0||t.safety!=NORMAL||t.manual_emergency||transfer_active(i))?0.:rated_force(t.kind,t.traction,t.v)*incident_force(i);
 t.motor+=(requested-t.motor)*(1-std::exp(-H/(requested<t.motor?.25:(freight_kind(t.kind)?1.25:.43))));
 if(t.doors||t.door_motion>0||t.safety!=NORMAL||t.manual_emergency||transfer_active(i))t.motor=0.;
 double design_mass=train_mass(t.kind);
 // A partial load compensation preserves the mass dependence of braking force.
 // Nominal decel is bounded by the game wheel/rail adhesion law in every weather state.
 double response=(emergency?(freight_kind(t.kind)?1.13:1.52):(freight_kind(t.kind)?.76:1.08));
 double brk=std::min(design_mass*clamp(std::sqrt(t.mass/design_mass),.75,1.25)*response,t.mass*response*1.25)*adhesive()*t.pressure;
 double drag=t.mass*(davis_acc(t.kind,t.v)+curve_acc(train_curvature(t))+9.81*train_grade(t));
 t.acc=(t.motor-brk-drag)/t.mass;
 if(t.v<.01&&t.motor<100&&t.brake>0)t.acc=std::min(0.,t.acc);
 double v=std::max(0.,t.v+t.acc*H);
 if((t.doors||t.door_motion>0||t.atstop||transfer_active(i))&&stopped(t))v=0;double ds=(v+t.v)*.5*H;
 // A missed red is a game event, then brakes build normally. No velocity/position snap.
 if(t.safety==NORMAL&&red<INF&&ds>red&&t.v>.08){
   t.safety=TRIPPED;t.trip_odo=t.odo+red;t.trip_speed=t.v;t.traction=0;t.brake=0;t.motor=0;sim.emergency++;
 }
 if(t.ai&&t.scheduled&&!t.atstop&&dst<=ds&&v<.05){ds=dst;v=0;}
 t.v=v;t.s=wrap(old+ds);t.odo+=ds;t.lap+=t.s+.001<old;
 body_suspension(t);
 if(t.safety==TRIPPED&&v==0.){t.trip_stop_distance=t.odo-t.trip_odo;t.safety=AWAIT_ACK;}
 if(t.safety==WAIT_CLEAR){
   
   if(permitted&&t.pressure<.09)t.safety=NORMAL;
 }
 if(blk(old)<side_b&&blk(t.s)==side_b)t.side=t.ai?(i==1):sim.route!=0;
 if(t.safety==NORMAL&&t.scheduled&&!t.atstop&&t.v<.04&&st_here(t)==t.target){
 int arrived=t.target;t.served++;t.last_grade=arrived;t.target=next_stop(arrived,t.kind);if(freight_kind(t.kind)){if(i==sim.job_train&&sim.job_phase==2)t.scheduled=false;else t.target=arrived==spawn_station[i]?((spawn_station[i]+std::max(1,active_stops/2))%active_stops):spawn_station[i];}t.atstop=true;t.late_ticks=sim.tick-t.due;t.depart=std::max(sim.tick+60*sim.dwell_seconds,t.due+60*sim.dwell_seconds);t.depart+=delay_arrival(i);t.dwell=int(t.depart-sim.tick);t.due=t.due+60*sim.dwell_seconds+leg_ticks(t,arrived,t.target);if(!freight_kind(t.kind)&&t.ai)open_doors(t);t.traction=0;t.brake=5;t.v=0;
 }else if(t.scheduled&&!t.atstop&&dst<=ds&&st_here(t)!=-1&&v>=.16){
 // Let a human stop up to 7 m beyond the marker. Mark a missed stop only after leaving its tolerance.
 }
 if(t.scheduled&&!t.atstop&&t.v>.1){double after=gap(stations[t.target],t.s);if(after>7&&after<=7+ds+.0001){t.missed++;int missed=t.target;t.target=next_stop(t.target,t.kind);t.due=std::max(sim.tick,t.due)+leg_ticks(t,missed,t.target);}}
 // Update occupancy after this train's move to serialize competing reservations at a junction.
 occupy();
 }
 contacts();occupy();passengers_tick();
}
#include "state_wire.h"
// Diagnostic only: thread CPU time distinguishes actual work from scheduler stalls.
int64_t thread_cpu_us(){
#if defined(_WIN32)
 FILETIME born{},dead{},kernel{},user{};if(!GetThreadTimes(GetCurrentThread(),&born,&dead,&kernel,&user))return -1;ULARGE_INTEGER k{},u{};k.LowPart=kernel.dwLowDateTime;k.HighPart=kernel.dwHighDateTime;u.LowPart=user.dwLowDateTime;u.HighPart=user.dwHighDateTime;return int64_t((k.QuadPart+u.QuadPart)/10);
#elif defined(CLOCK_THREAD_CPUTIME_ID)
 timespec ts{};if(clock_gettime(CLOCK_THREAD_CPUTIME_ID,&ts)!=0)return -1;return int64_t(ts.tv_sec)*1000000+ts.tv_nsec/1000;
#else
 return -1;
#endif
}
// Exact per-thread last-pose cache: the script used to evaluate the same
// immutable route point independently for x, y, z and yaw. No simulation
// state or geometry is approximated; map rebuild always revises the key.
std::atomic<bool> geometry_query_cache_enabled{false};
std::atomic<uint64_t> geometry_query_revision{1};
struct QueryPoseCache{uint64_t revision=0;int64_t arg=0;std::array<int64_t,4> values{};};
thread_local QueryPoseCache query_pose_cache;
int64_t pose_query(int64_t op,int64_t a){
 if(!geometry_query_cache_enabled.load(std::memory_order_relaxed)){
  int side=int(a&1);double s=(a>>1)*.001;auto p=pose(s,side);double val=op==10?p.x:op==11?p.y:op==12?p.z:p.yaw;return std::llround(val*(op==13?1e6:1000));
 }
 auto revision=geometry_query_revision.load(std::memory_order_relaxed);
 auto &c=query_pose_cache;
 if(c.revision!=revision||c.arg!=a){auto p=pose((a>>1)*.001,bool(a&1));c.arg=a;c.revision=revision;c.values={std::llround(p.x*1000),std::llround(p.y*1000),std::llround(p.z*1000),std::llround(p.yaw*1e6)};}
 return c.values[op-10];
}
int64_t q(int64_t op,int64_t a){
 if(op==288){if(layout<2)return -1;double mate=atlas.opposite(a*.001);return mate<0?-1:std::llround(mate*1000.);}
 // Once a NEW scenario is chosen, stage unattended freight off the public
 // platform. Keep the requested player's freight cab/job start intact.
 if(op==289){
  if(sim.tick||a < -1||a>=N)return 0;
  for(int i=0;i<N;i++){auto&t=sim.tr[i];if(i==a||i==sim.job_train||!enabled_train(i)||!freight_kind(t.kind))continue;
   for(int offset=0;offset<16;offset++){double s=wrap(stations[spawn_station[i]]+t.len+170.+offset*75.);bool clear=true;
    for(int k=0;k<active_stops;k++){double gap=signed_gap(stations[k],s);if(gap>platform_tail()-36.&&gap<t.len+65.)clear=false;}
    for(int j=0;j<N;j++)if(i!=j&&enabled_train(j)){const auto&u=sim.tr[j];double d=signed_gap(u.s,s);if(d> -u.len-48.&&d<t.len+48.)clear=false;}
    if(!clear)continue;
    t.s=t.prev=s;t.scheduled=t.atstop=false;t.dwell=0;t.brake=0;t.pressure=0;t.target=nearest_next(s,t.kind);break;
   }
  }occupy();return 1;
 }
 if(op==286)return thread_cpu_us();
 if(op==287){if(a<0)return geometry_query_cache_enabled.load(std::memory_order_relaxed);geometry_query_cache_enabled.store(a!=0,std::memory_order_relaxed);geometry_query_revision.fetch_add(1,std::memory_order_relaxed);return 1;}
 if(op>=250&&op<=253)return workshop_op(op,a);
 if(op>=254&&op<=273)return living_op(op,a);
 if(op==275){if(sim.tick!=0||!freight_kind(int(a))||a>3||a<1||(is_mcd(layout)||is_highspeed(layout))||(!adaptation&&compatibility(int(a))))return 0;if(freight_selection!=int(a)){freight_selection=int(a);reset();}return 1;}
 if(op==276)return freight_selection;
 if(op==277)return is_highspeed(layout)?layout-HS_FIRST+1:0;
 if(op==278){if(sim.tick!=0||!is_highspeed(layout)||!highspeed_kind(int(a))||compatibility(int(a)))return 0;if(passenger_selection!=int(a)){passenger_selection=int(a);reset();}return 1;}
 if(op==279)return is_highspeed(layout)?passenger_selection:0;
 if(op==280)return regional_default();
 if(op==281)return regional_default()?passenger_selection:0;
 if(op==282)return std::llround(platform_tail()*1000.);
 if(op==283)return a>=0&&a<=8?door_count(int(a)):-1;
 if(op==284)return regional_selectable(int(a));
 if(op==285){if(sim.tick!=0||!regional_selectable(int(a)))return 0;if(passenger_selection!=int(a)){passenger_selection=int(a);reset();}return 1;}
 if(op==230){int id=a&255;bool adapt=(a&256)!=0;if(a<0||a>511||id>HS_LAST||(is_custom(id)&&!customs[id-BASE_MAP].used))return 0;configure_world(id,adapt);geometry_query_revision.fetch_add(1,std::memory_order_relaxed);reset();return 1;}
 if(op==234)return active_stops;if(op==235)return a>=0&&a<active_stops?station_nodes[a]:-1;
 if(op==236)return atlas_region;if(op==237)return atlas_gauge;if(op==238)return atlas_power;
 if(op==249)return is_mcd(layout)?layout-MCD_FIRST+1:0;
 if(op==239)return compatibility(int(a));if(op==240)return adaptation;if(op==241)return a>=0&&a<N?enabled_train(a):0;
 if(op==242)return a>=0&&a<N?spawn_station[a]:-1;if(op==243)return station_side;
 if(op==245){if(layout<2||a<0||a>=NB)return -1;double s=atlas.opposite((a+.5)*BL);return s<0?-1:blk(s);}
 if(op==247){if(layout<2||a<0||a>=NB)return 0;double s=(a+.5)*BL;
 for(int k=0;k<active_stops-1;k++){if(station_nodes[k]==station_nodes[k+1])continue;
 double mid=(stations[k]+stations[k+1])*.5;if(std::abs(s-mid)<BL*.76)return 1;}return 0;}
 if(op==248){if(atlas_power!=3)return atlas_power;return a<NB/3?1:2;}
 if(op==246){if(layout<2||a<0||a>=NB)return 0;double s=(a+.5)*BL;int k=0;for(int j=1;j<active_stops;j++)if(std::abs(s-stations[j])<std::abs(s-stations[k]))k=j;return station_nodes[k];}
 if(op==244)return layout>=2?std::llround((atlas.far_marker-stations[0])*1000):std::llround(L*1000);
 if(op==231)return layout;if(op==232)return side_b;if(op==233)return side_e;
 if(op>=200&&op<=207)return wire_op(op,a);
 if(op==210){if(sim.tick!=0||a<0||a>2)return 0;sim.demand=a;sim.generated=0;seed_demand();return 1;}
 if(op==211){if(sim.tick!=0||a<3||a>=(1<<active_stops)||__builtin_popcount(unsigned(a))<2)return 0;sim.stops=a;
  for(int i=0;i<N;i++){auto&t=sim.tr[i];int home=spawn_station[i];t.target=next_stop(home,t.kind);
   if(!freight_kind(t.kind)&&!(sim.stops&(1<<home))){t.doors=false;t.door_position=t.door_motion=t.door_mask=0;t.dwell=0;t.atstop=false;t.depart=0;}
   t.due=t.depart+leg_ticks(t,home,t.target);}return 1;}
 if(op==212){if(sim.tick!=0||a<5||a>90)return 0;sim.dwell_seconds=a;return 1;}
 if(op==213){if(sim.tick!=0||a<0||a>1439)return 0;sim.start_minute=a;return 1;}
 if(op==214){if(sim.tick!=0||a<10||a>100)return 0;sim.freight_load=a;for(auto &u:sim.tr)if(freight_kind(u.kind))u.mass=consist_mass(wagons(),a,u.kind);return 1;}
 if(op==215){if(sim.tick!=0||a<=0||a>0xffffffffLL)return 0;sim.seed=uint32_t(a);return 1;}
 if(op==227){if(sim.tick!=0||a<0||a>9||40.+14.6*a>174.)return 0;
  sim.freight_wagons=a;for(auto &u:sim.tr)if(freight_kind(u.kind)){u.mass=consist_mass(wagons(),sim.freight_load,u.kind);u.len=(u.kind==3?36.30:40.)+14.6*a;}occupy();return 1;}
 if(op==228)return wagons();
 if(op==216)return sim.start_minute;
 if(op==217)return sim.stops;
 if(op==218)return (a>=0&&a<N)?std::accumulate(sim.riders[a],sim.riders[a]+active_stops,0):-1;
 // Read-only, already-serialized authoritative passengers for presentation.
 if(op==274){auto id=a>>8, dst=a&255;return id>=0&&id<N&&dst<active_stops?sim.riders[id][dst]:-1;}
 if(op==219)return (a>=0&&a<active_stops)?std::accumulate(sim.queued[a],sim.queued[a]+active_stops,0):-1;
 if(op==220)return sim.finished;
 if(op==221)return sim.generated;
 if(op==222)return sim.boarded;
 if(op==224)return sim.guest;
 if(op==225){if(a==-1){if(sim.guest!=-1){ai_duty(sim.guest);}sim.guest=-1;return 1;}
  if(a<0||a>=N||!enabled_train(a)||a==sim.driver||sim.guest!=-1||!sim.tr[a].ai||!stopped(sim.tr[a])||sim.tr[a].safety!=NORMAL)return 0;
  sim.guest=a;sim.tr[a].ai=false;sim.tr[a].traction=0;sim.tr[a].brake=5;return 1;}
 if(op==226){int cmd=(a>>16)&255;int arg=int(a&65535);
 if(sim.guest<0||(cmd!=3&&cmd!=4&&cmd!=5&&cmd!=9&&cmd!=36))return 0;
 int host=sim.driver;sim.driver=sim.guest;auto r=q(cmd,arg);sim.driver=host;return r;}

 if(op>=10&&op<=13)return pose_query(op,a);
 #ifdef MAINLINES_TESTS
 // Only a separately compiled test fixture reads these scenario commands; the shipped library has no injector.
 if(op==900){reset();auto&t=sim.tr[0];sim.driver=0;t.ai=false;t.scheduled=false;t.side=false;t.s=a>=0?a:0;t.prev=t.s;t.v=t.prev_v=0;t.atstop=t.doors=false;t.door_mask=0;t.door_motion=0;t.door_position=0;t.dwell=0;t.brake=0;t.pressure=0;
 for(int j=1;j<N;j++){auto&u=sim.tr[j];u.s=wrap(t.s+L*(.33*j));u.prev=u.s;u.atstop=true;u.ai=false;u.scheduled=false;u.doors=false;u.door_mask=0;u.door_motion=0;u.door_position=0;u.brake=7;u.pressure=1;u.dwell=999999;}
 occupy();return 1;}
 if(op==901){sim.tr[0].v=sim.tr[0].prev_v=a*.001;return 1;}
 if(op==902){auto&u=sim.tr[1];u.s=wrap(a);u.prev=u.s;u.side=false;occupy();return 1;}
 if(op==904){auto&t=sim.tr[0];t.kind=int(clamp(a,0,8));t.mass=train_mass(t.kind);t.len=train_length(t.kind);return 1;}
 if(op==907){auto&t=sim.tr[0];t.side=bool(a);return 1;}
 if(op==905){auto&u=sim.tr[1];u.v=u.prev_v=a*.001;u.atstop=false;u.brake=0;u.pressure=0;return 1;}
 if(op==906){auto&t=sim.tr[0];t.mass=a;return 1;}
 if(op==903){auto&t=sim.tr[0];return std::llround((davis_acc(t.kind,t.v)+curve_acc(train_curvature(t)))*1e6);}
 #endif
 if(op==14)return std::llround(L*1000);if(op==15)return (a>=0&&a<active_stops)?std::llround(stations[a]*1000):-1;
 if(op==16)return std::llround(BL*1000);if(op==17)return NB;
 if(op==30)return a>=0&&a<=8?car_count(int(a)):-1;
 if(op==31||op==32){int kind=(a>>4)&15,j=a&15;if(kind>8||j>=car_count(kind))return -1;return std::llround((op==31?unit_length(kind,j):unit_back(kind,j))*1000);}
 if(op==33){int kind=(a>>8)&255,n=a&255;return a>=0&&kind<=8&&n<door_count(kind)?std::llround(door_back(n,kind)*1000):-1;}
 if(op==18)return std::llround(bank((a>>1)*.001,bool(a&1))*1e6);
 switch(op){
 case 0:reset();return 1;
 case 1:for(int j=0;j<clamp(a,0,6000);j++)step();return sim.tick;
 case 2:{if(a < -1 || a>=N||(a>=0&&(!enabled_train(a)||a==sim.guest)))return 0;if(a==sim.driver)return 1;if(sim.driver>=0&&(!stopped(sim.tr[sim.driver])||sim.tr[sim.driver].safety!=NORMAL||sim.tr[sim.driver].manual_emergency))return 0;if(a>=0&&(!stopped(sim.tr[a])||sim.tr[a].safety!=NORMAL))return 0;
 if(sim.driver>=0){auto&old=sim.tr[sim.driver];ai_duty(sim.driver);if(old.doors){old.atstop=true;old.dwell=std::max(old.dwell,D);}}
 sim.driver=int(a);if(a>=0){auto&t=sim.tr[a];t.ai=false;t.traction=0;t.brake=5;}return 1;}
 case 3:if(sim.driver<0||transfer_active(sim.driver)||sim.tr[sim.driver].safety!=NORMAL||sim.tr[sim.driver].manual_emergency)return 0;sim.tr[sim.driver].traction=int(clamp(a,0,8));return 1;
 case 4:{
 if(sim.driver<0)return 0;auto&t=sim.tr[sim.driver];
 if(t.safety==AWAIT_SET){if(a>=5)t.safety=AWAIT_RELEASE;}
 else if(t.safety==AWAIT_RELEASE){if(a==0)t.safety=WAIT_CLEAR;}
 else if(t.safety!=NORMAL)return 0;
 if(t.manual_emergency){if(!stopped(t))return 0;if(a<7)t.manual_emergency=false;}
 t.brake=int(clamp(a,0,7));return 1;}
 case 9:{if(sim.driver<0)return 0;auto&t=sim.tr[sim.driver];if(t.safety!=AWAIT_ACK||!stopped(t))return 0;
 t.safety=AWAIT_SET;return 1;}

 case 5:{if(sim.driver<0)return 0;auto&t=sim.tr[sim.driver];if(freight_kind(t.kind)||!stopped(t)||t.safety!=NORMAL)return 0;
 if(t.doors){close_doors(t);t.dwell=0;return 1;}return open_doors(t);}
 case 36:{if(sim.driver<0)return 0;auto&t=sim.tr[sim.driver];if(t.safety!=NORMAL)return 0;t.manual_emergency=true;t.brake=7;t.traction=0;t.motor=0;return 1;}
 case 6:set_weather_game(int(clamp(a,0,5)),sim.tick==0);return 1;
 case 7:if(!switch_available()){sim.refused++;return 0;}sim.route=int(a!=0);return 1;
 case 8:{if(sim.driver<0)return 0;auto&t=sim.tr[sim.driver];t.scheduled=(a!=0);
 if(a&&freight_kind(t.kind))t.target=sim.job_train==sim.driver?sim.job_dest:(spawn_station[sim.driver]+std::max(1,active_stops/2))%active_stops;
 if(!a)t.dwell=0;return 1;}
 case 20:return sim.tick; case 21:return sim.driver;case 22:return sim.weather;case 23:return sim.route;case 24:return sim.conflicts;case 25:return sim.emergency;case 26:return sim.refused;
 case 37:return sim.collisions;
 case 27:return switch_available();case 28:return a>=0&&a<2*NB?sim.owner[a]:-2;
 case 29:return a>=0&&a<N?aspect(int(a),1):-1;
 }
 if(op>=130&&op<154&&a>=0&&a<N){auto&t=sim.tr[a];return std::llround((op<142?t.tilt[op-130]:t.prev_tilt[op-142])*1e6);}
 if(op>=100&&op<200&&a>=0&&a<N){auto&t=sim.tr[a];switch(op){
 case 100:return std::llround(t.s*1000);case 101:return std::llround(t.prev*1000);
 case 102:return std::llround(t.v*1000);case 103:return t.traction;case 104:return t.brake;case 105:return t.doors;case 106:return t.ai;case 107:return t.kind;case 108:return t.target;
 case 109:return t.served;case 110:return t.side;case 111:return t.atstop;case 112:return t.dwell;case 113:return st_here(t);case 114:return std::llround(t.odo*1000);
 case 115:return std::llround(red_distance(int(a))*1000);case 116:return t.missed;case 117:return t.lap;case 118:return std::llround(limit(t)*1000);case 119:return std::llround(t.pressure*1000);case 120:return t.scheduled;case 121:return blk(t.s);case 122:return std::llround(t.len*1000);case 123:return t.due;case 124:return t.depart;case 125:return t.late_ticks;case 126:return t.safety;case 127:return std::llround(t.trip_stop_distance*1000);case 128:return std::llround(t.trip_speed*1000);case 129:return std::llround(t.acc*1000000);case 154:return std::llround(t.mass);case 155:return platform_for(t);case 156:return t.door_mask;case 157:return t.manual_emergency;case 158:return platform_mask(t);case 159:return t.door_motion;case 160:return t.door_position;}}
 return -1;
}
}
extern "C" __attribute__((visibility("default"))) int64_t cage_evaluate(int64_t op,int64_t arg){return ml::q(op,arg);}
