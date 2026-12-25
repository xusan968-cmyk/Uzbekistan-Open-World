extends RefCounted
## Local camera-space motion. No timers, tweens or updates for remote players.
const Parts=preload("res://game_weapon_motion.gd")
const KICK=[0.,.088,.128,.052,.116,.074,.095,.102,0.]
const MAG_CONTACT={1:Vector3(-.016,-.064,.015),3:Vector3(-.012,-.084,-.16),5:Vector3(-.012,-.081,-.19),6:Vector3(-.01,-.032,-.19)}
var aim=0.0
var step=0.0
var breath=0.0
var pace=0.0
var sway=Vector2.ZERO
var last=Vector3.ZERO
var fall=0.0
var landing=0.0
var support=Vector3.ZERO
var roll=0.0

func reset():
	aim=0;pace=0;sway=Vector2.ZERO;last=Vector3.ZERO;fall=0;landing=0

func advance(player: CharacterBody3D,view: Basis,delta: float):
	var d=minf(delta,.08)
	var speed=Vector2(player.velocity.x,player.velocity.z).length()
	var floor_now=player.is_on_floor()
	var travel=clampf(speed/7.0,0,1) if floor_now else 0.0
	pace=lerpf(pace,travel,1-exp(-d*12))
	step=fmod(step+d*(6.0+pace*5.8),TAU)
	breath=fmod(breath+d*1.85,TAU)
	if floor_now and fall>1.5:landing=clampf(fall/8,0,1)
	fall=0.0 if floor_now else maxf(0,-player.velocity.y)
	landing=move_toward(landing,0,d*5.0)
	var turn=Vector2.ZERO
	if last!=Vector3.ZERO and last.dot(view.z)>.76:
		var change=view.transposed()*last
		turn=Vector2(change.x,change.y).limit_length(.14)
	sway=sway*exp(-d*14)-turn*.08
	sway=sway.limit_length(.016)
	last=view.z
	return Vector3(sin(step)*.011*pace+sway.x,cos(step*2)*.008*pace+sin(breath)*.002+sway.y-.032*landing,minf(.019,fall*.002)+.007*pace)

func weapon(gun: Node3D,view: Basis,profile: Dictionary,t: float,wall: float,d: float) -> Transform3D:
	var slot:int=gun.selected
	var move=advance(gun.player,view,d)
	aim=move_toward(aim,float(gun.aimed and t<0),d*6.6)
	var focus=smoothstep(0,1,aim)
	var equip=1.0-smoothstep(0.,1.,gun.equip_blend)
	var reach=smoothstep(.0,.19,t)*(1.-smoothstep(.76,1.,t))
	var stable=(1.-focus*.89)*(1.-reach*.94)
	var run=smoothstep(.62,1.,pace)*stable*(1.-float(gun.held))
	var grip:Vector3=profile.grip.lerp(profile.aim,focus)
	var cycle:float=gun.mechanical_cycle
	var kick=sin(PI*clampf(cycle/.155,0,1))*exp(-cycle*9.)*1.75 if cycle<.155 else 0.
	var recoil=kick*KICK[slot]*(1.-focus*.45)
	var rot=Vector3(recoil-.55*wall-.41*equip-.19*run,move.x*stable,.22*equip+.12*run-move.x*stable*2)
	grip+=move*stable+Vector3(.04*equip,-.23*wall-.16*equip-.044*run,.25*recoil+.022*run)
	support=profile.support
	roll=profile.roll
	if slot==0:
		var swing=1.-gun.swing
		var arc=smoothstep(.02,.40,swing)*(1.-smoothstep(.46,1.,swing))
		rot+=Vector3(.72-.78*arc,-.24+1.14*arc,-.24*arc)
		grip+=Vector3(-.31*arc,.034*arc,-.12*arc)
	elif slot==8 and gun.throw_pose>0:
		var u=1.-gun.throw_pose/.36
		var cast=smoothstep(0.,.27,u)*(1.-smoothstep(.29,.91,u))
		grip+=Vector3(-.148,.142,-.29)*cast
		grip.y-=.17*smoothstep(.36,.81,u)
		rot.x+=.34*cast
	elif slot==8 and cycle<.56:
		grip.y-=.17*(1.-smoothstep(.36,.56,cycle))
	elif t>=0:
		# Bring the loading port into view, grasp, extract, insert, return.
		var small=slot in [1,2]
		rot+=Vector3(.18,.34,-.49)*reach if small else Vector3(.11,-.18,-.49)*reach
		grip+=Vector3(-.054,.091,-.067)*reach if small else Vector3(-.11,.105,-.074)*reach
		var take=smoothstep(.0,.19,t)*(1.-smoothstep(.74,.99,t))
		var out=Parts.extraction(t)
		var target:Vector3=support
		if MAG_CONTACT.has(slot):
			var mag=gun.cache[slot].parts.get("Magazine")
			if mag!=null:
				target=mag.node.transform*MAG_CONTACT[slot]
				target.y-=.09*smoothstep(.35,.46,t)*(1.-smoothstep(.47,.56,t))
		elif slot==2:target=Vector3(-.04,.027,-.098)+Vector3(-.04,-.062,.03)*out
		elif slot==4:target=Vector3(-.014,-.032,-.114)+Vector3(-.015,-.053,.025)*sin(out*PI)
		elif slot==7:target=Vector3(-.045,.032,-.36-.17*out)
		support=support.lerp(target,take)
		roll-=.27*take
	elif slot==4:
		support.z+=Parts.pump(cycle)
	return Transform3D(Basis.from_euler(rot),grip)
