extends Node3D

const Places = preload("res://game_locations.gd")
const UzbekistanFlag = preload("res://uzbekistan_flag.gd")
var batches = {}
var materials = {}
var meshes = {}
var origin = Vector3.ZERO
var yaw = 0.0
var buildings = []
var road_x = [-216.0,-132.0,-48.0,36.0,120.0]
var road_z = [-184.0,-104.0,-24.0,56.0,136.0,216.0]
var parked_cars=[]
var lamp_positions=[]
var all_road_x=[]
var all_road_z=[]
var palette = {
 "ivory":"e8dfc9","cream":"f1dca9","coral":"cf7061","peach":"eeb18d",
 "mint":"91b7a5","teal":"397d86","sand":"d9bb8a","brick":"a36950",
 "terracotta":"ad5d41","blue":"7aa1b8","yellow":"e9bd56","white":"f2efe1",
 "concrete":"b3b3a4","stone":"d0c7b2","asphalt":"3b4a51","trim":"f3e8ce",
 "dark":"293b43","glass":"2f5565","glass_blue":"578c9b","glass_warm":"b9c3ad",
 "metal":"637e80","wood":"97724a","roof":"647674","foliage":"497752",
 "foliage_light":"80a46a","grass":"87a66b","water":"378eaa","red":"a54e3b",
 "flower":"d89870","paving":"c9c4ad","lane":"e4dfc2","soil":"8c7655",
 "lamp":"f0c78e","neon":"56cbbb","signal_red":"df6457","signal_green":"58bc86",
 "rug_teal":"356f69","rug_rust":"984a46","rug_gold":"cbab70","tile":"dad3bb"
}

func mat(key):
 if materials.has(key): return materials[key]
 var m = StandardMaterial3D.new()
 m.resource_name=key
 m.albedo_color = Color(palette.get(key,"ffffff"))
 m.roughness = .84
 if str(key).begins_with("glass"):
  m.roughness=.28
  m.metallic=.35
 if key == "water": m.roughness=.25; m.metallic=.24
 materials[key]=m
 return m

func primitive(kind):
 if meshes.has(kind): return meshes[kind]
 var m
 if kind=="box": m=BoxMesh.new(); m.size=Vector3.ONE
 elif kind in ["sphere","dome"]:
  m=SphereMesh.new(); m.radius=.5; m.height=1; m.radial_segments=24 if kind=="dome" else 10; m.rings=12 if kind=="dome" else 5
 elif kind=="gable":
  var st=SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
  var v=[Vector3(-.5,-.5,-.5),Vector3(.5,-.5,-.5),Vector3(0,.5,-.5),Vector3(-.5,-.5,.5),Vector3(.5,-.5,.5),Vector3(0,.5,.5)]
  for ids in [[0,2,1],[3,4,5],[0,3,5],[0,5,2],[2,5,4],[2,4,1],[1,4,3],[1,3,0]]:
   for i in ids: st.add_vertex(v[i])
  st.generate_normals(); m=st.commit()
 else:
  m=CylinderMesh.new(); m.top_radius=.5; m.bottom_radius=.5; m.height=1
  m.radial_segments=int(kind.get_slice("_",1)); m.rings=1
  if str(kind).begins_with("cone"): m.top_radius=0
 meshes[kind]=m
 return m

func add_shape(kind,p,size,key,rot=0.0,basis_override=null):
 if size.x<=0 or size.y<=0 or size.z<=0: return
 var rb=Basis(Vector3.UP,yaw)
 var wp=origin+rb*p
 var basis=rb*Basis(Vector3.UP,rot)
 if basis_override!=null: basis=rb*basis_override
 var scaled_basis=Basis(basis.x*size.x,basis.y*size.y,basis.z*size.z)
 var t=Transform3D(scaled_basis,wp)
 var cell=str(floori(wp.x/300))+"_"+str(floori(wp.z/300))
 var id=kind+"|"+key+"|"+cell
 if not batches.has(id): batches[id]=[]
 batches[id].append(t)

func box(p,s,key,rot=0.0): add_shape("box",p,s,key,rot)
func cylinder(p,r,h,key,sides=12): add_shape("cyl_"+str(sides),p,Vector3(r*2,h,r*2),key)
func cone(p,r,h,key,sides=10): add_shape("cone_"+str(sides),p,Vector3(r*2,h,r*2),key)
func sphere(p,s,key): add_shape("sphere",p,s,key)
func gable(p,s,key,rot=0.0): add_shape("gable",p,s,key,rot)
func beam(a,b,w,d,key):
 var axis=(b-a).normalized()
 var ref=Vector3.FORWARD if abs(axis.dot(Vector3.FORWARD))<.97 else Vector3.RIGHT
 var right=axis.cross(ref).normalized()
 add_shape("box",(a+b)*.5,Vector3(w,a.distance_to(b),d),key,0,Basis(right,axis,right.cross(axis)))

func solid(p,s,rot=0.0):
 var node=StaticBody3D.new(); node.name="BuildingCollision"
 node.position=origin+Basis(Vector3.UP,yaw)*p; node.rotation.y=yaw+rot
 var c=CollisionShape3D.new(); var shape=BoxShape3D.new(); shape.size=s
 c.shape=shape; node.add_child(c); add_child(node)
 return node

func solid_box(p: Vector3, size: Vector3, finish: String):
 box(p,size,finish)
 solid(p,size)

# The front wall has two jambs and a lintel. The floor and ceiling stay solid.
func open_room(center: Vector3, w: float, d: float, h: float, door_w: float, door_h: float, finish: String):
 var thickness=0.42
 var wall_width=(w-door_w)*.5
 for side in [-1,1]:
  solid_box(center+Vector3(side*(w+door_w)*.25,h*.5,d*.5-thickness*.5),Vector3(wall_width,h,thickness),finish)
  solid_box(center+Vector3(side*(w-thickness)*.5,h*.5,0),Vector3(thickness,h,d-2*thickness),finish)
 solid_box(center+Vector3(0,(h+door_h)*.5,d*.5-thickness*.5),Vector3(door_w,h-door_h,thickness),finish)
 solid_box(center+Vector3(0,h*.5,-d*.5+thickness*.5),Vector3(w,h,thickness),finish)

func interior_light(p: Vector3, length: float, reach: float, tint: Color):
 box(p,Vector3(length,.14,.36),"lamp")
 var light=OmniLight3D.new()
 light.position=origin+Basis(Vector3.UP,yaw)*(p-Vector3(0,.35,0))
 light.light_color=tint; light.light_energy=1.8; light.omni_range=reach
 light.distance_fade_enabled=true; light.distance_fade_begin=28; light.distance_fade_length=10
 add_child(light)

func sign_text(txt,p,width=8,color=Color("f3e8ce"),rot=0.0):
 var label=Label3D.new(); label.text=txt; label.font_size=64
 label.pixel_size=minf(width/maxf(txt.length()*35.0,100.0),.022)
 label.modulate=color; label.outline_size=2; label.outline_modulate=Color("273d43")
 label.position=origin+Basis(Vector3.UP,yaw)*p; label.rotation.y=yaw+rot
 label.no_depth_test=false; label.double_sided=false
 add_child(label)

func tree(p,seed_value,palm=false):
 var h=6.0+fposmod(seed_value*1.71,4)
 solid(p+Vector3(0,h*.35,0),Vector3(.65,h*.7,.65))
 if palm:
  beam(p,p+Vector3(.7,h,0),.25,.28,"wood")
  for j in range(7):
   var a=j*TAU/7+seed_value
   var v=Vector3(cos(a),0,sin(a))
   beam(p+Vector3(.7,h,0),p+Vector3(.7,h+.6,0)+v*2.2,.48,.12,"foliage")
   beam(p+Vector3(.7,h+.6,0)+v*2.2,p+Vector3(.7,h-1.0,0)+v*4.0,.65,.12,"foliage_light" if j%3==0 else "foliage")
 else:
  cylinder(p+Vector3(0,h*.35,0),.26,h*.7,"wood",8)
  sphere(p+Vector3(0,h*.77,0),Vector3(5.4,h*.65,4.9),"foliage")
  sphere(p+Vector3(-1.6,h*.85,.7),Vector3(3.8,4.0,4.1),"foliage_light")

func bench(p,rot=0.0):
 solid(p+Vector3(0,.6,0),Vector3(2.3,1.2,.8),rot)
 box(p+Vector3(0,.57,0),Vector3(2.3,.16,.6),"wood",rot)
 box(p+Vector3(0,1.02,.25).rotated(Vector3.UP,rot),Vector3(2.3,.7,.13),"wood",rot)
 for s in [-1,1]: box(p+Vector3(s*.8,.3,0).rotated(Vector3.UP,rot),Vector3(.12,.6,.5),"metal",rot)

func lamp(p,rot=0.0):
 cylinder(p+Vector3(0,3.4,0),.09,6.8,"dark",8)
 beam(p+Vector3(0,6.7,0),p+Vector3(0,6.8,-1.4).rotated(Vector3.UP,rot),.12,.12,"dark")
 box(p+Vector3(0,6.78,-1.4).rotated(Vector3.UP,rot),Vector3(.4,.18,.9),"lamp",rot)
 lamp_positions.append(p+Vector3(0,6.4,-1.4).rotated(Vector3.UP,rot))
 solid(p+Vector3(0,3.4,0),Vector3(.22,6.8,.22))

func fountain(p):
 solid(p+Vector3(0,.35,0),Vector3(10.5,.7,10.5))
 cylinder(p+Vector3(0,.22,0),5.7,.44,"stone",24)
 cylinder(p+Vector3(0,.47,0),5.0,.10,"water",24)
 cylinder(p+Vector3(0,1.25,0),.48,2.1,"ivory")
 cylinder(p+Vector3(0,2.15,0),2.0,.25,"ivory",16)
 cylinder(p+Vector3(0,2.32,0),1.7,.1,"water",16)
 sphere(p+Vector3(0,2.9,0),Vector3(.6,1,.6),"white")

const Roads = preload("res://city_road_layout.gd")

