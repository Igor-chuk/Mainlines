"""Neutral illuminated CPU render of exported resident FreeCager geometry.
Run: blender -b -t 6 --python tools/geometry_review_blender.py -- READOUT OUT [names...].
Never a native framebuffer or game lighting. Same view/FOV/instances, fixed sun/sky.
"""
import bpy,sys,json,math,os
from pathlib import Path
from mathutils import Matrix,Vector
import numpy as np
args=sys.argv[sys.argv.index('--')+1:]
src,out=map(Path,args[:2]);out.mkdir(parents=True,exist_ok=True)
data=json.loads((src/'frames.json').read_text())
selected=set(args[2:])
civic17=os.environ.get('REVIEW_CIVIC17_GEOMETRY')=='1'
W,H=int(os.environ.get('REVIEW_WIDTH','1000')),int(os.environ.get('REVIEW_HEIGHT','562'))
standard_modes=data.get('standard_materials',{})
root_dir=Path(__file__).resolve().parents[1]/'game'
def source_texture(path):
 return root_dir/path[6:] if path.startswith('res://') else src/path
# Right-handed Godot Y-up -> Blender Z-up.
A=Matrix(((1,0,0),(0,0,-1),(0,1,0)));A4=A.to_4x4()
def tr(x):
 a=np.asarray(x,dtype='f4').reshape(4,3)
 T=Matrix(np.vstack((np.c_[a[:3].T,a[3]],[[0,0,0,1]])).tolist())
 return A4@T@A4.inverted()
def srgb(a):
 return np.where(a<.04045,a/12.92,((a+.055)/1.055)**2.4)
def cube():
 p=np.array([[-.5,-.5,-.5],[.5,-.5,-.5],[.5,.5,-.5],[-.5,.5,-.5],[-.5,-.5,.5],[.5,-.5,.5],[.5,.5,.5],[-.5,.5,.5]],'f4')
 ids=np.array([[0,1,2,0,2,3],[4,7,6,4,6,5],[0,3,7,0,7,4],[1,5,6,1,6,2],[3,2,6,3,6,7],[0,4,5,0,5,1]]).ravel()
 v=p[ids];n=np.repeat(np.array([[0,0,-1],[0,0,1],[-1,0,0],[1,0,0],[0,1,0],[0,-1,0]],'f4'),6,axis=0)
 return v,n,np.ones((36,4),'f4'),np.arange(36,dtype='i4').reshape(-1,3)
def load(k):
 if k=='cube':return cube()
 b=(src/(k+'.bin')).read_bytes();nv,ni=np.frombuffer(b,dtype='<u4',count=2);p=8
 def take(dt,sz):
  nonlocal p
  v=np.frombuffer(b,dtype=dt,count=int(sz),offset=p);p+=v.nbytes;return v
 v=take('<f4',nv*3).reshape(-1,3);n=take('<f4',nv*3).reshape(-1,3);c=take('<f4',nv*4).reshape(-1,4)
 idx=take('<i4',ni).reshape(-1,3) if ni else np.arange(nv,dtype='i4').reshape(-1,3)
 assert p==len(b),(k,p,len(b))
 return v,n,c,idx
