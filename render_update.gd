extends "res://render_action.gd"

const Game = preload("res://game.gd")

func run() -> void:
	var viewport = SubViewport.new()
	viewport.size = Vector2i(1280,800)
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var game = load("res://game.tscn").instantiate()
	game.persistence_enabled = false
	viewport.add_child(game)
	await physics_frame
	await physics_frame
	game.set_physics_process(false)
	game.city.set_process(false)
	var folder = ProjectSettings.globalize_path("res://../../checks/step-6")
	DirAccess.make_dir_recursive_absolute(folder)
	var camera: Camera3D = game.city.camera
	game.wallet = 325
	game.player.stand_at(Game.STORE)
	camera.position = Game.STORE+Vector3(3.55,1.9,5.3)
	camera.look_at(Game.STORE+Vector3(0,1.3,-4))
	game.set_shop_menu("store")
	await capture(viewport,folder+"/store.png")
	assert(game.buy_supplies(2))
	game.set_shop_menu("")
	game.player.stand_at(Game.WARDROBE)
	game.player.avatar.rotation.y = PI
	camera.position = Vector3(-235.9,2.46,-65.36)
	camera.look_at(Vector3(-233.85,1.56,-70.52))
	game.set_shop_menu("wardrobe")
	assert(game.change_outfit(1))
	game.set_shop_menu("")
	await capture(viewport,folder+"/wardrobe.png")
	game.player.stand_at(Vector3(-128.75,.09,-57))
	game.raise_wanted()
	assert(not game.patrols.is_empty())
	await physics_frame
	var cop_car: CharacterBody3D = game.patrols[0]
	cop_car.follow_streets(.04,false)
	camera.position = cop_car.position+Vector3(5.7,2.84,-7.15).rotated(Vector3.UP,cop_car.rotation.y)
	camera.look_at(cop_car.position+Vector3.UP*.75)
	game.update_hud()
	await capture(viewport,folder+"/patrol.png")
	print("FFC_RENDER_OK")
	quit()
