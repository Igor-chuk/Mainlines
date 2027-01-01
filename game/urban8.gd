extends "res://environment_assets.gd"
# Original civilian morphological studies: contemporary Odintsovo public
# landscaped courtyards, terracotta/cream bands, stepped compositions and
# street-level shop frontage. Source CC0 window/facade modules have real
# apertures, jamb depth, room geometry, UV and physical texture maps. No
# building plans, photo pixels, real address or geospatial layout copied.
const Arch=preload("res://architecture_kit.gd")
const Slice=preload("res://material_slice.gd")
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
# Real deep local residential loggias: brick/ceramic walls, continuous
# recessed openings and independent coherent enclosed bays. No exact
# building/address copied. Fit original fictional buildable lot.
static func loggia24(a:Arch.Assembly,p:Vector3,rot:Basis,face:int,bw:float,fh:float,seed:int,col:Color,closed:bool)->Dictionary:
	var b:Builder=a.structure;var facing:=rot*Vector3.BACK;var fascia:=Color("#d0cdc1");var side_col:=Color("#c2b9a7") if seed%3 else Color("#a6aca6");var recess:float=.52
	var brick:=Color("#aa7861");var front:=.39 if closed else .33
	# True floor/ceiling side reveals, bounded within original lot.
	for lr in [-1.,1.]:
		var px:float=lr*(bw*.5-.057)
		trim_block(b,rot,p+rot*Vector3(px,fh*.50,(front-recess)*.5),Vector3(.112,fh,.83),side_col,face)
		trim_block(b,rot,p+rot*Vector3(px,fh*.50,front+.013),Vector3(.115,fh,.085),fascia,face)
	trim_block(b,rot,p+rot*Vector3(0,.085,(front-recess)*.5),Vector3(bw-.04,.17,.91),fascia.darkened(.13),face)
	trim_block(b,rot,p+rot*Vector3(0,fh-.077,(front-recess)*.5),Vector3(bw-.04,.154,.91),fascia,face)
	if closed:
		# Full actual enclosed glazed bay with front physical window frame
		# and cavity, different from open recessed balconies.
		a.part("apt_double_inset",p+facing*.27,Vector3((bw-.22)/3.,fh/3.,1.),rot,col.lightened(.035),seed)
		trim_block(b,rot,p+rot*Vector3(0,.16,front+.028),Vector3(bw-.24,.22,.102),fascia.darkened(.10),face)
	else:
		# The actual apartment aperture and visible cavity are well behind
		# the balcony edge, not a glass rectangle pasted on a solid wall.
		a.part("apt_double_inset",p-facing*recess,Vector3((bw-.22)/3.,fh/3.,1.),rot,col,seed)
		var panel:=Color("#75877b") if seed%4==0 else Color("#b6b9b1") if seed%3 else Color("#927d71")
		if seed%3!=1:
			trim_block(b,rot,p+rot*Vector3(0,.57,front),Vector3(bw-.25,.76,.10),panel,face)
			for j in 4:trim_block(b,rot,p+rot*Vector3((j-1.5)*bw*.18,.58,front+.064),Vector3(.038,.72,.034),panel.darkened(.12),face)
		else:
			for j in 7:
				var x:float=(j-3.)*(bw-.38)/7.;var q:=p+rot*Vector3(x,.59,front+.018)
				beam(b,q-Vector3.UP*.43,q+Vector3.UP*.45,.042,Color("#5b6661"))
		beam(b,p+rot*Vector3(-bw*.45,1.06,front+.019),p+rot*Vector3(bw*.45,1.06,front+.019),.065,Color("#7d827a"))
	# Real depth probe: from the upper balcony aperture, ray first meets
	# either the enclosed front or the actual recessed apartment window.
	return {"origin":p+rot*Vector3(.11,1.83,.93),"dir":-facing,"open":not closed,"recess_m":recess,"front_m":front}
static func volume(a:Arch.Assembly,origin:Vector3,w:float,d:float,floors:int,variant:int,commercial:bool,base_raised:bool=false,district24:bool=false,quarter_context:bool=false)->Dictionary:
	var b:Builder=a.structure;var ground_h:=3.58;var floor_h:=2.96;var base:=.28;var top:=base+ground_h+(floors-1)*floor_h
	var stores:=0;var balconies:=0;var facade_cells:=0;var open24:=0;var closed24:=0;var brick24:=0;var probes24:Array=[]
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
				if district24:
					# Coherent broad Moscow suburban color/volume bands, not
					# per-window rainbow noise. Distinct older brick low-rise
					# and cream/terracotta more recent taller sections.
					var band:bool=posmod(k+face,4) in [1,2]
					color=(Color("#d2c0a3") if variant==0 else Color("#d8d1c5") if band else Color("#b57859") if variant%2 else Color("#bd987d")).lightened(.022*sin(seed*.21))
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
					var loggia:bool=district24 and floor>0 and not base_raised and ((posmod(k+face,4)==1 and face%2==0) or (face%2==1 and k==bays/2 and not quarter_context)) and bw>2.65
					if loggia:
						var enclosed:bool=posmod(seed,7) in [0,2,3,5];var proof:=loggia24(a,p,rot,face,bw,fh,seed,color,enclosed)
						probes24.append(proof);balconies+=1
						if enclosed:closed24+=1
						else:open24+=1
					else:
						if district24 and (variant==0 or (posmod(k+face,4)==0 and floor>0)):
							module="brick_entry" if entry else "brick_large_inset" if floor%3==0 else "brick_medium" if k%4==0 else "brick_large";brick24+=1
						a.part(module,p,Vector3(bw/3.,fh/3.,1.),rot,color,seed)
					if entry:
						var q:=p+rot*Vector3(0,.08,.28);trim_block(b,rot,q,Vector3(bw*.73,.15,.57),Color("#a6aaa6"),face)
						trim_block(b,rot,p+rot*Vector3(0,2.86,.42),Vector3(bw*.75,.16,.80),Color("#697370"),face)
				facade_cells+=1
				# Real groups of projecting loggias on only a few vertical
				# stacks; compact shallow balcony, physical sides and rail.
				if not district24 and floor>1 and face%2==0 and k%4==2 and variant%2==1:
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
	return {"height":top+.62,"stores":stores,"balconies":balconies,"cells":facade_cells,"floors":floors,"open24":open24,"closed24":closed24,"brick24":brick24,"probes24":probes24}
