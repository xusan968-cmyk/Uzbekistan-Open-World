extends Node3D
const STOCK={100:{"name":"Бронежилет · 100 брони","price":600},101:{"name":"Осколочная граната","price":300},102:{"name":"Дымовая граната","price":250},103:{"name":"Световая граната","price":200}}
const NAMES=["Осколочная","Дымовая","Световая"]
var world: Node3D
var selected=0
var grenades: Array=[]
var smoke: Array=[]
var overlay: ColorRect
var mesh_cache: Dictionary={}
var cloud_mesh: SphereMesh
var cloud_paint: StandardMaterial3D
func install(game: Node3D) -> void:
	world=game;var layer=CanvasLayer.new();layer.layer=42;add_child(layer);overlay=ColorRect.new();overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE;layer.add_child(overlay);overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);overlay.hide()
func inventory(actor: Node) -> Array:
	if not actor.has_meta("arena_grenades"):actor.set_meta("arena_grenades",[0,0,0])
	return actor.get_meta("arena_grenades")
func cash(actor: Node) -> int:return world.match_cash if actor==world.player else actor.cash
func charge(actor: Node,amount: int) -> void:
	if actor==world.player:world.match_cash-=amount
	else:actor.cash-=amount
func can_buy(actor: Node,id: int) -> bool:
	if not STOCK.has(id) or actor.health<=0 or world.buy_left<=0 or cash(actor)<STOCK[id].price:return false
	if id==100:return actor.body_armor<100
	var items=inventory(actor);return items[id-101]<2 and items.reduce(func(sum,n):return sum+n,0)<4
func buy(actor: Node,id: int) -> bool:
	if not can_buy(actor,id):return false
	charge(actor,STOCK[id].price)
	if id==100:actor.body_armor=100
	else:inventory(actor)[id-101]+=1
	return true
func cycle() -> void:
	selected=(selected+1)%3;world.show_notice(NAMES[selected]+" · "+str(inventory(world.player)[selected])+" шт.")
func throw_local() -> void:
	if world.arcade_network!=null and not world.arcade_network.authority():world.arcade_network.request("utility_throw",selected);return
	throw_from(world.player,selected,-world.camera.global_basis.z)
func throw_from(actor: Node3D,kind: int,direction: Vector3) -> bool:
	if kind<0 or kind>2 or actor.health<=0 or world.buy_left>0 or world.round_wait>0 or grenades.size()>=8:return false
	var items=inventory(actor)
	if items[kind]<=0:return false
	items[kind]-=1
	var start=actor.global_position+Vector3.UP*1.42+direction.normalized()*.55
	var mesh=grenade_mesh(kind);add_child(mesh);mesh.position=start
	grenades.append({"mesh":mesh,"kind":kind,"at":start,"velocity":direction.normalized()*13+Vector3.UP*2,"left":1.7,"owner":actor,"team":world.actor_team(actor)})
	return true
func grenade_mesh(kind: int) -> MeshInstance3D:
	var result=MeshInstance3D.new()
	if not mesh_cache.has(kind):
		var mesh=SphereMesh.new();mesh.radius=.075;mesh.height=.17;mesh.radial_segments=10;mesh.rings=5
		var paint=StandardMaterial3D.new();paint.albedo_color=[Color("627c3d"),Color("9ca4aa"),Color("e4d9a8")][kind];mesh_cache[kind]=[mesh,paint]
	result.mesh=mesh_cache[kind][0];result.material_override=mesh_cache[kind][1];return result
func cloud(at: Vector3,left=10.0) -> Dictionary:
	if cloud_mesh==null:
		cloud_mesh=SphereMesh.new();cloud_mesh.radius=1;cloud_mesh.height=2;cloud_mesh.radial_segments=10;cloud_mesh.rings=5
		cloud_paint=StandardMaterial3D.new();cloud_paint.albedo_color=Color(.55,.58,.60,.55);cloud_paint.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;cloud_paint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;cloud_paint.cull_mode=BaseMaterial3D.CULL_DISABLED
	var node=MultiMeshInstance3D.new();var batch=MultiMesh.new();batch.transform_format=MultiMesh.TRANSFORM_3D;batch.mesh=cloud_mesh;batch.instance_count=8
	for i in 8:
		var offset=Vector3(sin(i*2.4)*2.2,.8+fmod(i*.7,1.8),cos(i*2.4)*2.2)
		batch.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3(2.8,2.0,2.8)),offset))
	node.multimesh=batch;node.material_override=cloud_paint;node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;node.visibility_range_end=100;add_child(node);node.position=at
	return {"node":node,"at":at,"left":left}
