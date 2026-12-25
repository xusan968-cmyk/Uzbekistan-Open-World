extends RefCounted
## Local, independent controls for each arena. Disk access only on load/save.
const FILE="user://mode_controls.cfg"
const TITLES={"race":"Кольцевые гонки","football":"Футбол","tank":"Танковый бой","air":"Воздушный бой","shooter":"Перестрелка"}
const LABELS={"secondary":"Доп. оружие","ability":"Навык","closer":"Приблизить","farther":"Отдалить","forward":"Вперёд","back":"Назад","left":"Влево","right":"Вправо","sprint":"Бег","jump":"Прыжок","fire":"Огонь","aim":"Прицел / оптика","brake":"Тормоз","precision":"Точное наведение","reload":"Перезарядка","view":"Первое / третье лицо","shop":"Магазин","grenade":"Бросить гранату","grenade_type":"Сменить гранату","unarmed":"Убрать оружие / кулаки","throttle_up":"Увеличить тягу","throttle_down":"Уменьшить тягу","pitch_up":"Поднять нос","pitch_down":"Опустить нос","rocket":"Ракета","zoom":"Приближение","shot":"Удар по мячу","pass":"Пас","request":"Попросить пас","tackle":"Подкат","catch":"Поймать мяч руками","stick":"Стик","action":"Перезарядка / вверх","down":"Вниз","run":"Бег","tank_precision":"Точное наведение"}
var mode="shooter"
var bindings: Dictionary={}
var values: Dictionary={}
var layouts: Dictionary={}

func defaults() -> Dictionary:
	if mode=="air":return {"throttle_up":KEY_W,"throttle_down":KEY_S,"fire":-MOUSE_BUTTON_LEFT,"rocket":-MOUSE_BUTTON_RIGHT,"zoom":KEY_Z,"pitch_up":KEY_SPACE,"pitch_down":KEY_CTRL}
	var result={"forward":KEY_W,"back":KEY_S,"left":KEY_A,"right":KEY_D}
	if mode=="race":result.merge({"brake":KEY_SPACE,"recover":KEY_R})
	elif mode=="football":result.merge({"sprint":KEY_SHIFT,"shot":-MOUSE_BUTTON_LEFT,"pass":-MOUSE_BUTTON_RIGHT,"request":KEY_Q,"tackle":KEY_SPACE,"catch":KEY_E})
	elif mode=="tank":result.merge({"fire":-MOUSE_BUTTON_LEFT,"aim":-MOUSE_BUTTON_RIGHT,"brake":KEY_SPACE,"precision":KEY_SHIFT,"secondary":KEY_Z,"ability":KEY_X,"closer":KEY_EQUAL,"farther":KEY_MINUS})
	else:
		result.merge({"sprint":KEY_SHIFT,"jump":KEY_SPACE,"fire":-MOUSE_BUTTON_LEFT,"aim":-MOUSE_BUTTON_RIGHT,"reload":KEY_R,"view":KEY_V,"shop":KEY_B,"grenade":KEY_G,"grenade_type":KEY_C,"unarmed":KEY_X})
		for i in range(1,7):result["slot"+str(i)]=KEY_0+i
	return result

func reset() -> void:
	bindings=defaults();layouts.clear()
	values={"mouse_sensitivity":1.0,"touch_sensitivity":1.0,"invert_y":false,"deadzone":.12,"floating_stick":false,"auto_sprint":mode=="football"}

func install(id: String) -> void:
	mode=id;reset()
	var config=ConfigFile.new()
	if config.load(FILE)!=OK or not config.has_section(mode):
		legacy();return
	var keys=config.get_value(mode,"bindings",{})
	if keys is Dictionary:
		for action in bindings:
			var code=keys.get(action)
			if code is int and valid_code(code):bindings[action]=code
	for key in values:
		var value=config.get_value(mode,key,values[key])
		if values[key] is bool:
			if value is bool:values[key]=value
		elif (value is int or value is float) and is_finite(float(value)):
			values[key]=clampf(float(value),0,.4) if key=="deadzone" else clampf(float(value),.25,3)
	var saved=config.get_value(mode,"layout",{})
	if saved is Dictionary:
		for element in saved:
			var value=saved[element]
			if element is String and value is Vector3 and value.is_finite():layouts[element]=Vector3(clampf(value.x,.02,.98),clampf(value.y,.02,.98),clampf(value.z,.65,1.65))

func legacy() -> void:
	for action in bindings:
		if int(bindings[action])>0 and (mode=="football" or action in ["forward","back","left","right","sprint","jump","reload","view","brake","precision","throttle_up","throttle_down","pitch_up","pitch_down"]):
			bindings[action]=preload("res://game_session.gd").physical_key(int(bindings[action]))
	if mode in ["football","race"]:return
	var previous=clampf(preload("res://game_session.gd").camera_sensitivity/100.0,.25,3)
	values.mouse_sensitivity=previous;values.touch_sensitivity=previous
	if mode!="tank":return
	var old=ConfigFile.new()
	if old.load("user://special_controls.cfg")!=OK:return
	var speed=old.get_value("tank","sensitivity",1.0)
	if (speed is int or speed is float) and is_finite(float(speed)):
		values.mouse_sensitivity=clampf(previous*float(speed),.25,3);values.touch_sensitivity=values.mouse_sensitivity
	var fire=int(old.get_value("tank","fire_binding",0));var zoom=int(old.get_value("tank","zoom_binding",0))
	if fire in [1,2]:bind("fire",KEY_Q if fire==1 else KEY_CTRL)
	if zoom==1:bind("aim",KEY_ALT)
	var buttons=old.get_value("tank","buttons",{})
	if buttons is Dictionary:
		for index in ["0","1"]:
			var value=buttons.get(index)
			if value is Vector3 and value.is_finite():layouts["fire" if index=="0" else "aim"]=Vector3(clampf(value.x,.02,.98),clampf(value.y,.02,.98),clampf(value.z,.65,1.65))

