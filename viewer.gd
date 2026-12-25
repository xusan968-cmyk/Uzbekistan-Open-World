extends Node3D

const PHASE_DURATION = 900.0
const TRANSITION_LENGTH = 50.0
const WATER_SHADER = preload("res://city_water.gdshader")
const SURFACE_SHADER = preload("res://city_surface.gdshader")
const Motion = preload("res://game_motion.gd")
const Car = preload("res://game_car.gd")
const Weather = preload("res://game_weather.gd")
const COAST_FINISHES = {"asphalt":0,"paving":1,"tile":1,"sand":2}
const LIGHT_PRESETS = [
 [Vector3(-49,-35,0),.72,Color("ffe8c6"),Color("629bc3"),Color("c1d8de"),Color("b3c9d6"),.30,Color("b8cbd0"),.00046],
 [Vector3(-13,-65,0),.70,Color("ffac78"),Color("687d9e"),Color("e0ae88"),Color("9da8c6"),.30,Color("c3a6a3"),.00065],
 [Vector3(-35,50,0),.20,Color("8aa9e8"),Color("091629"),Color("283e5b"),Color("6f8ab8"),.32,Color("172b44"),.00063],
]

var camera: Camera3D
var weather: Node3D
var spectator_enabled = true
var viewport_input_enabled = true
var phase_seconds = 0.0
var clock_stamp = 0
var light_state = Vector3(-1,-1,-1)
var speed=24.0
var ui: CanvasLayer
var status: Label
var world_env: Environment
var sky_material: ProceduralSkyMaterial
var sun: DirectionalLight3D
var time_index=0
var finish_materials=[]
var night_lights=[]
var map_data={}
var water_shader: ShaderMaterial
var surface_finishes = {}
var vehicles: Array[Dictionary] = []
var parking_shadow: ShaderMaterial
var fast_mode=false
var light_timer=0.0
var presets=[
 ["Весь город",Vector3(345,280,365),Vector3(-35,5,5)],
 ["Деловой центр",Vector3(-49,8,-18),Vector3(-155,34,-136)],
 ["Halal Bank",Vector3(-88,6,-17),Vector3(-88,9,-64)],
 ["Центральный парк",Vector3(24,7,50),Vector3(-16,6,8)],
 ["Набережная",Vector3(239,8,110),Vector3(194,15,5)],
 ["Рынок и старый квартал",Vector3(-127,9,131),Vector3(-87,5,93)],
 ["Северная мечеть",Vector3(78,2.15,-128.5),Vector3(78,2.20,-147)],
 ["Садовая мечеть",Vector3(-258,2.15,185),Vector3(-258,2.20,165)],
 ["Оружейный магазин",Vector3(95,2.05,50),Vector3(95,2.0,38)],
 ["Магазин у заправки",Vector3(-273,2.05,248),Vector3(-273,2.0,238)],
 ["Дом героя",Vector3(-238,2.01,-48.5),Vector3(-238,1.97,-61)]
]

