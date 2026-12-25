extends SceneTree

func _initialize():
 root.set_flag(Window.FLAG_NO_FOCUS,true)
 root.mode=Window.MODE_MINIMIZED
 run.call_deferred()

func run():
 var vp=SubViewport.new(); vp.size=Vector2i(1280,800)
 vp.own_world_3d=true; vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 root.add_child(vp)
 var city=load("res://viewer.gd").new()
 vp.add_child(city); city.set_process(false); city.ui.hide()
 var names=["day","downtown","halal-bank","park","waterfront","market","sunset","night","mosque-center","mosque-garden","parking","mosque-north-interior","mosque-garden-interior","armory-interior","grocery-interior"]
 var detail_views=[
  [Vector3(106,12,-104),Vector3(78,8,-146)],
  [Vector3(-224,13,209),Vector3(-258,9,167)],
  [Vector3(-170,14,-15),Vector3(-174,1,-64)],
  [Vector3(82,2.55,-137.3),Vector3(76,3.05,-157.5)],
  [Vector3(-254,2.55,176),Vector3(-260,2.65,159)],
  [Vector3(99,2.5,43.8),Vector3(93,1.9,29)],
  [Vector3(-276,2.48,241),Vector3(-273,2.15,229)]
 ]
 var directory=ProjectSettings.globalize_path("res://../../checks/step-3")
 DirAccess.make_dir_recursive_absolute(directory)
 var report=[]
 await process_frame
 for i in range(names.size()):
  city.set_time(0)
  if i<6: city.select_view(i)
  elif i==6: city.select_view(0); city.set_time(1)
  elif i==7: city.select_view(4); city.set_time(2)
  else:
   var view=detail_views[i-8]
   city.camera.position=view[0]; city.camera.look_at(view[1])
  await process_frame
  await process_frame
  for frame in range(6): RenderingServer.force_draw(false)
  var pic=vp.get_texture().get_image()
  assert(not pic.is_empty())
  assert(pic.save_png(directory+"/"+names[i]+".png")==OK)
  var start=Time.get_ticks_usec()
  for frame in range(10): RenderingServer.force_draw(false)
  var ms=(Time.get_ticks_usec()-start)/10000.0
  var draws=RenderingServer.viewport_get_render_info(vp.get_viewport_rid(),RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE,RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
  var triangles=RenderingServer.viewport_get_render_info(vp.get_viewport_rid(),RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE,RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
  assert(triangles>5000,"City geometry must be visible")
  report.append({"view":names[i],"ms_per_frame":ms,"draws":draws,"triangles":triangles})
  print("MAP_VIEW ",names[i]," ",draws," draws / ",triangles," triangles / ",snappedf(ms,.1)," ms")
 var file=FileAccess.open(directory+"/render_checks.json",FileAccess.WRITE)
 file.store_string(JSON.stringify({"adapter":RenderingServer.get_video_adapter_name(),"views":report},"  "))
 print("MAP_RENDER_OK")
 quit()
