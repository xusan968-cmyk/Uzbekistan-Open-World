extends RefCounted

const CAREERS_FILE = "user://careers.cfg"
const SETTINGS_FILE = "user://settings.cfg"
const LEGACY_SAVE = "user://progress.cfg"
const DEFAULT_NICKNAME = "Игрок"
const NICKNAME_LIMIT = 24
const MENU = "res://game_menu.tscn"
const MUSIC_BUS = &"Music"
const HIGH_FPS = 0
const BALANCED = 1
const HIGH_DETAIL = 2
const STARTING_DOLLARS = 1000
const ACTIONS = {
	KEY_W:"Вперёд / газ", KEY_S:"Назад / задний ход", KEY_A:"Влево / руль влево",
	KEY_D:"Вправо / руль вправо", KEY_SHIFT:"Бег", KEY_SPACE:"Прыжок / ручник",
	KEY_E:"Сесть / выйти", KEY_F:"Действие", KEY_TAB:"Сменить героя", KEY_V:"Вид камеры"
}
const RESERVED = [
	KEY_ESCAPE,KEY_F6,KEY_F10,KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT,KEY_ENTER,KEY_KP_ENTER,KEY_HOME,KEY_END,
	KEY_0,KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6,KEY_7,KEY_8,KEY_9,
	KEY_M,KEY_R,KEY_X,KEY_H,KEY_G,KEY_J,KEY_P,KEY_CTRL,KEY_ALT,KEY_META
]

static var active_career = ""
static var preferred_career = ""
static var nickname = DEFAULT_NICKNAME
static var loaded = false
static var bindings: Dictionary = {}
static var music = 100.0
static var sound = 100.0
static var story_volume = 100.0
static var performance = BALANCED
static var show_fps = false
static var shooter_difficulty = 1
static var camera_sensitivity = 100.0

const WORLD_DEFAULTS = {"lan_enabled":true,"public_room":true,"max_players":4,"unlimited_money":false,"npc_limit":16,"npc_range":0,"police":true,"traffic_limit":0,"invincible_player":false,"invincible_car":false,"infinite_fuel":false,"fergana_size":2}
static var remote_world_options: Dictionary = {}
static var arcade_world_options: Dictionary = {}
static var world_cache: Dictionary = {}
static var world_cache_id = "!"

static func normalize_world_options(values: Dictionary) -> Dictionary:
	var result = WORLD_DEFAULTS.duplicate()
	for key in ["lan_enabled","public_room","unlimited_money","police","invincible_player","invincible_car","infinite_fuel"]:
		if values.get(key) is bool: result[key] = values[key]
	for key in ["max_players","npc_limit","npc_range","traffic_limit","fergana_size"]:
		if values.get(key) is int or values.get(key) is float: result[key] = int(values[key])
	result.max_players = clampi(result.max_players,2,4)
	result.npc_limit = clampi(result.npc_limit,0,64)
	result.npc_range = 0 if result.npc_range<=0 else clampi(result.npc_range,20,180)
	result.traffic_limit = clampi(result.traffic_limit,0,80)
	result.fergana_size = clampi(result.fergana_size,0,2)
	return result

static func world_options_for(id: String) -> Dictionary:
	var data = ConfigFile.new(); data.load(progress_path_for(id))
	var values = {}
	for key in WORLD_DEFAULTS: values[key] = data.get_value("world_settings",key,WORLD_DEFAULTS[key])
	return normalize_world_options(values)

static func world_rules() -> Dictionary:
	if not arcade_world_options.is_empty(): return arcade_world_options
	if not remote_world_options.is_empty(): return remote_world_options
	if world_cache_id!=active_career:
		world_cache = world_options_for(active_career); world_cache_id = active_career
	return world_cache

static func save_world_options(id: String,values: Dictionary) -> Error:
	if not careers().has(id): return ERR_DOES_NOT_EXIST
	var path = progress_path_for(id); var data = ConfigFile.new()
	var error = data.load(path)
	if error!=OK and error!=ERR_FILE_NOT_FOUND: return error
	var normalized = normalize_world_options(values)
	for key in normalized: data.set_value("world_settings",key,normalized[key])
	var pending = path+".world.tmp"
	error = data.save(pending)
	if error!=OK: return error
	error = DirAccess.rename_absolute(pending,path)
	if error==OK: world_cache_id = "!"
	else: DirAccess.remove_absolute(pending)
	return error

static func can_pay(balance: int,cost: int) -> bool:
	return cost<=0 or world_rules().unlimited_money or balance>=cost

static func charge(balance: int,cost: int) -> int:
	return balance if cost>0 and world_rules().unlimited_money else balance-cost

