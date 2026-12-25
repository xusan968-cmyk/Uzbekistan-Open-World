extends Node3D

signal changed
signal notice(text: String)

const Session = preload("res://game_session.gd")
const SAVE_SECTION := "fergana_centre_courier"
const RANGE := 4.4
const DEPOT := {"title":"Почтамт", "at":Vector3(-1054.31,.05,-79.79)}
# Roadside handoff points use the local metre coordinates of the current OSM extract.
const ORDERS := [
	{"id":"park", "title":"Парк Аль-Фергани", "at":Vector3(-1009.56,.05,-770.55), "pay":48},
	{"id":"museum", "title":"Краеведческий музей", "at":Vector3(-717.47,.05,-968.58), "pay":60},
	{"id":"arts", "title":"Дворец искусств", "at":Vector3(879.11,.05,595.69), "pay":105},
]

var profile_path := ""
var wallet := Session.STARTING_DOLLARS
var delivered := 0
var active := ""
var marker: Node3D
var sign: Label3D

func install(path: String) -> void:
	profile_path = path
	var save := ConfigFile.new()
	if save.load(profile_path) == OK:
		read_state(save)
	marquee()
	update_marker()

func order_for(id: String) -> Dictionary:
	for order in ORDERS:
		if order.id == id:
			return order
	return {}

func destination() -> Dictionary:
	return DEPOT if active.is_empty() else order_for(active)

func at_counter(point: Vector3) -> bool:
	return point.distance_squared_to(destination().at) <= RANGE * RANGE

func caption() -> String:
	return "Взять заказ" if active.is_empty() else "Передать посылку"

func payout() -> int:
	return int(ORDERS[delivered % ORDERS.size()].pay) if active.is_empty() else int(order_for(active).pay)

func interact(point: Vector3, driving: bool) -> void:
	if not at_counter(point):
		return
	if driving:
		notice.emit("Остановись и выйди из машины")
		return
	var save := ConfigFile.new()
	var error := save.load(profile_path)
	if error != OK and error != ERR_FILE_NOT_FOUND:
		notice.emit("Не удалось открыть сохранение карьеры")
		return
	var before := [delivered, active]
	read_state(save)
	if before != [delivered, active]:
		update_marker()
		changed.emit()
		notice.emit("Заказ в карьере обновился")
		return
	var completed := not active.is_empty()
	var selected: Dictionary = order_for(active) if completed else ORDERS[delivered % ORDERS.size()]
	var new_active: String = "" if completed else selected.id
	var reward := int(selected.pay) if completed else 0
	save.set_value(SAVE_SECTION, "active", new_active)
	save.set_value(SAVE_SECTION, "delivered", delivered + int(completed))
	save.set_value("courier", "wallet", wallet + reward)
	if not write_state(save):
		changed.emit()
		notice.emit("Не удалось сохранить заказ. Попробуй снова")
		return
	read_state(save)
	update_marker()
	changed.emit()
	if completed:get_node("/root/FfcAwards").delivery(reward)
	notice.emit("Посылка доставлена · +$%d" % reward if completed else "Посылка получена · %s" % selected.title)

func read_state(save: ConfigFile) -> void:
	wallet = maxi(0, int(save.get_value("courier", "wallet", Session.STARTING_DOLLARS)))
	delivered = maxi(0, int(save.get_value(SAVE_SECTION, "delivered", 0)))
	var id := str(save.get_value(SAVE_SECTION, "active", ""))
	active = "" if order_for(id).is_empty() else id

func write_state(save: ConfigFile) -> bool:
	var staged := "%s.delivery-%d.tmp" % [profile_path, OS.get_process_id()]
	if save.save(staged) != OK:
		return false
	if DirAccess.rename_absolute(staged, profile_path) == OK:
		return true
	DirAccess.remove_absolute(staged)
	return false

func marquee() -> void:
	marker = Node3D.new()
	marker.name = "CourierMarker"
	add_child(marker)
	var ring := TorusMesh.new()
	ring.inner_radius = .80
	ring.outer_radius = 1.0
	ring.rings = 24
	ring.ring_segments = 6
	var visual := MeshInstance3D.new()
	visual.mesh = ring
	visual.position.y = .07
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.visibility_range_end = 126.0
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color("ffc37b")
	visual.material_override = material
	marker.add_child(visual)
	sign = Label3D.new()
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.position.y = 1.65
	sign.font_size = 44
	sign.outline_size = 9
	sign.pixel_size = .008
	sign.modulate = Color("ffe2b1")
	sign.visibility_range_end = 108.0
	marker.add_child(sign)

func update_marker() -> void:
	marker.position = destination().at
	sign.text = "КУРЬЕР · ПОЧТАМТ" if active.is_empty() else "ПЕРЕДАЧА ПОСЫЛКИ"
