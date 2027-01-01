extends "res://geometry_common.gd"
# Historical 2ТЭ116 body group 312–438, not 2ТЭ116У or 2ТЭ25КМ.
# Exterior proportions from S. Ermolenko's three-view drawing and 2ТЭ116-347
# photographs. Original meshes/fictional carrier paint. No image tracing textures.
const LEN:=18.15
const HALF:=9.075
const PAINT:=Color("#356855")
const SHADE:=Color("#294b43")
const TOP:=Color("#535b57")
const BEAM:=Color("#d34f31")
const TRIM:=Color("#d3b86b")
const STEEL0:=Color("#525b59")
const STEEL1:=Color("#78807b")
const CAB:=Color("#71827e")
const DESK:=Color("#a88c43")
const BLACK:=Color("#262a29")
const FRONT:=-8.67
static func tube(b:Builder,pts:Array,r:float,c:Color,segments:int=10):
 for j in range(1,pts.size()):b.cylinder(pts[j-1],pts[j],r,c,segments)
static func top_width(y:float)->float:
 var knots:Array=[[4.34,1.54],[4.53,1.51],[4.75,1.43],[4.93,1.29],[5.10,1.03],[5.225,.70],[5.295,.33],[5.315,0.]]
 for i in range(knots.size()-1):
  if y<=knots[i+1][0]:return lerpf(knots[i][1],knots[i+1][1],clampf((y-knots[i][0])/(knots[i+1][0]-knots[i][0]),0.,1.))
 return 0.
static func face(x:float,y:float)->Vector3:
 # Nearly vertical paired windows, subtle rake above the sill and convex
 # transverse corner return. The original does not have a pointed modern nose.
 var z:=FRONT+clampf((y-3.45)*.15,0.,.21)+.073*pow(absf(x)/1.50,6.)
 return Vector3(x,y,z)
static func face_rect(b:Builder,x0:float,x1:float,y0:float,y1:float,c:Color):
 b.quad(face(x0,y0),face(x1,y0),face(x1,y1),face(x0,y1),c,Vector3.FORWARD)
static func face_glass(b:Builder,g:Builder,xc:float,yc:float,w:float,h:float):
 var outer:=roundrect(xc,yc,w,h,.10)
 var middle:=roundrect(xc,yc,w-.045,h-.045,.084)
 var inner:=roundrect(xc,yc,w-.094,h-.091,.073)
 for k in outer.size():
  var j:=(k+1)%outer.size()
  var o:Vector2=outer[k];var q:Vector2=outer[j]
  var a:Vector2=middle[k];var c:Vector2=middle[j]
  var d:Vector2=inner[k];var e:Vector2=inner[j]
  var u:=Vector2(xc+signf(o.x-xc)*w*.5,yc+signf(o.y-yc)*h*.5)
  var v:=Vector2(xc+signf(q.x-xc)*w*.5,yc+signf(q.y-yc)*h*.5)
  b.quad(face(u.x,u.y),face(v.x,v.y),face(q.x,q.y),face(o.x,o.y),PAINT,Vector3.FORWARD)
  b.quad(face(o.x,o.y),face(q.x,q.y),face(c.x,c.y)+Vector3.FORWARD*.023,face(a.x,a.y)+Vector3.FORWARD*.023,STEEL1,Vector3.FORWARD)
  b.quad(face(a.x,a.y)+Vector3.FORWARD*.023,face(c.x,c.y)+Vector3.FORWARD*.023,face(e.x,e.y)+Vector3.BACK*.029,face(d.x,d.y)+Vector3.BACK*.029,BLACK,Vector3.FORWARD)
  g.tri(face(xc,yc)+Vector3.BACK*.030,face(d.x,d.y)+Vector3.BACK*.030,face(e.x,e.y)+Vector3.BACK*.030,Color(.39,.52,.52,.36),Vector3.FORWARD)
