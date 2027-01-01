extends "res://geometry_common.gd"
# Russian-only Siemens Velaro RUS ЭВС2 B2. Source dimensions, profile and
# arrangement: Siemens MIIT 2013 pp36,40,42,45 (docs/EXPANSION9_REFERENCE.md).
# Original procedural surfaces; no ICE or imported rail asset.
const W:=1.6325
const HHEAD:=25.535
const HMID:=24.175
const HALF_HEAD:=13.0975
const HALF_MID:=12.375
const BODYTOP:=4.34
const FLOOR_Y:=1.71
const PWHITE:=Color("#e2e4e0")
const PBLUE:=Color("#25578d")
const PRED:=Color("#c22e43")
const MASK0:=Color("#202e40")
const RUS_GLASS:=Color(.12,.21,.28,.66)
const MESH_DARK:=Color("#3c474c")
const BLACK:=Color("#222b2e")
const INTERIOR0:=Color("#d1d2c8")
const CARPET:=Color("#55585c")
const ECON:=Color("#24537e")
const BUSINESS:=Color("#35393b")
static func tube(b:Builder,pts:Array,r:float,c:Color,n:int=10):
 for j in range(1,pts.size()):b.cylinder(pts[j-1],pts[j],r,c,n)
static func lerp_knots(x:float,knots:Array,col:int)->float:
 for i in range(knots.size()-1):
  if x<=knots[i+1][0]:return lerpf(knots[i][col],knots[i+1][col],clampf((x-knots[i][0])/(knots[i+1][0]-knots[i][0]),0.,1.))
 return knots[-1][col]
# Curved aluminium section: full Russian 3265 mm width and higher roof.
# At the nose the longitudinal loft changes width, upper and lower boundaries
# independently, not a cone or generic ICE nose.
static func width_at(y:float)->float:
 return lerp_knots(y,[[.99,.84],[1.10,1.12],[1.23,1.36],[1.42,1.53],[1.71,W],[2.12,W],[2.72,W],[3.32,1.621],[3.50,1.591],[3.71,1.49],[3.92,1.325],[4.12,1.105],[4.26,.782],[4.325,.422],[4.34,0.]],1)
static func nose_point(d:float,theta:float)->Vector3:
 var profile:Array=[[0.,.04,1.56,1.78],[.10,.42,1.31,2.08],[.28,.79,1.17,2.37],[.52,1.04,1.09,2.63],[.9,1.28,1.045,2.98],[1.4,1.44,1.035,3.31],[2.,1.54,1.035,3.61],[2.65,1.592,1.05,3.89],[3.4,1.619,1.06,4.105],[4.1,1.6325,1.11,4.26],[4.8,1.6325,1.15,4.32],[5.55,1.6325,1.17,4.34],[6.0,1.6325,.99,4.34]]
 var w:=lerp_knots(d,profile,1);var lo:=lerp_knots(d,profile,2);var hi:=lerp_knots(d,profile,3)
 var t:=cos(theta);var yy:=lo+(hi-lo)*(.5+.5*signf(t)*pow(absf(t),.67))
 var side:=sin(theta);var base_y:=.99+(BODYTOP-.99)*(.5+.5*signf(t)*pow(absf(t),.67))
 # Gives the more vertical Velaro-RUS railcar side. The section joins
 # the same roof/side profile as the body at d=6 without a visible step.
 var x:=float(signf(side))*minf(w,width_at(base_y)*w/W)
 return Vector3(x,yy,-HALF_HEAD+.33+d)
static func nose_normal(d:float,theta:float)->Vector3:
 var a:=nose_point(minf(6.,d+.012),theta)-nose_point(maxf(.001,d-.012),theta)
 var q:=nose_point(d,theta+.012)-nose_point(d,theta-.012)
 return q.cross(a).normalized()
static func oval(d:float,theta:float,c:float,rad:float,width:float)->bool:
 return pow((d-c)/rad,2)+pow(theta/width,2)<1.
static func nose_class(d:float,theta:float,p:Vector3)->int:
 var th:=absf(theta)
 # Distinct large oval raised windshield and lower dark-defined seat area.
 if oval(d,theta,3.23,1.38,1.08):
  if oval(d,theta,3.18,1.06,.87):return 3
  return 2
 # Russian head's characteristic side panoramic windows beginning at 2.1 m,
 # following the swept shoulder. They are genuine openings, not decals.
 if d>2.36 and d<6.0 and th>.94 and th<2.10 and p.y>=2.64+.16*clampf((5.7-d)/3.,0.,1.) and p.y<=3.35:
  if d>3.16 and absf(d-4.1)>.050:return 3
  return 2
 # Red down-tapered mask underneath glass; colour edges run on the curved
 # housing, not a detached coloured box. Blue lower kick-skirt.
 if d>.40 and d<3.12 and th<lerpf(.28,1.02,smoothstep(.43,2.78,d)) and p.y>2.02:return 1
 if p.y<1.78:return 4
 return 0
