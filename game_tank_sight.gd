extends Control
var ready_to_fire=true
var optic=false
var distance=0
var reload=0.0
var reload_time=5.0
var hit_point=Vector2.INF
var aligned=true
var controls_hint=""
var cards=[[],[]]
var missile_lock=0.
var magazine=-1
var tracks_left=0.

func equipment_bar():
	if cards[0].is_empty() or cards[1].is_empty():return
	var font=ThemeDB.fallback_font
	var compact=OS.has_feature("android") or "--touch-preview" in OS.get_cmdline_user_args()
	var w=clampf(size.x*.145,138.,194.)
	for i in 2:
		var card=cards[i]
		var ink:Color=card[3]
		var p=Vector2(size.x*.5+(w+8)*float(i-1)+4.,size.y-(85. if compact else 120.))
		draw_rect(Rect2(p,Vector2(w,53)),Color("101e24e9"))
		draw_rect(Rect2(p,Vector2(3,53)),ink)
		draw_string(font,p+Vector2(12,20),card[0],HORIZONTAL_ALIGNMENT_LEFT,w-18,16,Color.WHITE)
		draw_string(font,p+Vector2(12,41),card[1],HORIZONTAL_ALIGNMENT_LEFT,w-18,14,ink)
		draw_rect(Rect2(p+Vector2(3,50),Vector2((w-3)*clampf(card[2],0.,1.),3)),ink)


var armour_hint=""
const Shell=preload("res://game_tank_shell.gd")
const DOT=[Color("f4f6f7"),Color("ff3d37"),Color("ffdc34"),Color("46ff74")]
var indicator=Shell.Indicator.NONE
var magnification=1.
var last_report=0
var result_until=0
var result_text=""
var result_ink=Color.WHITE

func report(code:int,model:int):
	if code==last_report:return
	last_report=code
	var status=code&3
	var zone=(code>>2)&15
	var spec=preload("res://game_armor.gd")
	if status==0 or zone>=spec.ZONES.size():return
	var label=str(tr(["","Пробитие","Не пробито","Рикошет"][status]))
	result_text=label+"  ·  "+str(tr(spec.ZONES[zone]))
	if status==1:result_text+="  −"+str((code>>16)&255)
	if code&(1<<24):result_text+="  ·  "+str(tr("Гусеница сбита"))
	result_ink=Color("89f5c2") if status==1 else Color("ffb78b")
	result_until=Time.get_ticks_msec()+1550

func banner(where:Vector2,caption:String,ink:Color):
	var font=ThemeDB.fallback_font
	var w=font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x
	draw_rect(Rect2(where.x-w*.5-10,where.y-17,w+20,24),Color("0b171ddf"))
	draw_string(font,where-Vector2(w*.5,0),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,15,ink)

func _draw() -> void:
	var center=size*.5
	var ink=Color("a6e7b3") if ready_to_fire else Color("e8c184")
	if optic:
		draw_rect(Rect2(Vector2.ZERO,Vector2(size.x,24)),Color(0,.025,.015,.65))
		draw_rect(Rect2(Vector2(0,size.y-24),Vector2(size.x,24)),Color(0,.025,.015,.65))
		for side in [-1,1]:
			draw_line(center+Vector2(side*24,0),center+Vector2(side*180,0),ink,1.0,true)
			for tick in 6: draw_line(center+Vector2(side*(40+tick*24),-4),center+Vector2(side*(40+tick*24),4),ink,1,true)
			draw_line(center+Vector2(0,side*23),center+Vector2(0,side*110),ink,1,true)
	else:
		for vector in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
			draw_line(center+vector*11,center+vector*22,Color("173029"),4,true)
			draw_line(center+vector*11,center+vector*22,ink,2,true)
	# Readiness stays on the cross and reload bar. Only the gun marker
	# shows armour, even while the turret is catching up with the camera.
	if missile_lock>0.:
		var ring=Color("ffcd75") if missile_lock<1. else Color("8dfbe1")
		for i in 4:
			var a=i*PI*.5+.16
			draw_arc(center,28,a,a+1.25,16,Color("102027cf"),4.,true)
			draw_arc(center,28,a,a+1.25*missile_lock,16,ring,2.5,true)
	var tone=DOT[indicator]
	if not aligned:draw_circle(center,1.8,DOT[0],true,-1.,true)
	if hit_point.is_finite() and Rect2(Vector2.ZERO,size).has_point(hit_point):
		var radius=4.2 if indicator!=Shell.Indicator.NONE else 2.5
		var edge=Color("0a121ae6")
		draw_arc(hit_point,9,0,TAU,32,edge,3.5,true)
		draw_arc(hit_point,9,0,TAU,32,tone,1.5,true)
		draw_circle(hit_point,radius+1.55,edge,true,-1.,true)
		draw_circle(hit_point,radius,tone,true,-1.,true)
	var font=ThemeDB.fallback_font
	var caption=(str(tr("ГОТОВ")) if ready_to_fire else str(tr("ЗАРЯЖАНИЕ · %.1f с"))%reload)+"    "+str(tr("%d м"))%distance
	if optic:caption+="    %.1f×"%magnification
	var width_text=font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
	draw_rect(Rect2(center+Vector2(-width_text*.5-10,43),Vector2(width_text+20,25)),Color(.02,.05,.04,.78))
	draw_string(font,center+Vector2(-width_text*.5,62),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,16,ink)
	if not ready_to_fire:
		draw_rect(Rect2(center+Vector2(-78,73),Vector2(156,4)),Color(.04,.08,.06,.7))
		draw_rect(Rect2(center+Vector2(-78,73),Vector2(156*clampf(1-reload/reload_time,0,1),4)),ink)
	if Time.get_ticks_msec()<result_until:
		banner(center-Vector2(0,83),result_text,result_ink)
	elif not armour_hint.is_empty():
		banner(center-Vector2(0,83),armour_hint,tone)
	if magazine>=0:
		for i in 5:
			var p=center+Vector2(-39+i*16,83)
			draw_rect(Rect2(p,Vector2(13,8)),Color("132127"))
			if i<magazine:draw_rect(Rect2(p+Vector2.ONE,Vector2(11,6)),Color("ffd581"))
	if tracks_left>0.:banner(center+Vector2(0,119),str(tr("Гусеница сбита"))+" · %.1f"%tracks_left,Color("ffae79"))
	equipment_bar()
	if OS.has_feature("android") or "--touch-preview" in OS.get_cmdline_user_args():return
	var hint="ТАНК · WASD гусеницы · ЛКМ огонь · ПКМ оптика · Shift точное наведение"
	if OS.has_feature("android") or "--touch-preview" in OS.get_cmdline_user_args(): hint="ТАНК · Стик — гусеницы · Снаряд — огонь · Прицел — оптика · ⚙ управление"
	if not controls_hint.is_empty():hint=controls_hint
	hint=str(tr(hint))
	if not OS.has_feature("android") and "--touch-preview" not in OS.get_cmdline_user_args():hint+=" · "+str(tr("Колесо — масштаб"))
	var width=font.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x
	draw_rect(Rect2(Vector2((size.x-width)*.5-10,size.y-52),Vector2(width+20,28)),Color(.02,.05,.04,.78))
	draw_string(font,Vector2((size.x-width)*.5,size.y-33),hint,HORIZONTAL_ALIGNMENT_LEFT,-1,15,ink)
