extends "res://geometry_common.gd"
# Stable runtime API. Each prototype has its own independent surface construction.
const ES=preload("res://geometry_es2g.gd")
const IV=preload("res://geometry_ivolga.gd")
const IV8=preload("res://geometry_ivolga8.gd")
const KES=preload("res://geometry_kestrel.gd")
const SAP=preload("res://geometry_sapsan.gd")
const REG=preload("res://geometry_regional9.gd")
const T116=preload("res://geometry_2te116.gd")
const TE=preload("res://geometry_2te25km.gd")
static func emu_car(axis_len:float,head:bool,panto:bool)->Dictionary:
	return ES.emu_car(axis_len,head,panto)
static func door_leaf()->Dictionary:
	return ES.door_leaf()
static func diesel()->Dictionary:
	return TE.diesel()
static func bogie(emu:bool,hopp:bool=false,articulated:bool=false)->ArrayMesh:
	if emu:return ES.es2g_detailed_bogie(articulated)
	if not hopp:return TE.te25_detailed_bogie(articulated)
	return hopper_bogie(articulated)

# Digits / arc are authored on the original LCD plane; no floating HUD.
# Generate on integer transitions only and reuse across trains and sessions.
static func speed_face(emu:bool,kmh:int)->ArrayMesh:
	kmh=clampi(kmh,0,180)
	var key:="speed_%d_%d"%[int(emu),kmh]
	if saved.has(key):return saved[key]
	var b:=Builder.new()
	if emu:
		var s:Array=saved.es_speed_anchor;var c:=Vector2(s[1],s[2])
		var ang:=PI*(1.17-1.34*minf(1.,kmh/160.))
		ES.es2g_screen_line(b,s[0],c+Vector2(cos(ang),sin(ang))*s[3]*.56,c+Vector2(cos(ang),sin(ang))*s[3]*.88,.0035,Color("#eaf1dd"))
		ES.es2g_ui_text(b,s[0],s[1],s[2]-.005,str(kmh),.0105,Color("#d0e7dc"))
	else:
		var f:Array=saved.te_speed_anchor;var ang:=lerpf(-2.36,2.36,minf(1.,kmh/120.))
		var d:=Vector2(sin(ang),cos(ang))
		TE.te25_line(b,f,d*.030,d*.087,.0025,Color("#cbd8d4"),.006)
		TE.te25_label_center(b,f,str(kmh),0,-.022,.027,Color("#d7e7d4"),.005)
	var m:=b.finalize(key);saved[key]=m;return m
