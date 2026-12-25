extends RefCounted

const Terminal = preload("res://game_airport.gd")
const Aircraft = preload("res://game_aircraft.gd")
const Places = preload("res://game_locations.gd")

func build(parent: Node3D,data: Dictionary,generator: RefCounted) -> void:
	var surface: SurfaceTool = generator.sector(Vector2(data.center[0],data.center[1]))
	var boundary: PackedVector2Array = generator.outline(data.boundary)
	generator.floor_polygon(surface,boundary,-.045,Color("81936b"))
	generator.floor_polygon(surface,generator.outline(data.apron),.023,Color("636b6c"))
	for route in data.taxiways:
		for i in range(1,route.size()):
			var a := Vector2(route[i-1][0],route[i-1][1])
			var b := Vector2(route[i][0],route[i][1])
			var piece: SurfaceTool = generator.sector((a+b)*.5)
			generator.strip(piece,a,b,10.5,.025,Color("4c565b"))
			generator.strip(piece,a,b,.09,.041,Color("dbbd64"))
	for i in range(1,data.runway.size()):
		var a := Vector2(data.runway[i-1][0],data.runway[i-1][1])
		var b := Vector2(data.runway[i][0],data.runway[i][1])
		var piece: SurfaceTool = generator.sector((a+b)*.5)
		generator.strip(piece,a,b,data.runway_width*.5,.029,Color("3a4348"))
	var south := Vector2(data.runway[0][0],data.runway[0][1])
	var north := Vector2(data.runway[-1][0],data.runway[-1][1])
	var direction := (north-south).normalized()
	var side := direction.orthogonal()
	for distance in range(65,floori(south.distance_to(north))-60,60):
		var a := south+direction*distance
		var b := a+direction*30
		generator.strip(generator.sector((a+b)*.5),a,b,.46,.046,Color("f0f0e4"))
	for end in [south,north]:
		var inward := direction if end==south else -direction
		for offset in [-18,-14,-10,-6,6,10,14,18]:
			var a: Vector2 = end+inward*8+side*offset
			var b: Vector2 = a+inward*31
			generator.strip(generator.sector((a+b)*.5),a,b,1.05,.046,Color("f0f0e4"))
	var terminal := Terminal.new()
	terminal.name = "AirportTerminal"
	terminal.palette.merge({"terminal_blue":"1d426b","terminal_band":"4c85a2","glass_airport":"21536d",
		"terminal_floor":"d8d1c1","airport_seat":"48759b","taxiway":"535c5d","runway":"333f46"})
	terminal.make_terminal()
	# A shallow, continuous entrance surface prevents the capsule catching on stair edges.
	for body in terminal.get_children():
		if not body is StaticBody3D or body.get_child_count()!=1: continue
		var shape: Shape3D = body.get_child(0).shape
		if shape is BoxShape3D and is_equal_approx(shape.size.x,18.5) and shape.size.y>=.2 and shape.size.y<=.35:
			terminal.remove_child(body)
			body.free()
	terminal.origin = Places.AIRPORT_TERMINAL
	for section in [[-24.0,-20.65,.0,.215],[-20.65,-19.825,.215,.28],[-19.825,-19.0,.28,.345],[-19.0,-15.78,.345,.405]]:
		terminal.bridge_ramp(0,18.5,section[0],section[1],section[2],section[3],"stone")
	for side_sign in [-1,1]:
		terminal.origin = Places.AIRPORT_TERMINAL
		for x in [11.0,19.0,27.0,35.0]:
			terminal.box(Vector3(side_sign*x,.10,-27),Vector3(4.3,.20,3.2),"soil")
			terminal.school_pine(Vector3(side_sign*x,.18,-27),.8)
		terminal.lamp(Vector3(side_sign*36,.1,-28),PI)
	terminal.flush()
	var axes := Basis(Vector3.UP,float(data.yaw))
	axes.x *= float(data.scale[0])
	axes.z *= float(data.scale[2])
	terminal.transform = Transform3D(axes,Vector3(data.center[0],0,data.center[1])-axes*Places.AIRPORT_TERMINAL)
	terminal.set_script(null)
	parent.add_child(terminal)
	bake_terminal_collisions(parent,terminal)
	for i in data.stands.size():
		var plane := Aircraft.new()
		plane.name = "AirportA320_%d" % i
		plane.build(Color("157578") if i==0 else Color("264f80"))
		plane.position = Vector3(data.stands[i][0],.13,data.stands[i][1])
		plane.rotation.y = -deg_to_rad(116.2)
		parent.add_child(plane)
		var body := StaticBody3D.new()
		body.name = "AirframeCollision"
		plane.add_child(body)
		var shape := BoxShape3D.new()
		shape.size = Vector3(4.0,4.0,34)
		var collider := CollisionShape3D.new()
		collider.shape = shape
		collider.position.y = 4.0
		body.add_child(collider)
		var wing := BoxShape3D.new()
		wing.size = Vector3(34.5,.45,6.0)
		var wing_collider := CollisionShape3D.new()
		wing_collider.shape = wing
		wing_collider.position = Vector3(0,3.6,2.0)
		body.add_child(wing_collider)
	var runway := Curve3D.new()
	for raw in data.runway: runway.add_point(Vector3(raw[0],.13,raw[1]))
	parent.set_meta("airport_runway_length",runway.get_baked_length())

func bake_terminal_collisions(parent: Node3D,terminal: Node3D) -> void:
	# Physics shapes must not inherit the terminal's nonuniform map-fit scale.
	var physical := StaticBody3D.new()
	physical.name = "AirportTerminalCollisions"
	parent.add_child(physical)
	for body in terminal.get_children():
		if not body is StaticBody3D: continue
		for collider in body.get_children():
			if not collider is CollisionShape3D or not collider.shape is BoxShape3D: continue
			var full: Transform3D = terminal.transform*body.transform*collider.transform
			var half: Vector3 = collider.shape.size*.5
			var points := PackedVector3Array()
			for x in [-1,1]:
				for y in [-1,1]:
					for z in [-1,1]: points.append(full.basis*Vector3(x*half.x,y*half.y,z*half.z))
			var shape := ConvexPolygonShape3D.new()
			shape.points = points
			var baked := CollisionShape3D.new()
			baked.shape = shape
			baked.position = full.origin
			physical.add_child(baked)
		terminal.remove_child(body)
		body.free()
