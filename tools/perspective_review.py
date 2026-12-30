"""Blender diagnostic of the exact vertex buffers emitted by the running FreeCager game.
Only evaluation lights, a neutral ground and camera are added. No smoothing modifier,
textures, subdivision, bevel, or replacement train parts. Not a game framebuffer.
blender -b -t 4 -P tools/perspective_review.py -- AUDIT_DIR OUTPUT_DIR KIND VIEW ...
KIND=emu/diesel. VIEW=hero,front,side,roof,cab,salon,bogie,second,canopy
"""
import sys,json,os
from pathlib import Path
import bpy, numpy as np
from mathutils import Vector, Matrix
from math import radians, pi
args=sys.argv[sys.argv.index('--')+1:]
src,out=map(Path,args[:2]);src=src.resolve();out=out.resolve();out.mkdir(parents=True,exist_ok=True)
kind=args[2];views=args[3:] or ['hero','front','side','roof','cab','bogie']
M=json.loads((src/'manifest.json').read_text());tid=0 if kind=='emu' else 1;T=M['trains'][tid]
bpy.ops.wm.read_factory_settings(use_empty=True)
S=bpy.context.scene
S.render.engine='CYCLES';S.cycles.device='CPU';S.cycles.samples=int(os.getenv("REVIEW_SAMPLES","96"))
S.cycles.use_denoising=os.getenv("REVIEW_DENOISE","0")=="1";S.cycles.max_bounces=4;S.cycles.transparent_max_bounces=8
S.cycles.diffuse_bounces=2;S.render.threads_mode='FIXED';S.render.threads=int(os.getenv('REVIEW_THREADS','4'))
S.render.resolution_x=int(os.getenv("REVIEW_WIDTH","1280"));S.render.resolution_y=int(os.getenv("REVIEW_HEIGHT","830"));S.render.resolution_percentage=100
S.render.image_settings.file_format='PNG';S.render.image_settings.color_mode='RGB'
S.view_settings.view_transform='Standard';S.view_settings.look='None';S.view_settings.exposure=-.08
S.world=bpy.data.worlds.new('Studio light, neutral');S.world.use_nodes=True
S.world.node_tree.nodes["Background"].inputs[0].default_value=(.54,.6,.67,1)
S.world.node_tree.nodes["Background"].inputs[1].default_value=.48
def add(obj):S.collection.objects.link(obj);return obj
def v(p):return Vector((p[0],-p[2],p[1]))
def xyz(a):return np.ascontiguousarray(a[:,[0,2,1]]*np.array([[1,-1,1]],dtype='f4'))
def link(n,p,so,dk,di):p.links.new(n[so[0]].outputs[so[1]],n[dk].inputs[di])
MATS={}
def material(isglass):
 if isglass in MATS:return MATS[isglass]
 mat=bpy.data.materials.new('Mesh vertex RGBA '+('transparent' if isglass else 'opaque'));mat.use_nodes=True
 tree=mat.node_tree;N=tree.nodes;N.clear();O=N.new('ShaderNodeOutputMaterial')
 attr=N.new('ShaderNodeVertexColor');attr.layer_name='source'
 diff=N.new('ShaderNodeBsdfDiffuse');tree.links.new(attr.outputs["Color"],diff.inputs['Color'])
 if isglass:
  mix=N.new('ShaderNodeMixShader');tr=N.new('ShaderNodeBsdfTransparent')
  alpha=attr.outputs["Alpha"]
  if kind=='emu' and M.get('door_outboard_x'):
   back=N.new('ShaderNodeNewGeometry');mul=N.new('ShaderNodeMath');mul.operation='MULTIPLY';mul.inputs[1].default_value=.32;tree.links.new(alpha,mul.inputs[0])
   clamp=N.new('ShaderNodeClamp');clamp.inputs[1].default_value=.085;clamp.inputs[2].default_value=.25;tree.links.new(mul.outputs[0],clamp.inputs[0])
   pick=N.new('ShaderNodeMixRGB');tree.links.new(back.outputs['Backfacing'],pick.inputs[0]);tree.links.new(alpha,pick.inputs[1]);tree.links.new(clamp.outputs[0],pick.inputs[2]);alpha=pick.outputs[0]
  tree.links.new(alpha,mix.inputs[0]);tree.links.new(tr.outputs[0],mix.inputs[1]);tree.links.new(diff.outputs[0],mix.inputs[2]);surf=mix
 else:surf=diff
 tree.links.new(surf.outputs[0],O.inputs['Surface']);MATS[isglass]=mat;return mat
