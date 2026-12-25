extends RefCounted
## Shared by local drivers, guest drivers on the host, and patrol AI.
const Armor=preload("res://game_armor.gd")
const Motion=preload("res://game_motion.gd")
const Z=Armor.Zone
const HULL_TOP=[1.24,1.46,1.39,1.45]
const RING=[Vector3(2.44,.88,3.46),Vector3(2.72,.95,4.22),Vector3(2.36,.80,3.25),Vector3(2.44,.98,4.51)]
const SPEED=155.0

static func plate(model:int,face:Vector3,p:Vector3,upper:bool)->int:
	if absf(face.y)>.5:return Z.ROOF
	if upper:
		if face.z<-.5:return Z.TURRET
		return Z.BUSTLE if face.z>.5 else Z.CHEEK
	if absf(face.x)>.5:return Z.TRACK if p.y<.65 else Z.SIDE
	if face.z>.5:return Z.REAR
	return Z.LOWER if p.y<HULL_TOP[model]*.49 else Z.FRONT

static func armor_hit(body:Node3D,a:Vector3,b:Vector3,upper:bool)->Dictionary:
	var id=body.model_index
	var space:Transform3D=body.turret.global_transform if upper else body.shell_model.global_transform
	var inv=space.affine_inverse()
	var span:Vector3=RING[id] if upper else Vector3(body.half_extent.x*2,HULL_TOP[id],body.half_extent.y*2)
	var box=AABB(Vector3(-span.x*.5,-.04 if upper else .025,-span.z*(.40 if upper else .5)),span)
	var local=inv*a
	var p=box.intersects_segment(local,inv*b)
	if p==null:return {}
	var side=(p-box.get_center())/span
	var axis=side.abs().max_axis_index()
	var n=Vector3.ZERO
	n[axis]=signf(side[axis])
	return {"collider":body,"position":space*p,"normal":(space.basis*n).normalized(),"zone":plate(id,n,p,upper)}

# The broad vehicle box is for driving only. Use a separate box on the rotating turret.
static func trace(source:Node3D,a:Vector3,b:Vector3,player:Node3D=null)->Dictionary:
	var skip:Array[RID]=[source.get_rid()]
	if is_instance_valid(player):skip.append(player.get_rid())
	var best={}
	var length_sq=a.distance_squared_to(b)
	for tank in source.get_tree().get_nodes_in_group("armoured_vehicles"):
		if tank==source or not tank.collision_layer or not tank.is_visible_in_tree():continue
		skip.append(tank.get_rid())
		if Geometry3D.get_closest_point_to_segment(tank.global_position,a,b).distance_squared_to(tank.global_position)>22.:continue
		for upper in [false,true]:
			var hit=armor_hit(tank,a,b,upper)
			if hit.is_empty():continue
			var gap=a.distance_squared_to(hit.position)
			if gap<=length_sq:
				length_sq=gap
				best=hit
	var query=PhysicsRayQueryParameters3D.create(a,best.get("position",b),Motion.WORLD|Motion.CAR|Motion.RESIDENT|Motion.PLAYER,skip)
	var obstacle=source.get_world_3d().direct_space_state.intersect_ray(query)
	return best if obstacle.is_empty() else obstacle

static func evaluate(hit:Dictionary,dir:Vector3,model:int,metres:float=0.)->Dictionary:
	var cosine=clampf(absf(dir.normalized().dot(hit.normal)),0.,1.)
	var rating=Armor.PLATE[hit.collider.model_index][hit.zone]
	var effective=roundi(float(rating)/maxf(cosine,.12))
	var bounce=cosine<.32
	var through=not bounce and Armor.penetration(model,metres)>=effective
	return {"penetrated":through,"bounce":bounce,"resistance":effective,"zone":hit.zone,"damage":Armor.damage_at(model,metres) if through else 0}

enum Indicator { NONE, BLOCKED, MIXED, CLEAR }
# Sample opposite pairs across the shell's dispersion disk. This is a hint
# conditional on hitting this tank, not a change to penetration or player RNG.
const PAIRS=[Vector2(.27,.27),Vector2(-.41,.41),Vector2(.71,.36),Vector2(-.42,.83)]
static func indicator(source:Node3D,hit:Dictionary,centre:Dictionary)->int:
	var tank=hit.collider
	var origin=source.gun.global_position
	var through=int(centre.penetrated)
	var hits=1
	for pair in PAIRS:
		for side in [-1.,1.]:
			var scatter=pair*side*source.shell_spread
			var end=source.muzzle()+source.gun.global_basis*Vector3(scatter.x,scatter.y,-1)*800.
			# Only two local armour boxes. No extra world raycasts or vehicle scans.
			var sample=armor_hit(tank,origin,end,false)
			var upper=armor_hit(tank,origin,end,true)
			if not upper.is_empty() and (sample.is_empty() or origin.distance_squared_to(upper.position)<origin.distance_squared_to(sample.position)):
				sample=upper
			if sample.is_empty():continue
			hits+=1
			through+=int(evaluate(sample,end-origin,source.model_index,origin.distance_to(sample.position)).penetrated)
	if through*3>=hits*2:return Indicator.CLEAR
	if through*3<=hits:return Indicator.BLOCKED
	return Indicator.MIXED

