extends SceneTree

const Game = preload("res://game.gd")
const Places = preload("res://game_locations.gd")
const Car = preload("res://game_car.gd")
var checks: Array[String] = []
var game: Node3D
var view: Viewport

func _initialize() -> void:
	root.size = Vector2i(1280,800)
	run.call_deferred()

func expect(condition: bool, detail: String) -> void:
	if not condition: checks.append(detail)

func press(code: Key) -> void:
	var key = InputEventKey.new()
	key.physical_keycode = code; key.keycode = code; key.pressed = true
	view.push_input(key,true)

func click(control: Control, local_point: Vector2) -> void:
	var target = control.get_global_transform_with_canvas()*local_point
	var motion = InputEventMouseMotion.new()
	motion.position = target; motion.global_position = target
	view.push_input(motion,true)
	await process_frame
	var event = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	event.position = target
	event.global_position = event.position
	event.pressed = true
	view.push_input(event,true)
	await process_frame
	var released = event.duplicate()
	released.position = target; released.global_position = target
	released.button_mask = 0
	released.pressed = false
	view.push_input(released,true)
	await process_frame

func run() -> void:
	game = load("res://game.tscn").instantiate()
	game.persistence_enabled = false
	view = root
	if DisplayServer.get_name().to_lower()=="headless":
		var local_window = SubViewport.new()
		local_window.size = Vector2i(1280,800)
		local_window.own_world_3d = true
		root.add_child(local_window)
		view = local_window
	view.add_child(game)
	game.set_physics_process(false)
	await physics_frame
	await physics_frame
	await phone_flow()
	await transit_flow()
	await handset_animation()
	await destinations()
	for issue in checks: printerr(issue)
	if checks.is_empty(): print("PHONE_OK: ten browsable bus lines, map, stop list, live bus, GPS, reversible handset animation, home apps and city services")
	quit(0 if checks.is_empty() else 1)

func phone_flow() -> void:
	game.city.set_process(false)
	game.player.stand_at(Game.PICKUP)
	press(KEY_UP)
	await process_frame
	await process_frame
	var phone = game.hud.phone
	expect(game.phone_open and phone.visible and not game.city.viewport_input_enabled,"Up did not open the phone and stop world inputs")
	expect(phone.current_page=="home" and phone.home_time.text==game.city.clock_face(),"The phone did not open on a status-aware home screen")
	for frame in range(24): await process_frame
	press(KEY_F)
	expect(not game.carrying,"Interaction leaked through the phone")
	await click(phone.find_child("App_map",true,false),Vector2(40,28))
	expect(phone.current_page=="map","Tapping the map app did not open it")
	var garden = Places.find("garden")
	await click(phone.chart,phone.chart.spot(garden))
	expect(phone.selected_place=="garden" and phone.chart.selection_id=="garden","Map symbol was not selectable")
	var route = phone.find_child("RouteToPlace",true,false) as Button
	await click(route,route.size*.5)
	expect(not game.phone_open and game.city.viewport_input_enabled and game.waypoint_id=="garden","Routing button did not close the phone and select the location")
	expect(game.hud.minimap.goal==garden["position"] and game.hud.minimap.guide_id=="garden" and game.hud.minimap.route.size()>1,"Game mini-map did not receive the street route")
	press(KEY_F)
	expect(game.carrying,"Delivery could not be picked up while the custom route was active")
	press(KEY_UP)
	phone.show_page("jobs")
	expect(phone.job_title.text==game.job_data()[0] and phone.job_detail.text.contains("$150"),"Jobs app did not reflect the current courier task")
	press(KEY_ENTER)
	expect(game.waypoint_id.is_empty() and game.carrying and game.hud.minimap.goal==game.delivery_destination(),"Delivery route did not return without resetting the mission")
	game.on_phone_route("lookout")
	game.player.stand_at(Places.find("lookout")["position"])
	game.check_waypoint_arrival()
	expect(game.waypoint_id.is_empty() and str(game.get("notification")).contains("Ты у цели"),"Arrival did not clear the personal marker")
	press(KEY_UP)
	press(KEY_ESCAPE)
	expect(not game.phone_open,"Escape did not close the phone")
	game.set_spectator(true)
	press(KEY_UP)
	expect(not game.phone_open,"Phone opened in the free camera by mistake")
	game.set_spectator(false)
	game.carry_reset()
	await free_pin_and_weather()

