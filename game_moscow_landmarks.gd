extends "res://city_builder.gd"

const FLOOR = .135
const CLOCK_ROMAN = ["XII","I","II","III","IV","V","VI","VII","VIII","IX","X","XI"]
const Masonry = preload("res://moscow_historic_masonry.gdshader")
const SquarePaving = preload("res://moscow_red_square_paving.gdshader")
const MUSEUM = Vector3(286,FLOOR,-54)
const MAUSOLEUM = Vector3(236,FLOOR,17)
var onion_mesh: SurfaceTool
var plaza_stone: ShaderMaterial
var night_lights: Array[Light3D] = []
var hour_hands: Array[Node3D] = []
var minute_hands: Array[Node3D] = []
var shown_minute := -1
var last_snow := -1.0
var last_night := -1.0

func install() -> void:
	palette.merge({
		"kremlin_brick":"963b30","kremlin_light":"ab4c3d","brick_cream":"efe0bd",
		"kremlin_stone":"beb4a7","ink_stone":"4f4844","gate_dark":"3f2b28",
		"copper_roof":"346857","copper_high":"48816a","gold_detail":"d4a646",
		"star_red":"d44145","clock_face":"241e25","plaza_joint":"aaa298","oil_bronze":"4b5b51",
		"gum_cream":"d7bf9f","gum_roof":"526568","gum_white":"f3ddbd",
		"theatre_gold":"e6c990","theatre_white":"f7e2bd","theatre_dark":"4b5b62",
		"basil_burgundy":"9b4139","basil_terracotta":"c46649","basil_sand":"ebd1a6",
		"cathedral_ivory":"e5d7b7","glass_landmark":"345464","square_glow":"ffdfaa",
		"garden_lawn":"617057","garden_path":"c2bba1","garden_rose":"a64146",
		"museum_brick":"9f4036","museum_trim":"ce745c","museum_roof":"58646b",
		"red_granite":"825653","dark_granite":"4e393c","black_granite":"25262a",
		"roof_green":"285b42","clock_gold":"edc676"
	})
	onion_mesh = SurfaceTool.new()
	onion_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	build_square()
	build_kremlin()
	build_historical_museum()
	build_resurrection_gate()
	build_mausoleum()
	build_lobnoye_mesto()
	build_alexander_garden()
	build_st_basil()
	build_gum()
	build_bolshoi()
	origin = Vector3.ZERO
	yaw = 0.0
	flush()
	batches.clear()
	apply_masonry()
	onion_mesh.generate_normals()
	var dome_node = MeshInstance3D.new()
	dome_node.name = "Painted onion domes"
	dome_node.mesh = onion_mesh.commit()
	var coat = StandardMaterial3D.new()
	coat.vertex_color_use_as_albedo = true
	coat.roughness = .46
	coat.metallic = .13
	dome_node.material_override = coat
	add_child(dome_node)
	mat("square_glow").emission_enabled = true
	mat("square_glow").emission = Color("ffda9d")
	mat("square_glow").emission_energy_multiplier = .4
	mat("star_red").emission_enabled = true
	mat("star_red").emission = Color("f33e3b")
	update_appearance(0.0,0.0,360)

func apply_masonry() -> void:
	var finishes := {}
	for key in ["kremlin_brick","kremlin_light","museum_brick","basil_burgundy","basil_terracotta"]:
		var coat := ShaderMaterial.new()
		coat.resource_name = key
		coat.shader = Masonry
		coat.set_shader_parameter("brick_tint",Color(palette[key]))
		finishes[key] = coat
	for child in get_children():
		if child is MultiMeshInstance3D and child.material_override!=null:
			var key: String = child.material_override.resource_name
			if finishes.has(key): child.material_override = finishes[key]

func update_appearance(night: float,snow: float,minutes: int) -> void:
	if absf(night-last_night)>.008:
		last_night = night
		for lamp in night_lights:
			lamp.visible = night>.03
			lamp.light_energy = float(lamp.get_meta("night_energy"))*night
		mat("square_glow").emission_energy_multiplier = .22+night*.85
		mat("star_red").emission_energy_multiplier = .16+night*.85
	if absf(snow-last_snow)>.012:
		last_snow = snow
		plaza_stone.set_shader_parameter("snow_cover",snow)
	if minutes==shown_minute: return
	shown_minute = minutes
	for hand in minute_hands: hand.rotation.z = -TAU*float(minutes%60)/60.0
	for hand in hour_hands: hand.rotation.z = -TAU*float(minutes%720)/720.0

func build_square() -> void:
	var flags = MeshInstance3D.new()
	flags.name = "Red Square paving"
	flags.position = Vector3(288,FLOOR,39)
	var panel = PlaneMesh.new()
	panel.size = Vector2(124,162)
	flags.mesh = panel
	plaza_stone = ShaderMaterial.new()
	plaza_stone.shader = SquarePaving
	flags.material_override = plaza_stone
	add_child(flags)
	solid(Vector3(288,FLOOR*.5,39),Vector3(124,FLOOR,162))
	for side in [-1,1]:
		box(Vector3(288+side*61.5,FLOOR+.002,39),Vector3(.46,.018,162),"plaza_joint")
	for z in [-28.0,32.0,62.0,94.0,114.0]:
		lantern(Vector3(229.0,FLOOR,z),z in [-28.0,62.0,114.0])
	for z in [-24.0,1.0,36.0,68.0,98.0,114.0]:
		lantern(Vector3(344.3,FLOOR,z),z in [-24.0,36.0,98.0])
	for z in [-40.6,118.6]:
		box(Vector3(288,FLOOR+.003,z),Vector3(123,.019,.32),"plaza_joint")
	solid_box(Vector3(245,.051,-58.8),Vector3(24,.105,33),"paving")
	solid_box(Vector3(326,.069,-59.0),Vector3(13,.138,40),"paving")
	solid_box(Vector3(254,.066,131),Vector3(39,.132,26),"paving")
	solid_box(Vector3(305,.067,167),Vector3(26,.134,47),"paving")
	for sign in [
		[Vector3(250,FLOOR,-31),"КРАСНАЯ ПЛОЩАДЬ",PI],
		[Vector3(241,FLOOR,86),"КРЕМЛЬ",PI*.5],
	]:
		cylinder(sign[0]+Vector3.UP*.94,.058,1.88,"oil_bronze",8)
		box(sign[0]+Vector3.UP*1.91,Vector3(3.6,.58,.15),"gate_dark",sign[2])
		sign_text(sign[1],sign[0]+Vector3.UP*1.91+Vector3.BACK.rotated(Vector3.UP,sign[2])*.089,3.5,Color("f6dfb4"),sign[2])

func lantern(at: Vector3, lit: bool) -> void:
	cylinder(at+Vector3.UP*.23,.26,.46,"oil_bronze",10)
	cylinder(at+Vector3.UP*.72,.158,.74,"oil_bronze",10)
	cylinder(at+Vector3.UP*2.40,.072,3.50,"oil_bronze",10)
	cylinder(at+Vector3.UP*4.13,.25,.14,"oil_bronze",8)
	box(at+Vector3.UP*4.43,Vector3(.39,.46,.39),"square_glow")
	for x in [-.22,.22]:
		for z in [-.22,.22]:
			beam(at+Vector3(x*.72,4.12,z*.72),at+Vector3(x,4.70,z),.043,.047,"oil_bronze")
	cone(at+Vector3.UP*4.75,.36,.25,"oil_bronze",4)
	sphere(at+Vector3.UP*4.91,Vector3.ONE*.12,"oil_bronze")
	if not lit: return
	var halo = OmniLight3D.new()
	halo.position = at+Vector3.UP*4.35
	halo.light_color = Color("eed0a1")
	halo.omni_range = 12
	halo.distance_fade_enabled = true
	halo.distance_fade_begin = 33
	halo.distance_fade_length = 14
	add_night_light(halo,.78)

