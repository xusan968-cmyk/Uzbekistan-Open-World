extends Control

const Session = preload("res://game_session.gd")
const Settings = preload("res://game_settings.gd")
const ProfileBackup = preload("res://game_profile_backup.gd")
const Travel = preload("res://game_intercity.gd")
const Discovery = preload("res://game_lan_discovery.gd")
const ICON_PATH = "res://assets/ffc_icon.png"

var profiles: Dictionary
var selected = ""
var list: ItemList
var editor: LineEdit
var status: Label
var settings: Control
var play_fergana: Button
var career_panel: VBoxContainer
var wifi_panel: VBoxContainer
var wifi_button: Button
var wifi_status: Label
var local_games: ItemList
var join_local: Button
var lan: Node
var player_panel: VBoxContainer
var profile_feedback: Label
var player_name_label: Label
var nickname_editor: LineEdit
var profile_dialog: FileDialog
var exporting_profile = false
var play_moscow: Button
var play_shanghai: Button
var play_fergana_centre: Button
var arcade_panel: VBoxContainer
var arcade_tab: Button
var career_tab: Button

func _ready() -> void:
	theme=preload("res://game_ui_theme.gd").theme()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Session.load_preferences()
	var background = preload("res://game_menu_backdrop.gd").new()
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center = MarginContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left","right","top","bottom"]:center.add_theme_constant_override("margin_"+edge,24)
	var contents = PanelContainer.new()
	contents.add_theme_stylebox_override("panel",Settings.panel())
	contents.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	center.add_child(contents)
	var shell=HBoxContainer.new();shell.add_theme_constant_override("separation",30);contents.add_child(shell)
	var rail=ScrollContainer.new()
	rail.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	rail.custom_minimum_size.x=207
	rail.follow_focus=true
	shell.add_child(rail)
	var side=VBoxContainer.new()
	side.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	side.size_flags_vertical=Control.SIZE_EXPAND_FILL
	rail.add_child(side)
	Settings.title(side,"FERGANA",25,Settings.INK);Settings.title(side,"FREE CITY",20,Settings.ACCENT)
	var tagline=Settings.title(side,"КАРЬЕРА / СВОБОДА / ИГРА",11,Settings.SOFT)
	var divider=HSeparator.new();side.add_child(divider)
	var scroll=ScrollContainer.new();scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL;scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;shell.add_child(scroll)
	var stack = VBoxContainer.new()
	stack.add_theme_constant_override("separation",14)
	stack.size_flags_horizontal=Control.SIZE_EXPAND_FILL;scroll.add_child(stack)
	var header = HBoxContainer.new()
	header.add_theme_constant_override("separation",14)
	stack.add_child(header)
	var icon = TextureRect.new()
	if ResourceLoader.exists(ICON_PATH):
		icon.texture = load(ICON_PATH) as Texture2D
	elif FileAccess.file_exists(ICON_PATH):
		var bitmap = Image.load_from_file(ICON_PATH)
		if bitmap!=null: icon.texture = ImageTexture.create_from_image(bitmap)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(62,62)
	header.add_child(icon)
	var branding = VBoxContainer.new()
	header.add_child(branding)
	Settings.title(branding,"FFC",36,Settings.ACCENT)
	Settings.title(branding,"Fergana Free City",18,Settings.SOFT)
	var profile_header = HBoxContainer.new()
	profile_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	profile_header.alignment = BoxContainer.ALIGNMENT_END
	header.add_child(profile_header)
	player_name_label = Settings.title(profile_header,Session.nickname,17,Settings.SOFT)
	player_name_label.name = "PlayerNickname"
	player_name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var tabs=VBoxContainer.new();side.add_child(tabs)
	career_tab=Settings.button(tabs,"Карьеры")
	arcade_tab=Settings.button(tabs,"Мини-игры")
	career_tab.pressed.connect(func(): show_arcade(false))
	arcade_tab.pressed.connect(func(): show_arcade(true))
	var skins=Settings.button(side,"Персонажи");skins.name="HeroSkins";skins.pressed.connect(func():var menu=preload("res://game_hero_skin_menu.gd").new();add_child(menu);menu.install())
	var achievements=Settings.button(side,"Достижения")
	achievements.name="Achievements"
	achievements.pressed.connect(func():
		if get_node_or_null("AchievementBook")!=null:return
		var book=preload("res://game_achievement_book.gd").new()
		add_child(book)
		book.open(selected,arcade_panel.visible))
	var spacer=Control.new();spacer.size_flags_vertical=Control.SIZE_EXPAND_FILL;side.add_child(spacer)
	career_panel = VBoxContainer.new()
	career_panel.add_theme_constant_override("separation", 12)
	stack.add_child(career_panel)
	Settings.title(career_panel,"Карьеры",22,Settings.INK)
	list = ItemList.new()
	list.custom_minimum_size.y = 220
	list.add_theme_font_size_override("font_size",18)
	list.add_theme_constant_override("v_separation",8)
	list.item_selected.connect(select_index)
	var careers_row = HBoxContainer.new()
	career_panel.add_child(careers_row)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	careers_row.add_child(list)
	var career_actions = VBoxContainer.new()
	careers_row.add_child(career_actions)
	var world_button = Button.new()
	world_button.name = "CareerWorldSettings"
	world_button.icon = preload("res://assets/world_settings.svg")
	world_button.tooltip_text = "Настройки мира выбранной карьеры"
	world_button.custom_minimum_size = Vector2(44,44)
	career_actions.add_child(world_button)
	world_button.pressed.connect(func():
		if selected.is_empty() or not profiles.has(selected): return
		var dialog = preload("res://game_world_settings.gd").new()
		var id = selected
		add_child(dialog); dialog.open_for(id,profiles[id])
		dialog.tree_exited.connect(func(): refresh(id)))
	var trash = Button.new()
	trash.name = "DeleteCareer"
	trash.icon = preload("res://assets/career_trash.svg")
	trash.tooltip_text = "Удалить выбранную карьеру"
	trash.custom_minimum_size = Vector2(42,42)
	trash.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	career_actions.add_child(trash)
	trash.pressed.connect(delete_selected)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation",8)
	career_panel.add_child(row)
	editor = LineEdit.new()
	editor.max_length = 32
	editor.placeholder_text = "Название карьеры"
	editor.custom_minimum_size.x = 233
	editor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	editor.add_theme_font_size_override("font_size",17)
	editor.text_submitted.connect(func(_text): rename_selected())
	row.add_child(editor)
	Settings.button(row,"Переименовать").pressed.connect(rename_selected)
	Settings.button(row,"Новая карьера").pressed.connect(create_career)
	status = Settings.title(career_panel,"",15,Settings.SOFT)
	status.custom_minimum_size.y = 25
	var destinations = HBoxContainer.new()
	career_panel.add_child(destinations)
	play_fergana = Settings.button(destinations,"Продолжить")
	play_fergana.pressed.connect(func(): enter_city(Session.city_state(selected).current))
	play_moscow = play_fergana
	play_shanghai = play_fergana
	play_fergana_centre = play_fergana
	arcade_panel=VBoxContainer.new(); arcade_panel.name="MiniGames"; arcade_panel.add_theme_constant_override("separation",10)
	stack.add_child(arcade_panel); arcade_panel.hide()
	Settings.title(arcade_panel,"Быстрая игра",22,Settings.INK)
	Settings.title(arcade_panel,"Настройте матч и нажмите на название режима для старта.",16,Settings.SOFT)
	var wifi=Settings.button(arcade_panel,"Играть с друзьями по Wi‑Fi")
	preload("res://game_mode_art.gd").decorate(wifi,"wifi","86dafa")
	wifi.pressed.connect(func(): var dialog=preload("res://game_arcade_rooms.gd").new(); add_child(dialog); dialog.install())
	for mode in preload("res://game_arcade_catalog.gd").MODES:
		var info=preload("res://game_arcade_catalog.gd").MODES[mode]
		var mode_row=HBoxContainer.new(); arcade_panel.add_child(mode_row)
		var launch=Settings.button(mode_row,info.title)
		mode_row.add_theme_constant_override("separation",8)
		preload("res://game_mode_art.gd").decorate(launch,mode,info.accent)
		launch.tooltip_text=tr(info.subtitle)
		launch.name="Play_"+mode; launch.custom_minimum_size.y=64
		launch.pressed.connect(func(): preload("res://game_arcade_catalog.gd").start(get_tree(),mode))
		if mode=="race":
			var cars=OptionButton.new(); cars.name="RaceCar"; mode_row.add_child(cars)
			for car_name in ["Malibu","Cobalt","Spark","Damas","Street Bike","Tahoe"]: cars.add_item(car_name)
			cars.select(clampi(int(get_tree().get_meta("race_car",0)),0,5))
			cars.item_selected.connect(func(index): get_tree().set_meta("race_car",index))
		if mode=="shooter": preload("res://game_shooter_tactics.gd").picker(mode_row)
		if mode=="tank":
			preload("res://game_armor.gd").picker(mode_row)
			preload("res://game_armor.gd").sizes(mode_row)
		var maps: Dictionary=preload("res://game_arcade_maps.gd").MAPS.get(mode,{})
		if not maps.is_empty():
			var picker=OptionButton.new(); picker.custom_minimum_size.x=240; mode_row.add_child(picker)
			for id in maps: picker.add_item(maps[id]); picker.set_item_metadata(picker.item_count-1,id)
			var chosen=preload("res://game_arcade_maps.gd").selected(get_tree(),mode)
			for index in picker.item_count:
				if picker.get_item_metadata(index)==chosen: picker.select(index)
			picker.item_selected.connect(func(index): get_tree().set_meta("ffc_arcade_map_"+mode,picker.get_item_metadata(index)))
		for option in mode_row.get_children():
			if option is OptionButton:
				option.add_theme_font_size_override("font_size",15)
				var chip=StyleBoxFlat.new()
				chip.bg_color=Color("1a293b")
				chip.border_color=Color("36485c")
				chip.set_border_width_all(1)
				chip.set_corner_radius_all(9)
				chip.content_margin_left=14
				chip.content_margin_right=10
				option.add_theme_stylebox_override("normal",chip)
	var footer = VBoxContainer.new()
	footer.add_theme_constant_override("separation",10)
	side.add_child(footer)
	var fit_sidebar=func():
		var compact=size.y<655
		side.add_theme_constant_override("separation",5 if compact else 14)
		footer.add_theme_constant_override("separation",5 if compact else 10)
		tagline.visible=not compact
		list.custom_minimum_size.y=clampf(size.y-412.,114.,220.)
		divider.visible=not compact
	resized.connect(fit_sidebar)
	fit_sidebar.call()
	var layer = CanvasLayer.new()
	layer.layer = 18
	add_child(layer)
	settings = Settings.new()
	layer.add_child(settings)
	var profile = Settings.button(footer,"Профиль")
	profile.name = "PlayerProfile"
	profile.pressed.connect(toggle_profile)
	Settings.button(footer,"Настройки").pressed.connect(settings.open)
	var about=Settings.button(footer,"Об игре");about.name="AboutGameButton"
	about.pressed.connect(func():
		if get_node_or_null("AboutGame")!=null:return
		var page=preload("res://game_about.gd").new();add_child(page);page.install())
	wifi_button = Settings.button(footer, "Играть по Wi-Fi")
	wifi_button.hide()
	wifi_button.pressed.connect(toggle_wifi)
	Settings.button(footer,"Выйти из игры").pressed.connect(func(): get_tree().quit())
	build_wifi_panel(stack)
	build_profile_panel(stack)
	refresh(Session.preferred_career)
	show_arcade(get_tree().has_meta(&"ffc_return_arcade"))
	if get_tree().has_meta(&"ffc_return_arcade"): get_tree().remove_meta(&"ffc_return_arcade")

