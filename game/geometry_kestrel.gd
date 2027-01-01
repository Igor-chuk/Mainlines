extends "res://geometry_common.gd"
# ЭВС360 public design preview, not certified production data. See
# docs/EXPANSION9_REFERENCE.md for engineer's concept + 2026 actual body,
# glass mask, bogie images and Moscow full-size exhibition cabin.
# Original surface generation, independent from Russian Siemens Velaro.
const W:=1.670
const TOP:=4.640
const FLOOR_Y:=1.73
const HALF_H:=13.125
const HALF_M:=12.375
const NOSE_Z:=-12.875
const BEAK:=7.20
const SILVER0:=Color("#9fa9b0")
const SILVER1:=Color("#b2bcc2")
const GRAPHITE:=Color("#424a50")
const BLACK0:=Color("#212b31")
const HEAD_BAND:=Color("#333b40")
const RED0:=Color("#bc3437")
const GLASS0:=Color(.105,.18,.22,.67)
const SEAM:=Color("#626c71")
const TAN:=Color("#c2af97")
const WALL0:=Color("#d5c9b8")
const WOOD:=Color("#ae8867cc")
const MAT0:=Color("#686261")
const LIGHT0:=Color("#f5f0d7")
static func tube(b:Builder,pts:Array,r:float,c:Color,n:int=10):
 for i in range(1,pts.size()):b.cylinder(pts[i-1],pts[i],r,c,n)
static func interp(x:float,table:Array,col:int)->float:
 for i in range(table.size()-1):
  if x<=table[i+1][0]:return lerpf(table[i][col],table[i+1][col],clampf((x-table[i][0])/(table[i+1][0]-table[i][0]),0.,1.))
 return table[-1][col]
static func width(y:float)->float:
 return interp(y,[[.99,.86],[1.13,1.15],[1.29,1.40],[1.47,1.62],[1.70,W],[2.98,W],[3.45,1.648],[3.73,1.60],[4.02,1.47],[4.22,1.29],[4.40,1.03],[4.55,.65],[4.615,.33],[TOP,0.]],1)
# The production mask photograph shows a long, wedge-shaped shell with
# broad lower cover and distinct high cheek, not a round bullet cone.
# The published width/height constrain sections; length profile is provisional.
static func nose_point(d:float,t:float)->Vector3:
 var tab:Array=[[0.,.78,1.14,1.94],[.10,1.04,1.025,2.13],[.30,1.20,.99,2.25],[.65,1.37,.99,2.46],[1.12,1.50,1.00,2.72],[1.76,1.59,1.025,2.98],[2.55,1.646,1.04,3.28],[3.38,W,1.06,3.57],[4.20,W,1.07,3.93],[5.00,W,1.06,4.24],[5.85,W,1.04,4.47],[6.58,W,1.00,4.60],[BEAK,W,.99,TOP]]
 var top:=interp(d,tab,3);var lo:=interp(d,tab,2);var w:=interp(d,tab,1)
 var a:=cos(t);var shape:float=.5+.5*signf(a)*pow(absf(a),.61)
 var y:=lerpf(lo,top,shape);var base:=lerpf(.99,TOP,shape)
 var x:=signf(sin(t))*width(base)*w/W
 return Vector3(x,y,NOSE_Z+d)
static func normal(d:float,t:float)->Vector3:
 var p:=nose_point(d,t);var u:=nose_point(minf(BEAK,d+.007),t)-nose_point(maxf(0.,d-.007),t);var v:=nose_point(d,t+.010)-nose_point(d,t-.010)
 var n:=v.cross(u).normalized();var centre:=Vector3(0,(nose_point(d,0.).y+nose_point(d,PI).y)*.5,p.z+.22)
 return -n if n.dot(p-centre)<0. else n
static func category(d:float,t:float,p:Vector3)->int:
 var x:=absf(p.x);var y:=p.y
 # Strong narrow dark central band, tapering to the polished beak.
 var stripe:=lerpf(.66,1.08,smoothstep(.75,5.8,d))
 # Four-sided trapezoidal sloped windshield, as on 2026 fitted mask.
 var winwide:=lerpf(.80,1.00,smoothstep(3.55,6.35,d))
 if d>3.44 and d<6.45 and x<winwide and absf(t)<1.50:
  if d>3.60 and d<6.28 and x<winwide-.082:return 3
  return 2
 # Small angular side cabin glazing follows the shoulder, not the
 # published exterior promotional bird decal from the 2024 show model.
 if d>5.05 and d<BEAK and absf(t)>1.05 and y>2.64 and y<3.68 and x>1.31:
  if d>5.28 and d<7.15 and y>2.75 and y<3.54:return 3
  return 2
 if d<1.38 and y<1.77 and x<.85+(.14*d):return 4
 if d<5.96 and x<stripe and absf(t)<1.45:return 2
 if y<1.57:return 1
 return 0
static func skin_tri(b:Builder,p:Array,ns:Array,col:Color):
 if (p[2]-p[0]).cross(p[1]-p[0]).length_squared()<1.e-12:return
 var order:Array=[0,1,2]
 if (p[2]-p[0]).cross(p[1]-p[0]).dot(ns[0]+ns[1]+ns[2])<0.:order=[0,2,1]
 for k in order:b.vertices.append(p[k]);b.normals.append(ns[k]);b.colors.append(col)
