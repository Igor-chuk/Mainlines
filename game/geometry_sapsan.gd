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
const PWHITE:=Color("#cfd3d4")
const PBLUE:=Color("#21558f")
const PRED:=Color("#bb2d32")
const MASK0:=Color("#1c2936")
const RUS_GLASS:=Color(.085,.135,.18,.79)
const MESH_DARK:=Color("#3c474c")
const BLACK:=Color("#222b2e")
const INTERIOR0:=Color("#d1d2c8")
const CARPET:=Color("#55585c")
const ECON:=Color("#24537e")
const BUSINESS:=Color("#35393b")
static func tube(b:Builder,pts:Array,r:float,c:Color,n:int=10):
 for j in range(1,pts.size()):b.cylinder(pts[j-1],pts[j],r,c,n)
# Hand-scaled silhouette landmarks from Siemens SR B side/plan (p42),
# with rail datum and roof crown from the cross-sections p45. These are
# dimensions/shape observations, not the source artwork or a reused asset.
const NPROFILE:=[ [0.,.025,1.43,1.51],[.10,.29,1.21,1.69],[.28,.49,1.13,1.94],[.52,.71,1.08,2.13],[.90,.89,1.045,2.39],[1.40,1.08,1.03,2.78],[2.,1.26,1.035,3.28],[2.65,1.38,1.055,3.65],[3.4,1.48,1.08,3.96],[4.1,1.575,1.11,4.14],[4.8,1.624,1.13,4.26],[5.55,W,1.16,4.32],[6.,W,.99,4.34] ]
const CROSS:=[ [.99,.84],[1.10,1.12],[1.23,1.36],[1.42,1.53],[1.71,W],[2.12,W],[2.72,W],[3.32,1.623],[3.50,1.590],[3.71,1.50],[3.92,1.358],[4.12,1.13],[4.26,.94],[4.310,.74],[4.335,.54],[4.34,0.] ]
const REDMASK:=[ [1.93,0.],[1.985,.26],[2.09,.402],[2.25,.515],[2.45,.64],[2.65,.78],[2.84,.93],[3.04,1.13],[3.22,1.21],[3.50,1.10] ]
static func lerp_knots(x:float,knots:Array,col:int)->float:
 for i in range(knots.size()-1):
  if x<=knots[i+1][0]:return lerpf(knots[i][col],knots[i+1][col],clampf((x-knots[i][0])/(knots[i+1][0]-knots[i][0]),0.,1.))
 return knots[-1][col]
static func slope(a:float,b:float)->float:
 return 0. if a*b<=0. else 2.*a*b/(a+b)
# Monotone cubic interpolation through the measured stations, eliminating
# the visible planar breaks in the earlier conical head. No overshoot.
static func loft_value(x:float,knots:Array,col:int)->float:
 for i in range(knots.size()-1):
  if x<=knots[i+1][0]:
   var dx:float=knots[i+1][0]-knots[i][0];var a:float=knots[i][col];var c:float=knots[i+1][col];var t:=clampf((x-knots[i][0])/dx,0.,1.);var d:float=(c-a)/dx
   var m0:=slope((a-float(knots[i-1][col]))/(float(knots[i][0])-float(knots[i-1][0])),d) if i>0 else d
   var m1:=slope(d,(float(knots[i+2][col])-c)/(float(knots[i+2][0])-float(knots[i+1][0]))) if i+2<knots.size() else d
   return (2.*t*t*t-3.*t*t+1.)*a+(t*t*t-2.*t*t+t)*dx*m0+(-2.*t*t*t+3.*t*t)*c+(t*t*t-t*t)*dx*m1
 return knots[-1][col]
static func width_at(y:float)->float:
 return loft_value(y,CROSS,1)
static func nose_point(d:float,theta:float)->Vector3:
 var w:=loft_value(d,NPROFILE,1);var lo:=loft_value(d,NPROFILE,2);var hi:=loft_value(d,NPROFILE,3)
 var t:=cos(theta);var u:=.5+.5*signf(t)*pow(absf(t),.67);var yy:=lo+(hi-lo)*u
 var side:=sin(theta);var base_y:=.99+(BODYTOP-.99)*u
 var x:=float(signf(side))*minf(w,width_at(base_y)*w/W)
 # The front undernose is a continuous ovoid, not two side lobes
 # meeting a flat triangular underside. Blend to the real flat belly only
 # behind the nose, where the bogie clearance opens.
 x*=lerpf(1.,sqrt(clampf(u/.075,0.,1.)),1.-smoothstep(2.15,3.8,d))
 return Vector3(x,yy,-HALF_HEAD+.33+d)
