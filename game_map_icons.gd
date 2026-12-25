extends RefCounted

const PLACE_ALIASES = {"shop":"store","supermarket":"store","market":"store","education":"school","government":"bank","civic":"office","hotel":"office","workshop":"garage","worship":"mosque","cafe":"food","restaurant":"food","police":"armory","post":"courier"}
const INK = Color("142a36")
const COLORS = {
	"garage":Color("6bdae0"), "garden":Color("8fdfa7"), "lighthouse":Color("ffd889"),
	"home":Color("8fe6be"), "courier":Color("ffd18b"), "store":Color("ecb586"),
	"armory":Color("dcb1ec"), "mosque":Color("83cfde"), "bank":Color("d1c4ee"), "office":Color("adc9f6"),
	"car":Color("a6dc9f"), "personal_car":Color("73f2cd"), "taxi":Color("ffd875"), "food":Color("ffa98d"),
	"school":Color("f4bd82"), "flag":Color("8fdfa7"), "bus":Color("80d9e1"), "fuel":Color("f0c37a"), "airport":Color("9edff4"),
	"stadium":Color("f3ce85")
}

static func paint(canvas: CanvasItem, id: String, at: Vector2, r: float) -> void:
	canvas.draw_circle(at,r+1.45,Color("0e1d26"),true,-1,true)
	canvas.draw_circle(at,r,COLORS.get(id,Color("c3dde7")),true,-1,true)
	match id:
		"home":
			fill(canvas,at,r,[Vector2(-.68,-.05),Vector2(0,-.67),Vector2(.68,-.05),Vector2(.46,-.05),Vector2(.46,.55),Vector2(.11,.55),Vector2(.11,.18),Vector2(-.13,.18),Vector2(-.13,.55),Vector2(-.46,.55),Vector2(-.46,-.05)])
		"garage":
			line(canvas,at,r,Vector2(-.47,.48),Vector2(.30,-.28),.24)
			line(canvas,at,r,Vector2(.25,-.32),Vector2(.23,-.62),.19)
			line(canvas,at,r,Vector2(.27,-.24),Vector2(.59,-.28),.19)
			canvas.draw_circle(at+Vector2(-.47,.48)*r,r*.135,INK)
		"garden":
			fill(canvas,at,r,[Vector2(-.49,.24),Vector2(-.55,-.10),Vector2(-.31,-.45),Vector2(.55,-.54),Vector2(.48,-.02),Vector2(.18,.34),Vector2(-.23,.39)])
			line(canvas,at,r,Vector2(-.50,.59),Vector2(.25,-.19),.16)
		"flag":
			line(canvas,at,r,Vector2(-.39,.58),Vector2(-.39,-.61),.16)
			fill(canvas,at,r,[Vector2(-.39,-.53),Vector2(.59,-.53),Vector2(.37,-.24),Vector2(.59,.05),Vector2(-.39,.05)])
		"stadium":
			canvas.draw_rect(Rect2(at-Vector2(.62,.42)*r,Vector2(1.24,.84)*r),INK,false,maxf(1.,r*.14))
			line(canvas,at,r,Vector2(0,-.42),Vector2(0,.42),.13)
			canvas.draw_circle(at,r*.21,INK,false,maxf(1.,r*.13),true)
		"bus":
			canvas.draw_rect(Rect2(at+Vector2(-.58,-.69)*r,Vector2(1.16,1.12)*r),INK)
			canvas.draw_rect(Rect2(at+Vector2(-.36,-.42)*r,Vector2(.72,.40)*r),COLORS["bus"])
			for side in [-1.0,1.0]:
				canvas.draw_circle(at+Vector2(side*.30,.44)*r,r*.19,INK)
		"airport":
			fill(canvas,at,r,[Vector2(0,-.72),Vector2(.16,-.47),Vector2(.16,-.20),Vector2(.68,.13),Vector2(.68,.32),
				Vector2(.16,.15),Vector2(.13,.42),Vector2(.34,.55),Vector2(.34,.69),Vector2(0,.57),Vector2(-.34,.69),
				Vector2(-.34,.55),Vector2(-.13,.42),Vector2(-.16,.15),Vector2(-.68,.32),Vector2(-.68,.13),
				Vector2(-.16,-.20),Vector2(-.16,-.47)])
		"fuel":
			canvas.draw_rect(Rect2(at+Vector2(-.57,-.62)*r,Vector2(.76,1.16)*r),INK)
			canvas.draw_rect(Rect2(at+Vector2(-.41,-.46)*r,Vector2(.43,.32)*r),COLORS["fuel"])
			line(canvas,at,r,Vector2(.13,.36),Vector2(.52,.36),.15)
			line(canvas,at,r,Vector2(.52,.36),Vector2(.51,-.27),.15)
			line(canvas,at,r,Vector2(.51,-.27),Vector2(.29,-.51),.15)
		"lighthouse":
			fill(canvas,at,r,[Vector2(-.26,-.27),Vector2(.18,-.27),Vector2(.35,.61),Vector2(-.43,.61)])
			fill(canvas,at,r,[Vector2(-.39,-.37),Vector2(-.05,-.68),Vector2(.31,-.37)])
			line(canvas,at,r,Vector2(.36,-.26),Vector2(.66,-.42),.13)
			line(canvas,at,r,Vector2(.39,-.04),Vector2(.68,.05),.13)
		"courier":
			canvas.draw_rect(Rect2(at-Vector2(.55,.35)*r,Vector2(1.1,.76)*r),INK,false,r*.14)
			line(canvas,at,r,Vector2(-.52,-.29),Vector2(0,.05),.12)
			line(canvas,at,r,Vector2(0,.05),Vector2(.52,-.29),.12)
		"store":
			fill(canvas,at,r,[Vector2(-.49,-.15),Vector2(-.39,-.51),Vector2(.38,-.51),Vector2(.51,-.15)])
			canvas.draw_rect(Rect2(at+Vector2(-.42,-.09)*r,Vector2(.84,.57)*r),INK,false,r*.16)
			line(canvas,at,r,Vector2(.13,.03),Vector2(.13,.49),.13)
		"armory":
			canvas.draw_circle(at,r*.43,INK,false,r*.15,true)
			for axis in [Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT]:
				line(canvas,at,r,axis*.27,axis*.65,.13)
		"mosque":
			fill(canvas,at,r,[Vector2(-.48,.51),Vector2(-.48,.02),Vector2(-.34,-.22),Vector2(-.08,-.47),Vector2(.19,-.22),Vector2(.34,.02),Vector2(.34,.51)])
			line(canvas,at,r,Vector2(.51,-.45),Vector2(.51,.51),.17)
			canvas.draw_circle(at+Vector2(.51,-.55)*r,r*.102,INK)
		"bank":
			fill(canvas,at,r,[Vector2(-.65,-.25),Vector2(0,-.61),Vector2(.65,-.25)])
			for offset in [-.34,0.0,.34]:
				line(canvas,at,r,Vector2(offset,-.12),Vector2(offset,.35),.15)
			line(canvas,at,r,Vector2(-.58,.50),Vector2(.58,.50),.16)
		"office":
			canvas.draw_rect(Rect2(at+Vector2(-.4,-.60)*r,Vector2(.8,1.19)*r),INK,false,r*.13)
			for y in [-.33,-.03,.27]:
				line(canvas,at,r,Vector2(-.18,y),Vector2(.18,y),.12)
		"school":
			for side in [-1.0,1.0]:
				line(canvas,at,r,Vector2(0,-.30),Vector2(.56*side,-.47),.16)
				line(canvas,at,r,Vector2(0,.49),Vector2(.56*side,.32),.16)
				line(canvas,at,r,Vector2(.56*side,-.47),Vector2(.56*side,.32),.16)
			line(canvas,at,r,Vector2(0,-.30),Vector2(0,.49),.15)
		"car","personal_car","taxi":
			fill(canvas,at,r,[Vector2(-.65,.43),Vector2(-.65,-.08),Vector2(-.43,-.19),Vector2(-.28,-.53),Vector2(.26,-.53),Vector2(.43,-.19),Vector2(.65,-.08),Vector2(.65,.43)])
			for side in [-1.0,1.0]:
				canvas.draw_circle(at+Vector2(side*.40,.44)*r,r*.13,INK)
			line(canvas,at,r,Vector2(-.31,-.20),Vector2(.31,-.20),.10)
		"food":
			canvas.draw_rect(Rect2(at-Vector2(.55,.49)*r,Vector2(1.10,.98)*r),INK,false,r*.15)
			canvas.draw_circle(at,.24*r,INK)

static func fill(canvas: CanvasItem, at: Vector2, r: float, points: Array) -> void:
	var scaled = PackedVector2Array()
	for point in points: scaled.append(at+point*r)
	canvas.draw_colored_polygon(scaled,INK)

static func line(canvas: CanvasItem, at: Vector2, r: float, a: Vector2, b: Vector2, width: float) -> void:
	canvas.draw_line(at+a*r,at+b*r,INK,maxf(1,r*width),true)

static func paint_place(canvas: CanvasItem,id: String,at: Vector2,r: float) -> void:
	if id in ["hospital","clinic","pharmacy"]:
		paint(canvas,"",at,r)
		line(canvas,at,r,Vector2(-.5,0),Vector2(.5,0),.26)
		line(canvas,at,r,Vector2(0,-.5),Vector2(0,.5),.26)
		return
	paint(canvas,PLACE_ALIASES.get(id,id),at,r)
