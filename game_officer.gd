extends "res://game_npc.gd"

signal shot_fired(unit: CharacterBody3D, origin: Vector3, aim_point: Vector3)

const AIM_TIME = .90
const SHOT_GAP = 3.15
var ready_in = 1.1
var aim_time = 0.0
var tracked_point: Vector3
var sidearm: Node3D
var muzzle: Node3D
var sound: AudioStreamPlayer3D
var rank = 1
var seat_index = 0
var riding_car: CharacterBody3D
var weapon_slot = 1
var damage = 10
var vehicle_damage = 9
var attack_range = 32.0
var aim_window = AIM_TIME
var cooldown = SHOT_GAP
var armor = 0
var vest: MeshInstance3D
var search_anchor = Vector3.INF
var incoming_kind: StringName=&"bullet"

func set_rank(level: int, seat: int) -> int:
	seat_index = seat
	var had_armor = rank==5
	rank = level
	weapon_slot = 1
	damage = 10
	vehicle_damage = 9
	attack_range = 32.0
	aim_window = AIM_TIME - (level-1)*.035
	cooldown = SHOT_GAP - (level-1)*.10
	if level==4:
		weapon_slot = 4 if seat==0 else 3
		damage = 15 if seat==0 else 12
		vehicle_damage = 10
		attack_range = 25.0 if seat==0 else 36.0
		cooldown = 3.0 if seat==0 else 2.38
	elif level==5:
		weapon_slot = 5
		damage = 15
		vehicle_damage = 12
		attack_range = 43.0
		cooldown = 2.42 + seat*.12
		if not had_armor:
			armor = 36
			add_vest()
	damage=int(load("res://game_weapons.gd").ITEMS[weapon_slot].points)
	return weapon_slot

func add_vest() -> void:
	if avatar.has_meta("imported_character"): return
	vest = MeshInstance3D.new()
	var box = BoxMesh.new()
	box.size = Vector3(.404,.306,.31)
	vest.mesh = box
	vest.material_override = Avatar.finish_for(Color("252c34"))
	vest.position.y = 1.19
	vest.visibility_range_end = 86
	avatar.add_child(vest)

func equip(visual: Node3D, report: AudioStream, style: int) -> void:
	if visual==null: return
	if avatar.has_method("set_weapon_kind"): avatar.set_weapon_kind(weapon_slot)
	if sidearm==null:
		ready_in += (style%4)*.21
		sidearm = Node3D.new()
		add_child(sidearm)
		sound = AudioStreamPlayer3D.new()
		sound.stream = report
		sound.volume_db = -16
		sound.unit_size = 14
		sound.max_distance = 86
		add_child(sound)
	else:
		for old in sidearm.get_children():
			old.hide()
			old.queue_free()
	sidearm.add_child(visual)
	visual.show()
	muzzle = visual.find_child("Muzzle",true,false) as Node3D
	sound.pitch_scale = .78 if weapon_slot==4 else (1.26 if weapon_slot==3 else 1.0)
	lower_weapon()

func board(car: CharacterBody3D) -> void:
	riding_car = car
	hide()
	collision_layer = 0
	collision_mask = 0
	lower_weapon()

func leave_vehicle(point: Vector3) -> void:
	riding_car = null
	global_position = point
	velocity = Vector3.ZERO
	show()
	collision_layer = Motion.RESIDENT
	collision_mask = Motion.WORLD | Motion.PLAYER | Motion.RESIDENT | Motion.CAR
	ready_in = maxf(ready_in,.32+seat_index*.30)
	lower_weapon()

func window_position(target: Vector3) -> Vector3:
	var side = riding_car.global_basis.x
	if (target-riding_car.global_position).dot(side)<0: side = -side
	return riding_car.global_position+side*.93+Vector3.UP*1.23-riding_car.global_basis.z*.18

func aim_and_fire(delta: float, point: Vector3, permitted: bool, permit_round: bool = true) -> bool:
	ready_in = maxf(0,ready_in-delta)
	if not permitted or defeated or dazed>0 or ready_in>0 or sidearm==null:
		lower_weapon()
		return false
	if aim_time<=0:
		tracked_point = point
		patrol_label.text = "ПРИЦЕЛ"
		patrol_label.modulate = Color("ffc88c")
	elif aim_time<aim_window-.18 or not permit_round:
		tracked_point = tracked_point.lerp(point,minf(1,delta*8.5))
	var origin: Vector3
	if riding_car!=null:
		origin = window_position(tracked_point)
	else:
		var direction = (tracked_point-(global_position+Vector3.UP*1.35)).normalized()
		walk(delta,Vector3.ZERO)
		facing = atan2(direction.x,direction.z)
		avatar.rotation.y = facing
		avatar.hold_weapon(asin(clampf(direction.y,-1,1)),true,0)
		sidearm.global_position = avatar.right_hand.global_position
		if sidearm.global_position.distance_squared_to(tracked_point)>.05:
			sidearm.look_at(tracked_point)
		sidearm.show()
		origin = muzzle.global_position if muzzle!=null else sidearm.global_position
	aim_time += delta
	if aim_time>=aim_window and permit_round:
		get_tree().call_group("ffc_civilian_crowds","frighten",origin,72.0)
		sound.global_position = origin
		sound.play()
		shot_fired.emit(self,origin,tracked_point)
		ready_in = cooldown
		lower_weapon()
	return true

func lower_weapon() -> void:
	aim_time = 0
	if sidearm!=null: sidearm.hide()
	if patrol_label!=null and not defeated:
		patrol_label.text = "POLICE"
		patrol_label.modulate = Color("9fd9ff")

func receive_weapon_hit(points: int, direction: Vector3) -> void:
	if defeated: return
	set_meta("police_attack_count",int(get_meta("police_attack_count",0))+1);set_meta("police_attack_kind",incoming_kind)
	var absorbed = mini(armor,roundi(points*.48))
	armor -= absorbed
	if vest!=null: vest.visible = armor>0
	super.receive_weapon_hit(maxi(0,points-absorbed),direction)
	lower_weapon()

func receive_headshot(points: int,direction: Vector3) -> void:
	set_meta("police_attack_count",int(get_meta("police_attack_count",0))+1);set_meta("police_attack_kind",&"bullet")
	super.receive_weapon_hit(points,direction)
	lower_weapon()

func receive_typed_hit(points: int,direction: Vector3,kind: StringName) -> bool:
	incoming_kind=kind;var accepted=super.receive_typed_hit(points,direction,kind);incoming_kind=&"bullet";return accepted
