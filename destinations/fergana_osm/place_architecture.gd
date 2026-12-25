extends RefCounted

const Places = preload("res://destinations/fergana_osm/places.gd")
const WHITE = Color("eae7db")
const GLASS = Color("3d5b66")
var profiles: Dictionary = {}
var osm_details: Dictionary = {}
var count := 0
var photographed: Array = []
var g: RefCounted

func install(data: Dictionary,generator: RefCounted) -> void:
	g = generator
	profiles = data.get("architecture",{}).get("photo_profiles",{})
	osm_details = data.get("architecture",{}).get("osm_building_details",{})

func accepts(usage: Dictionary) -> bool:
	return Places.WALLS.has(usage.get("kind","")) and not usage.get("mixed_use",false)

func details(st: SurfaceTool) -> SurfaceTool:
	if not g.windows.has(st):
		var result := SurfaceTool.new(); result.begin(Mesh.PRIMITIVE_TRIANGLES); g.windows[st] = result
	return g.windows[st]

func block(st: SurfaceTool,at: Vector3,size: Vector3,axes: Basis,color: Color,collision := false) -> void:
	g.solid_box(st,at,size,axes,color)
	if not collision: return
	var corners: Array[Vector3] = []
	for p in [Vector3(-1,-1,-1),Vector3(1,-1,-1),Vector3(1,1,-1),Vector3(-1,1,-1),Vector3(-1,-1,1),Vector3(1,-1,1),Vector3(1,1,1),Vector3(-1,1,1)]:
		corners.append(at+axes*(p*size*.5))
	var faces: PackedVector3Array = g.faces.get(st,PackedVector3Array())
	for f in [[0,1,2,3],[5,4,7,6],[4,0,3,7],[1,5,6,2],[3,2,6,7],[4,5,1,0]]:
		faces.append_array(PackedVector3Array([corners[f[0]],corners[f[1]],corners[f[2]],corners[f[0]],corners[f[2]],corners[f[3]]]))
	g.faces[st] = faces

func plane(st: SurfaceTool,at: Vector3,width: float,height: float,axes: Basis,color: Color) -> void:
	var x = axes.x*width*.5; var y = Vector3.UP*height*.5
	g.quad(st,at-x-y,at-x+y,at+x+y,at+x-y,color)

func window(st: SurfaceTool,at: Vector3,width: float,height: float,axes: Basis,frame: Color,split := true) -> void:
	plane(st,at,width+.18,height+.18,axes,frame)
	plane(st,at+axes.z*.022,width,height,axes,GLASS)
	plane(st,at+axes.x*(-width*.27)+axes.z*.025,width*.34,height*.94,axes,Color("718c90"))
	if split:
		plane(st,at+axes.z*.04,.055,height,axes,frame)
		plane(st,at+axes.z*.04+Vector3.UP*height*.17,width,.045,axes,frame)
	block(st,at-Vector3.UP*(height*.5+.1)+axes.z*.07,Vector3(width+.34,.10,.26),axes,frame)

