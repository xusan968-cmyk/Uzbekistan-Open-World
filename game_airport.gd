extends "res://city_builder.gd"

const LightAirfield = preload("res://game_light_airfield.gd")
var light_airfield: Node3D

const Aircraft = preload("res://game_aircraft.gd")
const Travel = preload("res://game_intercity.gd")
const RUNWAY_LENGTH = 930.0
const RUNWAY_WIDTH = 42.0
const TURQUOISE = Color("157578")
const OCEAN_BLUE = Color("264f80")
const DURATION = 32.0
const ROUTES = [
	{"id":"ffc_demo","name":"Облёт Ферганы","scene":""},
	{"id":"msk","name":"Москва · Внуково","scene":Travel.MOSCOW,"destination":"moscow"},
	{"id":"tas","name":"Ташкент","scene":"res://destinations/tashkent.tscn"},
	{"id":"skd","name":"Самарканд","scene":"res://destinations/samarkand.tscn"},
	{"id":"pvg","name":"Шанхай · Пудун","scene":Travel.SHANGHAI,"destination":"shanghai"},
]
var game: Node3D
var planes: Array[Node3D] = []
var flight_time = -1.0
var route_index = 0
var flight_plane: Node3D
var flight_active: bool:
	get: return flight_time>=0

func install(world: Node3D) -> void:
	game = world
	palette.merge({"terminal_blue":"1d426b","terminal_band":"4c85a2","glass_airport":"21536d",
		"terminal_floor":"d8d1c1","airport_seat":"48759b","taxiway":"535c5d","runway":"333f46",
		"airfield_grass":"819e68","airfield_light":"aecfff","airport_arrow":"dfb655"})
	var runway_lights = mat("airfield_light")
	runway_lights.emission_enabled = true
	runway_lights.emission = Color("aecfff")
	runway_lights.emission_energy_multiplier = .58
	make_airfield()
	make_frontage()
	make_terminal()
	for i in range(2):
		var plane = Aircraft.new()
		plane.name = "A320_Gate%d" % (i+1)
		add_child(plane)
		plane.build(TURQUOISE if i==0 else OCEAN_BLUE)
		plane.global_position = Places.AIRPORT_TERMINAL+Vector3(-27+i*74,.13,56.5)
		plane.rotation.y = PI
		planes.append(plane)
		var stairs = plane.position+Vector3(5,0,12.6)
		boarding_stairs(stairs)
	flush()
	batches.clear()

	light_airfield = LightAirfield.new()
	light_airfield.name = "LightAircraft"
	add_child(light_airfield)
	var apron = Places.AIRPORT_APRON
	light_airfield.install(apron,PackedVector3Array([Places.LIGHT_AIRCRAFT,Places.LIGHT_AIRCRAFT+Vector3(-15,0,18)]),Places.AIRPORT_RUNWAY)
	light_airfield.guard_aircraft(Rect2(-334,526,42,38),Places.LIGHT_CHECKPOINT,Vector3(-353,.13,516),
		PackedVector3Array([Vector3(-304,.13,527),Vector3(-330,.13,524),Vector3(-324,.13,561)]))

