extends Node3D

const WAGON_LENGTH = 18.4
const WAGON_STEP = 18.8
const WAGON_COUNT = 4
const DOOR_X = [-6.65,-2.23,2.23,6.65]

var batches: Dictionary = {}
var doors: Array[Dictionary] = []
var destination_signs: Array[Label3D] = []
var headlights: Array[Node3D] = []
var tail_lights: Array[Node3D] = []
var materials: Dictionary = {}
var open_amount = -1.0
var platform_side = 1.0
var route_number = "4А"
var wagons: Array[Node3D] = []

func build(side: float,number: String = "4А") -> void:
	platform_side = side
	route_number = number
	var colors = {
		"shell":"d9e2e5","belt":"214369","accent":"cf3245","door":"e6ecec","underside":"263445",
		"floor":"7b888b","trim":"192632","visor":"294653","seat":"184e7c","rails":"c3b58b",
		"light":"def4ff","marker":"f73947","door_button":"64efbd","rubber":"141c26","cabin":"eef0eb"
	}
	for key in colors:
		var surface = StandardMaterial3D.new()
		surface.albedo_color = Color(colors[key])
		surface.roughness = .42 if key in ["shell","visor","door"] else .71
		surface.metallic = .30 if key in ["shell","rails"] else .0
		if key in ["light","marker","door_button"]:
			surface.emission_enabled = true
			surface.emission = surface.albedo_color
			surface.emission_energy_multiplier = 1.65
		materials[key] = surface
	var glass = StandardMaterial3D.new()
	glass.albedo_color = Color(.22,.43,.54,.30)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass.roughness = .23
	materials["glass"] = glass
	for i in WAGON_COUNT:
		var wagon = Node3D.new()
		wagon.name = "Wagon%d" % (i+1)
		wagon.position.x = (float(i)-1.5)*WAGON_STEP
		add_child(wagon)
		wagons.append(wagon)
		make_wagon(wagon,i)
	flush_parts()

func make_wagon(wagon: Node3D,index: int) -> void:
	var cab_end = -1.0 if index==0 else (1.0 if index==WAGON_COUNT-1 else 0.0)
	part(wagon,Vector3(0,.76,0),Vector3(WAGON_LENGTH-.16,.76,2.64),"underside")
	part(wagon,Vector3(0,1.24,0),Vector3(WAGON_LENGTH-.11,.20,2.94),"floor")
	part(wagon,Vector3(0,3.91,0),Vector3(WAGON_LENGTH-.18,.33,2.76),"shell")
	part(wagon,Vector3(0,4.09,0),Vector3(WAGON_LENGTH-.62,.14,2.34),"shell")
	for vent_x in [-4.6,4.6]:
		part(wagon,Vector3(vent_x,4.19,0),Vector3(2.46,.12,1.12),"underside")
	for side in [-1.0,1.0]:
		var z = side*1.47
		part(wagon,Vector3(0,1.46,z),Vector3(WAGON_LENGTH-.20,.30,.12),"belt")
		part(wagon,Vector3(0,3.69,z),Vector3(WAGON_LENGTH-.20,.36,.14),"shell")
		part(wagon,Vector3(0,3.49,z+side*.022),Vector3(WAGON_LENGTH-.22,.088,.12),"accent")
		var boundaries = [-9.05]
		for doorway in DOOR_X: boundaries.append_array([doorway-.76,doorway+.76])
		boundaries.append(9.05)
		for j in range(0,boundaries.size()-1,2):
			var start: float = boundaries[j]
			var finish: float = boundaries[j+1]
			var mid = (start+finish)*.5
			var width = finish-start
			part(wagon,Vector3(mid,2.02,z),Vector3(width,.83,.14),"shell")
			var glazed_width = width-.27
			part(wagon,Vector3(mid,2.90,z+side*.043),Vector3(glazed_width,.72,.06),"glass")
			for edge in [-1.0,1.0]:
				part(wagon,Vector3(mid+edge*(width-.135)*.5,2.93,z),Vector3(.135,.98,.11),"belt")
			part(wagon,Vector3(mid,3.34,z),Vector3(width,.16,.11),"belt")
			part(wagon,Vector3(mid,2.49,z),Vector3(width,.18,.11),"belt")
			if j>0 and j<boundaries.size()-2:
				part(wagon,Vector3(mid,1.64,side*1.12),Vector3(width-.21,.15,.48),"seat")
				part(wagon,Vector3(mid,1.92,side*1.31),Vector3(width-.21,.48,.14),"seat")
		for x in DOOR_X:
			make_door(wagon,x,z,side)
			part(wagon,Vector3(x,3.33,side*1.16),Vector3(.87,.15,.06),"trim")
		for x in [-6.1,6.1]:
			part(wagon,Vector3(x,.43,side*.86),Vector3(1.61,.55,.38),"underside")
			for axle in [-.57,.57]:
				part(wagon,Vector3(x+axle,.26,side*.82),Vector3(.61,.51,.23),"rubber")
		part(wagon,Vector3(0,3.77,side*.88),Vector3(17.53,.062,.11),"light")
		for x in [-4.45,0.0,4.45]:
			part(wagon,Vector3(x,2.54,side*.78),Vector3(.044,2.43,.044),"rails")
	for end in [-1.0,1.0]:
		if end==cab_end: make_cab(wagon,end)
		else: make_gangway(wagon,end)

