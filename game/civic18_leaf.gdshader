shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Actual curved leaf geometry with continuous normals/UV. Leaf pigment
// is explicitly linearized, avoiding a pale cyan, plastic vertex tint.
vec3 linear_rgb(vec3 x){return mix(x/12.92,pow(max((x+.055)/1.055,vec3(0.)),vec3(2.4)),step(vec3(.04045),x));}
void fragment(){
 float spine=1.-smoothstep(.017,.041,abs(UV.x-.5));
 float veins=UV.y*10.-abs(UV.x-.5)*5.5;
 float edge=abs(fract(veins)-.5);float width=max(.028,fwidth(veins));
 float vein=(1.-smoothstep(.025,.025+width,edge))*(1.-smoothstep(.08,.27,width));
 vec3 pigment=linear_rgb(COLOR.rgb);
 ALBEDO=pigment*(.90+.10*sin(UV.y*3.1416))*(1.+.11*vein+.20*spine);
 ROUGHNESS=clamp(.65+.13*abs(UV.x-.5)+.07*(1.-UV.y),.65,.86);SPECULAR=.22;
}
