extends RefCounted

const BusRoutes = preload("res://game_bus_routes.gd")
const GARAGE_SITE = Vector3(-258,0,121.0)
const IMPOUND_SITE = Vector3(-331,.13,94.0)
const FUEL_POINT = Vector3(-239,.26,242.0)
const FUEL_PRICE = 2
const GARDEN_SITE = Vector3(78,0,-228.0)
const LOOKOUT_SITE = Vector3(254,0,208.0)
const SCHOOL_13_CAMPUS = Vector3(-174,0,16)
const SCHOOL_13_SITE = SCHOOL_13_CAMPUS+Vector3(-11.8,0,16.0)
const SCHOOL_13_MAIN_SIZE = Vector3(30.8,11.0,10.2)
const SCHOOL_13_GATE = SCHOOL_13_CAMPUS+Vector3(12.4,.14,27.4)
const SCHOOL_13_DOOR_X = 12.45
const SCHOOL_13_ENTRY = SCHOOL_13_SITE+Vector3(SCHOOL_13_DOOR_X,.14,SCHOOL_13_MAIN_SIZE.z*.5+1.86)
const SCHOOL_13_LEFT = SCHOOL_13_CAMPUS+Vector3(-19.4,0,-13.0)
const SCHOOL_13_RIGHT = SCHOOL_13_CAMPUS+Vector3(19.4,0,3.0)
const SCHOOL_13_CANTEEN_DEPTH = 5.7
const SCHOOL_13_CANTEEN = Vector3(SCHOOL_13_CAMPUS.x-4.8,0,SCHOOL_13_SITE.z-(SCHOOL_13_MAIN_SIZE.z+SCHOOL_13_CANTEEN_DEPTH)*.5)
const SCHOOL_13_GYM = SCHOOL_13_CAMPUS+Vector3(11.5,0,-20.2)
const SCHOOL_13_VOLLEYBALL = SCHOOL_13_CAMPUS+Vector3(-5.45,0,-5.75)
const SCHOOL_13_ROAD_Z = 56.0
const SCHOOL_13_FENCE_HALF_WIDTH = 28.0
const SCHOOL_13_FENCE_BACK = -27.0
const SCHOOL_13_NAME = "Школа № 13"
const ARTS_PARK = Vector3(-6,0,16)
const ARTS_PALACE = ARTS_PARK+Vector3(0,0,-18)
const ARTS_PALACE_ENTRY = ARTS_PALACE+Vector3(0,.15,10.9)
const HORIZON_PARKING = Vector3(-3,0,-235.9)
const AIRPORT_TERMINAL = Vector3(-216,0,429)
const AIRPORT_ROAD = Vector3(-216,.12,389)
const AIRPORT_WALK = Vector3(-206.95,.18,389)
const AIRPORT_ENTRY = AIRPORT_TERMINAL+Vector3(0,.16,-22.0)
const AIRPORT_COUNTER = AIRPORT_TERMINAL+Vector3(0,.42,3.84)
const AIRPORT_APRON = Vector3(-220,0,477)
const LIGHT_AIRCRAFT = Vector3(-307,.133,535)
const LIGHT_CHECKPOINT = Vector3(-305,.105,518)
const AIRPORT_RUNWAY = Vector3(-340,0,544)
const GARAGE_FEE = 45
const HOME_GARAGE = Vector3(-252,.16,-59)
const PIN_ID = "map_pin"
const HOME_START = HOME_GARAGE+Vector3(2.02,.04,2.74)
const CAR_MARKET = Vector3(72,.12,234.8)
const SALE_BAY = Vector3(81,.12,233.5)
const OFFICE_SITES = [
	["Северная башня",Vector3(-179,.22,-243),12,-1.0,Color("49716f")],
	["Офис «Горизонт»",Vector3(-22,.22,-204),15,1.0,Color("6c7c9c")],
]

