extends Node3D

const OldTown = preload("res://destinations/shanghai_old_town.gd")
const Geo = preload("res://destinations/shanghai_geography.gd")
const Architecture = preload("res://destinations/shanghai_architecture.gd")
const Station = preload("res://destinations/shanghai_station.gd")
const Buses = preload("res://destinations/shanghai_buses.gd")
const Places = preload("res://destinations/shanghai_places.gd")
const Pearl = preload("res://destinations/shanghai_pearl.gd")
const FONT_PATH = "res://fonts/NotoSansSC-Regular.ttf"
const SIGN_TRANSLATIONS = {
	"东方明珠": "Oriental Pearl", "上海中心": "Shanghai Tower", "陆家嘴": "Lujiazui",
	"静安寺": "Jing'an Temple", "浦东国际机场 (T1 / T2)": "Pudong Airport (T1 / T2)",
	"浦东1号2号航站楼": "Pudong T1 / T2", "龙阳路": "Longyang Road",
	"上海公交 1路": "Shanghai Bus 1", "陆家嘴专线": "Lujiazui Express",
}
const AIRPORT_SITE := Geo.AIRPORT
const AIRPORT_SPAWN := AIRPORT_SITE + Vector3(8, .18, 77)
const AIRPORT_ENTRANCE := Geo.AIRPORT_ENTRANCE
const CITY_SPAWN := Vector3(214, .2, 85)
const ROAD_GRID_STEP := 200.0
const ROAD_HALF_WIDTH := 5.0
const SIDEWALK_WIDTH := 4.0
const ROAD_CLEARANCE := ROAD_HALF_WIDTH + SIDEWALK_WIDTH   # 9.0

var chinese_font: Font
var layout_rng := RandomNumberGenerator.new()
var architecture := Architecture.new()
var building_footprints: Array[Rect2] = []
var pearl: Node3D

# Материалы
var mat_asphalt: StandardMaterial3D
var mat_lawn: StandardMaterial3D
var mat_concrete: StandardMaterial3D
var mat_water: StandardMaterial3D
var mat_brick: StandardMaterial3D
var mat_roof_gold: StandardMaterial3D
var mat_glazing: StandardMaterial3D
var mat_terracotta: StandardMaterial3D
var mat_silver: StandardMaterial3D
var mat_wood: StandardMaterial3D
var mat_green: StandardMaterial3D
var mat_marking: StandardMaterial3D

# Маглев
class RailService:
	var cars: Array[PathFollow3D] = []
	var next_stop := 0
	var speed := 0.0
	var dwell := 0.0
	var stopped_at := -1

var maglev_train: PathFollow3D
var maglev_path: Path3D
var maglev_stations: Array[Node3D] = []
var maglev_services: Array[RailService] = []
var public_transport: Node3D

# ============================================================================
# ЖИЗНЕННЫЙ ЦИКЛ
# ============================================================================
func _ready() -> void:
	if ResourceLoader.exists(FONT_PATH):
		chinese_font = load(FONT_PATH)
	else:
		var system_font := SystemFont.new()
		system_font.font_names = PackedStringArray(["Noto Sans CJK SC", "Microsoft YaHei", "PingFang SC", "SimSun"])
		if system_font.has_char(0x4e0a):
			chinese_font = system_font

	layout_rng.seed = 310021
	_init_materials()
	architecture.setup(self)
	_generate_ground_and_river()
	_generate_roads()
	_generate_road_markings()
	_generate_waitan()
	_generate_bridges()
	_generate_lujiazui()
	_generate_jingan_temple()
	_generate_airport()
	public_transport = Buses.new()
	add_child(public_transport)
	public_transport.install(self)
	_generate_city_blocks()
	architecture.flush(self)
	var old_town := OldTown.new()
	old_town.name = "OldTown"
	add_child(old_town)
	old_town.install(self)
	var neighborhoods := Places.new()
	add_child(neighborhoods)
	neighborhoods.install()
	_generate_boats()
	_generate_maglev()

func _process(delta: float) -> void:
	_update_maglev(delta)
	_update_boats(delta)

# ============================================================================
# МАТЕРИАЛЫ
# ============================================================================
func _init_materials() -> void:
	mat_asphalt = _make_mat(Color(0.2, 0.2, 0.22), 0.85)
	mat_lawn = _make_mat(Color(0.28, 0.5, 0.22), 0.95)
	mat_concrete = _make_mat(Color(0.6, 0.6, 0.6), 0.9)
	mat_brick = _make_mat(Color(0.6, 0.3, 0.2), 0.9)
	mat_roof_gold = _make_mat(Color(0.9, 0.7, 0.1), 0.5, Color(1, 0.8, 0.2), 0.6)
	mat_glazing = _make_mat(Color("52625f"), .34)
	mat_terracotta = _make_mat(Color(0.7, 0.3, 0.2), 0.7)
	mat_silver = _make_mat(Color(0.8, 0.8, 0.8), 0.3)
	mat_wood = _make_mat(Color(0.4, 0.25, 0.15), 0.85)
	mat_green = _make_mat(Color(0.2, 0.5, 0.2), 0.95)
	mat_marking = _make_mat(Color(1, 1, 1), 0.4, Color(1, 1, 1), 0.6)

	mat_water = StandardMaterial3D.new()
	mat_water.albedo_color = Color(0.1, 0.25, 0.4, 0.7)
	mat_water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_water.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL

