extends Control

const Weapons = preload("res://game_weapons.gd")
const Layout = preload("res://game_touch_layout.gd")
const Icons = preload("res://game_touch_icons.gd")
const WHITE = Color("f0f7f2")
const MINT = Color("a3f3d9")
const WARM = Color("ffcd89")
const STICK_RADIUS = 66.0
const HELD = ["gas","reverse","brake","footbrake","fire","up","down","tank_precision"]
const KEY_COMMANDS = {
	"phone":KEY_UP,"jump":KEY_SPACE,"interact":KEY_F,"enter":KEY_E,"reload":KEY_R,
	"stow":KEY_X,"radio":KEY_M,"radio_power":KEY_R,"view":KEY_TAB,"close":KEY_ESCAPE,
	"category_left":KEY_LEFT,"category_right":KEY_RIGHT,"prev":KEY_UP,"next":KEY_DOWN,
	"lift_go":KEY_ENTER,"roof":KEY_END,"medkit":KEY_H,"repair":KEY_G
}

var game: Node3D
var buttons: Array[Dictionary] = []
var fingers: Dictionary = {}
var axis = Vector2.ZERO
var run = false
var aim = false
var gear = false
var ammo = false
var stick_at = Vector2.ZERO
var kind = ""
var layout_stamp: Array = []
var card: StyleBoxFlat
var highlighted: StyleBoxFlat
var plate: StyleBoxFlat
var layout = Layout.new()
var editor_open = false
var edit_group = "walk"
var edit_selection = "stick"
var edit_buttons: Array[Dictionary] = []
var edit_backup: Dictionary = {}
var edit_finger = -1
var drag_offset = Vector2.ZERO
var stick_radius = STICK_RADIUS
var wheel=preload("res://game_touch_steering_wheel.gd").new()
var wheel_rect=Rect2()
var previous_group=""
var previous_car: Node
var pedal_values: Dictionary={}
var pedal_origins: Dictionary={}
var wheel_backup: Dictionary={}
var editor_previous_pause=false
var editor_previous_process=Node.PROCESS_MODE_INHERIT
var radar_layouts: Dictionary={}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	card = finish(Color(.035,.065,.095,.66),Color(.74,.87,.91,.75),48)
	highlighted = finish(Color(.10,.40,.36,.94),Color(.65,1.0,.88,.95),48)
	plate = finish(Color(.035,.075,.115,.97),Color(.36,.55,.63,.78),24)
	if game.get("persistence_enabled")!=false: layout.load_from()
	resized.connect(sync)
	sync()

func finish(fill: Color, rim: Color, rounding: int) -> StyleBoxFlat:
	var result = StyleBoxFlat.new()
	result.bg_color = fill
	result.border_color = rim
	result.set_border_width_all(1)
	result.set_corner_radius_all(rounding)
	return result

func mode() -> String:
	if game.sleep_elapsed>=0 or game.lift_duration>0 or game.vehicle_access.active or game.airport.flight_active: return "transition"
	if game.airport.light_airfield.piloted!=null: return "pilot"
	if editor_open: return "edit"
	if game.phone_open: return "phone"
	if not game.menu_kind.is_empty(): return game.menu_kind
	if game.city.spectator_enabled: return "overview"
	if game.active_car!=null: return "drive"
	if game.public_transport.riding() or game.services.riding(): return "passenger"
	return "gear" if gear else "walk"

func _process(_delta: float) -> void:
	sync()
	advance_cockpit(_delta)

func cockpit_view() -> bool:
	var car=current_player_car();var view=game.get("first_person")
	return layout.wheel_enabled and car!=null and car.get("turret")==null and view!=null and view.enabled

func display_mode() -> String:
	return "drive" if editor_open and edit_group=="cockpit" else (edit_group if editor_open else kind)

func control_group() -> String:
	if editor_open:return edit_group
	return "cockpit" if kind=="drive" and cockpit_view() else kind

func prepare_controls() -> void:
	var profile=control_group();var car=current_player_car()
	if profile!=previous_group or car!=previous_car:cancel_gestures();previous_group=profile;previous_car=car
	wheel_rect=layout.bounds("cockpit","wheel",Vector2(164,size.y-150),Vector2(236,236),size)
	arrange_radar(profile=="cockpit")