func make_frontage() -> void:
	var access = Places.AIRPORT_ROAD
	solid(Vector3(-338,-.99,445),Vector3(998,1.98,293))
	# Meet the south side of the existing bypass at its finished driving height.
	bridge_ramp(access.x,15.4,300.8,318.0,.38,.10,"asphalt")
	solid_box(Vector3(access.x,.05,356.4),Vector3(15.4,.10,77.2),"asphalt")
	for z in range(320,390,10):
		box(Vector3(access.x,.109,z),Vector3(.16,.014,4.5),"lane")
	for side in [-1.0,1.0]:
		solid_box(Vector3(access.x+side*9.05,.092,354.7),Vector3(2.7,.18,73.0),"paving")
		for z in [325.0,351.0,377.0]:
			lamp(Vector3(access.x+side*10.2,.18,z),side*PI*.5)
		var green = Vector3(access.x+side*24.5,.10,363)
		box(green,Vector3(19,.20,39),"airfield_grass")
		for j in range(4):
			school_pine(green+Vector3(side*4,0,-15+j*9),1.0+.12*(j%2))
	var terminal = Places.AIRPORT_TERMINAL
	solid_box(terminal+Vector3(0,.06,-38.2),Vector3(89,.12,13.2),"asphalt")
	solid_box(terminal+Vector3(0,.075,-26.5),Vector3(83,.15,12.0),"paving")
	for side in [-1.0,1.0]:
		var parking = terminal+Vector3(side*27,.061,-55.8)
		solid_box(parking,Vector3(32,.122,21.5),"asphalt")
		for row in [-1.0,1.0]:
			for stall in range(9):
				var div = parking+Vector3(-12.8+3.2*stall,.07,row*7.1)
				box(div,Vector3(.12,.014,5.5),"lane")
		for x in [10.5,18.5,28.5,36.5]:
			var plot = terminal+Vector3(side*x,.17,-28.0)
			box(plot,Vector3(4.4,.19,2.9),"soil")
			school_pine(plot+Vector3(0,.10,0),.68)
			for i in range(5):
				sphere(plot+Vector3(-1.5+i*.75,.22,-.93),Vector3(.44,.29,.44),"yellow")
		bench(terminal+Vector3(side*13,.16,-23.7),PI)
		lamp(terminal+Vector3(side*32,.15,-28.2),PI)
	traffic_sign(Vector3(access.x-11.4,0,306.8),"AEROPORT  ↑")

func traffic_sign(at: Vector3,title: String) -> void:
	cylinder(at+Vector3.UP*1.45,.08,2.9,"metal",8)
	box(at+Vector3.UP*2.88,Vector3(4.4,.85,.14),"terminal_blue")
	sign_text(title,at+Vector3(0,2.88,-.078),4.2,Color("f4f3e5"),PI)

func make_terminal() -> void:
	origin = Places.AIRPORT_TERMINAL
	solid_box(Vector3(0,0,0),Vector3(76,.78,32),"stone")
	box(Vector3(0,.403,0),Vector3(75.5,.03,31.7),"terminal_floor")
	solid_box(Vector3(0,7.85,.1),Vector3(77,1.25,33.6),"white")
	box(Vector3(0,7.39,-16.82),Vector3(77,.68,.24),"terminal_blue")
	box(Vector3(0,8.47,.1),Vector3(76.8,.18,33.1),"terminal_band")
	solid_box(Vector3(0,3.9,15.78),Vector3(76,7.0,.42),"ivory")
	for side in [-1.0,1.0]:
		solid_box(Vector3(side*37.82,3.91,0),Vector3(.38,7.04,31.6),"ivory")
		solid_box(Vector3(side*20.25,3.92,-15.88),Vector3(35.5,7.04,.28),"glass_airport")
		box(Vector3(side*20,.71,-16.09),Vector3(35.9,.64,.44),"stone")
		box(Vector3(side*37.25,3.92,-16.13),Vector3(1.48,7.04,.62),"white")
		for section in range(13):
			box(Vector3(side*(2.74+section*2.75),3.85,-16.055),Vector3(.095,6.38,.10),"terminal_blue")
		for level in [2.28,4.07,5.84]:
			box(Vector3(side*20.25,level,-16.055),Vector3(35.48,.085,.11),"terminal_blue")
	for x in [-2.65,2.65]:
		box(Vector3(x,2.13,-16.12),Vector3(.13,3.47,.18),"metal")
	box(Vector3(0,4.20,-16.08),Vector3(5.15,1.2,.14),"glass_airport")
	box(Vector3(0,3.66,-16.12),Vector3(5.31,.14,.16),"terminal_blue")
	box(Vector3(0,6.16,-16.04),Vector3(5.31,2.64,.28),"glass_airport")
	for stage in range(3):
		var height = .21+stage*.065
		solid_box(Vector3(0,height*.5,-19.20+stage*.51),Vector3(18.5,height,2.9-stage*.63),"stone")
	bridge_ramp(7.8,2.5,-21.5,-15.78,.15,.39,"stone")
	bridge_ramp(-7.8,2.5,-21.5,-15.78,.15,.39,"stone")
	terminal_canopy()
	sign_text("FARG‘ONA XALQARO AEROPORTI",Vector3(0,9.12,-16.95),31,Color("244774"),PI)
	sign_text("KIRISH  /  ВХОД",Vector3(0,3.83,-16.20),4.25,Color("e5f2ea"),PI)
	terminal_hall()
	origin = Vector3.ZERO