static func patch(b:Builder,g:Builder,d0:float,d1:float,a:float,q:float,depth:int):
 var du:float=(d0+d1)*.5;var tu:float=(a+q)*.5
 var p:Array=[nose_point(d0,a),nose_point(d0,q),nose_point(d1,q),nose_point(d1,a)]
 var mid:=nose_point(du,tu);var cat:=category(du,tu,mid)
 var codes:Array=[category(d0,a,p[0]),category(d0,q,p[1]),category(d1,q,p[2]),category(d1,a,p[3])]
 if depth>0 and (codes.min()!=codes.max() or codes[0]!=cat):
  patch(b,g,d0,du,a,tu,depth-1);patch(b,g,d0,du,tu,q,depth-1);patch(b,g,du,d1,a,tu,depth-1);patch(b,g,du,d1,tu,q,depth-1);return
 if du>4.5 and mid.y<1.44 and absf(tu)>1.27:return
 var ns:Array=[normal(d0,a),normal(d0,q),normal(d1,q),normal(d1,a)]
 var mesh:Builder=g if cat==3 else b;var c:Color=[SILVER0,GRAPHITE,HEAD_BAND,GLASS0,RED0][cat]
 skin_tri(mesh,[p[0],p[1],p[2]],[ns[0],ns[1],ns[2]],c);skin_tri(mesh,[p[0],p[2],p[3]],[ns[0],ns[2],ns[3]],c)
static func at_height(d:float,y:float,side:float)->Vector3:
 var a:=0.;var q:=PI-.001
 for i in 15:
  var mid:float=(a+q)*.5
  if nose_point(d,mid).y>y:a=mid
  else:q=mid
 var theta:float=(a+q)*.5*side
 return nose_point(d,theta)+normal(d,theta)*.024
static func light_ribbon(b:Builder,lamp:Builder,path:Array,width_:float):
 # Actual visible thin Y light guide, body-conforming curve, in separate
 # actual emissive mesh, not a painted bright rectangle or global lighting.
 for j in range(path.size()-1):
  var a:Vector3=path[j];var q:Vector3=path[j+1];var tangent:Vector3=(q-a).normalized()
  var outward:=Vector3(signf(a.x),.25,-.28).normalized();var cross:=tangent.cross(outward).normalized()*width_
  b.quad(a-cross*1.35,q-cross*1.35,q+cross*1.35,a+cross*1.35,BLACK0,outward)
  var p:=outward*.008;lamp.quad(a-cross+p,q-cross+p,q+cross+p,a+cross+p,LIGHT0,outward)
static func nose(b:Builder,g:Builder,lamp:Builder):
 var nd:=84;var nt:=96
 for j in nd:
  for i in nt:patch(b,g,BEAK*j/nd,BEAK*(j+1)/nd,-PI+TAU*i/nt,-PI+TAU*(i+1)/nt,3)
 # Low broad front cover, raised edges and a small continuous nose skirt;
 # cap closes the real truncated beak at d=0 instead of a hole.
 var levels:Array=[1.14,1.18,1.24,1.30,1.36,1.42,1.48,1.54,1.60,1.66,1.73,1.80,1.87,1.92,1.94]
 for i in range(levels.size()-1):
  var y:float=levels[i];var yy:float=levels[i+1]
  var x:float=absf(at_height(0.,y,1.).x);var xx:float=absf(at_height(0.,yy,1.).x)
  b.quad(Vector3(-x,y,NOSE_Z-.009),Vector3(x,y,NOSE_Z-.009),Vector3(xx,yy,NOSE_Z-.009),Vector3(-xx,yy,NOSE_Z-.009),RED0 if y<1.73 else HEAD_BAND,Vector3.FORWARD)
 b.block(Vector3(0,1.08,NOSE_Z+.25),Vector3(1.38,.18,.49),GRAPHITE)
 for side in [-1.,1.]:
  var guide:Array=[];var branch:Array=[]
  for j in 35:
   var d:float=.18+5.75*j/34.;var y:=interp(d,[[.18,1.90],[1.1,2.00],[2.5,2.17],[4.3,2.38],[5.2,2.61],[5.93,2.92]],1)
   guide.append(at_height(d,y,side))
  for j in 22:
   var d:float=4.18+1.37*j/21.;var y:=lerpf(2.36,1.70,j/21.)
   branch.append(at_height(d,y,side))
  light_ribbon(b,lamp,guide,.032);light_ribbon(b,lamp,branch,.034)
  # Sculpted cheek service cover edges follow shell (nonfunctional detail).
  var seam:Array=[]
  for k in 28:
   var a:=TAU*k/28.;seam.append(at_height(2.37+.80*cos(a),1.72+.21*sin(a),side))
  seam.append(seam[0]);tube(b,seam,.009,SEAM,6)
  # Two visible black wiper blades on the trapezoidal glass.
  var p:=nose_point(3.84,.24*side)+Vector3.FORWARD*.032;var q:=nose_point(5.43,.30*side)+Vector3.FORWARD*.03
  tube(b,[p,p.lerp(q,.51)+Vector3.RIGHT*.042*side,q],.014,BLACK0)
  tube(b,[q-Vector3.RIGHT*.22,q+Vector3.RIGHT*.24],.021,BLACK0)
 # Central cover seam: a real dark panel-edge path across the top and cheeks.
 for d in [.64,1.42]:
  var path:Array=[]
  for k in 57:
   var t:float=lerpf(-1.85,1.85,k/56.);path.append(nose_point(d,t)+normal(d,t)*.012)
  tube(b,path,.009,BLACK0,7)
