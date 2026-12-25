extends SceneTree

const Game = preload("res://game.gd")
const Car = preload("res://game_car.gd")

var game: Node3D
var failures: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func expect(condition: bool, message: String) -> void:
	if not condition: failures.append(message)

func press(code: Key) -> void:
	var event = InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	root.push_input(event,true)

func run() -> void:
	game = load("res://game.tscn").instantiate()
	game.persistence_enabled = false
	root.add_child(game)
	game.set_physics_process(false)
	await physics_frame
	await physics_frame
	await verify_weapons()
	await verify_collision()
	await verify_home()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for issue in failures: printerr(issue)
	if failures.is_empty(): print("ACTION_OK: weapons, shooting, recoil, reload, obstruction, bat, area damage, thrown grenade, collisions, HP, home and minimap")
	quit(0 if failures.is_empty() else 1)

func equip(slot: int) -> bool:
	press(KEY_1+slot)
	await process_frame
	if game.weapons.selected==slot: return true
	failures.append("Slot did not equip: %d" % slot)
	return false

func fire_at(actor: CharacterBody3D) -> void:
	var eye: Camera3D = game.city.camera
	eye.position = game.player.position+Vector3(0,1.36,4.6)
	eye.look_at(actor.position+Vector3.UP*.99)
	game.weapons.next_shot = 0
	if DisplayServer.get_name().to_lower()=="headless":
		game.weapons.set_trigger(true)
		game.weapons.set_trigger(false)
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		var click = InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		root.push_input(click,true)
		var release = click.duplicate()
		release.pressed = false
		root.push_input(release,true)
	game.weapons.tick(1.0/60.0,eye,true,true)

func verify_weapons() -> void:
	var armory = game.weapons
	for slot in range(2,8): game.owns.append(slot)
	for slot in range(1,8):
		armory.rounds[slot] = armory.ITEMS[slot]["clip"]
		armory.reserves[slot] = 12
	for slot in range(8):
		if await equip(slot):
			armory.tick(1.0/60.0,game.city.camera,true,false)
			var scene: Node3D = armory.cache[slot]["scene"]
			var grip: Node3D = scene.find_child("Grip_R",true,false)
			var barrel: Node3D = armory.cache[slot]["muzzle"]
			expect(grip.global_position.distance_to(game.player.avatar.right_hand.global_position)<.003,"Grip was not attached to the hand")
			expect(armory.mount.to_local(barrel.global_position).z<-.08,"Muzzle was not ahead of the grip")
	if armory.cache.size()!=8: return
	game.player.stand_at(Vector3(-184,.21,-55))
	var target = game.make_resident(Vector3(-184,.18,-62),false,3)
	await physics_frame
	await physics_frame
	await equip(1)
	var bullet_count: int = armory.rounds[1]
	fire_at(target)
	expect(armory.rounds[1]==bullet_count-1,"Fire did not consume a round")
	expect(target.health<100 and game.wanted>0,"A clear pistol hit did not affect the target or police")
	expect(armory.recoil>0 and armory.recoil<=.016,"Light recoil exceeded its cap")
	press(KEY_R)
	armory.tick(.81,game.city.camera,true,false)
	expect(armory.rounds[1]==bullet_count,"Reload did not refill the magazine")
	var wall = StaticBody3D.new()
	wall.position = Vector3(-184,1.2,-59)
	var shape = BoxShape3D.new(); shape.size = Vector3(2.0,2.5,.38)
	var collider = CollisionShape3D.new(); collider.shape = shape
	wall.add_child(collider); game.add_child(wall)
	await physics_frame
	await physics_frame
	var old_health: int = target.health
	fire_at(target)
	expect(target.health==old_health,"Shot went through a solid wall")
	wall.queue_free()
	await process_frame
	await physics_frame
	var blast_car = Car.new()
	blast_car.position = Vector3(-181,.22,-62)
	blast_car.assemble(Node3D.new(),"sedan")
	game.add_child(blast_car)
	await physics_frame
	await equip(7)
	fire_at(target)
	expect(armory.launches.size()==1,"Launcher did not launch an arcade projectile")
	armory.advance_launches(1.1)
	expect(armory.launches.is_empty() and target.defeated and blast_car.durability<Car.CRITICAL_DURABILITY,"The launcher did not damage the nearby actor and vehicle")
	var flash: Node3D = armory.find_child("Blast",false,false)
	expect(flash!=null and flash.get_child_count()>=20,"The blast did not create the expanding flash, debris, smoke and audio")
	blast_car.queue_free()
	target.queue_free()
	await equip(0)
	target = game.make_resident(Vector3(-184,.18,-56.6),false,3)
	await physics_frame
	await physics_frame
	fire_at(target)
	expect(target.health<100,"Bat did not make contact nearby")
	game.owns.append(armory.GRENADE_SLOT)
	armory.reserves[armory.GRENADE_SLOT] = 3
	if await equip(armory.GRENADE_SLOT):
		fire_at(target)
		expect(armory.reserves[armory.GRENADE_SLOT]==2 and armory.launches.size()==1,"Left click did not throw one grenade")
		for i in range(62):
			armory.advance_launches(1.0/60.0)
		expect(armory.launches.size()==1,"The hand grenade did not wait for its fuse")
		for i in range(48):
			armory.advance_launches(1.0/60.0)
		expect(armory.launches.is_empty() and armory.get_children().any(func(node): return node!=flash and node.get_script()==flash.get_script()),"The thrown grenade did not detonate")
	press(KEY_X)
	expect(armory.selected==-1 and not armory.mount.visible,"X did not put the weapon away")
	target.queue_free()
	game.clear_wanted()
	await process_frame