static func smooth_normal(d:float,t:float)->Vector3:
 var p:=nose_point(d,t);var n:=nose_normal(d,t)
 var centre:=Vector3(0,(nose_point(d,0.).y+nose_point(d,PI).y)*.5,p.z+.25)
 return -n if n.dot(p-centre)<0. else n
static func skin_tri(b:Builder,p:Array,ns:Array,col:Color):
 if (p[2]-p[0]).cross(p[1]-p[0]).length_squared()<1.e-12:return
 var order:Array=[0,1,2]
 if (p[2]-p[0]).cross(p[1]-p[0]).dot(ns[0]+ns[1]+ns[2])<0.:order=[0,2,1]
 for k in order:
  b.vertices.append(p[k]);b.normals.append(ns[k]);b.colors.append(col)
static func patch(b:Builder,g:Builder,d0:float,d1:float,a:float,q:float,depth:int):
 var du:float=(d0+d1)*.5;var tu:float=(a+q)*.5
 var p:Array=[nose_point(d0,a),nose_point(d0,q),nose_point(d1,q),nose_point(d1,a)]
 var mid:Vector3=nose_point(du,tu);var cat:=nose_class(du,tu,mid)
 var codes:Array=[nose_class(d0,a,p[0]),nose_class(d0,q,p[1]),nose_class(d1,q,p[2]),nose_class(d1,a,p[3])]
 # Refine only mathematically intersected paint/glazing contours, not the
 # whole car. At 2-level refinement the original 80mm cell yields 20mm edges.
 if depth>0 and (codes.min()!=codes.max() or codes[0]!=cat):
  patch(b,g,d0,du,a,tu,depth-1);patch(b,g,d0,du,tu,q,depth-1);patch(b,g,du,d1,a,tu,depth-1);patch(b,g,du,d1,tu,q,depth-1);return
 if du>3.0 and mid.y<1.46 and absf(tu)>1.30:return
 var ns:Array=[smooth_normal(d0,a),smooth_normal(d0,q),smooth_normal(d1,q),smooth_normal(d1,a)]
 var mesh:Builder=g if cat==3 else b;var c:Color=[PWHITE,PRED,MASK0,RUS_GLASS,PBLUE][cat]
 skin_tri(mesh,[p[0],p[1],p[2]],[ns[0],ns[1],ns[2]],c);skin_tri(mesh,[p[0],p[2],p[3]],[ns[0],ns[2],ns[3]],c)
static func nose(b:Builder,g:Builder):
 var nd:=75;var nt:=96
 for j in nd:
  var d0:=6.*j/nd;var d1:=6.*(j+1)/nd
  for i in nt:
   var a:float=-PI+TAU*i/nt;var q:float=-PI+TAU*(i+1)/nt
   patch(b,g,d0,d1,a,q,2)
  if d1<3.0:
   b.quad(nose_point(d0,-PI),nose_point(d0,PI),nose_point(d1,PI),nose_point(d1,-PI),PBLUE,Vector3.DOWN)
 # Fine black coupling-cover seams on actual curved shell.
 for lr in [-1.,1.]:
  var seam:Array=[]
  for k in 21:
   var a:float=lerpf(1.33,2.57,k/20.)*lr
   var d:=.35+.30*sin(k/20.*PI)
   var pos:=nose_point(d,a)
   seam.append(pos+Vector3(lr*.006,-.003,-.008))
  tube(b,seam,.012,Color("#28323b"),7)
 # Distinct centre chin/projector and two slanted pockets, three independent
 # optical elements in each real housing. Geometry offset along surface.
 optical(b,g,1.73,0.,.38,.33,true)
 for lr in [-1.,1.]:
  optical(b,g,1.12,.64*lr,.44,.26,false)
 # Primary central wiper and twin supports visible on windshield.
 for lr in [-1.,1.]:
  var start:=nose_point(2.26,.13*lr)+Vector3.FORWARD*.023
  var end:=nose_point(3.50,.24*lr)+Vector3.UP*.021+Vector3.FORWARD*.019
  tube(b,[start,start.lerp(end,.48)+Vector3.RIGHT*.045*lr,end],.014,MESH_DARK)
  tube(b,[end+Vector3.RIGHT*.25*lr,end-Vector3.RIGHT*.18*lr-Vector3.UP*.04],.019,MESH_DARK)
 # Original red apron below the body is attached behind the extreme
 # nose, with its own black underframe and lower rolled edge. Supports and
 # rear faces are present, rather than a floating ribbon.
 beveled(b,Vector3(0,.965,-HALF_HEAD+1.22),Vector3(2.46,.38,.96),.11,BLACK)
 for j in 28:
  var x0:float=lerpf(-1.32,1.32,j/28.);var x1:float=lerpf(-1.32,1.32,(j+1)/28.)
  var z0:float=-HALF_HEAD+.72+.45*pow(absf(x0)/1.32,2)
  var z1:float=-HALF_HEAD+.72+.45*pow(absf(x1)/1.32,2)
  b.quad(Vector3(x0,.70,z0),Vector3(x1,.70,z1),Vector3(x1,.93,z1+.18),Vector3(x0,.93,z0+.18),Color("#c84836"),Vector3.FORWARD)
  b.quad(Vector3(x0,.70,z0),Vector3(x1,.70,z1),Vector3(x1,.63,z1+.08),Vector3(x0,.63,z0+.08),Color("#962e25"),Vector3.FORWARD)
