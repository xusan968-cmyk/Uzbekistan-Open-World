extends Node3D

signal used_weapon(is_bat: bool, hit_actor: bool)
signal ammo_changed
signal empty_magazine
signal headshot_landed
signal trail_created(start: Vector3,finish: Vector3)

const Motion = preload("res://game_motion.gd")
const BlastEffect = preload("res://game_blast_effect.gd")
const SNIPER_SLOT = 6
const LAUNCHER_SLOT = 7
const GRENADE_SLOT = 8
const ITEMS = [
	{"model":"baseball_bat", "name":"Бита", "clip":0, "gap":.55, "points":26, "reach":2.1},
	{"model":"pistol", "name":"Пистолет", "clip":12, "gap":.24, "points":22, "reach":64.0},
	{"model":"revolver", "name":"Револьвер", "clip":6, "gap":.38, "points":36, "reach":76.0},
	{"model":"smg", "name":"Пистолет-пулемёт", "clip":26, "gap":.10, "points":15, "reach":52.0, "auto":true},
	{"model":"shotgun", "name":"Дробовик", "clip":6, "gap":.63, "points":19, "reach":38.0},
	{"model":"assault_rifle", "name":"Автомат", "clip":24, "gap":.14, "points":22, "reach":89.0, "auto":true},
	{"model":"sniper_rifle", "name":"Снайперская винтовка", "clip":5, "gap":.81, "points":76, "reach":148.0},
	{"model":"grenade_launcher", "name":"Гранатомёт", "clip":1, "gap":.92, "points":215, "reach":65.0},
	{"model":"grenade", "name":"Граната", "clip":0, "gap":.84, "points":165, "reach":0.0},
]
const TRACE_MASK = Motion.WORLD | Motion.PLAYER | Motion.RESIDENT | Motion.CAR
const PRICES = [0,0,120,190,220,290,360,460,0]
const AMMO_PRICES = [0,16,24,34,32,46,45,62,75]
const AMMO_PACKS = [0,12,12,26,12,24,10,3,3]

var player: CharacterBody3D
var mount: Node3D
var cache: Dictionary = {}
var selected = -1
var rounds: Array[int] = []
var reserves: Array[int] = []
var queued_shot = false
var held = false
var reload_left = 0.0
var next_shot = 0.0
var recoil = 0.0
var hit_flash = 0.0
var swing = 0.0
var throw_pose = 0.0
var aimed = false
var launches: Array[Dictionary] = []
var random = RandomNumberGenerator.new()
var last_victim: Object
var affected_victims: Array[Object] = []
var line_mesh = BoxMesh.new()
var orb_mesh = SphereMesh.new()
var effects: Dictionary = {}
var shot_sound: AudioStreamPlayer3D
var blast_area = SphereShape3D.new()
var mission_loans: Dictionary = {}
var reload_total = .95
var reload_slot = -1
var weapon_kick = 0.0
var equip_blend = 1.0
var mechanical_cycle = 2.0
var cylinder_turn = 0.0
var npc_meshes: Dictionary = {}
var unarmed: Node

func assemble(actor: CharacterBody3D) -> void:
	player = actor
	unarmed=preload("res://game_unarmed.gd").new();unarmed.weapons=self;add_child(unarmed)
	mount = Node3D.new()
	mount.hide()
	add_child(mount)
	reset_ammo()
	random.seed = 98164
	line_mesh.size = Vector3.ONE
	orb_mesh.radius = .5; orb_mesh.height = 1
	orb_mesh.radial_segments = 9; orb_mesh.rings = 4
	shot_sound = AudioStreamPlayer3D.new()
	shot_sound.stream = arcade_sound()
	shot_sound.volume_db = -13
	add_child(shot_sound)

func reset_ammo() -> void:
	rounds.clear()
	reserves.clear()
	for index in range(ITEMS.size()):
		rounds.append(ITEMS[index]["clip"] if index==1 else 0)
		reserves.append(0)
	reload_left = 0.0

func restore_ammo(loaded: Variant, stock: Variant) -> void:
	if not loaded is Array or not stock is Array: return
	for slot in range(1,mini(ITEMS.size(),mini(loaded.size(),stock.size()))):
		rounds[slot] = clampi(int(loaded[slot]),0,ITEMS[slot]["clip"])
		reserves[slot] = clampi(int(stock[slot]),0,9999)

