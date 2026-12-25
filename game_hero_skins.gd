extends RefCounted
const FILE="user://hero_skins.cfg"
const CHOICES={"bakhtiyor":{"casual":"Городской","hoodie":"Спортивный","punk_jacket":"Уличная куртка","business":"Деловой"},"mukhlisa":{"woman_casual":"Повседневный","woman_dress":"Платье","suit":"Деловой костюм","worker":"Рабочий"}}
static var loaded=false
static var selected={"bakhtiyor":"casual","mukhlisa":"woman_casual"}
static func model_for(female: bool) -> String:
	if not loaded:
		loaded=true;var file=ConfigFile.new();file.load(FILE)
		for id in selected:
			var model=str(file.get_value("heroes",id,selected[id]))
			if CHOICES[id].has(model):selected[id]=model
	return selected["mukhlisa" if female else "bakhtiyor"]
static func save(values: Dictionary) -> Error:
	var file=ConfigFile.new()
	for id in selected:
		if not CHOICES[id].has(values.get(id)):return ERR_INVALID_DATA
		file.set_value("heroes",id,values[id])
	var err=file.save(FILE)
	if err==OK:selected=values.duplicate();loaded=true
	return err
