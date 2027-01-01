extends "res://geometry_common.gd"
# Original civilian housing morphology, after the Moscow public facade
# album and viewed P-44T/II-49 exterior references. No building plans or
# address geometry copied. A compact individual section fits fictional lots.
const Slice=preload("res://material_slice.gd")
const Arch=preload("res://architecture_kit.gd")
static var panels:Dictionary={}
static var hard:StandardMaterial3D
static var window_glass:StandardMaterial3D
static var optical29_pane:StandardMaterial3D
static func fittings()->Material:
	if hard:return hard
	hard=StandardMaterial3D.new();hard.vertex_color_use_as_albedo=true;hard.vertex_color_is_srgb=true
	hard.roughness=.57;hard.metallic_specular=.54;hard.cull_mode=BaseMaterial3D.CULL_DISABLED
	return hard
static func pane()->Material:
	if Slice.finish29() and optical29_pane:return optical29_pane
	if window_glass and not Slice.finish29():return window_glass
	window_glass=StandardMaterial3D.new();window_glass.vertex_color_use_as_albedo=true;window_glass.vertex_color_is_srgb=true
	window_glass.albedo_color=Color(.68,.77,.81,.56);window_glass.roughness=.13;window_glass.metallic=.04
	window_glass.metallic_specular=.74;window_glass.clearcoat_enabled=true;window_glass.clearcoat=.32;window_glass.clearcoat_roughness=.15
	window_glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS;window_glass.cull_mode=BaseMaterial3D.CULL_DISABLED
	if Slice.finish29():
		# Actual clear residential glass reveals the already modeled room.
		# Reduced sky-dominated tint, physical dielectric IOR response;
		# no fake interior texture or reflection paint.
		optical29_pane=window_glass.duplicate()
		optical29_pane.albedo_color=Color(.84,.90,.91,.35);optical29_pane.roughness=.185
		optical29_pane.metallic=0.;optical29_pane.metallic_specular=.48
		optical29_pane.clearcoat=.08;optical29_pane.clearcoat_roughness=.18
		optical29_pane.set_meta("mainlines_panel29_glazing",{"transmission_alpha":.35,"dielectric":true,"actual_room_retained":true})
		return optical29_pane
	return window_glass
