extends Node
## Same loadouts for drivers and AI. Decisions, hits and timers run on the host.
const Shell=preload("res://game_tank_shell.gd")
const Motion=preload("res://game_motion.gd")
const Visual=preload("res://game_tank_kit_fx.gd")
const SECONDARY=Shell.Armor.SECONDARY
const ABILITY=Shell.Armor.ABILITY
const RELOAD=[10.,4.,12.,1.]
const SKILL_CD=[21.,21.,25.,18.]
const LOCK_TIME=3.
const REPAIR_TIME=4.
const REPAIR_PER_SECOND=14
const MAG=16
const MINES_LIFE=22.
const RANGE=[225.,115.,68.,190.]

var tank:CharacterBody3D
var fx=Visual.new()
var cooldown=0.
var skill_cd=0.
const KEEP_LOCK=3.
var lock_left=0.
var lock=0.
var tracked:Node3D
var repair=0.
var interrupted=0.
var clip=Shell.Armor.CLIP
var tracks_left=0.
var track_armed=false
var rounds=MAG
var burst=0.
var next_shot=0.
var smoke=0.
var smoke_at=Vector3.ZERO
var field=0.
var mines:Array[Vector3]=[]
var rocket_left=0.
var rocket_at=Vector3.ZERO
var rocket_dir=Vector3.ZERO
var homing:Node3D
var hook_left=0.
var hooked:CharacterBody3D
var pulled=0.
var bot_target:Node3D
var bot=false
var input_grace=0.
var mine_check=0.
var sweep=0.
var brain=0.
var want_alt=false
var want_skill=false
var holding=false
var driver:Node3D

func install(vehicle):
	tank=vehicle
	name="TankEquipment"
	tank.add_child(self)
	fx.kit=self
	brain=fmod(get_instance_id()%31*.025,.62)

func _exit_tree():
	fx.clear()
	fx.kit=null

func immobile()->bool:
	return repair>0. or pulled>0. or tracks_left>0.

func disable_tracks():
	tracks_left=4.
	tank.speed=0.
	tank.velocity=Vector3.ZERO
	tank.yaw_velocity=0.

func consume_track_shot()->bool:
	if tank.model_index!=Shell.Armor.LEOPARD or not track_armed:return false
	track_armed=false
	skill_cd=SKILL_CD[tank.model_index]
	return true

func reset():
	clip=Shell.Armor.CLIP
	track_armed=false
	tracks_left=0.
	capture_credit=0.
	input_grace=0.
	holding=false
	want_alt=false
	want_skill=false
	pulled=0.
	interrupted=0.
	hooked=null
	homing=null
	sweep=0.
	mine_check=0.
	drop_lock()
	cooldown=0.
	skill_cd=0.
	repair=0.
	rounds=MAG
	burst=0.
	next_shot=0.
	rocket_left=0.
	hook_left=0.
	field=0.
	mines.clear()
	smoke=0.
	if is_in_group("tank_smoke"):remove_from_group("tank_smoke")
	fx.clear()

# Keep deployed equipment and recharge times when a LAN seat changes hands.
func take_over(previous:Node):
	for key in ["clip","track_armed","tracks_left","capture_credit","cooldown","skill_cd","repair","interrupted","rounds","next_shot","pulled",
		"smoke","smoke_at","field","hook_left","hooked","rocket_at","rocket_dir","rocket_left","homing"]:
		set(key,previous.get(key))
	mines.assign(previous.mines)
	if smoke>0. and not is_in_group("tank_smoke"):add_to_group("tank_smoke")
	tank.cannon_reload=previous.tank.cannon_reload
	previous.reset()
	previous.set_physics_process(false)

var capture_credit=0.
func damaged():
	capture_credit=0.
	if repair>0.:
		repair=0.
		interrupted=1.65

func drop_lock():
	tracked=null
	lock=0.
	lock_left=0.

func human(player,aux:bool,skill:bool,held:bool):
	driver=player
	bot=false
	input_grace=.16 # LAN input can span multiple physics steps.
	want_alt=want_alt or aux
	want_skill=want_skill or skill
	holding=held

func ai(target):
	bot=true
	bot_target=target

