extends CanvasLayer

const Session=preload("res://game_session.gd")
const PATH="user://achievements.cfg"
const BOOK={
	"wanted": {"group":"career","tier":0,"goal":1,"title":"На первых полосах","task":"Получите шесть звёзд розыска."},
	"siege": {"group":"career","tier":1,"goal":1,"title":"Последний рубеж","task":"При шести звёздах одолейте весь состав погони, включая оба танка."},
	"escape": {"group":"career","tier":2,"goal":1,"title":"Исчезнуть без следа","task":"Уйдите от погони с шестью звёздами без ареста."},
	"grand": {"group":"career","tier":1,"goal":1000,"title":"Своя тысяча","task":"Заработайте 1 000 за работу, доставки или миссии."},
	"fortune": {"group":"career","tier":2,"goal":10000,"title":"Своим трудом","task":"Заработайте 10 000 за карьеру без учёта стартовых денег."},
	"abroad": {"group":"career","tier":0,"goal":1,"title":"Первый штамп","task":"Прилетите в другой город за границей."},
	"traveller": {"group":"career","tier":1,"goal":3,"title":"Весь мир FFC","task":"Прилетите в каждый из трёх городов."},
	"parcel": {"group":"career","tier":0,"goal":1,"title":"В добрые руки","task":"Доставьте первую посылку."},
	"express": {"group":"career","tier":1,"goal":10,"title":"Точно по адресу","task":"Доставьте 10 посылок."},
	"taxi": {"group":"career","tier":0,"goal":1,"title":"По счётчику","task":"Довезите пассажира, работая таксистом."},
	"office": {"group":"career","tier":0,"goal":1,"title":"Входящие разобраны","task":"Завершите рабочий день в офисе."},
	"train": {"group":"career","tier":1,"goal":1,"title":"По расписанию","task":"Завершите рейс машиниста."},
	"pilot": {"group":"career","tier":1,"goal":1,"title":"Капитан борта","task":"Выполните междугородний рейс пилота."},
	"police": {"group":"career","tier":1,"goal":1,"title":"На страже","task":"Завершите задание полицейского."},
	"soldier_tank": {"group":"career","tier":1,"goal":1,"title":"Броневой щит","task":"Завершите боевую смену на танке."},
	"soldier_fighter": {"group":"career","tier":1,"goal":1,"title":"Чистое небо","task":"Выполните боевой вылет на истребителе."},
	"versatile": {"group":"career","tier":2,"goal":7,"title":"Семь форм","task":"Завершите смену в каждой из семи рабочих ролей."},
	"morning": {"group":"career","tier":3,"goal":1,"title":"Город просыпается","task":"Снимите город основной камерой с 06:00 до 06:09.","clue":"Что видит телефон в первые минуты после сна?"},
	"rush": {"group":"career","tier":3,"goal":1,"title":"Папарацци","task":"Сделайте снимок при шести звёздах розыска.","clue":"Шесть звёзд достойны обложки."},
	"escape_one": {"group":"career","tier":0,"goal":1,"title":"Оторвался","task":"Скройтесь от полиции при любом уровне розыска."},
	"podium": {"group":"arcade","tier":0,"goal":1,"title":"На пьедестале","task":"Финишируйте в первой тройке."},
	"tracks": {"group":"arcade","tier":1,"goal":2,"title":"Два горизонта","task":"Победите на обеих гоночных трассах."},
	"league": {"group":"arcade","tier":2,"goal":10,"title":"Гонщик сезона","task":"Выиграйте 10 гонок."},
	"draw": {"group":"arcade","tier":3,"goal":1,"title":"Договорились","task":"Завершите футбольный матч со счётом 0:0.","clue":"Два вратаря могут гордиться собой."},
	"goals": {"group":"arcade","tier":1,"goal":1,"title":"Голевая феерия","task":"Забейте командой хотя бы 3 гола в одном матче."},
	"close": {"group":"arcade","tier":3,"goal":1,"title":"Девятый раунд","task":"Выиграйте перестрелку со счётом 5:4.","clue":"Всё решится в самом последнем раунде."},
	"expert": {"group":"arcade","tier":2,"goal":1,"title":"На пределе","task":"Выиграйте одиночную перестрелку на высшей сложности."},
	"squad": {"group":"arcade","tier":2,"goal":1,"title":"Все в строю","task":"Выиграйте танковый бой без потерь в команде."},
	"wings": {"group":"arcade","tier":1,"goal":5,"title":"Крылья победы","task":"Выиграйте 5 воздушных боёв."},
	"champ": {"group":"arcade","tier":2,"goal":30,"title":"Легенда арены","task":"Одержите 30 побед в любых мини-играх."},
	"family": {"group":"career","tier":0,"goal":1,"title":"Двое в городе","task":"Смените героя в карьере."},
	"sleep": {"group":"career","tier":0,"goal":1,"title":"До рассвета","task":"Проснитесь дома после ночного сна."},
	"photo": {"group":"career","tier":0,"goal":1,"title":"Свой ракурс","task":"Сохраните снимок на игровой телефон."},
	"shift": {"group":"career","tier":0,"goal":1,"title":"Первая зарплата","task":"Завершите смену по любой профессии."},
	"story": {"group":"career","tier":0,"goal":1,"title":"Завязка","task":"Пройдите первую сюжетную миссию."},
	"work": {"group":"career","tier":1,"goal":5,"title":"Рабочая неделя","task":"Завершите 5 смен."},
	"speed": {"group":"career","tier":1,"goal":1,"title":"Пятая передача","task":"Разгонитесь за рулём до 145 км/ч."},
	"drift": {"group":"career","tier":1,"goal":1,"title":"Боком по городу","task":"Преодолейте 30 м в одном заносе."},
	"veteran": {"group":"career","tier":2,"goal":25,"title":"Мастер смены","task":"Завершите 25 смен в профиле."},
	"finale": {"group":"career","tier":2,"goal":1,"title":"Финальные титры","task":"Завершите все сюжетные миссии."},
	"midnight": {"group":"career","tier":3,"goal":1,"title":"Полуночный портрет","task":"Сделайте селфи с 00:00 до 00:09.","clue":"Когда часы обнулятся, смените ракурс."},
	"postcard": {"group":"career","tier":3,"goal":1,"title":"Три открытки","task":"Сделайте по снимку в Фергане, Москве и Шанхае.","clue":"Одна камера, три города."},
	"finish": {"group":"arcade","tier":0,"goal":1,"title":"Клетчатый флаг","task":"Завершите гонку на любом месте."},
	"match": {"group":"arcade","tier":0,"goal":1,"title":"До свистка","task":"Доиграйте футбольный матч до конца."},
	"race": {"group":"arcade","tier":1,"goal":1,"title":"Фотофиниш","task":"Придите первым в гонке."},
	"football": {"group":"arcade","tier":1,"goal":1,"title":"Три очка","task":"Выиграйте футбольный матч."},
	"shooter": {"group":"arcade","tier":1,"goal":1,"title":"Решающий раунд","task":"Выиграйте матч в перестрелке."},
	"tank": {"group":"arcade","tier":1,"goal":1,"title":"Стальной кулак","task":"Победите в танковом бою."},
	"air": {"group":"arcade","tier":1,"goal":1,"title":"Высший пилотаж","task":"Выиграйте воздушный бой."},
	"clean": {"group":"arcade","tier":2,"goal":1,"title":"Идеальная траектория","task":"Выиграйте гонку без касаний ограждения и возвратов на трассу."},
	"sweep": {"group":"arcade","tier":2,"goal":1,"title":"Без ответа","task":"Выиграйте перестрелку со счётом 5:0."},
	"armour": {"group":"arcade","tier":2,"goal":1,"title":"Заводская краска","task":"Победите в бою 5×5, сохранив весь запас прочности танка."},
	"ace": {"group":"arcade","tier":2,"goal":1,"title":"Ни царапины","task":"Победите в воздушном бою со 100% прочности."},
	"all": {"group":"arcade","tier":2,"goal":5,"title":"Пять вершин","task":"Одержите победу в каждой из пяти мини-игр."},
	"keeper": {"group":"arcade","tier":3,"goal":1,"title":"Замок на воротах","task":"Выиграйте за вратаря, не пропустив ни гола.","clue":"За спиной сетка, на табло ноль."},
	"van": {"group":"arcade","tier":3,"goal":1,"title":"Маршрут экспресс","task":"Победите в гонке на Damas.","clue":"На старте есть место для целой семьи."}
}
const MODES=["race","football","tank","air","shooter"]
var records=ConfigFile.new()
var pending=false
var queue:Array[String]=[]
var showing=false

