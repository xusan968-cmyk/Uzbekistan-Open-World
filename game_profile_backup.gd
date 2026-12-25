extends RefCounted

const Session = preload("res://game_session.gd")
const HEADER = "FFC player profile 1\n"
const EXTENSION = "ffcprofile"
const MAX_BYTES = 4 * 1024 * 1024
const STAGED_INDEX = "user://careers.import.cfg"

static func export_to(path: String) -> Error:
	var book=Engine.get_main_loop().root.get_node_or_null("FfcAwards")
	var copies: Array[Dictionary] = []
	var titles = Session.careers()
	for id in titles:
		var saved: Dictionary = {}
		var location = Session.progress_path_for(id)
		if FileAccess.file_exists(location):
			var config = ConfigFile.new()
			var load_error = config.load(location)
			if load_error!=OK: return load_error
			for section in config.get_sections():
				var entries: Dictionary = {}
				for key in config.get_section_keys(section):
					entries[key] = config.get_value(section,key)
				saved[section] = entries
		copies.append({"title":titles[id],"save":saved})
	var payload = var_to_bytes({"nickname":Session.nickname,"careers":copies,"profile_awards":book.snapshot("profile") if book!=null else {},"arcade":book.snapshot("arcade") if book!=null else {}})
	if payload.size()>MAX_BYTES: return ERR_OUT_OF_MEMORY
	var file = FileAccess.open(path,FileAccess.WRITE)
	if file==null: return FileAccess.get_open_error()
	if not file.store_buffer(HEADER.to_utf8_buffer()) or not file.store_buffer(payload):
		return ERR_FILE_CANT_WRITE
	file.flush()
	return file.get_error()

static func import_from(path: String) -> Dictionary:
	var file = FileAccess.open(path,FileAccess.READ)
	if file==null: return {"error":FileAccess.get_open_error()}
	if file.get_buffer(HEADER.length())!=HEADER.to_utf8_buffer():
		return {"error":ERR_FILE_UNRECOGNIZED}
	var payload = file.get_buffer(MAX_BYTES+1)
	if payload.is_empty() or payload.size()>MAX_BYTES:
		return {"error":ERR_FILE_CORRUPT}
	var data = bytes_to_var(payload)
	if not valid_backup(data): return {"error":ERR_FILE_CORRUPT}
	var nickname = Session.clean_nickname(data["nickname"])
	var index = Session.career_data()
	var progress={}
	var created = PackedStringArray()
	var first = ""
	for entry in data["careers"]:
		var id = str(Session.next_career_id(index))
		progress["career_"+id]=entry.get("awards",{})
		if first.is_empty(): first = id
		var config = ConfigFile.new()
		var saved: Dictionary = entry["save"]
		for section in saved:
			for key in saved[section]:
				config.set_value(section,key,saved[section][key])
		if not saved.is_empty():
			var target = Session.progress_path_for(id)
			var err = config.save(target)
			if err!=OK:
				remove_created(created)
				return {"error":err}
			created.append(target)
		var name = Session.clean_title(entry["title"])
		index.set_value("careers",id,name if not name.is_empty() else "Карьера "+id)
		index.set_value("menu","next_id",int(id)+1)
	index.set_value("profile","nickname",nickname)
	var err = index.save(STAGED_INDEX)
	if err==OK: err = DirAccess.rename_absolute(STAGED_INDEX,Session.CAREERS_FILE)
	if err!=OK:
		remove_created(created)
		if FileAccess.file_exists(STAGED_INDEX): DirAccess.remove_absolute(STAGED_INDEX)
		return {"error":err}
	Session.nickname = nickname
	var book=Engine.get_main_loop().root.get_node_or_null("FfcAwards")
	if book!=null:
		for group in progress:book.restore(group,progress[group])
		book.restore("profile",data.get("profile_awards",{}))
		book.restore("arcade",data.get("arcade",{}))
	return {"error":OK,"count":data["careers"].size(),"first":first}

static func valid_backup(data: Variant) -> bool:
	if not data is Dictionary or not data.get("nickname") is String or not data.get("careers") is Array:
		return false
	if Session.clean_nickname(data["nickname"]).is_empty() or data["careers"].size()>512: return false
	for entry in data["careers"]:
		if not entry is Dictionary or not entry.get("title") is String or not entry.get("save") is Dictionary:
			return false
		if entry["save"].size()>128: return false
		for section in entry["save"]:
			var entries = entry["save"][section]
			if not valid_key(section) or not entries is Dictionary or entries.size()>512:
				return false
			for key in entries:
				if not valid_key(key): return false
	return true

static func valid_key(key: Variant) -> bool:
	if not key is String or key.is_empty() or key.length()>100: return false
	return not ("\n" in key or "\r" in key or "[" in key or "]" in key or "=" in key)

static func remove_created(paths: PackedStringArray) -> void:
	for path in paths: DirAccess.remove_absolute(path)
