extends Node3D

var value = 0
var lived = 0.0
var bundle: MeshInstance3D
static var bundle_mesh: ArrayMesh

func assemble(amount: int) -> void:
	value = amount
	if bundle_mesh==null: bundle_mesh = make_bundle()
	bundle = MeshInstance3D.new()
	bundle.mesh = bundle_mesh
	bundle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bundle)
	var amount_label = Label3D.new()
	amount_label.text = "$%d" % value
	amount_label.position.y = .48
	amount_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	amount_label.modulate = Color("a1f0a9")
	amount_label.font_size = 28
	amount_label.pixel_size = .006
	add_child(amount_label)

func hover(delta: float) -> void:
	lived += delta
	bundle.rotation.y += delta*1.8
	bundle.position.y = .12 + sin(lived*3)*.07

static func make_bundle() -> ArrayMesh:
	var mesh = ArrayMesh.new()
	for belt in [false,true]:
		var finish = StandardMaterial3D.new()
		finish.albedo_color = Color("e9d3a5") if belt else Color("6db37b")
		finish.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var box = BoxMesh.new()
		box.size = Vector3(.10,.086,.235) if belt else Vector3(.32,.074,.22)
		var surface = SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		surface.set_material(finish)
		surface.append_from(box,0,Transform3D.IDENTITY)
		surface.commit(mesh)
	return mesh
