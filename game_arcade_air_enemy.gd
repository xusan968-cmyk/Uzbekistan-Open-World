extends "res://game_soldier_air_enemy.gd"
var dynamics=preload("res://game_arcade_air_motion.gd").new()
var decision_in=0.0
var destination=Vector3.ZERO
var disengage=0.0
var desired=Basis.IDENTITY

func build(game: Node3D) -> void:
	super.build(game); visual.warning=.65; visual.missile_in=4.5

func advance(delta: float,player_plane: CharacterBody3D) -> int:
	if defeated: return 0
	if not dynamics.initialized: dynamics.seed(self,95,.82); desired=global_basis
	decision_in-=delta; disengage=maxf(0,disengage-delta)
	var gap=global_position.distance_to(player_plane.global_position)
	if gap<65 and disengage<=0: disengage=2.1
	if decision_in<=0:
		decision_in=.2
		destination=player_plane.global_position+player_plane.velocity*.40
		if disengage>0: destination=global_position-global_basis.z*220+Vector3.UP*20
		destination.y=clampf(destination.y,55,900)
		if global_position.y<70+maxf(0,-velocity.y)*2.5:
			var level=-global_basis.z; level.y=0
			if level.length_squared()<.01: level=Vector3.FORWARD
			destination=global_position+level.normalized()*230+Vector3.UP*240
		var direction=(destination-global_position).normalized()
		if direction.length_squared()>.1: desired=Basis.looking_at(direction,global_basis.y if absf(direction.y)>.95 else Vector3.UP)
	var healthy=dynamics.advance(self,delta,desired,0)
	visual.global_transform=global_transform; visual.rotate_object_local(Vector3.BACK,dynamics.bank)
	visual.pass_out=disengage
	var damage=visual.advance_armament(delta,player_plane,world)
	visual.landing_gear.hide()
	if not healthy: receive_weapon_hit(health,Vector3.ZERO)
	return damage
