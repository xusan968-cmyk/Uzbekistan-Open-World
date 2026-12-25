extends RefCounted

const Trees = preload("res://destinations/fergana_osm/center_trees.gd")
const Facades = preload("res://destinations/fergana_osm/center_facades.gd")
const Frontages = preload("res://destinations/fergana_osm/street_frontages.gd")

# The long edges follow the mapped footways beside the surveyed panoramas.
const PARK := [Vector2(-1147.88,-601.09),Vector2(-1023.46,-488.22),Vector2(-988.36,-455.98),Vector2(-918.1,-391.5)]
const UNIVERSITY := [Vector2(-1163.08,-578.05),Vector2(-1083.14,-502.41),Vector2(-1044.17,-465.96),Vector2(-1017.71,-441.58)]
const UNIVERSITY_STREET := [Vector2(-1342.4,-701.74),Vector2(-1307.82,-738.47),Vector2(-1260.56,-788.37),Vector2(-1241.87,-808.05)]
const BAZAAR := [Vector2(-409,-812.2),Vector2(-376.18,-802.12),Vector2(-322.7,-783.72),Vector2(-288.3,-771.89),Vector2(-254.20,-753.61),Vector2(-242.02,-742.82)]
const BOBUR := [Vector2(-1961.87,-1044.03),Vector2(-1896.67,-982.74),Vector2(-1766.17,-856.74),Vector2(-1714.6,-808.77)]
const PROMENADE := [Vector2(-859.39,-449.1),Vector2(-809.4,-503.57),Vector2(-789.25,-526.41)]
const BOBUR_DRIVE := [Vector2(-1806.65,-894.0),Vector2(-1810.4,-884.0),Vector2(-1812.1,-868.25)]
const BOBUR_GATE := Vector2(-1937.0,-1000.77)
const PARK_SHOP := Vector2(-1078.15,-548.73)
const PARK_SHOP_FACE := Vector2(-.68,.73)
const BOULEVARD_ROADS := [27278047,778686912]
const BOULEVARD_SECTION := Rect2(-1179,-618,260,245)
const WALK := Color("b0aba0")
const BORDER := Color("a1786e")
const SOIL := Color("8b816d")
const CURB := Color("e6dfcc")
const ASPHALT := Color("64635a")
const IRON := Color("45484a")
const BRICK := Color("a26750")
const STONE := Color("979083")

var planted := 0
var rail_spans := 0

func build(parent: Node3D,g: RefCounted) -> void:
	var park_walk := path(PARK)
	var campus_walk := path(UNIVERSITY)
	var stalls_walk := path(BAZAAR)
	var promenade := path(PROMENADE)
	var bobur := path(BOBUR)
	var shops := path(UNIVERSITY_STREET)
	paved_walk(g,park_walk,4.1,WALK,BORDER)
	paved_walk(g,campus_walk,3.45,WALK,BORDER)
	paved_walk(g,stalls_walk,3.4,WALK,BORDER.darkened(.06))
	paved_walk(g,promenade,6.3,Color("a6a397"),Color("b8ac91"),.027)
	paved_walk(g,offset(shops,-12.5),3.5,WALK,STONE)
	strip_along(g,offset(shops,-7.6),6.2,.012,ASPHALT)
	strip_along(g,offset(stalls_walk,6.9),8.9,.013,ASPHALT.lightened(.03))
	strip_along(g,offset(park_walk,3.68),1.28,-.023,SOIL)
	strip_along(g,offset(stalls_walk,-3.38),1.16,-.023,Color("7f8a60"))
	var kiosk_access := Frontages.paved_area(PARK_SHOP,PARK_SHOP_FACE.normalized(),10.4,.5,10.8)
	rail_along(g,offset(park_walk,2.4),BRICK,kiosk_access)
	rail_along(g,offset(stalls_walk,-1.82),STONE)
	g.floor_polygon(g.sector(PARK_SHOP),kiosk_access,.011,WALK,true)
	g.ground_plan.exclude_trees(kiosk_access)
	boulevard(g)
	park_kiosk(parent,g)
	park_interior(g)
	bobur_courtyards(g)
	plant_row(g,park_walk,4.55,8.8,107,[Trees.PLANE,Trees.PLANE,Trees.PINE])
	plant_row(g,park_walk,10.8,11.8,101,[Trees.PINE,Trees.PLANE,Trees.POPLAR,Trees.PLANE])
	plant_row(g,campus_walk,-3.3,9.4,113,[Trees.PLANE,Trees.PLANE,Trees.POPLAR])
	plant_row(g,stalls_walk,-2.82,10.7,48,[Trees.PLANE,Trees.POPLAR,Trees.PLANE])
	plant_row(g,shops,-7.9,15.1,34,[Trees.PLANE,Trees.POPLAR,Trees.PLANE])
	plant_row(g,bobur,7.85,11.2,67,[Trees.PLANE,Trees.PINE,Trees.PLANE,Trees.POPLAR])
	plant_row(g,bobur,-8.10,12.2,59,[Trees.PLANE,Trees.PLANE,Trees.POPLAR])
	plant_row(g,promenade,6.3,8.3,23,[Trees.PLANE,Trees.PINE,Trees.PLANE])
	parent.set_meta("center_survey_trees",planted)
	parent.set_meta("center_survey_rail_spans",rail_spans)

