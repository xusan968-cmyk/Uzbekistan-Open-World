extends RefCounted

const Session = preload("res://game_session.gd")
const Car = preload("res://game_car.gd")
const SECTION = "resume_v1"

static func money(world: Node3D) -> int:
	if "moscow" in world.scene_file_path: return world.rubles
	if "shanghai" in world.scene_file_path: return world.yuan
	return world.courier.wallet

static func set_money(world: Node3D,amount: int) -> void:
	if "moscow" in world.scene_file_path: world.rubles = amount
	elif "shanghai" in world.scene_file_path: world.yuan = amount
	else: world.courier.wallet = amount

static func car_state(car: CharacterBody3D) -> Dictionary:
	if not is_instance_valid(car): return {}
	return {"transform":car.global_transform,"model":str(car.get_meta("model_id","sedan")),
		"fuel":car.fuel,"durability":car.durability,"disabled":car.disabled,
		"speed":car.speed,"lateral_speed":car.lateral_speed,"velocity":car.velocity,
		"burn":car.damage.burn_progress,"speed_mode":car.speed_mode,"drive_gear":car.drive_gear}

static func save(world: Node3D) -> Error:
	if world.get("persistence_enabled")==false: return OK
	if world.get("player")==null: return ERR_UNCONFIGURED
	# Capture live values BEFORE legacy save routines re-read the disk balance.
	var cash = money(world)
	var actor: CharacterBody3D = world.player
	var active: CharacterBody3D = world.get("active_car")
	var seated = is_instance_valid(active) and not actor.active
	var state = {"scene":world.scene_file_path,"at":actor.global_position,
		"health":actor.health,"energy":actor.energy,"satiety":actor.satiety,"housing_revision":3,"heading":actor.heading,"velocity":actor.velocity,
		"knockback":actor.knockback,"dazed":actor.dazed,"yaw":world.yaw,"pitch":world.pitch,
		"money":cash,"selected":world.weapons.selected,"seated":seated,
		"personal":car_state(world.get("personal_car")),"vehicle":car_state(active),
		"personal_driver":active==world.get("personal_car")}
	state["metro"] = preload("res://game_resume_metro.gd").capture(world)
	state["activity"] = preload("res://game_resume_activity.gd").capture(world)
	if world.get("first_person")!=null: state["first_person"]=world.first_person.enabled
	if world.get("football")!=null: state["football"] = world.football.capture()
	if world.get("professions")!=null:
		state["professions"]=world.professions.capture()
		if active!=null and active.has_meta("profession_vehicle"): state["seated"]=false
	var law: Node = world.get("law")
	if law!=null:
		state["law"] = {"level":law.level,"hidden_for":law.hidden_for,"last_seen":law.last_seen,
			"time_at_five":law.escalation.time_at_five,"contact_at_five":law.escalation.contact_at_five,
			"major_incidents":law.escalation.major_incidents}
	if world.has_method("save_progress"): world.save_progress()
	else: world.mechanics.save_inventory()
	set_money(world,cash)
	if world.get("story")!=null: world.story.persist()
	var data = ConfigFile.new()
	var error = data.load(Session.progress_path())
	if error!=OK and error!=ERR_FILE_NOT_FOUND: return error
	data.set_value(SECTION,"state",state)
	if world.get("professions")!=null:
		data.set_value("professions","completed",world.professions.completed)
		data.set_value("professions","earned_"+world.professions.city,world.professions.earned)
		data.set_value("professions","serial",world.professions.serial)
	data.set_value("career","current",world.scene_file_path)
	var section = "moscow" if "moscow" in world.scene_file_path else ("shanghai" if "shanghai" in world.scene_file_path else "courier")
	var key = "rubles" if section=="moscow" else ("yuan" if section=="shanghai" else "wallet")
	data.set_value(section,key,cash)
	if world.get("family")!=null: world.family.write_to(data)
	if world.get("aviation")!=null: world.aviation.write_to(data)
	world.hud.phone.device.save()
	# Write and rename in the same directory, so a failed write keeps the last save.
	var target = Session.progress_path()
	var pending = target+".resume.tmp"
	error = data.save(pending)
	if error!=OK: return error
	error = DirAccess.rename_absolute(pending,target)
	if error!=OK: DirAccess.remove_absolute(pending)
	return error

static func leave(world: Node3D) -> bool:
	if save(world)!=OK:
		world.show_notice("Не удалось сохранить игру. Освободите место и попробуйте снова")
		return false
	var tree = world.get_tree()
	tree.paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var lan = world.get_node_or_null("/root/FfcLan")
	if lan!=null and lan.is_room(): lan.close()
	tree.root.get_node("FfcLoading").open.call_deferred(Session.MENU)
	return true

static func valid_position(value: Variant) -> bool:
	return value is Vector3 and value.is_finite() and absf(value.x)<15000 and absf(value.z)<15000 and value.y> -80 and value.y<2500

