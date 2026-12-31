#!/usr/bin/env python3
"""Retarget CC0 MakeHuman System Assets to the existing Mainlines pose rig.
Offline converter: source meshes/weights/proxies are not redistributed. The
resulting actors use the game's existing Skeleton3D and live animations.
"""
import argparse, gzip, hashlib, json, pathlib, struct
from collections import defaultdict
import numpy as np
from PIL import Image, ImageEnhance
from scipy.spatial.transform import Rotation
A=argparse.ArgumentParser()
A.add_argument('source',type=pathlib.Path)
A.add_argument('out',type=pathlib.Path)
A.add_argument('--style',type=int,default=None)
args=A.parse_args()
P=args.source; OUT=args.out;OUT.mkdir(parents=True,exist_ok=True)
def obj(path):
    v=[];uv=[];faces=[];group=''
    for line in path.read_text().splitlines():
        t=line.split()
        if not t:continue
        if t[0]=='v':v.append(list(map(float,t[1:4])))
        elif t[0]=='vt':uv.append(list(map(float,t[1:3])))
        elif t[0]=='g':group=t[1]
        elif t[0]=='f':
            f=[tuple(int(e)-1 for e in pair.split('/')[:2]) for pair in t[1:]]
            for k in range(1,len(f)-1):faces.append((group,(f[0],f[k],f[k+1])))
    return np.array(v),np.array(uv),faces
base,baseuv,bfaces=obj(P/'base.obj')
skeleton=json.loads((P/'default.mhskel').read_text())
rawweights=json.loads((P/'default_weights.mhw').read_text())
assert skeleton['license']=='CC0' or 'CC0' in skeleton['license'],skeleton['license']
assert 'CC0' in rawweights['license'],rawweights['license']
T=np.array([[0,.92,0],[0,1.00,0],[0,1.48,0],[0,1.53,0],[-.205,1.42,0],[-.219,1.13,0],[.205,1.42,0],[.219,1.13,0],[-.103,.93,0],[-.104,.51,0],[-.104,.095,0],[.103,.93,0],[.104,.51,0],[.104,.095,0]])
def orient(v):
    return np.asarray(v)*np.array([-.10,.10,-.10])+[0,.84488,0]
def sourcejoint(name,flag='head'):
    key=skeleton['bones'][name][flag]
    return orient(base[skeleton['joints'][key]].mean(axis=0))
def boneindex(name):
    side=0 if name.endswith('.L') else 1
    key=name.split('.')[0].lower()
    if key.startswith(('upperarm','shoulder')):return 4+2*side
    if key.startswith(('lowerarm','finger','metacarpal','hand')):return 5+2*side
    if key.startswith('upperleg'):return 8+3*side
    if key.startswith('lowerleg'):return 9+3*side
    if key.startswith(('foot','toe')):return 10+3*side
    if key.startswith(('head','jaw','eye','tongue','face','lip','nose','cheek','brow','ear')):return 3
    if key.startswith('neck'):return 2
    if key.startswith(('root','pelvis')):return 0
    return 1
W=np.zeros((len(base),14))
for name,rows in rawweights['weights'].items():
    for index,value in rows:W[index,boneindex(name)]+=value
W/=W.sum(axis=1,keepdims=True)
assert np.all(np.isfinite(W))
# Retarget each limb axis to the exact existing game's absolute bind
# centers. Axial scale only; cross section/anatomical contours preserved.
A=np.repeat(np.eye(3)[None],14,axis=0);p=np.zeros((14,3));q=np.zeros((14,3))
body_offset=np.array([0,.021,.014]);q[:4]=body_offset
def fit_axis(j,s,e,dest,end):
    v=e-s;u=end-dest
    vn=v/np.linalg.norm(v);un=u/np.linalg.norm(u)
    rot=Rotation.align_vectors(un[None],vn[None])[0].as_matrix()
    stretch=np.eye(3)+(np.linalg.norm(u)/np.linalg.norm(v)-1)*np.outer(vn,vn)
    A[j]=rot@stretch
    p[j]=s;q[j]=dest
