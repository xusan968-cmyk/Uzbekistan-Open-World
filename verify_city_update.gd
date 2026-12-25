extends SceneTree

const Game = preload("res://game.gd")
const Car = preload("res://game_car.gd")
const Places = preload("res://game_locations.gd")
var game: Node3D
var errors: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func check(what: bool,message: String) -> void:
	if not what:
		errors.append(message)

func key(code: Key) -> void:
	var event = InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	root.push_input(event,true)

func run() -> void:
	game = load("res://game.tscn").instantiate()
	game.persistence_enabled = false
	root.add_child(game)
	game.set_physics_process(false)
	await physics_frame
	await physics_frame
	for tower in game.office_towers:
		await inspect_office(tower)
	await inspect_school()
	await inspect_arts_park()
	await inspect_horizon_parking()
	await cross_curb()
	await cross_bridges()
	inspect_scope()
	for failure in errors:
		printerr(failure)
	if errors.is_empty():
		print("CITY_UPDATE_OK: relocated school campus, raised flag, Horizon parking, offices and lifts, curb crossing, bridges, and scope")
	quit(0 if errors.is_empty() else 1)

func inspect_office(tower: Node3D) -> void:
	var lobby_start = tower.to_global(Vector3(0,.035,tower.entrance_side*11.2))
	game.player.stand_at(lobby_start)
	for i in range(100):
		await physics_frame
		game.player.move_player(1.0/60.0,Vector3(0,0,-tower.entrance_side),false,false)
	check(absf(tower.to_local(game.player.global_position).z)<8.5,"Street entrance was physically blocked")
	game.player.stand_at(tower.landing(0))
	key(KEY_F)
	check(game.menu_kind=="lift","Lift did not open at lobby panel")
	key(KEY_HOME)
	for n in range(4):
		key(KEY_UP)
	key(KEY_ENTER)
	check(game.lift_duration>0 and not game.player.active,"The lift did not start travelling")
	game.advance_lift(7)
	check(game.player.active and game.player.global_position.distance_to(tower.landing(4))<.2,"Lift did not stop on the selected office floor")
	for i in range(tower.roof_index()+1):
		var landing: Vector3 = tower.landing(i)
		var floor: Dictionary = game.ray(landing+Vector3.UP*.3,landing-Vector3.UP*.3)
		check(not floor.is_empty(),"Missing floor collider at level %d" % (i+1))
	var from = tower.to_global(Vector3(0,4*Game.OfficeTower.FLOOR_HEIGHT+1.65,5.5))
	var outward = tower.to_global(Vector3(0,4*Game.OfficeTower.FLOOR_HEIGHT+1.65,10.5))
	check(not game.ray(from,outward).is_empty(),"An office window had no barrier")
	key(KEY_F)
	key(KEY_END)
	key(KEY_ENTER)
	game.advance_lift(7)
	check(game.player.global_position.distance_to(tower.landing(tower.roof_index()))<.2,"Roof was not a valid lift stop")
	key(KEY_F)
	key(KEY_HOME)
	key(KEY_ENTER)
	game.advance_lift(7)
	check(game.player.global_position.distance_to(tower.landing(0))<.2,"Could not return to the street by lift")

