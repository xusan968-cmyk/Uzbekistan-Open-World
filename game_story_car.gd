extends "res://game_patrol.gd"

var story_kind = "tail"
var arrived = false
var next_route_in = 0.0
var driver: Node3D

func _ready() -> void:
	pass

func setup(model: String) -> void:
	assemble(load("res://assets/cars/%s.glb" % model).instantiate(),model)
	top_speed = 12.5
	pickup_rate = 5.5
	steering_gain = 1.18
	uses_fuel = false
	driver = load("res://game_avatar.gd").new()
	driver.build(Color("4b5158"),Color("303844"),Color("ba8b70"),false,false,4)
	driver.position = Vector3(-.34,.24,-.03)
	driver.rotation.y = PI
	add_child(driver)
	driver.pose_car_access(0,1,0,true)

func tick(delta: float,world: Node3D,target: Vector3=Vector3.INF) -> void:
	if disabled:
		driver.hide()
		return
	next_route_in -= delta
	if target.is_finite() and next_route_in<=0:
		next_route_in = 1.25
		steer_along(world.law.route_from(global_position,forward_on_road(),target),target)
	follow_streets(delta,world.time_index==2)
	arrived = has_arrived()
