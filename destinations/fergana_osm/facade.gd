extends RefCounted

const WALL_SHADER := preload("res://destinations/fergana_osm/facade.gdshader")
# RGB is the surface detail. Alpha selects which parts receive plaster tint.
enum Tile { HOUSE, STREET_WALL, APARTMENTS, OUTBUILDING, GENERAL, BRICK, PRIVACY, DORM, RETAIL, CLASSIC, PLINTH, BLIND_BRICK, HOTEL }
const VARIANTS := 2
const LAYERS := (Tile.HOTEL+1)*VARIANTS

static func material() -> ShaderMaterial:
	var layers: Array[Image] = []
	for profile in Tile.size():
		for v in VARIANTS: layers.append(tile(profile,v))
	var stack := Texture2DArray.new()
	stack.create_from_images(layers)
	var result := ShaderMaterial.new()
	result.shader = WALL_SHADER
	result.set_shader_parameter("facade_tiles",stack)
	return result

static func rect(img: Image,x: int,y: int,w: int,h: int,hex: String,tint=false):
	var c=Color(hex)
	c.a=1.0 if tint else 0.0
	img.fill_rect(Rect2i(x,y,w,h),c)

static func masonry(img: Image,y: int,h: int,brick=false):
	var pitch=4 if brick else 9
	var width=12 if brick else 32
	for row in range(y,mini(y+h,128),pitch):
		rect(img,0,row,128,1,"c8bfb0",brick)
		for x in range((row/pitch%2)*width/2,128,width):
			rect(img,x,row,1,pitch,"c5bfaf",brick)
			if not brick:rect(img,x+1,row+1,width-1,pitch-1,["988671","b09d85","aa9983","bba789"][posmod(row+x/width,4)])

static func tile(profile: int,v: int) -> Image:
	var image := Image.create_empty(128,128,false,Image.FORMAT_RGBA8)
	for y in 128:
		var shade=1.0-.17*exp(-y*.19)-.10*pow(y/128.,6)
		for x in 128:
			var light=shade+float(posmod(x*13+y*29+x*y,13)-6)*.004
			image.set_pixel(x,y,Color(light,light,light*.99))
	if profile in [Tile.BRICK,Tile.BLIND_BRICK]:masonry(image,0,128,true)
	match profile:
		Tile.HOUSE,Tile.STREET_WALL,Tile.PRIVACY:
			masonry(image,100,28)
			rect(image,0,96,128,4,"d7c9b4")
			rect(image,0,5,128,3,"e2dacc")
			if profile==Tile.HOUSE:window(image,Rect2i(33,25,62,59),v,2)
			if profile==Tile.PRIVACY:window(image,Rect2i(44,19,40,16),v,2)
		Tile.APARTMENTS,Tile.BRICK,Tile.DORM,Tile.PLINTH:
			window(image,Rect2i(24,23,80,64),v,3)
			if profile==Tile.DORM or profile==Tile.PLINTH:
				rect(image,0,0,5,128,"f0e6cf")
				rect(image,5,0,2,128,"b2a291")
			if profile==Tile.PLINTH:rect(image,0,0,128,7,"eee3d3")
			if profile==Tile.APARTMENTS:rect(image,0,125,128,2,"b9ada0")
		Tile.OUTBUILDING:
			for y in range(9,118,12):rect(image,0,y,128,1,"d5d2c8",true)
			rect(image,44,25,40,14,"777972")
			for y in range(27,38,3):rect(image,46,y,36,1,"a6a69a")
		Tile.GENERAL:
			window(image,Rect2i(31,24,66,72),v,2)
			rect(image,0,123,128,5,"ccc1ac")
		Tile.RETAIL:
			window(image,Rect2i(4,23,120,92),v,3,true)
			rect(image,0,0,128,20,"44464b")
			rect(image,0,20,128,2,"968775")
			rect(image,0,117,128,11,"75665b")
		Tile.HOTEL:
			window(image,Rect2i(37,21,54,82),v,2,true)
			rect(image,0,0,128,14,"404750")
			rect(image,0,121,128,7,"474e54")
		Tile.CLASSIC:
			window(image,Rect2i(32,25,64,70),v,2)
			for x in range(-35,36):
				rect(image,64+x,10+int(abs(x)*.32),1,4,"fff0d8")
			rect(image,0,122,128,6,"f4ebd6")
			for x in range(0,128,8):rect(image,x,4,5,5,"f3ebdf")
	image.generate_mipmaps()
	return image

static func window(img: Image,frame: Rect2i,v: int,bays: int,dark=false):
	var f=frame
	var edge="353e45" if dark else "efece3"
	rect(img,f.position.x-2,f.position.y-2,f.size.x+4,f.size.y+4,"988c7e")
	rect(img,f.position.x,f.position.y,f.size.x,f.size.y,edge)
	var pane=f.grow(-4)
	for y in pane.size.y:
		var tint=Color("738b9e" if v==0 else "536876").lerp(Color("293943"),float(y)/pane.size.y)
		if y<4:tint=tint.darkened(.4)
		tint.a=0.0
		img.fill_rect(Rect2i(pane.position.x,pane.position.y+y,pane.size.x,1),tint)
	if pane.size.y>30:
		if not dark:
			for x in range(0,9+v*6):
				var drape=["a99f8e","d2c8b6","888987"][x%3]
				rect(img,pane.position.x+x,pane.position.y+3,1,pane.size.y-4,drape)
				rect(img,pane.end.x-1-x,pane.position.y+3,1,pane.size.y-4,drape)
		rect(img,pane.position.x,pane.position.y+pane.size.y/4,pane.size.x,2,edge)
	for col in range(1,bays):rect(img,pane.position.x+pane.size.x*col/bays-1,pane.position.y,3,pane.size.y,edge)
	rect(img,f.position.x-3,f.end.y,f.size.x+6,3,edge)
	rect(img,f.position.x-1,f.end.y+3,f.size.x+5,2,"857c71")
