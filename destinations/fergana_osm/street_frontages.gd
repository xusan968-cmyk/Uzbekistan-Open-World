extends RefCounted

const CINEMA := Vector2(-506.44,-784.57)
const CINEMA_FRONT := Vector2(.72264,.69123)
const PUPPET := Vector2(-1057.78,-640.45)
const PUPPET_FRONT := Vector2(-.744,-.668)
const DRAMA := Vector2(2188.53,1134.95)
const DRAMA_FRONT := Vector2(-.994,-.112)
const SCHOOL := Vector2(568.11,-109.51)
const SCHOOL_FRONT := Vector2(-.857,-.515)
const SCHOOL_STREET := 398007719
const CUT_STONE := Color("aeaaa0")
const WALK := Color("a5a19b")
const RED_PAVERS := Color("a5796d")
const CONCRETE := Color("b7b4aa")
const SCHOOL_APRON := Color("a4a49b")

static func paved_area(origin: Vector2,direction: Vector2,width: float,from: float,to: float) -> PackedVector2Array:
	var side := direction.orthogonal()
	var half := width*.5
	return PackedVector2Array([
		origin+direction*from-side*half,origin+direction*to-side*half,
		origin+direction*to+side*half,origin+direction*from+side*half])

static func prepare(g: RefCounted,map: Dictionary) -> void:
	var models: Dictionary = map.get("civic_models",{})
	if models.has("163590775"):
		g.ground_plan.exclude_trees(paved_area(CINEMA,CINEMA_FRONT,45.0,0.0,24.0))
	if has_site(models,"FerganaPuppetTheatre"):
		g.ground_plan.exclude_trees(paved_area(PUPPET,PUPPET_FRONT,12.2,.1,12.8))
	if has_site(models,"RussianDramaTheatre"):
		g.ground_plan.exclude_trees(paved_area(DRAMA,DRAMA_FRONT,30.5,0.0,15.0))
	g.ground_plan.exclude_trees(paved_area(SCHOOL,SCHOOL_FRONT,8.3,-9.0,17.5))

static func build(g: RefCounted,map: Dictionary) -> void:
	school(g,map)
	var models: Dictionary = map.get("civic_models",{})
	if models.has("163590775"): cinema(g)
	if has_site(models,"FerganaPuppetTheatre"): pavers(g,PUPPET,PUPPET_FRONT,12.2,.05,12.6,Color("a8796c"),.74)
	if not has_site(models,"RussianDramaTheatre"): return
	pavers(g,DRAMA,DRAMA_FRONT,28.8,.1,7.9,CONCRETE,1.22)
	var outside := paved_area(DRAMA,DRAMA_FRONT,32.4,7.9,15.0)
	g.floor_polygon(g.sector(DRAMA),outside,-.022,Color("696968"),true)

static func has_site(models: Dictionary,node: String) -> bool:
	return models.values().any(func(site): return site.node==node)

static func pavers(g: RefCounted,origin: Vector2,direction: Vector2,width: float,from: float,to: float,color: Color,spacing: float) -> void:
	var surface: SurfaceTool = g.sector(origin)
	var side := direction.orthogonal()
	var half := width*.5
	g.floor_polygon(surface,paved_area(origin,direction,width,from,to),-.009,color,true)
	var seam := color.darkened(.14)
	for i in range(1,floori(width/spacing)):
		var shift := -half+float(i)*spacing
		var edge := origin+side*shift
		g.strip(surface,edge+direction*from,edge+direction*to,.011,-.007,seam,true)
	for row in range(1,floori((to-from)/spacing)):
		var middle := origin+direction*(from+float(row)*spacing)
		g.strip(surface,middle-side*half,middle+side*half,.011,-.007,seam,true)