func _ready():
	layer=120
	process_mode=Node.PROCESS_MODE_ALWAYS
	var err=records.load(PATH)
	if err!=OK and err!=ERR_FILE_NOT_FOUND:
		push_warning("Cannot read achievement data: "+error_string(err))
		records=ConfigFile.new()

	for group in records.get_sections():
		if group.begins_with("career_"):
			restore("profile",snapshot(group))
			records.erase_section(group)
			dirty()

func section(id:String,_slot:String)->String:
	return "arcade" if BOOK[id].group=="arcade" else "profile"

func count(id:String,slot:String)->int:
	return int(records.get_value(section(id,slot),id,0))

func dirty():
	if pending:return
	pending=true
	flush.call_deferred()

func flush():
	if not pending:return
	pending=false
	var err=records.save(PATH+".tmp")
	if err==OK:err=DirAccess.rename_absolute(ProjectSettings.globalize_path(PATH+".tmp"),ProjectSettings.globalize_path(PATH))
	if err!=OK:
		push_warning(error_string(err))
		queue.append("")
		show_next()

func _exit_tree():
	if pending:flush()

func award(id:String,value:int=1,quiet=false):
	var slot=Session.active_career
	var item=BOOK[id]
	if not allowed(item.group=="arcade"):return
	var n=mini(item.goal,value)
	if n<=count(id,slot):return
	records.set_value(section(id,slot),id,n)
	dirty()
	if n<item.goal or quiet:return
	queue.append(id)
	show_next()

