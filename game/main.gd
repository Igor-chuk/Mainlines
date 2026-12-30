extends Node3D
const Rail=preload("res://rail.gd")
func _ready():
	if not ClassDB.class_exists(&"MainlinesRail"):
		var status:=GDExtensionManager.load_extension("res://mainlines.gdextension")
		if not ClassDB.class_exists(&"MainlinesRail"):
			printerr("No native rail class: ",status)
			get_tree().quit(17)
			return
	Rail.q(0)
	print("MAINLINES_NATIVE ",Engine.get_version_info().string," route_m=",Rail.q(14)*.001)
	get_tree().quit()
