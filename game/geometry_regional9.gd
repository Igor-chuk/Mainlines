extends "res://geometry_common.gd"
# Original national passenger stock. Dimensions and independently measured
# profile/joint locations in docs/REGIONAL9_REFERENCES.md. Nothing imported
# from another train, and no operator artwork or actual control software.
const Rail=preload("res://rail.gd")
const Loft=preload("res://geometry_sapsan.gd") # interpolation/normal maths only
const DIGITS=preload("res://geometry_2te25km.gd")
const WHITE:=Color("#cdd0cc")
const SILVER0:=Color("#8f9da5")
const SILVER1:=Color("#b0b9be")
const BLACK0:=Color("#1c272d")
const GRAPHITE:=Color("#49575e")
const GREEN:=Color("#367945")
const LIME:=Color("#82ad4b")
const YELLOW:=Color("#efc53b")
const TEAL0:=Color("#167c72")
const ORANGE:=Color("#e85a35")
const UA_BLUE:=Color("#285985")
const CREAM:=Color("#c3c6b8")
const GLASS0:=Color(.08,.14,.18,.81)
const SIDE_GLASS:=Color(.13,.25,.30,.48)
# d = longitudinal distance behind the foremost body face, in metres;
# bounds measured on independent model-specific elevations/photographs.
# Rail datum = +0.35 in the actual game. Profile height includes rail datum.
const EN_NOSE:=[
 [0.,1.02,.92,1.67],[.17,1.10,.88,1.95],[.42,1.18,.87,2.24],
 [.81,1.26,.90,2.59],[1.35,1.34,.97,2.98],[2.12,1.39,1.01,3.54],
 [2.91,1.423,1.00,4.09],[3.58,1.4415,.96,4.45],[4.20,1.4415,.95,4.58],
 [4.67,1.4415,.95,4.63]]
const BY_NOSE:=[
 [0.,1.28,.92,1.93],[.14,1.42,.88,2.20],[.34,1.52,.88,2.46],
 [.70,1.61,.91,2.91],[1.17,1.68,.93,3.45],[1.74,1.72,.94,4.03],
 [2.45,1.74,.94,4.42],[3.18,1.74,.96,4.60],[3.65,1.74,.96,4.65]]
const UA_NOSE:=[
 [0.,.77,1.24,1.47],[.16,1.08,1.02,1.91],[.37,1.30,.98,2.29],
 [.68,1.49,.98,2.72],[1.17,1.60,1.02,3.27],[1.68,1.68,1.04,3.74],
 [2.30,1.71,1.03,4.27],[2.93,1.71,1.02,4.62],[3.65,1.71,1.02,4.75]]
static var configs:Dictionary={}
static var cached_doors:Dictionary={}
# Scratch caches only for one immutable head construction. Clear after
# generating it; no indefinite per-world memory growth.
static var surface_cache:Dictionary={}
static var front_cache:Dictionary={}
static func data(kind:int)->Dictionary:
 if configs.has(kind):return configs[kind]
 var d:Dictionary
 if kind==6:d={"w":1.4415,"top":4.63,"low":.95,"floor":1.11,"cab":1.62,"endfloor":1.52,"nose":EN_NOSE,"gap":.22,"door_width":1.30,"door_h":2.14,"single":false,"head_axle":3.70,"seat":Color("#3a6e59"),"name":"en76","mark":"EN76  ELF"}
 elif kind==7:d={"w":1.74,"top":4.65,"low":.96,"floor":.95,"cab":1.59,"endfloor":1.25,"nose":BY_NOSE,"gap":.25,"door_width":1.00,"door_h":2.18,"single":true,"head_axle":5.26,"seat":Color("#386950"),"name":"epm","mark":"ЭПм  FLIRT"}
 else:d={"w":1.71,"top":4.75,"low":1.02,"floor":1.73,"cab":1.73,"endfloor":1.73,"nose":UA_NOSE,"gap":.22,"door_width":.95,"door_h":2.13,"single":true,"head_axle":3.75,"seat":Color("#3157a0"),"name":"tarpan","mark":"ЕКр1  ТАРПАН"}
 var lo:float=d.low;var hi:float=d.top;var w:float=d.w
 d.cross=[[lo,.66*w],[lo+.13,.82*w],[lo+.36,.96*w],[lo+.68,w],[hi-1.28,w],[hi-.87,w*.986],[hi-.60,w*.92],[hi-.32,w*.76],[hi-.13,w*.53],[hi-.035,w*.28],[hi,0.]]
 configs[kind]=d;return d
static func head_len(kind:int)->float:return Rail.q(31,kind<<4)*.001
static func head(kind:int,j:int)->bool:return j==0 or j==Rail.q(30,kind)-1
static func driver_back(kind:int)->float:return 5.12 if kind==6 else 4.80 if kind==7 else 4.65
static func driver_x(kind:int)->float:return .45 if kind==6 else .62 if kind==7 else .59
static func roof_y(kind:int)->float:return float(data(kind).top)-.42
static func door_width(kind:int)->float:return float(data(kind).door_width)
static func door_height(kind:int)->float:return float(data(kind).door_h)
static func door_center_y(kind:int)->float:return float(data(kind).floor)+door_height(kind)*.5
static func door_x(kind:int)->float:return float(data(kind).w)-.030
static func single_door(kind:int)->bool:return bool(data(kind).single)
static func local_doors(kind:int,j:int)->Array:
 var key:=kind*16+j
 if cached_doors.has(key):return cached_doors[key]
 var len:float=Rail.q(31,(kind<<4)|j)*.001;var back:float=Rail.q(32,(kind<<4)|j)*.001
 var out:Array=[];var rev:=j==Rail.q(30,kind)-1
 for n in Rail.q(283,kind):
  var z:=Rail.q(33,(kind<<8)|n)*.001-back
  if absf(z)<len*.5-.25:out.append(-z if rev else z)
 out.sort();cached_doors[key]=out;return out
# Physical support pivots in global train-distance (before shell reversal).
# Shared Jacobs bogies sit at actual inter-unit axes, not duplicate wheels.
static func pivots(kind:int,j:int,len:float)->Vector2:
 if kind==6:return Vector2(-len*.5+3.70 if j==0 else -len*.5,len*.5-3.70 if j==3 else len*.5)
 if kind==7:
  var left:float=-len*.5+5.26 if j==0 else -len*.5+3.88 if j==4 else -len*.5
  var right:float=len*.5-4.02 if j==3 else len*.5-5.26 if j==6 else len*.5
  return Vector2(left,right)
 return Vector2(-len*.5+3.96,len*.5-3.96) if j==0 or j==8 else Vector2(-9.50,9.50)
static func floor_local(kind:int,j:int,z:float,len:float)->float:
 var d:=data(kind);var base:float=d.floor
 if kind==8:return base
 var low:=base+(.055 if kind==6 else .10)
 var endzone:=smoothstep(len*.5-3.7,len*.5-1.10,absf(z))
 var result:=lerpf(low,float(d.endfloor),endzone)
 if head(kind,j):
  var dist:=z+len*.5
  result=lerpf(float(d.cab),result,smoothstep(driver_back(kind)+.40,driver_back(kind)+4.0,dist))
 for dz in local_doors(kind,j):result=lerpf(result,base,1.-smoothstep(.72,1.65,absf(z-float(dz))))
 return result
static func shell_width(d:Dictionary,y:float)->float:
 var lo:float=d.low;var hi:float=d.top;var w:float=d.w
 return Loft.loft_value(y,d.cross,1)
static func tube(b:Builder,pts:Array,r:float,c:Color,n:int=10):
 for j in range(1,pts.size()):b.cylinder(pts[j-1],pts[j],r,c,n)
static func nose_point(d:Dictionary,x:float,t:float,len:float)->Vector3:
 var table:Array=d.nose
 var w:=Loft.loft_value(x,table,1);var lo:=Loft.loft_value(x,table,2);var hi:=Loft.loft_value(x,table,3)
 var u:=.5+.5*signf(cos(t))*pow(absf(cos(t)),.63)
 var yy:=lerpf(lo,hi,u)
 var xx:=signf(sin(t))*shell_width(d,lerpf(d.low,d.top,u))*w/float(d.w)
 return Vector3(xx,yy,-len*.5+float(d.gap)+x)
static func nose_normal(d:Dictionary,x:float,t:float,len:float)->Vector3:
 var end:float=d.nose[-1][0]
 var a:=nose_point(d,minf(end,x+.008),t,len)-nose_point(d,maxf(0.,x-.008),t,len)
 var q:=nose_point(d,x,t+.009,len)-nose_point(d,x,t-.009,len)
 var p:=nose_point(d,x,t,len);var c:=Vector3(0,(nose_point(d,x,0.,len).y+nose_point(d,x,PI,len).y)*.5,p.z+.05)
 var n:=q.cross(a).normalized()
 return n if n.dot(p-c)>0. else -n
