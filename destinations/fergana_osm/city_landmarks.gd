extends RefCounted

const MUSEUM := 163579871
const MUSEUM_HEIGHT := 10.7
const UNIVERSITY := 163590560
const ST_SERGIUS := 444350732
const QOMUS_CORNER := 163579789
const STONE := Color("e5e0d1")
const BRONZE := Color("655241")
const BASE := Color("936a59")
const GLASS := Color("27495d")

static func st_sergius(g: RefCounted,st: SurfaceTool,shape: PackedVector2Array) -> void:
	var ring := shape.duplicate()
	if Geometry2D.is_polygon_clockwise(ring): ring.reverse()
	const EAVES := 5.15
	var arch = g.place_architecture
	var plaster := Color("88b5c6")
	var brick := Color("b09172")
	var roof := Color("64717b")
	var front := Vector2(-1978.55,-443.37)
	var ridge_axis := Vector2(.93671,.35011)
	var ridge_half := 4.31
	var summit := 8.35
	# The long axis of the OSM contour points from the west entrance towards the apse.
	g.footprint_collision(st,ring,EAVES)
	var collision: PackedVector3Array = g.faces[st]
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i+1)%ring.size()]
		var middle := a.lerp(b,.5)
		var side := (b-a).normalized()
		var n := Vector3(side.y,0,-side.x)
		var axes := Basis(Vector3.UP.cross(n),Vector3.UP,n)
		var length := a.distance_to(b)
		var at: Vector3 = g.point(middle,0)
		var is_front := middle.distance_squared_to(front)<.6
		g.quad(st,g.point(a,0),g.point(b,0),g.point(b,EAVES),g.point(a,EAVES),brick if is_front else plaster)
		arch.block(st,at+n*.05+Vector3.UP*.38,Vector3(length,.76,.17),axes,brick.darkened(.15))
		if is_front:
			arched_window(g,st,at+n*.05+Vector3.UP*.48,axes,1.65,3.85,brick.lightened(.14))
			arch.plane(st,at+n*.08+Vector3.UP*1.78,1.61,2.58,axes,Color("334650"))
			for side_sign in [-1,1]:
				var door: Vector3 = at+n*.094+axes.x*side_sign*.39
				arch.block(st,door+Vector3.UP*1.78,Vector3(.055,.48,.03),axes,Color("bd9d57"))
				arch.block(st,door+Vector3.UP*1.84,Vector3(.26,.045,.03),axes,Color("bd9d57"))
			arch.stairs(st,at-n*.83,axes,3.4)
		elif length>9:
			var bays := clampi(roundi(length/4.9),2,5)
			for bay in bays:
				var p: Vector3 = g.point(a.lerp(b,(bay+.5)/bays),1.23)
				arched_window(g,st,p+n*.075,axes,1.04,2.82,brick)
	var rear := front+ridge_axis*25.1
	var lateral := Vector2(-ridge_axis.y,ridge_axis.x)*ridge_half
	var peak_a: Vector3 = g.point(front,summit)
	var peak_b: Vector3 = g.point(rear,summit)
	for sign in [-1,1]:
		var eave_a: Vector3 = g.point(front+lateral*sign,EAVES)
		var eave_b: Vector3 = g.point(rear+lateral*sign,EAVES)
		if sign>0: g.quad(st,peak_a,peak_b,eave_b,eave_a,roof)
		else: g.quad(st,eave_a,eave_b,peak_b,peak_a,roof)
		collision.append_array(PackedVector3Array([eave_a,eave_b,peak_b,eave_a,peak_b,peak_a]))
	g.triangle(st,g.point(front+lateral,EAVES),g.point(front-lateral,EAVES),peak_a,brick)
	g.triangle(st,g.point(rear-lateral,EAVES),g.point(rear+lateral,EAVES),peak_b,plaster)
	g.floor_polygon(st,ring,EAVES-.01,roof)
	g.faces[st] = collision
	g.strip(st,front,front-ridge_axis*9.0,2.15,-.022,Color("b9b0a2"),true)
	var arms := lateral.normalized()
	var cross_axes := Basis(Vector3(arms.x,0,arms.y),Vector3.UP,Vector3(ridge_axis.x,0,ridge_axis.y))
	for at in [peak_a, peak_b]:
		arch.block(st,at+Vector3.UP*.62,Vector3(.10,1.25,.12),cross_axes,Color("c6a269"))
		for height in [.42,.89,1.09]:
			arch.block(st,at+Vector3.UP*height,Vector3(.69 if height==.89 else .38,.09,.12),cross_axes,Color("c6a269"))