static func face_lamp(b:Builder,g:Builder,centre:Vector3,r:float):
 b.cylinder(centre+Vector3.BACK*.08,centre+Vector3.FORWARD*.040,r+.037,TRIM,36,r*.83)
 b.cylinder(centre+Vector3.BACK*.045,centre+Vector3.FORWARD*.032,r*.84,STEEL1,36)
 for i in 36:
  var a:=TAU*i/36.;var q:=TAU*(i+1)/36.
  var p0:=centre+Vector3(cos(a),sin(a),0)*r*.80+Vector3.FORWARD*.044
  var p1:=centre+Vector3(cos(q),sin(q),0)*r*.80+Vector3.FORWARD*.044
  g.tri(centre+Vector3.FORWARD*.060,p0,p1,Color(.84,.80,.58,.64),Vector3.FORWARD)
static func nose(b:Builder,g:Builder):
 # Sill, broad face, twin windshield apertures; center circular projector.
 var ymin:=3.51;var ymax:=4.37
 for band in [[1.82,2.25,PAINT],[2.25,2.42,BEAM],[2.42,2.66,TRIM],[2.66,2.86,PAINT],[2.86,3.10,BEAM],[3.10,3.19,TRIM],[3.19,ymin,PAINT],[ymax,4.52,PAINT]]:
  face_rect(b,-1.49,1.49,band[0],band[1],band[2])
 for q in [[-1.49,-1.365],[-.115,.115],[1.365,1.49]]:face_rect(b,q[0],q[1],ymin,ymax,PAINT)
 for lr in [-1.,1.]:
  face_glass(b,g,lr*.740,(ymin+ymax)*.5,1.25,ymax-ymin)
  var pivot:=face(lr*.65,3.48)+Vector3.FORWARD*.046
  var end:=face(lr*.84,4.06)+Vector3.FORWARD*.046
  tube(b,[pivot,end],.014,BLACK);tube(b,[end+Vector3(-.25,.04,0),end+Vector3(.25,-.04,0)],.017,BLACK)
  b.cylinder(pivot+Vector3.BACK*.02,pivot+Vector3.FORWARD*.035,.039,STEEL0,16)
  # Rectangular low marker-light units with inset glazed optical cells.
  var p:=Vector3(lr*1.14,2.54,FRONT-.057)
  beveled(b,p,Vector3(.49,.245,.12),.045,TRIM)
  beveled(b,p+Vector3.FORWARD*.07,Vector3(.405,.179,.046),.032,BLACK)
  for off in [-.10,.10]:
   var c:=p+Vector3(off,0,-.106)
   b.cylinder(c+Vector3.BACK*.025,c,.075,STEEL1,24)
   g.cylinder(c,c+Vector3.FORWARD*.011,.066,Color(.78,.76,.62,.65),24)
  # Bow corner blends into full-width body; roof forms actual curved volume.
  for band in [[1.82,2.25,PAINT],[2.25,2.42,BEAM],[2.42,2.66,TRIM],[2.66,3.10,PAINT],[3.10,3.19,TRIM],[3.19,4.52,PAINT]]:
   var a:=face(lr*1.49,band[0]);var d:=face(lr*1.49,band[1])
   b.quad(a,Vector3(lr*1.54,band[0],-8.37),Vector3(lr*1.54,band[1],-8.37),d,band[2],Vector3(lr,0,-.3))
  tube(b,[Vector3(lr*1.52,2.50,-8.19),Vector3(lr*1.56,2.50,-8.63),Vector3(lr*1.45,2.49,-8.75)],.021,STEEL1)
 face_lamp(b,g,Vector3(0,3.35,FRONT-.03),.184)
 # Dark lower coupler opening, tapered pilot cheeks, articulated link.
 for lr in [-1.,1.]:
  b.quad(Vector3(lr*.34,1.81,FRONT),Vector3(lr*1.48,1.81,FRONT),Vector3(lr*1.18,.88,FRONT+.22),Vector3(lr*.36,.88,FRONT+.22),SHADE,Vector3.FORWARD)
  b.quad(Vector3(lr*1.48,1.81,FRONT),Vector3(lr*1.18,.88,FRONT+.22),Vector3(lr*1.18,.88,-8.14),Vector3(lr*1.54,1.81,-8.14),SHADE,Vector3(lr,0,0))
  tube(b,[Vector3(lr*.59,1.45,FRONT+.08),Vector3(lr*.55,1.21,FRONT-.16),Vector3(lr*.43,.97,FRONT-.12)],.040,BLACK)
 beveled(b,Vector3(0,1.40,-8.79),Vector3(.47,.35,.55),.055,BLACK)
 beveled(b,Vector3(0,.82,-8.62),Vector3(2.51,.17,.24),.038,STEEL0)