static func nose_class(kind:int,d:Dictionary,x:float,t:float,p:Vector3)->int:
 var ax:=absf(p.x);var y:=p.y;var theta:=absf(t);var end:float=d.nose[-1][0]
 # Returned surface category has independent actual glass topology.
 if kind==6:
  # Narrow black oval shield, separate sloped side panoramic band.
  var face_w:=lerpf(.82,.66,smoothstep(2.07,4.16,y))
  if y>3.97:face_w*=sqrt(clampf(1.-pow((y-3.97)/.37,2.),0.,1.))
  if x<4.32 and theta<1.65 and ax<face_w and y>1.92 and y<4.33:
   if ax<face_w-.064 and y>2.50 and y<4.16:return 3
   return 2
  if x<1.22 and y>1.75 and y<2.22 and ax<1.11:return 2
  var lower:=Loft.lerp_knots(x,[[.25,2.03],[1.2,2.06],[2.6,2.43],[3.8,2.91],[end,2.63]],1)
  var upper:=Loft.lerp_knots(x,[[.25,2.22],[1.2,2.53],[2.6,3.40],[3.8,3.67],[end,3.28]],1)
  if theta>1.02 and theta<2.10 and y>lower and y<upper:
   if x>2.62 and y>lower+.065 and y<upper-.075 and absf(x-3.69)>.07:return 3
   return 2
  var wave:=lerpf(1.11,2.45,smoothstep(.35,4.6,x))
  if theta>1.35 and y>wave-.40 and y<wave-.20:return 4
  if theta>1.35 and y<wave-.58 and y>1.05:return 4
  if y<1.04:return 1
  if y>3.74:return 0
  return 5
 if kind==7:
  var face:=lerpf(1.10,1.23,smoothstep(2.40,3.90,y))
  if theta<1.67 and ax<face and y>1.85 and y<4.42:
   if y>2.59 and y<3.86 and ax<face-.105:return 3
   if y<2.47 and y>1.99:return 6
   return 2
  if x>2.48 and theta>1.12 and y>2.75 and y<3.49:
   if x>2.66 and y>2.83 and y<3.40 and x<end-.08:return 3
   return 2
  if y<1.68:return 1
  if y>lerpf(3.08,4.06,smoothstep(.95,end,x)):return 7
  return 5
 # Tarpan: upright sloping trapezoidal windshield, fine orange surround,
 # broad curved orange apron and silver separate lower coupling cover.
 var fw:=lerpf(1.03,1.18,smoothstep(2.8,4.28,y))
 if theta<1.48 and ax<fw and y>2.50 and y<4.46:
  if ax<fw-.105 and y>2.95 and y<4.18:return 3
  return 6 if ax>fw-.057 else 2
 if theta<1.58 and y>2.16 and y<=2.50 and ax<1.02:return 6
 if x>2.55 and theta>1.04 and y>2.74 and y<3.49:
  if x>2.72 and y>2.83 and y<3.40:return 3
  return 2
 if y<1.13:return 6
 return 0
static func skin_tri(b:Builder,p:Array,ns:Array,col:Color):
 if (p[2]-p[0]).cross(p[1]-p[0]).length_squared()<1.e-12:return
 var idx:Array=[0,1,2]
 if (p[2]-p[0]).cross(p[1]-p[0]).dot(ns[0]+ns[1]+ns[2])<0.:idx=[0,2,1]
 for k in idx:b.vertices.append(p[k]);b.normals.append(ns[k]);b.colors.append(col)
# Material boundaries are cut into the parametric surface. The earlier
# midpoint-only tessellation produced jagged staircase window borders.
# Intersect each edge by bisection and emit the actual curved polygon;
# same silhouette and support coordinates, no facade image or overlay.
static func class_at(kind:int,d:Dictionary,len:float,uv:Vector2)->int:
 return nose_class(kind,d,uv.x,uv.y,nose_point(d,uv.x,uv.y,len))
static func categorical_clip(poly:Array,kind:int,d:Dictionary,len:float,cat:int)->Array:
 var out:Array=[]
 for j in poly.size():
  var a:Vector2=poly[j];var q:Vector2=poly[(j+1)%poly.size()]
  var in0:bool=class_at(kind,d,len,a)==cat;var in1:bool=class_at(kind,d,len,q)==cat
  if in0!=in1:
   var lo:=a;var hi:=q
   for k in 10:
    var mid:Vector2=(lo+hi)*.5
    if (class_at(kind,d,len,mid)==cat)==in0:lo=mid
    else:hi=mid
   out.append((lo+hi)*.5)
  if in1:out.append(q)
 return out
static func surface_sample(d:Dictionary,len:float,uv:Vector2)->Array:
 var key:=Vector2i(roundi(uv.x*1000000.),roundi(uv.y*1000000.))
 if surface_cache.has(key):return surface_cache[key]
 var item:Array=[nose_point(d,uv.x,uv.y,len),nose_normal(d,uv.x,uv.y,len)]
 surface_cache[key]=item;return item
static func surface_poly(b:Builder,g:Builder,inside:Builder,kind:int,d:Dictionary,len:float,poly:Array,cat:int):
 if poly.size()<3:return
 var ps:Array=[];var ns:Array=[]
 for uv in poly:
  var point:=surface_sample(d,len,uv);ps.append(point[0]);ns.append(point[1])
 var col:Color=[SILVER1,GRAPHITE,BLACK0,GLASS0,GREEN,WHITE,ORANGE,TEAL0][cat];var mesh:=g if cat==3 else b
 for j in range(1,ps.size()-1):
  skin_tri(mesh,[ps[0],ps[j],ps[j+1]],[ns[0],ns[j],ns[j+1]],col)
  # Genuine inner moulded cab liner surrounding glass. Inner colour is
  # physically independent of the exterior livery, unlike the former
  # visible backside of the orange/green shell. Leave transparent panes.
  if cat!=3:
   var ctr:Vector3=(ps[0]+ps[j]+ps[j+1])/3.
   if ctr.y>float(d.cab)+.36 and ctr.z> -len*.5+1.10:
    var lc:=Color("#4b575a") if cat==2 else Color("#a8aeaa") if ctr.y>3.58 else Color("#c4c6b8")
    skin_tri(inside,[ps[0]-ns[0]*.046,ps[j]-ns[j]*.046,ps[j+1]-ns[j+1]*.046],[-ns[0],-ns[j],-ns[j+1]],lc)
static func clipped_triangle(b:Builder,g:Builder,inside:Builder,kind:int,d:Dictionary,len:float,t:Array):
 var categories:Dictionary={}
 for uv in t:categories[class_at(kind,d,len,uv)]=true
 if categories.size()==1:surface_poly(b,g,inside,kind,d,len,t,categories.keys()[0]);return
 for code in categories:surface_poly(b,g,inside,kind,d,len,categorical_clip(t,kind,d,len,code),code)
static func patch(b:Builder,g:Builder,inside:Builder,kind:int,d:Dictionary,len:float,x0:float,x1:float,t0:float,t1:float,depth:int):
 var xm:float=(x0+x1)*.5;var tm:float=(t0+t1)*.5
 var uvs:Array=[Vector2(x0,t0),Vector2(x0,t1),Vector2(x1,t1),Vector2(x1,t0)]
 var center:=Vector2(xm,tm);var cat:=class_at(kind,d,len,center)
 var cs:Array=[]
 for uv in uvs:cs.append(class_at(kind,d,len,uv))
 if cs.min()==cs.max() and cs[0]==cat:
  surface_poly(b,g,inside,kind,d,len,uvs,cat);return
 if depth>0:
  patch(b,g,inside,kind,d,len,x0,xm,t0,tm,depth-1);patch(b,g,inside,kind,d,len,x0,xm,tm,t1,depth-1);patch(b,g,inside,kind,d,len,xm,x1,t0,tm,depth-1);patch(b,g,inside,kind,d,len,xm,x1,tm,t1,depth-1);return
 for j in 4:clipped_triangle(b,g,inside,kind,d,len,[uvs[j],uvs[(j+1)%4],center])
static func theta_at(d:Dictionary,x:float,y:float)->float:
 var lo:=Loft.loft_value(x,d.nose,2);var hi:=Loft.loft_value(x,d.nose,3)
 var u:=clampf(2.*(y-lo)/maxf(hi-lo,.001)-1.,-1.,1.)
 return acos(signf(u)*pow(absf(u),1./.63))
static func fits_xy(d:Dictionary,len:float,x:float,p:Vector2)->bool:
 var lo:=Loft.loft_value(x,d.nose,2);var hi:=Loft.loft_value(x,d.nose,3)
 return p.y>=lo and p.y<=hi and absf(nose_point(d,x,theta_at(d,x,p.y),len).x)+.0001>=absf(p.x)
