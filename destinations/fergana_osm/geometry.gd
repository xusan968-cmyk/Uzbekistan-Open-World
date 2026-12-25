extends RefCounted

const GroundPlan = preload("res://destinations/fergana_osm/ground_plan.gd")
const StreetHomes = preload("res://destinations/fergana_osm/street_homes.gd")
const Facade = preload("res://destinations/fergana_osm/facade.gd")
const HomeRoof = preload("res://destinations/fergana_osm/home_roof.gd")
const SurveyedResidences = preload("res://destinations/fergana_osm/surveyed_residences.gd")
const WetSurface = preload("res://destinations/fergana_osm/wet_surface.gdshader")
const UzbekistanFlag = preload("res://uzbekistan_flag.gd")
const AirportGeometry = preload("res://destinations/fergana_osm/airport_geometry.gd")
const Places = preload("res://destinations/fergana_osm/places.gd")
const PlaceArchitecture = preload("res://destinations/fergana_osm/place_architecture.gd")
const QashqarArchitecture = preload("res://destinations/fergana_osm/qashqar_architecture.gd")
const Cityscape = preload("res://destinations/fergana_osm/cityscape.gd")
const CityLandmarks = preload("res://destinations/fergana_osm/city_landmarks.gd")
const RiverChannel = preload("res://destinations/fergana_osm/river_channel.gd")
const DistrictArchitecture = preload("res://destinations/fergana_osm/district_architecture.gd")
const CivicLandmarks = preload("res://destinations/fergana_osm/civic_landmarks.gd")
const StreetFrontages = preload("res://destinations/fergana_osm/street_frontages.gd")
const CenterFacades = preload("res://destinations/fergana_osm/center_facades.gd")
const CenterStreets = preload("res://destinations/fergana_osm/center_streets.gd")
const CenterTrees = preload("res://destinations/fergana_osm/center_trees.gd")
const Fuel = preload("res://destinations/fergana_osm/fuel_station_geometry.gd")

const SECTOR_SIZE := 180.0
const ROAD := Color("444e54")
const WALK := Color("b8ad97")
const PARK := Color("719356")
const MAIN_STREETS := ["trunk", "primary", "secondary", "tertiary"]
const STREET_SURFACES := {
	"concrete": Color("91938c"), "paving_stones": Color("a6a197"),
	"cobblestone": Color("888077"), "paved": Color("888985"),
	"dirt": Color("9b8a6d"), "unpaved": Color("9b8a6d"), "gravel": Color("9b9690"),
}
const WALLS := [Color("dfc6a9"), Color("c2987e"), Color("e0d3ba"), Color("a9bdb0"), Color("bec7c9")]
const ROOFS := [Color("915c4d"), Color("a16c52"), Color("767572"), Color("6e817d"), Color("8d8980")]

var chunks: Dictionary = {}
var faces: Dictionary = {}
var windows: Dictionary = {}
var trunk_mesh: Array
var crown_mesh: Array
var ground_plan := GroundPlan.new()
var facades: Dictionary = {}
var tree_batches: Dictionary = {}
var tree_meshes: Array[ArrayMesh] = []
var tree_count := 0
var tree_cell_size := SECTOR_SIZE
var used_surfaces: Dictionary = {}
var tree_positions: Dictionary = {}
var palace_garden := PackedVector2Array()
var building_uses: Dictionary = {}
var building_forms: Dictionary = {}
var place_architecture := PlaceArchitecture.new()
var center_facades := CenterFacades.new()
var river := RiverChannel.new()
var generic_building_count := 0
var matched_homes := 0
var street_wall_count := 0
var home_roof_count := 0
var footprint_roof_count := 0
var surveyed_residence_count := 0

