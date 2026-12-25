extends "res://city_builder.gd"

const LightAirfield = preload("res://game_light_airfield.gd")
var light_airfield: Node3D

const Aircraft = preload("res://game_aircraft.gd")
const Geo = preload("res://game_moscow_geography.gd")
const CENTER = Geo.AIRPORT_CENTER
const SPAWN = CENTER+Vector3(-2.2,.23,24)
const PARKING = [
	["sedan",Vector3(-5.5,.087,30.6),PI],
	["muscle",Vector3(12.9,.087,30.6),PI],
	["sedan",Vector3(22.5,.087,30.6),PI],
	["pickup",Vector3(-16.27,.087,30.6),PI],
]
const COUNTER = CENTER+Vector3(4,.23,1.7)
const LIGHT_RUNWAY = CENTER+Vector3(-61,.10,-88)
const LIGHT_AIRCRAFT = CENTER+Vector3(24,.113,-89)
const LIGHT_CHECKPOINT = CENTER+Vector3(11,.115,-66)
const PARKED = CENTER+Vector3(0,.13,-51)
var plane: Node3D

func install() -> void:
	palette.merge({"vn_blue":"284864","vn_glass":"43667e","vn_aluminum":"d3dce0","vn_warm":"847b66",
		"vn_concrete":"a9b5ba","vn_pavement":"596773","vn_pillar":"dbe0df"})
	origin = CENTER
	solid_box(Vector3(0,.04,-49),Vector3(111,.09,49),"vn_pavement")
	box(Vector3(0,.091,-51),Vector3(.15,.012,33),"lane")
	for x in [-29.,29.]:
		box(Vector3(x,.091,-50),Vector3(.14,.012,43),"lane")
	solid_box(Vector3(0,.107,0),Vector3(69,.214,25),"vn_concrete")
	solid_box(Vector3(0,.085,18),Vector3(66,.17,14),"paving")
	solid_box(Vector3(0,6.28,-.35),Vector3(69,.75,25.7),"vn_aluminum")
	box(Vector3(0,5.92,12.61),Vector3(69,.59,.20),"vn_blue")
	solid_box(Vector3(0,3,-12.18),Vector3(68,5.68,.40),"vn_blue")
	for side in [-1.,1.]:
		solid_box(Vector3(side*33.73,3,0),Vector3(.37,5.68,24.1),"vn_pillar")
		solid_box(Vector3(side*18.42,3.32,12.18),Vector3(30.6,5.05,.39),"vn_glass")
		box(Vector3(side*18.42,.48,12.41),Vector3(30.85,.52,.31),"vn_concrete")
		for x in range(5,35,4):
			box(Vector3(side*x,3.02,12.41),Vector3(.13,5.22,.12),"vn_blue")
		for y in [2.23,4.16]:
			box(Vector3(side*18.42,y,12.41),Vector3(30.6,.10,.13),"vn_blue")
		cylinder(Vector3(side*6.85,2.64,16.3),.22,5.24,"vn_pillar")
		solid(Vector3(side*6.85,2.64,16.3),Vector3(.44,5.24,.44))
		for x in [13.5,22.5,30.5]:
			lamp(Vector3(side*x,.17,23.35),PI)
			bench(Vector3(side*x,.17,19.9))
		for row in range(7):
			var x = 11.5+3.18*row
			box(Vector3(side*x,.094,30.6),Vector3(.12,.013,5.4),"lane")
		for z in [-7.5,-1.0,5.4]:
			for station in range(4):
				var at = Vector3(side*(18+station*.85),.22,z)
				box(at+Vector3(0,.41,0),Vector3(.70,.10,.64),"vn_blue")
				box(at+Vector3(0,.70,-.28),Vector3(.70,.46,.11),"vn_glass")
	box(Vector3(0,5.33,14.98),Vector3(16.6,.41,6.1),"vn_aluminum")
	box(Vector3(0,5.41,18.06),Vector3(16.7,.37,.16),"vn_blue")
	box(Vector3(0,4.83,12.19),Vector3(6.4,1.43,.31),"vn_glass")
	box(Vector3(0,4.36,12.41),Vector3(6.5,.16,.17),"vn_blue")
	sign_text("ВНУКОВО",Vector3(0,7.42,12.53),19,Color("294565"))
	sign_text("ПРИЛЁТ  /  ARRIVALS",Vector3(0,3.99,12.46),7.8,Color("f2f4ed"))
	for x in [-8.3,-2.0,4.0,10.0]:
		solid_box(Vector3(x,.72,-.36),Vector3(3.6,1.05,1),"vn_blue")
		box(Vector3(x,1.28,-.36),Vector3(3.77,.13,1.25),"vn_aluminum")
		box(Vector3(x-.81,1.50,-.40),Vector3(.52,.33,.18),"dark")
	sign_text("РЕЙСЫ  /  DEPARTURES",Vector3(4,3.48,-.50),8.9,Color("dae9f2"))
	for x in [-25.,-14.,0.,14.,25.]:
		var light = OmniLight3D.new()
		light.position = CENTER+Vector3(x,5.03,-2)
		light.light_color = Color("e7f3ff")
		light.light_energy = .92
		light.omni_range = 13
		light.distance_fade_enabled = true
		light.distance_fade_begin = 29
		light.distance_fade_length = 17
		add_child(light)
		for z in [-9.,-4.,1.,6.]:
			box(Vector3(x,5.87,z),Vector3(1.25,.08,.62),"lamp")
	for x in [-7.1,-3.9]:
		box(Vector3(x,.094,30.6),Vector3(.12,.013,5.4),"lane")
	# Continuation of the terminal forecourt toward the city.
	solid_box(Vector3(0,.042,35),Vector3(68,.086,18),"asphalt")
	var strip = LIGHT_RUNWAY-CENTER
	solid_box(strip-Vector3.UP*.053,Vector3(242,.106,29),"vn_pavement")
	solid_box(Vector3(-2,.052,-78),Vector3(32,.106,20),"vn_pavement")
	for mark in range(-106,107,12):
		box(strip+Vector3(mark,.012,0),Vector3(5.3,.014,.16),"lane")
	for side in [-1.,1.]:
		box(strip+Vector3(0,.012,side*13.34),Vector3(231,.014,.14),"lane")
		for offset in [-108.,108.]:
			for stripe in range(-5,6,2):
				box(strip+Vector3(offset,.013,side*6.3+stripe*.56),Vector3(4.25,.018,.53),"lane")
	sign_text("ЛЁГКИЕ САМОЛЁТЫ",Vector3(-3,1.60,-68),8.0,Color("e8eee9"))
	origin = Vector3.ZERO
	flush()
	batches.clear()
	plane = Aircraft.new()
	add_child(plane)
	plane.build(Color("157578"))
	plane.position = PARKED
	plane.rotation.y = PI*.5


	light_airfield = LightAirfield.new()
	light_airfield.name = "LightAircraft"
	add_child(light_airfield)
	light_airfield.install(CENTER+Vector3(0,0,-54),PackedVector3Array([LIGHT_AIRCRAFT,LIGHT_AIRCRAFT+Vector3(-36,0,10)]),LIGHT_RUNWAY)
	light_airfield.guard_aircraft(Rect2(-552,281,57,28),LIGHT_CHECKPOINT,Vector3(-556,.10,315),
		PackedVector3Array([Vector3(-523,.12,306),Vector3(-547,.12,305),Vector3(-505,.12,307)]))