static func front_coords(d:Dictionary,len:float,p:Vector2)->Vector2:
 var end:float=d.nose[-1][0];var a:=0.;var q:=end
 for j in 25:
  var x:=end*j/24.
  if fits_xy(d,len,x,p):q=x;a=maxf(0.,x-end/24.);break
 for j in 13:
  var m:float=(a+q)*.5
  if fits_xy(d,len,m,p):q=m
  else:a=m
 return Vector2(q,theta_at(d,q,p.y)*(1. if p.x>=0. else -1.))
static func front_point(d:Dictionary,len:float,p:Vector2,offset:float)->Array:
 var key:=Vector2i(roundi(p.x*100000.),roundi(p.y*100000.))
 var sample:Array=[]
 if front_cache.has(key):sample=front_cache[key]
 else:
  if fits_xy(d,len,0.,p):sample=[Vector3(p.x,p.y,-len*.5+float(d.gap)),Vector3.FORWARD]
  else:
   var uv:=front_coords(d,len,p);sample=surface_sample(d,len,uv)
  front_cache[key]=sample
 return [sample[0]+sample[1]*offset,sample[1]]
static func optical_face(b:Builder,d:Dictionary,len:float,center:Vector2,rx:float,ry:float,offset:float,col:Color,angle:float=0.):
 # Curved elliptical lens on the real surface. All interior points share
 # the actual nose profile (not cylindrical lights sticking through it).
 var c:=front_point(d,len,center,offset)
 for k in 32:
  var a0:=TAU*k/32.;var a1:=TAU*(k+1)/32.
  for r in 3:
   var lo:=r/3.;var hi:=(r+1)/3.
   var a:=Vector2(rx*cos(a0),ry*sin(a0)).rotated(angle);var q:=Vector2(rx*cos(a1),ry*sin(a1)).rotated(angle)
   var p0:=front_point(d,len,center+a*lo,offset);var p1:=front_point(d,len,center+q*lo,offset);var p2:=front_point(d,len,center+q*hi,offset);var p3:=front_point(d,len,center+a*hi,offset)
   skin_tri(b,[p0[0],p1[0],p2[0]],[p0[1],p1[1],p2[1]],col);skin_tri(b,[p0[0],p2[0],p3[0]],[p0[1],p2[1],p3[1]],col)
static func optical_path(b:Builder,d:Dictionary,len:float,coords:Array,offset:float,r:float,col:Color):
 var path:Array=[]
 for j in range(coords.size()-1):
  for k in 10:
   var uv:Vector2=coords[j].lerp(coords[j+1],k/10.)
   path.append(front_point(d,len,uv,offset)[0])
 path.append(front_point(d,len,coords[-1],offset)[0])
 tube(b,path,r,col,8)
static func at_height(d:Dictionary,x:float,y:float,side:float,len:float)->Vector3:
 var a:=0.;var z:=PI
 for i in 15:
  var m:float=(a+z)*.5
  if nose_point(d,x,m,len).y>y:a=m
  else:z=m
 var ang:float=(a+z)*.5*side
 return nose_point(d,x,ang,len)+nose_normal(d,x,ang,len)*.024
static func nose(b:Builder,g:Builder,inside:Builder,lamp:Builder,kind:int,d:Dictionary,len:float):
 surface_cache.clear();front_cache.clear()
 var end:float=d.nose[-1][0]
 for j in 56:
  for i in 72:patch(b,g,inside,kind,d,len,end*j/56.,end*(j+1)/56.,-PI+TAU*i/72.,-PI+TAU*(i+1)/72.,2)
 var z:float=-len*.5+float(d.gap);var lo:float=d.nose[0][2];var hi:float=d.nose[0][3]
 # Exact front cap follows the formed lower cheek at the foremost ring.
 # A small recessed generic coupling pocket is physically absent from the
 # visible face on the low-floor types, not a grille applied to a white box.
 var last:=Vector3.ZERO
 for j in 24:
  var y0:=lerpf(lo,hi,j/24.);var y1:=lerpf(lo,hi,(j+1)/24.)
  var a:=nose_point(d,0.,theta_at(d,0.,y0),len);var q:=nose_point(d,0.,theta_at(d,0.,y1),len)
  var yy:float=(y0+y1)*.5;var cut:=.61 if kind!=8 and yy>1.02 and yy<1.73 else 0.
  var cc:=SILVER0 if kind==8 else WHITE if kind==6 else GRAPHITE
  for side in [-1.,1.]:
   if absf(a.x)>cut or absf(q.x)>cut:
    b.quad(Vector3(side*minf(cut,a.x),y0,z),Vector3(side*a.x,y0,z),Vector3(side*q.x,y1,z),Vector3(side*minf(cut,q.x),y1,z),cc,Vector3.FORWARD)
 if kind!=8:
  beveled(b,Vector3(0,1.30,z+.17),Vector3(1.20,.69,.22),.051,BLACK0)
  for side in [-1.,1.]:
   for i in 6:b.block(Vector3(side*.48,1.05+i*.080,z+.030),Vector3(.23,.023,.04),GRAPHITE)
   optical_path(b,d,len,[Vector2(side*.61,1.33),Vector2(side*.73,1.69),Vector2(side*.90,1.90)],.011,.010,GRAPHITE)
  b.cylinder(Vector3(0,1.06,z+.35),Vector3(0,1.06,z-.19),.119,GRAPHITE,20)
  beveled(b,Vector3(0,1.06,z-.17),Vector3(.39,.26,.23),.051,Color("#687578"))
  b.cylinder(Vector3(0,1.06,z-.29),Vector3(0,1.06,z-.31),.092,BLACK0,32,.054)
  # Low under-nose guard with softened ends, visually separate from shell.
  var rings:Array=[]
  for zz in [-.10,.10,.46]:rings.append(chamfer_loop(z+zz,1.01 if zz==.10 else .84,.64,.85,.085))
  b.loft(rings,GRAPHITE)
 else:
  var pts:Array=[]
  for j in 13:pts.append(Vector2(lerpf(-1.11,1.11,j/12.),1.54+.17*sin(PI*j/12.)))
  optical_path(b,d,len,pts,.014,.010,Color("#6b777d"))
  var panel:Array=[Vector2(-.66,1.44),Vector2(-.62,1.69),Vector2(-.49,1.75),Vector2(.49,1.75),Vector2(.62,1.69),Vector2(.66,1.44)]
  optical_path(b,d,len,panel,.015,.008,Color("#7e8b8d"))
  beveled(b,Vector3(0,1.04,z+.25),Vector3(1.47,.28,.60),.078,ORANGE)
 for side in [-1.,1.]:
  if kind==6:
   # Actual horizontal paired optical belt, body-conforming not stickout.
   var c:=Vector2(side*.96,2.14)
   optical_face(b,d,len,c,.244,.145,.014,BLACK0,side*.13)
   for x in [.865,1.055]:
    var a:=Vector2(side*x,2.13)
    optical_face(b,d,len,a,.096,.092,.026,Color("#818f97"))
    optical_face(lamp,d,len,a,.062,.060,.034,Color("#e2dfc8"))
   # Front windshield wiper path on the curved pane.
  elif kind==7:
   var c:=Vector2(side*1.14,2.12)
   optical_face(b,d,len,c,.225,.115,.013,BLACK0)
   for x in [.99,1.16]:
    var a:=Vector2(side*x,2.12)
    optical_face(lamp,d,len,a,.082,.046,.026,Color("#dce4d9"))
   optical_face(b,d,len,Vector2(side*1.00,1.39),.105,.18,.021,BLACK0)
   for j in 5:optical_path(b,d,len,[Vector2(side*.94,1.25+j*.060),Vector2(side*1.06,1.25+j*.060)],.030,.007,GRAPHITE)
  else:
   var c:=Vector2(side*1.31,2.44)
   optical_face(b,d,len,c,.185,.217,.015,Color("#697780"),side*.39)
   optical_face(b,d,len,c,.144,.171,.026,Color("#aeb6b8"),side*.39)
   optical_face(lamp,d,len,c,.096,.114,.036,Color("#e4e6dd"),side*.39)
   optical_face(b,d,len,Vector2(side*.83,2.69),.087,.091,.022,BLACK0)
   optical_face(lamp,d,len,Vector2(side*.83,2.69),.046,.050,.030,Color("#bdc6c5"))
  var wx:=.35 if kind==6 else .49
  var wa:=Vector2(side*wx,2.62 if kind!=8 else 2.98);var wb:=Vector2(side*(wx+.13),3.70 if kind!=8 else 3.92)
  optical_path(b,d,len,[wa,wa.lerp(wb,.53)+Vector2(side*.02,0),wb],.026,.013,BLACK0)
  optical_path(b,d,len,[wb+Vector2(-.12,-.025),wb+Vector2(.12,.025)],.027,.017,BLACK0)
 var head_y:float=4.14 if kind==6 else 4.12 if kind==7 else 4.35
 optical_face(b,d,len,Vector2(0,head_y),.145,.077,.020,BLACK0)
 optical_face(lamp,d,len,Vector2(0,head_y),.086,.041,.034,Color("#e4e7d8"))
 # Small actual destination display beneath top headlamp, deliberately
 # generic destination dots, no proprietary train operating interface.
 var yb:=3.96 if kind==6 else 4.00 if kind==7 else 4.21
 for j in 12:
  var x:float=(j-5.5)*.043
  var p:=front_point(d,len,Vector2(x,yb),.024)
  b.block(p[0],Vector3(.022,.031,.013),Color("#c29e4e"))
 surface_cache.clear();front_cache.clear()
