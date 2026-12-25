extends Node3D
const Catalog=preload("res://game_arcade_catalog.gd")
const Settings=preload("res://game_settings.gd")
const MODELS=["sports","sedan","muscle","pickup","bike","tahoe"]
const LANES=[2.5,-2.5,-4.7,4.7]
const arcade_mode="race"
class Racer extends "res://game_car.gd":
	# Circuit collisions cost speed, never end a race or damage a career car.
	func apply_car_damage(_points: int) -> void:pass

var track=preload("res://game_race_track.gd").new()
var hud=preload("res://game_race_hud.gd").new()
var mode_controls=preload("res://game_mode_controls.gd").new()
var mode_controls_menu=preload("res://game_mode_controls_menu.gd").new()
var touch_controls=preload("res://game_arcade_touch.gd").new()
var camera=Camera3D.new()
var cars: Array[Racer]=[]
var progress=[-13.,-12.,-5.,-6.]
var slow_time=[0.,0.,0.,0.]
var countdown=3.
var elapsed=0.
var laps=0
var last_lap=0.
var best=INF
var wrong_way=false
var finished=false
var clean_run=true
var hint=""
var redraw_in=0.
var recover_in=0.
var pause_panel=PanelContainer.new()
var pause_button=Button.new()
var resume_button: Button
var title: Label
var detail: Label
var sound=AudioStreamPlayer.new()
var signal_sound=AudioStreamPlayer.new()

func _ready():
	get_node("/root/FfcAwards").begin_arcade()
	preload("res://game_session.gd").arcade_world_options=preload("res://game_session.gd").WORLD_DEFAULTS.duplicate()
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	mode_controls.install(arcade_mode)
	add_child(track)
	track.build(preload("res://game_arcade_maps.gd").selected(get_tree(),arcade_mode))
	plan_pace()
	var selected=clampi(int(get_tree().get_meta("race_car",0)),0,MODELS.size()-1)
	# Reserve two distinct places for the new vehicles, including the driver's choice.
	var grid=[MODELS[selected]]
	for id in ["tahoe","bike"]:
		if not grid.has(id):grid.append(id)
	var ordinary=MODELS.slice(0,4)
	ordinary.erase(grid[0])
	ordinary.shuffle()
	while grid.size()<4:grid.append(ordinary.pop_back())
	for i in 4:
		var model=grid[i]
		var car=Racer.new()
		car.assemble(load("res://assets/cars/"+model+".glb").instantiate(),model)
		add_child(car);cars.append(car)
		car.set_process_unhandled_key_input(false)
		car.speed_mode=3
		# Equal race gearing for all entrants, including the van.
		car.pickup_rate=9.8;car.steering_gain=1.32
		place(i)
		if model=="bike":
			car.bike_rider=preload("res://game_bike_rider.gd").new()
			car.bike_rider.install(car)
	add_child(camera);camera.current=true;camera.far=950
	follow(0,true)
	var ui=CanvasLayer.new();add_child(ui)
	ui.add_child(hud);hud.setup(self)
	ui.add_child(touch_controls);touch_controls.install(self)
	refresh_control_hints()
	ui.add_child(pause_button);pause_button.text="Ⅱ";pause_button.focus_mode=Control.FOCUS_NONE
	pause_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	pause_button.offset_left=-78;pause_button.offset_right=-16;pause_button.offset_top=16;pause_button.offset_bottom=80
	pause_button.pressed.connect(func():pause_game(true))
	var centered=CenterContainer.new();ui.add_child(centered)
	centered.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centered.mouse_filter=Control.MOUSE_FILTER_IGNORE
	centered.add_child(pause_panel);pause_panel.add_theme_stylebox_override("panel",Settings.panel())
	var col=VBoxContainer.new();col.custom_minimum_size.x=370;col.add_theme_constant_override("separation",10);pause_panel.add_child(col)
	title=Settings.title(col,"Пауза",28,Color("ffbe51"))
	detail=Settings.title(col,"",18,Settings.INK)
	resume_button=Settings.button(col,"Продолжить");resume_button.pressed.connect(func():pause_game(false))
	Settings.button(col,"Управление").pressed.connect(mode_controls_menu.open)
	Settings.button(col,"Играть заново").pressed.connect(func():Catalog.start(get_tree(),arcade_mode))
	Settings.button(col,"К мини-играм").pressed.connect(leave)
	pause_panel.hide()
	add_child(mode_controls_menu);mode_controls_menu.install(self,mode_controls)
	add_child(sound);sound.stream=tone(70,.3,true);sound.volume_db=-23;sound.play()
	add_child(signal_sound);signal_sound.stream=tone(640,.13,false);signal_sound.volume_db=-14

