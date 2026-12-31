extends "res://geometry_common.gd"
static func es2g_curve(ys:Array,vs:Array,y:float)->float:
	var k:int=0
	while k<ys.size()-2 and y>float(ys[k+1]):k+=1
	var d:float=float(ys[k+1])-float(ys[k]);var t:float=clampf((y-float(ys[k]))/d,0.,1.)
	var j:int=maxi(0,k-1);var q:int=mini(ys.size()-1,k+2);var va:float=vs[k];var vb:float=vs[k+1]
	var m0:float=(vb-float(vs[j]))/(float(ys[k+1])-float(ys[j]))*d
	var m1:float=(float(vs[q])-va)/(float(ys[q])-float(ys[k]))*d
	return (2*t*t*t-3*t*t+1)*va+(t*t*t-2*t*t+t)*m0+(-2*t*t*t+3*t*t)*vb+(t*t*t-t*t)*m1
static func es2g_side_w(y:float)->float:
	return es2g_curve([1.13,1.52,1.75,2.1,3.55,3.95,4.2,4.37],[1.39,1.63,1.695,1.729,1.740,1.705,1.630,1.455],y)
static func es2g_nose(a:float,ang:float,y:float)->Vector3:
	# Two-section continuous surface reconstructed from the side section,
	# the rounded almost-rectangular overhead plan and front-on photos.
	# Front face has relatively low transverse camber; lobes curl much
	# more rapidly outside the windshield instead of dilating the face.
	var ys:Array=[.60,.76,.92,1.08,1.617,2.148,2.965,3.619,4.396,4.763,4.90]
	var z:float=es2g_curve(ys,[.92,.70,.53,.45,.45,.572,.817,1.103,1.594,2.043,2.48],y)
	var w:float=es2g_curve(ys,[1.16,1.51,1.625,1.692,1.733,1.732,1.723,1.708,1.595,1.512,1.455],y)
	var r:float=es2g_curve(ys,[.93,1.01,1.14,1.24,1.26,1.24,1.23,1.15,.98,.90,1.00],y)
	var t:float=absf(ang);var si:float=sin(minf(t,PI/2));var co:float=cos(minf(t,PI/2))
	var shoulder:float=smoothstep(3.43,4.90,y)
	var under:float=1.-smoothstep(.60,1.75,y)
	# Torso bulges over the lower bogie. The upper shoulder rolls downward
	# into a round, smooth sidewall rather than making a triangular crest.
	var yy:float=y-.53*pow(si,2.05)*shoulder+.087*pow(si,3.0)*under
	if t>PI/2:
		var ext:float=clampf((t-PI/2)/.75,0.,1.);var sm:float=ext*ext*(3.-2.*ext)
		var dest:float=es2g_curve([.60,.92,1.617,2.148,2.965,3.619,4.396,4.90],[1.52,1.55,1.79,2.14,2.96,3.60,4.13,4.37],y)
		return Vector3(signf(ang)*lerpf(w,es2g_side_w(dest),sm),lerpf(yy,dest,sm),a+lerpf(z+r,4.40,ext))
	var xx:float=signf(ang)*w*si
	return Vector3(xx,yy,a+z+r*pow(1.-co,1.48))
static func es2g_norm(a:float,t:float,y:float)->Vector3:
	return (es2g_nose(a,t,minf(4.90,y+.002))-es2g_nose(a,t,maxf(.60,y-.002))).cross(es2g_nose(a,t+.002,y)-es2g_nose(a,t-.002,y)).normalized()
static func es2g_smooth_tri(b:Builder,p:Vector3,q:Vector3,r:Vector3,n:Vector3,m:Vector3,o:Vector3,col:Color):
	var cross:Vector3=(r-p).cross(q-p)
	if cross.length_squared()<1e-12:return
	if cross.dot(n+m+o)<0:
		b.vertices.append_array([p,r,q]);b.normals.append_array([n,o,m])
	else:
		b.vertices.append_array([p,q,r]);b.normals.append_array([n,m,o])
	b.colors.append_array([col,col,col])
static func es2g_surf(b:Builder,a:float,y0:float,y1:float,l0:float,r0:float,l1:float,r1:float,steps:int,col:Color,exc:float=0.):
	var nv:int=maxi(1,ceili(absf(y1-y0)/.048))
	for row in nv:
		var f0:float=row/float(nv);var f1:float=(row+1)/float(nv)
		es2g_surface_strip(b,a,lerpf(y0,y1,f0),lerpf(y0,y1,f1),lerpf(l0,l1,f0),lerpf(r0,r1,f0),lerpf(l0,l1,f1),lerpf(r0,r1,f1),steps,col,exc)
static func es2g_surface_strip(b:Builder,a:float,y0:float,y1:float,l0:float,r0:float,l1:float,r1:float,steps:int,col:Color,exc:float=0.):
	var p0:=Vector3.ZERO;var p1:=Vector3.ZERO;var n0:=Vector3.UP;var n1:=Vector3.UP
	for i in range(steps+1):
		var t:float=i/float(steps);var t0:float=lerpf(l0,r0,t);var t1:float=lerpf(l1,r1,t)
		var q0:=es2g_nose(a,t0,y0);var q1:=es2g_nose(a,t1,y1)
		var m0:=es2g_norm(a,t0,y0);var m1:=es2g_norm(a,t1,y1);q0+=m0*exc;q1+=m1*exc
		if i:
			es2g_smooth_tri(b,p0,q0,q1,n0,m0,m1,col);es2g_smooth_tri(b,p0,q1,p1,n0,m1,n1,col)
		p0=q0;p1=q1;n0=m0;n1=m1
static func es2g_feature(a:float,t:float,y:float,e:float)->Vector3:
	return es2g_nose(a,t,y)+es2g_norm(a,t,y)*e
static func es2g_path(b:Builder,pts:Array,r:float,c:Color,n:int=10):
	for i in range(pts.size()-1):b.cylinder(pts[i],pts[i+1],r,c,n)
static func es2g_lamp_outline()->Array:
	# Hand-authored angular/vertical landmarks of the actual ES2G-012 swept
	# headlamp. Bottom inside, bottom outside, top outside, top inside.
	# The broad smoked trapezoid crosses the red/grey mask boundary.
	return [Vector2(.580,2.365),Vector2(1.155,2.505),Vector2(1.105,2.718),Vector2(.625,2.560)]
static func es2g_lamp_edges(y:float)->Vector2:
	var ring:Array=es2g_lamp_outline()
	if y<=ring[0].y:return Vector2(ring[0].x,ring[0].x)
	if y>=ring[2].y:return Vector2(ring[2].x,ring[2].x)
	var edges:Array=[]
	for i in 4:
		var v:Vector2=ring[i];var w:Vector2=ring[(i+1)%4]
		if y>=minf(v.y,w.y) and y<=maxf(v.y,w.y):
			edges.append(lerpf(v.x,w.x,clampf((y-v.y)/(w.y-v.y),0.,1.)))
	var lo:float=edges.min();var hi:float=edges.max()
	return Vector2(lo,hi)
static func es2g_split_lamp(b:Builder,a:float,s:float,y0:float,y1:float,l:float,r:float,ll:float,rr:float,n:int,col:Color):
	var e0:=es2g_lamp_edges(y0);var e1:=es2g_lamp_edges(y1)
	if y1<=2.365 or y0>=2.718:
		es2g_surf(b,a,y0,y1,s*l,s*r,s*ll,s*rr,n,col);return
	var p:float=clampf(e0.x,l,r);var q:float=clampf(e0.y,l,r);var pp:float=clampf(e1.x,ll,rr);var qq:float=clampf(e1.y,ll,rr)
	es2g_surf(b,a,y0,y1,s*l,s*p,s*ll,s*pp,n,col)
	es2g_surf(b,a,y0,y1,s*q,s*r,s*qq,s*rr,n,col)
static func es2g_optic_uv(r:Array,u:float,v:float)->Vector2:
	var p:Vector2=r[0];var q:Vector2=r[1];var t:Vector2=r[2];var h:Vector2=r[3]
	return p.lerp(q,u).lerp(h.lerp(t,u),v)
static func es2g_optic_point(a:float,lr:float,p:Vector2,depth:float)->Vector3:
	return es2g_feature(a,lr*p.x,p.y,depth)
static func es2g_optic_ring(a:float,lr:float,r:Array,scale:Vector2,depth:float)->Array:
	var center:Vector2=(r[0]+r[1]+r[2]+r[3])*.25
	var out:Array=[]
	for i in 4:
		var x:Vector2=r[i];var y:Vector2=r[(i+1)%4]
		var n:int=24 if i%2==0 else 10
		for k in n:
			var p:Vector2=center+(x.lerp(y,k/float(n))-center)*scale
			out.append(es2g_optic_point(a,lr,p,depth))
	return out
static func es2g_optic_patch(b:Builder,a:float,lr:float,r:Array,u0:float,u1:float,v0:float,v1:float,d:float,col:Color,nu:int=14,nv:int=5):
	for j in nv:
		var f:float=lerpf(v0,v1,j/float(nv));var h:float=lerpf(v0,v1,(j+1)/float(nv))
		for k in nu:
			var u:float=lerpf(u0,u1,k/float(nu));var w:float=lerpf(u0,u1,(k+1)/float(nu))
			var p:Vector2=es2g_optic_uv(r,u,f);var q:Vector2=es2g_optic_uv(r,w,f);var t:Vector2=es2g_optic_uv(r,w,h);var v:Vector2=es2g_optic_uv(r,u,h)
			var n0:=es2g_norm(a,lr*p.x,p.y);var n1:=es2g_norm(a,lr*q.x,q.y);var n2:=es2g_norm(a,lr*t.x,t.y);var n3:=es2g_norm(a,lr*v.x,v.y)
			var p0:=es2g_optic_point(a,lr,p,d);var p1:=es2g_optic_point(a,lr,q,d);var p2:=es2g_optic_point(a,lr,t,d);var p3:=es2g_optic_point(a,lr,v,d)
			es2g_smooth_tri(b,p0,p1,p2,n0,n1,n2,col);es2g_smooth_tri(b,p0,p2,p3,n0,n2,n3,col)
static func es2g_headlamp_reflector(b:Builder,a:float,lr:float,uv:Vector2):
	# A turned reflector bowl and moulded lens, laid inside the housing normal.
	var n:Vector3=es2g_norm(a,lr*uv.x,uv.y)
	var origin:Vector3=es2g_optic_point(a,lr,uv,-.095)
	var x:Vector3=Vector3.UP.cross(n).normalized();var y:Vector3=n.cross(x).normalized()
	var sections:Array=[[.089,0.,Color("#212528")],[.089,.027,Color("#5f6669")],[.078,.037,Color("#a9afb0")],[.069,.029,Color("#adb4af")],[.057,.042,Color("#edf0dc")],[.037,.048,Color("#f5eedb")],[.012,.051,Color("#f9f2d8")],[.0,.052,Color("#f7f0d7")]]
	for j in range(sections.size()-1):
		var r:Array=sections[j];var v:Array=sections[j+1]
		for k in 40:
			var t:float=k*TAU/40.;var u:float=(k+1)*TAU/40.;var d0:=x*cos(t)+y*sin(t);var d1:=x*cos(u)+y*sin(u)
			var p:=origin+n*float(r[1])+d0*float(r[0]);var q:=origin+n*float(r[1])+d1*float(r[0]);var m:=origin+n*float(v[1])+d1*float(v[0]);var h:=origin+n*float(v[1])+d0*float(v[0])
			b.quad(p,q,m,h,r[2],(n*.72+(d0+d1)*.16).normalized())
static func es2g_recessed_lamps(b:Builder,g:Builder,a:float,lr:float):
	var outline:Array=es2g_lamp_outline()
	# Multiple concentric surfaces: flush outer weather seal, radiused edge,
	# inner dark bevel, actual deep light cavity. Not four overlays or a
	# bright rectangle projected onto the nose.
	var specs:Array=[[Vector2(1.,1.),-.001,Color("#272a2c")],[Vector2(.961,.946),.004,Color("#303538")],[Vector2(.900,.816),.000,Color("#494f51")],[Vector2(.870,.765),-.030,Color("#242a2d")],[Vector2(.870,.765),-.095,Color("#1c2226")]]
	var rings:Array=[]
	for sec in specs:rings.append(es2g_optic_ring(a,lr,outline,sec[0],sec[1]))
	for j in range(rings.size()-1):
		for k in rings[j].size():
			var n:int=(k+1)%rings[j].size()
			b.quad(rings[j][k],rings[j][n],rings[j+1][n],rings[j+1][k],specs[j][2])
	var center:Vector2=(outline[0]+outline[1]+outline[2]+outline[3])*.25
	var inner:Array=[]
	for uv in outline:inner.append(center+(uv-center)*Vector2(.870,.765))
	es2g_optic_patch(b,a,lr,inner,0.,1.,0.,1.,-.094,Color("#303638"),22,8)
	# Outboard rectangular prismatic optic, behind the smoked cover. The
	# original photograph's fluting runs lengthwise, next to the projector.
	es2g_optic_patch(b,a,lr,inner,.485,.974,.055,.945,-.060,Color("#bbc0c0"),20,8)
	for v in 12:
		var f:float=.071+v*.0715
		es2g_optic_patch(b,a,lr,inner,.508,.967,f,f+.022,-.055,Color("#a0a9aa") if v%3==0 else Color("#cdd0cf"),20,1)
	var uv:Vector2=es2g_optic_uv(inner,.300,.50)
	es2g_headlamp_reflector(b,a,lr,uv)
	# Separate dark neutral lens with enough transparency to read optics.
	# Anchored in the seal, fully under the contour of the surrounding skin.
	es2g_optic_patch(g,a,lr,inner,0.,1.,0.,1.,-.023,Color(.255,.285,.290,.23),24,9)