func restore_inventory(save: ConfigFile,owned: Array[int]) -> void:
	var acquired = save.get_value("armory","owned",[])
	if acquired is Array:
		for slot in acquired:
			if slot is int and slot>=2 and slot<ITEMS.size() and not owned.has(slot):
				owned.append(slot)
	restore_ammo(save.get_value("armory","loaded",[]),save.get_value("armory","reserve",[]))

func save_inventory(save: ConfigFile,owned: Array[int]) -> void:
	var permanent: Array[int] = owned.duplicate()
	var loaded: Array[int] = rounds.duplicate()
	var stock: Array[int] = reserves.duplicate()
	for slot in mission_loans:
		var before: Dictionary = mission_loans[slot]
		if not before.owned: permanent.erase(slot)
		loaded[slot] = before.loaded
		stock[slot] = before.stock
	save.set_value("armory","owned",permanent)
	save.set_value("armory","loaded",loaded)
	save.set_value("armory","reserve",stock)

func lend_for_mission(slot: int,owned: Array[int],ammunition: int) -> bool:
	if not preload_equipment(slot): return false
	if not mission_loans.has(slot):
		mission_loans[slot] = {"owned":owned.has(slot),"loaded":rounds[slot],"stock":reserves[slot]}
	if not owned.has(slot): owned.append(slot)
	rounds[slot] = int(ITEMS[slot].clip)
	reserves[slot] = ammunition
	ammo_changed.emit()
	return true

func return_mission_equipment(owned: Array[int]) -> void:
	for slot in mission_loans:
		var before: Dictionary = mission_loans[slot]
		if not before.owned: owned.erase(slot)
		rounds[slot] = before.loaded
		reserves[slot] = before.stock
		if selected==slot: select_slot(1 if slot!=1 else -1)
	mission_loans.clear()
	ammo_changed.emit()

func select_slot(index: int) -> bool:
	if index==selected:
		return true
	if index>=ITEMS.size() or index< -1:
		return false
	if index>=0 and not preload_equipment(index): return false
	reload_left=0; reload_slot=-1; equip_blend=0; weapon_kick=0; mechanical_cycle=2
	if selected>=0: preload("res://game_weapon_motion.gd").reset_parts(cache[selected])
	if selected>=0: cache[selected]["scene"].hide()
	selected = index
	if selected>=0: cache[selected]["scene"].show()
	mount.hide()
	player.avatar.limbs[0].rotation.z = 0.0
	recoil = 0.0
	queued_shot = false
	held = false
	reload_left = 0.0
	return true

func preload_equipment(index: int) -> bool:
	if cache.has(index): return true
	if index==GRENADE_SLOT:
		var grenade = BlastEffect.grenade_model()
		grenade.position = Vector3(0,.01,-.042)
		grenade.hide()
		mount.add_child(grenade)
		cache[index] = {"scene":grenade}
		return true
	var model = load_model(ITEMS[index]["model"])
	if model==null: return false
	cache[index] = model
	return true

func copy_equipment(index: int) -> Node3D:
	if not preload_equipment(index): return null
	if index==GRENADE_SLOT: return cache[index]["scene"].duplicate() as Node3D
	# NPC weapons share a single static draw surface; only the player's model
	# needs movable magazines, bolts and cylinders.
	if not npc_meshes.has(index):
		preload("res://game_weapon_motion.gd").reset_parts(cache[index])
		var tool=SurfaceTool.new(); tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var source: Node3D=cache[index].scene
		for mesh in source.find_children("*","MeshInstance3D",true,false):
			if mesh.mesh==null: continue
			for surface in mesh.mesh.get_surface_count():
				tool.append_from(mesh.mesh,surface,source.global_transform.affine_inverse()*mesh.global_transform)
		tool.set_material(cache[index].scene.find_children("*","MeshInstance3D",true,false)[0].get_active_material(0))
		npc_meshes[index]=tool.commit()
	var root=Node3D.new(); var visual=MeshInstance3D.new(); visual.mesh=npc_meshes[index]; root.add_child(visual)
	for name in ["Grip_R","Muzzle"]:
		var marker=Node3D.new(); marker.name=name
		marker.transform=cache[index].scene.global_transform.affine_inverse()*cache[index].scene.find_child(name,true,false).global_transform
		root.add_child(marker)
	return root

