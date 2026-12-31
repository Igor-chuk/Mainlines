shader_type sky;
// CC0 Poly Haven Kloofendal 48d Partly Cloudy (Pure Sky) measured HDR.
// Used in the fixed daytime comparison only. Live time uses analytic
// PhysicalSkyMaterial; these clouds are photographed HDR, not simulated.
uniform sampler2D sky_radiance:filter_linear_mipmap,repeat_enable;
uniform vec3 scene_sun_direction=vec3(-.43,.74,-.51);
uniform float cloudiness=0.;
const float SOURCE_SUN_U=.5950;
void sky(){
	vec3 dir=normalize(EYEDIR);
	float az=atan(dir.x,-dir.z)/TAU+.5;
	float sun_az=atan(scene_sun_direction.x,-scene_sun_direction.z)/TAU+.5;
	vec2 uv=vec2(fract(az+SOURCE_SUN_U-sun_az),acos(clamp(dir.y,-1.,1.))/PI);
	vec3 day=textureLod(sky_radiance,uv,0.0).rgb*1.36;
	// Pure-sky source has a synthetic lower panorama; use a diffuse
	// approximate ground hemisphere rather than a false reflected ocean.
	day=mix(day,vec3(.11,.12,.105),smoothstep(.0,.32,-dir.y));
	vec3 overcast=mix(vec3(.42,.47,.51),vec3(.25,.30,.34),smoothstep(0.,1.,dir.y));
	// Separate direct sunlight and diffuse HDR radiance to avoid double
	// counting the measured >72k peak when the scene's sun also exists.
	if(AT_CUBEMAP_PASS){day=min(day,vec3(2.6));}
	COLOR=mix(day,overcast,smoothstep(.15,.95,cloudiness));
}