static func nose_normal(d:float,theta:float)->Vector3:
 var a:=nose_point(minf(6.,d+.008),theta)-nose_point(maxf(.001,d-.008),theta)
 var q:=nose_point(d,theta+.008)-nose_point(d,theta-.008)
 return q.cross(a).normalized()
static func ellipse_xy(p:Vector3,c:float,rx:float,ry:float)->float:
 return pow(p.x/rx,2.)+pow((p.y-c)/ry,2.)
static func nose_class(d:float,theta:float,p:Vector3)->int:
 var th:=absf(theta)
 # Russian EVS2 is read in the frontal projection, not an oval drawn in
 # arbitrary loft UV. Broad blue-black oval rim and much taller actual
 # windscreen; top frit remains broader than the lower edge.
 if d<5.45 and th<1.53 and ellipse_xy(p,3.55,1.235,.665)<1.:
  if ellipse_xy(p,3.485,1.13,.492)<1.:return 3
  return 2
 # Sloping side panoramic band: dark pillars between the visibly angled
 # forward panes, two flat rectangular rear panes (manufacturer p40).
 var bottom:=lerp_knots(d,[[1.83,2.60],[2.78,2.64],[4.20,2.65],[6.,2.65]],1)
 var top:=lerp_knots(d,[[1.83,2.76],[2.78,3.12],[4.2,3.33],[6.,3.35]],1)
 if d>1.92 and th>1.05 and th<2.22 and p.y>=bottom and p.y<=top:
  var slant:=d-(p.y-2.65)*.55
  if d>2.10 and p.y>bottom+.046 and p.y<top-.062 and absf(slant-3.00)>.095 and absf(slant-4.19)>.105 and absf(slant-5.20)>.075:return 5
  return 2
 # Red mask extends over the curved face from the whole lower windscreen
 # edge down to the rounded narrow chin. Distinct from a generic ICE stripe.
 if th<1.65 and d<4.5 and p.y>1.93 and p.y<3.44 and absf(p.x)<lerp_knots(p.y,REDMASK,1):return 1
 # Tapering blue/red waist sweep continues onto the actual side shell.
 if d>1.1 and th>1.30 and th<2.34:
  var y:=lerp_knots(d,[[1.1,1.89],[2.,2.06],[3.,2.22],[4.3,2.335],[6.,2.439]],1)
  var height:=lerp_knots(d,[[1.1,.005],[2.,.081],[3.,.13],[6.,.124]],1)
  if p.y>y-height and p.y<=y-height*.48:return 1
  if p.y>y-height*.48 and p.y<=y:return 4
 if p.y<1.67:return 4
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
 # Refine only intersected colour/glass borders to a few millimetres.
 if depth>0 and (codes.min()!=codes.max() or codes[0]!=cat):
  patch(b,g,d0,du,a,tu,depth-1);patch(b,g,d0,du,tu,q,depth-1);patch(b,g,du,d1,a,tu,depth-1);patch(b,g,du,d1,tu,q,depth-1);return
 if du>3.0 and mid.y<1.46 and absf(tu)>1.30:return
 var ns:Array=[smooth_normal(d0,a),smooth_normal(d0,q),smooth_normal(d1,q),smooth_normal(d1,a)]
 var mesh:Builder=g if cat in [3,5] else b;var c:Color=[PWHITE,PRED,MASK0,RUS_GLASS,PBLUE,Color(.075,.118,.15,.86)][cat]
 skin_tri(mesh,[p[0],p[1],p[2]],[ns[0],ns[1],ns[2]],c);skin_tri(mesh,[p[0],p[2],p[3]],[ns[0],ns[2],ns[3]],c)
# Independently locate the nearest actual surface at a frontal x/y. This
# lets the curved, shallow lamp pockets, cover joints and wiper lie in the
# same visible frontal layout as the documented Russian head, not on a plane.
static func theta_at(d:float,y:float)->float:
 var lo:=loft_value(d,NPROFILE,2);var hi:=loft_value(d,NPROFILE,3)
 var v:=clampf(2.*(y-lo)/maxf(hi-lo,.001)-1.,-1.,1.)
 return acos(signf(v)*pow(absf(v),1./.67))
static func fits_xy(d:float,x:float,y:float)->bool:
 var lo:=loft_value(d,NPROFILE,2);var hi:=loft_value(d,NPROFILE,3)
 if y<lo or y>hi:return false
 return nose_point(d,theta_at(d,y)).x+.00005>=absf(x)
static func front_coords(p:Vector2)->Vector2:
 var lo:=0.;var hi:=6.
 for i in 61:
  var d:=i*.10
  if fits_xy(d,p.x,p.y):hi=d;lo=maxf(0.,d-.10);break
 for k in 13:
  var d:float=(lo+hi)*.5
  if fits_xy(d,p.x,p.y):hi=d
  else:lo=d
 return Vector2(hi,theta_at(hi,p.y)*(1. if p.x>=0. else -1.))
