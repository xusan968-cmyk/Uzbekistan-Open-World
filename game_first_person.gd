extends Node
## Shared view mode. City input, collision, aim and ballistics keep their authority.
const Motion=preload("res://game_motion.gd")
const Shapes=preload("res://game_human_shapes.gd")
const Session=preload("res://game_session.gd")
var world: Node3D
var enabled=false
var arms: Node3D
var right: Node3D
var left: Node3D
var skin: StandardMaterial3D
var lowered=0.0
var motion=preload("res://game_first_person_motion.gd").new()
var running=0.0
var hidden_avatar: Node3D
var cabin: Node3D
var view_car: Node3D
var car_yaw=0.0
var car_pitch=0.0

func car_look(relative: Vector2) -> bool:
	if not active() or world.active_car==null:return false
	var factor=.0025*Session.camera_sensitivity/100.0
	car_yaw=clampf(car_yaw-relative.x*factor,-.96,.96)
	car_pitch=clampf(car_pitch-relative.y*factor,-.44,.44)
	return true

static func mount(city: Node3D) -> Node:
	var mode=load("res://game_first_person.gd").new(); mode.world=city; mode.name="FirstPerson"
	city.add_child(mode); mode.process_priority=90
	mode.enabled=bool(city.get_tree().get_meta("ffc_first_person",false))
	return mode

func blocked() -> bool:
	if world.player.health<=0 or world.hud.phone.visible or world.vehicle_access.active: return true
	if world.get("overview")==true or world.story.cinema.running or world.story.boarding_car!=null or world.family.switching>=0: return true
	if world.football.local_slot>=0 or world.aviation.active(): return true
	if world.professions!=null and (world.professions.stage in ["computer","drive"] or world.professions.office!=null and world.professions.office.lift_time>=0): return true
	return world.active_car==null and not world.player.active

func active() -> bool:
	return enabled and not blocked()

func toggle() -> void:
	if world.hud.phone.visible or world.vehicle_access.active: return
	enabled=not enabled; get_tree().set_meta("ffc_first_person",enabled)
	if enabled and world.active_car!=null: world.yaw=world.active_car.rotation.y; world.pitch=0
	lowered=0
	world.show_notice("Вид от первого лица · V — сменить вид" if enabled else "Вид от третьего лица · V — сменить вид")
	if not enabled: restore_avatar()

func consume_input(event: InputEvent) -> bool:
	if event is InputEventMouseMotion and event.device>=0 and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED and not OS.has_feature("android") and "--touch-preview" not in OS.get_cmdline_user_args():
		if car_look(event.relative):get_viewport().set_input_as_handled();return true
	if event is InputEventKey and event.pressed and not event.echo and Session.command(event.physical_keycode)==KEY_V and not world.hud.phone.visible:
		toggle(); get_viewport().set_input_as_handled(); return true
	return false

func view(rotation: Vector3) -> bool:
	if not active(): return false
	var at=world.player.global_position+Vector3.UP*1.61
	if world.active_car!=null:
		var car=world.active_car
		if view_car!=car:
			if is_instance_valid(cabin):preload("res://game_car_cabin.gd").close(cabin)
			view_car=car;car_yaw=0;car_pitch=0
		if car.get("turret")!=null: at=car.turret.to_global(Vector3(0,.54,-.6))
		else:
			cabin=preload("res://game_car_cabin.gd").ensure(car);cabin.show();at=cabin.get_node("DriverEye").global_position
		world.camera.global_transform=Transform3D(car.global_basis.orthonormalized()*Basis.from_euler(Vector3(car_pitch,car_yaw,0)),at)
	else:
		if is_instance_valid(cabin):preload("res://game_car_cabin.gd").close(cabin)
		view_car=null;world.camera.global_transform=Transform3D(Basis.from_euler(rotation),at)
	world.camera.near=.045
	hidden_avatar=world.player.avatar; hidden_avatar.hide()
	return true

func restore_avatar() -> void:
	motion.reset()
	running=0.
	if is_instance_valid(cabin):preload("res://game_car_cabin.gd").close(cabin)
	view_car=null;car_yaw=0;car_pitch=0
	if is_instance_valid(hidden_avatar): hidden_avatar.show()
	hidden_avatar=null
	if arms!=null: arms.hide()
	world.camera.near=.05

func _process(_delta: float) -> void:
	if not active():
		if hidden_avatar!=null: restore_avatar()
		return
	if hidden_avatar!=world.player.avatar:
		if is_instance_valid(hidden_avatar): hidden_avatar.show()
		hidden_avatar=world.player.avatar
	hidden_avatar.hide()
	if arms!=null:
		var scoped=bool(world.mechanics.scoped) if world.get("mechanics")!=null else bool(world.scope_active)
		var fists=world.weapons.selected<0 and (world.weapons.unarmed.guard_left>0 or running>0)
		arms.visible=world.active_car==null and not scoped and (fists or world.weapons.mount.visible and world.weapons.selected>=0)

