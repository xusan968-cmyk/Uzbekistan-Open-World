extends Control
# A separate canvas item rotates without redrawing the SVG/city map each frame.
var poll = 0.0
var forward = Vector3.FORWARD

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 5

static func polygon(center: Vector2,direction: Vector3) -> PackedVector2Array:
	var along = Vector2(direction.x,direction.z)
	if along.length_squared()<.00001: along = Vector2.UP
	along = along.normalized()
	var side = Vector2(-along.y,along.x)
	return PackedVector2Array([center+along*10,center-along*6+side*5.5,center-along*2,center-along*6-side*5.5])

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	poll -= delta
	if poll>0: return
	poll = .033
	var chart = get_parent()
	position = chart.pointer_position()
	var camera: Camera3D = chart.view_camera
	var direction = -camera.global_basis.z if is_instance_valid(camera) else Vector3.FORWARD
	if Vector2(direction.x,direction.z).length_squared()>.00001:
		forward = direction
	queue_redraw()

func _draw() -> void:
	var shape = polygon(Vector2.ZERO,forward)
	draw_colored_polygon(shape,Color("f7f4df"))
	shape.append(shape[0])
	draw_polyline(shape,Color("102a38"),2.0,true)
