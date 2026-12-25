extends "res://city_builder.gd"

const Resident = preload("res://game_npc.gd")
const Tank = preload("res://game_tank_patrol.gd")
const PLANAR = Vector3(1,0,1)
const DETAIN_SECONDS = 3.2

var perimeter: Rect2
var checkpoint: Vector3
var cleared = false
var warned_for = 0.0
var guards: Array[CharacterBody3D] = []
var guard_posts: Array[Vector3] = []
var parked_tank: CharacterBody3D

func install(area: Rect2,gate: Vector3,armored_post: Vector3,posts: PackedVector3Array) -> void:
	perimeter = area
	checkpoint = gate
	palette.merge({"security_blue":"294565","security_glass":"597881","security_pad":"646d72",
		"security_white":"e1e4dc","security_yellow":"e6b956"})
	solid_box(gate+Vector3(0,-.075,0),Vector3(7.0,.15,6.0),"security_pad")
	solid_box(gate+Vector3(4.0,1.00,0),Vector3(2.08,1.98,2.28),"security_blue")
	box(gate+Vector3(4.0,2.15,0),Vector3(2.54,.32,2.73),"security_white")
	for side in [-1.0,1.0]:
		box(gate+Vector3(4.0,1.60,side*1.155),Vector3(1.57,.58,.10),"security_glass")
	solid_box(gate+Vector3(-2.75,.72,0),Vector3(.24,1.44,.22),"security_blue")
	solid_box(gate+Vector3(2.75,.72,0),Vector3(.24,1.44,.22),"security_blue")
	box(gate+Vector3(0,1.95,0),Vector3(5.8,.46,.18),"security_blue")
	sign_text("КПП · ДОПУСК К САМОЛЁТАМ",gate+Vector3(0,2.00,-.116),8,Color("f6e9b9"),PI)
	sign_text("КПП · ДОПУСК К САМОЛЁТАМ",gate+Vector3(0,2.00,.116),8,Color("f6e9b9"))
	for line in range(7):
		box(gate+Vector3(-2.2+line*.73,.012,1.45),Vector3(.54,.018,.16),"security_yellow")
	flush()
	batches.clear()

	if not preload("res://game_session.gd").world_rules().police: return
	for i in posts.size():
		var officer = Resident.new()
		officer.set_meta("npc_visual_role","soldier")
		officer.name = "AirportOfficer%d" % (i+1)
		officer.position = posts[i]
		officer.assemble(Color("294466"),Color("c79472") if i==0 else Color("a87859"),true,i,i!=0)
		officer.pace = 3.1
		officer.patrol_label.text = "ОХРАНА"
		add_child(officer)
		guards.append(officer)
		guard_posts.append(posts[i])
	parked_tank = Tank.new()
	parked_tank.name = "AirfieldArmoredPost"
	parked_tank.assemble_tank(1)
	parked_tank.position = armored_post
	parked_tank.rotation.y = .85
	add_child(parked_tank)

func restricted(point: Vector3) -> bool:
	return point.y>=-.20 and point.y<3.0 and perimeter.has_point(Vector2(point.x,point.z))

func near_checkpoint(point: Vector3) -> bool:
	return point.distance_squared_to(checkpoint)<3.4*3.4

func has_access(world: Node3D) -> bool:
	return cleared and world.airport_wanted_level()==0

func issue_pass(world: Node3D) -> bool:
	if not world.player.active or not near_checkpoint(world.player.global_position): return false
	if world.airport_wanted_level()>0:
		world.show_notice("КПП · доступ закрыт во время розыска")
	elif cleared:
		world.show_notice("Допуск действует · проходи к самолётам")
	else:
		cleared = true
		world.save_progress()
		world.show_notice("Допуск получен · теперь можно сесть за штурвал")
	return true

func prompt(world: Node3D) -> String:
	if world.player.active and near_checkpoint(world.player.global_position):
		return "F   КПП · Получить допуск" if not cleared else "F   КПП · Проверить допуск"
	if warned_for>0.0:
		return "Охрана аэропорта · покинь стоянку"
	return ""

func tick(delta: float,world: Node3D,occupied_plane: bool) -> void:
	if not can_process(): return
	var at: Vector3 = world.controlled_position()
	if occupied_plane or ((at-checkpoint)*PLANAR).length_squared()>88.0*88.0:
		warned_for = 0.0
		return
	var trespass = restricted(at) and not has_access(world)
	var responding = false
	for i in guards.size():
		var officer = guards[i]
		if officer.defeated: continue
		responding = true
		var target: Vector3 = at if trespass else guard_posts[i]
		var offset = (target-officer.global_position)*PLANAR
		var desired = offset.normalized() if offset.length_squared()>(3.2 if trespass else .43) else Vector3.ZERO
		officer.patrol_label.text = "СТОЙ · ДОПУСК" if trespass else "ОХРАНА"
		officer.walk(delta,desired)
	if not trespass or not responding or world.airport_wanted_level()>1 or world.player.health<=0:
		warned_for = 0.0
		return
	if warned_for<=0.0: world.show_notice("Охрана аэропорта · вход без допуска. Вернись к КПП")
	warned_for += delta
	if warned_for>=DETAIN_SECONDS:
		warned_for = 0.0
		var exit = checkpoint+Vector3(0,.10,2.05 if checkpoint.z>perimeter.get_center().y else -2.05)
		world.detain_at_airport(exit)
