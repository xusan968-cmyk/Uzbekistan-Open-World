extends "res://city_builder.gd"

const SITE = Vector3(-230,0,-121)
const ENTRY = SITE+Vector3(0,.13,8.30)

func install(site: Vector3 = SITE) -> void:
	origin = site
	palette.merge({"armory_brick":"a79986","armory_steel":"2e4650","armory_trim":"ddd0b3","armory_window":"596b70"})
	solid_box(Vector3(0,.052,8.75),Vector3(15,.104,7.0),"paving")
	solid_box(Vector3(0,3.18,0),Vector3(13.6,6.18,13.1),"armory_brick")
	box(Vector3(0,6.30,0),Vector3(14.05,.50,13.55),"armory_trim")
	box(Vector3(0,2.82,6.76),Vector3(12.34,.55,.45),"armory_steel")
	box(Vector3(0,1.29,6.65),Vector3(2.10,2.58,.19),"armory_steel")
	for x in [-4.25,4.25]:
		box(Vector3(x,1.69,6.65),Vector3(2.68,1.68,.19),"armory_window")
		box(Vector3(x,.81,6.83),Vector3(2.84,.18,.45),"armory_trim")
	for x in [-4.18,0.,4.18]:
		box(Vector3(x,4.55,6.67),Vector3(2.31,1.38,.15),"armory_window")
	box(Vector3(0,2.68,7.15),Vector3(3.95,.18,1.10),"armory_steel")
	sign_text("ОРУЖЕЙНЫЙ МАГАЗИН",Vector3(0,3.36,6.88),8.0,Color("f8ebd2"))
	flush()
	batches.clear()