cache={}
def mesh(k):
 if k in cache:return cache[k]
 a=np.fromfile(src/(k+'.raw'),'<f4').reshape(-1,3,7)[:,[0,2,1],:].reshape(-1,7)
 assert len(a)==M['models'][k]['vertices']
 verts=xyz(a[:,:3]);n=len(verts);f=n//3;me=bpy.data.meshes.new(k)
 me.vertices.add(n);me.vertices.foreach_set('co',verts.ravel())
 me.loops.add(n);me.loops.foreach_set('vertex_index',np.arange(n,dtype='i4'))
 me.polygons.add(f);me.polygons.foreach_set('loop_start',np.arange(0,n,3,dtype='i4'));me.update(calc_edges=True)
 c=me.color_attributes.new(name='source',type='BYTE_COLOR',domain='POINT');c.data.foreach_set('color_srgb',np.ascontiguousarray(a[:,3:7]).ravel())
 # Never estimate smoother normals than FreeCager has. Old snapshots contain face planes only.
 nf=src/(k+'.normals')
 if nf.is_file():
  nr=xyz(np.fromfile(nf,'<f4').reshape(-1,3,3)[:,[0,2,1],:].reshape(-1,3))
  assert len(nr)==n
  me.polygons.foreach_set('use_smooth',np.ones(f,dtype='?'));me.normals_split_custom_set_from_vertices(nr.tolist())
 me.materials.append(material(k.endswith('_glass')));cache[k]=me;return me
objs=[]
def part(k,pos=(0,0,0),rev=False,tag=''):
 o=add(bpy.data.objects.new(k,mesh(k)));o.location=v(pos);o.rotation_euler.z=pi if rev else 0;objs.append((o,tag));return o
def car(j,k):
 # Rigid bodies composed in tangent-frame coordinates (flat studio), not a route simulation.
 base=T['backs'][j]-T['backs'][0]
 rev=(j==4 if kind=='emu' else j==1);sg=-1 if rev else 1
 for suffix in ['','_glass','_interior']:
  if k+suffix in M['models']:part(k+suffix,(0,0,base),rev,'body' if suffix!='_interior' else 'interior')
 for off in T['bogie_offsets'][2*j:2*j+2]:part('bogie_emu' if kind=='emu' else 'bogie_3axle',(0,0,off-T['backs'][0]),False,'bogie')
 if kind=='emu':
  for d in T['doors'][2*j:2*j+2]:
   for lr in [-1,1]:
    for direction in [-1,1]:
     for k1 in ('leaf','leaf_glass'):
      leaf=part(k1,(lr*sg*1.666,2.81,d-T['backs'][0]+sg*direction*.369),rev,'door')
      if M.get('door_outboard_x'):leaf.scale.x=lr
route_views={'station','station_cab','station_passengers'}
route=bool(route_views.intersection(views))
if route and (set(views)-route_views or kind!='emu'):raise ValueError("Choose only station views and the EMU")
for j in range(0 if route else 5 if kind=='emu' else 2):
 car(j,('ES2G_head' if j in (0,4) else 'ES2G_panto' if j in (1,3) else 'ES2G_middle') if kind=='emu' else '2TE25KM_section')
