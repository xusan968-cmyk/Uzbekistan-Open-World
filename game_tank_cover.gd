extends StaticBody3D
## Indexed per match. Broken panels stay in the roster for late joiners.
var index:int
var broken=false
var style:String
var span:Vector3
var geometry:MeshInstance3D
const DIMS={"fence":Vector3(8,1.5,.28),"cargo":Vector3(3.8,2.55,2.05),"wall":Vector3(6,2.2,.55)}
const DUST={"fence":"9b774d","cargo":"886444","wall":"8c8476"}

static func place(w:Node3D,at:Vector3,kind:String,angle:float=0.):
	var item=load("res://game_tank_cover.gd").new() # One collider per panel.
	item.index=w.breakables.size()
	item.style=kind
	item.span=DIMS[kind]
	item.name="Cover_"+str(item.index)
	item.rotation.y=angle
	item.position=at+Vector3.UP*(item.span.y*.5-.06)
	item.collision_layer=preload("res://game_motion.gd").WORLD
	item.collision_mask=0
	w.breakables.append(item)
	w.add_child(item)
	var shape=CollisionShape3D.new()
	shape.shape=BoxShape3D.new()
	shape.shape.size=item.span
	item.add_child(shape)
	item.build_mesh()

func block(st:SurfaceTool,at:Vector3,dims:Vector3,tint:String,angle:float=0.):
	var cube=BoxMesh.new()
	cube.size=dims
	var data=cube.get_mesh_arrays()
	var basis=Basis(Vector3.BACK,angle)
	var c=Color(tint).srgb_to_linear()
	for i in data[Mesh.ARRAY_INDEX]:
		st.set_color(c)
		st.set_normal(basis*data[Mesh.ARRAY_NORMAL][i])
		st.add_vertex(at+basis*data[Mesh.ARRAY_VERTEX][i])

func build_mesh():
	var game=get_parent()
	geometry=MeshInstance3D.new()
	add_child(geometry)
	var key="cover_"+style
	if game.has_meta(key):
		geometry.mesh=game.get_meta(key)
		return
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	match style:
		"fence":
			for x in [-3.8,0,3.8]:
				block(st,Vector3(x,0,0),Vector3(.22,1.6,.19),"664835")
			for y in [-.38,.05,.48]:
				block(st,Vector3(0,y,.10),Vector3(8,.26,.1),"ab8054")
		"cargo":
			for x in [-.96,.96]:
				block(st,Vector3(x,0,0),Vector3(1.88,2.55,1.91),"85593b")
				for dx in [-.82,.82]:
					block(st,Vector3(x+dx,0,0),Vector3(.14,2.57,2.06),"d7b481")
				for y in [-1.1,1.1]:
					block(st,Vector3(x,y,0),Vector3(1.9,.16,2.04),"c09566")
				for side in [-1,1]:
					block(st,Vector3(x,0,side*.98),Vector3(2.65,.16,.065),"c09566",.94)
		"wall":
			block(st,Vector3.ZERO,Vector3(6,2.15,.45),"b39c84")
			block(st,Vector3(0,1.09,0),Vector3(6.05,.14,.58),"ddd3bd")
			for x in [-2.77,0,2.77]:
				block(st,Vector3(x,0,0),Vector3(.45,2.3,.59),"907968")
	var mat=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.roughness=.93
	st.set_material(mat)
	geometry.mesh=st.commit()
	game.set_meta(key,geometry.mesh)

func break_cover(effects:bool=true):
	if broken:return
	broken=true
	collision_layer=0
	geometry.hide()
	var game=get_parent()
	game.destroyed_cover|=1<<index
	if not effects or DisplayServer.get_name()=="headless":return
	# Six short-lived cosmetic chunks. No rigid bodies left in the driving lane.
	var piece=BoxMesh.new()
	piece.size=Vector3(span.x*.16,span.y*.16,span.z*.44)
	var paint=StandardMaterial3D.new()
	paint.albedo_color=Color(DUST[style])
	piece.material=paint
	for i in 6:
		var bit=MeshInstance3D.new()
		bit.mesh=piece
		bit.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(bit)
		bit.position=Vector3((i-2.5)*span.x/6.,.15,0)
		var fall=bit.position+Vector3((i-2.5)*.31,-span.y*.5,(1. if i%2 else -1.)*(.7+i*.17))
		var tw=bit.create_tween()
		tw.tween_property(bit,"position",bit.position.lerp(fall,.5)+Vector3.UP*(1.+i*.1),.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(bit,"rotation",Vector3(.6*i,1.7,1.2*i),.47)
		tw.tween_property(bit,"position",fall,.31).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(bit,"scale",Vector3.ZERO,.36)
		tw.tween_callback(bit.queue_free)