static func optical(b:Builder,g:Builder,d:float,a:float,dh:float,ah:float,central:bool):
 # Parametric curved trapezoid; make actual grey inset instead of flat
 # painted lamps. No high voltage or equipment operating data.
 var p:=nose_point(d,a);var n:=smooth_normal(d,a)
 for j in 12:
  var d0:float=lerpf(d-dh,d+dh,j/12.);var d1:float=lerpf(d-dh,d+dh,(j+1)/12.)
  var aw0:float=ah*(1. if central else lerpf(.6,1.,j/12.));var aw1:float=ah*(1. if central else lerpf(.6,1.,(j+1)/12.))
  for k in 12:
   var a0:float=lerpf(a-aw0,a+aw0,k/12.);var a1:float=lerpf(a-aw0,a+aw0,(k+1)/12.)
   var a2:float=lerpf(a-aw1,a+aw1,k/12.);var a3:float=lerpf(a-aw1,a+aw1,(k+1)/12.)
   var normals:Array=[smooth_normal(d0,a0),smooth_normal(d0,a1),smooth_normal(d1,a3),smooth_normal(d1,a2)]
   var pts:Array=[nose_point(d0,a0)+normals[0]*.036,nose_point(d0,a1)+normals[1]*.036,nose_point(d1,a3)+normals[2]*.036,nose_point(d1,a2)+normals[3]*.036]
   skin_tri(b,[pts[0],pts[1],pts[2]],[normals[0],normals[1],normals[2]],Color("#b7c3c6"));skin_tri(b,[pts[0],pts[2],pts[3]],[normals[0],normals[2],normals[3]],Color("#b7c3c6"))
 var list:Array=[[d,a,.118],[d,a-.20,.058],[d,a+.20,.058]] if central else [[d-.13,a,.094],[d+.20,a,.071]]
 for lens in list:
  n=smooth_normal(lens[0],lens[1]);var c:=nose_point(lens[0],lens[1])+n*.057
  b.cylinder(c,c+n*.031,lens[2]+.021,MESH_DARK,24)
  b.cylinder(c+n*.032,c+n*.047,lens[2],ALLOY,26)
  g.cylinder(c+n*.049,c+n*.064,lens[2]-.011,Color(.72,.79,.78,.70),24)
static func body_paint(y:float)->Color:
 if y<1.78:return PBLUE
 if y<2.315:return PWHITE
 if y<2.386:return PRED
 if y<2.439:return PBLUE
 return PWHITE