class Facade:
	var wall:=Builder.new()
	var trim:=Builder.new()
	var interior:=Builder.new()
	var glazing:=Builder.new()
	var sections:=0
	var windows:=0
	var bay_segments:=0
	var loggias:=0
	var open_balconies:=0
	var entrances:=0
	# Transform one local panel assembly into its actual facade plane.
	func merge(dst:Builder,src:Builder,xf:Transform3D):
		dst.vertices.append_array(xf*src.vertices);dst.normals.append_array(Transform3D(xf.basis,Vector3.ZERO)*src.normals);dst.colors.append_array(src.colors)
	func quad_rect(b:Builder,x0:float,x1:float,y0:float,y1:float,z:float,c:Color):
		if x1<=x0 or y1<=y0:return
		b.quad(Vector3(x0,y0,z),Vector3(x1,y0,z),Vector3(x1,y1,z),Vector3(x0,y1,z),c,Vector3.BACK)
	func reveal(b:Builder,x0:float,x1:float,y0:float,y1:float,z:float,depth:float,c:Color):
		# Four actual thick aperture jambs. Window does not cover solid wall.
		var d:=z-depth
		b.quad(Vector3(x0,y0,z),Vector3(x0,y0,d),Vector3(x0,y1,d),Vector3(x0,y1,z),c,Vector3.RIGHT)
		b.quad(Vector3(x1,y0,d),Vector3(x1,y0,z),Vector3(x1,y1,z),Vector3(x1,y1,d),c,Vector3.LEFT)
		b.quad(Vector3(x0,y0,d),Vector3(x0,y0,z),Vector3(x1,y0,z),Vector3(x1,y0,d),c.lightened(.07),Vector3.UP)
		b.quad(Vector3(x0,y1,z),Vector3(x0,y1,d),Vector3(x1,y1,d),Vector3(x1,y1,z),c.darkened(.11),Vector3.DOWN)
	func ring(b:Builder,x0:float,x1:float,y0:float,y1:float,wx0:float,wx1:float,wy0:float,wy1:float,z:float,c:Color):
		quad_rect(b,x0,x1,y0,wy0,z,c);quad_rect(b,x0,x1,wy1,y1,z,c)
		quad_rect(b,x0,wx0,wy0,wy1,z,c);quad_rect(b,wx1,x1,wy0,wy1,z,c)
	func mullion(t:Builder,c:Vector3,w:float,h:float,depth:float,col:Color):
		# Three exposed profile faces, ends are enclosed by the connected
		# sill/head or jamb. No hidden rear faces on every sash extrusion.
		var x0:=c.x-w*.5;var x1:=c.x+w*.5;var y0:=c.y-h*.5;var y1:=c.y+h*.5;var z:=c.z+depth*.5;var back:=c.z-depth*.5
		quad_rect(t,x0,x1,y0,y1,z,col)
		if h>w:
			t.quad(Vector3(x0,y0,back),Vector3(x0,y0,z),Vector3(x0,y1,z),Vector3(x0,y1,back),col.darkened(.05),Vector3.LEFT)
			t.quad(Vector3(x1,y0,z),Vector3(x1,y0,back),Vector3(x1,y1,back),Vector3(x1,y1,z),col.darkened(.05),Vector3.RIGHT)
		else:
			t.quad(Vector3(x0,y0,z),Vector3(x0,y0,back),Vector3(x1,y0,back),Vector3(x1,y0,z),col.darkened(.08),Vector3.DOWN)
			t.quad(Vector3(x0,y1,back),Vector3(x0,y1,z),Vector3(x1,y1,z),Vector3(x1,y1,back),col.lightened(.025),Vector3.UP)
	func frame_window(t:Builder,i:Builder,g:Builder,x0:float,x1:float,y0:float,y1:float,z:float,seed:int,sliding:bool=false):
		var w:=x1-x0;var h:=y1-y0;var col:=Color("#e1e3df") if seed%7!=2 else Color("#827c71") if seed%2 else Color("#b5b7b0")
		var ft:=.052 if sliding else .075
		for x in [x0+ft*.5,x1-ft*.5]:mullion(t,Vector3(x,(y0+y1)*.5,z),ft,h,.09,col)
		for y in [y0+ft*.5,y1-ft*.5]:mullion(t,Vector3((x0+x1)*.5,y,z),w,ft,.09,col)
		var count:=3 if sliding or w>1.92 else 2
		for j in range(1,count):
			var x:=x0+w*j/count
			mullion(t,Vector3(x,(y0+y1)*.5,z),ft*.77,h-ft,.075,col)
		if not sliding and seed%5==1:mullion(t,Vector3((x0+x1)*.5,y0+h*.70,z),w-ft,.057,.073,col)
		var glass_tint:=Color("#8fa2a7").lerp(Color("#b5bcb4"),float(posmod(seed,7))*.08)
		quad_rect(g,x0+ft*.6,x1-ft*.6,y0+ft*.6,y1-ft*.6,z-.048,glass_tint)
		# Oblique room depth; dark rear, ceiling, window-side curtain folds.
		quad_rect(i,x0-.05,x1+.05,y0-.04,y1+.05,z-.66,Color("#655f53").lerp(Color("#9e9c90"),float(posmod(seed,9))*.052))
		reveal(i,x0-.045,x1+.045,y0-.045,y1+.045,z-.055,.60,Color("#aea898"))
		if seed%4!=0:
			var width:=w*(.19+.062*posmod(seed,4));var start:=x0+.055 if seed%2==0 else x1-.055-width
			var cloth:=Color("#d0cabe").lerp(Color("#647880"),float(posmod(seed,5))*.15)
			for k in 5:
				var u:=start+width*k/5.;var v:=start+width*(k+1)/5.
				var a:=z-.22+.032*cos(k*PI);var b:=z-.22+.032*cos((k+1)*PI)
				i.quad(Vector3(u,y0+.04,a),Vector3(v,y0+.04,b),Vector3(v,y1-.035,b),Vector3(u,y1-.035,a),cloth,Vector3.BACK)
		# Sash hardware and a weathered metal/concrete outward drip sill.
		if seed%3==0:t.block(Vector3((x0+x1)*.5+.11,y0+h*.48,z+.056),Vector3(.035,.12,.028),Color("#8c8d85"))
		t.block(Vector3((x0+x1)*.5,y0-.045,z+.08),Vector3(w+.12,.071,.26),Color("#aeb1aa"))
		windows+=1
	func panel(xf:Transform3D,w:float,h:float,col:Color,seed:int,entrance:bool=false,blank:bool=false,window_ratio:float=.62):
		var b:=Builder.new();var t:=Builder.new();var i:=Builder.new();var g:=Builder.new()
		var x0:=-w*.5+.011;var x1:=w*.5-.011;var y0:=.013;var y1:=h-.013
		var cx:=.04*sin(seed*.91);var hw:=w*window_ratio*.5
		var wx0:=cx-hw;var wx1:=cx+hw;var wy0:=.89 if not entrance else .055;var wy1:=h-.43 if not entrance else minf(h-.25,2.38)
		var panel_col:=col.lightened(.025*sin(seed*1.41))
		# Visible sealant joints and small bevel to every actual concrete panel.
		if blank:quad_rect(b,x0+.013,x1-.013,y0+.012,y1-.012,0.,panel_col)
		else:
			ring(b,x0+.012,x1-.012,y0+.012,y1-.012,wx0,wx1,wy0,wy1,0.,panel_col)
			reveal(b,wx0,wx1,wy0,wy1,0.,.26,panel_col.darkened(.19))
		# Non-coplanar narrow edge bevels, sealant 27mm behind the front.
		for sign_ in [-1,1]:
			var x:=x1 if sign_==1 else x0;var dx:=float(sign_)*-.012
			b.quad(Vector3(x,y0,-.021),Vector3(x+dx,y0+.012,0),Vector3(x+dx,y1-.012,0),Vector3(x,y1,-.021),panel_col.darkened(.08),Vector3.BACK)
			var y:=y1 if sign_==1 else y0;var dy:=float(sign_)*-.012
			b.quad(Vector3(x0,y,-.021),Vector3(x1,y,-.021),Vector3(x1-.012,y+dy,0),Vector3(x0+.012,y+dy,0),panel_col.darkened(.06),Vector3.BACK)
		var seal:=Color("#77776d").lerp(panel_col,.45)
		for x in [x0-.011,x1+.011]:quad_rect(t,x-.014,x+.014,0,h,-.025,seal)
		for y in [0.,h]:quad_rect(t,x0,x1,y-.014,y+.014,-.025,seal)
		if entrance:
			entrances+=1
			var door:=Color("#59676a") if seed%2==0 else Color("#665f50")
			for x in [wx0+.045,wx1-.045]:t.block(Vector3(x,(wy0+wy1)*.5,-.13),Vector3(.090,wy1-wy0,.13),door)
			var mid:=(wx0+wx1)*.5
			t.block(Vector3(mid,(wy0+wy1)*.5,-.13),Vector3(.069,wy1-wy0,.11),door)
			t.block(Vector3(mid,wy1-.052,-.13),Vector3(wx1-wx0,.105,.13),door)
			t.block(Vector3(mid,wy0+.43,-.15),Vector3(wx1-wx0,.86,.11),door)
			quad_rect(g,wx0+.093,wx1-.093,wy0+.87,wy1-.11,-.19,Color("#8a9ba1"))
			quad_rect(i,wx0,wx1,wy0,wy1,-.70,Color("#665f54"))
			for sign_ in [-1,1]:t.block(Vector3(mid+sign_*.19,1.08,-.059),Vector3(.04,.28,.05),Color("#b3b0a7"))
			# Actual steps, recessed glass vestibule, cantilever canopy with edge.
			for j in 3:t.block(Vector3(0,.045+j*.072,.59-j*.185),Vector3(minf(w-.12,2.28),.09+j*.12,.88-j*.19),Color("#949790"))
			b.block(Vector3(0,wy1+.14,.45),Vector3(w+.04,.16,.99),panel_col.darkened(.10))
			t.block(Vector3(0,wy1+.225,.45),Vector3(w+.11,.062,1.04),Color("#727771"))
		elif not blank:
			frame_window(t,i,g,wx0+.035,wx1-.035,wy0+.035,wy1-.035,-.15,seed)
			# Individual sill corrosion and air conditioners, modest and spatially varied.
			if seed%7==2 and h>2.5 and w>2.3:
				var x:=w*.31*(-1 if seed%2==0 else 1);var y:=wy0-.22
				t.block(Vector3(x,y,.10),Vector3(.62,.42,.27),Color("#b8bbb5"));t.block(Vector3(x,y,.245),Vector3(.37,.32,.022),Color("#686e6f"))
				for k in 5:quad_rect(t,x-.177,x+.177,y-.135+k*.06,y-.120+k*.06,.259,Color("#a0a49e"))
				for sg in [-1,1]:t.block(Vector3(x+sg*.21,y-.25,.083),Vector3(.043,.17,.22),Color("#777f7b"))
		merge(wall,b,xf);merge(trim,t,xf);merge(interior,i,xf);merge(glazing,g,xf);sections+=1
	func balcony(xf:Transform3D,w:float,h:float,col:Color,seed:int,faceted:bool,closed:bool):
		var b:=Builder.new();var t:=Builder.new();var i:=Builder.new();var g:=Builder.new()
		# A real extruded floor profile. P-44T-inspired stepped bay is not a
		# rectangle with a window stuck to it: side segments enclose volume.
		var d:=.77 if faceted else .84;var inset:=w*.22 if faceted else 0.
		var pts:=[Vector3(-w*.5,0,.01),Vector3(-w*.5+inset,0,d),Vector3(w*.5-inset,0,d),Vector3(w*.5,0,.01)]
		var y0:=.19;var rail_y:=1.00;var top:=h-.09
		for j in [0,1,2]:
			var p:Vector3=pts[j];var q:Vector3=pts[j+1]
			var normal:=Vector3(-(q.z-p.z),0,q.x-p.x).normalized()
			b.quad(p+Vector3.UP*y0,q+Vector3.UP*y0,q+Vector3.UP*(y0-.18),p+Vector3.UP*(y0-.18),col.darkened(.10),normal)
			b.quad(p+Vector3.UP*top,q+Vector3.UP*top,q+Vector3.UP*(top+.14),p+Vector3.UP*(top+.14),col,normal)
			var sw:=p.distance_to(q);var bx:=(q-p).normalized();var bz:=bx.cross(Vector3.UP)
			if bz.dot(normal)<0.:bz=-bz
			var part:=Transform3D(Basis(bx,Vector3.UP,bz),(p+q)*.5)
			if closed or faceted:
				b.quad(p+Vector3.UP*y0,q+Vector3.UP*y0,q+Vector3.UP*rail_y,p+Vector3.UP*rail_y,col.lightened(.075),normal)
				var lt:=Builder.new();var li:=Builder.new();var lg:=Builder.new()
				frame_window(lt,li,lg,-sw*.5+.025,sw*.5-.025,rail_y+.018,top-.037,-.055,seed*7+j,true)
				# Actual glazing around the polygonal bay; the parent
				# room is behind the original body aperture, not painted.
				merge(t,lt,part);merge(g,lg,part)
				if j==1:merge(i,li,part)
				bay_segments+=int(faceted)
			else:
				var step:=maxi(2,roundi(sw/.22));var color:=Color("#797d77")
				for n in step+1:
					var v:=p.lerp(q,n/float(step));t.block(v+Vector3.UP*(y0+.43),Vector3(.033,.86,.038),color)
				t.cylinder(p+Vector3.UP*rail_y,q+Vector3.UP*rail_y,.028,color,6)
				if j==1:
					var low_col:=Color("#9baaa6").lerp(Color("#b3aea2"),float(posmod(seed,4))*.20)
					b.quad(p+Vector3.UP*(y0+.15),q+Vector3.UP*(y0+.15),q+Vector3.UP*.78,p+Vector3.UP*.78,low_col,normal)
			# Both horizontal slab surfaces actually follow the polygon.
			var back0:=Vector3(p.x,0,0);var back1:=Vector3(q.x,0,0)
			for yy in [y0,top]:
				b.quad(p+Vector3.UP*yy,q+Vector3.UP*yy,back1+Vector3.UP*yy,back0+Vector3.UP*yy,col.darkened(.14),Vector3.UP if yy==y0 else Vector3.DOWN)
		loggias+=1;open_balconies+=int(not closed and not faceted)
		merge(wall,b,xf);merge(trim,t,xf);merge(interior,i,xf);merge(glazing,g,xf)
	func finish(key:String,floors:int,kind:int)->ArrayMesh:
		var imp:=ImporterMesh.new();var owner=load("res://moscow_panel_kit.gd")
		for item in [[wall,Slice.panel29_material() if Slice.finish29() else Slice.material(3),"panel_wall"],[trim,owner.fittings(),"actual_profile"],[interior,owner.fittings(),"room_depth"],[glazing,owner.pane(),"glazing"]]:
			var b:Builder=item[0]
			if b.vertices.is_empty():continue
			var ar:Array=[];ar.resize(Mesh.ARRAY_MAX);ar[Mesh.ARRAY_VERTEX]=b.vertices;ar[Mesh.ARRAY_NORMAL]=b.normals;ar[Mesh.ARRAY_COLOR]=b.colors
			var st:=SurfaceTool.new();st.create_from_arrays(ar,Mesh.PRIMITIVE_TRIANGLES);st.index()
			imp.add_surface(Mesh.PRIMITIVE_TRIANGLES,st.commit_to_arrays(),[],{},item[1],String(item[2]))
		imp=preload("res://contact26_mesh.gd").apply(imp,key)
		imp.generate_lods(22.,44.,[])
		var m:=imp.get_mesh();preload("res://contact26_mesh.gd").observe(imp,m,key);var counts:Array=[];var tris:=0
		if Slice.light12():preload("res://far_lod12.gd").attach(imp,m,key)
		for n in imp.get_surface_count():
			tris+=m.surface_get_arrays(n)[Mesh.ARRAY_INDEX].size()/3
			for j in imp.get_surface_lod_count(n):counts.append(imp.get_surface_lod_indices(n,j).size()/3)
		m.set_meta("mainlines_city_lod",counts)
		m.set_meta("mainlines_architecture_kit",{"bays":sections,"window_recesses":windows,"source":"original Moscow panel section; CC0 physical maps"})
		m.set_meta("mainlines_moscow_panels",{"family":"P44T-inspired" if kind==1 else "II49-inspired","floors":floors,"panel_cells":sections,"glazed_apertures":windows,"bay_segments":bay_segments,"loggias":loggias,"open_balconies":open_balconies,"entrances":entrances,"triangles":tris})
		return m
