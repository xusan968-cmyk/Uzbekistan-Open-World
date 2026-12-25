extends "res://game_moscow_buses.gd"

const ShanghaiTraffic = preload("res://destinations/shanghai_traffic.gd")
const SHANGHAI_LINES := [
	{"number":1,"name":"01","destination":"ЛУЦЗЯЦЗУЙ","ink":Color("65daaf"),"livery":["298464","d9ead7"],"starting_stop":1,
		"vertices":[Vector2(200,400),Vector2(200,0),Vector2(600,0),Vector2(600,400)],
		"stops":[[0,245.0,"Парк Мэйхуа",5.0],[0,308.0,"Луцзяцзуй",5.0],
			[1,242.0,"Шанхайская башня",5.0],[2,166.0,"Восточный квартал",5.0]]},
	{"number":2,"name":"02","destination":"СТАРЫЙ ГОРОД","ink":Color("f4a37d"),"livery":["9b493a","f0dac0"],
		"vertices":[Vector2(-200,-200),Vector2(-200,400),Vector2(-600,400),Vector2(-600,-200)],
		"stops":[[0,91.0,"Сад Юйюань",5.0],[0,278.0,"Старая улица",5.0],
			[1,110.0,"Храм Цзинъань",5.0],[2,274.0,"Тяньцзыфан",5.0]]},
	{"number":3,"name":"03","destination":"МОСТЫ ХУАНПУ","ink":Color("bc9df4"),"livery":["665492","e7d9f5"],
		"vertices":[Vector2(-200,-200),Vector2(200,-200),Vector2(200,200),Vector2(-200,200)],
		"stops":[[1,88.0,"Северный мост",5.0],[1,349.0,"Южный мост, Пудун",5.0],
			[3,48.0,"Южный мост, Пуси",5.0],[3,277.0,"Набережная Вайтань",5.0]]},
	{"number":4,"name":"04","destination":"СЕВЕРНЫЙ ПУДУН","ink":Color("72c4f4"),"livery":["317899","e1eef1"],
		"vertices":[Vector2(400,-600),Vector2(800,-600),Vector2(800,-200),Vector2(400,-200)],
		"stops":[[0,237.0,"Бамбуковый парк",5.0],[0,308.0,"Маглев Пудун",5.0],
			[1,101.0,"Аэропорт · проспект",5.0],[3,158.0,"Северный квартал",5.0]]},
]

func install(_world: Node3D) -> void:
	name = "ShanghaiPublicTransport"
	vehicle_name = "Автобус"
	lane_offset = ShanghaiTraffic.LANE_SHIFT
	install_routes(SHANGHAI_LINES,2)

func road_point(at: Vector2) -> Vector3:
	var crossing := 1.0-smoothstep(4.5,8.5,absf(absf(at.y)-200.0))
	var elevation := lerpf(ShanghaiTraffic.SURFACE,ShanghaiTraffic.bridge_height(at.x),crossing)
	return Vector3(at.x,elevation,at.y)

func build_stop(stop: Dictionary) -> void:
	origin = stop["at"]
	var direction: Vector3 = stop["heading"]
	yaw = atan2(-direction.x,-direction.z)
	solid_box(Vector3(.73,-.027,0),Vector3(3.58,.153,7.4),"paving")
	box(Vector3(-.84,.057,0),Vector3(.17,.021,7.12),"stop_marking")
	cylinder(Vector3(-.40,1.31,-3.10),.068,2.58,"stop_pole",8)
	box(Vector3(-.40,2.47,-3.09),Vector3(.56,.52,.11),"stop_navy")
	sign_text(str(stop["route"]),Vector3(-.40,2.48,-3.03),.47,Color("def5ff"))
	origin = Vector3.ZERO
	yaw = 0.0
	super.build_stop(stop)