func show_arcade(enabled: bool) -> void:
	career_panel.visible=not enabled; arcade_panel.visible=enabled
	if wifi_panel!=null: wifi_panel.hide()
	if player_panel!=null: player_panel.hide()
	career_tab.disabled=not enabled; arcade_tab.disabled=enabled

func build_wifi_panel(stack: VBoxContainer) -> void:
	wifi_panel = VBoxContainer.new()
	wifi_panel.add_theme_constant_override("separation", 10)
	stack.add_child(wifi_panel)
	lan = get_node("/root/FfcLan")
	Settings.title(wifi_panel, "Локальные игры", 22, Settings.INK)
	local_games = ItemList.new()
	local_games.name = "LocalGames"
	local_games.custom_minimum_size.y = 140
	local_games.add_theme_font_size_override("font_size", 18)
	local_games.add_theme_constant_override("v_separation", 9)
	local_games.item_selected.connect(func(_index): update_join_button())
	local_games.item_activated.connect(join_selected_room)
	wifi_panel.add_child(local_games)
	var guest_row := HBoxContainer.new()
	guest_row.add_theme_constant_override("separation", 8)
	wifi_panel.add_child(guest_row)
	join_local = Settings.button(guest_row, "Подключиться")
	join_local.name = "JoinLocalGame"
	join_local.pressed.connect(func():
		var selection := local_games.get_selected_items()
		if not selection.is_empty():
			join_selected_room(selection[0]))
	Settings.button(guest_row, "Обновить").pressed.connect(start_room_search)
	var manual := Settings.button(guest_row, "Ввести IP")

	var host_row = HBoxContainer.new()
	host_row.add_theme_constant_override("separation", 8)
	wifi_panel.add_child(host_row)
	Settings.title(host_row,"Комната в городе выбранной карьеры",15,Settings.SOFT)
	Settings.button(host_row, "Создать комнату").pressed.connect(func():
		if selected.is_empty(): return
		Session.select_career(selected)
		var scene = Session.city_state(selected).current
		var key = "moscow" if "moscow" in scene else ("shanghai" if "shanghai" in scene else "fergana")
		if lan.host_room(key) != OK: start_room_search())

	var manual_row = HBoxContainer.new()
	manual_row.add_theme_constant_override("separation", 8)
	wifi_panel.add_child(manual_row)
	var address = LineEdit.new()
	address.placeholder_text = "Локальный IP хоста"
	address.max_length = 15
	address.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	manual_row.add_child(address)
	Settings.button(manual_row,"Подключиться по IP").pressed.connect(func(): lan.join_room(address.text))
	address.text_submitted.connect(func(value): lan.join_room(value))
	manual.pressed.connect(func():
		manual_row.visible = not manual_row.visible
		if manual_row.visible and not OS.has_feature("mobile"):
			address.grab_focus())
	manual_row.hide()
	wifi_status = Settings.title(wifi_panel, "Подключите устройства к одной сети Wi-Fi.", 15, Settings.SOFT)
	wifi_status.custom_minimum_size.y = 24
	wifi_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lan.status_changed.connect(func(message: String):
		wifi_status.text = message
		update_join_button())
	lan.discovery.rooms_changed.connect(refresh_local_games)
	wifi_panel.visible = not lan.status.is_empty()
	career_panel.visible = not wifi_panel.visible
	if wifi_panel.visible:
		wifi_button.text = "К списку карьер"
		wifi_status.text = lan.status
		start_room_search()