func hostile(other)->bool:
	if not is_instance_valid(other) or other==tank or not other.has_method("assemble_tank") or other.disabled:return false
	if tank.has_meta("tank_team"):return other.get_meta("tank_team",-1)!=tank.get_meta("tank_team")
	return not tank.get_meta("soldier_enemy",false) or not other.get_meta("soldier_enemy",false)

static func screened(tree:SceneTree,a:Vector3,b:Vector3)->bool:
	if not tree.has_group("tank_smoke"):return false
	for cloud in tree.get_nodes_in_group("tank_smoke"):
		if cloud.smoke>0. and Geometry3D.get_closest_point_to_segment(cloud.smoke_at,a,b).distance_squared_to(cloud.smoke_at)<32.:
			return true
	return false

func sight_line()->Dictionary:
	var start=tank.gun.global_position
	var end=start-tank.gun.global_basis.z*RANGE[tank.model_index]
	return Shell.trace(tank,start,end,driver if is_instance_valid(driver) else null)

func acquire()->Node3D:
	var hit=sight_line()
	var other=hit.get("collider")
	if not hit.has("zone") or not hostile(other):return null
	if bot and (not is_instance_valid(bot_target) or other!=bot_target):return null
	if screened(get_tree(),tank.gun.global_position,hit.position):return null
	return other

func assisted_target(grapple=false)->Node3D:
	var direct=acquire()
	if direct!=null:return direct
	var origin=tank.gun.global_position
	var best:Node3D=null
	var best_dot=-1.
	for other in get_tree().get_nodes_in_group("armoured_vehicles"):
		if not hostile(other) or not other.is_visible_in_tree():continue
		if bot and other!=bot_target:continue
		var at=other.shell_model.to_global(Vector3.UP*.87)
		if origin.distance_squared_to(at)>RANGE[tank.model_index]*RANGE[tank.model_index]:continue
		var dot=-tank.gun.global_basis.z.dot(origin.direction_to(at))
		# Acquire within 3 degrees, retain the same target out to 7 degrees.
		if dot<(.994522 if grapple else (.992546 if other==tracked else .998630)):continue
		if screened(get_tree(),origin,at):continue
		var ray=PhysicsRayQueryParameters3D.create(origin,at,Motion.WORLD|Motion.CAR,[tank.get_rid()])
		var hit=tank.get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty() and hit.collider!=other:continue
		if other==tracked:return other
		if dot>best_dot:
			best_dot=dot
			best=other
	return best

func still_visible()->bool:
	if not hostile(tracked) or not tracked.is_visible_in_tree():return false
	var start=tank.gun.global_position
	var at=tracked.shell_model.to_global(Vector3.UP*.87)
	if start.distance_squared_to(at)>RANGE[0]*RANGE[0] or screened(get_tree(),start,at):return false
	var ray=PhysicsRayQueryParameters3D.create(start,at,Motion.WORLD|Motion.CAR,[tank.get_rid()])
	var hit=tank.get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.is_empty() or hit.collider==tracked

func track(dt:float):
	if lock_left>0.:
		lock_left=maxf(0.,lock_left-dt)
		if lock_left<=0.:
			drop_lock()
			sweep=0.
	sweep-=dt
	if sweep<=0. or want_alt:
		sweep=.065
		var now=assisted_target()
		if now==tracked:lock_left=0.
		elif lock>=LOCK_TIME and still_visible():
			if lock_left<=0.:lock_left=KEEP_LOCK
			return
		if not is_instance_valid(tracked) or now!=tracked:
			drop_lock()
			tracked=now
	if is_instance_valid(tracked) and not tracked.disabled:
		lock=minf(LOCK_TIME,lock+dt)
	else:drop_lock()

