extends "res://game_bus_visual.gd"

const DARK_GLASS = Color("425c67")
const WINDSHIELD = Color("48616a")
const DARK_FACE = Color("18252b")
const TIRE_TRIM = Color("17232d")
const CHROME = Color("b9d3da")
const DAYLIGHT = Color("e0faff")
const DOOR_WIDTH = 1.14
const SIDE_X = WIDTH*.5

func build(route_number: int, line: Array, destination: String) -> void:
	var blue = Color(line[1])
	var accent = Color(line[2])
	var half = float(line[3])*.5
	var height = float(line[4])
	var front_axle = -half+2.40
	var rear_axle = half-2.65
	var doors = PackedFloat32Array([-half+1.20,.50,half-1.18])
	var pillars = PackedFloat32Array([-half+.57,-3.52,-2.12,-.83,1.21,2.61,3.59,half-.56])

	build_shell(half,height,blue,accent)
	for side in [-1.0,1.0]:
		build_side(side,half,height,doors if side>0 else PackedFloat32Array(),pillars,front_axle,rear_axle,blue,accent)
		for axle in [front_axle,rear_axle]:
			wheel_arch(side,axle)
			add_wheel(side,axle)
		mirror(side,half)
		roof_wave(side,half,height)
	build_front(half,height,blue)
	build_rear(half,height,blue)
	equip_roof(half,height,blue,accent)
	build_cabin(half,doors)
	finish_mesh(self,"ElectricBusBody",243.0)
	for center in doors:
		build_glass_doors(center)
	build_displays(route_number,line[0],destination,half,height)

func rounded_ring(extent_x: float, extent_z: float, corner_x: float, corner_z: float) -> PackedVector2Array:
	var ring = PackedVector2Array()
	var centers = [Vector2(extent_x-corner_x,-extent_z+corner_z),Vector2(extent_x-corner_x,extent_z-corner_z),
		Vector2(-extent_x+corner_x,extent_z-corner_z),Vector2(-extent_x+corner_x,-extent_z+corner_z)]
	for corner in range(4):
		for step in range(5):
			var angle = -PI*.5+corner*PI*.5+step*PI/8.0
			ring.append(centers[corner]+Vector2(cos(angle)*corner_x,sin(angle)*corner_z))
	return ring

func build_shell(half: float, height: float, blue: Color, accent: Color) -> void:
	var slices = [
		[.34,SIDE_X-.08,half-.115,blue.darkened(.39)],
		[.56,SIDE_X,half,blue.darkened(.11)],
		[1.30,SIDE_X,half-.015,DARK_FACE],
		[2.53,SIDE_X,half-.115,DARK_FACE],
		[height-.12,SIDE_X-.04,half-.23,blue],
		[height,SIDE_X-.17,half-.29,accent],
	]
	for level in range(slices.size()-1):
		var low: Array = slices[level]
		var high: Array = slices[level+1]
		var lower = rounded_ring(low[1],low[2],.40,.57)
		var upper = rounded_ring(high[1],high[2],.40,.57)
		var builder = painter(low[3])
		for index in range(lower.size()):
			if index in [4,14] or (index==19 and level in [1,2,3]) or (index==9 and level==2): continue
			var after = (index+1)%lower.size()
			var a = Vector3(lower[index].x,low[0],lower[index].y)
			var b = Vector3(lower[after].x,low[0],lower[after].y)
			var c = Vector3(upper[after].x,high[0],upper[after].y)
			var d = Vector3(upper[index].x,high[0],upper[index].y)
			var radial = Vector3((b-a).z,0,-(b-a).x).normalized()
			var normal_a = radial if index%5==4 else corner_normal(index)
			var normal_b = radial if index%5==4 else corner_normal(after)
			smooth_quad(builder,a,b,c,d,normal_a,normal_b)
	var top = rounded_ring(SIDE_X-.17,half-.29,.40,.57)
	prism(top,Vector3.ZERO,height-.036,height,accent)

func corner_normal(index: int) -> Vector3:
	var angle = -PI*.5+floori(index/5.0)*PI*.5+(index%5)*PI/8.0
	return Vector3(cos(angle),0,sin(angle))

func smooth_quad(builder: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, first: Vector3, second: Vector3) -> void:
	for item in [[a,first],[b,second],[c,second],[a,first],[c,second],[d,first]]:
		builder.set_normal(item[1])
		builder.add_vertex(item[0])

func wave_height(z: float, front_axle: float, rear_axle: float) -> float:
	return 1.27+.29*exp(-pow((z-front_axle)/.85,2))+.21*exp(-pow((z-rear_axle)/.96,2))-.08*exp(-pow((z-1.05)/1.2,2))