func assemble():
 name="SunnyBay"
 # Land, sea and highway continue past the playable blocks.
 box(Vector3(-2891.5,-1,0),Vector3(6217,2,12000),"grass")
 solid(Vector3(-55,-1,0),Vector3(Roads.AREA.x,2,Roads.AREA.y))
 box(Vector3(241,-.04,0),Vector3(48,.18,12000),"sand")
 solid(Vector3(241,-.04,0),Vector3(48,.18,610))
 box(Vector3(6265,-.20,0),Vector3(12000,.2,12000),"water")
 # A sinuous pale shoreline, soft dunes and a palm promenade.
 for j in range(62):
  var z=-233+j*7.5
  box(Vector3(265+sin(j*.37)*2.1,.006,z),Vector3(2.2,.045,5.5),"trim",.12*sin(j))
  if j%4==0:
   sphere(Vector3(243,.05,z),Vector3(8,1.4,10),"sand")
   tree(Vector3(211,.12,z),j,true)
 box(Vector3(213,.12,8),Vector3(10,.24,560),"paving")
 solid(Vector3(213,.12,8),Vector3(10,.24,560))
 for j in range(16):
  var z=-218+j*28.0
  bench(Vector3(216,.24,z),PI*.5); lamp(Vector3(208,.24,z),PI*.5)
  bin_prop(Vector3(208,.25,z+4))
 # Connected road grid, raised sidewalks, crossings and consistent intersections.
 all_road_x=road_x+[-300.0,176.0]
 all_road_z=road_z+[-264.0,268.0]
 var sorted_x=all_road_x.duplicate(); sorted_x.sort()
 var sorted_z=all_road_z.duplicate(); sorted_z.sort()
 for x in all_road_x:
  box(Vector3(x,.012,-4.0),Vector3(Roads.WIDTH,.10,570),"asphalt")
  solid(Vector3(x,.012,-4.0),Vector3(Roads.WIDTH,.10,570))
  for s in [-1,1]:
   for k in range(sorted_z.size()-1):
    var lo=sorted_z[k]+Roads.road_width(sorted_z[k])*.5+4.5
    var hi=sorted_z[k+1]-Roads.road_width(sorted_z[k+1])*.5-4.5
    var p=Vector3(x+s*(Roads.WIDTH+Roads.SIDEWALK_WIDTH)*.5,.15,(lo+hi)*.5); var dim=Vector3(Roads.SIDEWALK_WIDTH,.3,hi-lo)
    box(p,dim,"paving"); solid(p,dim)
  for z in range(-270,279,10):
   var near=false
   for rz in all_road_z:
    if abs(z-rz)<Roads.road_width(rz)*.5+5: near=true
   if not near: box(Vector3(x,.071,z),Vector3(.18,.012,4),"lane")
 for z in all_road_z:
  var rw=Roads.road_width(z)
  box(Vector3(-69,.025,z),Vector3(520,.12,rw),"asphalt")
  solid(Vector3(-69,.025,z),Vector3(520,.12,rw))
  for s in [-1,1]:
   for k in range(sorted_x.size()-1):
    var lo=sorted_x[k]+12.2; var hi=sorted_x[k+1]-12.2
    var p=Vector3((lo+hi)*.5,.15,z+s*(rw*.5+1.5)); var dim=Vector3(hi-lo,.3,3)
    box(p,dim,"paving"); solid(p,dim)
  for x in range(-305,182,10):
   var near=false
   for rx in all_road_x:
    if abs(x-rx)<13: near=true
   if not near:
    if z==-24:
     box(Vector3(x,.22,z),Vector3(7,.32,2.3),"grass")
     if x%20==5: tree(Vector3(x,.4,z),x,true)
    else: box(Vector3(x,.092,z),Vector3(4,.012,.18),"lane")
 for x in all_road_x:
  for z in all_road_z:
   var rw=Roads.road_width(z)
   for s in [-1,1]:
    for stripe in range(-6,7,2):
     box(Vector3(x+stripe,.104,z+s*(rw*.5+2.0)),Vector3(1,.015,2.4),"white")
    for stripe in range(-10 if rw>Roads.WIDTH else -6,11 if rw>Roads.WIDTH else 7,2):
     box(Vector3(x+s*9.9,.106,z+stripe),Vector3(2.4,.015,1),"white")
   lamp(Vector3(x+11.25,.3,z+rw*.5+6.4),PI)
   traffic_light(Vector3(x,0,z)+Roads.pole_offset(0,z),0)
   traffic_light(Vector3(x,0,z)+Roads.pole_offset(1,z),PI)
 # Blocks and districts. Individual lots differ in shape, setback and orientation.
 var ident=0
 for iz in range(5):
  for ix in range(4):
   var cx=(road_x[ix]+road_x[ix+1])*.5
   var cz=(road_z[iz]+road_z[iz+1])*.5
   if ix==0 and iz==1: parking(Vector3(cx,0,cz)); continue
   if ix==3 and iz==0:
    mosque(Vector3(cx,0,cz),false)
    ident+=6 # Preserve the seeds of other buildings after replacing this six-villa block.
    continue
   if ix==0 and iz==2:
    school_13_campus()
    continue
   if ix==2 and iz==2: arts_park(); continue
   if ix==1 and iz==3: market(Vector3(cx,0,cz)); continue
   if iz==4 and ix>=2: harbor_block(Vector3(cx,0,cz),ix); continue
   if ix==1 and iz==1:
    place_building(Vector3(cx,0,cz),37,29,17,"bank",201,0)
    fountain(Vector3(cx,0,cz+19)); tree(Vector3(cx-28,0,cz+24),77)
    place_building(Vector3(cx-23,0,cz-24),15,14,25,"office",202,PI)
    place_building(Vector3(cx+23,0,cz-24),15,14,31,"office_steps",203,PI)
    continue
   if ix==1 and iz==2:
    place_building(Vector3(cx,0,cz-12),48,27,14,"library",311,0)
    box(Vector3(cx,.13,cz+20),Vector3(60,.25,20),"stone")
    for a in [-22,-10,10,22]: tree(Vector3(cx+a,.3,cz+28),a)
    continue
   if ix==3 and iz==2:
    place_building(Vector3(cx,0,cz-16),36,23,12,"bank",401,0)
    place_building(Vector3(cx-19,0,cz+21),20,19,16,"deco",402,0)
    place_building(Vector3(cx+17,0,cz+21),19,19,5.6,"armory",403,0)
    continue
   for row in range(2):
    var count=3 if iz>=3 or (ix>=2 and iz==0) else 2
    for col in range(count):
     ident+=1
     var seed_value=ident*19+ix*83+iz*111
     var px=cx+(col-(count-1)*.5)*(22 if count==3 else 32)
     var setback=14 if (iz==1 and row==1) or (iz==2 and row==0) else 16
     var pz=cz+(-setback if row==0 else setback)
     var w=15+fposmod(seed_value*1.37,5) if count==3 else 23+fposmod(seed_value*.83,6)
     var d=20+fposmod(seed_value*.61,4)
     if setback==14: d=minf(d,22)
     var h=12+fposmod(seed_value*2.23,12)
     var style="apartment"
     if ix<=1 and iz<=1:
      style=["tower","office_steps","office"][ident%3]; h=30+fposmod(seed_value*2.17,47)
      if ix==1 and row==1 and col==1:
       style="apartment"; h=15.4
     elif ix>=2 and iz==0: style="villa"; h=6+seed_value%5
     elif iz>=3: style=["townhouse","terrace","courtyard"][ident%3]; h=8+seed_value%9
     elif ix==3: style="deco"; h=18+seed_value%15
     place_building(Vector3(px,0,pz),w,d,h,style,seed_value,PI if row==0 else 0.0)
   # Service alleys and small landscaped courtyards between street frontages.
   box(Vector3(cx,.045,cz),Vector3(63,.08,5),"stone")
   for t in range(3): tree(Vector3(cx-22+t*22,0,cz+3),ident+t)
 # Extra north-edge skyline and waterfront landmarks.
 for point in [Vector3(-175,0,-214),Vector3(-89,0,-213)]:
  box(point+Vector3.UP*.039,Vector3(24,.078,13),"stone")
  for x in [-8,8]: tree(point+Vector3(x,0,-4),int(point.x+x))
  bench(point+Vector3(0,.078,-3),PI)
 horizon_parking(Places.HORIZON_PARKING)
 place_building(Vector3(145,0,-150),20,37,32,"deco",805,PI*.5)
 place_building(Vector3(145,0,-65),20,33,24,"deco",806,PI*.5)
 place_building(Vector3(145,0,15),19,27,18,"deco",807,PI*.5)
 place_building(Vector3(145,0,95),18,29,23,"apartment",808,PI*.5)
 for z in [-150,-60,20,90]:
  place_building(Vector3(197,0,z),15,19,22+posmod(z,13),"hotel",905+z,PI*.5)
 lighthouse(Vector3(240,0,231))
 lighthouse_overlook(Places.LOOKOUT_SITE)
 canal()
 outskirts()
 place_building(Places.GARAGE_SITE,32.0,13.0,5.8,"motor_garage",1501,0)
 fergana_garden(Places.GARDEN_SITE)
 highway()
 for j in range(14): tree(Vector3(-315,0,-245+j*37),j)
 flush()

func place_building(p,w,d,h,style,seed_value,rot=0.0):
 origin=p; yaw=rot
 if style in ["armory","grocery"]:
  open_shop(w,d,h,style=="armory")
 elif style=="hero_home":
  hero_home(w,d,h)
 elif style=="motor_garage":
  motor_garage(w,d,h)
 elif style=="school_13_gym":
  school_13_gym(w,d,h)
 elif style=="school_13_canteen":
  school_13_canteen(w,d,h)
 elif style=="arts_palace":
  arts_palace(w,d,h)
 else:
  building(w,d,h,style,seed_value)
  if style!="school_13":
   solid(Vector3(0,h*.5,0),Vector3(w,h,d))
 buildings.append({"position":[p.x,p.y,p.z],"width":w,"depth":d,"height":h,"style":style,"seed":seed_value,"rotation":rot})
 origin=Vector3.ZERO; yaw=0

func motor_garage(w: float, d: float, h: float):
 var front=d*.5
 open_room(Vector3.ZERO,w,d,h,11.8,4.25,"stone")
 solid_box(Vector3(0,.065,0),Vector3(w,.13,d),"concrete")
 solid_box(Vector3(0,.06,front+1.55),Vector3(12.0,.12,3.1),"concrete")
 solid_box(Vector3(0,h-.04,0),Vector3(w+.48,.35,d+.38),"dark")
 box(Vector3(0,4.75,front+.28),Vector3(w-.45,.81,.55),"teal")
 sign_text("АВТОСЕРВИС МОТОР",Vector3(0,4.79,front+.58),14.8,Color("ffebc4"))
 for side in [-1,1]:
  box(Vector3(side*5.89,2.12,front+.04),Vector3(.21,4.2,.28),"yellow")
  box(Vector3(side*4.04,.142,1.45),Vector3(.13,.028,8.1),"yellow")
  box(Vector3(side*10.5,2.4,front+.05),Vector3(4.6,1.53,.12),"dark")
  box(Vector3(side*10.5,2.4,front+.13),Vector3(4.3,1.23,.08),"glass_blue")
  solid_box(Vector3(side*12.0,.83,-2.85),Vector3(3.5,1.40,1.05),"metal")
  box(Vector3(side*12.0,1.59,-2.85),Vector3(3.65,.15,1.13),"wood")
  for layer in range(3):
   cylinder(Vector3(side*8.8,.27+layer*.30,-d*.5+1.02),.52,.28,"dark",12)
  interior_light(Vector3(side*4.75,h-.40,.40),3.9,10.7,Color("e4f1ff"))
 box(Vector3(0,.143,-2.8),Vector3(8.15,.026,.13),"yellow")
 sign_text("РЕМОНТ",Vector3(0,2.55,-d*.5+.45),6.2,Color("fff2cd"))

