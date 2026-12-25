extends RefCounted
# Process modes alone do not stop managers called manually with tick().
# Those managers also check can_process(); physics masks and visibility are restored.
var active = false
var world: Node3D
var nodes: Array[Dictionary] = []
var bodies: Array[Dictionary] = []
var audio: Array[Dictionary] = []
var seen: Dictionary = {}

func install(game: Node3D) -> void:
	world = game

func set_active(value: bool) -> void:
	if value==active: return
	active = value
	if not active:
		for record in bodies:
			var node = record.ref.get_ref()
			if is_instance_valid(node): node.collision_layer = record.layer; node.collision_mask = record.mask
		for record in nodes:
			var node = record.ref.get_ref()
			if is_instance_valid(node):
				node.process_mode = record.mode
				if record.hide: node.visible = record.visible
		for record in audio:
			var node = record.ref.get_ref()
			if is_instance_valid(node): node.stream_paused = record.paused
		nodes.clear(); bodies.clear(); audio.clear(); seen.clear()
		return
	var roots: Array = []
	for key in ["crowd","traffic","law","buses","public_transport","river","metro","story"]:
		var node = world.get(key)
		if is_instance_valid(node): roots.append(node)
	var mechanics = world.get("mechanics")
	var jobs=world.get("professions")
	if jobs!=null:
		freeze(jobs,false,false) # Keep static offices and track visible / solid.
		for key in ["criminal","passenger","job_car","plane"]:
			var actor=jobs.get(key)
			if is_instance_valid(actor): roots.append(actor)
		roots.append_array(jobs.targets)
		if jobs.military!=null and jobs.military.asset!=null: roots.append(jobs.military.asset)
	if mechanics!=null and mechanics.get("buses")!=null: roots.append(mechanics.buses)
	var field = preload("res://game_resume_activity.gd").airfield(world)
	if field!=null: roots.append(field)
	for root in roots.duplicate():
		for property in ["officers","patrols","cars","observers","pedestrians","enemies","actors","evicted_drivers"]:
			var owned = root.get(property)
			if owned is Array: roots.append_array(owned)
			elif owned is Dictionary:
				for entry in owned:
					if entry is Node: roots.append(entry)
				for entry in owned.values():
					if entry is Node: roots.append(entry)
	for node in roots: freeze(node,true,true)
	# Shanghai's train updater is on the layout node, which also owns static buildings.
	var layout = world.get("city_layout")
	if is_instance_valid(layout): freeze(layout,false,false)

func freeze(node: Variant,hide: bool,collisions: bool) -> void:
	if not node is Node or not is_instance_valid(node) or node==world.player or node==world.get("personal_car") or node==world.get("active_car"): return
	var id = node.get_instance_id()
	if seen.has(id): return
	seen[id] = true
	var record = {"ref":weakref(node),"mode":node.process_mode,"hide":hide and node is Node3D,"visible":node.visible if node is Node3D else false}
	nodes.append(record)
	var descendants: Array = [node]
	descendants.append_array(node.find_children("*","Node",true,false))
	for child in descendants:
		if collisions and child is CollisionObject3D and not seen.has(-child.get_instance_id()):
			seen[-child.get_instance_id()] = true
			bodies.append({"ref":weakref(child),"layer":child.collision_layer,"mask":child.collision_mask})
			child.collision_layer = 0; child.collision_mask = 0
		if child is AudioStreamPlayer or child is AudioStreamPlayer3D or child is AudioStreamPlayer2D:
			var key = "audio"+str(child.get_instance_id())
			if not seen.has(key):
				seen[key] = true
				audio.append({"ref":weakref(child),"paused":child.stream_paused}); child.stream_paused = true
	node.process_mode = Node.PROCESS_MODE_DISABLED
	if record.hide: node.hide()