static func qomus_corner(g: RefCounted,st: SurfaceTool,shape: PackedVector2Array) -> void:
	var ring := shape.duplicate()
	if Geometry2D.is_polygon_clockwise(ring): ring.reverse()
	const HEIGHT := 15.1
	var peach := Color("c79173")
	var pale := Color("e7d8bc")
	var arch = g.place_architecture
	g.floor_polygon(st,ring,HEIGHT,Color("6c6560"))
	g.footprint_collision(st,ring,HEIGHT)
	var frontage := Vector2(-672.175,65.615)
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i+1)%ring.size()]
		var middle := a.lerp(b,.5)
		var length := a.distance_to(b)
		var along := (b-a).normalized()
		var n := Vector3(along.y,0,-along.x)
		var axes := Basis(Vector3.UP.cross(n),Vector3.UP,n)
		var at: Vector3 = g.point(middle,0)
		var is_front := middle.distance_squared_to(frontage)<.6
		g.quad(st,g.point(a,0),g.point(b,0),g.point(b,HEIGHT),g.point(a,HEIGHT),peach)
		arch.block(st,at+n*.09+Vector3.UP*.25,Vector3(length,.50,.35),axes,Color("765d50"))
		arch.block(st,at+n*.12+Vector3.UP*(HEIGHT-.12),Vector3(length+.16,.33,.58),axes,Color("8b7263"))
		if length<3.2: continue
		var bays := maxi(1,roundi(length/4.1))
		if is_front:
			arch.block(st,at+n*.11+Vector3.UP*2.14,Vector3(length,3.11,.19),axes,Color("a8745e"))
			arch.block(st,at+n*.91+Vector3.UP*.20,Vector3(length,.40,1.96),axes,Color("9b7e6e"),true)
			arch.block(st,at+n*2.16+Vector3.UP*.09,Vector3(length,.18,.56),axes,Color("ad9180"),true)
			var toward_street := Vector2(n.x,n.z)
			g.strip(st,a+toward_street*2.3,b+toward_street*2.3,1.30,-.021,Color("a3a39b"),true)
			for along_front in [.15,.43,.73,.91]:
				var planter: Vector2 = a.lerp(b,along_front)+toward_street*5.3
				if g.ground_plan.road_clearance(planter)<3.0: continue
				var plant_a := planter-along*1.9
				var plant_b := planter+along*1.9
				g.strip(st,plant_a,plant_b,.79,-.011,Color("7e9464"),true)
				if g.ground_plan.tree_space(planter) and not g.tree_positions.has(Vector2i((planter/6.0).floor())):
					g.add_tree(planter,1.14,0,.6)
		for bay in bays:
			var position: Vector3 = g.point(a.lerp(b,(bay+.5)/bays),0)
			if is_front:
				var frame := pale if bay%4 < 2 else Color("5d514a")
				arch.window(st,position+n*.25+Vector3.UP*1.95,minf(3.1,length/bays*.78),2.54,axes,frame)
				arch.block(st,position+n*.29+Vector3.UP*3.40,Vector3(minf(3.2,length/bays*.86),.26,.13),axes,frame)
			for floor_num in 4:
				var row := position+n*.075+Vector3.UP*(4.75+floor_num*2.68)
				arch.window(st,row,minf(1.9,length/bays*.56),1.26,axes,pale)
				arch.block(st,row+Vector3.DOWN*.67,Vector3(2.00,.10,.17),axes,pale.darkened(.12))
			if bay%3==0 and is_front:
				arch.block(st,position+n*.12+axes.x*1.65+Vector3.UP*9.3,Vector3(.38,11.3,.29),axes,pale)

