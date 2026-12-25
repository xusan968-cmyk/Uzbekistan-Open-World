extends Node3D

const FLOOR_HEIGHT = 3.90
const WIDTH = 22.0
const DEPTH = 18.0
const GLASS = preload("res://game_office_glass.gdshader")

var office_floors: int
var entrance_side: float
var title: String
var cabin: Node3D
var solids: StaticBody3D
var finishes: Dictionary
var boxes: Dictionary = {}
var facade_panels: Dictionary = {}
var cube = BoxMesh.new()

func build(office_name: String,count: int,side: float,accent: Color) -> void:
	title = office_name
	office_floors = count
	entrance_side = side
	finishes = {
		"slab": finish(Color("a6a5a0")),
		"floor": finish(Color("c9c5b7")),
		"frame": finish(Color("2f3f49"),.34),
		"accent": finish(accent,.61),
		"glass": finish(Color(.64,.78,.84,.08),.22),
		"facade_blue": finish(Color("426676"),.28),
		"facade_slate": finish(Color("385363"),.31),
		"facade_soft": finish(Color("4f727e"),.31),
		"furniture": finish(Color("7c6754")),
		"screen": finish(Color("243c4b")),
		"leaf": finish(Color("557c63")),
		"light": finish(Color("fff1c9")),
	}
	var glass = ShaderMaterial.new()
	for key in finishes:
		finishes[key].resource_name=key
	glass.shader = GLASS
	finishes["glass"] = glass
	finishes["light"].emission_enabled = true
	finishes["light"].emission = Color("ffe1a4")
	finishes["light"].emission_energy_multiplier = .55
	solids = StaticBody3D.new()
	solids.name = "OfficeCollision"
	add_child(solids)
	for level in range(roof_index()+1):
		build_floor(level)
	build_shaft()
	add_entry()
	flush_boxes()
	flush_facade()
	build_cabin()

func roof_index() -> int:
	return office_floors+1

func floor_name(level: int) -> String:
	if level==0:
		return "1 этаж · Вестибюль"
	if level==roof_index():
		return "Крыша · Смотровая площадка"
	return "%d этаж · %s" % [level+1,"Панорамный зал" if level==office_floors else "Офисы"]

func landing(level: int) -> Vector3:
	return to_global(Vector3(8.45,level*FLOOR_HEIGHT+.035,-.2))

func cabin_point(level: float) -> Vector3:
	return to_global(Vector3(WIDTH*.5+1.5,level*FLOOR_HEIGHT,0))

func nearest_landing(point: Vector3) -> int:
	var level = roundi(to_local(point).y/FLOOR_HEIGHT)
	if level>=0 and level<=roof_index() and point.distance_to(landing(level))<2.15:
		return level
	return -1

func move_cabin(level: float) -> void:
	cabin.position.y = level*FLOOR_HEIGHT

