extends RefCounted

static func site(world: Node3D) -> Dictionary:
	if "fergana_osm" in world.scene_file_path:
		var d: Dictionary = world.data.stadium
		return {"name":"Истиклол · Нефтчи","at":Vector3(d.center[0],.13,d.center[1]),"yaw":d.yaw,
			"length":d.length,"width":d.width,"gate":Vector3(d.entry[0],.14,d.entry[1])}
	if "moscow" in world.scene_file_path:
		return {"name":"Лужники","at":Vector3(-82,.14,377),"yaw":0.0,"length":62.0,"width":32.9,"gate":Vector3(-18,.14,377)}
	return {"name":"Футбольный парк · Шанхай","at":Vector3(-503,.15,-503),"yaw":0.0,"length":84.0,"width":52.0,"gate":Vector3(-503,.15,-540)}

static func mount(world: Node3D) -> Node3D:
	var controller = load("res://game_football.gd").new()
	controller.name = "Football"
	world.add_child(controller)
	controller.install(world,site(world))
	return controller
