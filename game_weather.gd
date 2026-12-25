extends Node3D

const Motion = preload("res://game_motion.gd")
const Radio = preload("res://game_radio.gd")
const NAMES = ["Ясно","Облачно","Дождь","После дождя","Снег","Снегопад"]
const FERGANA_DURATIONS = [155.0,75.0,128.0,55.0,24.0]
const MOSCOW_DURATIONS = [68.0,65.0,33.0,31.0,126.0,132.0]
const MOSCOW_START = 214.0
const CLOUD = [0.0,.67,1.0,.46,.76,.96]
const RAIN = [0.0,0.0,1.0,0.0,0.0,0.0]
const SNOW = [0.0,0.0,0.0,0.0,.60,1.0]
const WET = [0.0,0.0,1.0,.63,0.0,0.0]

var schedule = FERGANA_DURATIONS
var cycle_duration = 437.0
var winter = false
var elapsed = 0.0
var phase = 0
var cloudiness = 0.0
var rain_amount = 0.0
var wetness = 0.0
var covered = false
var roof_poll = 0.0
var camera: Camera3D
var rain: CPUParticles3D
var streak_material: StandardMaterial3D
var rain_sound: AudioStreamPlayer
var flurries: CPUParticles3D
var flake_material: StandardMaterial3D
var snow_amount = 0.0
var snow_cover = 0.0

func install(view_camera: Camera3D,cold_city: bool = false) -> void:
	camera = view_camera
	winter = cold_city
	if winter:
		schedule = MOSCOW_DURATIONS
		cycle_duration = 455.0
		set_elapsed(MOSCOW_START,true)
	rain = CPUParticles3D.new()
	rain.name = "Rain"
	rain.emitting = false
	rain.amount = 760
	rain.lifetime = 1.18
	rain.randomness = .11
	rain.local_coords = false
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(7.5,4.3,9.0)
	rain.direction = Vector3(.13,-1.0,.07).normalized()
	rain.spread = 3.0
	rain.gravity = Vector3(0,-8,0)
	rain.initial_velocity_min = 12.0
	rain.initial_velocity_max = 17.0
	rain.scale_amount_min = .72
	rain.scale_amount_max = 1.45
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var streak = QuadMesh.new()
	streak.size = Vector2(.020,.32)
	streak_material = StandardMaterial3D.new()
	streak_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	streak_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	streak_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var rain_texture = Image.create(16,64,false,Image.FORMAT_RGBA8)
	for y in 64:
		for x in 16:
			var across = pow(maxf(0,1.0-absf((x-7.5)/7.5)),2)
			var along = sin(PI*float(y)/63.0)
			rain_texture.set_pixel(x,y,Color(1,1,1,across*along))
	streak_material.albedo_texture = ImageTexture.create_from_image(rain_texture)
	streak.material = streak_material
	rain.mesh = streak
	add_child(rain)
	rain_sound = AudioStreamPlayer.new()
	rain_sound.volume_db = -46.0
	add_child(rain_sound)
	flurries = CPUParticles3D.new()
	flurries.name = "Snowflakes"
	flurries.emitting = false
	flurries.amount = 680 if winter else 255
	flurries.lifetime = 4.1
	flurries.local_coords = false
	flurries.randomness = .38
	flurries.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	flurries.emission_box_extents = Vector3(15.0,4.4,15.0)
	flurries.gravity = Vector3(.32,-.61,.12)
	flurries.direction = Vector3(.62,-1.0,.16).normalized()
	flurries.spread = 27.0
	flurries.initial_velocity_min = .75
	flurries.initial_velocity_max = 2.3
	flurries.scale_amount_min = .47
	flurries.scale_amount_max = 1.38
	flurries.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var flake = SphereMesh.new()
	flake.height = .107
	flake.radius = .055
	flake.radial_segments = 5
	flake.rings = 1
	flake_material = StandardMaterial3D.new()
	flake_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flake_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flake.material = flake_material
	flurries.mesh = flake
	add_child(flurries)

func set_particle_budget(economy: bool) -> void:
	var rain_count = 365 if economy else 760
	var snow_count = (320 if winter else 128) if economy else (680 if winter else 255)
	if rain.amount!=rain_count: rain.amount = rain_count
	if flurries.amount!=snow_count: flurries.amount = snow_count

func label() -> String:
	return NAMES[phase]

func forecast() -> String:
	return NAMES[(phase+1)%schedule.size()]

