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
	# Master profile matches the head-car side elevation; elliptical transverse
	# sections turn the windscreen seamlessly into the cab shoulders.
	var ys:Array=[.84,1.08,1.617,2.148,2.965,3.619,4.396,4.763,4.90]
	var z:float=es2g_curve(ys,[.78,.52,.45,.572,.817,1.103,1.594,2.043,2.48],y)
	var w:float=es2g_curve(ys,[1.29,1.51,1.68,1.72,1.725,1.705,1.63,1.54,1.455],y)
	var r:float=es2g_curve(ys,[.83,1.06,1.30,1.36,1.46,1.47,1.34,1.22,1.00],y)
	var t:float=absf(ang);var c:float=cos(minf(t,PI/2));var s:float=sin(minf(t,PI/2))
	var yy:float=y-.53*pow(s,3.8)*smoothstep(3.55,4.90,y)+.155*pow(s,3.2)*(1.-smoothstep(.84,1.74,y))
	if t>PI/2:
		var ext:float=clampf((t-PI/2)/.75,0.,1.);var sm:float=ext*ext*(3.-2.*ext)
		var dest:float=remap(y,.84,4.90,1.52,4.37)
		return Vector3(signf(ang)*lerpf(w,es2g_side_w(dest),sm),lerpf(yy,dest,sm),a+lerpf(z+r,4.40,ext))
	return Vector3(signf(ang)*w*s,yy,a+z+r*(1.-c))
static func es2g_norm(a:float,t:float,y:float)->Vector3:
	return (es2g_nose(a,t,minf(4.90,y+.002))-es2g_nose(a,t,maxf(.84,y-.002))).cross(es2g_nose(a,t+.002,y)-es2g_nose(a,t-.002,y)).normalized()
static func es2g_smooth_tri(b:Builder,p:Vector3,q:Vector3,r:Vector3,n:Vector3,m:Vector3,o:Vector3,col:Color):
	var cross:Vector3=(r-p).cross(q-p)
	if cross.length_squared()<1e-12:return
	if cross.dot(n+m+o)<0:
		b.vertices.append_array([p,r,q]);b.normals.append_array([n,o,m])
	else:
		b.vertices.append_array([p,q,r]);b.normals.append_array([n,m,o])
	b.colors.append_array([col,col,col])
