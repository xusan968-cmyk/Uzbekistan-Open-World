extends RefCounted
const MAPS={"race":{"valley":"Ферганская долина","sunset":"Закатный проспект"},"shooter":{"depot":"Грузовое депо","courtyard":"Старый квартал","docks":"Портовые склады"},"tank":{"outpost":"Пограничный пост","quarry":"Каменоломня","village":"Деревенские поля"}}
static func selected(tree: SceneTree,mode: String) -> String:
	var choices: Dictionary=MAPS.get(mode,{})
	if choices.is_empty(): return ""
	var id=str(tree.get_meta("ffc_arcade_map_"+mode,choices.keys()[0]))
	return id if choices.has(id) else str(choices.keys()[0])
static func build(w: Node3D,id: String) -> void:
	for child in w.get_children():
		if child is MeshInstance3D and child.mesh is BoxMesh and child.position.y<0:
			var material=StandardMaterial3D.new(); material.albedo_color=Color("8f9a7b") if w.arcade_mode=="tank" else Color("b5b29e"); child.material_override=material
	for side in [-1,1]:
		var limit_x=54 if w.arcade_mode=="shooter" else 77
		var limit_z=46 if w.arcade_mode=="shooter" else 77
		w.box(Vector3(side*limit_x,3,0),Vector3(2,6,limit_z*2+2),"4b6069")
		w.box(Vector3(0,3,side*limit_z),Vector3(limit_x*2+2,6,2),"4b6069")
	if w.arcade_mode=="shooter":
		w.box(Vector3(0,.02,0),Vector3(65,.04,54),"65747b",false)
		if id=="courtyard": courtyard(w)
		elif id=="docks": docks(w)
		else: depot(w)
	else:
		if id=="quarry": quarry(w)
		elif id=="village": village(w)
		else: outpost(w)
	dress_map(w,id)
	w.sign_at(MAPS[w.arcade_mode][id].to_upper(),Vector3(0,7,-44 if w.arcade_mode=="shooter" else -74),40)
	batch_static(w)
static func depot(w: Node3D) -> void:
	for x in [-10,10]:
		for z in [-9,9]: container(w,Vector3(x,1.7,z),"53828e" if x<0 else "a77756")
	for x in [-38,38]:
		w.box(Vector3(x,5,0),Vector3(12,10,44),"526b75")
		w.box(Vector3(x,10.3,0),Vector3(15,.6,46),"bac8c8")
		for z in [-12,0,12]: w.box(Vector3(x+(-6.03 if x>0 else 6.03),3,z),Vector3(.10,5,7),"1f343f",false)
	for z in [-32,32]: w.box(Vector3(0,1.1,z),Vector3(8,2.2,5),"796449")
static func container(w: Node3D,at: Vector3,color: String) -> void:
	w.box(at,Vector3(6,3.4,7),color)
	for i in 6: w.box(at+Vector3(-2.6+i,0,3.52),Vector3(.07,3.2,.06),"c2c7b4",false)
static func courtyard(w: Node3D) -> void:
	for x in [-38,38]:
		for z in [-28,28]:
			w.box(Vector3(x,5,z),Vector3(20,10,19),"c5af91" if x<0 else "c7c0a3")
			roof(w,Vector3(x,11.3,z),Vector3(22,3,21),"8c6554")
	w.box(Vector3(0,.6,0),Vector3(7,1.2,7),"b2bcae")
	w.box(Vector3(0,1.27,0),Vector3(5.8,.12,5.8),"568f9b",false)
	for side in [-1,1]:
		w.box(Vector3(side*13,1.2,side*8),Vector3(5,2.4,4),"aa957b")
		for x in [-2.8,2.8]: w.box(Vector3(x,2.3,side*29),Vector3(1.2,4.6,2),"d4c5a7")
		w.box(Vector3(0,4.5,side*29),Vector3(7,.6,2.5),"d4c5a7")
		w.box(Vector3(side*8,1.7,side*13),Vector3(12,3.4,1.2),"c5af91")
		for x in [-42,42]: w.box(Vector3(x,5.4,side*19),Vector3(7,.2,2.7),"d4c5a7",false)
static func docks(w: Node3D) -> void:
	for x in [-12,12]:
		for z in [-9,9]: container(w,Vector3(x,1.7,z),"417d90" if z<0 else "b5a16b")
	container(w,Vector3(45,1.7,-28),"985b46"); container(w,Vector3(-45,1.7,28),"629180")
	for x in [-46,46]:
		w.box(Vector3(x,8,0),Vector3(2,16,3),"c0a35d"); w.box(Vector3(x,16,0),Vector3(22,2,4),"c0a35d")
		w.box(Vector3(x,15,18),Vector3(2,2,38),"c0a35d",false)
	for z in [-42,42]: w.box(Vector3(0,4,z),Vector3(24,8,8),"5e7780")