static func es2g_head(b:Builder,g:Builder,a:float):
	var red:=Color("#c6202b");var scarlet:=Color("#f0372a");var silver:=Color("#aeb6ba")
	var gasket:=Color("#22272c");var glassc:=Color(.128,.182,.208,.85);var pane:=Color("#53606c")
	# Glass and rubber follow the same 3D patch boundaries. No binary hole
	# cut from a stack of coloured strips and no painted, opaque windshield.
	var rows:Array=[.60,.76,.84,.92,1.03,1.11,1.18,1.61,1.98,2.14,2.21,2.26,2.365,2.412,2.437,2.443,2.505,2.560,2.62,2.635,2.657,2.690,2.718,2.74,2.79,2.80,2.88,3.07,3.36,3.65,3.79,3.94,4.10,4.16,4.31,4.36,4.52,4.60,4.67,4.763,4.84,4.90]
	for j in range(rows.size()-1):
		var y0:float=rows[j];var y1:float=rows[j+1];var ym:float=(y0+y1)*.5
		for s in [-1.,1.]:
			var w0:float=es2g_curve([.68,1.03,1.18,1.61,1.98,2.21],[.31,.33,.365,.414,.48,.51],y0)
			var w1:float=es2g_curve([.68,1.03,1.18,1.61,1.98,2.21],[.31,.33,.365,.414,.48,.51],y1)
			var sw0:float=es2g_curve([2.74,2.85,3.36,3.94,4.36,4.60,4.67],[.84,.875,.861,.814,.783,.73,.697],y0)
			var sw1:float=es2g_curve([2.74,2.85,3.36,3.94,4.36,4.60,4.67],[.84,.875,.861,.814,.783,.73,.697],y1)
			var bound0:float=0.;var bound1:float=0.;var cheek:Color=red
			if ym<=2.21:
				var p:=es2g_nose(a,s*w0,y0);var q:=es2g_nose(a,s*w1,y1)
				if ym>1.11:
					b.quad(p,q,q+Vector3.BACK*.62,p+Vector3.BACK*.62,Color("#383c3e"))
					bound0=w0;bound1=w1
				cheek=scarlet if ym>=.84 else Color("#33373a")
			elif ym<2.74:
				var u0:float=lerpf(.82,.86,clampf((y0-2.21)/.53,0.,1.));var u1:float=lerpf(.82,.86,clampf((y1-2.21)/.53,0.,1.))
				es2g_split_lamp(b,a,s,y0,y1,0.,u0,0.,u1,14,silver)
				bound0=u0;bound1=u1;cheek=red
			elif ym<4.31:
				var isglass:bool=ym>=2.80 and ym<4.10
				es2g_surf(g if isglass else b,a,y0,y1,0.,s*(sw0-.037),0.,s*(sw1-.037),18,glassc if isglass else gasket,-.009 if isglass else 0.)
				es2g_surf(b,a,y0,y1,s*(sw0-.037),s*sw0,s*(sw1-.037),s*sw1,2,gasket)
				bound0=sw0;bound1=sw1
			else:
				var u0:float=.786-.137*clampf((y0-4.31)/.59,0.,1.);var u1:float=.786-.137*clampf((y1-4.31)/.59,0.,1.)
				es2g_surf(b,a,y0,y1,0.,s*u0,0.,s*u1,16,pane);bound0=u0;bound1=u1
			es2g_split_lamp(b,a,s,y0,y1,bound0,PI*.50,bound1,PI*.50,24,cheek)
			var ext:float=PI*.5+.75
			# Narrow driving cab side window, in the curved side rather than a separate box.
			var swindow:=func(h:float)->float:return sqrt(maxf(0.,1.-pow(clampf((h-3.385)/.44,-1.,1.),8.)))
			var q:float=swindow.call(y0);var q1:float=swindow.call(y1)
			var wl:float=2.057-.180*q;var wr:float=2.057+.180*q
			var wl1:float=2.057-.180*q1;var wr1:float=2.057+.180*q1
			if ym>=3.07 and ym<3.79:
				es2g_surf(b,a,y0,y1,s*PI*.5,s*wl,s*PI*.5,s*wl1,5,cheek)
				es2g_surf(b,a,y0,y1,s*wl,s*(wl+.01),s*wl1,s*(wl1+.01),1,gasket)
				es2g_surf(g,a,y0,y1,s*(wl+.01),s*(wr-.01),s*(wl1+.01),s*(wr1-.01),4,glassc)
				es2g_surf(b,a,y0,y1,s*(wr-.01),s*wr,s*(wr1-.01),s*wr1,1,gasket)
				es2g_surf(b,a,y0,y1,s*wr,s*ext,s*wr1,s*ext,3,cheek)
			else:es2g_surf(b,a,y0,y1,s*PI*.5,s*ext,s*PI*.5,s*ext,12,cheek)
	for s in [-1.,1.]:
		var oo:=es2g_nose(a,s*.51,2.21);var ee:=es2g_nose(a,0.,2.21)
		b.quad(oo,ee,ee+Vector3.BACK*.65,oo+Vector3.BACK*.65,Color("#44494a"),Vector3.DOWN)
		var q0:=es2g_nose(a, .335*s,1.11);var q1:=es2g_nose(a,0.,1.11)
		b.quad(q0,q1,q1+Vector3.BACK*.65,q0+Vector3.BACK*.65,Color("#474a4a"),Vector3.UP)
		var p2:=es2g_feature(a,s*.54,4.219,.016);var n:=es2g_norm(a,s*.54,4.219)
		b.cylinder(p2,p2+n*.012,.065,Color("#323c40"),20);b.cylinder(p2+n*.013,p2+n*.020,.042,Color("#b8c2bd"),20)
		es2g_surf(b,a,4.166,4.278,0.,s*.29,0.,s*.29,12,Color("#283037"),.018)
		for j in 18:
			var t:float=(j+.75)*.013
			es2g_surf(b,a,4.205,4.240,s*t,s*(t+.006),s*t,s*(t+.006),1,Color("#d89d50"),.020)
	var pivot:=es2g_feature(a,-.245,2.345,.045);var joint:=es2g_feature(a,-.634,3.29,.072)
	var wipe:=es2g_feature(a,-.690,3.45,.052);var blade:=es2g_feature(a,-.455,2.74,.060)
	b.cylinder(pivot,pivot+Vector3.FORWARD*.05,.054,gasket,16)
	b.cylinder(pivot,joint,.015,gasket,9);b.cylinder(pivot+Vector3(.036,0,0),joint+Vector3(.022,0,0),.009,gasket,8)
	b.cylinder(joint,wipe,.012,gasket,9);b.cylinder(wipe,blade,.018,gasket,10)
	beveled(b,Vector3(0,1.49,a+1.14),Vector3(1.34,1.09,.12),.10,Color("#242a2c"))
	es2g_coupling_assembly(b,a)
	es2g_crest(b,a,red,pane)
static func es2g_coupling_assembly(b:Builder,a:float):
	# A visible, non-functional exterior representation of the distinctive
	# automatic coupling equipment photographed in the ES2G nose cavity.
	# Deep support bracket, shrouded upper face, lock head and cable returns,
	# all within the original aperture and swept profile.
	var dark:=Color("#292f32");var frame:=Color("#42484a");var steel:=Color("#707775")
	var p:=Vector3(-.055,1.57,a+.76)
	# Support cradle behind the assembly, fixed to the chassis bulkhead.
	for lr in [-1.,1.]:
		beveled(b,p+Vector3(lr*.297,-.04,.35),Vector3(.080,.68,.26),.018,dark)
		b.block(p+Vector3(lr*.262,.37,.31),Vector3(.13,.15,.29),frame)
		es2g_path(b,[p+Vector3(lr*.30,-.24,.36),p+Vector3(lr*.22,-.29,.17),p+Vector3(lr*.12,-.20,.04)],.025,frame,10)
	b.cylinder(p+Vector3(0,-.179,.07),p+Vector3(0,-.179,.61),.106,dark,20)
	beveled(b,p+Vector3(0,-.264,.21),Vector3(.43,.15,.56),.038,frame)
	# Black weather-protected upper housing, with inset front and edge stiffeners.
	beveled(b,p+Vector3(.035,.114,.065),Vector3(.56,.48,.29),.032,dark)
	beveled(b,p+Vector3(.035,.117,-.090),Vector3(.504,.421,.036),.022,Color("#202729"))
	var z:float=p.z-.119;var xx:float=p.x+.035
	for lr in [-1.,1.]:
		es2g_path(b,[Vector3(xx+lr*.228,p.y+.305,z),Vector3(xx+lr*.247,p.y+.28,z),Vector3(xx+lr*.247,p.y-.060,z),Vector3(xx+lr*.219,p.y-.084,z)],.011,frame,8)
		es2g_path(b,[Vector3(xx+lr*.218,p.y+.28,z-.004),Vector3(xx+lr*.025,p.y+.094,z-.004)],.015,frame,8)
		es2g_path(b,[Vector3(xx+lr*.188,p.y-.053,z-.003),Vector3(xx+lr*.035,p.y+.062,z-.003)],.012,frame,8)
	for dy in [-.084,.305]:
		b.cylinder(Vector3(xx-.227,p.y+dy,z),Vector3(xx+.227,p.y+dy,z),.012,frame,8)
	beveled(b,p+Vector3(-.326,.105,.017),Vector3(.13,.31,.195),.022,Color("#554f49"))
	b.block(p+Vector3(-.325,.14,-.095),Vector3(.115,.023,.02),steel.darkened(.32))
	b.block(p+Vector3(-.111,.167,-.121),Vector3(.053,.046,.008),Color("#354a69"))
	# Central dark, chamfered head. Polygonal lock face and split housing
	# not an exposed light-painted hose or pair of identical cylinders.
	var h:=p+Vector3(-.027,-.182,-.104)
	beveled(b,h+Vector3(0,.039,.037),Vector3(.36,.215,.27),.059,dark)
	beveled(b,h+Vector3(0,.029,-.094),Vector3(.245,.148,.098),.033,Color("#4e5656"))
	beveled(b,h+Vector3(-.064,.018,-.146),Vector3(.083,.097,.033),.009,dark)
	beveled(b,h+Vector3(.067,.018,-.146),Vector3(.077,.097,.025),.008,Color("#5c6564"))
	for lr in [-1.,1.]:
		var f:=p+Vector3(lr*.250,-.164,-.101)
		beveled(b,f,Vector3(.095,.185,.07),.016,steel.darkened(.20))
		for k in 2:
			var q:=f+Vector3(0,-.054+k*.11,-.041)
			b.cylinder(q,q+Vector3.FORWARD*.012,.013,Color("#777c74"),8)
	# Curved hanging hoses return into the shadowed service compartment.
	es2g_path(b,[p+Vector3(-.31,-.02,.08),p+Vector3(-.377,-.125,.13),p+Vector3(-.367,-.302,.18),p+Vector3(-.205,-.35,.35),p+Vector3(-.18,-.34,.52)],.021,Color("#513c36"),10)
	es2g_path(b,[p+Vector3(.249,-.20,-.040),p+Vector3(.297,-.31,-.038),p+Vector3(.36,-.358,.15),p+Vector3(.375,-.24,.33),p+Vector3(.338,-.10,.44)],.023,Color("#303538"),10)
	es2g_path(b,[p+Vector3(-.03,-.20,-.03),p+Vector3(.14,-.302,-.10),p+Vector3(.30,-.397,-.092),p+Vector3(.38,-.413,.022)],.021,Color("#33383a"),10)
	es2g_path(b,[p+Vector3(-.21,-.37,.37),p+Vector3(.04,-.39,.24),p+Vector3(.30,-.35,.27),p+Vector3(.45,-.29,.43)],.009,Color("#73514a"),6)
static func es2g_crest_pos(a:float,s:float,t:float,u:float)->Vector3:
	var p:=es2g_nose(a,s*t,4.90)
	var k:float=sin(t)
	return Vector3(lerpf(p.x,s*1.455*k,u),lerpf(p.y,4.37+.43*cos(t),smoothstep(0.,1.,u)),lerpf(p.z,a+4.40,u))
static func es2g_crest_normal(a:float,s:float,t:float,u:float)->Vector3:
	var dt:Vector3=es2g_crest_pos(a,s,minf(PI*.5,t+.003),u)-es2g_crest_pos(a,s,maxf(0.,t-.003),u)
	var du:Vector3=es2g_crest_pos(a,s,t,minf(1.,u+.003))-es2g_crest_pos(a,s,t,maxf(0.,u-.003))
	var n:Vector3=du.cross(dt).normalized()*s
	return n if n.length_squared()>.1 else Vector3(s*.7,.7,0.).normalized()
static func es2g_crest(b:Builder,a:float,red:Color,pane:Color):
	# Match the windscreen-top colour boundary exactly, carry it continuously
	# across the crest; shared seam at both shoulders and the roof transition.
	for lr in [-1.,1.]:
		for j in 18:
			var u:float=j/18.;var v:float=(j+1)/18.
			var cut0:float=lerpf(.649,PI*.5-.006,smoothstep(0.,1.,u));var cut1:float=lerpf(.649,PI*.5-.006,smoothstep(0.,1.,v))
			for part in [0,1]:
				for i in 24:
					var f:float=i/24.;var g:float=(i+1)/24.
					var p:float=lerpf(0. if part==0 else cut0,cut0 if part==0 else PI*.5,f)
					var q:float=lerpf(0. if part==0 else cut0,cut0 if part==0 else PI*.5,g)
					var r:float=lerpf(0. if part==0 else cut1,cut1 if part==0 else PI*.5,f)
					var t:float=lerpf(0. if part==0 else cut1,cut1 if part==0 else PI*.5,g)
					var pa:=es2g_crest_pos(a,lr,p,u);var pb:=es2g_crest_pos(a,lr,q,u);var pc:=es2g_crest_pos(a,lr,t,v);var pd:=es2g_crest_pos(a,lr,r,v)
					var na:=es2g_crest_normal(a,lr,p,u);var nb:=es2g_crest_normal(a,lr,q,u);var nc:=es2g_crest_normal(a,lr,t,v);var nd:=es2g_crest_normal(a,lr,r,v)
					var col:Color=pane if part==0 else red
					es2g_smooth_tri(b,pa,pb,pc,na,nb,nc,col);es2g_smooth_tri(b,pa,pc,pd,na,nc,nd,col)

static func es2g_nose_detail(b:Builder,g:Builder,a:float):
	var base:=Color("#959ea4");var edge:=Color("#565f65");var black:=Color("#282f33")
	for s in [-1.,1.]:
		# Three genuine inspection hatch seams in the sloping lower mask; only
		# visible highlights are stainless latches, never painted letters.
		for hd in [[.084,.320,2.299,2.438],[.445,.59,2.252,2.515]]:
			var l:float=float(hd[0])*s;var r:float=float(hd[1])*s;var lo:float=hd[2];var hi:float=hd[3]
			if float(hd[0])<.09 and s<0.:continue
			for i in 2:
				var off:float=i*.006
				es2g_surf(b,a,lo+off,hi-off,l+off*s,r-off*s,l+off*s,r-off*s,8,black if i==0 else base,.009+float(i)*.005)
			var p:=es2g_feature(a,l+.037*s,hi-.048,.019);var n:=es2g_norm(a,l+.037*s,hi-.048)
			b.cylinder(p,p+n*.012,.013,edge,10)
		# Thin black break and rolled grey lip between bolted front cowl and red apron.
		es2g_surf(b,a,2.246,2.258,0.,s*.817,0.,s*.817,20,black,.012)
		es2g_surf(b,a,2.21,2.245,0.,s*.817,0.,s*.817,20,base,.018)
		es2g_recessed_lamps(b,g,a,s)
		# Slim seams across the cheeks continue back into the cab, describing
		# their compound surface rather than a rectangular change of paint.
		var prev:=es2g_feature(a,s*.83,2.258,.005)
		for j in 32:
			var f:float=(j+1)/32.;var ang:float=lerpf(.83,PI*.5+.749,f);var y:float=2.258+.26*smoothstep(0.,1.,f)
			var p:=es2g_feature(a,s*ang,y,.006)
			b.cylinder(prev,p,.0085,Color("#81343a"),6);prev=p
		# Exterior cab access hinges and support plate, seen in side reference.
		var zz:float=a+5.33
		for h in [2.26,3.55]:
			b.block(Vector3(s*(es2g_side_w(h)+.02),h,zz),Vector3(.034,.12,.038),Color("#963b40"))
	# Dark glazed destination strip inset under the silver/graphite brow.
	es2g_surf(g,a,4.102,4.307,-.735,.735,-.716,.716,28,Color(.125,.157,.18,.72),.012)
	for yy in [4.101,4.300]:es2g_surf(b,a,yy,yy+.012,-.736,.736,-.717,.717,28,Color("#282e34"),.016)
	# Recessed upper centre projector window in the formed grey brow,
	# separate from the destination strip in the dark glass surround.
	es2g_surf(b,a,4.45,4.705,-.256,.256,-.228,.228,20,Color("#4f5c64"),.004)
	es2g_surf(b,a,4.480,4.675,-.202,.202,-.191,.191,16,Color("#7f898d"),.010)
	for yy in [4.51,4.57]:es2g_surf(b,a,yy,yy+.018,-.179,.179,-.174,.174,14,Color("#77858b"),.013)
	# Grey inward cab side liner retains both side apertures, adds inner gasket.
	for s in [-1.,1.]:
		for it in [[2.180,3.07,1.73,2.319],[3.79,4.41,1.73,2.319],[3.07,3.79,1.73,1.877],[3.07,3.79,2.237,2.319]]:
			es2g_surf(b,a,it[0],it[1],s*it[2],s*it[3],s*it[2],s*it[3],8,Color("#a8b1b5"),-.045)
		for it in [[2.86,4.14,.885,1.75],[4.14,4.60,.865,1.75]]:
			es2g_surf(b,a,it[0],it[1],s*it[2],s*it[3],s*it[2],s*it[3],10,Color("#a7b0b4"),-.059)


	# Red transverse sill around the lower, square coupler portal, and fictional operator.
	es2g_surf(b,a,1.058,1.111,-.335,.335,-.335,.335,24,Color("#de2e25"),.008)
	es2g_glyphs(b,a,"ЭС2Г",-.439,2.568,.049,.107,Color("#e2e4dd"),.007)
	es2g_glyphs(b,a,"ML",0.,2.501,.123,.149,Color("#b72e37"),.008)
	es2g_glyphs(b,a,"012",.490,2.570,.054,.107,Color("#e2e4dd"),.007)

