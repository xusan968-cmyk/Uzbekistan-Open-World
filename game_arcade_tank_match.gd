extends Node
var world: Node3D
var team_size=3
var alive=[0,0]
var think: Dictionary={}
var targets: Dictionary={}
func install(game: Node3D) -> void:
	world=game
	tactics.build(world)
	build_bases()
	team_size=int(get_tree().get_meta("ffc_tank_team_size",3));team_size=team_size if team_size in [1,3,5] else 3
	world.round_number=team_size
	var lan=get_node("/root/FfcLan")
	world.local_team=1 if lan.is_arcade() and get_tree().get_meta("tank_side",-1)==1 else 0
	world.active_car.team=world.local_team
	world.yaw=PI if world.local_team==1 else 0.
	world.active_car.rotation.y=world.yaw
	alive=[team_size,team_size]
	world.active_car.position=spawn_at(world.local_team,0)
	for side in 2:
		for slot in range(1 if side==world.local_team else 0,team_size):spawn(side,slot)
func team_of(actor: Node3D) -> int:
	if actor==world.player:return world.local_team
	return int(actor.get_meta("tank_team",actor.get("team") if actor.get("team")!=null else -1))
func spawn_at(team: int,slot: int) -> Vector3:
	return Vector3((1 if team==0 else -1)*(slot-(team_size-1)*.5)*19,.12,119 if team==0 else -119)
func spawn(team: int,slot: int) -> Node3D:
	var tank=world.spawn_tank(team,slot);tank.position=spawn_at(team,slot);tank.rotation.y=0 if team==0 else PI;return tank
func roster() -> Array:
	var units: Array=[world.active_car];units.append_array(world.tanks)
	if world.arcade_network!=null:
		for peer in world.arcade_network.lan.remote.values():
			if is_instance_valid(peer.vehicle):units.append(peer.vehicle)
	return units
func replace_bot(peer: Node3D,preferred:int=-1) -> void:
	# Humans take an existing slot, including its health: joining never creates a free tank.
	var free=[0,0]
	for bot in world.tanks:free[team_of(bot)]+=1
	peer.team=preferred if preferred in [0,1] and free[preferred]>0 else (1 if free[1]>free[0] else 0)
	for bot in world.tanks:
		if team_of(bot)!=peer.team:continue
		peer.vehicle.global_transform=bot.global_transform;peer.vehicle.configure(bot.model_index);peer.vehicle.fire_delay=bot.fire_delay;peer.vehicle.durability=bot.durability;peer.vehicle.disabled=bot.disabled;peer.vehicle.sync_wreck(false)
		peer.vehicle.kit.take_over(bot.kit)
		peer.vehicle.team=peer.team;peer.vehicle.set_meta("tank_team",peer.team)
		tactics.orders.erase(bot.get_instance_id())
		world.tanks.erase(bot);targets.erase(bot.get_instance_id());think.erase(bot.get_instance_id());bot.queue_free();return
func restore_bot(peer: Node3D) -> void:
	if not is_instance_valid(peer.vehicle):return
	var bot=world.spawn_tank(peer.team,0);bot.global_transform=peer.vehicle.global_transform;bot.configure(peer.vehicle.model_index);bot.fire_delay=peer.vehicle.fire_delay;bot.durability=peer.vehicle.durability;bot.disabled=peer.vehicle.disabled;bot.sync_wreck(false)
	bot.kit.take_over(peer.vehicle.kit)
# Stagger observers over 0.3 s. A team sees a target only while a living observer has sight.
var observations={}
var scan_in={}


func known(actor:Node3D,side:int)->bool:
	return team_of(actor)==side or actor.get_meta("spotted",false)

func scan(delta:float,units:Array):
	var space=world.get_world_3d().direct_space_state
	var seen={} # Team-wide sight, refreshed only for living observers.
	for idx in units.size():
		var scout=units[idx]
		if not is_instance_valid(scout) or scout.disabled:continue
		var key=scout.get_instance_id()
		scan_in[key]=float(scan_in.get(key,(idx%team_size)*.04))-delta
		if scan_in[key]<=0:
			scan_in[key]=.3
			var contact=[]
			var eye=scout.turret.global_position+Vector3.UP*.86
			for target in units:
				if not is_instance_valid(target) or target.disabled or team_of(scout)==team_of(target):continue
				var point=target.turret.global_position+Vector3.UP*.46
				if eye.distance_squared_to(point)>scout.view_range*scout.view_range:continue
				var ray=PhysicsRayQueryParameters3D.create(eye,point,preload("res://game_motion.gd").WORLD)
				if space.intersect_ray(ray).is_empty() and not preload("res://game_tank_kit.gd").screened(get_tree(),eye,point):contact.append(target.get_instance_id())
			observations[key]=contact
		for enemy in observations.get(key,[]):seen[enemy]=true
	for tank in units:
		if not is_instance_valid(tank):continue
		var detected=not tank.disabled and seen.has(tank.get_instance_id())
		tank.set_meta("spotted",detected)

