extends CharacterBody3D

const Avatar = preload("res://game_principal_avatar.gd")
const Motion = preload("res://game_motion.gd")
const Handset = preload("res://game_handset.gd")
const MAX_HEALTH = 100
var avatar: Node3D
var active = true
var heading = PI
var health = MAX_HEALTH
var body_armor=0
var energy := 100.0
var satiety := 100.0
var knockback = Vector3.ZERO
var vehicle_fall := 0.0
var dazed = 0.0
var phone_in_use = false
var phone_phase = 0.0
var capture_phase := 0.0
var handset: MeshInstance3D

func _ready() -> void:
	collision_layer = Motion.PLAYER
	collision_mask = Motion.WORLD | Motion.RESIDENT | Motion.CAR
	floor_snap_length = .38
	var shape = CapsuleShape3D.new()
	shape.radius = .32
	shape.height = 1.76
	var collider = CollisionShape3D.new()
	collider.position.y = .88
	collider.shape = shape
	add_child(collider)
	set_body_profile(false)

func set_body_profile(feminine: bool) -> void:
	if avatar!=null and avatar.feminine==feminine: return
	var orientation = heading
	if avatar!=null:
		orientation = avatar.rotation.y
		handset = null
		remove_child(avatar)
		avatar.queue_free()
	avatar = Avatar.new()
	avatar.name = "Avatar"
	avatar.build(Color("e3aa55"),Color("293c53"),Color("bb8261"),false,feminine,2 if feminine else 3)
	avatar.rotation.y = orientation
	add_child(avatar)

func move_player(delta: float, direction: Vector3, sprint: bool, jump: bool) -> void:
	if not active:
		return
	dazed = maxf(dazed-delta, 0)
	var pace = 0.0 if vehicle_fall>0 else (7.6 if sprint and energy>12 else 3.15)
	if dazed>0: pace *= .5
	knockback = knockback.move_toward(Vector3.ZERO,delta*13)
	velocity.x = move_toward(velocity.x, direction.x * pace + knockback.x, delta * 27)
	velocity.z = move_toward(velocity.z, direction.z * pace + knockback.z, delta * 27)
	if is_on_floor():
		velocity.y = 5.0 if jump else -.25
	else:
		velocity.y -= 17.0 * delta
	if velocity.y <= 0:
		Motion.step_up(self, Vector3(velocity.x,0,velocity.z) * delta, .37)
	var fall_speed = -velocity.y
	move_and_slide()
	if is_on_floor() and fall_speed > 13.3:
		take_damage(roundi((fall_speed-13.0)*5.4))
	var capture := phone_capture_direction()
	if Vector2(capture.x,capture.z).length_squared()>.001:
		heading = lerp_angle(heading,atan2(capture.x,capture.z),minf(delta*13,1))
		avatar.rotation.y = heading
	elif direction.length_squared() > .02:
		heading = lerp_angle(heading, atan2(direction.x,direction.z), minf(delta * 13,1))
		avatar.rotation.y = heading
	avatar.animate(delta,Vector2(get_real_velocity().x,get_real_velocity().z).length(),not is_on_floor())
	if vehicle_fall>0: vehicle_fall = preload("res://game_impact_pose.gd").advance(avatar,vehicle_fall,delta)
	update_handset(delta)