static func louver(b:Builder,lr:int,z:float,y:float,w:float,h:float,count:int):
 beveled(b,Vector3(lr*1.532,y,z),Vector3(.045,h+.08,w+.07),.022,STEEL0)
 side_quad(b,lr,1.558,z-w*.5,z+w*.5,y-h*.5,y+h*.5,BLACK)
 for k in count:
  var q:=y-h*.5+(k+.5)*h/count
  var a:=Vector3(lr*1.578,q,z-w*.49);var c:=Vector3(lr*1.563,q+.039,z-w*.49)
  b.quad(a,c,c+Vector3.BACK*w*.98,a+Vector3.BACK*w*.98,STEEL1,Vector3(lr,.3,0))
static func sidewall(b:Builder,g:Builder):
 var bays:Array=[[-8.37,-7.07,0],[-7.07,-6.12,1],[-6.12,-4.95,2],[-4.95,-3.65,3],[-3.65,-2.36,2],[-2.36,-1.08,3],[-1.08,.22,2],[.22,1.54,3],[1.54,2.82,2],[2.82,4.22,3],[4.22,5.23,2],[5.23,6.45,4],[6.45,7.65,4],[7.65,8.71,4]]
 for lr in [-1,1]:
  for bay in bays:
   var z0:float=bay[0];var z1:float=bay[1];var mode:int=bay[2];var z:float=(z0+z1)*.5
   if mode==0:window(b,g,lr,1.54,z0,z1,3.18,4.34,3.49,4.27,PAINT,z1-z0-.18)
   elif mode==2:window(b,g,lr,1.54,z0,z1,3.18,4.34,3.63,4.20,PAINT,(z1-z0)*.62)
   elif mode==1:
    side_quad(b,lr,1.54,z0,z0+.09,1.73,4.34,SHADE)
    side_quad(b,lr,1.54,z1-.09,z1,1.73,4.34,SHADE)
    beveled(b,Vector3(lr*1.555,2.61,z),Vector3(.056,1.76,z1-z0-.16),.037,PAINT)
    side_quad(b,lr,1.54,z0+.09,z1-.09,4.21,4.34,PAINT)
    # Crew cab window sits in recessed trim; these are not passenger
    # powered leaves and are not part of passenger door authority.
    window(b,g,lr,1.586,z0+.09,z1-.09,3.49,4.21,3.54,4.13,PAINT,(z1-z0)*.52)
    # Remove any opaque material from the window centre by construction
    # in the actual body: glass occupies the purpose-built aperture.
    for yy in [1.73,2.18,3.27]:b.block(Vector3(lr*1.59,yy,z),Vector3(.014,.032,z1-z0-.14),SHADE)
    tube(b,[Vector3(lr*1.58,2.67,z+.32),Vector3(lr*1.64,2.67,z+.32),Vector3(lr*1.64,2.79,z+.32)],.018,STEEL1)
    for k in 4:
     var yy:=.69+k*.255
     beveled(b,Vector3(lr*1.49,yy,z),Vector3(.29,.042,.65),.012,STEEL0)
    for zz in [z-.43,z+.43]:tube(b,[Vector3(lr*1.54,1.49,zz),Vector3(lr*1.63,1.61,zz),Vector3(lr*1.63,3.33,zz),Vector3(lr*1.54,3.43,zz)],.023,STEEL1)
   else:
    side_quad(b,lr,1.54,z0,z1,3.18,4.34,PAINT)
    louver(b,lr,z,3.89,(z1-z0)*.77,.67,12 if mode==3 else 15)
   if mode!=1:
    for band in [[1.79,2.16,SHADE],[2.16,2.89,PAINT],[2.89,3.02,TRIM],[3.02,3.18,PAINT]]:
     side_quad(b,lr,1.54,z0,z1,band[0],band[1],band[2])
    if z0>=-6.12:
     # Four shallow formed horizontal reinforcing ribs below the window band.
     for yy in [2.08,2.32,2.56,2.80]:
      var a:=Vector3(lr*1.541,yy-.026,z0+.04);var q:=Vector3(lr*1.572,yy,z0+.04)
      b.quad(a,q,q+Vector3.BACK*(z1-z0-.08),a+Vector3.BACK*(z1-z0-.08),PAINT,Vector3(lr,-.55,0))
      b.quad(q,q+Vector3.UP*.021-Vector3(lr*.031,0,0),q+Vector3.UP*.021-Vector3(lr*.031,0,0)+Vector3.BACK*(z1-z0-.08),q+Vector3.BACK*(z1-z0-.08),PAINT.darkened(.05),Vector3(lr,.55,0))
    if mode==4:louver(b,lr,z,2.45,(z1-z0)*.76,.49,9)
   if mode!=0:b.block(Vector3(lr*1.55,3.10,z0+.015),Vector3(.016,2.43,.018),SHADE)
  b.block(Vector3(lr*1.55,1.77,.2),Vector3(.065,.17,16.9),SHADE)
