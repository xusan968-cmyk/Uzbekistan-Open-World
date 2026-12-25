extends Node

const Session = preload("res://game_session.gd")
var world: Node3D
var charger := Vector3.INF
var plugged := false
var status: Label
var charge_button: Button

static func mount(city: Node3D) -> Node:
	var needs = load("res://game_needs.gd").new()
	needs.name = "HumanNeeds"; needs.world = city; city.add_child(needs)
	return needs

func _ready() -> void:
	setup.call_deferred()

func setup() -> void:
	if not is_instance_valid(world) or not world.is_inside_tree(): return
	status = Label.new(); status.name = "EnergyAndFood"
	status.add_theme_font_size_override("font_size",13)
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	world.hud.health.get_parent().add_child(status)
	var house = preload("res://game_resume_activity.gd").house(world)
	if house!=null:
		charger = house.to_global(Vector3(-7.1,house.HOME_LEVEL*house.FLOOR_HEIGHT+.75,-6.04))
		var pad = MeshInstance3D.new(); pad.name = "HomePhoneCharger"; pad.mesh = BoxMesh.new()
		pad.mesh.size = Vector3(.22,.035,.34); pad.position = charger
		var material = StandardMaterial3D.new(); material.albedo_color = Color("24313b")
		material.emission_enabled = true; material.emission = Color("51c8ab"); material.emission_energy_multiplier = .5
		pad.material_override = material; world.add_child(pad)
		var table = MeshInstance3D.new(); table.mesh = BoxMesh.new(); table.mesh.size = Vector3(.65,.72,.6)
		table.position = charger-Vector3.UP*.38
		var wood = StandardMaterial3D.new(); wood.albedo_color = Color("71513c"); table.material_override = wood; world.add_child(table)
		var tag = Label3D.new(); tag.text = "ЗАРЯДКА · C"; tag.position = charger+Vector3.UP*.3
		tag.font_size = 24; tag.pixel_size = .005; tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.visibility_range_end = 8; world.add_child(tag)
	charge_button = Button.new(); charge_button.name = "ChargePhoneAtHome"
	world.hud.add_child(charge_button); charge_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	charge_button.offset_left = -150; charge_button.offset_right = 150; charge_button.offset_top = -218; charge_button.offset_bottom = -166
	charge_button.pressed.connect(toggle_charge); charge_button.hide()
	var timer = Timer.new(); timer.wait_time = 1; add_child(timer); timer.timeout.connect(tick); timer.start()
	tick()

func near_charger() -> bool:
	return charger.is_finite() and world.player.active and Session.owns_home(world.scene_file_path) and world.player.global_position.distance_squared_to(charger)<3.0*3.0

func toggle_charge() -> void:
	if not near_charger(): return
	plugged = not plugged
	world.show_notice("Телефон подключён к зарядке" if plugged else "Телефон снят с зарядки")
	tick(false)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_C and near_charger():
		toggle_charge(); get_viewport().set_input_as_handled()

func tick(advance: bool = true) -> void:
	var actor = world.player
	if not near_charger(): plugged = false
	var sleeping = world.get_node_or_null("Sleep")
	var match = world.get("football")
	if advance and actor.health>0 and (sleeping==null or sleeping.elapsed<0) and (match==null or match.local_slot<0):
		actor.energy = maxf(0,actor.energy-100.0/2400.0-(.025 if actor.velocity.length_squared()>25 else 0))
		actor.satiety = maxf(0,actor.satiety-100.0/1800.0)
		if actor.satiety<15: actor.energy = maxf(0,actor.energy-.035)
	var device = world.hud.phone.device
	if advance: device.advance_battery(1,plugged or world.get("active_car")!=null)
	status.text = "Энергия %d%% · Сытость %d%%" % [roundi(actor.energy),roundi(actor.satiety)]
	status.modulate = Color("ffd08c") if actor.energy<20 or actor.satiety<20 else Color("beded4")
	charge_button.visible = near_charger()
	charge_button.text = ("Отключить зарядку" if plugged else "Зарядить телефон")+" · %d%% · C" % roundi(device.battery)

func rest() -> void:
	world.player.energy = 100
	if plugged:
		world.hud.phone.device.advance_battery(300,true)
		world.hud.phone.device.save()
	tick(false)
