extends Node
const Session = preload("res://game_session.gd")
const CELL := 64.0
var sun: DirectionalLight3D
var tree_visuals: Array[GeometryInstance3D] = []
var profile := -1
var poll := 0.0
var split_instances := 0
var split_groups := 0
var original_bias := .1
var original_normal_bias := 2.0

static func mount(world: Node3D, sunlight: DirectionalLight3D) -> Node:
	var controller = load("res://game_render_budget.gd").new()
	controller.name = "RenderBudget"
	controller.sun = sunlight
	if sunlight != null:
		controller.original_bias = sunlight.shadow_bias
		controller.original_normal_bias = sunlight.shadow_normal_bias
	world.add_child(controller)
	controller.prepare(world)
	controller.apply_profile()
	return controller

static func scale_for_profile() -> float:
	# Desktop ANGLE testing showed an expensive extra scaling pass. Native is faster there.
	if not OS.has_feature("mobile"): return 1.0
	return [.75, .83, 1.0][Session.performance]

func prepare(world: Node3D) -> void:
	for visual in world.find_children("*", "MultiMeshInstance3D", true, false):
		if visual.has_meta("streamed_tree"): continue
		var finish: Material = visual.material_override
		var tree: bool = "tree" in String(visual.name).to_lower() or (finish != null and finish.resource_name in ["foliage", "foliage_light"])
		if not tree or visual.multimesh == null: continue
		split_tree_batch(visual)

func split_tree_batch(original: MultiMeshInstance3D) -> void:
	var source := original.multimesh
	var groups: Dictionary = {}
	var count := source.instance_count if source.visible_instance_count < 0 else source.visible_instance_count
	for i in count:
		var pose := source.get_instance_transform(i)
		var cell := Vector2i(floori(pose.origin.x / CELL), floori(pose.origin.z / CELL))
		if not groups.has(cell): groups[cell] = []
		groups[cell].append(i)
	if count < 8 or groups.size() < 2:
		tree_visuals.append(original)
		original.set_meta("budget_original_shadow", original.cast_shadow)
		return
	for cell: Vector2i in groups:
		var indices: Array = groups[cell]
		var origin := Vector3((cell.x + .5) * CELL, 0, (cell.y + .5) * CELL)
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_colors = source.use_colors
		batch.use_custom_data = source.use_custom_data
		batch.mesh = source.mesh
		batch.instance_count = indices.size()
		for slot in indices.size():
			var index: int = indices[slot]
			var pose := source.get_instance_transform(index)
			pose.origin -= origin
			batch.set_instance_transform(slot, pose)
			if source.use_colors: batch.set_instance_color(slot, source.get_instance_color(index))
			if source.use_custom_data: batch.set_instance_custom_data(slot, source.get_instance_custom_data(index))
		var part := MultiMeshInstance3D.new()
		part.name = "TreeCell_%d_%d" % [cell.x, cell.y]
		part.position = origin
		part.multimesh = batch
		part.material_override = original.material_override
		part.material_overlay = original.material_overlay
		part.layers = original.layers
		part.cast_shadow = original.cast_shadow
		# Use bounded per-cell visibility, preserving unlimited visibility where requested.
		part.visibility_range_end = original.visibility_range_end
		part.visibility_range_end_margin = original.visibility_range_end_margin
		part.set_meta("budget_original_shadow", original.cast_shadow)
		original.add_child(part)
		tree_visuals.append(part)
		split_groups += 1
	# Keep the transform/material owner and all colliders; replace only the visual batch.
	original.multimesh = null
	split_instances += count

func apply_profile() -> void:
	profile = Session.performance
	get_viewport().scaling_3d_scale = scale_for_profile()
	if sun != null:
		sun.shadow_bias = original_bias if profile == Session.HIGH_DETAIL else maxf(original_bias, .10)
		sun.shadow_normal_bias = original_normal_bias if profile == Session.HIGH_DETAIL else maxf(original_normal_bias, 1.5)
		sun.directional_shadow_max_distance = [40.0,70.0,140.0][profile]
		sun.directional_shadow_mode = [DirectionalLight3D.SHADOW_ORTHOGONAL,DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS,DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS][profile]
	for tree in tree_visuals:
		if not is_instance_valid(tree): continue
		tree.cast_shadow = int(tree.get_meta("budget_original_shadow")) if profile == Session.HIGH_DETAIL else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _process(delta: float) -> void:
	poll -= delta
	if poll > 0: return
	poll = .3
	if profile != Session.performance: apply_profile()