func add_night_light(lamp: Light3D,strength: float) -> void:
	lamp.set_meta("night_energy",strength)
	add_child(lamp)
	night_lights.append(lamp)

func floodlight(at: Vector3,aim: Vector3,reach: float,angle: float,strength: float) -> void:
	var lamp := SpotLight3D.new()
	lamp.position = at
	lamp.light_color = Color("ffd9ad")
	lamp.spot_range = reach
	lamp.spot_angle = angle
	lamp.spot_attenuation = .64
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 115.0
	lamp.distance_fade_length = 35.0
	add_night_light(lamp,strength)
	lamp.look_at(aim)

func build_historical_museum() -> void:
	origin = MUSEUM
	solid_box(Vector3(0,.45,0),Vector3(63.8,.90,25.4),"kremlin_stone")
	solid_box(Vector3(0,7.20,-.84),Vector3(62.0,12.76,22.7),"museum_brick")
	solid_box(Vector3(0,7.96,9.52),Vector3(31.4,14.34,6.55),"museum_brick")
	box(Vector3(0,13.5,-.84),Vector3(62.8,.45,23.5),"museum_trim")
	gable(Vector3(0,15.10,-1.85),Vector3(63.1,3.15,22.6),"museum_roof")
	for x in [-27.0,-21.4,-15.8,-10.2,-5.1,0.0,5.1,10.2,15.8,21.4,27.0]:
		var center := absf(x)<15.7
		var face := 12.90 if center else 10.61
		for row in 3:
			var y := 3.11+row*3.44
			if row==0 and x==0.0: continue
			arched_window(Vector3(x,y,face),1.60 if center else 1.45,1.69,"museum_trim","glass_landmark")
		box(Vector3(x+2.44,7.7,face+.16),Vector3(.26,11.5,.39),"museum_trim")
	for y in [1.22,5.29,8.87,12.3]:
		box(Vector3(0,y,13.01),Vector3(31.6,.18,.45),"museum_trim")
		for side in [-1.0,1.0]:
			box(Vector3(side*23.18,y,10.65),Vector3(15.8,.16,.36),"museum_trim")
	for x in [-24.5,-18.8,-7.25,0.0,7.25,18.8,24.5]:
		var middle := absf(x)<10.0
		var eave := Vector3(x,15.22 if middle else 13.76,13.03 if middle else 10.76)
		box(eave,Vector3(3.52,.49,.65),"museum_trim")
		beam(eave+Vector3(-1.69,.19,0),eave+Vector3(0,1.70,-.10),.21,.28,"museum_trim")
		beam(eave+Vector3(1.69,.19,0),eave+Vector3(0,1.70,-.10),.21,.28,"museum_trim")
		cone(eave+Vector3.UP*1.83,.23,.61,"museum_roof",6)
	arched_window(Vector3(0,2.44,13.06),4.3,4.35,"museum_trim","gate_dark")
	box(Vector3(0,5.32,13.24),Vector3(9.65,.59,.28),"black_granite")
	sign_text("ИСТОРИЧЕСКИЙ МУЗЕЙ",Vector3(0,5.34,13.41),8.7,Color("efd4aa"))
	for step in range(4):
		var height := (step+1)*.18
		solid_box(Vector3(0,height*.5,15.02-step*.48),Vector3(10.22,height,.58),"kremlin_stone")
	for side in [-1.0,1.0]:
		var x: float = side*12.25
		var center := Vector3(x,0,8.82)
		box(center+Vector3.UP*15.89,Vector3(8.5,8.7,9.2),"museum_brick")
		box(center+Vector3.UP*18.07,Vector3(8.97,.34,9.71),"museum_trim")
		arched_window(center+Vector3(0,16.61,4.70),1.75,2.45,"museum_trim","gate_dark")
		for corner in [-1.0,1.0]:
			var finial := center+Vector3(corner*3.33,0,3.57)
			cylinder(finial+Vector3.UP*20.15,.57,2.57,"museum_brick",8)
			cone(finial+Vector3.UP*22.0,.75,1.55,"museum_roof",8)
			sphere(finial+Vector3.UP*22.86,Vector3.ONE*.22,"gold_detail")
		box(center+Vector3.UP*20.27,Vector3(9.11,.56,9.61),"museum_trim")
		cone(center+Vector3.UP*24.1,5.67,7.41,"museum_roof",4)
		cylinder(center+Vector3.UP*28.26,.125,1.04,"gold_detail",8)
		sphere(center+Vector3.UP*28.88,Vector3.ONE*.42,"gold_detail")
		var wing := Vector3(side*27.65,0,5.79)
		box(wing+Vector3.UP*14.2,Vector3(5.28,5.06,5.35),"museum_brick")
		cone(wing+Vector3.UP*19.03,3.5,4.95,"museum_roof",4)
		sphere(wing+Vector3.UP*21.59,Vector3.ONE*.22,"gold_detail")
		floodlight(origin+Vector3(side*18.0,.7,31.0),origin+Vector3(side*18.0,10.5,10.0),32,38,2.9)
	origin = Vector3.ZERO

func arched_window(at: Vector3,width: float,height: float,frame: String,pane: String) -> void:
	var radius := width*.5
	var crown := at+Vector3(0,height*.5,0)
	box(at,Vector3(width,height,.17),pane)
	add_shape("cyl_12",crown,Vector3(width,.16,width),pane,0.0,Basis(Vector3.RIGHT,PI*.5))
	arch_strip(crown+Vector3.BACK*.12,radius,.16,frame,8)
	for side in [-1.0,1.0]:
		box(at+Vector3(side*radius,0,.11),Vector3(.16,height,.24),frame)
	box(at+Vector3(0,-height*.52,.17),Vector3(width+.33,.17,.33),frame)
	if width<3.0:
		box(at+Vector3.BACK*.115,Vector3(.06,height,.07),frame)
		box(at+Vector3(0,height*.20,.116),Vector3(width,.06,.07),frame)

func build_resurrection_gate() -> void:
	origin = Vector3(329,FLOOR,-43)
	for x in [-6.70,0.0,6.70]:
		solid_box(Vector3(x,3.89,0),Vector3(1.84,7.77,4.5),"museum_brick")
		box(Vector3(x,3.16,2.31),Vector3(1.92,.24,.23),"brick_cream")
	solid_box(Vector3(0,8.35,0),Vector3(15.5,1.42,4.7),"museum_brick")
	box(Vector3(0,7.55,0),Vector3(15.8,.38,4.95),"brick_cream")
	for x in [-3.35,3.35]:
		arch_shoulders(Vector3(x,4.36,0),2.46,2.49,7.69,4.48,"museum_brick")
		arch_strip(Vector3(x,4.36,2.29),2.46,.31,"brick_cream",12)
		arch_strip(Vector3(x,4.36,-2.29),2.46,.31,"brick_cream",12)
		for side in [-1.0,1.0]:
			box(Vector3(x+side*2.44,2.2,2.31),Vector3(.28,4.38,.19),"brick_cream")
		box(Vector3(x,10.35,0),Vector3(4.89,4.83,4.9),"museum_brick")
		box(Vector3(x,12.78,0),Vector3(5.14,.41,5.22),"brick_cream")
		arched_window(Vector3(x,10.38,2.52),1.32,1.53,"brick_cream","gate_dark")
		cone(Vector3(x,16.03,0),3.45,6.57,"copper_roof",8)
		cylinder(Vector3(x,19.48,0),.18,.66,"gold_detail",8)
		sphere(Vector3(x,19.91,0),Vector3.ONE*.47,"gold_detail")
	origin = Vector3.ZERO