static func roof(b:Builder):
 var levels:Array=[4.34,4.53,4.75,4.93,5.10,5.225,5.295,5.315]
 var spans:Array=[-8.37,-7.0,-6.10,-4.60,-2.4,-.20,2.12,4.8,5.50,8.71]
 for lr in [-1.,1.]:
  for j in range(levels.size()-1):
   var a:float=levels[j];var q:float=levels[j+1]
   var wa:float=top_width(a)*lr;var wq:float=top_width(q)*lr
   for k in range(spans.size()-1):
    var z:float=spans[k];var end:float=spans[k+1]
    var da:=.38 if z<=-7.0 else .19 if z==-6.10 else 0.
    var db:=.38 if end<=-7.0 else .19 if end==-6.10 else 0.
    var p:=Vector3(wa,a-(a-4.34)*da,z);var r:=Vector3(wq,q-(q-4.34)*da,z)
    var s:=Vector3(wq,q-(q-4.34)*db,end);var t:=Vector3(wa,a-(a-4.34)*db,end)
    b.quad(p,r,s,t,TOP,Vector3(lr*(q-a),absf(wq-wa),0))
   # Flared cab brow closes the shell to the roof (no cap under windows).
   var p:=Vector3(wa,a-(a-4.34)*.38,-8.37);var q0:=Vector3(wq,q-(q-4.34)*.38,-8.37)
   var f0:=Vector3(wa*.97,p.y,FRONT+.13);var f1:=Vector3(wq*.97,q0.y,FRONT+.13)
   b.quad(p,q0,f1,f0,TOP,Vector3(lr*.35,.7,-.5))
   b.tri(Vector3(0,4.37,FRONT+.13),f0,f1,TOP,Vector3.FORWARD)
  for z in spans.slice(1,-1):
   var pts:Array=[]
   for y in levels:pts.append(Vector3(lr*(top_width(y)+.007),y+.008-(y-4.34)*(.38 if z<=-7. else .19 if z==-6.1 else 0.),z))
   tube(b,pts,.014,STEEL0,7)
 # Distinct original humped machinery housings, black transverse grilles,
 # and paired circular cooling hatches visible above the rear unit.
 for z in [-4.7,-1.9,1.0,3.9]:
  beveled(b,Vector3(0,5.277,z),Vector3(1.11,.13,1.55),.055,TOP)
 for z in [6.25,7.64]:
  b.cylinder(Vector3(0,5.23,z),Vector3(0,5.43,z),.64,STEEL0,36,.48)
  b.cylinder(Vector3(0,5.25,z),Vector3(0,5.32,z),.47,BLACK,32)
  for i in 11:
   var ang:=TAU*i/11.
   var v:=Vector3(cos(ang),0,sin(ang))
   b.block(Vector3(v.x*.21,5.363,z+v.z*.21),Vector3(.10,.025,.10),STEEL1)
  for k in 9:
   var xx:=-.42+k*.105
   var dz:=sqrt(maxf(0.,.48*.48-xx*xx))
   b.cylinder(Vector3(xx,5.436,z-dz),Vector3(xx,5.436,z+dz),.012,STEEL1,8)
 beveled(b,Vector3(0,5.382,2.13),Vector3(.80,.14,.56),.035,BLACK)
