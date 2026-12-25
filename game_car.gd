extends CharacterBody3D

signal character_struck(actor: Node3D, speed_at_impact: float)
signal engine_stopped
signal fuel_empty

const Motion = preload("res://game_motion.gd")
const Damage = preload("res://game_vehicle_damage.gd")
const DriftEffects = preload("res://game_drift_effects.gd")
const MAX_DURABILITY = 180
const CRITICAL_DURABILITY = 68
const BOOST_MULTIPLIER = 110.0/75.0
const ROAD_SPEED := 75.0/3.6
const SPEED_MODES := [1.0,BOOST_MULTIPLIER,2.0]
var speed_mode := 1
var drive_gear=1
var steering_wheel_range=PI*.75
var rear_slip := 0.0
var yaw_velocity := 0.0
var bike_body:Node3D
var bike_rider:Node3D
const TANKS = {"tahoe":98.0,"bike":16.0,"sedan":45.0,"muscle":35.0,"sports":57.0,"pickup":70.0,"police":62.0}
const CONSUMPTION = {"tahoe":.54,"bike":.16,"sedan":.34,"muscle":.27,"sports":.53,"pickup":.50,"police":.44}
const MODEL_DIMENSIONS = {
	"bike":Vector3(.78,1.25,2.12),
	"tahoe":Vector3(2.02,2.02,5.14),
	"sedan": Vector3(1.735,1.520,4.479),
	"muscle": Vector3(1.597,1.551,3.640),
	
	"sports": Vector3(1.854,1.468,4.925),
	"pickup": Vector3(1.400,1.920,3.485),
	"police": Vector3(1.97,1.49,4.93),
}
var wheels: Array[Node3D] = []
var front_doors: Dictionary = {}
var steering_wheel: Node3D
var tank = 45.0
var fuel = 36.0
var fuel_per_km = .34
var uses_fuel = false
var roll = 0.0
var steering = 0.0
var speed = 0.0
var lateral_speed = 0.0
var drifting = false
var drift_angle := 0.0
var drift_intensity := 0.0
var drift_distance := 0.0
var drift_effects: Node3D
var top_speed = ROAD_SPEED
var steering_gain = 1.0
var pickup_rate = 9.2
var half_extent: Vector2
var headlight: SpotLight3D
var durability = MAX_DURABILITY
var disabled = false
var impact_delay = 0.0
var struck_people: Dictionary = {}
var damage = Damage.new()
var ram_target: CharacterBody3D
static var smoke_quad: QuadMesh

# Compatibility with careers created before the Onix was retired.
static func saved_model(model: String) -> String:
	return "sedan" if model=="suv" else model

static func model_size(model: String) -> Vector3:
	return MODEL_DIMENSIONS.get(model,Vector3(1.88,1.45,4.62))

static func tank_size(model: String) -> float:
	return TANKS.get(model,45.0)

static func saved_fuel(value: Variant,model: String) -> float:
	var capacity = tank_size(model)
	if not (value is float or value is int) or not is_finite(float(value)):
		return capacity*.80
	return clampf(float(value),0.0,capacity)