func terminal_canopy() -> void:
	var curve = SurfaceTool.new()
	curve.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in range(16):
		var ax = -19.0+index*2.375
		var bx = ax+2.375
		var az = -17.7-5.7*sqrt(maxf(0,1.0-pow(ax/19.0,2)))
		var bz = -17.7-5.7*sqrt(maxf(0,1.0-pow(bx/19.0,2)))
		var at = Vector3(ax,6.64,az)
		var bt = Vector3(bx,6.64,bz)
		var ba = Vector3(ax,6.64,-15.78)
		var bb = Vector3(bx,6.64,-15.78)
		for vertex in [ba,at,bb,at,bt,bb]:
			curve.add_vertex(vertex)
		beam(at,bt,.20,.39,"terminal_blue")
	for x in [-16.,-11.,-5.5,5.5,11.,16.]:
		var z = -16.7-5.0*sqrt(maxf(0,1.0-pow(x/19.0,2)))
		cylinder(Vector3(x,3.38,z),.23,6.55,"white")
		solid(Vector3(x,3.38,z),Vector3(.45,6.55,.45))
		cylinder(Vector3(x,.21,z),.36,.32,"stone")
	curve.generate_normals()
	var canopy = MeshInstance3D.new()
	canopy.mesh = curve.commit()
	var finish = mat("white").duplicate() as StandardMaterial3D
	finish.cull_mode = BaseMaterial3D.CULL_DISABLED
	canopy.material_override = finish
	canopy.position = origin
	add_child(canopy)

func terminal_hall() -> void:
	for x in [-24.,-9.,9.,24.]:
		for z in [-9.,1.,11.]:
			solid_box(Vector3(x,3.66,z),Vector3(.48,6.66,.53),"white")
			box(Vector3(x-.247,3.31,z),Vector3(.03,4.65,.29),"terminal_band")
	for x in [-17.,-7.,7.,17.]:
		for j in range(11):
			box(Vector3(x,7.16,-13+j*2.45),Vector3(.63,.045,.87),"airfield_light")
		var light = OmniLight3D.new()
		light.position = origin+Vector3(x,5.75,0)
		light.omni_range = 14
		light.light_color = Color("e4f3f7")
		light.light_energy = .88
		light.distance_fade_enabled = true
		light.distance_fade_begin = 33
		light.distance_fade_length = 17
		add_child(light)
	for line in range(3):
		for side in [-1.0,1.0]:
			var seat = Vector3(side*(12+line*6),.39,-3.4+side*1.20)
			seat_row(seat)
			seat_row(seat+Vector3(0,0,5.22))
	for x in [-12.9,-6.5,0.0,6.5,12.9]:
		solid_box(Vector3(x,.93,6.1),Vector3(3.6,1.08,1.16),"terminal_blue")
		box(Vector3(x,1.52,6.12),Vector3(3.74,.12,1.30),"white")
		box(Vector3(x-.88,1.78,6.3),Vector3(.56,.34,.13),"dark")
		box(Vector3(x,3.37,6.72),Vector3(3.22,.52,.16),"terminal_blue")
		sign_text("REGISTRATION",Vector3(x,3.39,6.63),2.98,Color("f5e0a9"),PI)
	box(Vector3(0,5.25,12.3),Vector3(21,2.21,.27),"terminal_blue")
	sign_text("JO‘NASH  /  ВЫЛЕТЫ",Vector3(0,5.78,12.15),16,Color("c0dcea"),PI)
	sign_text("FC  101       FARG‘ONA       A320       A1",Vector3(0,4.88,12.15),17,Color("edd390"),PI)
	sign_text("РЕЙСЫ",Vector3(0,2.16,5.35),2.2,Color("f6dec9"),PI)

