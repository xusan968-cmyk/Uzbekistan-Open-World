extends "res://game_office_tower.gd"

const HOME_LEVEL = 4
const RIDE_TIME = 3.35
const DOOR_TIME = .62
var travelling = false
var from_level = 0
var to_level = HOME_LEVEL
var ride_elapsed = 0.0
var doors: Dictionary = {}

func install() -> void:
	build("ЖИЛОЙ ДОМ",HOME_LEVEL,1.0,Color("a37361"))
	for level in [0,HOME_LEVEL]:
		var leaves: Array[MeshInstance3D] = []
		for side in [-1.0,1.0]:
			var leaf = MeshInstance3D.new()
			var mesh = BoxMesh.new()
			mesh.size = Vector3(.09,2.22,1.393)
			leaf.mesh = mesh
			leaf.position = Vector3(10.71,level*FLOOR_HEIGHT+1.16,side*.70)
			leaf.material_override = finishes["slab"]
			add_child(leaf)
			leaves.append(leaf)
		doors[level] = leaves

func roof_index() -> int:
	return HOME_LEVEL

func floor_name(level: int) -> String:
	if level==0: return "1 этаж · Подъезд"
	if level==HOME_LEVEL: return "5 этаж · Квартира"
	return "%d этаж" % (level+1)

func nearest_landing(point: Vector3) -> int:
	var level = super.nearest_landing(point)
	return level if level in [0,HOME_LEVEL] else -1

func prompt(point: Vector3) -> String:
	if nearest_landing(point)==0 and not preload("res://game_session.gd").owns_home(get_tree().current_scene.scene_file_path):
		return "F   Купить жильё · 5000"
	if travelling: return "Лифт · "+floor_name(to_level)
	var level = nearest_landing(point)
	if level<0: return ""
	return "F   Лифт · "+floor_name(HOME_LEVEL if level==0 else 0)

func start_ride(world: Node3D) -> bool:
	if travelling or not world.player.active: return false
	var occupant: CharacterBody3D = world.player
	var level = nearest_landing(occupant.global_position)
	if level<0: return false
	if level==0 and not preload("res://game_session.gd").owns_home(world.scene_file_path):
		preload("res://game_housing.gd").purchase(world)
		return true
	from_level = level
	to_level = HOME_LEVEL if from_level==0 else 0
	ride_elapsed = 0.0
	travelling = true
	move_cabin(float(from_level))
	occupant.set_seated(true)
	occupant.global_position = cabin_point(float(from_level))+Vector3.UP*.14
	var equipment = world.get("weapons")
	if equipment!=null:
		equipment.release_trigger()
		equipment.mount.hide()
	return true

func animate_ride(delta: float,world: Node3D,camera: Camera3D) -> bool:
	if not travelling: return false
	ride_elapsed += delta
	var departure = smoothstep(0.0,.17,ride_elapsed)*(1.0-smoothstep(.30,DOOR_TIME,ride_elapsed))
	var arrival = smoothstep(RIDE_TIME-DOOR_TIME,RIDE_TIME,ride_elapsed)
	set_doors(from_level,departure)
	set_doors(to_level,arrival)
	var progress = smoothstep(DOOR_TIME,RIDE_TIME-DOOR_TIME,ride_elapsed)
	var level = lerpf(float(from_level),float(to_level),progress)
	move_cabin(level)
	var cab = cabin_point(level)
	world.player.global_position = cab+Vector3.UP*.14
	camera.global_position = cab+Vector3(-.58,1.60,.69)
	camera.look_at(camera.global_position+Vector3(1,-.10,-.37))
	world.hud.interaction.text = "Лифт · "+floor_name(roundi(level))
	if ride_elapsed>=RIDE_TIME:
		travelling = false
		world.player.stand_at(landing(to_level))
		world.yaw = PI*.5
		world.pitch = -.18
		set_doors(from_level,0.0)
		set_doors(to_level,.0)
	return true

func set_doors(level: int,opening: float) -> void:
	var leaves: Array = doors[level]
	for i in leaves.size():
		leaves[i].position.z = (1.0 if i>0 else -1.0)*(.70+opening*.74)

