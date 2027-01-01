extends SceneTree
const Rail=preload("res://rail.gd")
const Land=preload("res://environment_land.gd")
func _initialize():call_deferred("probe")
func probe():
	if not ClassDB.class_exists(&"MainlinesRail"):GDExtensionManager.load_extension("res://mainlines.gdextension")
	Rail.q(230,17);Rail.q(0)
	var st:Array=[];for k in Rail.q(234):st.append({"i":k,"town":Rail.q(235,k),"s":Rail.q(15,k)*.001})
	var trains:Array=[];for k in 3:trains.append({"id":k,"kind":Rail.q(107,k),"lead":Rail.q(100,k)*.001,"platform":Rail.q(242,k),"side":Rail.q(110,k),"active":Rail.q(241,k)})
	print("MAINLINES_REVIEW20_PLAN ",JSON.stringify({"stations":st,"trains":trains}));quit()
