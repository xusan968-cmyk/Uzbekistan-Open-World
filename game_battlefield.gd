extends RefCounted
const Maps = preload("res://game_arcade_maps.gd")
const SPAN = 320
const STEP = 4

static func bump(x:float,z:float,cx:float,cz:float,rx:float,rz:float)->float:
	var q=Vector2((x-cx)/rx,(z-cz)/rz).length_squared()
	return maxf(0,1-q)**2

static func height(x:float,z:float,id:String)->float:
	var h=0.
	for signum in [-1.,1.]:
		h+=bump(x,z,106*signum,-28*signum,42,61)*(13 if id=="quarry" else 9)
		h+=bump(x,z,90*signum,81*signum,39,45)*(8 if id=="village" else 11)
		h+=bump(x,z,36*signum,87*signum,36,23)*4.2
		h-=bump(x,z,71*signum,-73*signum,24,43)*3.0
	h+=smoothstep(131,163,maxf(absf(x),absf(z)))*(10+3*sin(.09*x+.07*z))
	# Twin shallow river bends on the flanks. Vehicles can ford them.
	if id!="quarry":
		var inlet=bump(absf(x)+sin(z*.10)*3.,z,138.,0.,21.,55.)
		h=lerpf(h,-1.15,smoothstep(.03,.68,inlet))
	return h

