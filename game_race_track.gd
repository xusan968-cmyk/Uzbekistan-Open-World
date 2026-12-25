extends Node3D
## Uniform samples shared by the road, AI, marshal sectors and minimap.
const HALF=9.0
const UP=Vector3.UP
var pts=PackedVector3Array()
var fronts=PackedVector3Array()
var step: float
var length_m: float
var sunset=false
var shapes={}
var random=RandomNumberGenerator.new()

func build(id: String):
	sunset=id=="sunset"
	random.seed=513
	var knots=[Vector3(0,0,0),Vector3(0,0,-128),Vector3(90,0,-206),Vector3(239,0,-178),Vector3(281,0,-73),Vector3(177,0,28),Vector3(208,0,159),Vector3(69,0,198),Vector3(0,0,106)]
	if sunset:
		knots=[Vector3(0,0,0),Vector3(0,0,-140),Vector3(-84,0,-240),Vector3(-255,0,-200),Vector3(-298,0,-91),Vector3(-162,0,-16),Vector3(-192,0,93),Vector3(-306,0,155),Vector3(-234,0,255),Vector3(-57,0,226),Vector3(0,0,132)]
	var path=Curve3D.new()
	path.bake_interval=1.0
	for i in knots.size()+1:
		var k=i%knots.size()
		var tangent=(knots[(k+1)%knots.size()]-knots[k-1])/6.0
		path.add_point(knots[k],-tangent,tangent)
	length_m=path.get_baked_length()
	var count=ceili(length_m/4.0)
	step=length_m/count
	for i in count:pts.append(path.sample_baked(i*step,true))
	for i in count:fronts.append((pts[(i+1)%count]-pts[i-1]).normalized())
	light()
	var floor_body=StaticBody3D.new()
	var shape=CollisionShape3D.new()
	shape.shape=BoxShape3D.new()
	shape.shape.size=Vector3(1300,1,1300)
	floor_body.add_child(shape);floor_body.position.y=-.5;add_child(floor_body)
	block(Vector3(0,-.16,0),Vector3(1450,.26,1450),"768850" if not sunset else "858160")
	road()
	decor()
	batch()

func center(distance: float) -> Vector3:
	var f=fposmod(distance,length_m)/step
	var i=floori(f)%pts.size()
	return pts[i].lerp(pts[(i+1)%pts.size()],f-floorf(f))

func heading(d: float) -> Vector3:
	return (center(d+4)-center(d-4)).normalized()

func lane(d: float,x: float) -> Vector3:
	return center(d)+heading(d).cross(UP)*x

# Search only near the previous segment. No shortcut credit across the infield.
func project(p: Vector3,d: float) -> float:
	var best=INF
	var result=d
	var idx=floori(d/step)
	for k in range(idx-2,idx+3):
		var a=pts[posmod(k,pts.size())]
		var v=pts[posmod(k+1,pts.size())]-a
		var t=clampf((p-a).dot(v)/v.length_squared(),0,1)
		var error=p.distance_squared_to(a+v*t)
		if error<best:
			best=error;result=(k+t)*step
	return result

func light():
	var env=WorldEnvironment.new()
	var e=Environment.new()
	var sky=Sky.new()
	var dome=ProceduralSkyMaterial.new()
	dome.sky_top_color=Color("344473" if sunset else "216db9")
	dome.sky_horizon_color=Color("ffc790" if sunset else "caf2ff")
	dome.sky_curve=.22
	sky.sky_material=dome;e.sky=sky;e.background_mode=Environment.BG_SKY
	e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color=Color("d0ddff");e.ambient_light_energy=.38
	e.tonemap_mode=Environment.TONE_MAPPER_FILMIC;e.tonemap_exposure=.85
	e.fog_enabled=true;e.fog_density=.00165;e.fog_sky_affect=.08
	e.fog_light_color=dome.sky_horizon_color;e.fog_light_energy=.58
	env.environment=e;add_child(env)
	var sun=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-22 if sunset else -48,32,0)
	sun.light_color=Color("ffb979" if sunset else "ffefd0")
	sun.light_energy=.58;sun.shadow_enabled=true;sun.directional_shadow_max_distance=65
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(sun)

func block(p: Vector3,s: Vector3,c: String,yaw=0.,kind="box"):
	if not shapes.has(kind):shapes[kind]=[]
	shapes[kind].append([Transform3D(Basis(UP,yaw).scaled_local(s),p),Color(c)])

func batch():
	for kind in shapes:
		var list=shapes[kind]
		var mm=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_colors=true
		if kind=="box":mm.mesh=BoxMesh.new()
		else:
			var pine=CylinderMesh.new()
			pine.top_radius=0;pine.bottom_radius=.5;pine.height=1;pine.radial_segments=7;pine.rings=0
			mm.mesh=pine
		mm.instance_count=list.size()
		for i in list.size():
			mm.set_instance_transform(i,list[i][0]);mm.set_instance_color(i,list[i][1])
		var node=MultiMeshInstance3D.new()
		node.multimesh=mm;node.material_override=paint()
		add_child(node)
	shapes.clear()

func paint():
	var mat=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true;mat.vertex_color_is_srgb=true;mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	return mat