func arrange_radar(cockpit: bool) -> void:
	# Only runs when the control layout changes; never redraw the base map here.
	var charts: Array=[]
	if game.get("hud")!=null and game.hud.get("minimap")!=null:charts.append(game.hud.minimap)
	if game.get("minimap") is Control:charts.append(game.minimap)
	for chart: Control in charts:
		var id=chart.get_instance_id()
		if not radar_layouts.has(id):radar_layouts[id]=Vector2(chart.offset_top,chart.offset_bottom)
		var original: Vector2=radar_layouts[id]
		chart.offset_top=original.x;chart.offset_bottom=original.y
		if cockpit:
			var overlap=chart.get_global_rect().end.y-(global_position.y+wheel_rect.position.y-22)
			if overlap>0:chart.offset_top-=overlap;chart.offset_bottom-=overlap

func arrange_cockpit() -> void:
	if control_group()!="cockpit":return
	buttons=buttons.filter(func(b):return b.id not in ["gas","reverse","brake","enter","boost","interact"])
	var right=size.x-28;var bottom=size.y-30
	add_button("gas","Газ",Vector2(right-46,bottom-57),Vector2(76,142),MINT)
	add_button("footbrake","Тормоз",Vector2(right-150,bottom-49),Vector2(88,122),WHITE)
	add_button("gearshift","D / N / R",Vector2(right-150,bottom-173),Vector2(90,58),MINT)
	add_button("brake","Ручник",Vector2(right-255,bottom-32),Vector2(70,70),WARM)
	add_button("enter","Выйти",Vector2(right-255,bottom-119),Vector2(70,70))
	add_button("boost","Ускорение",Vector2(right-46,bottom-220),Vector2(70,70),WARM)
	add_button("interact","Действие",Vector2(right-255,bottom-212),Vector2(70,70))

func advance_cockpit(delta: float) -> void:
	if kind!="drive" or control_group()!="cockpit":return
	var car=current_player_car()
	if wheel.advance(delta,layout.wheel_return,float(car.speed)):queue_redraw()
	axis=Vector2(wheel.value(),0)
	car.steering_wheel_range=wheel.LOCK

func pressure(id: String) -> float:
	var value=0.0
	for index in fingers:
		if fingers[index]==id:value=maxf(value,float(pedal_values.get(index,1.0)))
	return value

func service_brake() -> float:
	return pressure("footbrake") if kind=="drive" and control_group()=="cockpit" else 0.0

func shift_gear() -> void:
	var car=current_player_car()
	if car==null:return
	if absf(car.speed)>.5 or pressure("gas")>.01:
		game.show_notice("Остановитесь и отпустите газ перед сменой передачи");return
	car.drive_gear=0 if car.drive_gear==1 else (-1 if car.drive_gear==0 else 1)
	queue_redraw()

func gear_caption() -> String:
	var car=current_player_car()
	return "D" if car==null or car.drive_gear==1 else ("N" if car.drive_gear==0 else "R")