static func paint(kind:int,z:float,y:float)->Color:
 if kind==6:
  var rise:float=2.63+.38*cos(z*.24+.85)
  var ribbon:float=2.05+.19*sin(z*.30)
  if y<1.38:return GRAPHITE
  if y>3.83 and y<4.02:return YELLOW
  if y<rise:
   if absf(y-ribbon)<.115:return WHITE
   return GREEN
  return WHITE
 if kind==7:
  if y<1.64:return GRAPHITE
  if y>2.04 and y<3.58:return SILVER0
  if y>4.02:return TEAL0
  return WHITE
 if y<1.32:return GRAPHITE
 if y>3.68 and y<3.79:return ORANGE
 return SILVER1 if y<2.04 else SILVER0 if y<3.4 and y>2.45 else WHITE
static func opaque_strip(b:Builder,kind:int,d:Dictionary,lr:int,z0:float,z1:float,y0:float,y1:float):
 if y1-y0<.0005 or z1-z0<.0005:return
 var w:float=d.w
 # PESA's actual undulating green/white ribbon. Clip triangular strips
 # at continuous paint heights on each z slice, rather than unaligned
 # rectangular paint patches at every window.
 var n:=maxi(1,ceili((z1-z0)/.24)) if kind==6 else 1
 for j in n:
  var za:=lerpf(z0,z1,j/float(n));var zb:=lerpf(z0,z1,(j+1)/float(n))
  var low_a:Array=[y0,y1];var low_b:Array=[y0,y1]
  var cuts_a:Array=[];var cuts_b:Array=[]
  if kind==6:
   var ra:=2.05+.19*sin(za*.30);var rb:=2.05+.19*sin(zb*.30)
   cuts_a=[1.38,ra-.115,ra+.115,2.63+.38*cos(za*.24+.85),3.83,4.02]
   cuts_b=[1.38,rb-.115,rb+.115,2.63+.38*cos(zb*.24+.85),3.83,4.02]
  else:
   cuts_a=[1.32,1.64,2.04,2.45,3.40,3.58,3.68,3.79,4.02];cuts_b=cuts_a
  for k in cuts_a.size():
   low_a.append(clampf(cuts_a[k],y0,y1));low_b.append(clampf(cuts_b[k],y0,y1))
  low_a.sort();low_b.sort()
  for k in range(low_a.size()-1):
   var ya:float=low_a[k];var yb:float=low_a[k+1];var yc:float=low_b[k];var yd:float=low_b[k+1]
   if yb-ya+yd-yc<.0005:continue
   var col:=paint(kind,(za+zb)*.5,(ya+yb+yc+yd)*.25)
   b.quad(Vector3(lr*w,ya,za),Vector3(lr*w,yc,zb),Vector3(lr*w,yd,zb),Vector3(lr*w,yb,za),col,Vector3(lr,0,0))
static func win_openings(kind:int,d:Dictionary,begin:float,end:float,doors:Array,is_head:bool)->Array:
 var out:Array=[];var dw:float=d.door_width
 for z in doors:out.append([float(z)-dw*.5,float(z)+dw*.5,"door",float(d.floor),float(d.floor)+float(d.door_h)])
 var start:=begin+.36;var wi:=1.24 if kind==6 else 1.23 if kind==7 else 1.42;var pitch:=1.60 if kind==6 else 1.65 if kind==7 else 1.85
 if kind==8 and is_head:
  # Head motor room occupies the central front portion, only aft passenger
  # seating, verified by passenger seating plan (not a generic EMU).
  start=end-5.10
  out.append([begin+.20,minf(begin+1.12,end-7.5),"win",2.84,3.50])
  out.append([begin+1.22,minf(begin+3.76,end-7.0),"grille",2.2,3.40])
 for i in 32:
  var z:=start+wi*.5+i*pitch
  if z+wi*.5>end-.42:break
  var valid:=true
  for a in out:
   if z+wi*.5>float(a[0])-.12 and z-wi*.5<float(a[1])+.12:valid=false
  if valid:
   var high:=smoothstep(5.2,7.8,absf(z)) if kind==7 else 0.
   var y:=2.56+.31*high if kind==7 else 2.70 if kind==6 else 2.76
   var hh:=.53 if kind==6 else .49 if kind==7 else .47
   out.append([z-wi*.5,z+wi*.5,"win",y-hh,y+hh])
 out.sort_custom(func(a,c):return a[0]<c[0]);return out
static func flank(b:Builder,g:Builder,kind:int,d:Dictionary,len:float,begin:float,end:float,doors:Array,is_head:bool):
 var w:float=d.w;var low:float=d.low;var top:float=d.top
 var roof_start:float=top-(1.09 if kind!=8 else .82);var side_low:float=low+.48
 var openings:=win_openings(kind,d,begin,end,doors,is_head)
 for lr in [-1,1]:
  var cursor:=begin
  for o in openings:
   var za:float=maxf(begin,o[0]);var zb:float=minf(end,o[1])
   if zb<=za+.03 or za<cursor-.01:continue
   opaque_strip(b,kind,d,lr,cursor,za,side_low,roof_start)
   if o[2]=="door":
    var ya:float=o[3];var yb:float=o[4]
    opaque_strip(b,kind,d,lr,za,zb,maxf(side_low,yb),roof_start)
    for z in [za,zb]:
     beveled(b,Vector3(lr*(w-.025),(ya+yb)*.5,z),Vector3(.095,yb-ya+.025,.067),.018,BLACK0)
    b.block(Vector3(lr*(w-.018),yb, (za+zb)*.5),Vector3(.09,.065,zb-za),BLACK0)
    b.block(Vector3(lr*(w-.045),ya-.028,(za+zb)*.5),Vector3(.18,.051,zb-za),ALLOY)
    # Platform-facing threshold is visible as actual metal and step.
    beveled(b,Vector3(lr*(w-.12),ya-.11,(za+zb)*.5),Vector3(.26,.06,zb-za-.09),.02,Color("#bdc1b6"))
   elif o[2]=="grille":
    opaque_strip(b,kind,d,lr,za,zb,side_low,roof_start)
    beveled(b,Vector3(lr*(w+.014),2.79,(za+zb)*.5),Vector3(.045,1.15,zb-za),.022,GRAPHITE)
    for k in 12:b.block(Vector3(lr*(w+.045),2.30+k*.085,(za+zb)*.5),Vector3(.022,.031,zb-za-.12),BLACK0)
   else:
    var ya:float=o[3];var yb:float=o[4];opaque_strip(b,kind,d,lr,za,zb,side_low,ya);opaque_strip(b,kind,d,lr,za,zb,yb,roof_start)
    window(b,g,lr,w,za,zb,ya,yb,ya,yb,BLACK0,zb-za)
   cursor=zb
  opaque_strip(b,kind,d,lr,cursor,end,side_low,roof_start)
  # Roof shoulder continues the body crown; include the narrow PESA
  # yellow stripe as actual bounded material geometry above side windows.
  var rooflevels:Array=[]
  for i in 15:rooflevels.append(lerpf(roof_start,top,i/14.))
  if kind==6:rooflevels.append_array([3.70,3.83])
  rooflevels.sort()
  for i in range(rooflevels.size()-1):
   var ya:float=rooflevels[i];var yb:float=rooflevels[i+1]
   if yb<=ya+.0001:continue
   var pa:=Vector3(lr*shell_width(d,ya),ya,begin);var pb:=Vector3(lr*shell_width(d,yb),yb,begin)
   var m:float=(ya+yb)*.5
   var col:=TEAL0 if kind==7 else YELLOW if kind==6 and m>3.70 and m<3.83 else SILVER0
   b.quad(pa,pb,pb+Vector3.BACK*(end-begin),pa+Vector3.BACK*(end-begin),col,Vector3(lr*(yb-ya),absf(pb.x-pa.x),0.))
  var sections:Array=[];var cursor2:=begin
  for z in doors:
   if z-float(d.door_width)*.5>cursor2:sections.append([cursor2,z-float(d.door_width)*.5])
   cursor2=z+float(d.door_width)*.5
  if cursor2<end:sections.append([cursor2,end])
  for seg in sections:
   for j in 5:
    var ya:=lerpf(low,side_low,j/5.);var yb:=lerpf(low,side_low,(j+1)/5.)
    var p:=Vector3(lr*shell_width(d,ya),ya,seg[0]);var q:=Vector3(lr*shell_width(d,yb),yb,seg[0])
    b.quad(p,q,q+Vector3.BACK*(seg[1]-seg[0]),p+Vector3.BACK*(seg[1]-seg[0]),GRAPHITE,Vector3(lr*(yb-ya),-absf(q.x-p.x),0))
  # Panel seam, latch handles and passenger indicators in the actual scale.
  for z in range(ceili(begin+1.),floori(end-.6),3):
   var clear:=true
   for dz in doors:
    if absf(z-float(dz))<1.1:clear=false
   if clear:
    b.block(Vector3(lr*(w-.018),1.37,z),Vector3(.043,.178,.82),GRAPHITE)
    b.block(Vector3(lr*(w+.013),1.44,z+.24),Vector3(.018,.035,.11),ALLOY)
  for z in doors:
   b.cylinder(Vector3(lr*(w+.005),float(d.floor)+1.08,z+float(d.door_width)*.5+.13),Vector3(lr*(w+.033),float(d.floor)+1.08,z+float(d.door_width)*.5+.13),.045,BLACK0,16)
   b.cylinder(Vector3(lr*(w+.033),float(d.floor)+1.08,z+float(d.door_width)*.5+.13),Vector3(lr*(w+.038),float(d.floor)+1.08,z+float(d.door_width)*.5+.13),.026,Color("#6bd388"),16)
 # Main structural underframe is lower than passengers, not opaque through floor.
 beveled(b,Vector3(0,low+.10,(begin+end)*.5),Vector3(w*1.38,.22,end-begin),.059,GRAPHITE)
