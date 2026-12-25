extends Node3D

const Session = preload("res://game_session.gd")
const Motion = preload("res://game_motion.gd")
const MARK_LIFETIME := 12.0
static var tire_loop: AudioStreamWAV
var car: WeakRef
var smoke: CPUParticles3D
var squeal: AudioStreamPlayer3D
var marks: MultiMeshInstance3D
var stamps := PackedFloat32Array()
var tail: Array[Vector3] = [Vector3.INF,Vector3.INF]
var cursor := 0
var count := 0
var clock := 0.0
var mark_in := 0.0
var last_tick := 0
var was_sliding := false
var last_mark := -MARK_LIFETIME

func install(vehicle: CharacterBody3D,puff: CPUParticles3D) -> void:
	car = weakref(vehicle)
	position = vehicle.global_position
	smoke = puff
	smoke.position = Vector3.ZERO
	smoke.amount = 8 if Session.performance==Session.HIGH_FPS else 14
	smoke.lifetime = .62
	smoke.spread = 68
	smoke.gravity = Vector3(0,.42,0)
	smoke.initial_velocity_min = .30
	smoke.initial_velocity_max = .85
	smoke.scale_amount_min = .32
	smoke.scale_amount_max = .85
	add_child(smoke)
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	var finish := StandardMaterial3D.new()
	finish.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	finish.vertex_color_use_as_albedo = true
	finish.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	finish.cull_mode = BaseMaterial3D.CULL_DISABLED
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = plane
	batch.instance_count = 48 if Session.performance==Session.HIGH_FPS else 96
	batch.visible_instance_count = 0
	marks = MultiMeshInstance3D.new()
	marks.name = "TireMarks"
	marks.multimesh = batch
	marks.material_override = finish
	marks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(marks)
	stamps.resize(batch.instance_count)
	stamps.fill(-MARK_LIFETIME)
	squeal = AudioStreamPlayer3D.new()
	squeal.stream = sound()
	squeal.max_distance = 38
	squeal.unit_size = 9
	squeal.volume_db = -21
	add_child(squeal)

static func sound() -> AudioStreamWAV:
	if tire_loop!=null: return tire_loop
	var bytes := PackedByteArray()
	bytes.resize(22050*2)
	var random := RandomNumberGenerator.new()
	random.seed = 31337
	var filtered := 0.0
	for sample in 22050:
		var t := float(sample)/22050.0
		filtered = lerpf(filtered,random.randf_range(-1,1),.42)
		var wave := (sin(TAU*690*t+.52*sin(TAU*37*t))*.29+sin(TAU*1410*t)*.10+filtered*.30)
		# Fade the seam while retaining a continuous loop.
		wave *= smoothstep(0,.02,t)*(1.0-smoothstep(.98,1.0,t))
		bytes.encode_s16(sample*2,roundi(wave*14000))
	tire_loop = AudioStreamWAV.new()
	tire_loop.format = AudioStreamWAV.FORMAT_16_BITS
	tire_loop.mix_rate = 22050
	tire_loop.data = bytes
	tire_loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	tire_loop.loop_end = 22050
	return tire_loop

func tick(delta: float,vehicle: CharacterBody3D) -> void:
	last_tick = Time.get_ticks_msec()
	var sliding: bool = vehicle.drifting and vehicle.is_on_floor()
	var rear: Vector3 = vehicle.to_global(Vector3(0,.20,vehicle.half_extent.y*.55))
	smoke.position = to_local(rear)
	squeal.position = smoke.position
	smoke.emitting = sliding
	if sliding:
		if not squeal.playing: squeal.play()
		squeal.volume_db = lerpf(-25,-15,vehicle.drift_intensity)
		squeal.pitch_scale = lerpf(.84,1.18,vehicle.drift_intensity)
	else:
		squeal.stop()
		for i in 2: tail[i] = Vector3.INF
	mark_in -= delta
	if sliding and mark_in<=0:
		mark_in = .09 if Session.performance==Session.HIGH_FPS else .065
		for side in 2:
			var at: Vector3 = vehicle.to_global(Vector3((-1 if side==0 else 1)*vehicle.half_extent.x*.82,.15,vehicle.half_extent.y*.55))
			var query := PhysicsRayQueryParameters3D.create(at+Vector3.UP*.6,at-Vector3.UP*1.2,Motion.WORLD)
			var hit := get_world_3d().direct_space_state.intersect_ray(query)
			if hit.is_empty() or hit.normal.y<.65:
				tail[side] = Vector3.INF
				continue
			var point: Vector3 = hit.position+hit.normal*.055
			if tail[side].is_finite() and tail[side].distance_squared_to(point)<9.0: add_mark(tail[side],point,hit.normal)
			tail[side] = point
	was_sliding = sliding

func add_mark(from: Vector3,to: Vector3,normal: Vector3) -> void:
	var along := to-from
	if along.length()<.04: return
	last_mark = clock
	marks.show()
	var axes := Basis(along.normalized().cross(normal)*.21,normal,along)
	marks.multimesh.set_instance_transform(cursor,Transform3D(axes,to_local((from+to)*.5)))
	stamps[cursor] = clock
	marks.multimesh.set_instance_color(cursor,Color(.08,.09,.10,.38))
	cursor = (cursor+1)%stamps.size()
	count = mini(count+1,stamps.size())
	marks.multimesh.visible_instance_count = count

func _process(delta: float) -> void:
	clock += delta
	if car.get_ref()==null:
		queue_free()
		return
	if Time.get_ticks_msec()-last_tick>180:
		smoke.emitting = false
		squeal.stop()
	if clock-last_mark>=MARK_LIFETIME:
		marks.hide()
		return
	for i in count:
		var alpha := .38*(1.0-smoothstep(MARK_LIFETIME-3.0,MARK_LIFETIME,clock-stamps[i]))
		marks.multimesh.set_instance_color(i,Color(.08,.09,.10,alpha))