static func restore_car(car: CharacterBody3D,state: Dictionary) -> bool:
	var pose: Variant = state.get("transform")
	if not pose is Transform3D or not pose.is_finite() or not valid_position(pose.origin): return false
	car.global_transform = pose
	car.fuel = Car.saved_fuel(state.get("fuel"),Car.saved_model(str(state.get("model","sedan"))))
	var saved_hp=clampi(int(state.get("durability",180)),0,car.durability_limit())
	if saved_hp==0 and car.has_method("sync_wreck"):
		car.disabled=true
		car.sync_wreck(false)
	car.set_condition(saved_hp)
	car.speed_mode = clampi(int(state.get("speed_mode",1)),1,3)
	car.drive_gear = clampi(int(state.get("drive_gear",1)),-1,1)
	car.disabled = bool(state.get("disabled",car.durability==0))
	car.speed = clampf(float(state.get("speed",0)),-60,60)
	car.lateral_speed = clampf(float(state.get("lateral_speed",0)),-40,40)
	var velocity: Variant = state.get("velocity",Vector3.ZERO)
	car.velocity = velocity if velocity is Vector3 and velocity.is_finite() else Vector3.ZERO
	if car.has_method("sync_wreck"):car.sync_wreck(false)
	car.damage.burn_progress = clampf(float(state.get("burn",0)),0,1)
	return true

static func restore(world: Node3D) -> void:
	if world.get("persistence_enabled")==false: return
	var data = ConfigFile.new()
	if data.load(Session.progress_path())!=OK: return
	var state: Variant = data.get_value(SECTION,"state",{})
	if not state is Dictionary or state.get("scene","")!=world.scene_file_path: return
	if not valid_position(state.get("at")): return
	if "fergana_osm" in world.scene_file_path and int(state.get("housing_revision",1))<3:
		var old_home := Vector3(840,.05,700) if int(state.get("housing_revision",1))<2 else Vector3(-360,.05,1520)
		var old_at: Vector3 = state.at
		if absf(old_at.x-old_home.x)<14 and absf(old_at.z-old_home.z)<12 and old_at.y>2:
			state["at"] = old_at+preload("res://game_housing.gd").FERGANA_HOME-old_home
	if world.has_method("fit_resume_to_map"):
		state = world.fit_resume_to_map(state)
	world.player.stand_at(state.at)
	world.player.health = clampi(int(state.get("health",100)),0,100)
	world.player.energy = clampf(float(state.get("energy",world.player.energy)),0,100)
	world.player.satiety = clampf(float(state.get("satiety",world.player.satiety)),0,100)
	world.player.heading = float(state.get("heading",0))
	world.player.avatar.rotation.y = world.player.heading
	world.yaw = float(state.get("yaw",world.yaw))
	world.pitch = float(state.get("pitch",world.pitch))
	if world.get("first_person")!=null:
		world.first_person.enabled=bool(state.get("first_person",false))
		world.get_tree().set_meta("ffc_first_person",world.first_person.enabled)
	set_money(world,maxi(0,int(state.get("money",1000))))
	var velocity: Variant = state.get("velocity",Vector3.ZERO)
	if velocity is Vector3 and velocity.is_finite(): world.player.velocity = velocity
	var knockback: Variant = state.get("knockback",Vector3.ZERO)
	if knockback is Vector3 and knockback.is_finite(): world.player.knockback = knockback
	world.player.dazed = clampf(float(state.get("dazed",0)),0,10)
	if world.get("safe_position")!=null: world.safe_position = state.at
	if world.get("last_ground")!=null: world.last_ground = state.at
	if state.get("personal") is Dictionary: restore_car(world.personal_car,state.personal)
	if state.get("metro") is Dictionary: preload("res://game_resume_metro.gd").restore(world,state.metro)
	if bool(state.get("seated",false)) and state.get("vehicle") is Dictionary:
		var car: CharacterBody3D = world.personal_car
		if not bool(state.get("personal_driver",true)):
			var model = Car.saved_model(str(state.vehicle.get("model","sedan")))
			if model not in Car.MODEL_DIMENSIONS: model = "sedan"
			car = Car.new()
			car.assemble(load("res://assets/cars/%s.glb" % model).instantiate(),model)
			car.set_meta("model_id",model)
			world.add_child(car)
			if world.get("parked_cars")!=null: world.parked_cars.append(car)
			else: world.driving_system.parked.append(car)
			car.character_struck.connect(func(_person,_speed): world.law.report(true,true))
		if restore_car(car,state.vehicle):
			world.active_car = car
			car.uses_fuel = true
			world.player.set_seated(true)
			if world.get("driving")!=null:
				world.car = car
				world.driving = true
	if state.get("activity") is Dictionary: preload("res://game_resume_activity.gd").restore(world,state.activity)
	var owns: Array = world.mechanics.owns if world.get("mechanics")!=null else world.owns
	var selected = int(state.get("selected",-1))
	if selected==-1 or selected in owns: world.weapons.select_slot(selected)
	var law: Node = world.get("law")
	if law!=null and state.get("law") is Dictionary:
		law.level = clampi(int(state.law.get("level",0)),0,6)
		law.hidden_for = maxf(0,float(state.law.get("hidden_for",0)))
		var last: Variant = state.law.get("last_seen",state.at)
		law.last_seen = last if valid_position(last) else state.at
		law.escalation.time_at_five = maxf(0,float(state.law.get("time_at_five",0)))
		law.escalation.contact_at_five = maxf(0,float(state.law.get("contact_at_five",0)))
		law.escalation.major_incidents = maxi(0,int(state.law.get("major_incidents",0)))
		law.dispatch_in = 0
	world.camera.global_position = world.player.global_position+Vector3(0,2,3)
	if world.get("football")!=null and state.get("football") is Dictionary: world.football.restore(state.football)
	if world.get("professions")!=null and state.get("professions") is Dictionary: world.professions.restore(state.professions)
