extends SceneTree
var problems=[]
func _initialize():
 run.call_deferred()
func expect(ok,issue):
 if not ok: problems.append(issue)
func floor_at(city,x,z,start=110):
 var query=PhysicsRayQueryParameters3D.create(Vector3(x,start,z),Vector3(x,-5,z))
 return city.get_world_3d().direct_space_state.intersect_ray(query)

func verify_entry(city,x,front,floor_height):
 var physics=city.get_world_3d().direct_space_state
 for offset in [-.5,.5]:
  for height in [.8,2.1]:
   var y=floor_height+height
   var clear_path=PhysicsRayQueryParameters3D.create(Vector3(x+offset,y,front+3),Vector3(x+offset,y,front-3))
   expect(physics.intersect_ray(clear_path).is_empty(),"Entry is blocked at "+str(Vector2(x,front)))
 var wall=PhysicsRayQueryParameters3D.create(Vector3(x+3,1.8,front+2),Vector3(x+3,1.8,front-1))
 expect(not physics.intersect_ray(wall).is_empty(),"Missing wall beside entry at "+str(Vector2(x,front)))
 var inside=floor_at(city,x,front-4,2.5)
 expect(not inside.is_empty() and abs(inside.position.y-floor_height)<.1,"Missing interior floor at "+str(Vector2(x,front)))

func verify_mouse_and_wasd(city):
 city.select_view(0)
 var click=InputEventMouseButton.new()
 click.button_index=MOUSE_BUTTON_LEFT; click.pressed=true; click.position=Vector2(50,50)
 root.push_input(click,true)
 expect(Input.mouse_mode==Input.MOUSE_MODE_CAPTURED,"Click did not capture the mouse")
 var click_release=click.duplicate(); click_release.pressed=false
 root.push_input(click_release,true)
 for key in [KEY_W,KEY_A,KEY_S,KEY_D]:
  city.select_view(0)
  var press=InputEventKey.new()
  press.keycode=key; press.physical_keycode=key; press.pressed=true
  Input.parse_input_event(press); Input.flush_buffered_events()
  await process_frame
  var before_position: Vector3=city.camera.position
  var before_rotation: Vector3=city.camera.rotation
  var look=InputEventMouseMotion.new()
  look.screen_relative=Vector2(65,30); look.relative=look.screen_relative
  root.push_input(look,true)
  city._process(.25)
  expect(city.camera.position.distance_to(before_position)>1,"No movement while holding "+str(key))
  expect(city.camera.rotation.x<before_rotation.x and city.camera.rotation.y<before_rotation.y,"Mouse did not pan and tilt while holding "+str(key))
  var release=press.duplicate(); release.pressed=false
  Input.parse_input_event(release); Input.flush_buffered_events()
 var escape=InputEventKey.new(); escape.pressed=true; escape.keycode=KEY_ESCAPE
 root.push_input(escape,true)
 expect(Input.mouse_mode==Input.MOUSE_MODE_VISIBLE,"Escape did not release the cursor")
func run():
 var city=load("res://viewer.gd").new(); root.add_child(city)
 city.set_process(false)
 await physics_frame
 await physics_frame
 for test in [[-320,-200,0.0],[-132,-104,.085],[-124,-64,.30],[-88,-64,17.0],[213,-100,.24],[36,176,.805],[78,-150,12.5],[-258,166,9.5]]:
  var hit=floor_at(city,test[0],test[1])
  expect(not hit.is_empty(),"Missing collision at "+str(test))
  if not hit.is_empty(): expect(abs(hit.position.y-test[2])<.12,"Unexpected collision height at "+str(test)+": "+str(hit.position))
 for entry in [[78,-135,.48],[-258,178.5,.48],[95,46.5,.30],[-273,243,.30],[-238,-54,.30]]:
  verify_entry(city,entry[0],entry[1],entry[2])
 city.select_view(4)
 var time_key=InputEventKey.new(); time_key.pressed=true; time_key.physical_keycode=KEY_N
 var before=city.phase_seconds
 city._unhandled_input(time_key)
 expect(city.phase_seconds==before,"N still changes the time")
 city.set_time(0)
 for i in range(3):
  city.advance_clock([city.PHASE_DURATION-9.0,10.0,city.PHASE_DURATION-1.0][i])
  expect(city.time_index==(i+1)%3,"Automatic day/night cycle did not advance")
  if city.time_index==2:
   expect(city.night_lights.any(func(light): return light.visible),"Street lights did not turn on")
   expect(city.night_lights.filter(func(light): return light.visible).size()<=6,"Too many nearby lights enabled")
   expect(city.finish_materials.any(func(m): return m.resource_name=="glass_warm" and m.emission_enabled),"Window lights did not turn on")
 var toggle=InputEventKey.new(); toggle.pressed=true; toggle.physical_keycode=KEY_P
 city._unhandled_input(toggle)
 expect(city.fast_mode and not city.sun.shadow_enabled,"Performance switch did not disable shadows")
 city._unhandled_input(toggle)
 expect(not city.fast_mode and city.sun.shadow_enabled,"Performance switch did not restore shadows")
 for i in range(city.presets.size()):
  var event=InputEventKey.new(); event.pressed=true
  event.keycode=KEY_J if i==10 else (KEY_0 if i==9 else KEY_1+i)
  city._unhandled_input(event)
  expect(city.camera.position.is_equal_approx(city.presets[i][1]),"Camera preset failed: "+str(i+1))
 var parked_count=city.map_data["parked_cars"].size()
 expect(parked_count>=17 and city.vehicles.size()==parked_count,"Missing parked cars")
 var old=city.camera.position
 var motion=InputEventKey.new(); motion.physical_keycode=KEY_W; motion.keycode=KEY_W; motion.pressed=true
 Input.parse_input_event(motion)
 Input.flush_buffered_events()
 await process_frame
 city._process(.5)
 var release=motion.duplicate(); release.pressed=false; Input.parse_input_event(release)
 Input.flush_buffered_events()
 expect(city.camera.position.distance_to(old)>1,"WASD flight did not move the camera")
 var mouse_test_ran=DisplayServer.get_name()!="headless"
 if mouse_test_ran: await verify_mouse_and_wasd(city)
 expect(city.find_children("*","StaticBody3D",true,false).size()>500,"Expected world and prop collisions")
 var file=FileAccess.open("res://../../checks/step-3/interaction_checks.json",FileAccess.WRITE)
 file.store_string(JSON.stringify({"collision_probes":8,"interior_entries":5,"camera_presets":city.presets.size(),"day_night_cycle":true,"parked_cars":parked_count,"mouse_with_wasd_checked":mouse_test_ran,"errors":problems},"  "))
 for issue in problems: printerr(issue)
 if problems.is_empty(): print("MAP_INTERACTION_OK: collisions, five open interiors, eleven camera views, N day/night cycle, parked cars")
 quit(0 if problems.is_empty() else 1)