const ROLES=["taxi","police","train","office","pilot","soldier_tank","soldier_fighter"]
const FLAGS={"views":7,"cities":7,"circuits":3,"missions":15}
var selected_slot=""
var arcade_locked=false

func blocked(rules:Dictionary)->bool:
	return rules.get("unlimited_money",false) or rules.get("invincible_player",false)

func begin_arcade():
	# Arcade applies its own combat rules. Remember the selected career before that override.
	var slot=selected_slot if not selected_slot.is_empty() else Session.active_career
	arcade_locked=blocked(Session.world_options_for(slot)) if not slot.is_empty() else false

func allowed(arcade=false)->bool:
	if arcade and arcade_locked:return false
	if not arcade and Session.active_career.is_empty():return false
	return not blocked(Session.world_rules()) and not blocked(Session.remote_world_options)

func increment(id:String,delta:int=1):
	if delta>0:award(id,count(id,Session.active_career)+delta)

func mark(group:String,key:String,bit:int)->int:
	var flags=int(records.get_value(group,key,0))
	if (flags&bit)==0:
		flags|=bit
		records.set_value(group,key,flags)
		dirty()
	var n=0
	while flags>0:
		n+=flags&1
		flags>>=1
	return n

func earned(amount:int):
	if amount<=0 or not allowed():return
	increment("grand",amount)
	increment("fortune",amount)

func delivery(amount:int):
	if not allowed():return
	earned(amount)
	award("parcel")
	increment("express")

func shift(role:String,amount:int):
	if not allowed():return
	earned(amount)
	for id in ["shift","work","veteran"]:increment(id)
	if role in ROLES:
		award(role)
		var n=0
		for id in ROLES:n+=count(id,Session.active_career)
		award("versatile",n)

func chapter(index:int,total:int,reward:int):
	if not allowed():return
	earned(reward)
	if index==0:award("story")
	if mark("profile","missions",1<<index)>=total:award("finale")

func arrived(destination:String):
	if not allowed():return
	var cities=["fergana","moscow","shanghai"]
	var index=cities.find(destination)
	if index<0:return
	award("abroad")
	award("traveller",mark("profile","cities",1<<index))

func photo(city:Node,front:bool):
	if not is_instance_valid(city) or not allowed():return
	var day=city.get_node_or_null("DayCycle")
	if day==null:return
	award("photo")
	var minutes=posmod(360+floori(day.holder.clock*.8),1440)
	if front and minutes<10:award("midnight")
	if not front and minutes>=360 and minutes<370:award("morning")
	if city.get("law")!=null and city.law.level==6:award("rush")
	var bit=2 if "moscow" in city.scene_file_path else (4 if "shanghai" in city.scene_file_path else 1)
	if mark("profile","views",bit)==3:award("postcard")

func driving(car):
	if car.get("drifting")==null:return
	if car.drifting and car.drift_distance>=30:award("drift")
	if car.speed>=145./3.6:award("speed")

func win(mode:String):
	if not allowed(true):return
	award(mode)
	increment("champ")
	if mode=="air":increment("wings")
	var wins=0
	for id in MODES:wins+=count(id,"")
	award("all",wins)

