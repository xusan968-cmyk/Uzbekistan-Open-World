extends SceneTree

const Game = preload("res://game.gd")
var game: Node3D
var faults: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func expect(condition: bool, description: String) -> void:
	if not condition: faults.append(description)

func press(code: Key) -> void:
	var event = InputEventKey.new()
	event.physical_keycode = code; event.keycode = code; event.pressed = true
	root.push_input(event,true)

func run() -> void:
	game = load("res://game.tscn").instantiate()
	game.persistence_enabled = false
	root.add_child(game)
	game.set_physics_process(false)
	await physics_frame
	await physics_frame
	var men = 0
	var women = 0
	var women_at_depot = 0
	var men_at_depot = 0
	var styles = {}
	for actor in game.civilians:
		if actor.avatar.feminine: women += 1
		else: men += 1
		styles[actor.avatar.hairstyle_id] = true
		if actor.position.distance_to(Game.DEPOT)<67:
			if actor.avatar.feminine: women_at_depot += 1
			else: men_at_depot += 1
	expect(men>=4 and women>=4 and styles.size()>=3,"Street population lacked body or hair variety")
	expect(women_at_depot>=1 and men_at_depot>=1 and not game.player.avatar.feminine,"Women did not spawn near the male starting character")
	var before_avatar = game.player.avatar
	var body: MeshInstance3D = before_avatar.tops[0]
	var man_body: Mesh = body.mesh
	var garment_arrays = man_body.surface_get_arrays(0)
	expect(body.skin!=null and body.get_node(body.skeleton)==before_avatar.skeleton and not garment_arrays[Mesh.ARRAY_WEIGHTS].is_empty(),"The joined clothes are not bound to the avatar")
	var collision = game.player.find_children("*","CollisionShape3D",false,false)[0]
	var knee_flex = 0.0
	for i in range(22):
		before_avatar.animate(1.0/60.0,3.5)
		knee_flex = maxf(knee_flex,absf(before_avatar.knees[0].rotation.x))
	expect(knee_flex>.25 and before_avatar.elbows[0].rotation.x<-.1,"Walking uses no knee or elbow animation")
	var arm_pose: Quaternion = before_avatar.skeleton.get_bone_pose_rotation(1)
	expect(arm_pose.angle_to(before_avatar.limbs[0].quaternion)<.001,"The sleeve did not follow the walking shoulder")
	var head: MeshInstance3D = before_avatar.find_child("Head",true,false)
	expect(head.material_override.albedo_texture==null,"The face texture is still active")
	game.player.stand_at(Game.STORE)
	game.wallet = 300
	press(KEY_F)
	press(KEY_3)
	press(KEY_RIGHT)
	press(KEY_4)
	press(KEY_RIGHT)
	press(KEY_5)
	press(KEY_RIGHT)
	press(KEY_4)
	expect(game.clothes_owned==[[0,1],[0,2],[0,3],[0,2],[0]] and game.wallet==109,"Independent clothes purchases were charged or stored incorrectly")
	press(KEY_4)
	expect(game.wallet==109,"The store charged twice for owned shoes")
	press(KEY_ESCAPE)
	game.player.stand_at(Game.WARDROBE)
	game.player.take_damage(19)
	var wallet: int = game.wallet
	press(KEY_F)
	press(KEY_2)
	press(KEY_RIGHT)
	press(KEY_3)
	press(KEY_RIGHT)
	press(KEY_4)
	press(KEY_RIGHT)
	press(KEY_3)
	press(KEY_6)
	expect(game.feminine_hero and game.player.avatar.feminine and game.player.avatar!=before_avatar,"The wardrobe did not apply the female profile")
	var woman_body: Mesh = game.player.avatar.tops[0].mesh
	expect(man_body is ArrayMesh and woman_body is ArrayMesh and man_body!=woman_body and woman_body.get_aabb().size.x<man_body.get_aabb().size.x,"The two bodies reused the same unshaped geometry")
	expect(game.clothes_worn==[1,2,3,2,0] and game.player.avatar.tops[0].material_override.albedo_color==Game.Wardrobe.ITEMS[0][1][2],"Changing appearance removed the equipped clothes")
	expect(game.player.health==81 and game.wallet==wallet and collision.get_parent()==game.player,"Changing appearance interfered with money, HP, or the physics body")
	press(KEY_ESCAPE)
	press(KEY_2)
	game.update_follow_camera()
	game.weapons.tick(1.0/60.0,game.city.camera,true,true)
	if game.weapons.selected==1:
		var grip: Node3D = game.weapons.cache[1]["scene"].find_child("Grip_R",true,false)
		expect(grip.global_position.distance_to(game.player.avatar.right_hand.global_position)<.003,"The female hero's hand did not align with the weapon")
	else: faults.append("Could not equip the pistol after changing appearance")
	if OS.get_cmdline_user_args().has("--isolated-save-check"):
		game.persistence_enabled = true
		game.save_progress()
		game.feminine_hero = false
		game.clothes_worn.assign([0,0,0,0,0])
		game.apply_outfit()
		game.load_progress()
		expect(game.feminine_hero and game.player.avatar.feminine and game.clothes_worn==[1,2,3,2,0],"Appearance or clothing was lost after loading the save")
		game.persistence_enabled = false
	press(KEY_F)
	press(KEY_5)
	expect(not game.feminine_hero and not game.player.avatar.feminine and game.clothes_worn==[1,2,3,2,0],"The player could not switch back without removing clothes")
	press(KEY_RIGHT)
	press(KEY_1)
	expect(game.clothes_worn==[1,0,3,2,0],"Changing the trousers changed a different clothing item")
	var old_save = ConfigFile.new()
	old_save.set_value("wardrobe","owned",[0,1])
	old_save.set_value("wardrobe","wearing",1)
	var legacy_owned = [[0],[0],[0],[0]]
	var legacy_worn: Array[int] = [0,0,0,0]
	Game.Wardrobe.restore(old_save,legacy_owned,legacy_worn)
	expect(legacy_worn==[1,1,0,1,0] and legacy_owned==[[0,1],[0,1],[0],[0,1],[0]],"Previous clothing purchases disappeared from a legacy save")
	for issue in faults: printerr(issue)
	if faults.is_empty(): print("CHARACTERS_OK: adult men and women, hair variants, weighted clothes, joint animation, wardrobe profiles, save, and correct grip")
	quit(0 if faults.is_empty() else 1)