static func rear(b:Builder):
 # The back is a passage end, not a second driving cab on this section.
 beveled(b,Vector3(0,3.05,8.72),Vector3(2.99,2.91,.132),.08,SHADE)
 for lr in [-1.,1.]:
  b.block(Vector3(lr*1.10,3.90,8.80),Vector3(.49,.61,.13),PAINT)
  tube(b,[Vector3(lr*1.29,1.85,8.82),Vector3(lr*1.29,3.25,8.82)],.025,STEEL1)
 for z in [8.78,8.87,8.96]:
  beveled(b,Vector3(0,2.94,z),Vector3(.99,2.24,.085),.075,BLACK)
 beveled(b,Vector3(0,2.94,8.999),Vector3(.72,2.04,.032),.043,STEEL0)
static func undergear(b:Builder):
 beveled(b,Vector3(0,1.66,0),Vector3(2.84,.23,17.22),.06,STEEL0)
 # Central rectangular suspended fuel tank with sloping corners and seam.
 beveled(b,Vector3(0,1.09,.03),Vector3(2.25,.94,4.04),.12,STEEL0)
 for lr in [-1.,1.]:
  for z in [-1.57,-.78,.78,1.57]:b.block(Vector3(lr*1.14,1.11,z),Vector3(.056,.87,.064),STEEL1)
  for z in [-2.64,2.66]:
   beveled(b,Vector3(lr*.98,1.30,z),Vector3(.74,.52,.91),.067,STEEL0)
   for k in 5:b.block(Vector3(lr*1.363,1.30,z-.31+k*.15),Vector3(.023,.36,.025),BLACK)
  for z in [-3.26,3.26]:
   b.cylinder(Vector3(lr*.84,1.02,z-.30),Vector3(lr*.84,1.02,z+.30),.22,STEEL0,20)
static func desk_pos(x:float,y:float)->Vector3:return Vector3(x,y,-8.04-(y-3.10)*.69)
static func gauge(b:Builder,x:float,y:float,r:float,numbered:bool=false):
 var centre:=desk_pos(x,y)
 var az:=Vector3(0,.568,.823)
 var u:=Vector3.RIGHT;var v:=Vector3(0,.823,-.568)
 b.cylinder(centre,centre+az*.020,r+.008,BLACK,36)
 b.cylinder(centre+az*.020,centre+az*.033,r,STEEL1,36,r*.82)
 b.cylinder(centre+az*.024,centre+az*.030,r*.81,Color("#c2c3b9"),32)
 for i in 17:
  var angle:=lerpf(-2.28,2.28,i/16.)
  var d:=u*sin(angle)+v*cos(angle)
  tube(b,[centre+az*.033+d*r*(.61 if i%4==0 else .70),centre+az*.033+d*r*.79],.0023 if i%4==0 else .0012,BLACK,6)
 if not numbered:
  var angle:float=-1.42+.42*sin(x*17.)
  var d:=u*sin(angle)+v*cos(angle)
  tube(b,[centre+az*.037-d*r*.13,centre+az*.037+d*r*.65],.0026,BLACK,6)
 b.cylinder(centre+az*.031,centre+az*.040,.010,STEEL0,16)
 if numbered:
  var fr:Array=[centre+az*.039,u,v,az]
  preload("res://geometry_2te25km.gd").te25_roundtext(b,fr,r*.57,-2.28,2.28,["0","25","50","75","100"],.012,0.,BLACK)
static func fastener(b:Builder,p:Vector3,n:Vector3):
 b.cylinder(p,p+n*.007,.013,STEEL1,12)
 tube(b,[p+n*.008-Vector3.RIGHT*.009,p+n*.008+Vector3.RIGHT*.009],.0016,BLACK,6)