func _make_mat(color: Color, roughness: float, emission: Color = Color.BLACK, energy: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	if emission != Color.BLACK:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = energy
	return m

# ============================================================================
# ХЕЛПЕРЫ
# ============================================================================
func _create_box_body(parent: Node3D, name: String, size: Vector3, pos: Vector3, mat: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = name
	body.position = pos
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	var mesh_inst := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh_inst.mesh = box
	mesh_inst.material_override = mat
	body.add_child(mesh_inst)
	parent.add_child(body)
	return body

func _create_multimesh(parent: Node3D, name: String, mesh: Mesh, mat: Material, transforms: Array) -> MultiMeshInstance3D:
	if transforms.is_empty():
		return null
	var mmi := MultiMeshInstance3D.new()
	mmi.name = name
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])
	mmi.multimesh = mm
	mmi.material_override = mat
	parent.add_child(mmi)
	return mmi

func _create_label3d(parent: Node3D, text: String, pos: Vector3, font_size: int, color: Color) -> Label3D:
	var label := Label3D.new()
	label.text = text if chinese_font else SIGN_TRANSLATIONS.get(text, text)
	label.position = pos
	label.font_size = font_size
	label.pixel_size = 0.01
	label.outline_size = 8
	label.outline_modulate = Color.BLACK
	label.modulate = color
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	if chinese_font:
		label.font = chinese_font
	parent.add_child(label)
	return label

func _create_vertical_sign(parent: Node3D, text: String, base_pos: Vector3, font_size: int, color: Color) -> void:
	if not chinese_font:
		_create_label3d(parent, text, base_pos, font_size, color)
		return
	var n := text.length()
	var char_height := 1.5
	var total_h := n * char_height
	for i in range(n):
		var y := base_pos.y + total_h * 0.5 - char_height * (i + 0.5)
		_create_label3d(parent, text.substr(i, 1), Vector3(base_pos.x, y, base_pos.z), font_size, color)

# --- Проверка: не на дороге ли точка? ---
func _road_distance(v: float) -> float:
	var half := ROAD_GRID_STEP * 0.5
	return absf(wrapf(v, -half, half))

func _is_on_road(x: float, z: float, buffer: float = ROAD_CLEARANCE + 0.5) -> bool:
	return _road_distance(x) < buffer or _road_distance(z) < buffer

# ============================================================================
# 1. ЗЕМЛЯ И РЕКА (газоны)
# ============================================================================
func _generate_ground_and_river() -> void:
	_create_box_body(self, "GroundWest", Vector3(1900, 2, 4000), Vector3(-1050, -1, 0), mat_lawn)
	_create_box_body(self, "GroundEast", Vector3(1900, 2, 4000), Vector3(1050, -1, 0), mat_lawn)
	_create_box_body(self, "RiverBed", Vector3(200, 2, 4000), Vector3(0, -6, 0), mat_concrete)

	var water := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(200, 4000)
	water.mesh = plane
	water.position = Vector3(0, -1.5, 0)
	water.material_override = mat_water
	add_child(water)

# ============================================================================
# 2. ДОРОГИ
# ============================================================================
func _generate_roads() -> void:
	for x in range(-800, -199, 200):
		_create_box_body(self, "RoadV_W_%d" % x, Vector3(10, 0.2, 1600), Vector3(x, 0.05, 0), mat_concrete)
	for z in range(-800, 801, 200):
		_create_box_body(self, "RoadH_W_%d" % z, Vector3(600, 0.2, 10), Vector3(-500, 0.05, z), mat_concrete)
	for x in range(200, 801, 200):
		_create_box_body(self, "RoadV_E_%d" % x, Vector3(10, 0.2, 1600), Vector3(x, 0.05, 0), mat_concrete)
	for z in range(-800, 801, 200):
		_create_box_body(self, "RoadH_E_%d" % z, Vector3(600, 0.2, 10), Vector3(500, 0.05, z), mat_concrete)

# ============================================================================
# 2b. РАЗМЕТКА И ПЕРЕХОДЫ
# ============================================================================
func _generate_road_markings() -> void:
	var v_road_xs := [-800, -600, -400, -200, 200, 400, 600, 800]
	var h_road_zs := [-800, -600, -400, -200, 0, 200, 400, 600, 800]

	# --- Прерывистые полосы ---
	var dash_mesh := BoxMesh.new()
	dash_mesh.size = Vector3(0.3, 0.02, 4.0)
	var dash_transforms := []
	var rot_y := Basis(Vector3.UP, PI / 2.0)

	for x in v_road_xs:
		for z in range(-800, 801, 8):
			if _road_distance(z) < 12.0:
				continue
			dash_transforms.append(Transform3D(Basis(), Vector3(x, 0.17, z)))
	for z in h_road_zs:
		for x in range(-800, -199, 8):
			if _road_distance(x) < 12.0:
				continue
			dash_transforms.append(Transform3D(rot_y, Vector3(x, 0.17, z)))
		for x in range(200, 801, 8):
			if _road_distance(x) < 12.0:
				continue
			dash_transforms.append(Transform3D(rot_y, Vector3(x, 0.17, z)))
	_create_multimesh(self, "RoadDashes", dash_mesh, mat_marking, dash_transforms)

	# --- Зебры ---
	var stripe_mesh := BoxMesh.new()
	stripe_mesh.size = Vector3(0.8, 0.02, 2.0)
	var stripe_transforms := []
	for x in v_road_xs:
		for z in h_road_zs:
			for i in range(5):
				var sx: float = x - 4.0 + i * 2.0
				stripe_transforms.append(Transform3D(Basis(), Vector3(sx, 0.17, z - 7.0)))
				stripe_transforms.append(Transform3D(Basis(), Vector3(sx, 0.17, z + 7.0)))
			for i in range(5):
				var sz: float = z - 4.0 + i * 2.0
				stripe_transforms.append(Transform3D(rot_y, Vector3(x + 7.0, 0.17, sz)))
				stripe_transforms.append(Transform3D(rot_y, Vector3(x - 7.0, 0.17, sz)))
	_create_multimesh(self, "Crosswalks", stripe_mesh, mat_marking, stripe_transforms)

