extends "res://city_builder.gd"

const Train = preload("res://game_moscow_train.gd")
const Stairs = preload("res://game_moscow_metro_stairs.gd")
const HALL_LENGTH = 80.0
const TRACK_DROP = 1.22
const TRACK_OFFSET = 13.45
const DWELL = 8.5
const ARRIVAL = Vector3(0,.06,6.7)
const TRANSFER = Vector3(-9.1,.06,6.73)
const GATE = Vector3(0,.05,3.15)
const SOUTH_GATE = Vector3(0,.05,10.05)
const TRAIN_SEAT = Vector3(.45,1.26,0)

class Service:
	var visual: Node3D
	var sound: AudioStreamPlayer3D
	var stop = 0
	var next_stop = 0
	var direction = 1
	var side = 0
	var wait = DWELL
	var elapsed = 0.0
	var duration = 0.0
	var span = 0.0

var line: Dictionary
var stops: Array
var transfers: Dictionary
var station_axes: Array[Vector3] = []
var curves: Array[Curve3D] = []
var stop_offsets: Array[PackedFloat32Array] = []
var services: Array[Service] = []
var boards: Array[Array] = []
var riding_service: Service
var riding: bool:
	get: return riding_service!=null
var board_timer = 0.0
var tick_count = 0
var boarding_door_x = 0.0
var first_train_waiting = true

func install(data: Dictionary,connections: Dictionary,entry: int,motor: AudioStreamWAV) -> void:
	line = data
	stops = data["stops"]
	transfers = connections
	palette.merge({
		"metro_blue":"416277","metro_metal":"8198a4","metro_champagne":"eee0c5",
		"metro_rust":"944940","metro_rose":"c7b4b0","metro_bronze":"796755","metro_mint":"b8c7bd",
		"metro_track":"28323c","metro_gravel":"434750","metro_floor":"958f86",
		"metro_inlay":"5f6373","metro_warning":"d2a544","metro_rail":"80919b",
		"metro_wire":"505a65","metro_night_sign":"182c47","metro_ticket":"315c84",
		"metro_turquoise":"2e9ca6","metro_red":"cb3340","metro_cool_light":"c3f5ff",
		"metro_warm_light":"ffe2ac","metro_exit_gold":"ffd266"
	})
	for key in ["metro_cool_light","metro_warm_light","metro_red","metro_exit_gold"]:
		var glow = mat(key) as StandardMaterial3D
		glow.emission_enabled = true
		glow.emission = glow.albedo_color
		glow.emission_energy_multiplier = .65 if key!="metro_red" else .30
	build_axes()
	build_tracks()
	for index in stops.size():
		origin = platform_center(index)
		yaw = yaw_for(station_axes[index])
		build_platform(index)
		build_stairs(index)
	origin = Vector3.ZERO
	yaw = 0.0
	flush()
	batches.clear()
	var first_direction = -1 if not line["loop"] and entry==stops.size()-1 else 1
	services.append(create_service(entry,first_direction,0,motor))
	var other_stop = posmod(entry+3,stops.size()) if line["loop"] else (0 if entry>0 else stops.size()-1)
	services.append(create_service(other_stop,1 if other_stop==0 and not line["loop"] else -1,1,motor))
	services[0].wait = 14.0
	refresh_boards()

func yaw_for(axis: Vector3) -> float:
	return atan2(-axis.z,axis.x)

func platform_center(index: int) -> Vector3:
	var point: Vector3 = stops[index][1]
	point.y = float(line["depth"])
	return point

func platform_point(index: int,local: Vector3) -> Vector3:
	return platform_center(index)+Basis(Vector3.UP,yaw_for(station_axes[index]))*local

func local_platform(index: int,point: Vector3) -> Vector3:
	return Basis(Vector3.UP,-yaw_for(station_axes[index]))*(point-platform_center(index))

func train_point(index: int,offset: float = 0.0) -> Vector3:
	return platform_point(index,Vector3(0,-TRACK_DROP,offset))