static func es2g_surf(b:Builder,a:float,y0:float,y1:float,l0:float,r0:float,l1:float,r1:float,steps:int,col:Color,exc:float=0.):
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
static func es2g_head(b:Builder,g:Builder,a:float):
	var red:=Color("#ce2634");var scarlet:=Color("#ec382b");var silver:=Color("#a1a9ae")
	var gasket:=Color("#22272c");var glassc:=Color(.122,.185,.217,.79);var pane:=Color("#53606c")
	# Glass and rubber follow the same 3D patch boundaries. No binary hole
	# cut from a stack of coloured strips and no painted, opaque windshield.
	var rows:Array=[.84,1.03,1.18,1.61,1.98,2.08,2.125,2.24,2.51,2.74,2.79,2.85,3.07,3.36,3.65,3.94,4.16,4.36,4.52,4.60,4.67,4.763,4.84,4.90]
	for j in range(rows.size()-1):
		var y0:float=rows[j];var y1:float=rows[j+1];var ym:float=(y0+y1)*.5
		for s in [-1.,1.]:
			var w0:float=es2g_curve([.84,1.03,1.18,1.61,1.98,2.08],[.31,.34,.36,.385,.422,.425],y0)
			var w1:float=es2g_curve([.84,1.03,1.18,1.61,1.98,2.08],[.31,.34,.36,.385,.422,.425],y1)
			var sw0:float=es2g_curve([2.74,2.85,3.36,3.94,4.36,4.60,4.67],[.757,.800,.784,.754,.710,.680,.645],y0)
			var sw1:float=es2g_curve([2.74,2.85,3.36,3.94,4.36,4.60,4.67],[.757,.800,.784,.754,.710,.680,.645],y1)
			var bound0:float=0.;var bound1:float=0.;var cheek:Color=red
			if ym<=2.08:
				var p:=es2g_nose(a,s*w0,y0);var q:=es2g_nose(a,s*w1,y1)
				if ym>1.03:
					b.quad(p,q,q+Vector3.BACK*.62,p+Vector3.BACK*.62,Color("#383c3e"))
					bound0=w0;bound1=w1
				cheek=scarlet if ym>1.03 else Color("#303737")
			elif ym<2.74:
				var u0:float=lerpf(.704,.788,clampf((y0-2.08)/.66,0.,1.));var u1:float=lerpf(.704,.788,clampf((y1-2.08)/.66,0.,1.))
				es2g_surf(b,a,y0,y1,0.,s*u0,0.,s*u1,12,silver)
				bound0=u0;bound1=u1;cheek=scarlet if ym<2.125 else red
			elif ym<4.67:
				var isglass:bool=ym>=2.85 and ym<4.52
				es2g_surf(g if isglass else b,a,y0,y1,0.,s*(sw0-.037),0.,s*(sw1-.037),18,glassc if isglass else gasket,-.009 if isglass else 0.)
				es2g_surf(b,a,y0,y1,s*(sw0-.037),s*sw0,s*(sw1-.037),s*sw1,2,gasket)
				bound0=sw0;bound1=sw1
			else:
				var u0:float=.645-.045*(y0-4.67)/.23;var u1:float=.645-.045*(y1-4.67)/.23
				es2g_surf(b,a,y0,y1,0.,s*u0,0.,s*u1,16,pane);bound0=u0;bound1=u1
			es2g_surf(b,a,y0,y1,s*bound0,s*PI*.50,s*bound1,s*PI*.50,20,cheek)
			var ext:float=PI*.5+.75
			# Narrow driving cab side window, in the curved side rather than a separate box.
			var wl:float=1.928;var wr:float=2.173
			if ym>=3.07 and ym<3.94:
				es2g_surf(b,a,y0,y1,s*PI*.5,s*wl,s*PI*.5,s*wl,5,cheek)
				es2g_surf(b,a,y0,y1,s*wl,s*(wl+.01),s*wl,s*(wl+.01),1,gasket)
				es2g_surf(g,a,y0,y1,s*(wl+.01),s*(wr-.01),s*(wl+.01),s*(wr-.01),4,glassc)
				es2g_surf(b,a,y0,y1,s*(wr-.01),s*wr,s*(wr-.01),s*wr,1,gasket)
				es2g_surf(b,a,y0,y1,s*wr,s*ext,s*wr,s*ext,3,cheek)
			else:es2g_surf(b,a,y0,y1,s*PI*.5,s*ext,s*PI*.5,s*ext,12,cheek)
	for s in [-1.,1.]:
		var oo:=es2g_nose(a,s*.425,2.08);var ee:=es2g_nose(a,0.,2.08)
		b.quad(oo,ee,ee+Vector3.BACK*.65,oo+Vector3.BACK*.65,Color("#44494a"),Vector3.DOWN)
		var q0:=es2g_nose(a,.34*s,1.03);var q1:=es2g_nose(a,0.,1.03)
		b.quad(q0,q1,q1+Vector3.BACK*.65,q0+Vector3.BACK*.65,Color("#474a4a"),Vector3.UP)
		var p2:=es2g_feature(a,s*.49,4.426,.016);var n:=es2g_norm(a,s*.49,4.426)
		b.cylinder(p2,p2+n*.012,.065,Color("#323c40"),20);b.cylinder(p2+n*.013,p2+n*.020,.042,Color("#b8c2bd"),20)
		es2g_surf(b,a,4.383,4.45,0.,s*.29,0.,s*.29,12,Color("#283037"),.018)
		for j in 18:
			var t:float=(j+.75)*.013
			es2g_surf(b,a,4.407,4.425,s*t,s*(t+.006),s*t,s*(t+.006),1,Color("#d89d50"),.020)
	var pivot:=es2g_feature(a,-.245,2.300,.045);var joint:=es2g_feature(a,-.634,3.29,.072)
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
			var cut0:float=lerpf(.600,PI*.5-.006,smoothstep(0.,1.,u));var cut1:float=lerpf(.600,PI*.5-.006,smoothstep(0.,1.,v))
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
		for hd in [[.084,.320,2.284,2.436],[.442,.599,2.160,2.514]]:
			var l:float=float(hd[0])*s;var r:float=float(hd[1])*s;var lo:float=hd[2];var hi:float=hd[3]
			if float(hd[0])<.09 and s<0.:continue
			for i in 2:
				var off:float=i*.006
				es2g_surf(b,a,lo+off,hi-off,l+off*s,r-off*s,l+off*s,r-off*s,8,black if i==0 else base,.009+float(i)*.005)
			var p:=es2g_feature(a,l+.037*s,hi-.048,.019);var n:=es2g_norm(a,l+.037*s,hi-.048)
			b.cylinder(p,p+n*.012,.013,edge,10)
		# Thin black break and rolled grey lip between bolted front cowl and red apron.
		es2g_surf(b,a,2.125,2.139,0.,s*.701,0.,s*.701,20,black,.012)
		es2g_surf(b,a,2.078,2.122,0.,s*.701,0.,s*.701,20,base,.018)
		# Long tapered headlamp assembly is flush against the cheek: the outline
		# is sampled on the curved body so none of its corners clip below the skin.
		var pts:Array=[[.692,2.359,.976,2.462,.956,2.665,.701,2.545],[.707,2.383,.952,2.473,.941,2.636,.716,2.531]]
		for it in pts.size():
			var vs:Array=pts[it]
			for i in 12:
				var f:float=i/12.;var t:float=(i+1)/12.
				var co:Color=black if it==0 else Color("#c1c6c4")
				var l0:=Vector2(vs[0],vs[1]);var r0:=Vector2(vs[2],vs[3]);var r1:=Vector2(vs[4],vs[5]);var l1:=Vector2(vs[6],vs[7]);var o:float=.022+it*.007
				var pa:=l0.lerp(r0,f);var pb:=l0.lerp(r0,t);var pc:=l1.lerp(r1,t);var pd:=l1.lerp(r1,f)
				b.quad(es2g_feature(a,s*pa.x,pa.y,o),es2g_feature(a,s*pb.x,pb.y,o),es2g_feature(a,s*pc.x,pc.y,o),es2g_feature(a,s*pd.x,pd.y,o),co,es2g_norm(a,s*(pa.x+pc.x)*.5,(pa.y+pc.y)*.5))
		var p2:=es2g_feature(a,s*.760,2.475,.035);var n2:=es2g_norm(a,s*.760,2.475)
		b.cylinder(p2,p2+n2*.012,.070,Color("#4c555a"),22);b.cylinder(p2+n2*.013,p2+n2*.020,.054,Color("#fff6e3"),22)
		for j in 9:
			var tt:float=.838+j*.011
			es2g_surf(b,a,2.457+(tt-.838)*.42,2.563+(tt-.838)*.41,s*tt,s*(tt+.004),s*(tt-.008),s*(tt-.004),1,Color("#969f9e"),.036)
		# Slim seams across the cheeks continue back into the cab, describing
		# their compound surface rather than a rectangular change of paint.
		var prev:=es2g_feature(a,s*.730,2.138,.005)
		for j in 32:
			var f:float=(j+1)/32.;var ang:float=lerpf(.73,PI*.5+.749,f);var y:float=2.14+.26*smoothstep(0.,1.,f)
			var p:=es2g_feature(a,s*ang,y,.006)
			b.cylinder(prev,p,.0085,Color("#81343a"),6);prev=p
		# Exterior cab access hinges and support plate, seen in side reference.
		var zz:float=a+5.33
		for h in [2.26,3.55]:
			b.block(Vector3(s*(es2g_side_w(h)+.02),h,zz),Vector3(.034,.12,.038),Color("#963b40"))
	# Full width anti-climber under the skirt with curved, swept corners.
	var loops:Array=[]
	for it in [[.725,.77,.53],[.755,1.10,.51],[.86,1.25,.48],[.96,1.30,.46],[1.055,1.33,.47]]:
		var y:float=it[0];var w:float=it[1];var z:float=it[2];var rr:Array=[]
		for j in 41:
			var t:float=-PI*.5+PI*j/40.;rr.append(Vector3(w*sin(t),y,a+z+.68*(1.-cos(t))))
		loops.append(rr)
	for k in range(loops.size()-1):
		for j in 40:b.quad(loops[k][j],loops[k][j+1],loops[k+1][j+1],loops[k+1][j],Color("#313638"),Vector3(sin(-PI*.5+PI*(j+.5)/40.),-.22,-cos(-PI*.5+PI*(j+.5)/40.)))
	# Dark glazed destination strip inset under the silver/graphite brow.
	es2g_surf(g,a,4.14,4.49,-.651,.651,-.637,.637,28,Color(.125,.157,.18,.72),.012)
	for yy in [4.146,4.476]:es2g_surf(b,a,yy,yy+.012,-.654,.654,-.654,.654,28,Color("#282e34"),.016)
	# Grey inward cab side liner retains both side apertures, adds inner gasket.
	for s in [-1.,1.]:
		for it in [[2.180,3.07,1.73,2.319],[3.94,4.41,1.73,2.319],[3.07,3.94,1.73,1.925],[3.07,3.94,2.176,2.319]]:
			es2g_surf(b,a,it[0],it[1],s*it[2],s*it[3],s*it[2],s*it[3],8,Color("#a8b1b5"),-.045)
		for it in [[2.86,4.14,.818,1.75],[4.14,4.51,.79,1.75]]:
			es2g_surf(b,a,it[0],it[1],s*it[2],s*it[3],s*it[2],s*it[3],10,Color("#a7b0b4"),-.059)


	# Red transverse sill around the lower, square coupler portal, and fictional operator.
	es2g_surf(b,a,1.008,1.067,-.378,.378,-.379,.379,24,Color("#d73c35"),.012)
	es2g_glyphs(b,a,"ЭС2Г",-.439,2.568,.049,.107,Color("#e2e4dd"),.007)
	es2g_glyphs(b,a,"ML",0.,2.501,.123,.149,Color("#b72e37"),.018)
	es2g_glyphs(b,a,"012",.490,2.570,.054,.107,Color("#e2e4dd"),.007)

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