func fergana_garden(p: Vector3):
 solid_box(p+Vector3(0,.064,0),Vector3(48,.128,46),"paving")
 solid_box(p+Vector3(0,.070,25.3),Vector3(6.6,.14,4.8),"paving")
 fountain(p+Vector3(0,.132,0))
 for side in [-1,1]:
  for z in [-14.0,13.0]:
   var bed=p+Vector3(side*15.0,.24,z)
   solid_box(bed,Vector3(9.3,.23,6.8),"stone")
   box(bed+Vector3(0,.13,0),Vector3(8.8,.09,6.35),"grass")
   for i in range(5):
    sphere(bed+Vector3(-3.4+i*1.68,.37,-1.8),Vector3(1.1,.57,1.12),"flower" if i%2==0 else "foliage_light")
   tree(bed+Vector3(0,.20,.95),side*12+int(z),z>0)
  bench(p+Vector3(side*7.15,.13,9.3),-side*PI*.5)
  lamp(p+Vector3(side*12.0,.13,19.3),side*PI*.5)
 for x in [-7.0,7.0]:
  for z in [-20.0,-10.0]:
   solid_box(p+Vector3(x,2.15,z),Vector3(.30,4.10,.30),"wood")
 for x in range(-7,8):
  box(p+Vector3(x,4.25,-15),Vector3(.19,.27,11.0),"wood")
 for z in [-20.0,-10.0]: box(p+Vector3(0,4.05,z),Vector3(14.9,.25,.23),"wood")
 for side in [-1,1]:
  solid_box(p+Vector3(side*3.8,1.62,21.9),Vector3(.42,3.02,.42),"teal")
 box(p+Vector3(0,3.25,21.9),Vector3(8.6,.72,.32),"teal")
 sign_text("САД ФЕРГАНЫ",p+Vector3(0,3.26,22.09),6.5,Color("ffebc4"))

func lighthouse_overlook(p: Vector3):
 solid_box(p+Vector3(0,.21,0),Vector3(12,.34,24),"wood")
 solid_box(p+Vector3(-23.1,.125,0),Vector3(34.3,.17,4.1),"wood")
 solid_box(p+Vector3(-6.48,.215,0),Vector3(1,.20,4.1),"wood")
 for i in range(51):
  box(p+Vector3(0,.383,-11.8+i*.465),Vector3(11.94,.011,.025),"trim")
 var deck_y=.38
 for x in [-5.3,5.3]:
  for z in [-10.5,0.0,10.5]: box(p+Vector3(x,-.08,z),Vector3(.31,.56,.31),"dark")
 for z in [-11.67,11.67]:
  for x in range(-5,6,2): box(p+Vector3(x,deck_y+.55,z),Vector3(.12,1.10,.12),"metal")
  solid_box(p+Vector3(0,deck_y+1.04,z),Vector3(11.88,.13,.14),"metal")
  solid(p+Vector3(0,deck_y+.50,z),Vector3(11.88,1.0,.13))
 for z in range(-11,12,2):
  box(p+Vector3(5.83,deck_y+.56,z),Vector3(.12,1.15,.12),"metal")
 solid_box(p+Vector3(5.83,deck_y+1.04,0),Vector3(.13,.14,23.4),"metal")
 solid(p+Vector3(5.83,deck_y+.51,0),Vector3(.14,1.02,23.4))
 for z in [-7.0,6.5]: bench(p+Vector3(2.0,deck_y,z),-PI*.5)
 var sign=p+Vector3(-9.9,.20,-2.62)
 solid_box(sign+Vector3(0,.70,0),Vector3(.17,1.40,.14),"wood")
 box(sign+Vector3(0,1.50,0),Vector3(3.8,.59,.24),"teal")
 sign_text("СМОТРОВАЯ У МАЯКА",sign+Vector3(0,1.51,.14),3.62,Color("fff0ce"))

func hero_home(w: float, d: float, h: float):
 var front=d*.5
 open_room(Vector3.ZERO,w,d,h,2.25,2.9,"ivory")
 solid_box(Vector3(0,.15,0),Vector3(w,.30,d),"tile")
 solid_box(Vector3(0,h+.02,0),Vector3(w+.38,.32,d+.38),"white")
 gable(Vector3(0,h+1.04,0),Vector3(w+.6,2.0,d+.8),"terracotta")
 solid_box(Vector3(0,.15,front+1.27),Vector3(5.3,.30,2.55),"stone")
 box(Vector3(0,3.24,front+.95),Vector3(5.5,.23,2.4),"teal")
 for side in [-1,1]:
  box(Vector3(side*2.5,1.65,front+1.95),Vector3(.19,2.71,.19),"wood")
  box(Vector3(side*1.16,1.68,front+.07),Vector3(.19,2.72,.27),"teal")
  box(Vector3(side*4.9,1.96,front+.05),Vector3(3.6,2.0,.14),"teal")
  box(Vector3(side*4.9,1.96,front+.14),Vector3(3.3,1.74,.10),"glass_blue")
  box(Vector3(side*4.9,1.96,front+.20),Vector3(.11,1.76,.11),"trim")
 sign_text("ДОМ ГЕРОЯ",Vector3(0,3.97,front+.13),3.35,Color("29565b"))
 box(Vector3(0,.33,3.7),Vector3(4.3,.04,5.1),"rug_teal")
 for x in [-1.88,1.88]: box(Vector3(x,.358,3.7),Vector3(.065,.018,4.9),"rug_gold")
 # Sitting area and low table.
 solid_box(Vector3(-6,.69,2.8),Vector3(2.75,.78,1.04),"teal")
 box(Vector3(-6,1.17,2.38),Vector3(2.75,.63,.27),"teal")
 for x in [-6.66,-5.34]: box(Vector3(x,1.06,2.86),Vector3(1.27,.18,.63),"mint")
 solid_box(Vector3(-5.9,.61,4.63),Vector3(1.68,.61,.86),"wood")
 box(Vector3(-5.50,.96,4.60),Vector3(.46,.085,.31),"coral")
 solid_box(Vector3(-6.1,.75,-6.28),Vector3(1.8,.90,2.6),"wood")
 box(Vector3(-6.1,1.25,-6.28),Vector3(1.76,.17,2.48),"white")
 box(Vector3(-6.1,1.34,-5.80),Vector3(1.76,.13,1.52),"blue")
 box(Vector3(-6.1,1.39,-7.17),Vector3(1.37,.20,.53),"cream")
 # The wardrobe opens from the middle aisle.
 solid_box(Vector3(3.75,1.61,-6.46),Vector3(1.82,2.62,.80),"wood")
 for side in [-1,1]:
  box(Vector3(3.75+side*.455,1.60,-6.03),Vector3(.87,2.40,.07),"stone")
  box(Vector3(3.75+side*.135,1.55,-5.98),Vector3(.056,.31,.088),"metal")
 sign_text("ГАРДЕРОБ",Vector3(3.75,3.06,-5.94),1.33,Color("ffe6b8"))
 # Kitchen with space to reach it from the doorway.
 solid_box(Vector3(6.9,.84,-5.85),Vector3(2.7,1.08,3.3),"wood")
 box(Vector3(6.9,1.43,-5.85),Vector3(2.81,.10,3.4),"stone")
 box(Vector3(7.07,1.49,-5.87),Vector3(.70,.06,.98),"dark")
 solid_box(Vector3(6.7,1.33,-8.72),Vector3(1.05,2.06,1.12),"white")
 box(Vector3(6.7,1.7,-8.11),Vector3(.84,.05,.08),"metal")
 solid_box(Vector3(5.9,.70,3.3),Vector3(2.7,.80,1.46),"wood")
 box(Vector3(5.9,1.15,3.3),Vector3(2.86,.10,1.60),"trim")
 for p in [Vector3(-4.9,3.93,-2.8),Vector3(4.4,3.93,2.2)]:
  interior_light(p,1.34,8.9,Color("ffe6bf"))

func open_shop(w: float, d: float, h: float, armory: bool):
 var front=d*.5
 var accent="teal" if armory else "coral"
 var wall="stone" if armory else "cream"
 open_room(Vector3.ZERO,w,d,h,3.0,3.25,wall)
 solid_box(Vector3(0,.15,0),Vector3(w,.30,d),"tile")
 solid_box(Vector3(0,h-.1,0),Vector3(w+.35,.32,d+.35),"ivory")
 box(Vector3(0,3.7,front+.59),Vector3(w*.92,.22,1.8),accent)
 box(Vector3(0,4.24,front+.06),Vector3(w*.74,.85,.18),accent)
 sign_text("ОРУЖЕЙНЫЙ МАГАЗИН" if armory else "МАГАЗИН У ЗАПРАВКИ",Vector3(0,4.24,front+.16),w*.66,Color("fff4dc"))
 for side in [-1,1]:
  var x=side*w*.265
  box(Vector3(x,1.85,front+.02),Vector3(w*.33,2.35,.12),"dark")
  box(Vector3(x,1.86,front+.10),Vector3(w*.30,2.12,.08),"glass_blue")
  box(Vector3(x,1.86,front+.15),Vector3(.07,2.12,.08),"metal")
  box(Vector3(side*1.55,1.69,front+.02),Vector3(.17,3.22,.24),"dark")
  box(Vector3(side*1.5,1.64,front-.56),Vector3(.13,2.65,.98),"wood")
  box(Vector3(side*1.41,1.25,front-.85),Vector3(.12,.07,.18),"metal")
 box(Vector3(0,3.26,front+.02),Vector3(3.28,.18,.24),"dark")
 box(Vector3(0,.31,front-1.3),Vector3(3.55,.035,1.7),accent)
 for x in [-w*.25,w*.25]:
  interior_light(Vector3(x,h-.50,-1.7),2.6,9.6,Color("ffe7c0"))
  box(Vector3(x,h-.48,4.0),Vector3(2.55,.15,.34),"lamp")
 var counter_z=-d*.38
 solid_box(Vector3(0,.86,counter_z),Vector3(6.9,1.11,.92),"wood")
 box(Vector3(0,1.44,counter_z),Vector3(7.02,.10,1.05),accent)
 box(Vector3(2.15,1.58,counter_z),Vector3(.48,.20,.35),"dark")
 box(Vector3(2.15,1.84,counter_z-.03),Vector3(.50,.32,.10),"glass")
 sign_text("ВИТРИНА" if armory else "КАССА",Vector3(0,3.42,-d*.5+.44),5.0,Color("fff0bd"))
 for side in [-1,1]:
  if armory:
   var x=side*w*.32
   box(Vector3(x,2.0,-d*.5+.53),Vector3(4.2,2.65,.17),"wood")
   solid_box(Vector3(x,.79,-d*.5+.84),Vector3(4.33,.98,.84),"dark")
   # Decorative display silhouettes for the store backdrop.
   for item in range(4):
    var q=Vector3(x+(item-1.5)*.96,2.24,-d*.5+.69)
    box(q,Vector3(.76,.14,.09),"dark")
    box(q+Vector3(-.32,-.08,0),Vector3(.19,.22,.11),"metal")
    box(q+Vector3(.22,-.15,0),Vector3(.12,.23,.1),"dark",.22)
   solid_box(Vector3(side*w*.38,.86,1.9),Vector3(1.16,1.1,3.0),"dark")
   box(Vector3(side*w*.38,1.46,1.9),Vector3(1.19,.09,3.07),"glass_blue")
  else:
   var x=side*w*.28
   for z in [-2.6,2.2]:
    solid_box(Vector3(x,1.2,z),Vector3(2.5,1.8,.85),"wood")
    for shelf_y in [.84,1.34,1.84]:
     box(Vector3(x,shelf_y,z+.55),Vector3(2.55,.10,.55),"ivory")
     for item in range(5):
      var color=["mint","yellow","coral","blue","teal"][posmod(item+int(shelf_y*10)+side,5)]
      box(Vector3(x+(item-2)*.46,shelf_y+.18,z+.65),Vector3(.31,.26,.24),color)

