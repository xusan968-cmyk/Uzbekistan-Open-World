extends RefCounted

static func apply(avatar: Node3D,mount: Node3D,slot: int,reload_fraction: float,kick: float,equip: float,aimed: bool) -> void:
	var moving=clampf(avatar.motion_speed/6,0,1)
	var steady=.25 if aimed else 1.0
	var bob=sin(avatar.stride*TAU)*moving*.005*steady
	mount.rotate_object_local(Vector3.RIGHT,kick*.035+(1-equip)*.24)
	if reload_fraction>=0:
		var t=clampf(reload_fraction,0,1)
		var reach=smoothstep(.04,.25,t)*(1-smoothstep(.70,.98,t))
		var insert=sin(PI*clampf((t-.35)/.45,0,1))
		avatar.limbs[0].rotation.x+=reach*.25
		avatar.elbows[0].rotation.x-=reach*.28
		avatar.limbs[2].rotation.x=lerpf(avatar.limbs[2].rotation.x,-1.12,reach)
		avatar.limbs[2].rotation.z=lerpf(avatar.limbs[2].rotation.z,-.32,reach)
		avatar.elbows[1].rotation.x=lerpf(avatar.elbows[1].rotation.x,-1.48+insert*.25,reach)
		mount.rotate_object_local(Vector3.FORWARD,reach*(.35 if slot in [1,2] else .22))
		mount.rotate_object_local(Vector3.RIGHT,-reach*.20)
	avatar.update_clothing_pose()
	mount.global_position=avatar.right_hand.global_position+Vector3.UP*(bob-(1-equip)*.13)+mount.global_basis.z*kick*.006

static func capture_parts(scene: Node3D) -> Dictionary:
	var parts: Dictionary={}
	for name in ["Slide","Magazine","Cylinder","Bolt","Pump","Projectile"]:
		var part=scene.find_child(name,true,false) as Node3D
		if part!=null: parts[name]={"node":part,"rest":part.transform}
	return parts

static func reset_parts(equipment: Dictionary) -> void:
	for part in equipment.get("parts",{}).values():
		part.node.transform=part.rest; part.node.show()

static func extraction(t: float) -> float:
	return smoothstep(.19,.39,t)*(1.0-smoothstep(.54,.74,t))

static func pump(cycle: float) -> float:
	return .068*sin(PI*clampf((cycle-.08)/.38,0,1))

static func animate_parts(equipment: Dictionary,slot: int,reload_fraction: float,kick: float,cycle: float,turn: float,loaded: bool=true) -> void:
	reset_parts(equipment)
	var parts: Dictionary=equipment.get("parts",{})
	var reload_reach=extraction(reload_fraction)
	if parts.has("Slide"): parts.Slide.node.position.z+=kick*.042
	if parts.has("Bolt"): parts.Bolt.node.position.z+=(sin(PI*clampf((cycle-.07)/.42,0,1)) if slot==6 else kick)*.045
	if parts.has("Pump"): parts.Pump.node.position.z+=pump(cycle)
	if parts.has("Magazine"):
		parts.Magazine.node.position.y-=reload_reach*.12
		parts.Magazine.node.rotate_object_local(Vector3.RIGHT,reload_reach*.10)
		parts.Magazine.node.visible=not (reload_fraction>.39 and reload_fraction<.52)
	if parts.has("Cylinder"):
		parts.Cylinder.node.rotate_object_local(Vector3.BACK,turn)
		parts.Cylinder.node.position.x+=reload_reach*.038
	if parts.has("Projectile"):
		parts.Projectile.node.position.z-=reload_reach*.17
		parts.Projectile.node.visible=(loaded or reload_fraction>.54) and cycle>.3 and not (reload_fraction>.30 and reload_fraction<.54)
