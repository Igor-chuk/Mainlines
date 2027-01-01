extends RefCounted
const G=preload("res://environment_assets.gd")
const Slice=preload("res://material_slice.gd")
static var cached:Dictionary={}
# Real independent platform wall and coping modules, in the same fictional
# clearance and playable dimensions as the existing voxel slabs. No change
# to track alignment, boarding plane, station length or walk topology.
static func mesh_for(key:String)->ArrayMesh:
	if cached.has(key):return cached[key]
	var well:=key=="platform8_well";var width:=1.25 if well else 4.35;var half:=width*.5
	var b:=G.Builder.new();var core:=Color("#a2a19a");var face:=Color("#b2b0a7");var coping:=Color("#c1c0b7")
	if Slice.platform20():
		# Distinct mineral coping and damp shaded retaining face, not
		# a single pale slab. Existing exact clearance remains intact.
		core=Color("#696b65");face=Color("#7e817b");coping=Color("#b1b2a7")
	if Slice.perspective23() and not well:
		# Visually convincing lifted deck instead of an uninterrupted solid
		# masonry wall. Original walking envelope and floor stay fixed.
		var mineral:=Color("#777971");var face23:=Color("#96958b");var cap:=Color("#9b9b91")
		# Genuine shallow slab at the previous exact substrate top, plus
		# recessed paired support ribs and separate visibly open bays.
		b.block(Vector3(0,1.309,0),Vector3(width-.13,.246,2.),mineral)
		for sg in [-1.,1.]:
			G.beveled(b,Vector3(sg*(half-.077),1.318,0),Vector3(.154,.242,1.986),.014,face23)
			G.beveled(b,Vector3(sg*1.51,.49,0),Vector3(.51,1.43,.57),.04,face23.darkened(.11))
			G.beveled(b,Vector3(sg*1.51,-.137,0),Vector3(.72,.18,.79),.026,mineral.darkened(.20))
			G.beveled(b,Vector3(sg*1.51,1.13,0),Vector3(.68,.245,.72),.032,mineral)
			G.beveled(b,Vector3(sg*(half-.11),1.432,0),Vector3(.220,.061,1.975),.009,cap)
		# Actual cross-deck support, separate from open side bays.
		b.block(Vector3(0,1.129,0),Vector3(3.68,.176,.52),mineral.darkened(.10))
		b.block(Vector3(0,1.432,0),Vector3(width-.44,.061,1.975),cap.darkened(.025))
		var out:=b.finalize(key);out.surface_set_material(0,Slice.material(20))
		out.set_meta("mainlines_platform8",{"actual_width_m":width,"length_m":2.,"old_substrate_top_m":1.4625,"old_floor_m":1.47,"face_panel_rows":0,"well_width_m":1.25,"new_physical_mesh":true,"actual_open_span23":true,"open_bay_width_m":1.43,"deck_thickness_m":.246,"piers":2})
		cached[key]=out;return out
	# Underlying slab remains dimensionally within the old platform envelope.
	b.block(Vector3(0,.61,0),Vector3(width-.12,1.66,2.0),core)
	for sg in [-1.,1.]:
		for j in 2:
			var z:float=-.50+j;var col:=face.darkened(.036*(j%2))
			# Bevels, real mortar gaps and weathered base panels. All top faces
			# use the same height as the old substrate below the actual pavers.
			for row in 3:
				G.beveled(b,Vector3(sg*(half-.034),.20+.442*row,z),Vector3(.069,.425,.982),.017,col.darkened(.10 if row==0 else .024*(row%2)))
			b.block(Vector3(sg*(half-.054),-.098,z),Vector3(.090,.20,.984),core.darkened(.24))
		# Actual coping separate from the center of the top deck; no
		# overlapping coplanar cap. The warning strip and tactile shapes
		# still use their original actual heights and true geometry.
		G.beveled(b,Vector3(sg*(half-.11),1.432,0),Vector3(.220,.061,1.975),.009,coping)
	b.block(Vector3(0,1.432,0),Vector3(width-.44,.061,1.975),coping.darkened(.023))
	var mesh:=b.finalize(key);mesh.surface_set_material(0,Slice.material(20))
	mesh.set_meta("mainlines_platform8",{"actual_width_m":width,"length_m":2.,"old_substrate_top_m":1.4625,"old_floor_m":1.47,"face_panel_rows":3,"well_width_m":1.25,"new_physical_mesh":true});cached[key]=mesh;return mesh
