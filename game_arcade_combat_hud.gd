extends Control
## Health snapshots at 10 Hz; projected plates are for tanks only.
var world: Node3D
var player_hp=100
var player_max=100
var contacts: Array=[]
var readout: Array=[]
var poll=0.0
var damage_until=0

func install(game: Node3D) -> void:
	world=game; mouse_filter=MOUSE_FILTER_IGNORE; set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	resized.connect(snapshot); snapshot.call_deferred()

func snapshot() -> void:
	var previous=player_hp
	player_hp=world.air_hull if world.arcade_mode=="air" else world.active_car.durability
	player_max=100 if world.arcade_mode=="air" else world.active_car.max_hp
	if player_hp<previous: damage_until=Time.get_ticks_msec()+450
	contacts.clear()
	readout.clear()
	if size.x<=130 or size.y<=170: queue_redraw(); return
	var actors: Array=[]
	if world.arcade_mode=="air":
		if is_instance_valid(world.enemy) and not world.enemy.defeated: actors.append(world.enemy)
	else:
		actors=world.tanks.duplicate()
		if world.arcade_network!=null:
			for p in world.arcade_network.lan.remote.values():
				if is_instance_valid(p.vehicle):actors.append(p.vehicle)
	for actor in actors:
		if not is_instance_valid(actor) or actor.get("disabled")==true: continue
		var ally=world.arcade_mode=="tank" and actor.team==world.local_team
		var values={"hp":actor.health if world.arcade_mode=="air" else actor.durability,"max":100 if world.arcade_mode=="air" else actor.max_hp}
		if not ally:readout.append(values)
		# Keep aircraft health in the sidebar: a plate would cover the aiming target.
		if world.arcade_mode=="air": continue
		if not world.tank_match.known(actor,world.local_team):continue
		var anchor=actor.global_position+Vector3.UP*3.4
		if world.camera.is_position_behind(anchor): continue
		if not world.ray(world.camera.global_position,anchor).is_empty():continue
		var at=world.camera.unproject_position(anchor)
		if contacts.any(func(c):return absf(c.at.x-at.x)<88 and absf(c.at.y-at.y)<25):continue
		if not Rect2(Vector2(65,85),size-Vector2(130,170)).has_point(at): continue
		contacts.append({"at":at,"hp":actor.durability,
			"model":actor.model_index,"max":actor.max_hp,"ally":ally,"name":preload("res://game_armor.gd").SHORT[actor.model_index]})
	queue_redraw()

func _process(delta: float) -> void:
	if not world.can_process() or get_tree().paused: return
	poll-=delta
	if poll<=0: poll=.1; snapshot()

func text_at(at: Vector2,value: String,color: Color,font_size=15) -> void:
	draw_string(ThemeDB.fallback_font,at,tr(value),HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,color)

func _draw() -> void:
	if world.arcade_mode=="tank":
		tank_hud()
		return
	var shift=Vector2(225,0) if world.touch_controls.mobile else Vector2.ZERO
	draw_rect(Rect2(Vector2(20,58)+shift,Vector2(268,78)),Color(.025,.07,.09,.90))
	if Time.get_ticks_msec()<damage_until: draw_rect(Rect2(Vector2(20,58)+shift,Vector2(268,78)),Color("ff7965"),false,3)
	text_at(Vector2(32,81)+shift,"ВАШ САМОЛЁТ" if world.arcade_mode=="air" else "ВАШ ТАНК",Color("b8d1df"))
	text_at(Vector2(32,103)+shift,"Прочность  %d / %d"%[player_hp,player_max],Color.WHITE,17)
	draw_rect(Rect2(Vector2(32,114)+shift,Vector2(244,10)),Color("334954"))
	draw_rect(Rect2(Vector2(32,114)+shift,Vector2(244*clampf(float(player_hp)/player_max,0,1),10)),Color("83dfac") if player_hp>player_max*.3 else Color("f68a6d"))
	for i in readout.size():
		var at=Vector2(20,144+i*46)+shift; var target=readout[i]
		draw_rect(Rect2(at,Vector2(268,40)),Color(.09,.035,.04,.87))
		text_at(at+Vector2(10,19),"ПРОТИВНИК %d   %d / %d"%[i+1,target.hp,target.max],Color("ffb4a5"),14)
		draw_rect(Rect2(at+Vector2(10,27),Vector2(248,6)),Color("533b3c"))
		draw_rect(Rect2(at+Vector2(10,27),Vector2(248*clampf(float(target.hp)/target.max,0,1),6)),Color("f18170"))
	for contact in contacts:
		var at: Vector2=contact.at-Vector2(74,48)
		draw_rect(Rect2(at,Vector2(148,46)),Color(.08,.035,.04,.87))
		text_at(at+Vector2(6,16),contact.name,Color("8ac8ff") if contact.ally else Color("ffae9d"),12)
		text_at(at+Vector2(6,31),"%d / %d"%[contact.hp,contact.max],Color.WHITE,13)
		draw_rect(Rect2(at+Vector2(6,36),Vector2(136,5)),Color("533b3c"))
		draw_rect(Rect2(at+Vector2(6,36),Vector2(136*clampf(float(contact.hp)/contact.max,0,1),5)),Color("f18170"))

