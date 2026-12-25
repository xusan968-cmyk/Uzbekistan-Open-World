extends RefCounted

const OldTown = preload("res://destinations/shanghai_old_town.gd")
const AIRPORT := Vector3(800, 0, -800)
const AIRPORT_ENTRANCE := AIRPORT + Vector3(0, .18, 55)
const ARMORY_SITE := Vector3(232, 0, 91)
const ARMORY_ENTRANCE := ARMORY_SITE + Vector3(0, .13, 8.30)
const RING_HALF := 708.0
const RING_RADIUS := 106.0
const RING_HEIGHT := 16.0
const FOOTBALL = {"name":"Футбольный парк","icon":"stadium","at":Vector3(-503,.15,-540)}
const SHOPS := [
	{"name":"Чайная «Жасмин»","icon":"food","sign":"ЖАСМИН  ·  ЧАЙНАЯ","site":Vector3(232,0,132),
		"at":Vector3(222,.14,132),"access":Vector3(205.3,0,132),"yaw":-PI*.5,"finish":"shop_tea","style":0,
		"stock":[["Жасминовый чай",12,20],["Рисовые пирожки",24,38]]},
	{"name":"Продукты «У моста»","icon":"store","sign":"У МОСТА  ·  ПРОДУКТЫ","site":Vector3(-221,0,-173),
		"at":Vector3(-221,.14,-183),"access":Vector3(-221,0,-194.7),"yaw":PI,"finish":"shop_grocery","style":1,
		"stock":[["Вода",7,12],["Горячий обед",26,45]]},
	{"name":"Пекарня на Старой улице","icon":"food","sign":"ПЕКАРНЯ","site":Vector3(-353,0,111),
		"at":Vector3(-353,.14,101),"access":Vector3(-353,0,91),"yaw":PI,"finish":"shop_bakery","style":2,
		"stock":[["Булочка",11,20],["Выпечка и чай",23,38]]},
	{"name":"Аптека «Лотос»","icon":"store","sign":"ЛОТОС  ·  АПТЕКА","site":Vector3(623,0,-246),
		"at":Vector3(613,.14,-246),"access":Vector3(605.3,0,-246),"yaw":-PI*.5,"finish":"shop_pharmacy","style":3,
		"stock":[["Перевязка",18,30],["Первая помощь",36,62]]},
	{"name":"Мини-маркет «Пудун»","icon":"store","sign":"ПУДУН  ·  МИНИ-МАРКЕТ","site":Vector3(775,0,-667),
		"at":Vector3(775,.14,-677),"access":Vector3(775,0,-690),"yaw":PI,"finish":"shop_market","style":4,
		"stock":[["Фруктовый сок",10,18],["Дорожный набор",29,50]]},
	{"name":"Лапшичная «Журавль»","icon":"food","sign":"ЖУРАВЛЬ  ·  ЛАПША","site":Vector3(-626,0,373),
		"at":Vector3(-626,.14,383),"access":Vector3(-626,0,394.7),"yaw":0.0,"finish":"shop_noodles","style":5,
		"stock":[["Овощная лапша",19,33],["Большая порция",31,55]]},
]
const PARKS := [
	{"name":"Парк Мэйхуа","icon":"garden","sign":"ПАРК МЭЙХУА","at":Vector3(285,.13,184),
		"bounds":Rect2(251,111,68,76),"access":Vector3(285,0,194.8),"style":0},
	{"name":"Сквер Фонарей","icon":"garden","sign":"СКВЕР ФОНАРЕЙ","at":Vector3(-255,.13,215),
		"bounds":Rect2(-291,213,72,58),"access":Vector3(-255,0,205.2),"style":1},
	{"name":"Бамбуковый парк","icon":"garden","sign":"БАМБУКОВЫЙ ПАРК","at":Vector3(641,.13,-586),
		"bounds":Rect2(613,-586,56,75),"access":Vector3(641,0,-594.8),"style":2},
	{"name":"Парк Чистой воды","icon":"garden","sign":"ПАРК ЧИСТОЙ ВОДЫ","at":Vector3(-479,.13,589),
		"bounds":Rect2(-521,529,84,62),"access":Vector3(-479,0,594.8),"style":3},
]
const STATIONS := [
	# The whole Pudong platform must fit south of the curve ending at z = -602.
	{"name": "Маглев · Пудун", "icon": "rail", "at": Vector3(708, .14, -540)},
	{"name": "Маглев · Луцзяцзуй", "icon": "rail", "at": Vector3(708, .14, 96)},
	{"name": "Маглев · Южный берег", "icon": "rail", "at": Vector3(288, .14, 708)},
	{"name": "Маглев · Пуси", "icon": "rail", "at": Vector3(-708, .14, 125)},
	{"name": "Маглев · Северная набережная", "icon": "rail", "at": Vector3(-286, .14, -708)},
]
const PLACES := OldTown.PLACES + [
	{"name": "Аэропорт Пудун", "icon": "airport", "at": AIRPORT_ENTRANCE},
	{"name": "Набережная Вайтань", "icon": "river", "at": Vector3(-110, .18, -75)},
	{"name": "Луцзяцзуй", "icon": "office", "at": Vector3(290, .15, 0)},
	{"name": "Восточная жемчужина", "icon": "lighthouse", "at": Vector3(345, .18, 37)},
	{"name": "Шанхайская башня", "icon": "office", "at": Vector3(450, 0, 135)},
	{"name": "Храм Цзинъань", "icon": "garden", "at": Vector3(-300, .18, 355)},
	{"name": "Северный мост", "icon": "bridge", "at": Vector3(0, 6, -200)},
	{"name": "Южный мост", "icon": "bridge", "at": Vector3(0, 6, 200)},
	{"name": "Оружейный магазин", "icon": "armory", "at": ARMORY_ENTRANCE},
] + SHOPS + PARKS + STATIONS + [FOOTBALL]

