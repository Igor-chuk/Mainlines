extends SceneTree
const Land=preload("res://environment_land.gd")
const Rail=preload("res://rail.gd")
const R=preload("res://civic_relief27.gd")
func _initialize():
	if not ClassDB.class_exists(&"MainlinesRail"):GDExtensionManager.load_extension("res://mainlines.gdextension")
	Rail.q(230,17)
	var l=Land.new();l.setup()
	for p in l.district28_plan.get("lots",[]):print("DISTRICT28_LOT ",p)
	for a in l.relief27_public_footprints:
		print("AREA ",a.node," ",a.mark," bounds ",a.bounds," tile ",l.tile_plan.get(Vector2i(floori(a.bounds.get_center().x/128.),floori(a.bounds.get_center().y/128.)),{}).get("id",-1))
		if a.node!=18 or a.mark>500.:continue
		print("CENTER GRID: columns x=-100..180 step4, rows z=-28..-192 step4. . clear; R railway distance<24; r 24..38; X synthetic station reserve; P public; L landmark; S emitted street; H parallel road; W water")
		for z in range(-28,-193,-4):
			var s:=""
			for x in range(-100,181,4):
				var p:=Vector3(x,0,z);var key:=Vector2i(floori(p.x/128.),floori(p.z/128.));var refs:Array=l.tile_plan.get(key,{}).get("refs",[]);var n:=l.nearest(p,refs)
				var a0:=R.blocked(Rect2(Vector2(x-.1,z-.1),Vector2(.2,.2)),l.relief27_public_footprints,.12)
				s+="P" if a0 else "R" if n[0]<24. else "X" if not l.station_landscape_clear(p,.45) else "L" if l.reserved(p,.7) else "W" if not l.river_hit(p).is_empty() else "S" if not l.flank_street_clear(p,refs) else "H" if l.road_reserve(n,4.7) else "r" if n[0]<38. else "."
			print(z," ",s)
		for st in l.towns:
			if st.centre.distance_to(Vector3(50,st.centre.y,-80))<300.:print("ST ",st.node," mark ",st.mark," center ",st.centre," side ",st.visual_side," forward ",-st.basis.z)
		for m in l.landmarks:
			if m.p.distance_to(Vector3(50,m.p.y,-80))<300.:print("LM ",m.node," center ",m.p," radius ",m.radius)
		for p in l.relief27_frontage_plan:print("OLD LOT ",p)
	quit()