func tank_hud():
	var team=world.tank_match
	if team==null:return
	for side in 2:
		var pct=team.progress[side]
		if pct<=0. and not team.contested[side]:continue
		var pos_cap=Vector2(size.x*.5-124,72+side*32)
		var tint=Color("ff8064") if side==world.local_team else Color("89e58b")
		var msg="Бой за базу" if team.contested[side] else ("Защитите базу" if side==world.local_team else "Захват базы")
		draw_rect(Rect2(pos_cap,Vector2(248,29)),Color("10212aea"))
		draw_rect(Rect2(pos_cap+Vector2(0,26),Vector2(248*pct,3)),tint)
		draw_string(ThemeDB.fallback_font,pos_cap+Vector2(0,19),str(tr(msg))+" "+"AB"[side]+"   %d%%"%roundi(pct*100),HORIZONTAL_ALIGNMENT_CENTER,248,15,tint)

	var center=size.x*.5
	var mobile=world.touch_controls.mobile
	var side=int(world.local_team)
	var green=Color("a5da61")
	var red=Color("ff7256")
	var gold=Color("ffcf77")
	var plate=Color("111912d9")
	var car=world.active_car
	var tl=maxi(0,ceili(world.time_left))
	var font=ThemeDB.fallback_font
	# Score counts destroyed vehicles. Each lozenge stands for a surviving tank.
	draw_rect(Rect2(center-169,8,338,33),Color("121b1ecc"))
	draw_rect(Rect2(center-169,39,169,2),green)
	draw_rect(Rect2(center,39,169,2),red)
	for i in 2:
		var sign_x=1 if i else -1
		var ink=green if i==0 else red
		var order=[]
		for unit in team.roster():
			if is_instance_valid(unit) and team.team_of(unit)==(side if i==0 else 1-side):order.append(unit)
		var kills=team.team_size-team.alive[1-side if i==0 else side]
		draw_string(font,Vector2(center+sign_x*19-16,33),str(kills),HORIZONTAL_ALIGNMENT_CENTER,32,23,ink)
		for j in team.team_size:
			var point=Vector2(center+sign_x*(51+j*22),24)
			if j<order.size():marker(point,order[j].model_index,Color("40453f") if order[j].disabled else ink)
	draw_rect(Rect2(center-38,41,76,23),plate)
	draw_string(font,Vector2(center-38,58),"%02d:%02d"%[tl/60,tl%60],HORIZONTAL_ALIGNMENT_CENTER,76,15,Color.WHITE)
	var accent=red if player_hp<player_max*.3 else green
	var pos=Vector2(16,15 if mobile else size.y-202)
	draw_rect(Rect2(pos,Vector2(224,148)),plate)
	draw_rect(Rect2(pos,Vector2(3,148)),accent)
	draw_string(font,pos+Vector2(12,23),tr(car.tank_label),HORIZONTAL_ALIGNMENT_LEFT,145,16,Color.WHITE)
	draw_string(font,pos+Vector2(133,23),str(roundi(absf(car.speed)*3.6))+" "+tr("км/ч"),HORIZONTAL_ALIGNMENT_RIGHT,80,14,Color("d3e2d0"))
	draw_rect(Rect2(pos+Vector2(12,32),Vector2(200,18)),Color("374337"))
	draw_rect(Rect2(pos+Vector2(12,32),Vector2(200.*player_hp/maxi(player_max,1),18)),accent.darkened(.41))
	draw_string(font,pos+Vector2(12,46),"%d / %d"%[player_hp,player_max],HORIZONTAL_ALIGNMENT_CENTER,200,14,Color.WHITE)
	var count=0
	for unit in team.roster():
		if is_instance_valid(unit) and not unit.disabled and team.team_of(unit)!=side and team.known(unit,side):count+=1
	draw_string(font,pos+Vector2(12,74),str(tr("Обзор %d м  ·  Целей %d"))%[roundi(car.view_range),count],HORIZONTAL_ALIGNMENT_LEFT,201,14,Color("c7dbbc"))
	draw_rect(Rect2(pos+Vector2(3,84),Vector2(221,38)),Color("0c161dd4"))
	draw_line(pos+Vector2(101,91),pos+Vector2(101,115),Color("45504b"))
	draw_string(font,pos+Vector2(12,108),tr("Урон"),HORIZONTAL_ALIGNMENT_LEFT,49,13,Color("dddfd7"))
	draw_string(font,pos+Vector2(55,109),str(car.match_damage),HORIZONTAL_ALIGNMENT_RIGHT,38,16,gold)
	draw_string(font,pos+Vector2(110,108),tr("Уничтожено"),HORIZONTAL_ALIGNMENT_LEFT,87,13,Color("dddfd7"))
	draw_string(font,pos+Vector2(196,109),str(car.match_destroyed),HORIZONTAL_ALIGNMENT_RIGHT,16,16,green)
	for i in 3:
		var caption=[tr("Блок"),tr("Захват"),tr("Защита")][i]
		var val=[car.blocked_hp,roundi(car.cap_points),roundi(car.def_points)][i]
		draw_string(font,pos+Vector2(4+73*i,140),str(caption)+" "+str(val),HORIZONTAL_ALIGNMENT_CENTER,73,11,Color("bce4f2"))
	if Time.get_ticks_msec()<damage_until:draw_rect(Rect2(pos,Vector2(224,148)),red,false,2.)
	if car.get_meta("spotted",false) and not car.disabled:
		var mark=pos+Vector2(0,150)
		draw_rect(Rect2(mark,Vector2(224,22)),Color("3b2118cf"))
		draw_string(font,mark+Vector2(0,16),tr("ВАС ОБНАРУЖИЛИ"),HORIZONTAL_ALIGNMENT_CENTER,224,13,gold)
	for c in contacts:
		var point=c.at-Vector2(49,46)
		if point.y<65 or (mobile and point.y<131 and point.x<243):continue
		if point.x<243 and point.y>pos.y-20 and point.y<pos.y+177:continue
		if mobile and point.x>size.x-303 and point.y<315:continue
		if not mobile and point.y>size.y-290 and point.x>size.x-312:continue
		var tint=green if c.ally else red
		draw_rect(Rect2(point,Vector2(98,25)),Color("0b100ecb"))
		draw_string(font,point+Vector2(0,15),c.name+"  "+str(c.hp),HORIZONTAL_ALIGNMENT_CENTER,98,12,tint)
		draw_rect(Rect2(point+Vector2(4,19),Vector2(90.*c.hp/c.max,3)),tint)
		var mark=point+Vector2(49,28)
		marker(mark+Vector2(0,6),c.model,tint)
	var progress=1.-clampf(car.fire_delay/car.cannon_reload,0,1)
	if progress<1.:
		draw_arc(size*.5,34,-PI*.5,TAU*progress-PI*.5,48,gold,3,true)

func marker(p:Vector2,model:int,ink:Color):
	var size_icon=6. if model==2 else 8.
	var shape=PackedVector2Array([p+Vector2.LEFT*size_icon,p+Vector2.UP*size_icon,p+Vector2.RIGHT*size_icon,p+Vector2.DOWN*size_icon])
	draw_colored_polygon(shape,ink)
	shape.append(shape[0])
	draw_polyline(shape,Color("101b24"),1.4,true)
	if model!=2:
		draw_line(p+Vector2(-4,4),p+Vector2(4,-4),Color("101b24"),2.4,true)