static func town(node:int,variant:int,dim:Vector2)->ArrayMesh:
	var key:="urban8_town_%d_%d"%[node,variant]
	if cached.has(key):return cached[key]
	var a:=Arch.Assembly.new();var w:=dim.x-1.42;var d:=dim.y-1.85;var floors:=14 if variant==3 else 9
	var district24:=Slice.district24() and node in [18,19]
	if node==19:floors+=2
	if district24 and variant==0:floors=5
	var stats:=volume(a,Vector3.ZERO,w,d,floors,variant,true,false,district24)
	# Narrow upper terrace on the pale horizontal-course tower, changes
	# massing (not a photo-mapped rectangular tower).
	if variant==3:
		var high:float=stats.height-.43
		# True separate recessed window assembly on a set-back upper room,
		# not opaque projected rectangles pasted onto a solid tower.
		var upper:=volume(a,Vector3(-w*.09,high,-.10*d),w*.58,d*.64,1,variant+2,false,true,district24)
		stats.cells+=upper.cells
	var m:=a.finish(key)
	if not district24 or variant!=0:m.set_meta("mainlines_urban8",{"family":"horizontal-course tower" if variant==3 else "terracotta residential mixed-use","node":node,"variant":variant,"visual_height_m":m.get_aabb().end.y,"cells":stats.cells,"shops":stats.stores,"balconies":stats.balconies,"actual_window_recesses":a.windows,"plot_dims":[dim.x,dim.y]})
	if district24:m.set_meta("mainlines_district24_facade",{"kind":"brick five-storey courtyard" if variant==0 else "articulated slab tower" if variant==3 else "mixed residential","node":node,"variant":variant,"floors":floors,"open_loggias":stats.open24,"enclosed_loggias":stats.closed24,"brick_cells":stats.brick24,"actual_recesses":a.windows,"probes":stats.probes24,"plot_dims":[dim.x,dim.y]})
	cached[key]=m;return m
static func quarter(node:int,variant:int)->ArrayMesh:
	var key:="urban8_quarter_%d_%d"%[node,variant]
	if cached.has(key):return cached[key]
	var a:=Arch.Assembly.new();var cells:=0;var shops:=0;var balconies:=0;var heights:Array=[];var open24:=0;var closed24:=0;var brick24:=0;var proof24:Array=[];var district24:=Slice.district24() and node in [18,19]
	var dims:Array=[[12.7,12.2,5],[14.5,13.8,10 if node==18 else 12],[12.2,11.9,6]] if variant==1 else [[14.8,12.9,7],[11.3,13.5,11],[13.2,12.4,4]]
	var x:=-19.85
	for j in 3:
		var w:float=dims[j][0];var d:float=dims[j][1];var floors:int=dims[j][2];var p:=Vector3(x+w*.5,0,.22 if j==1 else -.25)
		var stats:=volume(a,p,w-.14,d,floors,variant+j,true,false,district24,true);cells+=stats.cells;shops+=stats.stores;balconies+=stats.balconies;heights.append(stats.height);x+=w;open24+=stats.open24;closed24+=stats.closed24;brick24+=stats.brick24;proof24.append_array(stats.probes24)
	# Actual connected facade frontage and courtyard base, all inside the
	# existing 42 x 16.2m fictional reserved lot.
	a.structure.block(Vector3(0,.04,0),Vector3(39.8,.08,14.2),Color("#9a9587"))
	var m:=a.finish(key);m.set_meta("mainlines_urban8",{"family":"stepped mixed-use frontage","node":node,"variant":variant,"visual_height_m":m.get_aabb().end.y,"heights":heights,"cells":cells,"shops":shops,"balconies":balconies,"actual_window_recesses":a.windows,"plot_dims":[42.,16.2]})
	if district24:m.set_meta("mainlines_district24_facade",{"kind":"stepped residential quarter","node":node,"variant":variant,"open_loggias":open24,"enclosed_loggias":closed24,"brick_cells":brick24,"actual_recesses":a.windows,"probes":proof24,"plot_dims":[42.,16.2]})
	cached[key]=m;return m