static func outpost(w: Node3D) -> void:
	for at in [Vector3(-28,2,-12),Vector3(28,2,12),Vector3(-29,2,36),Vector3(30,2,-38)]:
		w.box(at,Vector3(22,4,8),"6e785e"); w.box(at+Vector3.UP*2.3,Vector3(23,.6,9),"b5af92")
	for x in [-60,60]:
		w.box(Vector3(x,5,-58),Vector3(14,10,16),"77898d"); w.box(Vector3(x,11,-58),Vector3(17,2,19),"d1d2be")
static func quarry(w: Node3D) -> void:
	for at in [Vector3(-28,2,-5),Vector3(30,2,8),Vector3(-40,2,33),Vector3(39,2,-39),Vector3(0,2,-15)]:
		rock(w,at,Vector3(15,7,12))
	for x in [-55,55]:
		w.box(Vector3(x,4,3),Vector3(12,8,22),"786c4d"); w.box(Vector3(x,8.5,3),Vector3(15,1,24),"c7bd93")
		hill(w,Vector3(x,0,48),Vector2(32,35),4)
static func hill(w: Node3D,at: Vector3,span: Vector2,height: float) -> void:
	var st=SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x in 8:
		for z in 8:
			for offset in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(0,1)]:
				var uv=(Vector2(x,z)+offset)/8
				st.add_vertex(Vector3((uv.x-.5)*span.x,sin(uv.x*PI)*sin(uv.y*PI)*height,(uv.y-.5)*span.y))
	st.generate_normals(); var mesh=MeshInstance3D.new(); mesh.mesh=st.commit(); mesh.position=at; w.add_child(mesh)
	var material=StandardMaterial3D.new(); material.albedo_color=Color("868970"); mesh.material_override=material
	var body=StaticBody3D.new(); body.collision_layer=1; mesh.add_child(body); var shape=CollisionShape3D.new(); shape.shape=mesh.mesh.create_trimesh_shape(); body.add_child(shape)
static func village(w: Node3D) -> void:
	w.box(Vector3(0,.04,0),Vector3(14,.08,148),"8e907e",false)
	for x in [-34,34]:
		for z in [-14,24]:
			w.box(Vector3(x,3,z),Vector3(15,6,12),"bcb395" if x<0 else "aaad93")
			roof(w,Vector3(x,7.1,z),Vector3(17,2.4,14),"785f50")
	for z in [-56,60]: hill(w,Vector3(25,0,z),Vector2(30,22),2)
	for side in [-1,1]:
		hill(w,Vector3(side*55,0,-33),Vector2(32,32),3.5)
		for z in [-50,0,51]: pine(w,Vector3(side*50,0,z),1.2)