static var es2g_text_outlines:Dictionary={}
static func es2g_outline_text(word:String)->Dictionary:
	# Use FreeCager's actual vector font contours (including Cyrillic),
	# cached, not a dot-matrix guess or an imported manufacturer screen.
	if es2g_text_outlines.has(word):return es2g_text_outlines[word]
	var t:=TextMesh.new();t.text=word;t.font_size=24;t.pixel_size=.001;t.curve_step=4.;t.depth=0.
	var arr:Array=t.get_mesh_arrays()
	var v:PackedVector3Array=arr[Mesh.ARRAY_VERTEX];var ix:PackedInt32Array=arr[Mesh.ARRAY_INDEX]
	if v.is_empty():return {"corners":PackedVector2Array(),"ratio":1.}
	var lo:=Vector2(INF,INF);var hi:=Vector2(-INF,-INF)
	for p in v:
		lo=lo.min(Vector2(p.x,p.y));hi=hi.max(Vector2(p.x,p.y))
	var span:Vector2=(hi-lo).max(Vector2(.0001,.0001));var corners:=PackedVector2Array()
	var seen:Dictionary={}
	for k in range(0,ix.size(),3):
		var uv:Array=[]
		for j in 3:
			var p:=v[ix[k+j]];uv.append((Vector2(p.x,p.y)-lo)/span)
		var a:Vector2=uv[0];var b:Vector2=uv[1];var c:Vector2=uv[2]
		if absf((b-a).cross(c-a))<.0000001:continue
		var token:Array=[a,b,c];token.sort()
		var key:String=str(token)
		if seen.has(key):continue
		seen[key]=true;corners.append_array([a,b,c])
	var result={"corners":corners,"ratio":span.x/span.y};es2g_text_outlines[word]=result;return result
static func es2g_glyphs(b:Builder,a:float,word:String,cx:float,cy:float,sx:float,sy:float,c:Color,r:float):
	# Plain original stroke alphabet, physically located on the curved metal face.
	# Coordinates are from the viewer, not from the opposite cab.
	var glyph={
		"M":[[0,0,0,1,.48,.51,1,1,1,0]],
		"L":[[.05,1,.05,0,.98,0]],
		"Э":[[.02,.82,.22,1,.77,1,1,.81,1,.17,.76,0,.23,0,.02,.17],[.37,.51,1,.51]],
		"С":[[.98,.82,.76,1,.24,1,0,.76,0,.21,.23,0,.77,0,.98,.17]],
		"2":[[.035,.82,.22,1,.75,1,1,.8,1,.62,.03,0,1,0]],
		"Г":[[.035,0,.035,1,1,1]],
		"0":[[.21,0,0,.19,0,.81,.21,1,.79,1,1,.81,1,.19,.79,0,.21,0]],
		"1":[[.20,.76,.55,1,.55,0],[.17,0,.92,0]],
	}
	for i in word.length():
		var ch:String=word.substr(i,1)
		for st in glyph[ch]:
			var pts:Array=[]
			for j in range(0,st.size(),2):
				var t:float=-cx+(i*1.40-(word.length()-1)*.70-.5+float(st[j]))*(-sx)
				pts.append(es2g_feature(a,t,cy+sy*float(st[j+1]),.023))
			es2g_path(b,pts,r,c,7)
static func es2g_frame_glass(m:ArrayMesh):
	# Driver must see the route, while outside one mainly sees the dark cabin
	# through the windscreen. Geometry and audit stay identical. Shader only
	# approximates this contrast; this is not a claim of calibrated optical glass.
	var shader:=Shader.new()
	shader.code="shader_type spatial;render_mode cull_disabled,depth_draw_never;void fragment(){ALBEDO=COLOR.rgb;ROUGHNESS=.24;SPECULAR=.42;ALPHA=FRONT_FACING?COLOR.a:clamp(COLOR.a*.32,.085,.25);}"
	var mat2:=ShaderMaterial.new();mat2.shader=shader;m.surface_set_material(0,mat2)


static func es2g_desk_offset(x:float)->float:
	return es2g_curve([-1.45,-1.05,-.68,-.32,.16,.62,.97,1.25,1.45],[.43,.23,.095,0.,-.015,.13,.44,.79,1.07],x)
static func es2g_desk_anchor(x:float)->float:
	var centers:Array=[-1.024,-.365,.355,1.075];var m:float=centers[0]
	for cx in centers:
		if absf(x-float(cx))<absf(x-m):m=cx
	return m
static func es2g_desk_tangent(x:float)->float:
	var c:float=es2g_desk_anchor(x)
	return (es2g_desk_offset(c+.008)-es2g_desk_offset(c-.008))/.016
static func es2g_deskp(x:float,h:float,off:float,a:float)->Vector3:
	# Rigidity of each display plane retained through the curved desk: four
	# separately angled monitor frames, not a series of bent stickers.
	var cx:float=es2g_desk_anchor(x)
	return Vector3(x,2.788+h,a+2.60-.554-.64*h+es2g_desk_offset(cx)+es2g_desk_tangent(x)*(x-cx)+off)
static func es2g_tile(b:Builder,a:float,x:float,h:float,w:float,v:float,o:float,c:Color):
	var n:int=maxi(1,ceili(w/.072))
	for i in n:
		var l:float=x-w*.5+w*i/n;var r:float=x-w*.5+w*(i+1)/n
		b.quad(es2g_deskp(l,h,o,a),es2g_deskp(r,h,o,a),es2g_deskp(r,h+v,o,a),es2g_deskp(l,h+v,o,a),c,Vector3(-es2g_desk_tangent(x),.64,1.).normalized())
static func es2g_ui_text(b:Builder,a:float,x:float,h:float,word:String,s:float,col:Color):
	var shape:Dictionary=es2g_outline_text(word);var tri:PackedVector2Array=shape.corners
	var height:float=5.*s;var width:float=minf(height*float(shape.ratio),word.length()*4.*s)
	for i in range(0,tri.size(),3):
		var p:Array=[]
		for j in 3:
			var u:float=x+(tri[i+j].x-.5)*width;var v:float=h+tri[i+j].y*height
			p.append(es2g_deskp(u,v,.081,a))
		b.tri(p[0],p[1],p[2],col,Vector3(-es2g_desk_tangent(x),.64,1.).normalized())
static func es2g_screen_line(b:Builder,a:float,p:Vector2,q:Vector2,w:float,c:Color):
	var d:Vector2=q-p
	if d.length_squared()<1e-10:return
	var n:=Vector2(-d.y,d.x).normalized()*w*.5
	b.quad(es2g_deskp(p.x-n.x,p.y-n.y,.075,a),es2g_deskp(q.x-n.x,q.y-n.y,.075,a),es2g_deskp(q.x+n.x,q.y+n.y,.075,a),es2g_deskp(p.x+n.x,p.y+n.y,.075,a),c)
static func es2g_softkey(b:Builder,a:float,x:float,h:float,round_key:bool,bright:bool=false):
	var p:=es2g_deskp(x,h,.087,a);var n:=Vector3(-es2g_desk_tangent(x),.64,1.).normalized()
	if round_key:
		b.cylinder(p,p+n*.004,.015,Color("#4c5558"),16)
		b.cylinder(p+n*.005,p+n*.012,.011,Color("#d5d9d4") if bright else Color("#8d989a"),16)
	else:
		es2g_tile(b,a,x,h-.007,.018,.014,.088,Color("#424a4d"))
		es2g_tile(b,a,x,h-.005,.011,.010,.093,Color("#b7c1bc") if bright else Color("#879398"))
static func es2g_draw_screen(b:Builder,a:float,idx:int,x:float,w:float,hh:float):
	var body:=Color("#343c44");var light:=Color("#d5d7c6");var amber:=Color("#dcc16c");var green:=Color("#91be9b")
	# Individual instrument modules. The real left service display has
	# a dark narrow frame with round keys; the central instruments sit in
	# formed light-grey surrounds, right display is angled and has many keys.
	var y:float=.008 if idx!=0 else .013
	var W:float=w*[.74,.841,.77,.815][idx];var H:float=hh*[.79,.725,.79,.78][idx];var Y:float=y+(hh-H)*.5
	var rim:Color=[Color("#282f33"),Color("#7f898d"),Color("#a1aaa9"),Color("#454f54")][idx]
	var surround:Color=[Color("#5b656b"),Color("#626d73"),Color("#909c9c"),Color("#606e76")][idx]
	es2g_tile(b,a,x,y-.009,w+.025,hh+.020,.018,surround)
	es2g_tile(b,a,x,y,w,hh,.041,body)
	# Four genuinely modelled sidewalls connect to the panel plane;
	# the LCD face is recessed within the separate key bezel.
	var sidew:float=(w-W)*.5
	for s in [-1.,1.]:
		es2g_tile(b,a,x+s*(W*.5+sidew*.5),y,sidew,hh,.081,rim)
		var xx:float=x+s*w*.5;var u:float=x+s*W*.5
		b.quad(es2g_deskp(xx,y,.036,a),es2g_deskp(xx,y,.081,a),es2g_deskp(xx,y+hh,.081,a),es2g_deskp(xx,y+hh,.036,a),surround)
		b.quad(es2g_deskp(u,Y,.064,a),es2g_deskp(u,Y,.081,a),es2g_deskp(u,Y+H,.081,a),es2g_deskp(u,Y+H,.064,a),Color("#283136"))
	es2g_tile(b,a,x,y,w,Y-y,.081,rim)
	es2g_tile(b,a,x,Y+H,w,maxf(.014,y+hh-Y-H),.081,rim)
	es2g_tile(b,a,x,Y,W,H,.064,Color("#d7decf") if idx==0 else Color("#252e2d"))
	# Actual dark glass gasket and original fine face border.
	for lr in [-1.,1.]:
		es2g_tile(b,a,x+lr*(W*.5-.005),Y,.009,H,.070,Color("#1c2429"))
	for hy in [Y,Y+H-.006]:es2g_tile(b,a,x,hy,W-.014,.006,.071,Color("#1c2429"))
	if idx==0:
		for j in 4:es2g_softkey(b,a,x+w*.439,Y+.016+j*H*.28,true,true)
	elif idx==1:
		for j in 10:
			var u:float=x+(j-4.5)*(W*.90/9.)
			es2g_softkey(b,a,u,Y-.019,true,j in [1,8])
			es2g_softkey(b,a,u,Y+H+.017,true,j in [0,5])
	elif idx==2:
		# Distinct broad light grey speed-monitor fascia, no repetitive
		# huge side key banks on this unit.
		for j in 6:es2g_softkey(b,a,x+w*.44,Y+.016+j*H*.184,false,j==0)
	else:
		for j in 7:
			for lr in [-1.,1.]:es2g_softkey(b,a,x+lr*w*.454,Y+.011+j*(H-.015)/7.,false,j%3==0)
		for j in 8:es2g_softkey(b,a,x+(j-3.5)*W*.118,Y-.016,false,j==0)
	var bb:float=Y+H
	if idx==0:
		# Pale service/diagnostics page with more realistic dense cells,
		# connected network route and modest status strip. Original layout.
		es2g_tile(b,a,x,bb-.039,W-.023,.032,.072,Color("#a6b2a1"))
		es2g_ui_text(b,a,x,bb-.031,"КОНТРОЛЬ 01",.0042,Color("#435955"))
		for j in 4:
			var xc:float=x-W*.372+j*W*.247
			es2g_tile(b,a,xc,Y+H*.47,W*.125,H*.155,.073,Color("#9daea1"))
			es2g_ui_text(b,a,xc,Y+H*.504,str(j+1),.0053,Color("#364743"))
			es2g_screen_line(b,a,Vector2(xc,Y+H*.625),Vector2(xc,Y+H*.715),.004,Color("#657f76"))
			es2g_screen_line(b,a,Vector2(xc,Y+H*.46),Vector2(xc,Y+H*.365),.003,Color("#657f76"))
		es2g_screen_line(b,a,Vector2(x-W*.41,Y+H*.715),Vector2(x+W*.41,Y+H*.715),.004,Color("#657f76"))
		es2g_screen_line(b,a,Vector2(x-W*.41,Y+H*.365),Vector2(x+W*.41,Y+H*.365),.003,Color("#657f76"))
		for j in 3:
			var xc:float=x-W*.257+j*W*.257
			es2g_tile(b,a,xc,Y+H*.080,W*.223,.044,.071,Color("#c1cbbd"))
			es2g_ui_text(b,a,xc,Y+H*.103,["НОРМА","ГОТОВ","001"][j],.0032,Color("#526562"))
	elif idx==1:
		# First large multifunction display: active blue column, thin
		# demarcations, dense original numeric matrix and selection cells.
		es2g_tile(b,a,x-W*.425,Y+.012,W*.105,H-.024,.072,Color("#204b88"))
		es2g_tile(b,a,x+W*.03,bb-.028,W*.81,.023,.072,Color("#565640"))
		es2g_ui_text(b,a,x-W*.19,bb-.022,"СИСТЕМЫ",.0043,amber)
		es2g_ui_text(b,a,x+W*.32,bb-.022,"01",.0043,light)
		var labels:Array=["СЕТЬ","АКБ","ТЯГА","СИЛА","ТОРМ.","ДВЕРИ","СИГН.","СВЯЗЬ","ВЕНТ."]
		for j in 9:
			var h:float=Y+.021+j*(H-.058)/9.
			var row:Array=[labels[j],["3000","110","000","000","156","001","120","001","060"][j],["НОРМ","НОРМ","000","000","001","ЗАКР","ДА","ДА","ВКЛ"][j]]
			es2g_ui_text(b,a,x-W*.24,h,row[0],.0035,light)
			es2g_ui_text(b,a,x-W*.015,h,row[1],.0037,amber if j%2 else Color("#b7cfbb"))
			es2g_ui_text(b,a,x+W*.23,h,row[2],.0036,green)
			if j in [2,6]:
				es2g_tile(b,a,x+W*.412,h,W*.104,.015,.075,Color("#d6bf56"))
			else:es2g_tile(b,a,x+W*.412,h,W*.102,.010,.074,Color("#89978a"))
			es2g_ui_text(b,a,x-W*.426,h,str(j+1),.0034,Color("#c5d2dd"))
			es2g_tile(b,a,x+W*.035,h-.007,W*.808,.002,.071,Color("#475449"))
		for xx in [-.135,.10,.342]:
			es2g_tile(b,a,x+W*xx,Y+.012,.004,H-.044,.071,Color("#48513e"))
		for j in 5:es2g_tile(b,a,x-W*.315+j*W*.166,Y+.005,W*.143,.009,.074,Color("#dad6a5") if j in [2,4] else Color("#66796e"))
	elif idx==2:
		# Speed display: fine tick scale, two coloured arc bands, real
		# two-dimensional needle, central numeric area, surrounding statuses.
		var cx:float=x-.018;var cy:float=Y+H*.535;var rr:float=minf(W*.258,H*.303)
		for k in 64:
			var phi:float=PI*(1.17-1.34*k/64.);var theta:float=PI*(1.17-1.34*(k+1)/64.)
			var col:Color=Color("#e7a149") if k>49 else Color("#75aa70") if k>24 else Color("#62a5b5")
			es2g_screen_line(b,a,Vector2(cx+rr*.90*cos(phi),cy+rr*.90*sin(phi)),Vector2(cx+rr*.90*cos(theta),cy+rr*.90*sin(theta)),.009,col)
			es2g_screen_line(b,a,Vector2(cx+rr*.76*cos(phi),cy+rr*.76*sin(phi)),Vector2(cx+rr*.76*cos(theta),cy+rr*.76*sin(theta)),.003,Color("#53645a"))
		for j in 33:
			var ang:float=PI*(1.17-1.34*j/32.)
			es2g_screen_line(b,a,Vector2(cx+rr*cos(ang),cy+rr*sin(ang)),Vector2(cx+rr*1.10*cos(ang),cy+rr*1.10*sin(ang)),.0030 if j%4 else .005,light)
			if j%8==0:es2g_ui_text(b,a,cx+rr*1.32*cos(ang),cy+rr*1.24*sin(ang)-.008,str(j*5),.0040,light)
		es2g_ui_text(b,a,cx,cy-.005,"0",.0130,Color("#d0e7dc"))
		es2g_ui_text(b,a,cx,cy-.054,"км/ч",.0040,Color("#c1ccc4"))
		for j in 3:
			var h:float=Y+H*.50+j*.044
			var xx:float=x+W*.385
			es2g_tile(b,a,xx,h,W*.155,.031,.072,Color("#354a42"))
			es2g_ui_text(b,a,xx,h+.005,["0","160","00"][j],.0044,amber)
		for j in 8:
			var xx:float=x-W*.426+j*W*.122
			es2g_tile(b,a,xx,Y+.018,W*.110,.030,.073,Color("#829f7c") if j<4 else amber if j==4 else Color("#405148"))
			es2g_ui_text(b,a,xx,Y+.025,str(j*20),.0037,Color("#2b3d34") if j<5 else light)
		es2g_tile(b,a,x,bb-.025,W-.025,.019,.073,Color("#3c5044"))
		es2g_ui_text(b,a,x,bb-.022,"ГОТОВНОСТЬ",.0035,light)
	else:
		es2g_tile(b,a,x,bb-.033,W*.92,.027,.072,Color("#3b4e45"))
		es2g_ui_text(b,a,x,bb-.027,"СОСТАВ",.0046,light)
		var items:Array=["ТЯГА","ТОРМОЗ","ДВЕРИ","СВЕТ","ВЕНТ.","ЭНЕРГ.","СТАТУС"]
		for j in 7:
			var h:float=Y+.052+j*(H-.095)/7.
			es2g_ui_text(b,a,x-W*.24,h,items[j],.0041,Color("#a7c7a6"))
			es2g_ui_text(b,a,x+W*.24,h,["000","100","ЗАКР","ВКЛ","ВКЛ","110","ГОТ"][j],.0041,amber)
			es2g_tile(b,a,x,h-.005,W*.87,.002,.071,Color("#4e6050"))
		es2g_tile(b,a,x-W*.23,Y+.011,W*.37,.028,.074,Color("#b7aa52"))
		es2g_ui_text(b,a,x-W*.23,Y+.018,"ГОТОВ",.0040,Color("#384338"))
		es2g_tile(b,a,x+W*.26,Y+.011,W*.39,.028,.074,Color("#586b56"))
		es2g_ui_text(b,a,x+W*.26,Y+.018,"НОРМА",.0040,Color("#d8e2c7"))
