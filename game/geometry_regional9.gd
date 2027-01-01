extends "res://geometry_common.gd"
# Original national passenger stock. Dimensions and independently measured
# profile/joint locations in docs/REGIONAL9_REFERENCES.md. Nothing imported
# from another train, and no operator artwork or actual control software.
const Rail=preload("res://rail.gd")
const Loft=preload("res://geometry_sapsan.gd") # interpolation/normal maths only
const DIGITS=preload("res://geometry_2te25km.gd")
const WHITE:=Color("#e4e6df")
const SILVER0:=Color("#b7c1c6")
const SILVER1:=Color("#cfd4d5")
const BLACK0:=Color("#1c272d")
const GRAPHITE:=Color("#49575e")
const GREEN:=Color("#429452")
const LIME:=Color("#82ad4b")
const YELLOW:=Color("#efc53b")
const TEAL0:=Color("#168e88")
const ORANGE:=Color("#e85a35")
const UA_BLUE:=Color("#285985")
const CREAM:=Color("#dce0d4")
const GLASS0:=Color(.12,.22,.28,.61)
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
  var face_w:=lerpf(.72,.60,smoothstep(3.35,4.23,y))
  if theta<1.53 and ax<face_w and y>2.02 and y<4.30:
   if ax<face_w-.070 and y>2.66 and y<4.10:return 3
   return 2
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
  if theta<1.55 and ax<face and y>1.95 and y<4.42:
   if y>2.69 and y<3.86 and ax<face-.115:return 3
   if y<2.47 and y>2.03:return 6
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
static func patch(b:Builder,g:Builder,kind:int,d:Dictionary,len:float,x0:float,x1:float,t0:float,t1:float,depth:int):
 var xm:float=(x0+x1)*.5;var tm:float=(t0+t1)*.5
 var ps:Array=[nose_point(d,x0,t0,len),nose_point(d,x0,t1,len),nose_point(d,x1,t1,len),nose_point(d,x1,t0,len)]
 var cat:=nose_class(kind,d,xm,tm,nose_point(d,xm,tm,len))
 if depth>0:
  var cs:Array=[nose_class(kind,d,x0,t0,ps[0]),nose_class(kind,d,x0,t1,ps[1]),nose_class(kind,d,x1,t1,ps[2]),nose_class(kind,d,x1,t0,ps[3])]
  if cs.min()!=cs.max() or cs[0]!=cat:
   patch(b,g,kind,d,len,x0,xm,t0,tm,depth-1);patch(b,g,kind,d,len,x0,xm,tm,t1,depth-1);patch(b,g,kind,d,len,xm,x1,t0,tm,depth-1);patch(b,g,kind,d,len,xm,x1,tm,t1,depth-1);return
 var ns:Array=[nose_normal(d,x0,t0,len),nose_normal(d,x0,t1,len),nose_normal(d,x1,t1,len),nose_normal(d,x1,t0,len)]
 var col:Color=[SILVER1,GRAPHITE,BLACK0,GLASS0,GREEN,WHITE,ORANGE,TEAL0][cat];var mesh:=g if cat==3 else b
 skin_tri(mesh,[ps[0],ps[1],ps[2]],[ns[0],ns[1],ns[2]],col);skin_tri(mesh,[ps[0],ps[2],ps[3]],[ns[0],ns[2],ns[3]],col)
static func at_height(d:Dictionary,x:float,y:float,side:float,len:float)->Vector3:
 var a:=0.;var z:=PI
 for i in 15:
  var m:float=(a+z)*.5
  if nose_point(d,x,m,len).y>y:a=m
  else:z=m
 var ang:float=(a+z)*.5*side
 return nose_point(d,x,ang,len)+nose_normal(d,x,ang,len)*.024