func build(parent: Node3D, map: Dictionary) -> void:
	building_uses = map.get("building_usage",{})
	building_forms = map.get("cityscape",{}).get("buildings",{})
	tree_cell_size = 64.0 if map.has("citywide") else SECTOR_SIZE
	place_architecture.install(map,self)
	ground_plan.install(map)
	for footprint in map.get("district_buildings",[]):
		ground_plan.exclude_trees(outline(footprint[4]))
	StreetFrontages.prepare(self,map)
	var bounds := Rect2(Vector2(map.bounds[0], map.bounds[1]), Vector2(map.bounds[2] - map.bounds[0], map.bounds[3] - map.bounds[1]))
	var ground := StaticBody3D.new()
	ground.name = "Ground"
	parent.add_child(ground)
	river.install(map,self)
	if river.build_ground(ground,bounds.grow(40),self):
		river.build_channel(parent,bounds.grow(48),self)
	else:
		box(ground, Vector3(bounds.get_center().x, -.65, bounds.get_center().y), Vector3(bounds.size.x + 80, 1.3, bounds.size.y + 80), Color("868478"), true)
	for axis in 2:
		for side in [-1, 1]:
			var offset := bounds.size[axis] * .5 + 4.0
			var center := Vector3(bounds.get_center().x, 4.0, bounds.get_center().y)
			center[2 * axis] += side * offset
			var extent := Vector3(bounds.size.x + 10, 8, bounds.size.y + 10)
			extent[2 * axis] = 1.0
			box(ground, center, extent, Color.BLACK, false)

	prepare_tree_meshes()
	var special_buildings: Array = []
	var civic_models: Dictionary = map.get("civic_models",{})
	var civic_count := 0
	var fuel_sites: Array = map.get("fuel_sites",[])
	var fuel_buildings := {}
	var fuel_roofs := {}
	for site: Dictionary in fuel_sites:
		if int(site.get("building",0))>0: fuel_buildings[int(site.building)] = true
		if site.get("roof_id")!=null: fuel_roofs[int(site.roof_id)] = true
	for landmark in map.get("landmark_models",[]):
		special_buildings.append_array(landmark.replaced)
		install_landmark(parent,landmark)
		if landmark.has("flag_at"):
			install_flag(parent,parent.get_node(NodePath(landmark.name)),landmark.flag_at)
	if map.has("airport"):
		AirportGeometry.new().build(parent,map.airport,self)
	if map.has("stadium"):
		var stadium = preload("res://game_istiqlol_stadium.gd").new()
		parent.add_child(stadium)
		stadium.install(map.stadium)
	Cityscape.build_ground(parent,map,bounds,self)
	Cityscape.build_boundaries(parent,map,bounds,self)
	Fuel.build_sites(parent,self,fuel_sites)
	CityLandmarks.al_ferghani(parent,self,map.get("cityscape",{}).get("al_ferghani",[]))
	CenterStreets.new().build(parent,self)
	for park in map.parks:
		var ring := outline(park[3])
		if int(park[0])==221500026: palace_garden = ring
		var surface := sector(center_of(ring))
		var layer := -.025 if int(park[0]) in QashqarArchitecture.PARKING_ISLANDS else (-.048 if park[2] != "pitch" else -.037)
		floor_polygon(surface, ring, layer, PARK if park[2] != "pitch" else Color("80946a"),true)
		if int(park[0])==221500026:
			plant_palace_park(parent,ring)
		elif park[2]!="pitch":
			plant_park(ring,int(park[0]))
	var road_directions: Dictionary = {}
	var bridge_ids := {925068313:true}
	for bridge in map.get("cityscape",{}).get("bridges",[]): bridge_ids[int(bridge[0])] = true
	var street_profiles: Dictionary = map.get("cityscape",{}).get("street_profiles",{})
	for road in map.roads:
		var profile: Array = street_profiles.get(str(int(road[0])),["",0,""])
		var bridge: bool = bridge_ids.has(int(road[0]))
		road_strip(road,bounds.grow(4),road_directions,not bridge,profile)
	parent.set_meta("mapped_street_profiles",street_profiles.size())
	plant_verges(map,bounds.grow(-8))
	for raw in map.crossings:
		var at := Vector2(raw[0], raw[1])
		if road_directions.has(at):
			var tangent: Vector2 = road_directions[at][0]
			var width: float = road_directions[at][1]
			var normal := Vector2(-tangent.y, tangent.x)
			var surface := sector(at)
			for offset in range(-floori(width * .5) + 1, floori(width * .5)):
				var pos := at + normal * offset
				strip(surface, pos - tangent * 1.2, pos + tangent * 1.2, .25, .066, Color("e2dccb"))
	for footprint in map.buildings:
		if fuel_roofs.has(int(footprint[0])): continue
		if map.has("stadium") and int(footprint[0]) in map.stadium.replaced: continue
		if map.has("airport") and int(footprint[0])==int(map.airport.id): continue
		if not palace_garden.is_empty() and int(footprint[0])==QashqarArchitecture.APARTMENT_PLOT: continue
		var ring := outline(footprint[4])
		var center := center_of(ring)
		if bounds.grow(16).has_point(center):
			if footprint[0] in special_buildings:
				footprint_collision(sector(center),ring,float(footprint[3]))
			elif civic_models.has(str(int(footprint[0]))):
				CivicLandmarks.build(parent,self,ring,civic_models[str(int(footprint[0]))])
				civic_count += 1
			elif fuel_buildings.has(int(footprint[0])):
				Fuel.kiosk(self,sector(center),ring)
			else:
				building(sector(center), ring, footprint)
	var satellite_count := 0
	for footprint in map.get("satellite_buildings",[]):
		var ring := outline(footprint[4])
		var center := center_of(ring)
		if not bounds.has_point(center): continue
		var color := posmod(floori(center.x/110)+floori(center.y/110)*3,4)
		building(sector(center),ring,footprint,["lowrise",footprint[3],color,[]])
		satellite_count += 1
	var district_count := 0
	var district_profiles: Dictionary = map.get("district_profiles",{})
	var district_uses: Dictionary = map.get("district_building_usage",{})
	for footprint in map.get("district_buildings",[]):
		var ring := outline(footprint[4])
		var center := center_of(ring)
		var key := str(int(footprint[0]))
		var usage: Dictionary = district_uses.get(key,{})
		if civic_models.has(key):
			CivicLandmarks.build(parent,self,ring,civic_models[key])
			civic_count += 1
		elif fuel_roofs.has(int(footprint[0])):
			pass
		elif fuel_buildings.has(int(footprint[0])):
			Fuel.kiosk(self,sector(center),ring)
		elif place_architecture.accepts(usage):
			place_architecture.build(sector(center),ring,footprint,usage)
		else:
			DistrictArchitecture.build(self,sector(center),ring,footprint,district_profiles.get(key,[]))
		district_count += 1
	DistrictArchitecture.build_rails(self,map.get("railways",[]),bounds)

	preload("res://destinations/fergana_osm/place_details.gd").new().build(parent,map,self)
	place_architecture.sites(parent,map)
	if not palace_garden.is_empty():
		var qashqar := QashqarArchitecture.new()
		qashqar.park_entrance(parent,self)
		qashqar.apartment(self)
	StreetFrontages.build(self,map)
	center_facades.install_signs(parent)
	parent.set_meta("center_survey_facades",center_facades.building_count)
	parent.set_meta("street_frontages",true)
	parent.set_meta("classified_buildings",building_uses.size())
	parent.set_meta("facade_revision",3)
	parent.set_meta("street_matches",matched_homes)
	parent.set_meta("street_walls",street_wall_count)
	print("FFC_STREET_FINISH matches=",matched_homes," walls=",street_wall_count," generic=",generic_building_count," district=",district_count)
	parent.set_meta("profiled_buildings",generic_building_count)
	parent.set_meta("pitched_home_roofs",home_roof_count)
	parent.set_meta("complex_home_roofs",footprint_roof_count)
	parent.set_meta("surveyed_residences",surveyed_residence_count)
	parent.set_meta("cityscape_modelled_footprints",building_forms.size())
	parent.set_meta("satellite_buildings",satellite_count)
	parent.set_meta("district_buildings",district_count)
	parent.set_meta("civic_landmarks",civic_count)
	if river.built:
		parent.set_meta("margilan_say_bridges",river.crossings)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = .92
	var surface_material := ShaderMaterial.new()
	surface_material.shader = WetSurface
	var wall_material := Facade.material()
	for index in chunks:
		var part := StaticBody3D.new()
		part.name = "Sector_%d_%d" % [index.x, index.y]
		parent.add_child(part)
		var st: SurfaceTool = chunks[index]
		if used_surfaces.has(st):
			st.generate_normals()
			st.index()
			var instance := MeshInstance3D.new()
			instance.name = "Geometry"
			instance.mesh = st.commit()
			instance.material_override = surface_material
			part.add_child(instance)
		if facades.has(st):
			var walls: SurfaceTool = facades[st]
			walls.generate_normals()
			walls.index()
			var wall := MeshInstance3D.new()
			wall.name = "Facades"
			wall.mesh = walls.commit()
			wall.material_override = wall_material
			part.add_child(wall)
		if windows.has(st):
			var details: SurfaceTool = windows[st]
			details.generate_normals()
			details.index()
			var glazing := MeshInstance3D.new()
			glazing.name = "FacadeDetails"
			glazing.position = Vector3((index.x+.5)*SECTOR_SIZE,0,(index.y+.5)*SECTOR_SIZE)
			glazing.mesh = local_mesh(details,glazing.position)
			glazing.material_override = material
			glazing.visibility_range_end = 180.0
			glazing.visibility_range_end_margin = 14.0
			glazing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			part.add_child(glazing)
		if not faces.has(st):
			continue
		var hull := ConcavePolygonShape3D.new()
		hull.set_faces(faces[st])
		hull.backface_collision = true
		var collider := CollisionShape3D.new()
		collider.name = "Buildings"
		collider.shape = hull
		part.add_child(collider)
	for key: Vector3i in tree_batches:
		var transforms: Array = tree_batches[key]
		var origin := Vector3((key.x+.5)*tree_cell_size,0,(key.y+.5)*tree_cell_size)
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_colors = true
		multimesh.mesh = tree_meshes[key.z]
		multimesh.instance_count = transforms.size()
		for i in transforms.size():
			var local: Transform3D = transforms[i]
			local.origin -= origin
			multimesh.set_instance_transform(i,local)
			multimesh.set_instance_color(i,Color(.88,.92,.83).lerp(Color(1.12,1.1,1.02),float(i%7)/6.0))
		var batch := MultiMeshInstance3D.new()
		batch.name = "Trees_%d_%d_%d" % [key.x,key.y,key.z]
		batch.position = origin
		batch.multimesh = multimesh
		batch.material_override = material
		batch.visibility_range_end = 350.0 if key.z>=CenterTrees.PLANE else 430.0
		parent.add_child(batch)
	parent.set_meta("tree_count",tree_count)
	place_architecture.g = null

