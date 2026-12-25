extends SceneTree

const Game = preload("res://game.gd")
const Car = preload("res://game_car.gd")
const Weapons = preload("res://game_weapons.gd")

var game: Node3D
var failures: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func expect(condition: bool, message: String) -> void:
	if not condition: failures.append(message)

func press(code: Key, shifted: bool = false) -> void:
	var event = InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	event.shift_pressed = shifted
	root.push_input(event,true)

func ticks(count: int) -> void:
	for i in range(count): await physics_frame

func run() -> void:
	game = load("res://game.tscn").instantiate()
	game.persistence_enabled = false
	root.add_child(game)
	game.set_physics_process(false)
	await ticks(2)
	verify_shop()
	await verify_store_and_wardrobe()
	await verify_patrol()
	await verify_police_shots()
	await verify_car_damage()
	await verify_cash()
	await verify_density()
	for issue in failures: printerr(issue)
	if failures.is_empty(): print("FFC_RELEASE_OK: weapon and ammo purchases, random loot, clothing, supplies, crowd density, pursuit, siren, police shots and vehicle damage")
	quit(0 if failures.is_empty() else 1)

func verify_shop() -> void:
	var weapons = game.weapons
	expect(game.owns==[0,1] and weapons.rounds[1]==12 and weapons.reserves[1]==0,"New game should have a bat and pistol with only its starting magazine")
	press(KEY_3)
	expect(weapons.selected==-1,"Unpurchased revolver equipped away from the store")
	game.player.stand_at(Game.ARMORY)
	press(KEY_F)
	expect(game.armory_open and game.hud.armory_panel.get_parent().visible,"F did not open the weapon shop")
	var initial_wallet: int = Weapons.AMMO_PRICES[1]
	game.wallet = initial_wallet
	press(KEY_3)
	expect(not game.owns.has(2) and game.wallet==initial_wallet,"Buying without enough funds unlocked a weapon")
	press(KEY_2,true)
	expect(weapons.reserves[1]==Weapons.AMMO_PACKS[1] and game.wallet==initial_wallet-Weapons.AMMO_PRICES[1],"Pistol ammo was not sold at the posted price")
	game.wallet = 200
	press(KEY_9)
	press(KEY_9)
	expect(game.owns.has(Weapons.GRENADE_SLOT) and game.wallet==50 and weapons.reserves[Weapons.GRENADE_SLOT]==6,"The shop did not sell grenades in repeatable packs")
	game.wallet = 500
	press(KEY_3)
	expect(game.owns.has(2) and game.wallet==500-Weapons.PRICES[2] and weapons.rounds[2]==0,"Revolver purchase did not deduct the price or gave free ammo")
	var balance: int = game.wallet
	press(KEY_3)
	expect(game.wallet==balance,"Duplicate purchase charged the player again")
	press(KEY_3,true)
	expect(game.wallet==balance-Weapons.AMMO_PRICES[2] and weapons.reserves[2]==Weapons.AMMO_PACKS[2],"Revolver ammo purchase did not work")
	press(KEY_ESCAPE)
	expect(not game.armory_open,"Escape did not close the store")
	press(KEY_3)
	press(KEY_R)
	weapons.tick(.82,game.city.camera,true,false)
	expect(weapons.selected==2 and weapons.rounds[2]==6 and weapons.reserves[2]==Weapons.AMMO_PACKS[2]-6,"Reload created free bullets instead of drawing from the reserve")
	if OS.get_cmdline_user_args().has("--isolated-save-check"):
		game.persistence_enabled = true
		var saved_balance: int = game.wallet
		game.save_progress()
		game.owns.assign([0,1])
		game.wallet = 0
		weapons.reset_ammo()
		game.load_progress()
		expect(game.owns.has(2) and game.wallet==saved_balance and weapons.rounds[2]==6 and weapons.reserves[2]==6,"Purchases, wallet or ammo failed the save round trip")
		game.persistence_enabled = false
	press(KEY_X)