func inspect_school() -> void:
	var school: Dictionary = Places.find("school_13")
	var gate = Places.SCHOOL_13_GATE
	var building = game.city.map_data["buildings"].filter(func(entry): return entry["style"]=="school_13")
	check(building.size()==1 and int(building[0]["height"]/3.5)==3,"The named school did not have exactly three floors")
	check(Places.SCHOOL_13_SITE.distance_to(Vector3(148,0,-213.8))>100,"The school stayed on its previous plot")
	for annex in [["school_13_left",Places.SCHOOL_13_LEFT,2],["school_13_right",Places.SCHOOL_13_RIGHT,3]]:
		var wing = game.city.map_data["buildings"].filter(func(entry): return entry["style"]==annex[0])
		check(wing.size()==1 and int(wing[0]["height"]/3.5)==annex[2],"A school annex was missing or had the wrong floor count")
		if not wing.is_empty():
			var location = Vector3(wing[0]["position"][0],wing[0]["position"][1],wing[0]["position"][2])
			check(location.distance_to(annex[1])<.01 and location.z<Places.SCHOOL_13_SITE.z,"The annex was not behind the main building on the required side")
			if annex[2]==2:
				var rear_wall = location.z-wing[0]["depth"]*.5
				var rear_fence = Places.SCHOOL_13_CAMPUS.z+Places.SCHOOL_13_FENCE_BACK
				check(rear_wall-rear_fence>0 and rear_wall-rear_fence<1,"Building 2 did not extend to the rear fence")
			elif not building.is_empty():
				var main: Dictionary = building[0]
				var right: Dictionary = wing[0]
				check(main["width"]>=right["depth"] and main["width"]*main["depth"]>=right["width"]*right["depth"] and main["height"]>=right["height"],"The main school building was smaller than Building 3")
	check(school.get("name")==Places.SCHOOL_13_NAME and Game.JOBS[1][1]==Places.SCHOOL_13_ENTRY,"School No. 13 did not become the named delivery destination")
	var signs = game.city.find_children("*","Label3D",true,false)
	check(signs.any(func(sign): return sign.text==Places.SCHOOL_13_NAME.to_upper()),"The facade had no School No. 13 sign")
	check(signs.any(func(sign): return sign.text=="КОРПУС 2") and signs.any(func(sign): return sign.text=="КОРПУС 3"),"The two annexes did not show their assigned numbers")
	var gym = game.city.map_data["buildings"].filter(func(entry): return entry["style"]=="school_13_gym")
	check(gym.size()==1 and gym[0]["position"][2]<Places.SCHOOL_13_LEFT.z,"The gym was not beyond both annexes")
	var gym_door = Places.SCHOOL_13_GYM+Vector3(0,1.2,5.20)
	check(game.ray(gym_door+Vector3.BACK,gym_door+Vector3.FORWARD).is_empty(),"The gym entrance was blocked")
	var gym_floor = game.ray(Places.SCHOOL_13_GYM+Vector3.UP,Places.SCHOOL_13_GYM+Vector3.DOWN)
	check(not gym_floor.is_empty() and absf(gym_floor["position"].y-.18)<.04,"The gym did not have a solid floor")
	check(signs.any(func(sign): return sign.text=="ЗАЛ МИНИ-ФУТБОЛА"),"The gym was not converted to indoor football")
	var canteen = game.city.map_data["buildings"].filter(func(entry): return entry["style"]=="school_13_canteen")
	check(canteen.size()==1 and canteen[0]["position"][2]<Places.SCHOOL_13_SITE.z and signs.any(func(sign): return sign.text=="СТОЛОВАЯ"),"The canteen was missing or not behind the main block")
	if not canteen.is_empty():
		var shared_wall = Places.SCHOOL_13_SITE.z-Places.SCHOOL_13_MAIN_SIZE.z*.5
		check(absf(canteen[0]["position"][2]+canteen[0]["depth"]*.5-shared_wall)<.01,"The canteen was detached from the main school")
	var canteen_rear = Places.SCHOOL_13_CANTEEN+Vector3(0,1.2,-Places.SCHOOL_13_CANTEEN_DEPTH*.5)
	check(not game.ray(canteen_rear+Vector3.BACK,canteen_rear+Vector3.FORWARD).is_empty(),"The canteen could still be entered from outside")
	var old_entry = Vector3(Places.SCHOOL_13_SITE.x,1.2,Places.SCHOOL_13_ENTRY.z)
	check(not game.ray(old_entry,old_entry+Vector3.FORWARD*3.6).is_empty(),"The former entrance in the center of the main facade was not closed")
	var old_gate = Vector3(Places.SCHOOL_13_SITE.x,1.2,gate.z)
	check(not game.ray(old_gate+Vector3.BACK,old_gate+Vector3.FORWARD).is_empty(),"The former gap in the school fence was not closed")
	await walk_to_canteen()
	var court = Places.SCHOOL_13_VOLLEYBALL
	check(Vector2(court.x-Places.SCHOOL_13_CAMPUS.x,court.z-Places.SCHOOL_13_CAMPUS.z).length()<9.0,"The volleyball court was still outside the center of the campus")
	check(not game.ray(court+Vector3(-1,2,0),court+Vector3(1,2,0)).is_empty(),"The outdoor court had no volleyball net")
	var pad_edge = court+Vector3(6.95,0,0)
	var outside = court+Vector3(7.7,0,0)
	var on_court = game.ray(pad_edge+Vector3.UP,pad_edge+Vector3.DOWN)
	var off_court = game.ray(outside+Vector3.UP,outside+Vector3.DOWN)
	check(not on_court.is_empty() and on_court["position"].y>.13 and not off_court.is_empty() and off_court["position"].y<.05,"The volleyball court did not have the smaller footprint")
	var front = Places.SCHOOL_13_SITE+Vector3(0,9.4,Places.SCHOOL_13_MAIN_SIZE.z*.5+.15)
	check(not game.ray(front+Vector3.BACK,front+Vector3.FORWARD).is_empty(),"The third storey did not have a solid facade")
	var rail = gate+Vector3(6,1.01,0)
	check(not game.ray(rail+Vector3.BACK,rail+Vector3.FORWARD).is_empty(),"The school fence did not block the front outside the gate")
	var rear = Places.SCHOOL_13_CAMPUS+Vector3(0,1.15,Places.SCHOOL_13_FENCE_BACK)
	check(not game.ray(rear+Vector3.BACK,rear+Vector3.FORWARD).is_empty(),"The back of the school did not have a fence")
	for side in [-1,1]:
		var edge = Places.SCHOOL_13_CAMPUS+Vector3(side*Places.SCHOOL_13_FENCE_HALF_WIDTH,1.15,0)
		check(not game.ray(edge+Vector3.RIGHT,edge+Vector3.LEFT).is_empty(),"A side of the schoolyard had no fence")
	var opening = gate+Vector3.UP*.9
	check(game.ray(opening+Vector3.BACK,opening+Vector3.FORWARD).is_empty(),"The gate was closed by an invisible collider")
	game.player.stand_at(Places.SCHOOL_13_SITE+Vector3(10,.1,22))
	var car = Car.new()
	car.assemble(Node3D.new(),"sedan")
	car.position = Vector3(gate.x,.10,Places.SCHOOL_13_ROAD_Z-4.0)
	game.add_child(car)
	await physics_frame
	var inside_gate = gate.z-3.0
	for i in range(270):
		await physics_frame
		car.drive(1.0/60.0,.53,0,false,false,true)
		if car.global_position.z<inside_gate:
			break
	check(car.global_position.z<inside_gate and car.durability==Car.MAX_DURABILITY,"The gate or the approach blocked a car arriving from the road at %s with %d durability" % [car.global_position,car.durability])
	car.queue_free()

