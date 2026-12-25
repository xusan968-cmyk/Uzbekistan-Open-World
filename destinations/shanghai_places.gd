extends "res://city_builder.gd"

const Geo = preload("res://destinations/shanghai_geography.gd")
const SHOP_WIDTH := 19.0
const SHOP_DEPTH := 16.0

func install() -> void:
	name = "ShanghaiNeighborhoods"
	palette.merge({
		"shop_tea":"448277","shop_grocery":"a16437","shop_bakery":"a35848","shop_pharmacy":"548b7d",
		"shop_market":"5779a0","shop_noodles":"a84435","shop_stone":"d8c4a2","shop_frames":"284751",
		"shop_panel":"f2d6a1","shop_glass":"a8d6d4","park_path":"c4b092","park_grass":"83a16b",
		"park_canopy":"477a4e","park_young":"71a16a","park_bloom":"cc8290","park_water":"549e9f",
		"park_stone":"a3a691","park_red":"9f4738","park_roof":"344c49","park_bamboo":"7b9345",
		"park_lantern":"f1ae63"
	})
	var glass: StandardMaterial3D = mat("shop_glass")
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color.a = .42
	var glow: StandardMaterial3D = mat("park_lantern")
	glow.emission_enabled = true
	glow.emission = glow.albedo_color
	glow.emission_energy_multiplier = .51
	for shop in Geo.SHOPS:
		walkway(shop["at"],shop["access"],5.4)
		build_shop(shop)
	for park in Geo.PARKS:
		walkway(park["at"],park["access"],6.4)
		build_park(park)
	flush()
	batches.clear()

func walkway(from: Vector3,to: Vector3,width: float) -> void:
	var delta := to-from
	var at := (from+to)*.5
	var length := Vector2(delta.x,delta.z).length()
	at.y = .058
	var angle := atan2(delta.x,delta.z)
	var size := Vector3(width,.116,length+.55)
	box(at,size,"park_path",angle)
	solid(at,size,angle)

