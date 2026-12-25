extends Node
const Motion=preload("res://game_motion.gd")
const Session=preload("res://game_session.gd")
class CannonButton extends Button:
	var icon_id="fire"
	var lit=false
	var model=0
	var fill=1.
	func glyph(c:Vector2,r:float,ink:Color):
		var d=r*.45
		if icon_id in ["closer","farther"]:
			draw_line(c-Vector2(d,0),c+Vector2(d,0),ink,3.,true)
			if icon_id=="closer":draw_line(c-Vector2(0,d),c+Vector2(0,d),ink,3.,true)
		elif icon_id=="secondary":
			match model:
				0:
					var aim=Vector2(.71,-.71)*d
					var right=aim.orthogonal()
					draw_colored_polygon(PackedVector2Array([c+aim*1.28,c-right*.26-aim*.64,c+right*.26-aim*.64]),ink)
					for i in [-1.,1.]:draw_line(c-aim*.37,c-aim*.89+right*i*.53,ink,2.6,true)
					draw_line(c-aim*.79,c-aim*1.25,ink,2.5,true)
				1:
					for i in [-1.,0.,1.]:
						var pos=c+Vector2(d*i*.63,0)
						draw_line(pos+Vector2(0,d*.53),pos-Vector2(0,d*.6),ink,d*.36,true)
						draw_circle(pos-Vector2(0,d*.6),d*.18,ink)
						draw_line(pos+Vector2(-d*.24,d*.78),pos+Vector2(d*.24,d*.78),ink,2.,true)
				2:
					draw_arc(c+Vector2(0,d*.29),d*.65,-.38,PI+.31,20,ink,3.,true)
					draw_line(c-Vector2(0,d*.75),c+Vector2(0,d*.95),ink,3.,true)
					draw_arc(c-Vector2(0,d*.8),d*.22,0,TAU,20,ink,2.,true)
		else:
			match model:
				0:
					for i in [-1.,1.,0.]:draw_circle(c+Vector2(i*d*.6,absf(i)*d*.37-d*.24),d*.49,ink)
					draw_line(c+Vector2(-d*.8,d*.83),c+Vector2(d*.8,d*.83),ink,2.,true)
				1:
					for v in [Vector2.UP,Vector2.RIGHT]:draw_line(c-v*d,c+v*d,ink,d*.61,true)
				2:
					for off in [Vector2(-.62,.42),Vector2(.62,.42),Vector2(0,-.54)]:
						draw_arc(c+off*d,d*.43,0,TAU,20,ink,2.,true)
						draw_circle(c+off*d,d*.17,ink)
				3:
					for i in [-1.,1.]:
						draw_arc(c+Vector2(i*d*.58,0),d*.36,0,TAU,16,ink,2.3,true)
						draw_line(c+Vector2(i*d*.16,-d*.58),c+Vector2(i*d*.78,-d*.58),ink,2.2,true)
					draw_line(c+Vector2(d*.16,-d*.9),c+Vector2(-d*.16,d*.9),ink,2.4,true)
	func _draw() -> void:
		var c=size*.5
		var r=minf(c.x,c.y)
		var ink=Color("ffd078") if icon_id=="fire" else Color("9cdeef")
		draw_circle(c,r-2,Color("152a35e5") if not lit else Color("47606eec"))
		draw_arc(c,r-3,0,TAU,56,ink,2.5,true)
		draw_arc(c,r-9,0,TAU,56,Color(ink,.26),1.4,true)
		if icon_id not in ["fire","optic"]:
			if icon_id=="secondary":ink=Color("ffc470")
			elif icon_id=="ability":ink=Color("76e5bc")
			draw_arc(c,r-4,-PI*.5,TAU*maxf(.001,fill)-PI*.5,48,ink,3.,true)
			glyph(c,r,ink if fill>=.995 else ink.darkened(.31))
			return
		if icon_id=="fire":
			preload("res://game_touch_icons.gd").paint(self,icon_id,Rect2(size*.19,size*.62),ink)
		else:
			draw_arc(c,r*.41,0,TAU,32,ink,2,true)
			for d in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:draw_line(c+d*r*.21,c+d*r*.6,ink,2.5,true)
			draw_circle(c,2,ink)
