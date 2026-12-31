shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D foliage_atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool is_grass=false;
uniform bool refined_foliage=false;
void fragment() {
	vec4 tex=texture(foliage_atlas, UV);
	// The actual sourced alpha silhouettes, not green opaque geometry.
	vec3 tint=pow(max(COLOR.rgb,vec3(0.0)),vec3(2.2));
	vec3 leaf=tex.rgb*tint;
	float green=smoothstep(.005,.035,leaf.g-max(leaf.r*.84,leaf.b*1.12));
	if(refined_foliage){
        // Keep authored leaf silhouettes and real diffuse atlas, temper
        // neon green and overly bright transmission. Preserve distant
        // coverage as texture footprint grows.
        float y=dot(leaf,vec3(.2126,.7152,.0722));
        leaf=mix(leaf,y*vec3(.87,1.04,.74),green*.20);
    }
    ALBEDO=leaf*(is_grass?0.84:0.93);
	ALPHA=tex.a*COLOR.a;
	float footprint=max(length(dFdx(UV)),length(dFdy(UV)))*float(textureSize(foliage_atlas,0).x);
    ALPHA_SCISSOR_THRESHOLD=refined_foliage?mix(.445,.37,smoothstep(1.0,12.0,footprint)):.42;
	ROUGHNESS=mix(.92,.74,green);
	SPECULAR=.26;
	// Thin foliage transmits rear light more strongly in green wavelengths.
	// Bark/branch pixels get essentially no transmission.
	BACKLIGHT=leaf*vec3(.35,.76,.22)*green*(refined_foliage?(is_grass?.38:.30):(is_grass?.62:.44));
}
