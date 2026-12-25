extends RefCounted

const SURFACES := {
	"neighbourhood": [Color("b6ab8c"),-.075],
	"field": [Color("92936e"),-.073],
	"industrial": [Color("a69f8e"),-.071],
	"garden": [Color("849c68"),-.058],
	"wood": [Color("708555"),-.055],
	"paving": [Color("a19b8e"),-.033],
	"playground": [Color("bdab85"),-.032],
	"water": [Color("527d8f"),-.014],
}
const WALL_COLORS := {
	"lowrise": ["bda786","c3ac8c","bd9c81","cec1a8"],
	"utility": ["a19883","a69e89","afaa98","a69d91"],
	"industrial": ["b0ada1","9ea9a7","b5b1a7","a2a9ab"],
	"block": ["b7b3a7","bdb099","b9b8ac","acaeab"],
	"general": ["bdb3a1","c6b8a0","b4ada1","b5b2a6"],
}
const ROOF_COLORS := {
	"lowrise": ["766e62","878175","876f60","6c7776"],
	"utility": ["776d5c","737979","83817c","796e66"],
	"industrial": ["737b78","6c7777","848278","7e8a87"],
	"block": ["7b756d","767770","777d76","817d73"],
	"general": ["7b7771","827b6f","717b77","7a7971"],
}
const WATER := Color("517e89")
const BANK := Color("aba995")
const PAINT := Color("e3dcc8")

static func build_ground(parent: Node3D,map: Dictionary,bounds: Rect2,g: RefCounted) -> void:
	var data: Dictionary = map.get("cityscape",{})
	if data.is_empty(): return
	var extent := PackedVector2Array([bounds.position,Vector2(bounds.end.x,bounds.position.y),bounds.end,Vector2(bounds.position.x,bounds.end.y)])
	for feature in data.land:
		var surface: Array = SURFACES[feature[1]]
		var ring: PackedVector2Array = g.outline(feature[2])
		for piece in Geometry2D.intersect_polygons(ring,extent):
			# Resolve geometry into the existing static sector to keep draw calls bounded.
			g.floor_polygon(g.sector(g.center_of(piece)),piece,surface[1],surface[0],true)
			if feature[1]=="water":
				g.ground_plan.exclude_trees(piece)
	for feature in data.waterways:
		if int(feature[0])==g.river.OSM_WAY and g.river.built: continue
		var points: PackedVector2Array = g.outline(feature[2])
		for i in range(1,points.size()):
			var a := points[i-1]
			var b := points[i]
			if not bounds.grow(40).intersects(Rect2(a,Vector2.ZERO).expand(b).grow(.5)): continue
			var count := maxi(1,ceili(a.distance_to(b)/45))
			for j in count:
				var start := a.lerp(b,float(j)/count)
				var end := a.lerp(b,float(j+1)/count)
				if not bounds.grow(12).has_point(start.lerp(end,.5)): continue
				var st: SurfaceTool = g.sector(start.lerp(end,.5))
				var half: float = float(feature[1])*.5
				g.strip(st,start,end,half+minf(.75,half*.45),-.024,BANK)
				g.strip(st,start,end,half,-.019,WATER)
				g.cap(st,start,half,-.019,WATER)
				g.cap(st,end,half,-.019,WATER)
				var side := (end-start).normalized().orthogonal()*half
				g.ground_plan.exclude_trees(PackedVector2Array([start+side,end+side,end-side,start-side]))
	for feature in data.courts:
		var ring: PackedVector2Array = g.outline(feature[2])
		var center: Vector2 = g.center_of(ring)
		if bounds.has_point(center):
			court(g,ring,center,feature[1])
	for feature in data.get("bridges",[]):
		var points: PackedVector2Array = g.outline(feature[3])
		var walking: bool = feature[2]
		var half: float = float(feature[1])*.5
		var margin: float = .20 if walking else g.ground_plan.sidewalk_width(feature[1])
		g.river.bridge_deck(g,g.sector(g.center_of(points)),points,half+margin)
		for i in range(1,points.size()):
			if bounds.has_point(points[i-1].lerp(points[i],.5)):
				bridge_rails(g,points[i-1],points[i],half,walking)
	for feature in data.fountains:
		var ring: PackedVector2Array = g.outline(feature[1])
		var at: Vector2 = g.center_of(ring)
		if not bounds.has_point(at): continue
		var st: SurfaceTool = g.sector(at)
		g.floor_polygon(st,ring,.17,WATER)
		g.ground_plan.exclude_trees(ring)
		for i in ring.size():
			var a := ring[i]
			var b := ring[(i+1)%ring.size()]
			var side := (b-a).normalized()
			var axes := Basis(Vector3(side.x,0,side.y),Vector3.UP,Vector3(-side.y,0,side.x))
			g.place_architecture.block(st,g.point(a.lerp(b,.5),.23),Vector3(a.distance_to(b)+.21,.46,.30),axes,BANK,true)
	parent.set_meta("cityscape_revision",data.revision)
	parent.set_meta("cityscape_surfaces",data.land.size())
	parent.set_meta("cityscape_waterways",data.waterways.size())
	parent.set_meta("cityscape_courts",data.courts.size())
	parent.set_meta("cityscape_bridges",data.get("bridges",[]).size())

