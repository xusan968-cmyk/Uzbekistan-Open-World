extends RefCounted

const Facade=preload("res://destinations/fergana_osm/facade.gd")
# Street evidence and coordinates in work/fergana_full/streets_v3/sources.json.
# Heights in metres, hidden walls, roofs and window counts are approximations.
# Each normal faces the street in the local X,Z plane.
const PROFILES={
	163590539:["block",12.9,"b99e80","625e56",Vector2(.74,-.67),Facade.Tile.BRICK,true],
	123480163:["block",12.6,"dcd0b2","6e685e",Vector2(.12,-.99),Facade.Tile.APARTMENTS,false],
	163579429:["block",12.8,"b5956f","787365",Vector2(.94,.34),Facade.Tile.BRICK,false],
	171409347:["block",13.1,"d9ba7b","7b6a58",Vector2(.34,-.94),Facade.Tile.DORM,false],
	207499148:["general",7.4,"bd7245","766858",Vector2(.89,.45),Facade.Tile.CLASSIC,false],
	1518198302:["general",7.1,"d8dbd7","404852",Vector2(.98,.20),Facade.Tile.HOTEL,true],
	1516935829:["lowrise",3.35,"c18a41","8c7666",Vector2(.18,-.98),Facade.Tile.HOUSE,false],
	1516936079:["lowrise",3.55,"c3ac87","776655",Vector2(.39,-.92),Facade.Tile.HOUSE,false],
	775085493:["lowrise",3.3,"bbbab0","988e7a",Vector2(-.34,.94),Facade.Tile.PRIVACY,false],
	1524128618:["general",6.9,"ab9171","756c5b",Vector2(.72,-.69),Facade.Tile.GENERAL,true],
}
const PLASTER=["d6c9ad","c6b9a3","d9d6c7","c8b093","c4b195","cfa868","b7b8aa","d7be97"]
const ROOFS=["918879","837974","766b62","975f4d","968b79","897366","797a74","a08977"]
const BLOCKS=["d3c3a6","b89977","d7c8a5","cdb38b","c5bfae","bfa78b","ddcda7","c6ac88"]
const GATES=["504840","59473a","5b6663","674d41","524c46","4d5758","4a4140","6b6861"]

static func variant(center: Vector2,id: int) -> int:
	# Most walls within a block use related finishes, with occasional repaints.
	var block=posmod(floori(center.x/125)*19+floori(center.y/125)*7,8)
	return posmod(block+(id%7 if id%3==0 else id%2),8)

static func street_edge(ring: PackedVector2Array,normal: Vector2) -> int:
	var best=-INF
	var edge=-1
	for i in ring.size():
		var delta=ring[(i+1)%ring.size()]-ring[i]
		var score=delta.normalized().orthogonal().dot(normal)*minf(delta.length(),18.)
		if score>best:best=score;edge=i
	return edge

static func wall_tile(apartment: bool,house: bool,street: bool,privacy: bool,width: float,v: int) -> int:
	if house:
		if street and privacy:return Facade.Tile.STREET_WALL
		return Facade.Tile.PRIVACY if width<3.8 else Facade.Tile.HOUSE
	if apartment:
		if width<5.5:return Facade.Tile.BLIND_BRICK if v in [1,5] else Facade.Tile.STREET_WALL
		return Facade.Tile.BRICK if v in [1,5] else Facade.Tile.APARTMENTS
	return Facade.Tile.GENERAL

static func balcony_rows(g: RefCounted,st: SurfaceTool,start: Vector3,axes: Basis,width: float,columns: int,levels: int,height: float,id: int):
	var spacing=width/columns
	var cream=Color("e1ded2")
	var base=Color("e5e3dc") if id%2 else Color("e5dfcf")
	for col in range(1,columns-1,4):
		var span=minf(spacing*.93,2.98)
		for floor_id in range(1,levels):
			var at=start+axes.x*((col+.5)*spacing)+Vector3.UP*(floor_id*height/levels+.05)
			if not PROFILES.has(id):
				# The street camera only needs the soffit, three outside faces and lip.
				var a=at-axes.x*span*.5
				var b=at+axes.x*span*.5
				var c=a+axes.z*1.08
				var d=b+axes.z*1.08
				var rise=Vector3.UP*1.06
				g.quad(st,a,b,d,c,cream)
				g.quad(st,a,c,c+rise,a+rise,base)
				g.quad(st,d,b,b+rise,d+rise,base)
				g.quad(st,c,d,d+rise,c+rise,base)
				g.quad(st,c+rise,d+rise,d+rise+Vector3.UP*.08,c+rise+Vector3.UP*.08,Color("5b5752"))
				continue
			g.solid_box(st,at+axes.z*.52,Vector3(span,.15,1.1),axes,cream)
			g.solid_box(st,at+axes.z*1.01+Vector3.UP*.58,Vector3(span,1,.1),axes,base)
			for sign_x in [-1,1]:
				g.solid_box(st,at+axes.x*sign_x*(span*.5-.05)+axes.z*.52+Vector3.UP*.58,Vector3(.1,1,.98),axes,base)
			g.solid_box(st,at+axes.z*1.02+Vector3.UP*1.1,Vector3(span,.064,.14),axes,Color("5b5752"))
			if (id+floor_id+col)%3==0:
				var unit=at+axes.x*(span*.5+.53)+Vector3.UP*1.42+axes.z*.20
				g.solid_box(st,unit,Vector3(.78,.48,.36),axes,Color("d3d0c2"))
				g.solid_box(st,unit+axes.z*.19,Vector3(.44,.35,.024),axes,Color("676b69"))

static func gate(g: RefCounted,st: SurfaceTool,door: Vector3,axes: Basis,width: float,v: int,paint: Color):
	var iron=Color(GATES[v])
	var trim=paint.lightened(.28)
	g.solid_box(st,door,Vector3(width+.35,2.5,.17),axes,trim)
	var wall=door+axes.z*.16
	var x=axes.x*width*.5
	var y=Vector3.UP*1.22
	g.quad(st,wall-x-y,wall+x-y,wall+x+y,wall-x+y,iron)
	for side in [-1,1]:
		var at=door+axes.x*width*side*.247+axes.z*.18
		# Low relief double leaves with raised borders and a pair of fanlights.
		g.quad(st,at-axes.x*width*.21-Vector3.UP*1.06,at+axes.x*width*.21-Vector3.UP*1.06,at+axes.x*width*.21+Vector3.UP*.65,at-axes.x*width*.21+Vector3.UP*.65,iron.lightened(.19))
		at+=Vector3.UP*.92
		g.quad(st,at-axes.x*width*.21-Vector3.UP*.16,at+axes.x*width*.21-Vector3.UP*.16,at+axes.x*width*.21+Vector3.UP*.16,at-axes.x*width*.21+Vector3.UP*.16,Color("99866a"))
	g.solid_box(st,door+Vector3.UP*1.32+axes.z*.15,Vector3(width+.65,.15,.74),axes,iron.darkened(.15))
