shader_type sky;
uniform vec3 solar_direction = vec3(0.,0.6,-0.8);
uniform vec3 sun_chroma = vec3(1.,.79,.63);
uniform float diffuse_level = .60;
uniform float daylight = 1.;
uniform float twilight = 0.;
uniform float cloudiness = 0.;
uniform float sun_strength = 2.0;
// Relative analytic sky radiance: Rayleigh-like angular term,
// Henyey-Greenstein aerosol forward lobe, path-length haze, diffuse
// ground hemisphere. No SDR backdrop, screen overlay or emissive
// geometry. The direct solar disk is excluded from IBL to avoid double sun.
vec3 light_sky(vec3 v) {
	float h=max(v.y,0.0);
	float mu=dot(normalize(v),solar_direction);
	float rayleigh=.75*(1.+mu*mu);
	float g=.70;
	float mie=(1.-g*g)/pow(max(.035,1.+g*g-2.*g*mu),1.5);
	float horizon=exp(-h*5.2);
	vec3 zenith=mix(vec3(.26,.54,1.05),vec3(.70,.77,.84),cloudiness*.88);
	vec3 horiz=mix(vec3(.90,1.07,1.18),vec3(.81,.87,.91),cloudiness);
	vec3 day=mix(zenith,horiz,horizon*.88)*(.77+.25*rayleigh);
	day+=sun_chroma*(mie*.032*(1.-cloudiness)*(.32+.68*horizon));
	vec3 twilight_rgb=mix(vec3(.055,.105,.23),vec3(.70,.23,.073),horizon*pow(max(mu,0.),3.0));
	vec3 rgb=day*diffuse_level+twilight_rgb*twilight*.30;
	// Median scene soil/grass reflectance, not an invented upward light.
	vec3 ground=vec3(.126,.145,.115)*(diffuse_level+.31*sun_strength*max(solar_direction.y,0.))+vec3(.003,.004,.006);
	rgb=mix(ground,rgb,smoothstep(-.20,.04,v.y));
	return rgb;
}
void sky(){
	vec3 rgb=light_sky(EYEDIR);
	// Cubemap IBL contains diffuse sky only; the true direct light
	// already illuminates all surfaces and casts shadows.
	if (!AT_CUBEMAP_PASS && solar_direction.y>-.005){
		float disk=smoothstep(.999984,.999991,dot(EYEDIR,solar_direction));
		rgb+=sun_chroma*disk*sun_strength*18.*(1.-cloudiness);
	}
	COLOR=rgb;
}