func station_at(position: Vector3) -> int:
	if absf(position.y-float(line["depth"]))>4.1: return -1
	for index in stops.size():
		var local = local_platform(index,position)
		if absf(local.x)<HALL_LENGTH*.5 and local.z>-3.6 and local.z<17.7: return index
	return -1

func build_axes() -> void:
	var looping: bool = line["loop"]
	var count = stops.size()
	for i in count:
		var point = platform_center(i)
		var previous = platform_center(posmod(i-1,count)) if i>0 or looping else point
		var following = platform_center(posmod(i+1,count)) if i<count-1 or looping else point
		station_axes.append(((point-previous).normalized()+(following-point).normalized()).normalized())

func build_tracks() -> void:
	var points := PackedVector3Array()
	var axes := PackedVector3Array()
	var platform_segments := PackedInt32Array()
	for i in stops.size():
		var center: Vector3 = train_point(i)
		var axis := station_axes[i]
		var extents: Vector3 = axis*(HALL_LENGTH*.5)
		if i==0:
			points.append(center-extents)
			axes.append(axis)
		for signed_distance in [-20.0,0.0,20.0,40.0]:
			points.append(center+axis*signed_distance)
			axes.append(axis)
			platform_segments.append(1)
		if i==stops.size()-1 and not line["loop"]: break
		var next := (i+1)%stops.size()
		var start: Vector3 = center+extents
		var finish := train_point(next)-station_axes[next]*(HALL_LENGTH*.5)
		var span := start.distance_to(finish)
		var control_a := start+axis*span*.34
		var control_b := finish-station_axes[next]*span*.34
		var pieces := maxi(3,ceili(span/7.0))
		for piece in range(1,pieces+1):
			var t := float(piece)/pieces
			var position := start.bezier_interpolate(control_a,control_b,finish,t)
			var direction := start.bezier_derivative(control_a,control_b,finish,t).normalized()
			points.append(position)
			axes.append(direction)
			platform_segments.append(0)
	for side in 2:
		var curve := Curve3D.new()
		curve.bake_interval = .66
		var rail_side := float(side)*TRACK_OFFSET
		for i in points.size():
			curve.add_point(points[i]+axes[i].cross(Vector3.UP)*rail_side)
		curves.append(curve)
		var centers := PackedFloat32Array()
		for index in stops.size():
			centers.append(curve.get_closest_offset(train_point(index,rail_side)))
		stop_offsets.append(centers)
	for i in range(1,points.size()):
		add_track_section(points[i-1],points[i],axes[i-1],axes[i],platform_segments[i-1]==1,i)
	if not line["loop"]:
		for index in [0,stops.size()-1]:
			origin = train_point(index)
			yaw = yaw_for(station_axes[index])
			var x = (-1 if index==0 else 1)*(HALL_LENGTH*.5)
			box(Vector3(x,2.38,TRACK_OFFSET*.5),Vector3(.34,5.3,20.8),"metro_track")

func add_track_section(a: Vector3,b: Vector3,start_axis: Vector3,end_axis: Vector3,in_station: bool,index: int) -> void:
	origin = (a+b)*.5
	yaw = yaw_for((b-a).normalized())
	var span := a.distance_to(b)
	box(Vector3(0,-.32,TRACK_OFFSET*.5),Vector3(span+.54,.41,21.4),"metro_gravel")
	for track in [0.0,TRACK_OFFSET]:
		for rail in [-.745,.745]:
			var offset: float = track+rail
			var first := a+start_axis.cross(Vector3.UP)*offset
			var last := b+end_axis.cross(Vector3.UP)*offset
			var middle := (first+last)*.5
			var heading := (last-first).normalized()
			var local_center: Vector3 = Basis(Vector3.UP,-yaw)*(middle-origin)
			box(local_center+Vector3.DOWN*.03,Vector3(first.distance_to(last)+.19,.085,.095),"metro_rail",yaw_for(heading)-yaw)
		for sleeper in range(ceili(span/2.10)):
			var x = -span*.5+(float(sleeper)+.5)*2.10
			box(Vector3(x,-.105,track),Vector3(.21,.09,2.41),"metro_wire")
	if in_station: return
	for edge in [-3.6,TRACK_OFFSET+3.6]:
		box(Vector3(0,2.34,edge),Vector3(span+1.05,5.35,.42),"metro_track")
		if index%2==0:
			box(Vector3(0,3.34,edge+(.23 if edge<0 else -.23)),Vector3(1.10,.14,.11),"metro_cool_light")
	box(Vector3(0,5.32,TRACK_OFFSET*.5),Vector3(span+1.0,.40,21.4),"metro_track")

