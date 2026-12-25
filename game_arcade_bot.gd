extends "res://game_story_enemy.gd"
var team=1
var target: CharacterBody3D
var think=.1
var index=0
var route: Array[Vector3]=[]
var route_index=0
var tactical_path = PackedVector2Array()
var tactical_index = 0
var path_goal = Vector3.INF
var last_seen = Vector3.ZERO
var memory_left = 0.0
var visible_target = false
var next_tactic = 0.0
var strafe = 1.0
var move_goal = Vector3.ZERO
var profile: Dictionary
var slot_role = 0
var burst_left=0
var burst_gap=0.0
var burst_target=Vector3.ZERO
var shots_fired=0
var cash=0
var owned: Array[int]=[1]
var economy_key=""
var rounds_left=12
var reload_left=0.0
var utility_in=1.0

func setup(game: Node3D,number: int,side: int,slot: int=-1) -> void:
	index=number; team=side; create(game,number,false)
	profile = world.shooter_tactics.PROFILES[world.shooter_difficulty]
	slot_role = posmod(slot if slot >= 0 else number, 3)
	pace = profile.pace
	strafe = -1.0 if number % 2 == 0 else 1.0
	health=100;economy_key="%d:%d"%[side,number if slot<0 else slot]
	var state=game.bot_economy.get(economy_key,{"cash":0,"owned":[1],"equipped":1,"armor":0,"grenades":[0,0,0]})
	cash=state.cash;owned.assign(state.owned);weapon_slot=state.equipped;body_armor=state.armor;set_meta("arena_grenades",state.grenades.duplicate())
	var desired=4 if number%3==1 else 5
	var prices=preload("res://game_arcade_armory.gd").STOCK
	if desired not in owned and cash>=prices[desired]:cash-=prices[desired];owned.append(desired);weapon_slot=desired
	elif weapon_slot==1 and 3 not in owned and cash>=prices[3]:cash-=prices[3];owned.append(3);weapon_slot=3
	if game.utilities!=null:
		if cash>=600:game.utilities.buy(self,100)
		if cash>=300:game.utilities.buy(self,101+number%3)
	damage=game.weapons.ITEMS[weapon_slot].points;aim_window=profile.reaction;cooldown=profile.pause;ready_in=.3+number*.06;attack_range=game.weapons.ITEMS[weapon_slot].reach
	rounds_left=game.weapons.ITEMS[weapon_slot].clip
	equip(game.weapons.copy_equipment(weapon_slot),game.weapons.shot_sound.stream,number)
	patrol_label.text="СИНИЕ" if team==0 else "КРАСНЫЕ"
	patrol_label.modulate=Color("83c9ff") if team==0 else Color("ff9a86")
	for top in avatar.tops: top.material_override=avatar.finish_for(Color("387aaf") if team==0 else Color("a75042"),true)
	if avatar.has_method("set_team_colour"): avatar.set_team_colour(Color("387aaf") if team==0 else Color("a75042"))
	think=number*.047
	var start=-24.0 if team==0 else 24.0
	var lane: float = [-21.0, 0.0, 21.0][slot_role]
	route=[Vector3(start*.5,0,lane),Vector3(0,0,lane),Vector3(-start,0,lane),Vector3(-start,0,0),Vector3(0,0,-lane)]