static func front_vertex(p:Vector2,offset:float)->Array:
 var uv:=front_coords(p);var n:=smooth_normal(uv.x,uv.y)
 return [nose_point(uv.x,uv.y)+n*offset,n]
static func front_face(b:Builder,pts:Array,offset:float,col:Color):
 # Radial subdivision follows the double-curvature of the actual nose.
 var c:=Vector2.ZERO
 for p in pts:c+=p
 c/=float(pts.size())
 for i in pts.size():
  var a:Vector2=pts[i];var z:Vector2=pts[(i+1)%pts.size()]
  for j in 4:
   for k in 4:
    var f0:=float(j)/4.;var f1:=float(j+1)/4.;var t0:=float(k)/4.;var t1:=float(k+1)/4.
    var uv:Array=[c.lerp(a.lerp(z,t0),f0),c.lerp(a.lerp(z,t1),f0),c.lerp(a.lerp(z,t1),f1),c.lerp(a.lerp(z,t0),f1)]
    var pv:Array=[];var nv:Array=[]
    for u in uv:
     var v:=front_vertex(u,offset);pv.append(v[0]);nv.append(v[1])
    skin_tri(b,[pv[0],pv[1],pv[2]],[nv[0],nv[1],nv[2]],col);skin_tri(b,[pv[0],pv[2],pv[3]],[nv[0],nv[2],nv[3]],col)
static func front_path(b:Builder,coords:Array,offset:float,col:Color,r:float):
 var pts:Array=[]
 for i in range(coords.size()-1):
  var a:Vector2=coords[i];var q:Vector2=coords[i+1];var amount:=maxi(1,ceili(a.distance_to(q)/.065))
  for j in amount:pts.append(front_vertex(a.lerp(q,float(j)/amount),offset)[0])
 pts.append(front_vertex(coords[-1],offset)[0]);tube(b,pts,r,col,8)
static func front_disk(b:Builder,c:Vector2,r:float,offset:float,col:Color):
 var n:=24;var mid:=front_vertex(c,offset);var last:=front_vertex(c+Vector2(r,0.),offset)
 for i in range(1,n+1):
  var a:=TAU*i/float(n);var p:=front_vertex(c+Vector2(cos(a),sin(a))*r,offset)
  skin_tri(b,[mid[0],last[0],p[0]],[mid[1],last[1],p[1]],col);last=p
static func optics(b:Builder,g:Builder):
 # Actual wide silver trapezoidal centre panel: projector and two marker
 # wells in a shallow housing, not a row of exposed cylinders.
 var centre:Array=[Vector2(-.36,2.91),Vector2(.36,2.91),Vector2(.31,2.65),Vector2(-.31,2.65)]
 front_face(b,centre,.011,Color("#414a50"))
 front_face(b,[Vector2(-.335,2.891),Vector2(.335,2.891),Vector2(.287,2.674),Vector2(-.287,2.674)],.016,Color("#aeb9bd"))
 for lens in [[0.,2.784,.100],[-.215,2.79,.059],[.215,2.79,.059]]:
  var c:=Vector2(lens[0],lens[1]);var r:float=lens[2]
  front_disk(b,c,r+.017,.023,Color("#69757c"));front_disk(b,c,r,.027,Color("#778d92"));front_disk(g,c,r-.009,.032,Color(.62,.72,.72,.19))
 for lr in [-1.,1.]:
  # The lower slanted two-lens panels flank the red wedge; narrow inner
  # black recesses and optical relief follow the same actual curved shell.
  var poly:Array=[Vector2(.58*lr,2.51),Vector2(1.09*lr,2.55),Vector2(1.00*lr,2.15),Vector2(.76*lr,2.12)]
  front_face(b,poly,.011,Color("#53606a"))
  front_face(b,[Vector2(.618*lr,2.487),Vector2(1.062*lr,2.521),Vector2(.974*lr,2.18),Vector2(.778*lr,2.15)],.016,Color("#aebac0"))
  for lens in [[.884,2.432,.077],[.903,2.255,.097]]:
   var c:=Vector2(lr*float(lens[0]),lens[1]);var r:float=lens[2]
   front_disk(b,c,r+.014,.021,Color("#626f76"));front_disk(b,c,r,.025,Color("#758990"));front_disk(g,c,r-.009,.031,Color(.61,.72,.72,.19))
  for k in 5:
   var y:=2.46-k*.050;var x:float=lr*(.589+k*.030)
   front_path(b,[Vector2(x-lr*.072,y),Vector2(x+lr*.067,y+.009)],.017,Color("#27343a"),.009)
  # Distinct top markers in the black windshield border.
  var c:=Vector2(lr*.985,3.53)
  front_disk(b,c,.065,.016,Color("#29343b"));front_disk(b,c,.046,.023,Color("#b3c2c3"));front_disk(g,c,.037,.028,Color(.75,.78,.70,.19))