static func nose(b:Builder,g:Builder,kind:int,d:Dictionary,len:float):
 var end:float=d.nose[-1][0]
 for j in 52:
  for i in 64:patch(b,g,kind,d,len,end*j/52.,end*(j+1)/52.,-PI+TAU*i/64.,-PI+TAU*(i+1)/64.,2)
 var z:float=-len*.5+float(d.gap)
 var w:float=d.nose[0][1];var lo:float=d.nose[0][2];var hi:float=d.nose[0][3]
 # Independent lower front volumes/coupling opening, not a painted hole.
 if kind!=8:
  beveled(b,Vector3(0,1.20,z+.12),Vector3(w*1.52,.63,.24),.055,BLACK0)
  for side in [-1.,1.]:
   beveled(b,Vector3(side*(w-.12),1.25,z+.02),Vector3(.32,.68,.28),.065,WHITE if kind==6 else GRAPHITE)
   for i in 5:b.block(Vector3(side*.53,1.06+i*.080,z-.10),Vector3(.28,.023,.04),GRAPHITE)
  b.cylinder(Vector3(0,1.06,z+.35),Vector3(0,1.06,z-.36),.13,GRAPHITE,20)
  beveled(b,Vector3(0,1.06,z-.32),Vector3(.49,.29,.26),.035,Color("#687578"))
  b.cylinder(Vector3(0,1.06,z-.48),Vector3(0,1.06,z-.50),.112,BLACK0,32,.067)
 else:
  var ring:Array=[]
  for i in 48:ring.append(nose_point(d,0.,TAU*i/48.,len))
  var center:=Vector3(0,(hi+lo)*.5,z)
  for i in ring.size():b.tri(center,ring[i],ring[(i+1)%ring.size()],SILVER0,Vector3.FORWARD)
  beveled(b,Vector3(0,1.08,z+.29),Vector3(1.30,.25,.54),.055,ORANGE)
 for side in [-1.,1.]:
  # Geometric lens housing and distinct bulb/reflector rings, on the proper
  # lower cheeks. Body-conforming curved wipers follow actual windshield.
  var ld:float=.62 if kind==6 else .44 if kind==7 else .92
  var ly:float=2.18 if kind==6 else 2.19 if kind==7 else 2.44
  var p:=at_height(d,ld,ly,side,len)
  var rot:float=.16 if kind==6 else .10
  var c:=p+Vector3(-side*.19,0,-.055)
  beveled(b,c,Vector3(.47 if kind==6 else .43,.20,.16),.040,BLACK0)
  for k in 2:
   var lens:=c+Vector3((k-.5)*.182,0,-.098)
   b.cylinder(lens+Vector3.BACK*.025,lens-Vector3.BACK*.015,.095 if kind==6 else .082,Color("#9da6a5"),24)
   b.cylinder(lens-Vector3.BACK*.014,lens-Vector3.BACK*.023,.068,Color("#e4e0c3"),24)
  var a:=at_height(d,1.65 if kind==6 else 1.08 if kind==7 else 1.30,2.95,side,len)
  var q:=at_height(d,3.15 if kind==6 else 2.17 if kind==7 else 2.40,3.94,side,len)
  a.x*=.52;q.x*=.48
  tube(b,[a-Vector3.BACK*.045,a.lerp(q,.51)+Vector3(side*.07,0,-.045),q-Vector3.BACK*.055],.016,BLACK0,8)
  tube(b,[q-Vector3(.17,-.05,-.05),q+Vector3(.18,.05,-.05)],.021,BLACK0,8)
 # Actual modest head destination board, no authentic operating interface.
 var p:=nose_point(d,end*.83,0.,len)
 beveled(b,Vector3(0,p.y-.13,p.z-.30),Vector3(.73,.18,.12),.04,BLACK0)
 for j in 15:b.block(Vector3((j-7)*.044,p.y-.13,p.z-.375),Vector3(.024,.043,.012),Color("#c9a95c"))
static func opaque_strip(b:Builder,kind:int,d:Dictionary,lr:int,z0:float,z1:float,y0:float,y1:float):
 # Actual roof, waist, paint and skirt boundaries integrated in shell.
 var w:float=d.w
 var cuts:Array=[y0,y1]
 for y in [1.32,1.64,1.82,2.04,2.24,2.48,2.77,3.14,3.58,3.76,3.94,4.02,4.16]:
  if y>y0 and y<y1:cuts.append(y)
 cuts.sort()
 for j in range(cuts.size()-1):
  var ya:float=cuts[j];var yb:float=cuts[j+1];var y:float=(ya+yb)*.5;var col:=WHITE
  if kind==6:
   col=GRAPHITE if y<1.32 else GREEN if y<2.48 and y>1.64 else WHITE
   if y>3.94 and y<4.16:col=YELLOW
  elif kind==7:
   col=GRAPHITE if y<1.64 else SILVER0 if y>2.04 and y<3.58 else WHITE
   if y>4.02:col=TEAL0
  else:
   col=GRAPHITE if y<1.32 else SILVER1 if y<2.04 else SILVER0 if y<3.58 and y>2.48 else WHITE
   if y>3.76 and y<3.94:col=ORANGE
  side_quad(b,lr,w,z0,z1,ya,yb,col)