func _ready():
 var city=load("res://city.scn").instantiate()
 Motion.bevel_paving(city)
 if ResourceLoader.exists("res://city_geometry.scn"):
  for child in city.get_children():
   if child is MultiMeshInstance3D: city.remove_child(child); child.free()
  city.add_child(load("res://city_geometry.scn").instantiate())
 add_child(city)
 map_data=JSON.parse_string(FileAccess.get_file_as_string("res://city_manifest.json"))
 add_parked_cars()
 collect_materials(city)
 var env=WorldEnvironment.new()
 var e=Environment.new()
 e.background_mode=Environment.BG_SKY
 var sky=Sky.new(); var sky_mat=ProceduralSkyMaterial.new()
 sky_mat.sky_top_color=Color("649dbb")
 sky_mat.sky_horizon_color=Color("d2e1db")
 sky_mat.ground_bottom_color=Color("697b7a")
 sky_mat.ground_horizon_color=Color("d2e1db")
 sky_mat.sky_curve=.16; sky_mat.sun_angle_max=18
 sky.sky_material=sky_mat; e.sky=sky
 e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 e.ambient_light_color=Color("c1d9df"); e.ambient_light_energy=.28
 e.ambient_light_sky_contribution=0.0
 e.tonemap_mode=Environment.TONE_MAPPER_LINEAR
 e.fog_enabled=true; e.fog_density=.00045; e.fog_sky_affect=.2
 e.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
 env.environment=e; add_child(env)
 world_env=e; sky_material=sky_mat
 sun=DirectionalLight3D.new(); sun.name="Sun and moon"
 sun.rotation_degrees=Vector3(-49,-35,0); sun.light_color=Color("ffe0af")
 sun.light_energy=.65; sun.shadow_enabled=true
 sun.directional_shadow_max_distance=120
 sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
 sun.shadow_bias=.2; sun.shadow_normal_bias=2.0
 for property in sun.get_property_list():
  if property.name=="shadow_blur": sun.set("shadow_blur",1.5)
 add_child(sun)
 for i in range(map_data["lamps"].size()):
  var p=map_data["lamps"][i]
  var light=OmniLight3D.new(); light.position=Vector3(p[0],p[1],p[2])
  light.light_color=Color("ffd598"); light.light_energy=2.2; light.omni_range=16
  light.distance_fade_enabled=true; light.distance_fade_begin=45; light.distance_fade_length=15
  light.shadow_enabled=false; add_child(light); night_lights.append(light)
 camera=Camera3D.new(); camera.far=5000; camera.near=.25; camera.fov=65
 camera.doppler_tracking=Camera3D.DOPPLER_TRACKING_PHYSICS_STEP
 add_child(camera); camera.current=true
 weather=Weather.new()
 add_child(weather)
 weather.install(camera)
 make_ui(); select_view(0); set_time(0)
 ui.visible=spectator_enabled
 get_viewport().msaa_3d=Viewport.MSAA_2X
 if OS.get_cmdline_user_args().has("--capture"):
  capture.call_deferred()
 elif get_viewport()==get_tree().root:
  Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func make_ui():
 ui=CanvasLayer.new(); add_child(ui)
 var bg=Panel.new(); bg.position=Vector2(22,20); bg.size=Vector2(350,108)
 bg.mouse_filter=Control.MOUSE_FILTER_IGNORE
 var style=StyleBoxFlat.new(); style.bg_color=Color(.025,.09,.12,.87)
 style.corner_radius_top_left=10; style.corner_radius_top_right=10
 style.corner_radius_bottom_left=10; style.corner_radius_bottom_right=10
 bg.add_theme_stylebox_override("panel",style); ui.add_child(bg)
 var title=Label.new(); title.text=str(ProjectSettings.get_setting("application/config/name")).to_upper(); title.position=Vector2(38,30)
 title.add_theme_font_size_override("font_size",23); title.modulate=Color("f7dfac"); ui.add_child(title)
 status=Label.new(); status.position=Vector2(39,63); status.add_theme_font_size_override("font_size",16); ui.add_child(status)
 var hint=Label.new(); hint.text="1–9 и 0 — места   •   J — дом"; hint.position=Vector2(39,93); hint.add_theme_font_size_override("font_size",14); ui.add_child(hint)
 var footer=Label.new(); footer.position=Vector2(24,750)
 footer.text="Мышь — осмотр   Esc — курсор   ЛКМ — снова осмотр   WASD — полёт   Q/E — высота   Shift — быстрее   P — тени   H — подсказки"
 footer.add_theme_font_size_override("font_size",16)
 footer.add_theme_color_override("font_shadow_color",Color.BLACK); footer.add_theme_constant_override("shadow_offset_x",1); footer.add_theme_constant_override("shadow_offset_y",1)
 ui.add_child(footer)

func select_view(index):
 camera.position=presets[index][1]; camera.look_at(presets[index][2])
 status.text=("J" if index==10 else str((index+1)%10))+"   "+presets[index][0]
 update_nearby_lights()

