extends Node3D
const Avatar = preload("res://game_avatar.gd")
const Shapes = preload("res://game_human_shapes.gd")
const Slide = preload("res://game_football_slide.gd")
const INK = [Color("318e58"),Color("3269b9")]
var actors: Array[Node3D] = []
var pose_time := PackedFloat32Array()
var pose_frame := 0
var ball: MeshInstance3D
var initialized = false
var titles: Dictionary = {}

static func kit(avatar: Node3D,team: int,slot: int=9) -> void:
	if avatar.has_method("wear_football_kit"):
		avatar.wear_football_kit(team,slot); return
	avatar.dress([2,6,0,0,0])
	var color = Color("e3ad34") if slot%11==0 else INK[team]
	for shirt in avatar.tops: shirt.material_override = avatar.finish_for(color,true)
	for trousers in avatar.trousers_parts: trousers.material_override = avatar.finish_for(Color("26333b"),true)
	if avatar.jacket!=null: avatar.jacket.hide()
	for sleeve in avatar.sleeves: sleeve.hide()
	# Short sleeves expose the connected skin on the principal hero.
	avatar.wear_arm_layers(1)
	if avatar.get("continuous_skin")!=null:
		for piece in avatar.upper_arms: piece.hide()
	clear_kit(avatar)
	var extras = Node3D.new(); extras.name = "FootballKit"; avatar.chest.add_child(extras)
	var number = Label3D.new(); number.text = str(slot%11+1); number.font_size = 80; number.pixel_size = .004
	number.position = Vector3(0,.12,-.17); number.rotation.y = PI; number.outline_size = 0; extras.add_child(number)
	for side in 2:
		var sock = MeshInstance3D.new(); var mesh = CylinderMesh.new()
		mesh.top_radius = .061; mesh.bottom_radius = .055; mesh.height = .29; mesh.radial_segments = 8
		sock.mesh = mesh; sock.material_override = avatar.finish_for(color,false)
		sock.position = avatar.ankles[side].position+Vector3.UP*.19
		sock.name = "FootballSock"; avatar.knees[side].add_child(sock)
		avatar.shoes[side].material_override = avatar.finish_for(Color("202a32"),false)
		if slot%11==0:
			avatar.elbows[side].add_child(preload("res://game_football_gloves.gd").legacy(side==0,avatar.feminine))

static func clear_kit(avatar: Node3D) -> void:
	Slide.prepare(avatar,0)
	if avatar.has_method("clear_football_kit"):
		avatar.clear_football_kit(); return
	for label in ["FootballKit","FootballSock","FootballGlove"]:
		for piece in avatar.find_children(label,"Node",true,false): piece.get_parent().remove_child(piece); piece.queue_free()

func build() -> void:
	if initialized: return
	initialized = true
	pose_time.resize(22)
	for i in 22:
		var avatar = Avatar.new()
		avatar.name = "Footballer_%02d" % i
		var skin = [Color("b38160"),Color("9d6949"),Color("ce9f7d"),Color("754e38")][i%4]
		avatar.build(INK[i/11],Color("26333b"),skin,false,false,i%4)
		preload("res://game_citizen_appearance.gd").apply(avatar,false,i)
		avatar.scale = Vector3.ONE*(.98+float(i%4)*.015)
		add_child(avatar)
		kit(avatar,i/11,i)
		if i%11==0:
			for shirt in avatar.tops: shirt.material_override = avatar.finish_for(Color("cba445"),true)
		actors.append(avatar)
	ball = MeshInstance3D.new()
	ball.name = "Football"
	var sphere = SphereMesh.new()
	sphere.radius = .12; sphere.height = .24; sphere.radial_segments = 20; sphere.rings = 10
	var parts = [[sphere,Transform3D.IDENTITY,Color("efeee3")]]
	for ring in [-1,0,1]:
		for j in 5:
			var a = TAU*j/5+ring*.5
			var normal = Vector3(cos(a),ring*.82,sin(a)).normalized()
			var ref = Vector3.UP if absf(normal.y)<.9 else Vector3.RIGHT
			var right = normal.cross(ref).normalized()
			var up = right.cross(normal).normalized()
			var points = PackedVector3Array([normal*.121])
			var normals = PackedVector3Array([normal])
			var indices = PackedInt32Array()
			for k in 5:
				points.append((normal+right*cos(TAU*k/5)*.28+up*sin(TAU*k/5)*.28).normalized()*.121)
				normals.append(normal)
				indices.append_array([0,1+k,1+(k+1)%5])
			parts.append([Shapes.from_arrays(points,normals,indices),Transform3D.IDENTITY,Color("27333b")])
	ball.mesh = Shapes.merge(parts,true)
	var mat = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true; mat.roughness = .8; mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	ball.material_override = mat
	add_child(ball)

