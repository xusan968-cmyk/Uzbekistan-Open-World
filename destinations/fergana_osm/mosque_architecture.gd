extends RefCounted

# OSM footprint and frontage are surveyed data. Architectural details are a
# lightweight interpretation, not a photogrammetric replica of the mosque.
const ID := 1163946652
const WALL := Color("eee6d3")
const TRIM := Color("d6c7a6")
const TILE := Color("428b91")
const GLASS := Color("29494e")
var g: RefCounted

func build(surface: SurfaceTool, ring: PackedVector2Array, usage: Dictionary, generator: RefCounted) -> void:
	g = generator
	var height := 9.6
	var front: Dictionary = usage.frontage
	var normal := Vector3(front.outward[0],0,front.outward[1])
	var axes := Basis(Vector3.UP.cross(normal),Vector3.UP,normal)
	var entrance := Vector3(front.at[0],0,front.at[1])
	var center := g.center_of(ring) as Vector2
	# A closed footprint preserves the original wall and roof collisions.
	g.footprint_collision(surface,ring,height)
	for i in ring.size():
		var a: Vector2 = ring[i]; var b: Vector2 = ring[(i+1)%ring.size()]
		var length := a.distance_to(b)
		var along := (b-a).normalized()
		var n := Vector3(along.y,0,-along.x)
		if n.dot(g.point(a.lerp(b,.5),0)-g.point(center,0))<0: n = -n
		var basis := Basis(Vector3.UP.cross(n),Vector3.UP,n)
		var middle: Vector3 = g.point(a.lerp(b,.5),0)
		box(surface,middle+Vector3.UP*height*.5,Vector3(length,height,.25),basis,WALL)
		for y in [.35,height-.25,height-1.0]:
			box(surface,middle+Vector3.UP*y,Vector3(length+.25,.25,.42),basis,TRIM)
		var columns := maxi(1,int(length/4.6))
		for col in columns:
			var at: Vector3 = g.point(a.lerp(b,(col+.5)/columns),0)+n*.16
			if n.dot(normal)>.98 and at.distance_to(entrance)<5.0: continue
			arch(surface,at+Vector3.UP*1.6,2.0,4.5,basis,GLASS)
			box(surface,at-Vector3.UP*.1+Vector3.UP*1.6,Vector3(2.25,.22,.35),basis,TRIM)
	var indices := Geometry2D.triangulate_polygon(ring)
	for i in range(0,indices.size(),3):
		g.triangle(surface,g.point(ring[indices[i]],height),g.point(ring[indices[i+1]],height),g.point(ring[indices[i+2]],height),WALL)
	# Raised entrance portal, framed arch and wooden double doors.
	box(surface,entrance+normal*.3+Vector3.UP*5.4,Vector3(8.4,10.8,.6),axes,TRIM)
	box(surface,entrance+normal*.65+Vector3.UP*5.4,Vector3(7.5,10.1,.16),axes,WALL)
	arch(surface,entrance+normal*.75+Vector3.UP*.4,5.8,8.0,axes,TILE)
	arch(surface,entrance+normal*.78+Vector3.UP*.4,4.9,7.3,axes,GLASS)
	box(surface,entrance+normal*.84+Vector3.UP*1.75,Vector3(3.0,3.4,.12),axes,Color("66513c"))
	box(surface,entrance+normal*.92+Vector3.UP*1.75,Vector3(.07,3.4,.08),axes,TRIM)
	var dome_at: Vector3 = g.point(center,height)
	cylinder(surface,dome_at+Vector3.UP*.7,8.0,1.4,WALL)
	dome(surface,dome_at+Vector3.UP*1.4,8.4,6.7)
	finial(surface,dome_at+Vector3.UP*8.1)
	# Towers sit within the surveyed footprint, never on neighbouring roads.
	for side in [-1,1]:
		var at: Vector3 = entrance+axes.x*side*13.0-normal*3.0
		cylinder(surface,at+Vector3.UP*9,1.1,18,WALL)
		for y in [1.0,11.0,16.6,18.0]: cylinder(surface,at+Vector3.UP*y,1.4,.35,TRIM)
		dome(surface,at+Vector3.UP*18.2,1.5,2.0)
		finial(surface,at+Vector3.UP*20.2)

func box(st: SurfaceTool,at: Vector3,size: Vector3,axes: Basis,color: Color) -> void:
	g.solid_box(st,at,size,axes,color)

func arch(st: SurfaceTool,at: Vector3,width: float,height: float,axes: Basis,color: Color) -> void:
	var outline: Array[Vector2] = [Vector2(-width*.5,0),Vector2(width*.5,0),Vector2(width*.5,height-width*.5)]
	for i in range(1,13):
		var angle := float(i)/12*PI
		outline.append(Vector2(cos(angle)*width*.5,height-width*.5+sin(angle)*width*.5))
	var points := PackedVector2Array(outline)
	var indices := Geometry2D.triangulate_polygon(points)
	for i in range(0,indices.size(),3):
		var a := points[indices[i]]; var b := points[indices[i+1]]; var c := points[indices[i+2]]
		g.triangle(st,at+axes.x*a.x+Vector3.UP*a.y,at+axes.x*c.x+Vector3.UP*c.y,at+axes.x*b.x+Vector3.UP*b.y,color)

func cylinder(st: SurfaceTool,at: Vector3,radius: float,height: float,color: Color) -> void:
	for i in 20:
		var a := TAU*i/20.0; var b := TAU*(i+1)/20.0
		var p := Vector3(cos(a)*radius,-height*.5,sin(a)*radius)
		var q := Vector3(cos(b)*radius,-height*.5,sin(b)*radius)
		g.quad(st,at+q,at+q+Vector3.UP*height,at+p+Vector3.UP*height,at+p,color)
		g.triangle(st,at+Vector3.UP*height*.5,at+p+Vector3.UP*height,at+q+Vector3.UP*height,color)

func dome(st: SurfaceTool,at: Vector3,radius: float,height: float) -> void:
	for row in 8:
		var p := PI*.5*row/8.0; var q := PI*.5*(row+1)/8.0
		for col in 24:
			var a := TAU*col/24.0; var b := TAU*(col+1)/24.0
			var v0 := at+Vector3(cos(a)*cos(p)*radius,sin(p)*height,sin(a)*cos(p)*radius)
			var v1 := at+Vector3(cos(a)*cos(q)*radius,sin(q)*height,sin(a)*cos(q)*radius)
			var v2 := at+Vector3(cos(b)*cos(q)*radius,sin(q)*height,sin(b)*cos(q)*radius)
			var v3 := at+Vector3(cos(b)*cos(p)*radius,sin(p)*height,sin(b)*cos(p)*radius)
			g.quad(st,v3,v2,v1,v0,TILE.lightened(.06 if col%3==0 else 0))

func finial(st: SurfaceTool,at: Vector3) -> void:
	cylinder(st,at+Vector3.UP*.55,.07,1.1,TRIM)
	for i in 12:
		var a := -PI*.7+i*PI*1.4/12; var b := -PI*.7+(i+1)*PI*1.4/12
		var p := at+Vector3(cos(a)*.32,1.35+sin(a)*.32,0)
		var q := at+Vector3(cos(b)*.32,1.35+sin(b)*.32,0)
		var basis := Basis.looking_at((q-p).normalized(),Vector3.FORWARD)
		box(st,(p+q)*.5,Vector3(.07,.07,p.distance_to(q)+.02),basis,TRIM)
