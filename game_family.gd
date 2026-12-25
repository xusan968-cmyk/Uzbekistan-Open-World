extends Node3D

const Session = preload("res://game_session.gd")
const Wardrobe = preload("res://game_wardrobe.gd")
const Settings = preload("res://game_settings.gd")
const NAMES = {"bakhtiyor":"Бахтиёр","mukhlisa":"Мухлиса"}
const DEFAULTS = {"bakhtiyor":[1,0,0,0,0],"mukhlisa":[3,0,0,1,0]}
var world: Node3D
var active = "bakhtiyor"
var profiles: Dictionary = {}
var outfit: Array[int] = []
var switching = -1.0
var switched = false
var old_fov = 65.0
var label: Label
var title: Label
var switch_button: Button
var flash: ColorRect
var nameplate: Label
var path = ""
var persistent = true

func install(game: Node3D) -> void:
	world = game
	path = Session.progress_path()
	persistent = bool(world.get("persistence_enabled"))
	var save = ConfigFile.new()
	if persistent: save.load(path)
	active = str(save.get_value("family","active","bakhtiyor"))
	if not NAMES.has(active): active = "bakhtiyor"
	for id in NAMES:
		var worn: Variant = save.get_value("family",id+"_outfit",DEFAULTS[id])
		if not save.has_section_key("family",id+"_outfit") and bool(save.get_value("wardrobe","feminine_hero",false))==(id=="mukhlisa"):
			worn = save.get_value("wardrobe","equipped",worn)
		profiles[id] = {"health":clampi(int(save.get_value("family",id+"_health",100)),1,100),"outfit":worn if worn is Array and worn.size()==5 else DEFAULTS[id]}
	for id in NAMES:
		profiles[id]["energy"] = clampf(float(save.get_value("family",id+"_energy",100)),0,100)
		profiles[id]["satiety"] = clampf(float(save.get_value("family",id+"_satiety",100)),0,100)
		var model=preload("res://game_hero_skins.gd").model_for(id=="mukhlisa")
		if str(save.get_value("family",id+"_skin_model",""))!=model:profiles[id].outfit=DEFAULTS[id].duplicate()
		profiles[id]["skin_model"]=model
		var colours=save.get_value("family",id+"_colours",{})
		profiles[id]["colours"]=colours if colours is Dictionary and str(save.get_value("family",id+"_skin_model",""))==model else {}
	apply_character()
	build_interface()
	refresh()

func active_name() -> String:
	return NAMES[active]

func other_id() -> String:
	return "mukhlisa" if active=="bakhtiyor" else "bakhtiyor"

func other_name() -> String:
	return NAMES[other_id()]

func apply_character() -> void:
	outfit.clear()
	for category in 5:
		outfit.append(clampi(int(profiles[active].outfit[category]),0,Wardrobe.ITEMS[category].size()-1))
	world.player.set_body_profile(active=="mukhlisa")
	world.player.avatar.dress(outfit)
	world.player.avatar.set_character_identity(active)
	if world.player.avatar.has_method("set_clothing_colours"):world.player.avatar.set_clothing_colours(profiles[active].get("colours",{}))
	world.player.health = profiles[active].health
	world.player.energy = profiles[active].get("energy",100.0)
	world.player.satiety = profiles[active].get("satiety",100.0)
	world.player.set_meta("character_name",active_name())

func request_switch() -> void:
	if world.get("football")!=null and world.football.local_slot>=0:
		world.show_notice("Сначала выйди из футбольного матча")
		return
	if switching>=0: return
	if world.get("outcome")!=null and world.outcome.visible: return
	if world.get("mechanics")!=null and world.mechanics.outcome.visible: return
	if world.vehicle_access.active or world.player.health<=0 or world.law.level>0:
		world.show_notice("Сейчас нельзя переключить героя: закончи действие или уйди от погони")
		return
	var story: Node = world.get("story")
	if story!=null and story.is_busy():
		world.show_notice("Сначала заверши миссию или отложи её в телефоне")
		return
	close_phone()
	world.weapons.release_trigger()
	world.weapons.aimed = false
	world.hud.scope.hide()
	world.player.avatar.show()
	if world.get("mechanics")!=null: world.mechanics.scoped = false
	elif world.get("scope_active")!=null: world.scope_active = false
	var controls: Control = world.get("touch_controls")
	if controls!=null: controls.cancel_gestures()
	profiles[active].health = world.player.health
	profiles[active].outfit = outfit.duplicate()
	profiles[active]["energy"] = world.player.energy
	if world.player.avatar.get("colour_overrides")!=null:profiles[active]["colours"]=world.player.avatar.colour_overrides.duplicate()
	profiles[active]["satiety"] = world.player.satiety
	switching = 0
	switched = false
	old_fov = maxf(65.0,world.camera.fov)
	nameplate.text = other_name()
	flash.show()
	refresh()