func sync() -> void:
	if game==null or game.services==null or game.public_transport==null: return
	var next = mode()
	if next!=kind:
		cancel_gestures()
		if next!="walk" and next!="gear":
			aim = false
			gear = false
		if next!="armory": ammo = false
		kind = next
	var stamp = [size,kind,game.weapons.selected,game.owns.size(),game.services.owned.is_empty(),ammo,edit_group,cockpit_view(),current_player_car()]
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
	match display_kind:
		"walk":
			add_button("camera_view","Вид камеры",Vector2(right-294,350),Vector2(58,58))
			add_button("phone","Телефон",Vector2(right-58,193),Vector2(112,51),MINT)
			add_button("gear","Снаряжение",Vector2(right-187,193),Vector2(134,51))
			if not editor_open: add_button("settings","Настройки",Vector2(right-294,193),Vector2(56,51))
			add_button("view","Обзор",Vector2(96,330),Vector2(103,48))
			add_button("run","Бег",Vector2(right-226,bottom-38),Vector2(101,58))
			add_button("enter","Сесть",Vector2(right-226,bottom-106),Vector2(105,57))
			add_button("interact","Действие",Vector2(right-116,bottom-39),Vector2(106,70),MINT)
			add_button("jump","Прыжок",Vector2(right-45,bottom-117),Vector2(90,68))
			if game.weapons!=null or editor_open:
				var shot = "Бросок" if game.weapons.selected==Weapons.GRENADE_SLOT else ("Удар" if game.weapons.selected<=0 else "Огонь")
				add_button("fire",shot,Vector2(right-45,bottom-199),Vector2(90,80),WARM)
				if editor_open or (game.weapons.selected>0 and game.weapons.selected!=Weapons.GRENADE_SLOT):
					add_button("aim","Прицел",Vector2(right-150,bottom-183),Vector2(97,57))
		"pilot":
			add_button("gas","Тяга +",Vector2(right-45,bottom-38),Vector2(88,74),MINT)
			add_button("reverse","Тяга −",Vector2(right-146,bottom-38),Vector2(92,72))
			add_button("up","Нос вверх",Vector2(right-45,bottom-125),Vector2(92,69))
			add_button("down","Нос вниз",Vector2(right-151,bottom-125),Vector2(92,69))
			add_button("enter","Выйти",Vector2(right-57,206),Vector2(107,52))
		"drive":
			add_button("camera_view","Вид камеры",Vector2(right-294,350),Vector2(58,58))
			add_button("boost","Ускорение",Vector2(right-157,bottom-204),Vector2(96,65),WARM)
			add_button("phone","Телефон",Vector2(right-58,210),Vector2(112,51),MINT)
			add_button("radio","Станция",Vector2(right-188,210),Vector2(126,51))
			add_button("radio_power","Радио вкл/выкл",Vector2(right-330,210),Vector2(144,51))
			if not editor_open: add_button("settings","Настройки",Vector2(right-441,210),Vector2(56,51))
			add_button("gas","Газ",Vector2(right-49,bottom-42),Vector2(98,84),MINT)
			add_button("reverse","Назад",Vector2(right-157,bottom-37),Vector2(96,72))
			add_button("brake","Ручник",Vector2(right-49,bottom-132),Vector2(98,72),WARM)
			add_button("enter","Выйти",Vector2(right-157,bottom-122),Vector2(96,63))
			add_button("interact","Действие",Vector2(right-264,bottom-37),Vector2(106,65))
		"passenger":
			add_button("phone","Телефон",Vector2(right-58,193),Vector2(112,51),MINT)
			add_button("enter","К выходу",Vector2(right-85,bottom-43),Vector2(170,78))
		"overview":
			add_button("view","Вернуться в игру",Vector2(right-93,61),Vector2(186,54),MINT)
			add_button("up","Вверх",Vector2(right-46,bottom-119),Vector2(92,62))
			add_button("down","Вниз",Vector2(right-46,bottom-42),Vector2(92,62))
		"gear":
			var origin = size*.5+Vector2(0,-75)
			for slot in range(Weapons.ITEMS.size()):
				var point = origin+Vector2((slot%3-1)*208,(floori(slot/3.0)-1)*59)
				add_button("slot_%d" % slot,Weapons.ITEMS[slot]["name"],point,Vector2(200,50),
					WHITE if slot in game.owns else Color("91a3ac"))
			center_row([["stow","Убрать"],["reload","Перезарядить"],["medkit","Аптечка"],["repair","Ремкомплект"],["gear","Закрыть"]],origin.y+110,118)
		"lift":
			center_row([["next","Этаж −"],["prev","Этаж +"],["roof","Крыша"],["lift_go","Ехать"],["close","Закрыть"]],bottom-31,119)
		"airport":
			center_row([["menu_0","Облёт"],["menu_1","В Москву"],["menu_4","В Шанхай"],["close","Закрыть"]],bottom-28,122)
		"armory","store","wardrobe","car_market":
			var total = 9 if kind=="armory" else 6
			var choices: Array = []
			for i in range(total): choices.append(["menu_%d" % i,str(i+1)])
			choices.append(["close","Закрыть"])
			center_row(choices,bottom-28,76)
			if kind in ["store","wardrobe"]:
				center_row([["category_left","Категория ◀"],["category_right","Категория ▶"],["prev","Ещё ◀"],["next","Ещё ▶"]],bottom-90,136)
			elif kind=="armory":
				center_row([["ammo","Патроны" if ammo else "Оружие"]],bottom-90,153)
	arrange_cockpit()
	edit_buttons.clear()
	if editor_open: build_editor_buttons()
	queue_redraw()

