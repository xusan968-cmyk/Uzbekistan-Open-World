extends CanvasLayer
const S=preload("res://game_settings.gd")
var lan: Node
var modes: OptionButton
var maps: OptionButton
var difficulty: OptionButton
var rooms: ItemList
var status: Label
var refresh_in=0.0
func install() -> void:
	layer=65; lan=get_node("/root/FfcLan")
	var root=Control.new(); add_child(root); root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade=ColorRect.new(); shade.color=Color(0,.02,.05,.8); root.add_child(shade); shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel=PanelContainer.new(); root.add_child(panel); panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left=-320; panel.offset_right=320; panel.offset_top=-270; panel.offset_bottom=270; panel.add_theme_stylebox_override("panel",S.panel())
	var stack=VBoxContainer.new(); stack.add_theme_constant_override("separation",9); panel.add_child(stack)
	S.title(stack,"МИНИ-ИГРЫ ПО WI‑FI",25,S.ACCENT)
	S.title(stack,"Одна сеть · до четырёх игроков · комнаты появляются автоматически",15,S.SOFT)
	modes=OptionButton.new(); stack.add_child(modes)
	for mode in preload("res://game_arcade_catalog.gd").MODES:
		if mode=="race": continue
		modes.add_item(preload("res://game_arcade_catalog.gd").MODES[mode].title); modes.set_item_metadata(modes.item_count-1,mode)
	maps=OptionButton.new(); stack.add_child(maps)
	difficulty=preload("res://game_shooter_tactics.gd").picker(stack)
	modes.item_selected.connect(func(_index): update_maps())
	maps.item_selected.connect(func(index): get_tree().set_meta("ffc_arcade_map_"+str(modes.get_item_metadata(modes.selected)),maps.get_item_metadata(index)))
	update_maps()
	var row_tank=HBoxContainer.new();stack.add_child(row_tank)
	preload("res://game_armor.gd").picker(row_tank)
	row_tank.visible=false
	modes.item_selected.connect(func(i):row_tank.visible=modes.get_item_metadata(i)=="tank")
	preload("res://game_armor.gd").sizes(row_tank)
	var side=OptionButton.new()
	row_tank.add_child(side)
	for label in ["Автовыбор","Синие","Красные"]:side.add_item(tr(label))
	side.select(1+int(get_tree().get_meta("tank_side",-1)))
	side.item_selected.connect(func(i):get_tree().set_meta("tank_side",i-1))
	side.tooltip_text=tr("Если команда заполнена, вы займёте свободное место")
	side.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	S.button(stack,"Создать комнату").pressed.connect(func(): lan.host_room("arena_"+str(modes.get_item_metadata(modes.selected))))
	rooms=ItemList.new(); rooms.custom_minimum_size.y=118; stack.add_child(rooms)
	rooms.item_selected.connect(func(idx):
		for room in lan.discovery.rooms():
			if room.id!=rooms.get_item_metadata(idx):continue
			for i in modes.item_count:
				if "arena_"+str(modes.get_item_metadata(i))==room.city and modes.selected!=i:
					modes.select(i)
					modes.item_selected.emit(i)
					break
			break)
	S.button(stack,"Подключиться к выбранной комнате").pressed.connect(join_selected)
	status=S.title(stack,"Поиск комнат…",15,S.SOFT)
	var row=HBoxContainer.new(); stack.add_child(row)
	S.button(row,"Обновить").pressed.connect(func(): lan.discovery.refresh(); refresh())
	S.button(row,"Закрыть").pressed.connect(func(): lan.discovery.stop_browsing(); queue_free())
	lan.discovery.browse(); refresh()
func _process(delta: float) -> void:
	refresh_in-=delta
	if refresh_in<=0: refresh_in=.7; refresh()
func refresh() -> void:
	var chosen=""; var indices=rooms.get_selected_items()
	if not indices.is_empty(): chosen=rooms.get_item_metadata(indices[0])
	rooms.clear()
	for room in lan.discovery.rooms():
		if not room.city.begins_with("arena_"): continue
		var at=rooms.add_item("%s · %s · %d/%d"%[room.name,lan.Discovery.CITIES[room.city],room.players,room.capacity])
		rooms.set_item_metadata(at,room.id); rooms.set_item_disabled(at,room.players>=room.capacity)
		if room.id==chosen: rooms.select(at)
	status.text=lan.status if not lan.status.is_empty() else ("Комнаты не найдены. Друг может создать комнату." if rooms.item_count==0 else "Выберите комнату и подключитесь.")
func join_selected() -> void:
	var chosen=rooms.get_selected_items()
	if not chosen.is_empty(): lan.join_discovered(rooms.get_item_metadata(chosen[0]))
func update_maps() -> void:
	maps.clear()
	var mode=str(modes.get_item_metadata(modes.selected)); var choices: Dictionary=preload("res://game_arcade_maps.gd").MAPS.get(mode,{})
	maps.visible=not choices.is_empty()
	difficulty.visible=mode=="shooter"
	for id in choices: maps.add_item(choices[id]); maps.set_item_metadata(maps.item_count-1,id)
	if maps.item_count>0: get_tree().set_meta("ffc_arcade_map_"+mode,maps.get_item_metadata(0))