func build_shop(shop: Dictionary) -> void:
	origin = shop["site"]
	yaw = shop["yaw"]
	var finish: String = shop["finish"]
	var varied: int = shop["style"]
	var height := 4.22 if varied in [0,2,5] else 4.65
	solid_box(Vector3(0,.062,1.05),Vector3(20.4,.124,19.9),"shop_stone")
	solid_box(Vector3(0,height*.5,-7.88),Vector3(SHOP_WIDTH,height,.28),"shop_stone")
	for side in [-1.0,1.0]:
		solid_box(Vector3(side*9.36,height*.5,0),Vector3(.29,height,SHOP_DEPTH),"shop_stone")
		solid_box(Vector3(side*8.93,height*.5,7.88),Vector3(1.18,height,.30),finish)
		solid_box(Vector3(side*1.79,height*.5,7.94),Vector3(.42,height,.32),"shop_frames")
		solid_box(Vector3(side*5.36,.60,7.88),Vector3(6.73,.97,.33),finish)
		solid(Vector3(side*5.36,2.31,7.89),Vector3(6.73,2.50,.11))
		box(Vector3(side*5.36,2.31,7.89),Vector3(6.73,2.50,.077),"shop_glass")
		for divider in [3.80,6.75]:
			box(Vector3(side*divider,2.31,7.98),Vector3(.114,2.55,.13),"shop_frames")
		box(Vector3(side*5.36,2.20,7.98),Vector3(6.74,.10,.13),"shop_frames")
		box(Vector3(side*8.26,1.27,6.77),Vector3(1.52,.21,1.04),"shop_panel")
		solid_box(Vector3(side*8.21,.25,9.81),Vector3(1.87,.49,.87),"park_stone")
		for i in 3:
			sphere(Vector3(side*8.21+(i-1)*.48,.58,9.81),Vector3(.58,.46,.60),"park_young")
	solid_box(Vector3(0,(height+3.50)*.5,7.90),Vector3(17.6,height-3.50,.34),finish)
	solid_box(Vector3(0,height,0),Vector3(19.80,.38,16.73),"shop_frames")
	box(Vector3(0,height+.24,0),Vector3(19.64,.18,16.47),finish)
	var sign_y := height-.41
	box(Vector3(0,sign_y,8.105),Vector3(9.17,.77,.29),"shop_frames")
	sign_text(shop["sign"],Vector3(0,sign_y,8.28),8.65,Color("ffebca"))
	if varied in [0,2,5]:
		gable(Vector3(0,height+.97,6.17),Vector3(19.53,1.52,3.98),"park_roof")
		for x in [-6.6,6.6]:
			cylinder(Vector3(x,3.18,8.66),.18,.57,"park_red",10)
			sphere(Vector3(x,3.12,8.66),Vector3(.55,.61,.55),"park_lantern")
	else:
		box(Vector3(0,3.64,8.59),Vector3(18.7,.18,1.84),finish)
		for x in range(-8,9,2):
			box(Vector3(x,3.55,9.53),Vector3(1.0,.19,.12),"shop_panel")
	box(Vector3(0,.124,5.50),Vector3(3.5,.021,4.5),finish)
	box(Vector3(0,4.0,-.05),Vector3(10.0,.073,.27),"park_lantern")
	solid_box(Vector3(3.65,.65,-1.66),Vector3(4.6,1.05,1.12),"wood")
	box(Vector3(3.65,1.20,-1.66),Vector3(4.82,.13,1.29),"shop_panel")
	box(Vector3(4.57,1.37,-1.61),Vector3(.61,.27,.48),"shop_frames")
	for bay in 3:
		var x := -6.4+bay*5.7
		solid_box(Vector3(x,1.17,-6.76),Vector3(4.2,2.12,.85),"shop_frames")
		for shelf in 3:
			var y := .63+shelf*.56
			box(Vector3(x,y,-6.25),Vector3(4.24,.081,.42),"shop_panel")
			for packet in 5:
				box(Vector3(x+(packet-2)*.72,y+.24,-6.25),Vector3(.44,.39,.23),
					[finish,"shop_grocery","shop_noodles","shop_panel"][(packet+shelf+bay)%4])
	for x in [-6.1,-3.25]:
		cylinder(Vector3(x,.79,3.98),.69,.13,"wood",12)
		cylinder(Vector3(x,.425,3.98),.095,.69,"shop_frames",8)
		bench(Vector3(x,.12,5.05))
	origin = Vector3.ZERO
	yaw = 0.0

func build_park(park: Dictionary) -> void:
	var area: Rect2 = park["bounds"]
	var middle := area.get_center()
	var variant: int = park["style"]
	origin = Vector3(middle.x,0,middle.y)
	solid_box(Vector3(0,.043,0),Vector3(area.size.x,.085,area.size.y),"park_grass")
	for axis in [Vector2(area.size.x-4.0,5.3),Vector2(5.3,area.size.y-3.5)]:
		box(Vector3(0,.094,0),Vector3(axis.x,.032,axis.y),"park_path")
	var radius := 9.3 if variant==3 else 5.6
	cylinder(Vector3(0,.104,0),radius+4.1,.052,"park_path",32)
	if variant in [0,3]: park_fountain(radius,variant==3)
	else: garden_pavilion(variant)
	for side in [-1.0,1.0]:
		for i in 4:
			var x: float = side*(10.0+float(i%2)*11.5)
			var z := (float(i)-1.5)*area.size.y*.202
			if variant==2: bamboo_group(Vector3(x,.09,z),i)
			else: shade_tree(Vector3(x,.09,z),i,variant==0)
			if i%2==0: bench(Vector3(side*(radius+5.4),.12,z),side*PI*.5)
		for z in [-area.size.y*.31,area.size.y*.31]:
			var base := Vector3(side*4.6,.10,z)
			cylinder(base+Vector3.UP*1.64,.066,3.28,"park_roof",8)
			box(base+Vector3.UP*3.30,Vector3(.61,.13,.18),"park_roof")
			box(base+Vector3.UP*3.44,Vector3(.22,.25,.22),"park_lantern")
	origin = park["at"]
	yaw = 0.0 if Vector3(park["access"]).z>origin.z else PI
	for side in [-1.0,1.0]:
		solid_box(Vector3(side*3.38,1.56,0),Vector3(.41,3.12,.44),"park_red")
	box(Vector3(0,3.13,0),Vector3(7.85,.62,.65),"park_roof")
	sign_text(park["sign"],Vector3(0,3.13,.34),7.24,Color("fff0ca"))
	origin = Vector3.ZERO
	yaw = 0.0