slice_modes=data.get('slice_materials',{})
slice_cache={}
assets_dir=Path(__file__).resolve().parents[1]/'game'/'assets'/'material_slice'
def translated_material(desc):
 # Exact texture sets & scalar mode from the real, opt-in game material.
 # The renderer translation (tangent UV on source polygons + Cycles BSDF)
 # is not pixel-identical FreeCager Vulkan output. Normal and ARM maps
 # are genuine source maps, not an image overlay.
 mode=desc['mode']
 if mode in slice_cache:return slice_cache[mode]
 m=bpy.data.materials.new('FreeCager slice translated mode %d'%mode);m.use_nodes=True
 N=m.node_tree.nodes;L=m.node_tree.links;N.clear()
 out=N.new('ShaderNodeOutputMaterial');sh=N.new('ShaderNodeBsdfPrincipled');L.new(sh.outputs['BSDF'],out.inputs['Surface'])
 v=N.new('ShaderNodeVertexColor');v.layer_name='Color'
 raw=N.new('ShaderNodeVertexColor');raw.layer_name='RawColor'
 obj=N.new('ShaderNodeObjectInfo')
 def mix(a,b,f,blend='MIX'):
  n=N.new('ShaderNodeMixRGB');n.blend_type=blend
  setin(n.inputs[0],f);setin(n.inputs[1],a);setin(n.inputs[2],b);return n.outputs[0]
 def setin(inp,x):
  if isinstance(x,bpy.types.NodeSocket):L.new(x,inp)
  else:inp.default_value=x
 def mathn(op,a,b=None):
  node=N.new('ShaderNodeMath');node.operation=op;setin(node.inputs[0],a)
  if b is not None:setin(node.inputs[1],b)
  return node.outputs[0]
 def sep(x):
  n=N.new('ShaderNodeSeparateColor');L.new(x,n.inputs[0]);return list(n.outputs)[:3]
 def scalar_mix(a,b,f):return mathn('ADD',mathn('MULTIPLY',a,mathn('SUBTRACT',1.,f)),mathn('MULTIPLY',b,f))
 def compare(a,b):return mathn('GREATER_THAN',a,b)
 base=mix(v.outputs['Color'],obj.outputs['Color'],1.,'MULTIPLY')
 rawcol=mix(raw.outputs['Color'],obj.outputs['Color'],1.,'MULTIPLY')
 r,g,b=sep(rawcol);lum=mathn('ADD',mathn('ADD',mathn('MULTIPLY',r,.299),mathn('MULTIPLY',g,.587)),mathn('MULTIPLY',b,.114))
 sat=mathn('SUBTRACT',mathn('MAXIMUM',r,mathn('MAXIMUM',g,b)),mathn('MINIMUM',r,mathn('MINIMUM',g,b)))
 if mode in (6,12):
  setin(sh.inputs['Base Color'],base);sh.inputs['Roughness'].default_value=desc.get('roughness',.15);sh.inputs['Metallic'].default_value=desc.get('metallic',.04);sh.inputs['Coat Weight'].default_value=desc.get('clearcoat',.32);sh.inputs['Coat Roughness'].default_value=.18
  tr=N.new('ShaderNodeBsdfTransparent');tr.inputs['Color'].default_value=(.94,.97,.99,1.)
  mx=N.new('ShaderNodeMixShader');mx.inputs[0].default_value=.36 if desc.get('refined_glass') else .28 if mode==12 else .40
  if not civic17 and mode==6:L.new(v.outputs['Alpha'],mx.inputs[0])
  L.new(tr.outputs[0],mx.inputs[1]);L.new(sh.outputs[0],mx.inputs[2]);L.new(mx.outputs[0],out.inputs[0]);slice_cache[mode]=m;return m
 if mode in (4,5,22,23):
  setin(sh.inputs['Base Color'],base)
  if mode in (4,22,23):
   paint=mathn('MAXIMUM',compare(lum,.60),compare(sat,.26))
   setin(sh.inputs['Roughness'],scalar_mix(.54,.30,paint));setin(sh.inputs['Coat Weight'],scalar_mix(.08,.64,paint))
   metal=mathn('MULTIPLY',mathn('SUBTRACT',1.,compare(sat,.10)),mathn('MULTIPLY',compare(lum,.29),mathn('SUBTRACT',1.,compare(lum,.57))))
   setin(sh.inputs['Metallic'],scalar_mix(.03,.58,metal))
  else:
   glass=mathn('MULTIPLY',mathn('SUBTRACT',1.,compare(lum,.28)),compare(g,mathn('MULTIPLY',r,1.12)))
   setin(sh.inputs['Roughness'],scalar_mix(.80,.36,glass));setin(sh.inputs['Coat Weight'],mathn('MULTIPLY',glass,.22))
  sh.inputs['Coat Roughness'].default_value=.22
  slice_cache[mode]=m;return m
 uv=N.new('ShaderNodeUVMap');uv.uv_map='SliceUV'
 def sample(k,scale,strength):
  mult=N.new('ShaderNodeVectorMath');mult.operation='SCALE';L.new(uv.outputs[0],mult.inputs[0]);mult.inputs[3].default_value=scale
  maps=[]
  for t in ('albedo','normal','arm'):
   n=N.new('ShaderNodeTexImage');n.image=bpy.data.images.load(str(assets_dir/(k+'_'+t+'.webp')),check_existing=True)
   if t!='albedo':n.image.colorspace_settings.name='Non-Color'
   n.extension='REPEAT';n.interpolation='Linear';L.new(mult.outputs[0],n.inputs[0]);maps.append(n.outputs['Color'])
  norm=N.new('ShaderNodeNormalMap');norm.uv_map='SliceUV';norm.inputs['Strength'].default_value=strength;L.new(maps[1],norm.inputs['Color'])
  ao,rough,metal=sep(maps[2])
  # AO is a real supplied channel. Cycles already traces indirect
  # occlusion, so use a conservative scalar modulation instead of
  # replacing it with fake shadows.
  ao=scalar_mix(1.,ao,.30)
  al=mix(maps[0],ao,1.,'MULTIPLY')
  return al,rough,norm.outputs[0]
 A,Ar,An=sample(desc['textures'][0],desc['scales'][0],.34 if mode==0 else .63 if mode==1 else .46 if mode==2 else .24)
 # Preserve original terrain/architectural color variation by normalized
 # palette multiplication. Scalar weight is the actual game mode.
 rb,gb,bb=sep(base)
 b_lum=mathn('ADD',mathn('ADD',mathn('MULTIPLY',rb,.299),mathn('MULTIPLY',gb,.587)),mathn('MULTIPLY',bb,.114))
 den=mathn('MAXIMUM',b_lum,.10)
 tint=N.new('ShaderNodeCombineColor')
 for i,val in enumerate((rb,gb,bb)):
  cl=mathn('MINIMUM',mathn('MAXIMUM',mathn('DIVIDE',val,den),.55),1.35);setin(tint.inputs[i],cl)
 def tinted(t):return mix(t,tint.outputs[0],1.,'MULTIPLY')
 def layer(color,rough,norm,fac):
  return mix(base,tinted(color),fac),scalar_mix(.90,rough,fac),norm
 if mode<2:
  gain=desc.get('texture_gain',1.);A=mix(A,(gain,gain,gain,1),1.,'MULTIPLY')
  al,rr,nn=layer(A,Ar,An,.77 if mode==0 else .83)
 elif civic17 and mode in (16,20):
  B,Br,Bn=sample(desc['textures'][1],desc['scales'][1],.46)
  geom=N.new('ShaderNodeNewGeometry');xyz=N.new('ShaderNodeSeparateXYZ');L.new(geom.outputs['Normal'],xyz.inputs[0]);top=compare(mathn('ABSOLUTE',xyz.outputs['Z']),.73)
  aa,ra,na=layer(A,Ar,An,.56);ab,rb,nb=layer(B,Br,Bn,.74)
  al=mix(aa,ab,top);rr=scalar_mix(ra,rb,top);nn=mix(na,nb,top)
 elif civic17 and mode in (8,9,10,13,14,15,17,18,21,25):
  strength={8:.24,9:.44,10:.40,13:.67,14:.32,15:.30,17:.28,18:.83,21:.26,25:.53}[mode]
  al,rr,nn=layer(A,Ar,An,strength)
  if mode in (13,18):
   B,Br,Bn=sample(desc['textures'][1],desc['scales'][1],.52)
   ratio=.32 if mode==13 else .39
   bb,br,bn=layer(B,Br,Bn,.65)
   al=mix(al,bb,ratio);rr=scalar_mix(rr,br,ratio);nn=mix(nn,bn,ratio)
  if mode in (8,14,15,17,21):sh.inputs['Metallic'].default_value=.15 if mode==21 else .31
  if mode in (8,15,17):sh.inputs['Coat Weight'].default_value=.13
 elif mode==2:
  B,Br,Bn=sample(desc['textures'][1],desc['scales'][1],.40)
  paved=compare(lum,.58);mark=compare(lum,.81)
  aa,ra,na=layer(A,Ar,An,.90);ab,rb,nb=layer(B,Br,Bn,.77)
  al=mix(mix(aa,ab,paved),base,mark);rr=scalar_mix(scalar_mix(ra,rb,paved),.77,mark);nn=mix(na,nb,paved)
 else:
  B,Br,Bn=sample(desc['textures'][1],desc['scales'][1],.39);C,Cr,Cn=sample(desc['textures'][2],desc['scales'][2],.31)
  geom=N.new('ShaderNodeNewGeometry');xyz=N.new('ShaderNodeSeparateXYZ');L.new(geom.outputs['Normal'],xyz.inputs[0]);up=compare(xyz.outputs['Z'],.72)
  tc=N.new('ShaderNodeTexCoord');local=N.new('ShaderNodeSeparateXYZ');L.new(tc.outputs['Object'],local.inputs[0])
  floor=mathn('MULTIPLY',up,mathn('SUBTRACT',1.,compare(local.outputs['Z'],.45)))
  lawn=compare(g,mathn('MULTIPLY',r,1.12));wall=mathn('MULTIPLY',mathn('SUBTRACT',1.,compare(mathn('ABSOLUTE',xyz.outputs['Z']),.75)),mathn('MULTIPLY',compare(lum,.42),mathn('SUBTRACT',1.,compare(lum,.91))))
  glass=mathn('MULTIPLY',mathn('SUBTRACT',1.,compare(lum,.43)),compare(b,mathn('MULTIPLY',r,1.1)))
  aa,ra,na=layer(A,Ar,An,.43);ab,rb,nb=layer(B,Br,Bn,.71);ac,rc,nc=layer(C,Cr,Cn,.77)
  al=mix(mix(base,aa,wall),mix(ab,ac,lawn),floor);rr=scalar_mix(scalar_mix(scalar_mix(.76,.22,glass),ra,wall),scalar_mix(rb,rc,lawn),floor)
  nn=mix(mix(geom.outputs['Normal'],na,wall),mix(nb,nc,lawn),floor)
  setin(sh.inputs['Metallic'],mathn('MULTIPLY',glass,.12));setin(sh.inputs['Coat Weight'],mathn('MULTIPLY',glass,.22))
 setin(sh.inputs['Base Color'],al);setin(sh.inputs['Roughness'],rr);setin(sh.inputs['Normal'],nn);sh.inputs['Specular IOR Level'].default_value=.48
 slice_cache[mode]=m;return m

