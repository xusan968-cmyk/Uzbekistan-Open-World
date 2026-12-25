extends RefCounted

# One catalogue drives facades, map categories and the phone directory.
const TYPES = {
	"shop":["Магазины","dcac65","М"],"supermarket":["Супермаркеты","e5be62","С"],
	"market":["Базары","e6a45e","Б"],"bank":["Банки","80c9a0","$"],
	"cafe":["Кафе","d7a4cc","К"],"restaurant":["Рестораны","e4a18e","Р"],
	"hospital":["Больницы","9cdbdf","+"],"clinic":["Поликлиники","9edbc9","+"],
	"pharmacy":["Аптеки","9cdca4","А"],"government":["Госучреждения","aabedf","Г"],
	"education":["Образование","e4d59a","Ш"],"police":["Полиция","92bcf0","П"],
	"post":["Почта","94c8e3","П"],"office":["Офисы и услуги","b5bdcf","О"],
	"workshop":["Автосервисы","c7b69c","Т"],"fuel":["АЗС","d4b889","З"],
	"worship":["Мечети","a7d5b8","М"],"hotel":["Гостиницы","beabd8","Н"],
	"civic":["Культура и общественные места","c7b5dd","Д"]}
const WALLS = {"hospital":"dbe8e5","clinic":"d6e4d9","pharmacy":"d2e6d3",
	"government":"e2d9c4","bank":"ddd6c6","education":"e5d6b7","police":"cfdae2",
	"market":"dbc7a5","supermarket":"d7d5c9","shop":"dfc7aa","restaurant":"e0c3af",
	"cafe":"dfcdb8","office":"d3dbe0","hotel":"e0d4bf","workshop":"b9c4c3","post":"d7dfdf"}

static func ink(kind: String) -> Color:
	return Color(TYPES.get(kind,["","9de1c9",""])[1])

static func title(kind: String) -> String:
	return str(TYPES.get(kind,["Другие места"])[0])

static func category_name(kind: String) -> String:
	return {"shop":"МАГАЗИН","supermarket":"СУПЕРМАРКЕТ","market":"БАЗАР","bank":"Halal Bank",
		"cafe":"КАФЕ","restaurant":"РЕСТОРАН","hospital":"БОЛЬНИЦА","clinic":"ПОЛИКЛИНИКА",
		"pharmacy":"АПТЕКА","government":"ГОСУЧРЕЖДЕНИЕ","education":"ОБРАЗОВАНИЕ",
		"police":"ПОЛИЦИЯ","post":"ПОЧТА","office":"ОФИСЫ","workshop":"АВТОСЕРВИС",
		"fuel":"АЗС","worship":"МЕЧЕТЬ","hotel":"ГОСТИНИЦА","civic":"ОБЩЕСТВЕННОЕ ЗДАНИЕ"}.get(kind,"ЗДАНИЕ")

static func mount_landmarks(world: Node3D) -> void:
	var known = {}
	for place in world.landmarks: known[str(place.id)] = place
	for place in world.data.get("places",[]):
		var source_id = str(int(place.id))
		if known.has(source_id):
			known[source_id]["kind"] = place.kind
			known[source_id]["source"] = place.source
			continue
		var at: Array = place.get("entry",place.point)
		world.landmarks.append({"id":place.key,"title":place.title,"kind":place.kind,"icon":place.kind,
			"catalogue":true,"source":place.source,"at":Vector3(at[0],.05,at[1])})

static func install_directory(phone: Control,chart: Control,points: Array[Dictionary]) -> void:
	# This UI is specific to the real Fergana catalogue; other cities keep their maps.
	var parent = phone.place_picker.get_parent()
	chart.custom_minimum_size.y = 280
	phone.place_picker.fit_to_longest_item = false
	phone.place_picker.clip_text = true
	phone.place_picker.get_popup().max_size = Vector2i(600,360)
	var filters = HBoxContainer.new(); filters.name = "CityPlaceFilters"
	parent.add_child(filters); parent.move_child(filters,phone.place_picker.get_index())
	var category = OptionButton.new(); category.name = "PlaceCategory"; category.custom_minimum_size = Vector2(125,34)
	category.fit_to_longest_item = false; category.clip_text = true
	category.add_item("Все места"); category.set_item_metadata(0,"")
	for kind in TYPES:
		category.add_item(title(kind)); category.set_item_metadata(category.item_count-1,kind)
	filters.add_child(category)
	var search = LineEdit.new(); search.name = "PlaceSearch"; search.placeholder_text = "Поиск"; search.custom_minimum_size.x = 64
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL; filters.add_child(search)
	var apply = func():
		var kind = str(category.get_item_metadata(category.selected))
		chart.category_filter = kind; chart.name_filter = search.text.strip_edges()
		chart.queue_redraw(); phone.place_picker.clear()
		for i in points.size():
			if chart.shows_point(chart.points[i]):
				phone.add_map_place(points[i])
		phone.place_picker.select(-1); phone.place_picker.text = "Выбрать место"
	category.item_selected.connect(func(_index): apply.call())
	search.text_changed.connect(func(_value): apply.call())
	apply.call()