static func university(g: RefCounted,st: SurfaceTool,ring: PackedVector2Array) -> void:
	var brick := Color("bba685")
	var moulding := Color("d1bb95")
	var frontage := Vector2(-1265.11,-538.50)
	var arch = g.place_architecture
	const HEIGHT := 8.25
	if Geometry2D.is_polygon_clockwise(ring): ring.reverse()
	g.floor_polygon(st,ring,HEIGHT,Color("6f7b7d"))
	g.footprint_collision(st,ring,HEIGHT)
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i+1)%ring.size()]
		var length := a.distance_to(b)
		var middle := a.lerp(b,.5)
		var side := (b-a).normalized()
		var n := Vector3(side.y,0,-side.x)
		var axes := Basis(Vector3.UP.cross(n),Vector3.UP,n)
		var at: Vector3 = g.point(middle,0)
		g.quad(st,g.point(a,0),g.point(b,0),g.point(b,HEIGHT),g.point(a,HEIGHT),brick)
		arch.block(st,at+n*.095+Vector3.UP*3.38,Vector3(length,.16,.27),axes,moulding)
		arch.block(st,at+n*.13+Vector3.UP*(HEIGHT-.06),Vector3(length,.22,.34),axes,moulding)
		if middle.distance_squared_to(frontage)<.4:
			var spread := length*.5
			arch.block(st,at-n*2.1+Vector3.UP*9.19,Vector3(length,2.03,4.38),axes,brick,true)
			for bay in range(-3,4):
				var p := at+axes.x*bay*spread*.276
				arched_window(g,st,p+n*.13+Vector3.UP*3.96,axes,2.0,3.42,moulding)
				if bay!=0:
					for sign in [-1,1]:
						arch.window(st,p+axes.x*sign*.58+n*.067+Vector3.UP*1.91,.56,1.83,axes,moulding)
			for end in [-1,1]:
				var pier: Vector3 = at+axes.x*end*spread*.82
				arch.block(st,pier-n*.39+Vector3.UP*10.38,Vector3(4.0,.86,1.10),axes,brick)
				arch.block(st,pier-n*.30+Vector3.UP*10.98,Vector3(2.45,.45,.84),axes,moulding)
				for i0 in 12:
					var a0 := i0*TAU/12
					var b0 := (i0+1)*TAU/12
					var p := pier+n*.194+Vector3.UP*9.12
					g.triangle(st,p,p+axes*Vector3(cos(b0),sin(b0),0)*.60,p+axes*Vector3(cos(a0),sin(a0),0)*.60,GLASS)
			arch.block(st,at+n*.76+Vector3.UP*3.20,Vector3(3.6,.24,1.62),axes,moulding)
			arch.plane(st,at+n*.07+Vector3.UP*1.52,2.14,2.84,axes,Color("443e33"))
			arch.stairs(st,at-n*.75,axes,3.7)
		elif length>=3.5:
			var bays := clampi(roundi(length/3.55),1,12)
			for bay in bays:
				var p: Vector3 = g.point(a.lerp(b,(bay+.5)/bays),0)+n*.06
				arch.window(st,p+Vector3.UP*1.88,.92,1.9,axes,moulding)
				arched_window(g,st,p+Vector3.UP*4.40,axes,1.13,2.27,moulding)
			for bay in range(bays+1):
				var p: Vector3 = g.point(a.lerp(b,float(bay)/bays),HEIGHT+.19)+n*.06
				arch.block(st,p,Vector3(.42,.43,.52),axes,moulding)

static func arched_window(g: RefCounted,st: SurfaceTool,at: Vector3,basis: Basis,width: float,height: float,trim: Color) -> void:
	var arch = g.place_architecture
	var r := width*.5
	var shoulder := height-r
	arch.plane(st,at+Vector3.UP*shoulder*.5,width,shoulder,basis,GLASS)
	arch.plane(st,at+basis.z*.02+Vector3.UP*shoulder*.52,.049,shoulder,basis,trim)
	var center := at+Vector3.UP*shoulder
	for i in 10:
		var a := PI*i/10.0
		var b := PI*(i+1)/10.0
		var u := basis*Vector3(cos(a),sin(a),0)
		var v := basis*Vector3(cos(b),sin(b),0)
		g.triangle(st,center,center+v*r,center+u*r,GLASS)
		g.quad(st,center+u*r,center+v*r,center+v*(r+.14),center+u*(r+.14),trim)

