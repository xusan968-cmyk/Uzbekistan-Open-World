extends RefCounted

const SAVE_PATH = "user://touch_layout.cfg"
const MIN_SCALE = .65
const MAX_SCALE = 1.65
var presets: Dictionary = {}
var wheel_enabled=true
var wheel_sensitivity=1.0
var wheel_return=true

func wheel_options() -> Dictionary:return {"enabled":wheel_enabled,"sensitivity":wheel_sensitivity,"return":wheel_return}
func restore_wheel(values: Dictionary) -> void:
	if values.get("enabled") is bool:wheel_enabled=values.enabled
	if values.get("return") is bool:wheel_return=values["return"]
	var sensitivity=values.get("sensitivity",1.0)
	if (sensitivity is int or sensitivity is float) and is_finite(float(sensitivity)):wheel_sensitivity=clampf(float(sensitivity),.5,1.8)

func bounds(group: String,id: String,center: Vector2,base_size: Vector2,screen: Vector2) -> Rect2:
	var layout: Dictionary = presets.get(group,{}).get(id,{})
	var reference: Vector2 = layout.get("center",Vector2.INF)
	var extent = base_size*factor(group,id)
	var mapped = reference*screen if reference.is_finite() else center
	var margin = extent*.5+Vector2(14,14)
	mapped = mapped.clamp(margin,screen-margin)
	return Rect2(mapped-extent*.5,extent)

func edit(group: String,id: String,center: Vector2,screen: Vector2,scale_factor: float) -> void:
	var layout: Dictionary = presets.get(group,{})
	layout[id] = {"center":(center/screen).clamp(Vector2.ZERO,Vector2.ONE),
		"scale":clampf(scale_factor,MIN_SCALE,MAX_SCALE)}
	presets[group] = layout

func factor(group: String,id: String) -> float:
	return presets.get(group,{}).get(id,{}).get("scale",1.0)

func load_from(file: String=SAVE_PATH) -> void:
	var config = ConfigFile.new()
	if config.load(file)!=OK: return
	var wheel=config.get_value("controls","wheel",{})
	if wheel is Dictionary:restore_wheel(wheel)
	var content = config.get_value("controls","layout",{})
	if not content is Dictionary: return
	for group in ["walk","drive","cockpit"]:
		var saved = content.get(group,{})
		if not saved is Dictionary: continue
		for id in saved:
			var entry = saved[id]
			if not id is String or not entry is Dictionary: continue
			var center = entry.get("center",Vector2.INF)
			var scale_factor = entry.get("scale",1.0)
			if not center is Vector2 or not center.is_finite(): continue
			if not (scale_factor is float or scale_factor is int) or not is_finite(float(scale_factor)): continue
			edit(group,id,center,Vector2.ONE,float(scale_factor))

func save_to(file: String=SAVE_PATH) -> Error:
	var config = ConfigFile.new()
	config.set_value("controls","layout",presets)
	config.set_value("controls","wheel",wheel_options())
	var temporary=file+".tmp";var error=config.save(temporary)
	if error!=OK:return error
	error=DirAccess.rename_absolute(temporary,file)
	if error!=OK:DirAccess.remove_absolute(temporary)
	return error
