extends CharacterBody3D
signal destroyed
const Motion=preload("res://game_motion.gd")
var visual: Node3D
var world: Node3D
var health=100
var defeated=false
var avoid_in=0.0

func build(game: Node3D) -> void:
	world=game; collision_layer=Motion.CAR; collision_mask=Motion.WORLD
	visual=preload("res://game_air_interceptor.gd").new(); add_child(visual); visual.assemble()
	visual.top_level=true; visual.collision_owner=self; visual.warning=5; visual.landing_gear.hide()
	var shape=BoxShape3D.new(); shape.size=Vector3(2.1,1.5,12)
	var hull=CollisionShape3D.new(); hull.shape=shape; add_child(hull)
	var wing=CollisionShape3D.new(); shape=BoxShape3D.new(); shape.size=Vector3(10,.35,3)
	wing.shape=shape; wing.position.z=1.3; add_child(wing)
	var label=Label3D.new(); label.text="ВРАЖЕСКИЙ БОРТ"; label.position.y=3
	label.modulate=Color("f3a79c"); label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size=28; label.pixel_size=.012; label.visibility_range_end=850; add_child(label)
	for mesh in visual.find_children("*","MeshInstance3D",true,false):
		var mat=mesh.material_override
		if mat is StandardMaterial3D and mat.albedo_color.b>mat.albedo_color.r*2:
			mat.albedo_color=Color("834e47")

func place(at: Vector3,heading: Vector3) -> void:
	global_transform=Transform3D(Basis.looking_at(heading),at); visual.global_transform=global_transform; visual.heading=heading

func advance(delta: float,player_plane: CharacterBody3D) -> int:
	if defeated: return 0
	var previous=global_position
	var damage=visual.chase(delta,player_plane,world)
	var desired=visual.global_transform
	desired.origin.y=clampf(desired.origin.y,85,295)
	visual.global_transform=global_transform
	global_basis=desired.basis
	var hit=move_and_collide(desired.origin-global_position)
	visual.global_transform=global_transform
	velocity=(global_position-previous)/maxf(.001,delta)
	visual.landing_gear.hide()
	if hit!=null: receive_weapon_hit(health,Vector3.ZERO)
	return damage

func receive_weapon_hit(points: int,_direction: Vector3) -> void:
	if defeated: return
	health=maxi(0,health-points)
	if health==0:
		defeated=true; collision_layer=0; hide(); visual.hide()
		var blast=preload("res://game_blast_effect.gd").new(); world.weapons.add_child(blast); blast.play(global_position,7)
		destroyed.emit()

func receive_typed_hit(points: int,direction: Vector3,_kind: StringName) -> bool:
	receive_weapon_hit(points,direction); return true

func _exit_tree() -> void:
	if is_instance_valid(visual): visual.hide()
