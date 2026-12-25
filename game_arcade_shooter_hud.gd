extends Control
var world: Node3D
var poll=0.0
func install(game: Node3D) -> void:
	world=game; mouse_filter=MOUSE_FILTER_IGNORE; set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	resized.connect(queue_redraw)
func _process(delta: float) -> void:
	if not world.can_process(): return
	poll-=delta
	if poll<=0: poll=.15; queue_redraw()
func text_at(at: Vector2,value: String,color: Color,font_size=18) -> void:
	draw_string(ThemeDB.fallback_font,at,tr(value),HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,color)
func _draw() -> void:
	var centre=size.x*.5
	draw_rect(Rect2(centre-175,18,350,65),Color("112731"))
	draw_rect(Rect2(centre-175,18,7,65),Color("66b9ed")); draw_rect(Rect2(centre+168,18,7,65),Color("ec8b77"))
	text_at(Vector2(centre-148,44),"СИНИЕ",Color("93d5ff"),15); text_at(Vector2(centre+70,44),"КРАСНЫЕ",Color("ffb5a5"),15)
	text_at(Vector2(centre-45,55),"%d : %d"%world.score,Color.WHITE,28)
	text_at(Vector2(centre-147,70),"РАУНД %d"%world.round_number,Color("bbd1dc"),12)
	text_at(Vector2(centre+3,70),"ДО %d ПОБЕД"%world.SHOOTER_WIN_SCORE,Color("e8cb94"),12)
	text_at(Vector2(centre+82,70),"%d:%02d"%[maxi(0,ceili(world.time_left))/60,maxi(0,ceili(world.time_left))%60],Color.WHITE,14)
	draw_rect(Rect2(24,24,200,74),Color("10262f"))
	text_at(Vector2(38,49),"СНАРЯЖЕНИЕ",Color("9ec1ce"),12); text_at(Vector2(38,81),"$%d"%world.match_cash,Color("8ee3bc"),27)
	var base=Vector2(245,size.y-110)
	draw_rect(Rect2(base,Vector2(240,78)),Color("112731")); text_at(base+Vector2(14,26),"ОЗ  %d / 100"%world.player.health,Color.WHITE,20)
	draw_rect(Rect2(base+Vector2(14,45),Vector2(210,12)),Color("334b54")); draw_rect(Rect2(base+Vector2(14,45),Vector2(2.1*world.player.health,12)),Color("82dfb3"))
	text_at(base+Vector2(14,72),"БРОНЯ %d"%world.player.body_armor,Color("91b7da"),12)
	if world.utilities!=null:
		var kind=world.utilities.selected;text_at(Vector2(size.x-390,145),"G · %s ×%d · C сменить"%[world.utilities.NAMES[kind],world.utilities.inventory(world.player)[kind]],Color("d7c7a6"),14)
	var slot=world.weapons.selected
	if slot>=0:
		var at=Vector2(size.x-285,size.y-130)
		if world.touch_controls.mobile: at.y=160
		draw_rect(Rect2(at,Vector2(260,96)),Color("112731")); text_at(at+Vector2(14,25),world.weapons.ITEMS[slot].name,Color("afd5df"),16)
		text_at(at+Vector2(14,66),"%d / %d"%[world.weapons.rounds[slot],world.weapons.reserves[slot]],Color.WHITE,30)
		if world.weapons.reload_left>0: text_at(at+Vector2(14,86),"ПЕРЕЗАРЯДКА",Color("ffd39a"),12)
	if world.buy_left>0:text_at(Vector2(centre-115,109),"ПОКУПКА · %d с"%ceili(world.buy_left)+("" if world.touch_controls.mobile else " · "+world.mode_controls.key_label("shop")),Color("ffe2a4"),18)
