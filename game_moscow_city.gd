extends "res://city_builder.gd"

const Armory = preload("res://game_moscow_armory.gd")
const Geo = preload("res://game_moscow_geography.gd")
const STREETS_X = Geo.STREETS_X
const STREETS_Z = Geo.STREETS_Z
const BANK_STEP = 8
const DISTRICT_ROOFS = ["msk_slate","msk_green_roof","msk_copper","msk_slate"]
const DISTRICT_WALLS = ["msk_apricot","msk_cream","msk_sage","msk_red","msk_blue"]

var sidewalks: Array[PackedVector2Array] = []

func install() -> void:
	name = "MoscowCityscape"
	palette.merge({
		"msk_slate":"506171","msk_green_roof":"496765","msk_copper":"845d4d",
		"msk_apricot":"d6a685","msk_cream":"ded3b9","msk_sage":"a8b6a3",
		"msk_red":"ad7a72","msk_blue":"a1afb8","msk_asphalt":"3e4a53",
		"msk_grass":"77936d","msk_curb":"acaaa0","msk_cobbles":"aaa092",
		"msk_rail":"354959","msk_river":"487481","msk_river_day":"79a2ab",
		"msk_lantern":"f5daaa","glass_federation":"49758c","glass_evolution":"76b1bf",
		"glass_tower_blue":"638aa2","glass_tower_dark":"37586e","glass_tower_green":"558784",
		"glass_tower_bronze":"a67b60","msk_rib":"b3bec3","msk_stone":"bdc6c3",
		"msk_storefront":"69505a","msk_brass":"ac8b62","msk_flower":"c78c81",
	})
	mat("msk_lantern").emission_enabled = true
	mat("msk_lantern").emission = Color("f0c58a")
	mat("msk_lantern").emission_energy_multiplier = .47
	make_terrain()
	make_streets()
	make_river()
	make_financial_district()
	make_arbat()
	make_historic_links()
	make_squares()
	make_neighborhoods()
	flush()
	for batch in get_children():
		if batch is MultiMeshInstance3D and batch.material_override!=null:
			var finish = batch.material_override.resource_name
			if finish in ["lane","msk_rib","msk_river_day","msk_lantern"] or str(finish).begins_with("glass_"):
				batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	batches.clear()

func set_snow_cover(coverage: float) -> void:
	for key in ["msk_grass","paving","msk_stone","msk_asphalt","msk_slate"]:
		if not materials.has(key): continue
		var weight = {"msk_grass":.90,"paving":.69,"msk_stone":.55,"msk_asphalt":.16,"msk_slate":.49}[key]
		materials[key].albedo_color = Color(palette[key]).lerp(Color("e4edf4"),coverage*weight)

func make_terrain() -> void:
	bank_strip(0,0.0,"msk_grass",true)
	bank_strip(2,0.0,"msk_grass",true)
	box(Vector3(0,-.48,-585),Vector3(1200,.90,287),"msk_grass")
	box(Vector3(0,-.48,590),Vector3(1200,.90,260),"msk_grass")
	for side in [-1.0,1.0]:
		var edges = Geo.banks(side*600.0)
		box(Vector3(side*785,-.48,(-440.0+edges.x)*.5),Vector3(370,.90,edges.x+440.0),"msk_grass")
		box(Vector3(side*785,-.48,(460.0+edges.y)*.5),Vector3(370,.90,460.0-edges.y),"msk_grass")
		for j in range(9):
			var p = Vector2(side*(633+fposmod(j*11,58)),-380+j*91)
			if Geo.dry(p,18.0):
				box(Vector3(p.x,3.6,p.y),Vector3(20+fposmod(j*7,20),9+fposmod(j*3,7),37),"msk_sage")

func bank_strip(section: int,height: float,finish: String,walkable: bool = false) -> MeshInstance3D:
	var surface = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var boundaries := PackedFloat32Array()
	for x in range(-600,601,BANK_STEP): boundaries.append(x)
	var wells: Array[Rect2] = []
	if walkable:
		for station in Geo.metro_sites():
			var opening := Geo.metro_well(station)
			var edges := Geo.banks(station.x)
			if (section==0 and opening.end.y<edges.x) or (section==2 and opening.position.y>edges.y):
				wells.append(opening)
				boundaries.append(opening.position.x)
				boundaries.append(opening.end.x)
	boundaries.sort()
	for i in range(boundaries.size()-1):
		var x := boundaries[i]
		var next_x := boundaries[i+1]
		if is_equal_approx(x,next_x): continue
		var start = Geo.banks(x)
		var end = Geo.banks(next_x)
		var lower = Vector2(-440,start.x) if section==0 else (start if section==1 else Vector2(start.y,460))
		var upper = Vector2(-440,end.x) if section==0 else (end if section==1 else Vector2(end.y,460))
		var slice_x := (x+next_x)*.5
		var spans: Array[Rect2] = []
		for well in wells:
			if slice_x>well.position.x and slice_x<well.end.x: spans.append(well)
		spans.sort_custom(func(a: Rect2,b: Rect2): return a.position.y<b.position.y)
		for well in spans:
			quad(surface,Vector3(x,height,lower.x),Vector3(x,height,well.position.y),
				Vector3(next_x,height,well.position.y),Vector3(next_x,height,upper.x))
			lower.x = well.end.y
			upper.x = well.end.y
		quad(surface,Vector3(x,height,lower.x),Vector3(x,height,lower.y),Vector3(next_x,height,upper.y),Vector3(next_x,height,upper.x))
	surface.generate_normals()
	var mesh = surface.commit()
	var visual = MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = mat(finish)
	add_child(visual)
	if walkable:
		var body = StaticBody3D.new()
		body.name = "BankGround"
		var collision = CollisionShape3D.new()
		collision.shape = mesh.create_trimesh_shape()
		body.add_child(collision)
		add_child(body)
	return visual

