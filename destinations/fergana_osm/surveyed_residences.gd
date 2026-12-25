extends RefCounted

const NAVOI_BLOCKS := [163590365,163590473]
const YUKSALISH_104 := 163579755

static func build(g: RefCounted,st: SurfaceTool,source: PackedVector2Array,id: int) -> bool:
	if id not in NAVOI_BLOCKS and id!=YUKSALISH_104: return false
	var tall := id in NAVOI_BLOCKS
	var ring := source.duplicate()
	if Geometry2D.is_polygon_clockwise(ring): ring.reverse()
	var arch = g.place_architecture
	var height := 37.6 if tall else 10.15
	var plaster := Color("e0d4b8") if tall else Color("e6e3db")
	var trim := Color("ccbc98") if tall else Color("8c8370")
	var roof := Color("837b6c") if tall else Color("9b5043")
	g.footprint_collision(st,ring,height)
	g.floor_polygon(st,ring,height,roof)
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i+1)%ring.size()]
		var direction := (b-a).normalized()
		var normal := Vector3(direction.y,0,-direction.x)
		var axes := Basis(Vector3.UP.cross(normal),Vector3.UP,normal)
		var width := a.distance_to(b)
		var middle: Vector3 = g.point(a.lerp(b,.5),0)
		var street := normal.x>.60 if tall else normal.x<-.50
		g.quad(st,g.point(a,0),g.point(b,0),g.point(b,height),g.point(a,height),plaster)
		arch.block(st,middle+normal*.065+Vector3.UP*.31,Vector3(width,.62,.21),axes,trim.darkened(.22))
		arch.block(st,middle+normal*.13+Vector3.UP*(height-.08),Vector3(width+.18,.45,.68),axes,trim)
		if width<3.0: continue
		if tall:
			navoi_wall(g,st,a,b,axes,width,street,height,plaster,trim)
		else:
			yuksalish_wall(g,st,a,b,axes,width,street,trim)
	if not tall:
		var collision: PackedVector3Array = g.faces[st]
		var split := Vector2(87.54,-264.43)
		var front := PackedVector2Array([source[0],source[1],split,source[4],source[5]])
		var east_wing := PackedVector2Array([split,source[2],source[3],source[4]])
		for wing in [front,east_wing]:
			if Geometry2D.is_polygon_clockwise(wing): wing.reverse()
			preload("res://destinations/fergana_osm/home_roof.gd").build(g,st,wing,height,roof,plaster,collision)
		g.faces[st] = collision
	return true

static func navoi_wall(g: RefCounted,st: SurfaceTool,a: Vector2,b: Vector2,axes: Basis,width: float,street: bool,height: float,plaster: Color,trim: Color) -> void:
	var arch = g.place_architecture
	var n := axes.z
	var bays := maxi(1,roundi(width/4.2))
	var detail: SurfaceTool = arch.details(st)
	var at: Vector3 = g.point(a.lerp(b,.5),6.65)
	arch.block(st,at+n*.22,Vector3(width+.08,.50,.65),axes,trim)
	for bay in bays:
		var p: Vector3 = g.point(a.lerp(b,(bay+.5)/bays),0)
		if street:
			var panel: Color = trim.lightened(.14) if bay%4 in [1,2] else plaster.lightened(.06)
			arch.block(st,p+n*.07+Vector3.UP*21.7,Vector3(width/bays*.83,29.5,.19),axes,panel)
			preload("res://destinations/fergana_osm/city_landmarks.gd").arched_window(g,st,p+n*.18+Vector3.UP*.51,axes,minf(2.8,width/bays*.70),5.2,trim)
			arch.window(st,p+n*.235+Vector3.UP*1.29,1.68,2.31,axes,plaster.darkened(.20))
		var first := 7.95
		for floor_index in 10:
			var row := p+n*.19+Vector3.UP*(first+floor_index*3.03)
			arch.window(st,row,minf(1.76,width/bays*.62),1.49,axes,trim.lightened(.24))
			if street and bay%3!=1:
				arch.block(detail,row+Vector3.DOWN*.89+n*.51,Vector3(2.47,.19,1.22),axes,plaster)
				arch.block(detail,row+Vector3.DOWN*.39+n*1.12,Vector3(2.47,.87,.075),axes,trim)
			elif street and bay%4==1:
				arch.plane(st,row+n*.021+Vector3.DOWN*1.13,1.53,.65,axes,Color("a77c70"))
		if street and bay%4==2:
			arch.block(st,p+n*.11+Vector3.UP*(height+.38),Vector3(width/bays+.08,.85,.55),axes,plaster)

static func yuksalish_wall(g: RefCounted,st: SurfaceTool,a: Vector2,b: Vector2,axes: Basis,width: float,street: bool,trim: Color) -> void:
	var arch = g.place_architecture
	var n := axes.z
	var detail: SurfaceTool = arch.details(st)
	var bays := maxi(1,roundi(width/3.77))
	if street and width>=22:
		var toward := Vector2(n.x,n.z)
		g.strip(st,a+toward*2.7,b+toward*2.7,2.75,-.025,Color("a6a29a"),true)
	for bay in bays:
		var p: Vector3 = g.point(a.lerp(b,(bay+.5)/bays),0)
		if street and width>=22 and bay%4==1:
			var eave := p+n*.16+Vector3.UP*9.96
			var peak := eave+Vector3.UP*1.25
			var half := axes.x*1.67
			g.triangle(st,eave+half,eave-half,peak,trim.lightened(.33))
			g.triangle(st,peak,eave-half,peak-n*1.37,Color("a54e42"))
			g.triangle(st,eave+half,peak,peak-n*1.37,Color("a54e42"))
		for level in 3:
			var row := p+n*.075+Vector3.UP*(1.03+level*3.06)
			preload("res://destinations/fergana_osm/city_landmarks.gd").arched_window(g,st,row,axes,1.46,1.74,trim)
			if street and bay%4==1 and level>0:
				arch.block(detail,row+n*.60+Vector3.DOWN*.10,Vector3(2.06,.18,1.2),axes,trim)
				arch.block(detail,row+n*1.15+Vector3.UP*.36,Vector3(2.05,.80,.075),axes,Color("596869"))