func center_row(items: Array,y: float,width: float) -> void:
	var first = size.x*.5-(items.size()-1)*(width+9.0)*.5
	for i in range(items.size()):
		add_button(items[i][0],items[i][1],Vector2(first+i*(width+9),y),Vector2(width,49))

func add_button(id: String, caption: String, center: Vector2, dimensions: Vector2, ink: Color=WHITE) -> void:
	if id=="boost" and current_player_car()!=null and current_player_car().get("turret")!=null:
		id="tank_precision"; caption="Точное наведение"
	var group = control_group()
	if group in ["walk","drive","cockpit"]:
		if id in ["phone","gear","settings","radio","radio_power"]:
			dimensions = Vector2.ONE*58; center.y = maxf(center.y,285)
		elif group!="cockpit" and id in ["aim","run","enter","jump","reverse"]: dimensions = Vector2.ONE*74
		elif group!="cockpit" and id in ["fire","gas"]: dimensions = Vector2.ONE*88
		elif group!="cockpit" and id in ["brake","boost","interact"]: dimensions = Vector2.ONE*78
	var rect = Rect2(center-dimensions*.5,dimensions)
	if group in ["walk","drive","cockpit"] and id!="settings":
		rect = layout.bounds(group,id,center,dimensions,size)
	buttons.append({"id":id,"caption":caption,"rect":rect,"ink":ink})

func button_rect(id: String) -> Rect2:
	for button in buttons:
		if button["id"]==id: return button["rect"]
	return Rect2()

func has_stick() -> bool:
	return kind in ["walk","drive","pilot","overview","edit"]

func held(id: String) -> bool:
	return id in fingers.values()

func steering() -> float:
	return axis.x

func throttle() -> float:
	if kind=="drive" and control_group()=="cockpit":
		var car=current_player_car()
		return pressure("gas")*float(car.drive_gear) if car!=null else 0.0
	return float(held("gas"))-float(held("reverse")) if kind=="drive" else -axis.y

func handle(event: InputEvent) -> bool:
	if not event is InputEventScreenTouch and not event is InputEventScreenDrag: return false
	sync()
	if kind=="phone": return false
	if kind=="transition": return true
	if kind=="edit":
		handle_editor(event)
		return true
	var index: int = event.index
	if event is InputEventScreenDrag:
		var origin: String = fingers.get(index,"")
		if origin=="stick": set_stick(event.position)
		elif origin=="wheel":
			wheel.drag(event.position,wheel_rect.get_center(),wheel_rect.size.x*.5,layout.wheel_sensitivity);axis.x=wheel.value();queue_redraw()
		elif origin in ["gas","footbrake"] and control_group()=="cockpit":
			pedal_values[index]=clampf(1-(event.position.y-float(pedal_origins.get(index,event.position.y)))/maxf(1,button_rect(origin).size.y),0,1);queue_redraw()
		elif origin=="camera": game.touch_look(event.relative)
		return true
	if event.pressed and not event.canceled:
		if fingers.has(index): return true
		for button in buttons:
			if button.rect.has_point(event.position):
				fingers[index] = button.id
				if button.id in ["gas","footbrake"]:pedal_values[index]=1.0;pedal_origins[index]=event.position.y
				if button.id in ["gas","reverse"] and control_group()=="drive" and current_player_car()!=null:current_player_car().drive_gear=1 if button.id=="gas" else -1
				if button.id=="fire": game.weapons.set_trigger(true)
				queue_redraw()
				return true
		if control_group()=="cockpit" and event.position.distance_to(wheel_rect.get_center())<wheel_rect.size.x*.5 and not held("wheel"):
			fingers[index]="wheel";wheel.begin(event.position,wheel_rect.get_center(),wheel_rect.size.x*.5);queue_redraw()
		elif has_stick() and control_group()!="cockpit" and event.position.distance_to(stick_at)<stick_radius+14.0 and not held("stick"):
			fingers[index] = "stick"
			set_stick(event.position)
		elif has_stick() and event.position.x>size.x*.31 and not held("camera"):
			fingers[index] = "camera"
		return true
	var gesture: String = fingers.get(index,"")
	fingers.erase(index)
	pedal_values.erase(index);pedal_origins.erase(index)
	if gesture=="stick": axis = Vector2.ZERO
	elif gesture=="wheel":wheel.release()
	elif gesture=="fire" and not held("fire"): game.weapons.set_trigger(false)
	elif not event.canceled and gesture not in HELD and button_rect(gesture).has_point(event.position):
		activate(gesture)
	queue_redraw()
	return true

