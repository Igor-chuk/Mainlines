shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// All leaf/bark silhouettes in this variant are source UV-derived real
// 3D surfaces. No ALPHA, discard, hash or scissor output in the shader.
uniform sampler2D foliage_atlas:source_color,filter_linear_mipmap_anisotropic,repeat_disable;
void fragment(){
	vec3 tex=texture(foliage_atlas,UV).rgb;
	vec3 tint=pow(max(COLOR.rgb,vec3(.001)),vec3(2.2));
	vec3 leaf=tex*tint;
	float green=smoothstep(.004,.034,leaf.g-max(leaf.r*.84,leaf.b*1.12));
	ALBEDO=leaf*.94;
	ROUGHNESS=mix(.92,.74,green);SPECULAR=.26;
	BACKLIGHT=leaf*vec3(.39,.81,.24)*green*.46;
}
