extends RefCounted
# Original visual-only civic platform modules. Same fictional platform
# envelope, underlying masonry and passenger walking plane as before.
# No reconstruction of operating infrastructure or track engineering.
const G=preload("res://environment_assets.gd")
const S=preload("res://material_slice.gd")
static var cache:Dictionary={}
static func deck(well:bool)->ArrayMesh:
	var key:="platform20_well" if well else "platform20_full"
	if cache.has(key):return cache[key]
	var b:=G.Builder.new();var width:=1.25 if well else 4.35;var inner:=width-.18;var count:=2 if well else 7
	var pitch:=inner/count;var zsections:Array=[-1.,-.51,-.02,.475,1.]
	var tiles:=0;var joints:=0;var mineral25:=S.daylight25()
	# Existing substrate stays at 1.4625. This continuous mortar bed
	# is under the separate genuine bevel faces and exact original
	# boarding height, with no overlapping photographed paving grid.
	# Keep real mortar and original structural deck. The newer finish
	# uses a filled mineral joint at 1.469m, 6mm under nominal top;
	# broad dark low seams are removed, not painted over.
	b.block(Vector3(0,1.4675 if mineral25 else 1.464,0),Vector3(inner,.003,1.999),Color("#7b7d77" if mineral25 else "#777973"))
	for j in 4:
		var gap:=.0025 if mineral25 else .0035
		var z0:float=zsections[j]+gap;var z1:float=zsections[j+1]-gap
		for i in count:
			var x0:float=-inner*.5+i*pitch+gap;var x1:float=-inner*.5+(i+1)*pitch-gap
			var h:=1.475+.0012*sin(i*3.79+j*5.7)
			var col:=Color("#a3a6a4").lightened(.047*sin(i*6.37+j*3.85)).darkened(.021*float((i+j)%3))
			if S.perspective23():col=Color("#82847f").lightened(.028*sin(i*6.37+j*3.85)).darkened(.017*float((i+j)%3))
			var d:=.0027 if mineral25 else .0055;var l:=1.4688 if mineral25 else 1.465
			var a:=Vector3(x0,l,z0);var q:=Vector3(x1,l,z0);var c:=Vector3(x1,l,z1);var e:=Vector3(x0,l,z1)
			var v:=Vector3(x0+d,h,z0+d);var w:=Vector3(x1-d,h,z0+d);var u:=Vector3(x1-d,h,z1-d);var t:=Vector3(x0+d,h,z1-d)
			b.quad(v,w,u,t,col,Vector3.UP)
			b.quad(a,q,w,v,col.darkened(.055 if mineral25 else .19));b.quad(q,c,u,w,col.darkened(.055 if mineral25 else .17));b.quad(c,e,t,u,col.darkened(.055 if mineral25 else .20));b.quad(e,a,v,t,col.darkened(.055 if mineral25 else .18));tiles+=1
		joints+=1
	# Actual coping joins the smooth masonry below. Keep the existing
	# tactile/warning stripe untouched and all protrusions out of berth.
	for sg in [-1.,1.]:
		var x:float=sg*(width*.5-.045)
		for j in 4:
			var mid:float=(zsections[j]+zsections[j+1])*.5;var len:float=zsections[j+1]-zsections[j]-.008
			G.beveled(b,Vector3(x,1.468,mid),Vector3(.085,.012,len),.004,Color("#b9b8ae").darkened(.02*(j%3)))
	var mesh:=b.finalize(key);mesh.surface_set_material(0,S.civic18_surface(0))
	mesh.set_meta("mainlines_platform20",{"width_m":width,"module_length_m":2.,"tiles":tiles,"physical_joints":joints,"nominal_floor_m":1.47,"max_tile_height_m":1.4762,"substrate_m":1.4625,"real_beveled_tiles":true,"fictional_visual":true,"mineral25":mineral25,"mortar_top_m":1.469 if mineral25 else 1.4655,"joint_gap_m":.005 if mineral25 else .007})
	cache[key]=mesh;return mesh