func tone(hz: int,duration: float,motor: bool):
	var wav=AudioStreamWAV.new();wav.mix_rate=16000;wav.format=AudioStreamWAV.FORMAT_16_BITS
	var n=roundi(duration*wav.mix_rate)
	var data=PackedByteArray();data.resize(2*n)
	for i in n:
		var t=float(i)/n
		var a=TAU*t*hz*duration
		var sample=(sin(a)+.48*sin(2*a)+.24*sin(5*a))*(.8+.18*sin(6*PI*t)) if motor else sin(a)*sin(PI*t)
		data.encode_s16(i*2,roundi(16000*sample))
	wav.data=data
	if motor:wav.loop_mode=AudioStreamWAV.LOOP_FORWARD;wav.loop_end=n
	return wav

func place(i: int):
	var car=cars[i]
	var d=progress[i]
	var dir=track.heading(d)
	car.position=track.lane(d,LANES[i])+Vector3.UP*.035
	car.rotation=Vector3(0,atan2(-dir.x,-dir.z),0)
	car.velocity=Vector3.ZERO;car.speed=0;car.lateral_speed=0;car.yaw_velocity=0
	car.rear_slip=0;car.steering=0;car.drifting=false
	slow_time[i]=0.

func recover_player():
	if recover_in>0 or countdown>0 or pause_panel.visible or finished:return
	recover(0);recover_in=1.5
	follow(0,true)

func recover(i: int):
	if i==0:clean_run=false
	# Rejoin behind the last valid progress, never ahead or inside another car.
	for attempt in 6:
		var p=track.lane(progress[i],LANES[i])
		var free=true
		for j in 4:
			if i!=j and cars[j].position.distance_squared_to(p)<36:free=false
		if free:break
		progress[i]-=6
	place(i)

var pace=PackedFloat32Array()
var race_lines=[2.5,-2.5,-4.7,4.7]
var stalled=[0.,0.,0.,0.]

func plan_pace():
	# Predict tight bends once. Back-propagate braking distance across the finish line.
	pace.resize(track.pts.size())
	for k in pace.size():
		var a=track.fronts[posmod(k-2,pace.size())]
		var b=track.fronts[(k+2)%pace.size()]
		var curvature=a.angle_to(b)/(4.*track.step)
		# Turn rate of the shared chassis declines with speed.
		var target=(sqrt(1.+.18*1.82/maxf(.00001,curvature))-1.)/.09
		pace[k]=clampf(target,16.,150./3.6)
	for k in range(2*pace.size()-1,-1,-1):
		var j=k%pace.size()
		pace[j]=minf(pace[j],sqrt(pow(pace[(j+1)%pace.size()],2)+2.*8.7*track.step))

func drive_ai(i: int,dt: float):
	var car=cars[i]
	var d=progress[i]
	var speed=maxf(0,car.speed)
	var ahead=clampf(speed*.42,8.,17.)
	var desired=pace[posmod(roundi((d+4)/track.step),pace.size())]*(1.-.012*maxi(0,i-1))
	var offset=float(LANES[i])*.7
	var side=track.heading(d).cross(Vector3.UP)
	var x=(car.position-track.center(d)).dot(side)
	var nearest=28.
	for j in cars.size():
		if j==i:continue
		var gap=wrapf(progress[j]-d,-track.length_m*.5,track.length_m*.5)
		if gap<=0 or gap>=nearest:continue
		var other_x=(cars[j].position-track.center(progress[j])).dot(side)
		if absf(other_x-offset)>2.7 and absf(other_x-x)>2.7:continue
		if gap>10 and cars[j].speed>speed+1.:continue
		nearest=gap
		var passing_side=signf(x-other_x) if absf(x-other_x)>.5 else (1. if other_x<0 else -1.)
		if absf(other_x+passing_side*3.6)>6.:passing_side=-passing_side
		offset=clampf(other_x+passing_side*3.6,-6.,6.)
		if gap<7. and absf(x-other_x)<2.: desired=minf(desired,maxf(6.,cars[j].speed-1.))
	race_lines[i]=move_toward(race_lines[i],offset,dt*5.)
	var local=car.to_local(track.lane(d+ahead,race_lines[i]))
	var steer=clampf(atan2(local.x,-local.z)*2.65,-1,1)
	car.drive(dt,1. if speed<desired else 0.,steer,false,false,false,false,1. if speed>desired+.65 else 0.)
	if speed<2.5 or progress[i]<stalled[i]+dt*1.1:slow_time[i]+=dt
	else:slow_time[i]=0.
	stalled[i]=d
	if slow_time[i]>1.8:recover(i)

func drive_player(dt: float):
	var steer=float(mode_controls.held("right"))-float(mode_controls.held("left"))
	var throttle=float(mode_controls.held("forward") or touch_controls.held("forward"))-float(mode_controls.held("back") or touch_controls.held("back"))
	if touch_controls.stick>=0:steer=touch_controls.axis.x
	var hand=mode_controls.held("brake") or touch_controls.held("brake")
	cars[0].drive(dt,throttle,steer,hand,false,true)