func make_streets() -> void:
	for x in STREETS_X:
		var edge = Geo.banks(x)
		road(Vector2(x,-432),Vector2(x,edge.x-9.0),18.0 if x in [-455.0,105.0,490.0] else 14.8)
		var end = 315.0 if x < -458.0 else 450.0
		road(Vector2(x,edge.y+9.0),Vector2(x,end),16.0)
	for z in STREETS_Z:
		if z==38.0:
			dry_road(Vector2(-591,z),Vector2(-255,z),16.8)
			dry_road(Vector2(58,z),Vector2(112,z),16.8)
			dry_road(Vector2(485,z),Vector2(591,z),16.8)
		else:
			var west = -455.0 if z>=325 else -591.0
			dry_road(Vector2(west,z),Vector2(591,z),22.0 if z in [-94.0,192.0] else 15.0)
	road(Vector2(-532,429),Vector2(-455,425),13)
	road(Geo.BOULEVARD_BEGIN,Geo.BOULEVARD_END,24.0)
	for station in Geo.metro_sites():
		for side in [-1.0,1.0]:
			box(station+Vector3(side*10.075,.052,0),Vector3(9.35,.104,25.0),"paving")
			box(station+Vector3(0,.052,side*9.35),Vector3(10.8,.104,6.30),"paving")
		box(station+Vector3(0,.050,-15.5),Vector3(12.0,.100,13.0),"paving")
	for x in [-455.0,-300.0,-165.0,105.0,490.0]:
		for z in [-292.0,-198.0,-94.0,192.0,325.0]:
			if Geo.dry(Vector2(x,z),14): crossing(x,z)

func dry_road(start: Vector2,finish: Vector2,width: float) -> void:
	for part in Geo.dry_sections(start,finish,width*.5+4.5):
		road(part[0],part[1],width)

func road(start: Vector2,finish: Vector2,width: float) -> void:
	if start.distance_squared_to(finish)<49.0: return
	var direction = (finish-start).normalized()
	var side = Vector2(-direction.y,direction.x)
	var center = (start+finish)*.5
	var length = start.distance_to(finish)
	var orient = atan2(direction.x,direction.y)
	box(Vector3(center.x,.036,center.y),Vector3(width,.072,length),"msk_asphalt",orient)
	var roadbed: StaticBody3D = solid(Vector3(center.x,-.153,center.y),Vector3(width,.45,length),orient)
	roadbed.set_meta("moscow_road",true)
	for edge in [-1.0,1.0]:
		var p = center+side*(width*.5+1.9)*edge
		box(Vector3(p.x,.052,p.y),Vector3(3.8,.104,length),"paving",orient)
		var inset = minf(9.0,length*.22)
		sidewalks.append(PackedVector2Array([p-direction*(length*.5-inset),p+direction*(length*.5-inset)]))
		var stripe = center+side*(width*.5-.48)*edge
		box(Vector3(stripe.x,.077,stripe.y),Vector3(.13,.011,length),"lane",orient)
	for i in range(int(length/13.0)):
		var p = start+direction*(8.0+i*13.0)
		if STREETS_X.any(func(x): return absf(x-p.x)<12) and absf(direction.x)>.5: continue
		if STREETS_Z.any(func(z): return absf(z-p.y)<13) and absf(direction.y)>.5: continue
		box(Vector3(p.x,.078,p.y),Vector3(.16,.012,5.8),"lane",orient)
	for i in range(int(length/52.0)):
		var p = start+direction*(28.0+i*52.0)+side*(width*.5+1.2)
		if p.x>113 and p.x<482 and p.y>-87 and p.y<190: continue
		if Geo.SOUTHWEST.has_point(p): continue
		if Geo.metro_sites().any(func(s): return p.distance_squared_to(Vector2(s.x,s.z))<169): continue
		street_lamp(Vector3(p.x,.05,p.y),orient)

func crossing(x: float,z: float) -> void:
	for side in [-1.0,1.0]:
		for i in range(7):
			box(Vector3(x-5.4+i*1.8,.087,z+side*12.0),Vector3(.77,.016,2.7),"white")
			box(Vector3(x+side*11.0,.087,z-5.4+i*1.8),Vector3(2.7,.016,.77),"white")