func create_service(stop: int,heading: int,side: int,motor: AudioStreamWAV) -> Service:
	var service = Service.new()
	service.stop = stop
	service.direction = heading
	service.side = side
	service.visual = Train.new()
	service.visual.name = "Train%d" % (side+1)
	add_child(service.visual)
	service.visual.build(1.0 if side==0 else -1.0,line["number"])
	pose_train(service,stop_offsets[side][stop])
	service.visual.set_doors(1.0)
	service.visual.set_destination(heading,destination(heading))
	service.sound = AudioStreamPlayer3D.new()
	service.sound.stream = motor
	service.sound.unit_size = 7.0
	service.sound.max_distance = 48.0
	service.sound.volume_db = -45.0
	service.visual.add_child(service.sound)
	return service

func pose_train(service: Service,progress: float) -> void:
	service.visual.pose_on_route(curves[service.side],progress,line["loop"])

func destination(heading: int) -> String:
	if line["loop"]: return "По часовой" if heading>0 else "Против часовой"
	return stops[-1 if heading>0 else 0][0]

func current_stop() -> int:
	return riding_service.stop if riding else -1

func boarding_available(index: int,side: int = 0) -> bool:
	var service = riding_service if riding else services[side]
	return service.duration==0.0 and service.stop==index and service.visual.open_amount>.64 and service.wait>.55

func next_station(service: Service) -> int:
	return posmod(service.stop+service.direction,stops.size())

func begin_trip(service: Service) -> void:
	service.next_stop = next_station(service)
	var centers := stop_offsets[service.side]
	var curve := curves[service.side]
	service.span = centers[service.next_stop]-centers[service.stop]
	if line["loop"] and signf(service.span)!=float(service.direction):
		service.span += float(service.direction)*curve.get_baked_length()
	service.duration = 5.2+absf(service.span)/27.0
	service.elapsed = 0.0
	if DisplayServer.get_name()!="headless": service.sound.play()

func tick(delta: float,player: CharacterBody3D) -> void:
	tick_count += 1
	if first_train_waiting and station_at(player.global_position)==services[0].stop:
		first_train_waiting = false
	for service in services:
		if first_train_waiting and service==services[0]: continue
		if service.duration>0:
			service.elapsed = minf(service.elapsed+delta,service.duration)
			var phase: float = service.elapsed/service.duration
			var start := stop_offsets[service.side][service.stop]
			pose_train(service,start+service.span*smoothstep(0.0,1.0,phase))
			var speed := sin(PI*phase)
			service.sound.volume_db = lerpf(-45.0,-16.0,speed)
			service.sound.pitch_scale = lerpf(.77,1.23,speed)
			if phase>=1.0:
				service.stop = service.next_stop
				service.duration = 0.0
				service.wait = DWELL
				if not line["loop"] and service.stop in [0,stops.size()-1]:
					service.direction *= -1
					service.visual.set_destination(service.direction,destination(service.direction))
				service.sound.stop()
		else:
			service.wait = maxf(0.0,service.wait-delta)
			var opening := move_toward(service.visual.open_amount,0.0 if service.wait<1.21 else 1.0,delta*1.49)
			service.visual.set_doors(opening)
			if service.wait<=0.0: begin_trip(service)
	if riding: player.global_position = riding_service.visual.passenger_position(boarding_door_x,TRAIN_SEAT.y)
	board_timer -= delta
	if board_timer<=0.0:
		board_timer = .7
		refresh_boards()