func move_car_until_hit(car: CharacterBody3D, actor: CharacterBody3D) -> void:
	for tick in range(120):
		await physics_frame
		car.drive(1.0/60.0,1,0,false,false)
		if actor.dazed>0: break

func verify_collision() -> void:
	var car = Car.new()
	car.position = Vector3(-184,.22,-63)
	car.rotation.y = PI
	car.assemble(Node3D.new(),"sedan")
	game.add_child(car)
	game.player.stand_at(Vector3(-176,.22,-58))
	var resident = game.make_resident(Vector3(-184,.18,-54),false,3)
	await move_car_until_hit(car,resident)
	expect(resident.dazed>0 and resident.knockback.z>0,"Car did not knock the resident on contact")
	expect(car.position.z < resident.position.z-2.1 and car.speed>1,"A solid pedestrian was crossed or the engine speed was abruptly cleared")
	expect(car.durability==Car.MAX_DURABILITY,"An ordinary contact with a pedestrian damaged the car")
	resident.queue_free()
	car.position = Vector3(-184,.22,-63)
	car.velocity = Vector3.ZERO
	car.speed = 22
	game.player.stand_at(Vector3(-184,.22,-54))
	game.player.heal()
	await process_frame
	await move_car_until_hit(car,game.player)
	expect(game.player.health<100 and game.player.dazed>0,"Car impact did not lower the player's HP")
	expect(car.position.z < game.player.position.z-2.1 and car.speed>12,"Car passed through the player or lost all momentum")
	expect(car.durability==Car.MAX_DURABILITY-1,"A fast impact with the player should cost a single condition point")
	var after_hit: int = game.player.health
	for tick in range(5):
		await physics_frame
		car.drive(1.0/60.0,0,0,false,false)
	expect(car.durability==Car.MAX_DURABILITY-1 and game.player.health==after_hit,"Continuous contact was charged repeatedly")
	car.queue_free()

func verify_home() -> void:
	game.player.heal()
	game.player.stand_at(Vector3(-238,.32,-51.5))
	for tick in range(152):
		await physics_frame
		game.player.move_player(1.0/60.0,Vector3.FORWARD,false,false)
	expect(game.player.position.z<-58,"Hero could not walk through the door of the house: "+str(game.player.position))
	game.player.stand_at(Game.HOME)
	game.player.take_damage(55)
	press(KEY_F)
	expect(game.player.health==100,"Rest at home did not restore HP")
	game.player.take_damage(27)
	game.update_hud()
	expect(game.hud.health_bar.value==73 and game.hud.health.text.contains("73"),"HUD did not show changed HP")
	expect(game.hud.minimap.home==Game.HOME and game.hud.minimap.route.size()>0,"Minimap did not show the home and plotted route")
	game.player.stand_at(Game.DEPOT)
	game.player.take_damage(100)
	game.set_physics_process(true)
	await physics_frame
	await physics_frame
	expect(game.player.global_position.distance_to(Game.HOME)<.25 and game.player.health==100,"At zero health the hero did not return home")
