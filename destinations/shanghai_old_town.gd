extends Node3D

const YUYUAN := Vector3(-288, 0, -100)
const OLD_STREET := Vector3(-289, 0, 57)
const TIANZIFANG := Vector3(-518, 0, 125)
const PLACES := [
	{"name": "Сад Юйюань", "icon": "garden", "at": YUYUAN + Vector3(0, .14, 59)},
	{"name": "Старая улица Шанхая", "icon": "store", "at": OLD_STREET + Vector3(82, .14, 0)},
	{"name": "Тяньцзыфан", "icon": "office", "at": TIANZIFANG + Vector3(77, .14, 0)},
]
const SITES := [
	Rect2(-348, -162, 120, 153),
	Rect2(-390, 24, 185, 66),
	Rect2(-590, 70, 184, 112),
]

var layout: Node3D
var stone: StandardMaterial3D
var plaster: StandardMaterial3D
var tile: StandardMaterial3D
var red: StandardMaterial3D
var cedar: StandardMaterial3D
var brass: StandardMaterial3D
var water: StandardMaterial3D
var lantern: StandardMaterial3D
var glass: StandardMaterial3D
var greenery: StandardMaterial3D
var blossoms: StandardMaterial3D
var brick: Array[StandardMaterial3D] = []
var blocks: Dictionary = {}
var colliders: StaticBody3D

static func site_at(position: Vector2, margin: float = 0.0) -> int:
	for index in SITES.size():
		if SITES[index].grow(margin).has_point(position):
			return index
	return -1

func install(city: Node3D) -> void:
	layout = city
	stone = layout._make_mat(Color("898078"), .93)
	plaster = layout._make_mat(Color("d6c7a8"), .9)
	tile = layout._make_mat(Color("323b40"), .77)
	red = layout._make_mat(Color("8e382b"), .76)
	cedar = layout._make_mat(Color("5d3b2b"), .86)
	brass = layout._make_mat(Color("ce9b57"), .55)
	water = layout._make_mat(Color("3c7a73"), .27)
	lantern = layout._make_mat(Color("d84a30"), .5, Color("f57c41"), .48)
	glass = layout._make_mat(Color("536865"), .3)
	greenery = layout._make_mat(Color("4f693a"), .91)
	blossoms = layout._make_mat(Color("c67f85"), .88)
	for tint in ["a3725b", "835a4c", "966951", "b58365"]:
		brick.append(layout._make_mat(Color(tint), .9))
	build_yuyuan()
	build_old_street()
	build_tianzifang()

func district(title: String, at: Vector3) -> Node3D:
	var area := Node3D.new()
	area.name = title
	area.position = at
	add_child(area)
	colliders = StaticBody3D.new()
	colliders.name = "Collision"
	area.add_child(colliders)
	return area

func box(at: Vector3, size: Vector3, material: Material, solid := false, yaw := 0.0) -> void:
	var rotation := Basis(Vector3.UP, yaw)
	if not blocks.has(material):
		blocks[material] = []
	blocks[material].append(Transform3D(rotation.scaled_local(size), at))
	if solid:
		var shape := BoxShape3D.new()
		shape.size = size
		var collision := CollisionShape3D.new()
		collision.shape = shape
		collision.transform = Transform3D(rotation, at)
		colliders.add_child(collision)

func finish(area: Node3D) -> void:
	var unit := BoxMesh.new()
	unit.size = Vector3.ONE
	for material in blocks:
		layout._create_multimesh(area, "Details", unit, material, blocks[material])
	blocks.clear()

func paving(at: Vector2, size: Vector2) -> void:
	box(Vector3(at.x, .065, at.y), Vector3(size.x, .13, size.y), stone, true)

func segment(from: Vector2, to: Vector2, y: float, width: float, thickness: float, material: Material, solid := false) -> void:
	var direction := to - from
	var center := (from + to) * .5
	box(Vector3(center.x, y, center.y), Vector3(width, thickness, direction.length() + width * .65),
		material, solid, atan2(direction.x, direction.y))