var tactics=preload("res://game_tank_tactics.gd").new()
var death_view=0.
var ending=0.

func step(delta: float) -> void:
	var units=roster()
	alive=[0,0]
	if world.active_car.disabled:death_view+=delta
	scan(delta,units)
	for unit in units:
		if not is_instance_valid(unit):continue
		if unit.disabled:tactics.note_wreck(unit)
		else:alive[team_of(unit)]+=1
	world.score=[team_size-alive[1],team_size-alive[0]]
	world.kills=world.score[0]
	var over=alive[0]==0 or alive[1]==0
	if not over and capture(delta,units):return
	for tank in world.tanks:
		if tank.disabled or over:
			# Finish shells that left a barrel before the fatal hit.
			tank.kit.bot=false
			tank.engage(delta,tank.global_position,false,world)
			continue
		var id=tank.get_instance_id()
		var target=targets.get(id)
		think[id]=float(think.get(id,tank.terrain_probe_in*.78))-delta
		if think[id]<=0:
			think[id]=.25
			var next=tactics.pick(tank,units,target)
			if next!=target:
				tank.charging=0.
				tank.sight_in=0.
				if tactics.orders.has(id):tactics.orders[id].nav=0.
			target=next
			targets[id]=target
		if not is_instance_valid(target) or target.disabled or not known(target,tank.team):
			if is_instance_valid(target) and target.disabled and tactics.orders.has(id):
				tactics.orders[id].memory=0.
			target=null
		# When searching, look down the route. Never track an unspotted opponent.
		var ahead=tank.position-tank.global_basis.z*45.
		tank.engage(delta,target.global_position if target!=null else ahead,target!=null,world,target)
		tank.kit.ai(target)
		tactics.drive_order(tank,target,delta,self)
	if over:
		ending+=delta
		if ending>=1.25:
			world.finish("Ничья" if alive==[0,0] else ("Победа синих!" if alive[1]==0 else "Победа красных!"),"Уничтожено: синие %d · красные %d"%world.score)

func timeout() -> void:
	if ending>0.:return
	world.finish("Ничья" if alive[0]==alive[1] else ("Победа синих!" if alive[0]>alive[1] else "Победа красных!"),"Осталось танков: %d : %d"%alive)
func spectator() -> Node3D:
	if not world.active_car.disabled or death_view<1.3:return world.active_car
	for unit in roster():
		if not unit.disabled and team_of(unit)==world.local_team:return unit
	return world.active_car

const RADIUS=15.
const CAP_TIME=15.
var bases=[Vector3(0,0,114),Vector3(0,0,-114)]
var progress=[0.,0.]
var contested=[false,false]
var winner=-1

func build_bases():
	for side in 2:
		var strip=SurfaceTool.new()
		strip.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in 81:
			var axis=Vector3.RIGHT.rotated(Vector3.UP,TAU*i/80.)
			for radius in [RADIUS-.32,RADIUS+.32]:
				strip.add_vertex(bases[side]+axis*radius+Vector3.UP*.12)
		var ring=MeshInstance3D.new()
		ring.mesh=strip.commit()
		var mat=StandardMaterial3D.new()
		mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode=BaseMaterial3D.CULL_DISABLED
		var colour="53caff" if side==0 else "ff7259"
		mat.albedo_color=Color(colour)
		ring.material_override=mat
		ring.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ring)
		var pole=bases[side]+Vector3(-12,0,0)
		world.box(pole+Vector3.UP*3.,Vector3(.13,6,.13),"c4c9cd",false)
		world.box(pole+Vector3(1.55,5.2,0),Vector3(3.,1.6,.12),colour,false)

func capture(dt:float,units:Array)->bool:
	for side in 2:
		var attackers=[]
		var defend=false
		for unit in units:
			if not is_instance_valid(unit) or unit.disabled:continue
			if tactics.flat(unit.position-bases[side]).length_squared()>RADIUS*RADIUS:continue
			if team_of(unit)==side:defend=true
			else:attackers.append(unit)
		contested[side]=not attackers.is_empty() and defend
		progress[side]=0.
		for unit in units:
			if not is_instance_valid(unit) or team_of(unit)==side:continue
			if not attackers.has(unit):
				unit.kit.capture_credit=0.
				continue
			if not defend:
				unit.kit.capture_credit+=dt/CAP_TIME
				unit.cap_points+=100.*dt/CAP_TIME
			progress[side]=minf(1.,progress[side]+unit.kit.capture_credit)
	if progress.max()<.999999:return false
	winner=2 if progress.min()>=.999999 else progress.find(progress.max())^1
	finish_capture()
	return true

func finish_capture():
	var title=["Победа синих!","Победа красных!","Ничья"][winner]
	world.finish(title,"База захвачена" if winner!=2 else "Обе базы захвачены")