static func flank(b:Builder,g:Builder,begin:float,end:float,head:bool,doors:Array,bistro:bool,accessible:bool):
 var openings:Array=[]
 for z in doors:openings.append([z-.48,z+.48,"door"])
 # Body-side 1.31×.66 m windows as Siemens authors' Fig3 specification;
 # forward head panoramic row is its own much longer sloped band.
 if head:
  for center in [-6.43,-5.30]:
   if center-.52>=begin:openings.append([center-.50,center+.50,"wide"])
  for j in 8:
   var z:float=-2.38+j*2.00
   if z+1.655<end:openings.append([z-.665,z+.665,"win"])
 else:
  var lo:=begin+2.45
  for j in 10:
   var z:=lo+j*1.89
   var accept:bool=z+.665<end-2.7
   if bistro and j>=6:accept=false
   if accessible and j==0:accept=false
   if accept:openings.append([z-.665,z+.665,"win"])
 openings.sort_custom(func(a,c):return a[0]<c[0])
 # A single outer wall with cut-outs. At the lower and roof edges its
 # section is continuously shaped and independent of the window cutout.
 for lr in [-1,1]:
  var cursor:=begin
  var lower:=1.78;var top:=3.44
  for o in openings:
   var z0:float=maxf(float(o[0]),begin);var z1:float=minf(float(o[1]),end)
   if z0<cursor+.01 or z1<z0+.1:continue
   side_quad(b,lr,W,cursor,z0,lower,2.315,PWHITE)
   side_quad(b,lr,W,cursor,z0,2.315,2.386,PRED);side_quad(b,lr,W,cursor,z0,2.386,2.439,PBLUE)
   side_quad(b,lr,W,cursor,z0,2.439,top,PWHITE)
   if o[2]=="door":
    # Door aperture extends to real floor, kept free for plug-slide leaf.
    side_quad(b,lr,W,z0,z1,3.765,top if top>3.765 else 3.765,PWHITE)
    for z in [z0,z1]:
     b.block(Vector3(lr*(W-.018),2.735,z),Vector3(.080,2.09,.035),MESH_DARK)
   else:
    # Preserve stripe continuity below the windows; broad dark window band
    # only at the actual head panoramic grouping.
    side_quad(b,lr,W,z0,z1,lower,2.315,PWHITE);side_quad(b,lr,W,z0,z1,2.315,2.386,PRED);side_quad(b,lr,W,z0,z1,2.386,2.439,PBLUE)
    window(b,g,lr,W,z0,z1,2.439,top,2.672,3.332,PWHITE if o[2]!="wide" else MASK0,(z1-z0)*.968)
   cursor=z1
  side_quad(b,lr,W,cursor,end,lower,2.315,PWHITE);side_quad(b,lr,W,cursor,end,2.315,2.386,PRED);side_quad(b,lr,W,cursor,end,2.386,2.439,PBLUE);side_quad(b,lr,W,cursor,end,2.439,top,PWHITE)
  var ys:Array=[3.44,3.50,3.62,3.74,3.86,3.98,4.10,4.19,4.26,4.30,4.326,4.34]
  # Roof shoulder strips. Front side-door upper clearance through 3.765.
  for j in range(ys.size()-1):
   var y0:float=ys[j];var y1:float=ys[j+1]
   var strips:Array=[[begin,end]]
   if y0<3.765 and y1>3.44:
    strips=[];var start:=begin
    for z in doors:
     if z-.48>start:strips.append([start,z-.48])
     start=z+.48
    if end>start:strips.append([start,end])
   for strip in strips:
    var z0:float=strip[0];var z1:float=strip[1]
    var p:=Vector3(lr*(W if y0==3.44 else width_at(y0)),y0,z0);var q:=Vector3(lr*width_at(y1),y1,z0)
    b.quad(p,q,q+Vector3.BACK*(z1-z0),p+Vector3.BACK*(z1-z0),PWHITE,Vector3(lr*(y1-y0),absf(q.x-p.x),0))
  # Lower curved winter belly pans with explicit actual bogie openings.
  var zc:float=.68 if head else 0.
  var split:Array=[begin,-8.685+zc-1.88,-8.685+zc+1.88,8.685+zc-1.88,8.685+zc+1.88,end];split.sort()
  var skirts:Array=[1.78,1.65,1.52,1.38,1.24,1.10,1.03]
  for j in range(split.size()-1):
   var z0:float=maxf(begin,split[j]);var z1:float=minf(end,split[j+1])
   if z1-z0<.01:continue
   var mid:float=(z0+z1)*.5
   var wb:bool=absf(mid-(zc-8.685))<1.88 or absf(mid-(zc+8.685))<1.88
   for k in range(skirts.size()-1):
    if wb and k>1:continue
    var y0:float=skirts[k];var y1:float=skirts[k+1]
    var p:=Vector3(lr*width_at(y0),y0,z0);var q:=Vector3(lr*width_at(y1),y1,z0)
    b.quad(p,q,q+Vector3.BACK*(z1-z0),p+Vector3.BACK*(z1-z0),PBLUE,Vector3(lr*(y0-y1),-absf(q.x-p.x),0))
   if not wb:
    for zz in range(ceili(z0+.28),floori(z1-.25),2):
     b.block(Vector3(lr*1.515,1.46,zz),Vector3(.024,.23,.55),Color("#22456c"))
     b.block(Vector3(lr*1.521,1.49,zz+.19),Vector3(.016,.052,.09),STEEL)
  for z in doors:
   # The contour through the smoothly tapered shoulder and belly is
   # filled by a single moving cabin-colored door leaf and its jamb.
   for yy in [1.73,3.76]:b.block(Vector3(lr*(W-.020),yy,z),Vector3(.082,.043,.96),MESH_DARK)
   # Recessed digital passenger route board outside the doorway.
   beveled(b,Vector3(lr*(W+.008),2.96,z+.68),Vector3(.035,.18,.31),.019,MESH_DARK)
   b.block(Vector3(lr*(W+.029),2.962,z+.68),Vector3(.013,.066,.235),Color("#d98a47"))
 # All underfloor equipment under the sealed lower shell is represented
 # by original generic service housings, not real equipment plans.
 beveled(b,Vector3(0,1.35,(begin+end)*.5),Vector3(2.18,.39,end-begin-.14),.08,MESH_DARK)
static func endwall(b:Builder,z:float,dir:float):
 # Outer rounded end cover with actual aperture through the intercar bellows.
 for lr in [-1.,1.]:
  var yvals:Array=[1.10,1.71,2.68,3.50,3.94,4.18,4.34]
  for k in range(yvals.size()-1):
   var y:float=yvals[k];var yy:float=yvals[k+1]
   b.quad(Vector3(lr*.56,y,z),Vector3(lr*width_at(y),y,z),Vector3(lr*width_at(yy),yy,z),Vector3(lr*.56,yy,z),PWHITE,Vector3(0,0,dir))
 for yy in [1.62,3.83]:
  b.block(Vector3(0,yy,z),Vector3(1.15,.22,.11),MESH_DARK)
 for r in 3:
  var zz:float=z+dir*(.05+r*.085)
  for lr in [-1.,1.]:beveled(b,Vector3(lr*.53,2.75,zz),Vector3(.14,2.10,.095),.027,BLACK)
  b.block(Vector3(0,3.80,zz),Vector3(1.16,.14,.095),BLACK)
  b.block(Vector3(0,1.72,zz),Vector3(1.16,.14,.095),BLACK)