static func window_slots(start:float,end:float,head:bool,doors:Array,klass:int)->Array:
 var out:Array=[];var step:=2.04 if klass==0 else 1.88;var z:=start+.94 if head else start+3.45
 while z+1.52<end-1.6:
  var good:=true
  for d in doors:
   if absf(z-float(d))<1.34:good=false
  if good:out.append(z)
  z+=step
 return out
static func internal_reveal(b:Builder,lr:int,z:float):
 # Narrow sculpted jamb around the exact exterior .63m cutout; not an
 # opaque plate behind glass. Continuous rubber/back-painted inner edge.
 var outer:=roundrect(z,3.015,1.55,.755,.14);var inner:=roundrect(z,3.015,1.334,.545,.087)
 for i in outer.size():
  var j:=(i+1)%outer.size();b.quad(Vector3(lr*1.565,outer[i].y,outer[i].x),Vector3(lr*1.565,outer[j].y,outer[j].x),Vector3(lr*1.608,inner[j].y,inner[j].x),Vector3(lr*1.608,inner[i].y,inner[i].x),Color("#897b6ede"),Vector3(-lr,0,0))
  b.quad(Vector3(lr*1.608,inner[i].y,inner[i].x),Vector3(lr*1.608,inner[j].y,inner[j].x),Vector3(lr*1.612,inner[j].y,inner[j].x),Vector3(lr*1.612,inner[i].y,inner[i].x),BLACK0,Vector3(-lr,0,0))
 beveled(b,Vector3(lr*1.515,2.605,z),Vector3(.155,.033,1.52),.013,Color("#c7bdad"))
static func sidewall(b:Builder,g:Builder,start:float,end:float,head:bool,doors:Array,klass:int):
 var items:Array=[]
 for z in doors:items.append([z-.52,z+.52,0])
 # Real separate rounded dark window cutouts; the same authored opening
 # centres now also construct the visible inner reveal and window surrounds.
 for z in window_slots(start,end,head,doors,klass):items.append([z-.755,z+.755,1])
 items.sort_custom(func(a,c):return a[0]<c[0])
 for lr in [-1,1]:
  var pos:=start
  for it in items:
   var l:float=maxf(start,it[0]);var r:float=minf(end,it[1]);if l<pos+.008 or r-l<.1:continue
   wall_band(b,lr,pos,l)
   if it[2]==0:
    for e in [l,r]:b.block(Vector3(lr*(W-.018),2.77,e),Vector3(.080,2.10,.046),SEAM)
   else:
    side_quad(b,lr,W,l,r,1.74,2.62,SILVER0);side_quad(b,lr,W,l,r,3.40,3.56,SILVER1)
    window(b,g,lr,W,l,r,2.62,3.40,2.70,3.33,HEAD_BAND,(r-l)*.94)
   pos=r
  wall_band(b,lr,pos,end)
  # Sloped silver roof shoulder continues from nose loft; no hole at door
  # head, except real single-leaf doorway below its 3.80m head.
  var ys:Array=[3.56,3.67,3.77,3.84,3.97,4.10,4.22,4.34,4.43,4.51,4.56,4.60,4.627,TOP]
  for j in range(ys.size()-1):
   var lo:float=ys[j];var hi:float=ys[j+1];var ranges:Array=[[start,end]]
   if lo<3.84:
    ranges=[];var prev:=start
    for d in doors:
     var l:float=float(d)-.52;var r:float=float(d)+.52
     if l>prev:ranges.append([prev,l])
     prev=r
    if prev<end:ranges.append([prev,end])
   for r in ranges:
    var dz:float=r[1]-r[0];var p:=Vector3(lr*(W if lo==3.56 else width(lo)),lo,r[0]);var q:=Vector3(lr*width(hi),hi,r[0])
    b.quad(p,q,q+Vector3.BACK*dz,p+Vector3.BACK*dz,SILVER1,Vector3(lr*(hi-lo),absf(p.x-q.x),0.))
  # Rounded full-width aerodynamic underfloor skirt, actual bogie cut-outs.
  var offset:=.87 if head else 0.
  var breaks:Array=[start,-8.77+offset-2.,-8.77+offset+2.,8.77+offset-2.,8.77+offset+2.,end];breaks.sort()
  for i in range(breaks.size()-1):
   var a:float=maxf(start,breaks[i]);var q:float=minf(end,breaks[i+1]);if q-a<.02:continue
   var m:float=(a+q)*.5;var wheel:=absf(m+8.77-offset)<2. or absf(m-8.77-offset)<2.
   var lows:Array=[1.74,1.61,1.47,1.31,1.17,1.03]
   for j in range(lows.size()-1):
    if wheel and j>=2:continue
    var y:float=lows[j];var yy:float=lows[j+1];var p:=Vector3(lr*width(y),y,a);var u:=Vector3(lr*width(yy),yy,a)
    b.quad(p,u,u+Vector3.BACK*(q-a),p+Vector3.BACK*(q-a),GRAPHITE,Vector3(lr*(y-yy),-absf(p.x-u.x),0))
   if not wheel:
    for zz in range(ceili(a+.32),floori(q-.32),2):
     b.block(Vector3(lr*1.638,1.60,zz),Vector3(.015,.16,.91),GRAPHITE.darkened(.16))
     b.block(Vector3(lr*1.65,1.62,zz+.31),Vector3(.012,.036,.10),SEAM)
  # Fine separate seal line and flush service-panel outline in the accepted
  # body envelope; these are cosmetic only. Door geometry unchanged.
  for i in range(ceili(start+1.),floori(end-1.),3):
   var zz:float=i
   b.block(Vector3(lr*(W+.002),1.822,zz),Vector3(.007,.012,2.65),Color("#6d777e"))
   for dx in [-.91,.91]:b.cylinder(Vector3(lr*(W+.003),1.86,zz+dx),Vector3(lr*(W+.006),1.86,zz+dx),.009,ALLOY,8)
  for d in doors:
   for dz in [-.52,.52]:b.block(Vector3(lr*(W+.003),2.77,d+dz),Vector3(.010,2.08,.018),BLACK0)
   for y in [1.73,3.83]:b.block(Vector3(lr*(W-.016),y,d),Vector3(.08,.039,1.04),SEAM)
   beveled(b,Vector3(lr*(W+.009),2.96,d+.78),Vector3(.029,.17,.42),.016,BLACK0)
   b.block(Vector3(lr*(W+.028),2.96,d+.78),Vector3(.009,.058,.33),Color("#b9d1c7"))
 beveled(b,Vector3(0,1.37,(start+end)*.5),Vector3(2.18,.37,end-start-.14),.07,GRAPHITE)
