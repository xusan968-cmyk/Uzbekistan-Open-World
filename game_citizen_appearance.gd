extends RefCounted
static var faces: Dictionary = {}
static var uniform_mesh: Mesh
static var uniform_material: StandardMaterial3D

static func apply(avatar: Node3D,police: bool,identity: int) -> void:
	if avatar.has_meta("imported_character"): return
	if avatar.has_meta("principal_cast"): return
	var head=avatar.upper_geometry.get_node_or_null("Head")
	if head!=null:
		var key=[avatar.skin_color,posmod(identity,4)]
		if not faces.has(key):
			var material=ShaderMaterial.new(); material.shader=preload("res://game_citizen_face.gdshader")
			material.set_shader_parameter("skin_color",avatar.skin_color)
			material.set_shader_parameter("identity",float(posmod(identity,4)))
			faces[key]=material
		head.material_override=faces[key]
	if not police: return
	if uniform_mesh==null:
		var shapes=preload("res://game_human_shapes.gd")
		var parts=[]
		for item in [[Vector3(-.105,1.345,.145),Vector3(.034,.045,.012),Color("c5ad5f")],
			[Vector3(.10,1.37,.15),Vector3(.04,.07,.025),Color("26333c")],
			[Vector3(.10,1.425,.15),Vector3(.005,.06,.005),Color("141c25")],
			[Vector3(0,1.055,0),Vector3(.32,.035,.19),Color("18232c")]]:
			var cube=BoxMesh.new(); cube.size=item[1]
			parts.append([cube,Transform3D(Basis.IDENTITY,item[0]),item[2]])
		uniform_mesh=shapes.merge(parts,true)
		uniform_material=StandardMaterial3D.new(); uniform_material.vertex_color_use_as_albedo=true; uniform_material.roughness=.68
	var detail=MeshInstance3D.new(); detail.name="PatrolBadgeRadioBelt"; detail.mesh=uniform_mesh; detail.material_override=uniform_material
	detail.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; detail.visibility_range_end=28
	avatar.upper_geometry.add_child(detail)