func decide(dt:float):
	brain-=dt
	if brain>0.:return
	brain=.37
	var damaged_hull=tank.durability<.58*tank.max_hp
	var contact=is_instance_valid(bot_target) and not bot_target.disabled
	var distance=tank.global_position.distance_to(bot_target.global_position) if contact else INF
	match tank.model_index:
		0:
			want_alt=lock>=LOCK_TIME
			want_skill=contact and damaged_hull and tank.fire_delay>1.8 and lock<.8
		1:
			want_alt=contact and distance<102. and tank.cannon_clear and acquire()!=null
			want_skill=damaged_hull and (not contact or not tank.cannon_clear or distance>48.)
		2:
			want_alt=contact and distance>19. and distance<64. and tank.cannon_clear
			want_skill=contact and distance<54.
		3:
			want_skill=contact and tank.cannon_clear and not track_armed

# Count completed seconds even when one physics step crosses several ticks.
func advance_repair(delta: float) -> void:
	var seconds_before := ceili(repair)
	repair = maxf(0.0, repair - delta)
	var nearest_second := roundf(repair)
	if is_equal_approx(repair, nearest_second):
		repair = nearest_second

	var ticks := seconds_before - ceili(repair)
	if ticks == 0:
		return

	var restored_hp := ticks * REPAIR_PER_SECOND
	tank.set_condition(mini(tank.durability + restored_hp, tank.max_hp))
	if tank.durability >= tank.max_hp:
		repair = 0.0

func _physics_process(dt:float):
	var world=get_tree().current_scene
	if not is_instance_valid(world):return
	var net=world.get("arcade_network")
	if net!=null and not net.authority():return
	if world.get("finished")==true:return
	cooldown=maxf(0.,cooldown-dt)
	skill_cd=maxf(0.,skill_cd-dt)
	pulled=maxf(0.,pulled-dt)
	tracks_left=maxf(0.,tracks_left-dt)
	interrupted=maxf(0.,interrupted-dt)
	next_shot=maxf(0.,next_shot-dt)
	if smoke>0.:
		smoke=maxf(0.,smoke-dt)
		if smoke==0.:remove_from_group("tank_smoke")
	if field>0.:check_field(world,dt)
	if rocket_left>0.:fly(world,dt)
	if tank.disabled:
		hook_left=0.
		repair=0.
		burst=0.
		drop_lock()
	else:
		if hook_left>0.:pull(dt)
		if repair > 0.0:
			advance_repair(dt)
		if bot or input_grace>0.:
			if tank.model_index==0:track(dt)
			if bot:decide(dt)
			if want_skill and skill_cd<=0.:activate_skill()
			if cooldown<=0. and (want_alt or (holding and tank.model_index==1)):activate_secondary(world)
		elif lock>0.:drop_lock()
		if burst>0.:
			burst=maxf(0.,burst-dt)
			if next_shot<=0. and cooldown<=0. and tank.model_index==1:machine_gun(world)
	want_alt=false
	want_skill=false
	input_grace=maxf(0.,input_grace-dt)
	if input_grace<=0.:holding=false
	fx.sync()

func activate_secondary(world):
	if tank.model_index==Shell.Armor.LEOPARD:return
	match tank.model_index:
		0:
			if lock<LOCK_TIME or not is_instance_valid(tracked) or tracked.disabled:return
			homing=tracked
			rocket_at=tank.gun.global_position
			rocket_dir=-tank.gun.global_basis.z
			rocket_left=3.4
			drop_lock()
			fx.sound(1.52,-8.)
			world.weapons.make_pulse(tank.muzzle(),Color("ffaf55"),.23,.5,.24)
		1:
			burst=.48 if bot else .21
			return
		2:
			var target=assisted_target(true)
			if target==null or target.global_position.distance_to(tank.global_position)<8.:return
			hooked=target
			hook_left=5.
			fx.sound(2.5,-13.)
	cooldown=RELOAD[tank.model_index]