func install_landmark(parent: Node3D,landmark: Dictionary) -> void:
	var body := StaticBody3D.new()
	body.name = landmark.name
	body.position = Vector3(landmark.origin[0],0,landmark.origin[1])
	body.rotation.y = landmark.yaw
	body.set_meta("osm_id",int(landmark.id))
	parent.add_child(body)
	var imported: Node3D = load(landmark.file).instantiate()
	body.add_child(copy_landmark_visual(imported))
	imported.free()
	for raw in landmark.boxes:
		var shape := BoxShape3D.new()
		shape.size = Vector3(raw.size[0],raw.size[1],raw.size[2])
		var collider := CollisionShape3D.new()
		collider.shape = shape
		collider.position = Vector3(raw.at[0],raw.at[1],raw.at[2])
		collider.rotation.y = raw.yaw
		body.add_child(collider)

func copy_landmark_visual(source: Node3D) -> Node3D:
	# Store plain mesh nodes in the city bake, rather than nested imported scene roots.
	var copy: Node3D = MeshInstance3D.new() if source is MeshInstance3D else Node3D.new()
	copy.name = source.name
	copy.transform = source.transform
	if source is MeshInstance3D:
		copy.mesh = source.mesh
		copy.material_override = source.material_override
		for surface in source.get_surface_override_material_count():
			copy.set_surface_override_material(surface,source.get_surface_override_material(surface))
	for child in source.get_children():
		if child is Node3D: copy.add_child(copy_landmark_visual(child))
	return copy

func footprint_collision(surface: SurfaceTool,ring: PackedVector2Array,height: float) -> void:
	var collision: PackedVector3Array = faces.get(surface,PackedVector3Array())
	for i in ring.size():
		var a := point(ring[i],-.04)
		var b := point(ring[(i+1)%ring.size()],-.04)
		var c := b+Vector3.UP*(height+.04)
		var d := a+Vector3.UP*(height+.04)
		collision.append_array(PackedVector3Array([a,b,c,a,c,d]))
	var indices := Geometry2D.triangulate_polygon(ring)
	for i in range(0,indices.size(),3):
		collision.append_array(PackedVector3Array([point(ring[indices[i]],height),point(ring[indices[i+1]],height),point(ring[indices[i+2]],height)]))
	faces[surface] = collision

func install_flag(parent: Node3D,palace: Node3D,at: Array) -> void:
	var stand := StaticBody3D.new()
	stand.name = "PalaceFlag"
	stand.position = palace.transform*Vector3(at[0],at[1],at[2])
	stand.rotation.y = palace.rotation.y
	parent.add_child(stand)
	stand.set_meta("pole_height",65.0)
	box(stand,Vector3(0,.10,0),Vector3(7.6,.2,7.6),Color("b4b4a5"),true)
	box(stand,Vector3(0,.35,0),Vector3(5.4,.3,5.4),Color("d6d2c7"),true)
	box(stand,Vector3(0,.67,0),Vector3(2.4,.38,2.4),Color("aaa99f"),true)
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color("d3d8d8")
	metal.metallic = .65
	metal.roughness = .4
	var pole := MeshInstance3D.new()
	pole.name = "Flagpole"
	var shaft := CylinderMesh.new()
	shaft.height = 64.1
	shaft.bottom_radius = .24
	shaft.top_radius = .095
	shaft.radial_segments = 12
	shaft.rings = 0
	pole.mesh = shaft
	pole.material_override = metal
	pole.position.y = 32.85
	stand.add_child(pole)
	var collider := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.height = 64.1
	shape.radius = .24
	collider.shape = shape
	collider.position.y = 32.85
	stand.add_child(collider)
	var top := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = .18
	ball.height = .36
	ball.radial_segments = 12
	ball.rings = 5
	top.mesh = ball
	top.material_override = metal
	top.position.y = 65.0
	stand.add_child(top)
	stand.add_child(UzbekistanFlag.make_cloth(Vector3(0,64.5,0)))