func building(w,d,h,style,seed_value):
 var colors=["ivory","cream","coral","peach","mint","blue","sand"]
 var color=colors[posmod(seed_value,colors.size())]
 var levels=maxi(2,int(h/3.5))
 var floor_h=h/levels
 if style in ["tower","office","office_steps"]: color="glass_blue" if seed_value%2==0 else "glass"
 if style=="bank": color="ivory"
 if style.begins_with("school"): color="cream"
 if style=="warehouse": color="brick"
 if style!="school_13":
  box(Vector3(0,.27,0),Vector3(w+1,.54,d+1),"stone")
 if style=="tower":
  box(Vector3(0,h*.09,0),Vector3(w,h*.18,d),"ivory")
  cylinder(Vector3(0,h*.52,0),minf(w,d)*.44,h*.96,color,16)
 elif style=="school_13":
  school_13_ground_floor(w,d,h,floor_h)
 else: box(Vector3(0,h*.5,0),Vector3(w,h,d),color)
 if style=="office_steps":
  var upper=h*.24
  box(Vector3(0,h+upper*.5,0),Vector3(w*.71,upper,d*.72),color)
  box(Vector3(0,h+upper+.4,0),Vector3(w*.75,.8,d*.76),"trim")
  if style=="office_steps":
   box(Vector3(0,h+upper+4,0),Vector3(w*.45,7,d*.45),"ivory")
   cylinder(Vector3(0,h+upper+12,0),.18,12,"metal",8)
  else:
   for x in [-w*.29,0,w*.29]: box(Vector3(x,h+upper*.5,d*.367),Vector3(.25,upper,.25),"trim")
 if style=="tower":
  var radius=minf(w,d)*.44
  cylinder(Vector3(0,h+.3,0),radius+1,.65,"trim",16)
  cylinder(Vector3(0,h+3,0),radius*.74,5,"glass",16)
  cylinder(Vector3(0,h+5.7,0),radius*.82,.55,"metal",16)
  for f in range(2,levels):
   for j in range(16):
    var a=(j+.5)*TAU/16
    var pos=Vector3(cos(a)*radius*.984,(f+.5)*floor_h,sin(a)*radius*.984)
    box(pos,Vector3(radius*.30,floor_h*.64,.13),"glass_warm" if (j+f)%7==0 else "glass",PI*.5-a)
   if f%3==0: cylinder(Vector3(0,f*floor_h,0),radius+.12,.18,"metal",16)
 elif style in ["townhouse","villa","terrace","warehouse"]:
  gable(Vector3(0,h+1.3,0),Vector3(w+1.4,3,d+1.4),"terracotta")
  box(Vector3(w*.24,h+2,0),Vector3(1.3,4,1.5),"brick")
 elif style=="courtyard":
  box(Vector3(0,h+.45,0),Vector3(w+1,.7,d+1),"terracotta")
  for x in [-w*.3,w*.3]:
   box(Vector3(x,h+1.2,0),Vector3(3,1.5,d*.65),"cream")
  sphere(Vector3(0,h+.4,0),Vector3(w*.35,.4,d*.4),"foliage_light")
 elif style in ["deco","hotel"]:
  box(Vector3(0,h+.6,0),Vector3(w*.76,1.2,d*.8),"trim")
  box(Vector3(0,h+1.65,0),Vector3(w*.5,.9,d*.55),color)
  for x in [-w*.32,0,w*.32]:
   box(Vector3(x,h*.56,d*.5+.28),Vector3(.62,h*.95,.72),"trim")
  for f in [1,2]: box(Vector3(0,h-.7*f,d*.5+.37),Vector3(w+.7,.21,.82),"trim")
 else:
  box(Vector3(0,h+.18,0),Vector3(w+1,.38,d+1),"trim")
  for x in [-w*.5,w*.5]: box(Vector3(x,h+.7,0),Vector3(.25,1.1,d),color)
  for z in [-d*.5,d*.5]: box(Vector3(0,h+.7,z),Vector3(w,1.1,.25),color)
  box(Vector3(w*.22,h+.65,-d*.22),Vector3(w*.25,1,d*.25),"roof")
 # Facades: different window rhythms, relief frames, sills and balconies.
 for side in range(0 if style=="tower" else 4):
  var span=w if side%2==0 else d
  var columns=maxi(2,int(span/(3.4 if style in ["tower","office","office_steps"] else 4.6)))
  var gap=span/(columns+.5)
  var r=side*PI*.5
  var dist=d*.5 if side%2==0 else w*.5
  for floor_i in range(levels):
   if style=="warehouse" and floor_i<levels-1: continue
   var y=(floor_i+.55)*floor_h
   for col in range(columns):
    var x=(col-(columns-1)*.5)*gap
    var local=Vector3(x,y,dist+.035).rotated(Vector3.UP,r)
    var ww=gap*(.68 if style in ["tower","office","office_steps"] else .50)
    var wh=floor_h*(.71 if style in ["tower","office","office_steps"] else .53)
    if style=="school_13" and floor_i==0 and side in [0,2]:
     var door_x=Places.SCHOOL_13_DOOR_X if side==0 else Places.SCHOOL_13_CANTEEN.x-Places.SCHOOL_13_SITE.x
     if absf(local.x-door_x)<ww*.5+1.75: continue
    var glass=["glass","glass_blue","glass_warm"][posmod(seed_value+floor_i*3+col*7,3)]
    box(local,Vector3(ww,wh,.10),glass,r)
    if style not in ["tower","office","office_steps"]:
     box(local+Vector3(0,-wh*.5-.12,0),Vector3(ww+.45,.18,.32),"trim",r)
     if floor_i>0 and (col+seed_value)%3==0 and style in ["apartment","deco","hotel","terrace","courtyard"]:
      var bp=Vector3(x,y-wh*.5-.22,dist+.72).rotated(Vector3.UP,r)
      box(bp,Vector3(ww+1,.2,1.5),"stone",r)
      box(bp+Vector3(0,.68,0)+Vector3(0,0,.65).rotated(Vector3.UP,r),Vector3(ww+1,.11,.10),"metal",r)
      for k in [-1,0,1]:
       box(bp+Vector3(k*ww*.4,.36,.65).rotated(Vector3.UP,r),Vector3(.08,.65,.08),"metal",r)
    elif col==0:
     box(Vector3(0,y+wh*.5+.15,dist+.07).rotated(Vector3.UP,r),Vector3(span,.18,.16),"metal",r)
 # A distinct ground floor with visible entrances and frontage.
 if style!="school_13":
  box(Vector3(0,1.4,d*.5+.08),Vector3(2.2,2.8,.18),"dark")
  box(Vector3(0,1.35,d*.5+.20),Vector3(.08,2.5,.10),"metal")
 if style=="villa":
  var px=w*.2 if seed_value%2==0 else -w*.2
  box(Vector3(px,2.8,d*.5+1.5),Vector3(w*.5,.22,3.2),"trim")
  for x in [-w*.22,w*.22]: cylinder(Vector3(px+x,1.35,d*.5+2.8),.12,2.7,"white",8)
 if style=="warehouse":
  box(Vector3(0,3.1,d*.5+.15),Vector3(w*.55,5.8,.18),"roof")
  for y in range(1,6): box(Vector3(0,y,d*.5+.26),Vector3(w*.55,.08,.12),"metal")
 if style in ["deco","hotel","apartment","shop","townhouse","terrace"]:
  var awning="teal" if seed_value%2==0 else "coral"
  box(Vector3(0,3.2,d*.5+.9),Vector3(w*.86,.22,2.0),awning)
  for x in [-w*.29,w*.29]: box(Vector3(x,1.55,d*.5+.12),Vector3(w*.22,2.45,.15),"glass")
  if style=="shop": sign_text("BAKERY",Vector3(0,4.1,d*.5+.3),w*.65)
 if style=="hotel":
  box(Vector3(0,h-3,d*.5+.4),Vector3(w*.88,2.2,.6),"teal")
  sign_text("PALM HOTEL" if seed_value%2 else "SEA BREEZE",Vector3(0,h-3,d*.5+.75),w*.8,Color("83f0d9"))
  for x in [-w*.46,w*.46]: box(Vector3(x,h*.6,d*.5+.25),Vector3(.18,h*.7,.25),"neon")
 if style in ["bank","library"]:
  box(Vector3(0,.35,d*.5+2.4),Vector3(w*.85,.7,5),"stone")
  for j in range(6): cylinder(Vector3((j-2.5)*w*.13,4.8,d*.5+1.5),.42,8.7,"trim")
  box(Vector3(0,9.2,d*.5+1.7),Vector3(w*.89,1.2,3.8),"teal")
  var label="Halal Bank" if style=="bank" else "LIBRARY"
  sign_text(label,Vector3(0,9.25,d*.5+3.65),w*.68)
  if style=="bank":
   box(Vector3(0,h+.8,0),Vector3(w*.64,1.5,d*.65),"trim")
   sign_text("Halal Bank",Vector3(0,h+1,d*.34+.04),w*.45)
 if style=="school_13":
  school_13_front(w,d,h)
 elif style in ["school_13_left","school_13_right"]:
  school_13_annex(w if style=="school_13_right" else d,style=="school_13_left")