def material(key,has_alpha,atlas,opaque=False):
 if key in slice_modes and not (key in standard_modes and slice_modes[key]['mode'] in (6,12)):return translated_material(slice_modes[key])
 d=standard_modes.get(key,{})
 if civic17 and 'architecture_plaster.gdshader' in data.get('unsupported_materials',{}).get(key,''):
  # Shader source fixes these exact three maps; CPU BSDF approximation.
  d=dict(d,texture='res://assets/architecture/mat_4_albedo.webp',plaster=True)
 if civic17 and d:
  atlas=d.get('texture') or atlas;opaque=bool(d.get('opaque',False));has_alpha=d.get('transparency',0)>0 or bool(d.get('foliage') and not opaque)
 m=bpy.data.materials.new('Geometry '+key);m.use_nodes=True;m.diffuse_color=(.5,.5,.5,1.)
 N=m.node_tree.nodes;L=m.node_tree.links;N.clear()
 out=N.new('ShaderNodeOutputMaterial');shader=N.new('ShaderNodeBsdfPrincipled')
 shader.inputs['Roughness'].default_value=d.get('roughness',.79);shader.inputs['Metallic'].default_value=d.get('metallic',0.);shader.inputs['Coat Weight'].default_value=d.get('clearcoat',0.);shader.inputs['Specular IOR Level'].default_value=.32 if d else .20
 vertex=N.new('ShaderNodeVertexColor');vertex.layer_name='Color'
 obj=N.new('ShaderNodeObjectInfo');mix=N.new('ShaderNodeMixRGB');mix.blend_type='MULTIPLY';mix.inputs[0].default_value=1.

 if not d or d.get('vertex_color',True):L.new(vertex.outputs['Color'],mix.inputs[1])
 else:mix.inputs[1].default_value=tuple(srgb(np.array(d.get('albedo',[1.,1.,1.,1.])[:3])))+(1.,)
 L.new(obj.outputs['Color'],mix.inputs[2])
 rgb=mix.outputs['Color'];alpha=vertex.outputs['Alpha']
 if civic17 and d and d.get('emission'):
  shader.inputs['Emission Color'].default_value=tuple(srgb(np.array(d['emission'])))+(1.,);shader.inputs['Emission Strength'].default_value=d.get('emission_energy',1.)
 if atlas:
  t=N.new('ShaderNodeTexImage');t.image=bpy.data.images.load(str(source_texture(atlas)),check_existing=True)
  mix2=N.new('ShaderNodeMixRGB');mix2.blend_type='MULTIPLY';mix2.inputs[0].default_value=1.
  L.new(rgb,mix2.inputs[1]);L.new(t.outputs['Color'],mix2.inputs[2]);rgb=mix2.outputs['Color']
  if civic17 and atlas.startswith('res://assets/architecture/mat_'):
   root=atlas.replace('_albedo.webp','');normal_path=source_texture(root+'_normal.webp');arm_path=source_texture(root+'_arm.webp')
   if normal_path.exists() and arm_path.exists():
    norm=N.new('ShaderNodeTexImage');norm.image=bpy.data.images.load(str(normal_path),check_existing=True);norm.image.colorspace_settings.name='Non-Color'
    arm=N.new('ShaderNodeTexImage');arm.image=bpy.data.images.load(str(arm_path),check_existing=True);arm.image.colorspace_settings.name='Non-Color'
    normal=N.new('ShaderNodeNormalMap');normal.uv_map='UVMap';normal.inputs['Strength'].default_value=.60;L.new(norm.outputs['Color'],normal.inputs['Color']);L.new(normal.outputs[0],shader.inputs['Normal'])
    channels=N.new('ShaderNodeSeparateColor');L.new(arm.outputs['Color'],channels.inputs[0]);L.new(channels.outputs['Green'],shader.inputs['Roughness'])
   if d.get('plaster'):
    grain=N.new('ShaderNodeRGBToBW');L.new(t.outputs['Color'],grain.inputs[0]);map_=N.new('ShaderNodeMapRange');map_.inputs['From Min'].default_value=.025;map_.inputs['From Max'].default_value=.5;map_.inputs['To Min'].default_value=.34;map_.inputs['To Max'].default_value=1.28;L.new(grain.outputs[0],map_.inputs[0]);L.new(map_.outputs[0],mix2.inputs[2])
  if not opaque and (not d or d.get('foliage') or d.get('transparency',0)==2):
   cut=N.new('ShaderNodeMath');cut.operation='GREATER_THAN';cut.inputs[1].default_value=.45;L.new(t.outputs['Alpha'],cut.inputs[0]);alpha=cut.outputs[0];has_alpha=True
 L.new(rgb,shader.inputs['Base Color'])
 if atlas and not opaque and (not d or d.get('foliage') or d.get('transparency',0)==2):
  # Thin leaves transmit a little sky; the separate transparent closure must
  # handle alpha holes before the opaque/subsurface branch. This avoids
  # opaque black crowns when a ray crosses dozens of cutouts.
  trans=N.new('ShaderNodeBsdfTranslucent');L.new(rgb,trans.inputs[0])
  solid=N.new('ShaderNodeMixShader');solid.inputs[0].default_value=.25
  L.new(shader.outputs[0],solid.inputs[1]);L.new(trans.outputs[0],solid.inputs[2])
  clear=N.new('ShaderNodeBsdfTransparent');cutmix=N.new('ShaderNodeMixShader')
  L.new(alpha,cutmix.inputs[0]);L.new(clear.outputs[0],cutmix.inputs[1]);L.new(solid.outputs[0],cutmix.inputs[2]);L.new(cutmix.outputs[0],out.inputs[0])
 else:
  if has_alpha:
   if d and not d.get('texture') and d.get('albedo',[1,1,1,1])[3]<.99:shader.inputs['Alpha'].default_value=d['albedo'][3]
   else:L.new(alpha,shader.inputs['Alpha'])
  L.new(shader.outputs[0],out.inputs[0])
 return m
