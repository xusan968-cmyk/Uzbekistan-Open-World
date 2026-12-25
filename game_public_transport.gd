extends Node3D

const Routes = preload("res://game_bus_routes.gd")
const Bus = preload("res://game_route_bus.gd")
const TEAL = Color("287780")
const METAL = Color("394a55")
var buses: Array[AnimatableBody3D] = []
var game: Node3D
var riding_bus: AnimatableBody3D
var exit_requested = false

func _physics_process(delta: float) -> void:
	tick(delta)

func install(world: Node3D) -> void:
	game=world
	for index in range(Routes.STOPS.size()):
		make_stop(index)
	for index in range(Routes.LINES.size()):
		var bus = Bus.new()
		bus.name="Bus%02d" % (index+1)
		if not bus.configure(index+1,Routes.LINES[index],game.streets):
			push_error("Could not connect bus line %d" % (index+1))
			bus.free()
			continue
		add_child(bus)
		if index==0:
			bus.place_at(0,0.0,10.5)
		else:
			var leg = index%bus.stops.size()
			bus.place_at(leg,bus.leg_lengths[leg]*(.36+.08*(index%4)),0.0)
		buses.append(bus)

func tick(delta: float) -> void:
	for bus in buses:
		bus.tick_bus(delta)
	if not riding():
		return
	game.player.global_position=riding_bus.global_position+Vector3.UP*.56
	if exit_requested and riding_bus.doors_open():
		disembark()

func riding() -> bool:
	return is_instance_valid(riding_bus)

func available_bus() -> AnimatableBody3D:
	for bus in buses:
		if bus.doors_open() and game.player.global_position.distance_to(Routes.stop_position(bus.stop_id()))<6.1:
			return bus
	return null

func board() -> bool:
	if not game.player.active:
		return false
	var bus = available_bus()
	if bus==null:
		return false
	riding_bus=bus
	exit_requested=false
	game.player.set_seated(true)
	game.player.global_position=bus.global_position+Vector3.UP*.56
	game.weapon_transport_start()
	game.show_notice("Автобус %02d · %s" % [bus.number,bus.line_name])
	return true

func request_exit() -> void:
	if riding_bus.doors_open():
		disembark()
	else:
		exit_requested=true
		game.show_notice("Высадка на следующей остановке")

func disembark() -> void:
	var stop: int = riding_bus.stop_id()
	var point = Routes.stop_position(stop)+Routes.heading(stop)*2.05
	cancel_ride()
	game.player.stand_at(point)
	game.show_notice(Routes.STOPS[stop][0])

func cancel_ride() -> void:
	riding_bus=null
	exit_requested=false

func prompt() -> String:
	if riding():
		var name: String = Routes.STOPS[riding_bus.stop_id() if riding_bus.doors_open() else riding_bus.next_stop_id()][0]
		var action = "E  Выйти" if riding_bus.doors_open() else ("Высадка заказана" if exit_requested else "E  Выйти на следующей")
		return "%02d  %s   ·   %s" % [riding_bus.number,name,action]
	var bus = available_bus()
	if bus!=null:
		return "E  Автобус %02d   ·   %s" % [bus.number,bus.line_name]
	for index in range(Routes.STOPS.size()):
		if game.player.global_position.distance_squared_to(Routes.stop_position(index))<34.0:
			return "%s   ·   %s" % [Routes.STOPS[index][0],Routes.line_numbers(index)]
	return ""

func make_stop(index: int) -> void:
	var site = Node3D.new()
	site.name="BusStop%02d" % index
	site.position=Routes.stop_position(index)
	var forward = Routes.heading(index)
	site.rotation.y=atan2(-forward.x,-forward.z)
	add_child(site)
	# A shallow clear shelter sits behind the curb so its legs leave the sidewalk open.
	var glass = StandardMaterial3D.new()
	glass.albedo_color=Color(.35,.62,.68,.27)
	glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness=.29
	var frame = finish(METAL)
	var accent = finish(TEAL)
	make_panel(site,Vector3(.52,2.48,0),Vector3(1.45,.14,3.08),accent)
	make_panel(site,Vector3(1.12,1.44,0),Vector3(.051,1.82,2.84),glass)
	for side in [-1.0,1.0]:
		make_panel(site,Vector3(1.14,1.19,side*1.43),Vector3(.086,2.37,.089),frame)
		make_panel(site,Vector3(.57,1.44,side*1.44),Vector3(1.11,1.80,.045),glass)
		make_panel(site,Vector3(.82,.25,side*.80),Vector3(.09,.48,.11),frame)
	make_panel(site,Vector3(.81,.49,0),Vector3(.41,.10,2.31),finish(Color("be9972")))
	make_panel(site,Vector3(.27,1.04,-2.04),Vector3(.082,2.08,.082),frame)
	var board = make_panel(site,Vector3(.27,2.11,-2.04),Vector3(.17,.59,.62),accent)
	var number_strip = Label3D.new()
	number_strip.text=Routes.line_numbers(index)
	number_strip.position=Vector3(-.107,.0,0)
	number_strip.rotation.y=-PI*.5
	number_strip.font_size=48
	number_strip.pixel_size=.54/maxf(number_strip.text.length()*27.0,114.0)
	number_strip.modulate=Color.WHITE
	number_strip.double_sided=false
	number_strip.visibility_range_end=50
	board.add_child(number_strip)
	var heading = Label3D.new()
	heading.text=Routes.STOPS[index][0]
	heading.position=Vector3(-.245,2.32,0)
	heading.rotation.y=-PI*.5
	heading.font_size=48
	heading.pixel_size=minf(.011,2.78/maxf(heading.text.length()*30.0,100.0))
	heading.outline_size=7
	heading.outline_modulate=Color("21303b")
	heading.visibility_range_end=75
	heading.double_sided=false
	site.add_child(heading)

func finish(tint: Color) -> StandardMaterial3D:
	var coating = StandardMaterial3D.new()
	coating.albedo_color=tint
	coating.roughness=.72
	return coating

func make_panel(parent: Node3D,position_on_site: Vector3,size: Vector3,coating: Material) -> MeshInstance3D:
	var mesh=BoxMesh.new()
	mesh.size=size
	var panel=MeshInstance3D.new()
	panel.mesh=mesh
	panel.material_override=coating
	panel.position=position_on_site
	panel.visibility_range_end=180
	parent.add_child(panel)
	return panel