func build_mausoleum() -> void:
	origin = MAUSOLEUM
	yaw = PI*.5
	solid_box(Vector3(0,.24,0),Vector3(22.9,.48,13.0),"dark_granite")
	for slab in [
		[21.2,11.4,1.55,1.19,0.0,"red_granite"],
		[19.9,10.1,.50,2.21,-.12,"black_granite"],
		[17.8,9.0,1.08,2.92,-.34,"red_granite"],
		[14.7,7.7,.67,3.77,-.46,"dark_granite"],
		[11.3,6.6,.72,4.46,-.53,"red_granite"],
		[8.55,5.55,.49,5.02,-.65,"dark_granite"],
		[7.10,4.9,.32,5.42,-.84,"red_granite"],
	]:
		solid_box(Vector3(0,slab[3],slab[4]),Vector3(slab[0],slab[2],slab[1]),slab[5])
	box(Vector3(0,1.18,5.79),Vector3(3.38,1.83,.29),"black_granite")
	box(Vector3(0,2.14,5.95),Vector3(6.1,.52,.39),"black_granite")
	sign_text("ЛЕНИН",Vector3(0,2.17,6.16),3.74,Color("c98781"))
	for side in [-1.0,1.0]:
		box(Vector3(side*1.82,1.36,5.95),Vector3(.32,1.97,.42),"dark_granite")
	floodlight(origin+Vector3(12.2,1.1,-7.1),origin+Vector3(3.7,2.9,-3.1),19,35,.96)
	origin = Vector3.ZERO
	yaw = 0.0

func build_lobnoye_mesto() -> void:
	var at := Vector3(275,FLOOR,100)
	var radius := 4.68
	cylinder(at+Vector3.UP*.44,radius,.88,"kremlin_stone",24)
	var body := StaticBody3D.new()
	body.position = at+Vector3.UP*.44
	var collision := CollisionShape3D.new()
	var disc := CylinderShape3D.new()
	disc.radius = radius
	disc.height = .88
	collision.shape = disc
	body.add_child(collision)
	add_child(body)
	cylinder(at+Vector3.UP*.853,radius+.12,.11,"basil_sand",24)
	for i in range(1,23):
		var angle := TAU*(i+.5)/24
		var outward := Vector3(sin(angle),0,-cos(angle))
		var at_wall := at+outward*(radius-.28)
		solid(at_wall+Vector3.UP*1.20,Vector3(1.15,.80,.35),-angle)
		box(at_wall+Vector3.UP*1.21,Vector3(1.16,.73,.39),"kremlin_stone",-angle)
		box(at_wall+Vector3.UP*1.60,Vector3(1.21,.13,.51),"basil_sand",-angle)
	for j in 5:
		var rise := .17*(j+1)
		solid_box(at+Vector3(0,rise*.5,-6.29+j*.41),Vector3(1.96,rise,.43),"kremlin_stone")

func build_kremlin() -> void:
	fort_wall(Vector3(222,0,-34),Vector3(222,0,72.75))
	fort_wall(Vector3(222,0,85.25),Vector3(222,0,145))
	fort_wall(Vector3(165,0,-36),Vector3(222,0,-36))
	fort_wall(Vector3(165,0,145),Vector3(222,0,145))
	fort_wall(Vector3(165,0,-36),Vector3(165,0,44.25))
	fort_wall(Vector3(165,0,55.75),Vector3(165,0,145))
	spasskaya(Vector3(222,FLOOR,79))
	nikolskaya(Vector3(222,0,-36))
	wall_turret(Vector3(222,0,42),21,3.6)
	tsarskaya(Vector3(222,0,96.6))
	wall_turret(Vector3(222,0,145),28,5.15)
	wall_turret(Vector3(165,0,-36),23,4.75)
	wall_turret(Vector3(165,0,145),24,4.75)
	solid_box(Vector3(194,.065,79),Vector3(55,.13,7.8),"paving")
	solid_box(Vector3(198,.067,44),Vector3(8.5,.134,75.0),"paving")
	solid_box(Vector3(171,.067,50),Vector3(47.0,.134,7.6),"paving")
	solid_box(Vector3(185,.075,35),Vector3(34,.15,34),"garden_path")
	for at in [Vector3(176,.13,106),Vector3(186,.13,123),Vector3(199,.13,-15),Vector3(182,.13,4)]:
		tree(at,at.x+at.z,false)
		bench(at+Vector3(2.1,0,3.1))
	build_kremlin_cathedral(Vector3(188,.15,23))
	build_ivan_tower(Vector3(179,.15,42))
	floodlight(Vector3(245,.65,79),Vector3(225,27,79),62,26,3.15)
	floodlight(Vector3(238,.65,-31),Vector3(222,19,-36),43,31,2.12)
	floodlight(Vector3(253,.55,54),Vector3(223,5,38),49,27,1.22)
	floodlight(Vector3(245,.55,108),Vector3(222,8,115),38,25,1.18)

func fort_wall(start: Vector3, finish: Vector3) -> void:
	var direction = (finish-start).normalized()
	var mid = (start+finish)*.5
	var length = start.distance_to(finish)
	var rot = atan2(direction.x,direction.z)
	wall_body(mid,length,rot)
	box(mid+Vector3.UP*.43,Vector3(3.86,.78,length),"kremlin_stone",rot)
	box(mid+Vector3.UP*.91,Vector3(3.70,.19,length),"ink_stone",rot)
	box(mid+Vector3.UP*7.53,Vector3(3.64,.30,length),"kremlin_light",rot)
	box(mid+Vector3.UP*7.84,Vector3(3.86,.17,length),"brick_cream",rot)
	for i in range(floori(length/3.03)):
		var point = start+direction*(1.52+i*3.03)
		box(point+Vector3.UP*8.21,Vector3(3.68,.64,1.48),"kremlin_brick",rot)
		for side in [-1,1]:
			box(point+direction*side*.51+Vector3.UP*8.72,Vector3(3.60,.66,.49),"kremlin_light",rot)
			box(point+direction*side*.51+Vector3.UP*9.07,Vector3(3.69,.12,.57),"red_granite",rot)

func wall_body(mid: Vector3,length: float,rot: float) -> void:
	box(mid+Vector3.UP*4,Vector3(3.5,8.0,length),"kremlin_brick",rot)
	solid(mid+Vector3.UP*4,Vector3(3.5,8.0,length),rot)

