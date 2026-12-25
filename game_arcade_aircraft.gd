extends "res://game_profession_aircraft.gd"
## Arcade-only full 3D steering. Career aircraft keep their runway/landing simulation.
var dynamics=preload("res://game_arcade_air_motion.gd").new()
var hull=100
func receive_weapon_hit(points: int,_direction: Vector3) -> void: hull=maxi(0,hull-points)
func receive_typed_hit(points: int,direction: Vector3,_kind: StringName) -> bool:
	receive_weapon_hit(points,direction); return true
func fly_toward(delta: float,desired: Basis,power: float) -> bool:
	grounded=false
	if not dynamics.initialized: dynamics.seed(self,speed,throttle)
	var healthy=dynamics.advance(self,delta,desired,power)
	speed=dynamics.speed; throttle=dynamics.throttle; bank=dynamics.bank
	nose_pitch=0; climb=velocity.y
	gear_fraction=move_toward(gear_fraction,0,delta*.9)
	visual.landing_gear.visible=gear_fraction>.01
	visual.landing_gear.position.y=(1-gear_fraction)*.85
	visual.rotation=Vector3(0,0,bank)
	return healthy