static func reserved_place(at: Vector2,margin: float) -> bool:
	if Rect2(-551,-537,96,69).grow(margin).has_point(at): return true
	for shop in SHOPS:
		var site: Vector3 = shop["site"]
		if Rect2(site.x-13.5,site.z-13.5,27.0,27.0).grow(margin).has_point(at): return true
		var access: Vector3 = shop["access"]
		var entry: Vector3 = shop["at"]
		if Geometry2D.get_closest_point_to_segment(at,Vector2(entry.x,entry.z),Vector2(access.x,access.z)).distance_squared_to(at)<pow(margin+3.5,2):
			return true
	for park in PARKS:
		var bounds: Rect2 = park["bounds"]
		if bounds.grow(margin).has_point(at): return true
	return false

static func shop_counter(shop: Dictionary) -> Vector3:
	var site: Vector3 = shop["site"]
	return site+Vector3(3.65,.13,.05).rotated(Vector3.UP,shop["yaw"])

static func near_armory(at: Vector2, padding: float) -> bool:
	return Rect2(ARMORY_SITE.x - 8, ARMORY_SITE.z - 8, 16, 22).grow(padding).has_point(at)

static func rail_curve() -> Curve3D:
	var curve := Curve3D.new()
	curve.bake_interval = 2.0
	var h := RING_HALF
	var s := h - RING_RADIUS
	var y := RING_HEIGHT
	var tangent := RING_RADIUS * .55228475
	var east := Vector3(tangent, 0, 0)
	var south := Vector3(0, 0, tangent)
	var origin := Vector3(0, y, -h)
	curve.add_point(origin)
	curve.add_point(Vector3(s, y, -h), Vector3.ZERO, east)
	curve.add_point(Vector3(h, y, -s), -south)
	curve.add_point(Vector3(h, y, s), Vector3.ZERO, south)
	curve.add_point(Vector3(s, y, h), east)
	curve.add_point(Vector3(-s, y, h), Vector3.ZERO, -east)
	curve.add_point(Vector3(-h, y, s), south)
	curve.add_point(Vector3(-h, y, -s), Vector3.ZERO, -south)
	curve.add_point(Vector3(-s, y, -h), -east)
	curve.add_point(origin)
	return curve

static func near_rail(at: Vector2, clearance: float) -> bool:
	var corner := at.abs() - Vector2.ONE * (RING_HALF - RING_RADIUS)
	var distance := corner.max(Vector2.ZERO).length() + minf(maxf(corner.x, corner.y), 0.0) - RING_RADIUS
	return absf(distance) < clearance
