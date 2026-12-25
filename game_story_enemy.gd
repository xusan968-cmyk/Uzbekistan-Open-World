extends "res://game_officer.gd"

var world: Node3D
var last_hit_sniper = false
var sight_in = 0.0
var sight_clear = false

func create(game: Node3D,index: int,long_range: bool) -> void:
	world = game
	assemble(Color("514951"),Color("b38a70"),false,12+index,false)
	health = 100
	weapon_slot = 5 if long_range else 1
	damage = game.weapons.ITEMS[weapon_slot].points
	vehicle_damage = 9
	attack_range = 136 if long_range else 54
	aim_window = 1.1
	cooldown = 3.7+index*.3
	ready_in = 2.6+index*.8
	patrol_label = Label3D.new()
	patrol_label.text = "НАПАДАЮЩИЙ"
	patrol_label.position.y = 2.0
	patrol_label.font_size = 24
	patrol_label.pixel_size = .005
	patrol_label.modulate = Color("ed9b87")
	patrol_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	patrol_label.visibility_range_end = 45
	add_child(patrol_label)
	for part in avatar.find_children("*","MeshInstance3D",true,false): part.visibility_range_end = 190
	equip(world.weapons.copy_equipment(weapon_slot),world.weapons.shot_sound.stream,index)
	shot_fired.connect(fire)

func combat(delta: float,target: Node3D) -> void:
	if defeated: return
	var point: Vector3 = target.global_position+Vector3.UP*1.18
	sight_in -= delta
	if sight_in<=0:
		sight_in = .12
		sight_clear = world.ray(position+Vector3.UP*1.5,point).is_empty()
	var visible_target = position.distance_squared_to(point)<attack_range*attack_range and sight_clear
	if not aim_and_fire(delta,point,visible_target): walk(delta,Vector3.ZERO)

func lower_weapon() -> void:
	super.lower_weapon()
	if patrol_label!=null and not defeated:
		patrol_label.text = "НАПАДАЮЩИЙ"
		patrol_label.modulate = Color("ed9b87")

func fire(_unit: CharacterBody3D,origin: Vector3,aim: Vector3) -> void:
	var direction = (aim-origin).normalized()
	var query = PhysicsRayQueryParameters3D.create(origin,aim+direction*.5,Motion.WORLD|Motion.PLAYER|Motion.RESIDENT|Motion.CAR,[get_rid()])
	var hit = get_world_3d().direct_space_state.intersect_ray(query)
	world.weapons.trail(origin,hit.get("position",aim))
	world.weapons.make_pulse(origin,Color("ffd39a"),.07,.16,.12)
	if hit.is_empty(): return
	if hit.collider==world.get("active_car"):
		hit.collider.apply_car_damage(vehicle_damage)
	elif hit.collider==world.player or hit.collider.get_meta("story_witness",false):
		hit.collider.receive_weapon_hit(damage,direction)

func receive_weapon_hit(points: int,direction: Vector3) -> void:
	var before = avatar.transform
	var was_down = defeated
	last_hit_sniper = world.weapons.selected==world.weapons.SNIPER_SLOT and world.controlled_position().distance_squared_to(position)>45.0*45.0
	super.receive_weapon_hit(points,direction)
	if defeated and not was_down: animate_fall(before)

func receive_headshot(points: int,direction: Vector3) -> void:
	var before = avatar.transform
	var was_down = defeated
	last_hit_sniper = world.weapons.selected==world.weapons.SNIPER_SLOT and world.controlled_position().distance_squared_to(position)>45.0*45.0
	super.receive_headshot(points,direction)
	if defeated and not was_down: animate_fall(before)

func animate_fall(before: Transform3D) -> void:
	if avatar.has_method("start_death"): avatar.start_death(); return
	avatar.transform = before
	var fall = create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_property(avatar,"rotation:x",-PI*.5,.43)
	fall.tween_property(avatar,"position:y",.27,.43)

func create_avatar() -> Node3D:
	return super.create_avatar()
