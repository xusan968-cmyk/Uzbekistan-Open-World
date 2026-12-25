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
	var folder = ProjectSettings.globalize_path("res://../../checks/step-4")
	DirAccess.make_dir_recursive_absolute(folder)
	await capture(viewport,folder+"/courier.png")
	game.player.stand_at(Vector3(-176,.20,-67))
	game.enter_car(game.nearby_car())
	assert(game.active_car!=null and game.wanted>0)
	game.active_car.position = Vector3(-128.55,.07,-70)
	game.active_car.rotation.y = 0
	if not game.officers.is_empty(): game.officers[0].leave_vehicle(Vector3(-124,.32,-78))
	if not game.patrols.is_empty(): game.patrols[0].position = Vector3(-135.25,.10,-79)
	game.yaw = 0
	game.update_follow_camera()
	game.update_hud()
	await capture(viewport,folder+"/pursuit.png")
	game.set_spectator(true)
	game.city.ui.hide()
	game.city.camera.position = Vector3(227,9,93)
	game.city.camera.look_at(Vector3(244,5,-45))
	game.city.set_time(2)
	await capture(viewport,folder+"/waterfront-night.png")
	print("GAME_RENDER_OK")
	quit()

func capture(viewport: SubViewport, path: String) -> void:
	await process_frame
	await process_frame
	for i in range(5):
		RenderingServer.force_draw(false)
	var image = viewport.get_texture().get_image()
	assert(not image.is_empty() and image.save_png(path)==OK)