for side,suf in enumerate(['.L','.R']):
    a=4+2*side;h=8+3*side
    shoulder=sourcejoint('upperarm01'+suf);elbow=sourcejoint('lowerarm01'+suf);wrist=sourcejoint('lowerarm02'+suf,'tail')
    fit_axis(a,shoulder,elbow,T[a],T[a+1])
    fit_axis(a+1,elbow,wrist,T[a+1],T[a+1]+[0,-.214,0])
    hip=sourcejoint('upperleg01'+suf);knee=sourcejoint('lowerleg01'+suf);ankle=sourcejoint('foot'+suf)
    fit_axis(h,hip,knee,T[h],T[h+1])
    fit_axis(h+1,knee,ankle,T[h+1],T[h+2])
    p[h+2]=ankle;q[h+2]=T[h+2]
def retarget(points,weights):
    v=orient(points)
    trans=np.einsum('bij,vbj->vbi',A,v[:,None,:]-p[None])+q[None]
    return (trans*weights[:,:,None]).sum(axis=1)
def parse_proxy(path):
    ids=[];ws=[];off=[];delete=[];state='';scale=np.ones(3)
    for line in path.read_text().splitlines():
        t=line.split()
        if not t or t[0][0]=='#':continue
        if t[0] in ('x_scale','y_scale','z_scale'):
            k='xyz'.index(t[0][0]);scale[k]=abs(base[int(t[1]),k]-base[int(t[2]),k])/float(t[3])
        elif t[0]=='verts':state='verts'
        elif t[0]=='delete_verts':state='delete'
        elif state=='verts' and t[0].isdigit():
            if len(t)==1:ids.append([int(t[0])]*3);ws.append([1.,0.,0.]);off.append([0.,0.,0.])
            elif len(t)==9:ids.append(list(map(int,t[:3])));ws.append(list(map(float,t[3:6])));off.append(list(map(float,t[6:])))
            else:raise ValueError((path,line))
        elif state=='delete' and t[0].isdigit():
            tokens=t;i=0
            while i<len(tokens):
                if i+2<len(tokens) and tokens[i+1]=='-':delete.extend(range(int(tokens[i]),int(tokens[i+2])+1));i+=3
                else:
                    if tokens[i]!='-':delete.append(int(tokens[i]))
                    i+=1
    ids=np.array(ids);ws=np.array(ws);off=np.array(off)
    fit=(base[ids]*ws[:,:,None]).sum(axis=1)+off*scale
    w=np.maximum((W[ids]*ws[:,:,None]).sum(axis=1),0)
    w/=np.maximum(w.sum(axis=1,keepdims=True),1e-8)
    return fit,w,set(delete)
def meshproxy(directory,name):
    folder=P/'assets'/directory
    path=folder/(name+'.obj');v,uv,f=obj(path)
    fit,w,deleted=parse_proxy(folder/(name+'.mhclo'))
    assert len(v)==len(fit),(name,len(v),len(fit))
    return fit,w,uv,f,deleted,[path,folder/(name+'.mhclo')]
