shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D foliage_atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool is_grass=false;
uniform bool refined_foliage=false;
uniform bool color_correct21=false;
uniform bool contact26=false;
vec3 linear_rgb21(vec3 x){return mix(x/12.92,pow(max((x+.055)/1.055,vec3(0.)),vec3(2.4)),step(vec3(.04045),x));}
vec3 linear_to_srgb21(vec3 x){x=max(x,vec3(0.));return mix(x*12.92,1.055*pow(x,vec3(1./2.4))-.055,step(vec3(.0031308),x));}
void fragment() {
	vec4 tex=texture(foliage_atlas, UV);
	// The actual sourced alpha silhouettes, not green opaque geometry.
	vec3 tint=pow(max(COLOR.rgb,vec3(0.0)),vec3(2.2));
	bool decode_color21=color_correct21&&OUTPUT_IS_SRGB;
	vec3 leaf=(decode_color21?linear_rgb21(tex.rgb):tex.rgb)*tint;
	float green=smoothstep(.005,.035,leaf.g-max(leaf.r*.84,leaf.b*1.12));
	if(refined_foliage){
        // Keep authored leaf silhouettes and real diffuse atlas, temper
        // neon green and overly bright transmission. Preserve distant
        // coverage as texture footprint grows.
        float y=dot(leaf,vec3(.2126,.7152,.0722));
        leaf=mix(leaf,y*vec3(.87,1.04,.74),green*.20);
    }
    vec3 linear_color=leaf*(is_grass?0.84:0.93);
    float crown26=1.;
    if(contact26&&UV2.y>.75){
     // Actual projected alpha-leaf area gives a local indirect
     // visibility. Keep real silhouette and direct-light response.
     crown26=clamp(UV2.x,.34,1.);
     float upper=clamp(UV2.y-1.,0.,1.);
     vec3 sun_leaf=mix(vec3(.94,1.015,.965),vec3(1.047,1.025,.91),upper);
     linear_color*=mix(vec3(1.),sun_leaf,green*.68);
     AO=crown26;AO_LIGHT_AFFECT=.065;
    }
    ALBEDO=decode_color21?linear_to_srgb21(linear_color):linear_color;
	ALPHA=tex.a*COLOR.a;
	float footprint=max(length(dFdx(UV)),length(dFdy(UV)))*float(textureSize(foliage_atlas,0).x);
    ALPHA_SCISSOR_THRESHOLD=refined_foliage?mix(.445,.37,smoothstep(1.0,12.0,footprint)):.42;
	ROUGHNESS=mix(.92,.74,green);
	SPECULAR=.26;
	// Thin foliage transmits rear light more strongly in green wavelengths.
	// Bark/branch pixels get essentially no transmission.
	BACKLIGHT=leaf*vec3(.35,.76,.22)*green*(refined_foliage?(is_grass?.38:.30):(is_grass?.62:.44))*mix(.57,1.,crown26);
}
