shader_type spatial;
render_mode blend_mix, depth_prepass_alpha, cull_disabled, diffuse_burley, specular_schlick_ggx;
// Actual curved front/side glass and physical bonded edge reveal are
// geometry. This shader adds two dielectric interface transmission
// terms and angle-dependent absorption, not painted canopy reflections.
vec3 linear_to_srgb21(vec3 x){x=max(x,vec3(0.));return mix(x*12.92,1.055*pow(x,vec3(1./2.4))-.055,step(vec3(.0031308),x));}
void fragment(){
 float wind=step(.73,COLOR.a);
 float internal=1.-step(.25,COLOR.a);
 float nv=clamp(abs(dot(normalize(NORMAL),normalize(VIEW))),0.,1.);
 float fresnel=.042+.958*pow(1.-nv,5.);
 // Bonded windscreen and ordinary side pane have real distinct
 // approximate optical depth. Two air/glass interfaces are accounted
 // for in transmission; no duplicate transparent coplanar surface.
 float optical_depth=mix(.28,.39,wind);
 float transmittance=exp(-optical_depth/max(.16,nv));
 float interfaces=(1.-fresnel)*(1.-fresnel);
 float opacity=1.-interfaces*transmittance;
 vec3 tint=mix(vec3(.014,.023,.027),vec3(.008,.015,.020),wind);
 vec3 linear_color=mix(tint,vec3(.19,.22,.21),internal*.75);
 ALBEDO=OUTPUT_IS_SRGB?linear_to_srgb21(linear_color):linear_color;
 METALLIC=0.;SPECULAR=.50;
 ROUGHNESS=mix(.091,.054,wind);CLEARCOAT=mix(.15,.23,wind);CLEARCOAT_ROUGHNESS=.051;
 ALPHA=clamp(mix(opacity,.12+fresnel*.14,internal),.08,.92);
}
