extends Node

const Settings = preload("res://game_settings.gd")
const Travel = preload("res://game_intercity.gd")
const Session = preload("res://game_session.gd")
const ROUTES := [
	{"name":"Москва · Внуково","scene":Travel.MOSCOW,"destination":"moscow"},
	{"name":"Шанхай · Пудун","scene":Travel.SHANGHAI,"destination":"shanghai"},
	{"name":"Облёт Ферганы","scene":"","destination":"fergana_demo"}
]
const DURATION := 22.5

var world: Node3D
var panel: PanelContainer
var flying := false
var elapsed := 0.0
var route: Dictionary = {}
var plane: Node3D
var parked: Transform3D
var departure := Vector3.ZERO
var direction := Vector3.FORWARD
var phase := ""

func install(city: Node3D) -> void:
	world = city
	plane = city.get_node("FerganaGeometry/AirportA320_0")
	parked = plane.global_transform
	var runway: Array = city.data.airport.runway
	departure = Vector3(runway[-1][0],.13,runway[-1][1])
	direction = (Vector3(runway[0][0],.13,runway[0][1])-departure).normalized()

func build_interface(frame: Control) -> void:
	panel = PanelContainer.new()
	panel.name = "AirportDepartures"
	frame.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left = -310
	panel.offset_right = 310
	panel.offset_top = -205
	panel.offset_bottom = 205
	var style := StyleBoxFlat.new()
	style.bg_color = Color("142832")
	style.set_corner_radius_all(14)
	style.set_content_margin_all(22)
	panel.add_theme_stylebox_override("panel",style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",12)
	panel.add_child(column)
	Settings.title(column,"Ферганский аэропорт",26,Settings.INK)
	Settings.title(column,"Табло вылета · Airbus A320",17,Settings.SOFT)
	for entry in ROUTES:
		var button := Settings.button(column,entry.name)
		button.pressed.connect(begin.bind(entry))
		button.disabled = not entry.scene.is_empty() and not ResourceLoader.exists(entry.scene,"PackedScene")
	Settings.title(column,"Ташкент и Самарканд · рейсы откроются позже",15,Settings.SOFT)
	Settings.button(column,"Закрыть").pressed.connect(close)
	panel.hide()

func counter() -> Vector3:
	return Vector3(world.data.airport.counter[0],.43,world.data.airport.counter[1])

func nearby() -> bool:
	return not world.driving and world.player.active and world.player.global_position.distance_to(counter())<4.6

func blocked() -> bool:
	return flying or (panel!=null and panel.visible)

func interact() -> bool:
	if panel.visible:
		close()
		return true
	if not nearby(): return false
	if world.law.level>0:
		world.show_notice("Сначала уйди от погони")
		return true
	panel.show()
	world.weapons.release_trigger()
	world.touch_motion = Vector2.ZERO
	world.update_mouse()
	return true

func close() -> void:
	panel.hide()
	world.update_mouse()

func begin(selected: Dictionary) -> void:
	if flying or not nearby() or world.law.level>0: return
	var lan := get_node_or_null("/root/FfcLan")
	if lan!=null and lan.is_room():
		world.show_notice("Город комнаты выбирается в меню игры по Wi-Fi")
		return
	if not selected.scene.is_empty() and not ResourceLoader.exists(selected.scene,"PackedScene"): return
	if not world.mechanics.save_inventory(): return
	route = selected
	elapsed = 0
	flying = true
	panel.hide()
	world.player.set_seated(true)
	world.weapons.release_trigger()
	world.weapons.mount.hide()
	world.hud.minimap.hide()
	plane.get_node("AirframeCollision").collision_layer = 0
	world.update_mouse()
	advance(0)

func advance(delta: float) -> void:
	if not flying: return
	elapsed += delta
	if elapsed>=DURATION:
		finish()
		return
	var roll := minf(elapsed,12.0)/12.0
	var distance := 1050.0*roll*roll
	var altitude := 115.0*pow(maxf(0,(roll-.58)/.42),1.3)
	if elapsed>12:
		distance += (elapsed-12)*82.0
		altitude += (elapsed-12)*8.5
	plane.global_position = departure+direction*distance+Vector3.UP*altitude
	plane.global_basis = Basis.looking_at((direction+Vector3.UP*(.14 if roll>.62 else 0.0)).normalized())
	world.player.global_position = plane.global_position+Vector3.UP*3
	phase = "Взлёт · Airbus A320" if elapsed<12 else "В полёте · "+str(route.name)
	view()

func view() -> void:
	if not flying: return
	var side := direction.cross(Vector3.UP)
	world.camera.global_position = plane.global_position-direction*35+side*34+Vector3.UP*13
	world.camera.look_at(plane.global_position+Vector3.UP*4)
	world.camera.fov = 54
	var fade: float = maxf(1.0-smoothstep(0,.7,elapsed),smoothstep(DURATION-.7,DURATION,elapsed))
	world.hud.sleep_fade.show()
	world.hud.sleep_fade.modulate.a = fade
	world.hud.interaction.text = phase

func restore() -> void:
	flying = false
	plane.global_transform = parked
	plane.get_node("AirframeCollision").collision_layer = 1
	world.player.stand_at(counter()+Vector3(1.4,0,0))
	world.hud.sleep_fade.hide()
	world.hud.sleep_fade.modulate.a = 1
	world.hud.minimap.show()
	world.camera.fov = 71
	world.pitch = .27
	world.update_camera(1)
	world.update_mouse()

func finish() -> void:
	var next: Dictionary = route.duplicate()
	restore()
	if str(next.scene).is_empty():
		world.show_notice("Ты в аэропорту Ферганы")
		return
	var result := Travel.travel(get_tree(),next.scene,next.destination,true,world.mechanics.clock)
	if result!=OK: world.show_notice("Аэропорт назначения недоступен")