# Station option: every placed train component uses a transform reported by the running
# game, including each bogie and currently open door leaf. Do not straighten this view.
if route:
 B=np.array([[1,0,0,0],[0,0,-1,0],[0,1,0,0],[0,0,0,1]],dtype='f8')
 def mx(d):
  m=np.eye(4);m[:3,:3]=np.asarray(d['cols']).T;m[:3,3]=d['p'];return m
 inv=np.linalg.inv(mx(T['body_transforms'][0]))
 def worldpart(k,mat):
  o=part(k,tag='route');o.matrix_world=Matrix(B@inv@mat@B.T);return o
 for j,body in enumerate(T['body_transforms']):
  k='ES2G_head' if j in (0,4) else 'ES2G_panto' if j in (1,3) else 'ES2G_middle'
  m=mx(body)@(np.diag([-1,1,-1,1]) if j==4 else np.eye(4))
  for su in ['','_glass','_interior']:worldpart(k+su,m)
 for tr in T['bogie_transforms']:worldpart('bogie_emu',mx(tr))
 for lf in T['active_leaves']:
  for k in ['leaf','leaf_glass']:worldpart(k,mx(lf))
 cube=np.array([[-.5,-.5,-.5],[.5,-.5,-.5],[.5,.5,-.5],[-.5,.5,-.5],[-.5,-.5,.5],[.5,-.5,.5],[.5,.5,.5],[-.5,.5,.5]],dtype='f4')
 fs=np.array([[0,2,1],[0,3,2],[4,5,6],[4,6,7],[0,4,7],[0,7,3],[1,2,6],[1,6,5],[3,7,6],[3,6,2],[0,1,5],[0,5,4]],dtype='i4')
 for sec in M['station']:
  buf=np.fromfile(src/('sector_'+str(sec['id'])+'.raw'),'<f4').reshape(-1,16);assert len(buf)==sec['instances']
  mats=buf[:,:12].reshape(-1,3,4);pts=np.einsum('nij,vj->nvi',mats[:,:,:3],cube)+mats[:,:,3][:,None,:]
  vts=np.ascontiguousarray((pts.reshape(-1,3)@inv[:3,:3].T)+inv[:3,3],dtype='f4');n=len(vts);fcount=len(buf)*12
  me=bpy.data.meshes.new('Section '+str(sec['id']));me.vertices.add(n);me.vertices.foreach_set('co',xyz(vts).ravel())
  faces=np.ascontiguousarray((fs[None,:,:]+(np.arange(len(buf),dtype='i4')*8)[:,None,None]).ravel())
  me.loops.add(len(faces));me.loops.foreach_set('vertex_index',faces)
  me.polygons.add(fcount);me.polygons.foreach_set('loop_start',np.arange(0,len(faces),3,dtype='i4'));me.update(calc_edges=True)
  c=me.color_attributes.new(name='source',type='BYTE_COLOR',domain='POINT');c.data.foreach_set('color_srgb',np.ascontiguousarray(np.repeat(buf[:,12:],8,axis=0)).ravel())
  me.materials.append(material(False));add(bpy.data.objects.new(me.name,me))
# Studio floor at actual wheel contact. Separate from model/engine.
bpy.ops.mesh.primitive_plane_add(size=2000,location=(0,0,.345))
floor=bpy.context.object;floor.name='Neutral diagnostic ground';floor.hide_render=route
fm=bpy.data.materials.new('Neutral ground');fm.use_nodes=True;fm.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(.24,.26,.28,1);fm.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value=1;floor.data.materials.append(fm)
def area(name,pos,target,power,size,col):
 data=bpy.data.lights.new(name,'AREA');data.energy=power;data.shape='DISK';data.size=size;data.color=col
 ob=add(bpy.data.objects.new(name,data));ob.location=v(pos);ob.rotation_euler=(v(target)-ob.location).to_track_quat('-Z','Y').to_euler();return ob
area('Large key',(-12,15,-18),(0,2,0),6500,12,(1,.96,.91))
area('Opposite softbox',(9,11,-7),(0,2,-5),3400,10,(.91,.96,1))
area('Overhead fill',(4,17,14),(0,2,10),6900,15,(.95,.98,1))
sun=bpy.data.lights.new('Long fill','SUN');sun.energy=1.35;sun.angle=.18
so=add(bpy.data.objects.new('Long fill',sun));so.rotation_euler=(radians(24),radians(-31),radians(15))
camera=add(bpy.data.objects.new('Review camera',bpy.data.cameras.new('Review optics')));S.camera=camera;camera.data.clip_start=.025;camera.data.clip_end=800
h=T['lengths'][0]/2;b=h
# Offset relative to the physical coupler; coordinate z grows towards the rear.
F=lambda z:z-h
firstbog=T['bogie_offsets'][0]-T['backs'][0]
V={'station':((5.65,2.95,F(-7.3)),(0,2.64,F(2.28)),30.),'hero':((4.85,2.65,F(-5.4)),(0,2.6,F(1.38)),27.0),'front':((.02,2.72,F(-9.5)),(0,2.6,F(1.2)),40.),
 'side':((-32,3.8,0),(0,2.7,.0),32.),'pair':((13,7.3,F(-10)),(0,2.4,F(9)),35.),'roof':((-9,15.2,F(-5.4)),(0,3.6,F(6.6)),31.),
 'cab':((-.8,4.0,F(4.10 if kind=='emu' else 3.48)),(.40,2.95 if kind=='emu' else 3.20,F(2.42 if kind=='emu' else 1.53)),22.),
 'salon':((-.22,3.18,F(8.82)),(.20,2.95,F(16.3)),22.),
 'bogie':((-4.50,1.26,firstbog-2.55),(0,1.12,firstbog),32.),
 'second':((-6.3,4.8,T['lengths'][0]+8.2),(0,3.9,T['lengths'][0]+3),32.),
 'canopy':((-.7,3.65,F(3.9)),(.4,3.2,F(2.2)),27.)}