func activate_skill():
	match tank.model_index:
		0:
			var forward=-tank.turret.global_basis.z
			smoke_at=tank.global_position+Vector3.UP*2.2+forward*8.
			smoke=7.
			if not is_in_group("tank_smoke"):add_to_group("tank_smoke")
		1:
			if tank.durability>=tank.max_hp:return
			repair=REPAIR_TIME
			interrupted=0.
			tank.speed=0.
			tank.velocity=Vector3.ZERO
			tank.yaw_velocity=0.
		2:
			mines.clear()
			var facing=tank.turret.global_basis.orthonormalized()
			var front=tank.global_position-facing.z*7.
			for i in [-1,0,1]:
				var at=front+facing.x*float(i)*4.6
				var q=PhysicsRayQueryParameters3D.create(at+Vector3.UP*1.45,at-Vector3.UP*3.,Motion.WORLD)
				var hit=tank.get_world_3d().direct_space_state.intersect_ray(q)
				if not hit.is_empty() and hit.normal.y>.78 and absf(hit.position.y-at.y)<1.4:
					mines.append(hit.position+Vector3.UP*.08)
			if mines.is_empty():return
			field=MINES_LIFE
		3:
			track_armed=true
			return
	skill_cd=SKILL_CD[tank.model_index]

func machine_gun(world):
	next_shot=.115
	rounds-=1
	if rounds<=0:
		burst=0.
		cooldown=RELOAD[1]
		rounds=MAG
	var hit=sight_line()
	var at=hit.get("position",tank.muzzle()-tank.gun.global_basis.z*RANGE[1])
	world.weapons.trail(tank.muzzle(),at)
	world.weapons.make_pulse(tank.muzzle(),Color("ffd677"),.095,.22,.08)
	if rounds%2==0:fx.sound(3.9,-16.)
	if hit.has("zone") and hostile(hit.collider):
		var result=Shell.evaluate(hit,-tank.gun.global_basis.z,1)
		if not result.bounce and result.resistance<=84:tank.deal_armor_damage(hit.collider,3)
		else:hit.collider.blocked_hp+=3
		world.weapons.make_pulse(at,Color("ffe0a2"),.08,.18,.12)
	elif hit.get("collider")!=null and hit.collider.has_method("break_cover"):
		hit.collider.break_cover()

func fly(world,dt:float):
	rocket_left=maxf(0.,rocket_left-dt)
	if is_instance_valid(homing) and not homing.disabled:
		var goal=homing.shell_model.to_global(Vector3.UP*.87)
		if screened(get_tree(),rocket_at,goal):homing=null
		else:rocket_dir=rocket_dir.slerp(rocket_at.direction_to(goal),minf(1.,dt*12.)).normalized()
	var next=rocket_at+rocket_dir*dt*89.
	var hit=Shell.trace(tank,rocket_at,next,driver if is_instance_valid(driver) else null)
	if not hit.is_empty():
		rocket_left=0.
		if hit.has("zone") and hostile(hit.collider):
			var result=Shell.evaluate(hit,rocket_dir,0)
			if not result.bounce and result.resistance<=158:tank.deal_armor_damage(hit.collider,72)
			else:hit.collider.blocked_hp+=72
		elif hit.collider.has_method("break_cover"):hit.collider.break_cover()
		fx.blast(world,hit.position)
	rocket_at=hit.get("position",next)

func pull(dt:float):
	if not hostile(hooked):
		hook_left=0.
		return
	var line=tank.global_position-hooked.global_position
	line.y=0.
	var distance=line.length()
	if distance<7.6 or distance>75. or not tank.clear_to(hooked.global_position+Vector3.UP,hooked):
		hook_left=0.
		return
	hook_left=maxf(0.,hook_left-dt)
	hooked.kit.pulled=.17
	hooked.speed=0.
	var rate=lerpf(4.,16.,smoothstep(7.5,20.,distance))*smoothstep(0.,.24,5.-hook_left)
	var motion=line.normalized()*minf(rate*dt,distance-7.5)
	if hooked.is_on_floor():motion=motion.slide(hooked.get_floor_normal())
	var collision=hooked.move_and_collide(motion)
	if collision!=null:
		if collision.get_normal().y<.7:hook_left=0.
		else:hooked.move_and_collide(collision.get_remainder().slide(collision.get_normal()))

func check_field(world,dt:float):
	field=maxf(0.,field-dt)
	if field<=0.:
		mines.clear()
		return
	if field>MINES_LIFE-1.:return
	mine_check-=dt
	if mine_check>0.:return
	mine_check=.066
	for other in get_tree().get_nodes_in_group("armoured_vehicles"):
		if not hostile(other) or not other.is_visible_in_tree():continue
		for i in range(mines.size()-1,-1,-1):
			var pos=mines[i]
			if pos.distance_squared_to(other.global_position)>6.25:continue
			if not tank.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(pos+Vector3.UP*.18,other.global_position+Vector3.UP*.82,Motion.WORLD)).is_empty():continue
			mines.remove_at(i)
			tank.deal_armor_damage(other,94)
			fx.blast(world,pos)
			if mines.is_empty():field=0.
			break

