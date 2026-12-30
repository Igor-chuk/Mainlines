// Mainlines blocking rail authority – standard C++17, no engine dependencies.
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <limits>
namespace ml {
constexpr double pi=3.141592653589793, A=1400.,R=260.,L=2*A+2*pi*R,H=1./60., INF=1e12;
constexpr int N=3, NB=32;
constexpr double BL=L/NB, SPLIT=4*BL, MERGE=9*BL;
constexpr double stations[]={166.,7*BL+40.,A+pi*R+675.};
double wrap(double a){a=std::fmod(a,L); return a<0?a+L:a;}
double gap(double a,double b){return wrap(b-a);}
double clamp(double x,double lo,double hi){return std::max(lo,std::min(hi,x));}
int blk(double s){return std::min(NB-1,int(wrap(s)/BL));}
int key(double s,bool siding){int b=blk(s);return (siding&&b>=4&&b<9)?NB+b:b;}
struct Pt{double x,y,z,yaw;};
double height(double s){return 1.7*std::sin(2*pi*s/L)+.55*std::sin(6*pi*s/L);}
double grade(double s){return 1.7*(2*pi/L)*std::cos(2*pi*s/L)+.55*(6*pi/L)*std::cos(6*pi*s/L);}
double offset(double s){if(s<=SPLIT||s>=MERGE)return 0;auto m=clamp(std::min(s-SPLIT,MERGE-s)/96.,0,1);return 8*m*m*(3-2*m);}
Pt pose(double s,bool side){s=wrap(s);double x,z,t;
 if(s<A){x=0;z=-s;t=0;}else if(s<A+pi*R){t=(s-A)/R;x=R*(1-std::cos(t));z=-A-R*std::sin(t);}
 else if(s<2*A+pi*R){t=pi;x=2*R;z=-A+s-A-pi*R;}
 else{double f=(s-2*A-pi*R)/R;t=pi+f;x=R*(1+std::cos(f));z=R*std::sin(f);}
 if(side){x+=std::cos(t)*offset(s);z+=std::sin(t)*offset(s);const double d=(offset(s+.02)-offset(s-.02))/.04;t+=std::atan(d);}
 return{x,height(s),z,t}; // forward (sin(yaw),0,-cos(yaw)); visual rotation -yaw
}
// Smooth the bank at tangent entrances and through the eased turnout. Positive is right hand.
double curvature(double s,bool side){double d=pose(s+14,side).yaw-pose(s-14,side).yaw;return std::atan2(std::sin(d),std::cos(d))/28.;}
double bank(double s,bool side){return clamp(std::atan(15.*15.*curvature(s,side)/9.81),-.09,.09);}
constexpr int NC=12;
constexpr double ES_CARS[]={26.031,24.8,24.8,24.8,26.031};
constexpr double FR_CARS[]={20.,20.,14.6,14.6,14.6,14.6,14.6};
int car_count(int kind){return kind?7:5;}
double unit_length(int kind,int j){return kind?FR_CARS[j]:ES_CARS[j];}
double unit_back(int kind,int j){double s=unit_length(kind,j)*.5;for(int k=0;k<j;k++)s+=unit_length(kind,k);return s;}

constexpr double NTL[9]={0,.025,.07,.14,.24,.39,.57,.78,1.};
double curve_acc(double k){return 9.81*.90*std::abs(k);}
double davis_acc(int kind,double v){
 // Authored test consists in SI, A + B*v + C*v^2 / mass.
 return kind?(.0145+.0009*v+.000065*v*v):(.0165+.00118*v+.00015*v*v);
}
double rated_force(int kind,int notch,double v){
 // Retain the verified generic force-to-mass model as geometry/formation changes.
 double scale=kind?(613000./386000.):(260200./128000.);
 double power=(kind?1.85e6:1.55e6)*scale,force=(kind?208000.:148000.)*scale;
 const double fade=clamp(((kind?30.:44.)-v)/(kind?4.:6.),0.,1.);
 return NTL[notch]*std::min(force,power/std::max(1.,v))*fade;
}
enum Safety:int {NORMAL=0,TRIPPED=1,AWAIT_ACK=2,AWAIT_SET=3,AWAIT_RELEASE=4,WAIT_CLEAR=5,COLLISION=6};
struct Train{double s=0,prev=0,v=0,prev_v=0,mass=0,len=0,acc=0,pressure=0,odo=0;
 int kind=0,traction=0,brake=0,target=0,served=0,missed=0,last_grade=0,lap=0,safety=NORMAL;
 double motor=0,trip_odo=0,trip_speed=0,trip_stop_distance=0;
 std::array<double,NC> tilt{},prev_tilt{},tilt_rate{};
 bool ai=true,doors=false,side=false,scheduled=true,atstop=false;int dwell=0;int64_t due=0,depart=0,late_ticks=0;};
struct Sim{std::array<Train,N> tr{};int64_t tick=0;int driver=-1,weather=0,route=0,refused=0,emergency=0,conflicts=0;int owner[2*NB]{};};
Sim sim;
constexpr int D=300;
int st_here(const Train&t){for(int j=0;j<3;j++){double e=std::fabs(wrap(t.s-stations[j]+.5*L)-.5*L);if(e<=7.)return j;}return -1;}
void occupy(){
 std::fill(std::begin(sim.owner),std::end(sim.owner),-1);
 for(int i=0;i<N;i++){const auto&t=sim.tr[i];for(double d=0;d<t.len+4;d+=3){int k=key(t.s-std::min(d,t.len),t.side);if(sim.owner[k]!=-1&&sim.owner[k]!=i)sim.conflicts++;sim.owner[k]=i;}}
}
bool effective_side(int id,double x){auto&t=sim.tr[id];if(blk(t.s)>=4&&blk(t.s)<=9)return t.side;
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
 for(int j=0;j<N;j++)if(j!=id) {
   const auto&u=sim.tr[j];double ahead=gap(t.s,u.s-u.len);
   if(ahead>150.)continue;
   const auto p=pose(t.s+ahead,t.side),r=pose(u.s-u.len,u.side);
   if(std::hypot(p.x-r.x,p.z-r.z)<2.9) best=std::min(best,ahead-.18);
 }
 return std::max(0.,best);
}
bool current_has_other(int id) {
 const auto&t=sim.tr[id];int section=key(t.s,t.side);
 for(int j=0;j<N;j++)if(j!=id){const auto&u=sim.tr[j];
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
   double wanted=clamp(-a*(t.kind?.013:.024),-.055,.055);
   t.prev_tilt[j]=t.tilt[j];
   // Damped torsional suspension, no discontinuity at turnout/curve entry.
   double acc=10.*(wanted-t.tilt[j])-5.4*t.tilt_rate[j];
   t.tilt_rate[j]+=acc*H;t.tilt[j]+=t.tilt_rate[j]*H;
 }
}
int nearest_next(double s){int j=0;for(int k=1;k<3;k++)if(gap(s,stations[k])<gap(s,stations[j]))j=k;return j;}
double limit(const Train&t){int b=blk(t.s);if(b>=4&&b<9&&t.side)return t.kind?12.:13.;if((b>=10&&b<=15)||(b>=26))return t.kind?15.:20.;return t.kind?17.:25.;}
int64_t leg_ticks(const Train&t,int from,int to){return std::llround((gap(stations[from],stations[to])/(t.kind?10.7:14.5)+(t.kind?22.:18.))*60.);}
void reset(){sim=Sim{};for(int i=0;i<N;i++){auto&t=sim.tr[i];t.kind=i==1;t.mass=t.kind?613000.:260200.;t.len=t.kind?113.:126.462;t.s=i==0?stations[0]:i==1?stations[1]:stations[2];t.prev=t.s;t.side=i==1;t.brake=5;t.pressure=1;t.atstop=true;t.dwell=960+i*120;t.depart=t.dwell;t.doors=!t.kind;t.target=(i+1)%3;t.last_grade=i;t.due=t.depart+leg_ticks(t,i,t.target);}occupy();}
bool stopped(const Train&t){return t.v<.08;}
bool switch_available(){for(auto&t:sim.tr){double d=gap(t.s,SPLIT);if(d<90)return false;double aft=gap(SPLIT,t.s);if(aft<t.len+6)return false;}return true;}
double adhesive(){return sim.weather==2?.59:sim.weather==1?.76:1.;}
void step(){
 sim.tick++;occupy();
 for(int i=0;i<N;i++){
 auto&t=sim.tr[i];t.prev=t.s;t.prev_v=t.v;double old=t.s, dst=gap(t.s,stations[t.target]);double red=red_distance(i);
 if(t.atstop){if(t.dwell>0)t.dwell--;if(t.ai&&t.dwell==0){t.doors=false;t.atstop=false;}else if(t.dwell==0&&!t.doors&&t.traction>0){t.atstop=false;}}
 if(t.safety!=NORMAL)t.traction=0;
 if(t.ai&&t.safety==NORMAL){
 double stop=std::min(t.scheduled?dst:INF,red-2.);
 double bnom=(t.kind?.24:.42)*adhesive();
 // Feedforward braking plus bounded velocity error; asymptotic low-speed approach.
 double desired=std::min(limit(t)*.87,std::min(std::sqrt(std::max(0.,2*bnom*(stop-.42))),std::max(0.,(stop-.4)*.52)));
 if(t.atstop||t.doors)desired=0.;
 if(desired<.16){t.brake=6;t.traction=0;}
 else if(t.v>desired-.05){t.traction=0;
 double feed=(desired<limit(t)*.87-.05)?bnom:0;
 t.brake=int(clamp(std::round(7.*(feed+.85*(t.v-desired))/((t.kind?.76:1.08)*adhesive())),0,7));}
 else{t.brake=0;double resistance=davis_acc(t.kind,t.v)+curve_acc(train_curvature(t))+9.81*train_grade(t);
 double requested=t.mass*std::max(0.,resistance+(desired-t.v)*.62);
 int notch=1;while(notch<8 && rated_force(t.kind,notch,t.v)<requested)++notch;
 t.traction=notch;}
 }
 bool permitted=t.safety==WAIT_CLEAR&&!current_has_other(i)&&red_distance(i)>4.&&clearance(i)>40.;
 double p=t.safety!=NORMAL?(permitted?0.:1.):t.brake/7.;t.pressure+=(p-t.pressure)*(1-std::exp(-H/(t.kind?(p>t.pressure?1.9:2.4):(p>t.pressure?.48:.73))));
 const double requested=(t.doors||t.atstop||t.brake>0||t.safety!=NORMAL)?0.:rated_force(t.kind,t.traction,t.v);
 t.motor+=(requested-t.motor)*(1-std::exp(-H/(requested<t.motor?.25:(t.kind?1.25:.43))));
 if(t.doors||t.safety!=NORMAL)t.motor=0.;
 double brk=t.mass*(t.kind?.76:1.08)*adhesive()*t.pressure;
 double drag=t.mass*(davis_acc(t.kind,t.v)+curve_acc(train_curvature(t))+9.81*train_grade(t));
 t.acc=(t.motor-brk-drag)/t.mass;
 if(t.v<.01&&t.motor<100&&t.brake>0)t.acc=std::min(0.,t.acc);
 double v=std::max(0.,t.v+t.acc*H);
 if((t.doors||t.atstop)&&stopped(t))v=0;double ds=(v+t.v)*.5*H;
 // A missed red is a game event, then brakes build normally. No velocity/position snap.
 if(t.safety==NORMAL&&red<INF&&ds>red&&t.v>.08){
   t.safety=TRIPPED;t.trip_odo=t.odo+red;t.trip_speed=t.v;t.traction=0;t.brake=0;t.motor=0;sim.emergency++;
 }
 // Blocking game detects actual buffer/contact separately from restrictive signalling.
 const double separation=clearance(i);
 if(ds>separation&&separation<INF){ds=separation;v=0.;t.safety=COLLISION;t.motor=0;}
 if(t.safety==COLLISION){ds=0.;v=0.;if(separation<INF&&t.v>0.)ds=separation;}
 if(t.ai&&t.scheduled&&!t.atstop&&dst<=ds&&v<.05){ds=dst;v=0;}
 t.v=v;t.s=wrap(old+ds);t.odo+=ds;t.lap+=t.s+.001<old;
 body_suspension(t);
 if(t.safety==TRIPPED&&v==0.){t.trip_stop_distance=t.odo-t.trip_odo;t.safety=AWAIT_ACK;}
 if(t.safety==WAIT_CLEAR){
   
   if(permitted&&t.pressure<.09)t.safety=NORMAL;
 }
 if(blk(old)<4&&blk(t.s)==4)t.side=t.ai?(i==1):sim.route!=0;
 if(t.safety==NORMAL&&t.scheduled&&!t.atstop&&t.v<.16&&st_here(t)==t.target){
 int arrived=t.target;t.served++;t.last_grade=arrived;t.target=(arrived+1)%3;t.atstop=true;t.late_ticks=sim.tick-t.due;t.depart=std::max(sim.tick+D,t.due+D);t.dwell=int(t.depart-sim.tick);t.due=t.depart+leg_ticks(t,arrived,t.target);t.doors=!t.kind&&t.ai;t.traction=0;t.brake=5;t.v=0;
 }else if(t.scheduled&&!t.atstop&&dst<=ds&&st_here(t)!=-1&&v>=.16){
 // Let a human stop up to 7 m beyond the marker. Mark a missed stop only after leaving its tolerance.
 }
 if(t.scheduled&&!t.atstop&&t.v>.1){double after=gap(stations[t.target],t.s);if(after>7&&after<=7+ds+.0001){t.missed++;int missed=t.target;t.target=(t.target+1)%3;t.due=std::max(sim.tick,t.due)+leg_ticks(t,missed,t.target);}}
 // Update occupancy after this train's move to serialize competing reservations at a junction.
 occupy();
 }
}
int64_t q(int64_t op,int64_t a){
 if(op>=10&&op<=13){int side=int(a&1);double s=(a>>1)*.001;auto p=pose(s,side);double val=op==10?p.x:op==11?p.y:op==12?p.z:p.yaw;return std::llround(val*(op==13?1e6:1000));}
 #ifdef MAINLINES_TESTS
 // Only a separately compiled test fixture reads these scenario commands; the shipped library has no injector.
 if(op==900){reset();auto&t=sim.tr[0];sim.driver=0;t.ai=false;t.scheduled=false;t.side=false;t.s=a>=0?a:0;t.prev=t.s;t.v=t.prev_v=0;t.atstop=t.doors=false;t.dwell=0;t.brake=0;t.pressure=0;
 for(int j=1;j<N;j++){auto&u=sim.tr[j];u.s=wrap(t.s+L*(.33*j));u.prev=u.s;u.atstop=true;u.ai=false;u.scheduled=false;u.doors=false;u.brake=7;u.pressure=1;u.dwell=999999;}
 occupy();return 1;}
 if(op==901){sim.tr[0].v=sim.tr[0].prev_v=a*.001;return 1;}
 if(op==902){auto&u=sim.tr[1];u.s=wrap(a);u.prev=u.s;u.side=false;occupy();return 1;}
 if(op==903){auto&t=sim.tr[0];return std::llround((davis_acc(t.kind,t.v)+curve_acc(train_curvature(t)))*1e6);}
 #endif
 if(op==14)return std::llround(L*1000);if(op==15)return (a>=0&&a<3)?std::llround(stations[a]*1000):-1;
 if(op==16)return std::llround(BL*1000);if(op==17)return NB;
 if(op==30)return car_count(int(a!=0));
 if(op==31||op==32){int kind=(a>>4)&1,j=a&15;if(j>=car_count(kind))return -1;return std::llround((op==31?unit_length(kind,j):unit_back(kind,j))*1000);}
 if(op==18)return std::llround(bank((a>>1)*.001,bool(a&1))*1e6);
 switch(op){
 case 0:reset();return 1;
 case 1:for(int j=0;j<clamp(a,0,6000);j++)step();return sim.tick;
 case 2:{if(a < -1 || a>=N)return 0;if(a==sim.driver)return 1;if(sim.driver>=0&&(!stopped(sim.tr[sim.driver])||sim.tr[sim.driver].safety!=NORMAL))return 0;if(a>=0&&(!stopped(sim.tr[a])||sim.tr[a].safety!=NORMAL))return 0;
 if(sim.driver>=0){auto&old=sim.tr[sim.driver];old.ai=true;old.scheduled=true;old.target=old.atstop?(old.last_grade+1)%3:nearest_next(old.s);}
 sim.driver=int(a);if(a>=0){auto&t=sim.tr[a];t.ai=false;t.traction=0;t.brake=5;}return 1;}
 case 3:if(sim.driver<0||sim.tr[sim.driver].safety!=NORMAL)return 0;sim.tr[sim.driver].traction=int(clamp(a,0,8));return 1;
 case 4:{
 if(sim.driver<0)return 0;auto&t=sim.tr[sim.driver];
 if(t.safety==AWAIT_SET){if(a>=5)t.safety=AWAIT_RELEASE;}
 else if(t.safety==AWAIT_RELEASE){if(a==0)t.safety=WAIT_CLEAR;}
 else if(t.safety!=NORMAL)return 0;
 t.brake=int(clamp(a,0,7));return 1;}
 case 9:{if(sim.driver<0)return 0;auto&t=sim.tr[sim.driver];if(t.safety!=AWAIT_ACK||!stopped(t))return 0;
 t.safety=AWAIT_SET;return 1;}

 case 5:{if(sim.driver<0)return 0;auto&t=sim.tr[sim.driver];if(t.kind||!stopped(t)||st_here(t)<0)return 0;t.doors=!t.doors;if(!t.doors)t.dwell=0;return 1;}
 case 6:sim.weather=int(clamp(a,0,2));return 1;
 case 7:if(!switch_available()){sim.refused++;return 0;}sim.route=int(a!=0);return 1;
 case 8:if(sim.driver<0)return 0;sim.tr[sim.driver].scheduled=(a!=0);if(!a)sim.tr[sim.driver].dwell=0;return 1;
 case 20:return sim.tick; case 21:return sim.driver;case 22:return sim.weather;case 23:return sim.route;case 24:return sim.conflicts;case 25:return sim.emergency;case 26:return sim.refused;
 case 27:return switch_available();case 28:return a>=0&&a<2*NB?sim.owner[a]:-2;
 case 29:return a>=0&&a<N?aspect(int(a),1):-1;
 }
 if(op>=130&&op<154&&a>=0&&a<N){auto&t=sim.tr[a];return std::llround((op<142?t.tilt[op-130]:t.prev_tilt[op-142])*1e6);}
 if(op>=100&&op<200&&a>=0&&a<N){auto&t=sim.tr[a];switch(op){
 case 100:return std::llround(t.s*1000);case 101:return std::llround(t.prev*1000);
 case 102:return std::llround(t.v*1000);case 103:return t.traction;case 104:return t.brake;case 105:return t.doors;case 106:return t.ai;case 107:return t.kind;case 108:return t.target;
 case 109:return t.served;case 110:return t.side;case 111:return t.atstop;case 112:return t.dwell;case 113:return st_here(t);case 114:return std::llround(t.odo*1000);
 case 115:return std::llround(red_distance(int(a))*1000);case 116:return t.missed;case 117:return t.lap;case 118:return std::llround(limit(t)*1000);case 119:return std::llround(t.pressure*1000);case 120:return t.scheduled;case 121:return blk(t.s);case 122:return std::llround(t.len*1000);case 123:return t.due;case 124:return t.depart;case 125:return t.late_ticks;case 126:return t.safety;case 127:return std::llround(t.trip_stop_distance*1000);case 128:return std::llround(t.trip_speed*1000);case 129:return std::llround(t.acc*1000000);case 154:return std::llround(t.mass);}}
 return -1;
}
}
extern "C" __attribute__((visibility("default"))) int64_t cage_evaluate(int64_t op,int64_t arg){return ml::q(op,arg);}