static func cinema(g: RefCounted) -> void:
	var side := CINEMA_FRONT.orthogonal()
	var axes := Basis(Vector3(side.x,0,side.y),Vector3.UP,Vector3(-CINEMA_FRONT.x,0,-CINEMA_FRONT.y))
	var st: SurfaceTool = g.sector(CINEMA)
	pavers(g,CINEMA,CINEMA_FRONT,45.0,.20,23.7,WALK,.94)
	for depth in [5.9,11.2,19.9]:
		var mid: Vector2 = CINEMA+CINEMA_FRONT*depth
		g.strip(st,mid-side*22.5,mid+side*22.5,.24,-.005,RED_PAVERS,true)
	for sign in [-1,1]:
		var planter: Vector2 = CINEMA+side*(12.8*sign)+CINEMA_FRONT*14.50
		g.place_architecture.block(st,g.point(planter,.026),Vector3(11.2,.19,2.55),axes,CUT_STONE)
		g.place_architecture.block(st,g.point(planter,.17),Vector3(10.9,.13,2.22),axes,Color("6f8356"))
		for i in 7:
			var lead: Vector2 = planter+side*((i-3)*1.47)
			g.place_architecture.block(st,g.point(lead,.37),Vector3(1.12,.30,1.37),axes,Color("58714d"))
		var bench: Vector2 = planter+CINEMA_FRONT*2.03
		for x in [-.78,.78]:
			g.place_architecture.block(st,g.point(bench+side*x,.25),Vector3(.14,.50,.62),axes,Color("4e5856"))
		g.place_architecture.block(st,g.point(bench,.49),Vector3(2.08,.11,.60),axes,Color("8b6545"))
		g.place_architecture.block(st,g.point(bench-CINEMA_FRONT*.28,.76),Vector3(2.08,.28,.09),axes,Color("927055"))

static func school(g: RefCounted,map: Dictionary) -> void:
	pavers(g,SCHOOL,SCHOOL_FRONT,7.6,-8.2,17.1,SCHOOL_APRON,.88)
	for road in map.roads:
		if int(road[0])!=SCHOOL_STREET: continue
		for i in range(1,road[5].size()):
			var a := Vector2(road[5][i-1][1],road[5][i-1][2])
			var b := Vector2(road[5][i][1],road[5][i][2])
			if a.distance_to(b)<.05 or a.lerp(b,.5).distance_to(SCHOOL)>106.0: continue
			var side := (b-a).normalized().orthogonal()
			for sign in [-1,1]:
				var offset: Vector2 = side*sign*(float(road[3])*.5+1.18)
				var pavement := a.lerp(b,.5)+offset
				var st: SurfaceTool = g.sector(pavement)
				g.strip(st,a+offset,b+offset,1.18,-.012,CONCRETE,true)
				var curb: Vector2 = side*sign*(float(road[3])*.5+.105)
				g.strip(st,a+curb,b+curb,.077,-.004,Color("b4b0a4"),true)
		break

static func residential_gate(g: RefCounted,detail: SurfaceTool,door: Vector3,width: float,axes: Basis,iron: Color,street: String) -> void:
	var at := door-Vector3.UP*.16
	var masonry := Color("ad8a71") if street=="oqariq" else Color("c6b7a2")
	g.solid_box(detail,at+Vector3.UP*.09,Vector3(width+.53,2.30,.19),axes,masonry)
	g.solid_box(detail,at+axes.z*.13,Vector3(width,2.15,.14),axes,iron)
	for side in [-1,1]:
		var leaf: Vector3 = at+axes.x*side*width*.247+axes.z*.206
		g.solid_box(detail,leaf+Vector3.UP*.35,Vector3(width*.411,1.05,.047),axes,iron.lightened(.105))
		g.solid_box(detail,leaf-Vector3.UP*.55,Vector3(width*.411,.62,.048),axes,iron.darkened(.088))
		var pier: Vector3 = at+axes.x*side*(width*.5+.14)
		g.solid_box(detail,pier,Vector3(.24,2.37,.28),axes,masonry.darkened(.075))
		g.solid_box(detail,pier+Vector3.UP*1.18,Vector3(.36,.16,.36),axes,masonry.lightened(.17))
	g.solid_box(detail,at+axes.z*.247,Vector3(.049,2.16,.038),axes,iron.darkened(.34))
	g.solid_box(detail,at+axes.z*.27-Vector3.UP*.12,Vector3(.34,.071,.084),axes,Color("514d45"))
