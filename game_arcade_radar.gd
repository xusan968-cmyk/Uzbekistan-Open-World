extends Control
## Bounded snapshots at 10 Hz; static cover geometry is cached once.
var world: Node3D
var relief:Texture2D
var contacts: Array=[]
var covers: Array[Rect2]=[]
var poll=0.0
var circular=false
var heading=0.0
var origin=Vector3.ZERO
var range_metres=1100.0
var map_span=Vector2.ONE*preload("res://game_battlefield.gd").SPAN

func install(game: Node3D) -> void:
	world=game; circular=world.arcade_mode=="air"; mouse_filter=MOUSE_FILTER_IGNORE
	if world.arcade_mode=="tank":relief=world.get_meta("terrain_chart",null)
	if world.arcade_mode=="shooter": map_span=Vector2(110,96)
	if circular:
		set_anchors_and_offsets_preset(PRESET_TOP_RIGHT); offset_left=-224; offset_right=-24; offset_top=100; offset_bottom=300
	else:
		set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT); offset_left=22; offset_right=222; offset_top=-270; offset_bottom=-70
		if world.touch_controls.mobile:
			set_anchors_and_offsets_preset(PRESET_TOP_LEFT); offset_left=22; offset_right=222; offset_top=105; offset_bottom=305
		for child in world.get_children():
			if child is MeshInstance3D and child.mesh is BoxMesh and child.mesh.size.y>1 and child.position.y<9:
				var p=Vector2(child.position.x,child.position.z); var extent=Vector2(child.mesh.size.x,child.mesh.size.z)
				covers.append(Rect2(p-extent*.5,extent))
		if world.has_meta("arcade_covers"): covers.assign(world.get_meta("arcade_covers"))
	if world.arcade_mode=="tank":
		if world.touch_controls.mobile:
			set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
			offset_left=-218;offset_right=-18;offset_top=80;offset_bottom=280
		else:
			set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
			offset_left=-218;offset_right=-18;offset_top=-233;offset_bottom=-33
	resized.connect(queue_redraw); snapshot()

func snapshot() -> void:
	contacts.clear(); origin=world.controlled_position()
	if circular:
		var forward=world.plane.forward()
		if Vector2(forward.x,forward.z).length_squared()>.01: heading=atan2(-forward.x,-forward.z)
	else: heading=world.active_car.rotation.y if world.active_car!=null else world.yaw
	var actors: Array=[]
	if circular:
		if is_instance_valid(world.enemy) and not world.enemy.defeated: actors.append(world.enemy)
	elif world.arcade_mode=="tank": actors=world.tanks
	else: actors=world.bots
	for actor in actors:
		if not is_instance_valid(actor) or actor.get("disabled")==true or actor.get("defeated")==true: continue
		if world.arcade_mode=="tank" and not world.tank_match.known(actor,world.local_team):continue
		var angle=actor.avatar.rotation.y-PI if actor.get("avatar")!=null else actor.rotation.y
		contacts.append({"medium":world.arcade_mode=="tank" and actor.model_index!=2,"at":actor.global_position,"angle":angle,"ally":actor.get("team")==world.local_team})
	if world.arcade_network!=null:
		for peer in world.arcade_network.lan.remote.values():
			var body=peer.vehicle if peer.vehicle!=null else peer
			if world.arcade_mode=="tank" and not world.tank_match.known(body,world.local_team):continue
			if (body.get("hull")!=null and body.hull<=0) or (body.get("durability")!=null and body.durability<=0) or (peer.vehicle==null and peer.health<=0): continue
			contacts.append({"medium":world.arcade_mode=="tank" and body.model_index!=2,"at":body.global_position,"angle":peer.heading-PI if peer.vehicle==null else body.rotation.y,"ally":world.arcade_mode not in ["shooter","tank"] or peer.team==world.local_team})
	queue_redraw()

func _process(delta: float) -> void:
	if world.finished or get_tree().paused or not world.can_process(): return
	poll-=delta
	if poll<=0: poll=.1; snapshot()

func map_point(at: Vector3) -> Vector2:
	if not circular: return Vector2(10,10)+(Vector2(at.x,at.z)+map_span*.5)/map_span*(size-Vector2.ONE*20)
	var delta=at-origin
	var flat=Vector2(delta.x,delta.z).rotated(heading)
	return size*.5+(flat/range_metres*(size.x*.44)).limit_length(size.x*.44)