func single_arch(z: float, axle: float) -> float:
	var distance = absf(z-axle)
	return WHEEL_RADIUS+sqrt(maxf(0,.527*.527-distance*distance)) if distance<=.527 else 0.0

func build_side(side: float, half: float, height: float, doors: PackedFloat32Array, pillars: PackedFloat32Array,
		front_axle: float, rear_axle: float, blue: Color, accent: Color) -> void:
	var left = -half+.57
	var right = half-.57
	var sections: Array[float] = []
	for i in range(57): sections.append(lerpf(left,right,i/56.0))
	for pillar in pillars:
		if pillar>left+.08 and pillar<right-.08: sections.append_array([pillar-.035,pillar+.035])
	for door in doors: sections.append_array([door-DOOR_WIDTH*.5,door+DOOR_WIDTH*.5])
	for axle in [front_axle,rear_axle]:
		for i in range(13): sections.append(axle+cos(PI*i/12.0)*.527)
		sections.append_array([axle-.528,axle+.528])
	sections = sections.filter(func(z): return z>=left and z<=right)
	sections.sort()
	for i in range(sections.size()-1):
		var a = sections[i]
		var b = sections[i+1]
		if b-a<.0001: continue
		var mid = (a+b)*.5
		var doorway = false
		for center in doors: doorway = doorway or absf(mid-center)<DOOR_WIDTH*.5-.001
		var wave_a = wave_height(a,front_axle,rear_axle)
		var wave_b = wave_height(b,front_axle,rear_axle)
		if not doorway:
			var base_a = maxf(.43,maxf(single_arch(a,front_axle),single_arch(a,rear_axle)))
			var base_b = maxf(.43,maxf(single_arch(b,front_axle),single_arch(b,rear_axle)))
			side_patch(side,SIDE_X,a,b,base_a,base_b,wave_a-.038,wave_b-.038,blue)
			side_patch(side,SIDE_X+.001,a,b,wave_a-.038,wave_b-.038,wave_a+.024,wave_b+.024,accent)
			var window_color = DARK_GLASS
			for pillar in pillars:
				if absf(pillar-mid)<.035: window_color = DARK_FACE
			side_patch(side,SIDE_X,a,b,wave_a+.024,wave_b+.024,2.54,2.54,window_color)
		else:
			side_patch(side,SIDE_X-.025,a,b,.43,.43,.56,.56,DARK_FACE)
		side_patch(side,SIDE_X,a,b,2.54,2.54,height-.28,height-.28,DARK_FACE)
		side_patch(side,SIDE_X,a,b,height-.28,height-.28,height-.12,height-.12,blue)
		side_patch(side,SIDE_X-.05,a,b,height-.12,height-.12,height-.025,height-.025,blue)
	for door in doors:
		for jamb in [-.5,.5]:
			box(Vector3(side*(SIDE_X+.003),1.53,door+DOOR_WIDTH*jamb),Vector3(.035,2.02,.052),DARK_FACE)
	for z in [-half+1.70,0.0,half-1.79]:
		box(Vector3(side*(SIDE_X+.006),.80,z),Vector3(.019,.082,.105),Color("ffc368"))

func side_patch(side: float, x: float, a: float, b: float, lower_a: float, lower_b: float, upper_a: float, upper_b: float, tint: Color) -> void:
	var builder = painter(tint)
	var normal = Vector3(side,0,0)
	var v0 = Vector3(side*x,lower_a,a)
	var v1 = Vector3(side*x,lower_b,b)
	var v2 = Vector3(side*x,upper_b,b)
	var v3 = Vector3(side*x,upper_a,a)
	triangle(builder,v0,v1,v2,normal)
	triangle(builder,v0,v2,v3,normal)

func build_front(half: float, height: float, blue: Color) -> void:
	var pane = [Vector2(1.28,half+.014),Vector2(2.04,half-.064),Vector2(2.56,half-.126)]
	face_panel(pane,-1.0,1.08,WINDSHIELD)
	face_panel([Vector2(.54,half+.016),Vector2(1.27,half+.021)],-1.0,1.065,DARK_FACE)
	face_panel([Vector2(2.57,half-.103),Vector2(height-.12,half-.225)],-1.0,1.035,DARK_FACE)
	box(Vector3(0,.43,-half-.015),Vector3(1.35,.12,.06),blue.darkened(.18))
	box(Vector3(0,.635,-half-.042),Vector3(.80,.11,.034),TIRE_TRIM)
	for side in [-1.0,1.0]:
		for i in range(3):
			var y = .72+i*.14
			var lamp = Vector3(side*(1.026-.010*i),y,-half+.005+.016*i)
			box(lamp,Vector3(.16,.119,.066),CHROME)
			box(lamp+Vector3(0,0,-.034),Vector3(.079,.077,.022),DAYLIGHT)
		strip_between(Vector3(side*.947,.681,-half-.034),Vector3(side*1.02,1.176,-half+.005),.037,DAYLIGHT)
		strip_between(Vector3(side*.09,1.31,-half-.030),Vector3(side*.77,1.43,-half+.005),.035,DARK_FACE)
		strip_between(Vector3(side*.70,1.43,-half+.005),Vector3(side*.97,1.51,-half+.041),.022,DARK_FACE)
	for side in [-1.0,1.0]:
		strip_between(Vector3(side*.98,1.24,-half-.013),Vector3(side*1.045,2.58,-half+.075),.052,DARK_FACE)