static func es2g_deskp(x:float,h:float,off:float,a:float)->Vector3:
	# Displays are inset into the circular desk rather than coplanar cards.
	return Vector3(x,2.788+h,a+2.60-.554-.60*h+.245*x*x+off)
static func es2g_tile(b:Builder,a:float,x:float,h:float,w:float,v:float,o:float,c:Color):
	var n:int=maxi(1,ceili(w/.072))
	for i in n:
		var l:float=x-w*.5+w*i/n;var r:float=x-w*.5+w*(i+1)/n
		b.quad(es2g_deskp(l,h,o,a),es2g_deskp(r,h,o,a),es2g_deskp(r,h+v,o,a),es2g_deskp(l,h+v,o,a),c,Vector3(-.49*x,.60,1.).normalized())
static func es2g_draw_screen(b:Builder,a:float,idx:int,x:float,w:float,hh:float):
	var body:=Color("#343c44");var light:=Color("#bcc6bb");var amber:=Color("#d6b66e");var green:=Color("#91b6a1")
	var y:float=.021;var W:float=w*.79;var H:float=hh*.76;var Y:float=y+.043
	es2g_tile(b,a,x,y-.008,w+.034,hh+.020,.022,Color("#62717a"))
	es2g_tile(b,a,x,y,w,hh,.044,body)
	es2g_tile(b,a,x,Y-.009,W+.020,H+.02,.057,Color("#202b30"))
	es2g_tile(b,a,x,Y,W,H,.064,Color("#afc3b9") if idx==0 else Color("#263337"))
	var bb:float=Y+H
	for side in [-1.,1.]:
		for j in 6:
			var p:=es2g_deskp(x+side*(w*.464),Y+j*(H-.01)/5.,.050,a)
			var n:=Vector3(-.49*x,.6,1.).normalized()
			if idx==0 and side>0.:
				b.cylinder(p,p+n*.014,.021,Color("#c1c6be"),12)
			else:es2g_tile(b,a,x+side*w*.467,Y+j*H/6.,w*.045,.015,.055,Color("#8b9b9f"))
	if idx==0:
		# Pale diagnostic network: connected blocks, bus lines, and several status cells.
		for j in 4:
			var r:float=x-W*.40+j*W*.25
			es2g_tile(b,a,r,Y+H*.50,W*.10,H*.12,.071,Color("#566f71"))
			es2g_tile(b,a,r,Y+H*.60,.006,H*.16,.071,Color("#587f78"))
		es2g_tile(b,a,x,Y+H*.75,W*.84,.006,.071,Color("#587f78"))
		for j in 3:es2g_tile(b,a,x-W*.21+j*W*.24,Y+H*.12,W*.19,.027,.071,Color("#d1dad0"))
	elif idx==1:
		# Fault/service matrix with contrasting table header, column dividers and selection.
		es2g_tile(b,a,x,bb-.042,W-.025,.031,.072,Color("#625f4e"))
		for j in 8:
			var h:float=Y+.017+j*.026
			for k in 5:
				var xc:float=x-W*.43+k*W*.177
				es2g_tile(b,a,xc+.016,h,.016+float((j+2*k)%4)*.008,.006,.073,amber if k in [1,3] else light)
		for j in 3:es2g_tile(b,a,x-W*.33+j*W*.22,Y+.01,.004,H-.044,.071,Color("#49565a"))
		es2g_tile(b,a,x+W*.27,Y+.063,W*.19,.022,.073,Color("#cfb451"))
	elif idx==2:
		# Distinct cab speed arc and bottom speed restriction strip. All graphics
		# are original generic, not a reproduction of a licensed control display.
		var cx:float=x;var cy:float=Y+H*.51;var rr:float=minf(W*.33,H*.40)
		for k in 36:
			var ang:float=PI*(1.16-1.30*k/35.)
			var p0:=es2g_deskp(cx+rr*cos(ang),cy+rr*sin(ang),.075,a)
			var p1:=es2g_deskp(cx+rr*.90*cos(ang),cy+rr*.90*sin(ang),.075,a)
			b.cylinder(p0,p1,.0055 if k%3==0 else .0035,amber if k>27 else green if k<9 else light,7)
		var cen:=es2g_deskp(cx,cy,.078,a);b.cylinder(cen,es2g_deskp(cx-.066,cy-.025,.078,a),.006,Color("#e4c078"),8)
		for j in 7:es2g_tile(b,a,x-W*.40+j*.042,Y+.024,.035,.015,.073,green if j<3 else amber if j==3 else body)
	else:
		es2g_tile(b,a,x,bb-.047,W*.91,.035,.072,Color("#3b4e55"))
		for j in 6:es2g_tile(b,a,x-W*.38+j*W*.14,bb-.037,W*.088,.009,.074,light)
		for j in 5:
			var h:float=Y+.075+j*.027
			es2g_tile(b,a,x-W*.17,h,W*.47-.01*(j%3),.007,.073,Color("#86a695"))
			es2g_tile(b,a,x+W*.31,h,W*.11,.007,.073,amber)
		es2g_tile(b,a,x-W*.24,Y+.013,W*.31,.039,.073,Color("#b09d52"))