def mesh_for(k,cache):
 if k in cache:return cache[k]
 v,n,c,idx=load(k)
 # Godot winding is clockwise; normal data preserved (including hard creases).
 pos=np.ascontiguousarray(v[:,[0,2,1]]*np.array([1,-1,1],'f4'))
 nn=np.ascontiguousarray(n[:,[0,2,1]]*np.array([1,-1,1],'f4'))
 idx=np.ascontiguousarray(idx[:,[0,2,1]],dtype='i4')
 # The game deliberately uses double-sided surfaces; a few old terrain
 # triangles were submitted with upward supplied normals but opposite
 # winding. Align diagnostic geometric hemisphere with the supplied normal
 # (same triangle positions, no invented geometry).
 cross=np.cross(pos[idx[:,1]]-pos[idx[:,0]],pos[idx[:,2]]-pos[idx[:,0]])
 avg=nn[idx].sum(axis=1);flip=np.einsum('ij,ij->i',cross,avg)<0
 ii=idx[flip].copy();idx[flip]=ii[:,[0,2,1]]
 m=bpy.data.meshes.new(k);m.vertices.add(len(v));m.vertices.foreach_set('co',pos.ravel())
 m.loops.add(idx.size);m.loops.foreach_set('vertex_index',idx.ravel());m.polygons.add(len(idx));m.polygons.foreach_set('loop_start',np.arange(0,idx.size,3,dtype='i4'));m.polygons.foreach_set('loop_total',np.full(len(idx),3,'i4'))
 m.polygons.foreach_set('use_smooth',np.ones(len(idx),bool))
 m.update(calc_edges=True);m.normals_split_custom_set_from_vertices(nn.tolist())
 color=m.color_attributes.new(name='Color',type='FLOAT_COLOR',domain='POINT');cl=c.copy();cl[:,:3]=srgb(np.clip(cl[:,:3],0,1));color.data.foreach_set('color',np.ascontiguousarray(cl).ravel())
 atlas=None
 if k in slice_modes:
  raw=m.color_attributes.new(name='RawColor',type='FLOAT_COLOR',domain='POINT');raw.data.foreach_set('color',np.ascontiguousarray(c).ravel())
  if slice_modes[k]['mode'] not in (4,5,6,12,22,23):
   # Same metric axes as the game's triplanar sampler. Cycles uses a
   # dominant-axis tangent basis rather than the game's smooth blend.
   tri_normal=nn[idx].mean(axis=1);axis=np.argmax(np.abs(tri_normal),axis=1)
   P=v[idx];uv=np.zeros((len(idx),3,2),'f4')
   for j,coord in enumerate(((2,1),(0,2),(0,1))):
    mask=axis==([0,2,1][j])
    uv[mask,:,0]=P[mask,:,coord[0]]
    uv[mask,:,1]=P[mask,:,coord[1]]*(-1 if j!=1 else 1)
   layer=m.uv_layers.new(name='SliceUV');layer.data.foreach_set('uv',np.ascontiguousarray(uv.reshape(-1,2)).ravel())
 if (src/(k+'.uv')).exists():
  uv=np.fromfile(src/(k+'.uv'),'f4').reshape(-1,2);uv[:,1]=1-uv[:,1];layer=m.uv_layers.new(name='UVMap');layer.data.foreach_set('uv',np.ascontiguousarray(uv[idx.ravel()]).ravel());atlas=k+'.png' if (src/(k+'.png')).exists() else None
 m.materials.append(material(k,bool(np.min(c[:,3])<.97),atlas,(src/(k+".opaque")).exists()))
 bounds=np.array([v.min(axis=0),v.max(axis=0)])
 center=bounds.mean(axis=0);radius=np.linalg.norm(bounds[1]-center)
 cache[k]=(m,center,radius,len(idx));return cache[k]
