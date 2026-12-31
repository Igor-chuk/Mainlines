shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Opt-in geometry comparison slice only. Original vertex-color surface
// classification remains; actual photographed maps modulate the same mesh.
uniform int slice_mode = 0;
uniform sampler2D albedo_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_a : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D arm_a : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D albedo_b : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_b : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D arm_b : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D albedo_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_c : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D arm_c : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float scale_a = 0.65;
uniform float scale_b = 0.65;
uniform float scale_c = 0.65;
varying vec3 world_p;
varying vec3 world_n;
varying vec3 object_p;
void vertex() {
	object_p = VERTEX;
	world_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
vec3 linear_rgb(vec3 x) {
	return mix(x / 12.92, pow(max((x + 0.055) / 1.055, vec3(0.0)), vec3(2.4)), step(vec3(0.04045), x));
}
vec3 tri_map(sampler2D tex, vec3 p, vec3 n, float scale) {
	vec3 w = pow(abs(n), vec3(6.0)); w /= max(0.0001, w.x + w.y + w.z);
	vec3 x = texture(tex, p.zy * scale).rgb;
	vec3 y = texture(tex, vec2(p.x, -p.z) * scale).rgb;
	vec3 z = texture(tex, p.xy * scale).rgb;
	return x*w.x + y*w.y + z*w.z;
}
vec3 tri_normal(sampler2D tex, vec3 p, vec3 n, float scale) {
	vec3 w = pow(abs(n), vec3(6.0)); w /= max(0.0001, w.x + w.y + w.z);
	vec3 x = texture(tex, p.zy * scale).rgb*2.0-1.0;
	vec3 y = texture(tex, vec2(p.x, -p.z)*scale).rgb*2.0-1.0;
	vec3 z = texture(tex, p.xy*scale).rgb*2.0-1.0;
	vec3 nx=vec3(x.z*sign(n.x),x.y,-x.x*sign(n.x));
	vec3 ny=vec3(y.x,y.z*sign(n.y),-y.y*sign(n.y));
	vec3 nz=vec3(z.x*sign(n.z),z.y,z.z*sign(n.z));
	return normalize(nx*w.x + ny*w.y + nz*w.z);
}
void fragment() {
	vec3 c = COLOR.rgb; vec3 base = linear_rgb(c);
	float lum = dot(c,vec3(0.299,0.587,0.114));
	float sat = max(c.r,max(c.g,c.b))-min(c.r,min(c.g,c.b));
	vec3 n=normalize(world_n);
	vec3 tex=vec3(0.0);vec3 arm=vec3(1.0,0.88,0.0);
	vec3 bump=n;
	float strength=0.0;float texmix=0.0;float rough=0.90;
	float metal=0.0;float coat=0.0;
	if (slice_mode==0 || slice_mode==1) {
		tex=tri_map(albedo_a,world_p,n,scale_a);
		arm=tri_map(arm_a,world_p,n,scale_a);
		bump=tri_normal(normal_a,world_p,n,scale_a);
		strength=slice_mode==0?0.34:0.63;
		texmix=slice_mode==0?0.77:0.83;
		tex *= slice_mode==0?0.72:0.60;
	} else if(slice_mode==2) {
		// Dark road and gutters, light stone slabs, preserved paint.
		if(lum<0.58) {
			tex=tri_map(albedo_a,world_p,n,scale_a);arm=tri_map(arm_a,world_p,n,scale_a);bump=tri_normal(normal_a,world_p,n,scale_a);strength=0.46;texmix=0.90;
		} else if(lum<0.81) {
			tex=tri_map(albedo_b,world_p,n,scale_b);arm=tri_map(arm_b,world_p,n,scale_b);bump=tri_normal(normal_b,world_p,n,scale_b);strength=0.40;texmix=0.77;
		} else { rough=0.77; }
	} else if(slice_mode==3) {
		// Actual facade apertures keep their dark glazing. The photographed
		// plaster is applied to masonry, not to the rods and windows.
		if(object_p.y<0.45 && n.y>0.72) {
			if(c.g>c.r*1.12) {tex=tri_map(albedo_c,world_p,n,scale_c);arm=tri_map(arm_c,world_p,n,scale_c);bump=tri_normal(normal_c,world_p,n,scale_c);strength=0.31;texmix=0.77;}
			else {tex=tri_map(albedo_b,world_p,n,scale_b);arm=tri_map(arm_b,world_p,n,scale_b);bump=tri_normal(normal_b,world_p,n,scale_b);strength=0.39;texmix=0.71;}
		} else if(abs(n.y)<0.75 && lum>0.42 && lum<0.91 && (c.r>c.b*0.94 || sat<0.13)) {
			tex=tri_map(albedo_a,world_p,n,scale_a);arm=tri_map(arm_a,world_p,n,scale_a);bump=tri_normal(normal_a,world_p,n,scale_a);strength=0.24;texmix=0.43;
		} else if(lum<0.43 && c.b>c.r*1.10) {rough=0.22;metal=0.12;coat=0.22;}
		else {rough=0.76;}
	} else if(slice_mode==4) {
		// Painted dielectrics, dark rubber, iron, optical surfaces. No
		// copyrighted livery mapped; existing fictional vertex colors.
		rough=lum>0.60 || sat>0.26 ?0.30:0.54;
		metal=sat<0.10 && lum>0.29 && lum<0.57 ?0.58:0.03;
		coat=lum>0.60 || sat>0.26 ?0.64:0.08;
	} else {
		// Interior upholstery stays diffuse, instrument glazing is smoother.
		rough=lum<0.28 && c.g>c.r*1.12 ?0.36:0.80;
		metal=sat<0.08 && lum>0.48 && lum<0.68 ?0.22:0.0;
		coat=lum<0.28 && c.g>c.r*1.12 ?0.22:0.0;
	}
	// Tint retains the existing color and biome gradients; photogrammetric
	// details provide the true small-scale albedo, roughness and AO.
	vec3 tint=clamp(base/max(0.10,dot(base,vec3(0.299,0.587,0.114))),vec3(0.55),vec3(1.35));
	ALBEDO=mix(base, tex*tint, texmix);
	ROUGHNESS=mix(rough,clamp(arm.g,0.20,1.0),texmix);
	METALLIC=metal;
	SPECULAR=0.48;
	CLEARCOAT=coat;CLEARCOAT_ROUGHNESS=0.22;
	AO=mix(1.0,clamp(arm.r,0.30,1.0),texmix);
	AO_LIGHT_AFFECT=0.24;
	NORMAL=normalize((VIEW_MATRIX*vec4(normalize(mix(n,bump,strength)),0.0)).xyz);
}
