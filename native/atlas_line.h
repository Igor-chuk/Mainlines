#include "atlas_catalog.h"
constexpr int CORRIDORS=sizeof(network)/sizeof(Corridor);

#include "atlas_workshop.h"
int active_stops=3,station_nodes[24]{},spawn_station[3]={0,1,2};
int atlas_region=3,atlas_power=1,atlas_gauge=1520,station_side=1;
bool adaptation=false,legacy_service=false;
int freight_selection=1;
int passenger_selection=4;
constexpr bool highspeed_kind(int k){return k==4||k==5;}
constexpr bool freight_kind(int k){return k==1||k==3;}
constexpr bool regional_kind(int k){return k>=6&&k<=8;}
struct AtlasRoute{
 std::vector<MVec> shape;std::vector<double> sd;std::vector<double> skm;std::vector<int> townids;
 std::vector<double> outward,backtrack;std::vector<MVec> sample;double length=0,grid=1,far_marker=0;int id=0;
 void add(MVec p){if(!shape.empty()){double ds=norm(p-shape.back());if(ds<1e-6)return;length+=ds;}shape.push_back(p);sd.push_back(length);}
 void apron_turn(MVec p,MVec t,MVec n){
  // Fictional continuous balloon beyond the terminal. The running lines are 22 m apart.
  constexpr double sep=22.,rad=145.,reach=630.;
  for(int j=1;j<=140;j++)add(p+t*(j*reach/140.));
  MVec e=p+t*reach;for(int j=1;j<=320;j++){double a=pi*j/320.;add(e+t*(rad*std::sin(a))+n*(rad*(1-std::cos(a))));}
  for(int j=1;j<=160;j++){double u=j/160.,h=u*u*(3-2*u);add(e-t*(u*reach)+n*(2*rad+(sep-2*rad)*h));}
 }
 void build(int k){
  *this=AtlasRoute{};id=k;auto& route=spec(k);
  std::vector<MVec> anchors;std::vector<int> nodes;
  MVec cur{0,0};anchors.push_back(cur);nodes.push_back(route.nodes[0]);
  for(int i=1;i<route.n;i++){auto a=towns[route.nodes[i-1]],b=towns[route.nodes[i]];
   MVec d=normalized({(b.lon-a.lon)*std::cos((a.lat+b.lat)*.5*pi/180.),-(b.lat-a.lat)}),n{-d.z,d.x};
   double span=route.legs[i-1];anchors.push_back(cur+d*(span*.47)+n*(is_custom(k+2)?double(design_bend(k,i-1)):((i%2?1:-1)*std::min(is_highspeed(k+2)?95.:205.,span*.095))));nodes.push_back(-1);
   cur=cur+d*span;anchors.push_back(cur);nodes.push_back(route.nodes[i]);}
  const int m=anchors.size();std::vector<MVec> tang(m);
  for(int i=0;i<m;i++)tang[i]=i==0?normalized(anchors[1]-anchors[0]):i==m-1?normalized(anchors[i]-anchors[i-1]):normalized(normalized(anchors[i]-anchors[i-1])+normalized(anchors[i+1]-anchors[i]));
  std::vector<MVec> spine;std::vector<int> marks;std::vector<int> markids;
  auto seg=[&](MVec a,MVec b){int count=std::max(1,int(std::ceil(norm(b-a)/3.)));for(int j=0;j<count;j++)spine.push_back(a+(b-a)*(double(j)/count));};
  seg(anchors[0]-tang[0]*220.,anchors[0]-tang[0]*(is_highspeed(k+2)?219.:108.));
  for(int i=0;i<m;i++){MVec a=anchors[i],t=tang[i];double wi=nodes[i]<0?7.:(is_highspeed(k+2)?219.:108.);
   seg(a-t*wi,a);if(nodes[i]>=0){marks.push_back(int(spine.size()));markids.push_back(nodes[i]);}seg(a,a+t*wi);
   if(i+1<m){double wj=nodes[i+1]<0?7.:(is_highspeed(k+2)?219.:108.);MVec start=a+t*wi,end=anchors[i+1]-tang[i+1]*wj;double chord=norm(end-start);int count=int(std::ceil(chord/3.));
    for(int j=0;j<count;j++){double u=double(j)/count,v=u*u,v3=u*v;spine.push_back(start*(2*v3-3*v+1)+t*(chord*(v3-2*v+u))+end*(-2*v3+3*v)+tang[i+1]*(chord*(v3-v)));}}}
  seg(anchors.back()+tang.back()*(is_highspeed(k+2)?219.:108.),anchors.back()+tang.back()*220.);spine.push_back(anchors.back()+tang.back()*220.);
  for(int i=0;i<int(spine.size());i++){add(spine[i]);outward.push_back(length);auto it=std::find(marks.begin(),marks.end(),i);if(it!=marks.end()){skm.push_back(length+72.);townids.push_back(markids[it-marks.begin()]);}}
  far_marker=skm.back();
  auto last=tang.back(),first=tang.front();apron_turn(spine.back(),last,{-last.z,last.x});
  backtrack.resize(spine.size());for(int i=int(spine.size())-1;i>=0;i--){MVec d=normalized(spine[std::min(i+1,int(spine.size())-1)]-spine[std::max(i-1,0)]);add(spine[i]+MVec{-d.z,d.x}*22.);backtrack[i]=length;auto it=std::find(marks.begin(),marks.end(),i);
   if(it!=marks.end()){skm.push_back(length+72.);townids.push_back(markids[it-marks.begin()]);}}
  apron_turn(shape.back(),first*(-1.),{first.z,-first.x});add(shape.front());
  // O(1) metre lookup for render workers and fixed step physics.
  int samples=int(std::ceil(length/2.5));grid=length/samples;sample.resize(samples+1);size_t hi=1;
  for(int j=0;j<samples;j++){double x=j*grid;while(hi+1<sd.size()&&sd[hi]<x)hi++;double w=(x-sd[hi-1])/(sd[hi]-sd[hi-1]);sample[j]=shape[hi-1]+(shape[hi]-shape[hi-1])*w;}sample[samples]=sample.front();
 }
 // Continuous correspondence between the two track frames. Section IDs alone
 // lose up to ~190 m and are not usable for pedestrian/door coordinates.
 double opposite(double s)const{
  bool f=s>=outward.front()&&s<=outward.back(),r=s>=backtrack.back()&&s<=backtrack.front();if(!f&&!r)return -1;
  const auto &a=f?outward:backtrack,&b=f?backtrack:outward;
  size_t hi=f?std::lower_bound(a.begin(),a.end(),s)-a.begin():std::lower_bound(a.begin(),a.end(),s,std::greater<double>())-a.begin();
  hi=std::max(size_t(1),std::min(a.size()-1,hi));auto lo=hi-1;
  return b[lo]+(b[hi]-b[lo])*((s-a[lo])/(a[hi]-a[lo]));
 }
 MVec at(double s)const{s=std::fmod(s,length);if(s<0)s+=length;double x=s/grid;size_t i=std::min(sample.size()-2,size_t(x));return sample[i]+(sample[i+1]-sample[i])*(x-i);}
}atlas;
// Default national passenger fleet for the authored fictional corridors.
int regional_default(){if(adaptation||is_mcd(layout)||is_highspeed(layout))return 0;
 if(atlas_gauge==1435&&atlas_power==1)return 6;
 if((atlas_region==1||layout==8)&&atlas_gauge==1520&&atlas_power==2)return 7;
 if(layout==4&&atlas_gauge==1520&&(atlas_power==1||atlas_power==2||atlas_power==3))return 8;return 0;}