func refresh_local_games() -> void:
	var selection := local_games.get_selected_items()
	var chosen = local_games.get_item_metadata(selection[0]) if not selection.is_empty() else null
	local_games.clear()
	for room in lan.discovery.rooms():
		if room.city.begins_with("arena_"): continue
		var index := local_games.add_item("%s    ·    %s    ·    %d/%d" % [
			room["name"], Discovery.CITIES[room["city"]], room["players"], room.get("capacity",Discovery.CAPACITY)])
		local_games.set_item_metadata(index, room["id"])
		local_games.set_item_tooltip_enabled(index, false)
		if room["players"] >= room.get("capacity",Discovery.CAPACITY):
			local_games.set_item_disabled(index, true)
		elif room["id"] == chosen:
			local_games.select(index)
	if local_games.item_count == 0:
		var index := local_games.add_item("Пока нет открытых комнат")
		local_games.set_item_disabled(index, true)
	update_join_button()

func update_join_button() -> void:
	join_local.disabled = local_games.get_selected_items().is_empty() or lan.waiting_since > 0

func join_selected_room(index: int) -> void:
	if lan.waiting_since > 0 or local_games.is_item_disabled(index):
		return
	var id = local_games.get_item_metadata(index)
	if id is String:
		lan.join_discovered(id)

