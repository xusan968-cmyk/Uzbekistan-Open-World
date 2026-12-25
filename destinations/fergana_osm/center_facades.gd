extends RefCounted

const Landmarks = preload("res://destinations/fergana_osm/city_landmarks.gd")
const HomeRoof = preload("res://destinations/fergana_osm/home_roof.gd")

const MARKET_SHOPS := 682776138
const BOBUR_APARTMENT := 1510485400
const WHITE := Color("dbd7cb")
const IRON := Color("42444a")

# Eaves and opening sizes are estimated from the street panoramas.
const FACADES := {
	MARKET_SHOPS: {"kind":"retail","levels":3,"height":10.1,"wall":"c5b49b","trim":"e0d4ba","front":Vector2(.07,1)},
	1516152770: {"kind":"retail","levels":2,"height":7.8,"wall":"c5c1ac","trim":"d7ccaf","front":Vector2(-.73,-.69)},
	1516152769: {"kind":"retail","levels":2,"height":7.4,"wall":"aaa794","trim":"d1ba86","front":Vector2(-.73,-.69)},
	1525567344: {"kind":"university","levels":7,"height":23.1,"wall":"d5cfc1","trim":"aba99d","front":Vector2(.69,-.72)},
	1525567345: {"kind":"university","levels":7,"height":22.2,"wall":"cfc4ae","trim":"aea798","front":Vector2(.69,-.72)},
	BOBUR_APARTMENT: {"kind":"brick","levels":9,"height":26.5,"wall":"ad755e","trim":"c5967d","front":Vector2(.71,-.70)},
	1510485420: {"kind":"house","levels":1,"height":3.25,"wall":"d3d2c9","trim":"e0ded0","front":Vector2(.67,-.74)},
	1510485410: {"kind":"house","levels":1,"height":3.0,"wall":"b9bbaf","trim":"d9d7c8","front":Vector2(.68,-.73)},
	1510485402: {"kind":"house","levels":1,"height":3.32,"wall":"c2c3ae","trim":"d8d8c8","front":Vector2(.67,-.74)},
}

var signs: Array[Dictionary] = []
var building_count := 0

func build(g: RefCounted,st: SurfaceTool,source: PackedVector2Array,id: int) -> bool:
	if not FACADES.has(id): return false
	var profile: Dictionary = FACADES[id]
	var ring := source.duplicate()
	if Geometry2D.is_polygon_clockwise(ring): ring.reverse()
	var kind: String = profile.kind
	var height: float = profile.height
	var levels: int = profile.levels
	var wall := Color(profile.wall)
	var trim := Color(profile.trim)
	var front: Vector2 = profile.front
	var arch = g.place_architecture
	var detail: SurfaceTool = arch.details(st)
	var primary_edge := -1
	var longest_front := 0.0
	g.footprint_collision(st,ring,height)
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i+1)%ring.size()]
		var width := a.distance_to(b)
		if width<.07: continue
		var tangent := (b-a)/width
		var normal := Vector2(tangent.y,-tangent.x)
		var axes := front_basis(normal)
		var at: Vector3 = g.point((a+b)*.5,0)
		var faces_street := normal.dot(front)>.60
		var skirting := Color("615d57") if kind=="brick" else wall.darkened(.26)
		g.quad(st,g.point(a,0),g.point(b,0),g.point(b,height),g.point(a,height),wall)
		arch.block(st,at+Vector3.UP*.28+axes.z*.044,Vector3(width,.56,.11),axes,skirting)
		arch.block(st,at+Vector3.UP*(height-.12),Vector3(width+.12,.28,.44 if kind=="house" else .60),axes,trim)
		if faces_street and width>longest_front:
			primary_edge = i
			longest_front = width
		if width<3.65: continue
		match kind:
			"retail":
				retail_wall(g,st,detail,at,axes,width,height,levels,trim,faces_street,id)
			"university":
				university_wall(g,st,detail,at,axes,width,height,levels,trim,faces_street)
			"brick":
				apartment_wall(g,st,detail,at,axes,width,height,levels,wall,trim,not faces_street and width>27.0)
			"house":
				house_wall(g,st,detail,at,axes,width,faces_street,id,trim)
	if kind=="house":
		var collision: PackedVector3Array = g.faces[st]
		var roof := Color("686c68") if id==1510485402 else Color("92918a")
		var roofed: bool = g.pitched_roof(st,ring,height,roof,collision,true,.93)
		if not roofed: roofed = HomeRoof.build(g,st,ring,height,roof,wall,collision)
		if not roofed: g.floor_polygon(st,ring,height,roof)
		g.faces[st] = collision
	else:
		g.floor_polygon(st,ring,height,Color("777972"))
	if primary_edge>=0:
		front_signs(g,ring[primary_edge],ring[(primary_edge+1)%ring.size()],id,height)
	building_count += 1
	return true

