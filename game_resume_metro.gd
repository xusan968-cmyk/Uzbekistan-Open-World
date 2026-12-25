extends RefCounted

static func capture(world: Node3D) -> Dictionary:
	var metro = world.get("metro")
	if metro==null or metro.active_line==null: return {}
	var line = metro.active_line
	var trains: Array = []
	for service in line.services:
		var state = {}
		for key in ["stop","next_stop","direction","side","wait","elapsed","duration","span"]:
			state[key] = service.get(key)
		state["doors"] = service.visual.open_amount
		trains.append(state)
	return {"line":metro.active_index,"entry":maxi(0,line.station_at(world.player.global_position)),
		"trains":trains,"riding":line.services.find(line.riding_service),
		"door_x":line.boarding_door_x,"waiting":line.first_train_waiting}

static func restore(world: Node3D,state: Dictionary) -> void:
	var metro = world.get("metro")
	if metro==null or state.is_empty(): return
	var index = int(state.get("line",-1))
	var routes = preload("res://game_moscow_geography.gd").METRO_LINES
	if index<0 or index>=routes.size(): return
	metro.open_line(index,clampi(int(state.get("entry",0)),0,routes[index].stops.size()-1))
	var line = metro.active_line
	var trains: Variant = state.get("trains",[])
	if not trains is Array: return
	for i in mini(line.services.size(),trains.size()):
		if not trains[i] is Dictionary: continue
		var data: Dictionary = trains[i]
		var service = line.services[i]
		service.stop = clampi(int(data.get("stop",0)),0,line.stops.size()-1)
		service.next_stop = clampi(int(data.get("next_stop",0)),0,line.stops.size()-1)
		service.direction = -1 if int(data.get("direction",1))<0 else 1
		service.visual.set_destination(service.direction,line.destination(service.direction))
		service.wait = maxf(0,float(data.get("wait",0)))
		service.elapsed = maxf(0,float(data.get("elapsed",0)))
		service.duration = maxf(0,float(data.get("duration",0)))
		service.span = float(data.get("span",0))
		var phase = clampf(service.elapsed/service.duration,0,1) if service.duration>0 else 0.0
		line.pose_train(service,line.stop_offsets[service.side][service.stop]+service.span*smoothstep(0,1,phase))
		service.visual.set_doors(clampf(float(data.get("doors",0)),0,1))
	line.first_train_waiting = bool(state.get("waiting",false))
	line.boarding_door_x = float(state.get("door_x",0))
	var riding = int(state.get("riding",-1))
	if riding>=0 and riding<line.services.size():
		line.riding_service = line.services[riding]
		world.player.set_seated(true)
		world.player.global_position = line.riding_service.visual.passenger_position(line.boarding_door_x,line.TRAIN_SEAT.y)
	line.refresh_boards()