func race_result(race):
	if not allowed(true):return
	award("finish")
	if race.rank()<=3:award("podium")
	if race.rank()!=1:return
	win("race")
	increment("league")
	award("tracks",mark("arcade","circuits",2 if race.track.sunset else 1))
	if race.clean_run:award("clean")
	if race.cars[0].get_meta("cabin_model","")=="pickup":award("van")

func match_result(game):
	if not allowed(true):return
	var side:int=game.local_team
	match game.arcade_mode:
		"football":
			var slot:int=game.football.local_slot
			var state=game.football.match_state
			if slot<0 or state.phase!="full_time":return
			award("match")
			side=floori(slot/11.)
			if state.score[0]==0 and state.score[1]==0:award("draw")
			if state.score[side]>=3:award("goals")
			if state.score[side]>state.score[1-side]:
				win("football")
				if slot%11==0 and state.score[1-side]==0:award("keeper")
		"tank":
			if game.tank_match.winner==side or (game.tank_match.winner<0 and game.score[side]>game.score[1-side]):
				win("tank")
				if game.score[1-side]==0:award("squad")
				if game.tank_match.team_size==5 and game.active_car.durability==game.active_car.max_hp:award("armour")
		"shooter":
			if game.score[side]>=5 and game.score[side]>game.score[1-side]:
				win("shooter")
				if game.score[1-side]==4:award("close")
				if game.arcade_network==null and game.shooter_difficulty==2:award("expert")
				if game.score[1-side]==0:award("sweep")
		"air":
			if game.kills>=3:
				win("air")
				if game.air_hull>=100:award("ace")

func show_next():
	if showing or queue.is_empty() or not is_inside_tree() or is_queued_for_deletion():return
	showing=true
	var id=queue.pop_front()
	var note=PanelContainer.new()
	var skin=StyleBoxFlat.new()
	skin.bg_color=Color("101f32f5")
	skin.set_content_margin_all(12)
	skin.border_color=Color("e7bd71")
	skin.border_width_left=4
	skin.set_corner_radius_all(9)
	note.add_theme_stylebox_override("panel",skin)
	add_child(note)
	note.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var label=Label.new()
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color",Color("ffe3a6"))
	label.text=tr("Не удалось сохранить достижения") if id=="" else tr("Получено достижение")+"  ·  "+tr(BOOK[id].title)
	note.add_child(label)
	note.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP,Control.PRESET_MODE_MINSIZE)
	note.position.y=12
	note.modulate.a=0.
	var tween=create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(note,"modulate:a",1.,.18)
	tween.tween_interval(2.1)
	tween.tween_property(note,"modulate:a",0.,.25)
	tween.tween_callback(note.queue_free)
	tween.tween_callback(func():showing=false;show_next())

# Profile backup assigns new career IDs on import. Store progress by entry.
func snapshot(group:String)->Dictionary:
	var result={}
	if records.has_section(group):
		for key in records.get_section_keys(group):result[key]=records.get_value(group,key)
	return result

func restore(group:String,values:Variant):
	if not values is Dictionary:return
	if group.begins_with("career_"):group="profile"
	for key in values:
		if not key is String or not values[key] is int:continue
		var old=int(records.get_value(group,key,0))
		if FLAGS.has(key) and (key=="circuits")==(group=="arcade"):
			records.set_value(group,key,old|(values[key]&FLAGS[key]))
		elif BOOK.has(key) and (BOOK[key].group=="arcade")==(group=="arcade"):
			records.set_value(group,key,maxi(old,mini(values[key],BOOK[key].goal)))
	if group=="profile":
		var roles=0
		for role in ROLES:roles+=count(role,"")
		records.set_value(group,"versatile",maxi(roles,count("versatile","")))
		for flag in ["cities","views","missions"]:
			var bits=int(records.get_value(group,flag,0))
			if flag=="cities":records.set_value(group,"traveller",maxi(count("traveller",""),int(bits&1)+int((bits>>1)&1)+int((bits>>2)&1)))
			elif bits==FLAGS[flag]:records.set_value(group,"postcard" if flag=="views" else "finale",1)
	if group=="arcade":
		var wins=0
		for id in MODES:wins+=count(id,"")
		records.set_value(group,"all",wins)
	dirty()

func forget(slot:String):
	if records.has_section("career_"+slot):
		records.erase_section("career_"+slot)
		dirty()
