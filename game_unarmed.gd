extends Node
const DAMAGE=15
const GAP=.62
const POSE_TIME=.48
var weapons: Node3D
var phase=-1.0
var cooldown=.0
var guard_left=.0
var right=true
var struck=false
func tick(delta: float,camera: Camera3D,usable: bool) -> void:
	cooldown=maxf(0,cooldown-delta);guard_left=maxf(0,guard_left-delta)
	if not usable:
		cancel()
		var city=weapons.player.get_parent()
		if city.get("player")==weapons.player and city.get("first_person")!=null:city.first_person.running=0.
		return
	if phase<0 and cooldown<=0 and (weapons.queued_shot or weapons.held):
		phase=0;cooldown=GAP;right=not right;struck=false;guard_left=.8
	weapons.queued_shot=false
	if phase>=0:
		phase+=delta;guard_left=.8
		var direction=-camera.global_basis.z;direction.y=0;direction=direction.normalized()
		weapons.player.heading=atan2(direction.x,direction.z);weapons.player.avatar.rotation.y=weapons.player.heading
		preload("res://game_combat_pose.gd").punch(weapons.player.avatar,phase/POSE_TIME,right)
		if phase>=.18 and not struck:struck=true;strike(direction)
		if phase>=POSE_TIME:phase=-1
	var world=weapons.player.get_parent()
	if world.get("player")==weapons.player and world.get("first_person")!=null:world.first_person.pose_unarmed(maxf(0,phase)/POSE_TIME,right,delta)
func strike(direction: Vector3) -> void:
	weapons.affected_victims.clear();weapons.last_victim=null
	var start=weapons.player.global_position+Vector3.UP*1.15
	var hit=false
	for angle in [0.0,-.16,.16]:
		var aim=direction.rotated(Vector3.UP,angle)
		var contact=weapons.trace(start,start+aim*1.55)
		if weapons.affect(contact,DAMAGE,aim,&"melee"):hit=true;break
	weapons.used_weapon.emit(true,hit)
func cancel() -> void:
	phase=-1;guard_left=0;weapons.release_trigger()
