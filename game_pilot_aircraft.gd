extends CharacterBody3D

const Motion = preload("res://game_motion.gd")
const Visual = preload("res://game_light_aircraft.gd")
const MIN_FLIGHT_SPEED = 19.0
const TAKEOFF_SPEED = 23.0
const MAX_SPEED = 68.0
const TOP_HEIGHT = 320.0
const LIGHT_FLIGHT={"max_speed":68.0,"minimum":19.0,"takeoff":23.0,"acceleration":8.4,"braking":14.0,"throttle_rate":.74,"taxi_turn":.75,"air_turn":.76,"pitch":.235,"bank":.54,"lift":.68,"safe_landing":47.0,"sink":6.8}

var visual: Node3D
var parking: Transform3D
var speed = 0.0
var throttle = 0.0
var nose_pitch = 0.0
var bank = 0.0
var climb = 0.0
var grounded = true
var parking_recorded = false

func install(accent: Color,high_wing: bool) -> void:
	visual = Visual.new()
	add_child(visual)
	visual.build_light(accent,high_wing)
	var hull = BoxShape3D.new()
	hull.size = Vector3(1.27,1.69,6.56)
	var collision = CollisionShape3D.new()
	collision.shape = hull
	collision.position = Vector3(0,1.02,.08)
	add_child(collision)
	collision_layer = Motion.CAR
	collision_mask = Motion.WORLD | Motion.CAR
	floor_snap_length = .36

func park(at: Vector3,heading: float) -> void:
	transform = Transform3D(Basis(Vector3.UP,heading),at)
	parking = transform
	parking_recorded = true
	stop()

func reset_at_stand() -> void:
	if parking_recorded: transform = parking
	stop()

func stop() -> void:
	grounded = true
	speed = 0.0
	throttle = 0.0
	bank = 0.0
	nose_pitch = 0.0
	climb = 0.0
	velocity = Vector3.ZERO
	visual.rotation = Vector3.ZERO

func footprint() -> Vector2:
	return Vector2(2.0,3.43)

func forward() -> Vector3:
	return -global_basis.z

func flight_tuning() -> Dictionary:
	return LIGHT_FLIGHT

func simulate(delta: float,power: float,steer: float,elevator: float) -> bool:
	var tune=flight_tuning()
	throttle = clampf(throttle+power*delta*tune.throttle_rate,0.0,1.0)
	var target_speed = throttle*tune.max_speed
	if grounded and tune.has("taxi_max"):
		target_speed=throttle/.42*float(tune.taxi_max) if throttle<=.42 else lerpf(float(tune.taxi_max),float(tune.ground_max),(throttle-.42)/.58)
	if grounded and power<0:
		target_speed *= .37
	speed = move_toward(speed,target_speed,delta*(tune.braking if target_speed<speed and grounded else tune.acceleration))
	# Nose-wheel steering needs rolling speed and becomes gentle on the takeoff run.
	var turn_rate=float(tune.air_turn)
	if grounded:
		turn_rate=float(tune.taxi_turn)*smoothstep(.3,6,speed)*lerpf(1,.16,smoothstep(12,float(tune.takeoff),speed))
	rotation.y -= steer*turn_rate*delta
	bank = move_toward(bank,0.0 if grounded else -steer*float(tune.bank),delta*2.0)
	var response = clampf(elevator,-1.0,1.0)*float(tune.pitch)
	if global_position.y>TOP_HEIGHT-9:
		response = minf(0,response)
	nose_pitch = move_toward(nose_pitch,response if not grounded or speed>float(tune.takeoff) else .0,delta*.86)
	if grounded and speed>=float(tune.takeoff) and elevator>.22:
		grounded = false
		climb = 2.1
		global_position.y += .08
	if not grounded:
		var sink = lerpf(-float(tune.sink),0.0,smoothstep(float(tune.minimum)*.45,float(tune.minimum)+3.0,speed))
		climb = move_toward(climb, speed*sin(nose_pitch)*float(tune.lift)+sink,delta*10.0)
	velocity = forward()*speed+Vector3.UP*(climb if not grounded else 0.0)
	var next = global_position+velocity*delta
	var below = ground_near(next)
	if not below.is_empty():
		var surface: float = below.position.y
		if not grounded and climb<0.0 and next.y<=surface+.055 and global_position.y>=surface-.17:
			if climb< -7.0 or speed>float(tune.safe_landing) or absf(bank)>.42:
				return false
			grounded = true
			climb = 0.0
			global_position.y = surface+.025
			velocity.y = 0.0
			nose_pitch = 0.0
		elif grounded and surface<=global_position.y+.15:
			global_position.y = surface+.025
	elif grounded:
		grounded = false
		climb = -2.0
	var hit = move_and_collide(velocity*delta)
	if hit!=null:
		if not grounded or speed>18.0:
			return false
		speed = 0.0
		throttle = 0.0
	if global_position.y<-.8 or global_position.y>TOP_HEIGHT+22.0:
		return false
	visual.rotation = Vector3(nose_pitch,0,bank)
	var propeller=visual.get("propeller")
	if propeller!=null: propeller.rotation.z = fposmod(propeller.rotation.z+delta*(17.0+throttle*105.0),TAU)
	return true

func ground_near(at: Vector3) -> Dictionary:
	var query = PhysicsRayQueryParameters3D.create(at+Vector3.UP*.15,at-Vector3.UP*.64,Motion.WORLD,[get_rid()])
	var hit = get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty() and hit.normal.y>.72: return hit
	return {}