func wall_turret(at: Vector3, height: float,radius: float) -> void:
	cylinder(at+Vector3.UP*6.4,radius,12.8,"kremlin_brick",8)
	solid(at+Vector3.UP*6.25,Vector3(radius*1.46,12.5,radius*1.46))
	cylinder(at+Vector3.UP*12.3,radius+.23,.41,"kremlin_light",8)
	cylinder(at+Vector3.UP*13.20,radius+.05,1.46,"kremlin_brick",8)
	for i in range(8):
		var theta = i*TAU/8.0
		var d = Vector3(sin(theta),0,cos(theta))
		var point = at+d*(radius*.91)+Vector3.UP*13.11
		box(point,Vector3(.78,1.62,.34),"gate_dark",theta)
	cone(at+Vector3.UP*((height+13.9)*.50),radius+.42,height-13.9,"copper_roof",8)
	sphere(at+Vector3.UP*height,Vector3.ONE*.73,"gold_detail")

func nikolskaya(at: Vector3) -> void:
	origin = at
	yaw = PI*.5
	solid_box(Vector3(0,7.56,0),Vector3(9.76,15.1,10.0),"kremlin_brick")
	box(Vector3(0,.46,0),Vector3(10.11,.91,10.3),"kremlin_stone")
	box(Vector3(0,14.93,0),Vector3(10.20,.57,10.50),"brick_cream")
	box(Vector3(0,18.02,0),Vector3(8.08,5.69,8.14),"cathedral_ivory")
	for i in 4:
		var face := i*PI*.5
		var outward := Vector3.BACK.rotated(Vector3.UP,face)
		var right := Vector3.RIGHT.rotated(Vector3.UP,face)
		for side in [-1.0,1.0]:
			var edge: Vector3 = outward*4.16+right*side*3.48
			box(edge+Vector3.UP*18.24,Vector3(.38,6.66,.60),"brick_cream",face)
			cone(edge+Vector3.UP*22.91,.57,2.49,"brick_cream",6)
			var summit := outward*4.19+Vector3.UP*20.28
			beam(outward*4.19+right*side*2.7+Vector3.UP*17.55,summit,.25,.27,"brick_cream")
		box(outward*4.10+Vector3.UP*17.61,Vector3(3.88,2.84,.14),"gate_dark",face)
		box(outward*4.23+Vector3.UP*17.79,Vector3(.22,3.36,.17),"brick_cream",face)
	cylinder(Vector3(0,22.38,0),3.77,2.70,"cathedral_ivory",8)
	cone(Vector3(0,30.06,0),4.09,13.26,"roof_green",8)
	cone(Vector3(0,24.17,0),4.09,1.34,"copper_high",8)
	cylinder(Vector3(0,36.84,0),.14,1.20,"gold_detail",8)
	tower_star(Vector3(0,38.32,0),1.26)
	origin = Vector3.ZERO
	yaw = 0.0

func tsarskaya(at: Vector3) -> void:
	cylinder(at+Vector3.UP*8.37,3.45,.72,"kremlin_brick",8)
	cylinder(at+Vector3.UP*8.88,3.29,.36,"brick_cream",8)
	for x in [-2.17,2.17]:
		for z in [-2.08,2.08]:
			var leg := at+Vector3(x,0,z)
			cylinder(leg+Vector3.UP*11.02,.29,4.18,"brick_cream",10)
			sphere(leg+Vector3.UP*11.30,Vector3(.99,1.63,.99),"cathedral_ivory")
			cylinder(leg+Vector3.UP*12.96,.47,.33,"brick_cream",8)
	cylinder(at+Vector3.UP*13.35,3.57,.52,"brick_cream",8)
	cone(at+Vector3.UP*15.05,3.95,3.45,"roof_green",8)
	sphere(at+Vector3.UP*17.06,Vector3.ONE*.43,"gold_detail")

func build_ivan_tower(at: Vector3) -> void:
	origin = at
	solid_box(Vector3(0,1.0,0),Vector3(7.1,2.0,7.1),"kremlin_stone")
	for tier in [[2.0,12.8,3.3],[12.8,20.8,2.76],[20.8,27.1,2.13]]:
		var middle: float = (tier[0]+tier[1])*.5
		var radius: float = tier[2]
		cylinder(Vector3(0,middle,0),radius,tier[1]-tier[0],"cathedral_ivory",8)
		cylinder(Vector3(0,tier[1]-.16,0),radius+.24,.37,"brick_cream",8)
		for i in 8:
			var angle := TAU*(i+.5)/8
			var direction := Vector3(sin(angle),0,cos(angle))
			var aperture: Vector3 = direction*radius*.955+Vector3.UP*(tier[1]-2.09)
			box(aperture,Vector3(.99,2.19,.26),"gate_dark",angle)
			box(aperture+Vector3.UP*1.24,Vector3(1.17,.23,.44),"brick_cream",angle)
	cylinder(Vector3(0,28.15,0),1.63,2.55,"cathedral_ivory",12)
	dome(at+Vector3.UP*29.23,2.2,3.66,Color("e1ba53"),Color("ba8735"),2)
	church_cross(Vector3(0,32.88,0),.56)
	origin = Vector3.ZERO

func spasskaya(at: Vector3) -> void:
	origin = at
	yaw = PI*.5
	for side in [-1,1]:
		solid_box(Vector3(side*4.45,9.15,0),Vector3(4.05,18.3,12.6),"kremlin_brick")
		box(Vector3(side*4.69,2.45,6.37),Vector3(2.1,4.7,.22),"kremlin_stone")
	solid_box(Vector3(0,12.56,0),Vector3(4.90,11.5,12.6),"kremlin_brick")
	arch_shoulders(Vector3(0,3.90,0),2.43,2.45,6.83,12.55,"kremlin_brick")
	for face in [-1,1]:
		arch_strip(Vector3(0,3.90,face*6.40),2.55,.29,"brick_cream",10)
		for side in [-1,1]:
			box(Vector3(side*2.53,1.95,face*6.39),Vector3(.29,3.91,.24),"brick_cream")
	box(Vector3(0,18.42,0),Vector3(13.94,.75,13.68),"brick_cream")
	box(Vector3(0,21.4,0),Vector3(11.45,5.45,11.44),"kremlin_light")
	box(Vector3(0,24.28,0),Vector3(12.08,.46,12.0),"kremlin_stone")
	box(Vector3(0,29.42,0),Vector3(9.75,10.02,9.75),"kremlin_brick")
	box(Vector3(0,34.53,0),Vector3(10.53,.73,10.53),"brick_cream")
	for direction in range(4):
		var a = direction*PI*.5
		var outward = Vector3.BACK.rotated(Vector3.UP,a)
		var across = Vector3.RIGHT.rotated(Vector3.UP,a)
		for side in [-1,1]:
			for level in [19.8,23.3]:
				box(outward*5.77+across*side*2.64+Vector3.UP*level,Vector3(.63,1.76,.18),"gate_dark",a)
		for j in range(6):
			box(outward*6.23+across*(j-2.5)*1.9+Vector3.UP*18.86,Vector3(.37,1.2,.82),"brick_cream",a)
			var ledge: Vector3 = outward*6.37+across*(j-2.5)*1.98
			box(ledge+Vector3.UP*17.95,Vector3(.44,.30,.67),"brick_cream",a)
			box(ledge+Vector3.UP*17.52,Vector3(.25,.57,.39),"kremlin_light",a)
		for edge in [-1.0,1.0]:
			var pinnacle: Vector3 = outward*4.75+across*edge*4.5
			box(pinnacle+Vector3.UP*29.33,Vector3(.37,9.50,.38),"brick_cream",a)
			cylinder(pinnacle+Vector3.UP*34.52,.30,1.43,"brick_cream",6)
			cone(pinnacle+Vector3.UP*35.62,.51,1.52,"brick_cream",6)
			var lower_edge: Vector3 = outward*6.35+across*edge*5.77
			box(lower_edge+Vector3.UP*11.15,Vector3(.29,12.68,.37),"kremlin_light",a)
			var niche: Vector3 = outward*6.33+across*edge*3.61
			box(niche+Vector3.UP*12.42,Vector3(.66,2.33,.14),"gate_dark",a)
			box(niche+Vector3.UP*11.11,Vector3(.99,.19,.37),"brick_cream",a)
			var gable_tip: Vector3 = outward*4.99+Vector3.UP*34.12
			beam(outward*5.00+across*edge*2.85+Vector3.UP*32.88,gable_tip,.18,.22,"brick_cream")
		box(outward*6.39+Vector3.UP*9.1,Vector3(3.12,2.13,.25),"brick_cream",a)
		box(outward*6.55+Vector3.UP*9.10,Vector3(2.71,1.75,.11),"red_granite",a)
		clock_dial(outward*4.92+Vector3.UP*29.48,a)
	cylinder(Vector3(0,36.82,0),5.0,3.87,"kremlin_light",8)
	cylinder(Vector3(0,38.31,0),5.12,.38,"brick_cream",8)
	for a in range(8):
		var angle = a*TAU/8.0
		var d = Vector3(sin(angle),0,cos(angle))
		box(d*4.51+Vector3.UP*36.8,Vector3(.89,1.96,.38),"gate_dark",angle)
	cone(Vector3(0,46.24,0),5.4,15.5,"copper_roof",8)
	cone(Vector3(0,39.72,0),5.62,2.36,"copper_high",8)
	cylinder(Vector3(0,54.6,0),.28,1.51,"gold_detail",8)
	tower_star(Vector3(0,56.58,0),1.55)
	origin = Vector3.ZERO
	yaw = 0.0

