extends RefCounted
## Close-range response, shared by all city police. Existing law owns pursuit/arrest.
const PASS=-1
const SEEN=1
const ARRESTING=2
var armed=false
var resisted=false
var states: Dictionary={}
func reset() -> void:armed=false;resisted=false;states.clear()
func update(law: Node3D,officer: Node3D,delta: float,target: Vector3,seen: bool) -> int:
	var world=law.game
	if not seen or world.active_car!=null or not world.player.active:return PASS
	var id=officer.get_instance_id()
	if not states.has(id):states[id]={"mode":"approach","attempt":0.0,"swing":-1.0,"cooldown":0.0,"struck":false,"attacks":0,"probe":fposmod(id*.618,.2),"blocked":false}
	var state: Dictionary=states[id]
	var attacks=int(officer.get_meta("police_attack_count",0))
	if attacks>state.attacks:
		state.attacks=attacks
		if officer.get_meta("police_attack_kind",&"bullet")==&"melee":resisted=true;state.mode="melee";state.attempt=0
		else:armed=true
	if armed or law.level>2 or (law.level>1 and not resisted):return PASS
	var offset=(target-officer.global_position)*Vector3(1,0,1);var distance=offset.length()
	if state.mode in ["cuff","melee"] and distance>4.2:
		armed=true;world.show_notice("Побег после сопротивления · полиция достаёт оружие");return PASS
	officer.lower_weapon();officer.facing=atan2(offset.x,offset.z);officer.avatar.rotation.y=officer.facing
	if officer.dazed>0:officer.walk(delta,Vector3.ZERO);return SEEN
	if state.mode=="cuff" and world.player.velocity.length()>1.8:
		state.mode="melee";state.attempt=0;resisted=true
	if resisted and state.mode=="approach":state.mode="melee"
	if state.mode=="melee":
		state.cooldown=maxf(0,state.cooldown-delta)
		if distance<1.7:
			officer.walk(delta,Vector3.ZERO)
			if state.swing<0 and state.cooldown<=0:state.swing=0.0;state.struck=false;state.cooldown=preload("res://game_unarmed.gd").GAP
			if state.swing>=0:
				state.swing+=delta;preload("res://game_combat_pose.gd").punch(officer.avatar,state.swing/.48,officer.seat_index%2==0)
				if state.swing>=.18 and not state.struck:
					state.struck=true
					if world.ray(officer.global_position+Vector3.UP*1.15,target+Vector3.UP*1.15).is_empty():world.player.receive_typed_hit(preload("res://game_unarmed.gd").DAMAGE,offset.normalized(),&"melee")
				if state.swing>=.48:state.swing=-1.0
			return SEEN
		state.swing=-1.0
	elif law.level==1 and distance<1.85 and world.player.velocity.length()<1.8:
		state.mode="cuff";state.attempt+=delta;officer.walk(delta,Vector3.ZERO)
		preload("res://game_combat_pose.gd").cuff(officer,world.player,clampf(state.attempt/law.ARREST_TIME,0,1))
		officer.patrol_label.text="НАРУЧНИКИ"
		return ARRESTING
	var direction=offset.normalized();var start=officer.global_position+Vector3.UP*.74
	state.probe-=delta
	if state.probe<=0:state.probe=.2;state.blocked=not world.ray(start,start+direction*1.35).is_empty()
	if state.blocked:direction=direction.rotated(Vector3.UP,.86 if officer.seat_index%2==0 else -.86)
	officer.walk(delta,direction);return SEEN
