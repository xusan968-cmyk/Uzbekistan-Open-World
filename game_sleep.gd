extends Node
const Session = preload("res://game_session.gd")
var world: Node3D
var building: Node3D
var bed := Vector3.INF
var button: Button
var elapsed := -1.0
var poll := 0.0
var advanced := false
var was_active := true
var was_physics := true

static func mount(city: Node3D) -> Node:
	var sleep = load("res://game_sleep.gd").new()
	sleep.name = "Sleep"; sleep.world = city; city.add_child(sleep)
	return sleep

func _ready() -> void:
	setup.call_deferred()

func setup() -> void:
	if not is_inside_tree() or not is_instance_valid(world) or not world.is_inside_tree(): return
	building = world.get("apartment")
	var housing = world.get_node_or_null("CareerHousing")
	if building==null and housing!=null: building = housing.building
	if building==null or not building.is_inside_tree(): return
	bed = building.to_global(Vector3(-8.45,building.HOME_LEVEL*building.FLOOR_HEIGHT,-6.04))
	button = Button.new(); button.name = "SleepUntilMorning"; button.text = "☾  Спать до утра · F"
	button.custom_minimum_size = Vector2(260,52)
	world.hud.add_child(button); button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	button.offset_left = -150; button.offset_right = 150; button.offset_top = -160; button.offset_bottom = -108
	button.hide(); button.pressed.connect(begin)

func available() -> bool:
	return building!=null and elapsed<0 and world.player.active and Session.owns_home(world.scene_file_path) and world.player.global_position.distance_squared_to(bed)<3.4*3.4

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and Session.command(event.physical_keycode)==KEY_F and available():
		begin(); get_viewport().set_input_as_handled()

func begin() -> void:
	if not available(): return
	var lan = get_node_or_null("/root/FfcLan")
	if lan!=null and lan.is_room() and not multiplayer.is_server():
		world.show_notice("В локальной игре пропустить ночь может хост"); return
	var clock = world.get_node("DayCycle")
	if float(clock.holder.get("clock"))<900 and world.player.energy>35:
		world.show_notice("Спать можно ночью или при сильной усталости"); return
	if world.law.level>0:
		world.show_notice("Сначала уйдите от погони"); return
	was_active = world.player.active; was_physics = world.is_physics_processing()
	world.weapons.release_trigger(); world.player.velocity = Vector3.ZERO; world.player.active = false
	world.set_physics_process(false); elapsed = 0; advanced = false
	world.hud.sleep_fade.color.a = 0; world.hud.sleep_fade.show(); button.hide()
	var touch = world.get("touch_controls")
	if touch!=null: touch.cancel_gestures()

func _process(delta: float) -> void:
	if elapsed>=0:
		elapsed += delta
		world.hud.sleep_fade.color.a = smoothstep(0,.65,elapsed)*(1.0-smoothstep(1.35,2.1,elapsed))
		if elapsed>=.9 and not advanced:
			advanced = true
			var clock = world.get_node("DayCycle")
			world.get_node("HumanNeeds").rest()
			clock.holder.set("clock",0.0); clock.stamp = Time.get_ticks_msec(); clock.previous_light = -1; clock.apply_lighting()
		if elapsed>=2.1:
			elapsed = -1; world.player.active = was_active; world.set_physics_process(was_physics)
			world.hud.sleep_fade.hide(); world.hud.sleep_fade.color.a = 1
			if preload("res://game_resume.gd").save(world)!=OK:
				world.show_notice("Сон завершён, но сохранить игру не удалось")
				return
			get_node("/root/FfcAwards").award("sleep")
			world.show_notice("Доброе утро")
		return
	poll -= delta
	if poll>0 or button==null: return
	poll = .15; button.visible = available()
	if button.visible: button.text = "☾  Спать до утра · F" if world.time_index==2 or world.player.energy<=35 else "☾  Кровать · спать можно ночью"