# Travel is integrated analytically. The unguided rocket accelerates for one second.
static func flight_time(model:int,metres:float)->float:
	if model!=Armor.LEOPARD:return metres/SPEED
	if metres>=Armor.BOOST_RANGE:return 1.+(metres-Armor.BOOST_RANGE)/235.
	return (sqrt(85.*85.+300.*metres)-85.)/150.

static func rocket_distance(t:float)->float:
	return 85.*t+75.*t*t if t<1. else Armor.BOOST_RANGE+235.*(t-1.)

static func launch(source:Node3D,start:Vector3,end:Vector3,driver:Node3D=null)->Dictionary:
	var track_shot=source.kit.consume_track_shot()
	return {"origin":start,"age":0.,"track_shot":track_shot,"source":source,"model":source.model_index,"team":source.get_meta("tank_team",-1),
		"driver":driver,"at":start,"to":end,"dir":start.direction_to(end),"damage":source.cannon_damage}

static func advance(shot:Dictionary,world:Node3D,delta:float)->bool:
	if not is_instance_valid(shot.source):return true
	var next:Vector3=shot.at.move_toward(shot.to,delta*SPEED)
	if shot.model==Armor.LEOPARD:
		shot.age+=delta
		next=shot.origin.move_toward(shot.to,rocket_distance(shot.age))
	var hit=trace(shot.source,shot.at,next,shot.driver if is_instance_valid(shot.driver) else null)
	if shot.model==Armor.LEOPARD and DisplayServer.get_name()!="headless":
		var tip=hit.get("position",next)
		if shot.origin.distance_to(tip)>Armor.MUZZLE[shot.model]:
			world.weapons.trail(tip-shot.dir*minf(2.,shot.at.distance_to(tip)),tip)
	if hit.is_empty() and next!=shot.to:
		shot.at=next
		return false
	if not hit.is_empty() or shot.team<0:
		resolve(shot,world,hit)
	return true

static func resolve(shot:Dictionary,world:Node3D,hit:Dictionary)->void:
	var at:Vector3=hit.get("position",shot.to)-shot.dir*.08
	var target=hit.get("collider")
	var struck=false
	if hit.has("zone"):
		var feedback=0
		if not target.disabled and (shot.team<0 or target.get_meta("tank_team",-1)!=shot.team):
			var outcome=evaluate(hit,shot.dir,shot.model,shot.origin.distance_to(hit.position))
			var cut=shot.track_shot and not outcome.bounce
			if cut:target.kit.disable_tracks()
			feedback=1 if outcome.penetrated else (3 if outcome.bounce else 2)
			if outcome.penetrated:
				outcome.damage=shot.source.deal_armor_damage(target,outcome.damage)
				struck=outcome.damage>0
			else:
				target.blocked_hp+=Armor.damage_at(shot.model,shot.origin.distance_to(hit.position))
				var reflect=shot.dir.bounce(hit.normal)
				world.weapons.trail(at,at+reflect*2.4)
			# Compact result for the gunner. Repeated hits have distinct sequence numbers.
			preload("res://game_tank_fx.gd").metal(at,world,struck)
			var shooter=shot.source
			shooter.impact_report=((shooter.impact_report+64)&0xffc0)|(hit.zone<<2)|feedback|(int(outcome.damage)<<16)|(int(cut)<<24)
		world.weapons.make_pulse(at,Color("ffac56") if struck else Color("ebf4ff"),.19,.59,.21)
	elif is_instance_valid(target) and target.has_method("break_cover"):
		target.break_cover()
		world.weapons.make_pulse(at,Color("ffce87"),.29,.85,.25)
	else:
		# Non-tank victims still react to blasts. Splash cannot bypass plating.
		struck=world.weapons.burst(at,shot.damage,shot.source.cannon_radius,shot.team,true)
	if is_instance_valid(shot.driver):world.weapons.used_weapon.emit(false,struck)