func start_room_search() -> void:
	if lan.discovery.browse() != OK:
		wifi_status.text = "Автопоиск не запустился. Можно подключиться по IP."
	refresh_local_games()

func toggle_wifi() -> void:
	player_panel.hide()
	wifi_panel.visible = not wifi_panel.visible
	career_panel.visible = not wifi_panel.visible
	wifi_button.text = "К списку карьер" if wifi_panel.visible else "Играть по Wi-Fi"
	if wifi_panel.visible:
		wifi_status.text = "Подключите устройства к одной сети Wi-Fi."
		start_room_search()
	else:
		lan.close()

func build_profile_panel(stack: VBoxContainer) -> void:
	player_panel = VBoxContainer.new()
	player_panel.add_theme_constant_override("separation",8)
	stack.add_child(player_panel)
	var name_row = HBoxContainer.new()
	name_row.add_theme_constant_override("separation",10)
	player_panel.add_child(name_row)
	nickname_editor = LineEdit.new()
	nickname_editor.name = "NicknameEditor"
	nickname_editor.placeholder_text = "Никнейм игрока"
	nickname_editor.max_length = Session.NICKNAME_LIMIT
	nickname_editor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nickname_editor.text_submitted.connect(func(_value): save_profile_name())
	name_row.add_child(nickname_editor)
	var save_name = Settings.button(name_row,"Сохранить имя")
	save_name.name = "SaveNickname"
	save_name.size_flags_horizontal = Control.SIZE_SHRINK_END
	save_name.pressed.connect(func(): save_profile_name())

	var file_row = HBoxContainer.new()
	file_row.add_theme_constant_override("separation",10)
	player_panel.add_child(file_row)
	var export = Settings.button(file_row,"Сохранить копию")
	export.name = "SaveProfileCopy"
	export.pressed.connect(open_profile_copy.bind(true))
	var recover = Settings.button(file_row,"Восстановить из копии")
	recover.name = "RestoreProfileCopy"
	recover.pressed.connect(open_profile_copy.bind(false))
	profile_feedback = Settings.title(player_panel,"",14,Settings.SOFT)
	profile_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	profile_dialog = FileDialog.new()
	profile_dialog.name = "ProfileFilePicker"
	profile_dialog.access = FileDialog.ACCESS_FILESYSTEM
	profile_dialog.use_native_dialog = true
	profile_dialog.file_selected.connect(handle_profile_file)
	add_child(profile_dialog)
	player_panel.hide()