func load_model(model: String) -> Variant:
	# Exported games contain Godot's imported scene, not the original GLB file.
	var packed = load("res://assets/weapons/"+model+".glb") as PackedScene
	if packed==null: return null
	var scene = packed.instantiate() as Node3D
	preload("res://game_prop_finish.gd").apply(scene,"weapon")
	var grip = scene.find_child("Grip_R",true,false) as Node3D
	var barrel = scene.find_child("Muzzle",true,false) as Node3D
	if grip==null or barrel==null:
		scene.free()
		return null
	mount.add_child(scene)
	scene.position -= mount.to_local(grip.global_position)
	scene.hide()
	return {"scene":scene,"muzzle":barrel,"parts":preload("res://game_weapon_motion.gd").capture_parts(scene)}

func set_trigger(pressed: bool) -> void:
	held = pressed
	if pressed: queued_shot = true

func release_trigger() -> void:
	held = false
	queued_shot = false

func begin_reload() -> void:
	if selected<=0 or selected==GRENADE_SLOT or rounds[selected]>=ITEMS[selected]["clip"] or reload_left>0: return
	if reserves[selected]<=0:
		empty_magazine.emit()
		return
	reload_total=.95 if selected in [1,2] else (1.45 if selected in [4,7] else 1.20)
	reload_slot=selected; reload_left=reload_total

func tick(delta: float, camera: Camera3D, usable: bool, aim_requested: bool) -> void:
	advance_launches(delta)
	weapon_kick=move_toward(weapon_kick,0,delta*8)
	mechanical_cycle=minf(2,mechanical_cycle+delta)
	equip_blend=move_toward(equip_blend,1,delta*5)
	recoil = move_toward(recoil,0,delta*.15)
	hit_flash = maxf(0,hit_flash-delta)
	next_shot = maxf(0,next_shot-delta)
	throw_pose = maxf(0,throw_pose-delta)
	swing = move_toward(swing,0,delta*3.0)
	aimed = usable and selected>0 and aim_requested
	if selected<0:
		mount.hide();unarmed.tick(delta,camera,usable);return
	if unarmed.guard_left>0 or unarmed.phase>=0:unarmed.cancel()
	if not usable:
		mount.hide()
		release_trigger()
		return
	if reload_left>0:
		reload_left = maxf(0,reload_left-delta)
		if reload_left==0:
			var transferred = mini(ITEMS[selected]["clip"]-rounds[selected],reserves[selected]) if reload_slot==selected else 0
			rounds[selected] += transferred
			reserves[selected] -= transferred
			ammo_changed.emit()
	var can_fire: bool = queued_shot or (held and ITEMS[selected].get("auto",false))
	var pose_aim = aimed or can_fire or recoil>.001 or (selected==GRENADE_SLOT and throw_pose>0)
	var aim_direction = -camera.global_transform.basis.z
	update_pose(aim_direction,pose_aim,delta)
	if can_fire and next_shot<=0 and reload_left<=0:
		if selected==GRENADE_SLOT and reserves[selected]==0:
			empty_magazine.emit()
			next_shot = .55
		elif selected>0 and selected!=GRENADE_SLOT and rounds[selected]==0:
			begin_reload()
			next_shot = .55
		else:
			fire(camera,aim_direction)
	queued_shot = false

func update_pose(direction: Vector3, pose_aim: bool,delta: float=1.0/60.0) -> void:
	if pose_aim:
		player.heading = atan2(direction.x,direction.z)
		player.avatar.rotation.y = player.heading
	else:
		# The imported pose holds the grip level; the legacy downward angle would
		# rotate the pistol away from its hand while walking without aiming.
		var lowered_angle=0.0 if player.avatar.has_meta("imported_character") else -.48
		direction = Vector3(sin(player.heading),lowered_angle,cos(player.heading)).normalized()
	var elevation = asin(clampf(direction.y,-1,1)) if pose_aim else 0.0
	if selected==GRENADE_SLOT:
		cache[selected]["scene"].visible = reserves[selected]>0 and throw_pose<=0
		elevation += sin(PI*clampf(throw_pose/.36,0,1))*.62
	if player.avatar.has_method("set_weapon_kind") and player.avatar.get("weapon_kind")!=selected: player.avatar.set_weapon_kind(selected)
	var reload_fraction=1.0-reload_left/reload_total if reload_left>0 else -1.0
	var custom_grip = player.avatar.has_method("pose_firearm_grip") and selected in [1,2,3,4,5,6,7]
	if custom_grip:
		var reload_weight = sin(PI * reload_fraction) if reload_fraction >= 0 else 0.0
		var grip_rotation = Vector2(weapon_kick*.035 + (1-equip_blend)*.24 - reload_weight*.20, reload_weight*.28)
		var support_motion = preload("res://game_weapon_grip.gd").reload_support(selected) * reload_weight
		if selected == 4 and reload_weight == 0:
			support_motion.z = .068*sin(PI*clampf((mechanical_cycle-.08)/.38,0,1))
		player.avatar.set_firearm_motion(grip_rotation, support_motion)
	player.avatar.hold_weapon(elevation,pose_aim,swing)
	mount.global_position = player.avatar.right_hand.global_position
	var up = Vector3.UP if absf(direction.y)<.96 else Vector3.RIGHT
	if selected==0 and swing>0:
		direction = direction.rotated(Vector3.UP,-swing*.91)
	mount.look_at(mount.global_position+direction,up)
	if custom_grip:
		mount.global_basis = player.avatar.right_hand.global_basis.orthonormalized()
	else:
		preload("res://game_weapon_motion.gd").apply(player.avatar,mount,selected,reload_fraction,weapon_kick,equip_blend,pose_aim)
	preload("res://game_weapon_motion.gd").animate_parts(cache[selected],selected,reload_fraction,weapon_kick,mechanical_cycle,cylinder_turn,rounds[selected]>0)
	var world=player.get_parent()
	if world.get("first_person")!=null and world.get("player")==player: world.first_person.pose_weapon(self,reload_fraction,delta)
	var scoped=world.get("player")==player and world.get("hud")!=null and world.hud.get("scope")!=null and world.hud.scope.visible
	mount.visible=not scoped