# ============================================================================
# 3. ВАЙТАНЬ
# ============================================================================
func _generate_waitan() -> void:
	var waitan := Node3D.new()
	waitan.name = "Waitan"
	add_child(waitan)

	_create_box_body(waitan, "Embankment", Vector3(20, .18, 1600), Vector3(-110, .09, 0), mat_concrete)

	# Парапеты вдоль реки
	var parapet_mesh := BoxMesh.new()
	parapet_mesh.size = Vector3(1, 1.5, 10)
	var parapet_transforms := []
	for z in range(-800, 801, 10):
		if minf(absf(z + 200), absf(z - 200)) > 20:
			parapet_transforms.append(Transform3D(Basis(), Vector3(-100, .93, z)))
	_create_multimesh(waitan, "Parapets", parapet_mesh, mat_concrete, parapet_transforms)
	var railing_collision := StaticBody3D.new()
	waitan.add_child(railing_collision)
	for segment: Vector2 in [Vector2(-805, -225), Vector2(-175, 175), Vector2(225, 805)]:
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(1.0, 1.5, segment.y - segment.x)
		collision.shape = shape
		collision.position = Vector3(-100.0, .93, (segment.x + segment.y) * .5)
		railing_collision.add_child(collision)

	# Столбы фонарей (без света)
	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.15
	pole_mesh.bottom_radius = 0.2
	pole_mesh.height = 8
	var pole_transforms := []
	for z in range(-800, 801, 50):
		pole_transforms.append(Transform3D(Basis(), Vector3(-105, 5.5, z)))
	_create_multimesh(waitan, "LampPoles", pole_mesh, mat_silver, pole_transforms)

	# Светящиеся шары фонарей
	var glow_mesh := SphereMesh.new()
	glow_mesh.radius = 0.45
	glow_mesh.height = 0.9
	var glow_transforms := []
	for z in range(-800, 801, 50):
		glow_transforms.append(Transform3D(Basis(), Vector3(-105, 9.5, z)))
	_create_multimesh(waitan, "LampGlows", glow_mesh, _make_mat(Color(1, 0.95, 0.7), 0.2, Color(1, 0.85, 0.4), 3.0), glow_transforms)

	# Реальные источники света (каждый 5-й фонарь)
	for z in range(-750, 801, 250):
		var light := OmniLight3D.new()
		light.light_color = Color(1, 0.9, 0.7)
		light.light_energy = 1.5
		light.omni_range = 14.0
		light.position = Vector3(-105, 9.5, z)
		waitan.add_child(light)

	# Скамейки
	for z in range(-700, 701, 120):
		_add_bench(waitan, Vector3(-108, .18, z))

	# Исторические здания (сдвинуты с дороги на x=-160)
	# The end buildings sit beyond the two overpasses at z = ±RING_HALF.
	var waterfront_sites := range(-600, 601, 100) + [-755, 755]
	for z in waterfront_sites:
		if minf(absf(z + 200), absf(z - 200)) < 40:
			continue
		var building := StaticBody3D.new()
		waitan.add_child(building)
		var ground := Vector3(-160, 0, z)
		var dimensions := Vector3(40, 23, 60)
		architecture.add(6, ground, dimensions)
		building_collider(building, ground, dimensions)

func _add_bench(parent: Node3D, pos: Vector3) -> void:
	var bench := Node3D.new()
	bench.position = pos
	parent.add_child(bench)

	var seat := MeshInstance3D.new()
	var seat_box := BoxMesh.new()
	seat_box.size = Vector3(1.8, 0.2, 0.6)
	seat.mesh = seat_box
	seat.material_override = mat_wood
	seat.position = Vector3(0, 0.6, 0)
	bench.add_child(seat)

	var back := MeshInstance3D.new()
	var back_box := BoxMesh.new()
	back_box.size = Vector3(1.8, 0.6, 0.15)
	back.mesh = back_box
	back.material_override = mat_wood
	back.position = Vector3(0, 0.95, -0.22)
	bench.add_child(back)

	for side in [-0.7, 0.7]:
		var leg := MeshInstance3D.new()
		var leg_box := BoxMesh.new()
		leg_box.size = Vector3(0.15, 0.5, 0.5)
		leg.mesh = leg_box
		leg.material_override = mat_concrete
		leg.position = Vector3(side, 0.25, 0)
		bench.add_child(leg)