func verify_store_and_wardrobe() -> void:
	game.player.stand_at(Game.STORE)
	game.wallet = 450
	press(KEY_F)
	expect(game.menu_kind=="store","Roadside store did not open")
	press(KEY_1)
	press(KEY_2)
	press(KEY_3)
	expect(game.medkits==1 and game.repair_kits==1 and game.clothes_owned[0].has(1) and game.wallet==323,"Supply or clothing purchase did not debit the balance")
	expect(game.clothes_worn[0]==0,"Clothing equipped away from the wardrobe")
	press(KEY_ESCAPE)
	game.player.take_damage(53)
	press(KEY_H)
	expect(game.medkits==0 and game.player.health==82,"Health kit did not restore a capped amount of HP")
	game.player.stand_at(Game.Places.HOME_START)
	var closest = game.nearby_car()
	if not closest.is_empty():
		closest["collider"].set_condition(18)
		press(KEY_G)
		expect(game.repair_kits==0 and closest["durability"]==83,"Repair kit did not fix the nearby car")
		closest["collider"].set_condition(Car.MAX_DURABILITY)
	else: failures.append("No nearby car to test the repair kit")
	game.player.stand_at(Game.WARDROBE)
	press(KEY_F)
	expect(game.menu_kind=="wardrobe","F did not open the wardrobe")
	press(KEY_4)
	expect(game.clothes_worn[0]==0,"Wardrobe equipped an outfit that was not purchased")
	press(KEY_2)
	expect(game.clothes_worn[0]==1 and game.player.avatar.tops[0].material_override.albedo_color==Game.Wardrobe.ITEMS[0][1][2],"Wardrobe did not change the hero's clothes")
	press(KEY_ESCAPE)
	if OS.get_cmdline_user_args().has("--isolated-save-check"):
		game.persistence_enabled = true
		game.save_progress()
		game.clothes_owned[0] = [0]
		game.clothes_worn[0] = 0
		game.load_progress()
		expect(game.clothes_worn[0]==1 and game.clothes_owned[0].has(1),"Clothing and selection did not persist")
		game.persistence_enabled = false
	await ticks(2)
	var closet = game.ray(Vector3(-234.25,1.3,-68.7),Vector3(-234.25,1.3,-71.5))
	expect(not closet.is_empty() and absf(closet.position.z+70.06)<.18,"The baked home model does not contain the solid wardrobe")

func verify_patrol() -> void:
	game.player.stand_at(Vector3(-128.75,.09,-57))
	await ticks(2)
	game.raise_wanted()
	expect(game.patrols.size()==1 and game.officers.size()==2,"Wanted encounter did not dispatch a cruiser with two officers")
	if game.patrols.is_empty(): return
	var car = game.patrols[0]
	var start: Vector3 = car.global_position
	var first_route: PackedVector3Array = car.route
	expect(start.distance_to(game.player.position)>=32 and not first_route.is_empty(),"Patrol spawned on the player or lacked a road route")
	expect(car.wheels.size()==4 and car.lamps.size()==2,"Patrol does not use the authored car's wheels and roof lights")
	expect(car.siren.playing and car.siren.max_distance>=150 and car.siren.stream.loop_mode==AudioStreamWAV.LOOP_FORWARD,"Siren did not start as a long-range spatial loop")
	var saved_camera: Transform3D = game.city.camera.global_transform
	game.city.camera.global_position = car.global_position+Vector3(0,2,8)
	car.speed = 12
	car.update_sirens(.82)
	expect(car.yelp.playing and car.yelp.stream!=car.siren.stream and car.yelp.volume_db>car.siren.volume_db,"The fast siren did not take over near a moving patrol")
	game.city.camera.global_position = car.global_position+Vector3(0,2,95)
	car.update_sirens(.82)
	expect(car.siren.volume_db>car.yelp.volume_db,"The distant patrol did not return to its slower siren")
	car.speed = 0
	game.city.camera.global_transform = saved_camera
	verify_dispatch_audio()
	var blinked = false
	for i in range(420):
		await physics_frame
		game.update_patrol(car,1.0/60.0,game.player.position)
		if car.lamps.size()==2 and car.lamps[1].emission_energy_multiplier>1: blinked = true
	expect(blinked,"Roof lights did not alternate")
	expect(car.global_position.distance_to(start)>19,"Patrol did not drive under its own steering along the road")
	if not car.driver_out:
		car.position = Vector3(-135.25,.10,-73)
		car.speed = 0
		car.steer_along(PackedVector3Array(),game.player.position)
		await ticks(2)
		game.update_patrol(car,1.0/60.0,game.player.position)
	expect(car.driver_out and car.crew.all(func(unit): return unit.riding_car==null),"Both officers did not get out near a suspect on foot")
	if not game.officers.is_empty():
		var officer: CharacterBody3D = game.officers[0]
		officer.receive_weapon_hit(200,Vector3.FORWARD)
		officer.walk(4.0,Vector3.FORWARD)
		var count: int = game.officers.size()
		game.raise_wanted()
		expect(officer.defeated and officer.health==0 and game.officers.size()==count+2,"Escalation replaced the defeated officer, or failed to add the next two-person crew")
	car.apply_car_damage(200)
	expect(car.disabled and not car.siren.playing and not car.yelp.playing,"Disabled patrol did not turn off both siren modes")
	game.clear_wanted()
	await process_frame