func advance(delta: float) -> void:
	if defeated: return
	utility_in -= delta
	ready_in = maxf(0, ready_in - delta)
	memory_left = maxf(0, memory_left - delta)
	next_tactic -= delta
	if float(get_meta("blind_left",0))>0:
		burst_left=0
		lower_weapon()
		walk(delta, movement() if memory_left>0 else Vector3.ZERO)
		return
	think -= delta
	if think<=0:
		think = profile.think
		plan()
	if reload_left>0:
		reload_left = maxf(0,reload_left-delta)
		walk(delta,movement())
		if reload_left==0: rounds_left=world.weapons.ITEMS[weapon_slot].clip
		return
	var engaging = visible_target and is_instance_valid(target) and target.health>0
	if not engaging:
		burst_left=0
		lower_weapon()
		walk(delta,movement())
		return
	try_utility()
	var step_direction = movement()
	walk(delta, step_direction * (.72 if world.shooter_difficulty>0 else .35))
	if dazed>0: return
	var point = target.global_position + Vector3.UP*1.2
	var direction = (point - global_position - Vector3.UP*1.35).normalized()
	facing = atan2(direction.x,direction.z)
	avatar.rotation.y = facing
	avatar.hold_weapon(asin(clampf(direction.y,-1,1)),true,0)
	sidearm.global_position = avatar.right_hand.global_position
	sidearm.look_at(point)
	sidearm.show()
	burst_gap -= delta
	aim_time += delta
	if ready_in>0 or aim_time<aim_window or burst_gap>0: return
	if not clear_to(target):
		visible_target=false
		return
	if burst_left==0:
		burst_left = (4 if world.shooter_difficulty>0 else 3) if world.weapons.ITEMS[weapon_slot].get("auto",false) else 1
	perform_round(muzzle.global_position,point)
	sound.play()
	if reload_left>0:
		move_goal = cover_goal()
		path_goal = Vector3.INF
		rebuild_path()
		lower_weapon()
		return
	burst_left -= 1
	burst_gap = maxf(.09, world.weapons.ITEMS[weapon_slot].gap)
	if burst_left==0: ready_in = maxf(burst_gap, cooldown)

func plan() -> void:
	visible_target = false
	var nearest = INF
	var opponents: Array = world.bots.duplicate()
	opponents.append_array(world.shooter_players())
	for actor in opponents:
		if actor==self or world.actor_team(actor)==team or actor.health<=0: continue
		var distance = global_position.distance_squared_to(actor.global_position)
		if distance>=nearest or distance>attack_range*attack_range or not clear_to(actor): continue
		nearest = distance
		target = actor
		visible_target = true
	if visible_target:
		last_seen = target.global_position
		memory_left = profile.memory
	if reload_left>0:
		if path_goal==Vector3.INF: move_goal=cover_goal()
	elif visible_target:
		if next_tactic<=0 or flat_delta(move_goal).length()<1.4:
			next_tactic = .8 + .15 * slot_role
			var toward = flat_delta(last_seen).normalized()
			var lateral = Vector3(-toward.z,0,toward.x)
			var spacing = 2.0 if world.shooter_difficulty==0 else 4.0
			var approach = 2.7 if nearest>19*19 else (-2.5 if nearest<6*6 else 0.0)
			move_goal = global_position + lateral*strafe*spacing + toward*approach
			if not world.ray(global_position+Vector3.UP,move_goal+Vector3.UP).is_empty():
				strafe = -strafe
				move_goal = global_position + lateral*strafe*spacing + toward*approach
	elif memory_left>0 and flat_delta(last_seen).length()>2.0:
		move_goal = last_seen
	else:
		if flat_delta(route[route_index]).length()<2.5: route_index=(route_index+1)%route.size()
		move_goal = route[route_index]
	rebuild_path()

func cover_goal() -> Vector3:
	var toward = flat_delta(last_seen).normalized()
	var side = Vector3(-toward.z,0,toward.x)
	for direction in [side*strafe, -side*strafe, -toward]:
		var candidate = global_position+direction*5.0
		if world.shooter_tactics.nearest_cell(candidate)==world.shooter_tactics.nearest_cell(global_position): continue
		if not world.ray(candidate+Vector3.UP*1.2,last_seen+Vector3.UP*1.2).is_empty(): return candidate
	return global_position-toward*4.0