static func bellows(b:Builder,d:Dictionary,z:float,dir:float,fy:float):
 var w:float=d.w
 for lr in [-1.,1.]:
  beveled(b,Vector3(lr*(w+.53)*.5,(fy+d.top-.40)*.5,z),Vector3(w-.53,d.top-.40-fy,.13),.03,WHITE)
  for j in 4:
   beveled(b,Vector3(lr*.55,fy+1.02,z+dir*(.025+j*.048)),Vector3(.14,2.09,.065),.018,BLACK0)
  b.block(Vector3(lr*(w-.25),fy+.96,z+dir*.074),Vector3(.13,1.83,.086),GRAPHITE)
 b.block(Vector3(0,fy-.055,z+dir*.11),Vector3(1.18,.10,.26),GRAPHITE)
 b.block(Vector3(0,fy+2.10,z+dir*.11),Vector3(1.20,.12,.25),BLACK0)
static func roofgear(b:Builder,kind:int,j:int,d:Dictionary,len:float,begin:float,end:float):
 var y:float=d.top;var panto:bool=j in ([1,2] if kind==6 else [2,5] if kind==7 else [0,8])
 for k in 2:
  var z:=lerpf(begin,end,.30+k*.43);var size:=minf(2.4,(end-begin)*.24)
  beveled(b,Vector3(0,y+.055,z),Vector3(1.62,.23,size),.068,GRAPHITE if kind!=8 else SILVER0)
  for lr in [-1.,1.]:
   for i in 12:b.block(Vector3(lr*.815,y+.074,z-size*.43+i*size*.86/11.),Vector3(.027,.12,.040),BLACK0)
 if panto:
  var z:=lerpf(begin,end,.50)
  for lr in [-1.,1.]:
   for zz in [-.63,.65]:
    for i in 5:b.cylinder(Vector3(lr*.51,y+.11+i*.045,z+zz),Vector3(lr*.51,y+.139+i*.045,z+zz),.083,Color("#9d806a"),12)
   tube(b,[Vector3(lr*.46,y+.36,z-.58),Vector3(lr*.30,y+.92,z+.27),Vector3(lr*.18,6.12,z-.06)],.043,GRAPHITE,12)
  b.block(Vector3(0,y+.34,z),Vector3(1.16,.11,1.42),BLACK0)
  b.cylinder(Vector3(-.84,6.10,z-.06),Vector3(.84,6.10,z-.06),.030,GRAPHITE,12)
  b.block(Vector3(0,6.145,z-.06),Vector3(1.75,.034,.105),BLACK0)
static func soft_loft(b:Builder,x:float,z:float,y:float,table:Array,c:Color,dir:float=1.):
 # Padded sculpted volumes: each section is a superellipse, continuous
 # smooth normal interpolation. Genuine shape, not cuboids with paint.
 var rings:Array=[];var nr:=20
 for v in table:
  var ring:Array=[]
  for i in nr:
   var a:=TAU*i/nr;var sn:=sin(a);var cs:=cos(a)
   var rx:float=v[1];var rz:float=v[2];var zz:float=v[3]
   var p:=Vector3(x+rx*signf(cs)*pow(absf(cs),.65),y+float(v[0]),z+dir*(zz+rz*signf(sn)*pow(absf(sn),.72)))
   var n:=Vector3(cs/maxf(rx,.01),0.,dir*sn/maxf(rz,.01)).normalized()
   ring.append([p,n])
  rings.append(ring)
 for j in range(rings.size()-1):
  for i in nr:
   var k:=(i+1)%nr
   var a:Array=rings[j][i];var q:Array=rings[j][k];var r:Array=rings[j+1][k];var t:Array=rings[j+1][i]
   skin_tri(b,[a[0],q[0],r[0]],[a[1],q[1],r[1]],c)
   skin_tri(b,[a[0],r[0],t[0]],[a[1],r[1],t[1]],c)
 for j in [0,rings.size()-1]:
  var v:Array=table[j];var p:=Vector3(x,y+float(v[0]),z+dir*float(v[3]))
  for i in nr:
   var k:=(i+1)%nr
   b.tri(p,rings[j][i][0],rings[j][k][0],c,Vector3.DOWN if j==0 else Vector3.UP)
static func padded_seat(b:Builder,x:float,z:float,y:float,w:float,c:Color,biz:bool=false,dir:float=1.):
 var base:float=w*.5
 # Underframe and sculpted polymer shell separated from textile padding.
 b.cylinder(Vector3(x,y+.045,z),Vector3(x,y+.28,z),.052,GRAPHITE,12)
 beveled(b,Vector3(x,y+.27,z),Vector3(w*.78,.104,.48),.035,GRAPHITE)
 soft_loft(b,x,z,y,[[.307,base*.69,.21,0.],[.350,base*.96,.276,.018],[.405,base,.295,.022],[.466,base*.95,.267,.015],[.490,base*.70,.200,.005]],c,dir)
 # Ergonomic reclining back, shaped lumbar, shoulders and separately
 # padded upper headrest with subtle real upholstery seams.
 soft_loft(b,x,z,y,[[.40,base*.73,.050,-.22],[.49,base*.94,.085,-.25],[.64,base,.105,-.285],[.84,base*.94,.101,-.298],[1.04,base*.96,.093,-.332],[1.18,base*.92,.096,-.359],[1.27,base*.74,.081,-.377],[1.30,base*.52,.06,-.385]],c.darkened(.07),dir)
 soft_loft(b,x,z,y,[[1.17,base*.66,.075,-.348],[1.23,base*.80,.101,-.359],[1.33,base*.83,.101,-.374],[1.42,base*.66,.083,-.392],[1.445,base*.38,.052,-.394]],Color("#434d4c") if not biz else Color("#c4c0af"),dir)
 for lr in [-1.,1.]:
  tube(b,[Vector3(x+lr*base*.88,y+.53,z-dir*.205),Vector3(x+lr*base*.91,y+.76,z-dir*.200),Vector3(x+lr*base*.86,y+1.07,z-dir*.258),Vector3(x+lr*base*.68,y+1.25,z-dir*.316)],.005,c.lightened(.11),7)
  b.cylinder(Vector3(x+lr*base,y+.49,z-dir*.19),Vector3(x+lr*(base+.029),y+.69,z-dir*.17),.025,GRAPHITE,10)
  beveled(b,Vector3(x+lr*(base+.018),y+.665,z+dir*.018),Vector3(.064,.074,.365),.025,Color("#4e5a5b"))
 # Small rear fold-table panel and metal hinge; no obstruction to the aisle.
 beveled(b,Vector3(x,y+.90,z-dir*.430),Vector3(w*.67,.235,.036),.016,Color("#737e7d"))
 b.block(Vector3(x,y+.79,z-dir*.459),Vector3(w*.43,.018,.025),ALLOY)