func local_mesh(surface: SurfaceTool,origin: Vector3) -> ArrayMesh:
	var arrays := surface.commit_to_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in vertices.size(): vertices[i] -= origin
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return result

func sector(at: Vector2) -> SurfaceTool:
	var index := Vector2i((at / SECTOR_SIZE).floor())
	if not chunks.has(index):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		chunks[index] = st
	return chunks[index]

func outline(raw: Array) -> PackedVector2Array:
	var points := PackedVector2Array()
	for point in raw:
		points.append(Vector2(point[0], point[1]))
	return points

func center_of(ring: PackedVector2Array) -> Vector2:
	var center := Vector2.ZERO
	for point in ring:
		center += point
	return center / ring.size()

func plant_park(ring: PackedVector2Array, park_id: int) -> void:
	var bounds := Rect2(ring[0], Vector2.ZERO)
	for at in ring:
		bounds = bounds.expand(at)
	var rng := RandomNumberGenerator.new()
	rng.seed = park_id
	var planted := 0
	var spacing := 8.7
	for x in ceili(bounds.size.x/spacing):
		for z in ceili(bounds.size.y/spacing):
			if planted>=1800: return
			var at := bounds.position+Vector2(x+.5+rng.randf_range(-.3,.3),z+.5+rng.randf_range(-.3,.3))*spacing
			if rng.randf()>.85 or not Geometry2D.is_point_in_polygon(at,ring) or not ground_plan.tree_space(at): continue
			var scale := rng.randf_range(.95,1.55)
			var kind := 1 if rng.randf()<.24 else 0
			add_tree(at,scale,kind,rng.randf()*TAU)
			planted += 1

func plant_palace_park(parent: Node3D,ring: PackedVector2Array) -> void:
	var plan := Rect2(ring[0],Vector2.ZERO)
	for at in ring: plan = plan.expand(at)
	# The satellite view has small stands on lawn panels and denser planting at the perimeter.
	# The square at the palace and the four basins remain clear.
	var palace: Node3D = parent.get_node_or_null("SanatSaroyi")
	var palace_inverse := palace.transform.affine_inverse() if palace!=null else Transform3D.IDENTITY
	var plazas: Array[Vector2] = [Vector2(630.59,548.05),Vector2(521.26,683.29),Vector2(990.51,841.15),Vector2(880.73,975.95)]
	var rng := RandomNumberGenerator.new()
	rng.seed = 221500026
	var grove := FastNoiseLite.new()
	grove.seed = 221500026
	grove.frequency = .019
	var before := tree_count
	const STEP := 8.4
	for x in ceili(plan.size.x/STEP):
		for z in ceili(plan.size.y/STEP):
			var at := plan.position+Vector2(x+.28+(z%2)*.5+rng.randf_range(-.38,.38),z+.5+rng.randf_range(-.33,.33))*STEP
			if not Geometry2D.is_point_in_polygon(at,ring) or not ground_plan.tree_space(at): continue
			if palace!=null:
				var local := palace_inverse*point(at,0)
				if absf(local.x)<24 and local.z>24 and local.z<104: continue
			if plazas.any(func(center: Vector2): return center.distance_squared_to(at)<216.0): continue
			var edge := INF
			for i in ring.size():
				var closest := Geometry2D.get_closest_point_to_segment(at,ring[i],ring[(i+1)%ring.size()])
				edge = minf(edge,closest.distance_squared_to(at))
			var density := .62+grove.get_noise_2dv(at)*.47
			if edge<30.0*30.0: density += .28
			if rng.randf()>density: continue
			var kind := 1 if rng.randf()<.20 else 0
			add_tree(at,rng.randf_range(.78,1.47),kind,rng.randf()*TAU)
	parent.set_meta("palace_park_trees",tree_count-before)

func add_tree(at: Vector2,size: float,kind: int,yaw: float) -> void:
	var cell := Vector2i((at/tree_cell_size).floor())
	var key := Vector3i(cell.x,cell.y,kind)
	if not tree_batches.has(key): tree_batches[key] = []
	var axes := Basis(Vector3.UP,yaw).scaled(Vector3.ONE*size)
	tree_batches[key].append(Transform3D(axes,point(at,0)))
	tree_positions[Vector2i((at/6.0).floor())] = at
	tree_count += 1
	var st := sector(at)
	var collision: PackedVector3Array = faces.get(st,PackedVector3Array())
	var radius := float([.16,.16,.38,.235,.31][kind])*size
	for i in 6:
		var a := point(at+Vector2.from_angle(i*TAU/6.0)*radius,.03)
		var b := point(at+Vector2.from_angle((i+1)*TAU/6.0)*radius,.03)
		collision.append_array(PackedVector3Array([a,b,b+Vector3.UP*2.1*size,a,b+Vector3.UP*2.1*size,a+Vector3.UP*2.1*size]))
	faces[st] = collision

func plant_verges(map: Dictionary,bounds: Rect2) -> void:
	var pitches: Array[PackedVector2Array] = []
	for park in map.parks:
		if park[2]=="pitch": pitches.append(outline(park[3]))
	var count := 0
	for road in map.roads:
		if road[6] or float(road[3])<5.5 or road[2]=="service": continue
		var nodes: Array = road[5]
		var offset := float(road[3])*.5+GroundPlan.sidewalk_width(road[3])+3.2
		for i in range(1,nodes.size()):
			var a := Vector2(nodes[i-1][1],nodes[i-1][2])
			var b := Vector2(nodes[i][1],nodes[i][2])
			var length := a.distance_to(b)
			var side := (b-a).normalized().orthogonal()
			for j in floori(length/18.0):
				for sign in [-1,1]:
					var at: Vector2 = a.lerp(b,(j+.5)*18.0/length)+side*offset*float(sign)
					if not bounds.has_point(at) or not ground_plan.tree_space(at): continue
					if pitches.any(func(ring): return Geometry2D.is_point_in_polygon(at,ring)): continue
					var cell := Vector2i((at/6.0).floor())
					var nearby := false
					for x in range(-1,2):
						for y in range(-1,2):
							var key := cell+Vector2i(x,y)
							if tree_positions.has(key) and Vector2(tree_positions[key]).distance_squared_to(at)<36.0: nearby = true
					if nearby: continue
					add_tree(at,1.05+fposmod(float(road[0])*.017+j*.13,.35),0,float(j))
					count += 1
					if count>=1400: return