func stop_sound() -> void:
	for service in services:
		service.sound.stop()

func refresh_boards() -> void:
	for station in boards.size():
		for side in services.size():
			var service = services[side]
			var text = "%s · Путь %d · %s" % [line["number"],side+1,destination(service.direction)]
			if service.stop==station and service.duration==0: text += " · Посадка" if service.wait>1.21 else " · Отправление"
			boards[station][side].text = text

func boarding_side(position: Vector3,index: int) -> int:
	var local = local_platform(index,position)
	if absf(local.x)>37.0: return -1
	if absf(local.z-GATE.z)<1.55: return 0
	if absf(local.z-SOUTH_GATE.z)<1.55: return 1
	return -1

func ride_prompt(position: Vector3,index: int) -> String:
	if riding:
		var stop = riding_service.stop
		if boarding_available(stop): return "F   Выйти · "+str(stops[stop][0])
		return "Следующая станция · "+str(stops[next_station(riding_service)][0])
	var side := boarding_side(position,index)
	if side<0: return ""
	return "F   Сесть в поезд" if boarding_available(index,side) else "Путь %d · Ожидайте поезд" % (side+1)

func ride_interact(player: CharacterBody3D,index: int) -> String:
	if riding:
		var stop = riding_service.stop
		if not boarding_available(stop): return ""
		var gate = GATE if riding_service.side==0 else SOUTH_GATE
		gate.x = boarding_door_x
		riding_service = null
		player.stand_at(platform_point(stop,gate))
		return str(stops[stop][0])
	var side := boarding_side(player.global_position,index)
	if side<0 or not boarding_available(index,side): return ""
	var local = local_platform(index,player.global_position)
	riding_service = services[side]
	boarding_door_x = riding_service.visual.nearest_door(local.x)
	player.set_seated(true)
	player.global_position = riding_service.visual.passenger_position(boarding_door_x,TRAIN_SEAT.y)
	return "Поезд · "+destination(riding_service.direction)

func passenger_yaw() -> float:
	return riding_service.visual.rotation.y-PI*.5*float(riding_service.direction)

func exit_side(index: int) -> float:
	return 1.0 if station_axes[index].z>=0.0 else -1.0

func build_stairs(index: int) -> void:
	var station: Vector3 = stops[index][1]
	var rotation := yaw_for(station_axes[index])
	var side := exit_side(index)
	var finish_x := side*Stairs.STAIR_TOP
	var foot_x := side*Stairs.STAIR_FOOT
	var level: float = station.y-platform_center(index).y+Stairs.landing(Stairs.final_landing(line["depth"])).y
	Stairs.deck(self,Vector3(foot_x,0,Stairs.PLATFORM_Z))
	Stairs.deck(self,Vector3(finish_x,level,Stairs.PLATFORM_Z))
	Stairs.steps(self,Vector3(foot_x,0,Stairs.PLATFORM_Z),Vector3(finish_x,level,Stairs.PLATFORM_Z),false)
	box(Vector3(side*33.53,2.92,Stairs.PLATFORM_Z),Vector3(6.36,.22,4.96),"metro_blue")
	box(Vector3(finish_x,level+2.92,Stairs.PLATFORM_Z),Vector3(3.25,.22,4.96),"metro_blue")
	var from_inside := Vector3(side*12.0,level,Stairs.PLATFORM_Z)
	var entrance := Vector3(finish_x-side*Stairs.WIDTH*.5,level,Stairs.PLATFORM_Z)
	yaw = 0.0
	origin = station
	var landing := Stairs.lower(self,line["depth"])
	var bend := from_inside.rotated(Vector3.UP,rotation)
	var finish := entrance.rotated(Vector3.UP,rotation)
	bend.y = landing.y
	finish.y = landing.y
	Stairs.bridge(self,landing,bend,finish)

