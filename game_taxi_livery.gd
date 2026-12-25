extends RefCounted
const YELLOW=Color("ffd21c")
static func apply(visual: Node3D) -> void:
	if visual.has_meta("yellow_taxi"):return
	var changed=[]
	for mesh in visual.find_children("*","MeshInstance3D",true,false):
		if mesh.mesh==null:continue
		for surface in mesh.mesh.get_surface_count():
			var material=mesh.get_active_material(surface)
			if not material is StandardMaterial3D:continue
			var label=material.resource_name.to_lower()
			if not ("paint" in label or "body" in label or "patrol panel" in label):continue
			changed.append({"mesh":mesh,"surface":surface,"old":mesh.get_surface_override_material(surface)})
			var yellow=material.duplicate();yellow.albedo_color=YELLOW;yellow.resource_name="FFC Taxi Paint";mesh.set_surface_override_material(surface,yellow)
	visual.set_meta("yellow_taxi",changed)
static func restore(visual: Node3D) -> void:
	for piece in visual.get_meta("yellow_taxi",[]):
		if is_instance_valid(piece.mesh):piece.mesh.set_surface_override_material(piece.surface,piece.old)
	visual.remove_meta("yellow_taxi")