func set_elapsed(seconds: float, immediate: bool = false) -> void:
	elapsed = fposmod(seconds,cycle_duration) if is_finite(seconds) else 0.0
	var end = 0.0
	for i in range(schedule.size()):
		end += schedule[i]
		if elapsed<end:
			phase = i
			break
	if immediate:
		cloudiness = CLOUD[phase]
		rain_amount = RAIN[phase]
		wetness = WET[phase]
		snow_amount = snowfall()
		snow_cover = desired_cover()

func advance(delta: float) -> bool:
	set_elapsed(elapsed+delta)
	var old_cloud = cloudiness
	var old_wet = wetness
	var old_cover = snow_cover
	cloudiness = move_toward(cloudiness,CLOUD[phase],delta*.095)
	rain_amount = move_toward(rain_amount,RAIN[phase],delta*.13)
	wetness = move_toward(wetness,1.0 if phase==2 else 0.0,delta*(.056 if phase==2 else .012))
	snow_amount = move_toward(snow_amount,snowfall(),delta*.19)
	snow_cover = move_toward(snow_cover,desired_cover(),delta*(.041 if snow_amount>.05 else .008))
	if rain_amount>.005 or rain.emitting:
		rain.global_position = camera.global_position-camera.global_basis.z*5.2+Vector3.UP*6.8
		rain.emitting = rain_amount>.08 and not covered
		streak_material.albedo_color = Color(.75,.85,.96,.70*rain_amount)
	if snow_amount>.005 or flurries.emitting:
		flurries.global_position = camera.global_position-camera.global_basis.z*6.0+Vector3.UP*3.4
		flurries.emitting = snow_amount>.054 and not covered
		flake_material.albedo_color = Color(.87,.94,1.0,.82*snow_amount)
	update_audio()
	return not is_equal_approx(old_cloud,cloudiness) or not is_equal_approx(old_wet,wetness) or not is_equal_approx(old_cover,snow_cover)

func snowfall() -> float:
	return SNOW[phase]*(1.0 if winter else .54)

func desired_cover() -> float:
	if winter:
		return [.66,.78,.52,.63,.93,1.0][phase]
	return .22 if phase==4 else 0.0

func _physics_process(delta: float) -> void:
	if (rain_amount<=.02 and snow_amount<=.02) or camera==null:
		return
	roof_poll -= delta
	if roof_poll<=0:
		roof_poll = .22
		var point = camera.global_position
		var query = PhysicsRayQueryParameters3D.create(point,point+Vector3.UP*9.0,Motion.WORLD)
		covered = not get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func update_audio() -> void:
	if rain_amount<=.005:
		if rain_sound.playing:
			rain_sound.stop()
		return
	if rain_sound.stream==null:
		rain_sound.stream = Radio.looping_wave("res://assets/audio/rain.wav")
	if rain_sound.stream!=null:
		rain_sound.volume_db = lerpf(-47.0,-25.0,rain_amount)-(9.0 if covered else 0.0)
		if not rain_sound.playing:
			rain_sound.play()

func shade(city: Node3D,time_index: int) -> void:
	tint_lighting(city.sky_material,city.sun,city.world_env,time_index)
	for finish in city.surface_finishes.values():
		finish.set_shader_parameter("wetness",wetness)
		finish.set_shader_parameter("snow_cover",snow_cover)

func tint_lighting(sky: ProceduralSkyMaterial,sun: DirectionalLight3D,environment: Environment,time_index: int) -> void:
	var night = time_index==2
	var storm_sky = Color("343c4e") if night else Color("748491")
	var winter_sky = Color("47536a") if night else Color("aebbc7")
	storm_sky = storm_sky.lerp(winter_sky,snow_amount*.83)
	sky.sky_top_color = sky.sky_top_color.lerp(storm_sky,cloudiness*.87)
	sky.sky_horizon_color = sky.sky_horizon_color.lerp(storm_sky.lightened(.19),cloudiness*.78)
	sky.ground_horizon_color = sky.sky_horizon_color
	sun.light_energy *= 1.0-cloudiness*.60
	environment.ambient_light_color = environment.ambient_light_color.lerp(Color("9fb2c2"),cloudiness*.58)
	environment.fog_light_color = environment.fog_light_color.lerp(storm_sky,cloudiness*.62)
	# Absolute density: repeated lighting updates must never accumulate fog.
	environment.fog_density = (.00063 if night else .00046)+cloudiness*.00020+snow_amount*.00035