func update_state(delta: float,rules: RefCounted,own_slot: int) -> void:
	if not initialized: build()
	show()
	ball.position = rules.ball if rules.hands_owner>=0 else ball.position.lerp(rules.ball,1-exp(-delta*22))
	ball.rotate_z(-rules.ball_velocity.x*delta/.12)
	ball.rotate_x(rules.ball_velocity.z*delta/.12)
	pose_frame+=1
	var camera := get_viewport().get_camera_3d()
	var camera_at := camera.global_position if camera!=null else Vector3.ZERO
	var follow := 1.0-exp(-delta*16)
	var turn := 1.0-exp(-delta*12)
	for i in 22:
		var avatar = actors[i]
		avatar.visible = i!=own_slot
		if i==own_slot: continue
		if avatar.position.distance_squared_to(rules.positions[i])>16: avatar.position = rules.positions[i]
		else: avatar.position = avatar.position.lerp(rules.positions[i],follow)
		avatar.rotation.y = lerp_angle(avatar.rotation.y,rules.headings[i],turn)
		# Always move the root. Only stagger distant, ordinary running poses.
		pose_time[i]+=delta
		if (i+pose_frame)%2 and camera!=null and avatar.global_position.distance_squared_to(camera_at)>30.0*30.0 \
				and rules.phase!="goal" and rules.slides[i]<=0 and rules.kick_poses[i]<=0 \
				and rules.ball_owner!=i and rules.hands_owner!=i and i%11!=0 and rules.pass_request_slot!=i:
			continue
		Slide.prepare(avatar,rules.slides[i])
		var speed: float = rules.velocities[i].length()
		avatar.animate(pose_time[i],speed)
		pose_time[i]=0.0
		athletic_pose(avatar,speed,i%11==0)
		if rules.hands_owner==i: hold_pose(avatar)
		elif rules.slides[i]>0: slide_pose(avatar,rules.slides[i])
		elif rules.kick_poses[i]>0: kick_pose(avatar,rules.kick_poses[i])
		elif rules.pass_request_slot==i and rules.request_left>0: request_pose(avatar)
		elif rules.phase=="goal" and int(i/11)!=rules.restart_team: celebrate_pose(avatar)
		elif i%11==0: keeper_pose(avatar,rules,i)
		elif rules.ball_owner==i: dribble_pose(avatar)

static func dribble_pose(avatar: Node3D) -> void:
	# Short ankle touches rather than a full kick on every step.
	var touch = maxf(0,sin(avatar.stride*TAU))*.20
	avatar.ankles[1].rotation.x -= touch
	avatar.chest.rotation.x -= .035
	avatar.update_clothing_pose()

static func keeper_pose(avatar: Node3D,rules: RefCounted,index: int) -> void:
	var reach: Vector3 = rules.ball-rules.positions[index]
	if reach.length()>12 or rules.ball_velocity.length()<7: return
	var incoming: Vector3 = rules.ball_velocity
	if incoming.dot(reach)>0: return
	var side = signf(reach.dot(Vector3(cos(rules.headings[index]),0,-sin(rules.headings[index]))))
	var stretch = clampf(absf(reach.z)*.16,0,.65)
	avatar.frame.position.y -= stretch*.17
	avatar.frame.rotation.z = -side*stretch*.48
	for arm in [0,2]: avatar.limbs[arm].rotation.x = -1.35
	for elbow in avatar.elbows: elbow.rotation.x = -.25
	avatar.update_clothing_pose()

static func celebrate_pose(avatar: Node3D) -> void:
	avatar.limbs[0].rotation.x = -2.45
	avatar.limbs[2].rotation.x = -2.45
	avatar.limbs[0].rotation.z = -.45
	avatar.limbs[2].rotation.z = .45
	avatar.update_clothing_pose()

static func kick_pose(avatar: Node3D,left: float) -> void:
	var t = sin(PI*clampf(1-left/.34,0,1))
	avatar.limbs[1].rotation.x = -t*.95
	avatar.knees[0].rotation.x = .35*t
	avatar.chest.rotation.x -= t*.16
	avatar.limbs[2].rotation.z = .30*t
	avatar.limbs[0].rotation.z = -.30*t
	avatar.update_clothing_pose()

static func athletic_pose(avatar: Node3D,speed: float,keeper: bool=false) -> void:
	var effort = smoothstep(.3,5.5,speed)
	avatar.chest.rotation.x -= .12*effort
	for elbow in avatar.elbows: elbow.rotation.x = lerpf(-.20,-.8,effort)
	avatar.limbs[0].rotation.z = -.12; avatar.limbs[2].rotation.z = .12
	if keeper and speed<.4:
		avatar.frame.position.y = -.06
		for knee in avatar.knees: knee.rotation.x = .22
		avatar.chest.rotation.x = -.12
	avatar.update_clothing_pose()

static func request_pose(avatar: Node3D) -> void:
	avatar.limbs[2].rotation.x = -2.6
	avatar.elbows[1].rotation.x = -.25
	avatar.update_clothing_pose()

static func hold_pose(avatar: Node3D) -> void:
	for arm in [0,2]: avatar.limbs[arm].rotation.x = -1.05
	for elbow in avatar.elbows: elbow.rotation.x = -.25
	avatar.update_clothing_pose()

static func slide_pose(avatar: Node3D,left: float) -> void:
	Slide.pose(avatar,left)

func show_humans(names: Dictionary) -> void:
	if not initialized: return
	for slot in names:
		if not titles.has(slot):
			var title = Label3D.new(); title.position.y = 2.05; title.font_size = 25; title.pixel_size = .009
			title.outline_size = 7; title.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			actors[slot].add_child(title); titles[slot] = title
		titles[slot].text = str(names[slot]); titles[slot].show()
	for slot in titles:
		if not names.has(slot): titles[slot].hide()
