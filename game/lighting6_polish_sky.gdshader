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
uniform float photo_scale = 1.0;
uniform vec3 ground_radiance = vec3(.13,.14,.12);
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
	// Horizon-preserving spherical altitude remap. A rigid tilt of
	// a pure-sky HDR source incorrectly exposed its artificial lower
	// hemisphere through the actual driver's windscreen. Preserve
	// the visible world horizon and align the measured disk exactly.
	float h=asin(clamp(direction.y,-1.,1.));
	float hs=asin(clamp(solar_direction.y,-1.,1.));
	float hp=PI*.5-hdr_disk.y*PI;
	float anchor=max(.01,hs);
	float w=h<0.?0.:(h<anchor?smoothstep(0.,anchor,h):1.-smoothstep(anchor,PI*.5,h));
	float mapped_h=clamp(h+(hp-hs)*w,-PI*.5,PI*.5);
	float az=atan(direction.x,-direction.z)/TAU+.5;
	float sun_az=atan(solar_direction.x,-solar_direction.z)/TAU+.5;
	vec2 uv=vec2(fract(az+hdr_disk.x-sun_az),.5-mapped_h/PI);
	float a=uv.y*PI,b=hdr_disk.y*PI;
	float angle=acos(clamp(cos(a)*cos(b)+sin(a)*sin(b)*cos((uv.x-hdr_disk.x)*TAU),-1.,1.));
	vec3 rad=textureLod(sky_radiance,uv,0.).rgb;
	vec3 annulus=(textureLod(sky_radiance,hdr_disk+vec2(.011,0.),0.).rgb+textureLod(sky_radiance,hdr_disk-vec2(.011,0.),0.).rgb+textureLod(sky_radiance,hdr_disk+vec2(0.,.012),0.).rgb+textureLod(sky_radiance,hdr_disk-vec2(0.,.012),0.).rgb)*.25;
	rad=mix(annulus,rad,smoothstep(.031416,.041888,angle));
	// One calibrated source radiance for visible sky and specular /
	// diffuse IBL. Disk removal avoids double-counting the solar beam.
	// Retain the previous measured near-disk HDR cap for IBL only.
	if(cubemap)rad=min(rad,vec3(4.));
	rad*=photo_scale;
	float air=exp(-max(direction.y,0.)*12.);
	rad=mix(rad,vec3(.56,.68,.85)*diffuse_level,.10*air*step(0.,direction.y));
	return mix(rad,ground_radiance,smoothstep(0.,.14,-direction.y));
}
// Relative analytic sky radiance: Rayleigh-like angular term,
// Henyey-Greenstein aerosol forward lobe, path-length haze, diffuse
// ground hemisphere. No SDR backdrop, screen overlay or emissive
// geometry. The direct solar disk is excluded from IBL to avoid double sun.
// Extract cloud optical coverage from the licensed HDR source, not a
// second photographic backdrop. The real source has blue-sky R/B near
// .34-.49 and white-cloud R/B near .75-.90. This world-anchored mask
// preserves natural boundaries and internal cloud density, while the
// current simulated solar direction illuminates them. Remove the source
// sun halo so it cannot produce a second light source in live time.
vec2 cloud_optical(vec3 v){
	if(!photo_available)return vec2(cloud_layer(v),.90);
	float h=asin(clamp(v.y,-1.,1.));
	vec2 uv=vec2(fract(atan(v.x,-v.z)/TAU+.5+.12),.5-h/PI);
	vec3 r=textureLod(sky_radiance,uv,0.).rgb;
	float angle=acos(clamp(cos(uv.y*PI)*cos(hdr_disk.y*PI)+sin(uv.y*PI)*sin(hdr_disk.y*PI)*cos((uv.x-hdr_disk.x)*TAU),-1.,1.));
	float mask=smoothstep(.57,.82,r.r/max(r.b,.001))*smoothstep(.012,.10,v.y)*smoothstep(.13,.25,angle);
	float detail=clamp(.65+.37*log2(1.+max(0.,dot(r,vec3(.2126,.7152,.0722)))*2.),.65,1.30);
	if(cloudiness>.10){
		float procedural=cloud_layer(v);
		mask=mix(mask,max(mask,procedural),cloudiness);
		detail=mix(detail,.91,cloudiness);
	}
	return vec2(mask,detail);
}
vec3 light_sky(vec3 v) {
	// Hemisphere shape normalized to the relative diffuse horizontal
	// target: Rayleigh-like scattering, aerosol near the sun and a
	// separate low-altitude twilight path. It is not a grade.
	float h=max(v.y,0.);
	float mu=dot(normalize(v),solar_direction);
	float facing=max(mu,0.);
	float rayleigh=.75*(1.+mu*mu);
	float g=.70;
	float mie=(1.-g*g)/pow(max(.035,1.+g*g-2.*g*mu),1.5);
	float horizon=exp(-h*7.0);
	vec3 zenith=mix(vec3(.33,.56,.99),vec3(.70,.78,.85),cloudiness*.86);
	vec3 horiz=mix(vec3(.76,.88,1.05),vec3(.81,.87,.91),cloudiness);
	vec3 day=mix(zenith,horiz,horizon*.91)*(.87+.16*rayleigh);
	day+=sun_chroma*(mie*.022*(1.-cloudiness)*(.23+.77*horizon));
	// Sunset has directional warm horizon, cooler zenith, and
	// illuminated cloud undersides. The anti-solar sky stays cool.
	vec3 twilight_zenith=vec3(.24,.43,.83);
	vec3 anti=vec3(.43,.58,.86);
	vec3 warm=vec3(2.15,.84,.30);
	vec3 twi=mix(twilight_zenith,mix(anti,warm,pow(facing,.90)*(1.-cloudiness*.70)),exp(-h*4.8));
	twi+=sun_chroma*min(mie,.92)*.135*(1.-cloudiness);
	vec3 rgb=mix(day,twi,twilight)*diffuse_level/0.75;
	vec2 optical=cloud_optical(v);
	float cloud=optical.x;
	vec3 daylight_cloud=mix(vec3(.63,.73,.85),vec3(1.03,1.00,.92),.30+.55*facing);
	vec3 twilight_cloud=mix(vec3(.48,.53,.70),vec3(1.70,.73,.31),pow(facing,1.1));
	vec3 cloudlight=mix(daylight_cloud,twilight_cloud,twilight)*(diffuse_level/.75)*optical.y;
	rgb=mix(rgb,cloudlight,cloud*.86);
	return mix(ground_radiance,rgb,smoothstep(-.14,.055,v.y));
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