const EXTRA=["secondary","ability","closer","farther"]
const Equipment=preload("res://game_tank_kit.gd")
var extras={}
var aux_held=false
var aux_seq=0
var skill_seq=0
var aux_pending=false
var skill_pending=false

func aux_input(id:String,down:bool):
	match id:
		"secondary":
			aux_held=down
			if down:
				aux_seq=(aux_seq+1)&15
				aux_pending=true
		"ability":
			if down:
				skill_seq=(skill_seq+1)&15
				skill_pending=true
		"closer","farther":
			if down:step_zoom(1 if id=="closer" else -1)

func step_zoom(steps:int):
	var last=FIRST_OPTIC+OPTIC_FOV.size()-1
	if touch_zoom and quick_level+steps<FIRST_OPTIC:
		touch_zoom=false
		wheel_level=FIRST_OPTIC-1
		quick_level=3
	elif (held_zoom or touch_zoom) and wheel_level<FIRST_OPTIC:
		quick_level=clampi(quick_level+steps,FIRST_OPTIC,last)
	else:wheel_level=clampi(wheel_level+steps,-4,last)
	scan_in=0.

func button_for(id:String)->Button:
	if id=="fire":return fire_button
	if id=="aim":return zoom_button
	return extras[id]

func clear_aux():
	aux_held=false
	aux_pending=false
	skill_pending=false

func update_equipment(mobile:bool):
	var kit=car.kit
	var idx=car.model_index
	sight.missile_lock=kit.lock/Equipment.LOCK_TIME if idx==0 else 0.
	var profile=world.get("mode_controls")
	sight.magazine=kit.clip if idx==Shell.Armor.SCOUT else -1
	sight.tracks_left=kit.tracks_left
	var names=[tr(Equipment.SECONDARY[idx]),tr(Equipment.ABILITY[idx])]
	for i in 2:
		var action=EXTRA[i]
		var b=extras[action]
		var cd=kit.cooldown if i==0 else kit.skill_cd
		var total=Equipment.RELOAD[idx] if i==0 else Equipment.SKILL_CD[idx]
		var pct=1.-cd/total
		var detail=("%.1f"%cd) if cd>0. else str(tr("ГОТОВ"))
		var tint=Color("ffc470") if i==0 else Color("76e5bc")
		if i==0 and idx==0 and cd>0.:
			detail+="  ·  "+str(tr("Захват"))+" %d%%"%floori(sight.missile_lock*100.)
		elif i==0 and idx==0:
			pct=kit.lock/Equipment.LOCK_TIME
			if pct<1.:detail=str(tr("Захват"))+" %d%%"%floori(pct*100.)
			elif kit.lock_left>0.:detail=str(tr("Захват"))+" · %.1f"%kit.lock_left
			else:detail=str(tr("Цель захвачена"))
		elif i==0 and idx==1 and cd<=0.:detail="%d / %d"%[kit.rounds,Equipment.MAG]
		elif i==1:
			if kit.interrupted>0.:
				detail=str(tr("Прервано"))
				tint=Color("ff8072")
			elif kit.repair>0.:
				pct=1.-kit.repair/Equipment.REPAIR_TIME
				detail=str(tr("+%d ОЗ/с · %.1f с"))%[mini(Equipment.REPAIR_PER_SECOND,car.max_hp-car.durability),kit.repair]
			elif kit.smoke>0.:detail="%.1f / %.1f"%[kit.smoke,cd]
			elif kit.field>0.:detail="%d · %.1f"%[kit.mines.size(),cd]
			elif idx==1 and car.durability>=car.max_hp:detail="100%"
		if idx==Shell.Armor.LEOPARD:
			if i==0:
				detail="%d / %d"%[Shell.Armor.penetration(idx,sight.distance),Shell.Armor.damage_at(idx,sight.distance)]
				pct=clampf(float(sight.distance)/Shell.Armor.BOOST_RANGE,0.,1.)
			elif kit.track_armed:detail=str(tr("Заряжено"))
		var key="" if mobile or (idx==Shell.Armor.LEOPARD and i==0) else ((profile.key_label(action) if profile!=null else ["Z","X"][i])+"  ")
		sight.cards[i]=[key+names[i],detail,pct,tint]
		if b.model!=idx or absf(b.fill-pct)>.009 or b.lit!=(action in fingers.values()):
			b.model=idx
			b.fill=pct
			b.lit=action in fingers.values()
			b.queue_redraw()
	for id in EXTRA:extras[id].visible=mobile and (id!="secondary" or idx!=Shell.Armor.LEOPARD)

