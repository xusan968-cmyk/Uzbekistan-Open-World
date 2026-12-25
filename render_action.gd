extends SceneTree

func _initialize() -> void:
	root.set_flag(Window.FLAG_NO_FOCUS,true)
	root.mode = Window.MODE_MINIMIZED
	run.call_deferred()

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
	var folder = ProjectSettings.globalize_path("res://../../checks/step-5")
	DirAccess.make_dir_recursive_absolute(folder)
	game.player.stand_at(Vector3(-238,.11,-47.5))
	game.player.avatar.rotation.y = PI
	game.yaw = 0
	game.pitch = -.14
	game.update_follow_camera()
	game.update_hud()
	await capture(viewport,folder+"/home.png")
	game.player.stand_at(Vector3(-238,.32,-60.8))
	game.player.take_damage(27)
	game.yaw = .40
	game.update_follow_camera()
	game.update_hud()
	await capture(viewport,folder+"/home-interior.png")
	game.player.stand_at(Vector3(-184,.21,-57))
	game.player.heal()
	game.yaw = -.04
	game.pitch = -.07
	assert(game.weapons.select_slot(5))
	game.weapons.tick(1.0/60.0,game.city.camera,true,true)
	game.update_follow_camera()
	game.weapons.tick(1.0/60.0,game.city.camera,true,true)
	game.update_hud()
	game.hud.sight.show()
	await capture(viewport,folder+"/equipment.png")
	print("ACTION_RENDER_OK")
	quit()

func capture(viewport: SubViewport, path: String) -> void:
	await process_frame
	await process_frame
	for i in range(5):
		RenderingServer.force_draw(false)
	var image = viewport.get_texture().get_image()
	assert(not image.is_empty() and image.save_png(path)==OK)
