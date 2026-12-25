extends Node3D
const Motion = preload("res://game_motion.gd")
var heading = Vector3.FORWARD
var remaining = 5.0
var guiding = 1.9
var smoke_in = 0.0
var finished = false
var source=RID()
var flight_speed=145.0
var turn_rate=.65

func launch(at: Vector3,direction: Vector3,exclude: RID=RID()) -> void:
	source=exclude
	top_level = true
	global_position = at; heading = direction.normalized()
	var body = MeshInstance3D.new(); var shape = CylinderMesh.new()
	shape.top_radius = .015; shape.bottom_radius = .13; shape.height = 1.5; shape.radial_segments = 8
	body.mesh = shape; body.rotation.x = -PI*.5
	var paint = StandardMaterial3D.new(); paint.albedo_color = Color("ebe3cf")
	body.material_override = paint; body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(body)
	global_basis = Basis.looking_at(heading,Vector3.RIGHT if absf(heading.y)>.97 else Vector3.UP)

func advance(delta: float,plane: CharacterBody3D,weapons: Node3D) -> int:
	if finished: return 0
	remaining -= delta; guiding -= delta; smoke_in -= delta
	var target = plane.global_position+Vector3.UP
	if guiding>0:
		var desired = (target+plane.velocity*.22-global_position).normalized()
		var angle = heading.angle_to(desired)
		# Brief guidance with a limited turn rate; a hard turn can defeat the missile.
		heading = heading.slerp(desired,minf(1,delta*turn_rate/maxf(.001,angle))).normalized()
	var from = global_position
	var to = from+heading*flight_speed*delta
	var query = PhysicsRayQueryParameters3D.create(from,to,Motion.WORLD|Motion.CAR)
	if source.is_valid(): query.exclude=[source]
	var hit = get_world_3d().direct_space_state.intersect_ray(query)
	var distance = Geometry3D.get_closest_point_to_segment(target,from,to).distance_to(target)
	var direct: bool = hit.get("collider")==plane
	var reached: bool = direct or (distance<2.3 and hit.is_empty())
	if not hit.is_empty() or reached or remaining<=0:
		global_position = hit.get("position",to)
		finished = true
		var blast = preload("res://game_blast_effect.gd").new()
		weapons.add_child(blast); blast.play(global_position,3.0)
		hide()
		return 32 if reached else 0
	global_position = to
	global_basis = Basis.looking_at(heading,Vector3.RIGHT if absf(heading.y)>.97 else Vector3.UP)
	if smoke_in<=0:
		smoke_in = .10
		weapons.make_pulse(from,Color("eea458"),.20,.65,.30)
	return 0
