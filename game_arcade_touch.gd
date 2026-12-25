extends Control
## Independent touch IDs; no polling, no second city controller.
var world: Node3D
var axis=Vector2.ZERO
var buttons: Dictionary={}
var fingers: Dictionary={}
var holds: Dictionary={}
var stick=-1
var looking=-1
var centre=Vector2.ZERO
var knob=Vector2.ZERO
var mobile=false
var run=false
var stick_base=Vector2.ZERO
var stick_scale=1.0
var rules: RefCounted

func install(game: Node3D) -> void:
	world=game;rules=world.mode_controls; mobile=OS.has_feature("android") or "--touch-preview" in OS.get_cmdline_user_args()
	mouse_filter=MOUSE_FILTER_IGNORE; set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	resized.connect(layout)
	if world.arcade_mode=="race":
		add("forward","↑"); add("back","↓"); add("brake","D"); add("recover","↻")
	elif world.arcade_mode=="tank": add("tank_precision","◎"); add("brake","(P)")
	else:
		add("fire","◎"); add("aim","⊕"); add("action","↑" if world.arcade_mode=="air" else "↻")
		if world.arcade_mode=="air": add("down","↓"); add("rocket","➤")
		else: add("view","◉"); add("jump","↑"); add("run","⇈");add("grenade","●");add("grenade_type","⇄")
	layout()
	if not mobile:hide()

func add(id: String,glyph: String) -> void:
	var b=Button.new(); b.text=glyph; b.mouse_filter=MOUSE_FILTER_IGNORE; b.focus_mode=FOCUS_NONE
	b.add_theme_font_size_override("font_size",30); b.custom_minimum_size=Vector2.ZERO; add_child(b); buttons[id]=b
	var style=StyleBoxFlat.new(); style.bg_color=Color(.06,.12,.18,.70); style.border_color=Color("8bcfc8"); style.set_border_width_all(2); style.set_corner_radius_all(35)
	b.add_theme_stylebox_override("normal",style)

func layout_specs() -> Dictionary:
	var result={"stick":Rect2(Vector2(31,size.y-204),Vector2(168,168))}
	var i=0
	for id in buttons:
		result[id]=Rect2(Vector2(size.x-95-(i%3)*85,size.y-115-(i/3)*90),Vector2(70,70));i+=1
	if world.arcade_mode=="race":
		result.forward=Rect2(size.x-128,size.y-143,102,102)
		result.back=Rect2(size.x-235,size.y-125,84,84)
		result.brake=Rect2(size.x-182,size.y-237,74,74)
		result.recover=Rect2(size.x-85,size.y-258,60,60)
	if world.arcade_mode=="tank":
		result.fire=Rect2(size.x-140,size.y-174,108,108)
		result.aim=Rect2(size.x-226,size.y-244,82,82)
		result.secondary=Rect2(size.x-231,size.y-146,80,80)
		result.ability=Rect2(size.x-321,size.y-140,72,72)
		result.closer=Rect2(size.x-142,size.y-365,64,64)
		result.farther=Rect2(size.x-216,size.y-365,64,64)
		result.tank_precision=Rect2(size.x-110,size.y-277,68,68)
		result.brake=Rect2(225,size.y-116,72,72)
	return result

func layout() -> void:
	if rules==null or size.x<=0 or size.y<=0:return
	clear()
	var specs=layout_specs();var stick_rect=rules.bounds("stick",specs.stick,size)
	stick_base=stick_rect.get_center();centre=stick_base;knob=centre;stick_scale=stick_rect.size.x/168.0
	for id in buttons:
		var rect=rules.bounds(id,specs[id],size)
		buttons[id].add_theme_font_size_override("font_size",roundi(30*rect.size.x/70))
		buttons[id].get_theme_stylebox("normal").set_corner_radius_all(roundi(rect.size.x*.5))
		buttons[id].position=rect.position;buttons[id].size=rect.size
	if world.arcade_mode=="tank" and world.tank_controls!=null:
		for id in ["fire","aim","secondary","ability","closer","farther"]:
			var b=world.tank_controls.button_for(id)
			var rect=rules.bounds(id,specs[id],size);b.set_anchors_and_offsets_preset(PRESET_TOP_LEFT);b.position=rect.position;b.size=rect.size
	queue_redraw()

func held(id: String) -> bool: return bool(holds.get(id,false))

func handle(event: InputEvent) -> bool:
	if not mobile: return false
	if event is InputEventScreenTouch:
		if event.pressed:
			if event.canceled or fingers.has(event.index) or event.index==stick or event.index==looking: return true
			for id in buttons:
				if buttons[id].get_global_rect().has_point(event.position):
					fingers[event.index]=id; holds[id]=true
					if world.arcade_mode=="tank":buttons[id].modulate=Color("ffca76")
					if id=="recover": world.recover_player()
					elif id=="action" and world.arcade_mode=="shooter":
						if world.arcade_network!=null and not world.arcade_network.authority(): world.arcade_network.request("reload")
						world.weapons.begin_reload()
					elif id=="aim" and world.arcade_mode=="shooter": world.set_shooter_aim(not world.shooter_aim)
					elif id=="rocket": world.air_fire(true)
					elif id=="view": world.first_person.toggle()
					elif id=="run": run=not run; buttons.run.modulate=Color("a3f3d9") if run else Color.WHITE
					elif id=="grenade" and world.utilities!=null:world.utilities.throw_local()
					elif id=="grenade_type" and world.utilities!=null:world.utilities.cycle()
					return true
			if stick<0 and ((rules.values.floating_stick and event.position.x<size.x*.42) or event.position.distance_to(stick_base)<100*stick_scale):
				stick=event.index;centre=event.position if rules.values.floating_stick else stick_base;move_stick(event.position);return true
			if world.arcade_mode!="race" and event.position.x>size.x*.42 and looking<0: looking=event.index; return true
		else:
			if fingers.has(event.index):
				var id=fingers[event.index]; fingers.erase(event.index)
				if id not in fingers.values():
					holds.erase(id)
					if world.arcade_mode=="tank":buttons[id].modulate=Color.WHITE
				return true
			if event.index==stick: stick=-1; axis=Vector2.ZERO;centre=stick_base; knob=centre; queue_redraw(); return true
			if event.index==looking: looking=-1; return true
	elif event is InputEventScreenDrag:
		if event.index==stick: move_stick(event.position); return true
		if event.index==looking: world.look(event.relative); return true
	return false

func move_stick(at: Vector2) -> void:
	axis=rules.stick((at-centre)/(70*stick_scale)); knob=centre+axis*65*stick_scale; queue_redraw()

func _draw() -> void:
	if not mobile: return
	draw_circle(centre,84*stick_scale,Color(.07,.15,.20,.60)); draw_arc(centre,84*stick_scale,0,TAU,48,Color("8bcfc8"),2)
	draw_circle(knob,30*stick_scale,Color(.30,.67,.70,.8))

func clear() -> void:
	if is_instance_valid(world) and world.arcade_mode=="tank":
		for b in buttons.values():b.modulate=Color.WHITE
	holds.clear(); fingers.clear(); stick=-1; looking=-1; axis=Vector2.ZERO;centre=stick_base; knob=centre; run=false
	if buttons.has("run"): buttons.run.modulate=Color.WHITE
	queue_redraw()

func _notification(what: int) -> void:
	if what in [NOTIFICATION_PAUSED,NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_WINDOW_FOCUS_OUT]: clear()