func build(st: SurfaceTool,shape: PackedVector2Array,raw: Array,usage: Dictionary) -> void:
	count += 1
	var id = str(int(raw[0])); var profile: Dictionary = profiles.get(id,{})
	var kind: String = usage.kind
	var height: float = profile.get("height",float(raw[3]))
	var levels: int = profile.get("levels",maxi(1,roundi(height/3.2)))
	var source: Dictionary = osm_details.get(id,{})
	if profile.is_empty() and source.has("building:levels"):
		levels = maxi(1,int(float(source["building:levels"])))
	var color: Color = Color(profile.get("wall",Places.WALLS[kind]))
	var roof: Color = Color(profile.get("roof","6f7b78"))
	var style: String = profile.get("style",kind)
	var ring = shape.duplicate()
	if Geometry2D.is_polygon_clockwise(ring): ring.reverse()
	if style=="market":
		market_shed(st,ring,height,roof); return
	var front: Dictionary = profile.get("frontage",usage.get("frontage",{}))
	var fine := details(st)
	var glazing = st if not profile.is_empty() else fine
	if not profile.is_empty(): photographed.append(int(raw[0]))
	for i in ring.size():
		var a: Vector2 = ring[i]; var b: Vector2 = ring[(i+1)%ring.size()]
		var length := a.distance_to(b)
		if length<.2: continue
		var along := (b-a)/length; var normal := Vector2(along.y,-along.x)
		var n := Vector3(normal.x,0,normal.y)
		var axes := Basis(Vector3.UP.cross(n),Vector3.UP,n)
		var at: Vector3 = g.point(a.lerp(b,.5),0)
		var is_front = not front.is_empty() and absf(normal.dot(Vector2(front.outward[0],front.outward[1])))>.98 and normal.dot(Vector2(front.outward[0],front.outward[1]))>0
		g.quad(st,g.point(a,-.03),g.point(b,-.03),g.point(b,height),g.point(a,height),color)
		block(st,at+Vector3.UP*.33,Vector3(length,.66,.22),axes,color.darkened(.22))
		block(st,at+Vector3.UP*(height+.10),Vector3(length+.12,.28,.32),axes,WHITE)
		var retail = kind in ["shop","supermarket","cafe","restaurant","workshop"]
		var rows = 1 if retail else levels
		var spacing = 4.0 if retail else 3.6
		var columns = clampi(floori(length/spacing),1,40)
		for row in rows:
			var y = (float(row)+.55)*height/levels if not retail else 1.7
			var wh = minf(2.05,height/levels*.62) if not retail else 2.15
			for col in columns:
				var x = (float(col)+.5)/columns
				if length<2.3 or (style=="retail_red_panels" and not is_front): continue
				var ww = minf(length/columns*.54,2.1) if not retail else minf(3.15,length/columns*.78)
				window(glazing,g.point(a.lerp(b,x)+normal*.045,y),ww,wh,axes,WHITE,not retail)
		if kind in ["hospital","clinic","education","government","office","hotel","bank"]:
			for row in range(1,levels):
				block(st,at+Vector3.UP*(height*row/levels),Vector3(length,.15,.17),axes,color.lightened(.15))
			if length>9:
				block(st,g.point(a,height*.5),Vector3(.32,height,.20),axes,WHITE)
		if style=="retail_red_panels":
			block(st,at+Vector3.UP*(height-.35),Vector3(length+.12,.5,.24),axes,roof)
			for end in [a,b]: block(st,g.point(end,height*.5),Vector3(.32,height,.30),axes,roof)
		if style=="asia_gables":
			for level in range(1,floori(height/.55)):
				block(fine,g.point(a,level*.55),Vector3(.6,.24,.26),axes,WHITE)
		if style=="workshop" and is_front:
			for j in maxi(1,floori(length/5.5)):
				var door_at = g.point(a.lerp(b,(j+.5)/maxi(1,floori(length/5.5)))+normal*.08,1.5)
				plane(fine,door_at,3.4,2.8,axes,Color("6c797b"))
				for k in 7: plane(fine,door_at+Vector3.UP*(k*.35-1.1)+axes.z*.01,3.35,.035,axes,Color("aab5af"))
	g.floor_polygon(st,ring,height,roof)
	g.footprint_collision(st,ring,height)
	if not front.is_empty():
		var n := Vector3(front.outward[0],0,front.outward[1])
		var axes := Basis(Vector3.UP.cross(n),Vector3.UP,n)
		var at := Vector3(front.at[0],0,front.at[1]); var width: float = front.width
		if style=="colonnade": colonnade(st,at,axes,width,height)
		elif style=="asia_gables": asia(st,at,axes,width,height,roof)
		elif style=="ziyorat_balconies": ziyorat(st,at,axes,width,height,levels)
		elif style=="retail_red_panels":
			block(st,at+Vector3.UP*3.0+n*.8,Vector3(minf(width*.7,35),.28,1.8),axes,Color("8c494b"))
		elif kind in ["hospital","clinic","office","bank"] and width>9:
			var accent = Color("4b857b") if kind in ["hospital","clinic"] else Color("5a707c")
			block(st,at+Vector3.UP*(height*.5)+n*.1,Vector3(3.6,height-.5,.25),axes,accent)
			for row in levels: window(glazing,at+Vector3.UP*((row+.55)*height/levels)+n*.27,2.6,minf(2.2,height/levels*.70),axes,WHITE)
			block(st,at+Vector3.UP*2.8+n*.9,Vector3(5.5,.24,1.9),axes,WHITE)
		elif kind in ["cafe","restaurant"] and width>5:
			for x in [-width*.35,width*.35]:
				block(st,at+axes.x*x+n*.85+Vector3.UP*1.4,Vector3(.15,2.8,.15),axes,Color("71644b"))
			block(st,at+n*.9+Vector3.UP*2.95,Vector3(minf(width,13),.22,1.9),axes,roof)
	if style in ["colonnade","retail_red_panels"]: return
	if source.get("roof:shape","") in ["gabled","hipped"] or (kind=="education" and height<10 and ring.size()==4):
		var collision: PackedVector3Array = g.faces.get(st,PackedVector3Array())
		g.pitched_roof(st,ring,height,roof,collision); g.faces[st] = collision

