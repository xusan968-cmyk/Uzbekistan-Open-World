extends RefCounted
# (lateral, height, longitudinal) in hull space. One shared texture per vehicle type.
const FIT=[Vector3(1.53,.93,1.64),Vector3(1.54,.99,1.73),Vector3(1.438,1.02,1.51),Vector3(1.49,1.05,1.46)]
static var panels={}

static func star(img:Image,centre:Vector2,r:float,rot:float):
	var points=PackedVector2Array()
	for i in 10:points.append(centre+Vector2.UP.rotated(rot+i*PI/5.)*(r if i%2==0 else r*.382))
	for y in range(floori(centre.y-r),ceili(centre.y+r)):
		for x in range(floori(centre.x-r),ceili(centre.x+r)):
			if Geometry2D.is_point_in_polygon(Vector2(x+.5,y+.5),points):img.set_pixel(x,y,Color("ffdf24"))

static func fabric(model:int)->ImageTexture:
	var img=Image.create(192,120,false,Image.FORMAT_RGBA8)
	img.fill(Color("191e1c"))
	match model:
		0,3:
			var stripes=["fafafa","1651ad","d62d34"] if model==0 else ["101015","d81a25","ffcb14"]
			for i in 3:img.fill_rect(Rect2i(6,6+i*36,180,36),Color(stripes[i]))
		1:
			for i in 13:
				var y=6+roundi(i*108./13.)
				img.fill_rect(Rect2i(6,y,180,6+roundi((i+1)*108./13.)-y),Color("b42038") if i%2==0 else Color.WHITE)
			img.fill_rect(Rect2i(6,6,76,58),Color("213764"))
			for i in 9:
				for j in (6-i%2):img.fill_rect(Rect2i(11+j*12+(i%2)*6,10+i*6,3,3),Color.WHITE)
		2:
			img.fill_rect(Rect2i(6,6,180,108),Color("de251d"))
			var c=Vector2(36,34)
			star(img,c,17.,0.)
			for p in [Vector2(65,16),Vector2(77,27),Vector2(77,44),Vector2(65,56)]:
				star(img,p,6.,(c-p).angle()+PI*.5)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func mount(hull:Node3D,model:int):
	if not panels.has(model):
		var mesh=QuadMesh.new()
		mesh.size=Vector2(.61,.38)
		var paint=StandardMaterial3D.new()
		paint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.albedo_texture=fabric(model)
		paint.albedo_color=Color("dededc")
		mesh.material=paint
		panels[model]=mesh
	for side in [-1.,1.]:
		var badge=MeshInstance3D.new()
		badge.name="FlagL" if side<0. else "FlagR"
		badge.mesh=panels[model]
		badge.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		badge.position=FIT[model]*Vector3(side,1,1)
		badge.rotation.y=side*PI*.5
		badge.visibility_range_end=64.
		hull.add_child(badge)