func street_lamp(at: Vector3,rot: float = 0.0) -> void:
	cylinder(at+Vector3.UP*2.54,.074,5.08,"msk_rail",8)
	var arm = Vector3(0,.04,-1.11).rotated(Vector3.UP,rot)
	beam(at+Vector3.UP*5.05,at+Vector3.UP*5.05+arm,.08,.08,"msk_rail")
	box(at+Vector3.UP*5.06+arm,Vector3(.49,.16,.27),"msk_lantern",rot)

func make_river() -> void:
	var water = bank_strip(1,Geo.RIVER_WATER,"msk_river")
	var ripple = Shader.new()
	ripple.code = """
		shader_type spatial;
		varying vec2 river;
		void vertex() { river = (MODEL_MATRIX * vec4(VERTEX,1.0)).xz; }
		void fragment() {
			float swells = sin(river.x*.12+river.y*.56+TIME*.58) * sin(river.y*.23-river.x*.09-TIME*.46);
			float wake = pow(max(0.0,swells),5.0);
			ALBEDO = mix(vec3(.061,.152,.187),vec3(.195,.325,.342),wake*.72);
			ROUGHNESS = .41;
			SPECULAR = .36;
		}
		"""
	var material = ShaderMaterial.new()
	material.shader = ripple
	water.material_override = material
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for side in [-1.0,1.0]:
		var bank = int(side>0)
		for x in range(-600,600,BANK_STEP):
			var next_x = x+BANK_STEP
			var from = Vector2(x,Geo.banks(x)[bank])
			var to = Vector2(next_x,Geo.banks(next_x)[bank])
			var mid = (from+to)*.5
			var gangway_entry = Geo.RIVER_DOCKS.any(func(d): return d[2]==bank and absf(mid.x-d[1])<8.1)
			if not gangway_entry:
				waterfront(from+Vector2(0,side*.56),to+Vector2(0,side*.56),-2.095,4.6,1.14,"msk_stone",true)
			waterfront(from+Vector2(0,side*4.9),to+Vector2(0,side*4.9),.083,.166,9.5,"msk_cobbles",false)
			if not gangway_entry and not Geo.BRIDGES.any(func(b): return absf(mid.x-b[0])<float(b[1])*.5+2.7):
				waterfront(from+Vector2(0,side*.64),to+Vector2(0,side*.64),.64,1.10,.24,"msk_rail",true)
		for x in range(-572,580,39):
			var shore = Geo.banks(x)[bank]
			if Geo.BRIDGES.any(func(b): return absf(x-b[0])<19.0): continue
			street_lamp(Vector3(x,.19,shore+side*5.1),-PI*.5 if side>0 else PI*.5)
			if posmod(x+572,117)==0: bench(Vector3(x+6,.19,Geo.banks(x+6)[bank]+side*6.1),0 if side>0 else PI)
	for bridge in Geo.BRIDGES:
		build_bridge(bridge[0],bridge[1],bridge[2],bridge[3])

func waterfront(from: Vector2,to: Vector2,y: float,height: float,width: float,finish: String,physics: bool) -> void:
	var mid = (from+to)*.5
	var line = to-from
	var center = Vector3(mid.x,y,mid.y)
	var size = Vector3(width,height,line.length()+.19)
	var angle = atan2(line.x,line.y)
	box(center,size,finish,angle)
	if physics: solid(center,size,angle)

func build_bridge(x: float,width: float,kind: String,title: String) -> void:
	var edge = Geo.banks(x)
	var near = edge.x
	var far = edge.y
	var center_z = (near+far)*.5
	var deck_length = far-near+22.0
	var roads = kind=="road"
	solid_box(Vector3(x,.014,center_z),Vector3(width,.35,deck_length),"msk_asphalt" if roads else "msk_stone")
	for side in [-1.0,1.0]:
		var offset = x+side*(width*.5-.7)
		solid_box(Vector3(offset,.72,center_z),Vector3(.26,1.10,deck_length),"msk_rail")
		box(Vector3(offset,1.29,center_z),Vector3(.35,.11,deck_length),"msk_stone")
		for z in [near+12.0,center_z,far-12.0]:
			solid_box(Vector3(x+side*width*.25,-2.55,z),Vector3(2.4,5.06,3.0),"msk_stone")
	if kind=="covered":
		for i in range(12):
			var z = lerpf(near-7.5,far+7.5,i/11.0)
			var left = Vector3(x-width*.5+.7,1.08,z)
			var eave = Vector3(x-6.2,4.25,z)
			var ridge = Vector3(x,5.82,z)
			var right_eave = Vector3(x+6.2,4.25,z)
			var right = Vector3(x+width*.5-.7,1.08,z)
			for rail in [[left,eave],[eave,ridge],[ridge,right_eave],[right_eave,right]]:
				beam(rail[0],rail[1],.24,.22,"msk_rib")
		for side in [-1.0,1.0]:
			var slope = Basis(Vector3.BACK,-side*atan2(1.57,6.2))
			add_shape("box",Vector3(x+side*3.09,5.02,center_z),Vector3(6.42,.15,deck_length-3.8),
				"glass_tower_blue",0.0,slope)
		box(Vector3(x,.07,(near-51.0+near)*.5),Vector3(width*.85,.14,51),"paving")
	elif roads:
		for z in range(int(near)-1,int(far)+1,9):
			box(Vector3(x,.205,z),Vector3(.15,.014,4.7),"lane")
		for side in [-1.0,1.0]:
			box(Vector3(x+side*(width*.5-2.65),.213,center_z),Vector3(3.50,.06,deck_length),"paving")
		road(Vector2(x,near-29),Vector2(x,near-7),width-3.5)
		road(Vector2(x,far+7),Vector2(x,325),width-3.5)
	else:
		for side in [-1.0,1.0]:
			for i in range(7):
				var z = lerpf(near+1,far-1,i/6.0)
				cylinder(Vector3(x+side*(width*.5-.87),1.92,z),.071,2.01,"msk_rail",8)
				sphere(Vector3(x+side*(width*.5-.87),2.94,z),Vector3(.36,.49,.36),"msk_lantern")
	label_at(title.to_upper(),Vector3(x-width*.5-1.5,2.52,near-7.8),5.6,.023,PI)