def make_obj(name,mesh,T,color=(1,1,1,1)):
 o=bpy.data.objects.new(name,mesh);bpy.context.scene.collection.objects.link(o);o.matrix_world=T
 color=np.array(color,dtype='f4');color[:3]=srgb(np.clip(color[:3],0,1));o.color=color.tolist()
 return o
def run(f):
 bpy.ops.wm.read_factory_settings(use_empty=True);cache={}
 sc=bpy.context.scene;sc.render.engine='CYCLES';sc.cycles.device='CPU';sc.cycles.samples=int(os.environ.get('REVIEW_SAMPLES','40'));sc.cycles.use_denoising=False;slice_cache.clear()
 sc.cycles.max_bounces=4 if civic17 else 6;sc.cycles.transparent_max_bounces=32 if civic17 else 48
 sc.render.resolution_x=W;sc.render.resolution_y=H;sc.render.resolution_percentage=100
 sc.view_settings.view_transform='AgX';sc.view_settings.look='AgX - Medium High Contrast'
 sc.view_settings.exposure=0.;sc.render.image_settings.file_format='PNG';sc.render.image_settings.color_mode='RGB'
 sc.world=bpy.data.worlds.new('Neutral sky');sc.world.use_nodes=True
 world=sc.world.node_tree.nodes;link=sc.world.node_tree.links
 bg=world.get('Background');bg.inputs['Color'].default_value=(.55,.65,.82,1);bg.inputs['Strength'].default_value=.75
 # Neutral key light is for geometry inspection, absent from shipping renderer.
 sun=bpy.data.lights.new('Neutral sun','SUN');sun.energy=2.0;sun.angle=.025;so=bpy.data.objects.new('Neutral sun',sun);sc.collection.objects.link(so)
 so.rotation_euler=Vector((.64,-.42,-.75)).to_track_quat('-Z','Y').to_euler()
 sl=None if civic17 else f.get('slice_light')
 if sl:
  sky=np.array(sl['sky_top'])*.60+np.array(sl['sky_horizon'])*.40
  # Visible procedural sky is not dimmed by ambient-light energy.
  tc=world.new('ShaderNodeTexCoord');sep=world.new('ShaderNodeSeparateXYZ');link.new(tc.outputs['Normal'],sep.inputs[0])
  gr=world.new('ShaderNodeValToRGB');gr.color_ramp.elements[0].position=.0;gr.color_ramp.elements[0].color=(*srgb(np.array(sl['sky_horizon'])),1)
  gr.color_ramp.elements[1].position=1.;gr.color_ramp.elements[1].color=(*srgb(np.array(sl['sky_top'])),1)
  ab=world.new('ShaderNodeMath');ab.operation='ABSOLUTE';link.new(sep.outputs['Z'],ab.inputs[0]);pw=world.new('ShaderNodeMath');pw.operation='POWER';pw.inputs[1].default_value=sl.get('sky_curve',.24);link.new(ab.outputs[0],pw.inputs[0]);link.new(pw.outputs[0],gr.inputs[0]);link.new(gr.outputs['Color'],bg.inputs['Color']);bg.inputs['Strength'].default_value=sl['ambient']*1.65
  visible=world.new('ShaderNodeBackground');link.new(gr.outputs['Color'],visible.inputs['Color']);visible.inputs['Strength'].default_value=1.0
  lp=world.new('ShaderNodeLightPath');mx=world.new('ShaderNodeMixShader');link.new(lp.outputs['Is Camera Ray'],mx.inputs[0]);link.new(bg.outputs[0],mx.inputs[1]);link.new(visible.outputs[0],mx.inputs[2]);link.new(mx.outputs[0],world.get('World Output').inputs[0])
  sun.energy=sl['energy']*1.1;sun.color=tuple(srgb(np.array(sl['color'])))
  V=np.asarray(sl['sun_transform'],'f4').reshape(4,3);T=np.vstack([np.c_[V[:3].T,V[3]],[[0,0,0,1]]])
  so.matrix_world=A4@Matrix(T.tolist())
  for lamp in sl['lamps']:
   ld=bpy.data.lights.new('Actual in-car light','POINT');ld.energy=lamp['energy']*75;ld.shadow_soft_size=.19;ld.color=tuple(srgb(np.array(lamp['color'])))
   ob=bpy.data.objects.new('Actual in-car light',ld);sc.collection.objects.link(ob);ob.location=A@Vector(lamp['position'])

 cam=bpy.data.cameras.new('Exact review FOV');cam.type='PERSP';cam.sensor_fit='VERTICAL';cam.angle_y=math.radians(f['fov']);cam.clip_start=.055;cam.clip_end=f.get('camera_far',1600)
 co=bpy.data.objects.new('Exact camera',cam);sc.collection.objects.link(co)
 view=np.asarray(f['eye'],'f4').reshape(4,3);T=np.vstack([np.c_[view[:3].T,view[3]],[[0,0,0,1]]])
 co.matrix_world=A4@Matrix(T.tolist());sc.camera=co
 # Limited neutral diagnostic fill for closed interior views: the actual
 # game interior lighting will be a later stage. Same camera-relative
 # position/energy used in both before-and-after views.
 if f['name'] in ('iv_cab','iv_salon') and not sl:
  light=bpy.data.lights.new('Neutral interior review fill','AREA');light.energy=125.;light.shape='DISK';light.size=1.2
  ob=bpy.data.objects.new('Neutral interior review fill',light);sc.collection.objects.link(ob)
  ob.matrix_world=co.matrix_world.copy();ob.location+=co.matrix_world.to_quaternion()@Vector((0,.24,.35))
 # Frustum + margin (shadow casters). No replacement geometry.
 k=math.tan(math.radians(f['fov']*.5));count=0;tri=0
 for o in f['objects']:
  m,center,radius,n=mesh_for(o['mesh'],cache);make_obj(o['mesh'],m,tr(o['x']));count+=1;tri+=n
 for mm in f['mm']:
  R=np.fromfile(src/(mm['buffer']+'.mm'),'f4').reshape(-1,16);key=mm['key']
  if not len(R):continue
  # Cheap culling before allocating Blender mesh and per-instance objects.
  m,center,radius,n=mesh_for(key,cache);X=R[:,:12].reshape(-1,3,4)
  pos=X[:,:,:3]@center+X[:,:,3];V=(pos-view[3])@view[:3].T
  rr=np.max(np.linalg.norm(X[:,:,:3],axis=1),axis=1)*radius
  dep=-V[:,2];margin=20. if civic17 else 7.;good=(dep+rr>-(margin if civic17 else .6))&(dep-rr<f.get('camera_far',1400)+margin)&(np.abs(V[:,0])<=np.maximum(dep,0)*k*W/H+rr+margin)&(np.abs(V[:,1])<=np.maximum(dep,0)*k+rr+margin)
  for i in np.flatnonzero(good):
   a=np.vstack([X[i,:,:3].T,X[i,:,3]])
   make_obj(key,m,tr(a),R[i,12:16]);count+=1;tri+=n
 # Engine base plane, for ground beyond streamed geometry only.
 if not civic17:
  bpy.ops.mesh.primitive_plane_add(size=3500,location=(float(view[3,0]),-float(view[3,2]),-8.05))
  floor=bpy.context.object;floor.name='Engine far base plane';mat=bpy.data.materials.new('Neutral terrain base');mat.diffuse_color=(.28,.30,.18,1);mat.use_nodes=True;mat.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value=(.28,.30,.18,1);floor.data.materials.append(mat)
 print('ACTUAL resident scene',f['name'],count,tri,'triangles in instanced scene',flush=True)
 sc.render.filepath=str(out/(f['name']+'.png'));bpy.ops.render.render(write_still=True)
for f in data['frames']:
 if not selected or f['name'] in selected:run(f)
