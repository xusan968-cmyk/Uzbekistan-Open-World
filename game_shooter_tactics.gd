extends RefCounted

const Session = preload("res://game_session.gd")
const LABELS = ["Легко", "Нормально", "Сложно"]
const PROFILES = [
	{"think": .39, "reaction": .66, "pause": .78, "spread": .014, "pace": 3.1, "memory": 2.0},
	{"think": .26, "reaction": .39, "pause": .50, "spread": .008, "pace": 3.8, "memory": 4.0},
	{"think": .18, "reaction": .23, "pause": .32, "spread": .005, "pace": 4.3, "memory": 6.0},
]

var grid = AStarGrid2D.new()

static func picker(parent: Control) -> OptionButton:
	var option = OptionButton.new()
	option.name = "ShooterDifficulty"
	option.custom_minimum_size.x = 152
	option.tooltip_text = "Сложность ботов в перестрелке"
	for caption in LABELS:
		option.add_item("ИИ · " + caption)
	parent.add_child(option)
	option.select(Session.shooter_difficulty)
	option.item_selected.connect(func(index: int):
		Session.shooter_difficulty = index
		Session.save_preferences())
	return option

func build(obstacles: Array) -> void:
	grid.region = Rect2i(-26, -22, 53, 45)
	grid.cell_size = Vector2(2, 2)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for obstacle: Rect2 in obstacles:
		var padded = obstacle.grow(.7)
		var first = Vector2i((padded.position / grid.cell_size).ceil())
		var last = Vector2i((padded.end / grid.cell_size).floor())
		var cells = Rect2i(first, last - first + Vector2i.ONE).intersection(grid.region)
		if cells.has_area(): grid.fill_solid_region(cells)

func nearest_cell(point: Vector3) -> Vector2i:
	var cell = Vector2i((Vector2(point.x, point.z) / grid.cell_size).round())
	cell = cell.clamp(grid.region.position, grid.region.end - Vector2i.ONE)
	if not grid.is_point_solid(cell): return cell
	for radius in range(1, 5):
		for x in range(-radius, radius + 1):
			for z in range(-radius, radius + 1):
				if maxi(absi(x), absi(z)) != radius: continue
				var candidate = cell + Vector2i(x, z)
				if grid.region.has_point(candidate) and not grid.is_point_solid(candidate): return candidate
	return cell

func path(start: Vector3, goal: Vector3) -> PackedVector2Array:
	return grid.get_point_path(nearest_cell(start), nearest_cell(goal), true)