func walk_to_canteen() -> void:
	game.player.stand_at(Places.SCHOOL_13_ENTRY)
	for i in range(160):
		await physics_frame
		game.player.move_player(1.0/60.0,Vector3.FORWARD,false,false)
		if game.player.global_position.z<Places.SCHOOL_13_SITE.z+.20:
			break
	check(game.player.global_position.z<Places.SCHOOL_13_SITE.z+2.0,"The new main entrance blocked the player at %s" % game.player.global_position)
	for i in range(185):
		await physics_frame
		game.player.move_player(1.0/60.0,Vector3.LEFT,false,false)
		if game.player.global_position.x<=Places.SCHOOL_13_CANTEEN.x+.08:
			break
	for i in range(190):
		await physics_frame
		game.player.move_player(1.0/60.0,Vector3.FORWARD,false,false)
		if game.player.global_position.z<Places.SCHOOL_13_CANTEEN.z+.35:
			break
	check(game.player.global_position.z<Places.SCHOOL_13_CANTEEN.z+.65,"The player could not walk from the school into the canteen at %s" % game.player.global_position)

func inspect_arts_park() -> void:
	var park = Places.find("arts_park")
	check(park.get("position")==Places.ARTS_PARK and park.get("icon")=="flag","The park has no flag marker at its plaza")
	var flag = game.city.find_child("UzbekistanFlag",true,false) as MeshInstance3D
	check(is_instance_valid(flag),"The city scene had no flag cloth")
	if is_instance_valid(flag):
		var hoist = flag.global_position
		check(Vector2(hoist.x,hoist.z).distance_to(Vector2(Places.ARTS_PARK.x,Places.ARTS_PARK.z))<.1 and hoist.y>95,"The flag was not raised to the new height above the central plaza")
		var cloth = flag.mesh as PlaneMesh
		check(is_instance_valid(cloth) and cloth.size.is_equal_approx(Vector2(16.4,8.2)),"The flag dimensions were not doubled")
		check(flag.material_override is ShaderMaterial and flag.material_override.get_shader_parameter("pattern") is Texture2D,"The flag lost its patterned material")
	var buildings: Array = game.city.map_data["buildings"]
	check(buildings.any(func(entry): return entry["style"]=="arts_palace"),"The Palace of Arts did not appear in the city manifest")
	for seed_value in [803,804]:
		check(not buildings.any(func(entry): return entry["seed"]==seed_value),"A closed skyscraper remained in the skyline")
	var signs = game.city.find_children("*","Label3D",true,false)
	check(signs.any(func(sign): return sign.text=="ДВОРЕЦ ИСКУССТВ"),"The palace entrance had no sign")
	game.player.stand_at(Places.ARTS_PALACE_ENTRY)
	for i in range(105):
		await physics_frame
		game.player.move_player(1.0/60.0,Vector3.FORWARD,false,false)
	check(game.player.global_position.z<Places.ARTS_PALACE.z+6.0,"The player could not walk from the plaza into the palace")

