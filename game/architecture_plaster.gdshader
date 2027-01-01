shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D plaster_albedo:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D plaster_normal:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D plaster_arm:filter_linear_mipmap_anisotropic,repeat_enable;
uniform bool contact26=false;
varying vec3 local_p;
void vertex(){local_p=VERTEX;}
void fragment(){
	// Real CC0 plaster with its defects retained, tinted as a physically
	// plausible paint layer. Do not copy the original brown paint onto
	// every Russian apartment block.
	vec3 tex=texture(plaster_albedo,UV).rgb;
	vec3 arm=texture(plaster_arm,UV).rgb;
	float grain=dot(tex,vec3(.2126,.7152,.0722));
	vec3 base=pow(max(COLOR.rgb,vec3(.001)),vec3(2.2));
	float weather=mix(.72,1.0,smoothstep(.15,2.2,local_p.y));
	float structure=clamp(grain/.196,.33,1.58);
	ALBEDO=base*structure*.65*weather*mix(vec3(1.),vec3(.92,.83,.73),(1.-smoothstep(.04,.20,grain))*.29);
	NORMAL_MAP=texture(plaster_normal,UV).rgb;
	NORMAL_MAP_DEPTH=.88;
	ROUGHNESS=clamp(arm.g*.96,.58,.96);METALLIC=0.;
	AO=contact26?clamp(arm.r*COLOR.a,.16,1.):arm.r;AO_LIGHT_AFFECT=contact26?.065:.25;
}