func school_13_ground_floor(w: float,d: float,h: float,level_height: float):
 var wall_thickness=.42
 var front=(d-wall_thickness)*.5
 var canteen_x=Places.SCHOOL_13_CANTEEN.x-Places.SCHOOL_13_SITE.x
 school_13_portal_wall(front,w,level_height,Places.SCHOOL_13_DOOR_X,3.10)
 school_13_portal_wall(-front,w,level_height,canteen_x,2.90)
 for side in [-1.0,1.0]:
  solid_box(Vector3(side*(w-wall_thickness)*.5,level_height*.5,0),
   Vector3(wall_thickness,level_height,d-wall_thickness*2),"cream")
 solid_box(Vector3(0,.073,0),Vector3(w,.146,d),"tile")
 solid_box(Vector3(0,(h+level_height)*.5,0),Vector3(w,h-level_height,d),"cream")
 box(Vector3(canteen_x,3.13,-front+.36),Vector3(4.2,.34,.11),"teal")
 sign_text("СТОЛОВАЯ",Vector3(canteen_x,3.13,-front+.424),3.65)
 for x in [-11.4,-3.75,4.05,11.65]:
  interior_light(Vector3(x,level_height-.10,.2),1.72,8.6,Color("fff0d4"))
 for x in [-11.8,-8.8,-5.8]:
  bench(Vector3(x,.146,-3.82),0)
 box(Vector3(6.5,1.94,front-.27),Vector3(3.3,1.27,.13),"wood")
 box(Vector3(6.5,1.94,front-.349),Vector3(3.08,1.10,.045),"teal")

func school_13_portal_wall(z: float,w: float,h: float,door_x: float,door_w: float):
 var left_edge=door_x-door_w*.5
 var right_edge=door_x+door_w*.5
 var left_span=left_edge+w*.5
 var right_span=w*.5-right_edge
 var opening_height=2.87
 solid_box(Vector3(-w*.5+left_span*.5,h*.5,z),Vector3(left_span,h,.42),"cream")
 solid_box(Vector3(right_edge+right_span*.5,h*.5,z),Vector3(right_span,h,.42),"cream")
 solid_box(Vector3(door_x,(h+opening_height)*.5,z),Vector3(door_w,h-opening_height,.42),"cream")

func school_13_front(w: float,d: float,h: float):
 var front=d*.5
 for line in [h/3.0,h*2.0/3.0]:
  box(Vector3(0,line,front+.11),Vector3(w+.26,.13,.24),"trim")
 box(Vector3(0,3.58,front+.93),Vector3(14.2,1.26,1.85),"teal")
 sign_text(Places.SCHOOL_13_NAME.to_upper(),Vector3(0,3.59,front+1.872),12.8,Color("ffe8be"))
 var door_x=Places.SCHOOL_13_DOOR_X
 for side in [-1.0,1.0]:
  box(Vector3(door_x+side*1.68,1.48,front+.11),Vector3(.24,2.96,.26),"trim")
 box(Vector3(door_x,3.14,front+.62),Vector3(4.72,.41,1.46),"teal")
 sign_text("ВХОД",Vector3(door_x,3.16,front+1.369),2.24,Color("ffe8be"))
 var plaque=Vector3(door_x-3.75,2.21,front+.14)
 box(plaque,Vector3(4.42,.58,.16),"teal")
 sign_text("ГЛАВНЫЙ КОРПУС",plaque+Vector3(0,0,.092),3.7)

func school_13_annex(depth: float,left: bool):
 var front=depth*.5
 var angle=0.0 if left else -PI*.5
 var trim="teal" if left else "blue"
 box(Vector3(0,3.12,front+.57).rotated(Vector3.UP,angle),Vector3(6.3,.67,1.15),trim,angle)
 box(Vector3(0,1.36,front+.22).rotated(Vector3.UP,angle),Vector3(1.93,2.53,.18),"glass",angle)
 box(Vector3(0,1.36,front+.33).rotated(Vector3.UP,angle),Vector3(.10,2.55,.06),"metal",angle)
 sign_text("КОРПУС 2" if left else "КОРПУС 3",Vector3(0,3.13,front+1.16).rotated(Vector3.UP,angle),4.0,Color("f3e8ce"),angle)

func school_13_campus():
 var campus=Places.SCHOOL_13_CAMPUS
 var gate=Places.SCHOOL_13_GATE-campus
 var street_walk=Places.SCHOOL_13_ROAD_Z-Roads.sidewalk(Places.SCHOOL_13_ROAD_Z)-campus.z
 var half_width=Places.SCHOOL_13_FENCE_HALF_WIDTH
 var back=Places.SCHOOL_13_FENCE_BACK
 var main_size=Places.SCHOOL_13_MAIN_SIZE
 origin=campus
 box(Vector3(0,.02,(gate.z+back)*.5),Vector3(half_width*2,.04,gate.z-back),"grass")
 var drive_start=gate.z-5.2
 solid_box(Vector3(gate.x,.065,(drive_start+street_walk)*.5),Vector3(5.46,.13,street_walk-drive_start),"paving")
 solid_box(Vector3(-6.1,.069,22.8),Vector3(39.4,.138,3.4),"paving")
 solid_box(Vector3(5.25,.064,4.65),Vector3(2.7,.128,38.0),"paving")
 solid_box(Vector3(-6.5,.066,1.85),Vector3(25.2,.132,2.25),"paving")
 solid_box(Vector3(-.95,.071,-13.9),Vector3(30.0,.142,2.1),"paving")
 solid_box(Vector3(12.9,.068,3.0),Vector3(15.33,.136,2.2),"paving")
 solid_box(Vector3(-23.6,.069,6.2),Vector3(2.1,.138,9.4),"paving")
 school_13_garden(Vector3(10.4,0,-7.65))
 school_13_garden(Vector3(10.4,0,8.05))
 school_13_volleyball(Places.SCHOOL_13_VOLLEYBALL-campus)
 bench(Vector3(-17.8,.139,22.2),PI)
 bench(Vector3(-4.7,.139,22.45),PI)
 bench(Vector3(-14.0,.04,-5.4),-PI*.5)
 for corner in [Vector3(-24,0,25),Vector3(-26,0,4.5),Vector3(24.7,0,20.4)]:
  tree(corner,int(corner.x))
 for point in [Vector3(-23,.13,21.8),Vector3(4,.13,21.7),Vector3(3.4,.13,-12.9),Vector3(-12,.13,-12.9)]:
  lamp(point,PI*.5)
 for side in [-1.0,1.0]:
  var edge=side*half_width
  var post=gate.x+side*3.21
  school_fence(Vector3(edge,0,back),Vector3(edge,0,gate.z))
  school_fence(Vector3(post,0,gate.z),Vector3(edge,0,gate.z))
  for point in [Vector3(edge,0,back),Vector3(edge,0,gate.z),Vector3(post,0,gate.z)]:
   solid_box(point+Vector3.UP*.95,Vector3(.52,1.90,.52),"stone")
   box(point+Vector3.UP*1.92,Vector3(.66,.14,.66),"trim")
 school_fence(Vector3(-half_width,0,back),Vector3(half_width,0,back))
 place_building(Places.SCHOOL_13_SITE,main_size.x,main_size.z,main_size.y,"school_13",1401,0)
 place_building(Places.SCHOOL_13_LEFT,8.6,26.6,7.35,"school_13_left",1402,0)
 place_building(Places.SCHOOL_13_RIGHT,8.1,30.0,10.85,"school_13_right",1403,0)
 place_building(Places.SCHOOL_13_GYM,21.6,10.7,5.7,"school_13_gym",1404,0)
 place_building(Places.SCHOOL_13_CANTEEN,12.2,Places.SCHOOL_13_CANTEEN_DEPTH,4.25,"school_13_canteen",1405,0)

func school_13_garden(center: Vector3):
 var bed=center+Vector3.UP*.085
 solid_box(bed,Vector3(6.7,.17,8.15),"grass")
 for side in [-1,1]:
  box(bed+Vector3(side*3.29,.044,0),Vector3(.14,.15,8.15),"stone")
  box(bed+Vector3(0,.044,side*4.01),Vector3(6.7,.15,.14),"stone")
 for offset in [Vector3(-.93,.17,-2.38),Vector3(1.41,.17,.25),Vector3(-.60,.17,2.32)]:
  school_pine(center+offset,.83+absf(offset.x)*.11)
 bench(center+Vector3(-2.58,.17,.08),-PI*.5)

func school_13_volleyball(center: Vector3):
 solid_box(center+Vector3.UP*.072,Vector3(14.8,.144,8.1),"teal")
 box(center+Vector3.UP*.150,Vector3(13.4,.012,6.7),"rug_rust")
 for side in [-1.0,1.0]:
  box(center+Vector3(0,.16,side*3.32),Vector3(13.4,.015,.058),"trim")
  box(center+Vector3(side*6.68,.16,0),Vector3(.058,.015,6.7),"trim")
  box(center+Vector3(side*2.24,.16,0),Vector3(.058,.015,6.7),"trim")
  var post=center+Vector3(0,1.30,side*3.77)
  cylinder(post,.053,2.30,"dark",8)
  solid(post,Vector3(.14,2.30,.14))
 box(center+Vector3.UP*2.42,Vector3(.047,.07,7.54),"trim")
 for row in range(8):
  box(center+Vector3.UP*(1.44+row*.14),Vector3(.016,.016,7.50),"dark")
 for column in range(48):
  box(center+Vector3(0,1.93,(column-23.5)*.157),Vector3(.016,.98,.016),"dark")
 solid(center+Vector3.UP*1.93,Vector3(.04,.98,7.52))

func school_13_canteen(w: float,d: float,h: float):
 var front=d*.5
 open_room(Vector3.ZERO,w,d,h,2.9,2.8,"cream")
 solid_box(Vector3(0,.073,0),Vector3(w,.146,d),"tile")
 solid_box(Vector3(0,h+.07,0),Vector3(w+.34,.31,d+.34),"roof")
 solid_box(Vector3(0,.62,-1.85),Vector3(6.2,1.02,.77),"wood")
 for side in [-1.0,1.0]:
  var x=side*3.83
  box(Vector3(x,1.92,-front-.07),Vector3(2.47,1.48,.17),"glass")
  solid_box(Vector3(x,.33,.62),Vector3(.45,.38,.45),"dark")
  solid_box(Vector3(x,.84,.62),Vector3(1.57,.12,1.18),"wood")
  interior_light(Vector3(x,h-.27,.22),1.44,7.0,Color("ffe8c3"))

