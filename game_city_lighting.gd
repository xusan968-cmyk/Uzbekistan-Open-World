extends Node3D

# Static fixtures are batched by block. Only a small nearby pool casts light.
var world: Node3D
var cells: Dictionary = {}
var pool: Array[SpotLight3D] = []
var glow: StandardMaterial3D
var wait := 0.0
var night := -1.0
var fixture_count := 0

static func mount(city: Node3D) -> Node:
	var lights = load("res://game_city_lighting.gd").new()
	lights.name = "CityStreetLighting"; lights.world = city; city.add_child(lights)
	return lights

func _ready() -> void:
	build.call_deferred()

func add_road(points: PackedVector2Array,width: float) -> void:
	for i in range(1,points.size()):
		var a := points[i-1]; var b := points[i]; var length := a.distance_to(b)
		if length<22: continue
		var forward := (b-a).normalized(); var normal := Vector2(-forward.y,forward.x)
		var count := maxi(1,floori(length/42))
		for j in count:
			var side := 1.0 if j%2==0 else -1.0
			var at := a.lerp(b,(j+.5)/count)+normal*(width*.5+1.9)*side
			var key := Vector2i(floori(at.x/128),floori(at.y/128))
			if not cells.has(key): cells[key] = []
			var duplicate := false
			for existing in cells[key]:
				if Vector2(existing.x,existing.z).distance_squared_to(at)<16*16: duplicate = true; break
			if not duplicate: cells[key].append(Vector3(at.x,.15,at.y))

func build() -> void:
	if not is_instance_valid(world) or not world.is_inside_tree(): return
	var data = world.get("data")
	if data is Dictionary and data.has("roads"):
		for road in data.roads:
			if road[2] not in ["residential","tertiary","secondary","primary","unclassified","living_street"]: continue
			var points := PackedVector2Array()
			for at in road[5]: points.append(Vector2(at[1],at[2]))
			add_road(points,float(road[3]))
	else:
		var chart = world.hud.phone.chart
		if chart.get("streets")!=null:
			for road in chart.streets: add_road(road,14)
		elif world.scene_file_path.contains("shanghai"):
			# Shanghai's existing city grid, excluding the river strip.
			for x in [-800,-600,-400,-200,200,400,600,800]: add_road(PackedVector2Array([Vector2(x,-820),Vector2(x,820)]),14)
			for z in [-800,-600,-400,-200,0,200,400,600,800]:
				add_road(PackedVector2Array([Vector2(-820,z),Vector2(-185,z)]),14)
				add_road(PackedVector2Array([Vector2(185,z),Vector2(820,z)]),14)
	var metal := StandardMaterial3D.new(); metal.albedo_color = Color("354653"); metal.roughness = .7
	glow = StandardMaterial3D.new(); glow.albedo_color = Color("ffdda5")
	glow.emission_enabled = true; glow.emission = Color("ffce85"); glow.emission_energy_multiplier = 0
	for key in cells:
		var at := Vector3(key.x*128,0,key.y*128)
		var poles: Array[Transform3D] = []; var heads: Array[Transform3D] = []; var bulbs: Array[Transform3D] = []
		for point in cells[key]:
			fixture_count += 1
			poles.append(Transform3D(Basis.IDENTITY,point-at+Vector3(0,3.5,0)))
			heads.append(Transform3D(Basis.IDENTITY,point-at+Vector3(0,7,0)))
			bulbs.append(Transform3D(Basis.IDENTITY,point-at+Vector3(0,6.88,0)))
		batch(Vector3(.16,7,.16),metal,poles,at)
		batch(Vector3(.8,.16,.48),metal,heads,at)
		batch(Vector3(.65,.05,.36),glow,bulbs,at)
	var mobile := OS.has_feature("android") or "--touch-preview" in OS.get_cmdline_user_args()
	for i in (8 if mobile else 12):
		var light := SpotLight3D.new(); light.name = "NearbyStreetLight%d" % i
		light.rotation_degrees.x = -90; light.spot_range = 19; light.spot_angle = 68
		light.spot_attenuation = .7; light.light_color = Color("ffddaa"); light.light_energy = 3.2
		light.shadow_enabled = false; light.distance_fade_enabled = true
		light.distance_fade_begin = 55; light.distance_fade_length = 18; light.hide()
		add_child(light); pool.append(light)
	refresh()

func batch(size: Vector3,material: Material,poses: Array[Transform3D],at: Vector3) -> void:
	var mesh := BoxMesh.new(); mesh.size = size; mesh.material = material
	var instance := MultiMeshInstance3D.new(); instance.multimesh = MultiMesh.new()
	instance.multimesh.transform_format = MultiMesh.TRANSFORM_3D; instance.multimesh.mesh = mesh
	instance.multimesh.instance_count = poses.size()
	for i in poses.size(): instance.multimesh.set_instance_transform(i,poses[i])
	instance.position = at; instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.visibility_range_end = 260; instance.visibility_range_end_margin = 25
	add_child(instance)

func _process(delta: float) -> void:
	wait -= delta
	if wait>0: return
	wait = .5; refresh()

func refresh() -> void:
	if glow==null: return
	var clock = world.get_node_or_null("DayCycle")
	if clock==null: return
	var dusk := 1.0-smoothstep(.18,.65,clock.daylight(float(clock.holder.get("clock"))))
	if absf(dusk-night)>.01: glow.emission_energy_multiplier = dusk*2.4; night = dusk
	if dusk<.03:
		for light in pool: light.hide()
		return
	var origin: Vector3 = world.controlled_position()
	var center := Vector2i(floori(origin.x/128),floori(origin.z/128))
	var candidates: Array[Vector3] = []
	for x in range(center.x-1,center.x+2):
		for z in range(center.y-1,center.y+2):
			for point in cells.get(Vector2i(x,z),[]):
				if point.distance_squared_to(origin)<70*70: candidates.append(point)
	candidates.sort_custom(func(a,b): return a.distance_squared_to(origin)<b.distance_squared_to(origin))
	for i in pool.size():
		pool[i].visible = i<candidates.size()
		if i<candidates.size():
			pool[i].global_position = candidates[i]+Vector3.UP*6.8
			pool[i].light_energy = dusk*3.2
