extends "res://game_patrol.gd"

const HULL_SIZE = Vector3(3.0,2.45,5.92)
const WINDUP = 1.8
const BLAST_DAMAGE = 120
const BLAST_RADIUS = 3.1

var turret: Node3D
var gun: Node3D
var terrain_check_in := 0.0
var terrain_pursuit := false
var terrain_probe_in := 0.0
var terrain_heading := Vector3.FORWARD
var terrain_clearance := 0.0
var terrain_hull: BoxShape3D
var fire_delay = 2.6
var charging = 0.0
var ammunition_flash: AudioStreamPlayer3D
var impact_at = Vector3.ZERO
var impact_in = 0.0
var locked_target = Vector3.ZERO
var aim_random = RandomNumberGenerator.new()
var sight_in = 0.0
var cannon_clear = false
var combat_visible = false
var recovery_left = 0.0
var terrain_blocked_for = 0.0
var recoil_left = 0.0
var cannon_damage=BLAST_DAMAGE
var cannon_radius=BLAST_RADIUS
var cannon_reload=5.0
var cannon_windup=WINDUP
var cannon_spread=1.8
var cannon_spread_distance=.07
var cannon_shots=0

const Shell=preload("res://game_tank_shell.gd")
var impact_report=0
# Personal totals belong to the driver for this match, not to the replaced bot.
var blocked_hp=0
var cap_points=0.
var def_points=0.
var match_damage=0
var match_destroyed=0

func deal_armor_damage(target:Node3D,points:int)->int:
	if target.disabled or target==self:return 0
	var team_id=int(get_meta("tank_team",-1))
	if team_id>=0 and team_id==target.get_meta("tank_team",-1):return 0
	var credit=target.kit.capture_credit
	var hp_before=int(target.durability)
	target.apply_car_damage(points)
	var dealt=maxi(0,hp_before-target.durability)
	if team_id>=0 and dealt>0:
		match_damage+=dealt
		def_points+=credit*100.
		if target.disabled:match_destroyed+=1
	return dealt

var flights:Array[Dictionary]=[]
var view_range=0.
const Spec = preload("res://game_armor.gd")
var model_index=-1
var max_hp=Spec.HEALTH[0]
var tank_label=""
var shell_spread=0.0
var barrel_rest=0.0
var housing: Node3D
var shell_model: Node3D

const Equipment=preload("res://game_tank_kit.gd")
var kit:Node
const Wreck=preload("res://game_tank_wreck.gd")
var wreck:Node3D

func set_condition(value:int) -> void:
	if value<durability and kit!=null:kit.damaged()
	var was_working=not disabled
	durability=clampi(value,0,max_hp)
	disabled=durability==0
	# Only city vehicles use the damage-over-time fire mechanic.
	set_physics_process(not has_meta("tank_team") and Damage.on_fire(durability))
	if not disabled:damage.sync(durability,CRITICAL_DURABILITY,make_smoke)
	sync_wreck()
	if disabled and was_working:engine_stopped.emit()

func sync_wreck(explode:bool=true) -> void:
	if not disabled:
		if is_instance_valid(wreck):
			wreck.restore(self)
			wreck=null
		return
	speed=0.
	lateral_speed=0.
	velocity=Vector3.ZERO
	yaw_velocity=0.
	charging=0.
	recoil_left=0.
	cannon_clear=false
	if is_instance_valid(wreck) or shell_model==null:return
	gun.position.z=barrel_rest
	damage.sync(0,CRITICAL_DURABILITY,make_smoke,false)
	wreck=Wreck.new()
	wreck.install(self,explode)

func durability_limit() -> int:
	return max_hp

