extends Node3D
# A capped visualization of authoritative waiting queues, not an independent spawn system.
const Rail=preload("res://rail.gd")
const CAP=24
var riders:Array=[]
var caches:Dictionary={}
var acc:=0.
var counts:=[0,0,0]
func part(n:Node3D,mesh:Mesh,pos:Vector3):
	var m:=MeshInstance3D.new();m.mesh=mesh;m.position=pos;m.visibility_range_end=110.;n.add_child(m)
func primitive(style:int,kind:int)->Mesh:
	var k:=style*4+kind;if caches.has(k):return caches[k]
	var mat:=StandardMaterial3D.new();mat.roughness=.87
	mat.albedo_color=[Color("#47595e"),Color("#7e5d4b"),Color("#6b6654"),Color("#54516a"),Color("#405952")][style]
	var m:Mesh
	if kind==0:
		var coat:=CapsuleMesh.new();coat.radius=.20;coat.height=.76;coat.radial_segments=8;coat.rings=2;m=coat
	elif kind==1:
		var head:=SphereMesh.new();head.radius=.125;head.height=.27;head.radial_segments=8;head.rings=3;m=head
		mat.albedo_color=[Color("#b28a71"),Color("#c79b80"),Color("#a27860"),Color("#a78976"),Color("#c9a48e")][style]
	else:
		var leg:=CapsuleMesh.new();leg.radius=.083;leg.height=.78;leg.radial_segments=6;leg.rings=1;m=leg;mat.albedo_color=Color("#3a4043")
	m.material=mat;caches[k]=m;return m
func make_person(k:int,i:int)->Node3D:
	var n:=Node3D.new();var style:=(i+2*k)%5;n.name="Waiting_%d_%d"%[k,i]
	part(n,primitive(style,0),Vector3(0,1.08,0));part(n,primitive(style,1),Vector3(0,1.56,0))
	for sign_value in [-1,1]:part(n,primitive(style,2),Vector3(.095*sign_value,.42,.015*sign_value))
	return n
func setup():
	for k in 3:
		var row:Array=[]
		for i in CAP:
			var person:=make_person(k,i);add_child(person);var y:=Rail.q(15,k)*.001-12.-float((i*37+k*13)%115)
			var lateral:=-3.6-float((i*7)%13)*.045
			person.transform=Transform3D(Basis(Vector3.UP,-Rail.yaw(y)+PI*.5+sin(float(i*9))*.23),Rail.pos(y,lateral,1.48))
			person.scale*=.91+float((i*7)%16)*.012;person.visible=false;row.append(person)
		riders.append(row)
	refresh()
func refresh():
	for k in 3:
		var n:=mini(CAP,Rail.q(219,k));counts[k]=n
		for i in CAP:
			var p:Node3D=riders[k][i];p.visible=i<n
func _process(dt):
	acc+=dt
	if acc>=.25 and riders.size()==3:acc=0.;refresh()
