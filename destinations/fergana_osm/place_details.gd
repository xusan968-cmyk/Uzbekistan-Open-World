extends RefCounted
const Places = preload("res://destinations/fergana_osm/places.gd")
const CityLandmarks = preload("res://destinations/fergana_osm/city_landmarks.gd")
const CenterFacades = preload("res://destinations/fergana_osm/center_facades.gd")

func build(parent: Node3D,data: Dictionary,g: RefCounted) -> void:
	var reserved = {CityLandmarks.ST_SERGIUS: true}
	for model in data.get("landmark_models",[]):
		for id in model.replaced: reserved[int(id)] = true
	for id in data.get("civic_models",{}): reserved[int(id)] = true
	for id in CenterFacades.FACADES: reserved[id] = true
	if data.has("airport"): reserved[int(data.airport.id)] = true
	var count = 0
	for place in data.get("places",[]):
		if place.kind=="fuel" and data.has("fuel_sites"): continue
		if place.has("frontage") and not reserved.has(int(place.frontage_building)):
			var profile: Dictionary = data.get("architecture",{}).get("photo_profiles",{}).get(str(int(place.frontage_building)),{})
			if profile.is_empty(): front(parent,g,place)
			else: architectural_sign(parent,place,profile)
			count += 1
		if place.kind=="market" and place.has("areas"): market(g,place)
	parent.set_meta("city_place_frontages",count)
	parent.set_meta("city_places",data.get("places",[]).size())

func architectural_sign(parent: Node3D,place: Dictionary,profile: Dictionary) -> void:
	var f: Dictionary = profile.frontage
	var n = Vector3(f.outward[0],0,f.outward[1]); var axes = Basis(Vector3.UP.cross(n),Vector3.UP,n)
	var y: float = {"colonnade":13.45,"asia_gables":6.15,"ziyorat_balconies":3.5,"retail_red_panels":7.0}[profile.style]
	var text: String = {"colonnade":"FARG‘ONA VILOYATI HOKIMLIGI","asia_gables":"HOTEL ASIA FERGANA","ziyorat_balconies":"HOTEL ZIYORAT","retail_red_panels":"korzinka.uz"}[profile.style]
	var label = Label3D.new(); label.name = "PlaceSign"
	label.set_meta("osm_place",place.key); label.set_meta("kind",place.kind)
	label.text = text; label.font_size = 96; label.outline_size = 0
	var width = minf(f.width*.78,float({"colonnade":23,"asia_gables":13,"ziyorat_balconies":5.8,"retail_red_panels":22}[profile.style]))
	label.pixel_size = width/ThemeDB.fallback_font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,96).x
	label.modulate = Color("a32e40") if profile.style in ["asia_gables","retail_red_panels"] else Color("2f6c59")
	label.transform = Transform3D(axes,Vector3(f.at[0],y,f.at[1])+n*(2.95 if profile.style=="ziyorat_balconies" else .35))
	label.visibility_range_end = 180; label.double_sided = false
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(label)