static func build_boundaries(parent: Node3D,map: Dictionary,bounds: Rect2,g: RefCounted) -> void:
	var count := 0
	var limits := PackedVector2Array([bounds.position,Vector2(bounds.end.x,bounds.position.y),bounds.end,Vector2(bounds.position.x,bounds.end.y)])
	for feature in map.get("cityscape",{}).get("boundaries",[]):
		var line: PackedVector2Array = g.outline(feature[2])
		for in_bounds in Geometry2D.intersect_polyline_with_polygon(line,limits):
			var pieces: Array[PackedVector2Array] = [in_bounds]
			if g.river.built and g.river.near_channel(in_bounds):
				pieces = Geometry2D.clip_polyline_with_polygon(in_bounds,g.river.cut)
			for piece in pieces:
				for open_piece in g.ground_plan.clear_street_crossings(piece[0],piece[-1]):
					var a: Vector2 = open_piece[0]
					var b: Vector2 = open_piece[-1]
					if a.distance_to(b)<.45: continue
					boundary(g,a,b,feature[1])
					count += 1
	parent.set_meta("cityscape_boundary_segments",count)

static func boundary(g: RefCounted,a: Vector2,b: Vector2,kind: String) -> void:
	var middle := a.lerp(b,.5)
	var length := a.distance_to(b)
	var direction := (b-a)/length
	var axis := Basis(Vector3(direction.x,0,direction.y),Vector3.UP,Vector3(-direction.y,0,direction.x))
	var st: SurfaceTool = g.sector(middle)
	var arch = g.place_architecture
	if kind=="wall":
		arch.block(st,g.point(middle,.87),Vector3(length,1.74,.29),axis,Color("a39583"),true)
		arch.block(st,g.point(middle,1.75),Vector3(length+.04,.12,.36),axis,Color("b8ad98"))
		return
	if kind=="hedge":
		arch.block(st,g.point(middle,.51),Vector3(length,1.02,.58),axis,Color("67804f"),true)
		return
	var iron := Color("4c5755")
	arch.block(st,g.point(middle,.14),Vector3(length,.28,.28),axis,Color("aaa294"),true)
	for height in [.49,1.36]:
		arch.block(st,g.point(middle,height),Vector3(length,.045,.05),axis,iron)
	var bars := maxi(1,roundi(length/.43))
	for n in range(bars+1):
		arch.block(st,g.point(a.lerp(b,float(n)/bars),.85),Vector3(.05,1.22,.06),axis,iron)
	# A continuous collider keeps individual bars out of the physics budget.
	var bottom_a: Vector3 = g.point(a,.24)
	var bottom_b: Vector3 = g.point(b,.24)
	var top_a: Vector3 = g.point(a,1.46)
	var top_b: Vector3 = g.point(b,1.46)
	var collision: PackedVector3Array = g.faces.get(st,PackedVector3Array())
	collision.append_array(PackedVector3Array([bottom_a,bottom_b,top_b,bottom_a,top_b,top_a]))
	g.faces[st] = collision