func rebuild_path() -> void:
	if path_goal.is_finite() and flat_delta(move_goal).distance_squared_to(flat_delta(path_goal))<2.25 and stalled_for<.35: return
	path_goal = move_goal
	tactical_path = world.shooter_tactics.path(global_position,move_goal)
	tactical_index = 1 if tactical_path.size()>1 else 0

func flat_delta(point: Vector3) -> Vector3:
	var offset = point-global_position
	offset.y = 0
	return offset

func movement() -> Vector3:
	while tactical_index<tactical_path.size():
		var point = tactical_path[tactical_index]
		var offset = flat_delta(Vector3(point.x,0,point.y))
		if offset.length_squared()>.65*.65: return offset.normalized()
		tactical_index+=1
	return Vector3.ZERO

func try_utility() -> void:
	if utility_in>0 or world.utilities==null: return
	utility_in=2.5
	var range_to_target = global_position.distance_to(target.global_position)
	if range_to_target<8 or range_to_target>23: return
	for kind in 3:
		if world.utilities.inventory(self)[kind]>0:
			world.utilities.throw_from(self,kind,(target.global_position+Vector3.UP*1.1-global_position).normalized())
			break

func lower_weapon() -> void:
	super.lower_weapon()
	if patrol_label!=null and not defeated:
		patrol_label.text="СИНИЕ" if team==0 else "КРАСНЫЕ"
		patrol_label.modulate=Color("83c9ff") if team==0 else Color("ff9a86")

func clear_to(actor: Node3D) -> bool:
	if world.utilities!=null and world.utilities.blocks(global_position+Vector3.UP*1.45,actor.global_position+Vector3.UP*1.2):return false
	var ray=PhysicsRayQueryParameters3D.create(global_position+Vector3.UP*1.45,actor.global_position+Vector3.UP*1.2,Motion.WORLD|Motion.RESIDENT|Motion.PLAYER,[get_rid()])
	var hit=get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.is_empty() or hit.collider==actor

func fire(_unit: CharacterBody3D,origin: Vector3,aim: Vector3) -> void:
	burst_left=3 if world.weapons.ITEMS[weapon_slot].get("auto",false) else 0;burst_gap=.12;burst_target=aim;perform_round(origin,aim)

func perform_round(origin: Vector3,aim: Vector3) -> void:
	if rounds_left<=0:reload_left=1.6;burst_left=0;return
	rounds_left-=1
	shots_fired+=1
	var spread=clampf(origin.distance_to(aim)*profile.spread,.025,.7)
	var aim_basis = Basis.looking_at((aim-origin).normalized(), Vector3.UP)
	aim += (aim_basis.x*sin(shots_fired*2.4+index)+aim_basis.y*cos(shots_fired*1.7)*.6)*spread
	var direction=(aim-origin).normalized()
	var axes=Basis.looking_at(direction,Vector3.UP)
	world.weapons.make_pulse(origin,Color("ffd39a"),.07,.16,.12)
	for pellet in (6 if weapon_slot==4 else 1):
		var line=direction
		if pellet>0:
			var angle=TAU*(pellet-1)/5
			line=(direction+axes.x*cos(angle)*.040+axes.y*sin(angle)*.028).normalized()
		var end=origin+line*(world.weapons.ITEMS[weapon_slot].reach if weapon_slot==4 else origin.distance_to(aim)+1)
		var hit=get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(origin,end,Motion.WORLD|Motion.PLAYER|Motion.RESIDENT,[get_rid()]))
		if pellet<3:world.weapons.trail(origin,hit.get("position",end))
		if hit.is_empty():continue
		var actor=hit.collider
		if (actor in world.shooter_players() or actor in world.bots) and world.actor_team(actor)!=team:
			var points=roundi(damage*lerpf(1,.28,smoothstep(8,32,origin.distance_to(hit.position)))) if weapon_slot==4 else damage
			actor.receive_weapon_hit(points,line)
			if actor.health<=0 and not actor.get_meta("arena_reward",false):actor.set_meta("arena_reward",true);cash+=200