func roof(parent: Node3D, at: Vector3, width: float, depth: float, rise: float) -> void:
	# Raised corners and a long ridge on the dark tiled roofs.
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := width * .5 + .5
	var eave := depth * .5 + .5
	for side in [-1.0, 1.0]:
		for section in 8:
			var left := float(section) / 4.0 - 1.0
			var right := left + .25
			var outer_left := Vector3(left * half, pow(absf(left), 3.0) * rise * .23, side * eave)
			var outer_right := Vector3(right * half, pow(absf(right), 3.0) * rise * .23, side * eave)
			var ridge_left := Vector3(left * half * .89, rise, 0)
			var ridge_right := Vector3(right * half * .89, rise, 0)
			var face := [outer_left, outer_right, ridge_left, ridge_left, outer_right, ridge_right]
			if side > 0:
				face.reverse()
			for vertex in face:
				mesh.add_vertex(vertex)
		for end in [-1.0, 1.0]:
			var ridge_end := Vector3(end * half * .89, rise, 0)
			var eave_end := Vector3(end * half, rise * .23, side * eave)
			var cap_center := Vector3(end * half, rise * .23, 0)
			var outer_base := Vector3(end * half, 0, side * eave)
			var center_base := Vector3(end * half, 0, 0)
			var edge := [ridge_end, eave_end, cap_center,
				eave_end, outer_base, center_base, eave_end, center_base, cap_center]
			if side == end:
				edge.reverse()
			for vertex in edge:
				mesh.add_vertex(vertex)
	mesh.generate_normals()
	var surface := MeshInstance3D.new()
	surface.position = at
	surface.mesh = mesh.commit()
	surface.material_override = tile
	parent.add_child(surface)
	box(at + Vector3(0, rise, 0), Vector3(width * .94, .24, .30), tile)

func plaque(parent: Node3D, chinese: String, latin: String, at: Vector3, yaw := 0.0, scale := .009) -> void:
	var text := chinese if layout.chinese_font else latin
	var sign := Label3D.new()
	sign.text = text
	sign.font = layout.chinese_font if layout.chinese_font else ThemeDB.fallback_font
	sign.font_size = 54
	sign.pixel_size = scale
	sign.outline_size = 4
	sign.modulate = Color("ffe0a6")
	sign.position = at
	sign.rotation.y = yaw
	sign.visibility_range_end = 110.0
	parent.add_child(sign)

func stone_wall(from: Vector2, to: Vector2) -> void:
	segment(from, to, 1.12, .44, 2.24, plaster, true)
	segment(from, to, 2.30, .66, .18, tile)

func gate(area: Node3D, at: Vector3, width: float, title: String, latin: String, yaw := 0.0) -> void:
	var entrance := Node3D.new()
	entrance.position = at
	entrance.rotation.y = yaw
	area.add_child(entrance)
	var local_rotation := Basis(Vector3.UP, yaw)
	for side in [-1.0, 1.0]:
		var offset := local_rotation * Vector3(side * width * .5, 0, 0)
		box(at + offset + Vector3.UP * 2.0, Vector3(.6, 4.0, .6), red, true, yaw)
		box(at + offset + Vector3.UP * .22, Vector3(.86, .44, .86), stone, true, yaw)
	box(at + Vector3.UP * 4.02, Vector3(width + 1.5, .56, .68), red, false, yaw)
	var canopy: MeshInstance3D = layout._build_hip_roof(width + 1.65, 2.5, .88, .48, tile)
	canopy.position.y = 4.29
	entrance.add_child(canopy)
	plaque(entrance, title, latin, Vector3(0, 4, .37), 0, .012)

func build_yuyuan() -> void:
	var area := district("YuyuanGarden", YUYUAN)
	paving(Vector2(0, 71), Vector2(6, 39))
	paving(Vector2(0, 43), Vector2(71, 6))
	paving(Vector2(0, -35), Vector2(77, 5))
	paving(Vector2(-36, 5), Vector2(5, 80))
	paving(Vector2(36, 5), Vector2(5, 80))
	paving(Vector2(0, 51), Vector2(6, 22))
	gate(area, Vector3(0, .13, 54), 6.0, "豫园", "Yuyuan Garden")
	stone_wall(Vector2(-54, 54), Vector2(-4, 54))
	stone_wall(Vector2(4, 54), Vector2(54, 54))
	stone_wall(Vector2(-54, -57), Vector2(54, -57))
	for side in [-1, 1]:
		stone_wall(Vector2(54 * side, -57), Vector2(54 * side, 54))

	box(Vector3(0, .026, 0), Vector3(63, .05, 44), water)
	for side in [-1, 1]:
		box(Vector3(0, .08, side * 22), Vector3(63.7, .16, .76), stone)
		box(Vector3(side * 31.5, .08, 0), Vector3(.76, .16, 44), stone)
	var crossing := PackedVector2Array([
		Vector2(-36, 5), Vector2(-22, 5), Vector2(-11, -3), Vector2(0, -3),
		Vector2(10, 5), Vector2(23, 5), Vector2(36, -3),
	])
	for i in range(1, crossing.size()):
		var from := crossing[i - 1]
		var to := crossing[i]
		segment(from, to, .12, 3.1, .24, plaster, true)
		var normal := (to - from).normalized().orthogonal()
		for side in [-1, 1]:
			var inset := (to - from).normalized() * .48
			var offset: Vector2 = normal * side * 1.54
			segment(from + inset + offset, to - inset + offset, .64, .16, .59, stone, true)

	pavilion(area, Vector3(12, .13, -43))
	pavilion(area, Vector3(-29, .13, 35), .72)
	garden_planting(area)
	finish(area)