func prepare_tree_meshes() -> void:
	var trunk := CylinderMesh.new()
	trunk.top_radius = .10
	trunk.bottom_radius = .15
	trunk.height = 2.4
	trunk.radial_segments = 6
	trunk.rings = 0
	var crown := SphereMesh.new()
	crown.height = 2.8
	crown.radius = 1.55
	crown.radial_segments = 8
	crown.rings = 3
	trunk_mesh = trunk.get_mesh_arrays()
	crown_mesh = crown.get_mesh_arrays()
	for kind in 2:
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		plant_mesh(surface,trunk_mesh,Vector3.UP*1.2,1.0,Color("6d5847"))
		if kind==0:
			plant_mesh(surface,crown_mesh,Vector3(0,3.25,0),1.2,Color("50764c"))
			plant_mesh(surface,crown_mesh,Vector3(.74,4.05,.2),.92,Color("678952"))
			plant_mesh(surface,crown_mesh,Vector3(-.67,3.9,-.3),.88,Color("5c814d"))
		else:
			for tier in 3:
				var cone := CylinderMesh.new()
				cone.top_radius = 0
				cone.bottom_radius = 1.6-tier*.38
				cone.height = 2.5
				cone.radial_segments = 9
				cone.rings = 0
				plant_mesh(surface,cone.get_mesh_arrays(),Vector3.UP*(2.5+tier*1.1),1.0,Color("37674e").lightened(tier*.035))
		surface.generate_normals()
		surface.index()
		tree_meshes.append(surface.commit())
	CenterTrees.append_meshes(self)

func plant_mesh(surface: SurfaceTool, arrays: Array, at: Vector3, size: float, color: Color) -> void:
	var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i in range(0, indices.size(), 3):
		triangle(surface, at + positions[indices[i]] * size, at + positions[indices[i + 1]] * size,
			at + positions[indices[i + 2]] * size, color)

func road_strip(road: Array,bounds: Rect2,directions: Dictionary,land_only: bool,profile: Array) -> void:
	var points: Array = road[5]
	var half: float = road[3] * .5
	var walk: bool = road[6]
	var kind: String = road[2]
	var main_street := kind in MAIN_STREETS
	var surface_kind: String = profile[0]
	var road_color: Color = STREET_SURFACES.get(surface_kind,ROAD if main_street else Color("535b5c"))
	var road_height := .022 if main_street else (.016 if kind=="service" else .019)
	var sidewalk: String = profile[2]
	var has_pavement := not land_only or (sidewalk not in ["no","none","separate"] and (kind!="service" or sidewalk in ["both","yes","left","right"]))
	var lane_count := clampi(int(profile[1]),0,6)
	for i in range(1, points.size()):
		var a := Vector2(points[i - 1][1], points[i - 1][2])
		var b := Vector2(points[i][1], points[i][2])
		var length := a.distance_to(b)
		if length < .04 or not (bounds.has_point(a) or bounds.has_point(b)):
			continue
		var st := sector(a.lerp(b, .5))
		var tangent := (b - a) / length
		var in_palace: bool = not palace_garden.is_empty() and Geometry2D.is_point_in_polygon((a+b)*.5,palace_garden)
		if walk or (in_palace and kind=="service"):
			var paving: Color = Color("f2f2ed") if in_palace else STREET_SURFACES.get(surface_kind,WALK.lightened(.07) if kind=="pedestrian" else WALK)
			strip(st, a, b, half, -.018, paving,land_only)
			cap(st, a, half, -.018, paving,land_only)
			cap(st, b, half, -.018, paving,land_only)
			continue
		if has_pavement:
			var pavement_width := GroundPlan.sidewalk_width(road[3]) if main_street else 1.35
			var normal := Vector2(-tangent.y,tangent.x)
			if sidewalk in ["left","right"]:
				var side := -1 if sidewalk=="left" else 1
				var center := normal*side*(half+pavement_width*.48)
				strip(st,a+center,b+center,pavement_width*.52,-.016,WALK,land_only)
				cap(st,a+center,pavement_width*.51,-.016,WALK,land_only)
				cap(st,b+center,pavement_width*.51,-.016,WALK,land_only)
			else:
				var verge := half+pavement_width
				strip(st,a,b,verge,-.016,WALK,land_only)
				cap(st,a,verge,-.016,WALK,land_only)
				cap(st,b,verge,-.016,WALK,land_only)
			if main_street:
				for side in [-1,1]:
					if sidewalk=="left" and side>0 or sidewalk=="right" and side<0: continue
					var edge: Vector2 = normal*side*half
					strip(st,a+edge,b+edge,.085,-.008,Color("c5bbab"),land_only)
		strip(st, a, b, half, road_height, road_color,land_only)
		cap(st, a, half, road_height, road_color,land_only)
		cap(st, b, half, road_height, road_color,land_only)
		directions[a] = [tangent, half * 2.0]
		directions[b] = [tangent, half * 2.0]
		if half>=2.85 and main_street and not STREET_SURFACES.has(surface_kind):
			var surveyed_boulevard := int(road[0]) in CenterStreets.BOULEVARD_ROADS and CenterStreets.BOULEVARD_SECTION.has_point((a+b)*.5)
			mark_lanes(st,a,tangent,half,length,2 if surveyed_boulevard else lane_count,int(road[4]),land_only)