static func es2g_console_edge(x:float)->float:
	# Asymmetric deep wrapping workbench, with the right driver recess.
	return .54+.19*smoothstep(.80,1.40,x)-.25*exp(-pow((x-.62)/.40,2))
static func es2g_console_profile(a:float,x:float)->Array:
	var z:float=a+2.60+es2g_desk_offset(x);var f:float=es2g_console_edge(x)
	return [
		Vector3(x,3.226,z-.962),Vector3(x,3.258,z-.926),Vector3(x,3.266,z-.854),Vector3(x,3.236,z-.804),
		Vector3(x,2.788,z-.554),Vector3(x,2.767,z-.52),Vector3(x,2.753,z+f-.062),
		Vector3(x,2.75,z+f),Vector3(x,2.718,z+f+.035),Vector3(x,2.662,z+f+.030),Vector3(x,2.61,z+f-.029)
	]
static func es2g_console_top(a:float,x:float,zoff:float)->Vector3:
	return Vector3(x,2.778,a+2.60+es2g_desk_offset(x)+zoff)
static func es2g_console_buttons(b:Builder,a:float,x:float,z:float,r:float,h:float,c:Color):
	var p:=es2g_console_top(a,x,z)
	b.cylinder(p,p+Vector3.UP*.011,r*1.21,Color("#6b7375"),16)
	b.cylinder(p+Vector3.UP*.012,p+Vector3.UP*(.012+h),r,c,16)
	b.cylinder(p+Vector3.UP*(.013+h),p+Vector3.UP*(.016+h),r*.84,c.lightened(.12),14)
static func es2g_control_console(b:Builder,a:float):
	var base:=Color("#87949b");var mid:=Color("#69767b");var trim:=Color("#4b565c");var rim:=Color("#aab3b4")
	var px:Array=[]
	for i in 45:px.append(es2g_console_profile(a,lerpf(-1.442,1.442,i/44.)))
	for i in range(px.size()-1):
		var l:Array=px[i];var r:Array=px[i+1];var x:float=l[0].x;var xx:float=r[0].x
		for j in range(l.size()-1):
			var panelcol:Color=Color("#6e7a80").lerp(base,smoothstep(-.60,.95,x))
			var c:Color=panelcol if j in [3,4,5,6] else rim if j in [0,1,7] else trim
			b.quad(l[j],r[j],r[j+1],l[j+1],c)
		# Fixed upper fascia plus deep concave lower knee well. Real lower
		# panels are at the back of the recess, away from the driver's legs.
		var e:Vector3=l[-1];var f:Vector3=r[-1]
		var depth:float=.07+.56*exp(-pow((x-.675)/.375,4));var depth2:float=.07+.56*exp(-pow((xx-.675)/.375,4))
		var p0:=Vector3(x,2.575,e.z-depth*.66);var p1:=Vector3(xx,2.575,f.z-depth2*.66)
		var q0:=Vector3(x,1.806,e.z-depth);var q1:=Vector3(xx,1.806,f.z-depth2)
		b.quad(e,f,p1,p0,trim)
		b.quad(p0,p1,q1,q0,mid)
	# Continuous windscreen scuttle joins the inclined glazing sill to the
	# curved instrument brow and hides every open red structural edge.
	for j in 32:
		var t:float=-.88+1.76*j/32.;var u:float=-.88+1.76*(j+1)/32.
		var p0:=es2g_feature(a,t,2.77,-.064);var p1:=es2g_feature(a,u,2.77,-.064)
		var x0:float=clampf(p0.x,-1.44,1.44);var x1:float=clampf(p1.x,-1.44,1.44)
		var q0:=Vector3(x0,3.223,a+2.60+es2g_desk_offset(x0)-.926);var q1:=Vector3(x1,3.223,a+2.60+es2g_desk_offset(x1)-.926)
		b.quad(p0,p1,q1,q0,Color("#555f64"),Vector3(0,1.,-.12))
		for s in [-1.,1.]:
			if j==0:
				var points:Array=[]
				for i in 36:
					var h:float=2.80+(4.52-2.80)*i/35.;var t0:float=es2g_curve([2.74,2.85,3.36,3.94,4.36,4.60,4.67],[.84,.875,.861,.814,.783,.73,.697],h)
					points.append(es2g_feature(a,s*(t0+.012),h,-.069))
				es2g_path(b,points,.025,Color("#596368"),12)
	# Four distinct rigid display modules.
	es2g_draw_screen(b,a,0,-1.024,.425,.292);es2g_draw_screen(b,a,1,-.365,.585,.425)
	es2g_draw_screen(b,a,2,.355,.59,.448);es2g_draw_screen(b,a,3,1.075,.53,.445)
	# Small vertical annunciator column characteristic of the gap between
	# central displays; individual lamps in a slim recessed housing.
	es2g_tile(b,a,-.013,.051,.056,.338,.055,Color("#303c40"))
	for j in 8:
		es2g_tile(b,a,-.013,.071+j*.037,.031,.023,.064,[Color("#af5a40"),Color("#d3a152"),Color("#d5d2b8"),Color("#7b8886"),Color("#85958c"),Color("#798d7c"),Color("#464e50"),Color("#717d78")][j])
	# Narrow demister/vent strips set flush in the top brow, opening towards
	# the windscreens, and small fastener seams around the moulded console.
	for side in [-1.,1.]:
		var vc:float=side*1.03
		for k in 12:
			var x:float=vc-.15+k*.027;var z:float=a+2.60+es2g_desk_offset(x)-.914
			b.block(Vector3(x,3.250,z),Vector3(.020,.006,.055),Color("#49565b"))
		for h in [-.125,.19]:
			var x:float=side*1.32;var q:=es2g_console_top(a,x,h)
			b.cylinder(q,q+Vector3.UP*.005,.012,Color("#778285"),10)
	for x in [-1.38,-.74,-.023,.746,1.33]:
		var d:float=a+2.60+es2g_desk_offset(x)
		var h:float=d+es2g_console_edge(x)-.02
		if x<.10 or x>1.17:b.cylinder(Vector3(x,2.61,h),Vector3(x,1.86,h-.12),.006,trim,6)
	# Driver left base cabinet and lock, separate fitted support wing on right.
	var p:=es2g_console_top(a,-1.03,.37)
	beveled(b,p+Vector3(0,-.56,-.075),Vector3(.51,.76,.44),.06,mid)
	b.cylinder(p+Vector3(.083,-.29,.155),p+Vector3(.083,-.29,.176),.039,Color("#abb3b1"),14)
	var w:=es2g_console_top(a,1.35,.27)
	beveled(b,w+Vector3(0,-.56,-.04),Vector3(.22,.77,.50),.06,mid)
	# U-shaped driver's foot recess. Solid metal pedals, never floating.
	beveled(b,Vector3(.57,1.91,a+2.54),Vector3(.74,.026,.28),.012,Color("#6c797c"))
	for x in [.47,.82]:
		b.cylinder(Vector3(x,1.90,a+2.48),Vector3(x,2.027,a+2.63),.016,STEEL,10)
		beveled(b,Vector3(x,2.035,a+2.63),Vector3(.15,.040,.095),.014,Color("#394247"))
	# Unbranded paperwork on the centre writing shelf.
	var note:=es2g_console_top(a,.015,-.07)
	beveled(b,note,Vector3(.51,.010,.36),.003,Color("#e0d9c6"))
	for k in 6:b.block(note+Vector3(-.048,.007,-.131+k*.038),Vector3(.27+(k%2)*.04,.002,.003),Color("#8d9492"))
	var key:=es2g_console_top(a,.71,.106)
	beveled(b,key,Vector3(.30,.014,.235),.008,Color("#383e40"))
	for j in 7:
		for k in 8:
			b.block(key+Vector3(-.116+k*.032,.014,-.086+j*.026),Vector3(.023,.005,.017),Color("#565c5d") if k<3 else Color("#464d4e"))
			b.block(key+Vector3(-.116+k*.032,.018,-.086+j*.026),Vector3(.011,.002,.005),Color("#d2d5cb"))
	# Right hand arced quadrant base and upright steel brake handle.
	var q:=es2g_console_top(a,1.015,.208);var zz:Array=[]
	for z in [-.186,-.15,-.09,0.,.09,.15,.186]:
		var y:float=.033+.075*sqrt(maxf(0.,1.-pow(z/.187,2)))
		zz.append(chamfer_loop(q.z+z,.102,q.y-.009,q.y+y,.018))
	for row in zz:
		for i in row.size():row[i].x+=q.x
	b.loft(zz,Color("#343d41"))
	for j in 15:
		var t0:float=lerpf(-.177,.177,j/15.);var t1:float=lerpf(-.177,.177,(j+1)/15.)
		var h0:float=.035+.075*sqrt(maxf(0.,1.-pow(t0/.187,2)));var h1:float=.035+.075*sqrt(maxf(0.,1.-pow(t1/.187,2)))
		for off in [-.025,.025]:
			b.quad(q+Vector3(off-.006,h0+.003,t0),q+Vector3(off+.006,h0+.003,t0),q+Vector3(off+.006,h1+.003,t1),q+Vector3(off-.006,h1+.003,t1),Color("#8d9492"))
		b.quad(q+Vector3(-.016,h0+.006,t0),q+Vector3(.016,h0+.006,t0),q+Vector3(.016,h1+.006,t1),q+Vector3(-.016,h1+.006,t1),Color("#202729"))
	for j in 12:
		var t:float=-.166+j*.03;var y:float=.033+.075*sqrt(maxf(0.,1.-pow(t/.187,2)))
		b.block(q+Vector3(-.064,y+.005,t),Vector3(.029 if j%3==0 else .015,.003,.006),Color("#cbcfc3"))
	var mark_es_brake:=b.vertices.size()
	var grip:=q+Vector3(.008,.302,-.063)
	es2g_path(b,[q+Vector3(.005,.096,.037),q+Vector3(.005,.19,.015),grip],.027,Color("#697275"),14)
	var head:Array=[]
	for d in [[0.,.030],[.025,.046],[.060,.050],[.085,.033]]:
		var y:float=grip.y+float(d[0]);var r:float=d[1];var ring:Array=[]
		for j in 20:
			var th:float=j*TAU/20.;ring.append(Vector3(grip.x+r*cos(th),y,grip.z+r*.78*sin(th)))
		head.append(ring)
	for j in range(head.size()-1):
		for k in 20:b.quad(head[j][k],head[j][(k+1)%20],head[j+1][(k+1)%20],head[j+1][k],Color("#353c3e"))
	for k in 20:b.tri(grip+Vector3.UP*.086,head[-1][k],head[-1][(k+1)%20],Color("#414849"),Vector3.UP)
	split_control(b,mark_es_brake,q+Vector3(.005,.096,.037),"es_brake")
	# Left short master handle and separate emergency/red zone.
	var h:=es2g_console_top(a,-.52,.075)
	beveled(b,h,Vector3(.18,.028,.29),.014,Color("#344045"))
	var mark_es_power:=b.vertices.size()
	b.cylinder(h+Vector3(0,.026,.03),h+Vector3(0,.202,-.065),.027,trim,14)
	b.cylinder(h+Vector3(-.08,.207,-.066),h+Vector3(.08,.207,-.066),.040,Color("#353d42"),16)
	split_control(b,mark_es_power,h+Vector3(0,.026,.03),"es_power")
	for v in [[-1.22,-.13],[-1.145,.01],[-.985,.03],[-.85,.13],[-.33,.16],[.50,.26],[.81,.27],[1.29,-.10]]:
		es2g_console_buttons(b,a,float(v[0]),float(v[1]),.023,.019,Color("#d2d3cb") if v[0]>.4 else Color("#383b3c"))
	var emergency_panel:=es2g_console_top(a,-1.085,.194)
	beveled(b,emergency_panel,Vector3(.385,.010,.230),.014,Color("#68757a"))
	for j in 5:es2g_console_buttons(b,a,-.975+j*.083,-.165,.019,.015,Color("#d0d5cf") if j==1 else Color("#934744") if j==4 else Color("#3d4549"))
	es2g_console_buttons(b,a,-1.13,.210,.055,.047,Color("#c92e31"))
	es2g_console_buttons(b,a,-1.23,.292,.039,.037,Color("#c73a31"))
	es2g_console_buttons(b,a,.576,.018,.023,.025,Color("#414a4d"))
	es2g_console_buttons(b,a,1.27,.31,.035,.017,Color("#d58b39"))
	for z in [-.16,-.05,.06]:
		es2g_console_buttons(b,a,1.32,z,.030,.018,Color("#749a8d"))
	# Curved right side auxiliary upright controls and original black handset.
	var rail:=Vector3(1.405,2.95,a+3.71)
	# Separate right side vertical module wraps around driver's shoulder.
	var p0:=Vector3(1.26,2.76,a+3.54);var p1:=Vector3(1.44,2.76,a+3.88)
	var p2:=Vector3(1.46,3.12,a+3.72);var p3:=Vector3(1.28,3.12,a+3.38)
	b.quad(p0,p1,p2,p3,Color("#6f7a82"),Vector3(-.86,.28,.46))
	b.quad(p0,p1,p1+Vector3(.078,0,-.012),p0+Vector3(.078,0,-.012),trim)
	var nn:=Vector3(-.86,.28,.46).normalized()
	for i in 3:
		var c:=p0.lerp(p1,.52).lerp(p3.lerp(p2,.52),.19+.30*i)
		b.cylinder(c+nn*.002,c+nn*.019,.041,Color("#444f54"),20)
		b.cylinder(c+nn*.019,c+nn*.026,.031,[Color("#d69952"),Color("#478d76"),Color("#b7bab1")][i],18)
		beveled(b,c+Vector3(-.037,-.055,.045),Vector3(.043,.023,.042),.004,Color("#bdc6c2"))
	for t in [.26,.72]:
		var c:=p0.lerp(p1,t).lerp(p3.lerp(p2,t),.087)
		b.cylinder(c+nn*.002,c+nn*.016,.042,Color("#3e484b"),22)
		b.cylinder(c+nn*.017,c+nn*.022,.035,Color("#bd8b55"),22)
		var u:Vector3=Vector3.UP.cross(nn).normalized();var v:Vector3=nn.cross(u).normalized()
		for j in 11:
			var th:float=PI*.20+j*PI*.16;var q0:=c+nn*.025+(u*cos(th)+v*sin(th))*.026;var q1:=c+nn*.025+(u*cos(th)+v*sin(th))*.032
			b.cylinder(q0,q1,.0018,Color("#514433"),6)
		b.cylinder(c+nn*.026,c+nn*.026+u*.012+v*.020,.0025,Color("#493f32"),7)
	beveled(b,rail+Vector3(-.087,-.30,.079),Vector3(.114,.27,.11),.038,Color("#2d373e"))
	beveled(b,rail+Vector3(-.135,-.30,.100),Vector3(.066,.24,.093),.031,Color("#414a4e"))
	es2g_path(b,[rail+Vector3(-.14,-.38,.10),rail+Vector3(-.15,-.52,.07),rail+Vector3(-.10,-.58,.025),rail+Vector3(-.083,-.53,-.01)],.010,Color("#474e51"),7)