func pavilion(area: Node3D, at: Vector3, scale := 1.0) -> void:
	box(at + Vector3.UP * .04, Vector3(12, .16, 10) * Vector3(scale, 1, scale), stone, true)
	for x in [-4.4, 4.4]:
		for z in [-3.5, 3.5]:
			box(at + Vector3(x, 1.75, z) * scale, Vector3(.40, 3.5, .40) * scale, red, true)
			box(at + Vector3(x, 2.95, z * .91) * scale, Vector3(.42, .63, .42) * scale, lantern)
	box(at + Vector3.UP * (3.5 * scale), Vector3(10.5, .30, 8.0) * scale, red)
	roof(area, at + Vector3.UP * (3.71 * scale), 11.6 * scale, 8.9 * scale, 1.7 * scale)
	roof(area, at + Vector3.UP * (5.0 * scale), 7.4 * scale, 6.0 * scale, 1.14 * scale)

func garden_planting(area: Node3D) -> void:
	var rock := SphereMesh.new()
	rock.radial_segments = 7
	rock.rings = 3
	var rocks: Array = []
	for index in 15:
		var x := -21.0 + float(index % 5) * 2.7
		var z := -25.5 - float(index / 5) * 2.1
		var scale := Vector3(2.8, 1.4 + (index * 7 % 8) * .56, 2.2)
		rocks.append(Transform3D(Basis(Vector3.UP, index * .7).scaled_local(scale), Vector3(x, scale.y * .43, z)))
	layout._create_multimesh(area, "Rockery", rock, stone, rocks)
	var leaves: Array = []
	var flowers: Array = []
	var positions := [Vector2(-45, -40), Vector2(-44, -15), Vector2(-43, 26), Vector2(45, -30),
		Vector2(43, 20), Vector2(46, 41), Vector2(-12, 49), Vector2(19, 49),
		Vector2(-46, 11), Vector2(47, -1), Vector2(-17, -47), Vector2(32, -47), Vector2(48, -44)]
	for index in positions.size():
		var at: Vector2 = positions[index]
		var trunk := Vector3(at.x, 2, at.y)
		box(trunk, Vector3(.42, 4, .42), cedar)
		var crowns := flowers if index in [2, 4, 6] else leaves
		for branch in 4:
			var offset := Vector3(cos(branch * 1.8), .4 + (branch % 2) * .7, sin(branch * 1.8))
			var shape := Basis().scaled(Vector3(2.65, 1.28, 2.1))
			crowns.append(Transform3D(shape, trunk + Vector3.UP * 2.0 + offset * 1.7))
	layout._create_multimesh(area, "Pines", rock, greenery, leaves)
	layout._create_multimesh(area, "Blossoms", rock, blossoms, flowers)
	var shrubs: Array = []
	for side in [-1.0, 1.0]:
		for i in 11:
			var at := Vector3(-28.0 + i * 5.6, .33, side * (27.1 + i % 3 * .74))
			shrubs.append(Transform3D(Basis().scaled(Vector3(1.5, .67, 1.10)), at))
	layout._create_multimesh(area, "PondPlants", rock, greenery, shrubs)

func build_old_street() -> void:
	var area := district("ShanghaiOldStreet", OLD_STREET)
	paving(Vector2(-8, 0), Vector2(187, 12))
	for side in [-1.0, 1.0]:
		paving(Vector2(-6, side * 9), Vector2(151, 6.0))
		for index in 7:
			var x := -67.0 + index * 20.0
			var height := 6.5 + (index % 3) * 1.34
			var at := Vector3(x, 0, side * 17)
			box(at + Vector3.UP * height * .5, Vector3(18.4, height, 15), plaster if index in [1, 5] else cedar, true)
			roof(area, at + Vector3.UP * height, 18.6, 15.2, 2.1 + (index % 2) * .63)
			shopfront(area, at, side, height, index, 7.58, true)
	gate(area, Vector3(75, .13, 0), 11.7, "上海老街", "Shanghai Old Street", PI * .5)
	gate(area, Vector3(-83, .13, 0), 11.7, "上海老街", "Shanghai Old Street", -PI * .5)
	finish(area)