func mark_lanes(st: SurfaceTool,start: Vector2,tangent: Vector2,half: float,length: float,lanes: int,oneway: int,land_only: bool) -> void:
	var count := lanes if lanes>0 else (2 if oneway==0 else 1)
	if count<2 or half*2.0/count<2.5: return
	# A three-lane two-way road needs lanes:forward and lanes:backward to place its divider.
	if oneway==0 and count%2!=0: return
	var normal := Vector2(-tangent.y,tangent.x)
	for lane in range(1,count):
		var at := start+normal*(half*2.0*lane/count-half)
		for distance in range(6,floori(length)-5,9):
			strip(st,at+tangent*distance,at+tangent*(distance+3.4),.061,.043,Color("e2dccb"),land_only)

func strip(surface: SurfaceTool, a: Vector2, b: Vector2, half: float, y: float, color: Color, land_only := false) -> void:
	var tangent := (b - a).normalized()
	var side := Vector2(-tangent.y, tangent.x) * half
	if land_only:
		var ring := PackedVector2Array([a-side,b-side,b+side,a+side])
		if river.built and river.near_channel(ring):
			floor_polygon(surface,ring,y,color,true)
			return
	quad(surface, point(a - side, y), point(b - side, y), point(b + side, y), point(a + side, y), color)

func cap(surface: SurfaceTool, at: Vector2, radius: float, y: float, color: Color,land_only := false) -> void:
	if land_only and river.built and river.near_channel(PackedVector2Array([at-Vector2.ONE*radius,at+Vector2.ONE*radius])):
		var ring := PackedVector2Array()
		for i in 10: ring.append(at+Vector2.from_angle(i*TAU/10.0)*radius)
		floor_polygon(surface,ring,y,color,true)
		return
	for i in 10:
		var a := at + Vector2.from_angle(i * TAU / 10.0) * radius
		var b := at + Vector2.from_angle((i + 1) * TAU / 10.0) * radius
		triangle(surface, point(at,y), point(a,y), point(b,y), color)

func floor_polygon(surface: SurfaceTool, ring: PackedVector2Array, y: float, color: Color,land_only := false) -> void:
	var pieces: Array = [ring]
	if land_only:
		pieces = river.land_pieces(ring)
	for piece in pieces:
		var indices := Geometry2D.triangulate_polygon(piece)
		for i in range(0, indices.size(), 3):
			triangle(surface, point(piece[indices[i]],y), point(piece[indices[i + 1]],y), point(piece[indices[i + 2]],y), color)