func fire(camera: Camera3D, forward: Vector3) -> void:
	affected_victims.clear(); last_victim=null
	var item = ITEMS[selected]
	weapon_kick=.9 if selected in [4,7] else .60
	mechanical_cycle=0
	if selected==2: cylinder_turn+=TAU/6
	next_shot = item["gap"]
	if selected==GRENADE_SLOT:
		reserves[selected] -= 1
		ammo_changed.emit()
		throw_pose = .36
		cache[selected]["scene"].hide()
		# Preserve the camera's full pitch: downward throws must also go down.
		var toss = forward.normalized()*15.5 + Vector3.UP*2.2
		spawn_projectile(mount.global_position,toss,item["points"],true,1.65)
		return
	if selected==0:
		swing = 1.0
		var start = player.global_position+Vector3.UP*1.05
		var planar = (forward*Vector3(1,0,1)).normalized()
		var struck = false
		for angle in [0.0,-.28,.28]:
			var direction = planar.rotated(Vector3.UP,angle)
			var contact = trace(start,start+direction*float(item["reach"]))
			if affect(contact,item["points"],direction,&"melee"):
				make_pulse(contact.position,Color("f9c781"),.17,.38,.11)
				struck = true
				break
		used_weapon.emit(true,struck)
		return

	rounds[selected] -= 1
	ammo_changed.emit()
	recoil = minf(recoil+.010,.016)
	var barrel: Node3D = cache[selected]["muzzle"]
	var hand = mount.global_position
	var muzzle = barrel.global_position
	var obstruction = trace(hand,muzzle)
	if not obstruction.is_empty(): muzzle = hand
	var length: float = item["reach"]
	var eye_start = camera.global_position
	var eye_end = eye_start+forward*(length+10.0)
	var eye_trace = trace(eye_start,eye_end) if selected==LAUNCHER_SLOT else shot_trace(eye_start,eye_end)
	var aim: Vector3 = eye_trace.get("position",camera.global_position+forward*(length+10.0))
	var offset = aim-muzzle
	var direction = offset.normalized() if offset.dot(forward)>.03 else forward
	make_pulse(muzzle,Color("ffd586"),.12,.33,.055)
	shot_sound.global_position = muzzle
	shot_sound.pitch_scale = [1.0,1.24,1.08,1.39,.84,1.10,.92,.77][selected]
	shot_sound.play()
	if selected==LAUNCHER_SLOT:
		spawn_projectile(muzzle,direction*54.0,item["points"],false,length/54.0)
		used_weapon.emit(false,false)
		return
	var any_hit = false
	var draws = 6 if selected==4 else 1
	for index in range(draws):
		var line = direction
		if index>0:
			var angle=TAU*(index-1)/5+random.randf_range(-.12,.12)
			line = (direction + camera.global_transform.basis.x*cos(angle)*.040 + camera.global_transform.basis.y*sin(angle)*.028).normalized()
		var collision = shot_trace(muzzle,muzzle+line*length)
		var finish: Vector3 = collision.get("position",muzzle+line*length)
		if index<3:
			trail(muzzle,finish)
		if not collision.is_empty() and index<3:
			make_pulse(finish+collision.normal*.018,Color("f7cd9b"),.045,.19,.13)
		var points=int(item["points"])
		if selected==4: points=roundi(points*lerpf(1,.28,smoothstep(8,32,muzzle.distance_to(finish))))
		if affect(collision,points,line): any_hit = true
	used_weapon.emit(false,any_hit)