static func wall_band(b:Builder,lr:int,a:float,q:float):
 side_quad(b,lr,W,a,q,1.74,2.62,SILVER0);side_quad(b,lr,W,a,q,2.62,3.40,HEAD_BAND);side_quad(b,lr,W,a,q,3.40,3.56,SILVER1)
static func endwall(b:Builder,z:float,sign_:float):
 for lr in [-1.,1.]:
  var yvals:Array=[1.11,1.70,2.61,3.44,3.81,4.19,4.41,4.60,TOP]
  for k in range(yvals.size()-1):
   var y:float=yvals[k];var yy:float=yvals[k+1]
   b.quad(Vector3(lr*.62,y,z),Vector3(lr*width(y),y,z),Vector3(lr*width(yy),yy,z),Vector3(lr*.62,yy,z),SILVER0,Vector3(0,0,sign_))
 for y in [1.67,3.85]:b.block(Vector3(0,y,z),Vector3(1.24,.15,.13),GRAPHITE)
 for i in 4:
  var zz:float=z+sign_*(.07+i*.058)
  for lr in [-1,1]:beveled(b,Vector3(lr*.57,2.76,zz),Vector3(.15,2.02,.083),.029,BLACK0)
  b.block(Vector3(0,3.76,zz),Vector3(1.2,.15,.082),BLACK0);b.block(Vector3(0,1.73,zz),Vector3(1.2,.11,.082),BLACK0)
static func leaf()->Dictionary:
 var key:="kestrel_preview_door"
 if saved.has(key):return saved[key]
 var b:=Builder.new();var g:=Builder.new()
 for p in [[-.49,.49,-1.035,-.15],[-.49,.49,.59,1.035],[-.49,-.23,-.15,.59],[.23,.49,-.15,.59]]:b.block(Vector3(0,(p[2]+p[3])*.5,(p[0]+p[1])*.5),Vector3(.094,p[3]-p[2],p[1]-p[0]),SILVER0)
 var outer:=roundrect(0,.22,.46,.74,.15);var inner:=roundrect(0,.22,.39,.66,.13)
 for j in outer.size():
  var k:=(j+1)%outer.size();b.quad(Vector3(.053,outer[j].y,outer[j].x),Vector3(.053,outer[k].y,outer[k].x),Vector3(.036,inner[k].y,inner[k].x),Vector3(.036,inner[j].y,inner[j].x),BLACK0,Vector3.RIGHT)
 flat_glazing(g,1,.032,0,.22,.39,.66,.13,GLASS0)
 b.block(Vector3(.051,.28,-.38),Vector3(.015,.66,.15),HEAD_BAND);b.block(Vector3(.051,.28,.38),Vector3(.015,.66,.15),HEAD_BAND)
 b.cylinder(Vector3(.052,-.15,.33),Vector3(.074,-.15,.33),.042,BLACK0,24);b.cylinder(Vector3(.074,-.15,.33),Vector3(.081,-.15,.33),.028,Color("#8dc0a0"),20)
 var m:={"mesh":b.finalize(key),"glass":g.finalize(key+"_glass",true)};saved[key]=m;return m
static func roofgear(b:Builder,head:bool,panto:bool):
 # Public concept encloses much of the roof equipment; aerodynamic fairings
 # with shallow grilles and a visible independently shaped pantograph.
 for z in ([1.65,8.35] if head else [-6.0,6.0]):
  var levels:Array=[]
  for j in 12:
   var a:float=-2.36+4.72*j/11.;var t:=smoothstep(0.,.45,minf(a+2.36,2.36-a));levels.append(chamfer_loop(z+a,.69+.26*t,4.43,4.53+.11*t,.08))
  b.loft(levels,Color("#a5abad"))
  for lr in [-1.,1.]:
   for j in 31:b.block(Vector3(lr*.944,4.57,z-1.73+j*.115),Vector3(.024,.116,.055),SEAM)
 if panto:
  var z:=.9
  for lr in [-1.,1.]:
   for zz in [z-.82,z+.70]:
    for k in 6:b.cylinder(Vector3(lr*.63,4.57+k*.045,zz),Vector3(lr*.63,4.596+k*.045,zz),.11,Color("#937f6e"),18)
  beveled(b,Vector3(0,4.86,z),Vector3(1.55,.13,1.85),.045,GRAPHITE)
  for lr in [-1.,1.]:tube(b,[Vector3(lr*.59,4.90,z-.74),Vector3(lr*.34,5.54,z+.42),Vector3(lr*.19,6.24,z-.10)],.040,GRAPHITE,14)
  b.cylinder(Vector3(-.94,6.25,z-.10),Vector3(.94,6.25,z-.10),.038,BLACK0,14);b.block(Vector3(0,6.30,z-.10),Vector3(1.92,.025,.13),BLACK0)