static func es2g_control_console(b:Builder,a:float):
	var base:=Color("#919da7");var trim:=Color("#5e6971");var rim:=Color("#acb5b7")
	var zz:Array=[[-.88,3.226],[-.835,3.249],[-.825,3.213],[-.552,2.78],[-.49,2.766],[.38,2.766],[.448,2.718],[.438,2.646],[.39,2.620]]
	for i in 36:
		var x:float=lerpf(-1.442,1.442,i/36.);var xx:float=lerpf(-1.442,1.442,(i+1)/36.)
		var d:float=a+2.60+.245*x*x;var f:float=a+2.60+.245*xx*xx
		for j in range(zz.size()-1):
			var l:Array=zz[j];var r:Array=zz[j+1];var c:Color=base if j in [2,3,4,5] else rim if j in [0,6] else trim
			b.quad(Vector3(x,l[1],d+l[0]),Vector3(xx,l[1],f+l[0]),Vector3(xx,r[1],f+r[0]),Vector3(x,r[1],d+r[0]),c)
		var lz:float=d+.29;var rz:float=f+.29
		var knee:float=.14+(.32*exp(-pow((x-.69)/.48,2)));var knee2:float=.14+(.32*exp(-pow((xx-.69)/.48,2)))
		b.quad(Vector3(x,1.79,lz-knee),Vector3(xx,1.79,rz-knee2),Vector3(xx,2.63,rz),Vector3(x,2.63,lz),base,Vector3(-.49*x,-.23,1))
	# Four noninterchangeable units, including curved right return. Preserve eye clearance.
	es2g_draw_screen(b,a,0,-1.02,.52,.352);es2g_draw_screen(b,a,1,-.369,.65,.412)
	es2g_draw_screen(b,a,2,.375,.63,.423);es2g_draw_screen(b,a,3,1.065,.51,.404)
	for x in [-1.23,-.68,.02,.757,1.354]:
		var z:float=a+2.60+.245*x*x+.29
		b.cylinder(Vector3(x,2.62,z+.004),Vector3(x,1.80,z-.14),.006,trim,6)
	# Papershelf and notepad placed flat, non-branded original markings.
	var deskz:float=a+2.60
	beveled(b,Vector3(.0,2.776,deskz-.054),Vector3(.53,.012,.34),.003,Color("#cccbba"))
	for k in 6:b.block(Vector3(-.048,2.786,deskz-.175+k*.027),Vector3(.27+(k%2)*.04,.002,.003),Color("#8d9492"))
	# Small, recessed numeric keyboard to right; distinct brake and traction grips.
	beveled(b,Vector3(.712,2.785,deskz+.129),Vector3(.326,.023,.264),.008,Color("#50595c"))
	for j in 5:
		for k in 4:
			b.block(Vector3(.608+k*.064,2.802,deskz+.045+j*.039),Vector3(.044,.014,.026),Color("#a1a5a0") if k<3 else Color("#89969a"))
	var p:=Vector3(1.02,2.805,deskz+.245*1.02*1.02+.144)
	beveled(b,p,Vector3(.182,.031,.41),.018,Color("#353d41"))
	for j in 10:
		var t:float=j/9.;b.block(p+Vector3(-.063,.03,-.15+t*.30),Vector3(.031 if j%3==0 else .018,.003,.006),Color("#d4d7c6"))
	b.cylinder(p+Vector3(0,.026,.057),p+Vector3(0,.238,-.055),.025,STEEL,12)
	beveled(b,p+Vector3(0,.23,-.06),Vector3(.105,.078,.115),.026,Color("#343b3e"))
	var h:=Vector3(-.571,2.791,deskz+.245*.571*.571+.05)
	beveled(b,h,Vector3(.16,.025,.294),.015,Color("#354045"))
	b.cylinder(h+Vector3(0,.024,0),h+Vector3(0,.165,-.046),.022,trim,11)
	b.cylinder(h+Vector3(-.07,.17,-.05),h+Vector3(.07,.17,-.05),.036,Color("#353d42"),14)
	for x in [-1.25,-1.10,-.93,-.33,.81,1.19]:
		var d:float=deskz+.245*x*x
		for j in 2:
			var c:=Vector3(x,2.78,d+j*.091-.19)
			b.cylinder(c,c+Vector3.UP*.021,.029,trim,10);b.cylinder(c+Vector3.UP*.022,c+Vector3.UP*.034,.020,Color("#cf714f") if j==1 and x<-.9 else Color("#414a4d"),12)
	var emergency:=Vector3(-1.21,2.79,deskz+.49)
	b.cylinder(emergency,emergency+Vector3.UP*.046,.048,Color("#863c39"),14)
	b.cylinder(emergency+Vector3.UP*.045,emergency+Vector3.UP*.084,.073,Color("#bf3938"),20)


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
static func es2g_seat(b:Builder,x:float,z:float,dir:float,col:Color,accessible:bool):
	var muted:=col.darkened(.13)
	es2g_pad(b,x,z,dir,[[2.082,.182,-.010,.198],[2.104,.222,-.02,.246],[2.169,.227,-.044,.249],[2.199,.204,-.032,.218]],muted)
	es2g_pad(b,x,z,dir,[[2.15,.184,.146,.079],[2.23,.222,.148,.089],[2.49,.215,.168,.085],[2.75,.200,.204,.069],[2.91,.191,.221,.079],[3.015,.169,.217,.078],[3.04,.135,.222,.055]],col)
	# Seam/head pillow: a subtly brighter inset rather than painted button geometry.
	es2g_pad(b,x,z,dir,[[2.88,.135,.171,.035],[2.93,.171,.159,.044],[3.011,.150,.166,.033]],col.lightened(.11))
	for s in [-1.,1.]:
		b.cylinder(Vector3(x+s*.202,2.218,z+dir*.112),Vector3(x+s*.202,2.367,z+dir*.102),.014,ALLOY,8)
		b.cylinder(Vector3(x+s*.202,2.367,z+dir*.102),Vector3(x+s*.202,2.387,z-dir*.137),.021,Color("#4c5961"),10)
	b.block(Vector3(x,1.996,z+dir*.038),Vector3(.145,.186,.154),Color("#536169"))
	if accessible:b.block(Vector3(x,2.83,z+dir*.289),Vector3(.095,.060,.012),Color("#d3ded5"))