func trace(from: Vector3, to: Vector3, keep_player_out: bool = true) -> Dictionary:
	if from.is_equal_approx(to): return {}
	var query = PhysicsRayQueryParameters3D.create(from,to,TRACE_MASK)
	query.hit_from_inside = true
	if keep_player_out: query.exclude = [player.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query)

func shot_trace(from: Vector3,to: Vector3) -> Dictionary:
	var first = trace(from,to)
	var limit = to
	var actor: Object = first.get("collider")
	var checking_body = is_instance_valid(actor) and actor.has_method("receive_headshot")
	if not first.is_empty():
		limit = first.position
		if checking_body:
			# The movement capsule is wider than the head. Check past its surface,
			# with a short limit that cannot reach the next character.
			limit = limit.move_toward(to,.48)
			var obstruction = PhysicsRayQueryParameters3D.create(from,limit,Motion.WORLD|Motion.CAR)
			var wall = get_world_3d().direct_space_state.intersect_ray(obstruction)
			if not wall.is_empty():
				limit = wall.position
	if from.is_equal_approx(limit):
		return first
	var query = PhysicsRayQueryParameters3D.create(from,limit,Motion.HEAD_TARGET)
	if is_instance_valid(player.get("head_area")): query.exclude=[player.head_area.get_rid()]
	query.collide_with_bodies = false
	query.collide_with_areas = true
	var head = get_world_3d().direct_space_state.intersect_ray(query)
	if head.is_empty():
		return first
	var resident: Object = head.collider.get_meta("resident",null)
	if not is_instance_valid(resident) or resident.defeated or (checking_body and resident!=actor):
		return first
	head.collider = resident
	head["headshot"] = true
	return head

func affect(hit: Dictionary, points: int, direction: Vector3,kind: StringName = &"") -> bool:
	if hit.is_empty() or not is_instance_valid(hit.get("collider")) or not hit.collider.has_method("receive_weapon_hit"):
		return false
	var push = (direction*Vector3(1,0,1)).normalized()
	last_victim=hit.collider
	if hit.collider not in affected_victims: affected_victims.append(hit.collider)
	if kind==&"": kind = &"sniper" if selected==SNIPER_SLOT else &"bullet"
	if hit.get("headshot",false) and hit.collider.has_method("receive_headshot"):
		hit.collider.receive_headshot(points*2,push)
		headshot_landed.emit()
	elif hit.collider.has_method("receive_typed_hit"):
		if not hit.collider.receive_typed_hit(points,push,kind): return false
	else:
		hit.collider.receive_weapon_hit(points,push)
	hit_flash = .20
	return true

func spawn_projectile(start: Vector3, movement: Vector3, points: int, hand_thrown: bool, lifetime: float) -> void:
	var shell: Node3D
	if hand_thrown:
		shell = BlastEffect.grenade_model()
		add_child(shell)
		shell.global_position = start
	else:
		shell = create_effect(orb_mesh,Color("ffc074"),start,Vector3(.18,.18,.42))
		shell.look_at(start+movement,Vector3.UP if absf(movement.normalized().y)<.97 else Vector3.RIGHT)
	launches.append({"velocity":movement,"remaining":lifetime,"shell":shell,"points":points,"thrown":hand_thrown,"trail_left":0.0})

func advance_launches(delta: float) -> void:
	for index in range(launches.size()-1,-1,-1):
		var flight = launches[index]
		var shell: Node3D = flight["shell"]
		var tossed: bool = flight["thrown"]
		var movement: Vector3 = flight["velocity"]
		if tossed:
			movement.y -= delta*14.5
			shell.rotation.x += delta*movement.length()*.54
		var start = shell.global_position
		var finish = start+movement*delta
		var impact = trace(start,finish)
		flight["remaining"] -= delta
		if not impact.is_empty():
			var normal: Vector3 = impact.normal
			if normal.is_zero_approx():
				normal = Vector3.UP if tossed else -movement.normalized()
			finish = impact.position+normal*(.080 if tossed else .17)
			if tossed:
				movement = movement.bounce(normal)*.43
			else:
				flight["remaining"] = 0.0
		shell.global_position = finish
		flight["velocity"] = movement
		if flight["remaining"]<=0.0:
			var struck = burst(finish,flight["points"],5.4 if tossed else 7.4)
			if tossed:
				used_weapon.emit(false,struck)
			elif flight.get("profession",false) and struck: used_weapon.emit(false,true)
			shell.queue_free()
			launches.remove_at(index)
		elif not tossed:
			flight["trail_left"] -= delta
			if flight["trail_left"]<=0:
				flight["trail_left"] = .085
				make_pulse(start,Color("e8b67d"),.19,.43,.17)