func stairs(st: SurfaceTool,at: Vector3,axes: Basis,width: float) -> void:
	for i in 5:
		var h = .12*(i+1)
		block(st,at+axes.z*(2.1-i*.38)+Vector3.UP*(h*.5),Vector3(width,h,.42),axes,Color("a7a297"),true)

func colonnade(st: SurfaceTool,at: Vector3,axes: Basis,width: float,height: float) -> void:
	var span = width*.65
	for i in 12:
		var x = lerpf(-span*.5,span*.5,float(i)/11)
		var p = at+axes.x*x+axes.z*2.0
		block(st,p+Vector3.UP*(height*.48),Vector3(1.1,height*.84,1.3),axes,WHITE,true)
		block(st,p+Vector3.UP*.44,Vector3(1.45,.26,1.6),axes,Color("c3bda9"))
		block(st,p+Vector3.UP*(height*.90),Vector3(1.45,.36,1.6),axes,WHITE)
	for step in 3:
		block(st,at+axes.z*1.4+Vector3.UP*(height-.4+step*.26),Vector3(width+.5+step*.5,.25,3.3+step*.3),axes,WHITE)
	stairs(st,at+axes.z*2.4,axes,span+2)
	block(st,at+Vector3.UP*(height+1.4),Vector3(.09,2.8,.09),axes,Color("aebabc"))

func beam(st: SurfaceTool,a: Vector3,b: Vector3,width: float,color: Color) -> void:
	var up = (b-a).normalized(); var side = up.cross(Vector3.FORWARD).normalized()
	if side.length()<.1: side = up.cross(Vector3.RIGHT).normalized()
	block(st,a.lerp(b,.5),Vector3(width,a.distance_to(b),width),Basis(side,up,side.cross(up)),color)

