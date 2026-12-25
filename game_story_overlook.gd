extends Node3D

const Motion = preload("res://game_motion.gd")
const Sites = preload("res://game_story_sites.gd")
const HEIGHT = 5.72
var entry = Vector3.ZERO
var top = Vector3.ZERO
var target = Vector3.ZERO
var axis = Vector3.FORWARD
var physics: StaticBody3D
var metal: StandardMaterial3D
var floor_finish: StandardMaterial3D

func install(world: Node3D,near: Vector3) -> void:
	var best = INF
	var chosen: Dictionary = {}
	var clearance = PhysicsShapeQueryParameters3D.new()
	var volume = BoxShape3D.new()
	volume.size = Vector3(5.8,HEIGHT+1.5,15.7)
	clearance.shape = volume
	clearance.collision_mask = Motion.WORLD
	for id in world.traffic.lanes:
		var lane: Dictionary = world.traffic.lanes[id]
		var curve: Curve3D = lane.curve
		var length = curve.get_baked_length()
		if length<150 or lane.get("width",8.0)<6: continue
		var a = curve.sample_baked(14)
		var b = curve.sample_baked(minf(length-14,122))
		if a.distance_to(b)<90: continue
		var direction = (b-a).normalized()
		var side = direction.cross(Vector3.UP)
		var curb = maxf(5.3,float(lane.get("width",8))*.25+2.4)
		var foot_a = Sites.foot(world,a+side*curb)
		var foot_b = Sites.foot(world,b+side*curb)
		if foot_a.distance_to(foot_b)<82: continue
		var score = foot_b.distance_squared_to(near)
		if score>=best: continue
		var basis = Basis.looking_at(direction)
		clearance.transform = Transform3D(basis,foot_a+basis.z*4.1+Vector3.UP*(HEIGHT*.5+.9))
		if not world.get_world_3d().direct_space_state.intersect_shape(clearance,1).is_empty(): continue
		if not world.ray(foot_a+Vector3.UP*(HEIGHT+1.55),foot_b+Vector3.UP*1.35).is_empty(): continue
		if score<best:
			best = score
			chosen = {"at":foot_a,"target":foot_b,"axis":direction}
	if chosen.is_empty():
		chosen = {"at":Sites.foot(world,near+Vector3(0,0,100)),"target":near,"axis":Vector3.FORWARD}
	global_transform = Transform3D(Basis.looking_at(chosen.axis),chosen.at)
	target = chosen.target
	axis = chosen.axis
	physics = StaticBody3D.new()
	physics.collision_layer = Motion.WORLD
	add_child(physics)
	metal = StandardMaterial3D.new()
	metal.albedo_color = Color("59696b")
	metal.metallic = .65
	metal.roughness = .58
	floor_finish = StandardMaterial3D.new()
	floor_finish.albedo_color = Color("b6b5a4")
	box(Vector3(0,HEIGHT-.10,0),Vector3(5.4,.20,6.0),true)
	for x in [-2.5,2.5]:
		for z in [-2.7,2.7]: box(Vector3(x,HEIGHT*.5,z),Vector3(.16,HEIGHT,.16),true)
	for i in 22:
		var rise = HEIGHT*(i+1)/22.0
		box(Vector3(0,rise*.5,3.0+(21-i)*.36),Vector3(1.58,rise,.36),false)
	# One continuous walking surface avoids snagging capsule feet on tread edges.
	var ramp = ConvexPolygonShape3D.new()
	var points = PackedVector3Array()
	for x in [-.79,.79]:
		points.append(Vector3(x,0,10.92))
		points.append(Vector3(x,0,3.0))
		points.append(Vector3(x,HEIGHT,3.0))
	ramp.points = points
	var ramp_collision = CollisionShape3D.new()
	ramp_collision.shape = ramp
	physics.add_child(ramp_collision)
	for x in [-2.65,2.65]: box(Vector3(x,HEIGHT+.57,0),Vector3(.10,1.14,6.0),true)
	box(Vector3(0,HEIGHT+.50,-2.90),Vector3(5.4,1.0,.18),true)
	for x in [-1.75,1.75]: box(Vector3(x,HEIGHT+.57,2.90),Vector3(1.75,1.14,.10),true)
	top = to_global(Vector3(0,HEIGHT+.035,0))
	entry = to_global(Vector3(0,.035,11.3))
	var case_mesh = box(Vector3(-1,HEIGHT+.16,-1.25),Vector3(.9,.30,.32),false)
	case_mesh.material_override = metal
	var pickup: Node3D = world.weapons.copy_equipment(world.weapons.SNIPER_SLOT)
	if pickup!=null:
		pickup.name = "RiflePickup"
		pickup.position = Vector3(-.8,HEIGHT+.34,-1.25)
		pickup.rotation = Vector3(0,PI*.5,PI*.5)
		add_child(pickup)
		pickup.show()

func box(at: Vector3,size: Vector3,solid: bool) -> MeshInstance3D:
	var mesh = BoxMesh.new()
	mesh.size = size
	var view = MeshInstance3D.new()
	view.mesh = mesh
	view.position = at
	view.material_override = floor_finish
	view.visibility_range_end = 210
	add_child(view)
	if solid:
		var shape = CollisionShape3D.new()
		var hull = BoxShape3D.new()
		hull.size = size
		shape.shape = hull
		shape.position = at
		physics.add_child(shape)
	return view