# Fixed comparison cameras selected to resemble the reference viewpoints. Keep these
# at physical metre coordinates: an updated silhouette is not rescaled into the frame.
# Approximate viewpoint matches, not a reconstruction of unknown reference optics.
V.update({
 'reference_low':((3.75,1.70,F(-6.40)),(-.22,2.77,F(1.0)),38.),
 'reference_front':((-2.30,1.90,F(-10.5)),(.0,2.84,F(1.8)),46.),
 'reference_formation':((17.,4.0,F(-14)),(0,2.45,F(31.5)),30.),
 'reference_flank':((11.,1.76,F(6.7)),(0,2.71,F(19.2)),29.),
 'reference_cab':((-.81,3.98,F(4.03 if kind=='emu' else 3.45)),(.19,2.96 if kind=='emu' else 3.23,F(2.12 if kind=='emu' else 1.65)),24.),
 'reference_cab_wide':((-1.12,3.98,F(4.05 if kind=='emu' else 3.43)),(.24,2.88 if kind=='emu' else 3.13,F(1.95 if kind=='emu' else 1.65)),20.),
 'reference_passengers':((0.07,3.45,F(9.03)),(0.0,3.12,F(18.5)),22.),
 'station_cab':((.67,3.31,F(3.57)),(.42,3.0,F(.7)),21.),
 'station_passengers':((.07,3.45,F(9.03)),(0.0,3.12,F(18.5)),22.),
 # Fixed detail cameras expose the recessed lens rather than judge a
 # tiny lamp in a distant photograph; all before/after positions match.
 'lamp_close':((3.45,2.52,F(-2.95)),(1.05,2.51,F(.75)),60.),
 'mask_close':((.25,2.61,F(-4.75)),(0,2.52,F(.73)),46.),
 'console_close':((-.64,3.82,F(3.98 if kind=='emu' else 3.40)),(.20,2.83 if kind=='emu' else 3.13,F(2.12 if kind=='emu' else 1.65)),26.),
 'console_right':((.63,3.69,F(3.88 if kind=='emu' else 3.42)),(.92,2.88 if kind=='emu' else 3.12,F(2.52 if kind=='emu' else 1.77)),30.),
 'salon_vestibule':((0.07,3.32,F(9.10)),(0.0,3.05,F(16.6)),23.),
 'salon_entry':((.04,3.25,F(8.15)),(0,3.05,F(17)),20.),
 'salon_seats':((.05,3.10,F(11.45)),(1.03,2.60,F(12.33)),28.)
})
# A small diffuse fill in the cab reproduces open-sky fill for the diagnostic.
# No emissive marks, screens, geometry or source logos are painted into the proof.
cabfill=bpy.data.lights.new("Cab review fill",'AREA');cabfill.energy=65;cabfill.shape='DISK';cabfill.size=1.0
cf=add(bpy.data.objects.new("Cab review fill",cabfill));cf.location=v((.25,4.0,F(3.35)));cf.rotation_euler=(v((0,2.6,F(1.45)))-cf.location).to_track_quat('-Z','Y').to_euler()
# These are explicitly diagnostic area sources, not in-game lights.
# Use the same values for every before/after salon review.
salon_views={'salon_vestibule','salon_entry','salon_seats','reference_passengers','station_passengers'}
salonlights=[]
if kind=='emu':
 for z,p in [(10.6,80.),(15.1,70.)]:
  salonlights.append(area('Passenger detail diagnostic fill',(0.,3.8,F(z)),(0,2.1,F(z+1.9)),p,1.35,(1.,1.,.98)))
for view in views:
 for l in salonlights:l.hide_render=view not in salon_views
 cf.hide_render=view not in ('cab','canopy','reference_cab','reference_cab_wide','station_cab','console_close','console_right')
 p,d,l=V[view];camera.location=v(p);camera.rotation_euler=(v(d)-camera.location).to_track_quat('-Z','Y').to_euler();camera.data.lens=l
 solo=view=='bogie'
 for o,tag in objs:o.hide_render=solo and tag!='bogie'
 S.render.filepath=str(out/(kind+'-'+view+'.png'));bpy.ops.render.render(write_still=True)
 print('MAINLINES_PROOF',kind,view,S.render.filepath,flush=True)