func build_floor(level: int) -> void:
	var y = float(level)*FLOOR_HEIGHT
	if level==0:
		finishes["brick"] = finish(Color("bb9686"),.88)
		finishes["plaster"] = finish(Color("e0d4b9"),.84)
		finishes["linen"] = finish(Color("c0c9cc"),.94)
		finishes["cloth"] = finish(Color("476c75"),.91)
		finishes["kitchen"] = finish(Color("5c7778"),.64)
		finishes["oak"] = finish(Color("ae855f"),.77)
		finishes["balcony"] = finish(Color("6e5758"),.82)
	add_box(Vector3(0,y-.107,0),Vector3(WIDTH+.15,.214,DEPTH+.10),"floor",true)
	add_box(Vector3(0,y-.185,0),Vector3(WIDTH+.47,.17,DEPTH+.47),"balcony")
	for side in [-1.0,1.0]:
		window_wall(y,side,false,level==0 and side>0.0,level==HOME_LEVEL)
		window_wall(y,side,true,false,level==HOME_LEVEL)
	add_box(Vector3(10.99,y+1.43,0),Vector3(.24,2.82,3.14),"frame",true)
	add_box(Vector3(10.67,y+1.10,1.76),Vector3(.16,.34,.23),"light")
	make_label("ЛИФТ · "+str(level+1),Vector3(10.62,y+2.67,0),-PI*.5,.0104)
	if level==0:
		lobby(y)
	elif level==HOME_LEVEL:
		furnish(y)
		add_box(Vector3(0,y+FLOOR_HEIGHT-.10,0),Vector3(22.34,.27,18.34),"balcony",true)
		add_box(Vector3(0,y+FLOOR_HEIGHT+.05,0),Vector3(21.85,.075,17.81),"slab")
	if level in [0,HOME_LEVEL]:
		for x in [-5.0,4.65]:
			var lamp = OmniLight3D.new()
			lamp.position = Vector3(x,y+2.70,0)
			lamp.light_color = Color("fff0d8")
			lamp.light_energy = .92
			lamp.omni_range = 9.4
			lamp.distance_fade_enabled = true
			lamp.distance_fade_begin = 19
			lamp.distance_fade_length = 14
			add_child(lamp)

func window_wall(y: float,side: float,along_z: bool,lobby_door: bool,top: bool) -> void:
	var extent = DEPTH if along_z else WIDTH
	wall_strip(0,y+3.44,extent,.91,side,along_z,"brick",true)
	for half in [-1.0,1.0]:
		var edge = half*(extent*.5-1.20)
		wall_strip(edge,y+1.69,2.41,3.37,side,along_z,"brick",true)
		if lobby_door:
			var leave = 1.73
			var half_length = extent*.5-2.38-leave
			wall_strip(half*(leave+half_length*.5),y+.46,half_length,.92,side,along_z,"brick",true)
		else:
			wall_strip(half*extent*.25,y+.46,extent*.5,.92,side,along_z,"brick",true)
	for position in [-5.5,-2.64,2.64,5.5]:
		if absf(position)<extent*.5-1.7:
			wall_strip(position,y+1.89,.14,2.03,side,along_z,"frame",false)
	for half in [-1.0,1.0]:
		var opening = extent*.5-2.40
		var gap = 1.68 if lobby_door else 0.06
		var width = opening-gap
		wall_strip(half*(gap+width*.5),y+1.94,width,1.94,side,along_z,"glass",true)
	var border = side*(WIDTH*.5+.05 if along_z else DEPTH*.5+.05)
	if along_z and side>0:
		wall_strip(0,y+1.93,3.14,2.0,side,along_z,"frame",false)
	elif top:
		var size = Vector3(.10,.095,7.2) if along_z else Vector3(7.2,.095,.10)
		add_box(Vector3(border,y+1.03,0) if along_z else Vector3(0,y+1.03,border),size,"balcony")

func wall_strip(position: float,y: float,length: float,height: float,side: float,along_z: bool,key: String,collision: bool) -> void:
	var wall = side*(WIDTH*.5 if along_z else DEPTH*.5)
	var at = Vector3(wall,y,position) if along_z else Vector3(position,y,wall)
	var dimensions = Vector3(.22,height,length) if along_z else Vector3(length,height,.22)
	add_box(at,dimensions,key,collision)