static func museum(g: RefCounted,st: SurfaceTool,ring: PackedVector2Array) -> void:
	var frontage := Vector2(-727.64,-933.85)
	var arch = g.place_architecture
	if Geometry2D.is_polygon_clockwise(ring): ring.reverse()
	g.floor_polygon(st,ring,MUSEUM_HEIGHT,Color("74807a"))
	g.footprint_collision(st,ring,MUSEUM_HEIGHT)
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i+1)%ring.size()]
		var center := a.lerp(b,.5)
		var tangent := (b-a).normalized()
		var n := Vector3(tangent.y,0,-tangent.x)
		var basis := Basis(Vector3.UP.cross(n),Vector3.UP,n)
		var at: Vector3 = g.point(center,0)
		var length := a.distance_to(b)
		g.quad(st,g.point(a,0),g.point(b,0),g.point(b,MUSEUM_HEIGHT),g.point(a,MUSEUM_HEIGHT),STONE)
		arch.block(st,at+n*.10+Vector3.UP*.79,Vector3(length+.11,1.58,.26),basis,BASE)
		arch.block(st,at+n*.10+Vector3.UP*(MUSEUM_HEIGHT+.04),Vector3(length+.42,.40,.64),basis,STONE.lightened(.07))
		if center.distance_squared_to(frontage)<2.0:
			museum_entrance(g,st,at,basis,length)
		else:
			var bays := clampi(floori(length/4.15),3,13)
			for row in 3:
				for bay in bays:
					arch.window(st,g.point(a.lerp(b,(bay+.5)/bays),2.42+row*2.94)+n*.055,2.57,1.65,basis,STONE)

static func museum_entrance(g: RefCounted,st: SurfaceTool,at: Vector3,basis: Basis,width: float) -> void:
	var arch = g.place_architecture
	var n := basis.z
	var x := basis.x
	var span := width*.64
	var entry := at-x*width*.12
	arch.plane(st,entry+n*.09+Vector3.UP*3.20,span,4.95,basis,GLASS)
	for i in 13:
		var post := entry+x*(float(i)/12-.5)*span
		arch.plane(st,post+n*.105+Vector3.UP*3.20,.052,4.95,basis,STONE)
	for y in [1.5,3.1,4.45,5.67]:
		arch.plane(st,entry+n*.116+Vector3.UP*y,span,.06,basis,STONE)
	arch.block(st,entry+n*1.11+Vector3.UP*5.56,Vector3(span+.35,.44,2.41),basis,STONE,true)
	for side in [-1,1]:
		arch.block(st,entry+x*side*span*.46+n*2.06+Vector3.UP*3.08,Vector3(.63,4.78,.58),basis,STONE,true)
	for step in 5:
		var h := (step+1)*.18
		arch.block(st,entry+n*(3.49-step*.38)+Vector3.UP*h*.5,Vector3(span*.94,h,.40),basis,BASE.lightened(.25),true)
	var frieze := entry+n*.065+Vector3.UP*7.67
	arch.plane(st,frieze,span,2.55,basis,Color("aaada2"))
	for row in 4:
		for column in 24:
			var p := frieze+n*.011+x*((column+.5)/24-.5)*span+Vector3.UP*((row+.5)/4-.5)*2.55
			g.quad(st,p-x*.24,p+Vector3.UP*.22,p+x*.24,p-Vector3.UP*.22,STONE)
	var medallion := at+x*width*.35+n*.13+Vector3.UP*7.70
	for i in 16:
		var a := i*TAU/16
		var b := a+TAU/16
		g.triangle(st,medallion,medallion+x*cos(b)*.66+Vector3.UP*sin(b)*.66,medallion+x*cos(a)*.66+Vector3.UP*sin(a)*.66,BASE)