static func roofgear(b:Builder,head:bool,panto:bool,end:float):
 var zs:Array=[-1.4,7.8] if head else [-6.2,6.2]
 for z in zs:
  var profile:Array=[]
  for dz in [-2.20,-1.92,1.92,2.20]:
   var w:=.70 if absf(dz)>2.0 else .96
   profile.append(chamfer_loop(z+dz,w,4.265,4.75 if absf(dz)<2. else 4.43,.10))
  b.loft(profile,Color("#afb9b8"))
  for lr in [-1.,1.]:
   for k in 25:
    var zz:float=z-1.76+k*.145
    b.block(Vector3(lr*.956,4.475,zz),Vector3(.031,.28,.070),Color("#737e82"))
 # Actual separate raised single-arm pantograph on the documented B2
 # intermediate roof cars. Representation only, not wiring.
 if panto:
  var z:=1.90
  for lr in [-1.,1.]:
   for zz in [z-.85,z+.73]:
    for j in 6:b.cylinder(Vector3(lr*.61,4.38+j*.046,zz),Vector3(lr*.61,4.408+j*.046,zz),.102,Color("#b69e85"),16)
    b.block(Vector3(lr*.61,4.68,zz),Vector3(.23,.075,.22),MESH_DARK)
  b.block(Vector3(0,4.73,z),Vector3(1.42,.12,1.82),MESH_DARK)
  for lr in [-1.,1.]:
   tube(b,[Vector3(lr*.55,4.75,z-.72),Vector3(lr*.35,5.47,z+.46),Vector3(lr*.19,6.20,z-.08)],.042,Color("#a05b43"),12)
  b.cylinder(Vector3(-.94,6.24,z-.08),Vector3(.94,6.24,z-.08),.035,MESH_DARK,12)
  b.block(Vector3(0,6.28,z-.08),Vector3(1.90,.036,.10),BLACK)
static func seat(b:Builder,x:float,z:float,biz:bool,dir:float=1.):
 var c:Color=BUSINESS if biz else ECON
 # Smooth padded volumes, separate white cloth headrest and underframe,
 # molded tray, sculpted wings/armrest. Width respects 2+2 cross section.
 var w:=.54 if biz else .50
 b.cylinder(Vector3(x,1.75,z),Vector3(x,2.04,z),.075,MESH_DARK,12)
 beveled(b,Vector3(x,2.13,z),Vector3(w,.20,.64),.075,c)
 var sections:Array=[]
 for p in [[-.24,2.13,.37],[-.27,2.40,.43],[-.35,2.83,.40],[-.40,3.02,.33]]:
  var yy:float=p[1];var zz:float=z+p[0]*dir;var ww:float=p[2]
  var q:Array=chamfer_loop(zz,ww*.5,yy-.10,yy+.10,.055)
  for k in q.size():q[k].x+=x
  sections.append(q)
 # Back as a continuous thick ergonomic seat shell with tilted height.
 # Separate four rounded pads avoid an impossible twisted thin loft.
 for p in [[2.28,-.225,.29],[2.54,-.284,.30],[2.81,-.354,.28]]:
  beveled(b,Vector3(x,p[0],z+p[1]*dir),Vector3(w*.94,p[2],.18),.06,c.darkened(.055*(p[0]-2.2)))
 beveled(b,Vector3(x,3.00,z-.40*dir),Vector3(w*.90,.21,.20),.073,c)
 beveled(b,Vector3(x,2.975,z-.29*dir),Vector3(w*.68,.145,.045),.024,Color("#e4e4dd"))
 for lr in [-1.,1.]:
  beveled(b,Vector3(x+lr*(w*.5+.018),2.355,z-.012*dir),Vector3(.076,.097,.40),.027,MESH_DARK)
 beveled(b,Vector3(x,2.59,z-.43*dir),Vector3(w*.72,.25,.045),.019,Color("#a9a69b"))