# Static details only; no NPC managers or per-frame map scripts.
static func dress_map(w: Node3D,id: String) -> void:
	if w.arcade_mode=="shooter":
		for side in [-1,1]:
			w.box(Vector3(side*25,.08,0),Vector3(7,.16,64),"777d7a",false)
			w.sign_at("A" if side<0 else "B",Vector3(side*25,2.2,-31),100)
			for z in [-22,22]:
				crate(w,Vector3(side*18,.55,z),Vector3(2.3,1.1,1.3))
				w.box(Vector3(side*17,.7,z+1.4),Vector3(.9,1.4,.9),"41585c")
		if id=="courtyard":
			for side in [-1,1]:
				for z in [-28,28]: facade(w,Vector3(side*38,0,z),20,19)
				w.box(Vector3(side*19,.2,side*29),Vector3(7,.4,3),"ccc8b5")
				w.box(Vector3(side*19,.5,side*29),Vector3(6.4,.25,2.4),"536d4c",false)
				w.sign_at("КВАРТАЛ · "+("ЗАПАД" if side<0 else "ВОСТОК"),Vector3(side*38,4,-18.35),25)
			w.box(Vector3(0,1.1,0),Vector3(1.3,2.2,1.3),"c9cab7")
			for x in [-7,7]: bench(w,Vector3(x,0,0))
		elif id=="depot":
			for x in [-38,38]:
				for z in [-18,18]:
					w.box(Vector3(x,11.2,z),Vector3(2.8,1.3,2.8),"697d81",false)
				for z in [-16,-8,0,8,16]: w.box(Vector3(x+(-6.1 if x>0 else 6.1),7.6,z),Vector3(.15,2,3.8),"94afb3",false)
				w.sign_at("FFC LOGISTICS",Vector3(x,9,22.1),28)
			for x in [-5,5]:
				crate(w,Vector3(x,1,-22),Vector3(2.8,2,2.4))
				crate(w,Vector3(-x,1,22),Vector3(2.8,2,2.4))
		else:
			w.box(Vector3(0,.06,63),Vector3(145,.06,23),"3e7c91",false)
			for x in range(-60,61,12):
				w.box(Vector3(x,.55,51),Vector3(.35,1.1,.35),"d3bb72")
				w.box(Vector3(x+6,1.05,51),Vector3(12,.15,.15),"b5c1be",false)
			for x in [-12,12]:
				container(w,Vector3(x,5.1,-9),"ab7852")
			for z in [-42,42]:
				w.sign_at("PIER "+("01" if z<0 else "02"),Vector3(0,6,z+4.1),32)
				for x in [-8,0,8]: w.box(Vector3(x,4,z+4.1),Vector3(4,2,.2),"99b5b9",false)
	else:
		if id=="outpost":
			for z in range(-65,66,13):w.box(Vector3(0,.03,z),Vector3(10,.06,8),"787a73",false)
		if id=="village":
			for x in [-34,34]:
				for z in [-14,24]:
					facade(w,Vector3(x,0,z),15,12,2)
					w.box(Vector3(x+4,8,z),Vector3(1.3,3,1.5),"927968")
					for dx in [-4,4]:preload("res://game_tank_cover.gd").place(w,Vector3(x+dx,0,z-10),"fence")
			for x in [-61,61]:
				for z in [-59,-32,2,35,62]: pine(w,Vector3(x,0,z),1.0)
		elif id=="quarry":
			for x in [-55,55]:
				for z in [-6,2,10]: w.box(Vector3(x+(-6.1 if x>0 else 6.1),4,z),Vector3(.15,3,4),"3c555b",false)
				w.sign_at("QUARRY "+("WEST" if x<0 else "EAST"),Vector3(x,7.6,14.2),24)
			for x in [-45,45]:
				preload("res://game_tank_cover.gd").place(w,Vector3(x,0,59),"cargo")
				w.box(Vector3(x,8,65),Vector3(1.4,16,1.5),"9c884a"); w.box(Vector3(x-6,15,65),Vector3(16,1.4,2),"b7a264",false)
		else:
			for x in [-60,60]:
				facade(w,Vector3(x,0,-58),14,16,3)
				w.box(Vector3(x,11.5,-58),Vector3(3,1,3),"4f5f56",false)
			for at in [Vector3(-29,0,36),Vector3(28,0,12),Vector3(-28,0,-12),Vector3(30,0,-38)]:
				w.box(at+Vector3(0,2.1,4.1),Vector3(12,1.1,.1),"24342f",false)
			for x in [-60,60]:
				for z in [-15,20,53]: pine(w,Vector3(x,0,z),1.25)
		for side in [-1,1]:
			w.sign_at("БАЗА · "+("СЕВЕР" if side<0 else "ЮГ"),Vector3(side*10,2,side*67),28)
	# One material per colour/pattern shared across all buildings.
	var surfaces={}
	for child in w.get_children():
		if not child is MeshInstance3D or not child.mesh is BoxMesh or not child.material_override is StandardMaterial3D: continue
		var original: StandardMaterial3D=child.material_override
		var style=3 if child.mesh.size.y<.2 else (1 if child.mesh.size.y>5 else 0)
		if child.mesh.size.x>130 and child.mesh.size.z>130: style=4
		if id in ["depot","docks"] and child.mesh.size.y>3: style=2
		if w.arcade_mode=="tank" and child.mesh.size.y<.2: style=4
		var key=original.albedo_color.to_html()+str(style)
		if not surfaces.has(key):
			var material=ShaderMaterial.new(); material.shader=preload("res://game_arcade_surface.gdshader")
			material.set_shader_parameter("paint",original.albedo_color); material.set_shader_parameter("pattern",style); surfaces[key]=material
		child.material_override=surfaces[key]
		if child.mesh.size.y<.2: child.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
static func facade(w: Node3D,at: Vector3,width: float,depth: float,floors=3) -> void:
	for level in floors:
		for x in range(-int(width*.5)+3,int(width*.5)-1,4):
			for side in [-1,1]:
				var window=at+Vector3(x,2+level*2.8,side*(depth*.5+.06))
				w.box(window,Vector3(1.7,1.8,.13),"41616b",false)
				w.box(window+Vector3(0,-.96,.1*side),Vector3(2,.16,.38),"ddd5bd",false)
	for side in [-1,1]:
		w.box(at+Vector3(0,1.4,side*(depth*.5+.12)),Vector3(2.4,2.8,.22),"3d4d4d",false)
		w.box(at+Vector3(0,2.95,side*(depth*.5+.35)),Vector3(3.2,.24,1),"c3b49b",false)