func front(parent: Node3D,g: RefCounted,place: Dictionary) -> void:
	var f: Dictionary = place.frontage
	var normal = Vector3(f.outward[0],0,f.outward[1])
	var axes = Basis(Vector3.UP.cross(normal),Vector3.UP,normal)
	var origin = Vector3(f.at[0],0,f.at[1])
	var width = clampf(float(f.width),1.8,10.0)
	var surface = g.sector(Vector2(origin.x,origin.z))
	if not g.windows.has(surface):
		var details = SurfaceTool.new(); details.begin(Mesh.PRIMITIVE_TRIANGLES); g.windows[surface] = details
	var detail: SurfaceTool = g.windows[surface]
	var tint = Places.ink(place.kind).darkened(.28)
	var height = 3.25
	g.solid_box(detail,origin+normal*.19+Vector3.UP*height,Vector3(width,1.08,.20),axes,tint)
	var retail: bool = place.kind in ["shop","supermarket","cafe","restaurant","pharmacy","bank","workshop","office"]
	if retail:
		# Display windows sit on the facade, not across the street or inside neighbours.
		for sign in [-1,1]:
			var at = origin+axes.x*sign*width*.32+normal*.12+Vector3.UP*1.45
			g.solid_box(detail,at,Vector3(maxf(.45,width*.26),1.65,.10),axes,Color("a8babb"))
			g.solid_box(detail,at+normal*.07,Vector3(maxf(.35,width*.26-.12),1.46,.08),axes,Color("35596b"))
		g.solid_box(detail,origin+normal*.12+Vector3.UP*1.2,Vector3(1.08,2.3,.13),axes,Color("355565"))
		g.solid_box(detail,origin+normal*.22+Vector3.UP*1.18,Vector3(.045,2.15,.035),axes,Color("d6ded6"))
	if place.kind in ["cafe","restaurant","market","shop","supermarket"]:
		g.solid_box(detail,origin+normal*.48+Vector3.UP*2.65,Vector3(width,.18,.88),axes,tint)
		for i in maxi(2,roundi(width/.55)):
			var x = -width*.5+.25+i*.55
			g.solid_box(detail,origin+axes.x*x+normal*.93+Vector3.UP*2.52,Vector3(.24,.22,.06),axes,Color("e9e0c7"))
	if place.kind in ["hospital","clinic","pharmacy"]:
		var sign_at = origin+axes.x*(width*.5+.5)+normal*.25+Vector3.UP*3.1
		g.solid_box(detail,sign_at,Vector3(.85,.85,.16),axes,Color("e9efe4"))
		g.solid_box(detail,sign_at+normal*.10,Vector3(.19,.63,.05),axes,Color("367e65"))
		g.solid_box(detail,sign_at+normal*.10,Vector3(.63,.19,.05),axes,Color("367e65"))
	if place.kind in ["government","bank","education","hospital","police","post"]:
		g.solid_box(detail,origin+normal*.42+Vector3.UP*2.65,Vector3(minf(width,5.6),.22,.75),axes,tint)
		for sign in [-1,1]:
			g.solid_box(detail,origin+axes.x*sign*minf(width*.43,2.5)+normal*.2+Vector3.UP*1.35,Vector3(.22,2.6,.26),axes,Color("e4dfd0"))
	var label = Label3D.new(); label.name = "PlaceSign"
	label.set_meta("osm_place",place.key); label.set_meta("kind",place.kind)
	var name = str(place.title).strip_edges()
	var category = Places.category_name(place.kind)
	label.text = category if name.nocasecmp_to(category)==0 or place.kind=="bank" else category+"\n"+name.left(44)
	label.font_size = 64; label.outline_size = 0; label.modulate = Color("faf4dd")
	var longest = 1.0
	for line in label.text.split("\n"): longest = maxf(longest,ThemeDB.fallback_font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,64).x)
	label.pixel_size = minf(.0073,(width-.18)/longest)
	label.transform = Transform3D(axes,origin+normal*.315+Vector3.UP*height)
	label.visibility_range_end = 120; label.visibility_range_end_margin = 10
	label.no_depth_test = false; label.double_sided = false
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(label)

func market(g: RefCounted,place: Dictionary) -> void:
	var placed = 0
	for raw in place.areas:
		var polygon = g.outline(raw)
		if polygon.size()<3: continue
		g.floor_polygon(g.sector(g.center_of(polygon)),polygon,-.026,Color("b4afa1"))
		var bounds = Rect2(polygon[0],Vector2.ZERO)
		for p in polygon: bounds = bounds.expand(p)
		for x in floori(bounds.size.x/7.0):
			for z in floori(bounds.size.y/8.0):
				if placed>=24: return
				var at = bounds.position+Vector2(4+x*7,4+z*8)
				if not Geometry2D.is_point_in_polygon(at,polygon) or not g.ground_plan.tree_space(at): continue
				var st = g.sector(at); var center = Vector3(at.x,0,at.y)
				var ink = Color("b7774f") if placed%2==0 else Color("438b7e")
				g.solid_box(st,center+Vector3.UP*.55,Vector3(2.8,1.1,1.7),Basis.IDENTITY,Color("c9aa78"))
				g.solid_box(st,center+Vector3.UP*2.25,Vector3(3.1,.16,2),Basis.IDENTITY,ink)
				for side in [-1,1]: g.solid_box(st,center+Vector3(side*1.27,1.5,.65),Vector3(.07,1.45,.07),Basis.IDENTITY,Color("656b5e"))
				var footprint = PackedVector2Array([at+Vector2(-1.4,-.85),at+Vector2(1.4,-.85),at+Vector2(1.4,.85),at+Vector2(-1.4,.85)])
				g.footprint_collision(st,footprint,1.1)
				placed += 1