var world: Node3D
var car: CharacterBody3D
var sight: Control
var layer: CanvasLayer
var zoom_button: Button
var fire_button: Button
var touch_zoom=false
var held_fire=false
var held_zoom=false
var fingers: Dictionary={}
var pending: Array[Dictionary]=[]
var aim_at=Vector3.ZERO
var hit_at=Vector3.ZERO
var scan_in=0.0
var was_active=false
var options: CanvasLayer

static func mount(city: Node3D) -> Node:
	var result=load("res://game_player_tank.gd").new(); result.world=city; result.name="TankControls"
	city.add_child(result); result.build(); return result

func build() -> void:
	layer=CanvasLayer.new(); layer.layer=19; add_child(layer)
	sight=preload("res://game_tank_sight.gd").new(); sight.mouse_filter=Control.MOUSE_FILTER_IGNORE
	layer.add_child(sight); sight.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	zoom_button=CannonButton.new(); zoom_button.icon_id="optic"; zoom_button.flat=true; zoom_button.focus_mode=Control.FOCUS_NONE
	zoom_button.mouse_filter=Control.MOUSE_FILTER_IGNORE
	sight.add_child(zoom_button); zoom_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	zoom_button.offset_left=-195; zoom_button.offset_right=-115; zoom_button.offset_top=-375; zoom_button.offset_bottom=-300
	zoom_button.pressed.connect(func(): touch_zoom=not touch_zoom)
	fire_button=CannonButton.new(); fire_button.flat=true; fire_button.focus_mode=Control.FOCUS_NONE
	fire_button.name="TankFire"; fire_button.tooltip_text="Огонь — нажать или удерживать"; fire_button.mouse_filter=Control.MOUSE_FILTER_IGNORE
	sight.add_child(fire_button); fire_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	fire_button.offset_left=-100; fire_button.offset_right=-20; fire_button.offset_top=-375; fire_button.offset_bottom=-300
	for id in EXTRA:
		var b=CannonButton.new()
		b.name="Tank_"+id
		b.icon_id=id
		b.flat=true
		b.focus_mode=Control.FOCUS_NONE
		b.mouse_filter=Control.MOUSE_FILTER_IGNORE
		extras[id]=b
		sight.add_child(b)
	sight.hide()
	if not world.scene_file_path.is_empty() and world.get("mode_controls")==null:
		options=preload("res://game_tank_controls_options.gd").new(); add_child(options); options.install(self)

func active() -> bool:
	if get_tree().paused: return false
	var selected=world.get("active_car")
	return selected!=null and selected.get("turret")!=null and not selected.disabled and world.player.health>0 and not world.vehicle_access.active and not world.hud.phone.visible and world.football.local_slot<0

# A detent at zero is the standard chase camera. Continue forward into
# the sight. Holding the aim button has its own remembered magnification.
const OPTIC_FOV=[38.,25.,16.,10.]
const FIRST_OPTIC=2
var wheel_level=0
var quick_level=3
var wheel_fraction=0.
var chase_scale=1.
var lens_fov=25.
var previous_fov=0.

func zoomed() -> bool:
	return active() and (touch_zoom or held_zoom or wheel_level>=FIRST_OPTIC)

func optical_fov()->float:
	var level=wheel_level if wheel_level>=FIRST_OPTIC else quick_level
	return OPTIC_FOV[level-FIRST_OPTIC]

