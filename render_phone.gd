extends "res://render_action.gd"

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
	var folder = ProjectSettings.globalize_path("res://../../checks/step-7")
	DirAccess.make_dir_recursive_absolute(folder)
	var camera: Camera3D = game.city.camera
	game.player.stand_at(Vector3(78,.13,-200))
	camera.position = Vector3(61,12,-182)
	camera.look_at(Vector3(79,2,-222))
	game.set_phone_open(true)
	game.hud.phone.select_place("garden")
	await capture(viewport,folder+"/phone.png")
	game.set_phone_open(false)
	game.hud.hide()
	camera.position = Vector3(-238,6.6,145.3)
	camera.look_at(Vector3(-258,2.2,121.6))
	await capture(viewport,folder+"/garage.png")
	camera.position = Vector3(74,6.2,-203.3)
	camera.look_at(Vector3(79,1.4,-226.5))
	await capture(viewport,folder+"/garden.png")
	camera.position = Vector3(229,6.2,220)
	camera.look_at(Vector3(252,1.45,208))
	await capture(viewport,folder+"/lookout.png")
	print("PHONE_RENDER_OK")
	quit()
