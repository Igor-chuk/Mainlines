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
constexpr double stations[]={120.,7*BL+40.,A+pi*R+675.};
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
struct Train{double s=0,prev=0,v=0,prev_v=0,mass=0,len=0,acc=0,pressure=0,odo=0;
 int kind=0,traction=0,brake=0,target=0,served=0,missed=0,last_grade=0,lap=0;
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
 for(int d=1;d<=NB;d++){double center=wrap((b+d+.5)*BL);int o=sim.owner[key(center,effective_side(id,center))];if(o>=0&&o!=id)return std::max(0.,gap(t.s,(b+d)*BL)-3.);}
 return INF;}
int nearest_next(double s){int j=0;for(int k=1;k<3;k++)if(gap(s,stations[k])<gap(s,stations[j]))j=k;return j;}
double limit(const Train&t){int b=blk(t.s);if(b>=4&&b<9&&t.side)return t.kind?12.:13.;if((b>=10&&b<=15)||(b>=26))return t.kind?15.:20.;return t.kind?17.:25.;}
int64_t leg_ticks(const Train&t,int from,int to){return std::llround((gap(stations[from],stations[to])/(t.kind?10.7:14.5)+(t.kind?22.:18.))*60.);}
void reset(){sim=Sim{};for(int i=0;i<N;i++){auto&t=sim.tr[i];t.kind=i==1;t.mass=t.kind?386000.:128000.;t.len=t.kind?91.:68.;t.s=i==0?stations[0]:i==1?stations[1]:stations[2];t.prev=t.s;t.side=i==1;t.brake=5;t.pressure=1;t.atstop=true;t.dwell=960+i*120;t.depart=t.dwell;t.doors=!t.kind;t.target=(i+1)%3;t.last_grade=i;t.due=t.depart+leg_ticks(t,i,t.target);}occupy();}
bool stopped(const Train&t){return t.v<.08;}
bool switch_available(){for(auto&t:sim.tr){double d=gap(t.s,SPLIT);if(d<90)return false;double aft=gap(SPLIT,t.s);if(aft<t.len+6)return false;}return true;}
double adhesive(){return sim.weather==2?.59:sim.weather==1?.76:1.;}
void step(){
 sim.tick++;occupy();
 for(int i=0;i<N;i++){
 auto&t=sim.tr[i];t.prev=t.s;t.prev_v=t.v;double old=t.s, dst=gap(t.s,stations[t.target]);double red=red_distance(i);
 if(t.atstop){if(t.dwell>0)t.dwell--;if(t.ai&&t.dwell==0){t.doors=false;t.atstop=false;}else if(t.dwell==0&&!t.doors&&t.traction>0){t.atstop=false;}}
 if(t.ai){
 double stop=std::min(t.scheduled?dst:INF,red-2.);
 double bnom=(t.kind?.24:.42)*adhesive();
 // Feedforward braking plus bounded velocity error; asymptotic low-speed approach.
 double desired=std::min(limit(t)*.87,std::min(std::sqrt(std::max(0.,2*bnom*(stop-.42))),std::max(0.,(stop-.4)*.52)));
 if(t.atstop||t.doors)desired=0.;
 if(desired<.16){t.brake=6;t.traction=0;}
 else if(t.v>desired-.05){t.traction=0;
 double feed=(desired<limit(t)*.87-.05)?bnom:0;
 t.brake=int(clamp(std::round(7.*(feed+.85*(t.v-desired))/((t.kind?.76:1.08)*adhesive())),0,7));}
 else{t.brake=0;t.traction=int(clamp(std::ceil((desired-t.v)*1.05),0,8));}
 }
 double p=t.brake/7.;t.pressure+=(p-t.pressure)*(1-std::exp(-H/(t.kind?(p>t.pressure?1.9:2.4):(p>t.pressure?.48:.73))));
 double te=t.kind?208000.:148000.,pw=t.kind?1.85e6:1.55e6;
 double pull=(t.doors||t.atstop)?0.:std::min(te,pw/std::max(1.,t.v))*t.traction/8.;
 double brk=t.mass*(t.kind?.76:1.08)*adhesive()*t.pressure;
 double drag=t.mass*(.014+.00063*t.v)+3.6*t.v*t.v+t.mass*9.81*grade(t.s);
 t.acc=(pull-brk-drag)/t.mass;
 if(t.v<.01&&pull<100&&t.brake>0)t.acc=std::min(0.,t.acc);
 double v=clamp(t.v+t.acc*H,0,45);if((t.doors||t.atstop)&&stopped(t))v=0;double ds=(v+t.v)*.5*H;
 // Dispatcher is authoritative: a red block cannot be entered. Service braking is anticipatory;
 // the hard guard is a game safety fallback for a human running the signal.
 if(ds>red && red<INF){ds=red;v=0.;t.brake=7;t.traction=0;if(t.v>.5)sim.emergency++;}
 if(t.ai&&t.scheduled&&!t.atstop&&dst<=ds&&v<.55){ds=dst;v=0;}
 t.v=v;t.s=wrap(old+ds);t.odo+=ds;t.lap+=t.s+.001<old;
 if(blk(old)<4&&blk(t.s)==4)t.side=t.ai?(i==1):sim.route!=0;
 if(t.scheduled&&!t.atstop&&t.v<.16&&st_here(t)==t.target){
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
 if(op==14)return std::llround(L*1000);if(op==15)return (a>=0&&a<3)?std::llround(stations[a]*1000):-1;
 if(op==16)return std::llround(BL*1000);if(op==17)return NB;
 switch(op){
 case 0:reset();return 1;
 case 1:for(int j=0;j<clamp(a,0,6000);j++)step();return sim.tick;
 case 2:{if(a < -1 || a>=N)return 0;if(a==sim.driver)return 1;if(sim.driver>=0&&!stopped(sim.tr[sim.driver]))return 0;if(a>=0&&!stopped(sim.tr[a]))return 0;
 if(sim.driver>=0){auto&old=sim.tr[sim.driver];old.ai=true;old.scheduled=true;old.target=old.atstop?(old.last_grade+1)%3:nearest_next(old.s);}
 sim.driver=int(a);if(a>=0){auto&t=sim.tr[a];t.ai=false;t.traction=0;t.brake=5;}return 1;}
 case 3:if(sim.driver<0)return 0;sim.tr[sim.driver].traction=int(clamp(a,0,8));return 1;
 case 4:if(sim.driver<0)return 0;sim.tr[sim.driver].brake=int(clamp(a,0,7));return 1;
 case 5:{if(sim.driver<0)return 0;auto&t=sim.tr[sim.driver];if(t.kind||!stopped(t)||st_here(t)<0)return 0;t.doors=!t.doors;if(!t.doors)t.dwell=0;return 1;}
 case 6:sim.weather=int(clamp(a,0,2));return 1;
 case 7:if(!switch_available()){sim.refused++;return 0;}sim.route=int(a!=0);return 1;
 case 8:if(sim.driver<0)return 0;sim.tr[sim.driver].scheduled=(a!=0);if(!a)sim.tr[sim.driver].dwell=0;return 1;
 case 20:return sim.tick; case 21:return sim.driver;case 22:return sim.weather;case 23:return sim.route;case 24:return sim.conflicts;case 25:return sim.emergency;case 26:return sim.refused;
 case 27:return switch_available();case 28:return a>=0&&a<2*NB?sim.owner[a]:-2;
 case 29:return a>=0&&a<N?aspect(int(a),1):-1;
 }
 if(op>=100&&op<200&&a>=0&&a<N){auto&t=sim.tr[a];switch(op){
 case 100:return std::llround(t.s*1000);case 101:return std::llround(t.prev*1000);
 case 102:return std::llround(t.v*1000);case 103:return t.traction;case 104:return t.brake;case 105:return t.doors;case 106:return t.ai;case 107:return t.kind;case 108:return t.target;
 case 109:return t.served;case 110:return t.side;case 111:return t.atstop;case 112:return t.dwell;case 113:return st_here(t);case 114:return std::llround(t.odo*1000);
 case 115:return std::llround(red_distance(int(a))*1000);case 116:return t.missed;case 117:return t.lap;case 118:return std::llround(limit(t)*1000);case 119:return std::llround(t.pressure*1000);case 120:return t.scheduled;case 121:return blk(t.s);case 122:return std::llround(t.len*1000);case 123:return t.due;case 124:return t.depart;case 125:return t.late_ticks;}}
 return -1;
}
}
extern "C" __attribute__((visibility("default"))) int64_t cage_evaluate(int64_t op,int64_t arg){return ml::q(op,arg);}