func build_floor(level: int) -> void:
	var y = level*FLOOR_HEIGHT
	var is_roof = level==roof_index()
	add_box(Vector3(0,y-.10,0),Vector3(WIDTH+.30,.20,DEPTH+.28),"floor",true)
	add_box(Vector3(0,y-.16,0),Vector3(WIDTH+.50,.16,DEPTH+.50),"frame")
	if is_roof:
		guardrail(WIDTH*-.5,y,0,DEPTH)
		for z in [-5.28,5.28]:
			guardrail(WIDTH*.5,y,z,7.44)
		for z in [-DEPTH*.5,DEPTH*.5]:
			add_box(Vector3(0,y+.60,z),Vector3(WIDTH,1.20,.14),"glass",true)
			add_box(Vector3(0,y+1.20,z),Vector3(WIDTH,.07,.18),"frame")
		for x in [-7.4,6.0]:
			for z in [-6.6,6.6]:
				add_planter(Vector3(x,y,z))
		for x in [-6.0,0.0,5.0]:
			add_box(Vector3(x,y+.42,6.65),Vector3(1.8,.15,.45),"furniture",true)
			for support in [-.66,.66]:
				add_box(Vector3(x+support,y+.18,6.65),Vector3(.13,.36,.38),"frame")
		add_box(Vector3(9.22,y+2.92,0),Vector3(3.97,.24,3.64),"accent",true)
		for side in [-1.0,1.0]:
			add_box(Vector3(9.24,y+1.41,side*1.75),Vector3(3.75,2.82,.16),"frame",true)
		add_box(Vector3(10.96,y+2.78,0),Vector3(.24,.25,3.53),"frame")
		make_label("ЛИФТ",Vector3(7.22,y+2.94,0),-PI*.5,.0090)
	else:
		for side in [-1.0,1.0]:
			glaze_side(y,side,false,level==0 and side==entrance_side)
			glaze_side(y,side,true,side>0)
		for x in [-9.95,9.95]:
			for z in [-8.17,8.17]:
				add_box(Vector3(x,y+1.93,z),Vector3(.44,3.86,.40),"frame")
		for z in [-5.3,5.3]:
			add_box(Vector3(0,y+3.64,z),Vector3(15.5,.065,.23),"light")
		var light = OmniLight3D.new()
		light.position = Vector3(0,y+2.98,0)
		light.omni_range = 10.0
		light.light_energy = .85
		light.light_color = Color("fff0dc")
		light.distance_fade_enabled = true
		light.distance_fade_begin = 27
		light.distance_fade_length = 13
		add_child(light)
		if level==0:
			add_box(Vector3(-2.2,y+.58,-4*entrance_side),Vector3(4.7,1.16,1.23),"furniture",true)
			add_planter(Vector3(-7.9,y,6.0*entrance_side))
			add_planter(Vector3(7.8,y,6.0*entrance_side))
		elif level==office_floors:
			for z in [-6.0,6.0]:
				add_box(Vector3(-3.25,y+.43,z),Vector3(7,.62,.87),"accent",true)
			for x in [-7.7,6.7]:
				for z in [-6.95,6.95]:
					add_planter(Vector3(x,y,z))
		else:
			for x in [-6.8,-2.2,3.2]:
				for z in [-5.2,5.2]:
					add_desk(Vector3(x,y,z),signf(z))
	add_box(Vector3(WIDTH*.5,y+1.29,0),Vector3(.16,2.58,3.26),"frame",true)
	add_box(Vector3(WIDTH*.5-.087,y+1.32,0),Vector3(.026,2.22,2.45),"slab")
	add_box(Vector3(WIDTH*.5-.105,y+1.32,0),Vector3(.03,2.20,.037),"frame")
	add_box(Vector3(10.72,y+1.29,1.85),Vector3(.15,.40,.28),"accent")
	make_label("ЛИФТ · "+str(level+1) if not is_roof else "ЛИФТ · КРЫША",Vector3(10.61,y+2.75,0),-PI*.5,.0104)

func guardrail(x: float,y: float,z: float,length: float) -> void:
	add_box(Vector3(x,y+.60,z),Vector3(.14,1.20,length),"glass",true)
	add_box(Vector3(x,y+1.20,z),Vector3(.18,.07,length),"frame")

