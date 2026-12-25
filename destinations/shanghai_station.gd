extends Node3D

const Geo = preload("res://destinations/shanghai_geography.gd")
const LIFT_X := 8.3
const GROUND := -Geo.RING_HEIGHT + .13
const PLATFORM := -.14
const LIFT_SECONDS := 3.6

var title := ""
var offset := 0.0
var lift: AnimatableBody3D
var lift_from := GROUND
var lift_destination := GROUND
var lift_time := -1.0
var passenger: CharacterBody3D

func install(layout: Node3D) -> void:
	var frame: Material = layout.mat_silver
	var glass: Material = layout.mat_glazing
	var paving: Material = layout.mat_concrete
	var trim: Material = layout._make_mat(Color("27746b"), .66)
	for side in [-1.0, 1.0]:
		layout._create_box_body(self, "Platform", Vector3(3.1, .46, 71), Vector3(side * 4.10, -.37, 18), paving)
		layout._rail_box(self, Vector3(side * 4.10, 3.44, 18), Vector3(3.50, .24, 72), glass)
		for z in [-15.0, 0.0, 17.0, 35.0, 51.0]:
			layout._rail_box(self, Vector3(side * 5.30, 1.60, z), Vector3(.24, 3.5, .24), frame)
		layout._rail_box(self, Vector3(side * 2.67, -.12, 18), Vector3(.21, .048, 70), trim)
		for z in [-18.0, 54.0]:
			layout._create_box_body(self, "EndRail", Vector3(3.10, .94, .16), Vector3(side * 4.10, .33, z + (-.55 if z > 0 else .55)), frame)
	var gap_start := -3.0
	var left := -17.5
	var right := 53.5
	for span in [Vector2(left, gap_start), Vector2(3.0, right)]:
		var width: float = span.y - span.x
		layout._create_box_body(self, "PlatformRail", Vector3(.19, .9, width), Vector3(5.58, .31, (span.x + span.y) * .5), frame)
	layout._create_box_body(self, "Landing", Vector3(1.52, .46, 5.6), Vector3(6.18, -.37, 0), paving)
	layout._create_box_body(self, "Forecourt", Vector3(11.6, .13, 13.2), Vector3(10, GROUND - .065, 0), paving)
	for x in [6.75, 9.86]:
		for z in [-1.93, 1.93]:
			layout._rail_box(self, Vector3(x, (GROUND + 2.8) * .5, z), Vector3(.20, 2.8 - GROUND, .20), frame)
	layout._rail_box(self, Vector3(LIFT_X, 2.8, 0), Vector3(3.5, .24, 4.14), trim)
	layout._rail_box(self, Vector3(9.97, (GROUND + PLATFORM) * .5, 0), Vector3(.16, PLATFORM - GROUND, .53), frame)
	lift = AnimatableBody3D.new()
	lift.name = "Elevator"
	lift.sync_to_physics = false
	lift.position = Vector3(LIFT_X, GROUND, 0)
	add_child(lift)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.9, .24, 3.6)
	collision.shape = shape
	collision.position.y = -.12
	lift.add_child(collision)
	layout._rail_box(lift, collision.position, shape.size, trim)
	layout._rail_box(lift, Vector3(0, 2.34, 0), Vector3(2.96, .16, 3.65), trim)
	for z in [-1.76, 1.76]:
		layout._rail_box(lift, Vector3(0, .55, z), Vector3(2.90, 1.05, .12), frame)
		layout._rail_box(lift, Vector3(-1.4, 1.24, z), Vector3(.12, 2.35, .12), frame)
	layout._create_label3d(self, title + "\nЛИФТ", Vector3(10.5, GROUND + 4.9, 0), 56, Color("def5ef"))
	layout._create_label3d(self, title, Vector3(4.1, 4.45, 0), 56, Color("def5ef"))

func lift_floor(at: Vector3) -> int:
	var local := to_local(at)
	if absf(local.x - LIFT_X) > 2.05 or absf(local.z) > 1.73:
		return -1
	if absf(local.y - GROUND) < 1.1:
		return 0
	if absf(local.y - PLATFORM) < 1.1:
		return 1
	return -1

func on_platform(at: Vector3) -> bool:
	var local := to_local(at)
	return absf(local.y - PLATFORM) < 1.2 and local.x > 2.5 and local.x < 6.0 and absf(local.z - 18.0) < 36.0

func ground_access() -> Vector3:
	return to_global(Vector3(LIFT_X, GROUND, 0))

func exit_point() -> Vector3:
	return to_global(Vector3(4.2, PLATFORM + .10, 0))

func lift_action(at: Vector3) -> String:
	var floor := lift_floor(at)
	if floor < 0 or lift_time >= 0.0:
		return ""
	var height := GROUND if floor == 0 else PLATFORM
	if absf(lift.position.y - height) > .05:
		return "Вызвать лифт"
	return "Лифт наверх" if floor == 0 else "Лифт вниз"

func use_lift(player: CharacterBody3D) -> void:
	var floor := lift_floor(player.global_position)
	if floor < 0 or lift_time >= 0.0:
		return
	var from := GROUND if floor == 0 else PLATFORM
	lift_from = lift.position.y
	if absf(lift_from - from) > .05:
		lift_destination = from
	else:
		lift_destination = PLATFORM if floor == 0 else GROUND
		passenger = player
		player.active = false
		player.collision_layer = 0
		player.collision_mask = 0
		player.velocity = Vector3.ZERO
	lift.collision_layer = 0
	lift_time = 0.0

func tick_lift(delta: float) -> void:
	if not can_process(): return
	if lift_time < 0.0:
		return
	lift_time += delta
	var progress := minf(lift_time / LIFT_SECONDS, 1.0)
	lift.position.y = lerpf(lift_from, lift_destination, smoothstep(0.0, 1.0, progress))
	if is_instance_valid(passenger):
		passenger.global_position = lift.global_position + Vector3.UP * .09
	if progress >= 1.0:
		lift_time = -1.0
		lift.collision_layer = 1
		if is_instance_valid(passenger):
			var exit_x := LIFT_X + 2.25 if lift_destination == GROUND else 6.1
			passenger.stand_at(to_global(Vector3(exit_x, lift_destination + .09, .0)))
			passenger = null