def atlas_tile(sheet,path,x,y,size,shade=1.,hue=None):
    im=Image.open(path).convert('RGBA')
    if shade!=1.:
        alpha=im.getchannel('A');im=ImageEnhance.Brightness(im.convert('RGB')).enhance(shade).convert('RGBA');im.putalpha(alpha)
    if hue is not None:
        a=np.array(im);rgb=a[:,:,:3].astype(float)
        # Recolor garment fabric only, retain photographed creases and seams.
        c=np.array(hue);l=rgb.mean(axis=2,keepdims=True)/128.
        mix=np.clip(rgb.max(axis=2)-rgb.min(axis=2),0,100)[:,:,None]/100.
        rgb=rgb*(1-.65*mix)+np.clip(c*l,0,255)*(.65*mix)
        a[:,:,:3]=rgb.astype('uint8');im=Image.fromarray(a)
    im=im.resize((size-8,size-8),Image.Resampling.LANCZOS)
    sheet.paste(im,(x+4,y+4))
    # Duplicate edge pixels across tile gutters to avoid atlas seams/mips.
    sheet.paste(im.crop((0,0,1,size-8)).resize((4,size-8)),(x,y+4))
    sheet.paste(im.crop((size-9,0,size-8,size-8)).resize((4,size-8)),(x+size-4,y+4))
    sheet.paste(im.crop((0,0,size-8,1)).resize((size-8,4)),(x+4,y))
    sheet.paste(im.crop((0,size-9,size-8,size-8)).resize((size-8,4)),(x+4,y+size-4))
    return np.array([x+4,y+4]),size-8
