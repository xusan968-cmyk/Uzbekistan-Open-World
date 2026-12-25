extends RefCounted

static func paint(canvas: CanvasItem,id: String,rect: Rect2,ink: Color) -> bool:
	var center = rect.get_center()
	var scale = minf(rect.size.x,rect.size.y)/24.0
	match id:
		"fist":
			line(canvas,center,scale,[Vector2(-5,5),Vector2(-6,-1),Vector2(-4,-3),Vector2(-2,-3),Vector2(-2,-5),Vector2(1,-5),Vector2(1,-4),Vector2(4,-4),Vector2(5,-1),Vector2(5,4),Vector2(2,6),Vector2(-5,5)],ink,1.5)
			segment(canvas,center,scale,Vector2(-4,1),Vector2(3,1),ink,1.2)
		"camera_view":
			line(canvas,center,scale,[Vector2(-7,0),Vector2(-3,-4),Vector2(3,-4),Vector2(7,0),Vector2(3,4),Vector2(-3,4),Vector2(-7,0)],ink,1.0)
			ring(canvas,center,scale,Vector2.ZERO,2.0,ink)
		"boost":
			for y in [-2.4,2.8]:
				line(canvas,center,scale,[Vector2(-5,y+1.5),Vector2(0,y-2.6),Vector2(5,y+1.5)],ink,1.4)
		"gas","reverse","up","down":
			var direction = 1.0 if id in ["gas","up"] else -1.0
			poly(canvas,center,scale,[Vector2(0,-6)*direction,Vector2(5,-.9)*direction,Vector2(1.65,-.9)*direction,Vector2(1.65,5.6)*direction,Vector2(-1.65,5.6)*direction,Vector2(-1.65,-.9)*direction,Vector2(-5,-.9)*direction],ink)
		"fire":
			poly(canvas,center,scale,[Vector2(-1.7,2.6),Vector2(-1.7,-1.9),Vector2(-1.1,-4.6),Vector2(0,-6.2),Vector2(1.1,-4.6),Vector2(1.7,-1.9),Vector2(1.7,2.6)],ink)
			box(canvas,center,scale,Vector2(-2.1,3.25),Vector2(4.2,2.05),ink,true)
			segment(canvas,center,scale,Vector2(-2.7,6.1),Vector2(2.7,6.1),ink,.85)
		"swing":
			poly(canvas,center,scale,[Vector2(-5.6,4.7),Vector2(-3.7,6.1),Vector2(-1.6,2.9),Vector2(5.9,-3.4),Vector2(3.1,-6.0),Vector2(-2.1,1.3)],ink)
		"throw":
			box(canvas,center,scale,Vector2(-3.25,-1.9),Vector2(6.5,7.5),ink,true)
			box(canvas,center,scale,Vector2(-1.6,-3.6),Vector2(3.2,1.9),ink,true)
			ring(canvas,center,scale,Vector2(.85,-4.65),1.55,ink)
		"aim","tank_precision":
			ring(canvas,center,scale,Vector2.ZERO,4.1,ink)
			for axis in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
				segment(canvas,center,scale,axis*2.9,axis*6.1,ink,.87)
		"phone":
			box(canvas,center,scale,Vector2(-3.45,-6.35),Vector2(6.9,12.7),ink)
			segment(canvas,center,scale,Vector2(-1.2,4.15),Vector2(1.2,4.15),ink)
		"gear":
			box(canvas,center,scale,Vector2(-5.3,-2.4),Vector2(10.6,7.4),ink)
			box(canvas,center,scale,Vector2(-2.15,-4.9),Vector2(4.3,2.4),ink)
			segment(canvas,center,scale,Vector2(-5,1),Vector2(5,1),ink)
			box(canvas,center,scale,Vector2(-1.5,.0),Vector2(3,2),ink,true)
		"settings":
			for row in range(3):
				var y = -4.4+row*4.4
				var x = [2.7,-2.8,1.3][row]
				segment(canvas,center,scale,Vector2(-6,y),Vector2(6,y),ink,.75)
				canvas.draw_circle(center+Vector2(x,y)*scale,1.36*scale,ink,true,-1,true)
		"jump":
			line(canvas,center,scale,[Vector2(-3.8,.4),Vector2(0,-4.75),Vector2(3.8,.4)],ink,1.15)
			segment(canvas,center,scale,Vector2(0,-4.55),Vector2(0,3.2),ink,1.03)
			segment(canvas,center,scale,Vector2(-4.4,5.55),Vector2(4.4,5.55),ink)
		"run":
			canvas.draw_circle(center+Vector2(2.5,-5.0)*scale,1.43*scale,ink,true,-1,true)
			line(canvas,center,scale,[Vector2(-5,-.55),Vector2(-3.05,-2.8),Vector2(1.85,-2.8),Vector2(4.5,.2),Vector2(6,-.57)],ink,1.25)
			line(canvas,center,scale,[Vector2(1.2,-2.4),Vector2(-.75,1.55),Vector2(2.95,2.25),Vector2(2.1,5.75)],ink,1.35)
			line(canvas,center,scale,[Vector2(-.75,1.55),Vector2(-3.55,3.53),Vector2(-6,3.55)],ink,1.35)
		"enter","exit":
			line(canvas,center,scale,[Vector2(-.5,-5.4),Vector2(4.9,-5.4),Vector2(4.9,5.4),Vector2(-.5,5.4)],ink)
			var direction = 1.0 if id=="enter" else -1.0
			segment(canvas,center,scale,Vector2(-6,0),Vector2(2.7,0),ink,1.03)
			var peak = 2.7 if direction>0 else -6.0
			line(canvas,center,scale,[Vector2(peak-2.65*direction,-2.5),Vector2(peak,0),Vector2(peak-2.65*direction,2.5)],ink,1.03)
		"interact":
			line(canvas,center,scale,[Vector2(-1.6,5.5),Vector2(-4.9,1.0),Vector2(-3.4,-.30),Vector2(-1.35,1.3),Vector2(-1.35,-5.6),Vector2(.25,-6.2),Vector2(1.14,-5.3),Vector2(1.14,-1.6),Vector2(3.2,-1.45),Vector2(5,-.35),Vector2(4.65,3.3),Vector2(2.85,5.5),Vector2(-1.6,5.5)],ink,.95)
		"brake":
			ring(canvas,center,scale,Vector2.ZERO,4.0,ink)
			canvas.draw_arc(center,6.15*scale,.72,2.42,18,ink,scale*.82,true)
			canvas.draw_arc(center,6.15*scale,3.87,5.55,18,ink,scale*.82,true)
			segment(canvas,center,scale,Vector2(0,-2.3),Vector2(0,.6),ink,1.16)
			canvas.draw_circle(center+Vector2(0,2.15)*scale,.57*scale,ink,true,-1,true)
		"footbrake":
			box(canvas,center,scale,Vector2(-5,-4),Vector2(10,8),ink)
			for y in [-1.7,0,1.7]:segment(canvas,center,scale,Vector2(-3.2,y),Vector2(3.2,y),ink,.8)
		"radio":
			box(canvas,center,scale,Vector2(-5.4,-2.85),Vector2(10.8,7.25),ink)
			segment(canvas,center,scale,Vector2(-3.8,-3.0),Vector2(4.6,-5.7),ink)
			ring(canvas,center,scale,Vector2(2.6,.75),1.25,ink)
			segment(canvas,center,scale,Vector2(-3.6,.5),Vector2(-.8,.5),ink)
		"radio_power":
			canvas.draw_arc(center,5.0*scale,-1.03,4.14,28,ink,scale*1.1,true)
			segment(canvas,center,scale,Vector2(0,-6.4),Vector2(0,-1.0),ink,1.15)
		"view":
			canvas.draw_circle(center+Vector2(-2.9,-2.8)*scale,1.8*scale,ink,true,-1,true)
			canvas.draw_circle(center+Vector2(2.9,-1.0)*scale,1.7*scale,ink,true,-1,true)
			box(canvas,center,scale,Vector2(-5.3,-.2),Vector2(4.8,4.1),ink)
			box(canvas,center,scale,Vector2(.5,1.4),Vector2(4.8,4.1),ink)
			line(canvas,center,scale,[Vector2(-1,-5.8),Vector2(4.8,-5.8),Vector2(3.1,-7.2)],ink)
		_:
			return false
	return true

