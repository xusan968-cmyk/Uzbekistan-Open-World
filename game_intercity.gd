extends RefCounted

const KEY = &"ffc_flight_arrival"
const FERGANA = "res://destinations/fergana_osm/explore.tscn"
const MOSCOW = "res://destinations/moscow.tscn"
const SHANGHAI = "res://destinations/shanghai.tscn"

static func travel(tree: SceneTree, scene: String, destination: String, persist: bool, clock: float) -> Error:
	tree.set_meta(KEY,{"destination":destination,"persistent":persist,"clock":clock})
	var result = tree.root.get_node("FfcLoading").open(scene)
	if result!=OK: tree.remove_meta(KEY)
	return result

static func arrive(tree: SceneTree, destination: String) -> Dictionary:
	var arrival: Variant = tree.get_meta(KEY,{})
	if not arrival is Dictionary or arrival.get("destination","")!=destination: return {}
	tree.remove_meta(KEY)
	tree.root.get_node("FfcAwards").arrived(destination)
	return arrival