func make_door(wagon: Node3D,x: float,z: float,side: float) -> void:
	for leaf_sign in [-1.0,1.0]:
		var leaf = Node3D.new()
		leaf.position = Vector3(x+leaf_sign*.37,0.0,z+side*.064)
		wagon.add_child(leaf)
		part(leaf,Vector3(0,1.92,0),Vector3(.727,1.10,.098),"door")
		part(leaf,Vector3(0,2.86,0),Vector3(.54,.77,.060),"glass")
		part(leaf,Vector3(0,3.34,0),Vector3(.727,.20,.098),"door")
		for rim in [-.319,.319]:
			part(leaf,Vector3(rim,2.87,0),Vector3(.067,.79,.105),"belt")
		part(leaf,Vector3(-leaf_sign*.20,2.26,side*.06),Vector3(.075,.075,.033),"door_button")
		if side==platform_side: doors.append({"node":leaf,"x":leaf.position.x,"sign":leaf_sign})

func make_gangway(wagon: Node3D,end: float) -> void:
	var x = end*9.18
	for side in [-1.0,1.0]:
		part(wagon,Vector3(x,2.50,side*1.04),Vector3(.21,2.56,.83),"belt")
		part(wagon,Vector3(x+end*.22,2.55,side*.62),Vector3(.52,2.46,.21),"rubber")
	part(wagon,Vector3(x+end*.20,3.70,0),Vector3(.56,.19,1.44),"rubber")
	part(wagon,Vector3(x+end*.19,1.36,0),Vector3(.55,.12,1.30),"floor")