func arch_shoulders(at: Vector3,radius: float,half_width: float,top: float,depth: float,finish: String) -> void:
	var rows := ceili((top-at.y)/.30)
	var rise := (top-at.y)/rows
	for row in rows:
		var inner := sqrt(maxf(.0,radius*radius-pow(row*rise,2)))
		var width := half_width-inner
		for side in [-1.0,1.0]:
			var center := at+Vector3(side*(inner+width*.5),(row+.5)*rise,0)
			solid_box(center,Vector3(width+.014,rise+.014,depth),finish)

func clock_dial(at: Vector3,angle: float) -> void:
	var outward = Vector3.BACK.rotated(Vector3.UP,angle)
	var right = Vector3.RIGHT.rotated(Vector3.UP,angle)
	var rotation = Basis.looking_at(outward)*Basis(Vector3.RIGHT,PI*.5)
	add_shape("cyl_24",at,Vector3(7.00,.21,7.00),"gold_detail",0.0,rotation)
	add_shape("cyl_24",at+outward*.126,Vector3(6.54,.17,6.54),"clock_face",0.0,rotation)
	for minute in range(60):
		var spoke = TAU*minute/60.0
		var d = (right*sin(spoke)+Vector3.UP*cos(spoke))
		var tip = at+outward*.221+d*3.11
		beam(tip,tip-d*(.25 if minute%5==0 else .10),.055,.025,"gold_detail")
	for index in range(12):
		var a = index*TAU/12.0
		var d = (right*sin(a)+Vector3.UP*cos(a))
		sign_text(CLOCK_ROMAN[index],at+outward*.237+d*2.39,.94,Color("dbb25e"),angle)
	var hub = at+outward*.258
	var pivot := Node3D.new()
	pivot.position = origin+Basis(Vector3.UP,yaw)*hub
	pivot.rotation.y = yaw+angle
	add_child(pivot)
	hour_hands.append(build_clock_hand(pivot,1.68,.23))
	minute_hands.append(build_clock_hand(pivot,2.19,.14))
	sphere(hub,Vector3.ONE*.22,"gold_detail")

func build_clock_hand(pivot: Node3D,length: float,width: float) -> Node3D:
	var hand := Node3D.new()
	pivot.add_child(hand)
	var marker := MeshInstance3D.new()
	marker.mesh = primitive("box")
	marker.scale = Vector3(width,length+.26,.067)
	marker.position.y = (length-.26)*.5
	marker.material_override = mat("clock_gold")
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hand.add_child(marker)
	return hand

func tower_star(at: Vector3,radius: float) -> void:
	var geometry = SurfaceTool.new()
	geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(10):
		var a = i*TAU/10.0
		var b = (i+1)*TAU/10.0
		var rim_a = Vector3(sin(a),cos(a),0)*radius*(1.0 if i%2==0 else .42)
		var rim_b = Vector3(sin(b),cos(b),0)*radius*(.42 if i%2==0 else 1.0)
		for side in [-1,1]:
			var cusp = Vector3.BACK*.24*side
			for vertex in ([cusp,rim_a,rim_b] if side<0 else [cusp,rim_b,rim_a]):
				geometry.add_vertex(vertex)
	geometry.generate_normals()
	var star = MeshInstance3D.new()
	star.mesh = geometry.commit()
	star.material_override = mat("star_red")
	star.position = origin+Basis(Vector3.UP,yaw)*at
	star.rotation.y = yaw
	add_child(star)

func build_kremlin_cathedral(at: Vector3) -> void:
	origin = at
	solid_box(Vector3(0,4.5,0),Vector3(19,9,16),"cathedral_ivory")
	box(Vector3(0,9.12,0),Vector3(19.45,.33,16.4),"kremlin_stone")
	for x in [-7.,-3.5,0.,3.5,7.]:
		box(Vector3(x,4.7,8.05),Vector3(.78,3.10,.14),"gate_dark")
		arch_strip(Vector3(x,6.22,8.15),.46,.11,"brick_cream",6)
	for spot in [Vector3.ZERO,Vector3(-6.4,0,-4.7),Vector3(6.4,0,-4.7),Vector3(6.4,0,4.7),Vector3(-6.4,0,4.7)]:
		var middle = spot==Vector3.ZERO
		cylinder(spot+Vector3.UP*(11.5 if middle else 10.7),2.3 if middle else 1.63,4.6 if middle else 3.1,"cathedral_ivory")
		dome(origin+spot+Vector3.UP*(13.6 if middle else 12.1),2.9 if middle else 2.0,4.8 if middle else 3.3,
			Color("e0b74d"),Color("bb8d35"),2)
		church_cross(spot+Vector3.UP*(18.4 if middle else 15.4),.64 if middle else .50)
	origin = Vector3.ZERO