func school_pine(p: Vector3,scale: float):
 cylinder(p+Vector3.UP*.66*scale,.125*scale,1.32*scale,"wood",8)
 solid(p+Vector3.UP*.66*scale,Vector3(.30,1.32,.30)*scale)
 for tier in range(3):
  var radius=(1.20-tier*.245)*scale
  cone(p+Vector3.UP*(1.40+tier*.82)*scale,radius,(2.04-tier*.26)*scale,"foliage" if tier<2 else "foliage_light",12)

func school_13_gym(w: float,d: float,h: float):
 var front=d*.5
 open_room(Vector3.ZERO,w,d,h,3.3,3.1,"ivory")
 solid_box(Vector3(0,.09,0),Vector3(w,.18,d),"wood")
 solid_box(Vector3(0,.067,front+.72),Vector3(3.7,.134,1.55),"paving")
 solid_box(Vector3(0,h-.15,0),Vector3(w+.16,.33,d+.16),"roof")
 gable(Vector3(0,h+.53,0),Vector3(d+.52,1.20,w+.56),"teal",PI*.5)
 box(Vector3(0,3.65,front+.13),Vector3(10.1,.78,.27),"teal")
 sign_text("ЗАЛ МИНИ-ФУТБОЛА",Vector3(0,3.65,front+.28),8.9)
 for side in [-1.0,1.0]:
  box(Vector3(0,.19,side*4.13),Vector3(18.8,.017,.075),"trim")
  box(Vector3(side*9.39,.19,0),Vector3(.075,.017,8.28),"trim")
  box(Vector3(side*7.22,.19,0),Vector3(.075,.017,4.38),"trim")
  for z in [-2.16,2.16]:
   box(Vector3(side*8.30,.19,z),Vector3(2.17,.017,.075),"trim")
  futsal_goal(side)
  for x in [-6.5,-3.25,3.25,6.5]:
   box(Vector3(x,4.28,side*(front+.066)),Vector3(2.45,.91,.15),"glass_blue")
 box(Vector3(0,.19,0),Vector3(.075,.017,8.28),"trim")
 for segment in range(20):
  var a=Vector3(cos(TAU*segment/20.0),0,sin(TAU*segment/20.0))*1.32
  var b=Vector3(cos(TAU*(segment+1)/20.0),0,sin(TAU*(segment+1)/20.0))*1.32
  var line=b-a
  box((a+b)*.5+Vector3.UP*.19,Vector3(line.length()+.035,.017,.066),"trim",atan2(-line.z,line.x))
 for x in [-5.5,0,5.5]:
  interior_light(Vector3(x,5.26,0),2.08,8.8,Color("fff2d7"))

func futsal_goal(side: float):
 var front=side*9.42
 var rear=side*10.17
 for z in [-1.27,1.27]:
  box(Vector3(front,1.02,z),Vector3(.089,1.68,.09),"trim")
  beam(Vector3(front,1.85,z),Vector3(rear,1.40,z),.045,.048,"metal")
  box(Vector3((front+rear)*.5,.21,z),Vector3(.75,.057,.059),"metal")
 box(Vector3(front,1.85,0),Vector3(.092,.086,2.61),"trim")
 for n in range(6):
  box(Vector3(rear,.26+n*.226,0),Vector3(.016,.023,2.55),"metal")
 for n in range(12):
  box(Vector3(rear,.79,(n-5.5)*.226),Vector3(.016,1.14,.017),"metal")

func school_fence(start: Vector3,finish: Vector3):
 var edge=finish-start
 var length=edge.length()
 var middle=(start+finish)*.5
 var facing=atan2(-edge.z,edge.x)
 solid(middle+Vector3.UP*.91,Vector3(length,1.82,.20),facing)
 box(middle+Vector3.UP*.18,Vector3(length,.36,.26),"stone",facing)
 for rail in [.57,1.57]:
  box(middle+Vector3.UP*rail,Vector3(length,.07,.085),"roof",facing)
 var pickets=ceili(length/.42)
 for index in range(pickets):
  var point=start.lerp(finish,(index+.5)/pickets)
  box(point+Vector3.UP*1.035,Vector3(.045,1.37,.045),"dark")
 var panels=ceili(length/2.55)
 for index in range(1,panels):
  var point=start.lerp(finish,float(index)/panels)
  box(point+Vector3.UP*.91,Vector3(.12,1.82,.12),"dark")

func arts_park():
 var center=Places.ARTS_PARK
 box(center+Vector3.UP*.024,Vector3(65,.048,62),"grass")
 box(center+Vector3(0,.064,10.94),Vector3(5.0,.112,43.5),"paving")
 box(center+Vector3.UP*.065,Vector3(68.8,.114,4.6),"paving")
 cylinder(center+Vector3.UP*.077,8.9,.128,"stone",32)
 cylinder(center+Vector3.UP*.114,8.32,.061,"paving",32)
 cylinder(center+Vector3.UP*.17,1.42,.26,"ivory",20)
 cylinder(center+Vector3.UP*.38,1.16,.23,"stone",20)
 solid(center+Vector3.UP*.248,Vector3(2.44,.496,2.44))
 var pole_height=97.4
 cylinder(center+Vector3.UP*17.5,.42,34.0,"trim",12)
 cylinder(center+Vector3.UP*50.5,.32,32.0,"trim",12)
 cylinder(center+Vector3.UP*((66.5+pole_height)*.5),.22,pole_height-66.5,"trim",12)
 cylinder(center+Vector3.UP*1.04,.56,1.12,"metal",12)
 sphere(center+Vector3.UP*pole_height,Vector3(.74,.74,.74),"rug_gold")
 solid(center+Vector3.UP*(pole_height*.5),Vector3(.85,pole_height,.85))
 add_child(UzbekistanFlag.make_cloth(center+Vector3.UP*(pole_height-.85)))
 for side in [-1.0,1.0]:
  var x=side*19.0
  box(center+Vector3(x,.057,-.8),Vector3(3.3,.105,57.0),"paving")
  box(center+Vector3(side*22,.058,-28.7),Vector3(22,.106,3.6),"paving")
  box(center+Vector3(side*28.0,.058,19.8),Vector3(3.0,.106,35.4),"paving")
  box(center+Vector3(side*15.0,.059,21.0),Vector3(28,.108,3.2),"paving")
  var basin=center+Vector3(x,0,11.4)
  cylinder(basin+Vector3.UP*.095,6.48,.17,"stone",28)
  cylinder(basin+Vector3.UP*.245,3.74,.455,"ivory",24)
  cylinder(basin+Vector3.UP*.479,3.31,.024,"water",24)
  solid(basin+Vector3.UP*.218,Vector3(5.16,.436,5.16))
  cylinder(basin+Vector3.UP*.71,.42,.61,"trim",12)
  sphere(basin+Vector3.UP*1.12,Vector3(.39,.43,.39),"water")
  for offset in [-4.5,4.5]:
   bench(basin+Vector3(side*4.2,.18,offset),side*PI*.5)
  for z in [-19.5,8.0,26.5]:
   tree(center+Vector3(side*25.2,0,z),int(side*34+z))
  for z in [-23.5,-12.0,17.4,26.2]:
   lamp(center+Vector3(side*(22.7 if z<0 else 5.5),.06,z),side*PI*.5)
  for z in [-8.2,15.8]:
   var bed=center+Vector3(side*11.95,0,z)
   box(bed+Vector3.UP*.089,Vector3(6.45,.17,4.2),"brick",.16*side)
   box(bed+Vector3.UP*.182,Vector3(6.12,.038,3.87),"foliage",.16*side)
   for i in range(5):
    box(bed+Vector3((i-2)*1.10,.26,side*.33*cos(i)),Vector3(.83,.15,1.20),"flower",.16*side)
 place_building(Places.ARTS_PALACE,25.6,14.2,8.15,"arts_palace",1601,0)

func arts_palace(w: float,d: float,h: float):
 var front=d*.5
 open_room(Vector3(0,.13,0),w,d,h,4.8,3.7,"ivory")
 solid_box(Vector3(0,.075,.3),Vector3(w+.35,.15,d+1.0),"tile")
 solid_box(Vector3(0,.043,front+1.85),Vector3(w+.35,.086,4.0),"stone")
 solid_box(Vector3(0,8.14,0),Vector3(w+.58,.32,d+.63),"ivory")
 solid_box(Vector3(0,8.68,-.5),Vector3(13.4,.84,d-2.1),"roof")
 box(Vector3(0,9.22,-.5),Vector3(13.89,.29,d-1.77),"trim")
 box(Vector3(0,7.55,front+1.30),Vector3(w+.8,.6,3.88),"trim")
 box(Vector3(0,6.1,front+.26),Vector3(w-.48,.22,.60),"sand")
 box(Vector3(0,7.42,front+3.31),Vector3(12.6,1.04,.20),"teal")
 sign_text("ДВОРЕЦ ИСКУССТВ",Vector3(0,7.42,front+3.425),10.2,Color("ffebbf"))
 for side in [-1.0,1.0]:
  for offset in [3.56,7.52,11.38]:
   var foot=Vector3(side*offset,0,front+2.25)
   cylinder(foot+Vector3.UP*3.82,.32,7.2,"ivory",12)
   solid(foot+Vector3.UP*3.73,Vector3(.65,7.4,.65))
   for y in [.36,7.12]:
    box(foot+Vector3.UP*y,Vector3(.88,.27,.88),"sand")
  for offset in [5.75,9.48]:
   var window=Vector3(side*offset,2.64,front+.025)
   box(window,Vector3(1.78,3.14,.16),"sand")
   box(window+Vector3(0,.04,.085),Vector3(1.48,2.84,.06),"glass")
   var arch=Basis(Vector3.RIGHT,PI*.5)
   add_shape("cyl_16",window+Vector3(0,1.42,.046),Vector3(1.78,.12,1.78),"sand",0,arch)
   add_shape("cyl_16",window+Vector3(0,1.42,.12),Vector3(1.48,.055,1.48),"glass",0,arch)
   box(window+Vector3(0,.04,.141),Vector3(.065,2.85,.047),"trim")
  for z in [-4.7,-1.0,2.82]:
   var wall=Vector3(side*(w*.5-.46),2.24,z)
   box(wall,Vector3(.22,1.74,2.34),"wood")
   box(wall-Vector3(side*.135,0,0),Vector3(.09,1.48,2.06),"teal" if z<0 else "brick")
   box(wall-Vector3(side*.191,.19,-.17),Vector3(.025,.81,1.24),"rug_gold")
   interior_light(Vector3(side*6.0,6.84,z),2.1,12.1,Color("ffebc9"))
  for z in [-4.2,1.9]:
   bench(Vector3(side*4.6,.15,z),-side*PI*.5)
 var platform=Vector3(0,.235,-5.7)
 solid_box(platform,Vector3(9.2,.17,2.0),"wood")
 box(Vector3(0,2.28,-d*.5+.49),Vector3(8.4,3.2,.10),"red")
 for offset in range(-4,5):
  box(Vector3(offset*.87,2.28,-d*.5+.54),Vector3(.28,3.2,.11),"rug_rust")

