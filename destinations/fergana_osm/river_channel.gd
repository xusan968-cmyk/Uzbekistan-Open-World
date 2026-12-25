extends RefCounted

const OSM_WAY := 27267863
const WATER_LEVEL := -1.65
const BED_LEVEL := -3.15
const CELL_SIZE := 85.0
const WATER_SHADER := preload("res://destinations/fergana_osm/river_water.gdshader")
const CONCRETE := Color("96978d")
const BED := Color("606a62")

var points := PackedVector2Array()
var offsets := PackedVector2Array()
var cut := PackedVector2Array()
var cells: Dictionary = {}
var crossings := 0
var built := false

func install(map: Dictionary,g: RefCounted) -> void:
	for feature in map.get("cityscape",{}).get("waterways",[]):
		if int(feature[0])!=OSM_WAY: continue
		for at in g.outline(feature[2]):
			if points.is_empty() or not points[-1].is_equal_approx(at):
				points.append(at)
		if points.size()<2: return
		offsets = sides(points,float(feature[1])*.5)
		cut = ribbon(points,offsets)
		for i in range(1,points.size()):
			var a := points[i-1]
			var b := points[i]
			var segments := maxi(1,ceili(a.distance_to(b)/CELL_SIZE))
			for j in segments:
				var from := a.lerp(b,float(j)/segments)
				var to := a.lerp(b,float(j+1)/segments)
				var rect := Rect2(from,Vector2.ZERO).expand(to).grow(float(feature[1]))
				for x in range(floori(rect.position.x/CELL_SIZE),floori(rect.end.x/CELL_SIZE)+1):
					for y in range(floori(rect.position.y/CELL_SIZE),floori(rect.end.y/CELL_SIZE)+1):
						cells[Vector2i(x,y)] = true
		return

func sides(path: PackedVector2Array,half: float) -> PackedVector2Array:
	var result := PackedVector2Array()
	for i in path.size():
		var prev := (path[i]-path[maxi(i-1,0)]).normalized()
		var next := (path[mini(i+1,path.size()-1)]-path[i]).normalized()
		if i==0: prev = next
		if i==path.size()-1: next = prev
		var normal := Vector2(-prev.y,prev.x)
		var following := Vector2(-next.y,next.x)
		var join := (normal+following).normalized()
		result.append(join*(half/maxf(.62,join.dot(normal))))
	return result

func ribbon(path: PackedVector2Array,side: PackedVector2Array) -> PackedVector2Array:
	var ring := PackedVector2Array()
	for i in path.size(): ring.append(path[i]+side[i])
	for i in range(path.size()-1,-1,-1): ring.append(path[i]-side[i])
	return ring

func near_channel(ring: PackedVector2Array) -> bool:
	if cut.is_empty() or ring.is_empty(): return false
	var rect := Rect2(ring[0],Vector2.ZERO)
	for p in ring: rect = rect.expand(p)
	for x in range(floori(rect.position.x/CELL_SIZE),floori(rect.end.x/CELL_SIZE)+1):
		for y in range(floori(rect.position.y/CELL_SIZE),floori(rect.end.y/CELL_SIZE)+1):
			if cells.has(Vector2i(x,y)): return true
	return false

func land_pieces(ring: PackedVector2Array) -> Array[PackedVector2Array]:
	if built and near_channel(ring):
		return Geometry2D.clip_polygons(ring,cut)
	return [ring]

func build_ground(ground: StaticBody3D,bounds: Rect2,g: RefCounted) -> bool:
	if cut.is_empty(): return false
	var pieces := dry_areas(bounds)
	if pieces.is_empty(): return false
	var terrain := SurfaceTool.new()
	terrain.begin(Mesh.PRIMITIVE_TRIANGLES)
	var collision := PackedVector3Array()
	for piece in pieces:
		# The river enters and leaves the rectangle, so the dry areas are independent polygons.
		var indices := Geometry2D.triangulate_polygon(piece)
		if indices.is_empty(): return false
		for i in range(0,indices.size(),3):
			var a: Vector2 = piece[indices[i]]
			var b: Vector2 = piece[indices[i+1]]
			var c: Vector2 = piece[indices[i+2]]
			for p in [a,b,c]:
				terrain.add_vertex(g.point(p,-.085))
				collision.append(g.point(p,0))
	terrain.generate_normals()
	var mesh := MeshInstance3D.new()
	mesh.name = "DryGround"
	mesh.mesh = terrain.commit()
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("868478")
	material.roughness = 1
	mesh.material_override = material
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ground.add_child(mesh)
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(collision)
	shape.backface_collision = true
	var floor := CollisionShape3D.new()
	floor.name = "DryGroundCollision"
	floor.shape = shape
	ground.add_child(floor)
	built = true
	return true

func dry_areas(bounds: Rect2) -> Array[PackedVector2Array]:
	var pieces := clip_ground(bounds)
	for piece in pieces:
		if not Geometry2D.is_polygon_clockwise(piece): continue
		# A contained channel produces a polygon hole. Slice through it before triangulating.
		var extent := Rect2(piece[0],Vector2.ZERO)
		for at in piece: extent = extent.expand(at)
		var split := extent.get_center().y
		var north := Rect2(bounds.position,Vector2(bounds.size.x,split-bounds.position.y))
		var south := Rect2(Vector2(bounds.position.x,split),Vector2(bounds.size.x,bounds.end.y-split))
		var dry := clip_ground(north)
		dry.append_array(clip_ground(south))
		return dry
	return pieces