func build_alexander_garden() -> void:
	origin = Vector3(138,0,0)
	yaw = 0.0
	solid_box(Vector3(0,.046,57.50),Vector3(38,.092,173),"garden_lawn")
	solid_box(Vector3(0,.071,-56.0),Vector3(8.5,.142,57.0),"garden_path")
	solid_box(Vector3(0,.064,57.0),Vector3(8.3,.128,173.0),"garden_path")
	solid_box(Vector3(0,.064,167.0),Vector3(8.3,.128,48.0),"garden_path")
	for side in [-1,1]:
		for z in [-13.0,12.0,42.0,76.0,109.0,137.0]:
			var tree_at = Vector3(side*14.1,.10,z)
			tree(tree_at,90+z+side,false)
			bench(Vector3(side*6.8,.095,z+1.1),-side*PI*.5)
		for z in [-9.0,32.0,91.0,129.0]:
			var bed = Vector3(side*9.8,.19,z)
			box(bed,Vector3(6.2,.19,5.25),"soil")
			box(bed+Vector3(0,-.095,0),Vector3(6.6,.14,5.6),"garden_path")
			for row in range(3):
				for flower in range(5):
					var pos = bed+Vector3((flower-2)*1.03,.095,(row-1)*1.28)
					sphere(pos,Vector3(.55,.35,.55),"garden_rose" if (flower+row)%3!=0 else "gum_white")
		var from = Vector3(side*4.35,.10,-29)
		var to = Vector3(side*18.6,.10,-29)
		garden_ironwork(from,to)
		solid_box(from+Vector3.UP*1.50,Vector3(.75,3.0,.75),"oil_bronze")
		box(from+Vector3.UP*2.93,Vector3(.96,.26,.96),"gold_detail")
		sphere(from+Vector3.UP*3.27,Vector3.ONE*.53,"gold_detail")
	for z in [-18.0,42.0,77.0,131.0]:
		lantern(Vector3(-5.65,.11,z),true)
	gable(Vector3(0,3.55,-29),Vector3(8.55,1.09,.27),"oil_bronze")
	box(Vector3(0,3.34,-29),Vector3(8.55,.62,.26),"oil_bronze")
	sign_text("АЛЕКСАНДРОВСКИЙ САД",Vector3(0,3.38,-29.18),8.0,Color("efcd90"),PI)
	for z in [17.0,110.0]:
		garden_fountain(Vector3(0,.13,z))
	solid_box(Vector3(6.7,.066,52),Vector3(9.0,.132,8.8),"garden_path")
	garden_grotto()
	origin = Vector3.ZERO

func garden_ironwork(from: Vector3,to: Vector3) -> void:
	var delta = to-from
	var distance = delta.length()
	var bays = maxi(2,roundi(distance/.43))
	for y in [.37,1.52]:
		beam(from+Vector3.UP*y,to+Vector3.UP*y,.09,.11,"oil_bronze")
	for i in range(bays+1):
		var point = from+delta*i/bays
		cylinder(point+Vector3.UP*.91,.032,1.65,"oil_bronze",8)
		cone(point+Vector3.UP*1.81,.076,.24,"gold_detail",6)
	solid((from+to)*.5+Vector3.UP*.79,Vector3(distance,1.6,.17))

func garden_fountain(at: Vector3) -> void:
	solid_box(at+Vector3(0,-.035,0),Vector3(16.9,.125,17.1),"garden_path")
	cylinder(at+Vector3.UP*.20,4.55,.40,"kremlin_stone",24)
	solid(at+Vector3.UP*.24,Vector3(5.94,.48,5.94))
	cylinder(at+Vector3.UP*.415,4.34,.096,"garden_path",24)
	cylinder(at+Vector3.UP*.476,3.89,.052,"water",24)
	cylinder(at+Vector3.UP*.80,.46,.70,"garden_path",10)
	cylinder(at+Vector3.UP*1.15,1.34,.16,"garden_path",16)
	sphere(at+Vector3.UP*1.45,Vector3(.91,.68,.91),"water")
	for j in range(8):
		var angle = j*TAU/8.0
		var d = Vector3(sin(angle),0,cos(angle))
		var lip = at+d*4.26+Vector3.UP*.47
		box(lip,Vector3(.63,.13,3.23),"kremlin_stone",angle+PI*.5)

func garden_grotto() -> void:
	origin = Vector3(150,.125,52)
	yaw = -PI*.5
	solid_box(Vector3(0,.10,0),Vector3(13.6,.20,8.4),"garden_path")
	for side in [-1,1]:
		solid_box(Vector3(side*5.14,2.36,-.66),Vector3(3.1,4.72,7.2),"kremlin_stone")
		sphere(Vector3(side*6.1,1.21,-1.5),Vector3(3.2,2.92,5.9),"garden_lawn")
		for pos in [side*3.25,side*4.67]:
			var leg = Vector3(pos,0,3.13)
			cylinder(leg+Vector3.UP*1.45,.23,2.66,"gum_white",12)
			cylinder(leg+Vector3.UP*.21,.34,.32,"kremlin_stone",10)
			box(leg+Vector3.UP*2.82,Vector3(.54,.23,.57),"gum_white")
		var urn = Vector3(side*4.61,4.99,3.43)
		cylinder(urn,.25,.37,"kremlin_stone",8)
		sphere(urn+Vector3.UP*.35,Vector3(.80,.63,.78),"gum_white")
	solid_box(Vector3(0,1.94,-3.66),Vector3(7.1,3.87,.80),"kremlin_stone")
	solid_box(Vector3(0,4.41,-.36),Vector3(13.74,1.17,8.15),"kremlin_stone")
	box(Vector3(0,4.96,.11),Vector3(13.89,.27,8.85),"gum_white")
	arch_strip(Vector3(0,2.25,3.34),2.19,.31,"gum_white",9)
	for side in [-1,1]:
		box(Vector3(side*2.15,1.28,3.33),Vector3(.28,2.15,.32),"gum_white")
	box(Vector3(0,3.14,3.26),Vector3(10.14,.40,.51),"gum_white")
	sign_text("ГРОТ",Vector3(0,3.10,3.57),2.0,Color("735c49"))
	origin = Vector3.ZERO
	yaw = 0.0