func build_platform(index: int) -> void:
	var accent: String = wall_finish(index)
	var column_finish: String = "metro_metal" if index%2==0 else "metro_bronze"
	var light_finish = "metro_warm_light" if index in [1,3,4] else "metro_cool_light"
	solid_box(Vector3(0,-.25,6.72),Vector3(HALL_LENGTH,.50,9.12),"metro_floor")
	var side := exit_side(index)
	for strip_z in [0.7,12.74]:
		solid_box(Vector3(0,4.20,strip_z),Vector3(HALL_LENGTH,.42,7.16),"metro_track")
	solid_box(Vector3(-side*11.6,4.20,6.72),Vector3(56.8,.42,4.88),"metro_track")
	solid_box(Vector3(side*38.25,4.20,6.72),Vector3(3.5,.42,4.88),"metro_track")
	for edge_z in [-2.46,15.92]:
		solid_box(Vector3(0,1.43,edge_z),Vector3(HALL_LENGTH,5.52,.35),accent)
		var face = 1.0 if edge_z<0 else -1.0
		box(Vector3(0,1.87,edge_z+face*.19),Vector3(HALL_LENGTH,.50,.07),"metro_night_sign")
		for x in [-25.0,0.0,25.0]:
			sign_text(stops[index][0].to_upper(),Vector3(x,1.87,edge_z+face*.24),11.0,line["color"],0.0 if face>0.0 else PI)
	for z in [2.29,11.07]:
		box(Vector3(0,.014,z),Vector3(HALL_LENGTH-.40,.025,.37),"metro_warning")
		solid(Vector3(0,.54,z),Vector3(HALL_LENGTH,1.09,.10))
	for end in [-1.0,1.0]:
		solid_box(Vector3(end*(HALL_LENGTH*.5-.28),2.10,6.72),Vector3(.38,4.17,9.14),accent)
	for x in range(-35,36,7):
		box(Vector3(x,.017,6.72),Vector3(4.4,.025,.14),"metro_inlay")
		if absf(x)>11.0 and x*side<14.0:
			make_pillar(Vector3(x,0,6.72),index,column_finish)
			if x%14==0: bench(Vector3(x+2.75,0,6.67),0)
	for x in [-30.0,-15.0,0.0,15.0,30.0]:
		var light_z := 4.20 if x*side>14.0 else 6.72
		station_light(Vector3(x,3.58,light_z),light_finish,index)
	var station_boards: Array[Label3D] = []
	for i in 2:
		var at_z = 4.16 if i==0 else 9.36
		var heading = 0.0 if i==0 else PI
		box(Vector3(0,2.96,at_z),Vector3(8.7,.53,.14),"metro_night_sign")
		var board = Label3D.new()
		board.position = origin+Basis(Vector3.UP,yaw)*Vector3(0,2.96,at_z+(.09 if i==0 else -.09))
		board.rotation.y = yaw+heading
		board.font_size = 31
		board.pixel_size = .009
		board.modulate = Color("d1f4ff")
		add_child(board)
		station_boards.append(board)
	boards.append(station_boards)
	var exit_name: String = "ЛУЖНИКИ" if stops[index][0]=="Спортивная" else "В ГОРОД"
	var arrow := "→" if side>0.0 else "←"
	var reverse_arrow := "←" if side>0.0 else "→"
	for x in [-18.0,3.6,18.0]:
		var sign_z := 4.06 if x*side>=16.0 else 6.56
		box(Vector3(x,3.11,sign_z),Vector3(5.12,.55,.15),"metro_night_sign")
		sign_text("ВЫХОД  "+exit_name+"  "+arrow,Vector3(x,3.11,sign_z+.09),4.95,Color("ffd266"))
		sign_text(reverse_arrow+"  ВЫХОД  "+exit_name,Vector3(x,3.11,sign_z-.09),4.95,Color("ffd266"),PI)
	var facing := side*PI*.5
	var front := Vector3(side*32.6,2.64,6.72)
	box(front,Vector3(3.18,.51,.16),"metro_night_sign",facing)
	sign_text("↑  ВЫХОД",front+Vector3(side*.09,0,0),2.9,Color("ffd266"),facing)
	for x in range(2,30,3):
		var mark := Vector3(x*side,.031,6.72)
		box(mark+Vector3(-side*.11,0,.14),Vector3(.44,.024,.068),"metro_exit_gold",-side*.76)
		box(mark+Vector3(-side*.11,0,-.14),Vector3(.44,.024,.068),"metro_exit_gold",side*.76)

	var other = transfers.get(index,"")
	if not other.is_empty():
		box(TRANSFER+Vector3.UP*2.57,Vector3(7.6,.47,.15),"metro_night_sign")
		sign_text("ПЕРЕСАДКА  "+other,TRANSFER+Vector3(0,2.57,.09),7.0,Color("e3f6ff"))
		sign_text("ПЕРЕСАДКА  "+other,TRANSFER+Vector3(0,2.57,-.09),7.0,Color("e3f6ff"),PI)
		box(TRANSFER+Vector3(0,-.047,0),Vector3(3.0,.023,1.24),"metro_turquoise")