static func es2g_warp_side(b:Builder):
	# Formed extruded-aluminium bodyside, incl. folded cantrail and under-sill;
	# adapt intrados and weather strips to the very same compound side profile.
	for i in b.vertices.size():
		var p:Vector3=b.vertices[i];var lr:float=signf(p.x)
		if absf(p.x)<.001:continue
		p.x+=lr*(es2g_side_w(p.y)-1.74);b.vertices[i]=p
		var n:Vector3=b.normals[i]
		n.y-=lr*n.x*(es2g_side_w(p.y+.006)-es2g_side_w(p.y-.006))/.012
		b.normals[i]=n.normalized()
static func es2g_end(b:Builder,z:float,s:float):
	var sill:Color=Color("#778084")
	for lr in [-1.,1.]:
		beveled(b,Vector3(lr*1.14,2.77,z),Vector3(.96,2.38,.13),.04,Color("#a3a9aa"))
		for j in 3:
			b.block(Vector3(lr*1.20,2.09+j*.57,z+s*.068),Vector3(.78,.017,.024),sill)
		# Rounded exterior bellow convolution returns onto the inner lining.
		for i in 8:
			var zz:float=z+s*(.034+i*.046);var w:float=.669+(.040 if i%2==0 else .015)
			b.block(Vector3(lr*w,2.72,zz),Vector3(.085,1.98,.049),Color("#394044") if i%2 else RUBBER)
			b.cylinder(Vector3(lr*w,3.71,zz),Vector3(lr*(w-.11),3.84,zz),.043,RUBBER,10)
		b.cylinder(Vector3(lr*.89,3.52,z+s*.10),Vector3(lr*.85,3.22,z+s*.24),.036,RUBBER,10)
	beveled(b,Vector3(0,4.14,z),Vector3(3.0,.62,.18),.12,Color("#afb6b9"))
	for i in 8:
		var zz:float=z+s*(.034+i*.046)
		b.block(Vector3(0,3.84,zz),Vector3(1.16,.085,.050),RUBBER)
		b.block(Vector3(0,1.736,zz),Vector3(1.38,.045,.049),sill)
static func es2g_roof(b:Builder,a:float,end:float,head:bool):
	var z0:float=(a+4.40 if head else a+.29)
	for j in 2:
		var f:float=0. if j==0 else .15;var t:float=.15 if j==0 else 1.
		var z:float=lerpf(z0,end,f);var zz:float=lerpf(z0,end,t)
		var rise:float=.43 if j==0 and head else .156
		for i in 36:
			var l:float=i*PI/36.;var r:float=(i+1)*PI/36.
			var p:=Vector3(1.455*cos(l),4.37+rise*sin(l),z);var q:=Vector3(1.455*cos(r),4.37+rise*sin(r),z)
			var m:=Vector3(1.455*cos(l),4.37+.156*sin(l),zz);var n:=Vector3(1.455*cos(r),4.37+.156*sin(r),zz)
			var col:=Color("#606973") if i%4!=3 else Color("#646e76")
			b.quad(p,q,n,m,col,Vector3(cos((l+r)*.5)*.24,sin((l+r)*.5),float(j==0)*.05))
	# Equipment mounts, not isolated boxes floating at y4.82 with daylight beneath.
	for lr in [-1.,1.]:
		b.cylinder(Vector3(lr*1.46,4.38,z0),Vector3(lr*1.46,4.38,end),.027,Color("#717b82"),12)
static func es2g_hvac(b:Builder,z:float,lenz:float,kind:int):
	var dark:=Color("#3a434c");var mid:=Color("#778187");var steel:=Color("#939ca0")
	var w:float=.88 if kind==1 else .79;var h:float=.39 if kind==1 else .31
	# Wedge-shaped fairings and pressed service panels; cooling grilles cut across front,
	# flanks and top. Fans are separate under their wire guards.
	for lr in [-1.,1.]:
		b.block(Vector3(lr*.59,4.47,z),Vector3(.18,.22,lenz*.88),dark)
	var ar:Array=[]
	for sec in [[-.50,.82,.16],[-.44,.98,.90],[-.36,1.,1.],[.36,1.,1.],[.44,.98,.90],[.50,.82,.16]]:
		var zz:float=z+float(sec[0])*lenz;var ww:float=w*float(sec[1]);var hi:float=4.58+h*float(sec[2])
		ar.append(chamfer_loop(zz,ww,4.53,hi,.055))
	b.loft(ar,mid)
	for s in [-1.,1.]:
		for m in (3 if kind==1 else 2):
			var count:int=(3 if kind==1 else 2)
			var section_l:float=lenz*.68/count;var zz:float=z+section_l*(m-(count-1)*.5)
			b.block(Vector3(s*(w+.003),4.59+h*.5,zz),Vector3(.022,h*.72,section_l*.94),dark)
			for k in 5:
				b.block(Vector3(s*(w+.018),4.59+h*(.21+k*.135),zz),Vector3(.04,.014,section_l*.89),steel)
			b.block(Vector3(s*(w+.014),4.564,zz),Vector3(.027,.017,section_l*.96),dark)
	var fans:int=2 if kind==1 else 1
	for j in fans:
		var zz:float=z+(j-(fans-1)*.5)*lenz*.43;var y:float=4.58+h
		var rr:float=minf(w*.57,lenz*.24)
		b.cylinder(Vector3(0,y+.004,zz),Vector3(0,y+.018,zz),rr,dark,28)
		for k in 9:
			var t:float=k*TAU/9.;var p:=Vector3(cos(t),0,sin(t));var q:=Vector3(cos(t+.55),0,sin(t+.55))
			var c:=Vector3(0,y+.022,zz)
			b.quad(c+p*.07,c+p*rr*.81,c+q*rr*.74,c+q*.10,Color("#606b70"),Vector3.UP)
		for h0 in [.45,.71,.92]:
			b.cylinder(Vector3(0,y+.027,zz),Vector3(0,y+.036,zz),rr*float(h0),steel,30,rr*float(h0)-.014)
		for k in 4:
			var u:=Vector3(cos(k*PI/4.),0,sin(k*PI/4.))*rr
			var c:=Vector3(0,y+.045,zz);b.cylinder(c-u,c+u,.009,dark,7)
static func es2g_panto(b:Builder,z:float):
	var m:=Color("#606971");var alloy:=Color("#a2aab0");var ink:=Color("#363d41")
	for lr in [-1.,1.]:
		for dz in [-.71,.71]:
			var p:=Vector3(lr*.47,4.54,z+dz)
			b.cylinder(p,p+Vector3.UP*.30,.074,ink,14)
			for k in 5:b.cylinder(p+Vector3.UP*(.023+k*.055),p+Vector3.UP*(.049+k*.055),.111,Color("#738482"),16)
		b.block(Vector3(lr*.47,4.88,z),Vector3(.10,.09,1.63),m)
	for dz in [-.71,.71]:b.block(Vector3(0,4.88,z+dz),Vector3(1.04,.09,.11),m)
	var hinge:=Vector3(0,5.63,z-1.02);var top:=Vector3(0,6.45,z+.68);var foot:=Vector3(0,4.99,z+.58)
	b.cylinder(foot+Vector3.LEFT*.51,foot+Vector3.RIGHT*.51,.081,m,20);b.cylinder(hinge+Vector3.LEFT*.47,hinge+Vector3.RIGHT*.47,.071,m,20)
	for s in [-1.,1.]:
		var f:=foot+Vector3(s*.31,0,0);var h:=hinge+Vector3(s*.39,0,0);var p:=top+Vector3(s*.26,0,0)
		b.cylinder(f,h,.052,m,14);b.cylinder(h,p,.031,alloy,14)
		b.cylinder(f+Vector3(0,.01,-.31),h+Vector3(0,.105,-.15),.021,alloy,10)
		b.cylinder(h+Vector3(0,.105,-.15),p+Vector3(0,-.04,-.22),.022,m,12)
		b.cylinder(f+Vector3(0,-.011,-.21),f+Vector3(0,.18,-.78),.065,ink,14)
		b.cylinder(f+Vector3(0,.18,-.78),h,.026,alloy,12)
		for d in [-.115,.115]:
			es2g_path(b,[top+Vector3(s*.25,0,d),top+Vector3(s*.58,.07,d),top+Vector3(s*.74,.07,d),top+Vector3(s*.85,.037,d),top+Vector3(s*1.02,-.09,d),top+Vector3(s*1.14,-.26,d+.025)],.021,alloy,10)
			b.block(top+Vector3(s*.35,.094,d),Vector3(.72,.04,.063),ink)
		b.cylinder(top+Vector3(s*.44,.040,-.165),top+Vector3(s*.44,.040,.165),.020,m,10)


static func es2g_pad(b:Builder,x:float,z:float,dir:float,rows:Array,c:Color):
	# A sequence of smoothly changing, rounded upholstery cross-sections
	# (height, halfwidth, fore/aft centre, halfdepth). Pinched rather than box seats.
	var loops:Array=[];var norms:Array=[]
	for j in rows.size():
		var p:Array=rows[j];var pts:Array=[];var nn:Array=[]
		for k in 12:
			var t:float=k*TAU/12.;var co:=cos(t);var si:=sin(t)
			var dx:float=signf(co)*pow(absf(co),.64);var dz:float=signf(si)*pow(absf(si),.72)
			pts.append(Vector3(x+dx*float(p[1]),float(p[0]),z+dir*(float(p[2])+dz*float(p[3]))))
			nn.append(Vector3(signf(co)*pow(absf(co),1.6),-.55 if j==0 else .7 if j==rows.size()-1 else 0.,dir*signf(si)*pow(absf(si),1.6)).normalized())
		loops.append(pts);norms.append(nn)
	for j in range(loops.size()-1):
		for k in 12:
			var l:int=(k+1)%12
			es2g_smooth_tri(b,loops[j][k],loops[j][l],loops[j+1][l],norms[j][k],norms[j][l],norms[j+1][l],c)
			es2g_smooth_tri(b,loops[j][k],loops[j+1][l],loops[j+1][k],norms[j][k],norms[j+1][l],norms[j+1][k],c)
	for j in [0,loops.size()-1]:
		var p:Array=rows[j];var pt:=Vector3(x,float(p[0]),z+dir*float(p[2]))
		for k in 12:b.tri(pt,loops[j][k],loops[j][(k+1)%12],c,Vector3.DOWN if j==0 else Vector3.UP)
static func es2g_bucketpoint(x:float,z:float,dir:float,p:Array,u:float,front:bool)->Vector3:
	# S-shaped seat back with waist, rounded shoulders and shallow lateral
	# bolsters on both sides of the sculpted upper backrest.
	var w:float=p[1];var v:float=p[2];var d:float=p[3]
	var a:float=pow(absf(u),2.3);var thick:float=d*sqrt(maxf(.018,1.-u*u))
	var q:float=v-.050*a+(-thick if front else thick)
	return Vector3(x+w*u,p[0],z+dir*q)
static func es2g_bucketnorm(dir:float,u:float,front:bool,k:int,n:int)->Vector3:
	return Vector3(u*.48,-.10 if k<2 else .2 if k>n-3 else 0.,dir*(-1. if front else 1.)*sqrt(maxf(.025,1.-u*u))).normalized()
static func es2g_bucketback(b:Builder,x:float,z:float,dir:float,rows:Array,c:Color):
	var n:int=rows.size()
	for front in [true,false]:
		for j in range(n-1):
			for i in 12:
				var u:float=-1.+i/6.;var v:float=-1.+(i+1)/6.
				var a0:=es2g_bucketpoint(x,z,dir,rows[j],u,front);var a1:=es2g_bucketpoint(x,z,dir,rows[j],v,front);var q0:=es2g_bucketpoint(x,z,dir,rows[j+1],u,front);var q1:=es2g_bucketpoint(x,z,dir,rows[j+1],v,front)
				var na:=es2g_bucketnorm(dir,u,front,j,n);var nb:=es2g_bucketnorm(dir,v,front,j,n);var nc:=es2g_bucketnorm(dir,v,front,j+1,n);var nd:=es2g_bucketnorm(dir,u,front,j+1,n)
				var col:Color=c.lightened(.05) if front else c.darkened(.055)
				es2g_smooth_tri(b,a0,a1,q1,na,nb,nc,col);es2g_smooth_tri(b,a0,q1,q0,na,nc,nd,col)
	for s in [-1.,1.]:
		for j in range(n-1):
			b.quad(es2g_bucketpoint(x,z,dir,rows[j],s,true),es2g_bucketpoint(x,z,dir,rows[j],s,false),es2g_bucketpoint(x,z,dir,rows[j+1],s,false),es2g_bucketpoint(x,z,dir,rows[j+1],s,true),c,Vector3(s,0,0))
	for j in [0,n-1]:
		for i in 12:
			var u:float=-1.+i/6.;var v:float=-1.+(i+1)/6.
			b.quad(es2g_bucketpoint(x,z,dir,rows[j],u,true),es2g_bucketpoint(x,z,dir,rows[j],v,true),es2g_bucketpoint(x,z,dir,rows[j],v,false),es2g_bucketpoint(x,z,dir,rows[j],u,false),c,Vector3.DOWN if j==0 else Vector3.UP)
