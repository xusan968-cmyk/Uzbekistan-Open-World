extends "res://city_builder.gd"

const SEGMENTS = 64
var stand_faces = PackedVector3Array()

func install(site: Dictionary) -> void:
	name = "IstiqlolStadium"
	origin = Vector3(site.center[0],.08,site.center[1]); yaw = site.yaw
	palette.merge({"seat_blue":"168bc8","seat_green":"328a64","arena_white":"eceee8","track":"ad5d4d",
		"turf":"448354","turf_light":"50925d","glass_arena":"125b87","arena_ink":"173f9b","arena_stone":"986b50",
		"arena_silver":"b8c8c8","arena_canopy":"9b522d","arena_path":"dddccf"})
	mat("glass_arena").metallic = .48; mat("glass_arena").roughness = .22
	solid_box(Vector3(0,-.08,0),Vector3(234,.16,163),"arena_path")
	band(Vector2(60,38),Vector2(91,53),.025,.025,"track")
	box(Vector3(0,.02,0),Vector3(site.length+.7,.04,site.width+.7),"turf")
	for stripe in 11:
		if stripe%2==0: box(Vector3((stripe-5)*site.length/11,.045,0),Vector3(site.length/11,.008,site.width),"turf_light")
	# Terraces share one static collision mesh; individual chairs are MultiMesh visuals.
	# Close the exposed underside, leaving the central entrance tunnels open.
	band(Vector2(91,53),Vector2(91,53),0,1.2,"arena_white",true,true)
	for row in 15:
		var edge = Vector2(91,53)+Vector2.ONE*(1.45*(row+1))
		band(edge,edge,0,1.77+row*.57,"arena_white",true,true)
	for row in 15:
		var inner = Vector2(91,53)+Vector2(1.45,1.45)*row
		var height = 1.2+row*.57
		band(inner,inner+Vector2(1.45,1.45),height,height,"concrete",true,true)
		band(inner+Vector2(1.45,1.45),inner+Vector2(1.45,1.45),height,height+.57,"arena_white",true,true)
		seats(row,inner+Vector2(.62,.62),height)
	for i in SEGMENTS:
		var a = TAU*(i+.5)/SEGMENTS
		var p = ellipse(a,Vector2(114.5,76.5),5.5)
		var tangent = (ellipse(a+.01,Vector2(114.5,76.5),0)-ellipse(a-.01,Vector2(114.5,76.5),0)).normalized()
		var heading = atan2(-tangent.z,tangent.x)
		var length = ellipse(a-TAU/SEGMENTS*.5,Vector2(114.5,76.5),0).distance_to(ellipse(a+TAU/SEGMENTS*.5,Vector2(114.5,76.5),0))
		if not gate(i):
			# The glazed panels are solid too; former gaps between pillars are closed.
			solid(p,Vector3(length+.25,11,.8),heading)
			box(p,Vector3(length+.15,10.6,.65),"arena_white",heading)
			box(p+Vector3(0,.15,0),Vector3(length*.65,8.2,.70),"glass_arena",heading)
			box(p+Vector3.UP*5.2,Vector3(length+.4,.75,1.5),"arena_white",heading)
		if i%4==0 and not gate(i): aisle(a)
	for side in [-1,1]:
		facade(side)
		dugout(side,-15,21); dugout(side,15,13)
		for x in [-82,82]:
			cylinder(Vector3(x,14,side*69),.55,28,"metal",10)
			box(Vector3(x,28,side*69),Vector3(7.5,2.8,1.1),"dark")
			for lamp in 8: box(Vector3(x-3.2+lamp*.9,28,side*69+side*.6),Vector3(.6,2.1,.06),"lamp")
		box(Vector3(0,.025,side*99),Vector3(18,.05,40),"arena_path")
		for z in [91,108]:
			for x in [-14,14]: globe_lamp(Vector3(x,0,side*z))
		# Gate axis is retained so football entry and saved destinations still work.
		for x in [-2.2,2.2]: solid_box(Vector3(x,1.6,side*68),Vector3(.5,3.2,22),"arena_white")
		solid_box(Vector3(0,3.35,side*68),Vector3(4.9,.3,22),"arena_white")
		box(Vector3(0,.04,side*68),Vector3(4,.06,28),"arena_path")
	var body = StaticBody3D.new(); body.name = "StandTerracesCollision"; add_child(body)
	var collision = CollisionShape3D.new(); var shape = ConcavePolygonShape3D.new()
	shape.set_faces(stand_faces); shape.backface_collision = true; collision.shape = shape; body.add_child(collision)
	stand_faces.clear()
	box(Vector3(0,1.5,102),Vector3(5,3,.45),"arena_ink")
	sign_text("ФУТБОЛ · НЕФТЧИ",Vector3(0,1.7,102.25),4.6,Color.WHITE)
	flush(); batches.clear()
	for child in get_children():
		if child is MultiMeshInstance3D and ("seat_" in child.name or "turf" in child.name or "track" in child.name or "arena_silver" in child.name):
			child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if "seat_" in child.name: child.visibility_range_end = 240
	set_meta("osm_relation",6233447); set_meta("reference_revision",2)
	set_meta("pitch_length",site.length); set_meta("pitch_width",site.width)
	set_meta("continuous_wall_collision",true)