func burst(center: Vector3, points: int, reach: float,team: int=-1,cannon:bool=false) -> bool:
	affected_victims.clear(); last_victim=null
	get_tree().call_group("ffc_civilian_crowds","frighten",center,maxf(80,reach*5))
	var flash = BlastEffect.new()
	flash.name = "Blast"
	add_child(flash)
	flash.play(center,reach*.62)
	blast_area.radius = reach
	var query = PhysicsShapeQueryParameters3D.new()
	query.shape = blast_area
	query.collision_mask = Motion.PLAYER | Motion.RESIDENT | Motion.CAR
	query.transform = Transform3D(Basis.IDENTITY,center)
	var space = get_world_3d().direct_space_state
	var struck = false
	var visited: Dictionary = {}
	for hit in space.intersect_shape(query,48):
		var actor: Node3D = hit.collider
		var world=get_tree().current_scene
		if cannon and actor.is_in_group("armoured_vehicles"):continue
		if team>=0 and world.get("tank_match")!=null and world.tank_match.team_of(actor)==team:continue
		if team>=0 and world.get("arcade_mode")=="shooter" and (actor in world.bots or actor in world.shooter_players()) and world.actor_team(actor)==team:continue
		if visited.has(actor) or not actor.has_method("receive_weapon_hit"):
			continue
		visited[actor] = true
		var target = actor.global_position+Vector3.UP*(.12 if actor is StaticBody3D else .83)
		var cover = PhysicsRayQueryParameters3D.create(center,target,Motion.WORLD | Motion.CAR)
		var obstruction = space.intersect_ray(cover)
		if not obstruction.is_empty() and obstruction["collider"]!=actor:
			continue
		var distance = center.distance_to(target)
		var damage = lerpf(1.0,.18,smoothstep(1.25,reach,distance))
		if affect(hit,roundi(points*damage),target-center,&"explosion"):
			struck = true
	return struck

func trail(start: Vector3, finish: Vector3) -> void:
	trail_created.emit(start,finish)
	var distance = start.distance_to(finish)
	if distance<.10: return
	var axis = (finish-start)/distance
	var tracer = create_effect(line_mesh,Color("ffd282"),(start+finish)*.5,Vector3(.023,.023,distance))
	tracer.look_at(finish,Vector3.UP if absf(axis.y)<.95 else Vector3.RIGHT)
	var fade = create_tween()
	fade.tween_property(tracer,"scale",Vector3(.005,.005,distance),.07)
	fade.tween_callback(tracer.queue_free)

func make_pulse(point: Vector3, color: Color, start: float, end: float, duration: float) -> void:
	var pulse = create_effect(orb_mesh,color,point,Vector3.ONE*start)
	var fade = create_tween()
	fade.tween_property(pulse,"scale",Vector3.ONE*end,duration*.38)
	fade.tween_property(pulse,"scale",Vector3.ONE*.01,duration*.62)
	fade.tween_callback(pulse.queue_free)

func create_effect(mesh: Mesh, color: Color, point: Vector3, size: Vector3) -> MeshInstance3D:
	if not effects.has(color):
		var material = StandardMaterial3D.new()
		material.albedo_color = color
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		effects[color] = material
	var node = MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = effects[color]
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.scale = size
	add_child(node)
	node.global_position = point
	return node

func arcade_sound() -> AudioStreamWAV:
	var noise = RandomNumberGenerator.new()
	noise.seed = 915
	var samples = PackedByteArray()
	samples.resize(3600)
	for index in range(1800):
		var t = float(index)/22050.0
		var value = (noise.randf_range(-1,1)*.58+sin(TAU*171*t)*.34)*exp(-t*52)
		samples.encode_s16(index*2,roundi(value*26000))
	var wav = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	wav.data = samples
	return wav