func configure(index:int) -> void:
	index=clampi(index,0,Spec.MODELS.size()-1)
	if model_index==index:return
	if kit!=null:kit.reset()
	var ratio=1. if model_index<0 else float(durability)/max_hp
	if is_instance_valid(wreck):
		wreck.restore(self)
		wreck=null
	if shell_model!=null:shell_model.free()
	model_index=index
	shell_model=load("res://assets/cars/"+Spec.MODELS[index]+".glb").instantiate()
	housing.add_child(shell_model)
	preload("res://game_tank_flags.gd").mount(shell_model,index)
	turret=shell_model.get_node("Turret")
	gun=turret.get_node("CannonElevation")
	barrel_rest=gun.position.z
	tank_label=Spec.LABELS[index]
	max_hp=Spec.HEALTH[index]
	view_range=Spec.VISION[index]
	top_speed=Spec.SPEED[index]
	pickup_rate=[6.,5.6,10.,6.4][index]
	steering_gain=[.91,.86,1.38,.98][index]
	durability=roundi(max_hp*ratio)
	cannon_reload=Spec.SECONDS[index]
	cannon_windup=.55 if index==Spec.SCOUT else WINDUP
	cannon_damage=Spec.POWER[index]
	shell_spread=Spec.DISPERSION[index]
	cannon_spread_distance=shell_spread if has_meta("tank_team") else shell_spread*4.0
	cannon_spread=0.0 if has_meta("tank_team") else 1.4

	if disabled:sync_wreck(false)

func muzzle() -> Vector3:
	return gun.to_global(Vector3(0,0,-Spec.MUZZLE[model_index]))

func assemble_tank(index:int=0) -> void:
	add_to_group("armoured_vehicles")
	aim_random.randomize()
	housing=Node3D.new()
	configure(index)
	prepare(housing)
	kit=Equipment.new()
	kit.install(self)
	var hull = BoxShape3D.new()
	hull.size = HULL_SIZE-Vector3.UP*.10
	for child in get_children():
		if child is CollisionShape3D:
			child.shape = hull
			child.position.y = hull.size.y*.5
			break
	half_extent = Vector2(HULL_SIZE.x,HULL_SIZE.z)*.5
	terrain_hull = BoxShape3D.new(); terrain_hull.size = HULL_SIZE-Vector3(.12,.22,.12)
	top_speed=Spec.SPEED[index]
	pickup_rate=[6.,5.6,10.,6.4][index]
	steering_gain=[.91,.86,1.38,.98][index]
	preload("res://game_tank_fx.gd").prepare()
	Wreck.prepare()
	ammunition_flash = AudioStreamPlayer3D.new()
	ammunition_flash.position = Vector3.UP*1.9
	ammunition_flash.pitch_scale = .48
	ammunition_flash.volume_db = -5.0
	ammunition_flash.unit_size = 18
	ammunition_flash.max_distance = 145
	add_child(ammunition_flash)

func _ready() -> void:
	engine_stopped.connect(stop_sirens)

func has_priority_siren() -> bool:
	return not disabled

func drive(delta: float,gas: float,turn: float,handbrake: bool,night: bool,_drift_enabled: bool=false,_boost: bool=false,_service_brake: float=0.0) -> void:
	if disabled:return
	speed_mode=1; lateral_speed=0; rear_slip=0
	if kit.immobile():
		gas=0.
		turn=0.
		handbrake=true
		speed=0.
		yaw_velocity=0.
	elif absf(gas)<.065 and not handbrake:
		# Base car already coasts at 2.4 m/s². A tracked vehicle also brakes on release.
		gas=0.
		speed=move_toward(speed,0.,delta*(12.6 if model_index==2 else 9.6))
	if _service_brake>.05:handbrake=true
	var world=get_tree().current_scene if is_inside_tree() else null
	if world!=null and world.get("active_car")==self and not disabled and not handbrake:
		rotation.y-=turn*delta*(1.28 if model_index==2 else .72)*(1-smoothstep(.4,2.0,absf(speed)))
	var ramming=absf(speed)>5. and has_meta("tank_team") and world!=null and (world.get("arcade_network")==null or world.arcade_network.authority())
	super.drive(delta,gas,turn,handbrake,night,false,false)
	if ramming:
		for i in get_slide_collision_count():
			var body=get_slide_collision(i).get_collider()
			if is_instance_valid(body) and body.has_method("break_cover"):body.break_cover()
	conform_to_ground(delta)

func conform_to_ground(_delta:float) -> void:pass

func cycle_speed_mode() -> void:
	speed_mode=1

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and preload("res://game_session.gd").command(event.physical_keycode)==KEY_SHIFT:
		var world=get_tree().current_scene
		if world!=null and world.get("active_car")==self: get_viewport().set_input_as_handled()

func receive_weapon_hit(_points: int,_direction: Vector3) -> void:
	# Untyped hits from ordinary NPC guns cannot bypass the armour.
	pass