func market(p):
 box(p+Vector3(0,.14,0),Vector3(64,.28,61),"stone")
 for row in [-1,1]:
  for col in range(5):
   var q=p+Vector3(-24+col*12,0,row*15)
   box(q+Vector3(0,1,0),Vector3(7,1.6,3),"wood")
   solid(q+Vector3(0,1,0),Vector3(7,2,3))
   for x in [-3.5,3.5]: box(q+Vector3(x,2,0),Vector3(.15,4,.15),"metal")
   gable(q+Vector3(0,4.0,0),Vector3(8,1.6,6),"yellow" if col%2==0 else "teal")
   for n in range(5):
    box(q+Vector3(-2.5+n*1.2,1.9,0),Vector3(1,.35,2),"wood")
    sphere(q+Vector3(-2.5+n*1.2,2.2,0),Vector3(.8,.55,1.7),"red" if n%2==0 else "foliage_light")
 for x in [-29,29]: tree(p+Vector3(x,0,0),int(x))
 place_building(p+Vector3(0,0,-25),37,8,8,"shop",777,0)

func harbor_block(p,ix):
 for z in [-24,24]:
  place_building(p+Vector3(0,0,z),45,18,9 if ix==2 else 12,"warehouse",int(p.x+z+900),0 if z>0 else PI)
  for x in [-24,24]:
   box(p+Vector3(x,1.4,z),Vector3(4,2.8,10),"blue" if z>0 else "coral")
   solid(p+Vector3(x,1.4,z),Vector3(4,2.8,10))

func canal():
 box(Vector3(140,.07,176),Vector3(282,.12,16),"water")
 box(Vector3(247,.09,171),Vector3(72,.12,66),"water")
 for s in [-1,1]: box(Vector3(140,.36,176+s*9),Vector3(280,.7,1.6),"stone")
 for x in [36,120,176]:
  box(Vector3(x,.48,176),Vector3(Roads.WIDTH,.65,22),"asphalt")
  solid(Vector3(x,.48,176),Vector3(Roads.WIDTH,.65,22))
  for end in [-1,1]:
   bridge_ramp(x,Roads.WIDTH,176+end*19.1,176+end*10.95,.052,.805,"asphalt")
  for z in [168.0,176.0,184.0]:
   box(Vector3(x,.812,z),Vector3(.18,.013,4.0),"lane")
  for side in [-1,1]:
   var walk_x=x+side*(Roads.WIDTH+Roads.SIDEWALK_WIDTH)*.5
   solid_box(Vector3(walk_x,.45,176),Vector3(2.8,.6,24),"paving")
   for end in [-1,1]:
    bridge_ramp(walk_x,2.8,176+end*19.1,176+end*11.95,.294,.75,"paving")
   for z in range(165,189,3): box(Vector3(walk_x+side*.88,1.2,z),Vector3(.18,1.4,.18),"trim")
   box(Vector3(walk_x+side*.88,1.9,176),Vector3(.18,.15,24),"metal")
 box(Vector3(241,.45,156),Vector3(48,.7,4),"wood"); solid(Vector3(241,.45,156),Vector3(48,.7,4))
 for i in range(5):
  var q=Vector3(229+i*9,.4,145)
  box(q,Vector3(2,.7,21),"wood")
  solid(q,Vector3(2,.7,21))
  boat(q+Vector3(4,0,4),i)

func bridge_ramp(x: float,width: float,street_z: float,deck_z: float,street_y: float,deck_y: float,finish: String):
 var run=deck_z-street_z
 var rise=deck_y-street_y
 var tilt=-atan(rise/run)
 var slope=Basis(Vector3.RIGHT,tilt)
 var thickness=.18
 var center=Vector3(x,(street_y+deck_y)*.5,(street_z+deck_z)*.5)-slope.y*thickness*.5
 var dimensions=Vector3(width,thickness,Vector2(run,rise).length())
 add_shape("box",center,dimensions,finish,0.0,slope)
 var body: StaticBody3D=solid(center,dimensions)
 body.rotation.x=tilt

func boat(p,i):
 sphere(p+Vector3(0,.3,0),Vector3(3.3,1.6,7.4),"white")
 box(p+Vector3(0,.9,0),Vector3(2.4,.18,5.2),"wood")
 box(p+Vector3(0,1.25,-1),Vector3(1.8,.9,2),"cream")
 cylinder(p+Vector3(0,4.5,0),.07,8,"metal",8)
 if i%2==0:
  beam(p+Vector3(0,2,0),p+Vector3(0,7.5,0),.06,.06,"white")
  # Thin triangular sail, original simple mesh.
  gable(p+Vector3(.1,4.7,1.3),Vector3(.08,5.3,3.2),"white",PI*.5)

func lighthouse(p):
 cylinder(p+Vector3(0,.4,0),7,.8,"stone",20)
 cylinder(p+Vector3(0,6,0),2.7,12,"ivory",16)
 cylinder(p+Vector3(0,9,0),2.75,1.1,"coral",16)
 cylinder(p+Vector3(0,12.2,0),3.5,.4,"trim",16)
 cylinder(p+Vector3(0,13.8,0),2.1,2.8,"glass",12)
 cone(p+Vector3(0,15.8,0),3.1,1.7,"roof",12)

func bin_prop(p):
 cylinder(p+Vector3(0,.55,0),.38,1.1,"teal",10)
 cylinder(p+Vector3(0,1.13,0),.42,.15,"dark",10)
 solid(p+Vector3(0,.6,0),Vector3(.8,1.2,.8))

func traffic_light(p,rot):
 cylinder(p+Vector3(0,2.5,0),.09,5,"dark",8)
 box(p+Vector3(0,4.9,0),Vector3(.55,1.5,.38),"dark",rot)
 for i in range(3):
  sphere(p+Vector3(0,5.35-i*.43,.23).rotated(Vector3.UP,rot),Vector3(.29,.29,.14),"signal_green" if i==2 else "dark")
 solid(p+Vector3(0,2.5,0),Vector3(.25,5,.25))

func horizon_parking(center: Vector3):
 solid_box(center+Vector3(0,.069,0),Vector3(34.4,.138,29.8),"asphalt")
 solid_box(center+Vector3(0,.064,-17.8),Vector3(6.45,.128,6.1),"asphalt")
 solid_box(Vector3(-8.48,.074,-205.8),Vector3(2.45,.148,31.4),"paving")
 solid_box(Vector3(-14.87,.074,-190.84),Vector3(14.65,.148,2.1),"paving")
 for row in [-1.0,1.0]:
  var z=row*8.8
  for side in [-1.0,1.0]:
   for index in range(5):
    var x=side*(2.8+2.8*index)
    box(center+Vector3(x,.146,z),Vector3(.092,.015,5.38),"lane")
   box(center+Vector3(side*8.4,.146,z+row*2.68),Vector3(11.2,.015,.10),"lane")
 for x in [-12.5,-5.2,5.2,12.5]:
  box(center+Vector3(x,.151,13.8),Vector3(2.45,.028,.4),"stone")
 for offset in [Vector3(-15.8,.13,-12.5),Vector3(15.8,.13,-12.5),Vector3(15.8,.13,12.5)]:
  lamp(center+offset,PI*.5 if offset.x<0 else -PI*.5)
 for car in [[-12.6,-8.8,"sedan"],[-7.0,-8.8,"sedan"],[7.0,-8.8,"sports"],[-9.8,8.8,"muscle"],[12.6,8.8,"pickup"]]:
  var spot=center+Vector3(car[0],.14,car[1])
  parked_cars.append({"model":car[2],"position":[spot.x,spot.y,spot.z],"rotation":0.0 if car[1]<0 else PI})
 var sign=center+Vector3(-5.4,0,-16.1)
 cylinder(sign+Vector3.UP*.93,.065,1.86,"metal",8)
 box(sign+Vector3.UP*1.80,Vector3(1.13,.88,.11),"glass_blue")
 sign_text("P",sign+Vector3(0,1.8,-.068),.58,Color("ffffff"),PI)
 sign_text("P",sign+Vector3(0,1.8,.068),.58,Color("ffffff"))
 for x in [-15.6,15.6]:
  tree(center+Vector3(x,0,17.2),int(x*2))

func parking(p):
 solid_box(p+Vector3(0,.10,7),Vector3(62,.16,43),"asphalt")
 place_building(p+Vector3(0,0,-24),46,12,19,"office",730,0)
 for row in range(2):
  for i in range(6):
   var q=p+Vector3(-25+i*10,.22,-3+row*22)
   for side in [-1,1]: box(q+Vector3(side*2.2,0,0),Vector3(.12,.02,6),"lane")
   parked_cars.append({"model":["sedan","muscle","sports","sedan","pickup","sedan"][i],"position":[q.x,.18,q.z],"rotation":0.0 if row==0 else PI})
 for s in [-1,1]: tree(p+Vector3(s*29,0,28),int(s))