static func interior(b:Builder,begin:float,end:float,head:bool,doors:Array,bistro:bool,accessible:bool)->Array:
 var start:float=-7.55 if head else begin+.28
 # Continuous aisle transition to both gangways; floor and upper panel
 # coving shaped from the cross sections precisely at 1.71m local deck.
 beveled(b,Vector3(0,1.66,(start+end)*.5),Vector3(3.08,.104,end-start),.03,CARPET)
 for lr in [-1.,1.]:
  var segments:Array=[];var cursor:=start
  for z in doors:
   if z-.49>cursor:segments.append([cursor,z-.49])
   cursor=z+.49
  if cursor<end:segments.append([cursor,end])
  for seg in segments:
   var z0:float=seg[0];var z1:float=seg[1]
   if z1<=z0:continue
   side_quad(b,int(-lr),-1.545,z0,z1,1.71,2.64,INTERIOR0)
   side_quad(b,int(-lr),-1.545,z0,z1,3.35,3.56,INTERIOR0)
   var pts:Array=[[1.545,3.56],[1.39,3.82],[1.12,3.985],[.73,4.006],[0.,4.006]]
   for k in range(pts.size()-1):
    var p:=Vector3(lr*pts[k][0],pts[k][1],z0);var q:=Vector3(lr*pts[k+1][0],pts[k+1][1],z0)
    b.quad(p,q,q+Vector3.BACK*(z1-z0),p+Vector3.BACK*(z1-z0),Color("#e2dfd2"),Vector3(-lr,-1.,0.))
   # Continuous overhead luggage shelf / diffuse ceiling wash.
   beveled(b,Vector3(lr*1.04,3.66,(z0+z1)*.5),Vector3(.80,.10,z1-z0),.035,Color("#b5b7b2"))
   b.block(Vector3(lr*.89,3.74,(z0+z1)*.5),Vector3(.085,.035,z1-z0),Color("#eee9c9"))
   for z in range(ceili(z0+.4),floori(z1-.4),2):
    b.block(Vector3(lr*.72,3.65,z),Vector3(.042,.13,.048),Color("#9a9c98"))
   b.block(Vector3(lr*1.53,2.646,(z0+z1)*.5),Vector3(.050,.065,z1-z0),Color("#b7b6ac"))
 for z in doors:
  for lr in [-1.,1.]:
   for dz in [-.54,.54]:
    b.block(Vector3(lr*1.125,2.83,z+dz),Vector3(.76,2.24,.15),INTERIOR0)
    tube(b,[Vector3(lr*1.43,2.03,z+dz),Vector3(lr*1.43,3.42,z+dz)],.019,ALLOY)
 # Passenger arrangement retains a central walkable aisle, with seats
 # paired left/right; actual cabin can be viewed through source apertures.
 var row_positions:Array=[]
 if head:
  row_positions=[-7.05,-6.09,-5.15, -2.40,-1.39,-.38,.63,1.64,2.65,3.66,4.67,5.68,6.69]
 elif bistro:
  row_positions=[-8.6,-7.55,-6.50,-5.45,-4.40,-3.35,-2.30,-1.25]
 else:
  for j in (14 if accessible else 16):row_positions.append(-8.0+j*.99)
 var actual_seats:Array=[]
 for z in row_positions:
  var allowed:=true
  for door in doors:
   if absf(float(z)-float(door))<.97:allowed=false
  if not allowed:continue
  if accessible and z<-4.6:continue
  for x in [-1.12,-.56,.56,1.12]:
   seat(b,x,z,head)
   actual_seats.append(Vector3(x,2.12,float(z)))
  if int(floorf(z*2.))%6==0:
   for lr in [-1.,1.]:
    beveled(b,Vector3(lr*.855,2.54,z-.63),Vector3(.99,.058,.61),.022,Color("#bda98b"))
    b.cylinder(Vector3(lr*1.39,1.75,z-.63),Vector3(lr*1.39,2.51,z-.63),.041,MESH_DARK,12)
 if bistro:
  beveled(b,Vector3(1.08,2.22,5.12),Vector3(.88,1.02,6.6),.072,Color("#636f73"))
  beveled(b,Vector3(1.08,2.77,5.12),Vector3(1.03,.095,6.67),.04,Color("#d3d5ce"))
  for z in [2.4,3.5,4.6,5.7,6.8,7.9]:
   b.cylinder(Vector3(.20,1.74,z),Vector3(.20,2.23,z),.05,MESH_DARK,16)
   b.cylinder(Vector3(.20,2.21,z),Vector3(.20,2.34,z),.23,ECON,24)
  for z in [1.8,3.3,4.8,6.3,7.8]:
   b.block(Vector3(1.45,3.19,z),Vector3(.20,.44,1.22),MESH_DARK)
 elif accessible:
  beveled(b,Vector3(1.02,2.72,-7.15),Vector3(1.05,2.01,2.25),.11,INTERIOR0)
  tube(b,[Vector3(-1.45,2.55,-8.25),Vector3(-1.45,2.55,-5.88)],.025,ALLOY)
 # Luggage cabinets, washroom doors and transverse bulkhead leave the
 # centre aisle of the actual carriage open.
 for lr in [-1.,1.]:
  for z in ([end-1.13] if head else [begin+1.26,end-1.15]):
   var clear:=true
   for dz in doors:
    if absf(z-float(dz))<1.0:clear=false
   if clear:
    beveled(b,Vector3(lr*1.05,2.60,z),Vector3(.93,1.78,.73),.05,INTERIOR0)
    for yy in [2.04,2.57,3.11]:b.block(Vector3(lr*1.052,yy,z-.39),Vector3(.86,.042,.034),Color("#909894"))
 return actual_seats
