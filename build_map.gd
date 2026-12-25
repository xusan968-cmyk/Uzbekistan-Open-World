extends SceneTree

func _initialize():
 root.set_flag(Window.FLAG_NO_FOCUS,true)
 root.mode=Window.MODE_MINIMIZED
 call_deferred("build")

func own(node,owner_node):
 for child in node.get_children():
  child.owner=owner_node
  own(child,owner_node)

func build():
 var maker=load("res://city_builder.gd").new()
 root.add_child(maker)
 maker.assemble()
 var bake={"palette":maker.palette,"batches":{}}
 for key in maker.batches:
  var transforms=[]
  for t in maker.batches[key]:
   transforms.append([t.basis.x.x,t.basis.x.y,t.basis.x.z,t.basis.y.x,t.basis.y.y,t.basis.y.z,t.basis.z.x,t.basis.z.y,t.basis.z.z,t.origin.x,t.origin.y,t.origin.z])
  bake["batches"][key]=transforms
 var bake_file=FileAccess.open("res://../../work/city_map_build/blender_input.json",FileAccess.WRITE)
 bake_file.store_string(JSON.stringify(bake))
 bake_file.close()
 var collisions_only="--collision-only" in OS.get_cmdline_user_args()
 if collisions_only:
  for node in maker.get_children():
   if node is MultiMeshInstance3D: node.free()
 else:
  await process_frame
  RenderingServer.force_draw(false)
 own(maker,maker)
 # Store a plain scene: the viewer does not need to rebuild the city on every launch.
 var data=maker.buildings.duplicate(true)
 var batches_count=maker.batches.size()
 var count=0
 for batch in maker.batches.values(): count+=batch.size()
 var lamps=[]
 for p in maker.lamp_positions: lamps.append([p.x,p.y,p.z])
 var plan={"name":ProjectSettings.get_setting("application/config/name"),"area_m":[maker.Roads.AREA.x,maker.Roads.AREA.y],"districts":["Beach","Downtown","Outskirts"],"buildings":data,"building_count":data.size(),"batches":batches_count,"primitive_instances":count,"road_x":maker.all_road_x,"road_z":maker.all_road_z,"street_sizes":{"width":maker.Roads.WIDTH,"boulevard_width":maker.Roads.BOULEVARD_WIDTH,"sidewalk":maker.Roads.SIDEWALK_WIDTH,"median_half":maker.Roads.MEDIAN_HALF_WIDTH},"parked_cars":maker.parked_cars,"lamps":lamps,"constraints":["No casinos","No nightclubs","No bars or alcohol shops","Banks labelled Halal Bank","Two mosques"]}
 maker.set_script(null)
 var packed=PackedScene.new()
 var result=packed.pack(maker)
 assert(result==OK)
 result=ResourceSaver.save(packed,"res://city.scn")
 assert(result==OK)
 var check=load("res://city.scn").instantiate()
 var checked_instances=0
 for node in check.get_children():
  if node is MultiMeshInstance3D:
   assert(node.multimesh.buffer.size()==node.multimesh.instance_count*12)
   checked_instances+=node.multimesh.instance_count
 assert(checked_instances==(0 if collisions_only else count))
 check.free()
 var file=FileAccess.open("res://city_manifest.json",FileAccess.WRITE)
 file.store_string(JSON.stringify(plan,"  "))
 print("CITY_SAVED ",data.size()," buildings / ",count," primitives / ",batches_count," batches")
 quit()