func asia(st: SurfaceTool,at: Vector3,axes: Basis,width: float,height: float,roof: Color) -> void:
	# Three projecting gables and green roof planes define the silhouette seen in the reference.
	for i in [-1,0,1]:
		var w = minf(9.0,width*.24); var h = 3.7 if i==0 else 2.7
		var c = at+axes.x*i*width*.31+Vector3.UP*height+axes.z*.13
		var left = c-axes.x*w*.5; var right = c+axes.x*w*.5; var peak = c+Vector3.UP*h
		g.triangle(st,left,peak,right,Color("dba45e"))
		g.triangle(st,left-axes.z*6,right-axes.z*6,peak-axes.z*6,Color("dba45e"))
		g.quad(st,left,left-axes.z*6,peak-axes.z*6,peak,roof)
		g.quad(st,peak,peak-axes.z*6,right-axes.z*6,right,roof.lightened(.08))
		beam(st,left+axes.z*.05,peak+axes.z*.05,.21,WHITE)
		beam(st,right+axes.z*.05,peak+axes.z*.05,.21,WHITE)
		window(st,c+Vector3.UP*h*.34+axes.z*.08,w*.34,h*.4,axes,WHITE)
	block(st,at+axes.z*1.0+Vector3.UP*3.85,Vector3(8.6,.30,2.1),axes,WHITE)
	for x in [-3.7,3.7]: block(st,at+axes.x*x+axes.z*1.4+Vector3.UP*1.9,Vector3(.5,3.8,.5),axes,WHITE,true)
	for x in range(-8,9): block(st,at+axes.x*x*.45+axes.z*1.9+Vector3.UP*4.5,Vector3(.05,1.0,.05),axes,WHITE)
	block(st,at+axes.z*1.9+Vector3.UP*5.02,Vector3(8.1,.07,.08),axes,WHITE)
	stairs(st,at+axes.z*1.2,axes,7.2)

func ziyorat(st: SurfaceTool,at: Vector3,axes: Basis,width: float,height: float,levels: int) -> void:
	var span = maxf(width,13)
	block(st,at-axes.x*span*.23+axes.z*.12+Vector3.UP*(height*.54),Vector3(span*.45,height*.89,.22),axes,Color("b9aa91"))
	block(st,at-axes.x*span*.20+axes.z*.3+Vector3.UP*(height*.54),Vector3(1.25,height*.90,.35),axes,Color("344953"))
	for row in range(1,levels):
		var y = row*height/levels
		block(st,at+axes.x*span*.25+axes.z*.7+Vector3.UP*y,Vector3(span*.48,.22,1.5),axes,WHITE)
		block(st,at+axes.x*span*.25+axes.z*1.38+Vector3.UP*(y+.52),Vector3(span*.48,.8,.15),axes,WHITE)
		block(st,at-axes.x*span*.20+axes.z*.52+Vector3.UP*(y+.35),Vector3(1.3,.10,.14),axes,WHITE)
	for row in range(1,levels*2):
		plane(st,at-axes.x*span*.23+axes.z*.25+Vector3.UP*(row*height/(levels*2)),span*.45,.07,axes,WHITE)
	block(st,at+axes.z*1.45+Vector3.UP*3.05,Vector3(6.5,.32,2.9),axes,Color("715158"))
	for x in [-2.8,2.8]: block(st,at+axes.x*x+axes.z*2.5+Vector3.UP*1.45,Vector3(.3,2.9,.3),axes,WHITE,true)
	stairs(st,at+axes.z*2.2,axes,5.8)

func market_shed(st: SurfaceTool,ring: PackedVector2Array,height: float,roof: Color) -> void:
	var y = minf(height,4.2)
	g.floor_polygon(st,ring,y,roof)
	var faces: PackedVector3Array = g.faces.get(st,PackedVector3Array())
	var indices := Geometry2D.triangulate_polygon(ring)
	for i in range(0,indices.size(),3): faces.append_array(PackedVector3Array([g.point(ring[indices[i]],y),g.point(ring[indices[i+1]],y),g.point(ring[indices[i+2]],y)]))
	g.faces[st] = faces
	for i in ring.size():
		var a: Vector2 = ring[i]; var b: Vector2 = ring[(i+1)%ring.size()]
		var length := a.distance_to(b); var along := (b-a).normalized()
		var normal := Vector3(along.y,0,-along.x)
		var axes := Basis(Vector3.UP.cross(normal),Vector3.UP,normal)
		block(st,g.point(a.lerp(b,.5),y),Vector3(length,.24,.30),axes,Color("477b83"))
		for j in maxi(1,ceili(length/9.0)):
			var p: Vector3 = g.point(a.lerp(b,float(j)/maxi(1,ceili(length/9.0))),y*.5)
			block(st,p,Vector3(.17,y,.17),axes,Color("6c746c"),true)
		if length>8:
			for j in maxi(1,floori(length/5)):
				var p: Vector3 = g.point(a.lerp(b,(j+.5)/maxi(1,floori(length/5))),.48)-axes.z*.75
				block(st,p,Vector3(2.8,.96,1.0),axes,Color("b8a685"),true)
				for k in 3: block(details(st),p+axes.x*(k-.5)*.64+Vector3.UP*.58,Vector3(.5,.22,.58),axes,Color("628754") if k%2==0 else Color("c79a53"))

