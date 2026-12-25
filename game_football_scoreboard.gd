extends Control
## Shared broadcast scoreboard. No frame loop or independent clock.
## Football's existing UI tick supplies authoritative match state.
const GREEN=Color("75dda1")
const BLUE=Color("83baff")
const GOLD=Color("efd29b")
const INK=Color("f1f6fa")
const SOFT=Color("a7bac9")
const TEAM_NAMES=["НЕФТЧИ","ГОСТИ"]
var normal: Font
var bold: Font
var plate: StyleBoxFlat
var centre_plate: StyleBoxFlat
var footer_plate: StyleBoxFlat
var state: Array=[]
var goals=[0,0]
var timer_text="05:00"
var period_text="1-Й ТАЙМ"
var status_text="НАЧАЛО МАТЧА"
var phase="kickoff"
var local_team=0
var event_team=-1
var remaining_fraction=1.0
var status_color=SOFT
var revisions=0

func install() -> void:
	name="FootballScoreboard";mouse_filter=Control.MOUSE_FILTER_IGNORE
	normal=ThemeDB.fallback_font
	var weight=FontVariation.new();weight.base_font=normal;weight.variation_embolden=.7;bold=weight
	plate=box("11212f","324b5c",10);plate.shadow_color=Color(0,.02,.04,.30);plate.shadow_size=5;plate.shadow_offset=Vector2(0,3)
	centre_plate=box("1a3041","395164",0)
	footer_plate=box("10222f","324b5c",8)
	resized.connect(queue_redraw)
	FfcLocale.language_changed.connect(func(_language: String): queue_redraw())
	get_viewport().size_changed.connect(fit)
	fit();hide()

static func box(bg: String,border: String,radius: int) -> StyleBoxFlat:
	var style=StyleBoxFlat.new();style.bg_color=Color(bg);style.border_color=Color(border);style.set_border_width_all(1);style.set_corner_radius_all(radius);return style

func fit() -> void:
	var screen=get_viewport().get_visible_rect().size
	var width=minf(620,maxf(300,screen.x-200))
	set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	position=Vector2((screen.x-width)*.5,16);size=Vector2(width,128*width/620)

func update_match(match_state: RefCounted,slot: int) -> void:
	var seconds=maxi(0,ceili(match_state.DURATION-match_state.elapsed))
	var role="" if slot<0 else str(match_state.ROLE_NAMES[match_state.role(slot)])
	var latest=[int(match_state.score[0]),int(match_state.score[1]),seconds,int(match_state.half),str(match_state.phase),slot/11 if slot>=0 else -1,int(match_state.restart_team),role]
	if latest==state:return
	state=latest;goals=[latest[0],latest[1]];phase=latest[4];local_team=latest[5];event_team=1-latest[6]
	timer_text="%02d:%02d"%[seconds/60,seconds%60]
	period_text="%d-Й ТАЙМ"%latest[3]
	status_color=SOFT;status_text=role.to_upper()
	remaining_fraction=clampf(float(seconds)/match_state.DURATION,0,1)
	match phase:
		"goal":status_text="ГОЛ! · "+TEAM_NAMES[clampi(event_team,0,1)];status_color=GOLD
		"half_time":period_text="ПЕРЕРЫВ";status_text="ДАЛЕЕ · 2-Й ТАЙМ";status_color=GOLD
		"full_time":
			period_text="ФИНАЛ";status_color=GOLD
			status_text="НИЧЬЯ" if goals[0]==goals[1] else "ПОБЕДА · "+TEAM_NAMES[0 if goals[0]>goals[1] else 1]
		"kickoff":status_text="НАЧАЛО МАТЧА";status_color=GREEN
		"restart":status_text="МЯЧ ЗА ЛИНИЕЙ"
		"idle":status_text="ОЖИДАНИЕ ИГРОКОВ"
	revisions+=1;queue_redraw()

