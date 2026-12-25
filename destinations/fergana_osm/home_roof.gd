extends RefCounted

static func build(g: RefCounted,st: SurfaceTool,ring: PackedVector2Array,eaves: float,roof: Color,wall: Color,collision: PackedVector3Array,roof_height := 0.0) -> bool:
	var longest := 0.0
	var axis := Vector2.ZERO
	var origin := ring[0]
	for i in ring.size():
		var edge := ring[(i+1)%ring.size()]-ring[i]
		if edge.length_squared()>longest:
			longest = edge.length_squared()
			axis = edge.normalized()
	if longest<4.0: return false
	var side := Vector2(-axis.y,axis.x)
	var start := INF
	var end := -INF
	var left := INF
	var right := -INF
	for at in ring:
		var relative := at-origin
		var across := relative.dot(side)
		var along := relative.dot(axis)
		left = minf(left,across)
		right = maxf(right,across)
		start = minf(start,along)
		end = maxf(end,along)
	var width := right-left
	if width<2.0 or width>24.0: return false
	var half := width*.5
	var ridge := origin+side*(left+half)
	var rise := roof_height if roof_height>0.0 else clampf(width*.18,.65,2.55)
	var ridge_a := ridge+axis*(start-1.0)
	var ridge_b := ridge+axis*(end+1.0)
	var roof_faces: Array[PackedVector3Array] = []
	for sign in [-1,1]:
		var outside: Vector2 = side*sign*(half+1.0)
		var clip := PackedVector2Array([ridge_a,ridge_b,ridge_b+outside,ridge_a+outside])
		var vertices := PackedVector3Array()
		for piece in Geometry2D.intersect_polygons(ring,clip):
			for index in Geometry2D.triangulate_polygon(piece):
				vertices.append(top(piece[index],ridge,side,half,eaves,rise))
		if vertices.is_empty(): return false
		roof_faces.append(vertices)
	for slope in roof_faces.size():
		var vertices := roof_faces[slope]
		var tint := roof if slope==0 else roof.lightened(.06)
		for i in range(0,vertices.size(),3):
			g.triangle(st,vertices[i],vertices[i+1],vertices[i+2],tint)
		collision.append_array(vertices)
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i+1)%ring.size()]
		var across_a := (a-ridge).dot(side)
		var across_b := (b-ridge).dot(side)
		if across_a*across_b<-.0001:
			var split := a.lerp(b,across_a/(across_a-across_b))
			end_wall(g,st,a,split,ridge,side,half,eaves,rise,wall,collision)
			a = split
		end_wall(g,st,a,b,ridge,side,half,eaves,rise,wall,collision)
	return true

static func top(at: Vector2,ridge: Vector2,side: Vector2,half: float,eaves: float,rise: float) -> Vector3:
	var height := eaves+rise*maxf(0.0,1.0-absf((at-ridge).dot(side))/half)
	return Vector3(at.x,height,at.y)

static func end_wall(g: RefCounted,st: SurfaceTool,a: Vector2,b: Vector2,ridge: Vector2,side: Vector2,half: float,eaves: float,rise: float,wall: Color,collision: PackedVector3Array) -> void:
	var high_a := top(a,ridge,side,half,eaves,rise)
	var high_b := top(b,ridge,side,half,eaves,rise)
	var low_a := Vector3(a.x,eaves,a.y)
	var low_b := Vector3(b.x,eaves,b.y)
	if high_b.y-eaves>.015:
		g.triangle(st,low_a,low_b,high_b,wall)
		collision.append_array(PackedVector3Array([low_a,low_b,high_b]))
	if high_a.y-eaves>.015:
		g.triangle(st,low_a,high_b,high_a,wall)
		collision.append_array(PackedVector3Array([low_a,high_b,high_a]))