func seat_row(at: Vector3) -> void:
	for x in [-1.08,-.36,.36,1.08]:
		box(at+Vector3(x,.50,0),Vector3(.65,.11,.52),"airport_seat")
		box(at+Vector3(x,.79,.25),Vector3(.62,.52,.09),"airport_seat")
		box(at+Vector3(x,.38,0),Vector3(.17,.38,.19),"metal")

func make_airfield() -> void:
	var runway = Places.AIRPORT_RUNWAY
	solid_box(runway+Vector3(0,.060,0),Vector3(RUNWAY_LENGTH,.12,RUNWAY_WIDTH),"runway")
	for side in [-1.0,1.0]:
		var extent = RUNWAY_LENGTH*.5
		box(runway+Vector3(0,.127,side*19.5),Vector3(RUNWAY_LENGTH-14,.012,.22),"white")
		for i in range(29):
			var at = runway+Vector3(-448+i*32,.185,side*21.15)
			box(at,Vector3(.30,.15,.24),"airfield_light")
		for stripe in range(12):
			box(runway+Vector3(side*(extent-24),.128,-15.4+2.8*stripe),Vector3(21,.014,.89),"white")
		for z in [-12.,12.]:
			box(runway+Vector3(side*(extent-55),.128,z),Vector3(14,.014,1.45),"white")
	for i in range(29):
		box(runway+Vector3(-420+i*30,.127,0),Vector3(16,.014,.26),"white")
	var apron = Places.AIRPORT_APRON
	solid_box(apron+Vector3(0,.055,0),Vector3(192,.11,63),"taxiway")
	solid_box(Vector3(-340,.051,514),Vector3(34,.102,53),"taxiway")
	for gate in [-27.,47.]:
		var x = Places.AIRPORT_TERMINAL.x+gate
		box(Vector3(x,.117,482),Vector3(.23,.011,38),"airport_arrow")
		box(Vector3(x,.117,462),Vector3(9.4,.011,.23),"airport_arrow")
		for side in [-1.0,1.0]:
			box(Vector3(x+side*23.0,.117,482),Vector3(.12,.011,44),"white")
	for x in [-308.,-123.]:
		lamp(Vector3(x,.13,475))
	var tower = Places.AIRPORT_TERMINAL+Vector3(-59,0,15.6)
	solid_box(tower+Vector3(0,6,0),Vector3(5.5,12.0,5.5),"ivory")
	box(tower+Vector3(0,13.14,0),Vector3(8.6,2.84,8.0),"glass_airport")
	box(tower+Vector3(0,14.71,0),Vector3(9,.43,8.4),"terminal_blue")
	cylinder(tower+Vector3(1.4,16.2,0),.12,2.74,"metal",8)

func boarding_stairs(at: Vector3) -> void:
	for i in range(9):
		var height = .24*(i+1)
		box(at+Vector3(-i*.32,height*.5,0),Vector3(.33,height,2.02),"metal")
	for side in [-1.0,1.0]:
		beam(at+Vector3(.12,.95,side),at+Vector3(-2.66,3.10,side),.09,.12,"white")
	box(at+Vector3(-3.0,2.19,0),Vector3(1.00,.20,2.12),"white")

func at_counter() -> bool:
	return game.player.active and game.near_service(Places.AIRPORT_COUNTER,4.4)

func route_available(index: int) -> bool:
	return index==0 or ResourceLoader.exists(ROUTES[index]["scene"],"PackedScene")

func departures() -> PackedStringArray:
	var rows = PackedStringArray()
	for i in range(ROUTES.size()):
		rows.append("%d   %s   ·   %s" % [i+1,ROUTES[i]["name"],"Посадка" if route_available(i) else "Скоро"])
	return rows