func building(surface: SurfaceTool, shape: PackedVector2Array, footprint: Array, alternate_form: Array = []) -> void:
	var id := str(int(footprint[0]))
	# The OSM ring's 61 cm backtrack crosses its final wall. Keep the surveyed exterior.
	if id=="779389172" and shape.size()==11 and shape[9].is_equal_approx(Vector2(1325.87,-881.0)):
		shape = shape.duplicate()
		shape.remove_at(9)
	var usage: Dictionary = building_uses.get(id,{})
	if int(footprint[0])==CityLandmarks.MUSEUM:
		CityLandmarks.museum(self,surface,shape)
		return
	if int(footprint[0])==CityLandmarks.UNIVERSITY:
		CityLandmarks.university(self,surface,shape)
		return
	if int(footprint[0])==CityLandmarks.ST_SERGIUS:
		CityLandmarks.st_sergius(self,surface,shape)
		return
	if int(footprint[0])==CityLandmarks.QOMUS_CORNER:
		CityLandmarks.qomus_corner(self,surface,shape)
		return
	if center_facades.build(self,surface,shape,int(footprint[0])):
		return
	if SurveyedResidences.build(self,surface,shape,int(footprint[0])):
		surveyed_residence_count += 1
		return
	if int(footprint[0])==preload("res://destinations/fergana_osm/mosque_architecture.gd").ID:
		preload("res://destinations/fergana_osm/mosque_architecture.gd").new().build(surface,shape,usage,self)
		return
	if place_architecture.accepts(usage):
		place_architecture.build(surface,shape,footprint,usage)
		return
	generic_building_count += 1
	var kind: String = usage.get("kind","")
	var color_index := int(footprint[0]) % WALLS.size()
	var color: Color = WALLS[color_index]
	var roof: Color = ROOFS[color_index]
	var dedicated: bool = Places.WALLS.has(kind) and not usage.get("mixed_use",false)
	if dedicated:
		color = Color(Places.WALLS[kind])
		roof = Color("657579") if kind not in ["cafe","restaurant","education"] else Color("856c58")
	var height: float = footprint[3]
	var form: Array = building_forms.get(id,alternate_form)
	var style: String = form[0] if not form.is_empty() else ""
	var street_style: String = form[4] if form.size()>4 else ""
	if not form.is_empty():
		height = form[1]
		color = Color(Cityscape.WALL_COLORS[style][int(form[2])])
		roof = Color(Cityscape.ROOF_COLORS[style][int(form[2])])
	if street_style=="oqariq":
		color = [Color("e0d7c6"),Color("c9b17c"),Color("d2be9a")][posmod(int(footprint[0]),3)]
		roof = Color("918b7c")
	elif street_style=="yangilik":
		color = [Color("d6bd8c"),Color("d8cec1"),Color("beac8e")][posmod(int(footprint[0]),3)]
		roof = Color("aaa08a")
	var airport_pavilion: bool = int(footprint[0]) in [775407112,838799811,838799812,838799813,838799814,838799815,880301231,1521347178,1521347194,1521347195,1521347196,1521347197,1521347198,1521347199,1521347200]
	if airport_pavilion:
		height = 3.4 if int(footprint[0])>=1521347194 else 4.1
		color = Color("d5d6cd")
		roof = Color("3c4f56")
	if footprint[0] == 445879492:
		color = Color("e0caac")
		roof = Color("696d76")
		height = maxf(height, 14.0)
	var osm_id:=int(footprint[0])
	var palette:=StreetHomes.variant(center_of(shape),osm_id)
	var surveyed: Array=StreetHomes.PROFILES.get(osm_id,[])
	if not surveyed.is_empty():
		matched_homes+=1
		style=surveyed[0]
		height=surveyed[1]
		color=Color(surveyed[2])
		roof=Color(surveyed[3])
	elif street_style.is_empty() and not dedicated and not airport_pavilion and osm_id!=445879492:
		if style=="lowrise":
			color=Color(StreetHomes.PLASTER[palette])
			roof=Color(StreetHomes.ROOFS[palette])
		elif style=="block":
			color=Color(StreetHomes.BLOCKS[palette])
	var house := style=="lowrise" or (str(footprint[2]) in ["house","detached","semidetached_house","terrace","residential"] and height<8.6)
	var apartment := style=="block" or str(footprint[2]) in ["apartments","dormitory"]
	var service_building := style in ["utility","industrial"] or airport_pavilion
	var variation := float(posmod(int(footprint[0]),7)-3)*.012 if surveyed.is_empty() else 0.0
	color = color.lightened(variation) if variation>=0 else color.darkened(-variation)
	var darker_street_wall := not street_style.is_empty() or palette in [0,1,3,5,6]
	if not surveyed.is_empty(): darker_street_wall=osm_id in [1516935829,775085493]
	var ring := shape.duplicate()
	if Geometry2D.is_polygon_clockwise(ring):
		ring.reverse()
	var collision: PackedVector3Array = faces.get(surface, PackedVector3Array())
	var entrance := -1
	var closest := INF
	var longest := 0.0
	var shop_front: Array = usage.frontage.at if usage.has("frontage") else []
	var entry_point: Array = shop_front if not shop_front.is_empty() else (form[3] if not form.is_empty() else [])
	for i in ring.size():
		var length := ring[i].distance_to(ring[(i+1)%ring.size()])
		if not entry_point.is_empty():
			var middle = ring[i].lerp(ring[(i+1)%ring.size()],.5)
			var distance = middle.distance_squared_to(Vector2(entry_point[0],entry_point[1]))
			if distance<closest:
				closest = distance
				entrance = i
		elif style.is_empty() and length>longest:
			longest = length
			entrance = i
	if not surveyed.is_empty():
		entrance=StreetHomes.street_edge(ring,surveyed[4])
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i + 1) % ring.size()]
		var length := a.distance_to(b)
		if length < .04:
			continue
		var bottom_a := point(a, -.04)
		var bottom_b := point(b, -.04)
		var top_a := point(a, height)
		var top_b := point(b, height)
		var spacing := 4.1 if style=="industrial" else (3.7 if style=="lowrise" else 3.3)
		var levels:=maxi(1,roundi(height/3.1))
		var columns:=maxi(1,roundi(length/spacing))
		var shopping: bool=not surveyed.is_empty() and surveyed[6] and i==entrance
		if i==entrance and columns%2==0 and not shopping:columns+=1
		if length<2.2 or (style=="utility" and length<3.3):
			quad(surface,bottom_a,bottom_b,top_b,top_a,color)
		else:
			if not facades.has(surface):
				var wall := SurfaceTool.new()
				wall.begin(Mesh.PRIMITIVE_TRIANGLES)
				facades[surface] = wall
			var profile:=StreetHomes.wall_tile(apartment,house,i==entrance,darker_street_wall,length,palette)
			if service_building: profile=Facade.Tile.OUTBUILDING
			elif not surveyed.is_empty() and not (house and darker_street_wall and i==entrance): profile=surveyed[5]
			if osm_id==163579429 and length<16:profile=Facade.Tile.BLIND_BRICK
			if profile==Facade.Tile.STREET_WALL:street_wall_count+=1
			if shopping or osm_id==171409347:
				var split_a:=point(a,height/levels)
				var split_b:=point(b,height/levels)
				var ground:=Facade.Tile.RETAIL if shopping else Facade.Tile.PLINTH
				wall_quad(facades[surface],bottom_a,bottom_b,split_b,split_a,Color("d5d0c4" if shopping else "a34e42"),columns,1,ground)
				bottom_a=split_a;bottom_b=split_b
			wall_quad(facades[surface],bottom_a,bottom_b,top_b,top_a,color,columns,levels-1 if shopping or osm_id==171409347 else levels,profile)
		collision.append_array(PackedVector3Array([bottom_a, bottom_b, top_b, bottom_a, top_b, top_a]))
		var along := (b - a) / length
		var outward := Vector2(along.y, -along.x)
		var axes := Basis(Vector3(along.x,0,along.y),Vector3.UP,Vector3(outward.x,0,outward.y))
		var middle := a.lerp(b,.5)
		if style!="utility":
			var base := point(a+outward*.035,.06)
			var top := point(b+outward*.035,.45)
			quad(surface,base,point(b+outward*.035,.06),top,point(a+outward*.035,.45),color.darkened(.22))
			solid_box(surface,point(middle,height-.12),Vector3(length+.12,.22,.26),axes,roof.lightened(.22))
		if length>7 and style in ["","block","general"]:
			solid_box(surface,point(a,.5*height),Vector3(.25,height,.16),axes,color.lightened(.13))
		if i==entrance and length>3:
			var detail := place_architecture.details(surface)
			var door := point(middle+outward*.12,1.25)
			# A masonry reveal occludes only the ground floor bay under the doorway.
			if not shopping and not (house and darker_street_wall):
				var entry:=point(middle+outward*.044,.05)
				var jamb:=axes.x*(length/columns)*.426
				var lintel:=Vector3.UP*(height/levels*.94)
				var facing:=Color("a34e42") if osm_id==171409347 else color
				quad(detail,entry-jamb,entry+jamb,entry+jamb+lintel,entry-jamb+lintel,facing)
			var width := minf(2.9,length*.58) if house and darker_street_wall else 1.39
			var iron := Color("394f54")
			if house: iron = [Color("646c59"),Color("476168"),Color("725243"),Color("414747")][posmod(int(footprint[0]),4)]
			if shopping:
				solid_box(detail,point(middle+outward*.42,height/levels-.08),Vector3(length,.20,1.1),axes,Color("42444a"))
				solid_box(detail,door+axes.z*.02,Vector3(1.82,2.5,.12),axes,Color("394957"))
				solid_box(detail,door+axes.z*.10,Vector3(.07,2.5,.03),axes,Color("bcb5a4"))
			elif house and street_style in ["oqariq","yangilik"]:
				StreetFrontages.residential_gate(self,detail,door,minf(3.35,length*.64),axes,iron,street_style)
			elif house and length>4.5:
				StreetHomes.gate(self,detail,door,axes,minf(3.1,length*.64),palette,color)
			else:
				solid_box(detail,door,Vector3(width+.36,2.5,.15),axes,Color("ddd4c0"))
				solid_box(detail,door+axes.z*.09,Vector3(width,2.22,.09),axes,iron)
				solid_box(detail,door+axes.z*.16,Vector3(.05,2.22,.03),axes,iron.lightened(.23))
				solid_box(detail,point(middle+outward*.43,2.68),Vector3(width+.95,.16,.85),axes,roof.darkened(.13))
		if apartment and osm_id!=171409347 and length>16 and levels>1 and (i==entrance or length>=28):
			StreetHomes.balcony_rows(self,place_architecture.details(surface),point(a,0),axes,length,columns,levels,height,osm_id)
	var roofed := false
	if house and not dedicated and not airport_pavilion and height<8.6:
		roofed = pitched_roof(surface,ring,height,roof,collision,posmod(int(footprint[0]),5)!=0)
		if not roofed:
			roofed = HomeRoof.build(self,surface,ring,height,roof,color,collision)
			if roofed: footprint_roof_count += 1
		if roofed: home_roof_count += 1
	if not roofed:
		var indices := Geometry2D.triangulate_polygon(ring)
		for i in range(0,indices.size(),3):
			var a := point(ring[indices[i]],height)
			var b := point(ring[indices[i+1]],height)
			var c := point(ring[indices[i+2]],height)
			triangle(surface,a,b,c,roof)
			collision.append_array(PackedVector3Array([a,b,c]))
	if not roofed and style!="utility":
		for i in ring.size():
			var a := ring[i]
			var b := ring[(i+1)%ring.size()]
			var along := (b-a).normalized()
			var axes := Basis(Vector3(along.x,0,along.y),Vector3.UP,Vector3(-along.y,0,along.x))
			solid_box(surface,point(a.lerp(b,.5),height+.13),Vector3(a.distance_to(b),.26,.20),axes,color.lightened(.13))
	faces[surface] = collision