static func es2g_interior(b:Builder,a:float,end:float,head:bool,doors:Array):
	var start:float=a+(5.42 if head else .38)
	var linen:=Color("#dde0dc");var pewter:=Color("#98a5ac");var cobalt:=Color("#27518b");var green:=Color("#308977")
	var rows:Array=[6.05,7.02,10.60,11.55,12.50,13.45,14.40,20.78,21.73,22.68,23.63,24.58,25.49] if head else [.92,1.87,2.82,3.77,4.72,8.35,9.30,10.25,11.20,12.15,13.13,14.08,15.03,15.98,16.93,19.84,20.79,21.74,22.69,23.64]
	for j in rows.size():
		var z:float=a+float(rows[j]);var d:float=1. if j%4<2 else -1.
		if z>end-.29:continue
		for x in [-1.34,-.823,.472,.949,1.423]:es2g_seat(b,x,z,d,cobalt,false)
		for lr in [-1.,1.]:
			b.block(Vector3(lr*1.05,2.02,z),Vector3(.98,.05,.083),pewter)
	if head:
		for zz in [17.02,18.02]:
			for x in [-1.34,-.813]:es2g_seat(b,x,a+zz,1.,green,true)
		var cen:=Vector3(.977,2.775,a+16.47)
		beveled(b,cen,Vector3(1.25,2.03,2.26),.23,linen)
		b.block(cen+Vector3(-.635,0,.03),Vector3(.023,1.88,.88),Color("#aeb6b7"))
		b.cylinder(cen+Vector3(-.67,-.05,-.27),cen+Vector3(-.67,.08,-.27),.017,STEEL,10)
	for s in [-1.,1.]:
		# Luggage racks have open tubular shelves; light strip, side-panel return,
		# handles and windscreen dividers don't occlude door travel.
		for dx in [.96,1.10,1.25,1.40,1.54]:
			b.cylinder(Vector3(s*dx,3.65,start),Vector3(s*dx,3.65,end-.24),.023 if dx==.96 else .014,pewter,8)
		var zz:float=start+.26
		while zz<end-.33:
			es2g_path(b,[Vector3(s*1.61,3.91,zz),Vector3(s*1.42,3.71,zz),Vector3(s*.97,3.655,zz)],.021,pewter,8);zz+=1.70
		b.block(Vector3(s*.85,4.10,(start+end)*.5),Vector3(.116,.055,end-start),Color("#eff2e7"))
		b.block(Vector3(s*1.37,3.928,(start+end)*.5),Vector3(.43,.11,end-start),linen)
		for d in doors:
			for u in [-1.,1.]:
				var z:float=float(d)+u*1.013
				# Opaque lower kickboard + black handrail, upper glazed windscreen unobstructed.
				beveled(b,Vector3(s*1.282,2.051,z),Vector3(.65,.55,.055),.039,linen)
				es2g_path(b,[Vector3(s*.97,1.77,z),Vector3(s*.97,3.68,z),Vector3(s*1.04,3.81,z),Vector3(s*1.56,3.81,z)],.024,ALLOY,10)
				b.block(Vector3(s*1.31,2.27,z),Vector3(.62,.046,.057),pewter)
	beveled(b,Vector3(0,4.135,(start+end)*.5),Vector3(2.45,.09,end-start),.03,linen)
	if head:
		for s in [-1.,1.]:beveled(b,Vector3(s*1.18,2.76,a+5.33),Vector3(.99,1.99,.11),.045,linen)
		b.block(Vector3(0,3.91,a+5.33),Vector3(3.21,.32,.11),linen)
