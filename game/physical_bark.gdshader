shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Actual opaque wood geometry separated from the source leaf atlas.
// Physically scanned CC0 tree bark, projected in actual instance metres;
// no alpha, alpha-scissor, discard, or translucent leaf lighting here.
uniform sampler2D bark_albedo:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D bark_normal:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D bark_arm:filter_linear_mipmap_anisotropic,repeat_enable;
uniform bool pale_bark=false;
uniform bool color_correct21=false;
varying vec3 local_p;
varying vec3 local_n;
varying vec3 wx;
varying vec3 wy;
varying vec3 wz;
void vertex(){
 vec3 sc=vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
 local_p=VERTEX*sc;local_n=NORMAL;
 wx=normalize(MODEL_NORMAL_MATRIX[0]);wy=normalize(MODEL_NORMAL_MATRIX[1]);wz=normalize(MODEL_NORMAL_MATRIX[2]);
}
vec3 srgb_linear(vec3 c){return mix(c/12.92,pow(max((c+.055)/1.055,vec3(0.)),vec3(2.4)),step(vec3(.04045),c));}
vec3 linear_to_srgb21(vec3 x){x=max(x,vec3(0.));return mix(x*12.92,1.055*pow(x,vec3(1./2.4))-.055,step(vec3(.0031308),x));}
vec3 weights(vec3 n){vec3 w=pow(abs(n),vec3(5.));return w/max(.0001,w.x+w.y+w.z);}
vec3 tri(sampler2D t,vec3 p,vec3 w){return texture(t,p.zy).rgb*w.x+texture(t,vec2(p.x,-p.z)).rgb*w.y+texture(t,p.xy).rgb*w.z;}
vec3 tri_normal(vec3 p,vec3 n,vec3 w){
 vec3 x=texture(bark_normal,p.zy).rgb*2.-1.;vec3 y=texture(bark_normal,vec2(p.x,-p.z)).rgb*2.-1.;vec3 z=texture(bark_normal,p.xy).rgb*2.-1.;
 return normalize(vec3(x.z*sign(n.x),x.y,-x.x*sign(n.x))*w.x+vec3(y.x,y.z*sign(n.y),-y.y*sign(n.y))*w.y+vec3(z.x,z.y,z.z*sign(n.z))*w.z);
}
void fragment(){
 vec3 n=normalize(local_n);vec3 w=weights(n);vec3 p=local_p*vec3(1.,.86,1.);
 vec3 map=tri(bark_albedo,p,w);bool decode_color21=color_correct21&&OUTPUT_IS_SRGB;if(decode_color21){map=srgb_linear(map);}
 vec3 physical=tri(bark_arm,p,w);
 float detail=clamp(dot(map,vec3(.299,.587,.114))/.1074,.34,1.95);
 // The pale variety preserves the original light/dark bark palette of
 // the CC0-derived source mesh; not falsely labelled a birch scan.
 vec3 base=srgb_linear(COLOR.rgb);
 vec3 linear_color=max(base*mix(1.,detail,pale_bark?.48:.76)*(pale_bark?.94:1.04),vec3(.008));
 ALBEDO=decode_color21?linear_to_srgb21(linear_color):linear_color;
 ROUGHNESS=clamp(.17+physical.g*.81,.70,1.);METALLIC=0.;SPECULAR=.19;AO=clamp(physical.r*.96,.35,1.);AO_LIGHT_AFFECT=.48;
 vec3 adjusted=normalize(mix(n,tri_normal(p,n,w),pale_bark?.32:.65));
 vec3 world=normalize(wx*adjusted.x+wy*adjusted.y+wz*adjusted.z);
 NORMAL=normalize((VIEW_MATRIX*vec4(world,0.)).xyz);
}