func assemble(visual: Node3D, model: String) -> void:
	set_physics_process(false)
	set_meta("cabin_model",model)
	if model in ["bike","tahoe"]:set_meta("model_id",model)
	if model=="bike":bike_body=visual
	add_child(visual)
	preload("res://game_prop_finish.gd").apply(visual,"car")
	damage.bind(visual)
	tank = tank_size(model)
	fuel = saved_fuel(null,model)
	fuel_per_km = CONSUMPTION.get(model,.34)
	for side in [-1,1]:
		var door = visual.find_child("Door_FL" if side<0 else "Door_FR",true,false) as Node3D
		if door!=null: front_doors[side] = door
	steering_wheel = visual.find_child("SteeringWheel",true,false) as Node3D
	for wheel_name in ["Wheel_FL", "Wheel_FR", "Wheel_RL", "Wheel_RR"]:
		var wheel = visual.find_child(wheel_name, true, false) as Node3D
		if wheel != null:
			wheels.append(wheel)
	var size = model_size(model)
	half_extent = Vector2(size.x,size.z)*.5
	var collider = CollisionShape3D.new()
	var hull = ConvexPolygonShape3D.new()
	var points = PackedVector3Array()
	for x in [-1,1]:
		for z in [-1,1]:
			points.append(Vector3(x*(size.x*.5-.10),.026,z*(size.z*.5-.26)))
			points.append(Vector3(x*size.x*.5,.225,z*size.z*.5))
			points.append(Vector3(x*size.x*.5,size.y,z*size.z*.5))
	hull.points = points
	collider.shape = hull
	add_child(collider)
	collision_layer = Motion.CAR
	collision_mask = Motion.WORLD | Motion.PLAYER | Motion.RESIDENT | Motion.CAR
	floor_snap_length = .56
	floor_max_angle = deg_to_rad(46)
	floor_constant_speed = true
	top_speed = ROAD_SPEED
	pickup_rate = {"bike":13.8,"tahoe":8.4,"sports":11.2,"muscle":10.6,"pickup":7.8}.get(model,9.2)
	steering_gain = {"bike":1.37,"tahoe":.89,"sports":1.12,"muscle":.92,"pickup":.86}.get(model,1.0)
	headlight = SpotLight3D.new()
	headlight.position = Vector3(0,.68,-size.z*.5)
	headlight.rotation.x = -.11
	headlight.spot_range = 31
	headlight.spot_angle = 34
	headlight.light_color = Color("ffe8c3")
	headlight.light_energy = 2.2
	headlight.visible = false
	add_child(headlight)

func footprint() -> Vector2:
	return half_extent

