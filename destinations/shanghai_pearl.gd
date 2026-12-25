extends Node3D

const LED_SHADER = preload("res://destinations/shanghai_pearl_led.gdshader")
const SHOW_START := 19.0 * 60.0 + 30.0
const SHOW_END := 22.0 * 60.0 + 30.0
const PALETTE := [Color("fb4291"), Color("7468ff"), Color("20d9ef"), Color("ffc170")]

var led_mesh: MeshInstance3D
var leds := ShaderMaterial.new()
var spheres: Array[StandardMaterial3D] = []
var spire_material: StandardMaterial3D
var last_light_step := -1

func install(steel: Material) -> void:
	var strips := SurfaceTool.new()
	strips.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shaft := place_mesh("CentralShaft", make_column(262.0, 8.0, 2.8), steel, Vector3.UP * 131.0)
	trace_column(strips, shaft.transform, 262.0, 8.0, 2.8, 4)
	var leg := make_column(200.0, 6.0, 3.0)
	for i in 3:
		var angle := i * TAU / 3.0
		var turn := deg_to_rad(8.0) * (i - 1)
		var support := place_mesh("Support", leg, steel, Vector3(cos(angle) * 25, 100, sin(angle) * 25))
		support.rotation = Vector3(turn, 0, turn)
		trace_column(strips, support.transform, 200.0, 6.0, 3.0, 4)
	for i in 3:
		var globe := SphereMesh.new()
		globe.radius = 25.0 - i * 5.0
		globe.height = globe.radius * 2.0
		var center := Vector3(0, 120 + i * 60, 0)
		var shell := make_cladding(Color("b56a70") if i != 1 else Color("b9b6b2"))
		spheres.append(shell)
		place_mesh("Globe", globe, shell, center)
		trace_globe(strips, center, globe.radius)
	spire_material = make_cladding(Color("c5bcae"))
	var antenna := place_mesh("Spire", make_column(120.0, 3.0, .5), spire_material, Vector3(0, 320, 0))
	trace_column(strips, antenna.transform, 120.0, 3.0, .5, 3)

	leds.shader = LED_SHADER
	led_mesh = place_mesh("EveningLights", strips.commit(), leds, Vector3.ZERO)
	led_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	led_mesh.hide()

func update_lights(minutes: float) -> void:
	var active := minutes >= SHOW_START and minutes < SHOW_END
	if not active:
		if led_mesh.visible:
			led_mesh.hide()
			for shell in spheres:
				shell.emission_enabled = false
			spire_material.emission_enabled = false
			last_light_step = -1
		return
	# Update only the materials during the show, roughly 20 times a second.
	var elapsed := minutes - SHOW_START
	var step := floori(elapsed * 25.0)
	if step == last_light_step:
		return
	last_light_step = step
	if not led_mesh.visible:
		led_mesh.show()
		for shell in spheres:
			shell.emission_enabled = true
		spire_material.emission_enabled = true
	var strength := smoothstep(0.0, 4.0, elapsed) * smoothstep(0.0, 7.0, SHOW_END - minutes)
	var phase := elapsed * .30
	var primary := show_color(elapsed / 23.0)
	var accent := show_color(elapsed / 23.0 + 1.5)
	leds.set_shader_parameter("phase", phase)
	leds.set_shader_parameter("strength", strength)
	leds.set_shader_parameter("primary", primary)
	leds.set_shader_parameter("accent", accent)
	for i in spheres.size():
		var wave := .5 + .5 * sin(phase - i * 1.45)
		spheres[i].emission = primary.lerp(accent, wave)
		spheres[i].emission_energy_multiplier = (.25 + .50 * wave) * strength
	spire_material.emission = accent
	spire_material.emission_energy_multiplier = .4 * strength

func show_color(phase: float) -> Color:
	var section := floori(phase)
	var blend := smoothstep(.12, .92, phase - section)
	return PALETTE[section % PALETTE.size()].lerp(PALETTE[(section + 1) % PALETTE.size()], blend)

func make_cladding(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = .37
	return material

func make_column(height: float, bottom: float, top: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.height = height
	mesh.bottom_radius = bottom
	mesh.top_radius = top
	mesh.radial_segments = 20
	mesh.rings = 0
	return mesh

func place_mesh(label: String, mesh: Mesh, material: Material, at: Vector3) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	visual.name = label
	visual.mesh = mesh
	visual.material_override = material
	visual.position = at
	add_child(visual)
	return visual

func trace_globe(surface: SurfaceTool, center: Vector3, radius: float) -> void:
	for latitude in [-.56, -.29, -.10, .10, .29, .56]:
		var low: float = latitude * radius - .46
		var high: float = latitude * radius + .46
		var low_radius := sqrt(radius * radius - low * low) + .23
		var high_radius := sqrt(radius * radius - high * high) + .23
		for segment in 80:
			var start := segment * TAU / 80.0
			var end := (segment + (.72 if segment % 4 == 3 else 1.0)) * TAU / 80.0
			add_strip(surface,
				center + Vector3(cos(start) * low_radius, low, sin(start) * low_radius),
				center + Vector3(cos(end) * low_radius, low, sin(end) * low_radius),
				center + Vector3(cos(end) * high_radius, high, sin(end) * high_radius),
				center + Vector3(cos(start) * high_radius, high, sin(start) * high_radius))

func trace_column(surface: SurfaceTool, frame: Transform3D, height: float, bottom: float, top: float, count: int) -> void:
	for i in count:
		var angle := i * TAU / count
		var left := Vector3(cos(angle - .09), 0, sin(angle - .09))
		var right := Vector3(cos(angle + .09), 0, sin(angle + .09))
		var base := Vector3.DOWN * (height * .5 - .1)
		var tip := -base
		add_strip(surface,
			frame * (base + left * (bottom + .14)), frame * (base + right * (bottom + .14)),
			frame * (tip + right * (top + .14)), frame * (tip + left * (top + .14)))

func add_strip(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for point in [a, b, c, a, c, d]:
		surface.add_vertex(point)
