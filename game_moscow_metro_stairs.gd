extends RefCounted

const WIDTH = 3.2
const SURFACE = .16
const CORNERS = [
	Vector3(-3.8,SURFACE,4.6), Vector3(-3.8,-2.84,-4.6),
	Vector3(3.8,-5.64,-4.6), Vector3(3.8,-8.64,4.6),
]
const FLOOR_DROP = 11.6
const ENTRY = Vector3(-3.8,SURFACE,7.8)
const TURNSTILE = Vector3(-2.20,-2.84,-4.60)
const PLATFORM_Z = 6.72
const STAIR_TOP = 17.0
const STAIR_FOOT = 32.0

static func landing(flight: int) -> Vector3:
	return CORNERS[flight%4]+Vector3.DOWN*(floori(flight/4.0)*FLOOR_DROP)

static func final_landing(depth: float) -> int:
	return 3+4*roundi((-13.35-depth)/FLOOR_DROP)

static func reserving_gate(at: Vector3,station: Vector3) -> bool:
	var local := at-station-TURNSTILE
	return local.x>-.95 and local.x<.45 and absf(local.y)<.44 and absf(local.z)<1.45

static func top(b: Node3D) -> StaticBody3D:
	deck(b,landing(0))
	deck(b,landing(1))
	steps(b,landing(0),landing(1),true)
	corner_walls(b,0,false)
	corner_walls(b,1,false)
	b.solid_box(Vector3(0,-1.1,0),Vector3(4.4,4.2,6.0),"metro_blue")
	var gate: StaticBody3D = b.solid(TURNSTILE+Vector3.UP*1.25,Vector3(.16,2.50,WIDTH))
	var barrier := MeshInstance3D.new()
	barrier.name = "Barrier"
	var bar := BoxMesh.new()
	bar.size = Vector3(.12,.105,2.85)
	barrier.mesh = bar
	barrier.material_override = b.mat("metro_exit_gold")
	barrier.position.y = -.39
	gate.add_child(barrier)
	return gate

static func lower(b: Node3D,depth: float) -> Vector3:
	var last := final_landing(depth)
	for i in range(2,last+1):
		var finish := landing(i)
		deck(b,finish)
		steps(b,landing(i-1),finish,true)
		corner_walls(b,i,i==last)
		if i%2==1:
			b.interior_light(finish+Vector3.UP*2.62,1.8,8.4,Color("c9eafa"))
	b.solid_box(Vector3(0,(landing(last).y-3.18)*.5,0),
		Vector3(4.4,-3.18-landing(last).y,6.0),"metro_blue")
	return landing(last)

static func deck(b: Node3D,at: Vector3) -> void:
	b.solid_box(at+Vector3.DOWN*.13,Vector3(WIDTH,.26,WIDTH),"metro_floor")

static func corner_walls(b: Node3D,index: int,exit_open: bool) -> void:
	var at := landing(index)
	var side_x := signf(at.x)
	var side_z := signf(at.z)
	b.solid_box(at+Vector3(side_x*1.62,1.28,0),Vector3(.17,2.9,3.35),"metro_blue")
	if index==0 or exit_open: return
	b.solid_box(at+Vector3(0,1.28,side_z*1.62),Vector3(3.22,2.9,.17),"metro_blue")

