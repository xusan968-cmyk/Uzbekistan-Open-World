extends "res://city_builder.gd"

const Geo = preload("res://game_moscow_geography.gd")
const SECTORS = 64
const OUTSIDE = Vector2(61.5,33.5)
const LOWER_STAND = Vector2(41.8,23.8)
const UPPER_STAND = Vector2(55.2,30.4)

func install() -> void:
	name = "Luzhniki"
	origin = Geo.LUZHNIKI
	palette.merge({
		"arena_limestone":"ddd1b8","arena_column":"f4e8cc","arena_window":"45606b",
		"arena_base":"aba592","arena_trim":"868779","arena_roof":"e1e5df",
		"arena_rib":"b4c3c5","arena_soffit":"8e9da0","arena_red":"aa4540",
		"arena_seats":"b5534d","arena_seats_gold":"d6a661","arena_green":"5d8a51",
		"arena_mown":"668f53","arena_track":"9f6861","arena_ink":"273b44"
	})
	build_facade()
	build_roof()
	build_bowl()
	build_pitch()
	build_plaza()
	flush()
	batches.clear()

func ellipse(angle: float,radii: Vector2,height: float) -> Vector3:
	return Vector3(radii.x*cos(angle),height,radii.y*sin(angle))

func entrance_sector(sector: int) -> bool:
	return posmod(sector+2,SECTORS/2)<4

func band(inner: Vector2,outer: Vector2,low: float,high: float,finish: String,with_gates: bool = false,underside: bool = false) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var reverse := (inner!=outer) != underside
	for i in SECTORS:
		if with_gates and entrance_sector(i): continue
		var a := TAU*i/SECTORS
		var b := TAU*(i+1)/SECTORS
		var p := ellipse(a,inner,low)
		var q := ellipse(b,inner,low)
		var r := ellipse(b,outer,high)
		var s := ellipse(a,outer,high)
		for point in ([p,r,q,p,s,r] if reverse else [p,q,r,p,r,s]): surface.add_vertex(point)
	surface.generate_normals()
	var visual := MeshInstance3D.new()
	visual.position = origin
	visual.mesh = surface.commit()
	visual.material_override = mat(finish)
	add_child(visual)

func build_facade() -> void:
	band(OUTSIDE-Vector2.ONE*.32,OUTSIDE-Vector2.ONE*.32,.17,11.8,"arena_limestone",true)
	band(OUTSIDE+Vector2.ONE*.39,OUTSIDE+Vector2.ONE*.39,10.9,12.2,"arena_column")
	band(OUTSIDE+Vector2.ONE*.68,OUTSIDE+Vector2.ONE*.68,12.2,12.73,"arena_trim")
	for i in SECTORS:
		var a := TAU*i/SECTORS
		var b := TAU*(i+1)/SECTORS
		var center := ellipse((a+b)*.5,OUTSIDE,.0)
		var length := ellipse(a,OUTSIDE,0).distance_to(ellipse(b,OUTSIDE,0))
		var tangent := (ellipse(b,OUTSIDE,0)-ellipse(a,OUTSIDE,0)).normalized()
		var orientation := atan2(-tangent.z,tangent.x)
		if entrance_sector(i):
			box(center+Vector3.UP*8.45,Vector3(length+.12,4.8,.48),"arena_window",orientation)
			continue
		solid(center+Vector3.UP*5.4,Vector3(length+.12,10.65,1.03),orientation)
		box(center+Vector3.UP*1.20,Vector3(length+.08,2.13,.69),"arena_base",orientation)
		box(center+Vector3.UP*6.15,Vector3(length*.79,7.18,.34),"arena_window",orientation)
		box(center+Vector3.UP*4.24,Vector3(length*.8,.19,.48),"arena_trim",orientation)
		box(center+Vector3.UP*8.02,Vector3(length*.8,.19,.48),"arena_trim",orientation)
		var column := ellipse(b,OUTSIDE+Vector2.ONE*.45,0)
		box(column+Vector3.UP*6.55,Vector3(.42,8.78,.66),"arena_column",orientation)
		box(column+Vector3.UP*2.29,Vector3(.62,.49,.78),"arena_column",orientation)
		box(column+Vector3.UP*10.73,Vector3(.66,.35,.82),"arena_column",orientation)
	for side in [-1.0,1.0]:
		var turn: float = side*PI*.5
		var center := Vector3(side*61.9,0,0)
		box(center+Vector3.UP*5.37,Vector3(12.8,1.64,.91),"arena_ink",turn)
		sign_text("БОЛЬШАЯ СПОРТИВНАЯ АРЕНА",center+Vector3(side*.49,5.68,0),11.8,Color("fff0cf"),turn)
		sign_text("ЛУЖНИКИ",center+Vector3(side*.51,5.12,0),7.0,Color("fff0cf"),turn)
		for z in [-6.05,6.05]:
			solid_box(center+Vector3(0,2.6,z),Vector3(.95,5.2,.68),"arena_column")