static func career_data() -> ConfigFile:
	var data = ConfigFile.new()
	data.load(CAREERS_FILE)
	return data

static func careers() -> Dictionary:
	var profiles = {}
	var data = career_data()
	if FileAccess.file_exists(LEGACY_SAVE):
		profiles["legacy"] = str(data.get_value("careers","legacy","Моя карьера"))
	if data.has_section("careers"):
		for id in data.get_section_keys("careers"):
			if id.is_valid_int() and id.to_int()>0:
				profiles[id] = str(data.get_value("careers",id))
	return profiles

static func next_career_id(data: ConfigFile) -> int:
	var id = maxi(1,int(data.get_value("menu","next_id",1)))
	while data.has_section_key("careers",str(id)) or FileAccess.file_exists(progress_path_for(str(id))):
		id += 1
	return id

static func create_career(title: String, city: String = "res://destinations/fergana_osm/explore.tscn", fergana_size := 0) -> String:
	var data = career_data()
	var id = next_career_id(data)
	var name = clean_title(title)
	if name.is_empty(): name = "Карьера %d" % id
	data.set_value("careers",str(id),name)
	data.set_value("menu","next_id",id+1)
	var state = ConfigFile.new()
	state.set_value("career", "origin", city)
	state.set_value("career", "current", city)
	state.set_value("housing", city, true)
	state.set_value("world_settings","fergana_size",clampi(fergana_size,0,2))
	if state.save(progress_path_for(str(id)))!=OK: return ""
	if data.save(CAREERS_FILE)!=OK:
		DirAccess.remove_absolute(progress_path_for(str(id)))
		return ""
	return str(id)

static func rename_career(id: String,title: String) -> bool:
	var name = clean_title(title)
	if name.is_empty() or not careers().has(id): return false
	var data = career_data()
	data.set_value("careers",id,name)
	return data.save(CAREERS_FILE)==OK

static func clean_title(title: String) -> String:
	return title.strip_edges().left(32)

static func select_career(id: String) -> void:
	active_career = id
	preferred_career = id
	var data = career_data()
	data.set_value("menu","selected",id)
	data.save(CAREERS_FILE)

static func progress_path() -> String:
	return progress_path_for(active_career)

static func progress_path_for(id: String) -> String:
	return LEGACY_SAVE if id.is_empty() or id=="legacy" else "user://career_%s.cfg" % id

static func clean_nickname(value: String) -> String:
	var cleaned = ""
	for character in value:
		var symbol = character.unicode_at(0)
		if symbol<32 or symbol==127 or symbol in [0x200E,0x200F,0x2028,0x2029] or (symbol>=0x202A and symbol<=0x202E) or (symbol>=0x2066 and symbol<=0x2069):
			continue
		cleaned += character
		if cleaned.length()>=NICKNAME_LIMIT: break
	return cleaned.strip_edges()

static func save_nickname(value: String) -> Error:
	var normalized = clean_nickname(value.strip_edges())
	if normalized.is_empty(): return ERR_INVALID_PARAMETER
	var data = career_data()
	data.set_value("profile","nickname",normalized)
	var error = data.save(CAREERS_FILE)
	if error==OK: nickname = normalized
	return error

static func load_preferences() -> void:
	if loaded: return
	loaded = true
	var data = ConfigFile.new()
	data.load(SETTINGS_FILE)
	var default_profile = HIGH_FPS if OS.has_feature("mobile") else BALANCED
	performance = clampi(int(data.get_value("video","performance",default_profile)),HIGH_FPS,HIGH_DETAIL)
	show_fps = bool(data.get_value("video","show_fps",false))
	shooter_difficulty = clampi(int(data.get_value("arcade", "shooter_difficulty", 1)), 0, 2)
	var identity = career_data()
	var saved_nickname = clean_nickname(str(identity.get_value("profile","nickname",DEFAULT_NICKNAME)))
	nickname = DEFAULT_NICKNAME if saved_nickname.is_empty() else saved_nickname
	preferred_career = str(identity.get_value("menu","selected",""))
	music = clampf(float(data.get_value("audio","music",100.0)),0.0,100.0)
	story_volume = clampf(float(data.get_value("audio","story",100.0)),0.0,100.0)
	sound = clampf(float(data.get_value("audio","master",100.0)),0.0,100.0)
	camera_sensitivity = clampf(float(data.get_value("controls","camera",100.0)),30.0,220.0)
	for action in ACTIONS:
		var physical = int(data.get_value("keys",str(action),action))
		if physical>0 and physical not in RESERVED and physical!=action: bindings[action] = physical
	apply_audio()

