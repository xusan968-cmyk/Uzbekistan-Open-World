extends StaticBody3D

const Car = preload("res://game_car.gd")
const Motion = preload("res://game_motion.gd")
var state: Dictionary
var damage = Car.Damage.new()

func configure(vehicle: Dictionary) -> void:
	state = vehicle
	damage.bind(vehicle["display"])
	set_physics_process(false)
	state["durability"] = Car.MAX_DURABILITY
	collision_layer = Motion.WORLD | Motion.CAR

func footprint() -> Vector2:
	var size: Vector3 = get_child(0).shape.size
	return Vector2(size.x,size.z)*.5

func receive_weapon_hit(points: int, _direction: Vector3) -> void:
	apply_car_damage(maxi(1,roundi(points*.68)))

func apply_car_damage(points: int) -> void:
	set_condition(int(state["durability"])-points)

func set_condition(value: int) -> void:
	state["durability"] = clampi(value,0,Car.MAX_DURABILITY)
	sync_smoke()

func sync_smoke() -> void:
	var display: Node3D = state["display"]
	var value: int = state["durability"]
	damage.sync(value,Car.CRITICAL_DURABILITY,Car.make_smoke,display.visible)
	set_physics_process(display.visible and Car.Damage.on_fire(value))

func _physics_process(delta: float) -> void:
	var loss: int = damage.burn_loss(delta,state["durability"])
	if loss>0: apply_car_damage(loss)
