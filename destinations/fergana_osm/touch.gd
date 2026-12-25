extends "res://game_touch_controls.gd"

func mode() -> String:
	if editor_open: return "edit"
	if game.mechanics.blocked(): return "phone"
	if game.mechanics.access.active: return "transition"
	if game.driving: return "drive"
	if not game.player.active: return "transition"
	return "drive" if game.driving else "walk"

func sync() -> void:
	if game==null or game.mechanics==null: return
	var next = mode()
	if next!=kind: cancel_gestures(); kind = next
	var stamp = [size,kind,game.weapons.selected,edit_group,cockpit_view(),current_player_car()]
	if stamp==layout_stamp: return
	layout_stamp = stamp; buttons.clear()
	prepare_controls()
	var group = display_mode()
	var stick = layout.bounds(control_group(),"stick",Vector2(115,size.y-121),Vector2.ONE*STICK_RADIUS*2,size)
	stick_at = stick.get_center(); stick_radius = stick.size.x*.5
	var right = size.x-28; var bottom = size.y-30
	if group in ["walk","drive"]:
		add_button("camera_view","Вид камеры",Vector2(right-285,350),Vector2(58,58))
		add_button("phone","Телефон",Vector2(right-45,200),Vector2(58,58),MINT)
		add_button("gear","Оружие",Vector2(right-125,200),Vector2(58,58))
		add_button("settings","Настройки",Vector2(right-205,200),Vector2(58,58))
		add_button("layout","Кнопки",Vector2(75,210),Vector2(90,48))
		add_button("enter","Выйти" if group=="drive" else "Сесть",Vector2(right-205,bottom-115),Vector2(74,74))
		add_button("interact","Действие",Vector2(right-120,bottom-35),Vector2(78,78),MINT)
		if group=="walk":
			add_button("jump","Прыжок",Vector2(right-40,bottom-120),Vector2(76,76))
			if game.weapons!=null or editor_open:
				add_button("fire","Удар" if game.weapons.selected<0 else "Огонь",Vector2(right-40,bottom-210),Vector2(88,88),WARM)
				if game.weapons.selected>0:add_button("aim","Прицел",Vector2(right-140,bottom-200),Vector2(74,74))
		else:
			add_button("gas","Газ",Vector2(right-40,bottom-35),Vector2(88,88),MINT)
			add_button("reverse","Назад",Vector2(right-215,bottom-35),Vector2(74,74))
			add_button("brake","Ручник",Vector2(right-40,bottom-130),Vector2(82,82),WARM)
			add_button("boost","Ускорение",Vector2(right-140,bottom-200),Vector2(76,76),WARM)
			add_button("radio","Радио",Vector2(right-285,200),Vector2(58,58))
			add_button("radio_power","Радио вкл/выкл",Vector2(right-365,200),Vector2(58,58))
	arrange_cockpit()
	edit_buttons.clear()
	if editor_open: build_editor_buttons()
	queue_redraw()

func _process(_delta: float) -> void:
	sync()
	advance_cockpit(_delta)
	if kind in ["walk","drive"]:
		game.touch_motion = Vector2(axis.x, -throttle()) if kind=="drive" else axis
		game.brake = held("brake"); game.mechanics.boosting = false
		game.mechanics.aiming = aim
	else:
		game.touch_motion = Vector2.ZERO; game.brake = false; game.mechanics.boosting = false

func handle(event: InputEvent) -> bool:
	if not (event is InputEventScreenTouch or event is InputEventScreenDrag): return false
	# Base controller owns simultaneous stick, camera, fire and held pedal fingers.
	return super.handle(event)

func activate(id: String) -> void:
	match id:
		"camera_view":
			if game.first_person!=null: game.first_person.toggle()
		"boost": cycle_speed_mode()
		"gearshift":shift_gear()
		"aim": aim = not aim
		"phone": game.mechanics.set_phone(not game.mechanics.phone_open)
		"gear": game.mechanics.show_inventory(not game.mechanics.inventory.visible)
		"settings": game.mechanics.settings.open()
		"layout": open_layout_editor()
		"jump": game.jump = true
		"enter": game.interact_car()
		"interact": game.mechanics.interact()
		"radio": game.mechanics.radio.tune((game.mechanics.radio.station+1)%game.mechanics.Radio.STATIONS.size())
		"radio_power": game.mechanics.radio.tune(game.mechanics.radio.power_station())
	sync()

func open_layout_editor() -> void:
	super.open_layout_editor()