static func cab(b:Builder):
 var z0:float=-HALF_HEAD+.33
 # The Russian head cab is a raised curved shell with central driver,
 # staggered assistant seat and broad wrap-around console (Siemens p40).
 beveled(b,Vector3(0,1.66,z0+4.11),Vector3(2.83,.104,2.74),.05,Color("#555e60"))
 for lr in [-1.,1.]:
  var points:Array=[]
  for j in 17:
   var x:float=lr*(j*1.39/16.)
   var zz:float=z0+2.68+.72*pow(absf(x)/1.39,2.)
   points.append(Vector3(x,2.81,zz))
  for j in range(points.size()-1):
   var a:Vector3=points[j];var q:Vector3=points[j+1]
   var v:=a+Vector3(0,.62,-.14);var p:=q+Vector3(0,.62,-.14)
   b.quad(a,q,p,v,Color("#56656c"),Vector3(0,.6,.8))
   b.quad(a,q,q+Vector3.BACK*.46,a+Vector3.BACK*.46,Color("#748993"),Vector3.UP)
   b.quad(a+Vector3.BACK*.46,q+Vector3.BACK*.46,q+Vector3.BACK*.46-Vector3.UP*.63,a+Vector3.BACK*.46-Vector3.UP*.63,Color("#3d4d55"),Vector3.BACK)
  tube(b,points,.025,Color("#40525d"),12)
  # Side lining follows the actual nose interior, no opaque cap over glass.
  for j in 9:
   var d:=2.8+j*.23
   var u:=nose_point(d,2.15*lr);var v:=nose_point(d+.23,2.15*lr)
   var a:=Vector3(lr*absf(u.x)*.91,maxf(1.72,u.y),u.z);var q:=Vector3(lr*absf(v.x)*.91,maxf(1.72,v.y),v.z)
   b.quad(a,q,Vector3(q.x,1.71,q.z),Vector3(a.x,1.71,a.z),INTERIOR0,Vector3(-lr,0,0))
 for x in [-1.04,-.53,0.,.53,1.04]:
  var zz:=z0+2.68+.72*pow(absf(x)/1.39,2.)+.105
  beveled(b,Vector3(x,3.15,zz),Vector3(.44,.34,.10),.046,Color("#27373f"))
  b.block(Vector3(x,3.15,zz+.059),Vector3(.366,.258,.009),Color("#1c2a2b"))
  for j in 4:
   b.block(Vector3(x-.13+j*.087,3.066,zz+.068),Vector3(.060,.023,.010),Color("#718b6d"))
  if absf(x)>.01:
   for j in 5:b.block(Vector3(x-.12,3.114+j*.039,zz+.068),Vector3(.19-.018*j,.011,.010),Color("#6b9190"))
 saved.sapsan_speed_anchor=Vector3(0,3.15,z0+2.68+.105+.072)
 for pos in [Vector2(-.33,.16),Vector2(.33,.16)]:
  var p:=Vector3(pos.x,2.94,z0+3.0)
  b.cylinder(p-Vector3.UP*.12,p,.071,MESH_DARK,18)
  var mark:=b.vertices.size()
  tube(b,[p,p+Vector3.UP*.12,p+Vector3(.047,.16,.07)],.023,BLACK,12)
  beveled(b,p+Vector3(.047,.16,.07),Vector3(.12,.066,.071),.020,Color("#3d4650"))
  split_control(b,mark,p,"sapsan_power" if pos.x<0 else "sapsan_brake")
 for x in [-.7,-.5,-.15,.15,.50,.70]:
  b.cylinder(Vector3(x,2.87,z0+3.18),Vector3(x,2.892,z0+3.18),.024,Color("#b7beb8"),12)
  b.cylinder(Vector3(x,2.894,z0+3.18),Vector3(x,2.906,z0+3.18),.019,Color("#c94a3f") if absf(x)>.6 else BLACK,12)
 for data in [[0.,4.18],[-.84,5.07]]:
  var x:float=data[0];var z:float=z0+data[1]
  b.cylinder(Vector3(x,1.73,z),Vector3(x,2.03,z),.15,MESH_DARK,20)
  beveled(b,Vector3(x,2.17,z),Vector3(.63,.20,.65),.073,BUSINESS)
  beveled(b,Vector3(x,2.53,z+.26),Vector3(.60,.68,.18),.07,BUSINESS)
  beveled(b,Vector3(x,2.94,z+.31),Vector3(.42,.21,.18),.055,BUSINESS)
  for lr in [-1.,1.]:beveled(b,Vector3(x+lr*.345,2.37,z),Vector3(.083,.11,.44),.028,MESH_DARK)
 # Translucent divider in the actual game simplified to a padded wall and
 # doorway; no mechanism of proprietary electrochromic glass is reproduced.
 for lr in [-1.,1.]:b.block(Vector3(lr*.98,3.02,z0+5.23),Vector3(.89,2.62,.12),Color("#c7cdca"))
static func speed(kmh:int)->ArrayMesh:
 var key:="sapsan_speed_%d"%clampi(kmh,0,250)
 if saved.has(key):return saved[key]
 var b:=Builder.new();var v:Vector3=saved.sapsan_speed_anchor
 var fr:Array=[v,Vector3.RIGHT,Vector3.UP,Vector3.BACK]
 var te=preload("res://geometry_2te25km.gd")
 te.te25_label_center(b,fr,str(kmh),0,-.018,.066,Color("#b6d3d2"),.002)
 var a:=lerpf(-2.28,2.28,clampf(kmh/250.,0.,1.))
 for i in 12:
  var t:=lerpf(-2.28,2.28,i/11.)
  var d:=Vector3(sin(t),cos(t),0)
  tube(b,[v+d*.092,v+d*.110],.0023,Color("#77a8a4"),6)
 tube(b,[v,v+Vector3(sin(a),cos(a),0)*.086],.0032,Color("#eadfc2"),8)
 var m:=b.finalize(key);saved[key]=m;return m