static func cushion(b:Builder,center:Vector3,w:float,depth:float,col:Color):
 var sections:Array=[]
 for j in 8:
  var z:float=-depth*.5+depth*j/7.;var fac:float=.84+.16*sin(PI*j/7.)
  var ring:=chamfer_loop(center.z+z,w*.5*fac,center.y-.075*fac,center.y+.105*fac,.075)
  for k in ring.size():ring[k].x+=center.x
  sections.append(ring)
 b.loft(sections,col)
static func soft_back(b:Builder,x:float,y:float,z:float,w:float,h:float,depth:float,col:Color):
 var rings:Array=[];var norms:Array=[]
 for j in 17:
  var t:=j/16.;var fac:float=maxf(.04,pow(sin(PI*t),.30));var ring:Array=[];var ns:Array=[]
  for i in 24:
   var a:=TAU*i/24.;var xx:=cos(a);var zz:=sin(a)
   var px:=signf(xx)*pow(absf(xx),.70);var pz:=signf(zz)*pow(absf(zz),.77)
   ring.append(Vector3(x+px*w*.5*fac,y+h*t,z+.14*t+pz*depth*.5*fac))
   ns.append(Vector3(xx*cos((t-.5)*PI),sin((t-.5)*PI),zz*cos((t-.5)*PI)).normalized())
  rings.append(ring);norms.append(ns)
 for j in 16:
  for i in 24:
   var k:=(i+1)%24
   skin_tri(b,[rings[j][i],rings[j][k],rings[j+1][k]],[norms[j][i],norms[j][k],norms[j+1][k]],col)
   skin_tri(b,[rings[j][i],rings[j+1][k],rings[j+1][i]],[norms[j][i],norms[j+1][k],norms[j+1][i]],col)
static func seat(b:Builder,x:float,z:float,klass:int):
 var large:=klass<=1;var w:=.69 if klass==0 else .58 if klass==1 else .49
 var c:Color=TAN if large else Color("#a1a094") if klass==2 else Color("#8d7b70")
 c.a=.921
 var y:=FLOOR_Y
 beveled(b,Vector3(x,y+.17,z),Vector3(.28,.29,.45),.06,GRAPHITE)
 cushion(b,Vector3(x,y+.44,z-.02),w,.62,c)
 # Upholstered back with a continuous curved profile and true smooth per-
 # vertex normals. An independent sculpted pillow is not a bevel cube.
 soft_back(b,x,y+.48,z+.26,w,.86,.17,c)
 var pillow:=c.lightened(.07);pillow.a=.909
 soft_back(b,x,y+1.23,z+.38,w*.78,.25,.19,pillow)
 if large:
  for lr in [-1.,1.]:soft_back(b,x+lr*w*.33,y+1.09,z+.355,w*.24,.34,.19,pillow)
 # Delicate stitched ribs on the actual curved upholstery rather than
 # straight floating brown strips. Stitch path follows exact param shape.
 for lr in [-1.,1.]:
  var path:Array=[]
  for i in 17:
   var t:float=.15+.70*i/16.;var fac:float=maxf(.04,pow(sin(PI*t),.30));var px:float=lr*w*.24*fac
   var theta:=acos(pow(.48,1./.70));var pz:=pow(sin(theta),.77)
   path.append(Vector3(x+px,y+.48+.86*t,z+.26+.14*t-.085*pz*fac-.004))
  tube(b,path,.0035,c.darkened(.16),7)
 for lr in [-1.,1.]:
  var xx:float=x+lr*(w*.5+.04)
  beveled(b,Vector3(xx,y+.66,z+.035),Vector3(.075,.12,.58),.028,GRAPHITE)
  beveled(b,Vector3(xx,y+.59,z+.21),Vector3(.063,.19,.16),.024,GRAPHITE)
  if large:tube(b,[Vector3(xx-lr*.055,y+.50,z+.25),Vector3(xx-lr*.055,y+1.19,z+.34)],.009,c.darkened(.22),6)
 if klass==0:
  b.cylinder(Vector3(x+w*.69,y+.53,z-.10),Vector3(x+w*.69,y+.80,z-.10),.068,GRAPHITE,18)
  b.cylinder(Vector3(x+w*.69,y+.79,z-.10),Vector3(x+w*.69,y+.83,z-.10),.18,GRAPHITE,28)
  b.cylinder(Vector3(x+w*.69,y+.829,z-.10),Vector3(x+w*.69,y+.837,z-.10),.138,Color("#243d43df"),36)
  var center:=Vector3(x+w*.69,y+.839,z-.10)
  var p:Array=[]
  for j in 35:p.append(center+Vector3(.087*cos(TAU*j/34.),0.,.087*sin(TAU*j/34.)))
  tube(b,p,.002,Color("#83ada9df"),6)
  for j in 4:b.cylinder(center+Vector3(.10*cos(TAU*j/4.),0,.10*sin(TAU*j/4.)),center+Vector3(.10*cos(TAU*j/4.),.003,.10*sin(TAU*j/4.)),.009,Color("#98b7ad"),10)