func glaze_side(y: float,side: float,along_z: bool,opening: bool) -> void:
	var span = DEPTH if along_z else WIDTH
	var edge = (WIDTH if along_z else DEPTH)*.5*side
	var middle = 1.66 if opening else 0.0
	var segments = [Vector2(-span*.5,-middle),Vector2(middle,span*.5)] if opening else [Vector2(-span*.5,span*.5)]
	for segment in segments:
		var center: float = (segment.x+segment.y)*.5
		var width: float = segment.y-segment.x
		var base = Vector3(edge,y,center) if along_z else Vector3(center,y,edge)
		var pane = Vector3(.10,3.39,width) if along_z else Vector3(width,3.39,.10)
		add_box(base+Vector3.UP*1.89,pane,"glass",true)
		var lower = Vector3(.15,.20,width) if along_z else Vector3(width,.20,.15)
		add_box(base+Vector3.UP*.10,lower,"accent")
		var count = maxi(1,ceili(width/2.65))
		var normal = Vector3(side,0,0) if along_z else Vector3(0,0,side)
		var angle = side*PI*.5 if along_z else (0.0 if side>0 else PI)
		for i in range(count+1):
			var offset = lerpf(segment.x,segment.y,float(i)/count)
			var pillar = Vector3(edge,y+1.91,offset) if along_z else Vector3(offset,y+1.91,edge)
			add_box(pillar,Vector3(.11,3.82,.11),"frame")
			if i<count:
				var pane_offset = offset+width/(count*2.0)
				var pane_center = Vector3(edge,y+1.89,pane_offset) if along_z else Vector3(pane_offset,y+1.89,edge)
				var finish_name = ["facade_blue","facade_slate","facade_blue","facade_soft"][posmod(i+roundi(y/FLOOR_HEIGHT)*3,4)]
				add_facade_panel(pane_center+normal*.057,Vector2(width/count-.092,3.39),angle,finish_name)
	if opening:
		var lintel = Vector3(edge,y+3.23,0) if along_z else Vector3(0,y+3.23,edge)
		var size = Vector3(.16,.53,3.32) if along_z else Vector3(3.32,.53,.16)
		add_box(lintel,size,"accent",true)

func add_desk(at: Vector3, direction: float) -> void:
	add_box(at+Vector3.UP*.76,Vector3(2.35,.11,.92),"furniture",true)
	for x in [-.92,.92]:
		add_box(at+Vector3(x,.39,0),Vector3(.10,.76,.72),"frame")
	add_box(at+Vector3(0,1.02,-direction*.23),Vector3(.69,.37,.10),"screen")
	add_box(at+Vector3(0,.86,-direction*.23),Vector3(.21,.12,.16),"frame")
	add_box(at+Vector3(0,.45,direction*.94),Vector3(.53,.12,.51),"accent")
	add_box(at+Vector3(0,.68,direction*1.20),Vector3(.49,.48,.10),"accent")
	add_box(at+Vector3(0,.23,direction*.94),Vector3(.09,.43,.09),"frame")

func add_planter(at: Vector3) -> void:
	add_box(at+Vector3.UP*.25,Vector3(.67,.50,.67),"furniture",true)
	add_box(at+Vector3.UP*.67,Vector3(.84,.55,.78),"leaf")
	add_box(at+Vector3(.12,1.04,-.09),Vector3(.57,.39,.64),"leaf")

func add_entry() -> void:
	var z = entrance_side*(DEPTH*.5+1.40)
	add_box(Vector3(0,-.071,z),Vector3(5.6,.14,3.8),"slab",true)
	add_box(Vector3(0,3.16,z),Vector3(6.8,.20,3.10),"accent")
	for x in [-3.02,3.02]:
		add_box(Vector3(x,1.52,z+entrance_side),Vector3(.19,3.04,.19),"frame",true)
	make_label(title,Vector3(0,3.53,z+entrance_side*1.63),0 if entrance_side>0 else PI,.020)
	make_label("ВХОД  /  ЛИФТ",Vector3(0,2.78,z+entrance_side*1.46),0 if entrance_side>0 else PI,.014)

