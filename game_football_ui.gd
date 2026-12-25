extends CanvasLayer
var controller: Node3D
var panel: PanelContainer
var score: Control
var hint: Label
var choice: Label
var root: Control
var touch: Control
var match_buttons: HBoxContainer
var open_button: Button
var radar: Control
var role_picker: OptionButton
var role_hint: Label
var reticle: Control
var controls_button: Button
const ROLES = ["forward","midfielder","defender","keeper"]
const BONUSES = ["Нападающий: помощь в наведении и сильный удар.","ЦП: точные пасы на ход и передачи до 60 м.","Защитник: увеличенный радиус отбора, подкат восстанавливается быстрее.","Вратарь: ловля руками в своей штрафной (E / перчатка), длинные пасы до 75 м."]

func install(owner_game: Node3D) -> void:
	controller = owner_game
	layer = 27
	root = Control.new(); root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	reticle=preload("res://game_football_reticle.gd").new();reticle.name="FootballAim"
	root.add_child(reticle);reticle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);reticle.hide()
	score=preload("res://game_football_scoreboard.gd").new();root.add_child(score);score.install()
	hint = Label.new(); hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_constant_override("outline_size",5); hint.add_theme_color_override("font_outline_color",Color("10262b"))
	root.add_child(hint); hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE); hint.offset_top = -58; hint.offset_bottom = -25
	open_button = Button.new(); open_button.text = "Футбол · команды"
	root.add_child(open_button); open_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	open_button.offset_left = -210; open_button.offset_right = -20; open_button.offset_top = -35; open_button.offset_bottom = 15
	open_button.pressed.connect(controller.open_lobby)
	panel = PanelContainer.new(); root.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left = -280; panel.offset_right = 280; panel.offset_top = -295; panel.offset_bottom = 295
	var style = StyleBoxFlat.new(); style.bg_color = Color("152b38"); style.set_corner_radius_all(16)
	style.content_margin_left = 20; style.content_margin_right = 20; style.content_margin_top = 18; style.content_margin_bottom = 18
	panel.add_theme_stylebox_override("panel",style)
	var scroll=ScrollContainer.new();scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;scroll.custom_minimum_size.y=440;panel.add_child(scroll)
	var column = VBoxContainer.new();column.size_flags_horizontal=Control.SIZE_EXPAND_FILL; column.add_theme_constant_override("separation",10); scroll.add_child(column)
	var title = Label.new(); title.text = controller.site.name+" · Футбол"; title.add_theme_font_size_override("font_size",22); column.add_child(title)
	choice = Label.new(); choice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; column.add_child(choice)
	role_picker = OptionButton.new(); role_picker.custom_minimum_size.y = 42; column.add_child(role_picker)
	for role in ROLES: role_picker.add_item(controller.match_state.ROLE_NAMES[role])
	role_hint = Label.new(); role_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; column.add_child(role_hint)
	role_hint.text = BONUSES[0]
	role_picker.item_selected.connect(func(index): controller.selected_role = ROLES[index]; role_hint.text = BONUSES[index])
	controls_button=button(column,"Управление",func():controller.controls_menu.open());controls_button.name="FootballControls"
	button(column,"Зелёная команда · Нефтчи",func(): controller.request_team(0))
	button(column,"Синяя команда · Гости",func(): controller.request_team(1))
	button(column,"Новый матч (хост)",controller.restart_match)
	button(column,"Выйти из матча",controller.request_leave)
	button(column,"В главное меню",controller.save_to_menu)
	button(column,"Закрыть",controller.close_lobby)
	panel.hide(); score.hide(); hint.hide(); open_button.hide()
	radar = preload("res://game_football_radar.gd").new(); radar.controller = controller
	root.add_child(radar); radar.position = Vector2(18,112); radar.size = Vector2(190,112); radar.hide()
	touch = preload("res://game_football_touch.gd").new()
	touch.controller = controller; root.add_child(touch); touch.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); touch.hide()

func button(parent: Node,text: String,action: Callable) -> Button:
	var b = Button.new(); b.text = text; b.custom_minimum_size.y = 40; parent.add_child(b); b.pressed.connect(action)
	return b

func refresh() -> void:
	var m = controller.match_state
	var active: bool = controller.local_slot>=0
	score.visible = active
	hint.visible = active
	radar.visible = active
	if active: radar.queue_redraw()
	touch.visible = active and controller.mobile and not panel.visible
	reticle.visible = active and not panel.visible and m.phase=="play"
	open_button.visible = controller.near_gate() and not active and not panel.visible
	if active:score.update_match(m,controller.local_slot)
	var c=controller.controls
	hint.text = "%s/%s/%s/%s · движение    %s · удар    %s · пас    %s · просить пас    %s · подкат    Esc · команды · F1 · управление"%[c.key_label("forward"),c.key_label("left"),c.key_label("back"),c.key_label("right"),c.key_label("shot"),c.key_label("pass"),c.key_label("request"),c.key_label("tackle")] if not controller.mobile else "Крестик → удар и пас · Рука → просить пас · Бутса → подкат · ⇈ бег · ☰ команды / управление"
	if active:
		var position_role = m.role(controller.local_slot)
		if position_role=="keeper": hint.text += "\n%s / перчатка — поймать мяч в своей штрафной · пас — передача"%c.key_label("catch")
		if m.hands_owner==controller.local_slot: hint.text += " · Мяч в руках"
	if m.request_left>0 and active:
		if m.pass_request_slot==controller.local_slot: hint.text += "\nПас запрошен"
		elif m.ball_owner==controller.local_slot and m.pass_request_slot/11==controller.local_slot/11: hint.text += "\nПартнёр просит пас — ПКМ / кнопка паса"
	var green = 0
	for slot in m.players.values():
		if slot<11: green += 1
	choice.text = "11 на 11 · Игроков: зелёные %d, синие %d. Остальные места занимают NPC. Вратари тоже играют.\nПодойди ко входу на поле и выбери команду." % [green,m.players.size()-green]
