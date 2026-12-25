extends RefCounted

# All playable maps must provide these shared systems; city-specific transport stays local.
const REQUIRED := ["police","traffic","vehicles","drift","carjacking","weapons","pedestrians","buses","phone","weather","animations","story","family","football","phone_map","day_cycle","sleep","professions","first_person","tank_controls"]

static func components(city: Node3D) -> Dictionary:
	var mechanics: Node = city.get("mechanics")
	var local_buses: Node = city.get("buses")
	var local_weather: Node = city.get("weather")
	var car: Node = city.get("personal_car")
	if mechanics!=null:
		local_buses = mechanics.buses
		local_weather = mechanics.weather
	elif local_buses==null: local_buses = city.get("public_transport")
	return {"tank_controls":city.get("tank_controls"),"first_person":city.get("first_person"),"professions":city.get("professions"),"police":city.get("law"),"traffic":city.get("traffic"),"vehicles":car,"drift":car,
		"carjacking":city.get("vehicle_access"),"weapons":city.get("weapons"),"pedestrians":city.get("crowd"),
		"buses":local_buses,"phone":city.hud.phone,"weather":local_weather,"animations":city.player.avatar,
		"story":city.get("story"),"family":city.get("family"),"football":city.get("football"),"phone_map":city.hud.phone.map_tools,"day_cycle":city.get_node_or_null("DayCycle"),"sleep":city.get_node_or_null("Sleep")}

static func missing(city: Node3D) -> Array[String]:
	var systems := components(city)
	var absent: Array[String] = []
	for id in REQUIRED:
		if not is_instance_valid(systems.get(id)): absent.append(id)
	return absent