func receive_typed_hit(points: int,direction: Vector3,kind: StringName) -> bool:
	if disabled or points<=0: return false
	if kind==&"sniper":
		# About 8% remains after the normal vehicle damage conversion.
		super.receive_weapon_hit(maxi(1,roundi(points*.12)),direction)
	elif kind==&"explosion":
		# Preserve the previous resistance to grenades / launcher splash.
		super.receive_weapon_hit(maxi(1,roundi(points*.31)),direction)
	else:
		return false
	return true

# Arena only. Aim at the lower glacis when the frontal armour would stop a
# standard hit. Use the same projectile speed and spread as the player.
func lead_point(body:CharacterBody3D) -> Vector3:
	var from=gun.global_position
	var gap=from.distance_to(body.position)
	var facing=-body.global_basis.z.dot(body.position.direction_to(from))
	var low=facing>.55 and Spec.PLATE[body.model_index][Spec.Zone.FRONT]>Spec.penetration(model_index,gap)*facing
	var point=body.shell_model.to_global(Vector3.UP*(.42 if low else .78))
	var along=(body.velocity*Vector3(1.,0.,1.)).limit_length(body.top_speed)
	var ahead=point+along*(Shell.flight_time(model_index,gap))
	var time=clampf(Shell.flight_time(model_index,from.distance_to(ahead)),0.,1.6)
	point+=along*time
	point.y-=(from.y-point.y)*minf(.22,2.65/maxf(1.,gap))
	point.y=maxf(point.y,from.y-gap*.19)
	return point-Vector3.UP*.68

func clear_to(point:Vector3,body:CollisionObject3D)->bool:
	var query=PhysicsRayQueryParameters3D.create(gun.global_position,point,Motion.WORLD|Motion.CAR,[get_rid()])
	var hit=get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit.collider==body or hit.collider.has_method("break_cover")

func engage(delta: float,target: Vector3,visible_target: bool,world: Node3D,target_body: CollisionObject3D=null) -> void:
	for i in range(flights.size()-1,-1,-1):
		if Shell.advance(flights[i],world,delta):
			flights.remove_at(i)
			impact_in=0.
	if disabled: return
	combat_visible = visible_target
	var duel=has_meta("tank_team") and is_instance_valid(target_body)
	if duel:
		target=lead_point(target_body)
		locked_target=target
	recoil_left = maxf(0,recoil_left-delta)
	gun.position.z = barrel_rest+preload("res://game_tank_fx.gd").kick(recoil_left)*.38
	sight_in -= delta
	if sight_in<=0:
		sight_in = .22
		var query = PhysicsRayQueryParameters3D.create(gun.global_position if duel else muzzle(),target+Vector3.UP*.68,Motion.WORLD|Motion.CAR,[get_rid()])
		var hit = get_world_3d().direct_space_state.intersect_ray(query)
		var active_car = world.get("active_car")
		cannon_clear = hit.is_empty() or (target_body==null and active_car!=null and hit.get("collider")==active_car) or (target_body!=null and hit.get("collider")==target_body)
		if not hit.is_empty() and hit.collider.has_method("break_cover"):cannon_clear=true
	if cannon_clear and Equipment.screened(get_tree(),gun.global_position,target+Vector3.UP*.68):cannon_clear=false
	advance_reload(delta)
	var offset = target-turret.global_position
	var range_limit=view_range if has_meta("tank_team") else 110.0
	var can_fire = visible_target and cannon_clear and offset.length_squared()<range_limit*range_limit and offset.length_squared()>(9. if duel else 64.)
	var aim_at = locked_target if charging>0 else target
	var direction = aim_at+Vector3.UP*.68-gun.global_position
	var aim = atan2(-direction.x,-direction.z)
	# Tracking is independent of reload time and the safe firing envelope.
	turret.global_rotation.y = rotate_toward(turret.global_rotation.y,aim,delta*1.4)
	gun.rotation.x = move_toward(gun.rotation.x,clampf(atan2(direction.y,Vector2(direction.x,direction.z).length()),-.20,.60),delta*.55)
	if not can_fire:
		charging = 0
	else:
		if charging<=0: locked_target = target
		elif charging<cannon_windup-.65: locked_target = locked_target.lerp(target,minf(1,delta*3.0))
		if fire_delay<=cannon_windup and absf(angle_difference(turret.global_rotation.y,aim))<.22:
			if charging==0:
				if world.get("arcade_mode")!="tank" or target_body==world.active_car:world.show_notice("Танк наводится · уйди с линии огня")
			charging += delta
			if charging>=cannon_windup and fire_delay<=0:
				if duel:
					if not clear_to(locked_target+Vector3.UP*.68,target_body):
						cannon_clear=false
						charging=0.
						return
					if direction.normalized().dot(-gun.global_basis.z)<.998:return
				fire_at(locked_target,world)
		elif fire_delay<=cannon_windup:
			charging = 0.0