func camera_distance(base:float)->float:
	return base*chase_scale if chase_scale!=1. and active() else base

func scroll(event:InputEventMouseButton)->bool:
	if event.device<0 or event.button_index not in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:return false
	if event.pressed:
		var direction=1. if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1.
		if wheel_fraction*direction<0.:wheel_fraction=0.
		wheel_fraction+=direction*(event.factor if event.factor>0. else 1.)
		var steps=int(wheel_fraction)
		wheel_fraction-=steps
		step_zoom(steps)
	get_viewport().set_input_as_handled()
	return true

func restore_fov():
	if previous_fov>0.:
		world.camera.fov=previous_fov
		previous_fov=0.

func precision() -> bool:
	var pressed=world.mode_controls.held("precision") if world.get("mode_controls")!=null else Session.held(KEY_SHIFT)
	return active() and (pressed or (world.touch_controls!=null and world.touch_controls.held("tank_precision")))

func look_scale() -> float:
	return (.27*optical_fov()/25. if zoomed() else (.45 if precision() else 1.0))*(options.sensitivity if options!=null else 1.0)

const Shell=preload("res://game_tank_shell.gd")

func advance(delta: float) -> void:
	for i in range(pending.size()-1,-1,-1):
		if Shell.advance(pending[i],world,delta):pending.remove_at(i)
	if not active():
		clear_aux();car=null; held_fire=false; held_zoom=false; fingers.clear(); touch_zoom=false; return
	car=world.active_car
	car.speed_mode=1; car.advance_reload(delta)
	car.recoil_left=maxf(0,car.recoil_left-delta)
	car.gun.position.z=car.barrel_rest+preload("res://game_tank_fx.gd").kick(car.recoil_left)*.38
	var rotation=Vector3(-world.pitch if world.scene_file_path.contains("fergana_osm") else world.pitch,world.yaw,0)
	var view=Basis.from_euler(rotation)
	var origin=car.turret.global_position+Vector3.UP*.5
	if zoomed():origin=car.gun.global_position
	elif world.get("tank_match")!=null:origin=car.global_position+Vector3.UP*3.54
	var query=PhysicsRayQueryParameters3D.create(origin,origin-view.z*800,Motion.WORLD|Motion.CAR|Motion.RESIDENT,[car.get_rid(),world.player.get_rid()])
	var hit=world.get_world_3d().direct_space_state.intersect_ray(query)
	aim_at=hit.get("position",origin-view.z*800)
	var aim=aim_at-car.gun.global_position
	var yaw=atan2(-aim.x,-aim.z)
	car.turret.global_rotation.y=rotate_toward(car.turret.global_rotation.y,yaw,delta*(.65 if precision() else 1.6))
	car.gun.rotation.x=move_toward(car.gun.rotation.x,clampf(atan2(aim.y,Vector2(aim.x,aim.z).length()),-.20,.65),delta*.8)
	car.kit.human(world.player,aux_pending,skill_pending,aux_held)
	aux_pending=false
	skill_pending=false
	if is_processing():update_sight(delta)
	if held_fire: fire()

# Guests receive turret pose from the host. The reticle is always local.
func update_sight(delta:float):
	scan_in-=delta
	if scan_in>0.:return
	scan_in=.05
	var start=car.gun.global_position
	var dir=-car.gun.global_basis.z
	var hit=Shell.trace(car,start,start+dir*800,world.player)
	hit_at=hit.get("position",start+dir*800)
	sight.armour_hint=""
	sight.indicator=Shell.Indicator.NONE
	if not hit.has("zone") or hit.collider.disabled or Equipment.screened(get_tree(),start,hit_at):return
	if car.has_meta("tank_team") and car.get_meta("tank_team")==hit.collider.get_meta("tank_team",-1):return
	var metres=car.gun.global_position.distance_to(hit.position)
	var result=Shell.evaluate(hit,dir,car.model_index,metres)
	sight.armour_hint=str(tr(Shell.Armor.ZONES[result.zone]))+"   "+str(result.resistance)+" / "+str(Shell.Armor.penetration(car.model_index,metres))
	sight.indicator=Shell.indicator(car,hit,result)