func begin_flight(index: int) -> void:
	var lan = get_node_or_null("/root/FfcLan")
	if lan!=null and lan.is_room() and index>0:
		game.show_notice("Город комнаты выбирается в меню игры по Wi-Fi")
		return
	if flight_active or game.menu_kind!="airport" or game.wanted>0 or not at_counter(): return
	if index<0 or index>=ROUTES.size(): return
	if not route_available(index):
		game.show_notice("Этот рейс откроется позже")
		return
	route_index = index
	game.set_shop_menu("")
	game.weapons.release_trigger()
	game.weapons.mount.hide()
	game.player.set_seated(true)
	game.radio.sync(false)
	game.hud.minimap.hide()
	flight_plane = planes[0]
	flight_time = 0.0
	advance_flight(0.0)

func advance_flight(delta: float) -> void:
	flight_time += delta
	if flight_time>=(22.5 if route_index>0 else DURATION):
		complete_flight()
		return
	var runway_z = Places.AIRPORT_RUNWAY.z
	var point: Vector3
	var direction: Vector3
	var phase: String
	var frame_clock: float
	var phase_time: float
	var view_offset: Vector3
	if flight_time<11.0:
		phase_time = 11.0
		frame_clock = flight_time
		var t = frame_clock/phase_time
		point = Vector3(-735+735*pow(t,1.5),.13+90*pow(maxf(0,(t-.63)/.37),1.45),runway_z)
		direction = Vector3(1,lerpf(0,.20,smoothstep(.56,.85,t)),0)
		phase = "Взлёт · Airbus A320"
		view_offset = Vector3(-29,10,39)
	elif flight_time<22.5:
		phase_time = 11.5
		frame_clock = flight_time-11.0
		var t = frame_clock/phase_time
		point = Vector3(187,146,332).lerp(Vector3(-338,225,-195),t)
		direction = Vector3(-.70,.10,-.65)
		phase = ROUTES[route_index]["name"]+" · В полёте"
		view_offset = Vector3(35,9,-29)
	else:
		phase_time = 9.5
		frame_clock = flight_time-22.5
		var t = frame_clock/phase_time
		point = Vector3(-946+539*(1-pow(1-t,1.7)),.13+52*pow(maxf(0,1-t/.56),1.44),runway_z)
		direction = Vector3(1,-.105*(1.0-smoothstep(.30,.63,t)),0)
		phase = "Посадка · Фергана"
		view_offset = Vector3(-26,9,-39)
	flight_plane.global_position = point
	flight_plane.global_basis = Basis.looking_at(direction.normalized())
	var camera: Camera3D = game.city.camera
	camera.global_position = point+view_offset
	camera.look_at(point+Vector3.UP*3.2)
	camera.fov = 54.0
	var fade = maxf(1.0-smoothstep(0,.62,frame_clock),smoothstep(phase_time-.52,phase_time,frame_clock))
	game.hud.sleep_fade.show()
	game.hud.sleep_fade.modulate.a = fade
	game.hud.interaction.text = phase
	game.hud.controls.text = ""
	game.hud.toast.text = ""

func complete_flight() -> void:
	flight_time = -1.0
	flight_plane.global_position = Places.AIRPORT_TERMINAL+Vector3(-27,.13,56.5)
	flight_plane.rotation = Vector3(0,PI,0)
	game.player.stand_at(Places.AIRPORT_COUNTER+Vector3(2.0,0,-4.1))
	game.yaw = PI
	game.pitch = -.19
	game.city.camera.fov = game.NORMAL_FOV
	game.hud.sleep_fade.hide()
	game.hud.sleep_fade.modulate.a = 1.0
	game.hud.minimap.show()
	game.update_follow_camera()
	game.show_notice("Ты в аэропорту Ферганы")
	game.update_hud()
	if route_index>0:
		game.save_progress()
		var route: Dictionary = ROUTES[route_index]
		var destination: String = route.get("destination","")
		var changed: Error
		if destination.is_empty():
			changed = get_tree().change_scene_to_file(route["scene"])
		else:
			changed = Travel.travel(get_tree(),route["scene"],destination,game.persistence_enabled,game.city.phase_seconds)
		if changed!=OK: game.show_notice("Аэропорт назначения недоступен")

