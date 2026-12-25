extends RefCounted

const Roads = preload("res://city_road_layout.gd")
const DIRECTIONS = [Vector3.RIGHT,Vector3.BACK,Vector3.LEFT,Vector3.FORWARD]

# Each stop has a street center and the direction of the curbside lane.
const STOPS = [
	["Дом героя",Vector2(-254,-24),2],
	["Школа № 13",Vector2(-170,56),2],
	["Городская библиотека",Vector2(-132,17),3],
	["Парк Санъат саройи",Vector2(5,56),2],
	["Дворец искусств",Vector2(-8,-24),0],
	["Северная мечеть",Vector2(81,-104),0],
	["Школьная улица",Vector2(-216,7),3],
	["Северный сад",Vector2(81,-184),2],
	["Офис Горизонт",Vector2(-16,-184),2],
	["Северная башня",Vector2(-179,-264),0],
	["Городской рынок",Vector2(-88,136),2],
	["Жилой квартал",Vector2(-89,56),0],
	["Садовая мечеть",Vector2(-259,216),2],
	["Автосервис Мотор",Vector2(-237,136),2],
	["Южная набережная",Vector2(147,216),2],
	["Пляж",Vector2(176,94),3],
	["Северный пляж",Vector2(176,-139),3],
	["Маяк",Vector2(176,244),3],
	["Авторынок",Vector2(80,216),0],
	["Заправка",Vector2(-255,268),0],
	["Южный квартал",Vector2(-170,216),2],
	["Halal Bank",Vector2(83,-24),0],
	["Курьерская стоянка",Vector2(-178,-24),2],
	["Морской бульвар",Vector2(176,4),3],
	["Порт",Vector2(148,136),0],
	["Западный сквер",Vector2(-264,56),0],
	["Северо-западная",Vector2(-300,-232),3],
	["Северный проспект",Vector2(-83,-264),0],
	["Северные кварталы",Vector2(72,-264),0],
	["Приморские отели",Vector2(176,-232),3],
	["Западные сады",Vector2(-252,-184),2],
	["Деловой квартал",Vector2(-95,-184),2],
	["Западная застава",Vector2(-300,-137),3],
	["Мастерские",Vector2(-173,-104),0],
	["Деловой бульвар",Vector2(-48,-145),3],
	["Центральный проспект",Vector2(-4,-104),0],
	["Восточный проспект",Vector2(120,-55),1],
	["Улица Чинар",Vector2(-91,-104),0],
	["Восточный квартал",Vector2(79,56),2],
	["Канальная улица",Vector2(-5,136),2],
	["Старая Фергана",Vector2(-88,216),2],
	["Южные ворота",Vector2(-4,268),0],
	["Приморская конечная",Vector2(85,268),0],
	["Южный переулок",Vector2(-132,249),3],
	["Западная улица",Vector2(-300,12),3],
]

# Display name, body colors, length, roof height and stop indices in travel order.
const LINES = [
	["Центральный","419660","e6ece0",10.9,3.12,[0,25,2,4,3,1,6]],
	["Северный","3d77bd","c4e7fb",11.6,3.24,[26,9,27,28,7,8,31,30]],
	["Пляжный","d4514c","fff1d4",9.8,3.06,[17,15,23,16,29,36,38,18]],
	["Школьный","e5ad43","3d484c",8.5,2.98,[1,13,25,11,10]],
	["Экспресс","8065b1","eee8ff",11.8,3.21,[9,37,35,21,24,39,34,31,26]],
	["Приморский","36aeb0","e9f7ed",10.5,3.14,[7,5,36,38,24,15,23,16]],
	["Южное кольцо","253e73","e48c55",11.1,3.08,[19,41,42,17,14,40,20,12]],
	["Западный","7f9b44","344139",8.9,3.17,[32,33,1,13,19,43,20,12,44]],
	["Сквозной","e78143","f7e6b7",12.0,3.29,[26,9,27,35,21,24,14,40,20,44,32]],
	["Культурный","8e394d","f2dfd0",9.6,3.02,[22,25,11,4,38,3,2]],
]

static func lane_center(index: int) -> Vector3:
	var center: Vector2 = STOPS[index][1]
	return Vector3(center.x,.13,center.y)

static func heading(index: int) -> Vector3:
	return DIRECTIONS[STOPS[index][2]]

static func curb_distance(index: int) -> float:
	var middle = lane_center(index)
	return Roads.road_width(middle.z)*.5 if absf(heading(index).x)>.5 else Roads.WIDTH*.5

static func lane_offset(index: int) -> float:
	return Roads.BOULEVARD_OFFSET if Roads.is_boulevard(lane_center(index),heading(index)) else Roads.BASE_OFFSET

static func stop_position(index: int) -> Vector3:
	return lane_center(index)+heading(index).cross(Vector3.UP)*(curb_distance(index)+1.6)+Vector3.UP*.17

static func line_numbers(index: int) -> String:
	var numbers = PackedStringArray()
	for line in range(LINES.size()):
		if index in LINES[line][5]:
			numbers.append(str(line+1))
	return " · ".join(numbers)

static func map_point(index: int) -> Dictionary:
	var stop_name: String = STOPS[index][0]
	return {"id":"bus_stop_%d" % index,"name":"Остановка «%s»" % stop_name,"icon":"bus",
		"position":stop_position(index),"detail":"Маршруты %s. Нажми E у остановившегося автобуса." % line_numbers(index)}