static func cab(b:Builder):
 # Historical analogue yellow enamel control desk / slate-painted surrounds
 # from the publicly photographed original cabin family. Visual controls
 # represent only generic gameplay traction, braking and speed.
 beveled(b,Vector3(0,1.93,-6.96),Vector3(2.94,.14,3.14),.04,Color("#66736d"))
 for lr in [-1.,1.]:
  b.block(Vector3(lr*1.456,2.69,-7.70),Vector3(.064,1.35,1.49),CAB)
  b.block(Vector3(lr*1.456,3.39,-6.47),Vector3(.06,2.78,.17),CAB)
  b.block(Vector3(lr*1.45,3.18,-8.37),Vector3(.06,.19,.48),CAB)
  beveled(b,Vector3(lr*.63,2.15,-6.62),Vector3(.50,.29,.43),.06,Color("#38423d"))
  b.cylinder(Vector3(lr*.63,1.98,-6.62),Vector3(lr*.63,2.22,-6.62),.13,STEEL0,20)
  beveled(b,Vector3(lr*.63,2.37,-6.67),Vector3(.61,.18,.55),.075,Color("#313b3b"))
  beveled(b,Vector3(lr*.63,2.70,-6.38),Vector3(.58,.58,.16),.063,Color("#354348"))
  for x in [-.27,.27]:tube(b,[Vector3(lr*.63+x,2.43,-6.49),Vector3(lr*.63+x,2.70,-6.49),Vector3(lr*.63+x,2.70,-6.84)],.028,STEEL0)
 b.block(Vector3(0,2.78,-8.50),Vector3(2.87,1.17,.087),CAB)
 b.block(Vector3(0,4.52,-7.1),Vector3(2.80,.085,2.71),CAB)
 b.block(Vector3(0,3.28,-5.56),Vector3(2.94,2.65,.12),CAB)
 beveled(b,Vector3(.98,3.22,-5.64),Vector3(.69,2.08,.07),.054,STEEL0)
 beveled(b,Vector3(.98,3.22,-5.69),Vector3(.61,1.99,.052),.043,CAB)
 tube(b,[Vector3(.74,3.02,-5.72),Vector3(.74,3.02,-5.79),Vector3(.86,3.02,-5.79)],.020,STEEL1)
 for lr in [-1.,1.]:
  tube(b,[Vector3(lr*1.41,3.42,-8.27),Vector3(lr*1.41,4.27,-8.27),Vector3(lr*1.41,4.39,-7.95)],.024,STEEL0)
  beveled(b,Vector3(lr*1.34,2.80,-6.89),Vector3(.22,.31,.59),.041,STEEL0)
  for k in 7:b.block(Vector3(lr*1.22,2.8,-7.12+k*.063),Vector3(.013,.18,.018),BLACK)
  tube(b,[Vector3(lr*.83,4.28,-7.16),Vector3(lr*.83,4.28,-6.51)],.042,Color("#e2ddc8"))
 # The real apparatus is a sloped two-facet console, not a stand-alone
 # perpendicular yellow board. Closed shell, side plates and screw-up panels.
 beveled(b,Vector3(.78,2.55,-7.96),Vector3(1.31,1.08,.72),.05,STEEL0)
 beveled(b,Vector3(.78,3.075,-7.82),Vector3(1.42,.115,.86),.045,DESK)
 var n:=Vector3(0,.568,.823)
 for w in [[.08,.67],[.70,1.465]]:
  var p0:=desk_pos(w[0],3.10);var p1:=desk_pos(w[1],3.10)
  var p2:=desk_pos(w[1],3.58);var p3:=desk_pos(w[0],3.58)
  b.quad(p0,p1,p2,p3,DESK,n)
  b.quad(p0-n*.079,p1-n*.079,p1,p0,DESK.darkened(.24),Vector3.DOWN)
  b.quad(p3,p2,p2-n*.08,p3-n*.08,DESK.darkened(.28),Vector3.UP)
  for col in [p0,p1,p2,p3]:
   b.cylinder(col,col+n*.010,.016,STEEL1,12)
  tube(b,[p0,p3,p2,p1,p0],.014,STEEL0)
  for x in [w[0]+.035,w[1]-.035]:
   for yy in [3.14,3.54]:fastener(b,desk_pos(x,yy)+n*.003,n)
 # Rounded-rectangle analogue electrical meters; darker bezel in its own
 # recess on the left panel, round pressure/speed family on the right.
 for x in [.24,.49]:
  for yy in [3.28,3.47]:
   var pt:=desk_pos(x,yy)+n*.015
   var u:=Vector3.RIGHT*.086;var v:=Vector3(0,.823,-.568)*.055
   b.quad(pt-u-v,pt+u-v,pt+u+v,pt-u+v,BLACK,n)
   var q:=pt+n*.006
   b.quad(q-u*.78-v*.76,q+u*.78-v*.76,q+u*.78+v*.76,q-u*.78+v*.76,Color("#b2b6af"),n)
   for k in 6:
    var r:=q+Vector3.RIGHT*(-.051+k*.020)+v*.42
    tube(b,[r+n*.002,r-v*.22+n*.002],.0018,BLACK,6)
   tube(b,[q-v*.45+n*.010,q+u*.36+v*.27+n*.010],.0026,BLACK,6)
 for pt in [[.82,3.46,.075],[1.04,3.46,.075],[1.265,3.46,.075],[.85,3.24,.088],[1.105,3.24,.095],[1.34,3.24,.068]]:gauge(b,pt[0],pt[1],pt[2],pt[0]==1.105)
 saved["te116_speed_anchor"]=desk_pos(1.105,3.24)+n*.043
 # Shaded horizontal top hood; row of actual generic toggles in a
 # recessed metallic front rail to give the desk a worn industrial volume.
 var lo:=desk_pos(.08,3.58);var hi:=desk_pos(1.465,3.58)
 b.quad(lo,hi,hi+Vector3.BACK*.14,lo+Vector3.BACK*.14,STEEL0,Vector3.UP)
 for k in 10:
  var x:=.14+k*.136
  b.block(Vector3(x,3.006,-7.40),Vector3(.108,.083,.045),STEEL1)
  b.cylinder(Vector3(x,3.006,-7.371),Vector3(x,3.006,-7.353),.025,BLACK,12)
  tube(b,[Vector3(x,3.006,-7.352),Vector3(x+.008,3.040,-7.332)],.010,STEEL1,8)
 # Real black semicircular controller, animate as one independent mesh.
 var pivot:=Vector3(.46,3.19,-7.60);var mark:=b.vertices.size()
 var pts:Array=[]
 for k in 22:
  var a:=lerpf(-2.49,2.49,k/21.)
  pts.append(pivot+Vector3(sin(a)*.23,.05,-cos(a)*.22))
 tube(b,pts,.022,BLACK,12)
 for lr in [-1.,1.]:tube(b,[pivot,pivot+Vector3(lr*.20,.05,.11)],.019,STEEL0)
 b.cylinder(pivot-Vector3.UP*.08,pivot+Vector3.UP*.065,.071,BLACK,24)
 split_control(b,mark,pivot,"te116_power")
 saved.te116_power.axis=Vector3.UP
 var brake:=Vector3(1.30,3.13,-7.32)
 b.cylinder(brake-Vector3.UP*.20,brake,.108,STEEL0,22)
 mark=b.vertices.size()
 tube(b,[brake,brake+Vector3.UP*.094,brake+Vector3(-.20,.094,.035)],.023,Color("#982e29"))
 b.cylinder(brake+Vector3(-.20,.094,.035),brake+Vector3(-.225,.094,.035),.033,Color("#b54838"),16)
 split_control(b,mark,brake,"te116_brake")
 saved.te116_brake.axis=Vector3.UP
 for k in 12:
  var x:=.74+(k%4)*.13;var z:=-7.55+(k/4)*.104
  b.cylinder(Vector3(x,3.142,z),Vector3(x,3.163,z),.030,STEEL0,12)
  b.cylinder(Vector3(x,3.164,z),Vector3(x,3.178,z),.023,Color("#912f24") if k%4==0 else BLACK,12)
 # Assistant desk and two-tone cab floor/door jamb.
 beveled(b,Vector3(-.82,2.76,-8.04),Vector3(.94,.15,.57),.048,STEEL0)
 b.block(Vector3(-.82,3.02,-8.37),Vector3(.88,.16,.12),CAB)