func make_financial_district() -> void:
	solid_box(Vector3(-371,.103,-150),Vector3(145,.206,79),"msk_stone")
	solid_box(Vector3(-365,.071,-109),Vector3(132,.142,10),"paving")
	for i in range(9):
		var x = -427+i*15.2
		box(Vector3(x,.216,-112),Vector3(.15,.018,65),"trim")
		for z in [-108.0,-126.0,-177.0]:
			if i%3==0: box(Vector3(x,.22,z),Vector3(3,.14,3),"msk_cobbles")
	twist_tower(Vector3(-426,.21,-145),27,24,108,1.89)
	federation_tower(Vector3(-381,.21,-154),33,28,145,"glass_federation")
	federation_tower(Vector3(-353,.21,-170),24,21,108,"glass_tower_dark")
	stacked_tower(Vector3(-323,.21,-152),25,27,[27,26,28,21],"glass_tower_bronze",.12)
	stacked_tower(Vector3(-326,.21,-120),21,21,[22,24,24],"glass_tower_blue",-.09)
	round_tower(Vector3(-411,0,-246),24,80,"glass_tower_green")
	stacked_tower(Vector3(-366,0,-247),28,26,[23,20,20],"glass_tower_dark",-.065)
	stacked_tower(Vector3(-329,0,-239),22,27,[20,23,20,25],"glass_tower_bronze",.08)
	stacked_tower(Vector3(-380,0,354),25,28,[18,22,18],"glass_tower_blue",.02)
	for pair in [[Vector3(-426,2.2,-129),"ЭВОЛЮЦИЯ"],[Vector3(-381,2.2,-138),"ФЕДЕРАЦИЯ"],
		[Vector3(-323,2.2,-136),"ГОРОД СТОЛИЦ"]]:
		label_at(pair[1],pair[0],5.6,.025)
	label_at("МОСКВА-СИТИ",Vector3(-373,3.8,-107),9.0,.058)
	label_at("БАШНЯ 2000",Vector3(-380,2.8,338),5.0,.023,PI)
	for x in [-419.0,-390.0,-356.0,-312.0]:
		for z in [-188.0,-117.0]:
			planter(Vector3(x,.21,z),3.1)
			if not (x==-312.0 and z==-117.0): bench(Vector3(x+.9,.21,z+3.4))

func twist_tower(base: Vector3,w: float,d: float,h: float,twist: float) -> void:
	var loft = SurfaceTool.new()
	loft.begin(Mesh.PRIMITIVE_TRIANGLES)
	var section = [Vector2(-.5,-.37),Vector2(-.37,-.5),Vector2(.37,-.5),Vector2(.5,-.37),Vector2(.5,.37),Vector2(.37,.5),Vector2(-.37,.5),Vector2(-.5,.37)]
	var slices = 24
	for i in range(slices):
		var lo = float(i)/slices
		var hi = float(i+1)/slices
		for j in range(section.size()):
			var k = (j+1)%section.size()
			var a = twist_point(section[j],base,w,d,h,twist,lo)
			var b = twist_point(section[k],base,w,d,h,twist,lo)
			var c = twist_point(section[k],base,w,d,h,twist,hi)
			var e = twist_point(section[j],base,w,d,h,twist,hi)
			quad(loft,a,b,c,e)
			beam(a,e,.32,.26,"msk_rib")
			beam(e,c,.13,.16,"msk_rib")
	for j in range(1,section.size()-1):
		loft.add_vertex(twist_point(section[0],base,w,d,h,twist,1.0))
		loft.add_vertex(twist_point(section[j+1],base,w,d,h,twist,1.0))
		loft.add_vertex(twist_point(section[j],base,w,d,h,twist,1.0))
	mesh_loft(loft,"glass_evolution")
	solid(base+Vector3(0,h*.5,0),Vector3(w*.91,h,d*.93))
	solid_box(base+Vector3(0,1.52,0),Vector3(w+2,3.04,d+1.7),"msk_rib")

func twist_point(corner: Vector2,base: Vector3,w: float,d: float,h: float,twist: float,t: float) -> Vector3:
	var taper = 1.0-.19*t
	return base+Vector3(corner.x*w*taper,h*t,corner.y*d*taper).rotated(Vector3.UP,t*twist)

