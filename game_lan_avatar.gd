extends Node3D

const Session = preload("res://game_session.gd")
const Avatar = preload("res://game_principal_avatar.gd")
const LightAircraft = preload("res://game_light_aircraft.gd")

var actor: Node3D
var mount: Node3D
var label: Label3D
var destination = Vector3.ZERO
var heading = 0.0
var bank = Vector3.ZERO
var pace = 0.0
var airborne = false
var mode = ""
var model = ""
var fallback_name = ""
var world: Node3D
var started = false
var character = "bakhtiyor"

func install(city: Node3D,player_number: int) -> void:
	world = city
	actor = Avatar.new()
	actor.build(Color("dba269"),Color("233a51"),Color("c69575"),false,false,player_number+1)
	add_child(actor)
	label = Label3D.new()
	fallback_name = "Игрок %d" % player_number
	label.text = fallback_name
	label.font_size = 30
	label.pixel_size = .0068
	label.position.y = 2.25
	label.outline_size = 8
	label.modulate = Color("a5ecff")
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(label)

func update_pose(data: Dictionary) -> void:
	var profile = str(data.get("character","bakhtiyor"))
	if profile in ["bakhtiyor","mukhlisa"] and profile!=character:
		character = profile
		actor.queue_free()
		actor = Avatar.new()
		actor.build(Color("3b7686"),Color("293c53"),Color("bb8261"),false,character=="mukhlisa",2 if character=="mukhlisa" else 3)
		add_child(actor)
		actor.visible = data["mode"]=="foot"
	var incoming = data.get("nickname","")
	var nickname = Session.clean_nickname(incoming.left(72)) if incoming is String else ""
	var title = fallback_name if nickname.is_empty() else nickname
	if label.text!=title: label.text = title
	destination = data["at"]
	heading = data["heading"]
	bank = data["bank"]
	pace = data["speed"]
	airborne = data["air"]
	if not started or destination.distance_squared_to(global_position)>80.0*80.0:
		global_position = destination
		rotation.y = heading
		started = true
	if mode==data["mode"] and model==data["model"]: return
	mode = data["mode"]
	model = data["model"]
	actor.visible = mode=="foot"
	label.position.y = 2.85 if mode=="plane" else 2.25
	if is_instance_valid(mount):
		mount.hide()
		mount.queue_free()
	mount = null
	if mode=="plane":
		mount = LightAircraft.new()
		add_child(mount)
		mount.build_light(Color("3994af"),true)
	elif mode=="car":
		mount = world.traffic.load_moscow_car(model) if world.get("terminal")!=null or world.has_method("network_pose") or "shanghai" in world.scene_file_path else world.city.load_car(model)
		if mount!=null: add_child(mount)

func _process(delta: float) -> void:
	if not started: return
	var blend = 1.0-exp(-delta*15.0)
	global_position = global_position.lerp(destination,blend)
	rotation.y = lerp_angle(rotation.y,heading,blend)
	if mode=="foot":
		actor.animate(delta,pace,airborne)
	elif mode=="plane" and is_instance_valid(mount):
		mount.rotation = mount.rotation.lerp(bank,blend)
		mount.propeller.rotation.z = fposmod(mount.propeller.rotation.z+delta*48.0,TAU)
