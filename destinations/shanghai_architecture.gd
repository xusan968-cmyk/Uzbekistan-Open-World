extends RefCounted

const RESIDENTIAL_COUNT := 3
const TOWER_COUNT := 3
const PALETTES := [
	["e3c8ab", "73949b", "f3e1c9", "74544c"],
	["986b60", "759098", "d5a382", "554c4c"],
	["abc0ae", "73959c", "d1d8c1", "526d69"],
	["9e9e96", "596564", "d6d3c4", "484e4d"],
	["a5b1a9", "4b635c", "c3d9cc", "3a4d49"],
	["aaa394", "626b68", "d9d2c6", "534e49"],
	["ccb99e", "6d8592", "eee2cd", "76575a"],
]
const ATLAS_SIZE := 256
const FACADE := Rect2(1, 1, 188, 193)
const PODIUM := Rect2(1, 198, 188, 57)
const TRIM := Rect2(198, 1, 57, 57)
const ROOF := Rect2(198, 67, 57, 57)
const DETAIL := Rect2(198, 133, 57, 57)

var layout: Node3D
var templates: Array[ArrayMesh] = []
var batches: Dictionary = {}

func setup(city: Node3D) -> void:
	layout = city
	for index in PALETTES.size():
		templates.append(build_template(index))

func add(kind: int, ground: Vector3, dimensions: Vector3) -> void:
	var sector := Vector2i(floori(ground.x / 520.0), floori(ground.z / 520.0))
	var group := Vector3i(sector.x, kind, sector.y)
	if not batches.has(group):
		batches[group] = []
	batches[group].append(Transform3D(Basis().scaled(dimensions), ground))

func flush(parent: Node3D) -> void:
	for group: Vector3i in batches:
		var batch: MultiMeshInstance3D = layout._create_multimesh(parent, "BuildingGroup", templates[group.y], null, batches[group])
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	batches.clear()

func build_template(style: int) -> ArrayMesh:
	var material := StandardMaterial3D.new()
	material.albedo_texture = facade_atlas(style)
	material.roughness = .76
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)
	if style >= RESIDENTIAL_COUNT and style < RESIDENTIAL_COUNT + TOWER_COUNT:
		build_tower(surface, style - RESIDENTIAL_COUNT)
	else:
		build_residential(surface, style)
	surface.index()
	return surface.commit()

func tower_segment() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(templates[RESIDENTIAL_COUNT].surface_get_material(0))
	box(surface, Vector3.ZERO, Vector3.ONE, FACADE, ROOF)
	box(surface, Vector3(0, -.47, 0), Vector3(1.012, .047, 1.012), TRIM, ROOF)
	return surface.commit()

func facade_atlas(style: int) -> ImageTexture:
	var colors: Array = PALETTES[style]
	var wall := Color(colors[0])
	var glass := Color(colors[1])
	var stone := Color(colors[2])
	var top := Color(colors[3])
	var image := Image.create_empty(ATLAS_SIZE, ATLAS_SIZE, false, Image.FORMAT_RGBA8)
	image.fill(wall)
	image.fill_rect(Rect2i(197, 0, 59, 60), stone)
	image.fill_rect(Rect2i(197, 65, 59, 61), top)
	image.fill_rect(Rect2i(197, 131, 59, 61), glass.darkened(.24))
	var tower := style in [3, 4, 5]
	var stories := 13 if tower else (4 if style == 6 else 8 + style)
	var columns := 6 if tower or style == 6 else 4
	var window_width := 22 if tower else (20 if style == 6 else 29)
	for floor_index in stories:
		var top_y := 4 + floori(186.0 * floor_index / stories)
		var height := floori(183.0 / stories)
		for column in columns:
			var left := floori(188.0 * (column + .5) / columns) - window_width / 2
			var shade := .06 * ((column * 5 + floor_index * 3 + style) % 4)
			var blue := glass.lightened(shade) if (column + floor_index) % 5 != 0 else glass.darkened(.17)
			image.fill_rect(Rect2i(left - 2, top_y, window_width + 4, height - 2), stone.darkened(.19))
			image.fill_rect(Rect2i(left, top_y + 2, window_width, height - 6), blue)
			image.fill_rect(Rect2i(left, top_y + 2, window_width, 2), blue.lightened(.21))
			image.fill_rect(Rect2i(left + window_width / 2, top_y + 2, 1, height - 6), stone)
			if not tower:
				image.fill_rect(Rect2i(left - 2, top_y + height - 4, window_width + 4, 2), stone)
		if tower or floor_index % 2 == 0:
			image.fill_rect(Rect2i(0, top_y + height, 190, 1), stone.darkened(.16))
	image.fill_rect(Rect2i(1, 198, 188, 56), stone.darkened(.24))
	for pos in [12, 56, 104, 148]:
		image.fill_rect(Rect2i(pos, 206, 30, 35), glass.darkened(.22))
		image.fill_rect(Rect2i(pos, 205, 30, 2), stone)
	image.fill_rect(Rect2i(85, 227, 18, 27), top.darkened(.24))
	image.fill_rect(Rect2i(1, 247, 188, 2), stone.darkened(.38))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