static func crate(w: Node3D,at: Vector3,span: Vector3) -> void:
	w.box(at,span,"9a7c57")
	for x in [-1,1]: w.box(at+Vector3(x*span.x*.35,0,span.z*.51),Vector3(.12,span.y,.08),"d0b48a",false)
static func bench(w: Node3D,at: Vector3) -> void:
	w.box(at+Vector3(0,.55,0),Vector3(2,.15,.65),"806a4b")
	for x in [-.75,.75]: w.box(at+Vector3(x,.26,0),Vector3(.12,.52,.6),"485c5c",false)
static func fence(w: Node3D,at: Vector3,width: float) -> void:
	for x in range(-int(width*.5),int(width*.5)+1,2): w.box(at+Vector3(x,.6,0),Vector3(.18,1.2,.18),"ab9877",false)
	for y in [.4,.9]: w.box(at+Vector3(0,y,0),Vector3(width,.12,.12),"ab9877",false)
static func pine(w: Node3D,at: Vector3,scale: float) -> void:
	w.box(at+Vector3(0,1.5*scale,0),Vector3(.45,3,.45)*scale,"6e624e")
	for level in 3:
		var tree=MeshInstance3D.new(); var cone=CylinderMesh.new(); cone.top_radius=0; cone.bottom_radius=(2.1-level*.45)*scale; cone.height=3*scale; cone.radial_segments=8
		tree.mesh=cone; tree.position=at+Vector3.UP*(3+level*1.5)*scale
		var material=StandardMaterial3D.new(); material.albedo_color=Color("496b53") if level%2 else Color("55795a"); tree.material_override=material; w.add_child(tree)
static func roof(w: Node3D,at: Vector3,span: Vector3,color: String) -> void:
	var instance=MeshInstance3D.new(); var mesh=PrismMesh.new(); mesh.size=span; instance.mesh=mesh; instance.position=at
	var material=StandardMaterial3D.new(); material.albedo_color=Color(color); instance.material_override=material; w.add_child(instance)
	var body=StaticBody3D.new(); body.collision_layer=1; instance.add_child(body); var shape=CollisionShape3D.new(); shape.shape=mesh.create_convex_shape(); body.add_child(shape)
static func rock(w: Node3D,at: Vector3,span: Vector3) -> void:
	var sphere=SphereMesh.new(); sphere.radius=.5; sphere.height=1; sphere.radial_segments=7; sphere.rings=4
	var surface=SurfaceTool.new(); surface.append_from(sphere,0,Transform3D(Basis.from_scale(span),Vector3.ZERO)); var instance=MeshInstance3D.new(); instance.mesh=surface.commit(); instance.position=at
	var material=StandardMaterial3D.new(); material.albedo_color=Color("838779"); instance.material_override=material; w.add_child(instance)
	var body=StaticBody3D.new(); body.collision_layer=1; instance.add_child(body); var shape=CollisionShape3D.new(); shape.shape=instance.mesh.create_convex_shape(); body.add_child(shape)
static func batch_static(w: Node3D) -> void:
	var groups={}; var covers: Array[Rect2]=[]
	var obstacles: Array[Rect2] = []
	for child in w.get_children():
		if not child is MeshInstance3D or not child.mesh is BoxMesh: continue
		var key=child.material_override.get_instance_id()
		if not groups.has(key): groups[key]=[]
		groups[key].append(child)
		if child.mesh.size.y>1 and child.position.y<9:
			var p=Vector2(child.position.x,child.position.z); var extent=Vector2(child.mesh.size.x,child.mesh.size.z)
			covers.append(Rect2(p-extent*.5,extent))
		if w.arcade_mode=="shooter" and child.get_child_count()>0 and child.position.y-child.mesh.size.y*.5<1.7 and child.position.y+child.mesh.size.y*.5>.36:
			var extent = Vector2(child.mesh.size.x, child.mesh.size.z)
			obstacles.append(Rect2(Vector2(child.position.x, child.position.z) - extent*.5, extent))
	w.set_meta("arcade_covers",covers)
	if w.arcade_mode=="shooter": w.shooter_tactics.build(obstacles)
	for group in groups.values():
		var mm=MultiMesh.new(); mm.transform_format=MultiMesh.TRANSFORM_3D; mm.mesh=BoxMesh.new(); mm.instance_count=group.size()
		var instance=MultiMeshInstance3D.new(); instance.name="StaticArenaBatch_%d"%group[0].material_override.get_instance_id(); instance.multimesh=mm; instance.material_override=group[0].material_override; w.add_child(instance)
		for i in group.size():
			var item=group[i]; mm.set_instance_transform(i,Transform3D(item.basis*Basis.from_scale(item.mesh.size),item.position))
			for collision in item.get_children(): collision.reparent(w,true)
			item.free()
