extends Node
const Session=preload("res://game_session.gd")
var world: Node3D
var finishes: Array[ShaderMaterial] = []
var window_finishes: Array[ShaderMaterial] = []
var glass_finishes: Array[StandardMaterial3D] = []
var poll=0.0
var profile=-1

static func mount(city: Node3D) -> Node:
	var style=load("res://game_visual_style.gd").new(); style.name="VisualStyle"; style.world=city
	city.add_child(style); style.prepare.call_deferred(); return style

func prepare() -> void:
	# Deferred job buildings finish before the material catalogue is collected.
	if not is_inside_tree():return
	await get_tree().physics_frame
	if not is_inside_tree():return
	await get_tree().process_frame
	if not is_inside_tree():return
	while is_inside_tree() and is_instance_valid(world) and world.get("professions")!=null and not world.professions.ready_for_jobs:
		await get_tree().process_frame
	if not is_instance_valid(world) or not world.is_inside_tree(): return
	var replacements: Dictionary={}; var ground_ids: Dictionary={}; var seen: Dictionary={}
	var layout=world.get("city_layout")
	if layout!=null:
		for pair in [["mat_asphalt",0],["mat_lawn",2],["mat_concrete",1]]:
			var mat=layout.get(pair[0])
			if mat!=null: ground_ids[mat.get_instance_id()]=pair[1]
	for visual in world.find_children("*","GeometryInstance3D",true,false):
		if dynamic_actor(visual): continue
		var material: Material=visual.material_override
		if material==null: continue
		var id=material.get_instance_id()
		if visual.name=="Facades" and material is StandardMaterial3D and material.albedo_texture!=null:
			if not replacements.has(id):
				var finish=ShaderMaterial.new(); finish.shader=preload("res://game_facade_finish.gdshader")
				finish.set_shader_parameter("wall_texture",material.albedo_texture)
				replacements[id]=finish; window_finishes.append(finish)
			visual.material_override=replacements[id]; continue
		if material is ShaderMaterial:
			if material.shader!=null and material.shader.resource_path.ends_with("wet_surface.gdshader") and not seen.has(id): finishes.append(material); seen[id]=true
			continue
		if not material is StandardMaterial3D: continue
		var key=material.resource_name.to_lower()
		if key.begins_with("facade_"):
			if not replacements.has(id):
				var finish=ShaderMaterial.new(); finish.shader=preload("res://game_window_panel.gdshader")
				finish.set_shader_parameter("base_color",material.albedo_color)
				replacements[id]=finish; window_finishes.append(finish)
			visual.material_override=replacements[id]; continue
		var finish_id=int(ground_ids.get(id,-1))
		var bare_ground=visual.get_parent().name=="Ground" and material.albedo_color.g>material.albedo_color.b
		if bare_ground: finish_id=2
		if key in ["asphalt","road"]: finish_id=0
		elif key in ["paving","concrete","tile"]: finish_id=1
		elif key in ["grass","soil"]: finish_id=2
		if finish_id>=0 and not material.vertex_color_use_as_albedo:
			if not replacements.has(id):
				var finish=ShaderMaterial.new(); finish.shader=preload("res://city_surface.gdshader")
				finish.set_shader_parameter("base_color",Color("66815e") if bare_ground else material.albedo_color)
				finish.set_shader_parameter("finish",finish_id)
				replacements[id]=finish; finishes.append(finish)
			visual.material_override=replacements[id]
		elif key.begins_with("glass") and not seen.has(id):
			material.roughness=.22; material.metallic=.24
			glass_finishes.append(material); seen[id]=true
	apply_profile()
	update_finishes()

func dynamic_actor(node: Node) -> bool:
	var ancestor=node.get_parent()
	while ancestor!=null and ancestor!=world:
		if ancestor is CharacterBody3D or ancestor is AnimatableBody3D or ancestor is Skeleton3D: return true
		ancestor=ancestor.get_parent()
	return false

func environment() -> Environment:
	for property in ["environment","scene_environment","atmosphere"]:
		var result=world.get(property)
		if result is Environment: return result
	return null

func apply_profile() -> void:
	profile=Session.performance
	var view=get_viewport()
	var compatibility=RenderingServer.get_current_rendering_method()=="gl_compatibility"
	view.screen_space_aa=Viewport.SCREEN_SPACE_AA_DISABLED if compatibility else Viewport.SCREEN_SPACE_AA_FXAA
	view.msaa_3d=Viewport.MSAA_DISABLED
	if not OS.has_feature("mobile"):
		if profile==Session.HIGH_DETAIL: view.msaa_3d=Viewport.MSAA_4X
		elif profile==Session.BALANCED and compatibility: view.msaa_3d=Viewport.MSAA_2X
	var scene=environment()
	if scene!=null:
		scene.tonemap_mode=Environment.TONE_MAPPER_FILMIC
		scene.tonemap_exposure=1.03
		scene.adjustment_enabled=true; scene.adjustment_brightness=1.0; scene.adjustment_contrast=1.05; scene.adjustment_saturation=1.06
		scene.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
		if scene.sky!=null:
			scene.sky.process_mode=Sky.PROCESS_MODE_INCREMENTAL
			scene.sky.radiance_size=Sky.RADIANCE_SIZE_64 if profile==Session.HIGH_FPS else Sky.RADIANCE_SIZE_128
	for finish in finishes:
		if finish.shader.resource_path.ends_with("wet_surface.gdshader"): finish.set_shader_parameter("detail_strength",.45 if profile==Session.HIGH_FPS else 1.0)

func update_finishes() -> void:
	var holder=world.mechanics if world.get("mechanics")!=null else world
	var clock=float(holder.clock)
	var night=1.0-smoothstep(.10,.65,preload("res://game_day_cycle.gd").daylight(clock))
	var weather=holder.weather
	for finish in finishes:
		finish.set_shader_parameter("wetness",weather.wetness)
		finish.set_shader_parameter("snow_cover",weather.snow_cover)
	for finish in window_finishes: finish.set_shader_parameter("night_glow",night)
	for finish in glass_finishes:
		finish.emission_enabled=night>.01
		finish.emission=Color("d1b883")*night*.13

func _process(delta: float) -> void:
	poll-=delta
	if poll>0 or world==null: return
	poll=.5
	if profile!=Session.performance: apply_profile()
	update_finishes()