func toggle_profile() -> void:
	if player_panel.visible:
		player_panel.hide()
		show_arcade(false)
		return
	if wifi_panel.visible: toggle_wifi()
	nickname_editor.text = Session.nickname
	profile_feedback.text = "Копия переносит никнейм и карьеры. Её можно сохранить на Google Диск."
	player_panel.show()
	career_panel.hide();arcade_panel.hide();wifi_panel.hide()
	if not OS.has_feature("mobile"):
		nickname_editor.grab_focus()
		nickname_editor.select_all()

func save_profile_name() -> bool:
	var error = Session.save_nickname(nickname_editor.text)
	if error!=OK:
		profile_feedback.text = "Введи никнейм." if error==ERR_INVALID_PARAMETER else "Не удалось сохранить имя."
		return false
	nickname_editor.text = Session.nickname
	player_name_label.text = Session.nickname
	profile_feedback.text = "Никнейм сохранён."
	return true

func open_profile_copy(export_file: bool) -> void:
	if export_file and nickname_editor.text!=Session.nickname and not save_profile_name(): return
	exporting_profile = export_file
	profile_dialog.title = "Сохранить копию профиля" if export_file else "Восстановить профиль из копии"
	profile_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE if export_file else FileDialog.FILE_MODE_OPEN_FILE
	var filters = PackedStringArray(["*.ffcprofile ; Профиль FFC ; application/octet-stream"])
	if OS.has_feature("android") and not export_file: filters = PackedStringArray(["* ; Все файлы ; */*"])
	profile_dialog.filters = filters
	profile_dialog.current_file = "FFC-profile.ffcprofile" if export_file else ""
	profile_dialog.popup_centered_ratio(.66)

