extends Node
const Session=preload("res://game_session.gd")
const Wardrobe=preload("res://game_wardrobe.gd")
const PALETTE=[Color("f2eee5"),Color("202833"),Color("89939d"),Color("2e648e"),Color("39877b"),Color("b54843"),Color("cda65c"),Color("865f98")]
var world: Node3D
var spot=Vector3.INF
var button: Button
var overlay: CanvasLayer
var panel: PanelContainer
var backup: Array=[]
var backup_colours: Dictionary={}
var worn: Array=[]
var colours: Dictionary={}
var colour_part="top"
var was_paused=false
var mouse_mode=Input.MOUSE_MODE_VISIBLE
var poll=.0
static func mount(city: Node3D) -> void:
	var wardrobe=load("res://game_home_wardrobe.gd").new();wardrobe.world=city;wardrobe.name="HomeWardrobe";wardrobe.process_mode=Node.PROCESS_MODE_ALWAYS;city.add_child(wardrobe)
func setup() -> void:
	var house=preload("res://game_resume_activity.gd").house(world)
	if house==null or not house.is_inside_tree():return
	spot=house.to_global(Vector3(-4.08,house.HOME_LEVEL*house.FLOOR_HEIGHT+.1,-6.35))
	var label=Label3D.new();label.text="ШКАФ · K";label.font_size=24;label.pixel_size=.006;label.billboard=BaseMaterial3D.BILLBOARD_ENABLED;label.visibility_range_end=7;world.add_child(label);label.global_position=spot+Vector3(0,2,-.65)
	button=Button.new();button.name="HomeWardrobeButton";button.text="Одежда и цвета · K";world.hud.add_child(button);button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	button.offset_left=-150;button.offset_right=150;button.offset_top=-276;button.offset_bottom=-224;button.hide();button.pressed.connect(open)
func available() -> bool:
	return spot.is_finite() and world.player.active and world.player.health>0 and not world.hud.phone.visible and Session.owns_home(world.scene_file_path) and world.player.global_position.distance_squared_to(spot)<2.4*2.4
func _process(delta: float) -> void:
	poll-=delta
	if poll>0:return
	poll=.2
	if button==null:setup();return
	button.visible=available() and panel==null and not get_tree().paused
func _input(event: InputEvent) -> void:
	if panel!=null:
		if event is InputEventKey:
			if event.pressed and not event.echo and event.physical_keycode in [KEY_ESCAPE,KEY_K]:close(false)
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_K and available():open();get_viewport().set_input_as_handled()
func open() -> void:
	if not available() or panel!=null:return
	backup=world.family.outfit.duplicate();backup_colours=world.player.avatar.colour_overrides.duplicate();worn=backup.duplicate();colours=backup_colours.duplicate()
	world.weapons.release_trigger();world.player.velocity=Vector3.ZERO
	if world.touch_controls!=null:world.touch_controls.cancel_gestures()
	was_paused=get_tree().paused;mouse_mode=Input.mouse_mode;get_tree().paused=true;Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	overlay=CanvasLayer.new();overlay.layer=74;add_child(overlay)
	var root=Control.new();overlay.add_child(root);root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);root.theme=preload("res://game_ui_theme.gd").theme()
	panel=PanelContainer.new();root.add_child(panel);panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER);panel.offset_left=-310;panel.offset_right=310;panel.offset_top=-255;panel.offset_bottom=255;panel.add_theme_stylebox_override("panel",preload("res://game_settings.gd").panel())
	var column=VBoxContainer.new();column.add_theme_constant_override("separation",12);panel.add_child(column)
	preload("res://game_settings.gd").title(column,"ДОМАШНИЙ ГАРДЕРОБ",24,Color("d9b777"))
	var save=ConfigFile.new();save.load(Session.progress_path());var owned=save.get_value("wardrobe","items",[])
	for category in Wardrobe.category_count(world.player.avatar.feminine):
		var row=HBoxContainer.new();column.add_child(row);var title=Label.new();title.text=Wardrobe.NAMES[category];title.custom_minimum_size.x=165;row.add_child(title)
		var select=OptionButton.new();select.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(select)
		for item in Wardrobe.ITEMS[category].size():
			if item!=0 and item!=worn[category] and not (owned is Array and owned.size()>category and item in owned[category]):continue
			var native_default=[3,0,0,1,0] if world.player.avatar.feminine else [1,0,0,0,0]
			select.add_item("Одежда выбранного скина" if item==native_default[category] and category in [0,1,3] else Wardrobe.ITEMS[category][item][0]);select.set_item_metadata(select.item_count-1,item)
			if item==worn[category]:select.select(select.item_count-1)
		select.item_selected.connect(func(index):worn[category]=select.get_item_metadata(index);preview())
	var part=OptionButton.new();column.add_child(part)
	for title in ["Цвет верха","Цвет низа","Цвет обуви","Цвет головного убора"]:part.add_item(title)
	part.item_selected.connect(func(index):colour_part=["top","bottom","shoes","hat"][index])
	var swatches=HBoxContainer.new();column.add_child(swatches)
	for colour in PALETTE:
		var b=Button.new();b.custom_minimum_size=Vector2(58,38);var style=StyleBoxFlat.new();style.bg_color=colour;style.set_corner_radius_all(8);b.add_theme_stylebox_override("normal",style);swatches.add_child(b)
		b.pressed.connect(func():colours[colour_part]=colour;preview())
	preload("res://game_settings.gd").button(column,"Исходные цвета скина").pressed.connect(func():colours.clear();preview())
	var footer=HBoxContainer.new();column.add_child(footer)
	preload("res://game_settings.gd").button(footer,"Сохранить").pressed.connect(save_changes)
	preload("res://game_settings.gd").button(footer,"Отмена").pressed.connect(func():close(false))
func preview() -> void:
	world.player.avatar.dress(worn);world.player.avatar.set_clothing_colours(colours)
func save_changes() -> void:
	world.family.outfit.assign(worn);world.family.profiles[world.family.active].outfit=worn.duplicate();world.family.profiles[world.family.active].colours=colours.duplicate()
	if preload("res://game_resume.gd").save(world)!=OK:
		world.family.outfit.assign(backup);world.family.profiles[world.family.active].outfit=backup.duplicate();world.family.profiles[world.family.active].colours=backup_colours.duplicate();world.show_notice("Не удалось сохранить одежду");return
	close(true)
func close(keep: bool) -> void:
	if panel==null:return
	if not keep:world.player.avatar.dress(backup);world.player.avatar.set_clothing_colours(backup_colours)
	panel=null;overlay.queue_free();get_tree().paused=was_paused;Input.mouse_mode=mouse_mode

func _exit_tree() -> void:
	if panel!=null:get_tree().paused=was_paused;Input.mouse_mode=mouse_mode