func detonate(item: Dictionary) -> void:
	var at: Vector3=item.at
	if item.kind==0:
		world.weapons.burst(at,140,6,item.team)
		for victim in world.weapons.affected_victims:
			if victim.get("health")==0 and world.actor_team(victim)!=item.team and not victim.get_meta("arena_reward",false):
				victim.set_meta("arena_reward",true)
				if is_instance_valid(item.owner):charge(item.owner,-200)
	elif item.kind==1:
		if smoke.size()>=3:smoke.pop_front().node.queue_free()
		smoke.append(cloud(at))
	else:
		world.weapons.make_pulse(at,Color.WHITE,.15,1.8,.25)
		var actors: Array=world.bots.duplicate();actors.append_array(world.shooter_players())
		for actor in actors:
			if actor.health<=0 or actor.global_position.distance_to(at)>20:continue
			var eye=actor.global_position+Vector3.UP*1.5
			var hit=get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP*.1,eye,1))
			if not hit.is_empty():continue
			var forward=-world.camera.global_basis.z if actor==world.player else Vector3(sin(actor.heading if actor.get("heading")!=null else actor.facing),0,cos(actor.heading if actor.get("heading")!=null else actor.facing))
			var strength=clampf(1-eye.distance_to(at)/22,.1,1)*(.95 if forward.dot((at-eye).normalized())>.15 else .25)
			actor.set_meta("blind_left",maxf(float(actor.get_meta("blind_left",0)),3.2*strength))
func blocks(from: Vector3,to: Vector3) -> bool:
	var delta=to-from;var square=delta.length_squared()
	for item in smoke:
		var centre: Vector3=item.at+Vector3.UP*1.5;var nearest=from+delta*clampf((centre-from).dot(delta)/maxf(.01,square),0,1)
		if nearest.distance_squared_to(centre)<25:return true
	return false
func advance(delta: float) -> void:
	var authority=world.arcade_network==null or world.arcade_network.authority()
	if authority:
		var actors: Array=world.bots.duplicate();actors.append_array(world.shooter_players())
		for actor in actors:actor.set_meta("blind_left",maxf(0,float(actor.get_meta("blind_left",0))-delta))
		for i in range(grenades.size()-1,-1,-1):
			var item=grenades[i];item.left-=delta;item.velocity.y-=14*delta
			var next: Vector3=item.at+item.velocity*delta
			var hit=get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(item.at,next,1))
			if not hit.is_empty():item.at=hit.position+hit.normal*.09;item.velocity=item.velocity.bounce(hit.normal)*.43
			else:item.at=next
			item.mesh.position=item.at;item.mesh.rotate_x(delta*4)
			if item.left<=0:detonate(item);item.mesh.queue_free();grenades.remove_at(i)
		for i in range(smoke.size()-1,-1,-1):
			smoke[i].left-=delta
			if smoke[i].left<=0:smoke[i].node.queue_free();smoke.remove_at(i)
	var blind=float(world.player.get_meta("blind_left",0));var fog=smoke.any(func(s):return world.camera.global_position.distance_to(s.at+Vector3.UP*1.5)<5)
	overlay.visible=blind>0 or fog;overlay.color=Color(1,1,1,clampf(blind/.55,0,1)) if blind>0 else Color(.55,.58,.60,.86)
func reset() -> void:
	for g in grenades:g.mesh.queue_free()
	for s in smoke:s.node.queue_free()
	grenades.clear();smoke.clear();overlay.hide()
func write(s: StreamPeerBuffer) -> void:
	s.put_u8(grenades.size())
	for g in grenades:s.put_u8(g.kind);s.put_float(g.at.x);s.put_float(g.at.y);s.put_float(g.at.z)
	s.put_u8(smoke.size())
	for g in smoke:s.put_float(g.at.x);s.put_float(g.at.y);s.put_float(g.at.z);s.put_float(g.left)
func read(s: StreamPeerBuffer) -> void:
	if s.get_available_bytes()<1:return
	var count=s.get_u8()
	if count>8 or s.get_available_bytes()<count*13+1:return
	while grenades.size()>count:grenades.pop_back().mesh.queue_free()
	for i in count:
		var kind=s.get_u8();var at=Vector3(s.get_float(),s.get_float(),s.get_float())
		if kind>2:return
		if grenades.size()<=i:var mesh=grenade_mesh(kind);add_child(mesh);grenades.append({"mesh":mesh})
		grenades[i].mesh.position=at
	count=s.get_u8()
	if count>3 or s.get_available_bytes()<count*16:return
	while smoke.size()>count:smoke.pop_back().node.queue_free()
	for i in count:
		var at=Vector3(s.get_float(),s.get_float(),s.get_float());var left=s.get_float()
		if smoke.size()<=i:smoke.append(cloud(at,left))
		smoke[i].at=at;smoke[i].left=left;smoke[i].node.position=at