func set_stick(point: Vector2) -> void:
	var input = ((point-stick_at)/stick_radius).limit_length()
	var distance = input.length()
	axis = input.normalized()*clampf((distance-.12)/.88,0,1)
	queue_redraw()

func cancel_gestures() -> void:
	if held("fire") and game.weapons!=null: game.weapons.release_trigger()
	axis = Vector2.ZERO
	fingers.clear()
	wheel.clear();pedal_values.clear();pedal_origins.clear()
	edit_finger = -1
	queue_redraw()

func activate(id: String) -> void:
	match id:
		"camera_view":
			if game.get("first_person")!=null: game.first_person.toggle()
		"boost": cycle_speed_mode()
		"gearshift":shift_gear()
		"run": run = not run
		"aim": aim = not aim
		"gear": gear = not gear
		"ammo": ammo = not ammo
		"settings":
			game.open_pause()
		"stow":
			aim = false
			gear = false
			game.touch_key.call_deferred(KEY_X)
		"close":
			gear = false
			game.touch_key.call_deferred(KEY_ESCAPE)
		_:
			if id.begins_with("slot_"):
				var slot = id.trim_prefix("slot_").to_int()
				if slot in game.owns:
					gear = false
					game.touch_key.call_deferred(KEY_1+slot)
				else: game.show_notice("Доступно в оружейном магазине")
			elif id.begins_with("menu_"):
				game.touch_key.call_deferred(KEY_1+id.trim_prefix("menu_").to_int(),ammo)
			elif KEY_COMMANDS.has(id):
				if kind=="gear": gear = false
				game.touch_key.call_deferred(KEY_F6 if id=="view" and game.get("overview")==true else KEY_COMMANDS[id])
	sync()

func open_layout_editor() -> void:
	if editor_open:return
	editor_previous_pause=get_tree().paused;editor_previous_process=process_mode;process_mode=Node.PROCESS_MODE_ALWAYS
	editor_open = true
	edit_group = "cockpit" if cockpit_view() else ("drive" if current_player_car()!=null else "walk")
	edit_selection = "wheel" if edit_group=="cockpit" else ("gas" if edit_group=="drive" else "stick")
	edit_backup = layout.presets.duplicate(true)
	wheel_backup=layout.wheel_options()
	refresh_editor()
	get_tree().paused=true

func _input(event: InputEvent) -> void:
	# A gesture already owned by the controls must survive crossing GUI labels.
	# New presses still go through the city's football/story-first input ordering.
	if not editor_open and not get_tree().paused and is_visible_in_tree():
		if (event is InputEventScreenDrag or (event is InputEventScreenTouch and not event.pressed)) and fingers.has(event.index):
			handle(event);get_viewport().set_input_as_handled()
		return
	if not editor_open or not get_tree().paused:return
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		handle(event);get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_ESCAPE:
		edit_command("cancel");get_viewport().set_input_as_handled()

func build_editor_buttons() -> void:
	var toolbar = [["select_walk","Пешком",88.0],["select_drive","Авто",90.0],["select_cockpit","Салон",110.0],
		["reset","Сброс",78.0],["cancel","Отмена",82.0],["save","Сохранить",112.0]]
	var cursor = size.x*.5-300
	for item in toolbar:
		add_editor(item[0],item[1],Rect2(cursor,62,item[2],46))
		cursor += item[2]+8
	if edit_group=="cockpit":
		var x=size.x*.5-286
		for item in [["wheel_toggle","Руль: вкл" if layout.wheel_enabled else "Руль: выкл",128.0],["wheel_return","Возврат: вкл" if layout.wheel_return else "Возврат: выкл",152.0],["wheel_less","Чувств. −",130.0],["wheel_more","Чувств. +",130.0]]:
			add_editor(item[0],item[1],Rect2(x,150,item[2],42));x+=item[2]+8
	var bottom = size.y-65
	add_editor("smaller","−",Rect2(size.x*.5-149,bottom,54,45))
	add_editor("bigger","+",Rect2(size.x*.5+95,bottom,54,45))

func add_editor(id: String, label: String, rect: Rect2) -> void:
	edit_buttons.append({"id":id,"caption":label,"rect":rect})