static func interior(b:Builder,start:float,end:float,head:bool,doors:Array,klass:int,bistro:bool)->Array:
 var begin:=NOSE_Z+8.0 if head else start+.20
 # Walkable aisle, warm beige / wood exhibition design motifs and proper
 # visible stepped panel + independent ceiling light wash.
 b.block(Vector3(0,FLOOR_Y-.055,(begin+end)*.5),Vector3(3.09,.11,end-begin),MAT0)
 b.block(Vector3(0,FLOOR_Y+.007,(begin+end)*.5),Vector3(.93,.014,end-begin),Color("#8d8177"))
 for lr in [-1,1]:
  for center in window_slots(start,end,head,doors,klass):
   if center>begin+.15:internal_reveal(b,lr,float(center))
  var ranges:Array=[];var a:=begin
  for d in doors:
   if d+.58<a:continue
   if d-.56>a:ranges.append([a,d-.56]);a=d+.56
   else:a=maxf(a,d+.56)
  if a<end:ranges.append([a,end])
  for seg in ranges:
   var z0:float=seg[0];var z1:float=seg[1];var mid:float=(z0+z1)*.5;var ln:=z1-z0
   b.block(Vector3(lr*1.574,2.16,mid),Vector3(.14,.81,ln),WOOD if klass<2 else WALL0)
   b.block(Vector3(lr*1.574,2.60,mid),Vector3(.12,.071,ln),BLACK0)
   b.block(Vector3(lr*1.574,3.43,mid),Vector3(.12,.14,ln),WALL0)
   b.block(Vector3(lr*1.52,3.53,mid),Vector3(.14,.070,ln),Color("#8b7b68"))
   if klass==0:
    beveled(b,Vector3(lr*1.485,3.56,mid),Vector3(.077,.095,ln),.018,BLACK0)
    b.block(Vector3(lr*1.443,3.566,mid),Vector3(.011,.026,ln-.04),Color("#d4b292df"))
   for center in window_slots(start,end,head,doors,klass):
    if center>z0+.80 and center<z1-.80:
     var zz:float=center+.78;b.block(Vector3(lr*1.564,3.014,zz),Vector3(.065,.65,.135),WOOD if klass<2 else WALL0)
   for zz in range(ceili(z0+.22),floori(z1-.22),2):
    b.block(Vector3(lr*1.46,2.22,zz),Vector3(.025,.66,.034),WOOD.darkened(.19))
    b.block(Vector3(lr*1.48,2.44,zz+.37),Vector3(.038,.042,.38),LIGHT0)
   beveled(b,Vector3(lr*1.04,3.76,mid),Vector3(.92,.10,ln),.035,WALL0)
   b.block(Vector3(lr*.62,3.825,mid),Vector3(.056,.035,ln),LIGHT0)
   for zz in range(ceili(z0+.15),floori(z1-.15),2):b.block(Vector3(lr*1.17,3.82,zz),Vector3(.065,.17,.06),SEAM)
  for d in doors:
   for dz in [-.58,.58]:
    beveled(b,Vector3(lr*1.34,2.75,d+dz),Vector3(.59,2.02,.14),.028,WALL0)
    tube(b,[Vector3(lr*1.36,2.06,d+dz),Vector3(lr*1.36,3.46,d+dz)],.025,ALLOY)
   b.block(Vector3(lr*1.34,1.85,d),Vector3(.59,.04,1.02),ALLOY)
 # Curved high ceiling with authentic close slatted center feature from the
 # displayed first-class concept. Continuous real overhead interior.
 for j in 20:
  var x:float=lerpf(-1.42,1.42,j/20.);var q:float=lerpf(-1.42,1.42,(j+1)/20.)
  var y:float=4.10-.29*pow(absf(x)/1.42,2.);var yy:float=4.10-.29*pow(absf(q)/1.42,2.)
  b.quad(Vector3(x,y,begin),Vector3(q,yy,begin),Vector3(q,yy,end),Vector3(x,y,end),WALL0,Vector3.DOWN)
 for zz in range(ceili(begin*5),floori(end*5)):
  b.block(Vector3(0,4.05,zz*.20),Vector3(1.0,.042,.052),WOOD if klass==0 else Color("#b9ac99"))
 var positions:Array=[];var z:=begin+1.0;var spacing:=1.40 if klass==0 else 1.11 if klass==1 else .98
 while z<end-1.1:
  var clear:=true
  for d in doors:
   if absf(z-float(d))<1.03:clear=false
  if bistro and z>1.6:clear=false
  if clear:
   var xs:Array=[-1.04,1.02] if klass==0 else [-1.12,-.51,1.05] if klass==1 else [-1.11,-.57,.57,1.11]
   for x in xs:
    seat(b,x,z,klass);positions.append(Vector3(x,FLOOR_Y+.40,z))
  z+=spacing
 if bistro:
  beveled(b,Vector3(1.05,2.22,5.2),Vector3(.87,.98,6.8),.07,WOOD)
  beveled(b,Vector3(1.05,2.735,5.2),Vector3(1.02,.09,6.85),.034,LIGHT0)
  for zz in [2.4,3.8,5.2,6.6,8.0]:
   b.cylinder(Vector3(.18,FLOOR_Y,zz),Vector3(.18,2.26,zz),.055,GRAPHITE,16);b.cylinder(Vector3(.18,2.25,zz),Vector3(.18,2.38,zz),.23,TAN,24)
  for zz in [2.2,3.9,5.6,7.3]:
   beveled(b,Vector3(1.43,3.18,zz),Vector3(.21,.56,1.38),.05,GRAPHITE)
   b.block(Vector3(1.306,3.16,zz),Vector3(.028,.41,1.19),Color("#283c43"))
   b.block(Vector3(1.286,2.99,zz),Vector3(.042,.038,.82),ALLOY)
  for zz in [2.0,2.28,7.75]:b.cylinder(Vector3(1.29,2.79,zz),Vector3(1.29,2.92,zz),.064,Color("#d5c7b4"),24,.052)
 # Lavatory/service compartments, open centre gangway; exact layout provisional.
 for lr in [-1.,1.]:
  var zz:=end-.82
  var clear:=true
  for d in doors:
   if absf(zz-float(d))<1.0:clear=false
  if clear:beveled(b,Vector3(lr*1.05,2.69,zz),Vector3(.81,1.91,.73),.035,WALL0)
 return positions