func lobby(y: float) -> void:
	for x in [-6.2,5.8]:
		add_planter(Vector3(x,y,5.4))
	add_box(Vector3(-5.5,y+.35,-6.42),Vector3(5.10,.71,.68),"oak",true)
	for row in [0,1]:
		for slot in range(6):
			add_box(Vector3(-6.8+slot*.48,y+1.42+row*.41,-8.81),Vector3(.42,.33,.21),"balcony")
			add_box(Vector3(-6.8+slot*.48,y+1.51+row*.41,-8.68),Vector3(.23,.038,.04),"frame")
	add_box(Vector3(0,y+.015,5.27),Vector3(4.33,.026,2.19),"cloth")

func furnish(y: float) -> void:
	# Open-plan living room with two doors to the bedroom and bathroom.
	for z in [-7.06,-1.55]:
		add_box(Vector3(-2.6,y+1.40,z),Vector3(.19,2.80,2.76),"plaster",true)
	add_box(Vector3(-6.8,y+1.42,1.60),Vector3(8.2,2.84,.20),"plaster",true)
	add_box(Vector3(-8.45,y+.275,-6.04),Vector3(2.75,.55,2.90),"oak",true)
	add_box(Vector3(-8.45,y+.60,-6.04),Vector3(2.68,.20,2.80),"linen")
	add_box(Vector3(-8.45,y+.73,-5.67),Vector3(2.685,.082,1.92),"cloth")
	for x in [-8.98,-7.90]:
		add_box(Vector3(x,y+.74,-7.02),Vector3(.78,.16,.54),"linen")
	add_box(Vector3(-8.44,y+.84,-7.66),Vector3(2.82,1.22,.16),"oak")
	add_box(Vector3(-4.08,y+1.06,-7.56),Vector3(2.25,2.12,.78),"oak",true)
	add_box(Vector3(-4.08,y+1.11,-7.13),Vector3(.035,2.02,.018),"frame")
	add_box(Vector3(5.90,y+.51,-7.98),Vector3(6.17,1.02,1.11),"kitchen",true)
	add_box(Vector3(5.90,y+1.055,-7.98),Vector3(6.26,.11,1.14),"linen")
	add_box(Vector3(4.67,y+1.125,-7.91),Vector3(.94,.03,.61),"frame")
	add_box(Vector3(2.10,y+.47,-5.11),Vector3(2.86,.94,1.27),"oak",true)
	add_box(Vector3(2.10,y+.98,-5.11),Vector3(2.96,.09,1.35),"linen")
	add_box(Vector3(4.00,y+.45,4.89),Vector3(4.50,.79,1.40),"cloth",true)
	add_box(Vector3(4.00,y+.92,5.49),Vector3(4.50,.76,.38),"cloth")
	for x in [1.93,6.06]:
		add_box(Vector3(x,y+.65,4.96),Vector3(.31,.64,1.22),"cloth")
	add_box(Vector3(4.05,y+.013,2.82),Vector3(5.1,.021,3.12),"linen")
	add_box(Vector3(4.05,y+.38,2.24),Vector3(2.81,.12,1.12),"oak",true)
	for x in [3.03,5.11]:
		add_box(Vector3(x,y+.19,2.24),Vector3(.19,.39,.60),"oak")
	add_box(Vector3(4.04,y+.47,-.03),Vector3(3.90,.42,.49),"oak",true)
	add_box(Vector3(4.04,y+1.18,-.04),Vector3(2.64,1.23,.13),"screen")
	for wall_side in [-1.0,1.0]:
		add_box(Vector3(7.08,y+1.43,wall_side*5.30),Vector3(.18,2.86,7.36),"plaster",true)
		add_box(Vector3(7.08,y+1.257,wall_side*1.56),Vector3(.21,2.51,.15),"oak")
	add_box(Vector3(7.08,y+2.63,0),Vector3(.26,.30,3.31),"oak",true)
	make_label("КВАРТИРА  51",Vector3(7.25,y+2.63,0),PI*.5,.009)
	for x in [-8.25,8.0]:
		add_planter(Vector3(x,y,7.02))