func ensure_arms() -> void:
	var avatar=world.player.avatar
	if arms!=null and arms.has_method("install") and (arms.signature!=[avatar.identity,avatar.outfit,avatar.colour_overrides] or arms.body.model_id!=avatar.model_id):
		arms.free()
		arms=null
	if arms==null:build_arms()

func pose_unarmed(phase: float,is_right: bool,delta: float=1.0/60.0) -> void:
	if not active() or world.active_car!=null:return
	var guard_left=world.weapons.unarmed.guard_left
	var v=world.player.velocity
	if guard_left<=0:
		running=move_toward(running,smoothstep(3.6,7.2,Vector2(v.x,v.z).length()),delta*6.)
		if running<=0:return
	else:running=0.
	ensure_arms()
	if not arms.has_method("pose"):return
	var thrust=preload("res://game_combat_pose.gd").punch_curve(phase)
	var offset=motion.advance(world.player,world.camera.global_basis,delta)
	if guard_left<=0:
		var beat=sin(motion.step)
		var base=Vector3(.197,-.37+running*.097,-.346)+offset
		var swing=Vector3(-.028,.081,-.079)*beat*running
		arms.pose(base+swing,(base-swing)*Vector3(-1,1,1),true,Basis.IDENTITY,false,true)
		arms.show()
		return
	offset.y-=.20*(1.-smoothstep(0.,.23,guard_left))
	var attack=Vector3(.168-.123*thrust,-.157+.128*thrust,-.333-.328*thrust)
	var guard=Vector3(.168,-.157+.025*thrust,-.333+.025*thrust)
	var r=attack if is_right else guard
	var l=guard if is_right else attack
	arms.pose(r+offset,Vector3(-l.x,l.y,l.z)+offset,true,Basis.IDENTITY,false,true,0.,-1,false,thrust if is_right else -thrust)
	arms.show()

func build_arms() -> void:
	if world.player.avatar.has_meta("principal_cast"):
		arms=preload("res://game_first_person_native_arms.gd").new();arms.name="FirstPersonNativeArms";world.camera.add_child(arms);arms.install(world.player.avatar);return
	arms=Node3D.new(); arms.name="FirstPersonHands"; world.camera.add_child(arms)
	skin=StandardMaterial3D.new(); skin.roughness=.78
	right=Node3D.new(); left=Node3D.new(); arms.add_child(right); arms.add_child(left)
	for index in 2:
		var limb=right if index==0 else left
		var forearm=MeshInstance3D.new(); var mesh=CapsuleMesh.new()
		mesh.radius=.040; mesh.height=.33; mesh.radial_segments=12; mesh.rings=4; forearm.mesh=mesh
		forearm.name="Forearm"; forearm.material_override=skin; forearm.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		limb.add_child(forearm)
		var hand=MeshInstance3D.new(); hand.name="Hand"
		hand.mesh=preload("res://game_first_person_hand.gd").mesh(1 if index==0 else -1); hand.material_override=skin
		hand.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; limb.add_child(hand)

func pose_weapon(weapons: Node3D,reload_fraction: float,delta: float=1.0/60.0) -> void:
	if not active() or world.active_car!=null: return
	running=0.
	var scoped=bool(world.mechanics.scoped) if world.get("mechanics")!=null else bool(world.scope_active)
	if scoped: return
	ensure_arms()
	if skin!=null:skin.albedo_color=world.player.avatar.skin_color
	var slot=weapons.selected
	var profile=preload("res://game_weapon_grip.gd").profile(slot)
	var reach: float=profile.reach
	var at=world.camera.global_position
	var hit=world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at,at-world.camera.global_basis.z*reach,Motion.WORLD))
	lowered=move_toward(lowered,1.0 if not hit.is_empty() else 0.0,delta*7)
	var pose=motion.weapon(weapons,world.camera.global_basis,profile,reload_fraction,lowered,delta)
	weapons.mount.global_transform=world.camera.global_transform*pose
	var support=pose*motion.support
	if arms.has_method("pose"):
		arms.pose(pose.origin,support,profile.left,pose.basis,slot in [3,4,5,6,7],false,motion.roll,slot,weapons.throw_pose>0)
		arms.show()
		return
	place_hand(right,pose.origin,Vector3(.36,-.51,.035),true,false)
	place_hand(left,support,Vector3(-.31,-.48,.03),false,slot in [3,4,5,6])
	left.visible=profile.left
	arms.visible=true

func place_hand(limb: Node3D,wrist: Vector3,elbow: Vector3,is_right: bool,under: bool) -> void:
	var hand=limb.get_node("Hand") as MeshInstance3D
	hand.position=wrist; hand.rotation=Vector3(0,0,PI*.5 if under else 0.0)
	var forearm=limb.get_node("Forearm") as MeshInstance3D
	var start=wrist+hand.basis*Vector3(.028 if is_right else -.028,-.015,.028); var axis=start-elbow
	forearm.position=(start+elbow)*.5
	forearm.basis=Basis(Quaternion(Vector3.UP,axis.normalized()))*Basis.from_scale(Vector3(1,axis.length()/.33,1))

func _exit_tree() -> void:
	if is_instance_valid(hidden_avatar): hidden_avatar.show()