static func speed(kmh:int)->ArrayMesh:
 var key:="te116_speed_%d"%clampi(kmh,0,100)
 if saved.has(key):return saved[key]
 var b:=Builder.new();var v:Vector3=saved.te116_speed_anchor
 var a:=lerpf(-2.28,2.28,clampf(kmh/100.,0.,1.))
 var d:=Vector3(sin(a),.823*cos(a),-.568*cos(a))
 var n:=Vector3(0,.568,.823)
 tube(b,[v-d*.018,v+d*.075],.0032,BLACK,8)
 b.cylinder(v-n*.004,v+n*.007,.013,BLACK,16)
 var m:=b.finalize(key);saved[key]=m;return m
static func bogie()->Mesh:
 var key:="te116_bogie_3axle_frame"
 if saved.has(key):return saved[key]
 var b:=Builder.new();var yy:=RAIL_Y+.525
 # Original deep cast side member and six independently rotating axles.
 for lr in [-1.,1.]:
  var x:float=lr*1.15
  var contour:Array=[Vector2(-2.44,.11),Vector2(-2.33,.40),Vector2(-1.83,.48),Vector2(-1.36,.31),Vector2(-.65,.31),Vector2(-.34,.52),Vector2(.34,.52),Vector2(.65,.31),Vector2(1.35,.31),Vector2(1.83,.48),Vector2(2.33,.40),Vector2(2.44,.11),Vector2(1.75,.09),Vector2(.65,.07),Vector2(.36,.20),Vector2(-.36,.20),Vector2(-.65,.07),Vector2(-1.75,.09)]
  preload("res://geometry_2te25km.gd").te25_plate(b,contour,Vector3(x,yy,0),Vector3.BACK,Vector3.UP,Vector3(lr*.16,0,0),STEEL0)
  for z in [-1.85,0.,1.85]:
   var v:=Vector3(lr*1.21,yy,z)
   b.cylinder(v-Vector3(lr*.20,0,0),v+Vector3(lr*.09,0,0),.174,STEEL0,22)
   b.cylinder(v+Vector3(lr*.09,0,0),v+Vector3(lr*.122,0,0),.125,STEEL1,22)
   for off in [-.29,.29]:
    var a:=v+Vector3(0,.02,off)
    b.cylinder(a,a+Vector3.UP*.04,.12,STEEL0,16)
    preload("res://geometry_2te25km.gd").te25_eps(b,a+Vector3.UP*.04,.094,.29,STEEL1)
    b.cylinder(a+Vector3.UP*.33,a+Vector3.UP*.37,.12,STEEL0,16)
   tube(b,[v+Vector3(0,-.18,.22),v+Vector3(0,-.25,.52),v+Vector3(0,.01,.58)],.038,STEEL0)
  for z in [-.86,.86]:
   var a:=Vector3(lr*1.04,yy+.39,z)
   b.cylinder(a,a+Vector3.UP*.14,.16,STEEL0,20)
   preload("res://geometry_2te25km.gd").te25_eps(b,a+Vector3.UP*.10,.146,.26,STEEL1)
 for z in [-2.28,-.85,.85,2.28]:beveled(b,Vector3(0,yy+.28,z),Vector3(2.20,.21,.23),.056,STEEL0)
 beveled(b,Vector3(0,yy+.48,0),Vector3(1.82,.20,.63),.066,STEEL0)
 var m:=b.finalize(key);saved[key]=m;return m
static func build()->Dictionary:
 var key:="2TE116_312_438"
 if saved.has(key):return saved[key]
 var b:=Builder.new();var g:=Builder.new();var inside:=Builder.new()
 nose(b,g);sidewall(b,g);roof(b);rear(b);undergear(b);cab(inside)
 var d:={"mesh":b.finalize(key),"glass":g.finalize(key+"_glass",true),"interior":inside.finalize(key+"_interior"),"doors":[],"bogie":4.815,"bogie_shift":.0}
 saved[key]=d;return d