func handle_editor(event: InputEvent) -> void:
	var finger: int = event.index
	if event is InputEventScreenDrag:
		if finger==edit_finger:
			layout.edit(edit_group,edit_selection,event.position-drag_offset,size,layout.factor(edit_group,edit_selection))
			refresh_editor()
		return
	if event.pressed and not event.canceled:
		for item in edit_buttons:
			if item.rect.has_point(event.position):
				fingers[finger] = item.id
				return
		if edit_finger>=0: return
		for i in range(buttons.size()-1,-1,-1):
			var button = buttons[i]
			if button.rect.has_point(event.position):
				begin_edit_drag(finger,button.id,button.rect.get_center(),event.position)
				return
		var centre=wheel_rect.get_center() if edit_group=="cockpit" else stick_at
		var radius=wheel_rect.size.x*.5 if edit_group=="cockpit" else stick_radius
		if event.position.distance_to(centre)<radius+9:
			begin_edit_drag(finger,"wheel" if edit_group=="cockpit" else "stick",centre,event.position)
		return
	if finger==edit_finger: edit_finger = -1
	var id: String = fingers.get(finger,"")
	fingers.erase(finger)
	if event.canceled: return
	for item in edit_buttons:
		if item.id==id and item.rect.has_point(event.position):
			edit_command(id)
			return

func begin_edit_drag(finger: int,id: String,center: Vector2,touch: Vector2) -> void:
	edit_finger = finger
	edit_selection = id
	drag_offset = touch-center
	queue_redraw()

func edit_command(id: String) -> void:
	match id:
		"select_walk","select_drive","select_cockpit":
			edit_group = id.trim_prefix("select_")
			edit_selection = "wheel" if edit_group=="cockpit" else ("stick" if edit_group=="walk" else "gas")
			edit_finger = -1
		"reset":
			layout.presets.erase(edit_group)
			if edit_group=="cockpit":layout.restore_wheel({"enabled":true,"sensitivity":1.0,"return":true})
			edit_finger = -1
		"cancel":
			layout.presets = edit_backup.duplicate(true)
			layout.restore_wheel(wheel_backup)
			editor_open = false
		"save":
			if game.get("persistence_enabled")!=false and layout.save_to()!=OK:
				game.show_notice("Не удалось сохранить управление")
				return
			else: game.show_notice("Настройки управления сохранены")
			editor_open = false
		"smaller","bigger":
			var center = wheel_rect.get_center() if edit_selection=="wheel" else (stick_at if edit_selection=="stick" else button_rect(edit_selection).get_center())
			var change = .10 if id=="bigger" else -.10
			layout.edit(edit_group,edit_selection,center,size,layout.factor(edit_group,edit_selection)+change)
		"wheel_toggle":layout.wheel_enabled=not layout.wheel_enabled
		"wheel_return":layout.wheel_return=not layout.wheel_return
		"wheel_less","wheel_more":layout.wheel_sensitivity=clampf(layout.wheel_sensitivity+(.1 if id=="wheel_more" else -.1),.5,1.8)
	if not editor_open:
		edit_finger = -1;cancel_gestures();get_tree().paused=editor_previous_pause;process_mode=editor_previous_process
	refresh_editor()

func refresh_editor() -> void:
	layout_stamp.clear()
	sync()
	queue_redraw()

