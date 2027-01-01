shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Photographed CC0 physical maps with local train UVs and metric world
// projection. No material follows the camera. Original geometry colours
// carry immutable biome and architectural surface identity.
uniform int slice_mode=0;
uniform bool green_meadow=true;
uniform bool natural_toe=true;
uniform bool ecological_ground=true;
uniform bool vertical_finish=true;
uniform bool organic_ground9=false;
uniform bool cab_finish10=false;
uniform bool ground_finish12=false;
uniform bool ground_ambient14=false;
uniform bool natural_verge16=false;
uniform bool civic_finish17=false;
uniform bool platform_finish20=false;
uniform bool platform_finish21=false;
uniform bool platform_finish22=false;
uniform vec2 verge_bounds16=vec2(0.,1.);
uniform sampler2D plastic9_albedo:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D plastic9_normal:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D plastic9_arm:filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D albedo_a:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D normal_a:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D arm_a:filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D albedo_b:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D normal_b:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D arm_b:filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D albedo_c:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D normal_c:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D arm_c:filter_linear_mipmap_anisotropic,repeat_enable;
uniform float scale_a=.5;
uniform float scale_b=.5;
uniform float scale_c=.5;
varying vec3 world_p;
varying vec3 world_n;
varying vec3 object_p;
varying vec3 object_n;
varying vec3 basis_x;
varying vec3 basis_y;
varying vec3 basis_z;
void vertex(){
	object_p=VERTEX;object_n=NORMAL;
	world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	basis_x=normalize(MODEL_NORMAL_MATRIX[0]);basis_y=normalize(MODEL_NORMAL_MATRIX[1]);basis_z=normalize(MODEL_NORMAL_MATRIX[2]);
}
vec3 linear_rgb(vec3 x){return mix(x/12.92,pow(max((x+.055)/1.055,vec3(0.)),vec3(2.4)),step(vec3(.04045),x));}
float lum(vec3 x){return dot(x,vec3(.299,.587,.114));}
float hash2(vec2 p){return fract(sin(dot(mod(p,vec2(8192.)),vec2(127.1,311.7)))*43758.5453);}
float vnoise(vec2 p){vec2 q=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(hash2(q),hash2(q+vec2(1.,0.)),f.x),mix(hash2(q+vec2(0.,1.)),hash2(q+1.),f.x),f.y);}
vec3 triple(sampler2D t,vec3 p,vec3 n,float s){
	if(abs(n.y)>.96){return texture(t,vec2(p.x,-p.z)*s).rgb;}
	vec3 w=pow(abs(n),vec3(5.));w/=max(.0001,w.x+w.y+w.z);
	return texture(t,p.zy*s).rgb*w.x+texture(t,vec2(p.x,-p.z)*s).rgb*w.y+texture(t,p.xy*s).rgb*w.z;
}
// Internally all physical albedo math is linear. Actual native GL source
// color textures are encoded sRGB and need one decode before blending;
// Vulkan source_color samplers already decode them.
vec3 linear_to_srgb21(vec3 x){x=max(x,vec3(0.));return mix(x*12.92,1.055*pow(x,vec3(1./2.4))-.055,step(vec3(.0031308),x));}
vec3 color_sample21(sampler2D t,vec2 uv,bool decode){vec3 rgb=texture(t,uv).rgb;return decode?linear_rgb(rgb):rgb;}
vec3 triple_color21(sampler2D t,vec3 p,vec3 n,float s,bool decode){
	if(abs(n.y)>.96){return color_sample21(t,vec2(p.x,-p.z)*s,decode);}
	vec3 w=pow(abs(n),vec3(5.));w/=max(.0001,w.x+w.y+w.z);
	return color_sample21(t,p.zy*s,decode)*w.x+color_sample21(t,vec2(p.x,-p.z)*s,decode)*w.y+color_sample21(t,p.xy*s,decode)*w.z;
}
vec3 trinormal(sampler2D t,vec3 p,vec3 n,float s){
	vec3 w=pow(abs(n),vec3(5.));w/=max(.0001,w.x+w.y+w.z);
	vec3 y=texture(t,vec2(p.x,-p.z)*s).rgb*2.-1.;
	vec3 ny=vec3(y.x,y.z*sign(n.y),-y.y*sign(n.y));
	if(abs(n.y)>.96){return normalize(ny);}
	vec3 x=texture(t,p.zy*s).rgb*2.-1.;vec3 z=texture(t,p.xy*s).rgb*2.-1.;
	return normalize(vec3(x.z*sign(n.x),x.y,-x.x*sign(n.x))*w.x+ny*w.y+vec3(z.x*sign(n.z),z.y,z.z*sign(n.z))*w.z);
}
vec3 tint_ratio(vec3 rgb){return clamp(rgb/max(.065,lum(rgb)),vec3(.50),vec3(1.9));}
vec3 relative_map(vec3 base,vec3 tex,float amount,float mean){
	return base*mix(1.,clamp(lum(tex)/mean,.44,1.75),amount);
}
void fragment(){
	bool polished_mask22=false;
	bool decode_color21=platform_finish21&&OUTPUT_IS_SRGB;
	vec3 c=COLOR.rgb;vec3 base=linear_rgb(c);float l=lum(c);float sat=max(c.r,max(c.g,c.b))-min(c.r,min(c.g,c.b));
	vec3 n=normalize(world_n);
	bool local_coords=slice_mode==4||slice_mode==5||slice_mode==22||slice_mode==23;
	vec3 p=local_coords?object_p:world_p;
	float verge_weight16=natural_verge16?1.-smoothstep(verge_bounds16.x,verge_bounds16.y,p.x):0.;
	vec3 nn=local_coords?normalize(object_n):n;
	vec3 bump=nn;
	vec3 albedo=base;
	vec3 arm=vec3(1.,.86,0.);
	float strength=0.,rough=.86,metal=0.,coat=0.,coat_rough=.20,ao=1.;
	float micro=vnoise(p.xz*1.13),macro=vnoise(p.xz*.096)*.60+vnoise(p.xz*.043)*.40;
	if(slice_mode==0){
		// Real measured green lawn, leafy soil and darker forest-floor maps
		// in physical metric projection. Keep the prior dry soil A/B preset.
		float green=smoothstep(-.025,.092,c.g-c.r);
		float forest=(1.-smoothstep(.285,.55,l))*(.48+.38*macro);
		float weeds=smoothstep(.29,.72,macro)*.63;
		float soil=clamp(forest+(.36-.32*green)*weeds,0.,.76);
		vec3 a=triple_color21(albedo_a,p,nn,scale_a,decode_color21),b=triple_color21(albedo_b,p,nn,scale_b,decode_color21),d=triple_color21(albedo_c,p,nn,scale_c,decode_color21);
		if(ground_finish12){
			// A shared physical mixture, not a colour-painted shadow.
			// Meter-scale leaf litter, healthy lawn, worn soil and smaller
			// moisture pockets retain their own measured diffuse/ARM maps.
			vec2 warp=vec2(vnoise(p.xz*.19),vnoise(p.xz*.22+vec2(8.7,12.1)))*3.1;
			vec2 q=p.xz+warp;
			float patch=vnoise(q*.22)*.58+vnoise(q*.071)*.30+vnoise(q*.71)*.12;
			float worn=smoothstep(.56,.83,patch);
			float grass=clamp(.89+.11*green-.47*worn-.71*forest,.13,.985);
			float litter=clamp(forest*.81+.29*worn*(.4+.6*(1.-green)),.0,.90);
			if(natural_verge16&&verge_weight16>0.){
				// Actual biome pigment from the shared relief/planting
				// generator distinguishes lush grass, exposed earth and
				// damp litter instead of a uniform olive lawn.
				grass=mix(grass,clamp(.24+.78*green-.48*worn-.48*forest,.12,.985),verge_weight16);
				litter=mix(litter,clamp(forest*.65+.36*worn*(1.-green),.0,.82),verge_weight16);
			}
			vec3 field=mix(mix(a,b,grass),d,litter);
			vec3 avg=mix(mix(vec3(.31948,.23603,.10597),vec3(.12623,.16092,.03455),grass),vec3(.15185,.10909,.06325),litter);
			float footprint=max(length(dFdx(p.xz)),length(dFdy(p.xz)));
			float resolved=1.-smoothstep(.028,.16,footprint);
			float damp=smoothstep(.42,.82,vnoise(q*.31+vec2(21.3,1.4)));
			albedo=mix(avg,field,.35+.65*resolved)*mix(vec3(1.),tint_ratio(base),.16)*(1.-.19*damp);
			arm=mix(mix(triple(arm_a,p,nn,scale_a),triple(arm_b,p,nn,scale_b),grass),triple(arm_c,p,nn,scale_c),litter);
			bump=normalize(mix(mix(trinormal(normal_a,p,nn,scale_a),trinormal(normal_b,p,nn,scale_b),grass),trinormal(normal_c,p,nn,scale_c),litter));
			strength=mix(.16,.91,resolved);
			rough=mix(.90,clamp(arm.g*(1.-.17*damp),.65,.99),resolved);
			ao=mix(1.,clamp(arm.r,.40,1.),resolved);
			if(natural_verge16&&verge_weight16>0.){
				float moisture=smoothstep(.33,.79,vnoise(q*.16+vec2(8.7,3.8))*.72+vnoise(q*.54)*.28);
				albedo*=mix(vec3(1.),mix(.96,.69,moisture*(1.-grass*.46))*mix(vec3(1.),tint_ratio(base),.28),verge_weight16);
				rough=mix(rough,clamp(rough*(1.-.22*moisture*(1.-grass*.52)),.56,.99),verge_weight16);
				strength=mix(strength,mix(.19,.97,resolved),verge_weight16);ao=mix(ao,mix(1.,clamp(arm.r,.32,1.),resolved),verge_weight16);
			}
		}else if(green_meadow){
			float healthy=clamp((.68+.26*green+.12*sin(macro*3.1416))*(1.-forest*.86),.11,.96);
			float leaf_soil=clamp(forest*.81+(1.-green)*weeds*.28,0.,.88);
			if(ecological_ground){
				// Match darker naturally damp grass / forest floor. The
				// pigment, normal and roughness weights remain the same.
				healthy=clamp((.59+.40*green+.06*sin(macro*3.1416))*(1.-forest*.67),.11,.985);
				leaf_soil=clamp(forest*.72+(1.-green)*weeds*.25,0.,.87);
			}
			if(organic_ground9){
                // Warped, meter-scale moisture/mown/leaf-litter patches,
                // using identical mixture for colour, roughness and normal.
                vec2 warp=vec2(vnoise(p.xz*.19),vnoise(p.xz*.22+vec2(8.7,12.1)))*3.1;
                float patch=vnoise((p.xz+warp)*.27)*.62+vnoise((p.xz+warp)*.081)*.38;
                float worn=smoothstep(.57,.84,patch);
                float moss=smoothstep(.21,.56,patch);
                healthy=clamp(healthy*(.82+.18*moss)-.19*worn, .12,.98);
                leaf_soil=clamp(leaf_soil+.28*worn*(.58+.42*(1.-green)),0.,.9);
            }
            vec3 field=mix(mix(a,b,healthy),d,leaf_soil);
			// Source-measured linear mean, filtered by the projected texture
			// footprint. Fade subpixel microtexture (especially its normal)
			// before regular far-field tile alias becomes visible.
			vec3 field_mean=mix(mix(vec3(.31948,.23603,.10597),vec3(.12623,.16092,.03455),healthy),vec3(.15185,.10909,.06325),leaf_soil);
			float footprint=max(length(dFdx(p.xz)),length(dFdy(p.xz)));
			float resolved=1.-smoothstep(.030,.145,footprint);
			albedo=mix(field_mean,field,.28+.72*resolved)*mix(vec3(1.),tint_ratio(base),.28)*(.78+.36*macro);
			if(organic_ground9){
				float patch=vnoise(p.xz*.215+vnoise(p.xz*.061)*2.1);
				albedo*=mix(vec3(.78,.88,.79),vec3(.98,.96,.83),patch)*(.88+.21*macro);
			}
			if(ecological_ground){
				// Modest per-biome diffuse reflectance, not camera/post grade.
				albedo*=mix(vec3(.91,.92,.89),vec3(.69,.84,.65),green*(1.-leaf_soil))*(.95-.17*forest);
			}
			// Texture roughness and normal weights follow exactly the same
			// physical mixture as colour rather than a green overlay.
			arm=mix(mix(triple(arm_a,p,nn,scale_a),triple(arm_b,p,nn,scale_b),healthy),triple(arm_c,p,nn,scale_c),leaf_soil);
			bump=normalize(mix(mix(trinormal(normal_a,p,nn,scale_a),trinormal(normal_b,p,nn,scale_b),healthy),trinormal(normal_c,p,nn,scale_c),leaf_soil));
			strength=mix(.14,.84,resolved);rough=mix(.89,clamp(arm.g*.99,.69,1.),resolved);ao=mix(1.,arm.r*.95,resolved);
		}else{
			vec3 ground=mix(mix(a,b,weeds),d,soil);
			albedo=mix(base*.47,ground*tint_ratio(base)*(.49+.24*green),.80)*(.62+.48*macro);
			albedo*=mix(1.,.52,soil*soil);
			arm=mix(mix(triple(arm_a,p,nn,scale_a),triple(arm_b,p,nn,scale_b),weeds),triple(arm_c,p,nn,scale_c),soil);
			bump=normalize(mix(mix(trinormal(normal_a,p,nn,scale_a),trinormal(normal_b,p,nn,scale_b),weeds),trinormal(normal_c,p,nn,scale_c),soil));
			strength=.62;rough=clamp(arm.g*.99,.70,1.);ao=arm.r*.94;
		}

	}else if(slice_mode==1){
		// Camera-independent gravel grain at surveyed photograph scale;
		// pockets of packed earth explain the coherent grey-brown bed.
		float dirt=smoothstep(.36,.79,macro)*.42;
		if(natural_toe){dirt=smoothstep(.44,.82,macro)*.17;}
		vec3 t=mix(triple_color21(albedo_a,p,nn,scale_a,decode_color21),triple_color21(albedo_b,p,nn,scale_b,decode_color21),dirt);
		albedo=mix(base*.43,t*tint_ratio(base)*.42,.84)*(.71+.31*micro);
		arm=mix(triple(arm_a,p,nn,scale_a),triple(arm_b,p,nn,scale_b),dirt);
		bump=normalize(mix(trinormal(normal_a,p,nn,scale_a),trinormal(normal_b,p,nn,scale_b),dirt));
		strength=.72;rough=clamp(arm.g,.76,1.);ao=arm.r*.94;
		if(natural_toe){
			// Vertex biome wins only on the physical shoulder apron. Real
			// projected gravel, leaf litter and dirt normal/ARM crossfade.
			float soil_toe=smoothstep(-.008,.071,c.g-c.r);
			vec3 soil_map=triple_color21(albedo_c,p,nn,scale_c,decode_color21);
			vec3 soil_color=soil_map*tint_ratio(base)*(.38+.15*macro);
			// The new direct scan is already dark angular gravel. Use its
			// measured diffuse contrast without washing to the lighter bed.
			vec3 dark_gravel=mix(t*mix(vec3(1.),tint_ratio(base),.32),base*.40,.12)*(.86+.21*micro);
			albedo=mix(dark_gravel,soil_color,soil_toe*.92);strength=.88;
			arm=mix(arm,triple(arm_c,p,nn,scale_c),soil_toe);
			bump=normalize(mix(bump,trinormal(normal_c,p,nn,scale_c),soil_toe));
			rough=clamp(arm.g*.99,.70,1.);ao=arm.r*.93;
		}
		if(ground_finish12){
			// Same actual lawn/soil source and meter coordinates as
			// neighboring land. The exposed bed has independent gravel
			// normals; the toe smoothly becomes a grass-earth surface,
			// rather than a hard dark ribbon ending against a pale plane.
			float toe=smoothstep(-.008,.071,c.g-c.r);
			vec2 warp=vec2(vnoise(p.xz*.19),vnoise(p.xz*.22+vec2(8.7,12.1)))*3.1;
			vec2 q=p.xz+warp;
			float patch=vnoise(q*.22)*.58+vnoise(q*.071)*.30+vnoise(q*.71)*.12;
			float worn=smoothstep(.56,.83,patch);
			float grass=clamp(.89-.42*worn,.45,.985);
			float damp=smoothstep(.42,.82,vnoise(q*.31+vec2(21.3,1.4)));
			vec3 gravel=triple_color21(albedo_a,p,nn,scale_a,decode_color21);
			vec3 earth=triple_color21(albedo_c,p,nn,scale_c,decode_color21);
			vec3 lawn=triple_color21(albedo_b,p,nn,scale_b,decode_color21);
			float mixed_soil=.05+.13*smoothstep(.47,.80,macro);
			float edge=smoothstep(.02,.98,toe);
			vec3 clean=mix(gravel,earth,mixed_soil);
			vec3 verge=mix(earth,lawn,grass);
			albedo=mix(clean,verge,edge)*(1.-.19*damp);
			vec3 garm=mix(triple(arm_a,p,nn,scale_a),triple(arm_c,p,nn,scale_c),mixed_soil);
			vec3 varm=mix(triple(arm_c,p,nn,scale_c),triple(arm_b,p,nn,scale_b),grass);
			arm=mix(garm,varm,edge);
			vec3 gn=normalize(mix(trinormal(normal_a,p,nn,scale_a),trinormal(normal_c,p,nn,scale_c),mixed_soil));
			vec3 vn=normalize(mix(trinormal(normal_c,p,nn,scale_c),trinormal(normal_b,p,nn,scale_b),grass));
			bump=normalize(mix(gn,vn,edge));
			rough=clamp(arm.g*(1.-.17*damp),.65,.99);
			strength=.92;ao=clamp(arm.r,.40,1.);
			if(natural_verge16&&verge_weight16>0.){
				// Damp crushed stone pores and a broken earthy toe. The
				// existing full rail bed remains; only its material
				// mixture and separately generated shoulder change.
				float wet=smoothstep(.39,.84,vnoise(q*.37+vec2(3.2,9.3)));
				albedo*=mix(1.,mix(1.,.73,wet*(.66+.34*edge)),verge_weight16);
				rough=mix(rough,clamp(rough*(1.-.19*wet),.60,.99),verge_weight16);
				strength=mix(strength,.97,verge_weight16);ao=mix(ao,clamp(arm.r,.32,1.),verge_weight16);
			}
		}
	}else if(slice_mode==2){
		if(c.g>c.r*1.04&&c.g>c.b*1.13&&sat>.09){
			vec3 t=triple_color21(albedo_c,p,nn,scale_c,decode_color21);
			albedo=mix(base*.60,t*tint_ratio(base)*.54,.72)*(.76+.30*macro);
			arm=triple(arm_c,p,nn,scale_c);bump=trinormal(normal_c,p,nn,scale_c);strength=.53;rough=.91;ao=arm.r;
		}else if(l<.55&&sat<.18){
			vec3 t=triple_color21(albedo_a,p,nn,scale_a,decode_color21);
			albedo=mix(base*.66,t*.78,.73)*(.87+.25*macro);
			arm=triple(arm_a,p,nn,scale_a);bump=trinormal(normal_a,p,nn,scale_a);strength=.40;rough=clamp(arm.g,.61,.96);ao=arm.r;
		}else if(l<.86&&sat<.24){
			albedo=relative_map(base,triple_color21(albedo_b,p,nn,scale_b,decode_color21),.62,.28)*.88;
			arm=triple(arm_b,p,nn,scale_b);bump=trinormal(normal_b,p,nn,scale_b);strength=.48;rough=clamp(arm.g,.64,.98);ao=arm.r;
            if(organic_ground9){
                // Uneven mineral paving and subtle physically roughness-
                // distinct wear on existing pavement; no reflected image
                // pasted onto the ground. Keep the actual warning strips.
                float damp=smoothstep(.57,.84,vnoise(p.xz*.19+vec2(2.1,8.7)));
                float wear=vnoise(p.xz*.77)*.62+vnoise(p.xz*.09)*.38;
                albedo*=mix(.80,1.025,wear)*(1.-.11*damp);
                rough=mix(rough,.54,damp*.51);strength=.66;
                ao=clamp(arm.r*.91,.42,1.);
            }
		}else{albedo=base*.88;rough=.71;}
	}else if(slice_mode==3||slice_mode==7){
		bool horiz=abs(nn.y)>.78;
		bool glass=l<.55&&c.b>c.r*1.10&&c.g>c.r*1.07;
		bool brick=slice_mode==3&&c.r>c.g*1.13&&c.r>c.b*1.19&&l>.32&&l<.72;
		if(horiz&&slice_mode==7&&object_p.y<.85&&c.g>c.r*1.06){
			albedo=mix(base*.62,triple_color21(albedo_c,p,nn,scale_c,decode_color21)*tint_ratio(base)*.60,.78)*(.76+.33*macro);
			arm=triple(arm_c,p,nn,scale_c);bump=trinormal(normal_c,p,nn,scale_c);strength=.44;rough=.92;ao=arm.r;
		}else if(horiz&&object_p.y<1.6){
			vec3 t=triple_color21(albedo_c,p,nn,scale_c,decode_color21);
			if(slice_mode==7){t=triple_color21(albedo_b,p,nn,scale_b,decode_color21);}
			albedo=relative_map(base,t,.58,.28)*.85;
			rough=.84;
		}else if(glass){
			// Actual opaque recessed glazed panes reflect the scene. The
			// darker base is not a painted bright flat wall.
			albedo=base*.37;rough=.14+.15*macro;metal=.10;coat=.64;
		}else if(brick&&!horiz){
			vec3 t=triple_color21(albedo_b,p,nn,scale_b,decode_color21);
			albedo=mix(base*.83,t*tint_ratio(base)*.88,.75);
			arm=triple(arm_b,p,nn,scale_b);bump=trinormal(normal_b,p,nn,scale_b);strength=.63;rough=clamp(arm.g,.62,1.);ao=arm.r;
		}else if(!horiz&&l>.37&&l<.94){
			vec3 t=triple_color21(albedo_a,p,nn,scale_a,decode_color21);
			albedo=relative_map(base,t,.60,.14)*(.86+.10*macro);
			arm=triple(arm_a,p,nn,scale_a);bump=trinormal(normal_a,p,nn,scale_a);strength=.35;rough=clamp(arm.g,.55,.95);ao=arm.r;
			// Weathering gradients at plinths, parapets and window reveals.
			albedo*=mix(.72,1.,smoothstep(.25,2.4,object_p.y));
		}else{rough=.78;albedo*=.92;}
	}else if(slice_mode==4){
		// Painted metal, glass-like windows, rubber and chassis. Bulk paint is
		// dielectric clear-coated, never a metallic-colour car shell.
		bool paint=l>.61||sat>.26;
		bool tinted=l<.37&&c.b>c.r*1.14&&c.g>c.r*1.09;
		rough=paint?.23+.07*micro:tinted?.16:.53;
		metal=paint?.035:tinted?.05:(sat<.12&&l>.30?.78:.10);
		coat=paint?.78:tinted?.50:.12;
		albedo=base*(paint?.94:tinted?.42:.85);
		if(object_p.y<1.55){albedo*=.64+.24*macro;rough=max(.55,rough);coat*=.25;}
		if(vertical_finish){
			// The actual local car shell receives a restrained clear enamel
			// finish over the photographed physical substrate; no world-locked
			// paint or giant scratches. Preserve authored livery pigment.
			vec3 substrate=triple(arm_a,p,nn,5.0);
			float lower=1.-smoothstep(.88,1.83,object_p.y);
			float weather=lower*(.38+.62*vnoise(p.xz*2.7));
			if(paint){
				albedo=base*(.91+.045*macro)*mix(1.,.55,weather);
				rough=clamp(.17+.16*substrate.g+.25*weather,.15,.65);
				metal=.025;coat=.83-.58*weather;coat_rough=.13+.13*weather;
				bump=trinormal(normal_a,p,nn,5.0);strength=.027+.045*weather;
				ao=mix(1.,substrate.r,.20*weather);
			}else if(!tinted){
				albedo=base*(.77+.13*macro)*mix(1.,.64,weather);
				rough=clamp(.30+.36*substrate.g+.20*weather,.35,.92);
				coat=.10*(1.-weather);strength=.12;
				bump=trinormal(normal_a,p,nn,scale_a);ao=mix(1.,substrate.r,.40);
			}
		}
	}else if(slice_mode==22||slice_mode==23){
		// Different actual surface families carried by the opaque shell
		// geometry, not a luminance heuristic. The authored CC0 molded
		// polymer microtexture supplies a restrained enamel orange peel
		// approximation. Dirt is derived from the bundled real soil scan.
		float tag=COLOR.a;
		float h=slice_mode==23?p.y+2.795:p.y;
		bool enamel=tag>.91;
		bool hood=tag>.74&&tag<.90;
		bool alloy=tag>.56&&tag<.73;
		bool gasket=tag>.38&&tag<.55;
		bool roof=tag<.22;
		float along=p.z;
		float streak=pow(vnoise(vec2(along*6.2+p.x*.78,h*.37)),3.);
		float lower=1.-smoothstep(1.63,2.53,h);
		float grime=clamp(lower*(.20+.40*macro+.39*streak)+.11*streak+.08*smoothstep(3.93,4.64,h),0.,.77);
		if(slice_mode==23&&object_p.x<0.)grime*=.13;
		vec3 coatgrain=triple_color21(albedo_a,p,nn,scale_a,decode_color21), dust=triple_color21(albedo_c,p,nn,scale_c,decode_color21);
		vec3 dusttone=mix(vec3(lum(dust)),dust,.32)*.63;
		vec3 scan=triple(arm_a,p,nn,scale_a);
		vec3 dusty=triple(arm_c,p,nn,scale_c);
		arm=mix(scan,dusty,grime);
		if(enamel||hood){
			// Dielectric lacquer on metal/composite substrate; the paint
			// itself is not a metallic shader. Dust breaks reflections where
			// deposited and produces corresponding physical roughness.
			float micro_lum=clamp(lum(coatgrain)/.21019,.93,1.07);
			vec3 clean=base*(hood?.90:.80)*micro_lum;
			albedo=mix(clean,dusttone,grime*(hood?.22:.41));
			metal=.015;rough=clamp((hood?.18:.23)+.09*(scan.g-.5)+.39*grime,.14,.67);
			coat=(hood?.91:.86)*(1.-.85*grime);coat_rough=.115+.29*grime;
			strength=.055+.13*grime;
			bump=normalize(mix(trinormal(normal_a,p,nn,scale_a),trinormal(normal_c,p,nn,scale_c),grime*.36));
			ao=mix(1.,dusty.r,.21*grime);
			if(platform_finish20){
				// Lacquer is a coherent dielectric film, not a fully dull
				// grey base. Preserve exact original livery and scanned
				// surface relief, but resolve physical microtexture in
				// footprint and keep clean upper-panel highlights.
				float footprint=max(length(dFdx(p)),length(dFdy(p)));
				float fine=1.-smoothstep(.007,.062,footprint);
				float deposit=clamp(grime*.72,0.,.70);
				vec3 pigment=c;
				// Existing fictional red/orange regions only: the exact
				// manufacturer's serial 3.0 photo shows vivid red
				// composite lacquer, not the previous burgundy shade.
				if(enamel&&c.r>.65&&c.g<.43&&c.b<.31&&c.r>1.6*c.g){
					pigment=mix(c,vec3(min(.985,c.r+.10),min(.45,c.g+.027),max(.055,c.b*.80)),.78);
				}
				vec3 paint_color=linear_rgb(pigment)*(hood?.88:.90)*mix(1.,micro_lum,.60+.40*fine);
				albedo=mix(paint_color,dusttone,deposit*(hood?.16:.36));
				rough=clamp((hood?.115:.185)+.08*(scan.g-.5)+.46*deposit,.08,.68);
				coat=(hood?.96:.92)*(1.-.77*deposit);
				coat_rough=.066+.32*deposit+.036*(1.-fine);
				strength=(.045+.15*deposit)*(.22+.78*fine);
				if(platform_finish22&&hood){
					// The actual black front panel is polished composite,
					// not painted matte rubber. Preserve dark pigment and
					// let the real all-face environment/physical lights
					// yield the clear highlight. No emissive or exposure.
					polished_mask22=true;
					rough=clamp(.072+.064*(scan.g-.5)+.37*deposit,.058,.58);
					coat=.96*(1.-.77*deposit);coat_rough=.044+.29*deposit+.030*(1.-fine);
					strength=(.023+.10*deposit)*(.28+.72*fine);
				}
			}
		}else if(alloy){
			albedo=mix(base*.70,dusttone,grime*.35);
			metal=.84*(1.-grime*.55);rough=.25+.42*grime+.12*scan.g;
			coat=.08*(1.-grime);strength=.045+.095*grime;
			bump=trinormal(normal_a,p,nn,scale_a);ao=mix(1.,dusty.r,.24*grime);
		}else if(gasket){
			albedo=mix(base*.72,dusttone,grime*.22);
			metal=0.;rough=.71+.20*scan.g;coat=.035;
			bump=trinormal(normal_b,p,nn,scale_b);strength=.11;ao=mix(1.,scan.r,.35);
		}else{
			float soil=roof?.27+.29*grime:.38+.42*grime;
			if(slice_mode==23)soil*=.21;
			albedo=mix(base*.73,dusttone,soil);
			metal=roof?.07:.32*(1.-grime);rough=clamp(.43+.25*scan.g+.32*grime,.43,.98);
			coat=roof?.24:.08;coat_rough=.26+.14*grime;
			bump=normalize(mix(trinormal(normal_b,p,nn,scale_b),trinormal(normal_c,p,nn,scale_c),soil*.64));strength=.10+.24*soil;
			ao=mix(1.,dusty.r,.40*soil);
		}
	}else if(slice_mode==5){
		// Real upholstery/floor textures follow the railcar, not the world.
		bool floor_tag=COLOR.a>.95&&COLOR.a<.975;
		bool seat=COLOR.a>.915&&COLOR.a<.927;
		bool headrest=COLOR.a>.902&&COLOR.a<.915;
		bool panel=l<.29&&c.g>c.r*1.12;
		if(cab_finish10 && COLOR.a>.825 && COLOR.a<.90){
            float tag=COLOR.a;
            if(tag<.84){
                // Dielectric protective finish on real brushed appearance.
                float grain=vnoise(vec2(p.x*185.+p.z*31.,p.y*6.));
                albedo=base*(.78+.22*grain);metal=.79;rough=.29+.13*grain;coat=.10;strength=.045;
            }else if(tag<.85){
                albedo=base*.83;rough=.86;metal=0.;
                bump=trinormal(plastic9_normal,p,nn,8.0);strength=.11;
            }else if(tag<.86){
                vec3 t=triple_color21(plastic9_albedo,p,nn,5.1,decode_color21);vec3 surf=triple(plastic9_arm,p,nn,5.1);
                albedo=relative_map(base,t,.72,.20937)*1.12;rough=tag>.854?.29+.20*surf.g:.36+.31*surf.g;coat=tag>.854?.32:.12;coat_rough=tag>.854?.16:.25;
                bump=trinormal(plastic9_normal,p,nn,5.1);strength=.43;
            }else if(tag<.87){
                albedo=base*.92;rough=.21;coat=.74;coat_rough=.10;
            }else if(tag<.885){
                albedo=base;rough=.25;coat=.28;EMISSION=base*.24;
            }else{
                vec3 t=triple_color21(plastic9_albedo,p,nn,3.1,decode_color21);
                albedo=relative_map(base,t,.35,.20937);rough=.57;coat=.08;
                bump=trinormal(plastic9_normal,p,nn,3.1);strength=.20;
            }
        }else if(floor_tag){
			vec3 t=triple_color21(albedo_b,p,nn,scale_b,decode_color21);
			float grain=hash2(floor(p.xz*360.));
			float fade=1.-smoothstep(.05,.70,max(length(dFdx(p.xz*360.)),length(dFdy(p.xz*360.))));
			albedo=relative_map(base,t,.45,.054)*(.83+fade*.22*(grain-.5));
			arm=triple(arm_b,p,nn,scale_b);bump=trinormal(normal_b,p,nn,scale_b);rough=.84;strength=.40;ao=arm.r;
		}else if(seat){
			vec3 t=triple_color21(albedo_a,p,nn,scale_a,decode_color21);
			float weave=.93+.07*sin(p.y*220.+sin(p.x*62.)*1.6);
			albedo=relative_map(base,t,.49,.14)*.92*weave;
			arm=triple(arm_a,p,nn,scale_a);bump=trinormal(normal_a,p,nn,scale_a);rough=.84;strength=.25;ao=arm.r;
		}else if(headrest){
			albedo=base*.93;rough=.43;coat=.28;
		}else if(l>.78&&object_p.y>3.88&&nn.y<-.45&&sat<.16){
			albedo=base*.92;rough=.38;EMISSION=vec3(.68,.75,.73)*.50;
		}else if(organic_ground9 && ((l<.39 && sat<.20) || (l>.68 && l<.80 && sat<.18 && object_p.y>2.21))){
            // Gray stippled molded polymer (the licensed procedural
            // Plastic018A source), not concrete on the actual desk.
            // Source color mean measured; preserve authored railcar dye.
            vec3 t=triple_color21(plastic9_albedo,p,nn,4.2,decode_color21);
            vec3 surface=triple(plastic9_arm,p,nn,4.2);
            albedo=relative_map(base,t,.73,.20937)*(l<.39?1.12:.94);
            bump=trinormal(plastic9_normal,p,nn,4.2);
            strength=l<.39?.43:.22;
            rough=clamp(.39+.38*surface.g,.46,.82);
            coat=.10;metal=0.;ao=1.;
        }else if(panel){
			vec3 t=triple_color21(albedo_c,p,nn,scale_c*2.7,decode_color21);
			albedo=relative_map(base,t,.24,.14)*.76;
			arm=triple(arm_c,p,nn,scale_c*2.7);bump=trinormal(normal_c,p,nn,scale_c*2.7);rough=.43+.19*arm.g;coat=.12;strength=.19;ao=arm.r;
		}
		else{rough=.58;metal=sat<.10&&l>.43&&l<.68?.22:.02;albedo=base*.92;}
	}else if(slice_mode==8){
		// Exact colour tags from the game's generic visual profiles only.
		// This is artwork, not a reconstruction of operational equipment.
		bool railhead=distance(c,vec3(.498,.557,.576))<.035;
		bool railweb=distance(c,vec3(.408,.459,.470))<.028;
		if(railhead){
			albedo=base*(nn.y>.86?.92:.43);rough=nn.y>.86?.19:.45;metal=.96;coat=.13;
		}else if(railweb){
			albedo=mix(base*.53,vec3(.102,.058,.031),.65)*(.81+.34*micro);rough=.75;metal=.49;
		}else{albedo=base*.85;rough=.79;metal=sat<.075&&l>.30&&l<.52?.24:.01;}
	}else if(slice_mode==9){
		albedo=relative_map(base,triple_color21(albedo_a,p,nn,scale_a,decode_color21),.61,.14)*(.78+.15*macro);
		arm=triple(arm_a,p,nn,scale_a);bump=trinormal(normal_a,p,nn,scale_a);strength=.39;rough=.91;ao=arm.r;
	}else if(slice_mode==14){
		// Thin painted roof sheets and folds, no polished rail-head finish.
		// Analytic low-contrast local seam colour is footprint filtered.
		float phase=fract((object_p.x+2.20)/.40);
		float seam_dist=min(phase,1.-phase)*.40;
		float sw=max(.001,fwidth(object_p.x));
		float seam=(1.-smoothstep(.010,.010+sw,seam_dist))*(1.-smoothstep(.018,.064,sw));
		albedo=base*(.88+.12*micro)*(1.-.036*seam);rough=.66+.05*seam;metal=.24;coat=.10;
	}else if(slice_mode==15){
		// Broad dark standing-seam roof, distinct composite fascia and
		// smooth pale soffit. Physically photographed metal/normal/ARM,
		// no moire-inducing extruded subpixel ribs in distant geometry.
		bool pale=l>.57;
		vec3 t=triple_color21(albedo_a,p,nn,scale_a,decode_color21);
		vec3 a=triple(arm_a,p,nn,scale_a);
		float foot=max(.0001,fwidth(object_p.z));
		float phase=fract(object_p.z/.93),dist=min(phase,1.-phase)*.93;
		float seam=(1.-smoothstep(.007,.007+foot,dist))*(1.-smoothstep(.021,.060,foot));
		albedo=relative_map(base,t,pale?.16:.36,.118)*(.90+.10*macro)*(1.-.065*seam);
		if(pale){rough=.73;metal=.02;strength=.12;ao=.89+.11*a.r;}
		else{rough=clamp(.42+.30*a.g,.37,.79);metal=.34;coat=.12;strength=.26;ao=a.r;}
		bump=trinormal(normal_a,p,nn,scale_a);
	}else if(slice_mode==16){
		// Mineral plinth, full public terrazzo / concrete slab, distinct
		// paving texture and real roughness/normal at street scale.
		bool horizontal=abs(nn.y)>.73;bool pale=l>.56;
		vec3 t=horizontal?triple_color21(albedo_b,p,nn,scale_b,decode_color21):triple_color21(albedo_a,p,nn,scale_a,decode_color21);
		arm=horizontal?triple(arm_b,p,nn,scale_b):triple(arm_a,p,nn,scale_a);
		bump=horizontal?trinormal(normal_b,p,nn,scale_b):trinormal(normal_a,p,nn,scale_a);
		albedo=relative_map(base,t,.74,horizontal?.28:.22)*(.87+.16*macro);rough=clamp(.16+arm.g*.81,.60,1.);strength=pale?.29:.48;ao=arm.r;
		if(!horizontal){albedo*=mix(.68,1.,smoothstep(.05,.70,object_p.y));}
		if(civic_finish17){
			// Real mineral slabs are neither uniformly pale nor glossy.
			float moisture=smoothstep(.42,.79,.64*vnoise(p.xz*.19)+.36*vnoise(p.xz*.67));
			albedo*=mix(1.02,.76,moisture);rough=mix(rough,.59,.56*moisture);
			strength=horizontal?.59:.51;ao=clamp(arm.r*.92,.39,1.);
		}
	}else if(slice_mode==21){
		// Subtle powder-coated/galvanized structural surfaces: actual
		// licensed fine microtexture, no unrealistic treadplate imprint
		// on upright columns or the continuous canopy soffit.
		vec3 t=triple_color21(albedo_a,p,nn,scale_a,decode_color21);
		vec3 surface=triple(arm_a,p,nn,scale_a);
		float weather=vnoise(vec2(p.x*1.5+p.z*.8,p.y*2.7));
		albedo=relative_map(base,t,.22,.20937)*(.93+.12*weather);
		bump=trinormal(normal_a,p,nn,scale_a);
		rough=clamp(.39+.22*surface.g+.04*weather,.47,.77);
		strength=.13;metal=.15;coat=.13;coat_rough=.25;ao=1.;
	}else if(slice_mode==20){
		// Real platform mineral surface, local physical seam geometry and
		// gradual outdoor weathering. Retain the original boarding plane.
		bool top=abs(nn.y)>.75;
		vec3 t=top?triple_color21(albedo_b,p,nn,scale_b,decode_color21):triple_color21(albedo_a,p,nn,scale_a,decode_color21);
		arm=top?triple(arm_b,p,nn,scale_b):triple(arm_a,p,nn,scale_a);
		bump=top?trinormal(normal_b,p,nn,scale_b):trinormal(normal_a,p,nn,scale_a);
		float mud=(1.-smoothstep(.0,.78,object_p.y))*(.36+.44*macro);
		float streak=pow(vnoise(vec2(p.x*7.7+p.z*6.4,object_p.y*.30)),3.)*.25*(1.-smoothstep(.80,1.43,object_p.y));
		albedo=relative_map(base,t,top?.65:.78,top?.28:.22)*(.84+.17*micro)*mix(1.,.53,mud+streak);
		rough=clamp(.24+.75*arm.g,.66,1.);strength=top?.40:.51;ao=arm.r;
	}else if(slice_mode==18){
		// Soil and organic leaf litter in the actual raised public beds.
		// Photographed material layers and distinct ARM, physically earthy
		// pigment; no asphalt tint, tile shape, or camera projection.
		float soil_mix=.22+.33*macro;
		vec3 litter=mix(triple_color21(albedo_a,p,nn,scale_a,decode_color21),triple_color21(albedo_b,p,nn,scale_b,decode_color21),soil_mix);
		albedo=litter*tint_ratio(base)*(.82+.21*micro);
		arm=mix(triple(arm_a,p,nn,scale_a),triple(arm_b,p,nn,scale_b),soil_mix);
		bump=normalize(mix(trinormal(normal_a,p,nn,scale_a),trinormal(normal_b,p,nn,scale_b),soil_mix));
		strength=.69;rough=clamp(arm.g,.75,1.);ao=arm.r;
	}else if(slice_mode==17){
		// Original enamelled aluminium, galvanized profiles and handrails.
		// Different substrates by actual surface albedo, clearcoat only on
		// the painted structural finish, no glass mixed into steel.
		vec3 t=triple_color21(albedo_a,p,nn,scale_a,decode_color21);arm=triple(arm_a,p,nn,scale_a);
		bool bare=l>.57&&sat<.13;
		albedo=relative_map(base,t,bare?.43:.22,.118)*(.90+.10*micro);
		metal=bare?.72:.12;rough=bare?clamp(.19+.38*arm.g,.22,.52):clamp(.25+.30*arm.g,.30,.62);coat=bare?.12:.35;
		bump=trinormal(normal_a,p,nn,scale_a);strength=bare?.18:.10;ao=arm.r;
	}else if(slice_mode==13){
		bool glass=l<.55&&c.b>c.r*1.10&&c.g>c.r*1.07;
		if(glass){albedo=base*.38;rough=.18;coat=.52;}
		else if(abs(nn.y)<.78&&l<.72&&c.r>c.b*1.06){
			vec3 t=triple_color21(albedo_a,p,nn,scale_a,decode_color21);
			albedo=relative_map(base,t,.86,.12);
			arm=triple(arm_a,p,nn,scale_a);bump=trinormal(normal_a,p,nn,scale_a);strength=.55;rough=.91;ao=arm.r;
		}else{albedo=relative_map(base,triple_color21(albedo_b,p,nn,scale_b,decode_color21),.38,.14);rough=.85;}
	}else{
		// Angular stones match the same coherent darker bed, instead of
		// isolated high-contrast shapes on white sand.
		albedo=base*(.53+.25*micro);rough=.94;ao=.77+.23*max(0.,nn.y);
		if(natural_toe&&slice_mode==10){
			vec3 stone=triple_color21(albedo_a,p,nn,scale_a,decode_color21);vec3 stone_arm=triple(arm_a,p,nn,scale_a);
			albedo=relative_map(base,stone,.42,.0802)*(.72+.16*micro);
			rough=clamp(stone_arm.g,.79,1.);ao=stone_arm.r*.90;strength=.12;bump=trinormal(normal_a,p,nn,scale_a);
		}
	}
	ALBEDO=decode_color21?linear_to_srgb21(max(albedo,vec3(.004))):max(albedo,vec3(.004));
	ROUGHNESS=clamp(rough,polished_mask22?.058:.12,1.);
	METALLIC=metal;
	SPECULAR=(platform_finish21&&(slice_mode==22||slice_mode==23))?.50:.44;
	CLEARCOAT=coat;CLEARCOAT_ROUGHNESS=coat_rough;
	if(ground_ambient14&&(slice_mode==0||slice_mode==1||slice_mode==2||slice_mode==18||(civic_finish17&&slice_mode==16))){ao*=COLOR.a;}
	AO=clamp(ao,.23,1.);AO_LIGHT_AFFECT=(natural_toe&&slice_mode==1)?.56:(slice_mode==16?.55:.36);
	if(natural_verge16&&verge_weight16>0.&&(slice_mode==0||slice_mode==1)){AO_LIGHT_AFFECT=mix(AO_LIGHT_AFFECT,slice_mode==0?.58:.62,verge_weight16);}
	vec3 adjusted=normalize(mix(nn,bump,strength));
	if(local_coords){adjusted=normalize(basis_x*adjusted.x+basis_y*adjusted.y+basis_z*adjusted.z);}
	NORMAL=normalize((VIEW_MATRIX*vec4(adjusted,0.)).xyz);
}