func federation_tower(base: Vector3,w: float,d: float,h: float,material: String) -> void:
	var profile = [Vector2(-.5,-.40),Vector2(-.40,-.5),Vector2(.41,-.45),Vector2(.50,-.20),
		Vector2(.48,.35),Vector2(.27,.5),Vector2(-.42,.4),Vector2(-.50,.18)]
	var body = SurfaceTool.new()
	body.begin(Mesh.PRIMITIVE_TRIANGLES)
	var slices = int(h/4.8)
	for i in range(slices):
		var t = float(i)/slices
		var next = float(i+1)/slices
		for j in range(profile.size()):
			var k = (j+1)%profile.size()
			var a = sail_point(profile[j],base,w,d,h,t)
			var b = sail_point(profile[k],base,w,d,h,t)
			var c = sail_point(profile[k],base,w,d,h,next)
			var e = sail_point(profile[j],base,w,d,h,next)
			quad(body,a,b,c,e)
			beam(a,e,.21,.22,"msk_rib")
			beam(e,c,.11,.14,"msk_rib")
			if j in [1,3,5,7]:
				for stripe in [.25,.50,.75]:
					beam(a.lerp(b,stripe),e.lerp(c,stripe),.06,.07,"msk_rib")
	for j in range(1,profile.size()-1):
		body.add_vertex(sail_point(profile[0],base,w,d,h,1))
		body.add_vertex(sail_point(profile[j+1],base,w,d,h,1))
		body.add_vertex(sail_point(profile[j],base,w,d,h,1))
	mesh_loft(body,material)
	solid(base+Vector3(0,h*.5,0),Vector3(w*.93,h,d*.93))
	solid_box(base+Vector3(0,1.5,0),Vector3(w+1.9,3,d+2.0),"msk_stone")
	box(base+Vector3(-.8,h-1.1,-.8),Vector3(w*.39,2.0,d*.49),"msk_rib",.02)

func sail_point(p: Vector2,base: Vector3,w: float,d: float,h: float,t: float) -> Vector3:
	var bow = sin(t*PI)*.075
	return base+Vector3(p.x*w*(1.0-.25*t+bow),h*t+p.x*maxf(0,t-.74)*10,p.y*d*(1.0-.17*t+bow))

func stacked_tower(base: Vector3,w: float,d: float,sections: Array,material: String,angle: float) -> void:
	var bottom = 0.0
	for index in range(sections.size()):
		var section_height: float = sections[index]
		var skew = Vector3(2.9*(index%2),0,1.9*(index%2))
		var size = Vector3(w-index*.91,section_height,d-index*.72)
		var at = base+skew+Vector3.UP*(bottom+size.y*.5)
		solid_box(at,size,material)
		box(at+Vector3.UP*(size.y*.5-.48),Vector3(size.x+.45,.70,size.z+.45),"msk_rib",angle)
		for side in [-1.0,1.0]:
			for i in range(8):
				box(at+Vector3(-(size.x*.5)+size.x*(i+.5)/8.0,0,side*(size.z*.5+.03)),
					Vector3(.138,size.y,.12),"msk_rib")
				box(at+Vector3(side*(size.x*.5+.03),0,-(size.z*.5)+size.z*(i+.5)/8.0),
					Vector3(.12,size.y,.14),"msk_rib")
		for f in range(1,ceili(size.y/4.6)):
			box(at+Vector3.UP*(f*4.4-size.y*.5),Vector3(size.x+.12,.10,size.z+.12),"msk_rib")
		bottom += size.y
	box(base+Vector3(0,1.7,d*.5+.12),Vector3(w*.72,3.4,.22),"glass_tower_dark")

func round_tower(base: Vector3,radius: float,height: float,material: String) -> void:
	var body = SurfaceTool.new()
	body.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stripes = 18
	for i in range(stripes):
		var a = TAU*float(i)/stripes
		var b = TAU*float(i+1)/stripes
		var first = Vector3(cos(a)*radius*.55,0,sin(a)*radius*.45)
		var second = Vector3(cos(b)*radius*.55,0,sin(b)*radius*.45)
		var top_a = first*.76+Vector3.UP*(height+first.x*.18)
		var top_b = second*.76+Vector3.UP*(height+second.x*.18)
		quad(body,base+first,base+second,base+top_b,base+top_a)
		beam(base+first,base+top_a,.16,.17,"msk_rib")
		for level in range(1,17):
			var t = float(level)/17
			beam(base+first.lerp(top_a,t),base+second.lerp(top_b,t),.10,.11,"msk_rib")
		for top in [Vector3.UP*height,top_b,top_a]: body.add_vertex(base+top)
	mesh_loft(body,material)
	solid(base+Vector3.UP*(height*.5),Vector3(radius,height,radius*.85))
	solid_box(base+Vector3.UP*1.35,Vector3(radius+1,2.70,radius*.85+2),"msk_stone")

func mesh_loft(tool: SurfaceTool,finish: String) -> void:
	tool.generate_normals()
	var instance = MeshInstance3D.new()
	instance.mesh = tool.commit()
	# Tower skins are thin surfaces.
	var paint = mat(finish).duplicate() as StandardMaterial3D
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	instance.material_override = paint
	add_child(instance)

