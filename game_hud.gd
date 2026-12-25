extends CanvasLayer

const Minimap = preload("res://game_minimap.gd")
const Phone = preload("res://game_phone.gd")
const Scope = preload("res://game_scope.gd")
const Wardrobe = preload("res://game_wardrobe.gd")
var cash: Label
var clock: Label
var pursuit: Label
var objective: Label
var interaction: Label
var controls: Label
var toast: Label
var health: Label
var health_bar: ProgressBar
var equipment: Label
var vehicle_health: Label
var fuel: Label
var radio_station: Label
var radio_program: Label
var sight: Label
var scope: Control
var minimap: Control
var armory_panel: VBoxContainer
var armory_items: Label
var menu_title: Label
var menu_tip: Label
var supplies: Label
var phone: Control
var sleep_fade: ColorRect
var wardrobe_gallery: GridContainer
var wardrobe_cards: Array[Dictionary] = []
var wardrobe_images: Dictionary = {}

func _ready() -> void:
	var frame = Control.new()
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)
	scope = Scope.new()
	scope.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scope.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scope.resized.connect(scope.queue_redraw)
	frame.add_child(scope)
	scope.hide()
	var left = panel_at(frame, Control.PRESET_TOP_LEFT, Vector2(24,22), Vector2(354,0))
	text(left,str(ProjectSettings.get_setting("application/config/name")).to_upper(),24,Color("ffdfaa"))
	clock = text(left,"",15,Color("b6ccd8"))
	objective = text(left,"",17,Color("edf2f0"))
	var right = panel_at(frame, Control.PRESET_TOP_RIGHT, Vector2(-225,22),Vector2(201,0))
	cash = text(right,"",28,Color("b8efc8"))
	cash.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	pursuit = text(right,"",15,Color("ffd494"))
	pursuit.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	health = text(right,"",14,Color("beded4"))
	health_bar = ProgressBar.new()
	health_bar.show_percentage = false
	health_bar.max_value = 100
	health_bar.custom_minimum_size.y = 6
	health_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	health_bar.add_theme_stylebox_override("fill",bar_style(Color("78cda3")))
	health_bar.add_theme_stylebox_override("background",bar_style(Color("37475a")))
	right.add_child(health_bar)
	equipment = text(right,"",14,Color("f4d196"))
	equipment.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	equipment.hide()
	vehicle_health = text(right,"",14,Color("d6e3ee"))
	vehicle_health.hide()
	fuel = text(right,"",13,Color("b7e9dc"))
	fuel.hide()
	radio_station = text(right,"",13,Color("a6d8e7"))
	radio_station.hide()
	radio_program = text(right,"",12,Color("b8bfc9"))
	radio_program.hide()
	supplies = text(right,"",14,Color("bef0dc"))
	supplies.hide()
	if minimap==null: minimap = Minimap.new()
	minimap.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	minimap.offset_left = 24; minimap.offset_right = 231
	minimap.offset_top = -304; minimap.offset_bottom = -115
	if OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--touch-preview"):
		minimap.offset_top = -420; minimap.offset_bottom = -231
	frame.add_child(minimap)
	sight = text(frame,"+",23,Color("f6f3e6"))
	sight.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	sight.offset_left = -19; sight.offset_right = 19
	sight.offset_top = -18; sight.offset_bottom = 18
	sight.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sight.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sight.add_theme_color_override("font_outline_color",Color("18212a"))
	sight.add_theme_constant_override("outline_size",4)
	sight.hide()
	armory_panel = panel_at(frame,Control.PRESET_CENTER,Vector2(-231,-172),Vector2(462,0))
	menu_title = text(armory_panel,"",22,Color("ffdfaa"))
	armory_items = text(armory_panel,"",16,Color("e0e8ee"))
	armory_items.add_theme_constant_override("line_spacing",6)
	build_wardrobe_gallery()
	menu_tip = text(armory_panel,"",14,Color("becad4"))
	text(armory_panel,"F или Esc — закрыть",14,Color("becad4"))
	armory_panel.get_parent().hide()
	var lower = VBoxContainer.new()
	lower.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	lower.offset_top = -116
	lower.offset_left = 24; lower.offset_right = -24
	lower.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(lower)
	toast = text(lower,"",19,Color("ffdc9f"))
	interaction = text(lower,"",20,Color("f9f7ed"))
	controls = text(lower,"",14,Color("d9e5eb"))
	for label in [toast,interaction,controls]:
		label.custom_minimum_size.y = 27
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_outline_color",Color("10202b"))
		label.add_theme_constant_override("outline_size", 7)
	phone = Phone.new()
	phone.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	sleep_fade = ColorRect.new()
	sleep_fade.color = Color.BLACK
	sleep_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sleep_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(sleep_fade)
	sleep_fade.hide()
	phone.offset_left = -337; phone.offset_top = -633
	phone.offset_right = -25; phone.offset_bottom = -88
	frame.add_child(phone)

