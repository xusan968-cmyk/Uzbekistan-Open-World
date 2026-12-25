extends StaticBody3D
signal destroyed
var health = 65
var down = false

func build() -> void:
	collision_layer = 8; collision_mask = 0
	var shape = BoxShape3D.new(); shape.size = Vector3(3.6,3.4,1.8)
	var col = CollisionShape3D.new(); col.shape = shape; col.position.y = 1.7; add_child(col)
	var mesh = MeshInstance3D.new(); mesh.mesh = BoxMesh.new(); mesh.mesh.size = shape.size
	mesh.position.y = 1.7
	var mat = StandardMaterial3D.new(); mat.albedo_color = Color("bd7c3e"); mesh.material_override = mat; add_child(mesh)
	var label = Label3D.new(); label.text = "УЧЕБНАЯ ЦЕЛЬ"; label.position.y = 4.1
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED; label.font_size = 32; label.pixel_size = .012; add_child(label)
	add_to_group("ffc_training_targets")

func receive_weapon_hit(points: int,_direction: Vector3) -> void:
	if down: return
	health = maxi(0,health-points)
	if health==0:
		down = true; collision_layer = 0; hide(); destroyed.emit()
