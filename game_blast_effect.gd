extends Node3D

static var sphere: SphereMesh
static var wave: TorusMesh
static var grenade_body: CapsuleMesh
static var grenade_band: CylinderMesh
static var cap: BoxMesh
static var finish_cache: Dictionary = {}
static var sound: AudioStreamWAV
static var detailed_grenade: PackedScene

static func grenade_model() -> Node3D:
	if detailed_grenade==null: detailed_grenade=load("res://assets/weapons/grenade.glb") as PackedScene
	if detailed_grenade!=null: return detailed_grenade.instantiate() as Node3D
	if grenade_body==null:
		grenade_body = CapsuleMesh.new()
		grenade_body.radius = .047
		grenade_body.height = .124
		grenade_body.radial_segments = 12
		grenade_body.rings = 5
		grenade_band = CylinderMesh.new()
		grenade_band.top_radius = .0475
		grenade_band.bottom_radius = .0475
		grenade_band.height = .012
		grenade_band.radial_segments = 12
		cap = BoxMesh.new()
		cap.size = Vector3(.061,.022,.045)
	var model = Node3D.new()
	model.name = "Grenade"
	for detail in [[grenade_body,Vector3.ZERO,Color("57684a")],[grenade_band,Vector3.UP*.020,Color("c3a579")],[cap,Vector3.UP*.061,Color("35424a")]]:
		var mesh = MeshInstance3D.new()
		mesh.mesh = detail[0]
		mesh.position = detail[1]
		var tint: Color = detail[2]
		if not finish_cache.has(tint):
			var finish = StandardMaterial3D.new()
			finish.albedo_color = tint
			finish.roughness = .74
			finish_cache[tint] = finish
		mesh.material_override = finish_cache[tint]
		model.add_child(mesh)
	return model

func play(at: Vector3, size: float) -> void:
	global_position = at
	if sphere==null:
		sphere = SphereMesh.new()
		sphere.radial_segments = 10
		sphere.rings = 5
		wave = TorusMesh.new()
		wave.inner_radius = .465
		wave.outer_radius = .50
		wave.rings = 24
		wave.ring_segments = 6
	var amber = Color(1,.39,.09,.96)
	var flash = piece(sphere,Vector3.ZERO,Color(1,.90,.62,1.0),.26)
	animate_piece(flash,Vector3.UP*.38,size*.63,.23)
	var ring = piece(wave,Vector3.UP*.09,Color(1,.66,.27,.67),.44)
	animate_piece(ring,Vector3.UP*.21,size*1.70,.37)
	var random = RandomNumberGenerator.new()
	random.seed = hash(at)
	for i in range(9):
		var angle = TAU*i/9+random.randf_range(-.17,.17)
		var radial = Vector3(cos(angle),random.randf_range(.18,.73),sin(angle))
		var embers = piece(sphere,radial*.22,amber.lerp(Color(1,.68,.24,.88),random.randf()),random.randf_range(.14,.45))
		animate_piece(embers,radial*size*random.randf_range(.38,.69),size*random.randf_range(.19,.44),.27+random.randf_range(.03,.17))
		var smoke = piece(sphere,radial*.43,Color(.23,.23,.24,.47),random.randf_range(.31,.61))
		animate_piece(smoke,(radial+Vector3.UP*.48)*size*.68,size*random.randf_range(.37,.56),.83+random.randf_range(.14,.52))
	var light = OmniLight3D.new()
	light.light_color = Color("ffb054")
	light.omni_range = size*2.8
	light.light_energy = 2.0
	add_child(light)
	create_tween().tween_property(light,"light_energy",0.0,.26)
	var boom = AudioStreamPlayer3D.new()
	if sound==null:
		sound = explosion_sound()
	boom.stream = sound
	boom.unit_size = 13
	boom.max_distance = 115
	boom.volume_db = -6
	add_child(boom)
	boom.play()
	create_tween().tween_interval(1.45).finished.connect(queue_free)

func piece(mesh: Mesh, offset: Vector3, tint: Color, width: float) -> MeshInstance3D:
	var item = MeshInstance3D.new()
	item.mesh = mesh
	item.position = offset
	item.scale = Vector3.ONE*width
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var surface = StandardMaterial3D.new()
	surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	surface.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	surface.albedo_color = tint
	item.material_override = surface
	add_child(item)
	return item

func animate_piece(item: MeshInstance3D, target: Vector3, width: float, duration: float) -> void:
	var motion = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	motion.tween_property(item,"position",target,duration)
	motion.tween_property(item,"scale",Vector3.ONE*width,duration*.73)
	motion.tween_property(item.material_override,"albedo_color:a",0.0,duration*.67).set_delay(duration*.33)
	motion.finished.connect(item.queue_free)

static func explosion_sound() -> AudioStreamWAV:
	var random = RandomNumberGenerator.new()
	random.seed = 4216
	var samples = PackedByteArray()
	samples.resize(22050)
	var low = 0.0
	for i in range(samples.size()/2):
		var t = i/22050.0
		var noise = random.randf_range(-1,1)
		low = lerpf(low,noise,.085)
		var thump = sin(TAU*(78*t-34*t*t))*exp(-t*13.0)*.39
		var value = thump+low*exp(-t*7.2)*.92+noise*exp(-t*62)*.34
		samples.encode_s16(i*2,roundi(clampf(value,-1,1)*29400))
	var wav = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	wav.data = samples
	return wav