# Fixed 31 bytes per vehicle. Coordinates are local to the 320 m arena.
const STATE_BYTES=40
func write_state(s:StreamPeerBuffer,units:Array):
	s.put_u8(ceili(cooldown*10.))
	s.put_u16(ceili(skill_cd*10.))
	s.put_u8(180+ceili(lock_left*10.) if lock_left>0. else mini(180,floori(lock*60.)))
	s.put_u8(ceili(repair*30.))
	s.put_u8(rounds | (clip<<5))
	s.put_u8(ceili(smoke*10.))
	s.put_u8(int(pulled>0.) | (int(track_armed)<<1) | (ceili(tracks_left*10.)<<2))
	s.put_u8(ceili(interrupted*10.))
	s.put_u8(ceili(field*10.))
	s.put_u8(mines.size())
	s.put_u8(1+units.find(hooked) if hook_left>0. and is_instance_valid(hooked) else 0)
	s.put_u8(ceili(rocket_left*10.))
	s.put_u16(mini(65535,tank.match_damage))
	s.put_u8(tank.match_destroyed)
	for v in [tank.blocked_hp,tank.cap_points,tank.def_points]:s.put_u16(mini(65535,roundi(v)))
	for i in 3:
		var v=Vector3.ZERO
		if i<mines.size():v=mines[i]
		elif i==0 and smoke>0.:v=smoke_at
		elif i==1 and rocket_left>0.:v=rocket_at
		for axis in 3:s.put_16(clampi(roundi(v[axis]*50.),-32768,32767))

func read_state(s:StreamPeerBuffer,units:Array,world:Node3D):
	cooldown=s.get_u8()*.1
	skill_cd=s.get_u16()*.1
	var encoded=s.get_u8()
	lock=minf(encoded/60.,LOCK_TIME)
	lock_left=maxi(0,encoded-180)*.1
	repair=s.get_u8()/30.
	var ammo=s.get_u8()
	rounds=ammo&31
	clip=ammo>>5
	if tank.model_index==Shell.Armor.SCOUT:
		tank.cannon_reload=Shell.Armor.FULL_RELOAD if clip==0 else Shell.Armor.SECONDS[tank.model_index]
	smoke=s.get_u8()*.1
	var mobility=s.get_u8()
	pulled=(mobility&1)*.17
	track_armed=bool(mobility&2)
	tracks_left=(mobility>>2)*.1
	interrupted=s.get_u8()*.1
	field=s.get_u8()*.1
	var count=s.get_u8()
	var id=s.get_u8()-1
	hooked=units[id] if id>=0 and id<units.size() else null
	hook_left=.15 if is_instance_valid(hooked) else 0.
	var previous=rocket_left
	rocket_left=s.get_u8()*.1
	tank.match_damage=s.get_u16()
	tank.match_destroyed=s.get_u8()
	tank.blocked_hp=s.get_u16()
	tank.cap_points=s.get_u16()
	tank.def_points=s.get_u16()
	if previous>0. and rocket_left==0.:fx.blast(world,rocket_at)
	var updated:Array[Vector3]=[]
	for i in 3:
		var v=Vector3(s.get_16(),s.get_16(),s.get_16())*.02
		if i<count:updated.append(v)
		elif i==0 and smoke>0.:smoke_at=v
		elif i==1 and rocket_left>0.:
			rocket_dir=rocket_at.direction_to(v) if previous>0. else -tank.gun.global_basis.z
			rocket_at=v
	if field>0.:
		for old in mines:
			if not updated.has(old):fx.blast(world,old)
	mines=updated
	if smoke>0. and not is_in_group("tank_smoke"):add_to_group("tank_smoke")
	elif smoke<=0. and is_in_group("tank_smoke"):remove_from_group("tank_smoke")
	fx.sync()
