extends SceneTree

const Game = preload("res://game.gd")
var game: Node3D
var failures: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func expect(condition: bool,message: String) -> void:
	if not condition:
		failures.append(message)

func key(code: Key) -> void:
	var event = InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	root.push_input(event,true)

func run() -> void:
	game = load("res://game.tscn").instantiate()
	game.persistence_enabled = false
	root.add_child(game)
	game.set_physics_process(false)
	game.city.set_process(false)
	await physics_frame
	await headshots()
	bed_and_clock()
	wardrobe_cards()
	for failure in failures:
		printerr(failure)
	if failures.is_empty():
		print("FOLLOWUP_OK: head/torso damage, wall obstruction, automatic time, bed-to-morning transition, and clothing images")
	quit(0 if failures.is_empty() else 1)

func headshots() -> void:
	var actor = game.make_resident(Vector3(-184,.18,-61),false,3)
	await physics_frame
	await physics_frame
	var head: Vector3 = actor.head_target.global_position
	var chest: Vector3 = actor.global_position+Vector3.UP*1.05
	var front = Vector3(0,0,-8)
	var body = game.weapons.shot_trace(chest+front,chest-front)
	expect(body.get("collider")==actor and not body.get("headshot",false),"A torso hit was counted as a headshot")
	game.weapons.affect(body,22,Vector3.BACK)
	expect(actor.health==78,"Torso damage changed")
	var eye = game.weapons.shot_trace(head+front,head-front)
	expect(eye.get("collider")==actor and eye.get("headshot",false),"The resident's head was not a separate hit target")
	var wall = StaticBody3D.new()
	wall.position = head+Vector3(0,0,-.70)
	var shape = BoxShape3D.new()
	shape.size = Vector3(1.50,1.6,.20)
	var collider = CollisionShape3D.new()
	collider.shape = shape
	wall.add_child(collider)
	game.add_child(wall)
	await physics_frame
	await physics_frame
	var blocked = game.weapons.shot_trace(head+front,head-front)
	expect(blocked.get("collider")==wall and not blocked.get("headshot",false),"A headshot went through a wall")
	wall.queue_free()
	await physics_frame
	await physics_frame
	game.weapons.affect(eye,76,Vector3.BACK)
	game.update_hud()
	expect(actor.defeated and game.hud.toast.text=="Попадание в голову","A sniper headshot did not cause the bonus damage or show feedback")

func bed_and_clock() -> void:
	game.player.stand_at(Game.BEDSIDE)
	game.player.health = 30
	var floor_hit = game.ray(Game.BEDSIDE+Vector3.UP*.4,Game.BEDSIDE-Vector3.UP*.4)
	expect(not floor_hit.is_empty() and floor_hit.position.y<.6,"Bedside position was hidden in furniture")
	game.city.set_time(0)
	key(KEY_F)
	expect(game.sleep_elapsed<0 and game.player.health==30,"The bed accepted daytime sleep")
	var original: float = game.city.phase_seconds
	key(KEY_N)
	expect(is_equal_approx(game.city.phase_seconds,original),"N still controls the clock")
	game.city.advance_clock(game.city.PHASE_DURATION)
	expect(game.city.time_index==2,"Night did not begin automatically")
	key(KEY_F)
	expect(game.sleep_elapsed==0 and game.hud.sleep_fade.visible,"Nighttime interaction did not begin sleep")
	game.advance_sleep(1.12)
	expect(game.city.time_index==0 and game.player.health==100 and game.hud.sleep_fade.color.a>.9,"Morning arrived incorrectly after sleeping")
	game.advance_sleep(2)
	expect(game.sleep_elapsed<0 and not game.hud.sleep_fade.visible,"Normal control did not return after sleep")

func wardrobe_cards() -> void:
	game.player.stand_at(Game.WARDROBE)
	key(KEY_F)
	expect(game.menu_kind=="wardrobe" and game.hud.wardrobe_gallery.visible,"Wardrobe did not show its picture grid")
	for category in range(4):
		for index in range(4):
			if category==2 and index==0:
				continue
			expect(game.hud.wardrobe_cards[index]["picture"].texture!=null,"Wardrobe preview missing for %d/%d" % [category,index])
		key(KEY_RIGHT)
	key(KEY_ESCAPE)
	expect(not game.hud.wardrobe_gallery.visible,"Wardrobe pictures remained after closing")