func advance(i: int):
	var car=cars[i]
	var d=track.project(car.position,progress[i])
	var r=track.heading(d).cross(Vector3.UP)
	var x=(car.position-track.center(d)).dot(r)
	# Leave room for the whole projected chassis at the continuous side rail.
	var edge=10.65-absf(r.dot(car.basis.x))*car.half_extent.x-absf(r.dot(car.basis.z))*car.half_extent.y
	if absf(x)>edge:
		if i==0:clean_run=false
		car.position-=r*(x-signf(x)*edge)
		car.speed*=.96;car.lateral_speed*=.35
	progress[i]=d
	if i==0:
		wrong_way=car.speed*(-car.basis.z).dot(track.heading(d)) < -2.
		if d>=(laps+1)*track.length_m:
			best=minf(best,elapsed-last_lap);last_lap=elapsed;laps+=1
			signal_sound.pitch_scale=1.8;signal_sound.play()

func _physics_process(dt: float):
	if pause_panel.visible or get_node("/root/FfcLoading").busy:return
	var before=ceili(countdown)
	countdown=maxf(-1,countdown-dt)
	if before>0 and ceili(countdown)!=before:
		signal_sound.pitch_scale=1.5 if countdown<=0 else .8;signal_sound.play()
	if countdown<=0:
		elapsed+=dt;recover_in=maxf(0,recover_in-dt)
		drive_player(dt)
		for i in range(1,4):drive_ai(i,dt)
		for i in 4:advance(i)
		follow(dt)
		sound.pitch_scale=.88+absf(cars[0].speed)*.039
		if laps>=3:
			get_node("/root/FfcAwards").race_result(self)
			finished=true;pause_game(true)
	redraw_in-=dt
	if redraw_in<=0 or finished:
		hud.queue_redraw();redraw_in=.05

func rank() -> int:
	var place_no=1
	for i in range(1,4):
		if progress[i]>progress[0]:place_no+=1
	return place_no

func follow(dt: float,snap=false):
	var car=cars[0]
	var front=-car.basis.z
	var destination=car.position-front*7.5+Vector3.UP*3.65
	var d=track.project(destination,progress[0])
	var side=track.heading(d).cross(Vector3.UP)
	var offset=(destination-track.center(d)).dot(side)
	destination-=side*(offset-clampf(offset,-10.,10.))
	camera.position=destination if snap else camera.position.lerp(destination,1.-exp(-dt*12))
	camera.look_at(car.position+front*6+Vector3.UP*1.1)
	camera.fov=64+absf(car.speed)*.24

func clock_text(seconds: float) -> String:
	var ticks=floori(seconds*100)
	return "%02d:%02d.%02d"%[ticks/6000,ticks/100%60,ticks%100]

func refresh_control_hints():
	var c=mode_controls
	hint="%s / %s  %s    ·    %s / %s  %s    ·    %s  %s    ·    %s  %s    ·    F1"%[c.key_label("forward"),c.key_label("back"),tr("Газ / тормоз"),c.key_label("left"),c.key_label("right"),tr("Руль"),c.key_label("brake"),tr("Дрифт"),c.key_label("recover"),tr("На трассу")]

func pause_game(value: bool):
	if finished and not value:return
	pause_panel.visible=value;pause_button.visible=not value
	touch_controls.clear();touch_controls.visible=touch_controls.mobile and not value
	sound.stream_paused=value;signal_sound.stream_paused=value
	title.text=tr("Финиш") if finished else tr("Пауза")
	detail.text="%s   %d / 4     ·     %s"%[tr("МЕСТО"),rank(),clock_text(elapsed)]
	if best<INF:detail.text+="\n"+tr("Лучший круг")+"    "+clock_text(best)
	resume_button.visible=not finished


func _input(event: InputEvent):
	if mode_controls_menu.is_open():return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_ESCAPE:
		if finished:leave()
		else:pause_game(not pause_panel.visible)
		get_viewport().set_input_as_handled();return
	if pause_panel.visible:return
	if (event is InputEventScreenTouch or event is InputEventMouseButton) and pause_button.get_global_rect().has_point(event.position):return
	if touch_controls.handle(event):get_viewport().set_input_as_handled()
	elif mode_controls.matches(event,"recover") and event.is_pressed():recover_player()

func _exit_tree():
	preload("res://game_session.gd").arcade_world_options.clear()

func leave():
	get_tree().set_meta(&"ffc_return_arcade",true)
	get_node("/root/FfcLoading").open(preload("res://game_session.gd").MENU)

func _notification(what):
	if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_WINDOW_FOCUS_OUT] and is_node_ready() and not finished:pause_game(true)