static func cab(b:Builder):
 # Mock-up photo: one light beige central pilot chair, integrated black
 # wrap console, four screen areas plus horizontal game-control surface.
 # No production control/safety interface claimed or recreated.
 var base:=NOSE_Z
 beveled(b,Vector3(0,FLOOR_Y-.04,base+5.84),Vector3(2.72,.11,3.0),.04,Color("#82766b"))
 var curve:Array=[Vector3(-1.48,2.98,base+5.54),Vector3(-.94,2.98,base+4.94),Vector3(-.47,2.98,base+4.63),Vector3(0,2.98,base+4.58),Vector3(.47,2.98,base+4.63),Vector3(.94,2.98,base+4.94),Vector3(1.48,2.98,base+5.54)]
 for j in range(curve.size()-1):
  var a:Vector3=curve[j];var q:Vector3=curve[j+1];var p:=a+Vector3(0,.46,-.20);var r:=q+Vector3(0,.46,-.20)
  b.quad(a,q,r,p,BLACK0,Vector3(0,.4,.9));b.quad(a,q,q+Vector3.BACK*.51,a+Vector3.BACK*.51,BLACK0,Vector3.UP)
  b.quad(a+Vector3.BACK*.51,q+Vector3.BACK*.51,q+Vector3.BACK*.56-Vector3.UP*.78,a+Vector3.BACK*.56-Vector3.UP*.78,GRAPHITE,Vector3.BACK)
 tube(b,curve,.026,SEAM,12)
 for side in [-1.,1.]:
  for j in 10:
   var d:=4.25+j*.28;var u:=at_height(d,2.65,side);var v:=at_height(d+.28,2.65,side)
   var a:=Vector3(u.x*.93,2.65,u.z);var q:=Vector3(v.x*.93,2.65,v.z)
   b.quad(a,q,Vector3(q.x,FLOOR_Y,q.z),Vector3(a.x,FLOOR_Y,a.z),WALL0,Vector3(-side,0,0))
  tube(b,[Vector3(side*1.23,FLOOR_Y+.06,base+4.55),Vector3(side*1.30,FLOOR_Y+.06,base+6.85)],.018,LIGHT0,10)
 for j in 4:
  var x:float=[-1.02,-.35,.35,1.02][j];var zz:float=base+4.58+.52*pow(absf(x)/1.05,1.8)+.20
  var c:=Vector3(x,3.215,zz);var ww:=.52 if absf(x)>.7 else .59
  beveled(b,c,Vector3(ww,.322,.073),.020,BLACK0)
  b.block(c+Vector3.BACK*.045,Vector3(ww-.038,.282,.008),Color("#192b30df"))
  for i in 13:
   b.block(c+Vector3(-ww*.38+i*ww*.058,-.122,.051),Vector3(ww*.048,.006,.003),Color("#3d6874"))
  if j!=2:
   var axis:=c+Vector3(-ww*.18,.022,.054);var ring:Array=[]
   for i in 45:
    var a:=lerpf(-2.45,2.45,i/44.);ring.append(axis+Vector3(.078*sin(a),.078*cos(a),0))
   tube(b,ring,.0025,Color("#6fa6acdf"),6)
   for i in 11:
    var a:=lerpf(-2.45,2.45,i/10.);var v:=Vector3(sin(a),cos(a),0);tube(b,[axis+v*.061,axis+v*.069],.0018,Color("#aed1ccdf"),6)
   for i in 4:
    b.block(c+Vector3(ww*.18,.072-i*.035,.054),Vector3(ww*.29,.011,.003),Color("#56787cdf"))
    b.block(c+Vector3(ww*.12,.072-i*.035,.057),Vector3(ww*(.09+.025*(i%3)),.008,.003),Color("#90bbb0df"))
  else:saved.kestrel_speed_anchor=c+Vector3.BACK*.058
  b.block(c+Vector3(0,.137,.052),Vector3(ww-.045,.010,.003),Color("#52737adf"))
  for i in [-1.,1.]:b.cylinder(c+Vector3(i*(ww*.5-.024),-.148,.047),c+Vector3(i*(ww*.5-.024),-.148,.052),.007,SEAM,12)
 var touch:=Vector3(0,3.009,base+5.12);beveled(b,touch,Vector3(.86,.042,.32),.02,Color("#27373c"))
 for x in [-.31,-.20,-.10,.10,.20,.31]:b.block(touch+Vector3(x,.027,.05),Vector3(.065,.005,.046),Color("#76908ddf"))
 for lr in [-1.,1.]:
  for j in 5:
   var c:=Vector3(lr*(.78+j*.095),2.999,base+5.33+.10*j)
   b.cylinder(c,c+Vector3.UP*.021,.032,BLACK0,18);b.cylinder(c+Vector3.UP*.022,c+Vector3.UP*.026,.022,Color("#91adb1") if j%2==0 else Color("#a4a49a"),16)
  tube(b,[Vector3(lr*.36,2.91,base+5.28),Vector3(lr*.36,2.76,base+5.78)],.022,SEAM,12)
 for sign_ in [-1.,1.]:
  var p:=Vector3(sign_*.52,3.015,base+5.24);b.cylinder(p-Vector3.UP*.055,p,.069,BLACK0,18)
  var mark:=b.vertices.size()
  tube(b,[p,p+Vector3.UP*.09,p+Vector3(.026,.12,.065)],.021,GRAPHITE)
  beveled(b,p+Vector3(.026,.12,.065),Vector3(.12,.07,.07),.022,BLACK0)
  split_control(b,mark,p,"kestrel_power" if sign_<0. else "kestrel_brake")
 seat(b,0,base+5.91,1)
 # Rear hatch leaves normal game passage in the center.
 for lr in [-1.,1.]:beveled(b,Vector3(lr*1.06,2.94,base+7.61),Vector3(.91,2.42,.12),.026,WALL0)