static func al_ferghani(parent: Node3D,g: RefCounted,raw: Array) -> void:
	if raw.size()<3: return
	var boundary: PackedVector2Array = g.outline(raw)
	var site: Vector2 = g.center_of(boundary)
	var st: SurfaceTool = g.sector(site)
	var at: Vector3 = g.point(site,0)
	var front := Vector3(-.72,0,.69).normalized()
	var axes := Basis(Vector3.UP.cross(front),Vector3.UP,front)
	var arch = g.place_architecture
	var plaza := PackedVector2Array()
	for corner in [Vector3(-8.7,0,-6.5),Vector3(8.7,0,-6.5),Vector3(8.7,0,18.5),Vector3(-8.7,0,18.5)]:
		var pos: Vector3 = at+axes*corner
		plaza.append(Vector2(pos.x,pos.z))
	g.ground_plan.exclude_trees(plaza)
	var along := Vector2(front.x,front.z)
	g.strip(st,site+along*5,site+along*18.5,4.85,.014,Color("c7beaa"))
	arch.block(st,at+Vector3.UP*.53,Vector3(11.9,1.06,10.5),axes,BASE,true)
	arch.block(st,at+Vector3.UP*1.12,Vector3(12.4,.21,10.9),axes,STONE,true)
	for i in 7:
		var height := (i+1)*.16
		arch.block(st,at+axes*Vector3(0,height*.5,8.15-.44*i),Vector3(9.4,height,.47),axes,BASE.lightened(.10),true)
	for i in 6:
		var angle := lerpf(-PI*.52,PI*.52,float(i)/5.0)
		var foot := at+axes*Vector3(sin(angle)*5.25,1.22,-cos(angle)*4.4)
		arch.block(st,foot+Vector3.UP*.24,Vector3(.89,.48,.88),axes,STONE,true)
		taper(g,st,foot+Vector3.UP*.45,foot+Vector3.UP*7.05,.30,.225,STONE)
		arch.block(st,foot+Vector3.UP*6.98,Vector3(.76,.32,.77),axes,STONE)
	for i in 20:
		var a := lerpf(-PI*.55,PI*.55,float(i)/20)
		var b := lerpf(-PI*.55,PI*.55,float(i+1)/20)
		var p := at+axes*Vector3(sin(a)*5.27,8.37,-cos(a)*4.44)
		var q := at+axes*Vector3(sin(b)*5.27,8.37,-cos(b)*4.44)
		var direction := (q-p).normalized()
		var rail := Basis(direction,Vector3.UP,direction.cross(Vector3.UP))
		arch.block(st,p.lerp(q,.5),Vector3(p.distance_to(q)+.065,.52,1.22),rail,STONE)
		arch.block(st,p.lerp(q,.5)+Vector3.UP*.34,Vector3(p.distance_to(q)+.10,.18,1.45),rail,STONE)
	arch.block(st,at+Vector3.UP*1.53,Vector3(2.70,.66,2.25),axes,BASE,true)
	var waist := at+Vector3.UP*3.62
	taper(g,st,at+Vector3.UP*1.86,waist,.67,.48,BRONZE)
	taper(g,st,waist,at+Vector3.UP*4.59,.48,.63,BRONZE)
	taper(g,st,at+Vector3.UP*4.55,at+Vector3.UP*5.28,.26,.20,BRONZE.lightened(.12))
	for side in [-1,1]:
		taper(g,st,at+axes*Vector3(side*.52,4.32,0),at+axes*Vector3(side*.88,3.81,.56),.22,.15,BRONZE)
		taper(g,st,at+axes*Vector3(side*.88,3.81,.56),at+axes*Vector3(side*.93,3.88,.86),.15,.11,BRONZE)
	arch.block(st,at+axes*Vector3(0,3.88,.77),Vector3(1.98,.12,.68),axes,Color("ad8f65"))
	parent.set_meta("al_ferghani_monument",site)

static func taper(g: RefCounted,st: SurfaceTool,from: Vector3,to: Vector3,base: float,tip: float,color: Color) -> void:
	var axis := (to-from).normalized()
	var reference := Vector3.RIGHT if absf(axis.dot(Vector3.FORWARD))>.95 else Vector3.FORWARD
	var x := axis.cross(reference).normalized()
	var z := axis.cross(x)
	for i in 12:
		var a := i*TAU/12
		var b := (i+1)*TAU/12
		var u := x*cos(a)+z*sin(a)
		var v := x*cos(b)+z*sin(b)
		g.quad(st,from+v*base,from+u*base,to+u*tip,to+v*tip,color)
		g.triangle(st,to+v*tip,to+u*tip,to,color)