func build_shaft() -> void:
	var height = roof_index()*FLOOR_HEIGHT+3.28
	add_box(Vector3(WIDTH*.5+1.54,height+.09,0),Vector3(3.21,.18,3.56),"frame")
	for x in [WIDTH*.5+.08,WIDTH*.5+3.03]:
		for z in [-1.65,1.65]:
			add_box(Vector3(x,height*.5,z),Vector3(.14,height,.15),"frame")
	for z in [-1.67,1.67]:
		add_box(Vector3(WIDTH*.5+1.54,height*.5,z),Vector3(3.01,height,.045),"glass")
	add_box(Vector3(WIDTH*.5+3.075,height*.5,0),Vector3(.025,height,3.31),"glass")
	for level in range(roof_index()+1):
		for z in [-1.67,1.67]:
			add_box(Vector3(WIDTH*.5+1.54,level*FLOOR_HEIGHT,z),Vector3(3.14,.11,.13),"frame")
		var y = level*FLOOR_HEIGHT+1.64
		add_facade_panel(Vector3(WIDTH*.5+3.102,y,0),Vector2(3.24,3.28),PI*.5,"facade_slate")
		for side in [-1.0,1.0]:
			add_facade_panel(Vector3(WIDTH*.5+1.54,y,side*1.706),Vector2(2.99,3.28),0 if side>0 else PI,"facade_blue")

func build_cabin() -> void:
	cabin = Node3D.new()
	cabin.name = "ElevatorCar"
	cabin.position.x = WIDTH*.5+1.5
	add_child(cabin)
	cab_box(Vector3(0,.07,0),Vector3(2.72,.14,2.87),"floor")
	cab_box(Vector3(0,2.78,0),Vector3(2.76,.17,2.90),"accent")
	for z in [-1.41,1.41]:
		cab_box(Vector3(0,1.42,z),Vector3(2.72,2.62,.040),"glass")
		cab_box(Vector3(0,1.0,z),Vector3(2.72,.075,.070),"frame")
	cab_box(Vector3(1.35,1.42,0),Vector3(.045,2.62,2.83),"glass")

func finish(color: Color,roughness: float=.83) -> StandardMaterial3D:
	var material = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material

func add_box(at: Vector3,size: Vector3,key: String,collision: bool=false) -> void:
	if not boxes.has(key):
		boxes[key] = []
	boxes[key].append(Transform3D(Basis.IDENTITY.scaled(size),at))
	if collision:
		var collider = CollisionShape3D.new()
		var shape = BoxShape3D.new()
		shape.size = size
		collider.shape = shape
		collider.position = at
		solids.add_child(collider)

func flush_boxes() -> void:
	for key in boxes:
		var batch = MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = cube
		batch.instance_count = boxes[key].size()
		for i in range(batch.instance_count):
			batch.set_instance_transform(i,boxes[key][i])
		var group = MultiMeshInstance3D.new()
		group.multimesh = batch
		group.material_override = finishes[key]
		if key in ["glass","light"]:
			group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(group)
	boxes.clear()

func add_facade_panel(at: Vector3,size: Vector2,facing: float,material: String) -> void:
	if not facade_panels.has(material):
		facade_panels[material] = []
	var orientation = Basis(Vector3.UP,facing)*Basis.from_scale(Vector3(size.x,size.y,1.0))
	facade_panels[material].append(Transform3D(orientation,at))

# Opaque outward-facing faces are culled from inside. The glass and its
# collision shapes remain separate from the facade.
func flush_facade() -> void:
	var pane = QuadMesh.new()
	pane.size = Vector2.ONE
	for material in facade_panels:
		var batch = MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = pane
		batch.instance_count = facade_panels[material].size()
		for i in range(batch.instance_count):
			batch.set_instance_transform(i,facade_panels[material][i])
		var section = MultiMeshInstance3D.new()
		section.multimesh = batch
		section.material_override = finishes[material]
		section.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(section)
	facade_panels.clear()

func cab_box(at: Vector3,size: Vector3,key: String) -> void:
	var part = MeshInstance3D.new()
	part.mesh = cube
	part.material_override = finishes[key]
	part.scale = size
	part.position = at
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cabin.add_child(part)

func make_label(value: String,at: Vector3,angle: float,scale: float) -> void:
	var sign = Label3D.new()
	sign.text = value
	sign.pixel_size = scale
	sign.font_size = 32
	sign.outline_size = 7
	sign.modulate = Color("e9f5ef")
	sign.position = at
	sign.rotation.y = angle
	add_child(sign)
