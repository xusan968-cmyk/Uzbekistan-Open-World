extends RefCounted
## Surveyed in Yandex street panoramas. Access and parking align with the local OSM extract.

const APARTMENT_PLOT := 797665096
const GATE := Vector2(519.91, 907.51)
const BRIDGE_END := Vector2(535.29, 897.67)
const ROAD_ENTRY := Vector2(488.81, 923.72)
const PARKING_ISLANDS := [916321845, 916321846]
const ASPHALT := Color("777a78")
const STONE := Color("c9c6bb")
const IRON := Color("657075")
const BRICK := Color("8c5143")

func park_entrance(parent: Node3D, g: RefCounted) -> void:
	var st: SurfaceTool = g.sector(GATE)
	var into := (BRIDGE_END-GATE).normalized()
	var east := Vector3(into.x,0,into.y)
	var outward := -east
	var axes := Basis(Vector3.UP.cross(outward),Vector3.UP,outward)
	var at: Vector3 = g.point(GATE,0)
	var cross := Vector2(axes.x.x,axes.x.z)
	var arch = g.place_architecture
	# The Qashqar lot and the smaller park-side lot are OSM ways 700122906 and 916321853.
	for points in [
		[[565.48,998.10],[558.03,1002.22],[509.43,938.89],[497.11,914.56],[473.51,850.42],[480.96,846.31]],
		[[550.43,898.04],[582.77,857.65],[622.75,888.51],[627.31,895.32],[624.4,903.36],[608.06,925.14],[602.71,931.16],[597.02,932.42],[594.63,932.07]],
	]:
		var ring: PackedVector2Array = g.outline(points)
		g.floor_polygon(g.sector(g.center_of(ring)),ring,-.034,ASPHALT,true)
	g.floor_polygon(st,PackedVector2Array([
		ROAD_ENTRY-cross*22,GATE-cross*15,GATE+cross*14,ROAD_ENTRY+cross*20
	]),.024,ASPHALT,true)
	g.strip(st,GATE-into*.5,BRIDGE_END+into*6,5.4,.036,Color("b6b0a4"))
	g.river.bridge_deck(g,st,PackedVector2Array([GATE-into*.5,BRIDGE_END+into*1.2]),5.4)
	for side in [-1,1]:
		var pier: Vector3 = at+axes.x*side*5.7
		arch.block(st,pier+Vector3.UP*.21,Vector3(.91,.42,.9),axes,STONE,true)
		arch.block(st,pier+Vector3.UP*2.62,Vector3(.62,4.70,.63),axes,Color("9f8064"),true)
		arch.block(st,pier+outward*.323+Vector3.UP*2.81,Vector3(.39,3.85,.045),axes,Color("c9b99a"))
		arch.block(st,pier+Vector3.UP*4.83,Vector3(.84,.28,.83),axes,STONE)
		var barrier: Vector3 = at+east*3.4+axes.x*side*4.25
		arch.block(st,barrier+Vector3.UP*.32,Vector3(3.4,.64,.55),axes,Color("dfa527"),true)
		arch.block(st,barrier+Vector3.UP*.66,Vector3(3.4,.11,.38),axes,Color("f0bb48"))
	arch.block(st,at+Vector3.UP*5.20,Vector3(13.1,1.05,.90),axes,STONE,true)
	arch.block(st,at+Vector3.UP*5.77,Vector3(13.4,.15,1.08),axes,Color("535854"))
	for side in [-1,1]:
		var center: Vector3 = at+axes.x*side*4.18+outward*.474+Vector3.UP*5.22
		for i in 12:
			var a := i*TAU/12
			var b := (i+1)*TAU/12
			var radius := .22
			g.triangle(st,center,center+axes*Vector3(cos(b),sin(b),0)*radius,center+axes*Vector3(cos(a),sin(a),0)*radius,Color("ac8a43"))
	var sign := Label3D.new()
	sign.name = "QashqarParkGate"
	sign.text = "SAN’AT SAROYI"
	sign.font_size = 80
	sign.pixel_size = .0095
	sign.outline_size = 0
	sign.modulate = Color("675636")
	sign.double_sided = false
	sign.visibility_range_end = 150
	sign.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sign.transform = Transform3D(axes,at+outward*.474+Vector3.UP*5.22)
	parent.add_child(sign)
	var kiosk := at+axes.x*(-11.9)+outward*4.4
	arch.block(st,kiosk+Vector3.UP*1.35,Vector3(5.0,2.7,4.15),axes,Color("ad6d42"),true)
	arch.block(st,kiosk+Vector3.UP*2.74,Vector3(5.34,.30,4.45),axes,Color("544237"))
	arch.window(st,kiosk+outward*2.093+Vector3.UP*1.56,3.6,1.60,axes,Color("655447"))
	arch.block(st,kiosk+outward*2.45+Vector3.UP*2.39,Vector3(5.34,.13,1.12),axes,Color("514640"))
	arch.block(st,kiosk+outward*2.13+Vector3.UP*.49,Vector3(5.0,.22,.26),axes,Color("685448"))
	canal(g,st,cross,into)
	park_fountains(g)
	parent.set_meta("qashqar_panorama_revision",2)