static func building(kind:int,variant:int,dim:Vector2,floors:int)->ArrayMesh:
	var key:="msk_panel_%d_%d_%.1f_%.1f_%d"%[kind,variant,dim.x,dim.y,floors]
	if panels.has(key):return panels[key]
	var a:=Facade.new();var b:Builder=a.wall;var t:Builder=a.trim
	var w:=dim.x-2.0;var d:=dim.y-2.0;var fh:=2.91 if kind==0 else 3.03;var base:=.35;var h:=base+floors*fh
	var panel_palette:=[Color("#c9c7bb"),Color("#bfc4b7"),Color("#b9b9ae"),Color("#c9beab")]
	var tile_palette:=[Color("#a05f45"),Color("#a95f40"),Color("#b36d49"),Color("#9e614c")]
	var cream:=Color("#d8d6ca");var concrete:Color=panel_palette[variant%4];var tile:Color=tile_palette[variant%4]
	var plinth:=Color("#848985") if kind==0 else Color("#827a70")
	b.block(Vector3(0,-2.31,0),Vector3(w+.18,5.25,d+.18),plinth)
	for face in 4:
		var rot:=Basis(Vector3.UP,face*PI*.5);var span:=w if face%2==0 else d;var depth:=d if face%2==0 else w
		var bays:=maxi(3,roundi(span/(2.88 if kind==0 else 3.10)));var bw:=span/bays
		for k in bays:
			var x:=(k+.5)*bw-span*.5;var stack:=k==bays/2
			for floor in floors:
				var seed:=variant*149+k*53+floor*83+face*17
				var origin:=rot*Vector3(x,base+floor*fh,depth*.5)
				var xf:=Transform3D(rot,origin)
				var entry:=floor==0 and face==0 and stack
				var bay_col:=concrete if kind==0 else cream if k%3==0 or stack else tile
				var is_bay:=floor>0 and (k%3==0 or (face%2==1 and k==bays-1)) if kind==1 else floor>0 and face%2==0 and k%3==1
				var blank:=face%2==1 and not is_bay and k%3==1 and kind==0
				var stair:=stack and face==0 and not is_bay and not entry
				a.panel(xf,bw,fh,bay_col,seed,entry,blank,.36 if stair else .78 if is_bay else .65)
				if is_bay:
					var glazed:=kind==1 or posmod(seed,11)>3
					var balcony_color:=cream if kind==1 else Color("#a3aea6").lerp(concrete,.57+float(posmod(seed,4))*.08)
					a.balcony(xf,bw*.91,fh,balcony_color,seed,kind==1,glazed)
			# Rainwater downpipe at end bay; not another balcony stack.
			if k==bays-1 and kind==0:
				var p:=rot*Vector3(x+bw*.32,.24,depth*.5+.04)
				t.cylinder(p,p+Vector3.UP*(h-.26),.046,Color("#7d827b"),8)
	# Real variations in crown, parapet and technical volume. P44T has
	# chamfered/raised white cornice and dark pitched roof panels; II49 flat.
	b.block(Vector3(0,h+.075,0),Vector3(w+.18,.15,d+.18),Color("#757872"))
	for face in 4:
		var rot:=Basis(Vector3.UP,face*PI*.5);var span:=w if face%2==0 else d;var depth:=d if face%2==0 else w
		var p:=rot*Vector3(0,h+.31,depth*.5)
		if face%2==0:b.block(p,Vector3(span+.14,.52,.18),cream if kind==1 else concrete)
		else:b.block(p,Vector3(.18,.52,span+.14),cream if kind==1 else concrete)
	if kind==1:
		var ry:=h+.45;var ridge:=Vector3(0,ry+1.40,0);var a0:=Vector3(-w*.48,ry,-d*.48);var a1:=Vector3(w*.48,ry,-d*.48);var a2:=Vector3(w*.48,ry,d*.48);var a3:=Vector3(-w*.48,ry,d*.48)
		var p0:=ridge+Vector3(-w*.34,0,0);var p1:=ridge+Vector3(w*.34,0,0);var roof:=Color("#747a74")
		b.quad(a0,a1,p1,p0,roof,Vector3(0,.75,-.4));b.quad(a3,p0,p1,a2,roof,Vector3(0,.75,.4))
		b.tri(a0,p0,a3,roof,Vector3(-.6,.6,0));b.tri(a1,a2,p1,roof,Vector3(.6,.6,0))
		for sg in [-1,1]:
			var x:float=sg*w*.26
			b.block(Vector3(x,ry+.55,0),Vector3(2.2,1.22,2.8),cream)
			b.block(Vector3(x,ry+1.18,0),Vector3(2.35,.14,2.95),roof)
	else:
		b.block(Vector3(-w*.21,h+.86,.0),Vector3(w*.36,1.52,d*.31),concrete.darkened(.13))
		b.block(Vector3(-w*.21,h+1.66,.0),Vector3(w*.38,.15,d*.33),Color("#777d78"))
		for j in 3:
			var p:=Vector3((j-1)*w*.22,h+.16,d*.19);t.cylinder(p,p+Vector3.UP*.76,.16,Color("#7c847e"),10);t.cylinder(p+Vector3.UP*.74,p+Vector3.UP*.81,.24,Color("#747a75"),10)
	var m:=a.finish(key,floors,kind);panels[key]=m;return m
