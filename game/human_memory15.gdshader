shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Original licensed MakeHuman atlas UV regions, preserving real face,
// hair, shoe, garment seams and silhouette. Different material responses,
// no painting new facial features or camera-dependent shading.
uniform sampler2D person_atlas:source_color,filter_linear_mipmap_anisotropic,repeat_disable;
// Exact original R8 alpha mip-chain, shared only if byte hashes match.
uniform sampler2D person_alpha:filter_linear_mipmap_anisotropic,repeat_disable;
uniform bool split_person_alpha=false;
uniform sampler2D textile_normal:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D textile_arm:filter_linear_mipmap_anisotropic,repeat_enable;
uniform bool driver=false;
instance uniform vec4 clothing_tone:source_color=vec4(.64,.64,.64,0.0);
instance uniform float skin_gain=1.0;
void fragment(){
    vec4 tex=texture(person_atlas, UV);
    bool cloth=UV.x>.5 && UV.y<.5;
    bool skin=UV.x<.5 && UV.y<.5;
    bool hair=UV.x<.25 && UV.y>.5;
    bool eye=UV.x>.5 && UV.x<.625 && UV.y>.5;
    ALPHA=split_person_alpha?texture(person_alpha,UV).r:tex.a;
    ALPHA_SCISSOR_THRESHOLD=.43;
    vec3 col=tex.rgb;
    if(cloth){
        // Tint only the authored garment tile; preserve relative measured
        // diffuse texture, seams and creases. Uniform represents dye.
        float y=dot(col,vec3(.2126,.7152,.0722));
        vec3 dye=clothing_tone.rgb/max(.045,dot(clothing_tone.rgb,vec3(.2126,.7152,.0722)));
        float amount=driver?0.:clothing_tone.a;
        float dye_luma=dot(clothing_tone.rgb,vec3(.2126,.7152,.0722));
        col=mix(col,min(vec3(1.),y*dye*clamp(dye_luma/.16,.54,1.48)),amount)*(.91+.09*(1.-amount));
        // Fine independent woven textural response from the licensed
        // existing fabric micro-normal. Not a source garment normal map.
        vec2 uv=UV*40.;
        vec3 weave=texture(textile_normal,uv).rgb;
        vec3 arm=texture(textile_arm,uv).rgb;
        NORMAL_MAP=mix(vec3(.5,.5,1.),weave,.48);
        NORMAL_MAP_DEPTH=.45;
        ROUGHNESS=clamp(.65+.28*arm.g,.73,.96);
        SPECULAR=.27;
        AO=mix(.89,1.,arm.r);
    }else if(skin){
        col*=skin_gain;
        ROUGHNESS=.58;
        SPECULAR=.28;
        BACKLIGHT=col*vec3(.13,.072,.052);
    }else if(hair){
        ROUGHNESS=.65;
        SPECULAR=.33;
    }else if(eye){
        ROUGHNESS=.24;SPECULAR=.42;
    }else{
        ROUGHNESS=.76;SPECULAR=.22;
    }
    ALBEDO=max(vec3(.003),col);
}