func _notification(what):
 if what==NOTIFICATION_WM_WINDOW_FOCUS_OUT and get_viewport()==get_tree().root:
  Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func _input(event):
 if spectator_enabled and event is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
  camera.rotation.y-=event.screen_relative.x*.003
  camera.rotation.x=clampf(camera.rotation.x-event.screen_relative.y*.003,-1.5,1.5)
  get_viewport().set_input_as_handled()

func _unhandled_input(event):
 if not viewport_input_enabled: return
 if event is InputEventMouseButton:
  if event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
   Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
  if spectator_enabled and event.pressed and event.button_index==MOUSE_BUTTON_WHEEL_UP: speed=minf(speed*1.25,160)
  if spectator_enabled and event.pressed and event.button_index==MOUSE_BUTTON_WHEEL_DOWN: speed=maxf(speed/1.25,3)
 if event is InputEventKey and event.pressed and not event.echo:
  if spectator_enabled:
   if event.keycode>=KEY_1 and event.keycode<=KEY_9: select_view(event.keycode-KEY_1)
   if event.keycode==KEY_0: select_view(9)
   if event.physical_keycode==KEY_J or event.keycode==KEY_J: select_view(10)
   if event.keycode==KEY_H: ui.visible=not ui.visible
  if event.physical_keycode==KEY_P or event.keycode==KEY_P:
   fast_mode=not fast_mode
   get_viewport().msaa_3d=Viewport.MSAA_DISABLED if fast_mode else Viewport.MSAA_2X
   sun.shadow_enabled=time_index!=2 and not fast_mode
  if event.keycode==KEY_ESCAPE: Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func _process(delta):
 if OS.get_cmdline_user_args().has("--capture"): return
 var now=Time.get_ticks_msec()
 var elapsed=float(now-clock_stamp)/1000.0
 var changing_weather=weather.advance(elapsed)
 advance_clock(elapsed,changing_weather)
 clock_stamp=now
 light_timer+=delta
 if light_timer>.35: light_timer=0; update_nearby_lights()
 if not spectator_enabled: return
 var move=Vector3.ZERO
 if Input.is_physical_key_pressed(KEY_W): move.z-=1
 if Input.is_physical_key_pressed(KEY_S): move.z+=1
 if Input.is_physical_key_pressed(KEY_A): move.x-=1
 if Input.is_physical_key_pressed(KEY_D): move.x+=1
 var up=0.0
 if Input.is_physical_key_pressed(KEY_E): up+=1
 if Input.is_physical_key_pressed(KEY_Q): up-=1
 var multiplier=3 if Input.is_physical_key_pressed(KEY_SHIFT) else 1
 camera.position+=(camera.basis*move.normalized()+Vector3.UP*up)*speed*multiplier*delta
 camera.position.y=maxf(camera.position.y,1.8)

func collect_materials(node):
 if node is MeshInstance3D and node.mesh:
  for i in range(node.mesh.get_surface_count()):
   var m=node.mesh.surface_get_material(i)
   if m and m.resource_name=="water":
    if water_shader==null:
     water_shader=ShaderMaterial.new()
     water_shader.shader=WATER_SHADER
    node.set_surface_override_material(i,water_shader)
   if m is StandardMaterial3D and COAST_FINISHES.has(m.resource_name):
    if not surface_finishes.has(m.resource_name):
     var textured=ShaderMaterial.new()
     textured.shader=SURFACE_SHADER
     textured.set_shader_parameter("base_color",m.albedo_color)
     textured.set_shader_parameter("finish",COAST_FINISHES[m.resource_name])
     surface_finishes[m.resource_name]=textured
    node.set_surface_override_material(i,surface_finishes[m.resource_name])
   if m is StandardMaterial3D and not finish_materials.has(m): finish_materials.append(m)
 if node is MultiMeshInstance3D and node.material_override and not finish_materials.has(node.material_override):
  finish_materials.append(node.material_override)
 for child in node.get_children(): collect_materials(child)