func path(points: Array) -> PackedVector2Array:
	return PackedVector2Array(points)

# Averaging the side normals keeps the walks and fences joined on shallow bends.
func offset(points: PackedVector2Array,distance: float) -> PackedVector2Array:
	var output := PackedVector2Array()
	for i in points.size():
		var before := (points[i]-points[maxi(i-1,0)]).normalized()
		var after := (points[mini(i+1,points.size()-1)]-points[i]).normalized()
		var along := (before+after).normalized()
		output.append(points[i]+Vector2(along.y,-along.x)*distance)
	return output

func strip_along(g: RefCounted,points: PackedVector2Array,width: float,y: float,color: Color) -> void:
	for i in range(1,points.size()):
		var a := points[i-1]
		var b := points[i]
		var count := maxi(1,ceili(a.distance_to(b)/56.0))
		for j in count:
			var start := a.lerp(b,float(j)/count)
			var stop := a.lerp(b,float(j+1)/count)
			var st: SurfaceTool = g.sector((start+stop)*.5)
			g.strip(st,start,stop,width*.5,y,color,true)
		if i<points.size()-1: g.cap(g.sector(b),b,width*.49,y-.001,color,true)

func paved_walk(g: RefCounted,points: PackedVector2Array,width: float,color: Color,trim: Color,y: float=-.007) -> void:
	strip_along(g,points,width,y,color)
	for side in [-1,1]:
		var border := offset(points,side*(width*.5-.30))
		strip_along(g,border,.36,y+.002,trim)
		strip_along(g,offset(points,side*width*.5),.10,y+.003,CURB)