static func es2g_salon_backpoint(x:float,z:float,dir:float,y:float,u:float,front:bool)->Vector3:
	# Thin, one-piece S-profile seats specific to the photographed saloon:
	# wide pelvis/shoulder, narrow upper edge, shaped spine, modest bolsters.
	var levels:Array=[2.15,2.25,2.38,2.51,2.65,2.78,2.88,2.97,3.015]
	var w:float=es2g_curve(levels,[.199,.220,.213,.201,.185,.179,.176,.160,.117],y)
	var back:float=es2g_curve(levels,[.163,.201,.258,.278,.265,.226,.199,.191,.190],y)
	var depth:float=es2g_curve(levels,[.032,.039,.037,.031,.029,.028,.027,.023,.013],y)
	var side:float=pow(absf(u),2.1)
	var shell:float=depth*sqrt(maxf(.012,1.-u*u))+.003
	var yy:float=y-.046*pow(absf(u),3.0)*smoothstep(2.87,3.015,y)
	return Vector3(x+w*u,yy,z+dir*(back-.034*side+(-shell if front else shell)))
static func es2g_salon_backnorm(x:float,z:float,dir:float,y:float,u:float,front:bool)->Vector3:
	var t:=es2g_salon_backpoint(x,z,dir,y,minf(1.,u+.004),front)-es2g_salon_backpoint(x,z,dir,y,maxf(-1.,u-.004),front)
	var v:=es2g_salon_backpoint(x,z,dir,minf(3.015,y+.004),u,front)-es2g_salon_backpoint(x,z,dir,maxf(2.15,y-.004),u,front)
	var n:=t.cross(v).normalized()*(-dir if front else dir)
	return n if n.length_squared()>.1 else Vector3(0.,0.,-dir if front else dir)
static func es2g_salon_seatback(b:Builder,x:float,z:float,dir:float,c:Color):
	var levels:int=12;var across:int=12
	for front in [true,false]:
		for j in levels:
			var y0:float=lerpf(2.15,3.015,j/float(levels));var y1:float=lerpf(2.15,3.015,(j+1)/float(levels))
			for k in across:
				var u:float=-1.+2.*k/across;var v:float=-1.+2.*(k+1)/across
				var p0:=es2g_salon_backpoint(x,z,dir,y0,u,front);var p1:=es2g_salon_backpoint(x,z,dir,y0,v,front)
				var q0:=es2g_salon_backpoint(x,z,dir,y1,u,front);var q1:=es2g_salon_backpoint(x,z,dir,y1,v,front)
				var n0:=es2g_salon_backnorm(x,z,dir,y0,u,front);var n1:=es2g_salon_backnorm(x,z,dir,y0,v,front);var n2:=es2g_salon_backnorm(x,z,dir,y1,v,front);var n3:=es2g_salon_backnorm(x,z,dir,y1,u,front)
				var col:Color=c.lightened(.025) if front else c.darkened(.11)
				es2g_smooth_tri(b,p0,p1,q1,n0,n1,n2,col);es2g_smooth_tri(b,p0,q1,q0,n0,n2,n3,col)
	for lr in [-1.,1.]:
		for j in levels:
			var y0:float=lerpf(2.15,3.015,j/float(levels));var y1:float=lerpf(2.15,3.015,(j+1)/float(levels))
			b.quad(es2g_salon_backpoint(x,z,dir,y0,lr,true),es2g_salon_backpoint(x,z,dir,y0,lr,false),es2g_salon_backpoint(x,z,dir,y1,lr,false),es2g_salon_backpoint(x,z,dir,y1,lr,true),c.darkened(.045),Vector3(lr,0,0))
	for y in [2.15,3.015]:
		for k in across:
			var u:float=-1.+2.*k/across;var v:float=-1.+2.*(k+1)/across
			b.quad(es2g_salon_backpoint(x,z,dir,y,u,true),es2g_salon_backpoint(x,z,dir,y,v,true),es2g_salon_backpoint(x,z,dir,y,v,false),es2g_salon_backpoint(x,z,dir,y,u,false),c,Vector3.DOWN if y<2.2 else Vector3.UP)
	# Fine fabric edge seam carried on actual seat surface (not hundreds
	# of disconnected tube segments on every one of the eighty seats).
	for lr in [-1.,1.]:
		for j in 12:
			var y0:float=lerpf(2.20,2.985,j/12.);var y1:float=lerpf(2.20,2.985,(j+1)/12.)
			var off:=Vector3(0,0,-dir*.001)
			b.quad(es2g_salon_backpoint(x,z,dir,y0,lr*.90,true)+off,es2g_salon_backpoint(x,z,dir,y0,lr*.927,true)+off,es2g_salon_backpoint(x,z,dir,y1,lr*.927,true)+off,es2g_salon_backpoint(x,z,dir,y1,lr*.90,true)+off,c.darkened(.11))
static func es2g_salon_cushionpoint(x:float,z:float,dir:float,u:float,t:float,top:bool)->Vector3:
	var w:float=es2g_curve([0.,.10,.28,.66,1.],[.172,.208,.229,.226,.195],t)
	var pz:float=lerpf(-.323,.178,t)
	var y:float=es2g_curve([0.,.1,.32,.66,1.],[2.133,2.202,2.212,2.177,2.163],t)
	y+=.026*pow(absf(u),2.4)
	if not top:y-=.041+.015*sin(PI*t)
	return Vector3(x+u*w,y,z+dir*pz)
static func es2g_salon_cushion(b:Builder,x:float,z:float,dir:float,c:Color):
	for top in [true,false]:
		for j in 8:
			var t:float=j/8.;var v:float=(j+1)/8.
			for k in 10:
				var a:float=-1.+k/5.;var d:float=-1.+(k+1)/5.
				var p:=es2g_salon_cushionpoint(x,z,dir,a,t,top);var q:=es2g_salon_cushionpoint(x,z,dir,d,t,top);var r:=es2g_salon_cushionpoint(x,z,dir,d,v,top);var h:=es2g_salon_cushionpoint(x,z,dir,a,v,top)
				b.quad(p,q,r,h,c if top else c.darkened(.18),Vector3((a+d)*.11,.94 if top else -.94,-dir*.04).normalized())
	for lr in [-1.,1.]:
		for j in 8:
			var t:float=j/8.;var v:float=(j+1)/8.
			b.quad(es2g_salon_cushionpoint(x,z,dir,lr,t,true),es2g_salon_cushionpoint(x,z,dir,lr,v,true),es2g_salon_cushionpoint(x,z,dir,lr,v,false),es2g_salon_cushionpoint(x,z,dir,lr,t,false),c.darkened(.06))
	for t in [0.,1.]:
		for k in 10:
			var u:float=-1.+k/5.;var v:float=-1.+(k+1)/5.
			b.quad(es2g_salon_cushionpoint(x,z,dir,u,t,true),es2g_salon_cushionpoint(x,z,dir,v,t,true),es2g_salon_cushionpoint(x,z,dir,v,t,false),es2g_salon_cushionpoint(x,z,dir,u,t,false),c)
static func es2g_seat(b:Builder,x:float,z:float,dir:float,col:Color,accessible:bool):
	var key:="es2g_chair_green_template" if accessible else "es2g_chair_blue_template"
	if not saved.has(key):
		var template:=Builder.new()
		es2g_seat_local(template,0.,0.,1.,col,accessible)
		saved[key]={"vertices":template.vertices,"normals":template.normals,"colors":template.colors}
	var t:Dictionary=saved[key];var pose:=Transform3D(Basis(Vector3.UP,PI if dir<0. else 0.),Vector3(x,0,z))
	# Templates are rigidly transformed; no recomputation of the expensive
	# curved spline normals for every seat, no changed walkable positions.
	b.vertices.append_array(pose*t.vertices)
	for n in t.normals:b.normals.append(pose.basis*n)
	b.colors.append_array(t.colors)
static func es2g_seat_local(b:Builder,x:float,z:float,dir:float,col:Color,accessible:bool):
	es2g_salon_seatback(b,x,z,dir,col)
	es2g_salon_cushion(b,x,z,dir,col)
	# Thin, galvanised steel floor bracket and support under the seat pad.
	# Every chair has an actual under-seat rail and floor contact.
	var base:=Color("#788386");var floor:=Vector3(x,1.773,z+dir*.060);var pt:=Vector3(x,2.071,z+dir*.088)
	beveled(b,floor,Vector3(.123,.025,.165),.008,Color("#687376"))
	beveled(b,(floor+pt)*.5,Vector3(.055,.277,.076),.014,base)
	b.cylinder(pt+Vector3(0,0,dir*.15),pt-Vector3(0,0,dir*.18),.034,base,12)
	for k in [-.142,.142]:
		b.cylinder(pt+Vector3(k,.041,-dir*.17),pt+Vector3(k,.041,dir*.13),.017,Color("#586367"),10)
	for side in [-1.,1.]:
		# Lightweight swept metallic arm as in the actual blue seats; a
		# tiny protective insert at the front rather than a chunky pad.
		var pts:Array=[Vector3(x+side*.210,2.237,z+dir*.192),Vector3(x+side*.215,2.282,z+dir*.112),Vector3(x+side*.215,2.331,z-dir*.025),Vector3(x+side*.215,2.345,z-dir*.107)]
		es2g_path(b,pts,.014,Color("#afb9b9"),10)
		b.cylinder(pts[-1],pts[-1]-Vector3(0,0,dir*.054),.016,Color("#7f908f"),12)
	if accessible:b.block(Vector3(x,2.905,z+dir*.233),Vector3(.086,.048,.009),Color("#dce4db"))
static func es2g_exit_sign(b:Builder,x:float,y:float,z:float,lr:float):
	# Plain original pictogram, no proprietary train UI/artwork.
	var p:=Vector3(x,y,z);var white:=Color("#eaf1e9")
	b.block(p,Vector3(.33,.077,.021),Color("#278a5e"))
	var zz:float=z+.014*lr
	b.quad(Vector3(x-.126,y-.007,zz),Vector3(x+.022,y-.007,zz),Vector3(x+.022,y+.010,zz),Vector3(x-.126,y+.010,zz),white)
	b.tri(Vector3(x+.022,y-.025,zz),Vector3(x+.065,y+.001,zz),Vector3(x+.022,y+.026,zz),white)
	b.block(Vector3(x+.104,y,zz),Vector3(.034,.051,.003),white)
static func es2g_waste_module(b:Builder,x:float,z:float,s:float):
	# Small off-white tilted waste bin, physically mounted to the vestibule
	# partition; aperture, black bag lip and folded cover are separate.
	var body:=Color("#e1e4df");var dark:=Color("#414a4d")
	beveled(b,Vector3(x,2.032,z),Vector3(.420,.482,.328),.052,body)
	var p:=Vector3(x,2.283,z)
	beveled(b,p,Vector3(.464,.046,.362),.034,dark)
	var loops:Array=[]
	for d in [-.17,-.118,.118,.17]:
		var y:float=2.303+.076*clampf((d*s+.17)/.34,0.,1.)
		loops.append(chamfer_loop(z+d,.224,y,y+.040,.012))
	for a0 in loops:
		for q in a0.size():a0[q].x+=x
	b.loft(loops,body)
	b.block(Vector3(x,2.367,z-.046*s),Vector3(.243,.016,.047),Color("#778087"))
static func es2g_partition(b:Builder,g:Builder,s:float,z:float):
	var panel:=Color("#e4e6e2");var alu:=Color("#aeb6b8");var ink:=Color("#525e61")
	var x0:float=s*1.014;var x1:float=s*1.591;var cx:float=(x0+x1)*.5
	beveled(b,Vector3(cx,2.021,z),Vector3(.576,.486,.061),.037,panel)
	beveled(b,Vector3(cx,2.288,z),Vector3(.592,.061,.084),.024,alu)
	g.quad(Vector3(x0,2.316,z),Vector3(x1,2.316,z),Vector3(x1,3.865,z),Vector3(x0,3.865,z),Color(.32,.43,.42,.18))
	# Slim perimeter window gasket with wider vertical mounting profiles at
	# the edge. Transparent pane remains a genuine separate surface.
	for x in [x0,x1]:
		b.cylinder(Vector3(x,2.30,z),Vector3(x,3.866,z),.019,ink,14)
		b.cylinder(Vector3(x,1.77,z),Vector3(x,3.91,z),.029,alu,14)
	for y in [2.31,3.866]:b.cylinder(Vector3(x0,y,z),Vector3(x1,y,z),.023,alu,12)
	for s0 in [-1.,1.]:
		b.block(Vector3(x0,3.51,z+s0*.030),Vector3(.077,.125,.049),alu)
		b.block(Vector3(x0,2.07,z+s0*.030),Vector3(.077,.105,.049),alu)
	es2g_exit_sign(b,cx,3.49,z,1.);es2g_exit_sign(b,cx,3.49,z,-1.)
