extends Control
const INK=Color("f6fcff")
const GOLD=Color("ffbf47")
const MINT=Color("58efce")
const PANEL=Color(.03,.065,.12,.91)
var race: Node3D
var route=PackedVector2Array()
var origin: Vector2
var scale_map: float
var font: Font
var face: FontVariation

func setup(game):
	race=game;mouse_filter=MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	font=get_theme_default_font()
	face=FontVariation.new();face.base_font=font;face.variation_embolden=.7
	var bounds=Rect2(Vector2.ZERO,Vector2.ZERO)
	for v in race.track.pts:bounds=bounds.expand(Vector2(v.x,v.z))
	origin=bounds.get_center()
	scale_map=138/maxf(bounds.size.x,bounds.size.y)
	for v in race.track.pts:route.append(map_point(v))
	route.append(route[0])
	resized.connect(queue_redraw)

func map_point(v: Vector3):
	return (Vector2(v.x,v.z)-origin)*scale_map+Vector2(101,172)

func write_at(p: Vector2,s: String,n: int,c=INK,centered=false,bold=false):
	var f=face if bold else font
	if centered:p.x-=f.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,n).x*.5
	draw_string(f,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,n,c)

func _draw():
	if race==null:return
	draw_rect(Rect2(16,16,238,64),PANEL)
	draw_rect(Rect2(16,16,5,64),GOLD)
	write_at(Vector2(33,41),tr("МЕСТО"),14,GOLD)
	write_at(Vector2(33,69),"%d / 4"%race.rank(),25,INK,false,true)
	write_at(Vector2(143,41),tr("КРУГ"),14,MINT)
	write_at(Vector2(143,69),"%d / 3"%mini(3,race.laps+1),25,INK,false,true)
	draw_rect(Rect2(size.x*.5-96,16,192,54),PANEL)
	write_at(Vector2(size.x*.5,53),race.clock_text(race.elapsed),27,INK,true,true)
	draw_rect(Rect2(size.x-262,16,166,64),PANEL)
	var speed=roundi(absf(race.cars[0].speed)*3.6)
	write_at(Vector2(size.x-245,58),"%03d"%speed,32,INK,false,true)
	write_at(Vector2(size.x-171,55),tr("км/ч"),17,GOLD)
	draw_rect(Rect2(size.x-262,76,166*minf(speed/150.,1.),4),MINT)
	draw_circle(Vector2(101,172),81,Color(.02,.055,.085,.68))
	draw_polyline(route,Color("71909e"),6,true)
	draw_polyline(route,INK,1.5,true)
	draw_line(route[0]-Vector2(7,0),route[0]+Vector2(7,0),GOLD,3)
	for i in range(3,0,-1):draw_circle(map_point(race.cars[i].position),4,Color("ff795c"))
	var p=map_point(race.cars[0].position)
	var vec=Vector2.UP.rotated(-race.cars[0].rotation.y)
	draw_colored_polygon(PackedVector2Array([p+vec*10,p-vec*6+vec.orthogonal()*6,p-vec*6-vec.orthogonal()*6]),MINT)
	if race.countdown>-.76:
		var mid=Vector2(size.x*.5,size.y*.31)
		draw_circle(mid,48,PANEL)
		write_at(mid+Vector2(0,17),str(ceili(race.countdown)) if race.countdown>0 else "GO",48,GOLD if race.countdown>0 else MINT,true,true)
	elif race.wrong_way:
		draw_rect(Rect2(size.x*.5-160,84,320,40),PANEL)
		write_at(Vector2(size.x*.5,111),tr("Обратное направление"),18,GOLD,true,true)
	if not race.touch_controls.mobile:
		var hint=race.hint
		var w=font.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+28
		draw_rect(Rect2((size.x-w)/2,size.y-44,w,34),PANEL)
		write_at(Vector2(size.x*.5,size.y-21),hint,16,INK,true)
