extends Node

# Keep the existing 0..1800 save/network phase. One complete cycle is 1200 real seconds.
const PERIOD := 1800.0
const REAL_SECONDS := 1200.0
var city: Node3D
var holder: Object
var stamp := 0
var light_wait := 0.0
var previous_light := -1.0
var previous_weather := -1

static func mount(world: Node3D) -> Node:
	var clock = load("res://game_day_cycle.gd").new()
	clock.name = "DayCycle"; clock.city = world
	clock.holder = world.mechanics if world.get("mechanics")!=null else world
	clock.stamp = Time.get_ticks_msec(); world.add_child(clock)
	preload("res://game_sleep.gd").mount(world)
	preload("res://game_needs.gd").mount(world)
	preload("res://game_home_wardrobe.gd").mount(world)
	preload("res://game_city_lighting.gd").mount(world)
	world.professions=load("res://game_professions.gd").mount(world)
	world.tank_controls=load("res://game_player_tank.gd").mount(world)
	world.first_person=load("res://game_first_person.gd").mount(world)
	load("res://game_visual_style.gd").mount(world)
	return clock

static func advance(phase: float,seconds: float) -> float:
	if not is_finite(phase): phase = 420
	return fposmod(phase+seconds*PERIOD/REAL_SECONDS,PERIOD)

static func daylight(phase: float) -> float:
	var c := fposmod(phase,PERIOD)
	if c<90: return lerpf(.5,1,smoothstep(0,90,c))
	if c<780: return 1.0
	if c<900: return lerpf(1,.5,smoothstep(780,900,c))
	if c<990: return lerpf(.5,.04,smoothstep(900,990,c))
	if c<1710: return .04
	return lerpf(.04,.5,smoothstep(1710,1800,c))

static func phase_name(phase: float) -> String:
	var c := fposmod(phase,PERIOD)
	if c<90: return "Рассвет"
	if c<780: return "День"
	if c<900: return "Закат"
	if c<990: return "Сумерки"
	if c<1710: return "Ночь"
	return "Перед рассветом"

func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	var elapsed := float(now-stamp)/1000.0; stamp = now
	holder.set("clock",advance(float(holder.get("clock")),elapsed))
	city.set("time_index",2 if float(holder.get("clock"))>=900 else 0)
	light_wait -= elapsed
	if light_wait<=0:
		light_wait = .25
		apply_lighting()
		if is_instance_valid(city.get("active_car")) and city.get("driving")!=false:
			get_node("/root/FfcAwards").driving(city.active_car)

func _notification(what: int) -> void:
	if what==NOTIFICATION_UNPAUSED: stamp = Time.get_ticks_msec()

func apply_lighting() -> void:
	var phase := float(holder.get("clock"))
	var weather = holder.get("weather")
	if city.scene_file_path.contains("fergana_osm") and city.get("traffic")!=null:
		var signal_time := fposmod(phase/(PERIOD/REAL_SECONDS),36.0)
		if absf(wrapf(city.traffic.signals.elapsed-signal_time,-18,18))>1.6:
			city.traffic.signals.elapsed = signal_time; city.traffic.signals.refresh()
	var minutes := posmod(360+floori(phase*.8),1440)
	city.hud.clock.text = "%s · %02d:%02d · %s" % [phase_name(phase),minutes/60,minutes%60,weather.label() if weather!=null else ""]
	var intensity := daylight(phase)
	var weather_phase: int = int(weather.elapsed/2) if weather!=null else -1
	if absf(intensity-previous_light)<.002 and previous_weather==weather_phase: return
	previous_light = intensity; previous_weather = weather_phase
	var sun = city.get("sun")
	if sun==null: sun = city.get("light")
	var sky = city.get("sky_material")
	if sky==null: sky = city.get("sky")
	var environment = city.get("environment")
	if environment==null: environment = city.get("scene_environment")
	if environment==null: environment = city.get("atmosphere")
	if sun==null or sky==null or environment==null: return
	var light := intensity
	sun.light_energy = lerpf(.29,.9,light)
	var dusk=sin(light*PI)*.50
	sun.light_color = Color("9cb4e3").lerp(Color("fff1d9"),light).lerp(Color("ffc190"),dusk)
	sun.rotation_degrees.x = -lerpf(35,53,light)
	sky.sky_top_color = Color("08152f").lerp(Color("437da8"),light)
	sky.sky_horizon_color = Color("344665").lerp(Color("adc8d8"),light).lerp(Color("e6bba0"),dusk*.55)
	sky.ground_horizon_color = sky.sky_horizon_color
	environment.ambient_light_color = Color("7890b3").lerp(Color("c4d4de"),light)
	environment.ambient_light_energy = lerpf(.46,.49,light)
	environment.fog_light_color = sky.sky_horizon_color
	if weather!=null: weather.tint_lighting(sky,sun,environment,city.time_index)