func park_fountains(g: RefCounted) -> void:
	# Four basins traced from OSM ways 916321833–916321836.
	var outline := PackedVector2Array([
		Vector2(-9.69,-3.75),Vector2(-9.34,6.12),Vector2(-2.63,10.78),Vector2(5.35,10.66),
		Vector2(10.59,3.51),Vector2(10.02,-4.32),Vector2(4.10,-9.41),Vector2(-4.90,-8.85),
	])
	for center: Vector2 in [Vector2(630.59,548.05),Vector2(521.26,683.29),Vector2(990.51,841.15),Vector2(880.73,975.95)]:
		var st: SurfaceTool = g.sector(center)
		var basin := PackedVector2Array()
		for offset in outline:
			basin.append(center+offset)
		g.floor_polygon(st,basin,.18,Color("5c95a5"))
		for i in basin.size():
			var a := basin[i]
			var b := basin[(i+1)%basin.size()]
			var edge := (b-a).normalized()
			var basis := Basis(Vector3(edge.x,0,edge.y),Vector3.UP,Vector3(-edge.y,0,edge.x))
			g.place_architecture.block(st,g.point(a.lerp(b,.5),.25),Vector3(a.distance_to(b)+.26,.50,.38),basis,STONE,true)
		g.solid_box(st,g.point(center,.31),Vector3(.8,.29,.8),Basis.IDENTITY,Color("a3a89f"))

func canal(g: RefCounted,st: SurfaceTool,along: Vector2,across: Vector2) -> void:
	var center := Vector2(524.55,904.54)
	var arch = g.place_architecture
	var tangent := Vector3(along.x,0,along.y)
	var axes := Basis(tangent,Vector3.UP,tangent.cross(Vector3.UP))
	for side in [-1,1]:
		var a: Vector2 = center+along*5.5*side
		var b: Vector2 = center+along*75*side
		for bank in [-1,1]:
			var curb: Vector2 = across*(5.22*bank)
			var bank_a := a+curb
			var bank_b := b+curb
			g.strip(st,bank_a,bank_b,.42,.038,Color("9a9d95"),true)
			var low: Vector3 = g.point(bank_a,0)
			var end: Vector3 = g.point(bank_b,0)
			var high := Vector3.UP*1.10
			var hull: PackedVector3Array = g.faces.get(st,PackedVector3Array())
			hull.append_array(PackedVector3Array([low,end,end+high,low,end+high,low+high]))
			g.faces[st] = hull
			for j in 15:
				var pos: Vector3 = g.point(bank_a.lerp(bank_b,float(j)/14),.64)
				arch.block(st,pos,Vector3(.13,1.28,.13),axes,IRON)
			for height in [.35,.70,1.10]:
				arch.block(st,g.point(bank_a.lerp(bank_b,.5),height),Vector3(bank_a.distance_to(bank_b),.066,.084),axes,IRON)
	for side in [-1,1]:
		var from: Vector2 = GATE+along*5.45*side
		var to: Vector2 = BRIDGE_END+along*5.45*side
		var rotation := Basis(Vector3(across.x,0,across.y),Vector3.UP,Vector3(-across.y,0,across.x))
		arch.block(st,g.point(from.lerp(to,.5),.21),Vector3(from.distance_to(to),.36,.24),rotation,STONE,true)
		arch.block(st,g.point(from.lerp(to,.5),.96),Vector3(from.distance_to(to),.065,.09),rotation,IRON)

func apartment(g: RefCounted) -> void:
	# The OSM plot predates the larger brick building seen in the 2026 panorama.
	# Keep the reconstructed volume within the 120A site and off the road.
	var front_a := Vector2(475.6,925.3)
	var front_b := Vector2(491.1,955.6)
	var edge := (front_b-front_a).normalized()
	var normal := Vector2(edge.y,-edge.x)
	var ring := PackedVector2Array([front_a,front_b,front_b-normal*14.3,front_a-normal*14.3])
	var st: SurfaceTool = g.sector(g.center_of(ring))
	var arch = g.place_architecture
	const HEIGHT := 16.5
	g.floor_polygon(st,PackedVector2Array([front_a,front_b,front_b+normal*3.7,front_a+normal*3.7]),-.010,Color("a79e8e"))
	g.floor_polygon(st,ring,HEIGHT,Color("565d60"))
	g.footprint_collision(st,ring,HEIGHT)
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i+1)%ring.size()]
		var along := (b-a).normalized()
		var out := Vector3(along.y,0,-along.x)
		var axes := Basis(Vector3.UP.cross(out),Vector3.UP,out)
		var length := a.distance_to(b)
		var at: Vector3 = g.point(a.lerp(b,.5),0)
		g.quad(st,g.point(a,0),g.point(b,0),g.point(b,HEIGHT),g.point(a,HEIGHT),BRICK)
		arch.block(st,at+Vector3.UP*.34,Vector3(length,.68,.26),axes,Color("756b63"))
		for row in range(1,6):
			var y := float(row)*3.25
			arch.block(st,at+Vector3.UP*y+out*.10,Vector3(length+.2,.22,.42),axes,STONE)
			var count := maxi(2,roundi(length/3.5))
			for bay in count:
				var center: Vector3 = g.point(a.lerp(b,(bay+.5)/count),y-1.32)+out*.045
				if i==0 and row>1 and bay%3==1:
					arch.block(st,center-Vector3.UP*.98+out*.53,Vector3(2.74,.22,1.28),axes,STONE)
					arch.block(st,center-Vector3.UP*.49+out*1.13,Vector3(2.70,.72,.075),axes,IRON)
					arch.block(st,center+Vector3.UP*1.32+out*.49,Vector3(2.74,.16,1.2),axes,STONE)
				arch.window(st,center,1.85,1.64,axes,STONE)
		if i==0:
			arch.block(st,at+out*.68+Vector3.UP*.19,Vector3(length,.38,1.58),axes,Color("a49a91"),true)
			for x in [-length*.31,0.0,length*.31]:
				var door: Vector3 = at+axes.x*x
				arch.plane(st,door+out*.085+Vector3.UP*1.58,2.25,2.60,axes,Color("494f52"))
				arch.block(st,door+out*.52+Vector3.UP*2.94,Vector3(2.75,.19,1.06),axes,STONE)
