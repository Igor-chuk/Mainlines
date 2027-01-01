// Developer-only deterministic local ambient visibility bake. No runtime
// or railway solver changes. Source actual importer triangle stream only.
#include <algorithm>
#include <array>
#include <atomic>
#include <cmath>
#include <cstring>
#include <unordered_map>
#include <cstdint>
#include <fstream>
#include <iostream>
#include <limits>
#include <numeric>
#include <stdexcept>
#include <thread>
#include <vector>
struct V{float x,y,z;float operator[](int a)const{return a==0?x:a==1?y:z;}};
V operator+(V a,V b){return {a.x+b.x,a.y+b.y,a.z+b.z};} V operator-(V a,V b){return {a.x-b.x,a.y-b.y,a.z-b.z};} V operator*(V a,float t){return {a.x*t,a.y*t,a.z*t};}
float dot(V a,V b){return a.x*b.x+a.y*b.y+a.z*b.z;} V cross(V a,V b){return {a.y*b.z-a.z*b.y,a.z*b.x-a.x*b.z,a.x*b.y-a.y*b.x};} V norm(V a){return a*(1/std::sqrt(std::max(dot(a,a),1e-20f)));}
V lo(V a,V b){return {std::min(a.x,b.x),std::min(a.y,b.y),std::min(a.z,b.z)};}V hi(V a,V b){return {std::max(a.x,b.x),std::max(a.y,b.y),std::max(a.z,b.z)};}
constexpr float inf=std::numeric_limits<float>::infinity(),radius=2.2f;
struct Box{V mn={inf,inf,inf},mx={-inf,-inf,-inf};void add(V p){mn=lo(mn,p);mx=hi(mx,p);}void add(Box b){add(b.mn);add(b.mx);}};
struct Tri{V p,e1,e2,c;Box b;};
struct Node{Box b;int L=-1,R=-1;unsigned from=0,to=0;};
struct Surf{bool opaque;std::vector<V> p,n;std::vector<uint32_t> ix;std::vector<uint8_t> ao;std::vector<uint32_t> remap;};
bool hitbox(const Box &b,V p,V d,float far){float near=.002f;for(int a=0;a<3;++a){if(std::abs(d[a])<1e-9f){if(p[a]<b.mn[a]||p[a]>b.mx[a])return false;continue;}float t=(b.mn[a]-p[a])/d[a],u=(b.mx[a]-p[a])/d[a];if(t>u)std::swap(t,u);near=std::max(near,t);far=std::min(far,u);if(near>far)return false;}return true;}
float hittri(const Tri&t,V o,V d,float far){V p=cross(d,t.e2);float det=dot(t.e1,p);if(std::abs(det)<1e-8f)return far;float iv=1/det;V s=o-t.p;float u=dot(s,p)*iv;if(u<0||u>1)return far;V q=cross(s,t.e1);float v=dot(d,q)*iv;if(v<0||u+v>1)return far;float h=dot(t.e2,q)*iv;return h>.002f&&h<far?h:far;}
struct BVH{
 std::vector<Tri> ts;std::vector<unsigned> idx;std::vector<Node> nodes;
 int build(unsigned begin,unsigned end){int id=nodes.size();nodes.emplace_back();Box b,c;for(unsigned i=begin;i<end;++i){auto&t=ts[idx[i]];b.add(t.b);c.add(t.c);}nodes[id].b=b;if(end-begin<=12){nodes[id].from=begin;nodes[id].to=end;return id;}V span=c.mx-c.mn;int axis=(span.x>span.y&&span.x>span.z)?0:span.y>span.z?1:2;unsigned middle=(begin+end)/2;std::nth_element(idx.begin()+begin,idx.begin()+middle,idx.begin()+end,[&](unsigned x,unsigned y){return ts[x].c[axis]<ts[y].c[axis];});int l=build(begin,middle),r=build(middle,end);nodes[id].L=l;nodes[id].R=r;return id;}
 void setup(){idx.resize(ts.size());std::iota(idx.begin(),idx.end(),0u);nodes.reserve(ts.size()/4+1);if(!ts.empty())build(0,idx.size());}
 float cast(V o,V d)const{float dist=radius;if(nodes.empty())return dist;int stack[96],size=0;stack[size++]=0;while(size){int id=stack[--size];auto &n=nodes[id];if(!hitbox(n.b,o,d,dist))continue;if(n.L<0){for(unsigned i=n.from;i<n.to;++i)dist=hittri(ts[idx[i]],o,d,dist);}else{stack[size++]=n.R;stack[size++]=n.L;}}return dist;}
};
template<class T>T read(std::ifstream&f){T v;f.read((char*)&v,sizeof(T));if(!f)throw std::runtime_error("short input");return v;}
template<class T>std::vector<T> vec(std::ifstream&f,uint32_t n){std::vector<T> v(n);f.read((char*)v.data(),n*sizeof(T));if(!f)throw std::runtime_error("short array");return v;}
int main(int argc,char**argv){
 if(argc!=3)return 2;
 std::ifstream f(argv[1],std::ios::binary);if(read<uint32_t>(f)!=0x31494f41u)return 3;uint32_t count=read<uint32_t>(f);if(count>100)return 4;
 std::vector<Surf> ss;BVH b;uint64_t totalv=0;for(unsigned i=0;i<count;++i){Surf s; s.opaque=read<uint32_t>(f)!=0;auto nv=read<uint32_t>(f);auto ni=read<uint32_t>(f);if(!nv||nv>2000000||ni%3)throw std::runtime_error("size");s.p=vec<V>(f,nv);s.n=vec<V>(f,nv);s.ix=vec<uint32_t>(f,ni);s.ao.resize(nv,255);if(s.opaque){for(unsigned j=0;j<ni;j+=3){if(s.ix[j]>=nv||s.ix[j+1]>=nv||s.ix[j+2]>=nv)throw std::runtime_error("index");V p=s.p[s.ix[j]],q=s.p[s.ix[j+1]],r=s.p[s.ix[j+2]];V e=q-p,g=r-p;if(dot(cross(e,g),cross(e,g))<1e-12f)continue;Tri t{p,e,g,(p+q+r)*(1.0f/3),{}};t.b.add(p);t.b.add(q);t.b.add(r);b.ts.push_back(t);}totalv+=nv;}ss.push_back(std::move(s));}
 if(f.peek()!=EOF)throw std::runtime_error("trailing bytes");b.setup();
 constexpr int N=24;constexpr float pi=3.14159265358979323846f;
 std::array<V,N> hemi;for(int i=0;i<N;++i){float u=(i+.5f)/N,r=std::sqrt(u),angle=i*2.39996323f;hemi[i]={r*std::cos(angle),r*std::sin(angle),std::sqrt(1-u)};}
 struct Key{std::array<uint32_t,6> part;bool operator==(const Key&k)const{return part==k.part;}};struct Hash{size_t operator()(const Key&k)const{size_t h=1469598103934665603ull;for(auto u:k.part){h^=u;h*=1099511628211ull;}return h;}};
 std::vector<std::pair<unsigned,unsigned>> jobs;jobs.reserve(totalv);
 // Reuse only bit-identical source position AND normal, across seams.
 // Each actual unique receiver is sampled; no spatial quantization.
 std::unordered_map<Key,uint32_t,Hash> lookup;lookup.reserve(totalv);
 for(unsigned i=0;i<ss.size();++i)if(ss[i].opaque){auto& row=ss[i];row.remap.resize(row.p.size());for(unsigned j=0;j<row.p.size();++j){Key k;std::memcpy(k.part.data(),&row.p[j],3*sizeof(float));std::memcpy(k.part.data()+3,&row.n[j],3*sizeof(float));auto f=lookup.find(k);if(f==lookup.end()){uint32_t slot=jobs.size();lookup.emplace(k,slot);jobs.emplace_back(i,j);row.remap[j]=slot;}else row.remap[j]=f->second;}}
 lookup.clear();lookup.rehash(0);std::vector<uint8_t> values(jobs.size(),255);
 std::atomic<size_t> next{0};auto work=[&]{while(true){size_t off=next.fetch_add(128);if(off>=jobs.size())break;for(size_t k=off;k<std::min(off+128,jobs.size());++k){auto [s,i]=jobs[k];auto& row=ss[s];V n=norm(row.n[i]),p=row.p[i]+n*.007f;V t=norm(cross(n,std::abs(n.y)<.9f?V{0,1,0}:V{1,0,0}));V z=cross(n,t);float blocked=0;for(V h:hemi){V d=t*h.x+z*h.y+n*h.z;float dist=b.cast(p,d);float x=std::clamp((dist-.035f)/(radius-.035f),0.f,1.f);blocked+=1-x*x*(3-2*x);}float ao=std::clamp(1-blocked/N,.18f,1.f);values[k]=uint8_t(std::lround(ao*255));}}};
 std::thread a(work),c(work);work();a.join();c.join();
 for(auto& row:ss)if(row.opaque)for(unsigned j=0;j<row.ao.size();++j)row.ao[j]=values[row.remap[j]];
 std::ofstream out(argv[2],std::ios::binary);uint32_t magic=0x31424f41u;out.write((char*)&magic,4);out.write((char*)&count,4);uint64_t touched=0;double sum=0;unsigned low=255;for(auto&s:ss){uint32_t n=s.ao.size();out.write((char*)&n,4);out.write((char*)s.ao.data(),n);if(s.opaque)for(auto x:s.ao){touched+=(x<248);sum+=x;low=std::min(low,unsigned(x));}}
 if(!out)throw std::runtime_error("write");std::cout<<"{\"triangles\":"<<b.ts.size()<<",\"vertices\":"<<totalv<<",\"rays\":"<<jobs.size()*N<<",\"unique_receivers\":"<<jobs.size()<<",\"touched\":"<<touched<<",\"minimum\":"<<low/255.f<<",\"mean\":"<<sum/std::max(uint64_t(1),totalv)/255<<"}\n";
}
