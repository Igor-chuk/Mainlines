shader_type spatial;
render_mode blend_mix, depth_prepass_alpha, cull_disabled, diffuse_burley, specular_schlick_ggx;
// Absorptive tinted glass with a real view-angle (Schlick) variation in
// opacity, actual environment specular and restrained clear finish. One
// two-sided material: transmission is not faked by hiding the interior
// or making only the external side opaque. COLOR.a is an authored region
// tag: windshield, ordinary windows, small internal partitions.
uniform bool finish11=false;
void fragment(){
	float wind=step(.73,COLOR.a);
	float internal=1.-step(.25,COLOR.a);
	float nv=clamp(abs(dot(normalize(NORMAL),normalize(VIEW))),0.,1.);
	float fresnel=.04+.96*pow(1.-nv,5.);
	vec3 tint=mix(vec3(.015,.028,.034),vec3(.006,.013,.020),wind);
	ALBEDO=mix(tint,vec3(.19,.22,.21),internal*.75);
	METALLIC=0.;SPECULAR=.44;
	ROUGHNESS=mix(.13,.088,wind);CLEARCOAT=.34;CLEARCOAT_ROUGHNESS=.115;
	float opacity=mix(.39,.64,wind)+fresnel*mix(.24,.25,wind);
	if(finish11){opacity=mix(.45,.54,wind)+fresnel*mix(.26,.27,wind);}
	ALPHA=clamp(mix(opacity,.12+fresnel*.14,internal),.08,.89);
}
