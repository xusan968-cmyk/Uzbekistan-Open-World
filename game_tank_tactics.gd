extends RefCounted
## One navigation grid per match. Only the host makes decisions.
const CELL=4.
const STANDOFF=[53.,62.,74.,116.]
const Motion=preload("res://game_motion.gd")
const Armor=preload("res://game_armor.gd")
var roads=AStarGrid2D.new()
var wrecks={}
var orders={}

func build(world:Node3D):
	roads.region=Rect2i(-38,-38,77,77)
	roads.cell_size=Vector2.ONE*CELL
	roads.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	roads.default_compute_heuristic=AStarGrid2D.HEURISTIC_OCTILE
	roads.default_estimate_heuristic=AStarGrid2D.HEURISTIC_OCTILE
	roads.update()
	for rect in world.get_meta("arcade_covers",[]):
		block(rect.grow(2.8))
	# Rocks and pitched roofs have convex colliders. Walkable hills and the
	# terrain are concave, and destructible panels can still be rammed.
	for item in world.get_children():
		if not item is MeshInstance3D:continue
		for body in item.get_children():
			if not body is StaticBody3D:continue
			for shape in body.get_children():
				if not shape is CollisionShape3D or not shape.shape is ConvexPolygonShape3D:continue
				var bounds=item.global_transform*item.get_aabb()
				block(Rect2(flat(bounds.position),flat(bounds.size)).grow(2.75))

static func flat(p:Vector3)->Vector2:
	return Vector2(p.x,p.z)

func block(area:Rect2):
	var a=Vector2i((area.position/CELL).ceil())
	var b=Vector2i((area.end/CELL).floor())
	var region=Rect2i(a,b-a+Vector2i.ONE).intersection(roads.region)
	if region.has_area():roads.fill_solid_region(region)

func note_wreck(tank):
	var key=tank.get_instance_id()
	if wrecks.has(key):return
	wrecks[key]=true
	block(Rect2(flat(tank.position)-Vector2.ONE*5.,Vector2.ONE*10.))

func open_cell(point:Vector2)->Vector2i:
	var cell=Vector2i((point/CELL).round()).clamp(roads.region.position,roads.region.end-Vector2i.ONE)
	if not roads.is_point_solid(cell):return cell
	var nearest=cell
	var distance=INF
	for x in range(cell.x-5,cell.x+6):
		for z in range(cell.y-5,cell.y+6):
			var probe=Vector2i(x,z)
			if not roads.region.has_point(probe) or roads.is_point_solid(probe):continue
			var d=point.distance_squared_to(Vector2(probe)*CELL)
			if d<distance:
				distance=d
				nearest=probe
	return nearest

# Rate-limited lookahead. Hull sweeps in follow_terrain handle the last metres.
func waypoint(start:Vector2,goal:Vector2)->Vector3:
	var path=roads.get_point_path(open_cell(start),open_cell(goal),true)
	var point=goal
	for p in path:
		point=p
		if p.distance_squared_to(start)>=14.*14.:break
	return Vector3(point.x,0.,point.y)

func pick(tank,units:Array,old)->Node3D:
	var best=null
	var score=INF
	var space=tank.get_world_3d().direct_space_state
	var origin=tank.gun.global_position
	for target in units:
		if not is_instance_valid(target) or target.disabled or target.team==tank.team or not target.get_meta("spotted",false):continue
		var point=target.shell_model.to_global(Vector3.UP*.76)
		var gap=origin.distance_to(point)
		var ray=PhysicsRayQueryParameters3D.create(origin,point,Motion.WORLD|Motion.CAR,[tank.get_rid()])
		var hit=space.intersect_ray(ray)
		var obstacle=hit.get("collider")
		var cost=gap
		if obstacle!=null and obstacle!=target:
			cost+=32. if obstacle.has_method("break_cover") else 300.
		if gap>tank.view_range:cost+=180.
		if target.kit.capture_credit>0.:cost-=minf(95.,target.kit.capture_credit*190.)
		if target.durability<=Armor.damage_at(tank.model_index,gap):cost-=46.
		cost+=float(target.durability)/target.max_hp*23.
		if is_instance_valid(old) and target==old:cost-=31. if tank.charging>0. else 13.
		if cost<score:
			score=cost
			best=target
	return best