func build_st_basil() -> void:
	origin = Vector3(303,.135,132)
	solid_box(Vector3(0,.64,0),Vector3(31.4,1.28,25.6),"kremlin_stone")
	solid_box(Vector3(0,2.87,0),Vector3(27.4,4.5,22),"basil_burgundy")
	for side in [-1,1]:
		box(Vector3(side*15.58,.97,0),Vector3(.49,.32,26.0),"basil_sand")
		for x in range(-12,13,3):
			box(Vector3(x,2.82,side*11.07),Vector3(.79,1.60,.19),"gate_dark")
			box(Vector3(x,1.97,side*11.13),Vector3(1.0,.16,.31),"basil_sand")
			arch_strip(Vector3(x,3.51,side*11.19),.45,.12,"basil_sand",5)
	for step in range(5):
		var top = .22*(step+1)
		solid_box(Vector3(0,top*.5,-17.4+.87*step),Vector3(8.0,top,1.11),"kremlin_stone")
	for side in [-1.0,1.0]:
		box(Vector3(side*4.29,1.53,-13.76),Vector3(.75,2.57,7.0),"basil_burgundy")
		for z in [-15.2,-12.6]:
			cylinder(Vector3(side*3.60,2.82,z),.26,3.16,"basil_sand",10)
		box(Vector3(side*3.60,4.33,-13.91),Vector3(.65,.41,4.1),"basil_sand")
	box(Vector3(0,4.65,-13.77),Vector3(8.44,.45,4.30),"cream")
	gable(Vector3(0,6.13,-13.62),Vector3(8.64,2.68,4.55),"roof_green")
	box(Vector3(0,3.11,-11.19),Vector3(3.26,3.81,.15),"gate_dark")
	arch_strip(Vector3(0,4.69,-11.32),1.68,.31,"basil_sand",12)
	for x in [-12.4,-7.3,7.3,12.4]:
		box(Vector3(x,4.24,-11.20),Vector3(.61,3.63,.47),"basil_sand")
	for i in range(8):
		var angle = i*TAU/8.0
		var center = Vector3(sin(angle)*10.1,0,cos(angle)*8.5)
		var high = [11.4,13.1,10.7,12.1,11.5,12.7,10.5,13.3][i]
		var radius = [3.25,2.74,3.07,2.56,3.45,2.49,3.05,2.77][i]
		var b = ["basil_terracotta","basil_burgundy"][i%2]
		basil_drum(center,high,radius,b)
		var hue = [Color("24755b"),Color("ad4a33"),Color("3773a7"),Color("48804b"),
			Color("284d92"),Color("a2382f"),Color("c8af69"),Color("d6a644")][i]
		var trim = [Color("eae2b6"),Color("edbe53"),Color("e6e1be"),Color("ba473d"),
			Color("d8e5de"),Color("46784c"),Color("e2dbac"),Color("4e7560")][i]
		var h = 5.55 if i%2==0 else 4.64
		dome(origin+center+Vector3.UP*(high+5.32),radius+.38,h,hue,trim,[1,0,1,3,0,3,2,0][i])
		church_cross(center+Vector3.UP*(high+5.32+h),.66)
	basil_drum(Vector3.ZERO,17.5,4.2,"basil_burgundy")
	cone(Vector3(0,27.77,0),4.66,10.52,"basil_terracotta",8)
	for i in 8:
		var angle := TAU*i/8.0
		var outward := Vector3(sin(angle),0,cos(angle))
		beam(outward*4.55+Vector3.UP*22.69,outward*.39+Vector3.UP*32.25,.22,.17,"basil_sand")
	cylinder(Vector3(0,22.74,0),4.81,.39,"basil_sand",8)
	cylinder(Vector3(0,31.95,0),1.15,.57,"basil_sand",8)
	dome(origin+Vector3.UP*32.15,1.63,2.77,Color("e9c36c"),Color("ad783b"),2)
	church_cross(Vector3.UP*34.92,.82)
	floodlight(origin+Vector3(-18.0,.63,-24.0),origin+Vector3(-4.0,15.0,0),58,33,2.65)
	floodlight(origin+Vector3(23.0,.63,-8.0),origin+Vector3(3.0,13.3,1),55,29,1.83)
	origin = Vector3.ZERO

func basil_drum(at: Vector3,height: float,radius: float,brick_color: String) -> void:
	cylinder(at+Vector3.UP*(2.65+height*.50),radius,height,brick_color,8)
	cylinder(at+Vector3.UP*(height+2.46),radius+.27,.58,"basil_sand",8)
	cylinder(at+Vector3.UP*(height+4.04),radius*.72,2.66,brick_color,8)
	cylinder(at+Vector3.UP*(height+5.26),radius*.79,.35,"basil_sand",8)
	for i in range(8):
		var angle = i*TAU/8.0
		var d = Vector3(sin(angle),0,cos(angle))
		var right = Vector3(cos(angle),0,-sin(angle))
		box(at+d*(radius*.928)+Vector3.UP*(height*.54+2.65),Vector3(.78,2.28,.22),"gate_dark",angle)
		for side in [-1,1]:
			box(at+d*(radius*.935)+right*.57*side+Vector3.UP*(height*.53+2.65),Vector3(.16,2.74,.21),"basil_sand",angle)
		box(at+d*(radius*.942)+Vector3.UP*(height*.54+3.95),Vector3(1.26,.22,.26),"basil_sand",angle)
		box(at+d*(radius*.69)+Vector3.UP*(height+3.93),Vector3(.48,1.28,.17),"gate_dark",angle)
		var shoulder: Vector3 = at+d*(radius*.92)+Vector3.UP*(height+1.37)
		var crest: Vector3 = shoulder+Vector3.UP*.90-d*.16
		beam(shoulder-right*.62,crest,.12,.16,"basil_sand")
		beam(shoulder+right*.62,crest,.12,.16,"basil_sand")

func dome(center: Vector3,radius: float,height: float,field: Color,band: Color,style: int) -> void:
	var profile = [
		Vector2(.54,0),Vector2(.80,.12),Vector2(.97,.29),Vector2(1,.44),Vector2(.91,.57),
		Vector2(.71,.70),Vector2(.47,.81),Vector2(.23,.91),Vector2(.09,.975),Vector2(.016,1)
	]
	var points := 32
	for row in range(profile.size()-1):
		var bottom: Vector2 = profile[row]
		var top: Vector2 = profile[row+1]
		for segment in range(points):
			var a = segment*TAU/points
			var b = (segment+1)*TAU/points
			var spiral = segment+row*2 if style==0 else segment
			var patterned = (spiral%8<3 if style<=1 else (segment+row)%5==0 if style==2 else (segment/2+row/2)%3==0)
			var paint = band if patterned else field
			var rib_a := (1.0+.034*cos(a*8.0+row*.54)) if style==0 else (1.0+.016*cos(a*8.0))
			var rib_b := (1.0+.034*cos(b*8.0+row*.54)) if style==0 else (1.0+.016*cos(b*8.0))
			var next_a := (1.0+.034*cos(a*8.0+(row+1)*.54)) if style==0 else rib_a
			var next_b := (1.0+.034*cos(b*8.0+(row+1)*.54)) if style==0 else rib_b
			var pa = center+Vector3(cos(a)*bottom.x*radius*rib_a,bottom.y*height,sin(a)*bottom.x*radius*rib_a)
			var pb = center+Vector3(cos(b)*bottom.x*radius*rib_b,bottom.y*height,sin(b)*bottom.x*radius*rib_b)
			var qa = center+Vector3(cos(a)*top.x*radius*next_a,top.y*height,sin(a)*top.x*radius*next_a)
			var qb = center+Vector3(cos(b)*top.x*radius*next_b,top.y*height,sin(b)*top.x*radius*next_b)
			for vertex in [pa,pb,qa,qa,pb,qb]:
				onion_mesh.set_color(paint if row%2==0 else paint.darkened(.035))
				onion_mesh.add_vertex(vertex)

func church_cross(at: Vector3,scale: float) -> void:
	sphere(at+Vector3.UP*scale*.24,Vector3.ONE*scale*.36,"gold_detail")
	beam(at+Vector3.UP*scale*.3,at+Vector3.UP*scale*2.7,scale*.12,scale*.095,"gold_detail")
	for level in [1.28,1.92,2.34]:
		var width = scale*(.58 if level==1.92 else .36)
		var rise = scale*.18 if level==1.28 else 0.0
		beam(at+Vector3(-width,scale*level-rise,0),at+Vector3(width,scale*level+rise,0),scale*.11,scale*.085,"gold_detail")