const POINTS = [
	{"id":"light_aircraft","name":"Лёгкие самолёты","icon":"airport","position":LIGHT_CHECKPOINT,"detail":"КПП стоянки. Получи допуск и проходи к лёгким самолётам."},
	{"id":"airport","name":"Ферганский международный аэропорт","icon":"airport","position":AIRPORT_ENTRY,"detail":"Терминал к югу от объездной. Внутри подойди к стойкам регистрации и открой табло рейсов."},
	{"id":"home_garage","name":"Личный гараж","icon":"garage","position":Vector3(-252,.16,-52.4),"detail":"Здесь стоит твой первый седан. Подгони машину к боксу и нажми F, чтобы убрать её в гараж."},
	{"id":"car_market","name":"Авторынок","icon":"car","position":CAR_MARKET,"detail":"Осмотри машины на площадке и открой каталог клавишей F у киоска."},
	{"id":"north_offices","name":"Северная башня","icon":"office","position":Vector3(-179,.22,-254.7),"detail":"Офисы, панорамный зал и открытая крыша. F у лифта."},
	{"id":"horizon_offices","name":"Офис «Горизонт»","icon":"office","position":Vector3(-22,.22,-192.3),"detail":"Офисные этажи и вид на город. На парковку можно заехать с северной улицы."},
	{"id":"school_13","name":SCHOOL_13_NAME,"icon":"school","position":SCHOOL_13_ENTRY,"detail":"Ворота с южной улицы у корпуса № 3. Вход в столовую через главный корпус."},
	{"id":"arts_park","name":"Парк «Санъат саройи»","icon":"flag","position":ARTS_PARK,"detail":"Площадь с флагом Узбекистана и два фонтана. Вход во Дворец искусств со стороны флага."},
	{"id":"garage","name":"Автосервис «Мотор»","icon":"garage","position":Vector3(-258,.15,123.6),"detail":"Заедь в открытый бокс и нажми F. Ремонт стоит $45. Если машину привёз вызванный эвакуатор, ремонт уже оплачен."},
	{"id":"impound","name":"Стоянка эвакуации","icon":"car","position":IMPOUND_SITE,"detail":"Сюда отвозят машины, оставленные на проезжей части. Машину можно забрать со стоянки."},
	{"id":"garden","name":"Сад Ферганы","icon":"garden","position":Vector3(78,.13,-205.8),"detail":"Северный сад с фонтаном, скамейками и перголой."},
	{"id":"lookout","name":"Смотровая у маяка","icon":"lighthouse","position":Vector3(253.6,.39,208.0),"detail":"Вид на океан. Вход по настилу с набережной."},
	{"id":"home","name":"Дом героя","icon":"home","position":Vector3(-238,.12,-50.2),"detail":"Дома есть гардероб и кровать. Ночью нажми F у кровати, чтобы проспать до утра."},
	{"id":"courier","name":"Курьерская стоянка","icon":"courier","position":Vector3(-188,.19,-38),"detail":"Здесь можно взять посылку для доставки."},
	{"id":"armory","name":"Оружейный магазин","icon":"armory","position":Vector3(95,.30,49.4),"detail":"Оружие и патроны. F открывает каталог внутри."},
	{"id":"store","name":"Магазин у заправки","icon":"store","position":Vector3(-273,.28,246.0),"detail":"Аптечки, ремкомплекты и одежда для гардероба."},
	{"id":"fuel","name":"АЗС","icon":"fuel","position":FUEL_POINT,"detail":"Остановись под навесом рядом с колонкой и нажми F. Бензин стоит $%d за литр." % FUEL_PRICE},
	{"id":"north_mosque","name":"Северная мечеть","icon":"mosque","position":Vector3(78,.4,-131.5),"detail":"Мечеть с бирюзовым куполом и открытым молитвенным залом."},
	{"id":"garden_mosque","name":"Садовая мечеть","icon":"mosque","position":Vector3(-258,.4,183.5),"detail":"Мечеть в западном жилом квартале."},
	{"id":"bank","name":"Halal Bank · Центр","icon":"bank","position":Vector3(-90,.28,-41.8),"detail":"Здание Halal Bank возле центральной площади."},
	{"id":"east_bank","name":"Halal Bank · Восток","icon":"bank","position":Vector3(78,.28,18.8),"detail":"Восточное отделение Halal Bank."},
	{"id":"market","name":"Городской рынок","icon":"store","position":Vector3(-90,.31,122.0),"detail":"Открытые торговые ряды в старом квартале."},
]

static var all_points: Array = []

static func map_points() -> Array:
	if all_points.is_empty():
		all_points=POINTS.duplicate()
		for index in range(BusRoutes.STOPS.size()):
			all_points.append(BusRoutes.map_point(index))
	return all_points

static func find(id: String) -> Dictionary:
	for point in map_points():
		if point["id"]==id: return point
	return {}
