extends "res://city_builder.gd"

func install(length: float,width: float,grass: bool=true) -> void:
	palette.merge({"football_turf":"4d8858","football_mown":"59965e","football_net":"b9c7c1"})
	if grass:
		solid_box(Vector3(0,-.09,0),Vector3(length+8,.18,width+8),"football_turf")
		for i in 10:
			if i%2==0: box(Vector3((i-4.5)*length/10,.008,0),Vector3(length/10,.012,width),"football_mown")
	var x = length*.5
	var z = width*.5
	outline(Vector2(x,z),0)
	box(Vector3(0,.025,0),Vector3(.13,.018,width),"white")
	for i in 48:
		var a = TAU*i/48
		var b = TAU*(i+1)/48
		beam(Vector3(cos(a)*9.15,.027,sin(a)*9.15),Vector3(cos(b)*9.15,.027,sin(b)*9.15),.11,.015,"white")
	for side in [-1,1]:
		outline(Vector2(8.25,minf(20.15,z-.5)),side*(x-8.25))
		outline(Vector2(2.75,9.16),side*(x-2.75))
		var goal = side*(x+.05)
		for post in [-3.66,3.66]:
			box(Vector3(goal,1.22,post),Vector3(.12,2.44,.12),"white")
			beam(Vector3(goal,2.44,post),Vector3(goal+side*2,.10,post),.045,.045,"football_net")
		box(Vector3(goal,2.44,0),Vector3(.12,.12,7.44),"white")
		for i in 24:
			var at = -3.66+i*7.32/23
			beam(Vector3(goal,2.40,at),Vector3(goal+side*2,.10,at),.018,.018,"football_net")
		for row in 8:
			var h = .12+row*.30
			box(Vector3(goal+side*2*(1-h/2.44),h,0),Vector3(.018,.018,7.32),"football_net")
	flush(); batches.clear()
	for child in get_children():
		if child is GeometryInstance3D: child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func outline(half_size: Vector2,at: float) -> void:
	for side in [-1,1]:
		box(Vector3(at,.025,side*half_size.y),Vector3(half_size.x*2,.018,.12),"white")
		box(Vector3(at+side*half_size.x,.025,0),Vector3(.12,.018,half_size.y*2),"white")