func make_cab(wagon: Node3D,end: float) -> void:
	var x = end*9.21
	part(wagon,Vector3(x,1.88,0),Vector3(.20,1.04,2.73),"shell")
	part(wagon,Vector3(x+end*.105,2.48,0),Vector3(.16,.15,2.64),"accent")
	part(wagon,Vector3(x,3.06,0),Vector3(.26,1.12,2.70),"trim")
	part(wagon,Vector3(x+end*.148,3.07,0),Vector3(.088,.72,2.19),"visor")
	part(wagon,Vector3(x,3.75,0),Vector3(.22,.30,2.62),"shell")
	for side in [-1.0,1.0]:
		var frame = MeshInstance3D.new()
		var bevel = BoxMesh.new()
		bevel.size = Vector3(.40,1.44,.25)
		frame.mesh = bevel
		frame.material_override = materials["shell"]
		frame.position = Vector3(x-end*.075,2.90,side*1.35)
		frame.rotation.y = side*end*.42
		wagon.add_child(frame)
	var white = Node3D.new()
	var red = Node3D.new()
	wagon.add_child(white)
	wagon.add_child(red)
	for z in [-1.13,1.13]:
		part(white,Vector3(x+end*.17,2.26,z),Vector3(.074,.105,.28),"light")
		part(red,Vector3(x+end*.17,2.07,z),Vector3(.075,.081,.145),"marker")
	headlights.append(white)
	tail_lights.append(red)
	var sign = Label3D.new()
	sign.font_size = 32
	sign.pixel_size = .006
	sign.outline_size = 0
	sign.modulate = Color("ccefff")
	sign.rotation.y = end*PI*.5
	sign.position = Vector3(x+end*.186,3.47,0)
	wagon.add_child(sign)
	destination_signs.append(sign)

func part(parent: Node3D,at: Vector3,dimensions: Vector3,finish: String) -> void:
	if not batches.has(parent): batches[parent] = {}
	if not batches[parent].has(finish): batches[parent][finish] = []
	batches[parent][finish].append(Transform3D(Basis.from_scale(dimensions),at))

func flush_parts() -> void:
	var box = BoxMesh.new()
	box.size = Vector3.ONE
	for parent in batches:
		for finish in batches[parent]:
			var transforms: Array = batches[parent][finish]
			var group = MultiMesh.new()
			group.transform_format = MultiMesh.TRANSFORM_3D
			group.mesh = box
			group.instance_count = transforms.size()
			for i in transforms.size(): group.set_instance_transform(i,transforms[i])
			var mesh = MultiMeshInstance3D.new()
			mesh.multimesh = group
			mesh.material_override = materials[finish]
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mesh.visibility_range_end = 138.0
			parent.add_child(mesh)
	batches.clear()

func set_doors(amount: float) -> void:
	if is_equal_approx(open_amount,amount): return
	open_amount = amount
	for item in doors: item.node.position.x = float(item.x)+float(item.sign)*.72*amount

func set_destination(heading: int,station: String) -> void:
	for index in destination_signs.size():
		var front = index==int(heading>0)
		headlights[index].visible = front
		tail_lights[index].visible = not front
		destination_signs[index].text = route_number+"  "+station if front else route_number


func sample(curve: Curve3D,progress: float,length: float,loop: bool) -> Vector3:
	return curve.sample_baked(fposmod(progress,length) if loop else clampf(progress,0.0,length))

func track_pose(curve: Curve3D,progress: float,length: float,loop: bool) -> Transform3D:
	var at = sample(curve,progress,length,loop)
	var heading = (sample(curve,progress+2.5,length,loop)-sample(curve,progress-2.5,length,loop)).normalized()
	return Transform3D(Basis(heading,Vector3.UP,heading.cross(Vector3.UP)),at)

func pose_on_route(curve: Curve3D,progress: float,loop: bool) -> void:
	var length = curve.get_baked_length()
	global_transform = track_pose(curve,progress,length,loop)
	for i in wagons.size():
		wagons[i].global_transform = track_pose(curve,progress+(float(i)-1.5)*WAGON_STEP,length,loop)

func nearest_door(from_x: float) -> float:
	var nearest = 0.0
	var best = INF
	for i in WAGON_COUNT:
		var center = (float(i)-1.5)*WAGON_STEP
		for door_x in DOOR_X:
			var x: float = center+door_x
			var gap = absf(x-from_x)
			if gap<best:
				best = gap
				nearest = x
	return nearest

func passenger_position(door_x: float,height: float) -> Vector3:
	var car = clampi(roundi(door_x/WAGON_STEP+1.5),0,WAGON_COUNT-1)
	var center = (float(car)-1.5)*WAGON_STEP
	return wagons[car].to_global(Vector3(door_x-center,height,0.0))
