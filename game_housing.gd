extends Node
const FERGANA_HOME = Vector3(910,.05,580)
const Session = preload("res://game_session.gd")
var world: Node3D
var building: Node3D

static func purchase(game: Node3D) -> bool:
	var scene = game.scene_file_path
	if Session.owns_home(scene): return true
	var cash = 0
	if "moscow" in scene: cash = game.rubles
	elif "shanghai" in scene: cash = game.yuan
	else: cash = game.courier.wallet
	if not Session.can_pay(cash,5000):
		game.show_notice("Для покупки жилья нужно 5000 в местной валюте")
		return false
	var state = ConfigFile.new()
	state.load(Session.progress_path())
	state.set_value("housing",scene,true)
	var section = "moscow" if "moscow" in scene else ("shanghai" if "shanghai" in scene else "courier")
	var key = "rubles" if section=="moscow" else ("yuan" if section=="shanghai" else "wallet")
	state.set_value(section,key,Session.charge(cash,5000))
	if state.save(Session.progress_path())!=OK:
		game.show_notice("Не удалось сохранить покупку")
		return false
	if section=="moscow": game.rubles = Session.charge(cash,5000)
	elif section=="shanghai": game.yuan = Session.charge(cash,5000)
	else: game.courier.wallet = Session.charge(cash,5000)
	game.show_notice("Жильё куплено")
	return true

static func mount(game: Node3D, site: Vector3) -> void:
	var controller = load("res://game_housing.gd").new()
	controller.world = game
	controller.name = "CareerHousing"
	game.add_child(controller)
	controller.building = load("res://game_player_apartment.gd").new()
	controller.building.position = site
	game.add_child(controller.building)
	controller.building.install()
	controller.building.make_label("ЛИЧНОЕ ЖИЛЬЁ",Vector3(0,4,10),0,.018)

func interact() -> bool:
	if not world.player.active: return false
	if building.nearest_landing(world.player.global_position)<0: return false
	if building.start_ride(world):
		if building.travelling: world.set_physics_process(false)
		return true
	return false

func _process(delta: float) -> void:
	if building==null: return
	if building.travelling:
		building.animate_ride(delta,world,world.camera)
		if not building.travelling: world.set_physics_process(true)
	elif world.player.active and building.nearest_landing(world.player.global_position)>=0:
		world.hud.interaction.text = building.prompt(world.player.global_position)
