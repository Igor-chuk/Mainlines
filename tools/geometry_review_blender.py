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
W,H=1000,562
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
def material(key,has_alpha,atlas,opaque=False):
 m=bpy.data.materials.new('Geometry '+key);m.use_nodes=True;m.diffuse_color=(.5,.5,.5,1.)
 N=m.node_tree.nodes;L=m.node_tree.links;N.clear()
 out=N.new('ShaderNodeOutputMaterial');shader=N.new('ShaderNodeBsdfPrincipled')
 shader.inputs['Roughness'].default_value=.79;shader.inputs['Specular IOR Level'].default_value=.20
 vertex=N.new('ShaderNodeVertexColor');vertex.layer_name='Color'
 obj=N.new('ShaderNodeObjectInfo');mix=N.new('ShaderNodeMixRGB');mix.blend_type='MULTIPLY';mix.inputs[0].default_value=1.
 L.new(vertex.outputs['Color'],mix.inputs[1]);L.new(obj.outputs['Color'],mix.inputs[2])
 rgb=mix.outputs['Color'];alpha=vertex.outputs['Alpha']
 if atlas:
  t=N.new('ShaderNodeTexImage');t.image=bpy.data.images.load(str(src/atlas),check_existing=True)
  mix2=N.new('ShaderNodeMixRGB');mix2.blend_type='MULTIPLY';mix2.inputs[0].default_value=1.
  L.new(rgb,mix2.inputs[1]);L.new(t.outputs['Color'],mix2.inputs[2]);rgb=mix2.outputs['Color']
  if not opaque:
   cut=N.new('ShaderNodeMath');cut.operation='GREATER_THAN';cut.inputs[1].default_value=.45;L.new(t.outputs['Alpha'],cut.inputs[0]);alpha=cut.outputs[0];has_alpha=True
 L.new(rgb,shader.inputs['Base Color'])
 if atlas and not opaque:
  # Thin leaves transmit a little sky; the separate transparent closure must
  # handle alpha holes before the opaque/subsurface branch. This avoids
  # opaque black crowns when a ray crosses dozens of cutouts.
  trans=N.new('ShaderNodeBsdfTranslucent');L.new(rgb,trans.inputs[0])
  solid=N.new('ShaderNodeMixShader');solid.inputs[0].default_value=.25
  L.new(shader.outputs[0],solid.inputs[1]);L.new(trans.outputs[0],solid.inputs[2])
  clear=N.new('ShaderNodeBsdfTransparent');cutmix=N.new('ShaderNodeMixShader')
  L.new(alpha,cutmix.inputs[0]);L.new(clear.outputs[0],cutmix.inputs[1]);L.new(solid.outputs[0],cutmix.inputs[2]);L.new(cutmix.outputs[0],out.inputs[0])
 else:
  if has_alpha:L.new(alpha,shader.inputs['Alpha'])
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
 if (src/(k+'.uv')).exists():
  uv=np.fromfile(src/(k+'.uv'),'f4').reshape(-1,2);uv[:,1]=1-uv[:,1];layer=m.uv_layers.new(name='UVMap');layer.data.foreach_set('uv',np.ascontiguousarray(uv[idx.ravel()]).ravel());atlas=k+'.png'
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
 sc=bpy.context.scene;sc.render.engine='CYCLES';sc.cycles.device='CPU';sc.cycles.samples=40;sc.cycles.use_denoising=False
 sc.cycles.max_bounces=6;sc.cycles.transparent_max_bounces=48
 sc.render.resolution_x=W;sc.render.resolution_y=H;sc.render.resolution_percentage=100
 sc.view_settings.view_transform='AgX';sc.view_settings.look='AgX - Medium High Contrast'
 sc.view_settings.exposure=0.;sc.render.image_settings.file_format='PNG';sc.render.image_settings.color_mode='RGB'
 sc.world=bpy.data.worlds.new('Neutral sky');sc.world.use_nodes=True
 world=sc.world.node_tree.nodes;link=sc.world.node_tree.links
 bg=world.get('Background');bg.inputs['Color'].default_value=(.55,.65,.82,1);bg.inputs['Strength'].default_value=.75
 # Neutral key light is for geometry inspection, absent from shipping renderer.
 sun=bpy.data.lights.new('Neutral sun','SUN');sun.energy=2.0;sun.angle=.025;so=bpy.data.objects.new('Neutral sun',sun);sc.collection.objects.link(so)
 so.rotation_euler=Vector((.64,-.42,-.75)).to_track_quat('-Z','Y').to_euler()
 cam=bpy.data.cameras.new('Exact review FOV');cam.type='PERSP';cam.sensor_fit='VERTICAL';cam.angle_y=math.radians(f['fov']);cam.clip_start=.055;cam.clip_end=1600
 co=bpy.data.objects.new('Exact camera',cam);sc.collection.objects.link(co)
 view=np.asarray(f['eye'],'f4').reshape(4,3);T=np.vstack([np.c_[view[:3].T,view[3]],[[0,0,0,1]]])
 co.matrix_world=A4@Matrix(T.tolist());sc.camera=co
 # Limited neutral diagnostic fill for closed interior views: the actual
 # game interior lighting will be a later stage. Same camera-relative
 # position/energy used in both before-and-after views.
 if f['name'] in ('iv_cab','iv_salon'):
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
  dep=-V[:,2];margin=7.;good=(dep+rr>-.6)&(dep-rr<1400)&(np.abs(V[:,0])<=np.maximum(dep,0)*k*W/H+rr+margin)&(np.abs(V[:,1])<=np.maximum(dep,0)*k+rr+margin)
  for i in np.flatnonzero(good):
   a=np.vstack([X[i,:,:3].T,X[i,:,3]])
   make_obj(key,m,tr(a),R[i,12:16]);count+=1;tri+=n
 # Engine base plane, for ground beyond streamed geometry only.
 bpy.ops.mesh.primitive_plane_add(size=3500,location=(float(view[3,0]),-float(view[3,2]),-8.05))
 floor=bpy.context.object;floor.name='Engine far base plane';mat=bpy.data.materials.new('Neutral terrain base');mat.diffuse_color=(.28,.30,.18,1);mat.use_nodes=True;mat.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value=(.28,.30,.18,1);floor.data.materials.append(mat)
 print('ACTUAL resident scene',f['name'],count,tri,'triangles in instanced scene',flush=True)
 sc.render.filepath=str(out/(f['name']+'.png'));bpy.ops.render.render(write_still=True)
for f in data['frames']:
 if not selected or f['name'] in selected:run(f)