static func es2g_interior(b:Builder,g:Builder,a:float,end:float,head:bool,doors:Array):
	var start:float=a+(5.42 if head else .38)
	var linen:=Color("#e5e8e4");var shielding:=Color("#c1c6c5");var pewter:=Color("#a5adb0");var cobalt:=Color("#2256aa");var green:=Color("#229579")
	# Preserve the exact diagram-derived seating layout and door spacing.
	var layout:Array=[]
	if head:
		for spec in [[1031,0,2,-1.],[984,2,2,-1.],[938,2,2,-1.],[777,2,2,1.],[730,2,3,1.],[684,2,3,1.],[637,2,3,1.],[589,2,3,1.],[254,2,2,-1.],[207,3,2,-1.],[161,3,2,-1.],[114,3,2,-1.],[68,2,2,-1.]]:
			layout.append([(1298.-float(spec[0]))/48.94,spec[1],spec[2],spec[3]])
	else:
		var pixels:Array=[65,115,169,223,275,444,496,549,603,656,687,740,793,845,898,1065,1116,1169,1223,1275]
		for k in pixels.size():layout.append([(float(pixels[k])-16.)/52.9,2,2,-1. if k<5 or k>=10 and k<15 else 1.])
	for spec in layout:
		var z:float=a+float(spec[0]);var d:float=spec[3]
		if z>end-.29:continue
		for s in [-1.,1.]:
			var n:int=spec[1] if s<0. else spec[2]
			for i in n:es2g_seat(b,s*(1.34-.50*i),z,d,cobalt,false)
			if n>0:
				b.cylinder(Vector3(s*1.40,2.071,z+float(d)*.055),Vector3(s*(1.34-.50*(n-1)-.13),2.071,z+float(d)*.055),.026,pewter,12)
	if head:
		for zz in [16.32,18.03]:
			for x in [-1.34,-.813]:es2g_seat(b,x,a+zz,-1. if zz<17.5 else 1.,green,true)
		var cen:=Vector3(.977,2.775,a+16.47)
		beveled(b,cen,Vector3(1.25,2.03,2.26),.23,linen)
		b.block(cen+Vector3(-.635,0,.03),Vector3(.023,1.88,.88),Color("#aeb6b7"))
		b.cylinder(cen+Vector3(-.67,-.05,-.27),cen+Vector3(-.67,.08,-.27),.017,STEEL,10)
	# The actual vestibule-to-saloon ceiling has broad pale central
	# perforated service panels and two slender parallel luminous diffusers.
	var curve:Array=[Vector2(0.,4.131),Vector2(.44,4.131),Vector2(.70,4.125),Vector2(.89,4.095),Vector2(1.05,4.052),Vector2(1.28,3.995),Vector2(1.46,3.932),Vector2(1.60,3.826)]
	for s in [-1.,1.]:
		for i in range(curve.size()-1):
			var p:Vector2=curve[i];var q:Vector2=curve[i+1]
			var n:=Vector3(-s*(p.y-q.y),-(q.x-p.x),0.).normalized()
			b.quad(Vector3(s*p.x,p.y,start),Vector3(s*q.x,q.y,start),Vector3(s*q.x,q.y,end),Vector3(s*p.x,p.y,end),linen,n)
		# Continuous narrow diffuser with actual extruded housing, silver edge
		# and fitting breaks at module seams. Light output is a later stage.
		b.block(Vector3(s*.808,4.092,(start+end)*.5),Vector3(.134,.030,end-start),Color("#aeb8b8"))
		b.block(Vector3(s*.808,4.072,(start+end)*.5),Vector3(.103,.016,end-start-.065),Color("#fffdf3"))
		for dx in [-.067,.067]:
			b.cylinder(Vector3(s*.808+dx,4.078,start),Vector3(s*.808+dx,4.078,end),.006,Color("#859293"),8)
		# Longitudinal shallow parcel shelf, with polished front hand rail,
		# aluminium mounting braces and actual narrow slatted tray.
		b.cylinder(Vector3(s*1.045,3.746,start),Vector3(s*1.045,3.746,end-.10),.026,Color("#b7c1bf"),14)
		b.cylinder(Vector3(s*1.558,3.767,start),Vector3(s*1.558,3.767,end-.10),.018,pewter,12)
		for dx in [1.124,1.215,1.30,1.389,1.478]:
			b.block(Vector3(s*dx,3.753,(start+end)*.5),Vector3(.061,.025,end-start-.12),Color("#d5d9d4"))
		var z0:float=start+.22
		while z0<end-.25:
			es2g_path(b,[Vector3(s*1.61,3.89,z0),Vector3(s*1.42,3.755,z0),Vector3(s*1.045,3.744,z0)],.020,pewter,10)
			b.block(Vector3(s*1.335,3.758,z0),Vector3(.518,.027,.052),Color("#abb5b5"));z0+=1.36
		b.block(Vector3(s*1.595,3.84,(start+end)*.5),Vector3(.033,.077,end-start),Color("#b6c1bd"))
		for d in doors:
			# Actual vestibule floor plate, weather strip and door handholds
			# with no crossbeam or seat crossing the walkable door volume.
			b.block(Vector3(s*1.20,1.761,d),Vector3(.55,.008,1.32),Color("#a4adae"))
			for j in 10:b.block(Vector3(s*1.38,1.767,float(d)-.577+j*.122),Vector3(.25,.004,.014),Color("#879291"))
			for u in [-1.,1.]:
				var z:float=float(d)+u*.99
				es2g_partition(b,g,s,z)
				var v:=Vector3(s*1.55,2.36,z-u*.11)
				es2g_path(b,[v,v+Vector3(0,.12,-u*.08),v+Vector3(0,.43,-u*.08),v+Vector3(0,.51,0.)],.020,Color("#a6b0b1"),12)
			# Emergency release housing and red sealed lever on interior
			# door jamb, beside rather than across the movable leaves.
			for u in [-1.,1.]:
				var h:=Vector3(s*1.575,2.88,float(d)+u*.84)
				beveled(b,h,Vector3(.057,.196,.091),.012,Color("#d8dedb"))
				b.block(h+Vector3(-s*.033,.02,0),Vector3(.017,.099,.063),Color("#c44441"))
	# Reference photograph shows a single small DARK display below the
	# ceiling, not the web page's enormous white plan overlay.
	if not doors.is_empty():
		var z:float=float(doors[0])+1.11
		beveled(b,Vector3(0,3.959,z),Vector3(.667,.197,.082),.026,Color("#bdc6c4"))
		b.block(Vector3(0,3.947,z-.046),Vector3(.590,.135,.021),Color("#1c292f"))
		for k in 10:b.block(Vector3(-.231+k*.052,3.948,z-.060),Vector3(.026,.023,.007),Color("#b2ccba"))
	for d in doors:
		# The bins are beside the glass barriers and leave the entire centre
		# passage accessible. Alternate location never covers a door opening.
		es2g_waste_module(b,-1.27,float(d)+1.15,1.)
	# Segmented central air distribution strip, with rows of tiny real
	# slots in the surface rather than a bulky suspended block.
	var pz:float=start+.22
	while pz<end-.30:
		var ln:float=minf(1.24,end-pz-.10)
		b.block(Vector3(0,4.112,pz),Vector3(.527,.021,ln),Color("#d2d6d2"))
		for j in 12:
			var zz:float=pz-ln*.452+j*ln*.078
			for dx in [-.106,.106]:
				b.block(Vector3(dx,4.099,zz),Vector3(.138,.003,.012),Color("#a4adab"))
		pz+=1.41
	if head:
		for s in [-1.,1.]:beveled(b,Vector3(s*1.18,2.76,a+5.33),Vector3(.99,1.99,.11),.045,linen)
		b.block(Vector3(0,3.91,a+5.33),Vector3(3.21,.32,.11),linen)
static func es2g_driver_seat(b:Builder,x:float,a:float):
	# A broad grey/blue driver's adjustable chair with thick seat base and
	# ergonomic backrest; distinct from the passenger seating moulds.
	var z:float=a+3.74;var grey:=Color("#78858c");var blue:=Color("#376e9a")
	b.cylinder(Vector3(x,1.762,z),Vector3(x,1.951,z),.154,Color("#3c474c"),20)
	b.cylinder(Vector3(x,1.952,z),Vector3(x,2.097,z),.094,Color("#849092"),18)
	beveled(b,Vector3(x,2.097,z),Vector3(.49,.066,.45),.026,Color("#3e484e"))
	es2g_pad(b,x,z,1.,[[2.117,.236,-.041,.214],[2.149,.264,-.041,.266],[2.205,.265,-.068,.280],[2.236,.238,-.053,.258]],blue)
	es2g_pad(b,x,z,1.,[[2.233,.169,-.052,.237],[2.254,.202,-.063,.237],[2.266,.179,-.063,.208]],grey)
	es2g_bucketback(b,x,z,1.,[[2.227,.24,.135,.070],[2.327,.267,.158,.085],[2.49,.258,.224,.081],[2.68,.243,.258,.069],[2.837,.225,.272,.058],[2.93,.185,.273,.047]],grey)
	for lr in [-1.,1.]:
		es2g_pad(b,x+lr*.229,z,1.,[[2.28,.032,.136,.047],[2.40,.045,.190,.065],[2.59,.040,.23,.059],[2.79,.038,.259,.041],[2.88,.025,.270,.026]],blue)
		es2g_path(b,[Vector3(x+lr*.259,2.40,z+.16),Vector3(x+lr*.284,2.48,z+.13),Vector3(x+lr*.284,2.48,z-.12)],.024,STEEL,10)
		beveled(b,Vector3(x+lr*.284,2.495,z-.02),Vector3(.084,.066,.315),.022,Color("#424b4d"))
	beveled(b,Vector3(x,3.018,z+.29),Vector3(.36,.20,.153),.064,Color("#626d75"))
static func es2g_inside_frame(b:Builder,a:float):
	# Interior-only moulded windshield pillar. The previous fixed angle
	# lining missed the narrowing upper glass by a few centimetres; its
	# exterior red strip was visible inside. Follow EXACT glass boundary.
	var yy:Array=[2.74,2.85,3.36,3.94,4.36,4.60,4.67]
	var aa:Array=[.84,.875,.861,.814,.783,.73,.697]
	for lr in [-1.,1.]:
		for i in 35:
			var h0:float=lerpf(2.80,4.31,i/35.);var h1:float=lerpf(2.80,4.31,(i+1)/35.)
			var t0:float=es2g_curve(yy,aa,h0);var t1:float=es2g_curve(yy,aa,h1)
			es2g_surf(b,a,h0,h1,lr*(t0-.019),lr*(t0+.030),lr*(t1-.019),lr*(t1+.030),4,Color("#4f595e"),-.087)
			es2g_surf(b,a,h0,h1,lr*(t0+.030),lr*1.745,lr*(t1+.030),lr*1.745,18,Color("#c1c8cc"),-.088)
		es2g_surf(b,a,1.74,2.80,lr*.865,lr*1.745,lr*.865,lr*1.745,16,Color("#b2bec2"),-.088)
		es2g_surf(b,a,1.74,2.18,lr*1.745,lr*2.319,lr*1.745,lr*2.319,12,Color("#b2bec2"),-.090)
		# Side window and lower armrest return: use the same curving angular
		# aperture as the head shell. No red backfaces or cardboard cut edges.
		for rows in [[2.18,3.07],[3.07,3.79],[3.79,4.37]]:
			var lo:float=rows[0];var hi:float=rows[1]
			var m:int=ceili((hi-lo)/.043)
			for k in m:
				var h0:float=lerpf(lo,hi,k/float(m));var h1:float=lerpf(lo,hi,(k+1)/float(m))
				if lo<3.0 or lo>3.1:
					es2g_surf(b,a,h0,h1,lr*1.745,lr*2.319,lr*1.745,lr*2.319,12,Color("#c1c8cc"),-.090)
				else:
					var f0:float=sqrt(maxf(0.,1.-pow(clampf((h0-3.385)/.44,-1.,1.),8.)))
					var f1:float=sqrt(maxf(0.,1.-pow(clampf((h1-3.385)/.44,-1.,1.),8.)))
					var ll:float=2.057-.180*f0;var rr:float=2.057+.180*f0
					var l1:float=2.057-.180*f1;var r1:float=2.057+.180*f1
					es2g_surf(b,a,h0,h1,lr*1.745,lr*(ll-.02),lr*1.745,lr*(l1-.02),8,Color("#c1c8cc"),-.091)
					es2g_surf(b,a,h0,h1,lr*(rr+.02),lr*2.319,lr*(r1+.02),lr*2.319,8,Color("#c1c8cc"),-.091)
					es2g_surf(b,a,h0,h1,lr*(ll-.025),lr*(ll+.007),lr*(l1-.025),lr*(l1+.007),3,Color("#566368"),-.093)
					es2g_surf(b,a,h0,h1,lr*(rr-.007),lr*(rr+.025),lr*(r1-.007),lr*(r1+.025),3,Color("#566368"),-.093)
static func es2g_inner_roof(b:Builder,a:float):
	# Interior trim is offset from the same shaped crest and head shell.
	# It hides the exterior red crown without filling any windscreen aperture.
	var linen:=Color("#c6cdcf")
	for lr in [-1.,1.]:
		for j in 15:
			var y0:float=lerpf(4.31,4.90,j/15.)
			var y1:float=lerpf(4.31,4.90,(j+1)/15.)
			es2g_surf(b,a,y0,y1,0.,lr*2.319,0.,lr*2.319,48,linen,-.110)
		for j in 18:
			var u:float=j/18.
			var v:float=(j+1)/18.
			for i in 32:
				var p:float=PI*.5*i/32.
				var q:float=PI*.5*(i+1)/32.
				var na:=es2g_crest_normal(a,lr,p,u)
				var nb:=es2g_crest_normal(a,lr,q,u)
				var nc:=es2g_crest_normal(a,lr,q,v)
				var nd:=es2g_crest_normal(a,lr,p,v)
				var pa:=es2g_crest_pos(a,lr,p,u)-na*.110
				var pb:=es2g_crest_pos(a,lr,q,u)-nb*.110
				var pc:=es2g_crest_pos(a,lr,q,v)-nc*.110
				var pd:=es2g_crest_pos(a,lr,p,v)-nd*.110
				es2g_smooth_tri(b,pa,pb,pc,-na,-nb,-nc,linen)
				es2g_smooth_tri(b,pa,pc,pd,-na,-nc,-nd,linen)
static func es2g_cab(b:Builder,a:float):
	# Interior floor insert behind the sculpted nose; the ordinary rectangular
	# body floor starts at +2.96 m so neither this insert nor its edges can
	# protrude through the narrow front coupling hatch.
	b.block(Vector3(0,1.730,a+2.4275),Vector3(3.12,.056,1.075),Color("#929d9e"))
	es2g_inside_frame(b,a)
	es2g_inner_roof(b,a)
	es2g_control_console(b,a)
	for x in [-.67,.67]:es2g_driver_seat(b,x,a)
	for s in [-1.,1.]:
		beveled(b,Vector3(s*1.11,2.74,a+4.32),Vector3(1.01,2.10,.12),.040,Color("#b5bfc3"))
		b.block(Vector3(s*1.46,2.21,a+3.82),Vector3(.13,.25,.56),Color("#a8b2b5"))
	b.block(Vector3(0,3.93,a+4.32),Vector3(3.11,.32,.13),Color("#b5bfc3"))

static func es2g_wheel(b:Builder,lr:float,zz:float):
	var ox:float=.76*lr;var y:=RAIL_Y+.460
	# Turned wheel section: flange, tyre conicity, dished wheelplate, hub and bearing boss.
	var vp:Array=[[-.095,.481],[-.077,.484],[-.058,.465],[.060,.456],[.079,.440],[.080,.399],[.044,.383],[.010,.267],[.065,.149],[.118,.128],[.124,.083]]
	for j in range(vp.size()-1):
		var va:Array=vp[j];var vb:Array=vp[j+1]
		for k in 40:
			var t:float=k*TAU/40.;var u:float=(k+1)*TAU/40.
			var p:=Vector3(ox+lr*float(va[0]),y+float(va[1])*cos(t),zz+float(va[1])*sin(t))
			var q:=Vector3(ox+lr*float(va[0]),y+float(va[1])*cos(u),zz+float(va[1])*sin(u))
			var m:=Vector3(ox+lr*float(vb[0]),y+float(vb[1])*cos(t),zz+float(vb[1])*sin(t))
			var n:=Vector3(ox+lr*float(vb[0]),y+float(vb[1])*cos(u),zz+float(vb[1])*sin(u))
			var col:Color=Color("#778285") if j in [1,2,3] else Color("#4b5458") if j>6 else Color("#373d40")
			var dr:float=float(va[1])-float(vb[1]);var dx:float=float(vb[0])-float(va[0])
			var n0:=Vector3(lr*dr,dx*cos(t),dx*sin(t)).normalized();var n1:=Vector3(lr*dr,dx*cos(u),dx*sin(u)).normalized()
			es2g_smooth_tri(b,p,q,n,n0,n1,n1,col);es2g_smooth_tri(b,p,n,m,n0,n1,n0,col)