func drive(delta: float, gas: float, turn: float, handbrake: bool, night: bool, drift_enabled: bool = false, boost: bool = false, service_brake: float = 0.0) -> void:
	var free_fuel: bool = preload("res://game_session.gd").world_rules().infinite_fuel and family_vehicle()
	service_brake=clampf(service_brake,0,1)
	if service_brake>.01:gas=0.0
	impact_delay = maxf(0,impact_delay-delta)
	if uses_fuel and fuel<=0.0 and not free_fuel: gas = 0.0
	if disabled:
		gas = 0.0
		handbrake = true
	elif durability<=CRITICAL_DURABILITY:
		gas *= .63
		speed = move_toward(speed,clampf(speed,-5,top_speed*.55),delta*5)
	steering = move_toward(steering,turn,delta*(6.8 if absf(turn)<.03 else 5.5))
	var break_traction = drift_enabled and not disabled and is_on_floor() and handbrake and speed>5.4 and (absf(steering)>.25 or absf(lateral_speed)>1.65)
	rear_slip = move_toward(rear_slip,1.0 if break_traction else 0.0,delta*(4.5 if break_traction else .65))
	if not drift_enabled or disabled or absf(speed)<3.0: rear_slip = 0.0
	if break_traction:
		speed = move_toward(speed,0.0,delta*(3.2-1.4*maxf(0,gas)))
	elif handbrake:
		speed = move_toward(speed, 0, 32 * delta)
	elif service_brake>.01:
		speed = move_toward(speed,0,9.8*service_brake*delta)
	elif gas > 0:
		var mode = maxi(speed_mode,2 if boost else 1) if not disabled and (not uses_fuel or fuel>0 or free_fuel) else 1
		var limit = (top_speed if durability>CRITICAL_DURABILITY else top_speed*.55)*SPEED_MODES[mode-1]
		var acceleration = (22.0 if speed<0 else pickup_rate)*[1.0,1.20,1.40][mode-1]
		speed = move_toward(speed,limit,(3.0 if speed>limit else acceleration)*delta*gas)
	elif gas < 0:
		speed = move_toward(speed, -7.2, (18.5 if speed > 0 else 5.2) * delta * -gas)
	else:
		speed = move_toward(speed, 0, 2.4 * delta)
	var previous_travel = -transform.basis.z*speed + transform.basis.x*lateral_speed
	if absf(speed) > .16:
		var grip = clampf(absf(speed)*.24,0,1) / (1.0 + absf(speed)*.045)
		var turn_rate = 1.8 if handbrake and not drift_enabled else 1.5
		var yaw_goal = -steering*signf(speed)*grip*lerpf(turn_rate,2.1,rear_slip)*steering_gain
		yaw_velocity = move_toward(yaw_velocity,yaw_goal,delta*lerpf(5.5,2.6,rear_slip))
		rotation.y += yaw_velocity*delta
	else: yaw_velocity = 0
	if drift_enabled:
		# Reproject world momentum into the turning chassis; do not manufacture extra forward speed.
		speed = lerpf(speed,previous_travel.dot(-transform.basis.z),rear_slip)
		var recovery = lerpf(9.5,.65,rear_slip)
		var side_limit = maxf(3.0,absf(speed)*.90)
		lateral_speed = clampf(previous_travel.dot(transform.basis.x)*exp(-delta*recovery),-side_limit,side_limit)
		if absf(speed)<.25 or disabled:
			lateral_speed = move_toward(lateral_speed,0,delta*24)
	var previously_drifting: bool = drifting
	drift_angle = atan2(lateral_speed,maxf(1.0,absf(speed)))
	drift_intensity = clampf((absf(drift_angle)-.10)/.50,0,1) if rear_slip>.05 else 0.0
	drifting = drift_enabled and rear_slip>.05 and not disabled and speed>4.5 and absf(drift_angle)>.13
	if drifting and not previously_drifting: drift_distance = 0.0
	var planar_velocity = -transform.basis.z*speed + transform.basis.x*lateral_speed
	velocity = Vector3(planar_velocity.x, -.35 if is_on_floor() else velocity.y - 22.0 * delta, planar_velocity.z)
	Motion.step_up(self, planar_velocity * delta, .43)
	move_and_slide()
	apply_character_impacts(planar_velocity)
	apply_crash_damage(planar_velocity)
	var actual_speed = (get_real_velocity() * Vector3(1,0,1)).length()
	if drifting:
		drift_distance += actual_speed*delta
		if not is_instance_valid(drift_effects):
			drift_effects = DriftEffects.new()
			drift_effects.name = "DriftEffects"
			get_parent().add_child(drift_effects)
			drift_effects.install(self,make_smoke())
	if is_instance_valid(drift_effects): drift_effects.tick(delta,self)
	if uses_fuel and fuel>0.0 and not disabled and not free_fuel:
		var engine_load = absf(gas)
		fuel = maxf(0.0,fuel-delta*(.002+fuel_per_km*.001*actual_speed*(1.0+engine_load*.62)+engine_load*.008))
		if fuel<=0.0: fuel_empty.emit()
	if actual_speed < absf(speed) * .30 and get_slide_collision_count() > 0:
		speed = move_toward(speed, 0, 38 * delta)
		lateral_speed = move_toward(lateral_speed,0,delta*30)
	if bike_body!=null:
		bike_body.rotation.z=lerpf(bike_body.rotation.z,-steering*clampf(absf(speed)*.037,0,.48),minf(1.,delta*6.))
		if not is_instance_valid(bike_rider):
			bike_rider=preload("res://game_bike_rider.gd").new()
			bike_rider.install(self)
	var radius=wheels[0].position.y if not wheels.is_empty() and wheels[0].position.y>.1 else .32
	roll = fposmod(roll - actual_speed * signf(speed) * delta / radius, TAU)
	for i in range(wheels.size()):
		wheels[i].rotation = Vector3(roll,-steering*.38 if i < (1 if bike_body!=null else 2) else 0.0,0)
	if steering_wheel!=null and steering_wheel.has_meta("cabin_base"):
		steering_wheel.basis=steering_wheel.get_meta("cabin_base")*Basis(Vector3.UP,-steering*steering_wheel_range)
	headlight.visible = night and not disabled

func apply_character_impacts(planar_velocity: Vector3) -> void:
	var contact_speed = planar_velocity.length()
	var continuing: Dictionary = {}
	var strongest = 0.0
	for index in range(get_slide_collision_count()):
		var contact = get_slide_collision(index)
		var actor = contact.get_collider()
		if actor==null or not actor.has_method("receive_vehicle_hit"): continue
		var id: int = actor.get_instance_id()
		if struck_people.has(id) or continuing.has(id):
			continuing[id] = true
			continue
		var force = -planar_velocity.dot(contact.get_normal())
		if contact_speed<2.5 or force<contact_speed*.22: continue
		continuing[id] = true
		strongest = maxf(strongest,force)
		actor.receive_vehicle_hit(planar_velocity/contact_speed,contact_speed)
		character_struck.emit(actor,contact_speed)
	struck_people = continuing
	if strongest>0:
		speed *= .92
		lateral_speed *= .92
		if strongest>=16.0: apply_car_damage(1)

