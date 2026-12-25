extends "res://game_player.gd"
var destination=Vector3.ZERO
var label: Label3D
var mode="foot"
var team=0
var vehicle: CharacterBody3D
var gear: Node3D
var view: Camera3D
var context: Node3D
var cannon: Node
var cash=0
var owned: Array[int]=[1]
var equipped=1
var yaw=0.0
var pitch=0.0
var firing=false
var aiming=false
var rocket=false
var seen=0
var shots_fired=0
var head_area: Area3D
var defeated: bool:
	get: return health<=0
func setup(title: String) -> void:
	label=Label3D.new(); label.text=title; label.position.y=2.3; label.font_size=30; label.pixel_size=.006; label.billboard=BaseMaterial3D.BILLBOARD_ENABLED; add_child(label)
	head_area=Area3D.new(); head_area.collision_layer=16; head_area.collision_mask=0; head_area.monitoring=false; head_area.monitorable=false
	head_area.position=Vector3(0,1.609,-.014); head_area.set_meta("resident",self)
	var shape=CollisionShape3D.new(); var capsule=CapsuleShape3D.new(); capsule.height=.25; capsule.radius=.09; shape.shape=capsule; head_area.add_child(shape); add_child(head_area)
func receive_headshot(points: int,direction: Vector3) -> void: super.receive_headshot(points,direction)
func set_seated(value: bool) -> void:
	super.set_seated(value)
	if is_instance_valid(head_area): head_area.collision_layer=0 if value else 16