func fire_at(target: Vector3,world: Node3D) -> void:
	cannon_shots+=1
	get_tree().call_group("ffc_civilian_crowds","frighten",global_position,100.0)
	var origin = muzzle()
	var aim = target+Vector3.UP*.68
	var spread = cannon_spread+origin.distance_to(target)*cannon_spread_distance
	var angle = aim_random.randf_range(0,TAU)
	var radius = sqrt(aim_random.randf())*spread
	if has_meta("tank_team"):
		var dir=origin.direction_to(aim)
		var right=dir.cross(Vector3.UP).normalized()
		aim+=(right*cos(angle)+right.cross(dir)*sin(angle))*radius
		aim=gun.global_position+gun.global_position.direction_to(aim)*480.
	else:
		aim+=Vector3(cos(angle),0,sin(angle))*radius
	var ray=Shell.trace(self,gun.global_position,aim)
	impact_at=ray.get("position",aim)
	flights.append(Shell.launch(self,gun.global_position,aim))
	world.weapons.make_pulse(origin,Color("ffbc79"),.28,.75,.26)
	if model_index!=Spec.LEOPARD:world.weapons.trail(origin,impact_at)
	preload("res://game_tank_fx.gd").fire(self)
	impact_in=Shell.flight_time(model_index,origin.distance_to(impact_at))
	after_shot()
	charging = 0.0
	recoil_left = .38