func wall_quad(surface: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,d: Vector3,color: Color,columns: int,rows: int,profile: int) -> void:
	var positions := [a,b,c,a,c,d]
	var uvs := [Vector2(0,rows),Vector2(columns,rows),Vector2(columns,0),Vector2(0,rows),Vector2(columns,0),Vector2.ZERO]
	surface.set_color(color.srgb_to_linear())
	surface.set_smooth_group(-1)
	for i in 6:
		surface.set_uv(uvs[i])
		surface.set_uv2(Vector2(profile,0))
		surface.add_vertex(positions[i])

func solid_box(surface: SurfaceTool,center: Vector3,size: Vector3,axes: Basis,color: Color) -> void:
	var corners: Array[Vector3] = []
	for p in [Vector3(-1,-1,-1),Vector3(1,-1,-1),Vector3(1,1,-1),Vector3(-1,1,-1),Vector3(-1,-1,1),Vector3(1,-1,1),Vector3(1,1,1),Vector3(-1,1,1)]:
		corners.append(center+axes*(p*size*.5))
	for face in [[0,1,2,3],[5,4,7,6],[4,0,3,7],[1,5,6,2],[3,2,6,7],[4,5,1,0]]:
		quad(surface,corners[face[0]],corners[face[1]],corners[face[2]],corners[face[3]],color)

func pitched_roof(surface: SurfaceTool,ring: PackedVector2Array,height: float,color: Color,collision: PackedVector3Array,hipped := false,roof_height := 0.0) -> bool:
	if ring.size()!=4 or height>8.6: return false
	var longest := 0
	for i in 4:
		if ring[i].distance_squared_to(ring[(i+1)%4])>ring[longest].distance_squared_to(ring[(longest+1)%4]): longest = i
	var a := ring[longest]
	var b := ring[(longest+1)%4]
	var c := ring[(longest+2)%4]
	var d := ring[(longest+3)%4]
	var width := a.distance_to(d)
	if absf((b-a).normalized().dot((d-a).normalized()))>.12 or width<2 or width>22: return false
	var peak := height+(roof_height if roof_height>0.0 else clampf(width*.19,.65,2.5))
	var p := point(a.lerp(d,.5),peak)
	var q := point(b.lerp(c,.5),peak)
	if hipped:
		var inset := minf(.24,width*.30/a.distance_to(b))
		var ridge := p
		p = ridge.lerp(q,inset)
		q = q.lerp(ridge,inset)
	var top := [point(a,height),point(b,height),point(c,height),point(d,height)]
	quad(surface,top[0],top[1],q,p,color)
	quad(surface,top[2],top[3],p,q,color.lightened(.05))
	triangle(surface,top[3],top[0],p,color.darkened(.12))
	triangle(surface,top[1],top[2],q,color.darkened(.12))
	collision.append_array(PackedVector3Array([top[0],top[1],q,top[0],q,p,top[2],top[3],p,top[2],p,q,top[3],top[0],p,top[1],top[2],q]))
	return true

func point(at: Vector2, y: float) -> Vector3:
	return Vector3(at.x, y, at.y)

func triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	used_surfaces[surface] = true
	surface.set_color(color.srgb_to_linear())
	surface.set_smooth_group(-1)
	surface.add_vertex(a)
	surface.add_vertex(b)
	surface.add_vertex(c)

func quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	triangle(surface, a, b, c, color)
	triangle(surface, a, c, d, color)

func box(parent: StaticBody3D, at: Vector3, size: Vector3, color: Color, visible: bool) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = at
	parent.add_child(collider)
	if visible:
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		var mesh := BoxMesh.new()
		mesh.size = size
		var visual := MeshInstance3D.new()
		visual.mesh = mesh
		visual.material_override = material
		visual.position = at + Vector3.DOWN * .085
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(visual)
