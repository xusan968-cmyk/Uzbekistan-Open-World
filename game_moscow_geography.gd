extends RefCounted

const AREA = Rect2(-600,-440,1200,900)
const AIRPORT_CENTER = Vector3(-532,0,381)
const SOUTHWEST = Rect2(-602,318,147,143)
const CATHEDRAL = Vector3(55,0,163)
const GARDEN = Vector3(136,0,55)
const METRO_STOPS = [Vector3(-370,0,-65),Vector3(-271,0,-65),Vector3(-184,0,-65),Vector3(-70,0,-65),Vector3(137,0,-65)]
const OLD_TOWN = METRO_STOPS[-1]
const MOSCOW_CITY = METRO_STOPS[0]
const NORTH_METRO = Vector3(135,0,-270)
const GORKY_METRO = Vector3(122,0,362)
const SPORTIVNAYA = Vector3(1,0,350)
const LUZHNIKI = Vector3(-82,0,377)
const LUZHNIKI_SITE = Rect2(-151,337,176,76)
const LUZHNIKI_GATE = LUZHNIKI+Vector3(64,0,0)
const METRO_WELL = Rect2(-5.4,-6.2,10.8,12.4)

const METRO_LINES = [
	{"number":"4А","name":"Филёвская","color":Color("77d6ee"),"depth":-13.35,"loop":false,
		"stops":[["Деловой центр",MOSCOW_CITY],["Киевская",METRO_STOPS[1]],["Смоленская",METRO_STOPS[2]],
			["Арбатская",METRO_STOPS[3]],["Александровский сад",OLD_TOWN]]},
	{"number":"2","name":"Север — Юг","color":Color("68d99c"),"depth":-25.0,"loop":false,
		"stops":[["Северный бульвар",NORTH_METRO],["Александровский сад",OLD_TOWN],
			["Кропоткинская",Vector3(136,0,142)],["Парк Горького",GORKY_METRO],["Спортивная",SPORTIVNAYA]]},
	{"number":"5","name":"Кольцевая","color":Color("dc9967"),"depth":-36.5,"loop":true,
		"stops":[["Деловой центр",MOSCOW_CITY],["Северный Арбат",Vector3(-273,0,-220)],
			["Северный бульвар",NORTH_METRO],["Театральная",Vector3(407,0,-73)],
			["Южная набережная",Vector3(338,0,339)],["Парк Горького",GORKY_METRO],
			["Западная набережная",Vector3(-330,0,345)]]}
]

static func metro_sites() -> Array[Vector3]:
	var sites: Array[Vector3] = []
	for line in METRO_LINES:
		for stop in line["stops"]:
			if stop[1] not in sites: sites.append(stop[1])
	return sites

static func metro_well(site: Vector3) -> Rect2:
	return Rect2(Vector2(site.x,site.z)+METRO_WELL.position,METRO_WELL.size)

const BOULEVARD_BEGIN = Vector2(87,-432)
const BOULEVARD_END = Vector2(309,-94)
const STREETS_X = [-548.0,-455.0,-300.0,-165.0,35.0,105.0,490.0,565.0]
const STREETS_Z = [-292.0,-198.0,-94.0,38.0,192.0,325.0,425.0]
const RIVER_WATER = -4.10
const RIVER_DOCKS = [
	["Парк Фили",-550.0,1],["Сердце Столицы",-473.0,0],
	["Сити — Центральный",-352.0,0],["Киевский",-240.0,1],
	["Лужники",5.0,1],["Новоспасский",122.0,0],
	["Дербеневская набережная",235.0,0],["ЗИЛ",330.0,1],
	["Южный речной вокзал",431.0,1],["Кленовый бульвар",533.0,1],
	["Печатники",573.0,0]
]
const BRIDGES = [
	[-400.0,17.0,"covered","Мост Багратион"],
	[-130.0,24.8,"road","Новоарбатский мост"],
	[58.0,10.5,"foot","Патриарший мост"],
	[378.0,25.0,"road","Большой Москворецкий мост"],
	[490.0,21.0,"road","Большой Устьинский мост"]
]

# Each row is x and the north and south banks at that longitude.
const BANKS = [
	Vector3(-620,-4,53),Vector3(-525,-15,44),Vector3(-417,-20,44),
	Vector3(-383,-20,44),Vector3(-322,32,97),Vector3(-263,114,183),
	Vector3(-192,186,254),Vector3(-151,218,283),Vector3(-110,218,283),
	Vector3(-44,228,296),Vector3(36,210,277),Vector3(82,210,277),
	Vector3(163,199,265),Vector3(250,199,272),Vector3(355,207,278),
	Vector3(401,207,278),Vector3(471,193,263),Vector3(509,193,263),
	Vector3(620,174,244)
]

static func banks(x: float) -> Vector2:
	for i in range(1,BANKS.size()):
		var a: Vector3 = BANKS[i-1]
		var b: Vector3 = BANKS[i]
		if x<=b.x:
			var t = smoothstep(a.x,b.x,x)
			return Vector2(a.y,a.z).lerp(Vector2(b.y,b.z),t)
	var last: Vector3 = BANKS[-1]
	return Vector2(last.y,last.z)

static func dry(point: Vector2,margin: float = 0) -> bool:
	var edge = banks(point.x)
	return point.y<edge.x-margin or point.y>edge.y+margin

static func dry_sections(start: Vector2,finish: Vector2,margin: float) -> Array[PackedVector2Array]:
	var parts: Array[PackedVector2Array] = []
	var count = maxi(1,ceili(start.distance_to(finish)/3.0))
	var open_section = false
	var first = start
	for i in range(count+1):
		var point = start.lerp(finish,float(i)/count)
		var available = dry(point,margin)
		if available and not open_section: first = point
		if open_section and (not available or i==count):
			var end = point if available else start.lerp(finish,float(i-1)/count)
			if end.distance_squared_to(first)>49.0: parts.append(PackedVector2Array([first,end]))
		open_section = available
	return parts