func park_fountain(radius: float,broad: bool) -> void:
	cylinder(Vector3(0,.38,0),radius,.56,"park_stone",32)
	cylinder(Vector3(0,.65,0),radius-.43,.045,"park_water",32)
	var body := StaticBody3D.new()
	body.position = origin+Vector3.UP*.37
	var collider := CollisionShape3D.new()
	var disc := CylinderShape3D.new()
	disc.radius = radius
	disc.height = .66
	collider.shape = disc
	body.add_child(collider)
	add_child(body)
	if broad:
		for i in 12:
			var angle := TAU*i/12.0
			var flower := Vector3(sin(angle),0,cos(angle))*radius*.66
			cylinder(flower+Vector3.UP*.669,.37,.04,"park_young",8)
			sphere(flower+Vector3.UP*.76,Vector3(.25,.15,.25),"park_bloom")
	else:
		cylinder(Vector3(0,1.01,0),.34,.75,"park_stone",12)
		cylinder(Vector3(0,1.40,0),1.09,.20,"park_stone",16)
		sphere(Vector3(0,1.66,0),Vector3(.49,.38,.49),"park_water")

func garden_pavilion(style: int) -> void:
	var span := 7.0 if style==1 else 5.6
	solid_box(Vector3(0,.125,0),Vector3(span+1.6,.25,span+1.6),"shop_stone")
	for x in [-span*.5,span*.5]:
		for z in [-span*.5,span*.5]:
			solid_box(Vector3(x,1.55,z),Vector3(.22,2.60,.22),"park_red")
			sphere(Vector3(x*.85,2.52,z*.85),Vector3(.35,.44,.35),"park_lantern")
	box(Vector3(0,2.94,0),Vector3(span+1.14,.21,span+1.14),"park_red")
	cone(Vector3(0,4.02,0),span*.87,2.38,"park_roof",6)
	bench(Vector3(0,.27,-span*.31))

func shade_tree(at: Vector3,index: int,blooming: bool) -> void:
	var height := 5.4+float(index%3)*.42
	cylinder(at+Vector3.UP*height*.38,.22,height*.76,"wood",8)
	solid(at+Vector3.UP*1.42,Vector3(.38,2.84,.38))
	beam(at+Vector3.UP*(height*.5),at+Vector3(.71,height*.87,.16),.13,.13,"wood")
	beam(at+Vector3.UP*(height*.48),at+Vector3(-.77,height*.82,-.16),.13,.13,"wood")
	for side in [-1.0,0.0,1.0]:
		var tint := "park_bloom" if blooming and index%3!=1 else ("park_canopy" if side==0.0 else "park_young")
		sphere(at+Vector3(side*.99,height-absf(side)*.43,side*.26),Vector3(3.46,2.67,3.08),tint)

func bamboo_group(at: Vector3,index: int) -> void:
	for i in 6:
		var theta := TAU*i/6.0
		var stem := at+Vector3(sin(theta),0,cos(theta))*(.62+float(i%3)*.28)
		var height := 4.0+float((i+index)%4)*.54
		cylinder(stem+Vector3.UP*height*.5,.067,height,"park_bamboo",8)
		for leaf in [0,1]:
			var tip := stem+Vector3(cos(theta)*.43,height*.73+leaf*.64,sin(theta)*.43)
			sphere(tip,Vector3(.79,.31,.61),"park_canopy" if leaf==0 else "park_young")
