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
	game.hud.hide()
	game.player.hide()
	for person in game.civilians: person.hide()
	var folder = ProjectSettings.globalize_path("res://../../checks/step-12")
	DirAccess.make_dir_recursive_absolute(folder)
	var crowd: Array[CharacterBody3D] = []
	for i in range(4):
		var position = Vector3(-175.8+i*.96,.19,-55.12+[.08,.19,-.13,-.04][i])
		var person = game.make_resident(position,i==3,[2,11,1,8][i])
		person.set_physics_process(false)
		person.avatar.rotation.y = [.23,-.44,.57,-.22][i]
		person.avatar.stride = [.72,.31,.59,.09][i]
		var speed: float = [1.7,1.9,5.5,0.0][i]
		person.avatar.motion_speed = speed
		person.avatar.animate(1.0/60.0,speed)
		if i<3:
			person.avatar.dress([[2,1,0,1],[1,0,3,3],[3,3,1,2]][i])
		crowd.append(person)
	var camera: Camera3D = game.city.camera
	camera.fov = 37.0
	camera.position = Vector3(-174.04,2.03,-50.50)
	camera.look_at(Vector3(-174.31,1.08,-55.14))
	await capture(viewport,folder+"/characters.png")
	for person in crowd: person.hide()
	var man = game.make_resident(Vector3(-173.22,.19,-54.7),false,2)
	var woman = game.make_resident(Vector3(-172.60,.19,-54.64),false,11)
	man.set_physics_process(false)
	woman.set_physics_process(false)
	man.avatar.rotation.y = .15
	woman.avatar.rotation.y = -.20
	camera.fov = 37.0
	camera.position = Vector3(-172.87,1.77,-53.37)
	camera.look_at(Vector3(-172.90,1.59,-54.7))
	await capture(viewport,folder+"/faces.png")
	camera.position = Vector3(-172.90,1.59,-52.71)
	camera.look_at(Vector3(-172.90,1.50,-54.7))
	await capture(viewport,folder+"/portraits.png")
	camera.position = Vector3(-172.91,1.40,-51.60)
	camera.look_at(Vector3(-172.91,1.10,-54.7))
	man.avatar.rotation.y = .16
	woman.avatar.rotation.y = -.26
	await capture(viewport,folder+"/front.png")
	man.avatar.rotation.y = PI*.48
	woman.avatar.rotation.y = PI*.51
	await capture(viewport,folder+"/profile.png")
	man.avatar.rotation.y = PI-.10
	woman.avatar.rotation.y = PI+.14
	await capture(viewport,folder+"/back.png")
	print("CHARACTERS_RENDER_OK")
	quit()