func set_time(index):
 restore_clock([0.0,PHASE_DURATION-TRANSITION_LENGTH*.44,PHASE_DURATION][index])

func restore_clock(seconds: float) -> void:
 phase_seconds=fposmod(seconds,PHASE_DURATION*2) if is_finite(seconds) else 0.0
 clock_stamp=Time.get_ticks_msec()
 apply_clock()

func advance_clock(delta, refresh_weather=false):
 phase_seconds=fposmod(phase_seconds+delta,PHASE_DURATION*2)
 apply_clock(refresh_weather)

func apply_clock(refresh_weather=false):
 var sunset_start=PHASE_DURATION-TRANSITION_LENGTH
 var dawn_start=PHASE_DURATION*2-TRANSITION_LENGTH
 var index=0
 var next_index=0
 var weight=0.0
 if phase_seconds>=PHASE_DURATION:
  index=2
  next_index=2
  if phase_seconds>=dawn_start:
   next_index=0
   weight=smoothstep(dawn_start,PHASE_DURATION*2,phase_seconds)
 elif phase_seconds>=sunset_start:
  index=1
  var halfway=sunset_start+TRANSITION_LENGTH*.56
  if phase_seconds<halfway:
   next_index=1
   weight=smoothstep(sunset_start,halfway,phase_seconds)
  else:
   next_index=2
   weight=smoothstep(halfway,PHASE_DURATION,phase_seconds)
 var source_index=0 if index==1 and next_index==1 else index
 var state=Vector3(source_index,next_index,weight)
 if refresh_weather or state.distance_to(light_state)>.003:
  light_state=state
  blend_lighting(source_index,next_index,weight)
  weather.shade(self,index)
 if time_index!=index or not glow_ready:
  set_city_lights(index)

func restore_weather(seconds: float) -> void:
 weather.set_elapsed(seconds,true)
 apply_clock(true)

func clock_face() -> String:
 var minutes=posmod(360+floori(phase_seconds*1440.0/(PHASE_DURATION*2.0)),1440)
 return "%02d:%02d" % [minutes/60,minutes%60]

func blend_lighting(from_index, to_index, weight):
 var a=LIGHT_PRESETS[from_index]
 var b=LIGHT_PRESETS[to_index]
 sun.rotation_degrees=a[0].lerp(b[0],weight)
 sun.light_energy=lerpf(a[1],b[1],weight)
 sun.light_color=a[2].lerp(b[2],weight)
 sky_material.sky_top_color=a[3].lerp(b[3],weight)
 sky_material.sky_horizon_color=a[4].lerp(b[4],weight)
 sky_material.ground_horizon_color=sky_material.sky_horizon_color
 world_env.ambient_light_color=a[5].lerp(b[5],weight)
 world_env.ambient_light_energy=lerpf(a[6],b[6],weight)
 world_env.fog_light_color=a[7].lerp(b[7],weight)
 world_env.fog_density=lerpf(a[8],b[8],weight)

var glow_ready=false
func set_city_lights(index):
 glow_ready=true
 time_index=index
 var night=index==2
 sun.shadow_enabled=not night and not fast_mode
 update_nearby_lights()
 for m in finish_materials:
  var key=m.resource_name
  var glowing=key in ["lamp","neon","signal_red","signal_green"] or (night and key in ["glass_warm","glass_blue"])
  m.emission_enabled=glowing
  if glowing:
   m.emission=m.albedo_color if key!="glass_warm" else Color("ffd69a")
   m.emission_energy_multiplier=1.2 if night else .12

func update_nearby_lights():
 for light in night_lights: light.visible=false
 if time_index==0 or camera==null: return
 var nearest=night_lights.duplicate()
 nearest.sort_custom(func(a,b): return a.position.distance_squared_to(camera.position)<b.position.distance_squared_to(camera.position))
 for i in range(mini(6,nearest.size())):
  nearest[i].visible=nearest[i].position.distance_squared_to(camera.position)<4900