func _draw() -> void:
	if card==null: return
	var display_kind = display_mode()
	if editor_open:
		draw_rect(Rect2(Vector2.ZERO,size),Color(.02,.07,.10,.62))
	if kind=="gear":
		var center = size*.5+Vector2(0,-87)
		draw_style_box(plate,Rect2(center-Vector2(325,155),Vector2(650,320)))
		caption("Снаряжение",center+Vector2(0,-120),260.0,24,MINT)
	if control_group()=="cockpit":wheel.paint(self,wheel_rect,editor_open and edit_selection=="wheel")
	elif has_stick():
		var rim = MINT if editor_open and edit_selection=="stick" else Color(.67,.88,.88,.67)
		draw_circle(stick_at,stick_radius+2,Color(.04,.10,.15,.58),true,-1,true)
		draw_arc(stick_at,stick_radius,0,TAU,48,rim,2.0,true)
		var offset = Vector2(axis.x,0) if display_kind=="drive" else axis
		var knob = stick_at+offset*(stick_radius*.64)
		draw_circle(knob,stick_radius*.38,Color(.22,.42,.46,.82),true,-1,true)
		draw_arc(knob,stick_radius*.36,0,TAU,32,Color(.66,.86,.87,.77),1.5,true)
		if display_kind=="drive":
			caption("‹",stick_at-Vector2(stick_radius*.68,0),18,22,WHITE)
			caption("›",stick_at+Vector2(stick_radius*.68,0),18,22,WHITE)
	for button in buttons:
		var enabled: bool = (button.id=="run" and run) or (button.id=="aim" and aim) or (button.id=="ammo" and ammo)
		enabled = enabled or (editor_open and edit_selection==button.id) or (button.id=="boost" and current_speed_mode()>1)
		draw_style_box(highlighted if enabled or held(button.id) else card,button.rect)
		if button.id=="gearshift":
			caption(gear_caption(),button.rect.get_center()-Vector2(8,0),button.rect.size.x-12,25,MINT)
			caption("↕",button.rect.get_center()+Vector2(24,0),20,18,WHITE);continue
		if control_group()=="cockpit" and button.id in ["gas","footbrake"]:
			var p=pressure(button.id);var r: Rect2=button.rect.grow(-9)
			if p>.01:draw_rect(Rect2(Vector2(r.position.x,r.end.y-r.size.y*p),Vector2(r.size.x,r.size.y*p)),Color(.22,.62,.50,.28))
			for y in [r.position.y+7,r.end.y-7]:draw_line(Vector2(r.position.x+5,y),Vector2(r.end.x-5,y),Color(.65,.80,.82,.55),2,true)
		var icon: String = "exit" if button.id=="enter" and display_kind in ["drive","passenger"] else button.id
		if icon=="fire" and not editor_open:
			if game.weapons.selected<0:icon="fist"
			elif game.weapons.selected==0: icon = "swing"
			elif game.weapons.selected==Weapons.GRENADE_SLOT: icon = "throw"
		var painted = display_kind in ["walk","drive","passenger","overview"] and Icons.paint(self,icon,button.rect,button.ink)
		if not painted: caption(button.caption,button.rect.get_center(),button.rect.size.x-12,17,button.ink)
		if button.id=="boost": caption(str(current_speed_mode()),button.rect.get_center()+Vector2(24,22),20,17,MINT)
	if editor_open: draw_editor()

func draw_editor() -> void:
	draw_style_box(plate,Rect2(size.x*.5-311,18,622,184 if edit_group=="cockpit" else 129))
	caption("Управление",Vector2(size.x*.5,40),270,24,MINT)
	caption("Перетащи кнопку. Размер меняется внизу.",Vector2(size.x*.5,129),540,16,WHITE)
	if edit_group=="cockpit":caption("Чувствительность руля: %d%%"%roundi(layout.wheel_sensitivity*100),Vector2(size.x*.5,220),490,16,MINT)
	var bottom = size.y-73
	draw_style_box(plate,Rect2(size.x*.5-160,bottom,320,61))
	var ratio = roundi(layout.factor(edit_group,edit_selection)*100.0)
	caption("Размер %d%%" % ratio,Vector2(size.x*.5,bottom+30),174,17,MINT)
	for item in edit_buttons:
		var selected: bool = item.id=="select_"+edit_group or item.id=="save"
		draw_style_box(highlighted if selected else card,item.rect)
		caption(item.caption,item.rect.get_center(),item.rect.size.x-10,17,WHITE)

func caption(value: String,center: Vector2,max_width: float,font_size: int,ink: Color) -> void:
	var font = ThemeDB.fallback_font
	draw_string(font,Vector2(center.x-max_width*.5,center.y+font.get_ascent(font_size)*.42),tr(value),
		HORIZONTAL_ALIGNMENT_CENTER,max_width,font_size,ink)


func current_player_car() -> Node:
	if game.get("driving")==true: return game.get("car")
	return game.get("active_car")

func current_speed_mode() -> int:
	var car = current_player_car()
	return int(car.speed_mode) if car!=null else 1

func cycle_speed_mode() -> void:
	var car = current_player_car()
	if car!=null:
		car.cycle_speed_mode()
		queue_redraw()

func _notification(what: int) -> void:
	if game!=null and what in [NOTIFICATION_PAUSED,NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:cancel_gestures()
