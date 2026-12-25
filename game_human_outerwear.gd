extends RefCounted

const Clothes = preload("res://game_human_clothes.gd")
const MALE = [
	Vector4(.920,.179,.112,-.003),Vector4(.949,.176,.108,-.005),Vector4(1.036,.160,.101,-.010),
	Vector4(1.122,.171,.107,-.008),Vector4(1.207,.195,.117,.001),Vector4(1.282,.216,.115,.004),
	Vector4(1.337,.226,.105,-.006),Vector4(1.373,.203,.093,-.010),Vector4(1.411,.118,.074,-.011),Vector4(1.441,.058,.053,-.014)]
const FEMALE = [
	Vector4(.920,.194,.116,-.011),Vector4(.949,.184,.109,-.011),Vector4(1.033,.143,.088,-.010),
	Vector4(1.107,.134,.086,-.006),Vector4(1.187,.145,.097,.001),Vector4(1.258,.160,.103,.011),
	Vector4(1.319,.175,.093,.001),Vector4(1.365,.166,.078,-.010),Vector4(1.403,.104,.063,-.013),Vector4(1.433,.052,.049,-.015)]
static var cache: Dictionary = {}
var feminine: bool
var surface = SurfaceTool.new()

static func model(female: bool, variation: int) -> Mesh:
	var key = [female,variation]
	if not cache.has(key):
		var tailor = new()
		tailor.feminine = female
		cache[key] = tailor.cut(variation)
	return cache[key]

func cut(variation: int) -> Mesh:
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fabrics = [Color("456272"),Color("87533e"),Color("546458"),Color("38536b")]
	if feminine:
		fabrics = [Color("5d7476"),Color("725b72"),Color("9e654d"),Color("477476")]
	var fabric: Color = fabrics[variation]
	var trim = fabric.lightened(.19)
	var hem: float = [1.011,1.063,.936,.959][variation]
	if feminine:
		hem += .017
	# The armholes curve down under the arm; the yoke continues across the back.
	for i in range(64):
		var a = lerpf(.40,TAU-.40,i/64.0)
		var b = lerpf(.40,TAU-.40,(i+1)/64.0)
		var bottom_a = hem+.008*cos(2*a)
		var bottom_b = hem+.008*cos(2*b)
		var top_a = armhole(a)
		var top_b = armhole(b)
		panel(Vector2(a,bottom_a),Vector2(b,bottom_b),Vector2(a,top_a),Vector2(b,top_b),.011,fabric,1,15)
		panel(Vector2(a,bottom_a),Vector2(b,bottom_b),Vector2(a,bottom_a+.009),Vector2(b,bottom_b+.009),.0125,trim,1,1)
		if cos(a)<-.52:
			panel(Vector2(a,1.304),Vector2(b,1.304),Vector2(a,1.309),Vector2(b,1.309),.0135,trim,1,1)
	for side in [-1.0,1.0]:
		panel(Vector2(side*.394,hem+.005),Vector2(side*.436,hem+.006),Vector2(side*.394,1.405),Vector2(side*.436,1.405),.014,trim,1,15)
		if variation in [1,3]:
			panel(Vector2(side*.45,1.296),Vector2(side*.80,1.356),Vector2(side*.49,1.421),Vector2(side*1.0,1.400),.021,fabric.lightened(.25),4,6)
		else:
			panel(Vector2(side*.40,1.388),Vector2(side*1.12,1.388),Vector2(side*.44,1.437),Vector2(side*1.10,1.421),.017,trim,6,4)
		if variation==1 and side>0:
			continue
		var low: float = [1.108,1.210,1.072,1.102][variation]
		var high = low+(.091 if variation==2 else .062)
		panel(Vector2(side*.60,low+.008),Vector2(side*1.04,low),Vector2(side*.60,high),Vector2(side*1.04,high-.004),.017,fabric.darkened(.14),6,5)
		panel(Vector2(side*.60,high-.018),Vector2(side*1.04,high-.021),Vector2(side*.60,high+.005),Vector2(side*1.04,high+.002),.021,trim,6,3)
	for j in range(3 if variation==1 else 4):
		var y = hem+.060+.080*j
		panel(Vector2(.451,y-.0035),Vector2(.49,y-.0035),Vector2(.451,y+.0035),Vector2(.49,y+.0035),.018,Color("d7b781"),1,1)
	surface.generate_normals()
	surface.index()
	return Clothes.skin_mesh(surface.commit(),true,feminine)

func armhole(angle: float) -> float:
	var dip = pow(absf(sin(angle)),6.0)
	return (1.418 if feminine else 1.425)-(.185 if feminine else .116)*dip

func cloth_point(ay: Vector2, offset: float) -> Vector3:
	var rings = FEMALE if feminine else MALE
	var high = 1
	while high<rings.size()-1 and ay.y>rings[high].x:
		high+=1
	var lo: Vector4 = rings[high-1]
	var hi: Vector4 = rings[high]
	var cross_section = lo.lerp(hi,clampf(inverse_lerp(lo.x,hi.x,ay.y),0,1))
	var fold = .0024*sin(14*ay.x + 8*ay.y)*(1.0-smoothstep(1.0,1.3,ay.y))
	return Vector3(sin(ay.x)*(cross_section.y+offset+fold),ay.y,cos(ay.x)*(cross_section.z+offset+fold)+cross_section.w)

func panel(bl: Vector2, br: Vector2, tl: Vector2, tr: Vector2, offset: float, color: Color, columns: int, rows: int) -> void:
	for row in range(rows):
		var low = float(row)/rows
		var high = float(row+1)/rows
		for col in range(columns):
			var left = float(col)/columns
			var right = float(col+1)/columns
			var a = cloth_point(bl.lerp(br,left).lerp(tl.lerp(tr,left),low),offset)
			var b = cloth_point(bl.lerp(br,right).lerp(tl.lerp(tr,right),low),offset)
			var c = cloth_point(bl.lerp(br,left).lerp(tl.lerp(tr,left),high),offset)
			var d = cloth_point(bl.lerp(br,right).lerp(tl.lerp(tr,right),high),offset)
			var winding = [a,c,b,b,c,d] if br.x>bl.x else [a,b,c,b,d,c]
			for point in winding:
				surface.set_color(color)
				surface.add_vertex(point)
