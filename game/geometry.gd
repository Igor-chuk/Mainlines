extends "res://geometry_common.gd"
# Stable runtime API. Each prototype has its own independent surface construction.
const ES=preload("res://geometry_es2g.gd")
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
