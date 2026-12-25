extends RefCounted
## Shared imported PBR materials; no duplicated material work during movement.
static var cache: Dictionary = {}

static func apply(root: Node3D,kind: String) -> void:
	if root.has_meta("ffc_prop_finish"): return
	root.set_meta("ffc_prop_finish",true)
	for mesh in root.find_children("*","MeshInstance3D",true,false):
		if mesh.mesh==null: continue
		for index in mesh.mesh.get_surface_count():
			var original=mesh.get_active_material(index)
			if not original is StandardMaterial3D: continue
			var key=[original.get_instance_id(),kind]
			if not cache.has(key):
				var material=original.duplicate() as StandardMaterial3D
				var name=material.resource_name.to_lower()
				material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				if kind=="car":
					if name=="trim" or name=="traffic":
						material.vertex_color_use_as_albedo=true
						material.vertex_color_is_srgb=false
					if name.contains("paint") or name.contains("patrol panel"):
						material.metallic=.32; material.roughness=.25
						material.clearcoat_enabled=true; material.clearcoat=.65; material.clearcoat_roughness=.17
					elif name.contains("glass"):
						material.roughness=.12; material.metallic=.22; material.metallic_specular=.65
					elif name.contains("trim"): material.roughness=.82
				else:
					# Keep the atlas metal/roughness maps and all original UVs.
					material.roughness=clampf(material.roughness,.48,.82)
					material.metallic_specular=.48
				cache[key]=material
			mesh.set_surface_override_material(index,cache[key])