func face_panel(profile: Array, end: float, span: float, tint: Color) -> void:
	var builder = painter(tint)
	for row in range(profile.size()-1):
		for i in range(12):
			var x0 = lerpf(-span,span,i/12.0)
			var x1 = lerpf(-span,span,(i+1)/12.0)
			var a = face_point(x0,profile[row],end,span)
			var b = face_point(x1,profile[row],end,span)
			var c = face_point(x1,profile[row+1],end,span)
			var d = face_point(x0,profile[row+1],end,span)
			var normal_a = Vector3(x0*.23,.10,end).normalized()
			var normal_b = Vector3(x1*.23,.10,end).normalized()
			smooth_quad(builder,a,b,c,d,normal_a,normal_b)

func face_point(x: float, sample: Vector2, end: float, span: float) -> Vector3:
	return Vector3(x,sample.x,end*(sample.y-.246*pow(absf(x)/span,3.0)))

func build_rear(half: float, height: float, blue: Color) -> void:
	face_panel([Vector2(1.51,half+.018),Vector2(2.56,half-.071),Vector2(height-.20,half-.14)],1.0,1.033,DARK_GLASS)
	face_panel([Vector2(.60,half+.018),Vector2(1.36,half+.023)],1.0,1.06,blue)
	box(Vector3(0,.54,half+.029),Vector3(1.23,.12,.039),DARK_FACE)
	box(Vector3(0,.80,half+.032),Vector3(.69,.14,.044),CHROME)
	for side in [-1.0,1.0]:
		box(Vector3(side*1.015,1.06,half-.059),Vector3(.173,.41,.063),DARK_FACE)
		for i in range(3):
			box(Vector3(side*1.015,.92+i*.128,half-.025),Vector3(.068,.070,.033),Color("ff6364") if i!=1 else Color("ffc26e"))

func mirror(side: float, half: float) -> void:
	box(Vector3(side*1.23,2.66,-half+.68),Vector3(.31,.092,.21),DARK_FACE)
	box(Vector3(side*1.382,2.52,-half+.84),Vector3(.17,.37,.17),DARK_FACE)
	box(Vector3(side*1.386,2.525,-half+.922),Vector3(.116,.277,.016),Color("6d8792"))

func roof_wave(side: float, half: float, height: float) -> void:
	var builder = painter(Color("84d9ef"))
	var normal = Vector3(side,0,0)
	var x = side*(SIDE_X+.003)
	for i in range(148):
		var z0 = lerpf(-half+1.02,half-1.02,i/148.0)
		var z1 = lerpf(-half+1.02,half-1.02,(i+1)/148.0)
		var y0 = height-.197+sin(z0*24.0)*.026
		var y1 = height-.197+sin(z1*24.0)*.026
		triangle(builder,Vector3(x,y0,z0),Vector3(x,y1,z1),Vector3(x,y1+.015,z1),normal)
		triangle(builder,Vector3(x,y0,z0),Vector3(x,y1+.015,z1),Vector3(x,y0+.015,z0),normal)

func equip_roof(half: float, height: float, blue: Color, accent: Color) -> void:
	var fairing_color = blue.lightened(.15)
	for side in [-1.0,1.0]:
		var fairing = rounded_ring(.22,half-1.08,.09,.34)
		prism(fairing,Vector3(side*.84,height,.14),-.08,.12,fairing_color)
	for z in [-2.70,-.65,1.40]:
		var housing = rounded_ring(.51,.85,.17,.15)
		prism(housing,Vector3(0,height,z),-.013,.13,accent.darkened(.24))
		for vent in range(5):
			box(Vector3(.30,height+.133,z-.48+.195*vent),Vector3(.16,.012,.071),DARK_FACE)
	box(Vector3(0,height+.041,3.19),Vector3(.67,.093,.86),accent.darkened(.19))