func advance(delta: float) -> bool:
	if switching<0: return false
	switching += delta
	var fade = sin(clampf(switching/1.05,0,1)*PI)
	flash.color = Color(.04,.07,.10,fade*.9)
	nameplate.modulate.a = fade
	world.camera.fov = old_fov+fade*7
	if switching>=.53 and not switched:
		switched = true
		active = other_id()
		apply_character()
		persist()
		refresh()
	if switching>=1.05:
		switching = -1
		flash.hide()
		world.camera.fov = old_fov
		get_node("/root/FfcAwards").award("family")
		world.show_notice(active_name()+" · семья")
	return true

func close_phone() -> void:
	if world.get("mechanics")!=null: world.mechanics.set_phone(false)
	else: world.set_phone_open(false)

func write_to(save: ConfigFile) -> void:
	profiles[active].health = maxi(1,world.player.health)
	profiles[active].outfit = outfit.duplicate()
	profiles[active]["energy"] = world.player.energy
	profiles[active]["satiety"] = world.player.satiety
	save.set_value("family","active",active)
	for id in profiles:
		save.set_value("family",id+"_skin_model",profiles[id].get("skin_model",preload("res://game_hero_skins.gd").model_for(id=="mukhlisa")))
		save.set_value("family",id+"_colours",profiles[id].get("colours",{}))
		save.set_value("family",id+"_outfit",profiles[id].outfit)
		save.set_value("family",id+"_health",profiles[id].health)
		save.set_value("family",id+"_energy",profiles[id].get("energy",100.0))
		save.set_value("family",id+"_satiety",profiles[id].get("satiety",100.0))
	save.set_value("wardrobe","feminine_hero",active=="mukhlisa")
	save.set_value("wardrobe","equipped",outfit)

func persist() -> void:
	if not persistent: return
	var save = ConfigFile.new()
	var error = save.load(path)
	if error!=OK and error!=ERR_FILE_NOT_FOUND: return
	write_to(save)
	save.save(path)

func build_interface() -> void:
	var phone: Control = world.hud.phone
	var apps: Container = phone.find_child("App_map",true,false).get_parent()
	phone.add_app(apps,"family","↔\nСемья",Color("66545f"))
	var page: VBoxContainer = phone.add_page(phone.pages.home.get_parent(),"family")
	title = phone.label(page,"",22,Color("ffe0a7"))
	var detail: Label = phone.label(page,"Бахтиёр и Мухлиса — одна семья. Деньги, машины и сюжет общие. У каждого героя своя одежда и здоровье.",16,Color("d9e6ed"))
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	switch_button = phone.button(page,"",true)
	switch_button.name = "SwitchFamilyHero"
	switch_button.pressed.connect(request_switch)
	var hint: Label = phone.label(page,"Tab — сменить героя. В гардеробе выбирают только одежду.",15,Color("a7c6c7"))
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var overlay = CanvasLayer.new()
	overlay.layer = 23
	add_child(overlay)
	var root = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(root)
	label = Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size",16)
	label.add_theme_color_override("font_outline_color",Color("122331"))
	label.add_theme_constant_override("outline_size",5)
	root.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	label.offset_left = 25
	label.offset_top = -330
	if world.hud.get("mobile_layout")==true:
		label.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		label.offset_left = 25
		label.offset_top = 318
	if world.get("mechanics")!=null and (OS.has_feature("android") or "--touch-preview" in OS.get_cmdline_user_args()):
		var quick = Button.new()
		quick.text = "↔"
		quick.tooltip_text = "Сменить героя"
		quick.name = "FamilyTouchSwitch"
		root.add_child(quick)
		quick.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
		quick.offset_left = 184
		quick.offset_right = 236
		quick.offset_top = -374
		quick.offset_bottom = -332
		if world.hud.get("mobile_layout")==true:
			quick.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
			quick.position = Vector2(202,266)
			quick.size = Vector2(52,42)
		quick.pressed.connect(request_switch)
	flash = ColorRect.new()
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(flash)
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	nameplate = Label.new()
	nameplate.add_theme_font_size_override("font_size",38)
	nameplate.modulate = Color("ffdfa9")
	nameplate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nameplate.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	flash.add_child(nameplate)
	nameplate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flash.hide()

func refresh() -> void:
	if title==null: return
	title.text = active_name()
	label.text = active_name()+"  ·  Семья"
	switch_button.text = "Сменить героя · "+other_name()

func _exit_tree() -> void:
	if is_instance_valid(world) and is_instance_valid(world.player): persist()