func quad(tool: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,d: Vector3) -> void:
	for p in [a,c,b,a,d,c]: tool.add_vertex(p)

func make_arbat() -> void:
	solid_box(Vector3(-98,.061,38),Vector3(310,.122,22),"msk_cobbles")
	for z in [28.1,47.9]:
		box(Vector3(-96,.125,z),Vector3(306,.012,1.05),"paving")
	for index in range(13):
		var x = -240+index*23.3
		if absf(x+165)<17.5 or absf(x-35)<15: continue
		var color_index = (index*3)%DISTRICT_WALLS.size()
		old_town(Vector3(x,0,13.7),18+2*((index+1)%3),13.0,3+index%3,color_index,0,true)
		old_town(Vector3(x,0,61.2),17+2*(index%3),14.0,3+(index+1)%3,(color_index+2)%DISTRICT_WALLS.size(),PI,true)
		if index%2==0:
			var sign = ["ПЕКАРНЯ","КНИГИ","ЧАЙНАЯ","СУВЕНИРЫ"][index%4]
			label_at(sign,Vector3(x,3.42,20.45),4.2,.016)
		if index%3!=1:
			planter(Vector3(x,.12,29.7),2.0)
			bench(Vector3(x+.8,.13,33.3),PI*.5)
			street_lamp(Vector3(x+2.1,.12,46.9),-PI*.5)
	label_at("СТАРЫЙ АРБАТ",Vector3(-241,3.1,38),6.0,.039,-PI*.5)
	label_at("СТАРЫЙ АРБАТ",Vector3(53,3.1,38),6.0,.039,PI*.5)
	historical_mansion()

func historical_mansion() -> void:
	var at = Vector3(-89,0,105)
	solid_box(at+Vector3(0,.27,0),Vector3(47,.54,27),"msk_stone")
	old_town(at+Vector3(0,.52,0),45,24,4,1,PI,false)
	solid_box(at+Vector3(0,.19,-16.1),Vector3(19,.37,5.8),"msk_stone")
	for column in range(6):
		cylinder(at+Vector3(-7.5+column*3.0,2.78,-13.45),.31,5.2,"white",12)
		cylinder(at+Vector3(-7.5+column*3.0,.40,-13.45),.54,.24,"msk_stone",12)
	box(at+Vector3(0,5.33,-13.67),Vector3(19,.40,2.7),"white")
	gable(at+Vector3(0,6.25,-13.67),Vector3(19,1.55,2.82),"msk_slate")
	var crown = at+Vector3(0,15.67,-1.23)
	cylinder(crown+Vector3.UP*2.05,3.05,4.10,"msk_slate",20)
	for i in range(12):
		var angle = TAU*i/12.0
		cylinder(crown+Vector3(cos(angle)*2.93,1.93,sin(angle)*2.93),.13,3.3,"ivory",8)
	cylinder(crown+Vector3.UP*4.00,3.22,.34,"ivory",20)
	add_shape("dome",crown+Vector3.UP*4.55,Vector3(5.99,1.52,5.99),"msk_green_roof")
	label_at("ДОМ ПАШКОВА",at+Vector3(0,5.44,-15.13),6.6,.024,PI)

func old_town(base: Vector3,w: float,d: float,floors: int,index: int,rotate_by: float,shops: bool) -> void:
	origin = base
	yaw = rotate_by
	var height = 3.5+floors*2.82
	var paint: String = DISTRICT_WALLS[index%DISTRICT_WALLS.size()]
	var roofing: String = DISTRICT_ROOFS[index%DISTRICT_ROOFS.size()]
	solid_box(Vector3(0,height*.5,0),Vector3(w,height,d),paint)
	box(Vector3(0,.28,0),Vector3(w+.5,.56,d+.45),"msk_curb")
	box(Vector3(0,3.46,0),Vector3(w+.25,.16,d+.25),"ivory")
	box(Vector3(0,height,0),Vector3(w+.63,.36,d+.62),"ivory")
	if index%3!=1:
		gable(Vector3(0,height+1.12,0),Vector3(w+.74,2.30,d+.69),roofing,0)
	else:
		box(Vector3(0,height+.27,0),Vector3(w+.68,.22,d+.66),roofing)
	var columns = maxi(3,roundi(w/3.2)-1)
	for floor in range(floors+1):
		for bay in range(columns):
			var x = (float(bay)-(columns-1)*.5)*w/columns
			var y = 1.56 if floor==0 else 2.38+floor*2.82
			var panel = "glass_tower_blue" if (floor+bay+index)%5>1 else "glass_tower_dark"
			var moulding = "trim" if bay%2==0 or index%2==0 else paint
			var large = floor==0 and shops
			for side in [-1.0,1.0]:
				var z = side*(d*.5+.06)
				box(Vector3(x,y,z),Vector3(2.30 if large else 1.36,2.40 if large else 1.69,.13),moulding)
				box(Vector3(x,y,z+side*.071),Vector3(2.12 if large else 1.13,2.18 if large else 1.47,.092),panel)
				if large: box(Vector3(x,y,z+side*.14),Vector3(.098,2.11,.08),"msk_slate")
				elif (floor+bay)%3==0: box(Vector3(x,y-.87,z+side*.10),Vector3(1.62,.14,.32),"ivory")
	for side in [-1.0,1.0]:
		for corner in [-1.0,1.0]:
			box(Vector3(corner*(w*.5-.29),height*.52,side*(d*.5+.09)),Vector3(.46,height*.90,.19),"ivory")
		for row in range(floors):
			for bay in [-1,0,1]:
				var panel = "glass_tower_dark" if (index+row+bay)%4==0 else "glass_tower_blue"
				box(Vector3(side*(w*.5+.08),4.90+2.82*row,bay*d*.24),Vector3(.15,1.51,1.19),panel)
	if shops:
		box(Vector3(0,3.13,d*.5+.49),Vector3(w*.92,.31,1.03),"msk_storefront")
		var awning = "msk_brass" if index%2==0 else "msk_storefront"
		box(Vector3(0,3.10,d*.5+.90),Vector3(w*.89,.27,.89),awning)
	origin = Vector3.ZERO
	yaw = 0