static func win_openings(kind:int,d:Dictionary,begin:float,end:float,doors:Array,is_head:bool)->Array:
 var out:Array=[];var dw:float=d.door_width
 for z in doors:out.append([float(z)-dw*.5,float(z)+dw*.5,"door",float(d.floor),float(d.floor)+float(d.door_h)])
 var start:=begin+.36;var wi:=1.05 if kind==6 else 1.21 if kind==7 else 1.42;var pitch:=1.42 if kind==6 else 1.62 if kind==7 else 1.85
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
   var y:=2.25+.34*high if kind==7 else 2.30 if kind==6 else 2.76
   out.append([z-wi*.5,z+wi*.5,"win",y-.47,y+.47])
 out.sort_custom(func(a,c):return a[0]<c[0]);return out
static func flank(b:Builder,g:Builder,kind:int,d:Dictionary,len:float,begin:float,end:float,doors:Array,is_head:bool):
 var w:float=d.w;var low:float=d.low;var top:float=d.top
 var roof_start:float=top-.72;var side_low:float=low+.48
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
  # Roof shoulder smooth dimensional curvature, plus genuine cut-out skirt.
  for i in 14:
   var ya:=lerpf(roof_start,top,float(i)/14.);var yb:=lerpf(roof_start,top,float(i+1)/14.)
   var pa:=Vector3(lr*shell_width(d,ya),ya,begin);var pb:=Vector3(lr*shell_width(d,yb),yb,begin)
   b.quad(pa,pb,pb+Vector3.BACK*(end-begin),pa+Vector3.BACK*(end-begin),TEAL0 if kind==7 else SILVER0,Vector3(lr*(yb-ya),absf(pb.x-pa.x),0))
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
static func padded_seat(b:Builder,x:float,z:float,y:float,w:float,c:Color,biz:bool=false,dir:float=1.):
 # Actual local floor, curved upholstered shell, padded back/back seams,
 # shoulder support and armrests; central corridor remains physically clear.
 b.cylinder(Vector3(x,y+.045,z),Vector3(x,y+.30,z),.055,GRAPHITE,12)
 beveled(b,Vector3(x,y+.42,z),Vector3(w,.18,.59),.075,c)
 for j in 4:
  var zz:float=z-dir*(.24+j*.037)
  var ww:=w*(1.-.05*j)
  beveled(b,Vector3(x,y+.60+j*.205,zz),Vector3(ww,.235,.17),.058,c.darkened(j*.018))
 beveled(b,Vector3(x,y+1.34,z-dir*.38),Vector3(w*.81,.20,.19),.065,BLACK0 if not biz else Color("#bcbab2"))
 for lr in [-1.,1.]:
  beveled(b,Vector3(x+lr*(w*.5+.025),y+.65,z+dir*.018),Vector3(.068,.095,.35),.026,GRAPHITE)
 beveled(b,Vector3(x,y+.99,z-dir*.467),Vector3(w*.71,.28,.036),.015,Color("#798588"))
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
  b.block(Vector3(lr*(w-.72),top-.52,(passenger_start+end)*.5),Vector3(.09,.036,end-passenger_start),Color("#f5f2dc"))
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
static func cab(b:Builder,kind:int,d:Dictionary,len:float):
 var back:=driver_back(kind);var f:float=d.cab;var w:float=d.w;var z:float=-len*.5+back-1.15
 var console:Color=Color("#b9c3c4") if kind==6 else Color("#465b63") if kind==7 else Color("#dfded7")
 # Distinct console form: first Elf broad curved dark digital fascia,
 # FLIRT stepped ergonomic cantilever, Tarpan white/nearly blue surfaces.
 for k in 20:
  var x0:float=lerpf(-w+.14,w-.14,k/20.);var x1:float=lerpf(-w+.14,w-.14,(k+1)/20.)
  var a:=Vector3(x0,f+.90,z+.37*pow(absf(x0)/w,2.));var q:=Vector3(x1,f+.90,z+.37*pow(absf(x1)/w,2.))
  var r:=a+Vector3(0,.45,-.17);var s:=q+Vector3(0,.45,-.17)
  b.quad(a,q,s,r,GRAPHITE,Vector3(0,.62,.78))
  b.quad(a,q,q+Vector3.BACK*.48,a+Vector3.BACK*.48,console,Vector3.UP)
  b.quad(a+Vector3.BACK*.48,q+Vector3.BACK*.48,q+Vector3.BACK*.48-Vector3.UP*.65,a+Vector3.BACK*.48-Vector3.UP*.65,console.darkened(.22),Vector3.BACK)
 for x in [-.82,-.24,.35,.92]:
  if absf(x)>w-.24:continue
  var dd:=z+.37*pow(absf(x)/w,2.)-.09
  beveled(b,Vector3(x,f+1.14,dd),Vector3(.46,.31,.16),.033,BLACK0)
  b.block(Vector3(x,f+1.14,dd+.087),Vector3(.368,.242,.010),Color("#233d4b"))
  for k in 4:b.block(Vector3(x-.13+k*.085,f+1.015,dd+.100),Vector3(.057,.023,.016),Color("#718f83"))
  if x!=.35:
   for k in 5:b.block(Vector3(x-.13,f+1.07+k*.037,dd+.098),Vector3(.21-k*.020,.012,.014),Color("#55896b"))
 saved[d.name+"_speed_anchor"]=Vector3(.35,f+1.14,z+.37*pow(.35/w,2.)+.010)
 for i in 2:
  var p:=Vector3(driver_x(kind)+(-.33 if i==0 else .30),f+.94,z+.35)
  b.cylinder(p-Vector3.UP*.035,p,.070,BLACK0,20)
  var mark:=b.vertices.size()
  tube(b,[p,p+Vector3.UP*.12,p+Vector3(.03,.16,.055)],.023,GRAPHITE,12)
  beveled(b,p+Vector3(.03,.16,.055),Vector3(.13,.072,.088),.024,BLACK0)
  split_control(b,mark,p,d.name+("_power" if i==0 else "_brake"))
 for k in 18:
  var x:=lerpf(-w+.27,w-.28,(k%9)/8.);var zz:=z+.25+floorf(k/9.)*.14
  b.cylinder(Vector3(x,f+.90,zz),Vector3(x,f+.924,zz),.026,BLACK0,12)
  b.cylinder(Vector3(x,f+.924,zz),Vector3(x,f+.934,zz),.020,[Color("#af4436"),Color("#e7bd53"),Color("#78aa70"),Color("#b7c4c5")][k%4],12)
 for x in [-.52,driver_x(kind)]:
  var pos:=Vector3(x,f,-len*.5+back)
  padded_seat(b,x,pos.z,f,.53,Color("#424b4d"),true,-1.)
 for lr in [-1.,1.]:
  beveled(b,Vector3(lr*(w-.23),f+.52,-len*.5+back-.15),Vector3(.24,.87,1.20),.045,CREAM)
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
 var b:=Builder.new();var g:=Builder.new();var inside:=Builder.new()
 var is_head:=head(kind,j);var doors:=local_doors(kind,j)
 var begin:float=-len*.5+float(d.gap)+(float(d.nose[-1][0]) if is_head else 0.);var end:float=len*.5-float(d.gap)
 if is_head:nose(b,g,kind,d,len)
 flank(b,g,kind,d,len,begin,end,doors,is_head)
 bellows(b,d,end,1.,floor_local(kind,j,end,len))
 if not is_head:bellows(b,d,begin,-1.,floor_local(kind,j,begin,len))
 roofgear(b,kind,j,d,len,begin,end)
 var seats_:=interior(inside,kind,j,d,len,begin,end,doors,is_head)
 if is_head:cab(inside,kind,d,len)
 var axis:=pivots(kind,j,len)
 var result:={"mesh":b.finalize(key),"glass":g.finalize(key+"_glass",true),"interior":inside.finalize(key+"_interior"),"doors":doors,"bogie":(axis.y-axis.x)*.5,"actual_pivots":axis,"seats":seats_}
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
