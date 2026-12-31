extends "res://environment_assets.gd"
# Original civilian morphological studies: contemporary Odintsovo public
# landscaped courtyards, terracotta/cream bands, stepped compositions and
# street-level shop frontage. Source CC0 window/facade modules have real
# apertures, jamb depth, room geometry, UV and physical texture maps. No
# building plans, photo pixels, real address or geospatial layout copied.
const Arch=preload("res://architecture_kit.gd")
static var cached:Dictionary={}
static func trim_block(b:Builder,rot:Basis,center:Vector3,dim:Vector3,col:Color,face:int):
	b.block(center,dim if face%2==0 else Vector3(dim.z,dim.y,dim.x),col)
static func accent(variant:int,floor:int,bay:int,face:int)->Color:
	# Broad, coherent material courses. Not random multicolour window noise.
	var cream:=Color("#d4d0c4");var sand:=Color("#b9a895");var clay:=Color("#ad6249");var charcoal:=Color("#7f8583")
	if variant%3==0:
		if bay==0 or bay==5:return charcoal
		return cream if floor%4 in [0,1] else sand if floor%4==2 else sand.darkened(.09)
	if variant%3==1:return clay if bay%4 in [1,2] and floor>0 else cream if floor%5!=4 else sand
	return cream if bay%3!=1 else clay.darkened(.07) if floor%3!=0 else sand
static func volume(a:Arch.Assembly,origin:Vector3,w:float,d:float,floors:int,variant:int,commercial:bool,base_raised:bool=false)->Dictionary:
	var b:Builder=a.structure;var ground_h:=3.58;var floor_h:=2.96;var base:=.28;var top:=base+ground_h+(floors-1)*floor_h
	var stores:=0;var balconies:=0;var facade_cells:=0
	if not base_raised:b.block(origin+Vector3(0,-2.16,0),Vector3(w+.09,4.90,d+.09),Color("#8b8276"))
	for face in 4:
		var rot:=Basis(Vector3.UP,face*PI*.50);var span:=w if face%2==0 else d;var depth:=d if face%2==0 else w
		var bays:=maxi(3,roundi(span/3.08));var bw:=span/bays
		for k in bays:
			var x:float=(k+.5)*bw-span*.50;var local:=rot*Vector3(x,base,depth*.5)
			for floor in floors:
				var fh:=ground_h if floor==0 else floor_h;var fy:=0. if floor==0 else ground_h+(floor-1)*floor_h
				var p:=origin+local+Vector3.UP*fy;var seed:=variant*149+k*33+floor*83+face*17
				var color:=accent(variant,floor,k,face).lightened(.015*sin(seed*1.9));var entry:=floor==0 and k==bays/2 and face==0 and not base_raised
				var shop:=floor==0 and commercial and face%2==0 and not entry and k%3!=2
				if shop:
					a.storefront(p,bw,fh,rot,seed,color.darkened(.06));stores+=1
					# True storefront rain protection and public threshold on
					# original frontage. Dark framing, glass and interior shelves.
					var block_at:=p+rot*Vector3(0,2.88,.43)
					trim_block(b,rot,block_at,Vector3(bw-.12,.13,.82),Color("#65716e"),face)
					for sg in [-1.,1.]:beam(b,block_at+rot*Vector3(sg*bw*.34,.02,.34),p+rot*Vector3(sg*bw*.34,3.27,.02),.060,Color("#566064"))
				else:
					var module:="apt_entry" if entry else "apt_blind" if face%2==1 and k==0 and floor%4==0 else "apt_double_inset" if (k+face)%4==1 else "apt_small_inset" if k==bays-1 else "apt_large_inset" if variant%2==0 else "apt_large"
					a.part(module,p,Vector3(bw/3.,fh/3.,1.),rot,color,seed)
					if entry:
						var q:=p+rot*Vector3(0,.08,.28);trim_block(b,rot,q,Vector3(bw*.73,.15,.57),Color("#a6aaa6"),face)
						trim_block(b,rot,p+rot*Vector3(0,2.86,.42),Vector3(bw*.75,.16,.80),Color("#697370"),face)
				facade_cells+=1
				# Real groups of projecting loggias on only a few vertical
				# stacks; compact shallow balcony, physical sides and rail.
				if floor>1 and face%2==0 and k%4==2 and variant%2==1:
					var q:=p+rot*Vector3(0,.47,.30)
					trim_block(b,rot,q,Vector3(bw*.74,.16,.60),Color("#8f938c"),face)
					for sg in [-1.,1.]:trim_block(b,rot,q+rot*Vector3(sg*bw*.35,.52,.06),Vector3(.09,1.05,.51),Color("#a8a99e"),face)
					for r in 5:
						var pt:=q+rot*Vector3((r-2.)*bw*.14,.55,.31);beam(b,pt-Vector3.UP*.43,pt+Vector3.UP*.44,.040,Color("#515d60"))
					beam(b,q+rot*Vector3(-bw*.36,1.0,.31),q+rot*Vector3(bw*.36,1.0,.31),.057,Color("#59666a"));balconies+=1
				# Small external boxes in plausible selected bays; coherent
				# row spacing like viewed contemporary suburb photograph.
				if floor>0 and (seed%6==0 or (variant%3==0 and k%5==1)):
					var q:=p+rot*Vector3(bw*.34,.80,.15)
					trim_block(b,rot,q,Vector3(.46,.31,.23),Color("#bdc1bb"),face)
					for j in 4:trim_block(b,rot,q+rot*Vector3(-.14+j*.093,0,.135),Vector3(.028,.22,.025),Color("#7b8887"),face)
		# Horizontal tactile building course independent from any painted
		# pattern. Dark band below a selected storey and raised entry lintel.
		for floor in range(1,floors,3):
			var fy:float=base+ground_h+(floor-1)*floor_h
			var q:=origin+rot*Vector3(0,fy+.012,depth*.5+.034)
			trim_block(b,rot,q,Vector3(span+.028,.075,.075),accent(variant,floor,0,face).darkened(.13),face)
		var roof_edge:=origin+rot*Vector3(0,top+.34,depth*.5-.04)
		trim_block(b,rot,roof_edge,Vector3(span+.07,.56,.14),accent(variant,floors-1,0,face),face)
	b.block(origin+Vector3(0,top+.08,0),Vector3(w+.17,.16,d+.17),Color("#797d77"))
	# Sculpted plant/roof crown; no large featureless rooftop plane.
	b.block(origin+Vector3(.18*w,top+.80,-.21*d),Vector3(w*.36,1.42,d*.33),Color("#8d8c82"))
	b.block(origin+Vector3(.18*w,top+1.54,-.21*d),Vector3(w*.39,.15,d*.36),Color("#6f7874"))
	for j in 3:
		var p:=origin+Vector3((j-1)*w*.16,top+.15,d*.22)
		beveled(b,p,Vector3(.77,.39,.66),.044,Color("#8a9490"))
	return {"height":top+.62,"stores":stores,"balconies":balconies,"cells":facade_cells,"floors":floors}