func make_historic_links() -> void:
	var crest = Geo.CATHEDRAL
	solid_box(crest+Vector3(0,.088,4.4),Vector3(60,.176,53),"msk_stone")
	solid_box(crest+Vector3(0,6.15,0),Vector3(30,12.1,26),"ivory")
	solid_box(crest+Vector3(0,10.1,0),Vector3(21,20.2,22),"ivory")
	solid_box(crest+Vector3(0,6.75,0),Vector3(19,13.5,32),"ivory")
	box(crest+Vector3(0,13.55,0),Vector3(32,.82,28),"trim")
	for side in [-1.0,1.0]:
		for i in [-2,-1,0,1,2]:
			var x = i*3.8
			box(crest+Vector3(x,5.63,side*13.09),Vector3(1.63,5.10,.18),"glass_tower_dark")
			cylinder(crest+Vector3(x-1.31,5.31,side*13.35),.31,9.16,"trim",10)
		for x in [-10.4,10.4]:
			gilded_roof(crest+Vector3(x,12.85,side*8.5),2.65,4.18)
	gilded_roof(crest+Vector3(0,19.90,0),5.10,8.30)
	label_at("ХРАМ ХРИСТА СПАСИТЕЛЯ",crest+Vector3(0,2.31,-17.0),6.2,.021,PI)
	box(Vector3(58,.076,194.0),Vector3(10.4,.152,25.0),"paving")
	label_at("НОВЫЙ АРБАТ",Vector3(-199,2.94,-83.5),5.2,.024)
	label_at("ТВЕРСКАЯ УЛИЦА",Vector3(286,2.94,-133),5.5,.023,PI)
	label_at("КИЕВСКОЕ НАПРАВЛЕНИЕ",Vector3(-468,2.97,418),5.5,.021,PI*.5)

func gilded_roof(base: Vector3,radius: float,height: float) -> void:
	palette["msk_gilding"] = "bba04b"
	cylinder(base+Vector3.UP*.98,radius*.69,1.96,"ivory",20)
	sphere(base+Vector3.UP*(height*.48),Vector3(radius*2.0,height*.76,radius*2.0),"msk_gilding")
	cone(base+Vector3.UP*(height*.82),radius*.51,height*.66,"msk_gilding",20)
	cylinder(base+Vector3.UP*(height*1.21),.077,height*.24,"msk_gilding",8)
	box(base+Vector3.UP*(height*1.24),Vector3(height*.19,.10,.10),"msk_gilding")

func make_squares() -> void:
	for at in [Vector3(-291,0,218),Vector3(-16,0,-227),Vector3(78,0,371),Vector3(-420,0,359),Vector3(525,0,-244)]:
		park(at)
	for place in [[Vector3(-291,2.4,247),"СКВЕР У НАБЕРЕЖНОЙ"],[Vector3(78,2.5,327),"ПАРК ГОРЬКОГО"],[Vector3(-16,2.5,-186),"БУЛЬВАРНОЕ КОЛЬЦО"]]:
		label_at(place[1],place[0],7.0,.025)
	for at in Geo.metro_sites():
		for side in [-1.0,1.0]:
			box(at+Vector3(side*12.7,.11,0),Vector3(.42,.21,23),"msk_stone")
			if at.x!=137.0: street_lamp(at+Vector3(side*12.1,.11,-9.4),PI*.5)

func park(at: Vector3) -> void:
	box(at+Vector3.UP*.04,Vector3(69,.08,59),"msk_grass")
	for axis in [Vector3(67,.084,3.75),Vector3(3.75,.084,57)]:
		box(at+Vector3.UP*.06,axis,"paving")
	for side in [-1.0,1.0]:
		for i in range(5):
			var x = -28+14*i
			var z = side*(12.5+2.0*(i%2))
			tree(at+Vector3(x,.06,z),19+i+int(at.x),false)
			if i%2==0: bench(at+Vector3(x,.10,z*.47),PI if side>0 else 0)
		for offset in [-18.,18.]:
			street_lamp(at+Vector3(offset,.10,side*4.25),PI if side>0 else 0)
	cylinder(at+Vector3.UP*.40,4.25,.80,"msk_stone",24)
	cylinder(at+Vector3.UP*.85,3.75,.13,"msk_river",24)
	cylinder(at+Vector3.UP*1.15,.48,1.14,"msk_stone",12)
	solid(at+Vector3.UP*.42,Vector3(7.5,.83,7.5))

