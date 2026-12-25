extends RefCounted

const Glass = preload("res://game_damaged_glass.gdshader")
const GLASS_CRACKED = 125
const GLASS_SHATTERED = 76
const IGNITION = 34
const DAMAGE_PER_SECOND = 5.0
static var cracked: ShaderMaterial
static var shattered: ShaderMaterial
static var fire_quad: QuadMesh
var visual: Node3D
var smoke: CPUParticles3D
var flame: CPUParticles3D
var windows: Array[Dictionary] = []
var glass_state = 0
var burn_progress = 0.0
var engine_at=Vector3(0,.93,-1.42)
var glass_height=1.13
var glass_width=.72

func bind(body: Node3D) -> void:
	visual = body
	var wheel=body.find_child("Wheel_FL",true,false) as Node3D
	if wheel!=null:
		engine_at.z=wheel.position.z
		glass_width=absf(wheel.position.x)
		if absf(engine_at.z)<.9:
			engine_at=Vector3(0,.76,-1.18)
			glass_height=1.37

func sync(condition: int, smoke_limit: int, exhaust: Callable, visible: bool = true) -> void:
	var next_glass = 2 if condition<=GLASS_SHATTERED else int(condition<=GLASS_CRACKED)
	if next_glass!=glass_state:
		update_glass(next_glass)
		glass_state = next_glass
	var smoldering = visible and condition<=smoke_limit
	if smoldering and smoke==null:
		smoke = exhaust.call()
		smoke.position=engine_at-Vector3.UP*.09
		visual.add_child(smoke)
	if smoke!=null: smoke.emitting = smoldering
	var burning = visible and on_fire(condition)
	if burning and flame==null:
		flame = make_flames()
		flame.position=engine_at
		visual.add_child(flame)
	if flame!=null: flame.emitting = burning
	if not on_fire(condition): burn_progress = 0.0

func burn_loss(delta: float, condition: int) -> int:
	if not on_fire(condition): return 0
	burn_progress += delta*DAMAGE_PER_SECOND
	var loss = floori(burn_progress)
	burn_progress -= loss
	return loss

static func on_fire(condition: int) -> bool:
	return condition>0 and condition<=IGNITION

func update_glass(next_glass: int) -> void:
	if windows.is_empty() and next_glass>0:
		for node in visual.find_children("*","MeshInstance3D",true,false):
			if node.mesh==null:continue
			for surface in range(node.mesh.get_surface_count()):
				var material: Material = node.mesh.surface_get_material(surface)
				if material!=null and material.resource_name.to_lower().contains("glass"):
					windows.append({"mesh":node,"index":surface,"original":node.get_meta("intact_glass_"+str(surface),node.get_surface_override_material(surface))})
	if cracked==null:
		cracked = ShaderMaterial.new()
		cracked.shader = Glass
		shattered = cracked.duplicate() as ShaderMaterial
		shattered.set_shader_parameter("shattered",true)
	for window in windows:
		window["mesh"].set_surface_override_material(window["index"],
			window["original"] if next_glass==0 else cracked if next_glass==1 else shattered)
	if next_glass==2 and not windows.is_empty() and visual.is_visible_in_tree() and visual.is_node_ready():
		for side in [-1,1]:scatter_shards(side)

static var shard:PrismMesh
func scatter_shards(side:int) -> void:
	if shard==null:
		shard=PrismMesh.new()
		shard.size=Vector3(.041,.059,.009)
		var tint=StandardMaterial3D.new()
		tint.albedo_color=Color("b5e0ee")
		tint.metallic=.58
		tint.roughness=.12
		shard.material=tint
	var bits=CPUParticles3D.new()
	bits.one_shot=true
	bits.amount=14
	bits.mesh=shard
	bits.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bits.lifetime=.52
	bits.explosiveness=.97
	bits.position=Vector3(side*glass_width,glass_height,engine_at.z*.36)
	bits.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX
	bits.emission_box_extents=Vector3(.03,.13,.35)
	bits.direction=Vector3(side,.35,0)
	bits.spread=50
	bits.initial_velocity_min=.9
	bits.initial_velocity_max=2.7
	bits.angular_velocity_max=540
	bits.gravity=Vector3.DOWN*11
	bits.finished.connect(bits.queue_free)
	visual.add_child(bits)
	bits.restart()

static func make_flames() -> CPUParticles3D:
	if fire_quad==null:
		var rim = Gradient.new()
		rim.offsets = PackedFloat32Array([0.0,.30,.64,1.0])
		rim.colors = PackedColorArray([Color("fff4b0"),Color("ffbd46"),Color(1,.25,.04,.74),Color(1,.08,0,0)])
		var heat = GradientTexture2D.new()
		heat.width = 48
		heat.height = 48
		heat.gradient = rim
		heat.fill = GradientTexture2D.FILL_RADIAL
		heat.fill_from = Vector2(.5,.5)
		heat.fill_to = Vector2(.96,.5)
		var ink = StandardMaterial3D.new()
		ink.albedo_texture = heat
		ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ink.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		fire_quad = QuadMesh.new()
		fire_quad.size = Vector2(.69,1.12)
		fire_quad.material = ink
	var fire = CPUParticles3D.new()
	fire.emitting = false
	fire.position = Vector3(0,.93,-1.42)
	fire.amount = 18
	fire.lifetime = .68
	fire.preprocess = .22
	fire.direction = Vector3.UP
	fire.spread = 24
	fire.gravity = Vector3(.17,.91,0)
	fire.initial_velocity_min = .52
	fire.initial_velocity_max = 1.58
	fire.scale_amount_min = .42
	fire.scale_amount_max = 1.06
	fire.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	fire.emission_box_extents = Vector3(.37,.12,.27)
	fire.mesh = fire_quad
	fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return fire