func verify_dispatch_audio() -> void:
	var dispatch = game.police_audio
	dispatch.update(1,0,.18)
	expect(dispatch.last_call=="respond" and dispatch.stream is AudioStreamWAV,"The initial response did not play a voice recording")
	dispatch.stop()
	dispatch.update(3,0,5.0)
	expect(dispatch.last_call=="backup","Raising the wanted level did not queue the backup call")
	dispatch.stop()
	dispatch.update(3,2.6,5.0)
	expect(dispatch.last_call=="search","Losing sight did not queue the search call")
	dispatch.stop()
	dispatch.update(3,0,5.0)
	expect(dispatch.last_call=="contact","Seeing the driver again did not queue the contact call")
	dispatch.update(0,0,.26)
	expect(dispatch.last_call=="clear","Ending the pursuit did not play the closing call")
	dispatch.stop()

func test_wall(at: Vector3,size: Vector3) -> StaticBody3D:
	var wall = StaticBody3D.new()
	wall.position = at
	var shape = BoxShape3D.new(); shape.size = size
	var collider = CollisionShape3D.new(); collider.shape = shape
	wall.add_child(collider); game.add_child(wall)
	return wall

func verify_police_shots() -> void:
	game.player.stand_at(Vector3(-185,.20,-53))
	game.player.heal()
	var officer = game.make_resident(Vector3(-185,.18,-63),true,0)
	await ticks(2)
	officer.ready_in = 0.0
	for i in range(25):
		await physics_frame
		officer.aim_and_fire(1.0/60.0,game.player.position+Vector3.UP*.99,true)
	expect(game.player.health==100 and officer.aim_time>0,"Officer shot before the telegraphed wind-up")
	for i in range(23):
		await physics_frame
		officer.aim_and_fire(1.0/60.0,game.player.position+Vector3.UP*.99,true)
	expect(game.player.health==88 and not game.player.dazed==0,"Police pistol did not cause exactly one nonfatal hit")
	var wall = test_wall(Vector3(-185,1.12,-58),Vector3(2.6,2.6,.45))
	await ticks(2)
	officer.ready_in = 0.0
	for i in range(50):
		await physics_frame
		officer.aim_and_fire(1.0/60.0,game.player.position+Vector3.UP*.99,true)
	expect(game.player.health==88,"Solid cover did not stop police bullets")
	wall.queue_free()
	officer.queue_free()
	await process_frame