static func nose(b:Builder,g:Builder):
 var nd:=75;var nt:=96
 for j in nd:
  var d0:=6.*j/nd;var d1:=6.*(j+1)/nd
  for i in nt:
   var a:float=-PI+TAU*i/nt;var q:float=-PI+TAU*(i+1)/nt
   patch(b,g,d0,d1,a,q,3)
  if d1<3.0:
   b.quad(nose_point(d0,-PI),nose_point(d0,PI),nose_point(d1,PI),nose_point(d1,-PI),PBLUE,Vector3.DOWN)
 # Broad curved coupling cover. Fine outer divisions, real central joint.
 var cover:Array=[]
 for i in 41:
  var a:=TAU*i/40.;cover.append(Vector2(1.07*cos(a),1.565+.433*sin(a)))
 front_path(b,cover,.006,Color("#495660"),.007)
 front_path(b,[Vector2(.03,1.997),Vector2(.032,1.73),Vector2(.042,1.135)],.010,Color("#51616a"),.007)
 # Front hatch division immediately below the centre light plate.
 front_path(b,[Vector2(-.91,2.795),Vector2(-.37,2.663),Vector2(.37,2.663),Vector2(.91,2.795)],.010,Color("#672b2d"),.007)
 optics(b,g)
 # Two centrally pivoted windshield wipers with the real visible blade
 # angles. They follow the surface with only physical hardware clearance.
 front_path(b,[Vector2(.015,3.013),Vector2(.092,3.26),Vector2(.145,3.56)],.035,BLACK,.017)
 front_path(b,[Vector2(.142,3.56),Vector2(.005,3.77)],.039,BLACK,.016)
 front_path(b,[Vector2(.155,3.01),Vector2(.208,3.19),Vector2(.185,3.52)],.029,MESH_DARK,.012)
 # Red low snow apron, flush with the blue belly instead of the earlier
 # visually detached black bumper. Rolled red lip and actual rear support.
 beveled(b,Vector3(0,.95,-HALF_HEAD+1.48),Vector3(1.85,.30,.83),.065,BLACK)
 for j in 32:
  var x0:float=lerpf(-1.195,1.195,j/32.);var x1:float=lerpf(-1.195,1.195,(j+1)/32.)
  var z0:float=-HALF_HEAD+.72+.42*pow(absf(x0)/1.195,2)
  var z1:float=-HALF_HEAD+.72+.42*pow(absf(x1)/1.195,2)
  var a:=Vector3(x0,.75+.055*pow(absf(x0)/1.195,6.),z0);var q:=Vector3(x1,.75+.055*pow(absf(x1)/1.195,6.),z1)
  var u:=Vector3(x0,1.085-.028*pow(absf(x0)/1.195,5.),z0+.26);var v:=Vector3(x1,1.085-.028*pow(absf(x1)/1.195,5.),z1+.26)
  b.quad(a,q,v,u,Color("#c83b28"),Vector3.FORWARD)
  b.quad(a,q,q+Vector3(0,-.077,.09),a+Vector3(0,-.077,.09),Color("#a62e24"),Vector3.FORWARD)
  b.quad(u,v,v+Vector3.BACK*.42,u+Vector3.BACK*.42,Color("#ae3426"),Vector3.UP)
static func body_paint(y:float)->Color:
 if y<1.67:return PBLUE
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
  for q in [[0.,.90],[.90,1.61]]:
   openings.append([begin+q[0],begin+q[1],"wide"])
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
  var lower:=1.67;var top:=3.44
  for o in openings:
   var z0:float=maxf(float(o[0]),begin);var z1:float=minf(float(o[1]),end)
   if z0<cursor-.001 or z1<z0+.1:continue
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
    if o[2]=="wide":
     side_quad(b,lr,W,z0,z1,2.439,2.65,PWHITE);side_quad(b,lr,W,z0,z1,3.35,top,PWHITE)
     side_quad(b,lr,W,z0,z1,2.65,2.704,MASK0);side_quad(b,lr,W,z0,z1,3.288,3.35,MASK0)
     side_quad(b,lr,W,z0,z0+.072,2.704,3.288,MASK0);side_quad(b,lr,W,z1-.072,z1,2.704,3.288,MASK0)
     side_quad(g,lr,W-.019,z0+.072,z1-.072,2.704,3.288,Color(.075,.118,.15,.86))
    else:
     window(b,g,lr,W,z0,z1,2.439,top,2.672,3.332,PWHITE,(z1-z0)*.968)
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
  var skirts:Array=[1.67,1.58,1.48,1.38,1.24,1.10,1.03]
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
