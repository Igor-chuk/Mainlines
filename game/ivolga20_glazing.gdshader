shader_type spatial;
render_mode blend_mix, depth_prepass_alpha, cull_disabled, diffuse_burley, specular_schlick_ggx;
// Original visual material for the existing exact Ivolga 3.0 openings.
// The authored pane tags are preserved, not reprojected or painted.
// Fresnel reflection and real angle-dependent absorption are independent;
// real interior geometry remains visible in near-normal incidence.
void fragment(){
 float wind=step(.73,COLOR.a);
 float internal=1.-step(.25,COLOR.a);
 float nv=clamp(abs(dot(normalize(NORMAL),normalize(VIEW))),0.,1.);
 float fresnel=.040+.960*pow(1.-nv,5.);
 float optical_depth=mix(.36,.51,wind);
 float transmittance=exp(-optical_depth/max(.17,nv));
 float opacity=1.-(1.-fresnel)*transmittance;
 vec3 tint=mix(vec3(.016,.029,.033),vec3(.006,.011,.017),wind);
 ALBEDO=mix(tint,vec3(.19,.22,.21),internal*.75);
 METALLIC=0.;SPECULAR=.50;
 ROUGHNESS=mix(.108,.065,wind);CLEARCOAT=mix(.66,.83,wind);CLEARCOAT_ROUGHNESS=mix(.103,.070,wind);
 ALPHA=clamp(mix(opacity,.12+fresnel*.14,internal),.08,.90);
}