func verify_car_damage() -> void:
	game.player.stand_at(Vector3(-174,.20,-55))
	var wall = test_wall(Vector3(-184,1.10,-45),Vector3(4,2.1,.46))
	var car = Car.new()
	car.position = Vector3(-184,.22,-73)
	car.rotation.y = PI
	car.assemble(Node3D.new(),"sedan")
	game.add_child(car)
	for i in range(200):
		await physics_frame
		car.drive(1.0/60.0,1,0,false,false)
		if car.durability<Car.MAX_DURABILITY: break
	expect(car.durability<Car.MAX_DURABILITY and car.position.z<-47,"Crash did not reduce the car's condition or curb it against the wall")
	expect(Car.MAX_DURABILITY-car.durability<=27,"A single wall crash took too much car condition")
	car.set_condition(37)
	expect(car.damage.smoke!=null and car.damage.smoke.emitting,"Critically damaged car did not smoke")
	car.apply_car_damage(100)
	for i in range(50):
		await physics_frame
		car.drive(1.0/60.0,1,0,false,false)
	expect(car.durability==0 and car.disabled and absf(car.speed)<.1,"Car at zero condition still accelerates")
	car.queue_free()
	wall.queue_free()
	await process_frame
	game.services.move_parked(game.services.courier,Game.COURIER_CAR,PI)
	game.player.stand_at(Game.DEPOT)
	game.player.heal()
	var entry = game.nearby_car()
	game.enter_car(entry)
	if game.active_car==null:
		failures.append("Could not take control of the courier car")
		return
	var officer = game.make_resident(game.active_car.position+Vector3(-8,0,0),true,0)
	await ticks(2)
	var origin: Vector3 = game.active_car.position+Vector3(-5,1.05,0)
	game.on_officer_shot(officer,origin,game.active_car.position+Vector3.UP*.99)
	expect(game.active_car.durability==Car.MAX_DURABILITY-11 and game.player.health==100,"Police shot did not damage the occupied car instead of the player")
	game.park_current(false)
	await ticks(2)
	game.player.stand_at(Game.DEPOT)
	game.enter_car(entry)
	expect(game.active_car!=null and game.active_car.durability==Car.MAX_DURABILITY-11,"Car did not retain damage after leaving it")
	if game.active_car!=null:
		game.active_car.position = Game.HOME+Vector3(0,0,15)
		game.park_current(false)
		game.player.stand_at(Game.HOME)
		game.rest_at_home()
		expect(entry["durability"]==Car.MAX_DURABILITY,"Rest did not repair the car left outside the house")
	officer.queue_free()
	await process_frame

func verify_cash() -> void:
	game.loot_rng.seed = 8054
	var amounts: Dictionary = {}
	var hits = 0
	for i in range(200):
		var value: int = game.random_cash()
		if value>0:
			expect(value>=Game.CASH_MINIMUM and value<=Game.CASH_MAXIMUM,"Cash roll was outside the chosen range")
			hits += 1
			amounts[value] = true
	expect(hits>70 and hits<152 and amounts.size()>9,"Loot did not vary in both occurrence and value")
	for seed in range(100):
		game.loot_rng.seed = seed
		if game.random_cash()>0:
			game.loot_rng.seed = seed
			break
	game.player.stand_at(Vector3(37,.32,84))
	var actor = game.make_resident(Vector3(42,.28,84),false,0)
	await ticks(2)
	var before: int = game.cash_drops.size()
	actor.receive_weapon_hit(200,Vector3.FORWARD)
	actor.receive_weapon_hit(100,Vector3.FORWARD)
	expect(actor.defeated and game.cash_drops.size()==before+1,"Defeated character did not drop exactly one cash bundle")
	if game.cash_drops.size()>before:
		var bundle = game.cash_drops[-1]
		var value: int = bundle.value
		var prior_balance: int = game.wallet
		game.player.stand_at(bundle.position)
		game.update_cash_drops(.35)
		expect(game.wallet==prior_balance+value and game.cash_drops.size()==before,"Cash pickup did not credit the player's wallet")

func clear_test_crowd() -> void:
	for walker in game.civilians: walker.queue_free()
	game.civilians.clear()
	await process_frame
	await ticks(2)

func verify_density() -> void:
	var downtown = Vector3(-108,.32,-144)
	var outskirts = Vector3(-282,.32,132)
	expect(game.crowd_target(downtown)>game.crowd_target(outskirts)*2,"Central district does not request a substantially larger crowd")
	await clear_test_crowd()
	game.player.stand_at(downtown)
	game.next_civilian = 0
	game.refresh_crowd(.1)
	await ticks(2)
	game.refresh_crowd(1.1)
	var central: int = game.civilians.size()
	await clear_test_crowd()
	game.player.stand_at(outskirts)
	game.next_civilian = 0
	game.refresh_crowd(.1)
	await ticks(2)
	game.refresh_crowd(1.1)
	expect(central>=2 and game.civilians.size()==1,"Spawn cadence did not produce a faster crowd in the central district")
