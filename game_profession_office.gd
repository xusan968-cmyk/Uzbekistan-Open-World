extends Node3D
var tower: Node3D
var lift_from = 0
var lift_to = 0
var lift_time = -1.0
var desk: Dictionary = {}

func build(at: Vector3) -> void:
	tower = preload("res://game_office_tower.gd").new()
	add_child(tower); tower.position = at
	tower.build("FFC Business Centre",4,1,Color("3e7c88"))
	var sign = Label3D.new(); sign.text = "FFC BUSINESS CENTRE\nОФИСЫ · РАБОТА"; sign.position = at+Vector3(0,3,9.5)
	sign.font_size = 42; sign.pixel_size = .014; sign.visibility_range_end = 100; add_child(sign)
	desk = {"chair":tower.to_global(Vector3(-6.8,3.90+.12,6.14)),"heading":PI}

func start_lift(player: CharacterBody3D,level: int) -> void:
	lift_from = tower.nearest_landing(player.global_position)
	if lift_from<0: return
	lift_to = level; lift_time = 0; player.set_seated(true)

func advance_lift(delta: float,world: Node3D) -> bool:
	if lift_time<0: return false
	lift_time += delta
	var length = 1.5+absf(lift_to-lift_from)*.6
	var fraction = clampf(lift_time/length,0,1)
	var level = lerpf(lift_from,lift_to,smoothstep(0,1,fraction))
	tower.move_cabin(level)
	world.player.global_position = tower.cabin_point(level)
	world.camera.global_position = world.player.global_position+Vector3(-.7,1.5,.6)
	world.camera.look_at(world.camera.global_position+Vector3(1,-.05,.3))
	if fraction>=1:
		world.player.stand_at(tower.landing(lift_to)); lift_time = -1
	return true