static func save_preferences() -> void:
	var data = ConfigFile.new()
	data.set_value("video","performance",performance)
	data.set_value("video","show_fps",show_fps)
	data.set_value("arcade", "shooter_difficulty", shooter_difficulty)
	data.set_value("audio","music",music)
	data.set_value("audio","master",sound)
	data.set_value("audio","story",story_volume)
	data.set_value("controls","camera",camera_sensitivity)
	for action in bindings:
		data.set_value("keys",str(action),bindings[action])
	data.save(SETTINGS_FILE)

static func apply_audio() -> void:
	var index = AudioServer.get_bus_index(MUSIC_BUS)
	if index<0:
		AudioServer.add_bus()
		index = AudioServer.bus_count-1
		AudioServer.set_bus_name(index,MUSIC_BUS)
		AudioServer.set_bus_send(index,&"Master")
	AudioServer.set_bus_mute(index,music<=0.0)
	AudioServer.set_bus_volume_db(index,linear_to_db(maxf(.0001,music/100.0)))
	AudioServer.set_bus_mute(0,sound<=0.0)
	AudioServer.set_bus_volume_db(0,linear_to_db(maxf(.0001,sound/100.0)))

static func physical_key(action: Key) -> Key:
	return int(bindings.get(action,action)) as Key

static func command(physical: Key) -> Key:
	for action in bindings:
		if bindings[action]==physical: return action
	return KEY_NONE if bindings.has(physical) else physical

static func held(action: Key) -> bool:
	return Input.is_physical_key_pressed(physical_key(action))

static func key_name(action: Key) -> String:
	return OS.get_keycode_string(physical_key(action))

static func bind(action: Key,key: Key) -> bool:
	if not ACTIONS.has(action) or key==KEY_NONE or key in RESERVED: return false
	var previous = physical_key(action)
	if key==previous: return true
	var other = command(key)
	if ACTIONS.has(other): set_binding(other,previous)
	set_binding(action,key)
	return true

static func set_binding(action: Key,key: Key) -> void:
	if key==action: bindings.erase(action)
	else: bindings[action] = key

static func city_state(id: String) -> Dictionary:
	var state = ConfigFile.new()
	state.load(progress_path_for(id))
	var fallback = "res://destinations/fergana_osm/explore.tscn"
	if state.has_section("moscow"): fallback = "res://destinations/moscow.tscn"
	elif state.has_section("shanghai"): fallback = "res://destinations/shanghai.tscn"
	var current = str(state.get_value("career","current",fallback))
	var origin = str(state.get_value("career","origin",current))
	return {"current":current,"origin":origin}

static func record_city(scene: String) -> void:
	if active_career.is_empty(): return
	var info = city_state(active_career)
	var state = ConfigFile.new()
	state.load(progress_path())
	state.set_value("career","origin",info.origin)
	state.set_value("career","current",scene)
	state.set_value("housing",info.origin,true)
	state.save(progress_path())

static func city_name(scene: String) -> String:
	return "Москва" if "moscow" in scene else ("Шанхай" if "shanghai" in scene else "Фергана")

static func balance_label(id: String) -> String:
	var city = city_state(id).current
	var state = ConfigFile.new()
	state.load(progress_path_for(id))
	var section = "moscow" if "moscow" in city else ("shanghai" if "shanghai" in city else "courier")
	var key = "rubles" if section=="moscow" else ("yuan" if section=="shanghai" else "wallet")
	var symbol = " ₽" if section=="moscow" else (" ¥" if section=="shanghai" else " $")
	return ("∞" if world_options_for(id).unlimited_money else str(maxi(0,int(state.get_value(section,key,1000)))))+symbol

static func owns_home(scene: String) -> bool:
	var info = city_state(active_career)
	var state = ConfigFile.new()
	state.load(progress_path())
	return scene==info.origin or bool(state.get_value("housing",scene,false))

static func delete_career(id: String) -> bool:
	if not careers().has(id): return false
	var path = progress_path_for(id)
	var pending = path+".deleting"
	var exists = FileAccess.file_exists(path)
	if exists and DirAccess.rename_absolute(path,pending)!=OK: return false
	var data = career_data()
	if data.has_section_key("careers",id): data.erase_section_key("careers",id)
	if str(data.get_value("menu","selected",""))==id: data.set_value("menu","selected","")
	if data.save(CAREERS_FILE)!=OK:
		if exists: DirAccess.rename_absolute(pending,path)
		return false
	if exists: DirAccess.remove_absolute(pending)
	var book=Engine.get_main_loop().root.get_node_or_null("FfcAwards")
	if book!=null:book.forget(id)
	if active_career==id: active_career = ""
	if preferred_career==id: preferred_career = ""
	return true