func add_parked_cars():
 var cache={}
 for entry in map_data.get("parked_cars",[]):
  var model=Car.saved_model(entry["model"])
  if not cache.has(model):
   var original=load_car(model)
   if original==null: continue
   cache[model]=parked_mesh(original)
   original.free()
  var car=cache[model].duplicate()
  var p=entry["position"]; car.position=Vector3(p[0],p[1],p[2]); car.rotation.y=entry["rotation"]
  for mesh in car.find_children("*","MeshInstance3D",true,false): mesh.visibility_range_end=190
  add_child(car)
  var size=Car.model_size(model)
  var body=StaticBody3D.new(); body.position=car.position+Vector3.UP*size.y*.5; body.rotation.y=car.rotation.y
  var collision=CollisionShape3D.new(); var shape=BoxShape3D.new(); shape.size=size
  collision.shape=shape; body.add_child(collision); add_child(body)
  vehicles.append({"model":model,"display":car,"collider":body})
 for prototype in cache.values(): prototype.free()

func load_car(model: String) -> Node3D:
 var path="res://assets/cars/"+model+".glb"
 if not ResourceLoader.exists(path,"PackedScene"): return null
 var scene=load(path) as PackedScene
 return scene.instantiate() as Node3D if scene!=null else null

func parked_mesh(original):
 # Batch only the stationary display copy; the authored car files stay unchanged.
 preload("res://game_prop_finish.gd").apply(original,"car")
 var surfaces={}
 for node in original.find_children("*","MeshInstance3D",true,false):
  var transform=node.transform
  var parent=node.get_parent()
  while parent and parent!=original:
   if parent is Node3D: transform=parent.transform*transform
   parent=parent.get_parent()
  for surface in range(node.mesh.get_surface_count()):
   var material=node.get_active_material(surface)
   if not surfaces.has(material):
    var st=SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_material(material)
    surfaces[material]=st
   surfaces[material].append_from(node.mesh,surface,transform)
 var combined=ArrayMesh.new()
 for st in surfaces.values(): st.commit(combined)
 var root_node=Node3D.new()
 var mesh=MeshInstance3D.new(); mesh.mesh=combined
 mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 root_node.add_child(mesh)
 if parking_shadow==null:
  parking_shadow=ShaderMaterial.new()
  var shader=Shader.new()
  shader.code="shader_type spatial; render_mode unshaded,cull_disabled,depth_draw_never; void fragment(){float r=length(UV*2.0-1.0); ALBEDO=vec3(0.025); ALPHA=pow(clamp(1.0-r,0.0,1.0),0.5)*0.4;}"
  parking_shadow.shader=shader
 var contact=MeshInstance3D.new(); var plane=PlaneMesh.new(); plane.size=Vector2(2.7,5.7)
 contact.mesh=plane; contact.material_override=parking_shadow; contact.position.y=.012
 contact.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 root_node.add_child(contact)
 return root_node

func capture():
 ui.hide()
 var directory=ProjectSettings.globalize_path("res://../../checks/step-3")
 DirAccess.make_dir_recursive_absolute(directory)
 var names=["overview","downtown","halal-bank","park","waterfront","market"]
 var metrics=[]
 for i in range(6):
  select_view(i)
  for frame in range(16): await get_tree().process_frame
  await RenderingServer.frame_post_draw
  var picture=get_viewport().get_texture().get_image()
  var result=picture.save_png(directory+"/"+names[i]+".png")
  assert(result==OK)
  metrics.append({"view":names[i],"objects":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),"draws":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),"primitives":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)})
  print("CAPTURE ",names[i]," ",picture.get_width(),"x",picture.get_height())
 var file=FileAccess.open(directory+"/render_checks.json",FileAccess.WRITE)
 file.store_string(JSON.stringify({"adapter":RenderingServer.get_video_adapter_name(),"views":metrics},"  "))
 get_tree().quit()