func shopfront(area: Node3D, at: Vector3, side: float, height: float, index: int, face: float, historic: bool) -> void:
	var front := at - Vector3.BACK * side * face
	var trim := red if historic else stone
	box(front + Vector3.UP * 1.57, Vector3(11.3, 2.8, .20), glass)
	for x in [-5.8, -2.8, 0.0, 2.8, 5.8]:
		box(front + Vector3(x, 1.65, -side * .13), Vector3(.19, 3.05, .24), trim)
	box(front + Vector3(0, 3.20, -side * .19), Vector3(12.4, .37, .54), trim)
	for x in [-6.0, -2.0, 2.0, 6.0]:
		box(front + Vector3(x, height - 1.74, 0), Vector3(1.68, 1.66, .18), glass)
		box(front + Vector3(x, height - 2.59, -side * .13), Vector3(1.91, .17, .34), brass if historic else stone)
		if historic:
			box(front + Vector3(x, height - 1.74, -side * .14), Vector3(.10, 1.66, .28), cedar)
	if historic:
		var colors := [red, tile, greenery]
		box(front + Vector3(0, 3.60, -side * .49), Vector3(10.1, .62, .31), colors[index % 3])
		var names := [["茶馆", "Tea house"], ["点心", "Pastries"], ["工艺", "Crafts"],
			["书铺", "Books"], ["香料", "Spices"], ["绸缎", "Textiles"], ["面馆", "Noodles"]]
		plaque(area, names[index][0], names[index][1], front + Vector3(0, 3.62, -side * .67),
			0 if side < 0 else PI, .007)
		for x in [-6.8, 6.8]:
			box(front + Vector3(x, 2.76, -side * .62), Vector3(.48, .70, .48), lantern)
		if index in [1, 3, 5]:
			box(front + Vector3(0, 2.76, -side * 1.26), Vector3(8.6, .18, 2.18), colors[index % 3])
	else:
		box(front + Vector3(0, .32, -side * .16), Vector3(3.7, .32, .40), stone)
		box(front + Vector3(0, 2.03, -side * .22), Vector3(3.15, 3.55, .35), stone)
		box(front + Vector3(0, 1.67, -side * .43), Vector3(2.40, 2.78, .14), cedar)
		box(front + Vector3(0, 3.95, -side * .53), Vector3(3.8, .20, .83), brick[index % brick.size()])

func build_tianzifang() -> void:
	var area := district("Tianzifang", TIANZIFANG)
	paving(Vector2(19, 0), Vector2(190, 10.0))
	for z in [-31.0, 33.0]:
		paving(Vector2(-3, z), Vector2(121, 4.6))
	for x in [-44.0, -9.0, 27.0, 53.0]:
		paving(Vector2(x, 0), Vector2(5.0, 77))
	for side in [-1.0, 1.0]:
		var positions := [-64.0, -28.0, 9.0, 41.0, 64.0]
		for index in positions.size():
			var height := 6.2 + ((index + int(side + 1)) % 3) * 1.12
			var at := Vector3(positions[index], 0, side * 12.0)
			box(at + Vector3.UP * height * .5, Vector3(16.5, height, 14.0), brick[index % brick.size()], true)
			roof(area, at + Vector3.UP * height, 16.6, 14.1, 1.28)
			shopfront(area, at, side, height, index, 7.07, false)
			if index in [0, 1, 3]:
				box(Vector3(positions[index], 2.6, side * 43), Vector3(15, 5.2, 13), brick[(index + 2) % brick.size()], true)
				roof(area, Vector3(positions[index], 5.2, side * 43), 15.2, 13.3, 1.25)
	gate(area, Vector3(74, .13, 0), 5.5, "田子坊", "Tianzifang", PI * .5)
	paving(Vector2(9, 42), Vector2(22, 17))
	box(Vector3(9, 1.48, 49), Vector3(12, 2.7, .40), brick[1], true)
	plaque(area, "手作工坊", "Craft studio", Vector3(9, 3.03, 48.66), PI, .010)
	for x in [3.0, 9.0, 15.0]:
		box(Vector3(x, .49, 42), Vector3(1.65, .75, .87), cedar, true)
		box(Vector3(x, .93, 42), Vector3(.48, .22, .43), brass)
	for z in [-32, 31]:
		box(Vector3(27, 2.8, z), Vector3(4.2, .18, .20), cedar)
		for x in [25.6, 27.0, 28.4]:
			box(Vector3(x, 2.45, z), Vector3(.34, .53, .34), lantern)
	finish(area)