func plant_row(g: RefCounted,line: PackedVector2Array,side: float,interval: float,seed: int,kinds: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var trees := offset(line,side)
	var distance := interval*.56
	var index := 0
	for i in range(1,trees.size()):
		var a := trees[i-1]
		var b := trees[i]
		var length := a.distance_to(b)
		while distance<length:
			var at := a.lerp(b,distance/length)
			var scale := rng.randf_range(.72,1.21)
			var kind: int = kinds[index%kinds.size()]
			plant(g,at,scale,kind,rng.randf_range(0,TAU))
			distance += interval+rng.randf_range(-1.15,1.15)
			index += 1
		distance -= length

func plant(g: RefCounted,at: Vector2,scale: float,kind: int,angle: float) -> void:
	if not g.ground_plan.tree_space(at,true): return
	var patch := Rect2(at-Vector2.ONE*1.05,Vector2.ONE*2.10)
	g.ground_plan.exclude_trees(rectangle(patch))
	g.add_tree(at,scale,kind,angle)
	planted += 1

func rail_along(g: RefCounted,line: PackedVector2Array,posts: Color,opening := PackedVector2Array()) -> void:
	for i in range(1,line.size()):
		for piece: PackedVector2Array in g.ground_plan.clear_street_crossings(line[i-1],line[i]):
			if opening.is_empty():
				rail(g,piece[0],piece[-1],posts)
			else:
				for segment in Geometry2D.clip_polyline_with_polygon(piece,opening):
					rail(g,segment[0],segment[-1],posts)

func rail(g: RefCounted,a: Vector2,b: Vector2,posts: Color) -> void:
	var length := a.distance_to(b)
	if length<1.35: return
	var count := maxi(1,roundi(length/5.1))
	var along := (b-a)/length
	var axes := Facades.front_basis(Vector2(along.y,-along.x))
	var arch = g.place_architecture
	for i in count:
		var start := a.lerp(b,float(i)/count)
		var finish := a.lerp(b,float(i+1)/count)
		var middle := (start+finish)*.5
		var size := start.distance_to(finish)
		var st: SurfaceTool = g.sector(middle)
		var center: Vector3 = g.point(middle,0)
		arch.block(st,center+Vector3.UP*.075,Vector3(size,.15,.23),axes,posts.darkened(.12))
		for height in [.25,.88]:
			arch.block(st,center+Vector3.UP*height,Vector3(size,.036,.042),axes,IRON)
		var bars := maxi(1,floori(size/.31))
		for j in range(1,bars):
			var bar := start.lerp(finish,float(j)/bars)
			arch.block(st,g.point(bar,.565),Vector3(.036,.61,.039),axes,IRON)
		# One collider for the metal panel. The gaps at roads and footways stay open.
		var collision: PackedVector3Array = g.faces.get(st,PackedVector3Array())
		var vertices := PackedVector3Array([g.point(start,.10),g.point(finish,.10),g.point(finish,.95),
			g.point(start,.10),g.point(finish,.95),g.point(start,.95)])
		collision.append_array(vertices)
		g.faces[st] = collision
		rail_pier(g,st,start,axes,posts)
		if i==count-1: rail_pier(g,st,finish,axes,posts)
		rail_spans += 1

func rail_pier(g: RefCounted,st: SurfaceTool,at: Vector2,axes: Basis,tint: Color) -> void:
	g.place_architecture.block(st,g.point(at,.52),Vector3(.36,1.04,.39),axes,tint,true)
	g.place_architecture.block(st,g.point(at,1.055),Vector3(.43,.11,.45),axes,tint.lightened(.15))
	if tint==BRICK:
		for course in range(1,6):
			g.place_architecture.block(st,g.point(at,course*.16),Vector3(.366,.015,.396),axes,tint.darkened(.17))

func park_kiosk(parent: Node3D,g: RefCounted) -> void:
	var at: Vector3 = g.point(PARK_SHOP,0)
	var axes := Facades.front_basis(PARK_SHOP_FACE.normalized())
	var st: SurfaceTool = g.sector(PARK_SHOP)
	var arch = g.place_architecture
	var pad := PackedVector2Array()
	for corner in [Vector2(-5.05,-3.16),Vector2(5.05,-3.16),Vector2(5.05,3.42),Vector2(-5.05,3.42)]:
		var pos := at+axes*Vector3(corner.x,0,corner.y)
		pad.append(Vector2(pos.x,pos.z))
	g.ground_plan.exclude_trees(pad)
	g.floor_polygon(st,pad,.009,BORDER,true)
	arch.block(st,at+Vector3.UP*1.47,Vector3(8.2,2.94,4.35),axes,Color("454b4b"),true)
	arch.block(st,at+Vector3.UP*3.11,Vector3(8.70,.46,4.75),axes,Color("454c51"))
	for bay in 5:
		var x := (bay-2)*1.57
		var tint := Color("435c61") if bay==2 else Color("a1b8b6")
		arch.plane(st,at+axes*Vector3(x,1.42,2.195),1.32,2.32,axes,tint)
		if bay!=2:
			arch.plane(st,at+axes*Vector3(x,1.72,2.204),1.24,.16,axes,Color("799da0"))
	arch.block(st,at+axes*Vector3(0,3.08,2.41),Vector3(5.48,.57,.15),axes,Color("a4dadd"))
	var sign := Label3D.new()
	sign.name = "BulutchaKiosk"
	sign.text = "Bulutcha"
	sign.font_size = 72
	sign.outline_size = 0
	sign.pixel_size = .0076
	sign.modulate = Color("146692")
	sign.visibility_range_end = 112.0
	sign.double_sided = false
	sign.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sign.transform = Transform3D(axes,at+axes*Vector3(0,3.075,2.494))
	parent.add_child(sign)

func boulevard(g: RefCounted) -> void:
	var middle := path([Vector2(-1162.8,-598.8),Vector2(-1032.50,-477.67),Vector2(-1013.8,-453.6),Vector2(-933.6,-387.4)])
	for side in [-1,1]:
		strip_along(g,offset(middle,.14*side),.09,.046,Color("deddd1"))
	var poles := offset(path([Vector2(-1132.9,-587.61),Vector2(-1071.0,-530.5),
		Vector2(-1006.9,-471.05),Vector2(-948.2,-417.4)]),-.63)
	for at in poles:
		if g.ground_plan.is_road(at,.42): continue
		var st: SurfaceTool = g.sector(at)
		var base: Vector3 = g.point(at,0)
		var silver := Color("939a95")
		Trees.limb(g,st,base,base+Vector3.UP*6.1,.125,.086,silver)
		for direction: Vector3 in [Vector3(.67,0,-.74),Vector3(-.67,0,.74)]:
			var start := base+Vector3.UP*5.6
			for i in 5:
				var t := float(i+1)/5.0
				var tip := base+Vector3.UP*(5.6+2.42*t)+direction*(2.38*t*t)
				Trees.limb(g,st,start,tip,lerpf(.084,.038,t),lerpf(.080,.034,t),silver)
				start = tip
			g.solid_box(st,start+direction*.19,Vector3(.41,.10,.72),
				Facades.front_basis(Vector2(direction.x,direction.z)),Color("b4b8ac"))

func park_interior(g: RefCounted) -> void:
	var walk_face := Vector2(.72,.69)
	var paving := PackedVector2Array([Vector2(-809.3,-521.7),Vector2(-791.4,-538.2),
		Vector2(-774.4,-522.4),Vector2(-792.4,-506.0)])
	var st: SurfaceTool = g.sector(Vector2(-797.9,-520.6))
	g.floor_polygon(st,paving,.030,Color("aaa494"),true)
	g.ground_plan.exclude_trees(paving)
	for at in [Vector2(-832.9,-484.6),Vector2(-821.9,-496.1),Vector2(-816.2,-502.6)]:
		bench(g,g.sector(at),at,Facades.front_basis(walk_face))
	var edge := path([Vector2(-824.21,-495.82),Vector2(-813.02,-508.05),Vector2(-802.5,-519.65)])
	for i in range(1,edge.size()):
		var a := edge[i-1]
		var b := edge[i]
		var color := Color("a08942")
		var axes := Facades.front_basis(walk_face)
		var length := a.distance_to(b)
		var rail_surface: SurfaceTool = g.sector(a.lerp(b,.5))
		var arch = g.place_architecture
		arch.block(rail_surface,g.point(a.lerp(b,.5),.61),Vector3(length,.043,.041),axes,color)
		arch.block(rail_surface,g.point(a.lerp(b,.5),.17),Vector3(length,.034,.037),axes,color)
		var count := roundi(length/.31)
		for j in range(count):
			var at := a.lerp(b,float(j)/count)
			arch.block(rail_surface,g.point(at,.33),Vector3(.03,.65,.03),axes,color)

func bobur_courtyards(g: RefCounted) -> void:
	var road := path(BOBUR)
	strip_along(g,road,12.8,.034,Color("62645f"))
	for side in [-1,1]:
		var marking := offset(road,.13*side)
		for i in range(1,marking.size()):
			var a := marking[i-1]
			var b := marking[i]
			var along := (b-a).normalized()
			if a.distance_to(b)>18.0:
				strip_along(g,PackedVector2Array([a+along*6.4,b-along*6.4]),.087,.039,Color("d8d3bf"))
	var approach := path(BOBUR_DRIVE)
	strip_along(g,approach,6.05,.035,ASPHALT)
	var court := PackedVector2Array([Vector2(-1816.1,-870.6),Vector2(-1808.4,-877.4),
		Vector2(-1803.6,-873.14),Vector2(-1818.7,-855.5),Vector2(-1825.4,-861.7)])
	g.floor_polygon(g.sector(Vector2(-1814,-866.2)),court,.019,Color("74766d"),true)
	g.ground_plan.exclude_trees(court)
	var drive_guard := PackedVector2Array([Vector2(-1810,-897),Vector2(-1802,-894),Vector2(-1809,-866),Vector2(-1817,-869)])
	g.ground_plan.exclude_trees(drive_guard)
	rail(g,Vector2(-1820.8,-881.72),Vector2(-1814.3,-875.46),BRICK)
	rail(g,Vector2(-1806.49,-868.05),Vector2(-1799.6,-861.64),BRICK)
	var normal := Vector2(.685,-.728).normalized()
	var axes := Facades.front_basis(normal)
	var st: SurfaceTool = g.sector(BOBUR_GATE)
	var arch = g.place_architecture
	for side in [-1,1]:
		var end: Vector3 = g.point(BOBUR_GATE,1.04)+axes.x*side*5.97
		arch.block(st,end,Vector3(4.65,2.08,.24),axes,Color("c4c6bb"),true)
		arch.block(st,end+Vector3.UP*1.05,Vector3(4.71,.11,.31),axes,Color("95998e"))
		for leaf in [-1,1]:
			var at: Vector3 = g.point(BOBUR_GATE,1.04)+axes.x*(side*1.95+leaf*.84)+axes.z*.071
			arch.block(st,at,Vector3(1.67,2.08,.14),axes,Color("7e8e91"),true)
			for panel in [-1,1]:
				for row in [-1,1]:
					var inset: Vector3 = at+axes.x*panel*.36+Vector3.UP*row*.44+axes.z*.076
					arch.plane(st,inset,.63,.76,axes,Color("708488"))
					arch.plane(st,inset+axes.z*.015,.56,.67,axes,Color("88989a"))
	arch.block(st,g.point(BOBUR_GATE,1.05),Vector3(.52,2.10,.25),axes,Color("bbbeb4"),true)
	var apron := Frontages.paved_area(BOBUR_GATE,normal,17.0,.06,9.0)
	g.floor_polygon(st,apron,.027,Color("a19d90"),true)
	g.ground_plan.exclude_trees(apron)

func bench(g: RefCounted,st: SurfaceTool,at: Vector2,axes: Basis) -> void:
	if not g.ground_plan.tree_space(at,true): return
	var origin: Vector3 = g.point(at,0)
	var arch = g.place_architecture
	for side in [-1,1]:
		arch.block(st,origin+axes*Vector3(side*.72,.22,0),Vector3(.14,.44,.46),axes,Color("805a48"))
	arch.block(st,origin+Vector3.UP*.46,Vector3(1.84,.10,.48),axes,Color("af8152"))
	arch.block(st,origin+axes*Vector3(0,.75,-.22),Vector3(1.84,.26,.11),axes,Color("af8152"))

func rectangle(rect: Rect2) -> PackedVector2Array:
	return PackedVector2Array([rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y)])
