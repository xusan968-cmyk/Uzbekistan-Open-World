extends RefCounted

const StreetHomes = preload("res://destinations/fergana_osm/street_homes.gd")
const Facade = preload("res://destinations/fergana_osm/facade.gd")
const HomeRoof = preload("res://destinations/fergana_osm/home_roof.gd")
const Cityscape = preload("res://destinations/fergana_osm/cityscape.gd")
const SOLID_WALLS := ["warehouse","industrial","garage","garages","shed","service","utility","farm_auxiliary"]
const HOMES := ["house","detached","semidetached_house","terrace","residential","yes"]
const COLOR_NAMES := {"grey":"817e75","gray":"817e75","white":"dfddd0","brown":"987a61","red":"8f5146","green":"688274","blue":"6b7d87","black":"4b504c","beige":"cbbd9d"}

static func surveyed_color(raw: String, fallback: Color) -> Color:
	return Color.from_string(COLOR_NAMES.get(raw.to_lower(),raw),fallback)

static func build(g: RefCounted, surface: SurfaceTool, ring: PackedVector2Array, record: Array, profile: Array) -> void:
	if Geometry2D.is_polygon_clockwise(ring):
		ring.reverse()
	var kind: String = record[2]
	var id := int(record[0])
	var height := float(record[3])
	var service := kind in SOLID_WALLS
	var residence := kind in HOMES and height<8.6
	var style := "block"
	if service: style = "industrial" if height>4.7 else "utility"
	elif residence: style = "lowrise"
	var variant := posmod(id,4)
	var paint := Color(Cityscape.WALL_COLORS[style][variant])
	var cover := Color(Cityscape.ROOF_COLORS[style][variant])
	var palette:=StreetHomes.variant(g.center_of(ring),id)
	if residence:
		paint=Color(StreetHomes.PLASTER[palette])
		cover=Color(StreetHomes.ROOFS[palette])
	elif not service:paint=Color(StreetHomes.BLOCKS[palette])
	var shape: String = profile[0] if not profile.is_empty() else ""
	var rise := 0.0
	if not profile.is_empty():
		rise = maxf(0.0,float(profile[1]))
		cover = surveyed_color(profile[2],cover)
		paint = surveyed_color(profile[3],paint)
	if rise>0.0 and profile.size()>5 and profile[5]:
		height = maxf(2.6,height-rise)
	var collision: PackedVector3Array = g.faces.get(surface,PackedVector3Array())
	var apartments:=kind in ["apartments","dormitory","residential"] and not residence
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i+1)%ring.size()]
		var length := a.distance_to(b)
		if length<.04: continue
		var low_a := Vector3(a.x,-.04,a.y)
		var low_b := Vector3(b.x,-.04,b.y)
		var high_a := Vector3(a.x,height,a.y)
		var high_b := Vector3(b.x,height,b.y)
		if length<2.4 or (service and length<4.0):
			g.quad(surface,low_a,low_b,high_b,high_a,paint)
		else:
			if not g.facades.has(surface):
				var wall := SurfaceTool.new()
				wall.begin(Mesh.PRIMITIVE_TRIANGLES)
				g.facades[surface] = wall
			var wall_tiles:=StreetHomes.wall_tile(apartments,residence,false,false,length,palette)
			if service:wall_tiles=Facade.Tile.OUTBUILDING
			g.wall_quad(g.facades[surface],low_a,low_b,high_b,high_a,paint,maxi(1,roundi(length/3.4)),maxi(1,roundi(height/3.1)),wall_tiles)
		collision.append_array(PackedVector3Array([low_a,low_b,high_b,low_a,high_b,high_a]))
	var pitched := shape in ["gabled","hipped","half-hipped","pyramidal"]
	if shape.is_empty(): pitched = residence
	var roof_made := false
	if pitched:
		roof_made = g.pitched_roof(surface,ring,height,cover,collision,shape in ["hipped","half-hipped","pyramidal"] or (shape.is_empty() and variant!=0),rise)
		if not roof_made and ring.size()<=16:
			roof_made = HomeRoof.build(g,surface,ring,height,cover,paint,collision,rise)
	if not roof_made:
		var indices := Geometry2D.triangulate_polygon(ring)
		for i in range(0,indices.size(),3):
			var a := ring[indices[i]]
			var b := ring[indices[i+1]]
			var c := ring[indices[i+2]]
			var top := PackedVector3Array([Vector3(a.x,height,a.y),Vector3(b.x,height,b.y),Vector3(c.x,height,c.y)])
			g.triangle(surface,top[0],top[1],top[2],cover)
			collision.append_array(top)
	g.faces[surface] = collision

static func build_rails(g: RefCounted, railways: Array, bounds: Rect2) -> void:
	for rail in railways:
		var points: PackedVector2Array = g.outline(rail[1])
		for index in range(1,points.size()):
			var a := points[index-1]
			var b := points[index]
			var length := a.distance_to(b)
			if length<.08 or not bounds.intersects(Rect2(a,Vector2.ZERO).expand(b).grow(2.0)): continue
			var tangent := (b-a)/length
			var side := tangent.orthogonal()
			var pieces := maxi(1,ceili(length/36.0))
			for i in pieces:
				var start := a.lerp(b,float(i)/pieces)
				var end := a.lerp(b,float(i+1)/pieces)
				var midpoint := start.lerp(end,.5)
				if not bounds.has_point(midpoint): continue
				var surface: SurfaceTool = g.sector(midpoint)
				g.strip(surface,start,end,1.15,-.023,Color("77776a"))
				for offset in [-.76,.76]:
					var rail_side: Vector2 = side*offset
					g.strip(surface,start+rail_side,end+rail_side,.052,.012,Color("54606a"))
				for tie in roundi(start.distance_to(end)/.82):
					var at := start+tangent*(tie+.5)*.82
					g.strip(surface,at-side,at+side,.095,-.004,Color("9c907b"))