static func steps(b: Node3D,from: Vector3,to: Vector3,shaft: bool) -> void:
	var direction := Vector3(to.x-from.x,0.0,to.z-from.z).normalized()
	var start := from+direction*(WIDTH*.5)
	var end := to-direction*(WIDTH*.5)
	var run := Vector2(end.x-start.x,end.z-start.z).length()
	var count := ceili(absf(end.y-start.y)/.168)
	var tread := run/count
	var rotation := atan2(direction.x,direction.z)
	var slope := (end-start).normalized()
	var right := Vector3.UP.cross(direction)
	var normal := slope.cross(right)
	var basis := Basis(right,normal,slope)
	var middle := (start+end)*.5
	var length := start.distance_to(end)
	var ramp: StaticBody3D = b.solid(middle-normal*.17,Vector3(WIDTH,.34,length+.04))
	ramp.basis = Basis(Vector3.UP,b.yaw)*basis
	if not shaft:
		b.add_shape("box",middle+Vector3.UP*2.92,Vector3(4.96,.22,length+.11),"metro_blue",0.0,basis)
		for side in [-1.0,1.0]:
			b.add_shape("box",middle+right*side*2.38+Vector3.UP*1.94,
				Vector3(.18,2.25,length+.1),"metro_blue",0.0,basis)
	for i in count:
		var position := start.lerp(end,(i+.5)/count)
		b.box(position+Vector3.DOWN*.15,Vector3(WIDTH,.30,tread+.012),"metro_floor",rotation)
		b.box(position+Vector3(0,.01,0)-direction*(tread*.33),Vector3(WIDTH-.13,.023,.048),
			"metro_exit_gold" if i in [0,count-1] else "metro_metal",rotation)
	for side in [-1.0,1.0]:
		var outward: Vector3 = right*side
		var outside := shaft and (Vector2(middle.x,middle.z)+Vector2(outward.x,outward.z)).length_squared() > Vector2(middle.x,middle.z).length_squared()
		var wall_height := 2.90 if outside else 1.06
		var rail_center := middle+outward*1.64+Vector3.UP*(wall_height*.5-.055)
		var rail: StaticBody3D = b.solid(rail_center,Vector3(.17,wall_height,length+.11))
		rail.basis = Basis(Vector3.UP,b.yaw)*basis
		b.add_shape("box",rail_center,Vector3(.17,wall_height,length+.11),
			"metro_blue" if outside else "metro_metal",0.0,basis)
		if not outside:
			var rail_offset := outward*1.59+Vector3.UP*1.01
			b.beam(start+rail_offset,end+rail_offset,.09,.09,"metro_exit_gold")

static func lay_corridor(b: Node3D,from: Vector3,to: Vector3) -> void:
	var run := to-from
	var rotation := atan2(run.x,run.z)
	var at := from.lerp(to,.5)
	var size := Vector3(WIDTH,.24,run.length())
	b.box(at+Vector3.DOWN*.12,size,"metro_floor",rotation)
	b.solid(at+Vector3.DOWN*.12,size,rotation)
	b.box(at+Vector3.UP*.013,Vector3(.18,.023,run.length()),"metro_exit_gold",rotation)
	b.box(at+Vector3.UP*2.90,Vector3(WIDTH+.23,.22,run.length()+.08),"metro_blue",rotation)

static func bridge_path(start: Vector3,approach: Vector3,finish: Vector3) -> Array[Vector3]:
	var mouth := start+Vector3(0,0,4.9)
	var mouth_xy := Vector2(mouth.x,mouth.z)
	var end_angle := Vector2(approach.x,approach.z).angle()
	var angle := mouth_xy.angle()
	var sweep := angle_difference(angle,end_angle)
	var count := maxi(1,ceili(absf(sweep)/.45))
	var points: Array[Vector3] = [mouth]
	for i in range(count+1):
		var around := Vector2.from_angle(angle+sweep*float(i)/count)*12.3
		points.append(Vector3(around.x,start.y,around.y))
	points.append(approach)
	points.append(finish)
	return points

static func bridge(b: Node3D,start: Vector3,approach: Vector3,finish: Vector3) -> void:
	var previous := start
	var points := bridge_path(start,approach,finish)
	var offsets: Array[Vector3] = [Vector3.RIGHT*(WIDTH*.5)]
	for next in points:
		lay_corridor(b,previous,next)
		previous = next
		if next!=finish:
			b.solid_box(next+Vector3.DOWN*.13,Vector3(3.62,.26,3.62),"metro_floor")
	for i in range(points.size()-1):
		var before := start if i==0 else points[i-1]
		var after := points[i+1]
		var at := points[i]
		var entry := Vector3.UP.cross((at-before).normalized())
		var departure := Vector3.UP.cross((after-at).normalized())
		var right := (entry+departure).normalized()
		offsets.append(right*(WIDTH*.5/maxf(.59,right.dot(entry))))
		if i%2==0:
			b.interior_light(at+Vector3.UP*2.86,1.68,9.0,Color("d3eefe"))
	offsets.append(Vector3.UP.cross((finish-approach).normalized())*(WIDTH*.5))
	points.push_front(start)
	for side in [-1.0,1.0]:
		for i in range(points.size()-1):
			var from: Vector3 = points[i]+offsets[i]*side
			var to: Vector3 = points[i+1]+offsets[i+1]*side
			var span := to-from
			var angle := atan2(span.x,span.z)
			var at := (from+to)*.5+Vector3.UP*.49
			var size := Vector3(.10,.98,span.length())
			b.box(at,size,"metro_metal",angle)
			b.solid(at,size,angle)