static func es2g_cab(b:Builder,a:float):
	# Driver normally sits offset right; retain original working eye, sight lines and handover.
	# Deep curved blue-grey instrument desk, continuous centre knee well, two outer cheeks.
	es2g_control_console(b,a)
	for x in [-.67,.67]:
		b.cylinder(Vector3(x,1.76,a+3.68),Vector3(x,2.09,a+3.68),.113,STEEL,16)
		es2g_seat(b,x,a+3.69,1.,Color("#527090"),false)
		beveled(b,Vector3(x,3.09,a+3.93),Vector3(.31,.19,.16),.045,Color("#424f58"))
	for s in [-1.,1.]:
		beveled(b,Vector3(s*1.11,2.74,a+4.32),Vector3(1.01,2.10,.12),.040,Color("#b5bfc3"))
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
static func es2g_detailed_bogie()->ArrayMesh:
	var key:="bogie_emu"
	if saved.has(key):return saved[key]
	var b:=Builder.new();var y:float=RAIL_Y+.46;var frame:=Color("#485256");var mach:=Color("#788186")
	for zz in [-1.25,1.25]:
		b.cylinder(Vector3(-1.04,y,zz),Vector3(1.04,y,zz),.083,frame,18)
		beveled(b,Vector3(.17,y+.113,zz*.74),Vector3(.65,.40,.52),.073,frame)
		for lr in [-1.,1.]:
			es2g_wheel(b,lr,zz)
			b.cylinder(Vector3(lr*.47,y,zz),Vector3(lr*.54,y,zz),.30,mach,26,.17)
			b.cylinder(Vector3(lr*.49,y,zz),Vector3(lr*.52,y,zz),.295,frame,26,.19)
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
		window(b,g,s,.056,-.359,.359,-1.035,1.035,-.38,.87,Color("#db373d") if s>0 else Color("#cbd0d1"),.507)
		for zz in [-.352,.352]:b.block(Vector3(s*.058,0,zz),Vector3(.024,2.073,.016),Color("#353c3e"))
		for j in 3:
			b.block(Vector3(s*.061,-.900+j*.020,0),Vector3(.010,.006,.63),Color("#ae3c40") if s>0 else Color("#adb8bd"))
		var p:=Vector3(s*.066,-.13,.221)
		b.cylinder(p,p+Vector3(s*.023,0,0),.040,Color("#40494a"),16)
		b.cylinder(p+Vector3(s*.024,0,0),p+Vector3(s*.031,0,0),.029,Color("#84a393"),16)
	b.block(Vector3(0,-1.025,0),Vector3(.115,.05,.721),Color("#555d60"))
	var d={"mesh":b.finalize(key),"glass":g.finalize(key+"_glass",true)};es2g_frame_glass(d.glass);saved[key]=d;return d