func planter(at: Vector3,diameter: float) -> void:
	cylinder(at+Vector3.UP*.26,diameter*.5,.52,"msk_curb",10)
	cylinder(at+Vector3.UP*.53,diameter*.45,.064,"soil",10)
	for i in range(5):
		var point = Vector3(cos(i*TAU/5),0,sin(i*TAU/5))*diameter*.30
		sphere(at+Vector3.UP*.65+point,Vector3(.43,.30,.42),"msk_flower")
	solid(at+Vector3.UP*.25,Vector3(diameter*.68,.5,diameter*.68))

func make_neighborhoods() -> void:
	var row_index = 0
	var rows = [-385.,-338.,-259.,-230.,-169.,-120.,-10.,91.,137.,172.,348.,394.,444.]
	for z in rows:
		for x in range(-573,581,36):
			var p = Vector2(x, z)
			if not available_lot(p): continue
			var seed_value: int = abs(x*23+row_index*387)
			if seed_value%11<2:
				tree(Vector3(x,0,z),seed_value,false)
				continue
			var width = 18.5+float(seed_value%8)
			var depth = 14.5+float(seed_value%5)
			var floors = 2+int(seed_value%4)
			if seed_value%3==0 or z>324:
				residential(Vector3(x,0,z),width,depth,floors+2,seed_value)
			else:
				old_town(Vector3(x,0,z),width,depth,floors,seed_value%DISTRICT_WALLS.size(),0 if row_index%2==0 else PI,false)
		row_index += 1

func available_lot(p: Vector2) -> bool:
	if Geo.LUZHNIKI_SITE.grow(10.0).has_point(p): return false
	if absf(p.x-Armory.SITE.x)<33.0 and absf(p.y-Armory.SITE.z)<23.0: return false
	if STREETS_X.any(func(x): return absf(x-p.x)<23.0): return false
	if STREETS_Z.any(func(z): return absf(z-p.y)<19.5): return false
	if Geo.SOUTHWEST.has_point(p) or not Geo.dry(p,18.0): return false
	if p.distance_to(Geometry2D.get_closest_point_to_segment(p,Geo.BOULEVARD_BEGIN,Geo.BOULEVARD_END))<28.0: return false
	if p.distance_to(Vector2(Geo.CATHEDRAL.x,Geo.CATHEDRAL.z))<43.0: return false
	for bridge in Geo.BRIDGES:
		var edge = Geo.banks(bridge[0])
		if absf(p.x-float(bridge[0]))<float(bridge[1])*.5+15.0 and p.y>edge.x-42 and p.y<edge.y+43: return false
	if p.x>114 and p.x<482 and p.y>-89 and p.y<191: return false
	if p.x>-467 and p.x<-301 and p.y>-266 and p.y<-96: return false
	if p.x>-269 and p.x<66 and p.y>-10 and p.y<74: return false
	if p.distance_to(Vector2(-89,105))<37.0 or p.distance_to(Vector2(-380,354))<28.0: return false
	for square in [Vector2(-291,218),Vector2(-16,-227),Vector2(78,371),Vector2(-420,359),Vector2(525,-244)]:
		if absf(square.x-p.x)<48.0 and absf(square.y-p.y)<43.0: return false
	for station in Geo.metro_sites():
		if p.distance_to(Vector2(station.x,station.z))<31.0: return false
	return true

func residential(at: Vector3,w: float,d: float,floors: int,index: int) -> void:
	var height = floors*3.12
	solid_box(at+Vector3.UP*(height*.5),Vector3(w,height,d),DISTRICT_WALLS[index%DISTRICT_WALLS.size()])
	box(at+Vector3.UP*(height+.12),Vector3(w+.23,.24,d+.24),"msk_slate")
	for side in [-1.0,1.0]:
		for i in range(floors):
			var y = 1.72+i*3.12
			for j in range(5):
				var at_pane = at+Vector3((j-2)*w*.173,y,side*(d*.5+.04))
				box(at_pane,Vector3(1.85,1.30,.09),"glass_tower_blue" if (index+i+j)%5>1 else "glass_tower_dark")
				if (i+j+index)%4==0:
					box(at_pane+Vector3(0,-.79,side*.40),Vector3(2.50,.18,.89),"msk_stone")

func label_at(text: String,at: Vector3,width: float,pixel: float,angle: float = 0.0) -> void:
	var caption = Label3D.new()
	caption.text = text
	caption.font_size = 64
	caption.pixel_size = pixel
	caption.modulate = Color("fff1d9")
	caption.outline_size = 5
	caption.outline_modulate = Color("23323a")
	caption.position = at
	caption.rotation.y = angle
	caption.double_sided = false
	caption.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	caption.visibility_range_end = maxf(66,width*23.0)
	add_child(caption)