static func build(w:Node3D,id:String):
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ground=Color("948274") if id=="quarry" else Color("627744") if id=="village" else Color("75774e")
	var stride=SPAN/STEP+1
	var chart=Image.create(stride,stride,false,Image.FORMAT_RGB8)
	for zi in stride:
		for xi in stride:
			var x=xi*STEP-160
			var z=zi*STEP-160
			var h=height(x,z,id)
			var noise=sin(x*.14+z*.11)*.05+cos(z*.12-x*.053)*.044
			var road=minf(absf(x-4.*sin(z*.044)),absf(absf(x)-66.-5.*cos(z*.079)))
			road=minf(road,absf(absf(z)-106+4.*sin(x*.055)))
			var stone=Color("787875") if id=="quarry" else Color("828060")
			var soil=Color("bca588") if id=="quarry" else Color("9a8668")
			var tint=ground.lerp(stone,smoothstep(1.,10.,h)).lerp(soil,1.-smoothstep(2.,6.,road))
			tint=tint.lerp(Color("504d3f"),clampf(-h*.14,0.,.38))
			st.set_uv(Vector2(x,z)/6.)
			# Reuse the same height samples and roads for a single static radar texture.
			var base=Color("574d41") if id=="quarry" else Color("354e40")
			var shade=base.lerp(Color("9a8055"),clampf(h/12.,0.,1.))
			if h<0:shade=base.lerp(Color("1d3036"),-h/3.)
			if h>2 and fmod(h,3.)<.85:shade=shade.darkened(.22)
			if h<-.39 and absf(x)>115 and absf(z)<55:shade=Color("355d71")
			chart.set_pixel(xi,zi,shade.lerp(Color("998f76"),1.-smoothstep(1.,5.,road)))
			st.set_color((tint*(1.+noise)).srgb_to_linear())
			st.add_vertex(Vector3(x,h,z))
			if xi>0 and zi>0:
				var p=zi*stride+xi
				for j in [p-stride-1,p-stride,p,p-stride-1,p,p-1]:st.add_index(j)
	w.set_meta("terrain_chart",ImageTexture.create_from_image(chart))
	st.generate_normals()
	var field=MeshInstance3D.new()
	field.name="BattleTerrain"
	field.mesh=st.commit()
	var paint=StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo=true
	paint.roughness=1.
	# One small, seamless mipmapped tile. No noise evaluations during rendering.
	var grain=Image.create(128,128,false,Image.FORMAT_L8)
	var rng_tile=RandomNumberGenerator.new()
	rng_tile.seed=542
	for y in 128:
		for x in 128:
			var luma=.89+.041*sin(x*TAU/32.+sin(y*TAU/16.))+.038*cos(y*TAU/8.+sin(x*TAU/32.))+rng_tile.randf_range(-.14,.1)
			grain.set_pixel(x,y,Color(luma,luma,luma))
	grain.generate_mipmaps()
	paint.albedo_texture=ImageTexture.create_from_image(grain)
	field.material_override=paint
	w.add_child(field)
	field.create_trimesh_collision()
	# Retain the centre of each map, with open flanking roads on either side.
	if id=="village": Maps.village(w)
	elif id=="quarry": Maps.quarry(w)
	else: Maps.outpost(w)
	Maps.dress_map(w,id)
	var rng=RandomNumberGenerator.new()
	rng.seed=1786+id.length()
	for side in [-1,1]:
		for i in 2:
			var wall=w.box(Vector3(159*side,6,0) if i==0 else Vector3(0,6,159*side),Vector3(2,38,321) if i==0 else Vector3(321,38,2),"574f48")
			wall.hide()
			for child in wall.get_children():child.reparent(w,true)
			wall.free()
		for point in [Vector2(13,66),Vector2(-16,39),Vector2(49,19),Vector2(-69,38),Vector2(77,-9),Vector2(-9,92),Vector2(44,105),Vector2(-15,-7)]:
			var loc=point*side
			var kind="cargo" if point.x in [13.,-69.,-9.,-15.] else ("wall" if absf(point.x)>40 else "fence")
			var h=height(loc.x,loc.y,id)
			preload("res://game_tank_cover.gd").place(w,Vector3(loc.x,h,loc.y),kind,.16 if point.x>0 else -.24)
		for v in [Vector2(84,14),Vector2(-111,81),Vector2(-126,-24),Vector2(52,110),Vector2(123,67),Vector2(-65,-48)]:
			var pos=v*side
			var at=Vector3(pos.x,height(pos.x,pos.y,id),pos.y)
			if id=="quarry" or absf(v.x)>115:Maps.rock(w,at+Vector3.UP,Vector3(12,8,11))
			else:
				w.box(at+Vector3.UP*.86,Vector3(14,3.9,5),"666b56")
				w.box(at+Vector3.UP*3,Vector3(15,.5,6),"a99c7e",false)
				w.box(at+Vector3.UP*2.2,Vector3(12,.48,5.1),"232c2f",false)
		for j in 14:
			var x=side*rng.randf_range(102,146)
			var z=rng.randf_range(-140,140)
			if absf(x)>116 and absf(z)<52:continue
			Maps.pine(w,Vector3(x,height(x,z,id)-.24,z),rng.randf_range(.8,1.7))
	Maps.batch_static(w)
	scenery(w,id,rng,paint.albedo_texture)