func text_at(rect: Rect2,value: String,font_size: int,color: Color,strong=false,align=HORIZONTAL_ALIGNMENT_CENTER) -> void:
	value=str(tr(value))
	var font=bold if strong else normal
	var width=font.get_string_size(value,align,-1,font_size).x
	var x=rect.position.x+(rect.size.x-width)*.5
	if align==HORIZONTAL_ALIGNMENT_LEFT:x=rect.position.x
	elif align==HORIZONTAL_ALIGNMENT_RIGHT:x=rect.end.x-width
	var y=rect.position.y+(rect.size.y-font.get_height(font_size))*.5+font.get_ascent(font_size)
	draw_string(font,Vector2(x,y),value,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,color)

func shield(at: Vector2,color: Color) -> void:
	var shape=PackedVector2Array([at+Vector2(-15,-18),at+Vector2(15,-18),at+Vector2(14,6),at+Vector2(0,20),at+Vector2(-14,6),at+Vector2(-15,-18)])
	draw_colored_polygon(shape,Color(color,.16));draw_polyline(shape,color,1.6,true)
	draw_arc(at+Vector2(0,-1),8,0,TAU,24,INK,1.2,true)
	var pentagon=PackedVector2Array()
	for i in 5:pentagon.append(at+Vector2(0,-1)+Vector2(sin(TAU*i/5),-cos(TAU*i/5))*3.5)
	draw_colored_polygon(pentagon,color)

func _draw() -> void:
	if plate==null:return
	var factor=size.x/620.0;draw_set_transform(Vector2.ZERO,0,Vector2.ONE*factor)
	draw_style_box(plate,Rect2(0,0,620,72))
	draw_rect(Rect2(1,12,5,48),GREEN);draw_rect(Rect2(614,12,5,48),BLUE)
	draw_style_box(centre_plate,Rect2(231,0,158,72))
	shield(Vector2(34,35),GREEN);shield(Vector2(586,35),BLUE)
	text_at(Rect2(62,14,163,29),TEAM_NAMES[0],21,INK,true,HORIZONTAL_ALIGNMENT_LEFT)
	text_at(Rect2(395,14,163,29),TEAM_NAMES[1],21,INK,true,HORIZONTAL_ALIGNMENT_RIGHT)
	text_at(Rect2(62,44,163,16),"ВАША КОМАНДА" if local_team==0 else "ЗЕЛЁНЫЕ",10,GREEN,false,HORIZONTAL_ALIGNMENT_LEFT)
	text_at(Rect2(395,44,163,16),"ВАША КОМАНДА" if local_team==1 else "СИНИЕ",10,BLUE,false,HORIZONTAL_ALIGNMENT_RIGHT)
	draw_circle(Vector2(279,13),2.5,GREEN if phase=="play" else GOLD)
	text_at(Rect2(286,5,56,16),"ФУТБОЛ",9,SOFT,true)
	text_at(Rect2(239,20,63,48),str(goals[0]),36,GREEN if phase=="goal" and event_team==0 else INK,true)
	text_at(Rect2(302,24,16,35),":",22,SOFT)
	text_at(Rect2(318,20,63,48),str(goals[1]),36,BLUE if phase=="goal" and event_team==1 else INK,true)
	draw_style_box(footer_plate,Rect2(202,71,216,56))
	draw_line(Vector2(310,79),Vector2(310,103),Color("3a5060"),1)
	draw_arc(Vector2(220,90),7,0,TAU,24,SOFT,1.2,true)
	draw_line(Vector2(220,90),Vector2(220,85),SOFT,1.3,true);draw_line(Vector2(220,90),Vector2(224,91),SOFT,1.3,true)
	text_at(Rect2(233,75,70,27),timer_text,21,INK,true)
	text_at(Rect2(318,75,91,27),period_text,12,GOLD,true)
	draw_line(Vector2(214,104),Vector2(406,104),Color("2d4353"),1)
	text_at(Rect2(209,106,202,18),status_text,10,status_color,true)
	draw_rect(Rect2(214,125,192,2),Color("304756"));draw_rect(Rect2(214,125,192*remaining_fraction,2),GREEN if local_team==0 else BLUE)
	draw_set_transform(Vector2.ZERO)
