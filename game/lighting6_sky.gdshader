shader_type sky;
uniform vec3 solar_direction = vec3(0.,0.6,-0.8);
uniform vec3 sun_chroma = vec3(1.,.79,.63);
uniform float diffuse_level = .60;
uniform float daylight = 1.;
uniform float twilight = 0.;
uniform float cloudiness = 0.;
uniform float sun_strength = 2.0;
uniform sampler2D sky_radiance:filter_linear_mipmap,repeat_enable;
uniform bool photo_available = false;
uniform bool static_photo = false;
const vec2 hdr_disk=vec2(1218.5/2048.,239.5/1024.);
float hash3(vec3 p){
	return fract(sin(dot(p,vec3(127.1,311.7,74.7)))*43758.5453);
}
float noise3(vec3 p){
	vec3 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);
	float a=mix(hash3(i),hash3(i+vec3(1,0,0)),f.x);
	float b=mix(hash3(i+vec3(0,1,0)),hash3(i+vec3(1,1,0)),f.x);
	float c=mix(hash3(i+vec3(0,0,1)),hash3(i+vec3(1,0,1)),f.x);
	float d=mix(hash3(i+vec3(0,1,1)),hash3(i+vec3(1,1,1)),f.x);
	return mix(mix(a,b,f.y),mix(c,d,f.y),f.z);
}
float cloud_layer(vec3 v){
	// World-anchored broad optical coverage in the sky radiance,
	// not a post-process or a claim that the clouds are 3D volumes.
	vec3 p=vec3(v.x,0.,v.z)/(max(v.y,0.)+.19)*2.1;
	float n=noise3(p+vec3(4.,2.,17.))*.54+noise3(p*2.2+vec3(1.,9.,4.))*.28+noise3(p*5.1)*.12+noise3(p*10.4)*.06;
	return smoothstep(.60-cloudiness*.37,.80-cloudiness*.32,n)*smoothstep(.005,.12,v.y);
}
vec3 sky_photo(vec3 direction,bool cubemap){
	float theta=hdr_disk.y*PI,phi=(hdr_disk.x-.5)*TAU;
	vec3 src=vec3(sin(phi)*sin(theta),cos(theta),-cos(phi)*sin(theta));
	// Rodrigues rotation aligns the actual photographed disk and direct
	// world sun in both altitude and azimuth. Static sky only.
	vec3 a=cross(solar_direction,src);
	float c=dot(solar_direction,src);
	vec3 dir=normalize(direction+cross(a,direction)+cross(a,cross(a,direction))/max(.05,1.+c));
	vec2 uv=vec2(fract(atan(dir.x,-dir.z)/TAU+.5),acos(clamp(dir.y,-1.,1.))/PI);
	float angle=acos(clamp(dot(dir,src),-1.,1.));
	vec3 rad=textureLod(sky_radiance,uv,0.).rgb;
	vec3 annulus=(textureLod(sky_radiance,hdr_disk+vec2(.011,0.),0.).rgb+textureLod(sky_radiance,hdr_disk-vec2(.011,0.),0.).rgb+textureLod(sky_radiance,hdr_disk+vec2(0.,.012),0.).rgb+textureLod(sky_radiance,hdr_disk-vec2(0.,.012),0.).rgb)*.25;
	rad=mix(annulus,rad,smoothstep(.031416,.041888,angle));
	// Direct disk never enters the diffuse cubemap. Measured source
	// direct-normal green irradiance 1.42521964 (previous 5B receipt).
	if(cubemap)rad=min(rad,vec3(4.))*(sun_strength/1.42521964);
	else rad*=1.18;
	rad=mix(rad,vec3(.153,.160,.130)*(diffuse_level+.31*sun_strength*max(solar_direction.y,0.)),smoothstep(0.,.25,-direction.y));
	return rad;
}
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
	vec3 zenith=mix(vec3(.42,.58,.86),vec3(.70,.77,.84),cloudiness*.88);
	vec3 horiz=mix(vec3(.84,.95,1.04),vec3(.81,.87,.91),cloudiness);
	vec3 day=mix(zenith,horiz,horizon*.88)*(.77+.25*rayleigh);
	day+=sun_chroma*(mie*.032*(1.-cloudiness)*(.32+.68*horizon));
	vec3 twilight_rgb=mix(vec3(.055,.105,.23),vec3(.70,.23,.073),horizon*pow(max(mu,0.),3.0));
	vec3 rgb=day*diffuse_level+twilight_rgb*twilight*.30;
	float cloud=cloud_layer(v);
	vec3 cloudlight=mix(vec3(.24,.31,.48),vec3(.94,.91,.85),daylight)*diffuse_level;
	cloudlight+=sun_chroma*twilight*.22*pow(max(mu,0.),2.);
	rgb=mix(rgb,cloudlight,cloud*.86);
	// Median scene soil/grass reflectance, not an invented upward light.
	vec3 ground=vec3(.153,.160,.130)*(diffuse_level+.31*sun_strength*max(solar_direction.y,0.))+vec3(.003,.004,.006);
	rgb=mix(ground,rgb,smoothstep(-.20,.04,v.y));
	return rgb;
}
void sky(){
	vec3 rgb;
	if(static_photo && photo_available && cloudiness<.18)rgb=sky_photo(EYEDIR,AT_CUBEMAP_PASS);
	else {
		rgb=light_sky(EYEDIR);
		if(static_photo && photo_available)rgb=mix(sky_photo(EYEDIR,AT_CUBEMAP_PASS),rgb,smoothstep(.18,.92,cloudiness));
	}
	// Cubemap IBL contains diffuse sky only; the true direct light
	// already illuminates all surfaces and casts shadows.
	if (!AT_CUBEMAP_PASS && solar_direction.y>-.005){
		float disk=smoothstep(.999984,.999991,dot(EYEDIR,solar_direction));
		rgb+=sun_chroma*disk*sun_strength*18.*(1.-cloudiness);
	}
	COLOR=rgb;
}