func mosque(p,garden):
 origin=p; yaw=0
 var w=32.0 if garden else 38.0
 var d=25.0 if garden else 30.0
 var h=9.0 if garden else 12.0
 var wall="peach" if garden else "ivory"
 var dome="blue" if garden else "teal"
 var center=Vector3(0,0,-6)
 solid_box(Vector3(0,.2,0),Vector3(64,.4,58),"paving")
 open_room(center,w,d,h,3.6,4.9,wall)
 solid_box(center+Vector3(0,.44,0),Vector3(w,.08,d),"tile")
 solid_box(center+Vector3(0,h+.25,0),Vector3(w+1,.5,d+1),"trim")
 cylinder(Vector3(0,h+1,-6),w*.21,2,"trim",20)
 add_shape("dome",Vector3(0,h+2.1,-6),Vector3(w*.46,9 if garden else 12,d*.60),dome)
 cylinder(Vector3(0,h+8.0,-6),.12,2,"metal",8)
 for k in range(18):
  var a=PI/6+k*TAU*5/6/18; var b=PI/6+(k+1)*TAU*5/6/18
  beam(Vector3(cos(a)*.65,h+9.5+sin(a)*.65,-6),Vector3(cos(b)*.65,h+9.5+sin(b)*.65,-6),.13,.13,"yellow")
 for side in ([-1] if garden else [-1,1]):
  var q=Vector3(side*(w*.5+3),0,-d*.5-3)
  cylinder(q+Vector3(0,h*.9,0),1.25,h*1.8,wall,12)
  cylinder(q+Vector3(0,h*1.6,0),1.9,.5,"trim",12)
  cylinder(q+Vector3(0,h*1.85,0),.9,5,wall,12)
  cone(q+Vector3(0,h*1.85+3.7,0),1.4,3,dome,12)
  solid(q+Vector3(0,h,0),Vector3(3,h*2,3))
 for i in range(7):
  var x=(i-3)*w*.115
  if i!=3:
   box(Vector3(x,3,d*.5-5.95),Vector3(2.2,4,.16),"glass")
   sphere(Vector3(x,5,d*.5-5.95),Vector3(2.2,2.2,.18),"glass")
  if i%2==0: cylinder(Vector3(x,3.5,d*.5-3.5),.25,7,"trim",10)
 var front=d*.5-6
 for side in [-1,1]:
  box(Vector3(side*1.76,1.95,front-.6),Vector3(.16,2.95,1.04),"wood")
  box(Vector3(side*1.83,1.96,front+.015),Vector3(.22,3.08,.19),"trim")
 arch_trim(Vector3(0,3.46,front+.05),1.84,1.52,.21,"trim")
 box(Vector3(0,5.23,front+.005),Vector3(3.0,.43,.12),dome)
 box(Vector3(0,7.3,d*.5-3.5),Vector3(w*.9,.7,5),"trim")
 sign_text("Садовая мечеть" if garden else "Северная мечеть",Vector3(0,8.0,d*.5-.9),18,Color("f0dab4"))
 prayer_hall(center,w,d,h,dome,"rug_rust" if garden else "rug_teal")
 origin=Vector3.ZERO; yaw=0
 buildings.append({"position":[p.x,0,p.z],"width":w+8,"depth":d,"height":h*2.3,"style":"mosque_garden" if garden else "mosque_civic","seed":910 if garden else 911,"rotation":0})
 for x in [-28,28]:
  for z in [-22,0,22]: tree(p+Vector3(x,0,z),int(x+z))
 fountain(p+Vector3(0,0,23))

func arch_trim(p: Vector3, radius: float, rise: float, stroke: float, finish: String):
 var segments=12
 for i in range(segments):
  var a=PI*i/segments
  var b=PI*(i+1)/segments
  var start=p+Vector3(radius*cos(a),rise*sin(a),0)
  var end=p+Vector3(radius*cos(b),rise*sin(b),0)
  beam(start,end,stroke,stroke,finish)

func prayer_hall(center: Vector3, w: float, d: float, h: float, accent: String, rug: String):
 var floor_y=.49
 var back=-d*.5+.49
 box(center+Vector3(0,floor_y,-.7),Vector3(w*.77,.04,d*.72),rug)
 for row in range(8):
  var z=-d*.35+row*d*.086
  box(center+Vector3(0,floor_y+.025,z),Vector3(w*.76,.015,.045),"rug_gold")
  for mark in range(11):
   box(center+Vector3((mark-5)*w*.063,floor_y+.025,z+.36),Vector3(.16,.015,.16),"rug_gold",PI*.25)
 box(center+Vector3(0,2.25,back),Vector3(3.0,3.5,.11),accent)
 sphere(center+Vector3(0,4.0,back),Vector3(3.0,2.95,.11),accent)
 for side in [-1,1]:
  box(center+Vector3(side*1.51,2.25,back+.08),Vector3(.18,3.5,.16),"rug_gold")
  box(center+Vector3(side*w*.15,3.08,back+.02),Vector3(3.5,1.42,.12),accent)
  for mark in range(3):
   var x=side*w*.15+(mark-1)*.96
   beam(center+Vector3(x-.25,3.07,back+.10),center+Vector3(x,3.43,back+.10),.08,.05,"rug_gold")
   beam(center+Vector3(x,3.43,back+.10),center+Vector3(x+.25,3.07,back+.10),.08,.05,"rug_gold")
  var side_x=side*(w*.5-.57)
  box(center+Vector3(side_x,1.25,0),Vector3(.12,.17,d-.9),accent)
  box(center+Vector3(side_x,4.85,0),Vector3(.11,.18,d-.9),accent)
  for z in [-d*.29,0,d*.29]:
   box(center+Vector3(side_x,3.09,z),Vector3(.12,2.0,1.3),"trim")
   box(center+Vector3(side_x-side*.07,3.12,z),Vector3(.07,1.76,1.03),"glass_blue")
   box(center+Vector3(side_x-side*.12,3.12,z),Vector3(.07,1.78,.07),"trim")
  var rack=center+Vector3(side*4.7,.92,d*.5-1.1)
  solid_box(rack,Vector3(2.9,.85,.56),"wood")
  for shelf_y in [-.21,.16]:
   box(rack+Vector3(0,shelf_y,-.3),Vector3(2.88,.08,.33),"trim")
  for x in [-1.4,0,1.4]:
   box(rack+Vector3(x,0,-.31),Vector3(.10,.85,.34),"wood")
 arch_trim(center+Vector3(0,4.0,back+.1),1.51,1.52,.16,"rug_gold")
 for z in [-d*.26,d*.20]:
  var light_y=4.45 if h<10 else 5.65
  cylinder(center+Vector3(0,(h+light_y)*.5,z),.045,h-light_y,"metal",8)
  cylinder(center+Vector3(0,light_y+.06,z),1.05,.16,"rug_gold",16)
  interior_light(center+Vector3(0,light_y-.06,z),1.35,15.2,Color("fff0d1"))

func outskirts():
 for iz in range(4):
  for side in [-1,1]:
   var p=Vector3(-258+side*20,0,[-224,-144,-64,16][iz])
   var home=iz==2 and side==1
   place_building(p,18,20,4.4 if home else 6+iz%3,"hero_home" if home else "villa",1100+iz*9+side,0)
   box(p+Vector3(0,.06,17),Vector3(28,.1,11),"grass")
   for s in [-1,1]:
    if home and s<0: continue # The personal garage uses this side of the yard.
    box(p+Vector3(s*14,.65,17),Vector3(.15,1.3,13),"wood")
   tree(p+Vector3(10,0,17),iz*5)
 mosque(Vector3(-258,0,172),true)
 # Two storeys of an original roadside motel, with exterior gallery and parking.
 var p=Vector3(-258,0,78)
 place_building(p,53,16,7.6,"apartment",1212,PI)
 box(p+Vector3(0,4.0,10),Vector3(55,.25,4),"stone")
 for x in [-23,-12,0,12,23]: box(p+Vector3(x,2,11.4),Vector3(.2,4,.2),"trim")
 box(p+Vector3(0,5,11.8),Vector3(55,.2,.13),"teal")
 sign_text("SUNSET MOTEL",p+Vector3(0,8.8,8.3),22,Color("8eeed9"))
 solid_box(p+Vector3(0,.08,23),Vector3(58,.15,18),"asphalt")
 for i in range(4):
  var q=p+Vector3(-20+i*13,.16,23)
  parked_cars.append({"model":["sedan","pickup","sedan","muscle"][i],"position":[q.x,q.y,q.z],"rotation":PI})
 # Gas station and a neutral roadside convenience shop, without alcohol advertising.
 p=Vector3(-256,0,242)
 solid_box(p+Vector3(0,.13,0),Vector3(65,.25,39),"paving")
 place_building(p+Vector3(-17,0,-7),22,16,5,"grocery",1313,0)
 box(p+Vector3(17,5.3,0),Vector3(25,.65,22),"teal")
 for x in [8,26]:
  for z in [-7,7]:
   box(p+Vector3(x,2.6,z),Vector3(.32,5.2,.32),"white")
   box(p+Vector3(x,1.05,z),Vector3(1.1,2.1,.8),"white")
   box(p+Vector3(x,1.4,z+.42),Vector3(.7,.5,.08),"dark")
   solid(p+Vector3(x,1,z),Vector3(1.1,2,.8))
 sign_text("FUEL",p+Vector3(17,5.3,11.35),12,Color("b9f0dc"))
 parked_cars.append({"model":"pickup","position":[-240,.28,236],"rotation":0})

func highway():
 box(Vector3(-956,.20,289),Vector3(2288,.35,24),"asphalt")
 solid(Vector3(-956,.05,289),Vector3(2288,.45,24))
 box(Vector3(-4050,.20,289),Vector3(3900,.35,24),"asphalt")
 box(Vector3(-4050,.5,289),Vector3(3900,.8,1.2),"concrete")
 var gaps=all_road_x.duplicate(); gaps.sort(); gaps.push_front(-2100.0); gaps.append(188.0)
 for i in range(gaps.size()-1):
  var lo=gaps[i]+13; var hi=gaps[i+1]-13
  if hi>lo: box(Vector3((lo+hi)*.5,.5,289),Vector3(hi-lo,.8,1.2),"concrete")
 for x in range(-1200,180,12):
  for z in [283,295]: box(Vector3(x,.39,z),Vector3(6,.018,.17),"lane")
 for x in all_road_x: box(Vector3(x,.12,278),Vector3(Roads.WIDTH,.2,24),"asphalt")
 for x in [-285,-140,30,170]:
  for s in [-1,1]: box(Vector3(x+s*5,3,254),Vector3(.25,6,.25),"wood")
  box(Vector3(x,6,254),Vector3(12,4,.35),"teal")
  sign_text("FRESH FRUIT" if x<0 else "SUNNY BAY",Vector3(x,6,254.22),11,Color("f0e6b7"))
  solid(Vector3(x,5,254),Vector3(12,5,.4))
 # Distant low hills and trees avoid a cut-out tile against empty space.
 for i in range(9):
  sphere(Vector3(-620-i*70,-50,-700+i*220),Vector3(520+sin(i)*100,130+cos(i)*20,610),"foliage")
 for i in range(40): tree(Vector3(-345-fposmod(i*29,130),0,-450+i*24),i)

func flush():
 for key in batches:
  var parts=key.split("|")
  var mm=MultiMesh.new(); mm.transform_format=MultiMesh.TRANSFORM_3D
  mm.mesh=primitive(parts[0]); mm.instance_count=batches[key].size()
  for i in range(mm.instance_count): mm.set_instance_transform(i,batches[key][i])
  var node=MultiMeshInstance3D.new(); node.name="Batch_"+key.replace("|","_")
  node.multimesh=mm; node.material_override=mat(parts[1]); node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
  add_child(node)
 print("CITY_BUILDINGS=",buildings.size()," BATCHES=",batches.size())