func retail_wall(g: RefCounted,st: SurfaceTool,detail: SurfaceTool,at: Vector3,axes: Basis,
		width: float,height: float,levels: int,trim: Color,front: bool,id: int) -> void:
	var arch = g.place_architecture
	var columns := maxi(1,roundi(width/(4.15 if levels==3 else 4.6)))
	var bay := width/columns
	if front:
		arch.block(st,at+axes.z*.28+Vector3.UP*3.0,Vector3(width+.16,.36,.63),axes,trim)
		arch.block(st,at+axes.z*.15+Vector3.UP*(height-.37),Vector3(width+.28,.31,.58),axes,trim.lightened(.16))
	for col in columns:
		var base := at+axes.x*((col+.5)*bay-width*.5)+axes.z*.073
		if front:
			var tint := Color("394749") if col%4!=1 else Color("657b76")
			var glass_width := clampf(bay-.68,1.18,4.1)
			arch.block(st,base+Vector3.UP*1.52,Vector3(glass_width,2.68,.07),axes,trim.darkened(.24))
			arch.plane(detail,base+axes.z*.05+Vector3.UP*1.49,glass_width-.16,2.49,axes,tint)
			for mullion in [-.32,.12,.34]:
				arch.plane(detail,base+axes.x*mullion*glass_width+axes.z*.098+Vector3.UP*1.50,.042,2.5,axes,IRON)
			var column := base-axes.x*(bay*.5-.16)
			var pillar := Color("b79e7d") if levels==3 else trim.darkened(.16)
			arch.block(st,column+axes.z*.09+Vector3.UP*((height-.85)*.5),Vector3(.24,height-.85,.24),axes,pillar)
			if levels==3:
				arch.block(st,column+axes.z*.12+Vector3.UP*(height-2.08),Vector3(.36,.23,.31),axes,Color("9b6a51"))
			if id==1516152769 and col%3==1:
				arch.stairs(st,base+axes.z*.60,axes,minf(bay-.62,3.5))
		else:
			arch.window(detail,base+Vector3.UP*1.55,minf(bay*.55,1.72),1.45,axes,trim)
		for level in range(1,levels):
			var y := 3.25+(height-3.25)/float(levels-1)*(float(level)-.50)
			var window_width := minf(bay*.57,1.9)
			if front and level==levels-1 and id!=1516152769:
				Landmarks.arched_window(g,detail,base+Vector3.UP*(y-.82),axes,window_width,1.82,trim)
				arch.plane(detail,base+Vector3.UP*(y-.85)+axes.z*.022,window_width+.26,.11,axes,trim)
			else:
				arch.window(detail,base+Vector3.UP*y,window_width,1.65,axes,trim)
			if front and col%4==1:
				arch.block(detail,base+axes.x*1.22+axes.z*.13+Vector3.UP*(y-.56),Vector3(.48,.34,.34),axes,WHITE.darkened(.12))

func university_wall(g: RefCounted,st: SurfaceTool,detail: SurfaceTool,at: Vector3,axes: Basis,
		width: float,height: float,levels: int,trim: Color,front: bool) -> void:
	var arch = g.place_architecture
	var columns := maxi(1,roundi(width/3.24))
	var bay := width/columns
	var storey := height/levels
	if front:
		arch.block(st,at+axes.z*.016+Vector3.UP*1.54,Vector3(width,3.08,.14),axes,Color("555854"))
		arch.block(st,at+axes.z*.35+Vector3.UP*3.08,Vector3(width,.26,.81),axes,trim)
	for col in columns:
		var base := at+axes.x*((col+.5)*bay-width*.5)+axes.z*.104
		if col%4==0:
			arch.block(st,base+Vector3.UP*(height*.52),Vector3(minf(2.44,bay-.16),height-.66,.18),axes,trim.lightened(.08))
		for level in levels:
			var y := storey*(level+.52)
			var window_width := minf(bay*.78,2.20 if level==0 and front else 1.56)
			arch.window(detail,base+Vector3.UP*y+axes.z*.12,window_width,1.72,axes,WHITE)
		if front and col%5==2:
			arch.block(st,base+axes.z*.65+Vector3.UP*2.62,Vector3(2.8,.14,1.32),axes,Color("77766b"))