func road():
	var mesh=SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES);mesh.set_normal(UP)
	var edges=[-11.,-9.65,-9.,-8.82,-4.5,0.,4.5,8.82,9.,9.65,11.]
	for i in pts.size():
		var j=(i+1)%pts.size()
		var r=fronts[i].cross(UP)
		var r2=fronts[j].cross(UP)
		var stripe="e84533" if i%2==0 else "fff6df"
		var colors=["707779",stripe,"ffffff","393f49","353b45","353b45","393f49","ffffff",stripe,"707779"]
		for k in colors.size():
			mesh.set_color(Color(colors[k]))
			for p in [pts[i]+r*edges[k],pts[i]+r*edges[k+1],pts[j]+r2*edges[k+1],pts[i]+r*edges[k],pts[j]+r2*edges[k+1],pts[j]+r2*edges[k]]:
				mesh.add_vertex(p)
		var d=i*step
		var yaw=atan2(-fronts[i].x,-fronts[i].z)
		if i%3==1:block(pts[i]+UP*.012,Vector3(.15,.014,3.3),"e8eada",yaw)
		var bend=fronts[i].cross(fronts[(i+6)%pts.size()]).y
		for side in [-1,1]:
			var a=pts[i]+r*10.9*side
			var b=pts[j]+r2*10.9*side
			block((a+b)*.5+UP*.47,Vector3(.36,.98,a.distance_to(b)+.09),"24364b" if i%6<4 else "ff9733",atan2(a.x-b.x,a.z-b.z))
			if absf(bend)>.21 and side*bend>0 and i%4==0:
				var sign_pos=a+UP*2
				block(sign_pos,Vector3(3.2,2.1,.15),"162337",yaw)
				for v in [-1,1]:
					var bar=Basis(UP,yaw)*Basis(Vector3.BACK,side*v*.6)
					shapes.box.append([Transform3D(bar.scaled_local(Vector3(1.35,.38,.2)),sign_pos+UP*v*.37),Color("ffbd33")])
			if i%9==0 and absf(bend)<.22:
				var pole=a+UP*4.6
				block(pole,Vector3(.14,9.2,.14),"34404a")
				block(pole+UP*4.6-r*side,Vector3(2.4,.14,.42),"fff1bd",yaw)
			if i%3==0 and absf(pts[i].x)>14:
				var tree=a+r*side*random.randf_range(4,16)
				var h=random.randf_range(5,12)
				block(tree+UP*1.3,Vector3(.4,2.6,.4),"674934")
				block(tree+UP*(h*.34+1.5),Vector3(4.6,h*.68,4.6),"204e40",0,"cone")
				block(tree+UP*(h*.61+1.5),Vector3(3.8,h*.78,3.8),"26604b" if i%2 else "4a804a",0,"cone")
	mesh.index()
	var node=MeshInstance3D.new();node.mesh=mesh.commit();node.material_override=paint()
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(node)

func decor():
	for i in 24:
		for row in 3:
			block(Vector3((i-11.5)*.75,.025,row*.75),Vector3(.75,.02,.75),"fbf9e8" if (i+row)%2 else "151a24")
	for side in [-1,1]:
		block(Vector3(9.8*side,3.7,0),Vector3(.68,7.4,.74),"182337")
		for k in 7:
			var p=Vector3(side*12.3,0,k*10-35)
			block(p+UP*4,Vector3(.1,8,.1),"1e3044")
			block(p+UP*6.5,Vector3(.18,3,1.25),"ff9238" if k%2 else "3fdccb")
	block(UP*6.4,Vector3(20.4,2,.6),"101d31")
	block(UP*5.45,Vector3(20.4,.12,.69),"ffc24c")
	var title=Label3D.new();title.text="F F C    /    R A C I N G";title.pixel_size=.018;title.font_size=76
	title.position=Vector3(0,6.45,.33);title.modulate=Color("ffdd94");add_child(title)
	for row in 8:
		block(Vector3(-14-row,1+row*.54,0),Vector3(1,2+row*1.08,64),"384455")
		for seat in 32:
			block(Vector3(-14-row,2.29+row*1.08,seat*2-31),Vector3(.85,.58,1.8),["1b929d","ffd275","fb6a36"][(seat/5+row/3)%3])
	block(Vector3(-18,12,0),Vector3(14,.45,67),"ebebde")
	for z in [-30,-10,10,30]:block(Vector3(-22,6,z),Vector3(.45,12,.45),"364756")
	for i in 10:
		var p=Vector3(21,0,i*9-40)
		block(p+UP*3.6,Vector3(13,7.2,8.98),"e3d3bb")
		block(p+UP*5.45,Vector3(13.15,2.3,8.6),"28526b")
		block(p+UP*1.8,Vector3(13.18,3.6,7.8),"485863")
		block(p+UP*7.45,Vector3(15,.5,9),"ef6c32")
	for i in 64:
		var p=Vector3(sin(i*TAU/64),0,cos(i*TAU/64))*random.randf_range(530,640)
		block(p+Vector3(0,-46,0),Vector3(390,random.randf_range(94,245),315),"686e82" if sunset else "7997a2",i,"cone")
		if sunset or i%3==0:
			var h=random.randf_range(17,68)
			p*=.74
			block(p+UP*h*.5,Vector3(24,h,24),"536581" if i%2 else "bb9a87")
			for k in range(1,int(h/4)):block(p+UP*k*4,Vector3(24.4,1.8,24.4),"ffd38b" if k%4==0 else "304462")