static func box(canvas: CanvasItem,center: Vector2,scale: float,start: Vector2,extent: Vector2,ink: Color,fill: bool=false) -> void:
	var bounds = Rect2(center+start*scale,extent*scale)
	if fill: canvas.draw_rect(bounds,ink)
	else: canvas.draw_rect(bounds,ink,false,.90*scale,true)

static func ring(canvas: CanvasItem,center: Vector2,scale: float,offset: Vector2,radius: float,ink: Color) -> void:
	canvas.draw_circle(center+offset*scale,radius*scale,ink,false,.91*scale,true)

static func segment(canvas: CanvasItem,center: Vector2,scale: float,start: Vector2,finish: Vector2,ink: Color,width: float=.9) -> void:
	canvas.draw_line(center+start*scale,center+finish*scale,ink,width*scale,true)

static func line(canvas: CanvasItem,center: Vector2,scale: float,points: Array,ink: Color,width: float=.9) -> void:
	var strokes = PackedVector2Array()
	for point in points: strokes.append(center+point*scale)
	canvas.draw_polyline(strokes,ink,width*scale,true)

static func poly(canvas: CanvasItem,center: Vector2,scale: float,points: Array,ink: Color) -> void:
	var strokes = PackedVector2Array()
	for point in points: strokes.append(center+point*scale)
	canvas.draw_colored_polygon(strokes,ink)
