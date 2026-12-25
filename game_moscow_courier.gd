extends RefCounted

const DEPOT = Vector3(-304,.14,-78.20)
const JOBS = [
	["Москва-Сити",Vector3(-365,.14,-108.5),550],
	["Театральный проезд",Vector3(338,.14,-101),910],
	["Старый Арбат",Vector3(-120,.16,28),700],
	["Внуково",Vector3(-531,.22,406),1100],
	["Парк Горького",Vector3(77,.14,354),1140],
]

var deliveries = 0
var carrying = false

func job() -> Array:
	return JOBS[posmod(deliveries,JOBS.size())]

func destination() -> Dictionary:
	if carrying:
		return {"name":"Доставка · "+str(job()[0]),"position":job()[1]}
	return {"name":"Забрать посылку · курьерская стоянка","position":DEPOT}

func near(point: Vector3) -> bool:
	return point.distance_squared_to(destination()["position"])<4.4*4.4

func prompt(point: Vector3,driving: bool) -> String:
	if not near(point): return ""
	if driving: return "Курьер · выйди из машины"
	return "F   Передать посылку" if carrying else "F   Забрать посылку"

func interact(world: Node3D) -> bool:
	if not near(world.controlled_position()): return false
	if world.active_car!=null:
		world.show_notice("Выйди из машины, чтобы передать или забрать посылку")
	elif world.law.level>0:
		world.show_notice("Сначала уйди от погони")
	elif carrying:
		var reward: int = job()[2]
		carrying = false
		deliveries += 1
		world.rubles += reward
		world.get_node("/root/FfcAwards").delivery(reward)
		world.show_notice("Посылка доставлена · +%d ₽" % reward)
		world.save_progress()
	else:
		carrying = true
		world.track_work("courier")
		world.show_notice("Посылка получена · "+str(job()[0]))
		world.save_progress()
	return true