# ============================================================================
# 4. МОСТЫ
# ============================================================================
func _generate_bridges() -> void:
	var bridges := Node3D.new()
	bridges.name = "Bridges"
	add_child(bridges)

	for z in [-200, 200]:
		var bridge := Node3D.new()
		bridge.position = Vector3(0, 0, z)
		bridges.add_child(bridge)
		_create_box_body(bridge, "Deck", Vector3(300, 1, 14), Vector3(0, 5.5, 0), mat_asphalt)
		for side in [-1.0, 1.0]:
			var ramp := _create_box_body(bridge, "Approach", Vector3(65, 1, 14), Vector3(side * 181, 2.56, 0), mat_asphalt)
			ramp.rotation.z = -side * atan2(5.86, 62.0)
			_create_box_body(bridge, "Railing", Vector3(300, .92, .26), Vector3(0, 6.46, side * 6.86), mat_silver)
		var arch := _build_arch(300, 30, 20, mat_concrete)
		arch.position = Vector3(0, 0, 0)
		bridge.add_child(arch)

func _build_arch(length: float, width: float, height: float, mat: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments := 10
	for i in range(segments):
		var t0 := float(i) / segments
		var t1 := float(i + 1) / segments
		var x0 := -length / 2.0 + t0 * length
		var x1 := -length / 2.0 + t1 * length
		var y0 := sin(t0 * PI) * height
		var y1 := sin(t1 * PI) * height
		st.add_vertex(Vector3(x0, y0, -width / 2.0)); st.add_vertex(Vector3(x1, y1, -width / 2.0)); st.add_vertex(Vector3(x0, 0, -width / 2.0))
		st.add_vertex(Vector3(x1, y1, -width / 2.0)); st.add_vertex(Vector3(x1, 0, -width / 2.0)); st.add_vertex(Vector3(x0, 0, -width / 2.0))
		st.add_vertex(Vector3(x0, y0, width / 2.0)); st.add_vertex(Vector3(x0, 0, width / 2.0)); st.add_vertex(Vector3(x1, y1, width / 2.0))
		st.add_vertex(Vector3(x1, y1, width / 2.0)); st.add_vertex(Vector3(x0, 0, width / 2.0)); st.add_vertex(Vector3(x1, 0, width / 2.0))
		st.add_vertex(Vector3(x0, y0, -width / 2.0)); st.add_vertex(Vector3(x0, y0, width / 2.0)); st.add_vertex(Vector3(x1, y1, -width / 2.0))
		st.add_vertex(Vector3(x1, y1, -width / 2.0)); st.add_vertex(Vector3(x0, y0, width / 2.0)); st.add_vertex(Vector3(x1, y1, width / 2.0))
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	return mi

# ============================================================================
# 5. ЛУЦЗЯЦЗУЙ (с неоном и вывесками)
# ============================================================================
func _generate_lujiazui() -> void:
	var lujiazui := Node3D.new()
	lujiazui.name = "Lujiazui"
	lujiazui.position = Vector3(350, 0, 0)
	add_child(lujiazui)

	pearl = Pearl.new()
	pearl.name = "OrientalPearl"
	lujiazui.add_child(pearl)
	_create_box_body(pearl, "Plaza", Vector3(63, .18, 63), Vector3(0, .09, 0), mat_concrete)
	pearl.install(mat_silver)

	# --- Шанхайская башня ---
	var sh := Node3D.new()
	sh.position = Vector3(100, 0, 100)
	lujiazui.add_child(sh)
	var tower_mesh := architecture.tower_segment()
	for i in range(6):
		var seg := MeshInstance3D.new()
		var s := 60 - i * 8
		seg.mesh = tower_mesh
		seg.scale = Vector3(s, 80, s)
		seg.position = Vector3(0, 40 + i * 80, 0)
		seg.rotation.y = deg_to_rad(i * 6)
		sh.add_child(seg)
		if i == 0:
			var foundation := StaticBody3D.new()
			add_child(foundation)
			building_collider(foundation, Vector3(450, 0, 100), Vector3(s, 80, s))
	# Светящаяся вершина
	var top_glow := MeshInstance3D.new()
	var top_sphere := SphereMesh.new()
	top_sphere.radius = 3
	top_sphere.height = 6
	top_glow.mesh = top_sphere
	top_glow.material_override = _make_mat(Color("dfc5ac"), .32, Color("ffcc94"), .58)
	top_glow.position = Vector3(0, 480, 0)
	sh.add_child(top_glow)

	var sh_light := OmniLight3D.new()
	sh_light.light_color = Color("fbd9ba")
	sh_light.light_energy = .52
	sh_light.omni_range = 100.0
	sh_light.position = Vector3(0, 480, 0)
	sh.add_child(sh_light)

	# --- Вертикальные вывески ---
	_create_vertical_sign(lujiazui, "东方明珠", Vector3(40, 150, -40), 128, Color(1, 0.7, 0.2))
	_create_vertical_sign(lujiazui, "上海中心", Vector3(180, 200, 100), 128, Color(0.4, 1, 1))
	_create_vertical_sign(lujiazui, "陆家嘴",  Vector3(20, 90, 80), 96, Color(1, 0.4, 0.2))

	# --- Дополнительные небоскрёбы с неоновыми полосами рядом с Луцзяцзуй ---
	var side_buildings := [
		Vector3(-60, 0, -80), Vector3(-90, 0, 40),
		Vector3(180, 0, -90), Vector3(220, 0, 60),
		Vector3(-40, 0, 160)
	]
	for pos in side_buildings:
		var bld := Node3D.new()
		bld.position = pos
		lujiazui.add_child(bld)
		var h := layout_rng.randf_range(80.0, 160.0)
		var facade := StaticBody3D.new()
		bld.add_child(facade)
		var ground: Vector3 = lujiazui.position + pos
		var dimensions := Vector3(28, h, 28)
		building_collider(facade, Vector3.ZERO, dimensions)
		architecture.add(Architecture.RESIDENTIAL_COUNT + layout_rng.randi_range(0, Architecture.TOWER_COUNT - 1), ground, dimensions)

# ============================================================================
# 6. ХРАМ ЦЗИНЪАНЬ
# ============================================================================
func _generate_jingan_temple() -> void:
	var temple := Node3D.new()
	temple.name = "JinganTemple"
	temple.position = Vector3(-300, 0, 300)
	add_child(temple)

	_create_box_body(temple, "Courtyard", Vector3(100, .18, 100), Vector3(0, .09, 0), mat_concrete)

	for i in range(4):
		var wall := Node3D.new()
		wall.rotation.y = i * PI / 2
		temple.add_child(wall)
		if i == 2:
			for side in [-1, 1]:
				_create_box_body(wall, "Wall", Vector3(44, 10, 2), Vector3(side * 28, 5, -50), mat_brick)
		else:
			_create_box_body(wall, "Wall", Vector3(100, 10, 2), Vector3(0, 5, -50), mat_brick)

	var pagoda := Node3D.new()
	temple.add_child(pagoda)
	var tiers := 5
	for i in range(tiers):
		var tier := Node3D.new()
		tier.position = Vector3(0, i * 15, 0)
		pagoda.add_child(tier)
		var base_size := 30 - i * 4
		_create_box_body(tier, "Base", Vector3(base_size, 10, base_size), Vector3(0, 5, 0), mat_wood)
		var roof := _build_temple_roof(base_size + 6, 8, mat_roof_gold)
		roof.position = Vector3(0, 10, 0)
		tier.add_child(roof)

	var tree_mesh := CylinderMesh.new()
	tree_mesh.top_radius = 0
	tree_mesh.bottom_radius = 4
	tree_mesh.height = 15
	var tree_transforms := []
	for x in range(-40, 41, 20):
		for z in range(-40, 41, 20):
			if abs(x) < 15 and abs(z) < 15:
				continue
			tree_transforms.append(Transform3D(Basis(), Vector3(x, 7.5, z)))
	_create_multimesh(temple, "Trees", tree_mesh, mat_green, tree_transforms)

	_create_label3d(temple, "静安寺", Vector3(0, 80, 0), 96, Color(1, 0.8, 0.2))

func _build_temple_roof(base_size: float, height: float, mat: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := base_size / 2.0
	var corner_lift := base_size * 0.2
	var mid_drop := base_size * 0.05
	var c0 := Vector3(-half, corner_lift, -half)
	var c1 := Vector3(half, corner_lift, -half)
	var c2 := Vector3(half, corner_lift, half)
	var c3 := Vector3(-half, corner_lift, half)
	var m0 := Vector3(0, mid_drop, -half)
	var m1 := Vector3(half, mid_drop, 0)
	var m2 := Vector3(0, mid_drop, half)
	var m3 := Vector3(-half, mid_drop, 0)
	var top := Vector3(0, height, 0)
	var faces := [
		[c0, m0, top], [m0, c1, top],
		[c1, m1, top], [m1, c2, top],
		[c2, m2, top], [m2, c3, top],
		[c3, m3, top], [m3, c0, top]
	]
	for tri in faces:
		for v in tri:
			st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	return mi

func _build_hip_roof(w: float, d: float, h: float, overhang: float, mat: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := w / 2.0 + overhang
	var hd := d / 2.0 + overhang
	var c0 := Vector3(-hw, 0, -hd)
	var c1 := Vector3(hw, 0, -hd)
	var c2 := Vector3(hw, 0, hd)
	var c3 := Vector3(-hw, 0, hd)
	if w >= d:
		var r0 := Vector3(-(w - d) / 2.0, h, 0)
		var r1 := Vector3((w - d) / 2.0, h, 0)
		st.add_vertex(c0); st.add_vertex(c1); st.add_vertex(r1)
		st.add_vertex(c0); st.add_vertex(r1); st.add_vertex(r0)
		st.add_vertex(c2); st.add_vertex(c3); st.add_vertex(r1)
		st.add_vertex(c3); st.add_vertex(r0); st.add_vertex(r1)
		st.add_vertex(c0); st.add_vertex(r0); st.add_vertex(c3)
		st.add_vertex(c1); st.add_vertex(r1); st.add_vertex(c2)
	else:
		var r0 := Vector3(0, h, -(d - w) / 2.0)
		var r1 := Vector3(0, h, (d - w) / 2.0)
		st.add_vertex(c0); st.add_vertex(c1); st.add_vertex(r0)
		st.add_vertex(c2); st.add_vertex(c3); st.add_vertex(r1)
		st.add_vertex(c0); st.add_vertex(r0); st.add_vertex(r1)
		st.add_vertex(c0); st.add_vertex(r1); st.add_vertex(c3)
		st.add_vertex(c1); st.add_vertex(r1); st.add_vertex(c2)
		st.add_vertex(c1); st.add_vertex(r0); st.add_vertex(r1)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	return mi

# ============================================================================
# 7. АЭРОПОРТ ПУДУН (сохранён)
# ============================================================================
func _generate_airport() -> void:
	var airport := Node3D.new()
	airport.name = "Airport"
	airport.position = AIRPORT_SITE
	add_child(airport)

	_create_box_body(airport, "Terminal", Vector3(200, 40, 100), Vector3(0, 20, 0), mat_concrete)
	var roof := _build_hip_roof(200, 100, 20, 5, mat_silver)
	roof.position = Vector3(0, 40, 0)
	airport.add_child(roof)

	_create_box_body(airport, "Runway", Vector3(400, .20, 55), Vector3(0, .10, -138), mat_asphalt)
	_create_box_body(airport, "Forecourt", Vector3(112, .19, 61), Vector3(0, .095, 80), mat_concrete)
	_create_box_body(airport, "EntryGlass", Vector3(28, 6, .35), Vector3(0, 3, 50.15), mat_glazing)
	_create_label3d(airport, "浦东国际机场 (T1 / T2)", Vector3(0, 8, 50.6), 180, Color.YELLOW)

# ============================================================================
# 8. ГОРОДСКИЕ КВАРТАЛЫ (с коллизиями и проверкой дорог)
# ============================================================================
func _generate_city_blocks() -> void:
	var sky_body := StaticBody3D.new()
	sky_body.name = "SkyscrapersCollision"
	add_child(sky_body)
	for x in range(200, 800, 40):
		for z in range(-800, 801, 40):
			if _is_on_road(x, z, ROAD_CLEARANCE + 15):
				continue
			if Vector2(x - 350, z).length() < 120:
				continue
			if Vector2(x - 800, z + 800).length() < 150:
				continue
			if layout_rng.randf() > 0.5:
				continue
			var sy := layout_rng.randf_range(0.5, 2.0)
			if Geo.near_rail(Vector2(x, z), 24.0) or Geo.near_armory(Vector2(x, z), 16.0) or _reserved_neighborhood(Vector2(x,z),19.0):
				continue
			var ground := Vector3(x, 0, z)
			var dimensions := Vector3(30, 120 * sy, 30)
			var style := posmod(floori(x / 40.0) * 2 + floori(z / 40.0), Architecture.TOWER_COUNT)
			architecture.add(Architecture.RESIDENTIAL_COUNT + style, ground, dimensions)
			building_collider(sky_body, ground, dimensions)

	var res_body := StaticBody3D.new()
	res_body.name = "ResidentialCollision"
	add_child(res_body)
	for x in range(-800, 800, 30):
		for z in range(-800, 801, 30):
			if _is_on_road(x, z, ROAD_CLEARANCE + 10):
				continue
			if abs(x) < 150:
				continue
			if Vector2(x - 350, z).length() < 150:
				continue
			if Vector2(x + 300, z - 300).length() < 100:
				continue
			if Vector2(x - 800, z + 800).length() < 150:
				continue
			if layout_rng.randf() > 0.4:
				continue
			var sy := layout_rng.randf_range(0.8, 1.5)
			if OldTown.site_at(Vector2(x, z), 11.0) >= 0 or Geo.near_rail(Vector2(x, z), 19.0) or Geo.near_armory(Vector2(x, z), 11.0) or _reserved_neighborhood(Vector2(x,z),13.0):
				continue
			var ground := Vector3(x, 0, z)
			var dimensions := Vector3(20, 40 * sy, 20)
			var style := posmod(floori(x / 30.0) * 2 + floori(z / 30.0), Architecture.RESIDENTIAL_COUNT)
			architecture.add(style, ground, dimensions)
			building_collider(res_body, ground, dimensions)

	# --- Деревья ---
	var tree_mesh := CylinderMesh.new()
	tree_mesh.top_radius = 0
	tree_mesh.bottom_radius = 3
	tree_mesh.height = 10
	var tree_transforms := []
	for i in range(400):
		var x := randf_range(-800, 800)
		var z := randf_range(-800, 800)
		if _is_on_road(x, z):
			continue
		if abs(x) < 150:
			continue
		if Vector2(x - 350, z).length() < 150:
			continue
		if Vector2(x + 300, z - 300).length() < 80:
			continue
		if Vector2(x - 800, z + 800).length() < 150:
			continue
		if OldTown.site_at(Vector2(x, z), 3.0) >= 0 or Geo.near_armory(Vector2(x, z), 3.0) or _reserved_neighborhood(Vector2(x,z),3.0):
			continue
		tree_transforms.append(Transform3D(Basis(), Vector3(x, 5, z)))
	_create_multimesh(self, "Trees", tree_mesh, mat_green, tree_transforms)

	# --- Уличные фонари ---
	var lamp_mesh := CylinderMesh.new()
	lamp_mesh.top_radius = 0.3
	lamp_mesh.bottom_radius = 0.3
	lamp_mesh.height = 8
	var lamp_transforms := []
	for x in range(-800, 801, 40):
		for z in range(-800, 801, 40):
			if _is_on_road(x, z):
				continue
			if abs(x) < 150:
				continue
			if randf() > 0.15:
				continue
			if OldTown.site_at(Vector2(x, z), .6) >= 0 or _reserved_neighborhood(Vector2(x,z),2.0):
				continue
			lamp_transforms.append(Transform3D(Basis(), Vector3(x, 4, z)))
	_create_multimesh(self, "StreetLamps", lamp_mesh, _make_mat(Color(0.9, 0.9, 0.8), 0.5, Color.YELLOW, 1.0), lamp_transforms)

func _reserved_neighborhood(at: Vector2,margin: float) -> bool:
	if Geo.reserved_place(at,margin): return true
	for stop in public_transport.stops:
		var marker: Vector3 = stop["at"]
		if at.distance_squared_to(Vector2(marker.x,marker.z))<pow(margin+4.5,2): return true
	return false

func building_collider(parent: StaticBody3D, ground: Vector3, dimensions: Vector3) -> void:
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = dimensions
	collision.shape = shape
	collision.position = ground + Vector3.UP * dimensions.y * .5
	parent.add_child(collision)
	var world_ground := parent.to_global(ground)
	var footprint := Vector2(dimensions.x, dimensions.z)
	building_footprints.append(Rect2(Vector2(world_ground.x, world_ground.z) - footprint * .5, footprint))

# ============================================================================
# 9. РЕЧНЫЕ СУДА (многосоставные)
# ============================================================================
func _generate_boats() -> void:
	var boats := Node3D.new()
	boats.name = "Boats"
	add_child(boats)

	for i in range(5):
		var boat := Node3D.new()
		boat.position = Vector3(randf_range(-60, 60), 0, randf_range(-800, 800))
		boats.add_child(boat)
		boat.set_meta("speed", randf_range(5, 10) * (1 if randf() > 0.5 else -1))

		# Корпус
		var hull := MeshInstance3D.new()
		var hull_box := BoxMesh.new()
		hull_box.size = Vector3(6, 2.0, 15)
		hull.mesh = hull_box
		hull.material_override = _make_mat(Color(0.15, 0.2, 0.3), 0.8)
		hull.position = Vector3(0, 0, 0)
		boat.add_child(hull)

		# Белая каюта
		var cabin := MeshInstance3D.new()
		var cabin_box := BoxMesh.new()
		cabin_box.size = Vector3(4, 2.5, 8)
		cabin.mesh = cabin_box
		cabin.material_override = _make_mat(Color(0.95, 0.95, 0.95), 0.5)
		cabin.position = Vector3(0, 2.25, -1)
		boat.add_child(cabin)

		# Светящиеся окна каюты
		var windows := MeshInstance3D.new()
		var win_box := BoxMesh.new()
		win_box.size = Vector3(4.1, 0.4, 6)
		windows.mesh = win_box
		windows.material_override = _make_mat(Color(1, 0.9, 0.5), 0.2, Color(1, 0.85, 0.4), 3.0)
		windows.position = Vector3(0, 3.0, -1)
		boat.add_child(windows)

		# Ходовые огни
		for lz in [-7.2, 7.2]:
			var light := MeshInstance3D.new()
			var lsphere := SphereMesh.new()
			lsphere.radius = 0.3
			lsphere.height = 0.6
			light.mesh = lsphere
			var lc := Color(1, 0.2, 0.15) if lz < 0 else Color(0.3, 1, 0.3)
			light.material_override = _make_mat(lc, 0.2, lc, 4.0)
			light.position = Vector3(0, 1.6, lz)
			boat.add_child(light)

func _update_boats(delta: float) -> void:
	var boats := get_node_or_null("Boats")
	if boats:
		for boat in boats.get_children():
			var speed: float = boat.get_meta("speed") as float
			boat.position.z += speed * delta
			if boat.position.z > 850:
				boat.position.z = -850
			if boat.position.z < -850:
				boat.position.z = 850

# ============================================================================
# 10. МАГЛЕВ
# ============================================================================
func _generate_maglev() -> void:
	var maglev := Node3D.new()
	maglev.name = "Maglev"
	add_child(maglev)

	maglev_path = Path3D.new()
	maglev_path.name = "Ring"
	var curve := Geo.rail_curve()
	maglev_path.curve = curve
	maglev.add_child(maglev_path)
	var length := curve.get_baked_length()
	var beams: Array = []
	var beam := BoxMesh.new()
	beam.size = Vector3.ONE
	var segments := ceili(length / 12.0)
	for i in segments:
		var a := curve.sample_baked(length * i / segments)
		var b := curve.sample_baked(length * (i + 1) / segments)
		var axes := Basis.looking_at(b - a).scaled_local(Vector3(5.2, .95, a.distance_to(b) + .38))
		beams.append(Transform3D(axes, a.lerp(b, .5) - Vector3.UP * 1.75))
	_create_multimesh(maglev, "Guideway", beam, mat_silver, beams)

	var pillar_mesh := CylinderMesh.new()
	pillar_mesh.top_radius = .92
	pillar_mesh.bottom_radius = 1.10
	pillar_mesh.height = Geo.RING_HEIGHT - 1.8
	pillar_mesh.radial_segments = 8
	var pillar_transforms: Array = []
	var pillars := ceili(length / 38.0)
	for i in pillars:
		var pos := curve.sample_baked(length * i / pillars)
		if absf(pos.x) < 118.0 or (_road_distance(pos.x) < 7.0 or _road_distance(pos.z) < 7.0):
			continue
		pos.y = pillar_mesh.height * .5
		pillar_transforms.append(Transform3D(Basis(), pos))
	for z in [-Geo.RING_HALF, Geo.RING_HALF]:
		for x in [-62.0, 62.0]:
			var base := Vector3(x, (pillar_mesh.height - 5.0) * .5, z)
			var scale := Vector3(1.4, 1.0 + 5.0 / pillar_mesh.height, 1.4)
			pillar_transforms.append(Transform3D(Basis().scaled(scale), base))
	_create_multimesh(maglev, "Pillars", pillar_mesh, mat_concrete, pillar_transforms)

	for stop in Geo.STATIONS:
		var at: Vector3 = stop["at"]
		var progress := curve.get_closest_offset(Vector3(at.x, Geo.RING_HEIGHT, at.z))
		var station := Station.new()
		station.name = "Station"
		station.title = stop["name"]
		station.offset = progress
		station.position = curve.sample_baked(progress)
		station.basis = Basis.looking_at(curve.sample_baked(progress + 1) - station.position)
		maglev.add_child(station)
		station.install(self)
		maglev_stations.append(station)
	maglev_stations.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.offset < b.offset)

	var shell := _make_mat(Color("e0e7eb"), .32)
	var windows := _make_mat(Color("2d4555"), .22)
	var stripe := _make_mat(Color("1b8b97"), .39)
	var cab_mesh := SphereMesh.new()
	cab_mesh.radius = .5
	cab_mesh.height = 1.0
	cab_mesh.radial_segments = 12
	cab_mesh.rings = 5
	for index in [1, 2, 4]:
		var service := RailService.new()
		_make_maglev_train(service, shell, windows, stripe, cab_mesh)
		service.next_stop = (index + 1) % maglev_stations.size()
		service.stopped_at = index
		service.dwell = 8.5
		_set_maglev_progress(service, maglev_stations[index].offset)
		maglev_services.append(service)
	maglev_train = maglev_services[0].cars[0]

func _make_maglev_train(service: RailService, shell: Material, windows: Material, stripe: Material, nose: Mesh) -> void:
	for i in 3:
		var car := PathFollow3D.new()
		car.rotation_mode = PathFollow3D.ROTATION_ORIENTED
		car.use_model_front = true
		car.loop = true
		maglev_path.add_child(car)
		service.cars.append(car)
		_rail_box(car, Vector3.ZERO, Vector3(3.6, 2.45, 16.6), shell)
		_rail_box(car, Vector3(0, 1.22, 0), Vector3(3.18, .22, 16.35), shell)
		_rail_box(car, Vector3(0, -.72, 0), Vector3(3.63, .22, 16.7), stripe)
		for side in [-1, 1]:
			for z in [-5.9, -3.6, -1.3, 1.3, 3.6, 5.9]:
				_rail_box(car, Vector3(side * 1.81, .44, z), Vector3(.07, .78, 1.74), windows)
		if i != 1:
			var end := 1.0 if i == 0 else -1.0
			var cab := MeshInstance3D.new()
			cab.mesh = nose
			cab.position = Vector3(0, -.07, end * 8.0)
			cab.scale = Vector3(3.48, 2.25, 5.4)
			cab.material_override = shell
			car.add_child(cab)
			_rail_box(car, Vector3(0, .36, end * 9.8), Vector3(2.17, .70, .22), windows)

func _rail_box(parent: Node3D, pos: Vector3, dimensions: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.position = pos
	visual.material_override = material
	parent.add_child(visual)

func _set_maglev_progress(service: RailService, progress: float) -> void:
	var length := maglev_path.curve.get_baked_length()
	for i in service.cars.size():
		service.cars[i].progress = fposmod(progress - 18.3 * i, length)

func _update_maglev(delta: float) -> void:
	for service in maglev_services:
		_advance_train(service, delta)

func _advance_train(service: RailService, delta: float) -> void:
	if service.dwell > 0.0:
		service.dwell = maxf(0.0, service.dwell - delta)
		if service.dwell <= 0.0:
			service.stopped_at = -1
		return
	var length := maglev_path.curve.get_baked_length()
	var progress := service.cars[0].progress
	var station: float = maglev_stations[service.next_stop].offset
	var distance := fposmod(station - progress, length)
	var desired := minf(43.0, maxf(2.0, sqrt(16.0 * distance)))
	# Protect spacing even as a train waits at a platform.
	for other in maglev_services:
		if other == service:
			continue
		var gap := fposmod(other.cars[0].progress - progress, length)
		desired = minf(desired, sqrt(maxf(0.0, gap - 73.0) * 15.0))
	service.speed = move_toward(service.speed, desired, delta * 8.0)
	var step := service.speed * delta
	if distance <= step + .06:
		_set_maglev_progress(service, station)
		service.stopped_at = service.next_stop
		service.next_stop = (service.next_stop + 1) % maglev_stations.size()
		service.dwell = 8.5
		service.speed = 0.0
		return
	_set_maglev_progress(service, progress + step)

func train_at_station(station: Node3D) -> RailService:
	var index := maglev_stations.find(station)
	for service in maglev_services:
		if service.stopped_at == index and service.dwell > .1:
			return service
	return null

func closest_station(at: Vector3) -> Node3D:
	var nearest: Node3D
	var distance := INF
	for station in maglev_stations:
		var gap: float = station.ground_access().distance_squared_to(at)
		if gap < distance:
			nearest = station
			distance = gap
	return nearest