func handle_profile_file(path: String) -> void:
	if exporting_profile:
		var target = path
		if not target.begins_with("content://") and target.get_extension().to_lower()!=ProfileBackup.EXTENSION:
			target += "."+ProfileBackup.EXTENSION
		var error = ProfileBackup.export_to(target)
		profile_feedback.text = "Копия профиля сохранена." if error==OK else "Не удалось записать копию. Выбери другое место."
		return
	var restored = ProfileBackup.import_from(path)
	if restored["error"]!=OK:
		profile_feedback.text = "Не удалось открыть копию профиля FFC."
		return
	nickname_editor.text = Session.nickname
	player_name_label.text = Session.nickname
	refresh(restored.get("first",selected))
	profile_feedback.text = "Никнейм восстановлен. Добавлено карьер — %d." % restored["count"]

func refresh(id: String) -> void:
	profiles = Session.careers()
	list.clear()
	var desired = 0
	for profile in profiles:
		var index = list.add_item("%s     ·     %s     ·     %s" % [profiles[profile],Session.city_name(Session.city_state(profile).current),Session.balance_label(profile)])
		list.set_item_metadata(index,profile)
		if profile==id: desired = index
	var has_profile = list.item_count>0
	play_fergana.disabled = not has_profile
	play_moscow.disabled = not has_profile
	play_shanghai.disabled = not has_profile
	play_fergana_centre.disabled = not has_profile
	if has_profile:
		list.select(desired)
		select_index(desired)
	else:
		selected = ""
		get_node("/root/FfcAwards").selected_slot=""

func select_index(index: int) -> void:
	selected = list.get_item_metadata(index)
	get_node("/root/FfcAwards").selected_slot=selected
	editor.text = profiles[selected]
	status.text = ""

func create_career() -> void:
	var dialog = ConfirmationDialog.new()
	dialog.title = "Новая карьера"
	dialog.ok_button_text = "Создать"
	dialog.cancel_button_text = "Отмена"
	var form = VBoxContainer.new()
	dialog.add_child(form)
	var title = LineEdit.new()
	title.placeholder_text = "Название карьеры"
	title.max_length = 32
	form.add_child(title)
	var city = OptionButton.new()
	for scene in [Travel.FERGANA,Travel.MOSCOW,Travel.SHANGHAI]: city.add_item(Session.city_name(scene))
	form.add_child(city)
	dialog.confirmed.connect(func():
		var scene = [Travel.FERGANA,Travel.MOSCOW,Travel.SHANGHAI][city.selected]
		var id = Session.create_career(title.text,scene)
		if id.is_empty(): status.text = "Не удалось создать карьеру."
		else:
			refresh(id)
			status.text = "Карьера создана. Первый дом уже ваш."
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered(Vector2i(490,225))
	title.grab_focus()

func rename_selected() -> void:
	if Session.rename_career(selected,editor.text):
		refresh(selected)
	else: status.text = "Введи название карьеры."

func enter_city(scene: String) -> void:
	if selected.is_empty(): return
	get_node("/root/FfcLan").close()
	Session.select_career(selected)
	if get_node("/root/FfcLoading").open(Session.city_state(selected).current)!=OK:
		status.text = "Не удалось открыть город."

func delete_selected() -> void:
	if selected.is_empty() or not profiles.has(selected): return
	var id = selected
	var dialog = ConfirmationDialog.new()
	dialog.title = "Удалить карьеру?"
	dialog.dialog_text = "Удалить карьеру «%s» и весь её прогресс?\nЭто действие нельзя отменить." % profiles[id]
	dialog.ok_button_text = "Удалить"
	dialog.cancel_button_text = "Отмена"
	add_child(dialog)
	dialog.confirmed.connect(func():
		if Session.delete_career(id):
			refresh("")
			status.text = "Карьера удалена."
		else: status.text = "Не удалось удалить карьеру. Прогресс сохранён."
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered(Vector2i(440,180))