func facade(side: int) -> void:
	var z = side*78.2
	var rot = 0.0 if side>0 else PI
	# White front, blue curtain wall, six columns, three portals and arched wings.
	for x in [-17,17]: solid_box(Vector3(x,7.3,z),Vector3(30.4,14.6,1.0),"glass_arena")
	solid_box(Vector3(0,9.0,z),Vector3(3.6,11.2,1.0),"glass_arena")
	for x in [-56,56]: solid_box(Vector3(x,7.5,z),Vector3(48,15,2.0),"arena_white")
	for x in [-77,-67,-57,-47,-37,37,47,57,67,77]:
		arch_window(Vector3(x,1.35,z+side*1.02),5.7,11.5,side)
		for edge in [-1,1]: box(Vector3(x+edge*3.1,7,z+side*1.15),Vector3(.25,12,.24),"trim")
	for x in [-30,-18,-6,6,18,30]:
		cylinder(Vector3(x,7.8,z+side*3),.43,13.6,"arena_white",12)
		box(Vector3(x,1.0,z+side*3),Vector3(1.1,.48,1.1),"arena_stone")
		box(Vector3(x,14.7,z+side*3),Vector3(1.1,.45,1.1),"trim")
	for x in range(-30,31,3): box(Vector3(x,8,z+side*.56),Vector3(.075,13.1,.06),"dark")
	for height in [4.4,8.1,11.8]: box(Vector3(0,height,z+side*.57),Vector3(64,.09,.08),"dark")
	for x in [-12,0,12]:
		for edge in [-1,1]: box(Vector3(x+edge*1.8,1.8,z+side*.8),Vector3(.38,3.6,.45),"trim")
		box(Vector3(x,3.6,z+side*.8),Vector3(4.4,.55,.7),"trim")
		if x!=0: box(Vector3(x,1.6,z+side*.56),Vector3(3.1,3.2,.15),"wood")
	box(Vector3(0,15.6,z+side*.3),Vector3(166,.65,4),"trim")
	box(Vector3(0,16.8,z+side*.3),Vector3(86,3.3,5.8),"arena_white")
	for i in 24:
		var left = -43+i*86.0/24; var right = left+86.0/24
		var a = Vector3(left,18.4+1.1*(1-pow(left/43,2)),z+side*3.3)
		var b = Vector3(right,18.4+1.1*(1-pow(right/43,2)),z+side*3.3)
		beam(a,b,.25,.25,"trim")
	stadium_label(Vector3(0,16.8,z+side*3.25),rot)
	box(Vector3(0,12.8,z-side*1.5),Vector3(68,3.8,.25),"glass_arena")
	for x in range(-32,33,4): box(Vector3(x,12.8,z-side*1.7),Vector3(.13,4,.15),"arena_silver")
	stadium_label(Vector3(0,16.8,z-side*3.3),rot+PI)
	for x in [-24,24]:
		box(Vector3(x,10.3,z-side*2.5),Vector3(7,1.1,.15),"arena_ink")
		sign_text("SEKTOR 4" if x<0 else "SEKTOR 6",Vector3(x,10.3,z-side*2.6),6,Color.WHITE,rot+PI)
	for x in [-17,17]:
		for step in 3: box(Vector3(x,.07+step*.08,z+side*(2.2-step*.5)),Vector3(26,.14+step*.16,.6),"arena_stone")

func stadium_label(at: Vector3,heading: float) -> void:
	var text = "STADIUM   ISTIQLOL   STADIONI"
	sign_text(text,at,52,Color("214a9f"),heading)
	var label = get_child(get_child_count()-1) as Label3D
	label.pixel_size = 52.0/ThemeDB.fallback_font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,label.font_size).x
	label.outline_size = 0

func arch_window(at: Vector3,width: float,height: float,side: int) -> void:
	var points = PackedVector3Array([Vector3(-width*.5,0,0),Vector3(width*.5,0,0)])
	for i in 13:
		var a = PI*i/12
		points.append(Vector3(cos(a)*width*.5,height-width*.5+sin(a)*width*.5,0))
	var st = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var transform = Transform3D(Basis(Vector3.UP,yaw),origin)
	for i in range(1,points.size()-1):
		for j in [0,i,i+1]: st.add_vertex(transform*(at+points[j]))
	st.generate_normals()
	var visual = MeshInstance3D.new(); visual.mesh = st.commit(); visual.material_override = mat("glass_arena")
	visual.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED; add_child(visual)
	for i in [-1,0,1]: box(at+Vector3(i*width*.25,height*.44,side*.015),Vector3(.06,height*.86,.06),"arena_silver")