static func emu_car(axis_len:float,head:bool,panto:bool)->Dictionary:
	var key:="ES2G_head" if head else "ES2G_panto" if panto else "ES2G_middle"
	if saved.has(key):return saved[key]
	var a:float=-axis_len*.5;var end:float=-a-.30;var start:float=a+4.40 if head else a+.29
	var b:=Builder.new();var g:=Builder.new();var inside:=Builder.new()
	var doors:Array=[a+9.03,a+19.62] if head else [a+6.55,a+18.22]
	for s in [-1,1]:
		var begin:float=start
		if head:
			window(b,g,s,1.74,start,a+5.52,1.52,4.37,2.89,3.83,Color("#c92e39"),.482)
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
				window(b,g,s,1.74,z0,z1,1.52,4.37,2.59,3.72,SILVER,(z1-z0)*.854)
				side_quad(b,s,1.744,z0,z1,1.52,1.755,Color("#484f52"))
				side_quad(b,s,1.744,z0,z1,1.756,1.812,Color("#c13338"))
				side_quad(b,s,1.743,z0,z1,4.257,4.275,Color("#a1abaf"))
		for dz in doors:
			side_quad(b,s,1.74,dz-.826,dz+.826,1.52,1.76,DARK)
			side_quad(b,s,1.74,dz-.826,dz+.826,3.85,4.37,RED)
			side_quad(b,s,1.74,dz-.826,dz-.731,1.76,3.85,RED)
			side_quad(b,s,1.74,dz+.731,dz+.826,1.76,3.85,RED)
			for m in [-1.,1.]:b.block(Vector3(s*1.704,2.807,dz+m*.741),Vector3(.14,2.10,.026),RUBBER)
			b.block(Vector3(s*1.63,1.732,dz),Vector3(.32,.048,1.49),ALLOY)
	# Add real inner doorposts and molded white window reveals BEFORE livery.
	# In the vestibule the passenger sees wall linings, not the back of the red paint.
	var lim:int=b.vertices.size()
	for ii in range(0,lim,3):
		var face_n:Vector3=b.normals[ii];var side:float=signf(b.vertices[ii].x)
		if side==0. or absf(face_n.x)<.45:continue
		if b.colors[ii] in [RUBBER,DARK] or b.vertices[ii].y<1.73:continue
		var p0:Vector3=b.vertices[ii];var p1:Vector3=b.vertices[ii+1];var p2:Vector3=b.vertices[ii+2]
		var yavg:float=(p0.y+p1.y+p2.y)/3.;var lined:Color=Color("#d5d9d7") if yavg>2.42 else Color("#abb4b8")
		for vv in [0,1,2]:
			var p:Vector3=b.vertices[ii+vv];var n:Vector3=b.normals[ii+vv]
			p.x+=side*(es2g_side_w(p.y)-1.74)-side*.100
			if vv==0:p0=p
			elif vv==1:p1=p
			else:p2=p
		inside.tri(p0,p1,p2,lined,Vector3(-side,0,0))
	door_ribbon(b,doors,1.74)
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
	es2g_interior(inside,a,end,head,doors)
	var d={"mesh":b.finalize(key),"glass":g.finalize(key+"_glass",true),"interior":inside.finalize(key+"_interior"),"doors":doors,"bogie":9.09 if head else 9.015,"bogie_shift":.6545 if head else -.015}
	es2g_frame_glass(d.glass);saved[key]=d;return d
