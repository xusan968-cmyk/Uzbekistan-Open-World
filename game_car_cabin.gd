extends RefCounted
static var trim: StandardMaterial3D
static var metal: StandardMaterial3D
static func part(parent: Node3D,size: Vector3,at: Vector3,material: Material) -> MeshInstance3D:
	var mesh=MeshInstance3D.new();var box=BoxMesh.new();box.size=size;mesh.mesh=box;mesh.position=at;mesh.material_override=material;mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;parent.add_child(mesh);return mesh
static func ensure(car: Node3D) -> Node3D:
	var existing=car.get_node_or_null("DriverCabin")
	if existing!=null:activate(existing);return existing
	if trim==null:
		trim=StandardMaterial3D.new();trim.albedo_color=Color("20262d");trim.roughness=.88
		metal=StandardMaterial3D.new();metal.albedo_color=Color("737b83");metal.metallic=.6;metal.roughness=.4
	var root=Node3D.new();root.name="DriverCabin";car.add_child(root)
	if car.get_meta("cabin_model","")=="bike":
		var view=Marker3D.new()
		view.name="DriverEye"
		root.add_child(view)
		view.position=Vector3(0,1.53,.12)
		activate(root)
		return root
	var model=car.get_meta("cabin_model","sedan")
	var size=preload("res://game_car.gd").model_size(model)
	var wheel_at=Vector3(-size.x*.23,size.y*.64,-.12)
	var wheel: Node3D=car.steering_wheel
	if wheel!=null:
		wheel_at=car.to_local(wheel.global_position)
		if not (wheel is MeshInstance3D and wheel.get_parent().get_node_or_null("Body")!=null):
			root.set_meta("original_wheel",wheel)
			root.set_meta("original_wheel_visible",wheel.visible)
			wheel=null
	if wheel==null:
		# Tahoe already has a dashboard and seats in the body mesh.
		if model=="tahoe":
			wheel_at=Vector3(-.455,1.19,-.49)
		else:
			part(root,Vector3(size.x*.82,.16,.29),Vector3(0,wheel_at.y-.13,wheel_at.z-.32),trim)
			part(root,Vector3(.38,.12,.06),wheel_at+Vector3(0,.01,-.25),metal)
			for side in [-1,1]:
				part(root,Vector3(size.x*.31,.13,.50),Vector3(side*size.x*.23,.40,.38),trim)
				part(root,Vector3(size.x*.31,.57,.13),Vector3(side*size.x*.23,.68,.68),trim)
		wheel=Node3D.new();wheel.name="SteeringWheel";root.add_child(wheel);wheel.position=wheel_at;wheel.rotation.x=deg_to_rad(70)
		var ring=MeshInstance3D.new();var torus=TorusMesh.new();torus.inner_radius=.155;torus.outer_radius=.185;torus.rings=24;torus.ring_segments=8;ring.mesh=torus;ring.material_override=trim;wheel.add_child(ring)
		for angle in [0.0,TAU/3,TAU*2/3]:
			var spoke=part(wheel,Vector3(.025,.023,.15),Vector3(sin(angle)*.075,0,cos(angle)*.075),metal);spoke.rotation.y=angle
		part(wheel,Vector3(.095,.055,.095),Vector3.ZERO,trim)
		wheel.set_meta("cabin_base",wheel.basis);car.steering_wheel=wheel
	if not wheel.has_meta("cabin_base"):wheel.set_meta("cabin_base",wheel.basis)
	var eye=Marker3D.new();eye.name="DriverEye";root.add_child(eye)
	eye.position=wheel_at+Vector3(0,.22,.50)
	if wheel is MeshInstance3D:
		eye.position.y=size.y*(.71 if size.y>1.8 else .785)
		eye.position.z+=.035
	# Driver positions in local metres, aligned to each windshield.
	match model:
		"tahoe":eye.position=Vector3(-.455,1.47,-.08)
		"muscle":eye.position=wheel_at+Vector3(0,.255,.44)
		"pickup":eye.position=wheel_at+Vector3(0,.30,.47)
	var glass=[]
	for mesh in car.find_children("*","MeshInstance3D",true,false):
		if mesh.mesh==null:continue
		for surface in mesh.mesh.get_surface_count():
			var material=mesh.mesh.surface_get_material(surface)
			if not material is StandardMaterial3D or not "glass" in material.resource_name.to_lower():continue
			var clear=material.duplicate();clear.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;clear.albedo_color.a=.035;clear.metallic=0;clear.cull_mode=BaseMaterial3D.CULL_DISABLED
			glass.append({"mesh":mesh,"surface":surface,"old":mesh.get_surface_override_material(surface),"clear":clear})
	root.set_meta("glass",glass);activate(root)
	return root

static func activate(root: Node3D) -> void:
	if root.get_meta("cabin_active",false):return
	root.set_meta("cabin_active",true)
	root.show()
	var wheel=root.get_meta("original_wheel") if root.has_meta("original_wheel") else null
	if is_instance_valid(wheel):wheel.hide()
	for p in root.get_meta("glass",[]):
		var current=p.mesh.get_surface_override_material(p.surface)
		if current is ShaderMaterial:continue
		p.old=current
		p.mesh.set_meta("intact_glass_"+str(p.surface),current)
		p.mesh.set_surface_override_material(p.surface,p.clear)

static func close(root: Node3D) -> void:
	root.set_meta("cabin_active",false)
	root.hide()
	var wheel=root.get_meta("original_wheel") if root.has_meta("original_wheel") else null
	if is_instance_valid(wheel):wheel.visible=root.get_meta("original_wheel_visible",true)
	for p in root.get_meta("glass",[]):
		if p.mesh.get_surface_override_material(p.surface)==p.clear:
			p.mesh.set_surface_override_material(p.surface,p.old)