func seats(row: int,radii: Vector2,height: float) -> void:
	var count = roundi(TAU*sqrt((radii.x*radii.x+radii.y*radii.y)*.5)/.76)
	for j in count:
		var angle = TAU*(j+.5)/count
		if absf(cos(angle)*radii.x)<3.2 or absf(fposmod(angle+TAU/32,TAU/16)-TAU/32)<.010: continue
		var at = ellipse(angle,radii,height)
		var outward = Vector3(cos(angle)/radii.x,0,sin(angle)/radii.y).normalized()
		var heading = atan2(outward.x,outward.z)
		var key = "seat_blue" if row%7<3 else "seat_green"
		box(at+Vector3.UP*.30,Vector3(.56,.13,.54),key,heading)
		box(at+outward*.22+Vector3.UP*.55,Vector3(.56,.44,.09),key,heading)
		if j%3==0: box(at+Vector3.UP*.14,Vector3(.10,.26,.30),"arena_silver",heading)

func aisle(angle: float) -> void:
	var normal = Vector3(cos(angle)/114.5,0,sin(angle)/76.5).normalized()
	var tangent = normal.cross(Vector3.UP)
	var heading = atan2(normal.x,normal.z)
	for step in 30:
		var at = ellipse(angle,Vector2(91,53)+Vector2.ONE*(step*.725+.35),1.2+step*.285)
		box(at+Vector3.UP*.02,Vector3(1.2,.09,.82),"arena_white",heading)
		for offset in [-.65,.65]:
			if step%4==0: cylinder(at+tangent*offset+Vector3.UP*.48,.035,.96,"arena_silver",6)
			beam(at+tangent*offset+Vector3.UP*.94,at+tangent*offset+normal*.80+Vector3.UP*1.23,.045,.045,"arena_silver")
	var a = ellipse(angle,Vector2(91,53),1.15); var b = ellipse(angle,Vector2(113,75),9.9)
	var transform = Transform3D(Basis(Vector3.UP,yaw),origin)
	for p in [a-tangent*.7,b+tangent*.7,a+tangent*.7,a-tangent*.7,b-tangent*.7,b+tangent*.7]: stand_faces.append(transform*p)

func dugout(side: int,x: float,length: float) -> void:
	var z = side*43
	box(Vector3(x,.2,z),Vector3(length,.3,2.5),"arena_stone")
	for seat in int(length/.75):
		var sx = x-length*.5+.5+seat*.75
		box(Vector3(sx,.7,z),Vector3(.55,.14,.55),"seat_green")
		box(Vector3(sx,1.0,z+side*.25),Vector3(.55,.55,.12),"yellow")
	for end in [-1,1]: box(Vector3(x+end*length*.5,1.15,z),Vector3(.10,2,2.5),"arena_canopy")
	for rib in range(int(length/3)+1):
		var sx = x-length*.5+rib*3
		beam(Vector3(sx,.35,z+side*1.2),Vector3(sx,2.35,z+side*.7),.08,.08,"dark")
	box(Vector3(x,2.3,z+.2*side),Vector3(length,.13,2.7),"arena_canopy")

func globe_lamp(at: Vector3) -> void:
	cylinder(at+Vector3.UP*2.9,.10,5.8,"dark",8)
	for side in [-1,0,1]:
		var top = at+Vector3(side*.65,5.5+(1 if side==0 else 0),0)
		beam(at+Vector3.UP*4.9,top,.09,.09,"dark")
		sphere(top+Vector3.UP*.22,Vector3(.55,.55,.55),"arena_white")

func ellipse(angle: float,radii: Vector2,height: float) -> Vector3:
	return Vector3(cos(angle)*radii.x,height,sin(angle)*radii.y)

func gate(i: int) -> bool:
	return i in [15,16,47,48]

func band(inner: Vector2,outer: Vector2,low: float,high: float,finish: String,gates: bool=false,collidable: bool=false) -> void:
	var surface = SurfaceTool.new(); surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var transform = Transform3D(Basis(Vector3.UP,yaw),origin)
	var segments = 256 if gates else SEGMENTS
	for i in segments:
		var a = TAU*i/segments; var b = TAU*(i+1)/segments
		if gates and absf(cos((a+b)*.5)*inner.x)<3.2: continue
		var p = ellipse(a,inner,low); var q = ellipse(b,inner,low)
		var r = ellipse(b,outer,high); var s = ellipse(a,outer,high)
		for point in [p,r,q,p,s,r]:
			surface.add_vertex(transform*point)
			if collidable: stand_faces.append(transform*point)
	surface.generate_normals()
	var visual = MeshInstance3D.new(); visual.mesh = surface.commit(); visual.material_override = mat(finish)
	visual.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(visual)
