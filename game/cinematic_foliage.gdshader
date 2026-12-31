shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D foliage_atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool is_grass=false;
void fragment() {
	vec4 tex=texture(foliage_atlas, UV);
	// The actual sourced alpha silhouettes, not green opaque geometry.
	vec3 tint=pow(max(COLOR.rgb,vec3(0.0)),vec3(2.2));
	vec3 leaf=tex.rgb*tint;
	float green=smoothstep(.005,.035,leaf.g-max(leaf.r*.84,leaf.b*1.12));
	ALBEDO=leaf*(is_grass?0.84:0.93);
	ALPHA=tex.a*COLOR.a;
	ALPHA_SCISSOR_THRESHOLD=.42;
	ROUGHNESS=mix(.92,.74,green);
	SPECULAR=.26;
	// Thin foliage transmits rear light more strongly in green wavelengths.
	// Bark/branch pixels get essentially no transmission.
	BACKLIGHT=leaf*vec3(.35,.76,.22)*green*(is_grass?.62:.44);
}