func arrow(at: Vector2,angle: float,color: Color,radius=6.0) -> void:
	var points=PackedVector2Array()
	for p in [Vector2(0,-radius),Vector2(-radius*.65,radius*.7),Vector2(0,radius*.35),Vector2(radius*.65,radius*.7)]: points.append(at+p.rotated(angle))
	draw_colored_polygon(points,color)

func _draw() -> void:
	var ink=Color("8cc7aa"); var centre=size*.5
	if circular:
		draw_circle(centre,size.x*.49,Color(.025,.08,.09,.9))
		for radius in [.23,.46]: draw_arc(centre,size.x*radius,0,TAU,64,ink,1,true)
		draw_line(Vector2(centre.x,10),Vector2(centre.x,size.y-10),Color(ink,.4),1)
		draw_line(Vector2(10,centre.y),Vector2(size.x-10,centre.y),Color(ink,.4),1)
		arrow(centre,0,Color.WHITE,7)
	else:
		draw_rect(Rect2(Vector2.ZERO,size),Color("15282d")); draw_rect(Rect2(Vector2(10,10),size-Vector2.ONE*20),Color("576950"))
		if relief!=null:draw_texture_rect(relief,Rect2(Vector2(10,10),size-Vector2.ONE*20),false)
		for rect in covers: draw_rect(Rect2(map_point(Vector3(rect.position.x,0,rect.position.y)),rect.size/map_span*(size-Vector2.ONE*20)),Color("9ca48b"))
		for i in 7:
			var xy=10+i*(size.x-20)/6
			draw_line(Vector2(xy,10),Vector2(xy,size.y-10),Color(1,1,1,.18),1)
			draw_line(Vector2(10,xy),Vector2(size.x-10,xy),Color(1,1,1,.18),1)
		for i in 6:
			draw_string(ThemeDB.fallback_font,Vector2(21+i*30,9),str(i+1),HORIZONTAL_ALIGNMENT_LEFT,-1,10,Color.WHITE)
			draw_string(ThemeDB.fallback_font,Vector2(1,30+i*30),"ABCDEF"[i],HORIZONTAL_ALIGNMENT_LEFT,-1,10,Color.WHITE)
		if relief!=null:
			if world.tank_match!=null:
				for side in 2:
					var p=map_point(world.tank_match.bases[side])
					var tint=Color("53caff" if side==0 else "ff7259")
					draw_circle(p,9,Color(tint,.24))
					draw_arc(p,9,0,TAU,24,tint,2,true)
					draw_string(ThemeDB.fallback_font,p+Vector2(11,4),"AB"[side],HORIZONTAL_ALIGNMENT_LEFT,-1,12,tint)
			for panel in world.breakables: # Broken cover disappears on the next snapshot.
				if not panel.broken:
					var offset=panel.basis.x*panel.span.x*.5
					draw_line(map_point(panel.position-offset),map_point(panel.position+offset),Color("dac089"),2.)
			var front=Vector2.UP.rotated(-world.yaw)
			centre=map_point(origin)
			draw_colored_polygon(PackedVector2Array([centre,centre+front.rotated(.38)*27,centre+front.rotated(-.38)*27]),Color(1,.87,.45,.23))
			draw_line(centre,centre+front*26,Color("ffda76"),1.6,true)
		arrow(map_point(origin),-heading,Color.WHITE,7)
		if world.arcade_mode=="shooter":draw_arc(map_point(origin),size.x*.27,0,TAU,40,Color(1,1,1,.35),1,true)
	for contact in contacts:
		var at=map_point(contact.at)
		var friend=Color("b4e05e") if relief!=null else Color("76c8ff")
		var tint=friend if contact.ally else Color("ff7463")
		if contact.get("medium",false):
			draw_colored_polygon(PackedVector2Array([at+Vector2.LEFT*6,at+Vector2.UP*6,at+Vector2.RIGHT*6,at+Vector2.DOWN*6]),tint)
			draw_line(at+Vector2(-3,3),at+Vector2(3,-3),Color("101b24"),2.,true)
			draw_line(at,at+Vector2.UP.rotated(-contact.angle)*9,tint,1.2,true)
		else:arrow(at,-contact.angle+(heading if circular else 0),tint,6)
		if circular:
			var height=contact.at.y-origin.y
			if absf(height)>20: draw_string(ThemeDB.fallback_font,at+Vector2(6,-5),"+" if height>0 else "−",HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color.WHITE)
	draw_string(ThemeDB.fallback_font,Vector2(10,size.y+18),tr("РАДАР · 1.1 км" if circular else ("320 × 320 m" if world.arcade_mode=="tank" else "АРЕНА · красные — противники")),HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color.WHITE)