static func es2g_detailed_bogie(articulated:bool=false)->ArrayMesh:
	var key:="bogie_emu" + ("_frame" if articulated else "")
	if saved.has(key):return saved[key]
	var b:=Builder.new();var y:float=RAIL_Y+.46;var frame:=Color("#485256");var mach:=Color("#788186")
	for zz in [-1.25,1.25]:
		var rotor:=Builder.new();var mark:=b.vertices.size()
		b.cylinder(Vector3(-1.04,y,zz),Vector3(1.04,y,zz),.083,frame,18)
		if articulated:rotor.cut_from(b,mark,Vector3(0,y,zz))
		beveled(b,Vector3(.17,y+.113,zz*.74),Vector3(.65,.40,.52),.073,frame)
		for lr in [-1.,1.]:
			mark=b.vertices.size()
			es2g_wheel(b,lr,zz)
			b.cylinder(Vector3(lr*.47,y,zz),Vector3(lr*.54,y,zz),.30,mach,26,.17)
			b.cylinder(Vector3(lr*.49,y,zz),Vector3(lr*.52,y,zz),.295,frame,26,.19)
			if articulated:rotor.cut_from(b,mark,Vector3(0,y,zz))
			beveled(b,Vector3(lr*.981,y+.015,zz),Vector3(.234,.292,.35),.069,frame)
			b.cylinder(Vector3(lr*1.08,y+.03,zz),Vector3(lr*1.123,y+.03,zz),.107,mach,18)
			for k in 4:
				var t:float=PI*.25+k*PI*.5;var p:=Vector3(lr*1.125,y+.03+.080*cos(t),zz+.080*sin(t))
				b.cylinder(p,p+Vector3(lr*.014,0,0),.015,frame,6)
			var pos:=Vector3(lr*.96,y+.05,zz*.78)
			b.cylinder(pos,pos+Vector3.UP*.39,.062,RUBBER,12)
			# Actual helical steel spring, not a row of unrelated toruses.
			var pts:Array=[]
			for k in 36:
				var t:float=k/35.;var angle:float=t*TAU*4.25
				pts.append(pos+Vector3(cos(angle)*.095,t*.34,sin(angle)*.095))
			es2g_path(b,pts,.017,Color("#727b7a"),6)
			var p0:=Vector3(lr*.91,y+.08,zz+.12);var p1:=Vector3(lr*.89,y+.53,zz+.39)
			b.cylinder(p0,p0.lerp(p1,.55),.044,mach,12);b.cylinder(p0.lerp(p1,.53),p1,.061,frame,12)
		if articulated and zz==-1.25:saved[key+"_axle"]=rotor.finalize(key+"_axle")
	for s in [-1.,1.]:
		# Cast side member arches over the axle boxes and is slightly waisted at centre.
		var profile:Array=[[-1.85,.99],[-1.54,1.16],[-1.13,1.23],[-.68,1.23],[-.39,1.13],[.39,1.13],[.68,1.23],[1.13,1.23],[1.54,1.16],[1.85,.99],[1.79,.88],[1.19,.96],[.82,.94],[.50,.88],[-.50,.88],[-.82,.94],[-1.19,.96],[-1.79,.88]]
		var poly:=PackedVector2Array()
		for q in profile:poly.append(Vector2(q[0],q[1]))
		var tr:=Geometry2D.triangulate_polygon(poly)
		for j in range(0,tr.size(),3):
			var t:Array=[]
			for k in 3:t.append(Vector3(s*1.008,poly[tr[j+k]].y,poly[tr[j+k]].x))
			b.tri(t[0],t[1],t[2],frame,Vector3(s,0,0))
		for j in poly.size():
			var p:Vector2=poly[j];var q:Vector2=poly[(j+1)%poly.size()]
			b.quad(Vector3(s*.82,p.y,p.x),Vector3(s*1.008,p.y,p.x),Vector3(s*1.008,q.y,q.x),Vector3(s*.82,q.y,q.x),frame)
		# Secondary rolling-lobe air springs and retaining collar.
		for j in 4:
			var yy:float=1.19+j*.046;var rr:float=.237+.027*sin((j+.5)*PI/4.)
			b.cylinder(Vector3(s*.89,yy,0),Vector3(s*.89,yy+.046,0),rr,RUBBER,24)
		b.cylinder(Vector3(s*.89,1.376,0),Vector3(s*.89,1.410,0),.27,mach,24)
	for zz in [-.47,.47]:beveled(b,Vector3(0,1.03,zz),Vector3(1.86,.24,.21),.06,frame)
	var m:=b.finalize(key);saved[key]=m;return m
static func door_leaf()->Dictionary:
	var key:="leaf"
	if saved.has(key):return saved[key]
	var b:=Builder.new();var g:=Builder.new()
	for s in [-1,1]:
		window(b,g,s,.056,-.359,.359,-1.035,1.035,-.51,.865,Color("#ce2934") if s>0 else Color("#d5d9d9"),.535)
		for zz in [-.352,.352]:b.block(Vector3(s*.058,0,zz),Vector3(.024,2.073,.016),Color("#353c3e"))
		for j in 3:
			b.block(Vector3(s*.061,-.900+j*.020,0),Vector3(.010,.006,.63),Color("#ae3c40") if s>0 else Color("#adb8bd"))
		var p:=Vector3(s*.066,-.13,.221)
		b.cylinder(p,p+Vector3(s*.023,0,0),.040,Color("#40494a"),16)
		b.cylinder(p+Vector3(s*.024,0,0),p+Vector3(s*.031,0,0),.029,Color("#84a393"),16)
	b.block(Vector3(0,-1.025,0),Vector3(.115,.05,.721),Color("#555d60"))
	var d={"mesh":b.finalize(key),"glass":g.finalize(key+"_glass",true)};es2g_frame_glass(d.glass);saved[key]=d;return d
static func es2g_poly_patch(b:Builder,poly:Array,col:Color,n:Vector3):
	for k in range(1,poly.size()-1):b.tri(poly[0],poly[k],poly[k+1],col,n)
static func es2g_panel_surfacing(b:Builder,doors:Array,glass:bool=false):
	# A paint partition in the actual body polygons. Cut the side triangles
	# once, form them into the extruded body cross-section afterwards, and
	# NEVER deposit a second layer at the same depth.
	var c:=Builder.new()
	var vertical:Array=[1.11,1.52,1.58,1.69,1.76,1.87,1.99,2.13,2.24,2.40,2.58,2.72,2.86,3.02,3.23,3.45,3.61,3.75,3.88,3.99,4.11,4.22,4.29,4.37,4.42]
	for i in range(0,b.vertices.size(),3):
		var p:Vector3=b.vertices[i];var q:Vector3=b.vertices[i+1];var r:Vector3=b.vertices[i+2]
		var col:Color=b.colors[i];var n:Vector3=b.normals[i]
		var planar:bool=absf(p.x-q.x)<.001 and absf(p.x-r.x)<.001 and absf(n.x)>.90
		if not planar or absf(p.x)<1.55:
			c.vertices.append_array([p,q,r]);c.normals.append_array([n,b.normals[i+1],b.normals[i+2]]);c.colors.append_array([col,b.colors[i+1],b.colors[i+2]]);continue
		if glass:col=Color(.095,.145,.176,.68)
		var lo:float=minf(p.y,minf(q.y,r.y));var hi:float=maxf(p.y,maxf(q.y,r.y))
		if hi-lo<.001:
			es2g_poly_patch(c,[p,q,r],col,n);continue
		for j in range(vertical.size()-1):
			var y0:float=vertical[j];var y1:float=vertical[j+1]
			if y1<lo or y0>hi:continue
			var tri:Array=clip_poly([p,q,r],func(v:Vector3)->float:return v.y-y0)
			tri=clip_poly(tri,func(v:Vector3)->float:return y1-v.y)
			if tri.size()<3:continue
			if col!=SILVER or glass or absf(absf(p.x)-1.74)>.002:
				es2g_poly_patch(c,tri,col,n);continue
			# Sweeping asymmetric diagonal bands. Outer flare starts above
			# the adjacent window and finishes low behind the doorway.
			var f0:float=smoothstep(1.81,4.37,y0);var f1:float=smoothstep(1.81,4.37,y1)
			var remainder:Array=tri
			for d in doors:
				var ll:float=d-.78-1.42*f0;var l1:float=d-.78-1.42*f1
				var rr:float=d+.78+1.42*(1.-f0);var r1:float=d+.78+1.42*(1.-f1)
				var left:=func(v:Vector3)->float:return v.z-lerpf(ll,l1,(v.y-y0)/(y1-y0))
				var right:=func(v:Vector3)->float:return v.z-lerpf(rr,r1,(v.y-y0)/(y1-y0))
				var silver:=clip_poly(remainder,func(v:Vector3)->float:return -left.call(v))
				var rest:=clip_poly(remainder,left)
				var ribbon:=clip_poly(rest,func(v:Vector3)->float:return -right.call(v))
				remainder=clip_poly(rest,right)
				es2g_poly_patch(c,silver,col,n);es2g_poly_patch(c,ribbon,Color("#c6202b"),n)
			es2g_poly_patch(c,remainder,col,n)
	b.vertices=c.vertices;b.colors=c.colors;b.normals=c.normals
static func es2g_lining_reveal(b:Builder,s:int,z0:float,z1:float,lo:float,hi:float,w:float):
	var center:float=(z0+z1)*.5;var y:float=(lo+hi)*.5
	var outer:Array=roundrect(center,y,w+.004,hi-lo+.004,.12)
	var inner:Array=roundrect(center,y,w-.085,hi-lo-.085,.087)
	for i in outer.size():
		var j:int=(i+1)%outer.size();var p:Vector2=outer[i];var q:Vector2=outer[j];var v:Vector2=inner[j];var u:Vector2=inner[i]
		b.quad(Vector3(s*(es2g_side_w(p.y)-.119),p.y,p.x),Vector3(s*(es2g_side_w(q.y)-.119),q.y,q.x),Vector3(s*(es2g_side_w(v.y)-.069),v.y,v.x),Vector3(s*(es2g_side_w(u.y)-.069),u.y,u.x),Color("#e0e4e0"),Vector3(-s,0,0))
	beveled(b,Vector3(s*(es2g_side_w(lo)-.152),lo-.016,center),Vector3(.158,.033,w-.018),.012,Color("#b8c2c2"))
static func emu_car(axis_len:float,head:bool,panto:bool)->Dictionary:
	var key:="ES2G_head" if head else "ES2G_panto" if panto else "ES2G_middle"
	if saved.has(key):return saved[key]
	var a:float=-axis_len*.5;var end:float=-a-.30;var start:float=a+4.40 if head else a+.29
	var b:=Builder.new();var g:=Builder.new();var inside:=Builder.new()
	var doors:Array=[a+9.03,a+19.62] if head else [a+6.55,a+18.22]
	for s in [-1,1]:
		var begin:float=start
		if head:
			window(b,g,s,1.74,start,a+5.52,1.52,4.37,2.89,3.83,Color("#c6202b"),.482)
			for edge in [start+.041,a+5.471]:side_quad(b,s,1.747,edge-.009,edge+.009,1.81,3.98,Color("#7e363e"))
			side_quad(b,s,1.747,start+.032,a+5.475,1.805,1.826,Color("#7e363e"))
			b.block(Vector3(s*1.750,2.75,a+5.385),Vector3(.047,.094,.026),ALLOY)
			begin=a+5.52
		# Count unequal window bays between vestibules, not windows stamped on doors.
		var segs:Array=[[begin,doors[0]-.826,1 if head else 2],[doors[0]+.826,doors[1]-.826,4],[doors[1]+.826,end,2]]
		for it in segs:
			var lo:float=it[0];var hi:float=it[1];var count:int=it[2]
			for j in count:
				var z0:float=lerpf(lo,hi,j/float(count));var z1:float=lerpf(lo,hi,(j+1)/float(count))
				window(b,g,s,1.74,z0,z1,1.52,4.37,2.59,3.70,SILVER,(z1-z0)*.88)
				es2g_lining_reveal(inside,s,z0,z1,2.59,3.70,(z1-z0)*.88)
				side_quad(b,s,1.744,z0,z1,1.52,1.755,Color("#484f52"))
				side_quad(b,s,1.744,z0,z1,1.756,1.812,Color("#c13338"))
				side_quad(b,s,1.743,z0,z1,4.257,4.275,Color("#a1abaf"))
		for dz in doors:
			side_quad(b,s,1.74,dz-.826,dz+.826,1.52,1.76,DARK)
			side_quad(b,s,1.74,dz-.826,dz+.826,3.85,4.37,Color("#c6202b"))
			side_quad(b,s,1.74,dz-.826,dz-.731,1.76,3.85,Color("#c6202b"))
			side_quad(b,s,1.74,dz+.731,dz+.826,1.76,3.85,Color("#c6202b"))
			for m in [-1.,1.]:b.block(Vector3(s*1.704,2.807,dz+m*.741),Vector3(.14,2.10,.026),RUBBER)
			b.block(Vector3(s*1.63,1.732,dz),Vector3(.32,.048,1.49),ALLOY)
	# Inside liner follows every shell aperture, including continuous lower
	# wall from the window sill down to the interior floor. Clip triangles
	# geometrically at the floor rather than skipping any whole panel whose
	# first vertex was below deck (which exposed the exterior red skin).
	var liner:=Builder.new()
	for i in range(0,b.vertices.size(),3):
		var p:Vector3=b.vertices[i];var q:Vector3=b.vertices[i+1];var r:Vector3=b.vertices[i+2];var n:Vector3=b.normals[i]
		var side:float=signf(p.x)
		if side==0. or absf(n.x)<.45 or absf(p.x)<1.64:continue
		if b.colors[i]==RUBBER:continue
		var poly:=clip_poly([p,q,r],func(v:Vector3)->float:return v.y-1.742)
		poly=clip_poly(poly,func(v:Vector3)->float:return 4.37-v.y)
		for j in poly.size():poly[j].x-=side*.109
		var low:float=minf(p.y,minf(q.y,r.y))
		es2g_poly_patch(liner,poly,Color("#c1c8c9") if low<2.58 else Color("#e0e3e1"),Vector3(-side,0,0))
	es2g_panel_surfacing(liner,[]);es2g_warp_side(liner)
	inside.vertices.append_array(liner.vertices);inside.normals.append_array(liner.normals);inside.colors.append_array(liner.colors)
	es2g_panel_surfacing(b,doors);es2g_panel_surfacing(g,doors,true)
	es2g_warp_side(b);es2g_warp_side(g)
	# Grey resilient floor, matching the gangway and the opened platform leaves.
	var deckstart:float=a+2.96 if head else start
	beveled(b,Vector3(0,1.646,(deckstart+end)*.5),Vector3(3.21,.199,end-deckstart),.055,Color("#738084"))
	b.block(Vector3(0,1.752,(deckstart+end)*.5),Vector3(3.17,.012,end-deckstart),Color("#9aa3a3"))
	for lr in [-1.,1.]:
		b.block(Vector3(lr*.44,1.760,(deckstart+end)*.5),Vector3(.018,.004,end-deckstart),Color("#97a3a4"))
	emu_underframe(b,a,start,end,head)
	for s in [-1.,1.]:
		es2g_path(b,[Vector3(s*1.17,1.32,start+.25),Vector3(s*1.17,1.34,a+8),Vector3(s*1.21,1.18,a+8.36),Vector3(s*1.21,1.18,a+17.1),Vector3(s*1.17,1.35,a+17.45),Vector3(s*1.17,1.32,end-.26)],.042,Color("#4b5559"))
		for z in [a+8.15,a+14.2,a+17.59]:
			b.block(Vector3(s*1.155,1.26,z),Vector3(.19,.16,.056),STEEL)
	es2g_roof(b,a,end,head)
	for eq in ([[10.65,1.62,0],[15.85,4.85,1],[23.36,3.37,1]] if head else [[5.72,1.65,0],[11.28,5.08,1],[15.39,1.74,0]]):
		es2g_hvac(b,a+float(eq[0]),eq[1],eq[2])
	if head:
		es2g_head(b,g,a);es2g_nose_detail(b,g,a);es2g_cab(inside,a)
	else:es2g_end(b,start,-1.)
	es2g_end(b,end,1.)
	if panto:es2g_panto(b,a+20.20)
	es2g_interior(inside,g,a,end,head,doors)
	var d={"mesh":b.finalize(key),"glass":g.finalize(key+"_glass",true),"interior":inside.finalize(key+"_interior"),"doors":doors,"bogie":9.09 if head else 9.015,"bogie_shift":.6545 if head else -.015}
	es2g_frame_glass(d.glass);saved[key]=d;return d