func apply_crash_damage(planar_velocity: Vector3) -> void:
	if disabled or impact_delay>0 or planar_velocity.length_squared()<36.0: return
	for index in range(get_slide_collision_count()):
		var contact = get_slide_collision(index)
		var normal = contact.get_normal()
		var body = contact.get_collider()
		if absf(normal.y)>.50: continue
		if body is CollisionObject3D and (body.collision_layer & (Motion.PLAYER | Motion.RESIDENT))!=0: continue
		if body!=null and body.has_method("receive_vehicle_hit"): continue
		var vehicle_contact = body!=null and body.has_method("apply_car_damage")
		var force = -planar_velocity.dot(normal)
		if force<(6.0 if vehicle_contact else 8.0): continue
		var loss = roundi(minf(56,(force-5.1)*2.65)) if vehicle_contact else roundi(minf(27,(force-7.25)*1.30))
		apply_car_damage(loss)
		if vehicle_contact:
			body.apply_car_damage(roundi(loss*(.85 if body==ram_target else .50)))
		impact_delay = .34
		speed *= .32 if vehicle_contact else .48
		lateral_speed *= .26
		return

func receive_weapon_hit(points: int, _direction: Vector3) -> void:
	apply_car_damage(maxi(1,roundi(points*.68)))

func _physics_process(delta: float) -> void:
	# The driver can get out while the engine is still on fire.
	apply_car_damage(damage.burn_loss(delta,durability))

func apply_car_damage(points: int) -> void:
	if preload("res://game_session.gd").world_rules().invincible_car and family_vehicle(): return
	if disabled or points<=0: return
	set_condition(durability-points)

func family_vehicle() -> bool:
	if not is_inside_tree(): return false
	var world = get_tree().current_scene
	return world!=null and (world.get("active_car")==self or world.get("personal_car")==self)

func durability_limit() -> int:
	return MAX_DURABILITY

func set_condition(value: int) -> void:
	var previously_working = not disabled
	durability = clampi(value,0,durability_limit())
	disabled = durability==0
	set_physics_process(Damage.on_fire(durability))
	damage.sync(durability,CRITICAL_DURABILITY,make_smoke)
	if disabled and previously_working: engine_stopped.emit()

static func make_smoke() -> CPUParticles3D:
	if smoke_quad==null:
		var ramp = Gradient.new()
		ramp.offsets = PackedFloat32Array([0.0,.40,1.0])
		ramp.colors = PackedColorArray([Color(.23,.26,.28,.56),Color(.35,.38,.40,.32),Color(.43,.46,.48,0.0)])
		var texture = GradientTexture2D.new()
		texture.width = 40; texture.height = 40
		texture.gradient = ramp
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(.5,.5)
		texture.fill_to = Vector2(1,.5)
		var material = StandardMaterial3D.new()
		material.albedo_texture = texture
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		smoke_quad = QuadMesh.new()
		smoke_quad.size = Vector2(.74,.74)
		smoke_quad.material = material
	var emitter = CPUParticles3D.new()
	emitter.emitting = false
	emitter.position = Vector3(0,.82,-1.47)
	emitter.amount = 14
	emitter.lifetime = 1.7
	emitter.direction = Vector3.UP
	emitter.spread = 28
	emitter.gravity = Vector3(.22,.63,0)
	emitter.initial_velocity_min = .65
	emitter.initial_velocity_max = 1.1
	emitter.scale_amount_min = .48
	emitter.scale_amount_max = 1.25
	emitter.mesh = smoke_quad
	emitter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return emitter

func cycle_speed_mode() -> void:
	speed_mode = speed_mode%3+1
	if is_inside_tree():
		var world = get_tree().current_scene
		var touch = world.get("touch_controls") if world!=null else null
		if touch!=null: touch.queue_redraw()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	var session = preload("res://game_session.gd")
	if session.command(event.physical_keycode)!=KEY_SHIFT: return
	var world = get_tree().current_scene
	if world==null: return
	var controlled = world.get("active_car")==self or (world.get("driving")==true and world.get("car")==self)
	if not controlled: return
	if world.get("phone_open")==true: return
	if world.get("mechanics")!=null and world.mechanics.blocked(): return
	cycle_speed_mode(); get_viewport().set_input_as_handled()