void configure_world(int id,bool adapt=false){
 adaptation=adapt&&id>=2;layout=id;freight_selection=1;passenger_selection=id==22?5:id==21?4:0;
 if(id<2){NB=32;active_stops=3;station_side=1;atlas_region=3;atlas_power=1;atlas_gauge=1520;for(int i=0;i<3;i++){spawn_station[i]=i;station_nodes[i]=id==1?(i==0?27:i==1?48:49):-1;}choose_layout(id);return;}
 const auto&r=spec(id-2);atlas.build(id-2);L=atlas.length;active_stops=atlas.skm.size();atlas_region=r.region;atlas_power=r.power;atlas_gauge=r.gauge;if(!is_highspeed(layout))passenger_selection=regional_default();
 NB=std::min(MAX_BLOCKS,int(std::ceil(L/190.)));BL=L/NB;
 for(int i=0;i<active_stops;i++){stations[i]=atlas.skm[i];station_nodes[i]=atlas.townids[i];}
 spawn_station[0]=0;spawn_station[1]=std::max(1,r.n/2);spawn_station[2]=std::min(active_stops-1,r.n+1);station_side=spawn_station[1];
 side_b=std::max(0,int(stations[station_side]/BL)-2);side_e=std::min(NB,side_b+5);SPLIT=side_b*BL;MERGE=side_e*BL;
}
int compatibility(int kind){
 if(kind<0||kind>8)return 7;
 int mismatch=atlas_gauge!=(kind==6?1435:1520)?1:0;
 if(kind==6)return mismatch|(atlas_power!=1?2:0);
 if(kind==7)return mismatch|(atlas_power!=2?2:0);
 if(kind==8)return mismatch|(atlas_power==0?2:0)|(layout!=4?4:0);
 return mismatch|(highspeed_kind(kind)?(atlas_power==0?2:0):(!freight_kind(kind)&&atlas_power!=1?2:0))|(highspeed_kind(kind)&&!is_highspeed(layout)?4:0);
}
int roster_for(int i,int freight,int pax){if(is_mcd(layout))return 2;if(is_highspeed(layout))return pax;
 // Conventional passenger/freight coexistence except standard gauge: no
 // fictional 1520 mm freight adaptation is silently applied in strict Poland.
 if(regional_kind(pax))return pax;
 // Preserve explicit, physically compatible alternate electric selection on
 // a regional route without also importing a generic Russian freight AI.
 if(!adaptation&&regional_default())return pax;
 return i==1||(!adaptation&&compatibility(0)!=0)?freight:0;}
bool regional_selectable(int k){return regional_default()!=0&&((k==regional_default()&&compatibility(k)==0)||(k==0&&compatibility(0)==0));}
int roster(int i){return roster_for(i,freight_selection,passenger_selection);}
bool enabled_train(int i){
 if(adaptation)return true;
 // The mixed DC connector has no matching national passenger asset yet.
 // Strict mode must not invent a Russian substitute just because its wheels fit.
 if(!legacy_service&&layout>=2&&atlas_region<3&&!regional_default()&&!is_highspeed(layout))return false;
 return compatibility(roster(i))==0;
}

// The wire v1 payload includes the actual three consist kinds. Admit only
// the precise roster an earlier version could create, never arbitrary IDs.
int roster013(int i,int freight,int pax){
 if(is_mcd(layout))return 2;if(is_highspeed(layout))return pax;
 if(regional_kind(pax))return pax==6||i!=1?pax:freight;
 return i==1||(!adaptation&&compatibility(0)!=0)?freight:0;
}