static func interior(b:Builder,kind:int,j:int,d:Dictionary,len:float,begin:float,end:float,doors:Array,is_head:bool)->Array:
 var w:float=d.w;var top:float=d.top
 var start:float=-len*.5+1.65 if is_head else begin
 # Every visible floor strip follows the same low-floor/ramp function
 # queried by the first-person walking camera and avatar.
 var steps:=maxi(2,ceili((end-start)/.26))
 for k in steps:
  var z0:=lerpf(start,end,k/float(steps));var z1:=lerpf(start,end,(k+1)/float(steps))
  var f0:=floor_local(kind,j,z0,len);var f1:=floor_local(kind,j,z1,len)
  b.quad(Vector3(-w+.12,f0,z0),Vector3(w-.12,f0,z0),Vector3(w-.12,f1,z1),Vector3(-w+.12,f1,z1),Color("#626c6b"),Vector3(0,1.,-(f1-f0)/(z1-z0)))
 var passenger_start:=maxf(begin,-len*.5+(driver_back(kind)+1.05)) if is_head else begin
 if kind==8 and is_head:passenger_start=end-5.62
 var opens:=win_openings(kind,d,begin,end,doors,is_head)
 for lr in [-1,1]:
  var cur:=passenger_start
  for o in opens:
   var z0:float=maxf(passenger_start,o[0]);var z1:float=minf(end,o[1])
   if z1<=z0+.01 or z0<cur:continue
   side_quad(b,-lr,-w+.10,cur,z0,float(d.floor)+.14,top-.70,CREAM)
   if o[2]=="win":
    side_quad(b,-lr,-w+.10,z0,z1,float(d.floor)+.14,o[3],CREAM)
    side_quad(b,-lr,-w+.10,z0,z1,o[4],top-.70,CREAM)
    b.block(Vector3(lr*(w-.105),float(o[3])-.035,(z0+z1)*.5),Vector3(.11,.069,z1-z0),Color("#bfc8bf"))
   cur=z1
  side_quad(b,-lr,-w+.10,cur,end,float(d.floor)+.14,top-.70,CREAM)
  for k in 8:
   var t0:float=k/8.;var t1:float=(k+1)/8.;var pa:=Vector3(lr*lerpf(w-.10,0.,t0),top-.70+.31*sin(t0*PI*.5),passenger_start);var pb:=Vector3(lr*lerpf(w-.10,0.,t1),top-.70+.31*sin(t1*PI*.5),passenger_start)
   b.quad(pa,pb,pb+Vector3.BACK*(end-passenger_start),pa+Vector3.BACK*(end-passenger_start),CREAM,Vector3(-lr*.25,-1.,0.))
  beveled(b,Vector3(lr*(w-.42),top-.82,(passenger_start+end)*.5),Vector3(.53,.095,end-passenger_start),.03,Color("#adb7b4"))
  b.block(Vector3(lr*(w-.72),top-.52,(passenger_start+end)*.5),Vector3(.105,.036,end-passenger_start),Color("#e9e4ce"))
  tube(b,[Vector3(lr*(w-.70),top-.785,passenger_start+.08),Vector3(lr*(w-.70),top-.785,end-.08)],.025,Color("#75868a"),12)
  for z in range(ceili(passenger_start+.51),floori(end-.33),1):
   for j0 in 6:b.block(Vector3(lr*(w-.57+j0*.072),top-.872,z),Vector3(.038,.013,.21),Color("#929a96"))
  for z in range(ceili(passenger_start+.55),floori(end-.30),2):
   b.block(Vector3(lr*(w-.52),top-.80,z),Vector3(.054,.20,.048),ALLOY)
 for z in doors:
  var f:float=d.floor
  for lr in [-1.,1.]:
   for dz in [-float(d.door_width)*.5-.10,float(d.door_width)*.5+.10]:
    tube(b,[Vector3(lr*(w-.22),f+.30,z+dz),Vector3(lr*(w-.22),f+1.73,z+dz)],.024,ALLOY)
    b.block(Vector3(lr*(w-.105),f+.99,z+dz),Vector3(.075,1.84,.12),CREAM)
 var seats_:Array=[]
 var biz:bool=kind==7 and j==0 or kind==8 and j in [1,7]
 var buffet:bool=kind==7 and j==3 or kind==8 and j==4
 var seatw:float=.43 if kind==6 else .49 if kind==7 else .50
 var rowstep:=.91 if kind==6 else 1.04 if kind==7 else 1.07
 for i in 36:
  var z:=passenger_start+.70+i*rowstep
  if z>end-.72:break
  var allowed:=true
  for dz in doors:
   if absf(z-float(dz))<float(d.door_width)*.5+.72:allowed=false
  if not allowed or buffet and z>0.8:continue
  if kind==6 and j==0 and z>0.8 and z<3.6:continue
  var fy:=floor_local(kind,j,z,len)
  var col:Color=d.seat;var outer:=w-.42;var inner:=w-.94
  for x in [-outer,-inner,inner,outer]:
   if biz and x>0. and x==outer:continue
   padded_seat(b,x,z,fy,seatw,col,biz)
   seats_.append(Vector3(x,fy+.46,z))
  if i%4==1:
   for lr in [-1.,1.]:
    beveled(b,Vector3(lr*(w-.66),fy+.79,z+.52),Vector3(.93 if kind!=6 else .78,.052,.48),.035,CREAM)
    b.cylinder(Vector3(lr*(w-.23),fy+.10,z+.52),Vector3(lr*(w-.23),fy+.76,z+.52),.039,ALLOY,10)
 if buffet:
  var fy:=floor_local(kind,j,3.,len)
  beveled(b,Vector3(w-.57,fy+.60,3.25),Vector3(.82,1.10,4.00),.055,GRAPHITE)
  beveled(b,Vector3(w-.57,fy+1.17,3.25),Vector3(.94,.09,4.05),.04,CREAM)
  for z in [2.,3.,4.]:
   b.cylinder(Vector3(w-1.07,fy+.05,z),Vector3(w-1.07,fy+.65,z),.045,ALLOY,16)
   b.cylinder(Vector3(w-1.07,fy+.64,z),Vector3(w-1.07,fy+.75,z),.21,d.seat,20)
 elif kind==6 and j==0:
  # accessible bay / bike racks and grab rails instead of blocking seats.
  for z in [1.25,2.08,2.91]:tube(b,[Vector3(-w+.20,1.28,z),Vector3(-w+.20,2.26,z)],.025,ALLOY)
 if is_head and kind==8:
  var fy:float=d.cab
  for lr in [-1.,1.]:
   # Authored nonfunctional traction cabinets leave central walking corridor.
   beveled(b,Vector3(lr*(w-.62),fy+1.06,(passenger_start-len*.5+driver_back(kind)+1.2)*.5),Vector3(.99,2.12,maxf(.25,passenger_start+len*.5-driver_back(kind)-1.2)),.04,GRAPHITE)
 return seats_
static func display_panel(b:Builder,c:Vector3,w:float,h:float,main_:bool,kind:int):
 beveled(b,c,Vector3(w+.065,h+.06,.117),.032,BLACK0)
 var panel:=c+Vector3.BACK*.066
 b.block(panel,Vector3(w-.012,h-.012,.010),Color("#284967") if main_ and kind==6 else Color("#294954"))
 # Physical side keys (not an actual proprietary operating interface).
 for lr in [-1.,1.]:
  for j in 5:
   var xy:=Vector3(c.x+lr*(w+.026)*.5,c.y-h*.39+j*h*.195,c.z+.078)
   beveled(b,xy,Vector3(.023,.026,.015),.004,Color("#7b8986"))
 for i in 6:
  b.block(Vector3(c.x-w*.41+i*w*.164,c.y-h*.50+.012,c.z+.080),Vector3(.027,.017,.018),Color("#b2bbb0"))
 if not main_:
  var pts:Array=[]
  for j in 5:
   var yy:=c.y+h*.31-j*h*.137;var x0:=c.x-w*.34
   b.block(Vector3(x0+w*.17,yy,c.z+.076),Vector3(w*.34,.009,.012),Color("#527c77"))
   b.block(Vector3(c.x+w*.27,yy,c.z+.077),Vector3(w*.106,.013,.012),Color("#b59960") if j==2 else Color("#83a8a2"))
  for j in 5:
   var hh:float=.02+h*.20*(.5+.5*sin(j*1.7))
   b.block(Vector3(c.x-w*.28+j*w*.13,c.y-h*.29+hh*.5,c.z+.078),Vector3(w*.045,hh,.012),Color("#648a92"))
 else:
  var at:=c+Vector3(0,.01,.081)
  var r:=minf(w,h)*.40
  var path:Array=[]
  for i in 25:
   var ang:=lerpf(-2.31,2.31,i/24.)
   path.append(at+Vector3(sin(ang),cos(ang),0)*r)
  tube(b,path,.005,Color("#588aaf"),8)
  for i in 11:
   var ang:=lerpf(-2.31,2.31,i/10.);var v:=Vector3(sin(ang),cos(ang),0)
   tube(b,[at+v*(r-.020),at+v*(r+.005)],.0037,Color("#cfd8da"),6)
  DIGITS.te25_label_center(b,[at,Vector3.RIGHT,Vector3.UP,Vector3.BACK],"KM/H",0,-r*.63,.023,Color("#d4e4e0"),.001)