func clip_ground(bounds: Rect2) -> Array[PackedVector2Array]:
	var land := PackedVector2Array([bounds.position,Vector2(bounds.end.x,bounds.position.y),bounds.end,Vector2(bounds.position.x,bounds.end.y)])
	return Geometry2D.clip_polygons(land,cut)

func build_channel(parent: Node3D,bounds: Rect2,g: RefCounted) -> void:
	if not built: return
	var water_sectors: Dictionary = {}
	var materials := ShaderMaterial.new()
	materials.shader = WATER_SHADER
	var root := Node3D.new()
	root.name = "MargilanSay"
	parent.add_child(root)
	for i in range(1,points.size()):
		var a := points[i-1]
		var b := points[i]
		var segments := maxi(1,ceili(a.distance_to(b)/32))
		for j in segments:
			var t0 := float(j)/segments
			var t1 := float(j+1)/segments
			var from := a.lerp(b,t0)
			var to := a.lerp(b,t1)
			var center := from.lerp(to,.5)
			if not bounds.has_point(center): continue
			var d0 := offsets[i-1].lerp(offsets[i],t0)
			var d1 := offsets[i-1].lerp(offsets[i],t1)
			var land: SurfaceTool = g.sector(center)
			g.ground_plan.exclude_trees(PackedVector2Array([from+d0,to+d1,to-d1,from-d0]))
			for side in [-1,1]:
				var upper_a: Vector2 = from+d0*side
				var upper_b: Vector2 = to+d1*side
				var lower_a: Vector2 = from+d0*side*.70
				var lower_b: Vector2 = to+d1*side*.70
				var lip_a: Vector2 = from+d0*side*1.12
				var lip_b: Vector2 = to+d1*side*1.12
				quad(g,land,g.point(upper_a,-.07),g.point(upper_b,-.07),g.point(lower_b,BED_LEVEL),g.point(lower_a,BED_LEVEL),CONCRETE,side>0,true)
				quad(g,land,g.point(lip_a,.027),g.point(lip_b,.027),g.point(upper_b,.027),g.point(upper_a,.027),CONCRETE.lightened(.11),side<0,false)
				quad(g,land,g.point(upper_a,.027),g.point(upper_b,.027),g.point(upper_b,-.07),g.point(upper_a,-.07),CONCRETE,side>0,false)
			quad(g,land,g.point(from+d0*.70,BED_LEVEL),g.point(from-d0*.70,BED_LEVEL),g.point(to-d1*.70,BED_LEVEL),g.point(to+d1*.70,BED_LEVEL),BED,false,true)
			var key := Vector2i((center/180.0).floor())
			if not water_sectors.has(key):
				var surface := SurfaceTool.new()
				surface.begin(Mesh.PRIMITIVE_TRIANGLES)
				water_sectors[key] = surface
			var water: SurfaceTool = water_sectors[key]
			for p in [from+d0*.86,from-d0*.86,to-d1*.86,from+d0*.86,to-d1*.86,to+d1*.86]:
				water.add_vertex(g.point(p,WATER_LEVEL))
	for key in water_sectors:
		var surface: SurfaceTool = water_sectors[key]
		surface.generate_normals()
		var mesh := MeshInstance3D.new()
		mesh.name = "Water_%d_%d" % [key.x,key.y]
		mesh.mesh = surface.commit()
		mesh.material_override = materials
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mesh)
	root.set_meta("water_level",WATER_LEVEL)
	root.set_meta("bed_level",BED_LEVEL)

func bridge_deck(g: RefCounted,st: SurfaceTool,path: PackedVector2Array,half: float) -> bool:
	if not built or path.size()<2 or not near_channel(path): return false
	if Geometry2D.intersect_polyline_with_polygon(path,cut).is_empty(): return false
	var ring := ribbon(path,sides(path,half))
	if Geometry2D.is_polygon_clockwise(ring): ring.reverse()
	g.floor_polygon(st,ring,-.065,CONCRETE)
	g.floor_polygon(st,ring,-.55,CONCRETE.darkened(.22))
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i+1)%ring.size()]
		g.quad(st,g.point(a,-.55),g.point(b,-.55),g.point(b,-.065),g.point(a,-.065),CONCRETE)
	var faces: PackedVector3Array = g.faces.get(st,PackedVector3Array())
	for i in Geometry2D.triangulate_polygon(ring):
		faces.append(g.point(ring[i],0))
	g.faces[st] = faces
	crossings += 1
	return true

func quad(g: RefCounted,st: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,d: Vector3,color: Color,flip: bool,collides: bool) -> void:
	if flip: g.quad(st,d,c,b,a,color)
	else: g.quad(st,a,b,c,d,color)
	if collides:
		var faces: PackedVector3Array = g.faces.get(st,PackedVector3Array())
		faces.append_array(PackedVector3Array([a,b,c,a,c,d]))
		g.faces[st] = faces