func wall_finish(index: int) -> String:
	var finishes = ["metro_blue","metro_champagne","metro_mint","metro_rose"]
	return finishes[index%finishes.size()]

func make_pillar(at: Vector3,index: int,finish: String) -> void:
	var width = .42 if index==0 else .56
	solid_box(at+Vector3.UP*1.96,Vector3(width,3.92,width),finish)
	box(at+Vector3.UP*.15,Vector3(width+.32,.31,width+.32),"metro_track")
	box(at+Vector3.UP*3.82,Vector3(width+.38,.20,width+.38),finish)
	if index==0:
		box(at+Vector3(0,1.37,-.23),Vector3(.11,1.36,.036),"metro_turquoise")
	else:
		for side in [-.12,.12]:
			box(at+Vector3(side,2.05,-.287),Vector3(.05,3.12,.021),"metro_champagne")

func station_light(at: Vector3,finish: String,index: int) -> void:
	box(at+Vector3.UP*.25,Vector3(2.65,.093,.28),finish)
	var lamp = OmniLight3D.new()
	lamp.position = origin+Basis(Vector3.UP,yaw)*at
	lamp.light_color = Color("d4f5ff") if index==0 else Color("ffe6c5")
	lamp.light_energy = 1.65
	lamp.omni_range = 12.0
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 24.0
	lamp.distance_fade_length = 9.0
	add_child(lamp)


static func rolling_loop() -> AudioStreamWAV:
	const SAMPLE_RATE = 12000
	var data = PackedByteArray()
	data.resize(SAMPLE_RATE*2)
	for i in SAMPLE_RATE:
		var t = float(i)/SAMPLE_RATE
		var harmonic = sin(TAU*49.0*t)*.42 + sin(TAU*97.0*t)*.15 + sin(TAU*187.0*t)*.07
		var texture = sin(TAU*281.0*t + sin(TAU*11.0*t)*8.0)*.085
		var pulse = .70 + sin(TAU*12.0*t)*.18 + sin(TAU*23.0*t)*.10
		data.encode_s16(i*2,roundi((harmonic*pulse+texture)*12500.0))
	var audio = AudioStreamWAV.new()
	audio.format = AudioStreamWAV.FORMAT_16_BITS
	audio.mix_rate = SAMPLE_RATE
	audio.data = data
	audio.loop_mode = AudioStreamWAV.LOOP_FORWARD
	audio.loop_end = SAMPLE_RATE
	return audio


