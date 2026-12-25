extends "res://game_pilot_aircraft.gd"
var job_airliner = false
var fighter = false
var gear_fraction=1.0
const FIGHTER_FLIGHT={"max_speed":128.0,"minimum":30.0,"takeoff":37.0,"acceleration":12.0,"braking":20.0,"throttle_rate":.45,"taxi_turn":.60,"taxi_max":8.0,"ground_max":55.0,"air_turn":.88,"pitch":.48,"bank":.88,"lift":.84,"safe_landing":62.0,"sink":11.0}
const AIRLINER_FLIGHT={"max_speed":90.0,"minimum":29.0,"takeoff":33.0,"acceleration":5.2,"braking":12.0,"throttle_rate":.34,"taxi_turn":.40,"taxi_max":7.0,"ground_max":48.0,"air_turn":.30,"pitch":.24,"bank":.39,"lift":.72,"safe_landing":54.0,"sink":8.0}

func install_job(military: bool) -> void:
	fighter = military; job_airliner = not military
	visual = preload("res://game_air_interceptor.gd").new() if military else preload("res://game_aircraft.gd").new()
	add_child(visual)
	if military:
		visual.assemble(); visual.beam.hide()
		# Interceptor visuals are centred on the fuselage; the pilot body's origin
		# is at the wheel contact plane, like other controllable aircraft.
		visual.position.y=1.52
	else: visual.build(Color("297aa4"))
	var hull = BoxShape3D.new(); hull.size = Vector3(2.2,1.4,12) if military else Vector3(3.8,4.0,35)
	var collider = CollisionShape3D.new(); collider.shape = hull
	collider.position.y = 1.52 if military else 3.8; add_child(collider)
	var wing=CollisionShape3D.new(); var span=BoxShape3D.new()
	span.size=Vector3(10,.45,2.8) if military else Vector3(32,.5,7)
	wing.shape=span; wing.position=Vector3(0,1.52,1.0) if military else Vector3(0,3.6,3.5); add_child(wing)
	collision_layer = Motion.CAR; collision_mask = Motion.WORLD|Motion.CAR
	floor_snap_length = .36
	for piece in visual.find_children("*","GeometryInstance3D",true,false):
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func simulate(delta: float,power: float,steer: float,elevator: float) -> bool:
	var result=super.simulate(delta,power,steer,elevator)
	if fighter:
		var approaching=not grounded and global_position.y-parking.origin.y<18 and climb<0
		gear_fraction=move_toward(gear_fraction,1.0 if grounded or approaching else 0.0,delta*.65)
		visual.landing_gear.position.y=(1-gear_fraction)*.85
		visual.landing_gear.visible=gear_fraction>.01
	return result

func flight_tuning() -> Dictionary:
	return FIGHTER_FLIGHT if fighter else AIRLINER_FLIGHT

func stop() -> void:
	super.stop(); gear_fraction=1
	if fighter and visual!=null: visual.landing_gear.show(); visual.landing_gear.position.y=0

func footprint() -> Vector2:
	return Vector2(5.3,6.8) if fighter else Vector2(18,19)
