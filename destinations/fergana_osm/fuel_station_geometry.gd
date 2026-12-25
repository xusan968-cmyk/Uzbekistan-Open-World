extends RefCounted

const DECK := Color("858581")
const WHITE := Color("deded5")
const DEFAULT_BAND := Color("526d67")
const GLASS := Color("42585e")

static func build_sites(parent: Node3D,g: RefCounted,sites: Array) -> void:
	for site: Dictionary in sites: build_site(parent,g,site)
	parent.set_meta("mapped_fuel_stations",sites.size())

static func build_site(parent: Node3D,g: RefCounted,site: Dictionary) -> void:
	var road: Array = site.road
	var a := Vector2(road[0][0],road[0][1])
	var b := Vector2(road[1][0],road[1][1])
	var edge := Vector2(road[3][0],road[3][1])
	var anchor := Vector2(site.point[0],site.point[1])
	var roof: PackedVector2Array = g.outline(site.roof)
	var side := (b-a).normalized()
	var inward := (anchor-edge).normalized()
	if inward.length_squared()<.3: inward = side.orthogonal()
	if roof.size()>=3:
		anchor = g.center_of(roof)
		var best := 0.0
		for i in roof.size():
			var delta := roof[(i+1)%roof.size()]-roof[i]
			if delta.length_squared()>best:
				best = delta.length_squared()
				side = delta.normalized()
	else:
		var safe := float(road[2])*.5+7.5
		if anchor.distance_to(edge)<safe:
			anchor = edge+inward*safe
		var across := side.orthogonal()
		roof = PackedVector2Array([anchor-side*6-across*3.6,anchor+side*6-across*3.6,
			anchor+side*6+across*3.6,anchor-side*6+across*3.6])
	var depth_axis := Vector2(-side.y,side.x)
	if depth_axis.dot(inward)<0:
		depth_axis = -depth_axis
		side = -side
	var basis := Basis(Vector3(side.x,0,side.y),Vector3.UP,Vector3(depth_axis.x,0,depth_axis.y))
	var length := 0.0
	var depth := 0.0
	for point in roof:
		var relative := point-anchor
		length = maxf(length,absf(relative.dot(side))*2.0)
		depth = maxf(depth,absf(relative.dot(depth_axis))*2.0)
	length = maxf(length,4.0)
	depth = maxf(depth,3.0)
	var apron: PackedVector2Array = g.outline(site.area)
	if apron.size()<3:
		var x := side*(length*.5+3.0)
		var y := depth_axis*(depth*.5+2.2)
		apron = PackedVector2Array([anchor-x-y,anchor+x-y,anchor+x+y,anchor-x+y])
	g.ground_plan.exclude_trees(apron)
	var st: SurfaceTool = g.sector(anchor)
	g.floor_polygon(st,apron,-.012,DECK,true)
	if Geometry2D.is_polygon_clockwise(roof): roof.reverse()
	var band: Color = DEFAULT_BAND
	var title: String = site.title
	if "METAN" in title.to_upper() or "МЕТАН" in title.to_upper(): band = Color("647849")
	elif "OIL" in title.to_upper(): band = Color("375e7b")
	var canopy_height := 4.9
	g.floor_polygon(st,roof,canopy_height,Color("a9adab"))
	var soffit := Geometry2D.triangulate_polygon(roof)
	var underside := canopy_height-.46
	var faces: PackedVector3Array = g.faces.get(st,PackedVector3Array())
	for i in range(0,soffit.size(),3):
		var corner_a: Vector3 = g.point(roof[soffit[i]],underside)
		var corner_b: Vector3 = g.point(roof[soffit[i+1]],underside)
		var corner_c: Vector3 = g.point(roof[soffit[i+2]],underside)
		g.triangle(st,corner_a,corner_c,corner_b,Color("c5c7c4"))
		faces.append_array(PackedVector3Array([corner_a,corner_c,corner_b]))
	g.faces[st] = faces
	for i in roof.size():
		var x := roof[i]
		var z := roof[(i+1)%roof.size()]
		g.quad(st,g.point(x,canopy_height-.46),g.point(z,canopy_height-.46),g.point(z,canopy_height),g.point(x,canopy_height),band)
		var tangent := (z-x).normalized()
		var rim := Basis(Vector3(tangent.x,0,tangent.y),Vector3.UP,Vector3(-tangent.y,0,tangent.x))
		g.solid_box(st,g.point((x+z)*.5,canopy_height-.50),Vector3(x.distance_to(z),.081,.16),rim,WHITE)
	var arch = g.place_architecture
	var bays := clampi(roundi(length/7.0),1,4)
	for bay in bays:
		var center := anchor+side*((float(bay)+.5)/bays-.5)*length*.82
		arch.block(st,g.point(center,.13),Vector3(2.53,.26,1.0),basis,Color("c1bbaa"),true)
		for sign in [-1,1]:
			var support: Vector2 = center+side*float(sign)*1.06
			arch.block(st,g.point(support,underside*.5),Vector3(.29,underside,.33),basis,WHITE,true)
		var pump: Vector3 = g.point(center,.97)
		arch.block(st,pump,Vector3(.67,1.51,.54),basis,band,true)
		arch.block(st,pump+Vector3.UP*.36+basis.z*.279,Vector3(.54,.43,.081),basis,Color("2c3d45"))
		arch.block(st,pump+Vector3.UP*.36-basis.z*.279,Vector3(.54,.43,.081),basis,Color("2c3d45"))
		arch.block(st,pump+Vector3.UP*.78,Vector3(.76,.14,.63),basis,WHITE)
	var sign := Label3D.new()
	sign.name = "FuelStation_%d" % int(site.id)
	sign.text = title.to_upper().left(32)
	sign.font_size = 64
	sign.pixel_size = minf(.009,maxf(2.3,length*.60)/maxf(200,sign.text.length()*39))
	sign.outline_size = 0
	sign.modulate = WHITE
	sign.visibility_range_end = 110
	sign.visibility_range_end_margin = 8
	sign.double_sided = false
	sign.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var front := depth_axis*maxf(1.3,depth*.5)
	var road_side := -basis.z
	sign.transform = Transform3D(Basis(Vector3.UP.cross(road_side),Vector3.UP,road_side),
		g.point(anchor-front-depth_axis*.10,canopy_height-.22))
	parent.add_child(sign)

static func kiosk(g: RefCounted,st: SurfaceTool,ring: PackedVector2Array) -> void:
	if Geometry2D.is_polygon_clockwise(ring): ring.reverse()
	const HEIGHT := 3.2
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i+1)%ring.size()]
		var tangent := (b-a).normalized()
		var out := Vector3(tangent.y,0,-tangent.x)
		var axes := Basis(Vector3.UP.cross(out),Vector3.UP,out)
		g.quad(st,g.point(a,-.025),g.point(b,-.025),g.point(b,HEIGHT),g.point(a,HEIGHT),Color("bdbeb6"))
		var length := a.distance_to(b)
		if length<3.1: continue
		var center: Vector3 = g.point((a+b)*.5,1.59)
		g.place_architecture.window(st,center+out*.049,minf(length*.66,4.7),1.26,axes,WHITE)
		g.solid_box(st,center+Vector3.UP*1.31+out*.21,Vector3(length,.35,.62),axes,DEFAULT_BAND)
	g.floor_polygon(st,ring,HEIGHT,Color("7a807a"))
	g.footprint_collision(st,ring,HEIGHT)