static func leaf()->Dictionary:
 var key:="sapsan_single_leaf"
 if saved.has(key):return saved[key]
 var b:=Builder.new();var g:=Builder.new()
 # Single 0.90m door. In positive x local outward frame; the whole
 # leaf follows actual plug + slide, no second phantom leaf.
 for panel in [[-.45,.45,-1.025,-.18],[-.45,.45,.60,1.025],[-.45,-.20,-.18,.60],[.20,.45,-.18,.60]]:
  b.block(Vector3(0,(panel[2]+panel[3])*.5,(panel[0]+panel[1])*.5),Vector3(.092,panel[3]-panel[2],panel[1]-panel[0]),PWHITE)
 var loop:=roundrect(0,.21,.40,.78,.18);var inner:=roundrect(0,.21,.34,.72,.15)
 for i in loop.size():
  var j:=(i+1)%loop.size();var a:Vector2=loop[i];var q:Vector2=loop[j];var u:Vector2=inner[i];var v:Vector2=inner[j]
  b.quad(Vector3(.051,a.y,a.x),Vector3(.051,q.y,q.x),Vector3(.035,v.y,v.x),Vector3(.035,u.y,u.x),BLACK,Vector3.RIGHT)
 flat_glazing(g,1,.031,0,.21,.34,.72,.15,RUS_GLASS)
 for y in [-.46,-.39]:b.block(Vector3(.051,y,0),Vector3(.013,.042,.90),PRED if y<-.4 else PBLUE)
 b.cylinder(Vector3(.05,-.055,.33),Vector3(.069,-.055,.33),.045,MESH_DARK,20)
 b.cylinder(Vector3(.069,-.055,.33),Vector3(.079,-.055,.33),.032,Color("#54ad74"),18)
 var q:={"mesh":b.finalize(key),"glass":g.finalize(key+"_glass",true)}
 saved[key]=q;return q
static func build(j:int)->Dictionary:
 var head:=j==0 or j==9
 var bistro:=j==5;var accessible:=j==4;var panto:=j in [1,2,7,8]
 var key:="sapsan_rus_%s_%s_%s_%s"%[int(head),int(panto),int(bistro),int(accessible)]
 if saved.has(key):return saved[key]
 var b:=Builder.new();var g:=Builder.new();var inside:=Builder.new()
 var begin:float=-HALF_HEAD+.33+6. if head else -HALF_MID+.2875
 var end:float=HALF_HEAD-.33 if head else HALF_MID-.2875
 var doors:Array=[-HALF_HEAD+8.83] if head else [] if bistro else [-HALF_MID+1.825] if accessible else [-HALF_MID+1.825,-HALF_MID+22.925]
 if head:nose(b,g)
 flank(b,g,begin,end,head,doors,bistro,accessible)
 endwall(b,end,1.)
 if not head:endwall(b,begin,-1.)
 roofgear(b,head,panto,end)
 var seats:=interior(inside,begin,end,head,doors,bistro,accessible)
 if head:cab(inside)
 var d:={"mesh":b.finalize(key),"glass":g.finalize(key+"_glass",true),"interior":inside.finalize(key+"_interior"),"doors":doors,"bogie":8.685,"bogie_shift":.68 if head else 0.,"seats":seats}
 saved[key]=d;return d
static func bogie()->Mesh:
 var key:="sapsan_rus_bogie_frame"
 if saved.has(key):return saved[key]
 # Independent high speed bogie silhouette. Shared gauge/wheel physics
 # but not Ivolga or Lastochka exterior shell.
 var b:=Builder.new();var yy:=RAIL_Y+.46
 for lr in [-1.,1.]:
  beveled(b,Vector3(lr*1.13,yy+.21,0),Vector3(.21,.32,3.18),.065,MESH_DARK)
  for z in [-1.25,1.25]:
   var p:=Vector3(lr*1.12,yy,z)
   b.cylinder(p,p+Vector3(lr*.15,0,0),.16,STEEL,22)
   for i in [-.31,.31]:
    var a:=p+Vector3(0,.09,i)
    preload("res://geometry_2te25km.gd").te25_eps(b,a,.10,.26,STEEL)
    b.cylinder(a+Vector3.UP*.27,a+Vector3.UP*.31,.13,MESH_DARK,16)
   tube(b,[p+Vector3(0,.06,.22),p+Vector3(0,.29,.45)],.052,STEEL,12)
  b.cylinder(Vector3(lr*.92,yy+.33,0),Vector3(lr*.92,yy+.51,0),.235,BLACK,24)
  b.cylinder(Vector3(lr*.92,yy+.51,0),Vector3(lr*.92,yy+.57,0),.24,MESH_DARK,24)
 for z in [-.90,.90]:beveled(b,Vector3(0,yy+.28,z),Vector3(1.92,.17,.22),.05,MESH_DARK)
 var m:=b.finalize(key);saved[key]=m;return m
