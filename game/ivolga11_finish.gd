extends "res://geometry_common.gd"
# Original visual enamel/body panel art for the exact serial 3.0 profile.
# Alpha on opaque vertex attributes is a material-family tag, NOT opacity.
# Body colour and all previous collision/pose/envelope data remain unchanged.
const PAINT_COLORS=[Color("#e9e9e5"),Color("#c52337"),Color("#ed4d22"),Color("#235b99")]
const BLACK_PAINT=Color("#263138")
const SEAMS=Color("#47525c")
static func panel_line(b:Builder,sg:int,x:float,z0:float,z1:float,y0:float,y1:float):
	# A slim pre-existing shell-joint style bezel, four real angled depth
	# surfaces. Small enough to retain the photographed smooth passenger side.
	var v0:=Vector3(sg*x,y0,z0);var v1:=Vector3(sg*x,y0,z1);var v2:=Vector3(sg*x,y1,z1);var v3:=Vector3(sg*x,y1,z0)
	var pos:=[v0,v1,v2,v3]
	for i in 4:
		var j:=(i+1)%4;var p:Vector3=pos[i];var q:Vector3=pos[j]
		var side:=Vector3(0.,q.z-p.z,-(q.y-p.y)).normalized()*.008
		b.quad(p+side,q+side,q-side,p-side,SEAMS,Vector3(sg,0,0))
		b.quad(p+side,q+side,q+Vector3(sg*(-.005),0,0),p+Vector3(sg*(-.005),0,0),SEAMS.darkened(.10))
static func decorate(b:Builder,a:float,end:float,head:bool,doors:Array,width:float)->Dictionary:
	var start:=a+6.35 if head else a+.30;var seams:=0;var panels:=0
	var spans:Array=[start]
	for door in doors:
		spans.append(door-.80);spans.append(door+.80)
	spans.append(end-.30)
	for sg in [-1,1]:
		for i in range(0,spans.size(),2):
			var z0:float=spans[i];var z1:float=spans[i+1];var l:=z1-z0
			if l<.40:continue
			# Thin lower sill and real over-door roof-edge shed lip, confined
			# to the solid original opaque spans. All apertures stay open.
			for h_ in [1.895,4.003]:
				var p:=Vector3(sg*(width+.009),h_,z0+.025);var q:=Vector3(sg*(width+.009),h_,z1-.025)
				b.quad(p,q,q+Vector3(0,.012,0),p+Vector3(0,.012,0),Color("#677583"),Vector3(sg,0,0));seams+=1
			if l>2.25:
				var count:=mini(2,roundi(l/4.0))
				for j in count:
					var z:=lerpf(z0+.68,z1-.68,(j+.50)/count)
					panel_line(b,sg,width+.012,z-.41,z+.41,1.655,1.845)
					# Tiny independent flush screw caps on the cosmetic cover,
					# not an operational component or maintenance schematic.
					for s in [-1.,1.]:
						var p:=Vector3(sg*(width+.009),1.75,z+s*.34)
						b.cylinder(p,p+Vector3(sg*.008,0,0),.014,Color("#a1a7a9"),10)
					panels+=1
	return {"real_sill_and_eave_segments":seams,"real_panel_covers":panels,"max_projection_m":.017,"visual_only":true}
static func encode_shell(b:Builder)->Dictionary:
	var counts:Dictionary={}
	for i in range(0,b.vertices.size(),3):
		var c:Color=b.colors[i];var q:Vector3=(b.vertices[i]+b.vertices[i+1]+b.vertices[i+2])/3.
		var tag:=.30 # ordinary dark painted mechanical volume
		if c in PAINT_COLORS:tag=1.
		elif c==BLACK_PAINT or c==Color("#172129") or c==Color("#17222a"):tag=.84
		elif c==Color("#20262a") or c==Color("#1b262b") or c==Color("#202932") or c==Color("#151a1c") or c==Color("#151d22"):tag=.46
		elif c.v>.55 and c.r-c.b<.09:tag=.65
		elif q.y>3.98:tag=.14
		elif c==SEAMS or c==Color("#677583"):tag=.46
		for j in 3:
			var r:Color=b.colors[i+j];r.a=tag;b.colors[i+j]=r
		var key:=str(roundi(tag*100.));counts[key]=int(counts.get(key,0))+1
	return counts
static func encode_leaf(b:Builder):
	# Exterior vs interior physically different panel face. Local +X is
	# exterior before the actual leaf's existing mirrored transform.
	for i in range(0,b.vertices.size(),3):
		var c:Color=b.colors[i];var p:Vector3=(b.vertices[i]+b.vertices[i+1]+b.vertices[i+2])/3.
		var tag:=.46 if c==Color("#202932") or c==Color("#1b262b") else 1. if p.x>0. and c in PAINT_COLORS else .65 if c.v>.52 else .30
		if p.x<0. and c.v>.57:tag=.14
		for j in 3:
			var r:Color=b.colors[i+j];r.a=tag;b.colors[i+j]=r