func save() -> Error:
	var config=ConfigFile.new();var error=config.load(FILE)
	if error!=OK and error!=ERR_FILE_NOT_FOUND:return error
	config.set_value(mode,"bindings",bindings);config.set_value(mode,"layout",layouts)
	for key in values:config.set_value(mode,key,values[key])
	var temporary=FILE+".tmp";error=config.save(temporary)
	if error!=OK:return error
	error=DirAccess.rename_absolute(temporary,FILE)
	if error!=OK:DirAccess.remove_absolute(temporary)
	return error

static func valid_code(code: int) -> bool:
	return code!=0 and code not in [KEY_ESCAPE,KEY_F1] and (code>0 or -code in [1,2,3,8,9])

func bind(action: String,code: int) -> bool:
	if not bindings.has(action) or not valid_code(code):return false
	if mode=="tank":
		bindings[action]=code
		return true
	var previous=int(bindings[action])
	for other in bindings:
		if other!=action and bindings[other]==code:bindings[other]=previous;break
	bindings[action]=code;return true

func matches(event: InputEvent,action: String) -> bool:
	if not bindings.has(action):return false
	var code=int(bindings[action])
	if event is InputEventKey:return not event.echo and code>0 and (event.physical_keycode if event.physical_keycode else event.keycode)==code
	if event is InputEventMouseButton:return event.device>=0 and code<0 and event.button_index==-code
	return false

func held(action: String) -> bool:
	var code=int(bindings.get(action,0))
	return Input.is_physical_key_pressed(code) if code>0 else (code<0 and not OS.has_feature("android") and "--touch-preview" not in OS.get_cmdline_user_args() and Input.is_mouse_button_pressed(-code))

func movement() -> Vector2:
	if mode=="air":return Vector2(0,float(held("throttle_down"))-float(held("throttle_up")))
	return Vector2(float(held("right"))-float(held("left")),float(held("back"))-float(held("forward"))).limit_length()

func label(action: String) -> String:
	if mode=="race":return str({"forward":"Газ","back":"Тормоз / задний ход","brake":"Ручник / дрифт","recover":"Вернуться на трассу"}.get(action,LABELS.get(action,action)))
	if action=="action":return "Нос вверх" if mode=="air" else "Перезарядка"
	if action=="down" and mode=="air":return "Нос вниз"
	if action=="aim" and mode=="air":return "Приближение"
	if action=="fire" and mode=="air":return "Пулемёт"
	return "Оружие "+action.trim_prefix("slot") if action.begins_with("slot") else str(LABELS.get(action,action))
func touch_label(action: String) -> String:
	return str({"view":"Вид","grenade":"Граната","grenade_type":"Тип","action":"Нос ↑" if mode=="air" else "Зарядить","down":"Нос ↓","tank_precision":"Точнее","request":"Запрос","catch":"Ловля","menu":"Меню","shot":"Удар"}.get(action,label(action)))

func key_label(action: String) -> String:
	var code=int(bindings.get(action,0))
	if code<0:return {1:"ЛКМ",2:"ПКМ",3:"Колесо мыши",8:"Мышь 4",9:"Мышь 5"}.get(-code,"Мышь "+str(-code))
	return OS.get_keycode_string(code)

func look(relative: Vector2,mobile: bool) -> Vector2:
	return relative*float(values.touch_sensitivity if mobile else values.mouse_sensitivity)*Vector2(1,-1 if values.invert_y else 1)

func stick(raw: Vector2) -> Vector2:
	var length=raw.length();var dead=float(values.deadzone)
	return Vector2.ZERO if length<=dead else raw.normalized()*clampf((length-dead)/(1-dead),0,1)

func bounds(id: String,base: Rect2,screen: Vector2) -> Rect2:
	var value=layouts.get(id,Vector3(base.get_center().x/screen.x,base.get_center().y/screen.y,1))
	var extent=base.size*value.z;var margin=extent*.5+Vector2(8,8)
	var centre=(Vector2(value.x,value.y)*screen).clamp(margin,screen-margin)
	return Rect2(centre-extent*.5,extent)

func edit(id: String,centre: Vector2,screen: Vector2,factor: float) -> void:
	var at=(centre/screen).clamp(Vector2(.02,.02),Vector2(.98,.98))
	layouts[id]=Vector3(at.x,at.y,clampf(factor,.65,1.65))

func snapshot() -> Dictionary:return {"bindings":bindings.duplicate(),"values":values.duplicate(),"layouts":layouts.duplicate()}
func restore(state: Dictionary) -> void:
	bindings=state.bindings.duplicate();values=state.values.duplicate();layouts=state.layouts.duplicate()