func _physics_process(delta: float) -> void:
	if world.get("arcade_network")!=null and not world.arcade_network.authority(): return
	if world.get("arcade_mode")=="tank" or (world.get("professions")!=null and world.professions.can_process()): advance(delta)

func fire() -> void:
	if world.get("arcade_network")!=null and not world.arcade_network.authority(): return
	if not active(): return
	car=world.active_car
	if car.fire_delay>0: return
	var start=car.muzzle()
	var scatter=Vector2.from_angle(car.aim_random.randf_range(0,TAU))*sqrt(car.aim_random.randf())*car.shell_spread
	var end=start+car.gun.global_basis*Vector3(scatter.x,scatter.y,-1)*800
	var hit=Shell.trace(car,car.gun.global_position,end,world.player)
	var at:Vector3=hit.get("position",end)
	if car.model_index==Shell.Armor.LEOPARD and (skill_pending or car.kit.want_skill) and car.kit.skill_cd<=0.:
		car.kit.activate_skill()
		skill_pending=false
		car.kit.want_skill=false
	pending.append(Shell.launch(car,car.gun.global_position,end,world.player))
	car.after_shot(); car.recoil_left=.38
	world.weapons.make_pulse(start,Color("ffbe71"),.28,.85,.24)
	if car.model_index!=Shell.Armor.LEOPARD:world.weapons.trail(start,at)
	preload("res://game_tank_fx.gd").fire(car)
	get_tree().call_group("ffc_civilian_crowds","frighten",start,100.0)

func apply_view() -> bool:
	if not zoomed():
		restore_fov()
		return false
	if previous_fov==0.:
		previous_fov=world.camera.fov
		lens_fov=optical_fov()
	var selected=world.active_car
	world.camera.global_transform=selected.gun.global_transform
	world.camera.global_position=selected.muzzle()+selected.gun.global_basis*Vector3(0,0,-.16)
	world.camera.fov=lens_fov+preload("res://game_tank_fx.gd").kick(selected.recoil_left)*1.15; return true

func _process(_delta: float) -> void:
	var enabled=active(); sight.visible=enabled
	if not enabled:
		if was_active:
			clear_aux()
			restore_fov()
			wheel_level=0
			wheel_fraction=0.
			chase_scale=1.
			scan_in=0.
			sight.indicator=Shell.Indicator.NONE
			sight.armour_hint=""
		was_active=false
		return
	var response=1.-exp(-_delta*16.)
	chase_scale=lerpf(chase_scale,pow(1.24,-mini(1,wheel_level)),response)
	if absf(chase_scale-1.)<.0001:chase_scale=1.
	lens_fov=lerpf(lens_fov,optical_fov(),response)
	car=world.active_car; sight.report(car.impact_report,car.model_index); sight.reload_time=car.cannon_reload; sight.optic=zoomed(); sight.ready_to_fire=car.fire_delay<=0; sight.reload=car.fire_delay
	if not is_physics_processing():update_sight(_delta)
	if sight.optic:apply_view()
	sight.magnification=tan(deg_to_rad(27.))/tan(deg_to_rad(lens_fov*.5))
	sight.distance=roundi(car.gun.global_position.distance_to(hit_at))
	sight.hit_point=Vector2.INF if world.camera.is_position_behind(hit_at) else world.camera.unproject_position(hit_at)
	if sight.optic:sight.hit_point=sight.size*.5
	sight.aligned=sight.hit_point.distance_to(sight.size*.5)<10.
	var touch_visible=world.touch_controls!=null and world.touch_controls.is_visible_in_tree()
	zoom_button.visible=touch_visible; fire_button.visible=touch_visible
	update_equipment(touch_visible)
	if touch_visible:
		for b in [zoom_button,fire_button]:
			var light_on=zoomed() if b==zoom_button else held_fire
			if b.lit!=light_on:b.lit=light_on;b.queue_redraw()
	world.hud.sight.hide(); world.hud.controls.text=""
	sight.queue_redraw(); was_active=true