func build_roof() -> void:
	var opening := Vector2(40.9,23.1)
	var shoulder := Vector2(52.6,29.9)
	var edge := OUTSIDE+Vector2(1.85,1.56)
	band(opening,shoulder,16.6,19.2,"arena_roof")
	band(shoulder,edge,19.2,14.8,"arena_roof")
	band(opening,opening,16.1,16.6,"arena_rib",false,true)
	band(edge,edge,14.8,15.36,"arena_rib")
	band(opening,edge,16.1,14.8,"arena_soffit",false,true)
	for i in range(0,SECTORS,2):
		var angle := TAU*i/SECTORS
		var inner := ellipse(angle,opening,16.65)
		var middle := ellipse(angle,shoulder,19.25)
		var outer := ellipse(angle,edge,14.85)
		beam(inner,middle,.10,.13,"arena_rib")
		beam(middle,outer,.10,.13,"arena_rib")
		if i%4==0:
			beam(ellipse(angle,OUTSIDE,12.45),middle,.25,.34,"arena_soffit")

func build_bowl() -> void:
	band(LOWER_STAND,LOWER_STAND,2.72,.16,"arena_base",true)
	for i in range(13):
		var inner := LOWER_STAND.lerp(UPPER_STAND,i/13.0)
		var outer := LOWER_STAND.lerp(UPPER_STAND,(i+1)/13.0)
		var rise := 2.72+i*.62
		var seat_color := "arena_seats_gold" if i in [3,4,9] else "arena_seats"
		band(inner,outer,rise,rise,seat_color,true)
		band(outer,outer,rise,rise+.62,"arena_red",true,true)
	band(UPPER_STAND,OUTSIDE,10.78,10.78,"arena_base",true)
	for i in SECTORS:
		if entrance_sector(i): continue
		var a := ellipse(TAU*i/SECTORS,LOWER_STAND,1.38)
		var b := ellipse(TAU*(i+1)/SECTORS,LOWER_STAND,1.38)
		var heading := (b-a).normalized()
		solid((a+b)*.5,Vector3(a.distance_to(b)+.12,2.76,.48),atan2(-heading.z,heading.x))

func build_pitch() -> void:
	band(Vector2(34.0,19.2),LOWER_STAND,.118,.118,"arena_track")
	box(Vector3(0,.056,0),Vector3(70,.112,39.5),"arena_green")
	for i in range(-3,4):
		if i%2==0: box(Vector3(i*9.9,.112,0),Vector3(9.9,.010,39),"arena_mown")
	pitch_lines(31.0,16.45,0.0)
	box(Vector3(0,.126,0),Vector3(.16,.02,32.9),"white")
	for i in 28:
		var start := ellipse(TAU*i/28,Vector2.ONE*4.8,.126)
		var end := ellipse(TAU*(i+1)/28,Vector2.ONE*4.8,.126)
		beam(start,end,.11,.022,"white")
	for side in [-1.0,1.0]:
		pitch_lines(4.25,7.5,side*26.75)
		pitch_lines(1.70,3.5,side*29.3)
		var x: float = side*31.08
		for z in [-3.66,3.66]:
			box(Vector3(x,1.22,z),Vector3(.11,2.44,.11),"white")
			beam(Vector3(x,2.44,z),Vector3(x+side*1.65,.15,z),.049,.049,"arena_rib")
		box(Vector3(x,2.44,0),Vector3(.11,.11,7.44),"white")
		for i in range(1,12):
			var z := -3.66+i*7.32/12
			beam(Vector3(x,2.40,z),Vector3(x+side*1.65,.15,z),.023,.023,"arena_rib")

func pitch_lines(half_x: float,half_z: float,center_x: float) -> void:
	for side in [-1.0,1.0]:
		box(Vector3(center_x,.126,side*half_z),Vector3(half_x*2,.02,.13),"white")
		box(Vector3(center_x+side*half_x,.126,0),Vector3(.13,.02,half_z*2),"white")

func build_plaza() -> void:
	solid_box(Vector3(0,.042,0),Vector3(134,.084,70.2),"paving")
	box(Vector3(70.4,.047,-1.5),Vector3(22.6,.094,12.3),"paving")
	box(Vector3(79.9,.048,-12),Vector3(5.0,.096,23.4),"paving")
	box(Vector3(82.9,.046,-31.0),Vector3(4.1,.092,16.0),"paving")
	for z in [-27.5,26.0]:
		box(Vector3(64.0,.07,z),Vector3(14,.084,7.0),"arena_green")
		for i in 3:
			var at := Vector3(59.0+i*5.0,0,z)
			tree(at,36+i*21+int(z),false)
			bench(at+Vector3(0,0,signf(z)*4.4),0.0)
	for z in [-17.5,17.5]:
		cylinder(Vector3(68.7,2.25,z),.091,4.5,"arena_ink",8)
		box(Vector3(68.7,4.55,z),Vector3(.49,.19,.64),"lamp")
		box(Vector3(76.5,.116,z),Vector3(3.1,.24,2.8),"arena_base")
		box(Vector3(76.5,1.26,z),Vector3(.27,2.21,1.87),"arena_ink")
		sign_text("ЛУЖНИКИ",Vector3(76.68,1.82,z),1.70,Color("fff0cf"),PI*.5)
		sign_text("АРЕНА  ←",Vector3(76.68,1.28,z),1.60,Color("fff0cf"),PI*.5)
