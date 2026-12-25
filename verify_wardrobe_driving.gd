extends SceneTree

const Game = preload("res://game.gd")
const Places = preload("res://game_locations.gd")
const Wardrobe = preload("res://game_wardrobe.gd")
const Car = preload("res://game_car.gd")
const Resident = preload("res://game_npc.gd")
const ParkedHull = preload("res://game_parked_hull.gd")
var failures: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)

func key(code: Key) -> void:
	var event = InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	root.push_input(event,true)

func run() -> void:
	var game = load("res://game.tscn").instantiate()
	game.persistence_enabled = false
	root.add_child(game)
	game.set_physics_process(false)
	game.city.set_process(false)
	await physics_frame
	await physics_frame
	wardrobe(game)
	await garage(game)
	game.queue_free()
	await physics_frame
	await driving_and_pedestrians()
	for failure in failures:
		printerr(failure)
	if failures.is_empty():
		print("WARDROBE_DRIVING_OK: clothing pages, purchases, pictures, dresses, hands, garage, drift, and two-way pedestrian detours")
	quit(int(not failures.is_empty()))

func wardrobe(game: Node3D) -> void:
	game.player.stand_at(Game.WARDROBE)
	key(KEY_F)
	var regular_top: Mesh = game.player.avatar.tops[0].mesh
	key(KEY_DOWN)
	expect(game.clothes_page==1 and game.hud.wardrobe_cards[1]["picture"].texture!=null,"The second wardrobe page has no pictures")
	key(KEY_6)
	key(KEY_LEFT)
	expect(game.clothes_category==Wardrobe.DRESS,"The female wardrobe has no dress category")
	key(KEY_ESCAPE)
	game.wallet = 600
	game.player.stand_at(Game.STORE)
	key(KEY_F)
	key(KEY_DOWN)
	key(KEY_3)
	expect(game.clothes_owned[Wardrobe.TOP].has(5) and game.wallet==475,"Buying a suit from page two failed")
	key(KEY_LEFT)
	key(KEY_4)
	expect(game.clothes_owned[Wardrobe.DRESS].has(2) and game.wallet==380,"Buying a dress failed")
	key(KEY_ESCAPE)
	game.player.stand_at(Game.WARDROBE)
	key(KEY_F)
	key(KEY_DOWN)
	key(KEY_2)
	var avatar = game.player.avatar
	expect(avatar.tops[0].mesh!=regular_top and avatar.sleeves.size()==2 and avatar.sleeves[0].visible,"The suit used the old shirt or lacked long sleeves")
	key(KEY_LEFT)
	key(KEY_3)
	expect(avatar.skirt!=null and avatar.skirt.visible and not avatar.trousers_parts[0].visible,"The dress did not replace the trousers")
	expect(game.hud.wardrobe_cards[3]["picture"].texture!=null,"A dress image is missing")
	var hand = avatar.elbows[0].get_node("Hand") as MeshInstance3D
	expect(hand.mesh.get_aabb().size.y>.132 and is_equal_approx(hand.position.y,-.20),"The hand did not grow around its original wrist joint")
	key(KEY_RIGHT)
	key(KEY_1)
	expect(game.clothes_worn[Wardrobe.DRESS]==0 and not avatar.skirt.visible and avatar.trousers_parts[0].visible,"Choosing separate clothing did not take off the dress")
	key(KEY_ESCAPE)

func garage(game: Node3D) -> void:
	game.services.move_parked(game.services.courier,Game.Services.GARAGE_SPARE,PI)
	var car = Car.new()
	car.assemble(Node3D.new(),"sedan")
	var entrance = Places.HOME_GARAGE+Vector3(0,.10,10.1)
	car.position = entrance
	game.add_child(car)
	await physics_frame
	for i in range(165):
		await physics_frame
		car.drive(1.0/60.0,.36,0,false,false,true)
		if car.global_position.z<Places.HOME_GARAGE.z+2.5:
			break
	expect(car.global_position.z<Places.HOME_GARAGE.z+2.5 and car.durability==Car.MAX_DURABILITY,"The garage entrance blocked or damaged an entering car at %s (health %d)" % [car.global_position,car.durability])
	car.queue_free()

func driving_and_pedestrians() -> void:
	var floor_body = StaticBody3D.new()
	var floor_shape = CollisionShape3D.new()
	floor_shape.shape = BoxShape3D.new()
	floor_shape.shape.size = Vector3(100,1,100)
	floor_body.position.y = -.5
	floor_body.add_child(floor_shape)
	root.add_child(floor_body)
	var car = Car.new()
	car.assemble(Node3D.new(),"sports")
	car.position = Vector3(-20,.06,28)
	root.add_child(car)
	await physics_frame
	car.speed = 15
	for i in range(28):
		await physics_frame
		car.drive(1.0/60.0,1.0,.90,true,false,true)
	expect(car.drifting and absf(car.lateral_speed)>2.4 and car.speed>11,"Handbrake with steering failed to initiate a controlled slide")
	for i in range(30):
		await physics_frame
		car.drive(1.0/60.0,.2,0,false,false,true)
	expect(not car.drifting and absf(car.lateral_speed)<.25,"The tyres failed to regain grip")
	car.queue_free()

	var parked = ParkedHull.new()
	var shape = CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(2,1.8,4.8)
	parked.position.y = .90
	parked.add_child(shape)
	parked.configure({})
	root.add_child(parked)
	var first = pedestrian(Vector3(0,.04,6.0),0)
	var second = pedestrian(Vector3(0,.04,-6.0),1)
	first.follow(PackedVector3Array([Vector3(0,.06,0),Vector3(0,.06,-8)]))
	second.follow(PackedVector3Array([Vector3(0,.06,0),Vector3(0,.06,8)]))
	var sidestep = 0.0
	for i in range(720):
		await physics_frame
		first.follow_route(1.0/60.0)
		second.follow_route(1.0/60.0)
		sidestep = maxf(sidestep,absf(first.global_position.x))
		if first.global_position.z< -7.15 and second.global_position.z>7.15:
			break
	expect(sidestep>1.29 and first.global_position.z< -7.15 and second.global_position.z>7.15,"Pedestrians did not go around the parked car and continue in both directions")

func pedestrian(at: Vector3, style: int) -> CharacterBody3D:
	var person = Resident.new()
	person.position = at
	person.assemble(Color.WHITE,Color("b07f65"),false,style,style==1)
	root.add_child(person)
	return person