static func speed(kmh:int)->ArrayMesh:
 var key:="kestrel_speed_%d"%clampi(kmh,0,360)
 if saved.has(key):return saved[key]
 var b:=Builder.new();var c:Vector3=saved.kestrel_speed_anchor;var frame:Array=[c,Vector3.RIGHT,Vector3.UP,Vector3.BACK]
 preload("res://geometry_2te25km.gd").te25_label_center(b,frame,str(kmh),0,-.013,.071,Color("#d2e7df"),.002)
 var a:=lerpf(-2.39,2.39,clampf(kmh/360.,0.,1.));var arc:Array=[]
 for j in 46:
  var t:float=lerpf(-2.39,a,j/45.);arc.append(c+Vector3(sin(t),cos(t),.0)*.100)
 tube(b,arc,.0035,Color("#9cd6be"),7)
 for j in 13:
  var t:float=lerpf(-2.39,2.39,j/12.);tube(b,[c+Vector3(sin(t),cos(t),0)*.111,c+Vector3(sin(t),cos(t),0)*.120],.0018,Color("#667d80"),6)
 var m:=b.finalize(key);saved[key]=m;return m
static func build(j:int)->Dictionary:
 var head:=j==0 or j==7;var klass:int=[0,1,2,3,3,3,2,3][j];var bistro:=j==4;var panto:=j in [1,6]
 var key:="kestrel_preview_%d"%j
 if saved.has(key):return saved[key]
 var b:=Builder.new();var g:=Builder.new();var inside:=Builder.new();var lamp:=Builder.new()
 var start:=NOSE_Z+BEAK if head else -HALF_M+.26;var end:=HALF_H-.25 if head else HALF_M-.26
 var doors:Array=[-HALF_H+9.65] if head else [-HALF_M+1.95] if bistro else [-HALF_M+1.95,-HALF_M+22.80]
 if head:nose(b,g,lamp)
 sidewall(b,g,start,end,head,doors,klass);endwall(b,end,1.)
 if not head:endwall(b,start,-1.)
 roofgear(b,head,panto)
 var positions:=interior(inside,start,end,head,doors,klass,bistro)
 if head:cab(inside)
 var d:={"mesh":b.finalize(key),"glass":g.finalize(key+"_glass",true),"interior":inside.finalize(key+"_interior"),"doors":doors,"bogie":8.77,"bogie_shift":.87 if head else 0.,"seats":positions}
 if head:
  var lm:=lamp.finalize(key+"_lens_light");var mat:=StandardMaterial3D.new();mat.albedo_color=LIGHT0;mat.emission_enabled=true;mat.emission=LIGHT0;mat.emission_energy_multiplier=1.6;mat.roughness=.23;lm.surface_set_material(0,mat);d.lamps=lm
 saved[key]=d;return d
static func bogie()->Mesh:
 var key:="kestrel_preview_bogie"
 if saved.has(key):return saved[key]
 # OEM public photo 23 Nov 2026: sprung axle boxes, markedly broad dark
 # frame and brake-disc geometry. Approximate dimensions for visual game.
 var b:=Builder.new();var y:=RAIL_Y+.46
 for lr in [-1.,1.]:
  beveled(b,Vector3(lr*1.13,y+.27,0),Vector3(.23,.38,3.19),.08,BLACK0)
  for z in [-1.25,1.25]:
   var p:=Vector3(lr*1.19,y,z);b.cylinder(p-Vector3.RIGHT*lr*.18,p+Vector3.RIGHT*lr*.12,.174,STEEL,28)
   for dz in [-.31,.31]:
    var a:=p+Vector3(0,.01,dz);preload("res://geometry_2te25km.gd").te25_eps(b,a,.135,.39,BLACK0)
    b.cylinder(a+Vector3.UP*.39,a+Vector3.UP*.44,.153,Color("#a2703c"),22)
    b.cylinder(a-Vector3.UP*.065,a-Vector3.UP*.015,.155,SEAM,22)
   # Generic visible damper and edge bracket, no operational technology.
   tube(b,[p+Vector3(0,.05,.22),p+Vector3(-lr*.10,.43,.45)],.062,STEEL,14)
  b.cylinder(Vector3(lr*.85,y+.43,0),Vector3(lr*.85,y+.67,0),.255,BLACK0,28)
  b.cylinder(Vector3(lr*.85,y+.64,0),Vector3(lr*.85,y+.70,0),.275,SEAM,28)
 for z in [-.73,.73]:beveled(b,Vector3(0,y+.34,z),Vector3(2.12,.28,.33),.055,BLACK0)
 var m:=b.finalize(key);saved[key]=m;return m