func build_residential(surface: SurfaceTool, style: int) -> void:
	var bund := style == 6
	var floor_height := .17 if bund else .113
	box(surface, Vector3(0, floor_height * .5, 0), Vector3(1, floor_height, 1), PODIUM, TRIM)
	var upper := .89 if bund else (.80 + style * .026)
	box(surface, Vector3(0, (upper + floor_height) * .5, 0), Vector3(1, upper - floor_height, 1), FACADE, ROOF)
	box(surface, Vector3(0, upper, 0), Vector3(1.035, .030, 1.035), TRIM, ROOF)
	for side in [-1, 1]:
		box(surface, Vector3(0, floor_height + .016, side * .51), Vector3(.43, .021, .092), TRIM, ROOF)
		for offset in [-.33, .33]:
			box(surface, Vector3(offset, floor_height * .5, side * .50), Vector3(.075, floor_height, .034), TRIM, TRIM)
		if style == 1:
			for floor_index in 5:
				var y := .20 + floor_index * .11
				box(surface, Vector3(.12, y, side * .53), Vector3(.33, .015, .10), TRIM, ROOF)
	if bund or style == 1:
		hip_roof(surface, upper, .13 if bund else .16)
	else:
		box(surface, Vector3(-.11, upper + .064, .05), Vector3(.40, .12, .46), TRIM, ROOF)
		box(surface, Vector3(.26, upper + .065, -.18), Vector3(.18, .07, .23), DETAIL, ROOF)

func build_tower(surface: SurfaceTool, style: int) -> void:
	box(surface, Vector3(0, .057, 0), Vector3(1, .114, 1), PODIUM, ROOF)
	var top := .86 + .032 * style
	var width := .68 + .08 * style
	var depth := .70 + .053 * (2 - style)
	box(surface, Vector3(-.055, (.114 + top) * .5, 0), Vector3(width, top - .114, depth), FACADE, ROOF)
	var wing_top := .50 + .11 * style
	box(surface, Vector3(.30, (.114 + wing_top) * .5, .13), Vector3(.30, wing_top - .114, .49), FACADE, ROOF)
	box(surface, Vector3(.30, wing_top, .13), Vector3(.31, .018, .50), TRIM, ROOF)
	box(surface, Vector3(-.055, top + .018, 0), Vector3(width * .92, .037, depth * .92), TRIM, ROOF)
	box(surface, Vector3(-.14, top + .05, -.065), Vector3(width * .43, .045, depth * .46), DETAIL, ROOF)
	for side in [-1, 1]:
		for column in [-1, 1]:
			box(surface, Vector3(-.055 + column * width * .47, (.114 + top) * .5, side * depth * .503),
				Vector3(.035, top - .114, .034), TRIM, ROOF)
		if style == 0:
			box(surface, Vector3(-.055, .51, side * depth * .505), Vector3(width, .019, .05), TRIM, DETAIL)

func box(surface: SurfaceTool, center: Vector3, size: Vector3, walls: Rect2, cap: Rect2) -> void:
	var x := Vector3.RIGHT * size.x * .5
	var y := Vector3.UP * size.y * .5
	var z := Vector3.BACK * size.z * .5
	quad(surface, center + z, x, y, walls)
	quad(surface, center - z, -x, y, walls)
	quad(surface, center + x, -z, y, walls)
	quad(surface, center - x, z, y, walls)
	quad(surface, center + y, x, -z, cap)

func hip_roof(surface: SurfaceTool, y: float, rise: float) -> void:
	var s := .522
	var corners := [Vector3(-s, y, -s), Vector3(s, y, -s), Vector3(s, y, s), Vector3(-s, y, s)]
	var ridge_west := Vector3(-.28, y + rise, 0)
	var ridge_east := Vector3(.28, y + rise, 0)
	triangle(surface, corners[0], corners[1], ridge_east, ROOF)
	triangle(surface, corners[0], ridge_east, ridge_west, ROOF)
	triangle(surface, corners[2], corners[3], ridge_west, ROOF)
	triangle(surface, corners[2], ridge_west, ridge_east, ROOF)
	triangle(surface, corners[3], corners[0], ridge_west, ROOF)
	triangle(surface, corners[1], corners[2], ridge_east, ROOF)

func quad(surface: SurfaceTool, center: Vector3, right: Vector3, up: Vector3, atlas: Rect2) -> void:
	var points := [center - right - up, center - right + up, center + right + up, center + right - up]
	var corners := [Vector2(0, 1), Vector2.ZERO, Vector2(1, 0), Vector2.ONE]
	var normal := right.cross(up).normalized()
	for index in [0, 1, 2, 0, 2, 3]:
		vertex(surface, points[index], corners[index], normal, atlas)

func triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, atlas: Rect2) -> void:
	var normal := (c - a).cross(b - a).normalized()
	vertex(surface, a, Vector2(0, 1), normal, atlas)
	vertex(surface, b, Vector2.ONE, normal, atlas)
	vertex(surface, c, Vector2(.5, 0), normal, atlas)

func vertex(surface: SurfaceTool, point: Vector3, uv: Vector2, normal: Vector3, atlas: Rect2) -> void:
	surface.set_normal(normal)
	surface.set_uv((atlas.position + uv * atlas.size) / float(ATLAS_SIZE))
	surface.add_vertex(point)
