extends Node3D
## One consist and baked track geometry; no scene-wide pathfinding per tick.
const Motion = preload("res://game_motion.gd")
var curve = Curve3D.new()
var train: Node3D
var stops: Array[Dictionary] = []
var length = 0.0
var distance = 45.0
var speed = 0.0
var direction = 1.0
var doors = false
var dwell = 0.0
var served = 0
var next_stop = 1
var active = false
var batches: Dictionary = {}
var cube = BoxMesh.new()

func install(city: String) -> void:
	curve.bake_interval = 2.0
	var points: Array = []
	var names: Array = []
	if city=="fergana":
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/fergana_rail.json"))
		for p in data.points: points.append(Vector3(p[0],.14,p[1]))
		names = ["Farg‘ona 2","Qirguli"]
	else:
		# Compact existing fictional city maps retain their own game-scale geometry.
		# Only Fergana is georeferenced; these routes are explicitly game adaptations.
		var z = -402.0 if city=="moscow" else -870.0
		points = [Vector3(-520,.14,z),Vector3(-250,.14,z-30),Vector3(60,.14,z-15),Vector3(360,.14,z),Vector3(540,.14,z+20)] if city=="moscow" else [Vector3(-780,.14,z),Vector3(-490,.14,z-30),Vector3(-180,.14,z-20),Vector3(220,.14,z),Vector3(700,.14,z+20)]
		names = ["Городской вокзал · учебный маршрут","Северная станция · учебный маршрут"] if city=="moscow" else ["Шанхай · учебный вокзал","Северное депо · учебный маршрут"]
	for p in points: curve.add_point(p)
	length = curve.get_baked_length()
	for index in points.size()-1:
		var a: Vector3 = points[index]; var b: Vector3 = points[index+1]
		var axis = (b-a).normalized(); var basis = Basis(axis,Vector3.UP,axis.cross(Vector3.UP))
		var span = a.distance_to(b); var mid = (a+b)*.5
		var cell = Vector2i(floori(mid.x/128),floori(mid.z/128))
		part(cell,Transform3D(basis*Basis.from_scale(Vector3(span,1.0,52)),mid-Vector3.UP*.68),Color("8b9e78"),true)
		part(cell,Transform3D(basis*Basis.from_scale(Vector3(span,.14,3.4)),mid-Vector3.UP*.12),Color("626461"))
		for side in [-.76,.76]: part(cell,Transform3D(basis*Basis.from_scale(Vector3(span,.12,.07)),mid+basis.z*side),Color("9da5a8"))
	for metre in range(0,int(length),1):
		var at = curve.sample_baked(metre)
		var heading = tangent(metre)
		var basis = Basis(heading,Vector3.UP,heading.cross(Vector3.UP))
		part(Vector2i(floori(at.x/128),floori(at.z/128)),Transform3D(basis*Basis.from_scale(Vector3(.19,.12,2.5)),at-Vector3.UP*.08),Color("665c50"))
	flush()
	for index in 2:
		var offset = 45.0 if index==0 else length-45.0
		var at = curve.sample_baked(offset)
		var side = tangent(offset).cross(Vector3.UP)
		var entrance = at+side*9
		stops.append({"name":names[index],"distance":offset,"at":entrance})
		platform(at,side,names[index])
	train = preload("res://game_moscow_train.gd").new(); add_child(train); train.build(1,"FFC")
	for wagon in train.wagons:
		var body=AnimatableBody3D.new(); body.collision_layer=Motion.CAR; body.collision_mask=0
		var col=CollisionShape3D.new(); var hull=BoxShape3D.new(); hull.size=Vector3(18.1,3.9,2.9)
		col.shape=hull; col.position.y=2.1; body.add_child(col); wagon.add_child(body)
	place_train()

func part(cell: Vector2i,pose: Transform3D,color: Color,collision: bool=false) -> void:
	var key = str(cell)+str(color)
	if not batches.has(key): batches[key] = {"poses":[],"color":color}
	batches[key].poses.append(pose)
	if collision:
		var body = StaticBody3D.new(); body.collision_layer = Motion.WORLD; add_child(body)
		var shape = BoxShape3D.new(); shape.size = pose.basis.get_scale().abs()
		var col = CollisionShape3D.new(); col.shape = shape
		col.transform = Transform3D(pose.basis.orthonormalized(),pose.origin); body.add_child(col)

func flush() -> void:
	for item in batches.values():
		var model = MultiMeshInstance3D.new(); var mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = cube; mm.instance_count = item.poses.size()
		for i in item.poses.size(): mm.set_instance_transform(i,item.poses[i])
		model.multimesh = mm; var mat = StandardMaterial3D.new(); mat.albedo_color = item.color
		model.material_override = mat; model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		model.visibility_range_end = 340; add_child(model)
	batches.clear()

func platform(at: Vector3,side: Vector3,title: String) -> void:
	var axis = Vector3.UP.cross(side); var basis = Basis(axis,Vector3.UP,side)
	part(Vector2i.ZERO,Transform3D(basis*Basis.from_scale(Vector3(85,.65,4.5)),at+side*4.8+Vector3.UP*.20),Color("a6aba3"),true)
	# A ramp at each end keeps the platform accessible without teleporting.
	for sign in [-1.0,1.0]:
		var ramp_basis = basis*Basis(Vector3.FORWARD,sign*.055)
		part(Vector2i.ZERO,Transform3D(ramp_basis*Basis.from_scale(Vector3(12,.28,4.5)),at+side*4.8+axis*sign*47+Vector3.UP*.07),Color("a6aba3"),true)
	var label = Label3D.new(); label.text = title+"\nВОКЗАЛ · РАБОТА МАШИНИСТОМ"
	label.position = at+side*8+Vector3.UP*3; label.font_size = 40; label.pixel_size = .012
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED; label.visibility_range_end = 140; add_child(label)
	flush()

func tangent(at: float) -> Vector3:
	return (curve.sample_baked(clampf(at+2,0,length))-curve.sample_baked(clampf(at-2,0,length))).normalized()

func place_train() -> void:
	for i in train.wagons.size():
		var offset = clampf(distance+(i-1.5)*train.WAGON_STEP*direction,0,length)
		var heading = tangent(offset)*direction
		train.wagons[i].global_transform = Transform3D(Basis(heading,Vector3.UP,heading.cross(Vector3.UP)),curve.sample_baked(offset))
	train.set_doors(1.0 if doors else 0.0)

func advance(delta: float,power: float,brake: bool) -> void:
	if not active: return
	var target = 0.0 if doors or brake else clampf(power,0,1)*30
	speed = move_toward(speed,target,delta*(3.4 if brake or doors else .85))
	distance = clampf(distance+speed*delta*direction,45,length-45)
	if distance<=45 or distance>=length-45: speed = 0
	if doors: dwell += delta
	place_train()

func open_doors() -> bool:
	if speed>.35 or absf(distance-stops[next_stop].distance)>12: return false
	doors = true; dwell = 0; return true

func close_doors() -> bool:
	if not doors or dwell<6: return false
	doors = false; served += 1; direction *= -1; next_stop = 1-next_stop
	return true

func cab() -> Vector3:
	return train.wagons[3].to_global(Vector3(6.5,2,0))
