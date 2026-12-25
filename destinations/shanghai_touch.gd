extends "res://game_touch_controls.gd"

func mode() -> String:
	if editor_open: return "edit"
	if game.phone_open or game.departures.visible or game.map_panel.visible or game.armory_panel.visible or game.shop_panel.visible:
		return "phone"
	if game.vehicle_access.active: return "transition"
	if game.active_car!=null: return "drive"
	if game.overview:
		return "overview"
	return "gear" if gear and game.player.active else "walk"

func sync() -> void:
	if game.departures == null:
		return
	var next := mode()
	var action: String = game.action_caption()
	var can_enter: bool = game.player.active and (game.nearby_car()!=null or game.traffic.nearby_takeover(game.player.position)!=null)
	var stamp := [size, next, action, game.player.active, game.weapons.selected, game.owns.size(),can_enter,edit_group,cockpit_view(),current_player_car()]
	if stamp == layout_stamp:
		return
	if next != kind:
		cancel_gestures()
		if next not in ["walk", "gear"]:
			aim = false
			gear = false
		kind = next
	layout_stamp = stamp
	buttons.clear()
	prepare_controls()
	var display_kind=display_mode()
	var stick = layout.bounds(control_group(), "stick", Vector2(115, size.y - 121), Vector2.ONE * STICK_RADIUS * 2, size)
	stick_at = stick.get_center()
	stick_radius = stick.size.x * .5
	var right := size.x - 36.0
	var bottom := size.y - 36.0
	if display_kind in ["walk","drive"]: add_button("camera_view","Вид камеры",Vector2(right-294,350),Vector2(58,58))
	if display_kind == "walk":
		add_button("phone","Телефон",Vector2(right-58,193),Vector2(112,51),MINT)
		add_button("settings","Настройки",Vector2(right-294,193),Vector2(56,51))
		if game.player.active:
			add_button("view", "Герой", Vector2(115, size.y - 230), Vector2(96, 54))
			add_button("run", "Бег", Vector2(right - 127, bottom - 35), Vector2(76, 58))
			add_button("jump", "Прыжок", Vector2(right - 32, bottom - 35), Vector2(76, 58))
			add_button("gear", "Оружие", Vector2(right - 178, 193), Vector2(105, 51))
			if can_enter:
				add_button("enter","Сесть / захватить",Vector2(right-228,bottom-110),Vector2(86,58),MINT)
			if game.weapons!=null:
				add_button("fire", "Удар" if game.weapons.selected<0 else "Огонь", Vector2(right - 40, bottom - 181), Vector2(88, 65), WARM)
				if game.weapons.selected>0:add_button("aim", "Прицел", Vector2(right - 140, bottom - 181), Vector2(87, 56))
		if not action.is_empty():
			add_button("interact", action, Vector2(right - 103, bottom - 110), Vector2(175, 58), MINT)
	elif display_kind == "drive":
		add_button("boost","Ускорение",Vector2(right-132,bottom-135),Vector2(86,64),WARM)
		add_button("phone","Телефон",Vector2(right-58,193),Vector2(112,51),MINT)
		add_button("settings","Настройки",Vector2(right-294,193),Vector2(56,51))
		add_button("enter","Выйти",Vector2(right-204,bottom-110),Vector2(85,58),MINT)
		add_button("gas","Газ",Vector2(right-33,bottom-146),Vector2(78,83),WARM)
		add_button("reverse","Назад",Vector2(right-33,bottom-40),Vector2(78,72))
		add_button("brake","Ручник / дрифт",Vector2(right-132,bottom-40),Vector2(86,64))
		add_button("radio","Станция",Vector2(right-179,193),Vector2(92,51))
		add_button("radio_power","Радио",Vector2(right-224,257),Vector2(80,51))
	elif display_kind == "overview":
		add_button("view", "К герою", Vector2(115, size.y - 230), Vector2(96, 54))
		add_button("up", "Выше", Vector2(right - 109, bottom - 35), Vector2(72, 58))
		add_button("down", "Ниже", Vector2(right - 30, bottom - 35), Vector2(72, 58))
	elif display_kind == "gear":
		var origin := size * .5 - Vector2(0, 54)
		for slot in Weapons.ITEMS.size():
			var point := origin + Vector2((slot % 3 - 1) * 203, (floori(slot / 3.0) - 1) * 60)
			var color := WHITE if slot in game.owns else Color("899ea7")
			add_button("slot_%d" % slot, Weapons.ITEMS[slot]["name"], point, Vector2(195, 51), color)
		center_row([["stow", "Убрать"], ["reload", "Перезарядить"], ["gear", "Закрыть"]], origin.y + 98, 142)
	arrange_cockpit()
	edit_buttons.clear()
	if editor_open: build_editor_buttons()
	queue_redraw()

func has_stick() -> bool:
	if editor_open: return true
	return (game.player.active or kind=="drive") and super.has_stick()