func sites(parent: Node3D,data: Dictionary) -> void:
	parent.set_meta("architectural_buildings",count)
	parent.set_meta("photo_buildings",photographed)
	for site in data.get("architecture",{}).get("sites",[]):
		var at = Vector3(site.at[0],0,site.at[1]); var n = Vector3(site.outward[0],0,site.outward[1])
		var axes := Basis(Vector3.UP.cross(n),Vector3.UP,n); var st: SurfaceTool = g.sector(Vector2(at.x,at.z))
		for i in [-1,0,1]:
			var x = i*10.0; var top = 10.3 if i==0 else 8.7; var spring = 4.8 if i==0 else 3.8
			for side in [-1,1]:
				var p = at+axes.x*(x+side*4.5)
				block(st,p+Vector3.UP*(top*.5),Vector3(1.0,top,1.1),axes,WHITE,true)
				block(st,p+axes.z*.61+Vector3.UP*2.3,Vector3(.24,4.4,.08),axes,Color("7092a1"))
			arch(st,at+axes.x*x,axes,8.0,spring,2.1,top)
			var label := Label3D.new(); label.name = "BazaarArchitectureSign"
			label.text = ["DEHQON","MARKAZIY","BOZORI"][i+1]
			label.font_size = 96; label.pixel_size = .013; label.outline_size = 0
			label.modulate = Color("244b9a"); label.double_sided = false
			label.transform = Transform3D(axes,at+axes.x*x+axes.z*.63+Vector3.UP*(top-.85))
			label.visibility_range_end = 180; label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(label)
		parent.set_meta("bazaar_arches",3)

func arch(st: SurfaceTool,at: Vector3,axes: Basis,width: float,spring: float,rise: float,top: float) -> void:
	var faces: PackedVector3Array = g.faces.get(st,PackedVector3Array())
	for i in 16:
		var x0 = width*(float(i)/16-.5); var x1 = width*(float(i+1)/16-.5)
		var y0 = spring+sqrt(maxf(0,1-pow(x0/(width*.5),2)))*rise
		var y1 = spring+sqrt(maxf(0,1-pow(x1/(width*.5),2)))*rise
		var a = at+axes*Vector3(x0,y0,.55); var b = at+axes*Vector3(x1,y1,.55)
		var c = at+axes*Vector3(x1,top,.55); var d = at+axes*Vector3(x0,top,.55)
		g.quad(st,a,d,c,b,WHITE)
		g.quad(st,b-axes.z*1.1,c-axes.z*1.1,d-axes.z*1.1,a-axes.z*1.1,WHITE)
		g.quad(st,a,b,b-axes.z*1.1,a-axes.z*1.1,Color("b9b6a7"))
		faces.append_array(PackedVector3Array([a,b,c,a,c,d,a,a-axes.z*1.1,b-axes.z*1.1,a,b-axes.z*1.1,b]))
	g.faces[st] = faces
	block(st,at+Vector3.UP*(top+.13),Vector3(width+1.25,.25,1.35),axes,Color("cdcbbb"))
