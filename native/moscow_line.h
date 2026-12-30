// Public station-centre facts only. Original 1:6 interpolated alignment, not an operating track map.
// Human sources/limitations in docs/MOSCOW_PILOT.md. All signalling/sidings are fictional.
struct MVec{double x,z;MVec operator+(MVec a)const{return {x+a.x,z+a.z};}MVec operator-(MVec a)const{return {x-a.x,z-a.z};}MVec operator*(double k)const{return{x*k,z*k};}};
double norm(MVec a){return std::hypot(a.x,a.z);}MVec normalized(MVec a){return a*(1./std::max(1e-8,norm(a)));}
struct Knot{double lat,lon;int station;};
constexpr Knot city_points[]={
 {55.81361,37.48694,0},{55.84722,37.55139,-1},{55.84898,37.57121,-1},{55.83926,37.66844,1},
 {55.82980,37.70180,-1},{55.78968,37.74328,-1},{55.72424,37.71706,-1},{55.71853,37.69759,2},
 {55.69006,37.60491,-1},{55.72028,37.56306,-1},{55.75744,37.52553,-1}};
struct CitySpline{
 std::vector<MVec> pts;std::vector<double> dist;double stop[3]{},off=0,length=0;
 void add(MVec p){if(!pts.empty())length+=norm(p-pts.back());pts.push_back(p);dist.push_back(length);}
 CitySpline(){
  constexpr int n=sizeof(city_points)/sizeof(Knot);
  std::array<MVec,n> p,t;
  for(int i=0;i<n;i++)p[i]={(city_points[i].lon-37.611)*111195.*std::cos(55.77*pi/180.)/6.,-(city_points[i].lat-55.769)*111195./6.};
  for(int i=0;i<n;i++)t[i]=normalized(normalized(p[i]-p[(i+n-1)%n])+normalized(p[(i+1)%n]-p[i]));
  for(int i=0;i<n;i++){int j=(i+1)%n;double wi=city_points[i].station<0?8.:100.,wj=city_points[j].station<0?8.:100.;
   MVec a=p[i]-t[i]*wi,b=p[i]+t[i]*wi,c=p[j]-t[j]*wj;
   int count=int(std::ceil(2*wi/2));for(int k=0;k<count;k++)add(a+(b-a)*(double(k)/count));
   if(city_points[i].station>=0)stop[city_points[i].station]=length-wi+72.+2.; // stop marker leaves most of train on straight
   double chord=norm(c-b);count=std::max(2,int(std::ceil(chord/2)));for(int k=0;k<count;k++){
    double u=double(k)/count,u2=u*u,u3=u2*u;
    add(b*(2*u3-3*u2+1)+t[i]*(chord*(u3-2*u2+u))+c*(-2*u3+3*u2)+t[j]*(chord*(u3-u2)));}
  }
  add(pts.front());off=166.-stop[0];
 }
 MVec at(double s)const{
  s=std::fmod(s-off,length);if(s<0)s+=length;auto i=size_t(std::upper_bound(dist.begin(),dist.end(),s)-dist.begin()-1);auto j=std::min(i+1,pts.size()-1);
  double f=(s-dist[i])/std::max(1e-9,dist[j]-dist[i]);return pts[i]+(pts[j]-pts[i])*f;
 }
};
const CitySpline& city(){static const CitySpline line;return line;}
void choose_layout(int id){
 layout=id;L=id?city().length:2*A+2*pi*R;BL=L/NB;
 if(id){for(int i=0;i<3;i++)stations[i]=city().stop[i]+city().off;side_b=int(stations[1]/BL)-2;side_e=side_b+5;}
 else{stations[0]=166.;stations[1]=7*BL+40.;stations[2]=A+pi*R+675.;side_b=4;side_e=9;}
 SPLIT=side_b*BL;MERGE=side_e*BL;
}