func panel_at(parent: Control, anchor: int, offset: Vector2, minimum: Vector2) -> VBoxContainer:
	var panel = PanelContainer.new()
	panel.set_anchors_and_offsets_preset(anchor)
	panel.offset_left = offset.x; panel.offset_top = offset.y
	panel.offset_right = offset.x + minimum.x
	panel.custom_minimum_size = minimum
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style = StyleBoxFlat.new()
	style.bg_color = Color(.037,.075,.115,.91)
	style.set_corner_radius_all(10)
	style.content_margin_left = 17; style.content_margin_right = 17
	style.content_margin_top = 11; style.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)
	var column = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 5)
	panel.add_child(column)
	return column

func build_wardrobe_gallery() -> void:
	wardrobe_gallery = GridContainer.new()
	wardrobe_gallery.columns = 2
	wardrobe_gallery.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wardrobe_gallery.add_theme_constant_override("h_separation",8)
	wardrobe_gallery.add_theme_constant_override("v_separation",8)
	armory_panel.add_child(wardrobe_gallery)
	for i in range(4):
		var box = PanelContainer.new()
		box.custom_minimum_size.x = 195
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var surface = bar_style(Color("182939"))
		surface.content_margin_left = 8
		surface.content_margin_right = 8
		surface.content_margin_top = 5
		surface.content_margin_bottom = 6
		surface.set_border_width_all(1)
		box.add_theme_stylebox_override("panel",surface)
		wardrobe_gallery.add_child(box)
		var column = VBoxContainer.new()
		column.add_theme_constant_override("separation",1)
		box.add_child(column)
		var picture = TextureRect.new()
		picture.custom_minimum_size.y = 77
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(picture)
		var nameplate = text(column,"",13,Color("edf2f2"))
		var status = text(column,"",12,Color("a8bac6"))
		wardrobe_cards.append({"box":box,"picture":picture,"name":nameplate,"status":status,"surface":surface})
	wardrobe_gallery.hide()

func show_wardrobe_cards(category: int,owned: Array,worn: int,feminine: bool,start: int) -> void:
	var items: Array = Wardrobe.ITEMS[category]
	for slot in range(wardrobe_cards.size()):
		var index = start+slot
		var card = wardrobe_cards[slot]
		card["box"].visible = index<items.size()
		if index>=items.size():
			continue
		var available = owned.has(index)
		var equipped = index==worn
		card["name"].text = "%d  %s" % [slot+1,items[index][0]]
		var empty_slot = index==0 and category in [Wardrobe.HAT,Wardrobe.DRESS]
		card["status"].text = ("Выбрано" if empty_slot else "Надето") if equipped else ("" if empty_slot else ("В шкафу" if available else "$%d · в магазине" % items[index][1]))
		card["status"].modulate = Color("b3ead0") if equipped else Color("a8bac6")
		card["surface"].bg_color = Color("21433e") if equipped else (Color("1d3143") if available else Color("152636"))
		card["surface"].border_color = Color("7bc9aa") if equipped else Color("2d485a")
		var filename = Wardrobe.thumbnail_path(category,index,feminine)
		if not wardrobe_images.has(filename):
			wardrobe_images[filename] = load(filename) if ResourceLoader.exists(filename) else null
		card["picture"].texture = wardrobe_images[filename]
		card["picture"].modulate.a = 1.0 if available else .73
		card["picture"].visible = not filename.is_empty()

func bar_style(color: Color) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(3)
	return style

func text(parent: Control, value: String, size: int, color: Color) -> Label:
	var label = Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size",size)
	label.modulate = color
	parent.add_child(label)
	return label