def pack_mesh(parts,style):
    allv=[];alln=[];alluv=[];allw=[];alli=[];count=0
    for v,w,uv,faces,region in parts:
        if not faces:continue
        pos=retarget(v,w)
        source_faces=np.array([[i for i,t in f] for _,f in faces],dtype=int)
        # Smooth normals at the original topological position. Triangles are
        # reversed for FreeCager clockwise rasterization only after normal calc.
        p0,p1,p2=(pos[source_faces[:,j]] for j in range(3))
        normal=np.cross(p1-p0,p2-p0)
        ns=np.zeros_like(pos)
        for j in range(3):np.add.at(ns,source_faces[:,j],normal)
        ns/=np.maximum(np.linalg.norm(ns,axis=1,keepdims=True),1e-12)
        uniq={}
        for _,f in faces:
            for i,t in (f[0],f[2],f[1]):
                key=(i,t)
                if key not in uniq:
                    uniq[key]=count;count+=1
                    allv.append(pos[i]);alln.append(ns[i])
                    tex=np.array([uv[t,0],1.-uv[t,1]])
                    alluv.append((region[0]+np.clip(tex,0,1)*region[1])/2048.)
                    allw.append(w[i])
                alli.append(uniq[key])
    V=np.asarray(allv,dtype='<f4');N=np.asarray(alln,dtype='<f4');UV=np.asarray(alluv,dtype='<f4');weights=np.array(allw)
    Bones=np.argsort(weights,axis=1)[:,-4:][:,::-1].astype('<i4')
    Weights=np.take_along_axis(weights,Bones,axis=1);Weights/=Weights.sum(axis=1,keepdims=True)
    I=np.array(alli,dtype='<i4')
    assert np.isfinite(V).all() and np.isfinite(Weights).all()
    assert np.min(np.linalg.norm(N,axis=1))>.95
    assert np.max(np.abs(Weights.sum(axis=1)-1))<1e-6
    packed=struct.pack('<4sII',b'MH01',len(V),len(I))+V.tobytes()+N.tobytes()+UV.tobytes()+Bones.tobytes()+Weights.astype('<f4').tobytes()+I.tobytes()
    target=OUT/f'person_{style}.mlhuman'
    target.write_bytes(gzip.compress(packed,compresslevel=9,mtime=0))
    return {'vertices':len(V),'triangles':len(I)//3,'bounds':[V.min(axis=0).tolist(),V.max(axis=0).tolist()],'max_weights':int((Weights>1e-5).sum(axis=1).max()),'weighted_blend_vertices':int(((Weights>1e-5).sum(axis=1)>1).sum()),'sha256':hashlib.sha256(target.read_bytes()).hexdigest()}
sources=set([P/'base.obj',P/'default.mhskel',P/'default_weights.mhw'])
def texture_path(k,name):return P/'assets'/k/name
styles=[('male_casualsuit04','short01','male',1.,None),('female_casualsuit01','bob02','female',1.,None),('male_casualsuit03','short01','male',.9,(80,103,116)),('female_casualsuit02','bob02','female',.91,(100,94,119)),('male_casualsuit04','short01','male',.82,(91,120,87)),('male_elegantsuit01','short01','male',1.0,None)]
report=[]
previous={}
if args.style is not None and (OUT/'manifest.json').exists():
    previous=json.loads((OUT/'manifest.json').read_text());report=[r for r in previous['actors'] if r['style']!=args.style]
    sources.update(P/r['file'] for r in previous['sources'])
for style,(clothing,hair,sex,shade,hue) in enumerate(styles):
    if args.style is not None and style!=args.style:continue
    sheet=Image.new('RGBA',(2048,2048),(255,255,255,255));parts=[]
    suit=meshproxy('clothes/'+clothing,clothing);shoe=meshproxy('clothes/shoes02','shoes02')
    for proxy in [suit,shoe]:sources.update(proxy[-1])
    deleted=suit[4]|shoe[4]
    # Skin: only source body triangles genuinely visible; omit hidden torso
    # and pelvis. This is a clothed public pedestrian, not a naked base.
    def exposed(f):
        ids=[a for a,b in f];p=base[ids].mean(axis=0)
        if any(a in deleted for a in ids):return False
        if style==5:return p[1]>5.60 or abs(p[0])>3.64 and p[1]>.10
        return p[1]>5.60 or abs(p[0])>2.20 and p[1]>1.55 or (clothing=='female_casualsuit02' and p[1]<-1.42 and p[1]>-6.75)
    skin=texture_path('skins/middleage_caucasian_'+sex,'middleage_lightskinned_'+sex+'_diffuse.png');sources.add(skin)
    parts.append((base,W,baseuv,[(g,f) for g,f in bfaces if g=='body' and exposed(f)],atlas_tile(sheet,skin,0,0,1024,shade)))
    specs=[(suit,texture_path('clothes/'+clothing,clothing+'_diffuse.png'),1024,0,1024,1.35 if style==5 else 1.,hue),
           (meshproxy('hair/'+hair,hair),texture_path('hair/'+hair,hair+'_diffuse.png'),0,1024,512,shade,None),
           (meshproxy('eyebrows/eyebrow001','eyebrow001'),texture_path('eyebrows/eyebrow001','eyebrow001.png'),1280,1024,256,shade,None),
           (meshproxy('eyes/low-poly','low-poly'),texture_path('eyes/materials','brown_eye.png'),1024,1024,256,1.,None)]
    if style!=5:specs.insert(1,(shoe,texture_path('clothes/shoes02','shoes02_diffuse.png'),512,1024,512,1.,None))
    for proxy,path,x,y,size,brightness,recolor in specs:
        sources.update(proxy[-1]);sources.add(path)
        v,w,uv,f,_,_=proxy
        parts.append((v,w,uv,f,atlas_tile(sheet,path,x,y,size,brightness,recolor)))
    out=OUT/f'person_{style}.webp';sheet.save(out,'WEBP',quality=86,method=4)
    row=pack_mesh(parts,style);row.update({'style':style,'clothing':clothing,'hair':hair,'mesh':f'person_{style}.mlhuman','atlas':out.name,'atlas_sha256':hashlib.sha256(out.read_bytes()).hexdigest()})
    report.append(row);print(row,flush=True)
(OUT/'manifest.json').write_text(json.dumps({'license':'CC0','base_source':'https://github.com/makehumancommunity/makehuman/tree/a8bc2d54ff0ac92e78ff71431b1023eda42bf482','asset_pack':'https://www.makehumancommunity.org/assets/assetpacks/makehuman_system_assets.html','asset_archive':'https://files.makehumancommunity.org/asset_packs/makehuman_system_assets/makehuman_system_assets_cc0.zip','sources':[{'file':str(x.relative_to(P)),'sha256':hashlib.sha256(x.read_bytes()).hexdigest()} for x in sorted(sources)],'actors':sorted(report,key=lambda r:r['style'])},indent=2))