func consume_input(event: InputEvent) -> bool:
	if not active(): return false
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		var custom=world.get("mode_controls")
		if custom==null or not (custom.matches(event,"fire") or custom.matches(event,"aim")):return scroll(event)
	if world.get("mode_controls")!=null and (event is InputEventKey or event is InputEventMouseButton):
		if event is InputEventMouseButton and (OS.has_feature("android") or "--touch-preview" in OS.get_cmdline_user_args() or event.device<0):return false
		var controls=world.mode_controls
		var handled=false
		for id in EXTRA:
			if controls.matches(event,id):
				aux_input(id,event.pressed)
				handled=true
		if controls.matches(event,"aim"):
			held_zoom=event.pressed
			handled=true
		if controls.matches(event,"fire"):
			held_fire=event.pressed
			if event.pressed:fire()
			handled=true
		if handled:get_viewport().set_input_as_handled()
		return handled
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		# Android duplicates the first touch (including the driving stick) as a mouse click.
		# Only genuine desktop mouse input may fire through this path.
		if OS.has_feature("android") or "--touch-preview" in OS.get_cmdline_user_args() or event.device<0: return false
		if event.button_index==MOUSE_BUTTON_LEFT and options.fire_binding!=0: return false
		if event.button_index==MOUSE_BUTTON_RIGHT and options.zoom_binding!=0: return false
		if event.button_index==MOUSE_BUTTON_LEFT:
			held_fire=event.pressed
			if event.pressed: fire()
		else: held_zoom=event.pressed
		get_viewport().set_input_as_handled(); return true
	if event is InputEventKey and not event.echo:
		var key=Session.command(event.physical_keycode if event.physical_keycode else event.keycode)
		var index=[KEY_Z,KEY_X,KEY_EQUAL,KEY_MINUS].find(key)
		if index>=0:
			aux_input(EXTRA[index],event.pressed)
			get_viewport().set_input_as_handled()
			return true
		if options.fire_binding>0 and key==(KEY_Q if options.fire_binding==1 else KEY_CTRL):
			held_fire=event.pressed
			if event.pressed: fire()
			get_viewport().set_input_as_handled(); return true
		if options.zoom_binding==1 and key==KEY_ALT:
			held_zoom=event.pressed; get_viewport().set_input_as_handled(); return true
	if event is InputEventKey and Session.command(event.physical_keycode)==KEY_SHIFT:
		get_viewport().set_input_as_handled(); return true
	if event is InputEventScreenTouch:
		if event.pressed and not event.canceled:
			if fingers.has(event.index): return true
			for id in EXTRA:
				if extras[id].visible and extras[id].get_global_rect().has_point(event.position):
					fingers[event.index]=id
					aux_input(id,true)
					get_viewport().set_input_as_handled()
					return true
			if fire_button.get_global_rect().has_point(event.position): fingers[event.index]="fire"; held_fire=true; fire()
			elif zoom_button.get_global_rect().has_point(event.position): fingers[event.index]="zoom"
			else: return false
		elif fingers.has(event.index):
			var action=fingers[event.index]
			fingers.erase(event.index)
			if action in EXTRA:aux_input(action,false)
			elif action=="fire": held_fire="fire" in fingers.values()
			elif not event.canceled and zoom_button.get_global_rect().has_point(event.position):
				if wheel_level>=FIRST_OPTIC:
					wheel_level=0
					touch_zoom=false
				else:touch_zoom=not touch_zoom
				scan_in=0.
		else: return false
		get_viewport().set_input_as_handled(); return true
	return false

func _notification(what: int) -> void:
	if what in [NOTIFICATION_PAUSED,NOTIFICATION_WM_WINDOW_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED]: clear_aux();held_fire=false; held_zoom=false; fingers.clear(); touch_zoom=false
	if what==NOTIFICATION_PAUSED and sight!=null: sight.hide()
