// Fixed-capacity, transactional route authoring. Only the selected, validated alignment can enter the world.
constexpr int USER_ROUTES=8,BASE_MAP=9,MCD_FIRST=17,MCD_LAST=20,HS_FIRST=21,HS_LAST=21,ORIGINAL_CORRIDORS=7;
struct Design{ Corridor route{}; int bends[9]{}; bool used=false; };
Design customs[USER_ROUTES]{},draft{};int draft_slot=-1,count_added=0;
bool is_custom(int id){return id>=BASE_MAP&&id<MCD_FIRST;}
bool is_mcd(int id){return id>=MCD_FIRST&&id<=MCD_LAST;}
bool is_highspeed(int id){return id>=HS_FIRST&&id<=HS_LAST;}
const Corridor &spec(int index){int id=index+2;return is_custom(id)?customs[id-BASE_MAP].route:is_mcd(id)?network[ORIGINAL_CORRIDORS+id-MCD_FIRST]:is_highspeed(id)?network[11+id-HS_FIRST]:network[index];}
int design_bend(int k,int i){return customs[k+2-BASE_MAP].bends[i];}
double cross2(MVec a,MVec b){return a.x*b.z-a.z*b.x;}
bool proper_cross(MVec a,MVec b,MVec c,MVec d){return cross2(b-a,c-a)*cross2(b-a,d-a)<0&&cross2(d-c,a-c)*cross2(d-c,b-c)<0;}
bool valid_design(const Design&d){const auto&r=d.route;if(r.n<2||r.n>8)return false;std::vector<MVec> pts{{0,0}};uint64_t seen=0;
 for(int i=0;i<r.n;i++){int city=r.nodes[i];if(city<0||city>=int(sizeof(towns)/sizeof(towns[0]))||(seen&(uint64_t(1)<<city)))return false;seen|=uint64_t(1)<<city;
 if(!i)continue;int len=r.legs[i-1],bend=d.bends[i-1];if(len<1100||len>4400||std::abs(bend)>len*.16)return false;
 auto a=towns[r.nodes[i-1]],b=towns[city];MVec dir=normalized({(b.lon-a.lon)*std::cos((a.lat+b.lat)*.5*pi/180.),a.lat-b.lat}),p=pts.back(),n{-dir.z,dir.x};pts.push_back(p+dir*(len*.47)+n*bend);pts.push_back(p+dir*len);}
 for(size_t i=1;i+1<pts.size();i++){auto a=normalized(pts[i]-pts[i-1]),b=normalized(pts[i+1]-pts[i]);if(a.x*b.x+a.z*b.z<-.62)return false;}
 for(size_t i=0;i+1<pts.size();i++)for(size_t j=i+2;j+1<pts.size();j++)if(proper_cross(pts[i],pts[i+1],pts[j],pts[j+1]))return false;
 return true;}
uint32_t design_key(const Design &d){uint32_t v=2166136261U;auto put=[&](int a){v=(v^uint32_t(a))*16777619u;};const auto&r=d.route;put(r.n);put(r.gauge);put(r.power);put(r.region);
 for(int i=0;i<r.n;i++){put(r.nodes[i]);if(i){put(r.legs[i-1]);put(d.bends[i-1]);}}return v;}
int64_t workshop_op(int64_t op,int64_t p){
 if(op==250){draft_slot=-1;count_added=0;draft={};if(p<0||(p>>24))return 0;
 int slot=(p>>16)&255,n=p&15,g=(p>>4)&1,power=(p>>5)&7,region=(p>>8)&255;
 if(slot>=USER_ROUTES||n<2||n>8||power>3||region>3)return 0;draft_slot=slot;draft.route.n=n;draft.route.gauge=g?1520:1435;draft.route.power=power;draft.route.region=region;return 1;}
 if(op==251){if(draft_slot<0||p<0||(p>>40)||count_added>=draft.route.n)return 0;
 int i=count_added,city=p&255,length=(p>>8)&65535,bend=int((p>>24)&65535)-512;
 if(city>=int(sizeof(towns)/sizeof(towns[0]))||(!i&&(length||bend))||(i&&(length<1100||length>4400||std::abs(bend)>int(length*.16)))){draft_slot=-1;return 0;}
 draft.route.nodes[i]=city;if(i){draft.route.legs[i-1]=length;draft.bends[i-1]=bend;}count_added++;return 1;}
 if(op==252){if(draft_slot<0||count_added!=draft.route.n||!valid_design(draft))return 0;int slot=draft_slot;draft_slot=-1;
 if(p==0)return 1;if(p!=1)return 0;if(layout==BASE_MAP+slot&&customs[slot].used&&design_key(customs[slot])!=design_key(draft))return 0;draft.used=true;customs[slot]=draft;return 1;}
 if(op==253)return is_custom(layout)?design_key(customs[layout-BASE_MAP]):0;
 return 0;}