static func bridge_rails(g: RefCounted,a: Vector2,b: Vector2,half: float,walking: bool) -> void:
	var length := a.distance_to(b)
	if length<1.5: return
	var along := (b-a)/length
	var outward := Vector2(-along.y,along.x)
	var axes := Basis(Vector3(along.x,0,along.y),Vector3.UP,Vector3(outward.x,0,outward.y))
	var st: SurfaceTool = g.sector(a.lerp(b,.5))
	var arch = g.place_architecture
	for side in [-1,1]:
		var offset: Vector2 = outward*side*(half+(.20 if walking else 1.45))
		var start := a+offset
		var end := b+offset
		var center: Vector3 = g.point(start.lerp(end,.5),0)
		arch.block(st,center+Vector3.UP*.18,Vector3(length,.36,.31),axes,BANK,true)
		arch.block(st,center+Vector3.UP*1.02,Vector3(length,.081,.12),axes,Color("59676a"))
		arch.block(st,center+Vector3.UP*.59,Vector3(length,.069,.09),axes,Color("59676a"))
		var supports := maxi(1,ceili(length/3.2))
		for j in range(supports+1):
			arch.block(st,g.point(start.lerp(end,float(j)/supports),.64),Vector3(.15,.77,.16),axes,Color("59676a"))

static func court(g: RefCounted,ring: PackedVector2Array,center: Vector2,kind: String) -> void:
	if ring.size()!=4: return
	var x := (ring[1]-ring[0]).normalized()
	if ring[0].distance_to(ring[1])<ring[1].distance_to(ring[2]):
		x = (ring[2]-ring[1]).normalized()
	var z := Vector2(-x.y,x.x)
	var half_length: float = minf(absf((ring[1]-ring[0]).dot(x))+absf((ring[2]-ring[1]).dot(x)),120)*.45
	var half_width: float = minf(absf((ring[1]-ring[0]).dot(z))+absf((ring[2]-ring[1]).dot(z)),80)*.43
	if half_length<3 or half_width<2: return
	var p := PackedVector2Array([
		center-x*half_length-z*half_width,center+x*half_length-z*half_width,
		center+x*half_length+z*half_width,center-x*half_length+z*half_width,
	])
	for point in p:
		if not Geometry2D.is_point_in_polygon(point,ring): return
	var st: SurfaceTool = g.sector(center)
	var base := Color("648b59") if kind=="soccer" else (Color("9b6f59") if kind=="basketball" else Color("66868a"))
	g.floor_polygon(st,ring,-.019,base)
	for i in 4:
		g.strip(st,p[i],p[(i+1)%4],.055,-.011,PAINT)
	g.strip(st,center-z*half_width,center+z*half_width,.055,-.011,PAINT)
	if kind=="tennis":
		for side in [-1,1]:
			var at: Vector2 = center+x*half_length*.58*side
			g.strip(st,at-z*half_width,at+z*half_width,.055,-.011,PAINT)
		g.strip(st,center-x*half_length*.58,center+x*half_length*.58,.055,-.011,PAINT)
	else:
		var radius := minf(half_width*.40,8.0 if kind=="soccer" else 1.8)
		for i in 24:
			var a := center+Vector2.from_angle(TAU*i/24)*radius
			var b := center+Vector2.from_angle(TAU*(i+1)/24)*radius
			g.strip(st,a,b,.055,-.011,PAINT)
		for side in [-1,1]:
			var goal: Vector2 = center+x*half_length*side
			var back: Vector2 = goal-x*half_length*.28*side
			var offset := z*half_width*.56
			g.strip(st,goal+offset,back+offset,.055,-.011,PAINT)
			g.strip(st,goal-offset,back-offset,.055,-.011,PAINT)
			g.strip(st,back-offset,back+offset,.055,-.011,PAINT)
