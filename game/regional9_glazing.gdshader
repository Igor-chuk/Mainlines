shader_type spatial;
render_mode blend_mix, depth_prepass_alpha, cull_disabled, diffuse_burley, specular_schlick_ggx;
// Original game visual pane, with dielectric Fresnel and neutral optical
// absorption from the actual train's separate transparent mesh. The interior
// observer receives a clarified transmissive view to support driving.
vec3 srgb9(vec3 x){x=max(x,vec3(0.));return mix(x*12.92,1.055*pow(x,vec3(1./2.4))-.055,step(vec3(.0031308),x));}
void fragment(){
 float optic=1.-step(.25,COLOR.a);
 float cab=step(.73,COLOR.a);
 float nv=clamp(abs(dot(normalize(NORMAL),normalize(VIEW))),0.,1.);
 float f=.042+.958*pow(1.-nv,5.);
 float optical_depth=mix(.23,.56,cab);
 float t=exp(-optical_depth/max(.16,nv));
 float alpha=1.-(1.-f)*(1.-f)*t;
 vec3 glass_tint=mix(vec3(.028,.044,.048),vec3(.014,.028,.034),cab);
 vec3 tint=mix(glass_tint,vec3(.30,.39,.42),optic);
 ALBEDO=OUTPUT_IS_SRGB?srgb9(tint):tint;
 ROUGHNESS=mix(mix(.12,.067,cab),.057,optic);
 METALLIC=0.;SPECULAR=.50;CLEARCOAT=.14;CLEARCOAT_ROUGHNESS=.05;
 float outer_alpha=clamp(alpha+cab*.10,.11,.93);
 float inner_alpha=clamp(.10+.35*f,.09,.48);
 ALPHA=mix(FRONT_FACING?outer_alpha:inner_alpha,.40+f*.23,optic);
}
