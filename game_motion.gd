extends RefCounted

const WORLD = 1
const PLAYER = 2
const RESIDENT = 4
const CAR = 8
const HEAD_TARGET = 16

# The solid sidewalk tops stay level while their exposed edges become short ramps.
static func bevel_paving(city: Node3D) -> void:
	for surface in city.get_children():
		if not surface is StaticBody3D:
			continue
		for collider in surface.get_children():
			if not collider is CollisionShape3D or not collider.shape is BoxShape3D:
				continue
			var half: Vector3 = collider.shape.size*.5
			var top: float = surface.position.y+collider.position.y+half.y
			var bottom = top-half.y*2
			if top<=.12 or top>.39 or bottom>.09 or minf(half.x,half.z)<1.4 or maxf(half.x,half.z)<2.9:
				continue
			var edge = minf(.55,half.y*3.8)
			var points = PackedVector3Array()
			for x in [-1,1]:
				for z in [-1,1]:
					points.append(Vector3(x*half.x,-half.y,z*half.z))
					points.append(Vector3(x*(half.x-edge),half.y,z*(half.z-edge)))
			var shape = ConvexPolygonShape3D.new()
			shape.points = points
			collider.shape = shape

static func step_up(body: CharacterBody3D, motion: Vector3, max_step: float) -> void:
	if not body.is_on_floor() or motion.length_squared() < .0001:
		return
	var start = body.global_transform
	if not body.test_move(start, motion) or body.test_move(start, Vector3.UP * max_step):
		return
	var raised = start.translated(Vector3.UP * max_step)
	if body.test_move(raised, motion):
		return
	raised.origin += motion
	var landing = KinematicCollision3D.new()
	if not body.test_move(raised, Vector3.DOWN * (max_step + .09), landing):
		return
	var rise = max_step + landing.get_travel().y
	if rise > .015 and landing.get_normal().y > .75:
		body.global_position.y += rise + .014
