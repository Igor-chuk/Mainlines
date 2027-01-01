shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
// Source physical architecture textures retained. Actual BVH receiver
// mesh alpha encodes local projected sky visibility, not painted shadow.
uniform sampler2D map_color:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D map_normal:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D map_arm:filter_linear_mipmap_anisotropic,repeat_enable;
uniform bool has_color_map=false;
uniform bool has_normal_map=false;
uniform bool has_arm=false;
uniform bool tint_vertex=true;
uniform bool color_correct26=true;
uniform vec4 color_pigment:source_color=vec4(1.);
uniform float normal_gain=.85;
uniform float roughness_source=.85;
uniform float metallic_source=0.;
uniform float specular_source=.5;
vec3 linear_rgb26(vec3 x){return mix(x/12.92,pow(max((x+.055)/1.055,vec3(0.)),vec3(2.4)),step(vec3(.04045),x));}
vec3 srgb26(vec3 x){x=max(x,vec3(0.));return mix(x*12.92,1.055*pow(x,vec3(1./2.4))-.055,step(vec3(.0031308),x));}
void fragment(){
 bool decode=color_correct26&&OUTPUT_IS_SRGB;
 vec3 tint=tint_vertex?linear_rgb26(COLOR.rgb):vec3(1.);
 vec3 pigment=color_pigment.rgb;if(decode)pigment=linear_rgb26(pigment);
 vec3 scan=has_color_map?texture(map_color,UV).rgb:vec3(1.);
 if(decode)scan=linear_rgb26(scan);
 vec3 color=scan*pigment*tint;
 ALBEDO=decode?srgb26(color):color;
 vec3 arm=has_arm?texture(map_arm,UV).rgb:vec3(1.,1.,1.);
 ROUGHNESS=clamp(roughness_source*arm.g,.045,1.);
 METALLIC=metallic_source*arm.b;SPECULAR=specular_source;
 if(has_normal_map){NORMAL_MAP=texture(map_normal,UV).rgb;NORMAL_MAP_DEPTH=normal_gain;}
 AO=clamp(arm.r*COLOR.a,.16,1.);AO_LIGHT_AFFECT=.065;
}