func follow_terrain(delta: float,target: Vector3,night: bool) -> void:
	var offset = (target-global_position)*Vector3(1,0,1)
	var arena=has_meta("tank_team")
	var stop_at=3. if arena else (22.0 if combat_visible and cannon_clear else 9.0)
	if disabled or kit.immobile() or offset.length()<stop_at:
		drive(delta,0,0,true,night); return
	if recovery_left>0:
		recovery_left -= delta
		drive(delta,-.45,.32*signf(sin(float(get_instance_id()))),false,night)
		return
	terrain_probe_in -= delta
	if terrain_probe_in<=0:
		terrain_probe_in = .28
		var desired = offset.normalized(); var best = -INF
		if not arena and not cannon_clear and offset.length()<70:
			# Move around cover to obtain a firing angle instead of waiting at a wall.
			desired = desired.rotated(Vector3.UP,.45 if get_instance_id()%2==0 else -.45)
		terrain_clearance = 0.0
		for degrees in [0,-30,30,-60,60,-90,90]:
			var heading: Vector3 = desired.rotated(Vector3.UP,deg_to_rad(degrees))
			var reach = clampf(absf(speed)*.7+5,6,11)
			var query = PhysicsShapeQueryParameters3D.new(); query.shape = terrain_hull
			query.transform = Transform3D(Basis.looking_at(heading),global_position+Vector3.UP*(HULL_SIZE.y*.5+(.66 if has_meta("tank_team") else .13)))
			query.motion = heading*reach
			if has_meta("tank_team"):query.motion.y=.24*reach; query.exclude = [get_rid()]
			query.collision_mask = Motion.WORLD|Motion.CAR|Motion.RESIDENT|Motion.PLAYER
			var cast = get_world_3d().direct_space_state.cast_motion(query)
			var clear: float = cast[0]*reach
			var step = global_position+heading*minf(clear,reach)
			var floor_ray = PhysicsRayQueryParameters3D.create(step+Vector3.UP*3.8,step-Vector3.UP*4.0,Motion.WORLD)
			var floor_hit = get_world_3d().direct_space_state.intersect_ray(floor_ray)
			if floor_hit.is_empty() or floor_hit.normal.y<.65: continue
			var score: float = clear+heading.dot(desired)*5+heading.dot(terrain_heading)*.8
			if score>best: best = score; terrain_heading = heading; terrain_clearance = clear
	var yaw = atan2(-terrain_heading.x,-terrain_heading.z)
	var difference = angle_difference(rotation.y,yaw)
	var turn_cap=delta*(1.5 if model_index==2 else .95)
	var next_yaw = rotation.y+clampf(difference,-turn_cap,turn_cap)
	var rotate_query = PhysicsShapeQueryParameters3D.new(); rotate_query.shape = terrain_hull
	rotate_query.transform = Transform3D(Basis(Vector3.UP,next_yaw),global_position+Vector3.UP*(HULL_SIZE.y*.5+(.66 if has_meta("tank_team") else .13)))
	rotate_query.exclude = [get_rid()]; rotate_query.collision_mask = Motion.WORLD|Motion.CAR
	if get_world_3d().direct_space_state.intersect_shape(rotate_query,1).is_empty(): rotation.y = next_yaw
	steering = 0; yaw_velocity = 0
	var desired_speed = minf(top_speed,sqrt(maxf(0,terrain_clearance-1.3)*(21. if model_index==2 else 13.)))
	terrain_blocked_for = terrain_blocked_for+delta if (terrain_clearance<1.6 and absf(speed)<.7) or (arena and terrain_blocked_for>1.6) else 0.0
	if terrain_blocked_for>1.6:
		# Reverse only onto a surface with a clear hull sweep, never off a ledge.
		var rear = global_position+global_basis.z*3.2
		var floor_hit = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(rear+Vector3.UP*2,rear-Vector3.UP*3,Motion.WORLD))
		var query = PhysicsShapeQueryParameters3D.new(); query.shape = terrain_hull
		query.transform = Transform3D(global_basis,global_position+Vector3.UP*(HULL_SIZE.y*.5+(.66 if has_meta("tank_team") else .13)))
		query.motion = global_basis.z*3.2; query.exclude = [get_rid()]; query.collision_mask = Motion.WORLD|Motion.CAR
		if not floor_hit.is_empty() and floor_hit.normal.y>.65 and get_world_3d().direct_space_state.cast_motion(query)[0]>.9: recovery_left = .85
		terrain_blocked_for = 0.0
	var gas = clampf((desired_speed-speed)*.4,0,1) if absf(difference)<.45 else 0.0
	drive(delta,gas,0,absf(difference)>.45 or speed>desired_speed+.5,night)


func advance_reload(dt:float):
	fire_delay=maxf(0.,fire_delay-dt)
	if fire_delay<.00001:
		fire_delay=0.
		if model_index==Spec.SCOUT and kit.clip==0:
			kit.clip=Spec.CLIP
			cannon_reload=Spec.SECONDS[model_index]

func after_shot():
	if model_index==Spec.SCOUT:
		kit.clip-=1
		cannon_reload=Spec.FULL_RELOAD if kit.clip==0 else Spec.SECONDS[model_index]
	fire_delay=cannon_reload

func capture_gun()->Dictionary:
	return {"model":model_index,"reload":fire_delay,"yaw":turret.global_rotation.y,"pitch":gun.rotation.x,
		"clip":kit.clip,"track_armed":kit.track_armed,"skill_cd":kit.skill_cd,"tracks_left":kit.tracks_left}

func restore_gun(state:Dictionary):
	if model_index==Spec.SCOUT:
		kit.clip=clampi(int(state.get("clip",Spec.CLIP)),0,Spec.CLIP)
		if kit.clip==0:cannon_reload=Spec.FULL_RELOAD
	if model_index==Spec.LEOPARD:
		kit.skill_cd=maxf(0.,float(state.get("skill_cd",0.)))
		kit.track_armed=bool(state.get("track_armed",false)) and kit.skill_cd<=0.
	kit.tracks_left=clampf(float(state.get("tracks_left",0.)),0.,4.)
	fire_delay=clampf(float(state.get("reload",0)),0,cannon_reload)
	turret.global_rotation.y=float(state.get("yaw",0)); gun.rotation.x=clampf(float(state.get("pitch",0)),-.2,.65)