func apartment_wall(g: RefCounted,st: SurfaceTool,detail: SurfaceTool,at: Vector3,axes: Basis,width: float,
		height: float,levels: int,wall: Color,trim: Color,balconies: bool) -> void:
	var arch = g.place_architecture
	var columns := maxi(1,roundi(width/(4.0 if balconies else 4.65)))
	var bay := width/columns
	var storey := height/levels
	for level in levels:
		var floor_y := level*storey
		arch.plane(st,at+axes.z*.075+Vector3.UP*(floor_y+.18),width,.18,axes,wall.darkened(.19))
		arch.plane(st,at+axes.z*.078+Vector3.UP*(floor_y+.37),width,.094,axes,trim)
		for col in columns:
			var base := at+axes.x*((col+.5)*bay-width*.5)+axes.z*.093+Vector3.UP*floor_y
			var sliding := level>0 and balconies and col%3!=1
			arch.window(detail,base+Vector3.UP*(1.57 if sliding else 1.62),minf(bay*.52,1.55),2.05 if sliding else 1.54,axes,trim.darkened(.15))
			if sliding:
				balcony(arch,st,detail,base,axes,minf(bay-.75,2.12),trim)
			elif (level+col*2)%6==3:
				arch.block(detail,base+axes.x*1.1+axes.z*.10+Vector3.UP*.96,Vector3(.51,.36,.27),axes,WHITE.darkened(.10))

func balcony(arch: RefCounted,st: SurfaceTool,detail: SurfaceTool,at: Vector3,axes: Basis,width: float,trim: Color) -> void:
	arch.block(st,at+axes.z*.52+Vector3.UP*.52,Vector3(width,.18,1.12),axes,trim.darkened(.13))
	arch.block(detail,at+axes.z*1.06+Vector3.UP*1.38,Vector3(width,.047,.046),axes,IRON)
	for i in 7:
		arch.block(detail,at+axes.x*width*(float(i)/6-.5)+axes.z*1.06+Vector3.UP*.97,Vector3(.032,.83,.038),axes,IRON)
	for sign in [-1,1]:
		arch.block(detail,at+axes.x*width*.5*sign+axes.z*.54+Vector3.UP*1.38,Vector3(.046,.047,1.09),axes,IRON)

func house_wall(g: RefCounted,st: SurfaceTool,detail: SurfaceTool,at: Vector3,axes: Basis,
		width: float,front: bool,id: int,trim: Color) -> void:
	var arch = g.place_architecture
	var columns := maxi(1,roundi(width/4.9))
	var step := width/columns
	for col in columns:
		var base := at+axes.x*((col+.5)*step-width*.5)+axes.z*.065
		if front and id==1510485420 and col==0:
			arch.plane(st,base+Vector3.UP*1.18,minf(step-.30,2.22),2.35,axes,Color("858064"))
			var steel := Color("ad9360")
			for bar in 6:
				arch.plane(detail,base+axes.x*(bar-2.5)*.31+axes.z*.016+Vector3.UP*1.16,.045,2.28,axes,steel)
			arch.stairs(st,base+axes.z*.67,axes,minf(2.7,step-.25))
		elif col%3!=1:
			arch.window(detail,base+Vector3.UP*1.60,minf(step*.45,1.30),1.12,axes,trim)

func front_signs(g: RefCounted,a: Vector2,b: Vector2,id: int,height: float) -> void:
	var tangent := (b-a).normalized()
	var axes := front_basis(Vector2(tangent.y,-tangent.x))
	var at: Vector3 = g.point((a+b)*.5,0)
	if id==MARKET_SHOPS:
		label("HONOR",at+Vector3.UP*(height+.81)+axes.z*.21,axes,7.2,Color("30404b"))
		label("DORIXONA",at-axes.x*7.1+Vector3.UP*3.28+axes.z*.38,axes,4.1,Color("358655"))
		label("OPTIKA",at+axes.x*8.0+Vector3.UP*3.28+axes.z*.38,axes,3.7,Color("942d34"))
	elif id==1516152770:
		label("AQLLI",at+Vector3.UP*3.42+axes.z*.36,axes,6.6,Color("386897"))
	elif id==1525567344 or id==1525567345:
		var name := "FARG‘ONA DAVLAT" if id==1525567344 else "UNIVERSITETI"
		label(name,at+Vector3.UP*(height+.71)+axes.z*.09,axes,minf(a.distance_to(b)*.62,15.5),Color("394974"))

func label(title: String,at: Vector3,axes: Basis,width: float,color: Color) -> void:
	signs.append({"title":title,"at":at,"axes":axes,"width":width,"color":color})

func install_signs(parent: Node3D) -> void:
	for entry in signs:
		var board := Label3D.new()
		board.name = "CentreSign"
		board.text = entry.title
		board.modulate = entry.color
		board.font_size = 64
		board.outline_size = 0
		var length := ThemeDB.fallback_font.get_string_size(board.text,HORIZONTAL_ALIGNMENT_LEFT,-1,64).x
		board.pixel_size = minf(.019,entry.width/maxf(length,1.0))
		board.transform = Transform3D(entry.axes,entry.at)
		board.double_sided = false
		board.visibility_range_end = 140.0
		board.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(board)

static func front_basis(normal: Vector2) -> Basis:
	var toward := Vector3(normal.x,0,normal.y)
	return Basis(Vector3.UP.cross(toward),Vector3.UP,toward)
