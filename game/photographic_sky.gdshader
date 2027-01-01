shader_type sky;
// CC0 Poly Haven Kloofendal 48d Partly Cloudy (Pure Sky) measured HDR.
// Used in the fixed daytime comparison only. Live time uses analytic
// PhysicalSkyMaterial; these clouds are photographed HDR, not simulated.
uniform sampler2D sky_radiance:filter_linear_mipmap,repeat_enable;
uniform vec3 scene_sun_direction=vec3(-.43,.74,-.51);
uniform float cloudiness=0.;
uniform bool refined_atmosphere=false;
uniform bool physical_study12=false;
uniform bool calibrated_daylight25=false;
uniform float direct_normal25=2.38;
const float SOURCE_SUN_U=.5950;
const vec2 measured_sun25=vec2(1218.5/2048.,239.5/1024.);
// Spherical angular distance in source panorama, not screen space.
float source_disk25(vec2 uv){
	float a=uv.y*PI,b=measured_sun25.y*PI;
	return acos(clamp(cos(a)*cos(b)+sin(a)*sin(b)*cos((uv.x-measured_sun25.x)*TAU),-1.,1.));
}

void sky(){
	vec3 dir=normalize(EYEDIR);
	float az=atan(dir.x,-dir.z)/TAU+.5;
	float sun_az=atan(scene_sun_direction.x,-scene_sun_direction.z)/TAU+.5;
	vec2 uv=vec2(fract(az+SOURCE_SUN_U-sun_az),acos(clamp(dir.y,-1.,1.))/PI);
	vec3 day=textureLod(sky_radiance,uv,0.0).rgb*(physical_study12?1.18:refined_atmosphere?1.50:1.36);
	if(refined_atmosphere){
		// Angular atmospheric depth: diffuse particulate haze towards
		// the horizon and soft sunward scattering, not a 2D screen grade.
		float air=exp(-max(0.,dir.y)*8.5);
		float forward_scatter=pow(max(0.,dot(dir,normalize(scene_sun_direction))),12.);
		vec3 airlight=mix(vec3(.39,.50,.61),vec3(.85,.76,.61),forward_scatter*.72);
		day=mix(day,airlight,(physical_study12?.29:.37)*air*step(0.,dir.y));
	}
	// Pure-sky source has a synthetic lower panorama; use a diffuse
	// approximate ground hemisphere rather than a false reflected ocean.
	day=mix(day,vec3(.11,.12,.105),smoothstep(.0,.32,-dir.y));
	vec3 overcast=mix(vec3(.42,.47,.51),vec3(.25,.30,.34),smoothstep(0.,1.,dir.y));
	// Separate direct sunlight and diffuse HDR radiance to avoid double
	// counting the measured >72k peak when the scene's sun also exists.
	if(AT_CUBEMAP_PASS){
		if(calibrated_daylight25){
			// Remove measured direct disk from reflected/diffuse light to
			// prevent double counting with the existing directional sun.
			// Preserve the HDR diffuse sky, capped only at the residual
			// highlight percentile. 2-degree disk irradiance is measured,
			// not guessed from a tone-mapped screenshot.
			vec3 radiance=textureLod(sky_radiance,uv,0.0).rgb;
			float angle=source_disk25(uv);
			vec3 annulus=(textureLod(sky_radiance,measured_sun25+vec2(.011,0.),0.).rgb+textureLod(sky_radiance,measured_sun25-vec2(.011,0.),0.).rgb+textureLod(sky_radiance,measured_sun25+vec2(0.,.012),0.).rgb+textureLod(sky_radiance,measured_sun25-vec2(0.,.012),0.).rgb)*.25;
			radiance=mix(annulus,radiance,smoothstep(.031416,.041888,angle));
			radiance=min(radiance,vec3(4.));
			radiance=mix(radiance,vec3(.11,.12,.105),smoothstep(.0,.32,-dir.y));
			day=radiance*(direct_normal25/1.42521964);
		}else{day=min(day,vec3(physical_study12?1.85:refined_atmosphere?2.36:2.6));}
	}
	COLOR=mix(day,overcast,smoothstep(.15,.95,cloudiness));
}