static func analog_dial(b:Builder,c:Vector3,r:float,d:Dictionary,dynamic:bool=false):
 b.cylinder(c-Vector3.BACK*.044,c+Vector3.BACK*.027,r+.012,BLACK0,36)
 b.cylinder(c+Vector3.BACK*.027,c+Vector3.BACK*.034,r-.013,Color("#d7d9c8"),36)
 for i in 13:
  var a:=lerpf(-2.36,2.36,i/12.);var v:=Vector3(sin(a),cos(a),0)
  tube(b,[c+v*r*.64+Vector3.BACK*.037,c+v*r*.79+Vector3.BACK*.037],.0026,GRAPHITE,6)
 var pivot:=c+Vector3.BACK*.043
 var mark:=b.vertices.size()
 tube(b,[pivot-Vector3.UP*r*.13,pivot+Vector3.UP*r*.66],.0042,Color("#ac3c30"),8)
 b.cylinder(pivot-Vector3.BACK*.002,pivot+Vector3.BACK*.014,.010,GRAPHITE,18)
 if dynamic:
  split_control(b,mark,pivot,d.name+"_pressure")
  saved[d.name+"_pressure"].axis=Vector3.BACK
static func cab(b:Builder,kind:int,d:Dictionary,len:float):
 var back:=driver_back(kind);var f:float=d.cab;var w:float=d.w;var z:float=-len*.5+back-1.10
 # Actual major variants of the publicly photographed console silhouette.
 var console:Color=Color("#b1b8b6") if kind==6 else Color("#46595c") if kind==7 else Color("#cbc9bd")
 var fascia:Color=Color("#343e42") if kind==6 else Color("#3d5059") if kind==7 else Color("#426277")
 var trim:Color=Color("#576267")
 var curve:=.49 if kind==6 else .32 if kind==7 else .56
 var rear:float=.46 if kind!=8 else .60
 var railpath:Array=[]
 for k in 24:
  var x0:float=lerpf(-w+.14,w-.14,k/24.);var x1:float=lerpf(-w+.14,w-.14,(k+1)/24.)
  var a:=Vector3(x0,f+.90,z+curve*pow(absf(x0)/w,2.));var q:=Vector3(x1,f+.90,z+curve*pow(absf(x1)/w,2.))
  var r:=a+Vector3(0,.46,-.135);var t:=q+Vector3(0,.46,-.135)
  b.quad(a,q,t,r,fascia,Vector3(0,.48,.87))
  b.quad(a,q,q+Vector3.BACK*rear,a+Vector3.BACK*rear,console,Vector3.UP)
  b.quad(a+Vector3.BACK*rear,q+Vector3.BACK*rear,q+Vector3.BACK*rear-Vector3.UP*.56,a+Vector3.BACK*rear-Vector3.UP*.56,console.darkened(.22),Vector3.BACK)
  b.quad(r,t,t+Vector3.FORWARD*.18,r+Vector3.FORWARD*.18,trim,Vector3.UP)
  railpath.append(a+Vector3.BACK*rear+Vector3.UP*.018)
 tube(b,railpath,.028,fascia,12)
 # Driver knee recess, front support, two shallow cabinets and pedals.
 beveled(b,Vector3(driver_x(kind),f+.265,z+.02),Vector3(.85,.45,.43),.048,Color("#343f44"))
 for x in [-1.,1.]:
  beveled(b,Vector3(x*(w-.45),f+.35,z+.33),Vector3(.48,.62,.56),.042,console.darkened(.20))
  b.block(Vector3(x*(w-.45),f+.40,z+.624),Vector3(.31,.28,.018),fascia)
  b.block(Vector3(x*(w-.45),f+.48,z+.640),Vector3(.14,.021,.033),ALLOY)
 for x in [-.23,.23]:beveled(b,Vector3(driver_x(kind)+x,f+.095,z+.19),Vector3(.17,.13,.26),.023,GRAPHITE)
 # Layouts are deliberately visually specific without duplicating safety
 # interfaces. Only the simulator speed and pedal demand are live.
 var screens:Array=[];var main_x:float=.24
 if kind==6:
  screens=[[-.88,.37,.31,false],[-.27,.50,.36,false],[.35,.49,.39,true],[1.08,.32,.28,false]];main_x=.35
 elif kind==7:
  screens=[[-.91,.54,.35,false],[-.23,.49,.34,false],[.40,.53,.39,true],[1.10,.44,.32,false]];main_x=.40
 else:
  screens=[[-.93,.53,.36,false],[-.26,.55,.39,false],[.38,.55,.39,true]];main_x=.38
 for row in screens:
  var x:float=row[0]
  var zz:float=z+curve*pow(absf(x)/w,2.)-.070
  var c:=Vector3(x,f+1.155,zz)
  display_panel(b,c,row[1],row[2],row[3],kind)
  if row[3]:saved[d.name+"_speed_anchor"]=c+Vector3(0,.01,.085)
 if kind==6:
  analog_dial(b,Vector3(.77,f+1.24,z+.08),.090,d,true)
  analog_dial(b,Vector3(.77,f+1.04,z+.10),.080,d)
 elif kind==7:
  analog_dial(b,Vector3(.80,f+1.04,z+.075),.080,d,true)
  analog_dial(b,Vector3(-1.36,f+1.19,z+.16),.087,d)
 else:
  analog_dial(b,Vector3(.99,f+1.24,z+.12),.101,d,true)
  analog_dial(b,Vector3(.99,f+1.02,z+.14),.089,d)
  for j in 10:
   var x:float=1.22+(j%3)*.10;var yy:float=f+1.03+floorf(j/3.)*.085
   b.cylinder(Vector3(x,yy,z+.20),Vector3(x,yy,z+.235),.027,BLACK0,14)
   b.cylinder(Vector3(x,yy,z+.236),Vector3(x,yy,z+.244),.019,[Color("#b44c41"),Color("#c5b958"),Color("#669e6e")][j%3],14)
 for i in 2:
  var px:float=driver_x(kind)+(-.29 if i==0 else .30)
  var p:=Vector3(px,f+.94,z+.31+curve*.08)
  beveled(b,p-Vector3.UP*.024,Vector3(.22,.038,.34),.025,fascia)
  b.cylinder(p-Vector3.UP*.035,p,.070,BLACK0,20)
  var mark:=b.vertices.size()
  tube(b,[p,p+Vector3.UP*.13,p+Vector3(.028,.185,.045)],.023,GRAPHITE,12)
  beveled(b,p+Vector3(.028,.186,.045),Vector3(.143,.080,.095),.030,BLACK0)
  split_control(b,mark,p,d.name+("_power" if i==0 else "_brake"))
 for row in 2:
  for k in 7:
   var x:=lerpf(-w+.30,w-.30,k/6.);var zz:=z+.22+row*.16+curve*pow(absf(x)/w,2.)
   if absf(x-driver_x(kind))<.64 and row==1:continue
   b.cylinder(Vector3(x,f+.90,zz),Vector3(x,f+.924,zz),.027,GRAPHITE,14)
   b.cylinder(Vector3(x,f+.924,zz),Vector3(x,f+.936,zz),.020,[Color("#b04e44"),Color("#d0b266"),Color("#7c9f73"),Color("#bac5c3")][(k+row)%4],14)
 # Larger visible controls are sculpted and recessed into generic plate.
 for lr in [-1.,1.]:
  var x:float=lr*(w-.28);var zz:float=z+.43+curve*.45
  beveled(b,Vector3(x,f+.926,zz),Vector3(.26,.055,.34),.021,fascia)
  b.cylinder(Vector3(x,f+.955,zz),Vector3(x,f+1.025,zz),.061,GRAPHITE,18)
  b.cylinder(Vector3(x,f+1.025,zz),Vector3(x,f+1.063,zz),.069,Color("#ae3f33"),20)
 for pos in [[-.52,back+.20],[driver_x(kind),back]]:
  var x:float=pos[0];var zz:float=-len*.5+float(pos[1])
  padded_seat(b,x,zz,f,.55,Color("#414a4e"),true,-1.)
  b.cylinder(Vector3(x,f+.04,zz),Vector3(x,f+.35,zz),.125,GRAPHITE,20)
  b.block(Vector3(x,f+.055,zz),Vector3(.44,.07,.45),GRAPHITE)
 # Side moulding and actual small vent/armrest on the cabin boundary.
 for lr in [-1.,1.]:
  beveled(b,Vector3(lr*(w-.23),f+.52,-len*.5+back-.15),Vector3(.24,.87,1.20),.045,CREAM)
  b.block(Vector3(lr*(w-.23),f+.96,-len*.5+back-.17),Vector3(.22,.075,.68),fascia)
  for i in 7:b.block(Vector3(lr*(w-.344),f+.59+i*.040,-len*.5+back-.08),Vector3(.018,.014,.38),GRAPHITE)
  b.block(Vector3(lr*(w-.58),f+1.12,-len*.5+back+.72),Vector3(w-.53,2.13,.14),CREAM)