func free_pin_and_weather() -> void:
	var phone = game.hud.phone
	game.set_phone_open(true)
	phone.clear_selection()
	game.set_waypoint({})
	phone.show_page("contacts")
	await process_frame
	await process_frame
	var taxi = phone.find_child("Call_taxi",true,false) as Button
	await click(taxi,taxi.size*.5)
	expect(game.phone_open and phone.current_page=="map" and game.services.called_car==null,"Calling without a pin did not open the destination picker: "+str(phone.current_page))
	var mark = Vector3(-130,.13,-76)
	await click(phone.chart,phone.chart.plot(mark))
	expect(phone.selected_place==Places.PIN_ID and phone.selected_point.distance_to(mark)<1.0,"Clicking an unlabelled spot did not create a free map pin")
	var route = phone.find_child("RouteToPlace",true,false) as Button
	await click(route,route.size*.5)
	expect(game.waypoint_id==Places.PIN_ID and game.hud.minimap.goal.distance_to(mark)<1.0,"The free pin did not become the GPS destination")
	game.set_phone_open(true)
	phone.show_page("weather")
	game.city.weather.covered = false
	var sun_before: float = game.city.sun.light_energy
	game.city.restore_weather(260.0)
	game.city.weather.advance(.016)
	game.update_hud()
	expect(game.city.weather.rain.emitting and phone.weather_now.text=="Дождь" and game.city.sun.light_energy<sun_before,"Rain failed to affect particles, lighting or forecast")
	expect(game.city.surface_finishes["asphalt"].get_shader_parameter("wetness")>.9,"Rain did not wet the road surface")
	game.city.restore_weather(384)
	game.city.weather.advance(.016)
	expect(not game.city.weather.rain.emitting and game.city.weather.wetness>.4,"The ground dried instantly when rain stopped")
	game.city.restore_weather(0)
	phone.clear_selection()
	game.set_waypoint({})
	game.set_phone_open(false)

func transit_flow() -> void:
	var phone = game.hud.phone
	game.set_phone_open(true)
	phone.show_page("home")
	for frame in range(24): await process_frame
	var app_button = phone.find_child("App_transit",true,false) as Button
	await click(app_button,app_button.size*.5)
	var app = phone.transit
	expect(phone.current_page=="transit" and app.catalogue.visible and app.rows.get_child_count()==10,"Transit app did not open its ten-line network")
	for number in range(1,11):
		var row = app.rows.get_node("TransitLine%02d" % number) as Button
		app.catalogue.ensure_control_visible(row)
		await process_frame
		await click(row,row.size*.5)
		var bus = game.public_transport.buses[number-1]
		expect(app.map.active_bus==bus and app.detail.visible and app.stop_list.item_count==bus.stops.size(),"A catalogue row did not open its actual bus")
		if app.map.active_bus!=bus: return
		for i in range(bus.stops.size()):
			expect(app.stop_list.get_item_text(i).ends_with(Places.BusRoutes.STOPS[bus.stops[i]][0]),"Wrong order on bus %d" % number)
			var leg: Curve3D = bus.legs[i]
			expect(app.map.paths[number].has(leg.get_point_position(floori(leg.point_count*.5))),"Transit map did not follow the driven street")
		var back = phone.find_child("PhoneBack",true,false) as Button
		await click(back,back.size*.5)
		expect(app.catalogue.visible,"Back did not return to the bus catalogue")
	var bus = game.public_transport.buses[4]
	var path: PackedVector3Array = app.map.paths[bus.number]
	await click(app.map,app.map.plot(path[2]))
	expect(app.detail.visible and app.map.active_bus!=null,"Tapping the network map did not open a bus route")
	if app.map.active_bus==null: return
	bus = app.map.active_bus
	var stop: int = bus.stops[-1]
	await click(app.map,app.map.plot(Places.BusRoutes.stop_position(stop)))
	expect(app.map.picked_stop==stop and app.stop_list.is_selected(bus.stops.size()-1),"Map stop did not select and scroll its list row")
	bus.place_at(1,0,7.0)
	game.update_hud()
	expect(app.service.text.contains(Places.BusRoutes.STOPS[bus.stop_id()][0]),"Live status did not match the bus at the stop")
	await click(app.gps,app.gps.size*.5)
	expect(not game.phone_open and game.waypoint_id=="bus_stop_%d" % stop and game.hud.minimap.goal.distance_to(Places.BusRoutes.stop_position(stop))<.1,"GPS did not lead to the selected shelter")
	game.set_waypoint({})