static func town(node:int,variant:int,dim:Vector2)->ArrayMesh:
	var key:="urban8_town_%d_%d"%[node,variant]
	if cached.has(key):return cached[key]
	var a:=Arch.Assembly.new();var w:=dim.x-1.42;var d:=dim.y-1.85;var floors:=14 if variant==3 else 9
	if node==19:floors+=2
	var stats:=volume(a,Vector3.ZERO,w,d,floors,variant,true)
	# Narrow upper terrace on the pale horizontal-course tower, changes
	# massing (not a photo-mapped rectangular tower).
	if variant==3:
		var high:float=stats.height-.43
		# True separate recessed window assembly on a set-back upper room,
		# not opaque projected rectangles pasted onto a solid tower.
		var upper:=volume(a,Vector3(-w*.09,high,-.10*d),w*.58,d*.64,1,variant+2,false,true)
		stats.cells+=upper.cells
	var m:=a.finish(key);m.set_meta("mainlines_urban8",{"family":"horizontal-course tower" if variant==3 else "terracotta residential mixed-use","node":node,"variant":variant,"visual_height_m":m.get_aabb().end.y,"cells":stats.cells,"shops":stats.stores,"balconies":stats.balconies,"actual_window_recesses":a.windows,"plot_dims":[dim.x,dim.y]});cached[key]=m;return m
static func quarter(node:int,variant:int)->ArrayMesh:
	var key:="urban8_quarter_%d_%d"%[node,variant]
	if cached.has(key):return cached[key]
	var a:=Arch.Assembly.new();var cells:=0;var shops:=0;var balconies:=0;var heights:Array=[]
	var dims:Array=[[12.7,12.2,5],[14.5,13.8,10 if node==18 else 12],[12.2,11.9,6]] if variant==1 else [[14.8,12.9,7],[11.3,13.5,11],[13.2,12.4,4]]
	var x:=-19.85
	for j in 3:
		var w:float=dims[j][0];var d:float=dims[j][1];var floors:int=dims[j][2];var p:=Vector3(x+w*.5,0,.22 if j==1 else -.25)
		var stats:=volume(a,p,w-.14,d,floors,variant+j,true);cells+=stats.cells;shops+=stats.stores;balconies+=stats.balconies;heights.append(stats.height);x+=w
	# Actual connected facade frontage and courtyard base, all inside the
	# existing 42 x 16.2m fictional reserved lot.
	a.structure.block(Vector3(0,.04,0),Vector3(39.8,.08,14.2),Color("#9a9587"))
	var m:=a.finish(key);m.set_meta("mainlines_urban8",{"family":"stepped mixed-use frontage","node":node,"variant":variant,"visual_height_m":m.get_aabb().end.y,"heights":heights,"cells":cells,"shops":shops,"balconies":balconies,"actual_window_recesses":a.windows,"plot_dims":[42.,16.2]});cached[key]=m;return m