func inspect_horizon_parking() -> void:
	var lot = Places.HORIZON_PARKING
	var cars: Array = game.city.map_data["parked_cars"]
	var spaces = cars.filter(func(entry): return absf(entry["position"][0]-lot.x)<16 and absf(entry["position"][2]-lot.z)<11)
	check(spaces.size()==5,"The Horizon parking lot was empty or the cars were misplaced")
	var surface = game.ray(lot+Vector3.UP,lot+Vector3.DOWN)
	check(not surface.is_empty() and absf(surface["position"].y-.138)<.035,"The parking lot had no physical surface")
	var car = Car.new()
	car.assemble(Node3D.new(),"sedan")
	car.position = Vector3(lot.x,.12,-260.0)
	car.rotation.y = PI
	game.add_child(car)
	await physics_frame
	for i in range(250):
		await physics_frame
		car.drive(1.0/60.0,.57,0,false,false,true)
		if car.global_position.z>lot.z-5.0:
			break
	check(car.global_position.z>lot.z-5.0 and car.durability==Car.MAX_DURABILITY,"A car could not drive onto the Horizon parking lot from the north street")
	car.queue_free()

func cross_curb() -> void:
	var car = Car.new()
	car.position = Vector3(-132,.12,-229)
	car.rotation.y = -PI/2
	car.assemble(Node3D.new(),"sedan")
	game.add_child(car)
	var highest = 0.0
	for i in range(152):
		await physics_frame
		car.drive(1.0/60.0,.61,0,false,false)
		highest = maxf(highest,car.position.y)
		if car.position.x>-121.6: break
	check(highest>.20 and car.position.x>-123.0 and car.durability==Car.MAX_DURABILITY,"Car could not drive onto a city curb without damage")
	car.queue_free()

func cross_bridges() -> void:
	for x in [36,120,176]:
		for direction in [-1,1]:
			var car = Car.new()
			car.position = Vector3(x+2.1,.11,176-direction*22.0)
			car.rotation.y = PI if direction>0 else 0.0
			car.assemble(Node3D.new(),"sedan")
			game.add_child(car)
			await physics_frame
			var crest = 0.0
			for tick in range(285):
				await physics_frame
				car.drive(1.0/60.0,.68,0,false,false,true)
				crest = maxf(crest,car.position.y)
				if (car.position.z-176)*direction>20.0:
					break
			check((car.position.z-176)*direction>20.0 and crest>.76 and car.durability==Car.MAX_DURABILITY,"Car failed to cross bridge x=%d in direction %d (pos %s, crest %.3f, damage %d)" % [x,direction,car.position,crest,Car.MAX_DURABILITY-car.durability])
			car.queue_free()
			await physics_frame

func inspect_scope() -> void:
	game.player.stand_at(Game.DEPOT)
	var normal: float = game.city.camera.fov
	game.weapons.select_slot(Game.Weapons.SNIPER_SLOT)
	game.update_aim_view(true,true,1.0)
	check(game.scope_active and game.hud.scope.visible and game.city.camera.fov<normal*.5,"Sniper view failed to display the scope and zoom")
	game.set_phone_open(true)
	check(not game.scope_active and not game.hud.scope.visible and is_equal_approx(game.city.camera.fov,normal),"Phone did not restore the standard camera")
	game.set_phone_open(false)
	game.weapons.select_slot(1)
	game.update_aim_view(true,true,1.0)
	check(not game.scope_active and is_equal_approx(game.city.camera.fov,normal),"A sidearm displayed the sniper scope")