# Shared terrain detail, with one draw call per vegetation type.
static func scenery(w:Node3D,id:String,rng:RandomNumberGenerator,detail:Texture2D):
	var mat=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.albedo_texture=detail
	mat.roughness=.97
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	var ridge=SurfaceTool.new()
	ridge.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count=144
	for belt in 2:
		var start=belt*(count+1)*9
		for i in range(count+1):
			var a=TAU*(i%count)/count
			var rim=Vector3(sin(a),0,cos(a))
			var relief=sin(a*8.+belt)*.25+cos(a*21.+.7)*.15+sin(a*45.)*.09
			var peak_y=(54. if belt==0 else 127.)*(.81+relief)
			for j in 9:
				var t=j*.125
				var distance=(158./maxf(absf(rim.x),absf(rim.z)) if belt==0 else 282.)+t*84.
				var p=rim*(distance+cos(a*19.+t)*t*9.)
				p.y=lerpf(-5.,peak_y,t)+sin(a*56.+3.*t)*6.*t*(1.-t)
				var tint=Color("435543").lerp(Color("636d6a"),smoothstep(7.,37.,p.y)) if belt==0 else Color("647987").lerp(Color("b9c4c2"),smoothstep(87.,142.,p.y))
				tint=tint.lightened(maxf(0.,relief)*.16)
				ridge.set_color(tint.srgb_to_linear())
				ridge.set_uv(Vector2(a*35.,t*4.))
				ridge.add_vertex(p)
				if i>0 and j>0:
					var n=start+i*9+j
					for index in [n-10,n-1,n,n-10,n,n-9]:ridge.add_index(index)
	ridge.generate_normals()
	var mountains=MeshInstance3D.new()
	mountains.mesh=ridge.commit()
	mountains.material_override=mat
	mountains.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	w.add_child(mountains)
	if id!="quarry":
		for side in [-1,1]:
			var water=MeshInstance3D.new()
			var surface=PlaneMesh.new()
			surface.size=Vector2(41,106)
			water.mesh=surface
			water.position=Vector3(138*side,-.37,0)
			var reflection=StandardMaterial3D.new()
			reflection.albedo_color=Color("568398")
			reflection.albedo_texture=detail
			reflection.uv1_scale=Vector3(3.,22.,1.)
			reflection.roughness=.29
			water.material_override=reflection
			water.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			w.add_child(water)
	for forest in [true,false]:
		var proto=SurfaceTool.new()
		proto.begin(Mesh.PRIMITIVE_TRIANGLES)
		if forest:
			for layer in 9:
				var r=1.68-layer*.145
				var y=layer*.79
				for branch in 12:
					var a=branch*TAU/12.+layer*.35
					var b=a+TAU/12.
					var foot=Vector3(r*cos(a),y+rng.randf_range(-.26,.14),r*sin(a))
					var tip=Vector3(.07,y+2.1,0)
					var next=Vector3(r*cos(b),y+.04,r*sin(b))
					for vertex in [foot,tip,next]:
						proto.set_color(Color("1f382e").lerp(Color("567049"),(layer+1)/12.+rng.randf_range(0,.2)).srgb_to_linear())
						proto.set_uv(Vector2(vertex.x,vertex.y))
						proto.add_vertex(vertex)
		else:
			for blade in 8:
				var p=Vector3(rng.randf_range(-.4,.4),-.025,rng.randf_range(-.4,.4))
				var sway=Vector3(cos(blade),0,sin(blade))*.095
				for v in [p-sway,p+Vector3(.07,rng.randf_range(.13,.42),.12),p+sway]:
					proto.set_color((Color("9b8b57") if id=="quarry" else Color("788847")).lerp(Color("39412e"),.68 if v.y<0 else .04).srgb_to_linear())
					proto.set_uv(Vector2(v.x,v.z))
					proto.add_vertex(v)
		proto.generate_normals()
		var instances=MultiMesh.new()
		instances.transform_format=MultiMesh.TRANSFORM_3D
		instances.mesh=proto.commit()
		instances.instance_count=156 if forest else 2300
		var accepted=0
		for trial in range(instances.instance_count*(12 if forest else 2)):
			if accepted>=instances.instance_count:break
			var x=rng.randf_range(-156,156)
			var z=rng.randf_range(-156,156)
			if forest and maxf(absf(x),absf(z))<145.:continue
			if not forest and (absf(x)<8 or absf(absf(x)-66.)<7 or absf(absf(z)-106)<7):continue
			var y=height(x,z,id)
			if y<-.3:continue
			var mag=rng.randf_range(.68,1.63)
			var basis=Basis(Vector3.UP,rng.randf_range(-PI,PI)).scaled(Vector3.ONE*mag)
			instances.set_instance_transform(accepted,Transform3D(basis,Vector3(x,y-.16 if forest else y,z)))
			accepted+=1
		instances.visible_instance_count=accepted
		var cluster=MultiMeshInstance3D.new()
		cluster.multimesh=instances
		cluster.material_override=mat
		cluster.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		w.add_child(cluster)