func build_gum() -> void:
	origin = Vector3(366,FLOOR,34)
	yaw = -PI*.5
	solid_box(Vector3(0,.111,0),Vector3(99,.22,33.6),"kremlin_stone")
	for side in [-1,1]:
		solid_box(Vector3(side*28.4,8.18,0),Vector3(41.7,16.2,31.7),"gum_cream")
		for offset in [0,1,2]:
			var p = side*(10.34+offset*4.84)
			box(Vector3(p,15.55,16.24),Vector3(2.70,1.88,.78),"gum_white")
		for j in range(8):
			gum_bay(Vector3(side*(9.17+j*5.05),0,15.88),j%3==0)
		box(Vector3(side*28.37,16.24,0),Vector3(41.8,.8,31.9),"gum_roof")
		gable(Vector3(side*38.7,17.62,10.5),Vector3(8.4,3.7,12),"gum_roof")
		box(Vector3(side*38.7,17.53,16.15),Vector3(3.2,1.1,.41),"gum_white")
		for turret in [side*9.80,side*47.0]:
			cylinder(Vector3(turret,17.3,14.68),1.18,3.72,"gum_cream",8)
			cone(Vector3(turret,20.17,14.68),1.38,3.43,"gum_roof",8)
			sphere(Vector3(turret,21.93,14.68),Vector3.ONE*.29,"gold_detail")
	solid_box(Vector3(0,8.03,-15.61),Vector3(15.7,16.0,.45),"gum_cream")
	for side in [-1,1]:
		solid_box(Vector3(side*5.16,4.0,15.9),Vector3(5.1,8.0,.53),"gum_cream")
	solid_box(Vector3(0,12.03,15.93),Vector3(15.1,8.26,.67),"gum_cream")
	box(Vector3(0,8.71,16.34),Vector3(15.36,.58,.51),"gum_white")
	box(Vector3(0,15.83,16.30),Vector3(15.3,.58,.60),"gum_white")
	arch_strip(Vector3(0,3.97,16.40),2.75,.37,"gum_white",10)
	for side in [-1,1]:
		box(Vector3(side*2.75,2.11,16.32),Vector3(.36,3.97,.41),"gum_white")
	for x in [-4.3,0.,4.3]:
		box(Vector3(x,11.75,16.30),Vector3(2.24,3.18,.23),"glass_landmark")
		arch_strip(Vector3(x,13.18,16.45),1.11,.21,"gum_white",7)
	sign_text("ГУМ",Vector3(0,8.18,16.77),4.3,Color("f8e3bf"))
	gable(Vector3(0,19.18,11.36),Vector3(15.6,5.47,10.6),"gum_roof")
	gable(Vector3(0,18.09,16.40),Vector3(14.9,3.35,.62),"gum_cream")
	for z in [-7.0,.0,7.0]:
		for side in [-1,1]:
			bench(Vector3(side*6.55,.21,z),side*PI*.5)
		interior_light(Vector3(0,7.92,z),3.6,10,Color("ffe3b3"))
	box(Vector3(0,8.6,1),Vector3(14.7,.28,29.8),"gum_white")
	origin = Vector3.ZERO
	yaw = 0.0

func gum_bay(at: Vector3, pavilion: bool) -> void:
	for story in range(3):
		var level = 3.00+story*4.02
		var width = 1.49 if pavilion else 1.23
		arched_window(at+Vector3(0,level-.18,.13),width*2,1.89,"gum_white","glass_landmark")
		box(at+Vector3(0,level-1.47,.25),Vector3(width*2+.57,.23,.41),"gum_white")
		box(at+Vector3(0,level+2.40,.22),Vector3(4.76,.19,.38),"gum_white")
		if pavilion:
			box(at+Vector3(0,level+1.92,.29),Vector3(.33,.35,.30),"gum_white",PI*.25)
	box(at+Vector3(2.48,8.17,.20),Vector3(.26,15.5,.45),"gum_white")

func arch_strip(at: Vector3,radius: float,thickness: float,tint: String,sides: int) -> void:
	for i in range(sides):
		var a = PI*i/sides
		var b = PI*(i+1)/sides
		beam(at+Vector3(cos(a),sin(a),0)*radius,at+Vector3(cos(b),sin(b),0)*radius,
			thickness,thickness,tint)

func build_bolshoi() -> void:
	origin = Vector3(345,.085,-65)
	solid_box(Vector3(0,6.3,-3),Vector3(44.0,12.6,22),"theatre_gold")
	box(Vector3(0,.5,-3),Vector3(44.5,.89,22.4),"kremlin_stone")
	box(Vector3(0,12.81,-3),Vector3(44.8,.46,22.8),"theatre_white")
	gable(Vector3(0,14.79,-4.9),Vector3(44.16,3.76,23.4),"theatre_dark")
	for side in [-1,1]:
		for i in range(5):
			var x = side*(11.6+i*2.24)
			for y in [3.1,7.2,10.3]:
				box(Vector3(x,y,8.055),Vector3(.87,1.8,.21),"glass_landmark")
				box(Vector3(x,y-.87,8.16),Vector3(1.12,.17,.25),"theatre_white")
	for stair in range(4):
		var height = .17+.18*stair
		solid_box(Vector3(0,height*.5,15.81-stair*.69),Vector3(24.7,height,.93),"kremlin_stone")
	solid_box(Vector3(0,.33,10.57),Vector3(24.7,.66,6.9),"kremlin_stone")
	for i in range(8):
		var x = -10.48+i*3.0
		var at = Vector3(x,0,13.16)
		cylinder(at+Vector3.UP*5.67,.44,9.48,"theatre_white")
		cylinder(at+Vector3.UP*1.03,.58,.44,"theatre_white")
		cylinder(at+Vector3.UP*10.40,.60,.52,"theatre_white")
		solid(at+Vector3.UP*5.58,Vector3(.91,9.40,.91))
	box(Vector3(0,10.92,12.30),Vector3(25.04,.63,4.6),"theatre_gold")
	box(Vector3(0,11.37,12.28),Vector3(25.58,.39,4.83),"theatre_white")
	gable(Vector3(0,13.01,13.87),Vector3(25.45,3.27,3.5),"theatre_white")
	gable(Vector3(0,12.87,15.68),Vector3(23.23,2.58,.16),"theatre_gold")
	sign_text("БОЛЬШОЙ ТЕАТР",Vector3(0,11.0,14.73),14.0,Color("66513a"))
	for x in [-5.95,0,5.95]:
		box(Vector3(x,3.0,8.07),Vector3(2.06,4.65,.27),"gate_dark")
	var cart = Vector3(0,15.05,13.02)
	box(cart,Vector3(3.1,.47,1.75),"oil_bronze")
	for x in [-1.18,-.40,.40,1.18]:
		var horse = cart+Vector3(x,.70,.67)
		box(horse,Vector3(.43,.47,.90),"oil_bronze")
		beam(horse+Vector3(0,0,.29),horse+Vector3(0,.47,.58),.22,.24,"oil_bronze")
		box(horse+Vector3(0,.44,.72),Vector3(.21,.23,.34),"oil_bronze")
		for z in [-.26,.22]:
			beam(horse+Vector3(0,-.12,z),horse+Vector3(0,-.57,z+.18),.11,.11,"oil_bronze")
	beam(cart+Vector3(0,.24,-.5),cart+Vector3(0,1.42,-.5),.26,.21,"oil_bronze")
	sphere(cart+Vector3(0,1.58,-.5),Vector3(.28,.31,.27),"oil_bronze")
	origin = Vector3.ZERO

