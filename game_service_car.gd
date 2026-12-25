extends "res://game_patrol.gd"

func _ready() -> void:
	pass

func prepare_service(visual: Node3D,model: String,caption: String,tint: Color) -> void:
	var paint: StandardMaterial3D
	for mesh_part in visual.find_children("*","MeshInstance3D",true,false):
		for surface in range(mesh_part.mesh.get_surface_count()):
			var current = mesh_part.get_active_material(surface)
			if current is StandardMaterial3D and current.resource_name.begins_with("Paint"):
				if paint==null:
					paint = current.duplicate()
					paint.albedo_color = tint
				mesh_part.set_surface_override_material(surface,paint)
	assemble(visual,model)
	top_speed = ROAD_SPEED
	steering_gain = 1.16
	var sign = Label3D.new()
	sign.text = caption
	sign.position.y = 1.92
	sign.font_size = 36
	sign.pixel_size = .007
	sign.outline_size = 9
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.modulate = tint
	add_child(sign)
	if model=="pickup":
		var deck = BoxMesh.new()
		deck.size = Vector3(2.22,.16,4.92)
		trailer_piece(deck,Vector3(0,.56,4.62),Color("34454a"))
		var tongue = BoxMesh.new()
		tongue.size = Vector3(.30,.14,1.28)
		trailer_piece(tongue,Vector3(0,.39,2.24),Color("667573"))
		var tire = CylinderMesh.new()
		tire.top_radius = .33
		tire.bottom_radius = .33
		tire.height = .25
		tire.radial_segments = 14
		for side in [-1,1]:
			trailer_piece(tire,Vector3(side*.96,.33,4.86),Color("212627")).rotation.z = PI*.5

func trailer_piece(mesh: Mesh,at: Vector3,tint: Color) -> MeshInstance3D:
	var piece = MeshInstance3D.new()
	var surface = StandardMaterial3D.new()
	surface.albedo_color = tint
	piece.mesh = mesh
	piece.position = at
	piece.material_override = surface
	add_child(piece)
	return piece
