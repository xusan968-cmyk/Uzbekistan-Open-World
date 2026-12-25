extends RefCounted
## One shared synthetic sample, voiced at three pitches. No asset downloads.
static var report:AudioStreamWAV
static var clang:AudioStreamWAV
static var vapour:GradientTexture2D
const RATE=22050

static func prepare():
	if report!=null:return
	var pcm=PackedByteArray()
	var samples=int(RATE*1.85)
	pcm.resize(2*samples)
	var rng=RandomNumberGenerator.new()
	rng.seed=5249
	var low=0.
	var mid=0.
	var phase=0.
	var echoes=[.141,.224,.39]
	for i in samples:
		var t=float(i)/RATE
		var noise=rng.randf_range(-1.,1.)
		low+=.028*(noise-low)
		mid+=.31*(noise-mid)
		phase+=TAU*(47.+112.*exp(-t*28.))/RATE
		var snap=(noise-mid)*exp(-t*63.)*1.45
		var thump=(sin(phase)*.76+sin(phase*1.96)*.32+low*2.6)*exp(-t*9.)
		var air=(mid*1.15+low*3.6)*exp(-t*4.7)
		var echo=0.
		for shift in echoes:
			if t>shift:
				echo+=float(pcm.decode_s16((i-roundi(shift*RATE))*2))/32768.*.22
		var amp=tanh(snap+thump+air+echo)*minf(1.,t*550.)*minf(1.,(1.85-t)*4.)
		pcm.encode_s16(i*2,roundi(amp*27800.))
	report=AudioStreamWAV.new()
	report.format=AudioStreamWAV.FORMAT_16_BITS
	report.mix_rate=RATE
	report.data=pcm
	var ramp=Gradient.new()
	ramp.offsets=PackedFloat32Array([0.,.35,1.])
	ramp.colors=PackedColorArray([Color.WHITE,Color(1,1,1,.6),Color.TRANSPARENT])
	vapour=GradientTexture2D.new()
	vapour.gradient=ramp
	vapour.fill=GradientTexture2D.FILL_RADIAL
	vapour.fill_from=Vector2(.5,.5)
	vapour.fill_to=Vector2(1,.5)
	vapour.width=64
	vapour.height=64

static func metal(at:Vector3,world:Node3D,pierced:bool):
	if DisplayServer.get_name()=="headless":return
	if clang==null:
		var pcm=PackedByteArray()
		pcm.resize(2*8192)
		for i in 8192:
			var t=float(i)/RATE
			var wave=sin(6252.*t)*.39+sin(11460.*t)*.25+sin(2067.*t)*.3
			pcm.encode_s16(i*2,roundi(24000.*wave*exp(-t*18.)*minf(1.,t*980.)))
		clang=AudioStreamWAV.new()
		clang.mix_rate=RATE
		clang.format=AudioStreamWAV.FORMAT_16_BITS
		clang.data=pcm
	var bell=AudioStreamPlayer3D.new()
	world.add_child(bell)
	bell.global_position=at
	bell.stream=clang
	bell.pitch_scale=.58 if pierced else 1.07
	bell.volume_db=-7.
	bell.max_distance=90
	bell.unit_size=12
	bell.finished.connect(bell.queue_free)
	bell.play()

static func cloud(root:Node3D,offset:Vector3,drift:Vector3,radius:float,duration:float,colour:Color):
	var puff=Sprite3D.new()
	puff.texture=vapour
	puff.shaded=false
	puff.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	puff.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	puff.modulate=colour
	puff.pixel_size=radius/64.
	root.add_child(puff)
	puff.position=offset
	var anim=puff.create_tween().set_parallel(true)
	anim.tween_property(puff,"position",offset+drift,duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	anim.tween_property(puff,"scale",Vector3.ONE*3.4,duration)
	anim.tween_property(puff,"modulate:a",0.,duration)

static func fire(tank:Node3D):
	prepare()
	var audio=tank.ammunition_flash
	audio.stream=report
	audio.pitch_scale=[.96,.78,1.21,1.08][tank.model_index]
	audio.max_distance=270
	audio.volume_db=-5.
	audio.play()
	if DisplayServer.get_name()=="headless":return
	var flash=Node3D.new()
	tank.get_tree().current_scene.add_child(flash)
	flash.global_position=tank.muzzle()
	var forward=-tank.gun.global_basis.z
	var side=tank.gun.global_basis.x
	var scale_fx=[1.,1.24,.8,.94][tank.model_index]
	cloud(flash,Vector3.ZERO,forward*1.8,1.6*scale_fx,.105,Color(1,.57,.12,.96))
	cloud(flash,Vector3.ZERO,forward*.7,.95*scale_fx,.072,Color(1,.94,.69,1))
	for sign_x in [-1.,1.]:
		cloud(flash,forward*.2,side*sign_x*1.85+Vector3.UP*.5,1.5*scale_fx,.75,Color(.74,.70,.63,.6))
		cloud(flash,tank.global_position-flash.global_position+side*sign_x*1.55+Vector3.UP*.35,side*sign_x*1.4,1.45*scale_fx,.82,Color(.58,.48,.37,.52))
	cloud(flash,forward*.8,forward*2.55+Vector3.UP*.97,1.52*scale_fx,1.1,Color(.58,.58,.55,.69))
	var life=flash.create_tween()
	life.tween_interval(1.12)
	life.tween_callback(flash.queue_free)

static func kick(remaining:float)->float:
	# Snap back in 60 ms, then slide forward into battery.
	var age=clampf(.38-remaining,0.,.38)
	return smoothstep(0.,.06,age)*(1.-smoothstep(.06,.38,age))

static func follow(w:Node3D,tank:Node3D):
	var basis=Basis.from_euler(Vector3(w.pitch,w.yaw,0))
	var pulse=kick(tank.recoil_left)
	var focus=tank.global_position+Vector3.UP*3.54
	var wanted=focus+basis.z*(w.tank_controls.camera_distance(8.45)+.19*pulse)
	var obstruction=w.ray(focus,wanted)
	if not obstruction.is_empty():wanted=obstruction.position-basis.z*.24
	w.camera.global_transform=Transform3D(basis.rotated(basis.x,pulse*.008),wanted)
	w.camera.fov=54.+pulse*1.2
