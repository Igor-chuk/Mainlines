shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Local actual mineral/organic surfaces. The slabs' joints are physical
// bevel geometry, so there is no second photographed grid of tile seams.
// Both independent metric maps carry their own co-registered normal/ARM.
uniform int surface_kind=0;
uniform bool organic_cover19=false;
uniform bool color_correct21=false;
uniform bool mineral25=false;
uniform bool contact26=false;
uniform sampler2D albedo_a:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D normal_a:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D arm_a:filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D albedo_b:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D normal_b:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D arm_b:filter_linear_mipmap_anisotropic,repeat_enable;
uniform float scale_a=.78;
uniform float scale_b=1.31;
varying vec3 world_p;
varying vec3 world_n;
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);}
vec3 linear_rgb(vec3 x){return mix(x/12.92,pow(max((x+.055)/1.055,vec3(0.)),vec3(2.4)),step(vec3(.04045),x));}
vec3 linear_to_srgb21(vec3 x){x=max(x,vec3(0.));return mix(x*12.92,1.055*pow(x,vec3(1./2.4))-.055,step(vec3(.0031308),x));}
float lum(vec3 x){return dot(x,vec3(.299,.587,.114));}
float hash18(vec2 p){return fract(sin(dot(mod(p,vec2(8192.)),vec2(127.1,311.7)))*43758.5453);}
float noise18(vec2 p){vec2 q=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(hash18(q),hash18(q+vec2(1.,0.)),f.x),mix(hash18(q+vec2(0.,1.)),hash18(q+1.),f.x),f.y);}
vec2 slope18(vec3 v){vec3 n=v*2.-1.;return clamp(n.xy/max(.35,n.z),vec2(-1.3),vec2(1.3));}
void fragment(){
 vec3 n=normalize(world_n);
 // Dominant fixed world projection with a true orthonormal surface
 // tangent and signed bitangent. UVs do not depend on camera/distance.
 vec2 p;vec3 axis_u;vec3 axis_v;
 if(abs(n.y)>.71){p=vec2(world_p.x,-world_p.z);axis_u=vec3(1.,0.,0.);axis_v=vec3(0.,0.,-1.);}
 else if(abs(n.x)>=abs(n.z)){p=world_p.zy;axis_u=vec3(0.,0.,1.);axis_v=vec3(0.,1.,0.);}
 else{p=world_p.xy;axis_u=vec3(1.,0.,0.);axis_v=vec3(0.,1.,0.);}
 vec3 tangent=normalize(axis_u-n*dot(axis_u,n));vec3 bitangent=normalize(cross(n,tangent));bitangent*=sign(dot(bitangent,axis_v));
 mat2 rotate18=mat2(vec2(.798636,.601815),vec2(-.601815,.798636));
 vec2 qa=p*scale_a;vec2 qb=rotate18*p*scale_b+vec2(.391,.717);
 // Explicit texture derivatives and the actual mip/aniso samplers, for
 // all three corresponding maps. Fade subpixel normal contrast by
 // physical pixel footprint; never blur/resize the authored geometry.
 vec2 da=dFdx(qa),ea=dFdy(qa),db=dFdx(qb),eb=dFdy(qb);
 float footprint=max(length(dFdx(world_p)),length(dFdy(world_p)));
 float resolved=1.-smoothstep(.018,.115,footprint);
 vec3 ca=textureGrad(albedo_a,qa,da,ea).rgb,cb=textureGrad(albedo_b,qb,db,eb).rgb;
 bool decode_color21=color_correct21&&OUTPUT_IS_SRGB;if(decode_color21){ca=linear_rgb(ca);cb=linear_rgb(cb);}
 vec3 aa=textureGrad(arm_a,qa,da,ea).rgb,ab=textureGrad(arm_b,qb,db,eb).rgb;
 vec2 na=slope18(textureGrad(normal_a,qa,da,ea).rgb),nb=transpose(rotate18)*slope18(textureGrad(normal_b,qb,db,eb).rgb);
 vec2 warp=vec2(noise18(world_p.xz*.19),noise18(world_p.xz*.21+vec2(13.4,8.1)))*1.6;
 vec2 q=world_p.xz+warp;
 float patch=noise18(q*.35)*.61+noise18(q*.13)*.27+noise18(q*.92)*.12;
 float damp=smoothstep(.35,.76,noise18(q*.31+vec2(17.2,3.8))*.72+noise18(q*.83)*.28);
 vec3 base=linear_rgb(COLOR.rgb);float weight_;vec3 color;float rough;float strength;
 if(surface_kind==0){
  // Fine continuous aggregate maps, not a second square-tile pattern.
  weight_=smoothstep(.24,.79,patch)*.57+.13;
  float grain=mix(lum(ca)/.172594,lum(cb)/.173261,weight_);
  color=base*mix(1.,clamp(grain,.48,1.58),.38+.32*resolved)*(.84+.17*patch)*(1.-.19*damp);
  rough=clamp(mix(aa.g,ab.g,weight_)*.57+.33-.13*damp,.51,.97);
  strength=mix(.11,.58,resolved);
  if(mineral25){
   // The stone body retains real roughness and texture. Minimize
   // subpixel aggregate contrast without replacing macro mineral tone.
   float macro= .93+.12*patch;
   color=base*mix(1.,clamp(grain,.62,1.44),.17+.47*resolved)*macro*(1.-.12*damp);
   strength=mix(.025,.43,resolved);
  }
 }else{
  // Physically distinct dark mineral earth and leaf litter, not orange
  // color ramps. Local terrain mesh already supplies real rough relief.
  weight_=smoothstep(.24,.76,patch)*.61+.12;
  vec3 mixed=mix(ca,cb,weight_);
  vec3 tint=clamp(base/max(.055,lum(base)),vec3(.74),vec3(1.27));
  color=mixed*mix(vec3(1.),tint,.29)*(.73+.22*patch)*(1.-.25*damp);
  if(organic_cover19){
   // Continuous weathered microzones around actual new organic litter
   // and clustered planting, not a camera-local paint effect.
   float humus=smoothstep(.33,.79,noise18(q*.51+vec2(4.7,9.3))*.67+noise18(q*.18)*.33);
   color*=mix(vec3(1.02),vec3(.62,.67,.59),humus)*(.91+.14*patch);
  }
  rough=clamp(mix(aa.g,ab.g,weight_)*(.98-.23*damp),.56,.99);
  strength=mix(.15,.83,resolved);
 }
 vec2 slope=mix(na,nb,weight_)*strength;
 vec3 adjusted=normalize(n+tangent*slope.x+bitangent*slope.y);
 ALBEDO=decode_color21?linear_to_srgb21(max(color,vec3(.009))):max(color,vec3(.009));ROUGHNESS=mix(surface_kind==0?.79:.85,rough,.30+.70*resolved);SPECULAR=surface_kind==0?.33:.20;
 AO=clamp(mix(aa.r,ab.r,weight_)*COLOR.a,.28,1.);AO_LIGHT_AFFECT=surface_kind==0?.46:.51;
 if(mineral25&&surface_kind==0){AO=mix(1.,AO,.25+.75*resolved);AO_LIGHT_AFFECT=.28;}
 if(contact26){
  // Texture micro-AO fades when unresolved, but the actual measured
  // broad geometry visibility must NOT fade with the pixel footprint.
  float texture_ao=mix(1.,mix(aa.r,ab.r,weight_),.25+.75*resolved);
  AO=clamp(texture_ao*COLOR.a,.19,1.);
  AO_LIGHT_AFFECT=.075;
 }
 NORMAL=normalize((VIEW_MATRIX*vec4(adjusted,0.)).xyz);
}