func handset_animation() -> void:
	var player = game.player
	var initial_profile: bool = player.avatar.feminine
	for female in [false,true]:
		player.set_body_profile(female)
		game.set_phone_open(true)
		var rest: Vector3 = player.avatar.to_local(player.avatar.right_hand.global_position)
		for frame in range(17):
			await physics_frame
			player.move_player(1.0/60,Vector3.ZERO,false,false)
		expect(player.handset.visible and player.phone_phase>.4 and player.phone_phase<.8,"Phone did not emerge during the reach")
		var rising: Vector3 = player.avatar.to_local(player.avatar.right_hand.global_position)
		for frame in range(22):
			await physics_frame
			player.move_player(1.0/60,Vector3.ZERO,false,false)
		var raised: Vector3 = player.avatar.to_local(player.avatar.right_hand.global_position)
		expect(raised.y>rest.y+.24 and raised.z>rest.z+.17 and raised.y>rising.y+.08,"Hand did not travel from hip to reading height")
		var eyes: Vector3 = player.avatar.to_global(Vector3(0,1.62,.055))
		expect((-player.handset.global_basis.z).dot((eyes-player.handset.global_position).normalized())>.8,"Handset screen points away from the face")
		game.set_phone_open(false)
		for frame in range(27):
			await physics_frame
			player.move_player(1.0/60,Vector3.ZERO,false,false)
		expect(player.phone_phase==0 and not player.handset.visible and not game.hud.phone.visible,"Stowing left a phone on screen or in the hand")
	player.set_body_profile(initial_profile)

func destinations() -> void:
	var ids = {}
	for place in Places.POINTS: ids[place["id"]] = true
	expect(ids.size()==Places.POINTS.size() and ids.has("north_offices") and ids.has("horizon_offices"),"The map did not include both offices as unique destinations")
	expect(ids.has("arts_park"),"The arts park was missing from the map")
	var garden_floor = game.ray(Vector3(78,1.2,-209),Vector3(78,-.4,-209))
	expect(not garden_floor.is_empty() and absf(garden_floor.position.y-.128)<.06,"The garden walkway had no physical floor")
	var deck_floor = game.ray(Vector3(253.6,1.2,208),Vector3(253.6,-.5,208))
	var rail = game.ray(Vector3(257,.98,208),Vector3(263,.98,208))
	expect(not deck_floor.is_empty() and absf(deck_floor.position.y-.38)<.07 and not rail.is_empty(),"The deck floor or the ocean railing is not solid")
	game.player.stand_at(Game.Places.HOME_START)
	game.enter_car(game.nearby_car())
	for frame in range(180):
		if not game.vehicle_access.active: break
		await physics_frame
		game.advance_vehicle_access(1.0/60.0)
	if game.active_car==null:
		checks.append("Missing vehicle for the garage checkout")
		return
	var car = game.active_car
	car.position = Vector3(-258,.18,134.5)
	car.rotation.y = 0
	car.velocity = Vector3.ZERO
	for i in range(175):
		await physics_frame
		car.drive(1.0/60.0,1,0,false,false)
		if car.position.z<123.9: break
	for i in range(54):
		await physics_frame
		car.drive(1.0/60.0,0,0,true,false)
	expect(game.inside_garage(car.position) and car.position.z<124.2,"The player could not actually drive through the garage entrance: "+str(car.position))
	game.wallet = 87
	car.set_condition(61)
	press(KEY_F)
	expect(car.durability==Car.MAX_DURABILITY and game.wallet==42,"Garage did not repair the car and debit exactly $45")
	press(KEY_F)
	expect(game.wallet==42,"Garage charged for an undamaged car")
	car.set_condition(30)
	press(KEY_F)
	expect(car.durability==30 and game.wallet==42,"Garage did not honor the insufficient funds check")