func update_handset(delta: float) -> void:
	if not phone_in_use and phone_phase==0.0: return
	var capture := phone_capture_direction()
	capture_phase = move_toward(capture_phase,1.0 if capture.length_squared()>.1 else 0.0,delta/.24)
	phone_phase = move_toward(phone_phase,1.0 if phone_in_use else 0.0,delta/(.52 if phone_in_use else .38))
	if handset==null:
		handset = MeshInstance3D.new()
		handset.name = "Handset"
		var kind="iphone"
		var world=get_tree().current_scene
		if world!=null and world.get("hud")!=null and world.hud.get("phone")!=null and world.hud.phone.device!=null: kind=world.hud.phone.device.model
		handset.mesh = Handset.mesh(kind)
		handset.position = Vector3(.014,-.074,.023)
		avatar.right_hand.add_child(handset)
	handset.visible = phone_phase>.18
	if phone_phase>0:
		var weight := smoothstep(0,1,capture_phase)*smoothstep(.2,.9,phone_phase)
		if weight<.999: avatar.hold_phone(phone_phase)
		if weight>0:
			var elevation := atan2(capture.y,Vector2(capture.x,capture.z).length()) if capture.length_squared()>.1 else 0.0
			avatar.hold_camera(weight,elevation)
		var lift = smoothstep(.18,.95,phone_phase)
		var orientation = Basis.from_euler(Vector3(lerpf(.10,.64,lift),lerpf(-1.12,-.17,lift),lerpf(.09,-.06,lift)))
		var reading: Basis = avatar.global_basis.orthonormalized()*orientation
		if weight>0 and capture.length_squared()>.1:
			var filming := Basis.looking_at(-capture.normalized(),Vector3.UP)
			reading = Basis(reading.get_rotation_quaternion().slerp(filming.get_rotation_quaternion(),weight))
		handset.basis = avatar.right_hand.global_basis.orthonormalized().transposed()*reading

func phone_capture_direction() -> Vector3:
	if not phone_in_use or not active or health<=0 or vehicle_fall>0: return Vector3.ZERO
	var world = get_tree().current_scene
	if world==null or world.get("hud")==null or world.hud.get("phone")==null: return Vector3.ZERO
	var device = world.hud.phone.device
	if device==null or not device.camera_active(): return Vector3.ZERO
	return device.camera.global_basis.z.normalized()*(1.0 if device.camera_ui.front else -1.0)

func set_seated(seated: bool) -> void:
	active = not seated
	if seated:
		phone_phase = 0
		capture_phase = 0
		if handset!=null: handset.hide()
	visible = active
	collision_layer = Motion.PLAYER if active else 0
	collision_mask = (Motion.WORLD | Motion.RESIDENT | Motion.CAR) if active else 0
	velocity = Vector3.ZERO

func stand_at(point: Vector3) -> void:
	position = point
	set_seated(false)

func take_damage(points: int) -> void:
	if preload("res://game_session.gd").world_rules().invincible_player: return
	health = maxi(0,health - maxi(0,points))

func heal() -> void:
	health = MAX_HEALTH
	knockback = Vector3.ZERO
	dazed = 0.0
	vehicle_fall = 0.0
	avatar.rotation.x = 0; avatar.position.y = 0

func restore_health(points: int) -> void:
	health = mini(MAX_HEALTH,health+points)

func receive_vehicle_hit(direction: Vector3, impact_speed: float) -> void:
	if not active:
		return
	knockback = direction * clampf(impact_speed*.5,2.8,8.0)
	dazed = 2.1 if impact_speed>=4 else .55
	if impact_speed>=4: vehicle_fall = preload("res://game_impact_pose.gd").DURATION
	take_damage(roundi(clampf(impact_speed*3.8,6,75)))

func receive_weapon_hit(points: int, direction: Vector3) -> void:
	if points>0:preload("res://game_hit_feedback.gd").hit(self,direction)
	var absorbed=mini(body_armor,ceili(points*.6));body_armor-=absorbed;points-=absorbed
	knockback = direction * 3.3
	dazed = .30
	take_damage(points)

func receive_headshot(points: int,direction: Vector3) -> void:
	var armor=body_armor;body_armor=0;receive_weapon_hit(points,direction);body_armor=armor

func receive_typed_hit(points: int,direction: Vector3,kind: StringName) -> bool:
	receive_weapon_hit(points,direction)
	if kind==&"explosion" and health>0:vehicle_fall=preload("res://game_impact_pose.gd").DURATION;knockback=direction.normalized()*6
	return true

func eat(amount: float) -> void:
	satiety = clampf(satiety+amount,0,100)
	energy = clampf(energy+amount*.12,0,100)
