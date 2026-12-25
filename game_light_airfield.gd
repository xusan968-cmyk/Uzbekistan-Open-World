extends Node3D

const Security = preload("res://game_airport_security.gd")
const SmallPlane = preload("res://game_light_aircraft.gd")
const Session = preload("res://game_session.gd")
const PilotPlane = preload("res://game_pilot_aircraft.gd")
const LOOP = 83.0
const CONTROLS = "W/S   Тяга    ·    A/D   Поворот    ·    Пробел/Ctrl   Нос вверх/вниз"
var passing_plane: Node3D
var aircraft: Array[CharacterBody3D] = []
var piloted: CharacterBody3D
var cycle = 8.0
var center: Vector3
var security: Node3D
var runway: Vector3

func install(origin: Vector3,spots: PackedVector3Array,landing: Vector3) -> void:
	center = origin
	runway = landing
	var colors = [Color("b94645"),Color("247591")]
	for i in spots.size():
		var plane = PilotPlane.new()
		plane.name = "ParkedLightAircraft%d" % (i+1)
		add_child(plane)
		plane.install(colors[i%colors.size()],i==0)
		plane.park(spots[i],PI*.5 if i==0 else -PI*.5)
		aircraft.append(plane)
	passing_plane = SmallPlane.new()
	passing_plane.name = "LightAircraftFlyover"
	add_child(passing_plane)
	passing_plane.build_light(Color("ca8643"),false)
	passing_plane.hide()

func guard_aircraft(area: Rect2,checkpoint: Vector3,tank_post: Vector3,officer_posts: PackedVector3Array) -> void:
	security = Security.new()
	security.name = "AirfieldSecurity"
	add_child(security)
	security.install(area,checkpoint,tank_post,officer_posts)

func nearby(point: Vector3) -> CharacterBody3D:
	var distance = 4.8*4.8
	var found: CharacterBody3D
	for plane in aircraft:
		var door = plane.to_global(Vector3(-1.14,.04,.20))
		var gap = point.distance_squared_to(door)
		if gap<distance:
			distance = gap
			found = plane
	return found

func enter(world: Node3D) -> bool:
	if not world.player.active or piloted!=null: return false
	var plane = nearby(world.player.global_position)
	if plane==null: return false
	if security!=null and security.restricted(plane.global_position) and not security.has_access(world):
		world.show_notice("Доступ к самолётам через КПП · получи допуск")
		return true
	piloted = plane
	world.player.set_seated(true)
	world.player.global_position = plane.global_position+Vector3.UP*.83
	world.weapons.release_trigger()
	world.weapons.mount.hide()
	world.hud.scope.hide()
	world.hud.sight.hide()
	world.yaw = plane.rotation.y
	world.show_notice("Лёгкий самолёт · набери скорость и подними нос")
	return true

func exit_plane(world: Node3D) -> void:
	var plane = piloted
	if plane==null: return
	if not plane.grounded or plane.speed>1.6:
		world.show_notice("Сначала приземлись и остановись")
		return
	for x in [-2.2,2.2,-3.1,3.1]:
		var side = plane.to_global(Vector3(x,.12,.24))
		var hit = world.ray(side+Vector3.UP,side-Vector3.UP*1.7)
		if hit.is_empty() or not world.exit_space_is_clear(hit.position+Vector3.UP*.04,true): continue
		piloted = null
		plane.stop()
		world.player.stand_at(hit.position+Vector3.UP*.04)
		world.yaw = plane.rotation.y
		world.pitch = -.20
		return
	world.show_notice("Подрули к свободной площадке")

func control_inputs(delta: float,world: Node3D,camera: Camera3D,touch: Control) -> void:
	var power = float(Session.held(KEY_W))-float(Session.held(KEY_S))
	var steer = float(Session.held(KEY_D))-float(Session.held(KEY_A))
	var elevator = float(Session.held(KEY_SPACE))-float(Session.held(KEY_CTRL))
	if touch!=null:
		power += float(touch.held("gas"))-float(touch.held("reverse"))
		steer += touch.axis.x
		elevator += float(touch.held("up"))-float(touch.held("down"))
	control(delta,clampf(power,-1,1),clampf(steer,-1,1),clampf(elevator,-1,1),world,camera)

func control(delta: float,power: float,steer: float,elevator: float,world: Node3D,camera: Camera3D) -> void:
	var plane = piloted
	if plane==null: return
	if not plane.simulate(delta,power,steer,elevator):
		piloted = null
		plane.reset_at_stand()
		var safe = plane.to_global(Vector3(-2.3,.16,.2))
		world.player.stand_at(safe)
		world.player.take_damage(25)
		world.yaw = plane.rotation.y
		world.pitch = -.20
		world.show_notice("Самолёт повреждён · возвращение на стоянку")
		return
	world.player.global_position = plane.global_position+Vector3.UP*.85
	world.yaw = plane.rotation.y
	camera.fov = 65.0
	var pivot = plane.global_position+Vector3.UP*1.16
	var trailing: Vector3 = pivot-plane.forward()*(10.5+plane.speed*.045)+Vector3.UP*(3.3+plane.speed*.028)
	var wall = world.ray(pivot,trailing)
	if not wall.is_empty(): trailing = pivot.lerp(wall.position,.89)
	camera.global_position = trailing
	camera.look_at(pivot+plane.forward()*2.1)

func status(keyboard: bool,key_name: String) -> String:
	if piloted==null: return ""
	var label = "%d км/ч    ·    Высота %d м    ·    Тяга %d%%" % [roundi(piloted.speed*3.6),roundi(piloted.global_position.y),roundi(piloted.throttle*100)]
	if piloted.grounded and piloted.speed<1.6:
		label += "    ·    "+(key_name+"   " if keyboard else "")+"Выйти"
	elif piloted.grounded and piloted.speed>PilotPlane.TAKEOFF_SPEED:
		label += "    ·    Подними нос"
	return label

func tick(delta: float,where: Vector3,scheduled_flight: bool) -> void:
	if not can_process(): return
	if scheduled_flight or piloted!=null or (where-center).length_squared()>520.0*520.0:
		passing_plane.hide()
		return
	cycle = fposmod(cycle+delta,LOOP)
	var in_air = cycle<42.0
	passing_plane.visible = in_air
	if not in_air: return
	var t = cycle/42.0
	var direction = Vector3(1,lerpf(-.09,.32,smoothstep(.38,.68,t)),lerpf(-.12,.26,t))
	passing_plane.position = center+Vector3(lerpf(-730.0,845.0,t),44.0+pow(t-.33,2.0)*130.0,lerpf(-98.0,-44.0,t)+55.0*sin(t*PI))
	passing_plane.basis = Basis.looking_at(direction)*Basis(Vector3.FORWARD,.15*smoothstep(.42,.83,t))
	passing_plane.propeller.rotation.z = fposmod(passing_plane.propeller.rotation.z+delta*44.0,TAU)