func drive_order(tank,target,delta:float,battle):
	var key=tank.get_instance_id()
	var pos=flat(tank.position)
	var side=1. if tank.team==0 else -1.
	var scout=tank.model_index==2
	if not orders.has(key):
		var flank=signf(pos.x) if absf(pos.x)>1. else side
		var lane=flank*68. if scout else pos.x*1.16
		orders[key]={"flank":flank,"lane":lane,"sweep":0,"last":Vector2.ZERO,"memory":0.,
			"nav":0.,"report":tank.impact_report,"blocked":0,"reposition":0.,"step":tank.position,"mark":pos,"stuck":0.,"avoid":0.,"anchor":pos}
	var state=orders[key]
	state.nav-=delta
	state.reposition-=delta
	if state.report!=tank.impact_report:
		state.report=tank.impact_report
		state.blocked=0 if (tank.impact_report&3)==1 else state.blocked+1
		if state.blocked>=2:
			# Two deflections in a row: change the angle during the next reload.
			state.reposition=tank.cannon_reload+1.2
			state.nav=0.
			state.blocked=0
	state.memory-=delta
	state.avoid-=delta
	if target!=null:
		state.last=flat(target.position)
		state.memory=6.
	var visible=target!=null and tank.cannon_clear
	# Hold a standoff shot, but use a different angle if the front is too strong.
	var hold=false
	var tough=false
	if visible:
		var dist=pos.distance_to(state.last)
		var front=(-target.global_basis.z).dot(target.position.direction_to(tank.position))
		tough=front>.52 and Armor.PLATE[target.model_index][Armor.Zone.FRONT]>Armor.penetration(tank.model_index,dist)*front
		hold=state.reposition<=0. and dist<(STANDOFF[tank.model_index] if not tough else (23. if scout else 37.))
		if dist<12. and tank.recovery_left<=0.:hold=true
	var home=flat(battle.bases[tank.team])
	var away=flat(battle.bases[1-tank.team])
	var defend=battle.progress[tank.team]>0. or battle.contested[tank.team]
	var inside=pos.distance_to(away)<battle.RADIUS-1.
	if inside:hold=true
	elif defend:hold=pos.distance_to(home)<battle.RADIUS-1.
	if hold and tank.recovery_left<=0.:
		state.stuck=0.
		state.nav=0.
		state.anchor=pos
		tank.drive(delta,0.,0.,true,false)
		return
	if pos.distance_squared_to(state.anchor)>3.5:
		state.anchor=pos
		state.stuck=0.
	state.stuck+=delta
	if state.stuck>2.55:
		state.flank*=-1.
		state.avoid=3.2
		state.stuck=0.
		state.nav=0.
		state.mark=pos+Vector2(state.flank*18.,side*8.)
		tank.terrain_blocked_for=1.7
		tank.terrain_probe_in=0.
	if state.nav<=0. or (state.nav<.45 and flat(state.step).distance_squared_to(pos)<25.):
		state.nav=.72
		var goal:Vector2
		if state.avoid>0.:
			goal=state.mark
		elif defend:
			goal=home
		elif state.memory>0.:
			goal=state.last
			var diff=goal-pos
			if target==null and diff.length()<12.:state.memory=0.
			elif target!=null and diff.length()>10.:
				if not visible or scout or tough or state.reposition>0.:
					goal+=diff.normalized().orthogonal()*side*state.flank*clampf(diff.length()*.43,11.,37.)
		else:
			# Search the far base, both flanks and the centre instead of looping on one lane.
			var waypoints=[Vector2(state.lane,side*19.),Vector2(state.lane,-side*110.),
				Vector2(-state.lane,-side*117.),Vector2(-state.flank*78.,0.),Vector2(state.flank*54.,side*111.)]
			goal=waypoints[state.sweep]
			if pos.distance_to(goal)<17.:
				state.sweep=(state.sweep+1)%waypoints.size()
				goal=waypoints[state.sweep]
			if scout or pos.distance_to(away)<55.:goal=away
		state.step=waypoint(pos,goal)
	tank.follow_terrain(delta,state.step,false)
