// Independent perspective diagnostic of exact FreeCager builder triangles, not a game renderer.
#include <algorithm>
#include <cmath>
#include <vector>
#include <cstdint>
extern "C" void project(const float* t,int n,int w,int h,uint8_t* img){
 std::vector<float> zbuf(w*h,1.e20f);
 for(int i=0;i<w*h;i++){img[i*3]=29;img[i*3+1]=39;img[i*3+2]=46;}
 auto clamp=[](float x){return std::max(0.f,std::min(255.f,x));};
 for(int pass=0;pass<2;pass++)for(int k=0;k<n;k++){
   const float*a=t+22*k;const float*b=a+7,*c=b+7;
   bool glass=a[6]<.95f;if(glass!=(pass==1))continue;
   float x0=a[0],x1=b[0],x2=c[0],y0=a[1],y1=b[1],y2=c[1];
   float den=(y1-y2)*(x0-x2)+(x2-x1)*(y0-y2);
   if(std::abs(den)<1e-8f)continue;
   int l=std::max(0,int(std::floor(std::min({x0,x1,x2}))));
   int r=std::min(w-1,int(std::ceil(std::max({x0,x1,x2}))));
   int top=std::max(0,int(std::floor(std::min({y0,y1,y2}))));
   int bot=std::min(h-1,int(std::ceil(std::max({y0,y1,y2}))));
   for(int y=top;y<=bot;y++)for(int x=l;x<=r;x++){
     float u=((y1-y2)*(x+.5f-x2)+(x2-x1)*(y+.5f-y2))/den;
     float v=((y2-y0)*(x+.5f-x2)+(x0-x2)*(y+.5f-y2))/den;
     float q=1-u-v;if(u<-.00001f||v<-.00001f||q<-.00001f)continue;
     int p=y*w+x;float invz=u/a[2]+v/b[2]+q/c[2];float z=1.f/invz;if(z>=zbuf[p])continue;
     for(int d=0;d<3;d++){
       float rgb=(u*a[3+d]/a[2]+v*b[3+d]/b[2]+q*c[3+d]/c[2])*z*a[21]*255.f;
       if(glass)rgb=img[p*3+d]*(1-a[6])+rgb*a[6];
       img[p*3+d]=uint8_t(clamp(rgb));
     }
     if(!glass)zbuf[p]=z;
   }
 }
}
