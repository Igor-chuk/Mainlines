shader_type spatial;
render_mode blend_mix, depth_prepass_alpha, cull_disabled, diffuse_burley, specular_schlick_ggx;
// Calibrated linear dielectric absorption from actual pane identity.
// The output domain is renderer-specific, not a compensating exposure.
vec3 linear_to_srgb21(vec3 x){x=max(x,vec3(0.));return mix(x*12.92,1.055*pow(x,vec3(1./2.4))-.055,step(vec3(.0031308),x));}
void fragment(){
 float wind=step(.73,COLOR.a);
 float internal=1.-step(.25,COLOR.a);
 float nv=clamp(abs(dot(normalize(NORMAL),normalize(VIEW))),0.,1.);
 float fresnel=.042+.958*pow(1.-nv,5.);
 // Real optical depth, distinguish ordinary and laminated front panes.
 float optical_depth=mix(.30,.47,wind);
 float transmittance=exp(-optical_depth/max(.16,nv));
 float opacity=1.-(1.-fresnel)*transmittance;
 vec3 tint=mix(vec3(.014,.023,.027),vec3(.007,.012,.017),wind);
 vec3 linear_color=mix(tint,vec3(.19,.22,.21),internal*.75);
 ALBEDO=OUTPUT_IS_SRGB?linear_to_srgb21(linear_color):linear_color;
 METALLIC=0.;SPECULAR=.50;
 ROUGHNESS=mix(.105,.072,wind);CLEARCOAT=mix(.23,.32,wind);CLEARCOAT_ROUGHNESS=.073;
 ALPHA=clamp(mix(opacity,.12+fresnel*.14,internal),.08,.90);
}