func build_cabin(half: float, doors: PackedFloat32Array) -> void:
	box(Vector3(0,.55,0),Vector3(2.38,.139,half*2.0-.74),Color("33434b"))
	box(Vector3(0,2.76,0),Vector3(2.27,.048,half*2.0-1.0),Color("263238"))
	box(Vector3(-.46,1.11,-half+.85),Vector3(1.38,.28,.44),DARK_FACE)
	for z in [-3.77,-3.08,-2.42,-1.75,-1.08,-.41,.29,1.00,1.69,2.36,3.06,3.75,4.42]:
		for side in [-1.0,1.0]:
			var obstructed = false
			for door in doors: obstructed = obstructed or (side>0 and absf(z-door)<.77)
			if obstructed: continue
			box(Vector3(side*.82,.91,z),Vector3(.62,.12,.49),Color("425766"))
			box(Vector3(side*.82,1.14,z+.22),Vector3(.62,.48,.095),Color("4d6981"))
	for center in doors:
		for side in [-1.0,1.0]:
			box(Vector3(.64,1.53,center+side*.64),Vector3(.032,1.88,.032),Color("549bca"))
	for z in [-3.30,-1.65,0.0,1.65,3.30]:
		box(Vector3(0,2.732,z),Vector3(.39,.026,1.05),Color("b5ccd6"))

func build_glass_doors(center: float) -> void:
	var leaf_width = DOOR_WIDTH*.5-.016
	for end in [-1.0,1.0]:
		var pivot = Node3D.new()
		pivot.name = "GlassDoor_%d" % (door_leaves.size()+1)
		pivot.position = Vector3(SIDE_X+.003,0,center+end*(leaf_width*.5+.008))
		add_child(pivot)
		door_leaves.append(pivot)
		door_centers.append(pivot.position.z)
		box(Vector3(0,1.51,0),Vector3(.020,1.95,leaf_width-.076),DARK_GLASS)
		for offset in [-1.0,1.0]:
			box(Vector3(0,1.53,offset*(leaf_width*.5-.018)),Vector3(.036,1.98,.038),DARK_FACE)
		for y in [.54,2.48]:
			box(Vector3(0,y,0),Vector3(.034,.060,leaf_width),DARK_FACE)
		strip_between(Vector3(.014,.80,-.225*end),Vector3(.014,1.48,.226*end),.032,Color("4499c7"))
		finish_mesh(pivot,"GlassDoorPanel",155.0)

func strip_between(a: Vector3, b: Vector3, thickness: float, tint: Color) -> void:
	var builder = painter(tint)
	var delta = (b-a).normalized()
	var facing = Vector3.FORWARD if absf(delta.z)<.37 else Vector3.RIGHT
	var offset = delta.cross(facing).normalized()*thickness*.5
	triangle(builder,a-offset,b-offset,b+offset,facing)
	triangle(builder,a-offset,b+offset,a+offset,facing)

func finish_mesh(parent: Node3D, mesh_name: String, visibility: float) -> void:
	var model = MeshInstance3D.new()
	model.name = mesh_name
	var mesh = ArrayMesh.new()
	for tint in painters:
		var brush: SurfaceTool = painters[tint]
		brush.commit(mesh)
		if tint in [DARK_GLASS,WINDSHIELD,DAYLIGHT]:
			var finish = mesh.surface_get_material(mesh.get_surface_count()-1) as StandardMaterial3D
			if tint==DAYLIGHT:
				finish.emission_enabled = true
				finish.emission = Color("e0faff")
				finish.emission_energy_multiplier = .68
			else:
				finish.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				finish.albedo_color.a = .73 if tint==WINDSHIELD else .76
				finish.roughness = .21
	model.mesh = mesh
	model.visibility_range_end = visibility
	parent.add_child(model)
	painters.clear()

func build_displays(route_number: int, route: String, destination: String, half: float, height: float) -> void:
	var prefix = route if not route.is_empty() else str(route_number)
	var text = prefix+"  "+destination
	var front = label(text,Vector3(0,height-.306,-half+.114),.0065,PI)
	front.name = "DestinationDisplayFront"
	var font = ThemeDB.fallback_font
	front.font_size = 38
	front.pixel_size = minf(.0079,1.84/maxf(1.0,font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,front.font_size).x))
	front.modulate = Color("e1f8ff")
	front.outline_size = 2
	front.visibility_range_end = 145
	var back = label(prefix,Vector3(0,2.67,half-.065),.0099)
	back.modulate = Color("d7efff")
	var lateral = label(prefix,Vector3(SIDE_X+.024,2.66,-half+3.34),.0068,PI*.5)
	lateral.modulate = Color("d7efff")

func animate_motion(meters: float, opening: bool, delta: float) -> void:
	super.animate_motion(meters,opening,delta)
	for i in range(door_leaves.size()):
		var end = -1.0 if i%2==0 else 1.0
		door_leaves[i].position.z = door_centers[i]+end*door_blend*.49
		door_leaves[i].position.x = SIDE_X+.003-door_blend*.023
