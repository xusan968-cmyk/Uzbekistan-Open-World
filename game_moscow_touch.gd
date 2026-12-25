extends "res://game_touch_controls.gd"

func mode() -> String:
	if game.flight_time>=0 or game.vehicle_access.active or game.apartment.travelling: return "transition"
	if game.terminal.light_airfield.piloted!=null: return "pilot"
	if editor_open: return "edit"
	if game.phone_open or game.map_panel.visible or game.flight_panel.visible or game.armory_panel.visible: return "phone"
	if game.overview: return "overview"
	if game.active_car!=null: return "drive"
	if game.riding_transport(): return "passenger"
	return "gear" if gear else "walk"

func sync() -> void:
	if game==null or game.map_panel==null or game.armory_panel==null: return
	var next = mode()
	if next!=kind:
		cancel_gestures()
		if next not in ["walk","gear"]:
			aim = false
			gear = false
		kind = next
	var stamp = [size,kind,edit_group,game.weapons.selected,game.owns.size(),cockpit_view(),current_player_car()]
	if stamp==layout_stamp: return
	layout_stamp = stamp
	buttons.clear()
	prepare_controls()
	var display_kind = display_mode()
	var stick = layout.bounds(control_group(),"stick",Vector2(115,size.y-121),Vector2.ONE*STICK_RADIUS*2,size)
	stick_at = stick.get_center()
	stick_radius = stick.size.x*.5
	var bottom = size.y-30
	var right = size.x-28
	if display_kind in ["walk","drive"]: add_button("camera_view","Вид камеры",Vector2(right-294,350),Vector2(58,58))
	match display_kind:
		"walk":
			add_button("phone","Телефон",Vector2(right-58,193),Vector2(112,51),MINT)
			add_button("gear","Оружие",Vector2(right-178,193),Vector2(105,51))
			if not editor_open: add_button("settings","Настройки",Vector2(right-294,193),Vector2(56,51))
			add_button("view","Герой",Vector2(96,330),Vector2(103,48))
			add_button("run","Бег",Vector2(right-226,bottom-38),Vector2(101,58))
			add_button("enter","Сесть",Vector2(right-226,bottom-106),Vector2(105,57))
			add_button("interact","Действие",Vector2(right-116,bottom-39),Vector2(106,70),MINT)
			add_button("jump","Прыжок",Vector2(right-45,bottom-117),Vector2(90,68))
			if game.weapons!=null or editor_open:
				var shot = "Бросок" if game.weapons.selected==Weapons.GRENADE_SLOT else ("Удар" if game.weapons.selected<=0 else "Огонь")
				add_button("fire",shot,Vector2(right-45,bottom-199),Vector2(90,80),WARM)
				if editor_open or (game.weapons.selected>0 and game.weapons.selected!=Weapons.GRENADE_SLOT):
					add_button("aim","Прицел",Vector2(right-150,bottom-183),Vector2(97,57))
		"gear":
			var origin = size*.5+Vector2(0,-75)
			for slot in range(Weapons.ITEMS.size()):
				var point = origin+Vector2((slot%3-1)*208,(floori(slot/3.0)-1)*59)
				add_button("slot_%d" % slot,Weapons.ITEMS[slot]["name"],point,Vector2(200,50),
					WHITE if slot in game.owns else Color("91a3ac"))
			center_row([["stow","Убрать"],["reload","Перезарядить"],["gear","Закрыть"]],origin.y+110,137)
		"pilot":
			add_button("gas","Тяга +",Vector2(right-45,bottom-38),Vector2(88,74),MINT)
			add_button("reverse","Тяга −",Vector2(right-146,bottom-38),Vector2(92,72))
			add_button("up","Нос вверх",Vector2(right-45,bottom-125),Vector2(92,69))
			add_button("down","Нос вниз",Vector2(right-151,bottom-125),Vector2(92,69))
			add_button("enter","Выйти",Vector2(right-57,206),Vector2(107,52))
		"drive":
			add_button("boost","Ускорение",Vector2(right-157,bottom-204),Vector2(96,65),WARM)
			add_button("phone","Телефон",Vector2(right-58,210),Vector2(112,51),MINT)
			add_button("radio","Станция",Vector2(right-188,210),Vector2(126,51))
			add_button("radio_power","Радио вкл/выкл",Vector2(right-330,210),Vector2(144,51))
			if not editor_open: add_button("settings","Настройки",Vector2(right-441,210),Vector2(56,51))
			add_button("gas","Газ",Vector2(right-49,bottom-42),Vector2(98,84),MINT)
			add_button("reverse","Назад",Vector2(right-157,bottom-37),Vector2(96,72))
			add_button("brake","Ручник",Vector2(right-49,bottom-132),Vector2(98,72),WARM)
			add_button("enter","Выйти",Vector2(right-157,bottom-122),Vector2(96,63))
		"passenger":
			add_button("phone","Телефон",Vector2(right-58,193),Vector2(112,51),MINT)
			add_button("enter","К выходу",Vector2(right-85,bottom-43),Vector2(170,78))
		"overview":
			add_button("view","Вернуться в игру",Vector2(right-93,61),Vector2(186,54),MINT)
			add_button("up","Вверх",Vector2(right-46,bottom-119),Vector2(92,62))
			add_button("down","Вниз",Vector2(right-46,bottom-42),Vector2(92,62))
	arrange_cockpit()
	edit_buttons.clear()
	if editor_open: build_editor_buttons()
	queue_redraw()