static func speed(kind:int,kmh:int)->ArrayMesh:
 var d:=data(kind);var key:String=d.name+"_speed_"+str(clampi(kmh,0,200))
 if saved.has(key):return saved[key]
 var b:=Builder.new();var v:Vector3=saved[d.name+"_speed_anchor"]
 DIGITS.te25_label_center(b,[v,Vector3.RIGHT,Vector3.UP,Vector3.BACK],str(kmh),0,-.023,.064,Color("#d8e7d8"),.003)
 var a:=lerpf(-2.30,2.30,clampf(kmh/(200. if kind==7 else 160.),0.,1.))
 for j in 11:
  var t:=lerpf(-2.30,2.30,j/10.);var dr:=Vector3(sin(t),cos(t),0)
  tube(b,[v+dr*.085,v+dr*.105],.0025,Color("#a3bbac"),6)
 tube(b,[v,v+Vector3(sin(a),cos(a),0)*.083],.0035,Color("#f3c769"),8)
 var m:=b.finalize(key);saved[key]=m;return m
static func leaf(kind:int)->Dictionary:
 var d:=data(kind);var key:String=d.name+"_leaf"
 if saved.has(key):return saved[key]
 var b:=Builder.new();var g:=Builder.new()
 var h:float=d.door_h;var w:float=d.door_width*(1. if d.single else .5)
 var color:Color=YELLOW if kind==6 else TEAL0 if kind==7 else WHITE
 var zw:float=w*.5;var yc:=h*.16;var wh:=h*.44;var ww:=w*.54
 for panel in [[-zw,zw,-h*.5,yc-wh*.5],[-zw,zw,yc+wh*.5,h*.5],[-zw,-ww*.5,yc-wh*.5,yc+wh*.5],[ww*.5,zw,yc-wh*.5,yc+wh*.5]]:
  b.block(Vector3(0,(panel[2]+panel[3])*.5,(panel[0]+panel[1])*.5),Vector3(.08,panel[3]-panel[2],panel[1]-panel[0]),color)
 var outer:=roundrect(0,yc,ww,wh,.065);var inner:=roundrect(0,yc,ww-.045,wh-.045,.044)
 for i in outer.size():
  var k:=(i+1)%outer.size();b.quad(Vector3(.041,outer[i].y,outer[i].x),Vector3(.041,outer[k].y,outer[k].x),Vector3(.027,inner[k].y,inner[k].x),Vector3(.027,inner[i].y,inner[i].x),BLACK0,Vector3.RIGHT)
 flat_glazing(g,1,.024,0,yc,ww-.045,wh-.045,.044,SIDE_GLASS)
 for z in [-zw+.035,zw-.035]:b.block(Vector3(.044,0,z),Vector3(.017,h-.05,.030),BLACK0)
 if kind==8:b.block(Vector3(.049,.22,0),Vector3(.016,.095,w),ORANGE)
 var ret:={"mesh":b.finalize(key),"glass":g.finalize(key+"_glass",true)};saved[key]=ret;return ret
static func build(kind:int,j:int,len:float)->Dictionary:
 var d:=data(kind);var key:String=d.name+"_unit_"+str(j)
 if saved.has(key):return saved[key]
 var b:=Builder.new();var g:=Builder.new();var inside:=Builder.new();var lamp:=Builder.new()
 var is_head:=head(kind,j);var doors:=local_doors(kind,j)
 var begin:float=-len*.5+float(d.gap)+(float(d.nose[-1][0]) if is_head else 0.);var end:float=len*.5-float(d.gap)
 if is_head:nose(b,g,inside,lamp,kind,d,len)
 flank(b,g,kind,d,len,begin,end,doors,is_head)
 bellows(b,d,end,1.,floor_local(kind,j,end,len))
 if not is_head:bellows(b,d,begin,-1.,floor_local(kind,j,begin,len))
 roofgear(b,kind,j,d,len,begin,end)
 var seats_:=interior(inside,kind,j,d,len,begin,end,doors,is_head)
 if is_head:cab(inside,kind,d,len)
 var axis:=pivots(kind,j,len)
 var result:={"mesh":b.finalize(key),"glass":g.finalize(key+"_glass",true),"interior":inside.finalize(key+"_interior"),"doors":doors,"bogie":(axis.y-axis.x)*.5,"actual_pivots":axis,"seats":seats_}
 if is_head and not lamp.vertices.is_empty():
  var lenses:=lamp.finalize(key+"_lens_light")
  var mat:=StandardMaterial3D.new();mat.vertex_color_use_as_albedo=true;mat.vertex_color_is_srgb=true;mat.roughness=.16;mat.metallic_specular=.5
  mat.emission_enabled=true;mat.emission=Color("#dadac4");mat.emission_energy_multiplier=.20
  lenses.surface_set_material(0,mat);result.lamps=lenses
 saved[key]=result;return result
static func wheel_radius(kind:int,motor:bool)->float:return .425 if kind==6 else (.435 if motor else .40) if kind==7 else .475
static func wheelbase(kind:int,motor:bool)->float:return 2.60 if kind==6 else (2.70 if motor else 2.75) if kind==7 else 2.50
static func wheelset(kind:int,motor:bool)->Mesh:
 var key:="regional9_%d_axle_%d"%[kind,int(motor)]
 if saved.has(key):return saved[key]
 var b:=Builder.new();var r:=wheel_radius(kind,motor)
 b.cylinder(Vector3(-.99,0,0),Vector3(.99,0,0),.077,GRAPHITE,18)
 # Radial wheel section with actual nominal tread diameter and physical
 # axle centered at the real rail gauge; track basis scales x for 1435.
 for lr in [-1.,1.]:
  for part in [[-.099,-.078,r+.021],[-.078,.064,r],[.064,.082,r-.021],[.075,.094,r*.79],[.085,.125,r*.31]]:
   b.cylinder(Vector3(lr*(.76+part[0]),0,0),Vector3(lr*(.76+part[1]),0,0),part[2],Color("#829091") if part[2]>=r else GRAPHITE,36)
  b.cylinder(Vector3(lr*.52,0,0),Vector3(lr*.64,0,0),r*.63,GRAPHITE,30,.14)
 var m:=b.finalize(key);saved[key]=m;return m
static func bogie(kind:int,motor:bool,shared:bool)->Mesh:
 var key:="regional9_%d_bogie_%d_%d"%[kind,int(motor),int(shared)]
 if saved.has(key):return saved[key]
 var b:=Builder.new();var y:=RAIL_Y+wheel_radius(kind,motor)
 var span:=wheelbase(kind,motor)*.5;var w:=.99
 for lr in [-1.,1.]:
  # Sculpted welded side frame with raised air-spring and genuine
  # independent axle boxes, damper cylinders, bearings and brake rig.
  var profile:Array=[]
  for p in [[-span-.43,y+.08,.28],[-span-.19,y+.18,.36],[-span+.14,y+.25,.38],[-.44,y+.33,.44],[.44,y+.33,.44],[span-.14,y+.25,.38],[span+.19,y+.18,.36],[span+.43,y+.08,.28]]:
   var ring:=chamfer_loop(p[0],p[2]*.5,p[1]-.12,p[1]+.12,.045)
   for q in ring:q.x+=lr*w
   profile.append(ring)
  b.loft(profile,GRAPHITE)
  for zz in [-span,span]:
   beveled(b,Vector3(lr*w,y,zz),Vector3(.33,.31,.43),.055,BLACK0)
   b.cylinder(Vector3(lr*(w-.18),y,zz),Vector3(lr*(w+.20),y,zz),.113,ALLOY,20)
   for p in 5:
    b.cylinder(Vector3(lr*w,y+.19+p*.035,zz),Vector3(lr*w,y+.207+p*.035,zz),.134,GRAPHITE,16,.077)
   tube(b,[Vector3(lr*(w-.13),y+.19,zz+.31),Vector3(lr*(w-.12),y+.49,zz+.43)],.042,ALLOY)
  var air_y:=y+.40
  for j in 5:b.cylinder(Vector3(lr*.75,air_y+j*.041,0),Vector3(lr*.75,air_y+.030+j*.041,0),.225 if shared else .18,BLACK0,24)
  b.block(Vector3(lr*.75,air_y+.24,0),Vector3(.42,.075,.41),GRAPHITE)
 beveled(b,Vector3(0,y+.35,0),Vector3(1.91,.24,.46),.08,GRAPHITE)
 if motor:
  for zz in [-span*.62,span*.62]:beveled(b,Vector3(.22,y+.08,zz),Vector3(.77,.39,.61),.065,Color("#667277"))
 var m:=b.finalize(key);saved[key]=m;return m
