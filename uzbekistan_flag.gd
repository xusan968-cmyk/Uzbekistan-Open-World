extends RefCounted

const WIDTH = 16.4
const HEIGHT = WIDTH*.5

static func make_cloth(hoist: Vector3) -> MeshInstance3D:
	var cloth = MeshInstance3D.new()
	cloth.name = "UzbekistanFlag"
	cloth.position = hoist
	cloth.rotation_degrees.y = 9
	cloth.extra_cull_margin = 1.6
	var plane = PlaneMesh.new()
	plane.orientation = PlaneMesh.FACE_Z
	plane.size = Vector2(WIDTH,HEIGHT)
	plane.center_offset = Vector3(WIDTH*.5+.18,-HEIGHT*.5,0)
	plane.subdivide_width = 30
	plane.subdivide_depth = 7
	cloth.mesh = plane
	var shader = Shader.new()
	shader.code = """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D pattern : source_color, filter_linear_mipmap, repeat_disable;

void vertex() {
	float edge = UV.x;
	float phase = edge * 11.0 - TIME * 2.6 + UV.y * 1.2;
	VERTEX.z += edge * 0.78 * sin(phase);
	VERTEX.y -= 0.76 * edge * edge;
	float slope = (0.78 * sin(phase) + edge * 8.58 * cos(phase)) / 16.4;
	NORMAL = normalize(vec3(-slope, 0.0, 1.0));
}

void fragment() {
	ALBEDO = texture(pattern, UV).rgb;
	EMISSION = ALBEDO * 0.055;
	ROUGHNESS = 0.89;
}
"""
	var material = ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("pattern",ImageTexture.create_from_image(draw_pattern()))
	cloth.material_override = material
	return cloth

static func draw_pattern() -> Image:
	# The 1000 × 500 texture uses four pixels per centimetre of the official design.
	var pattern = Image.create_empty(1000,500,false,Image.FORMAT_RGB8)
	pattern.fill(Color.WHITE)
	pattern.fill_rect(Rect2i(0,0,1000,160),Color("0099b5"))
	pattern.fill_rect(Rect2i(0,160,1000,10),Color("ce1126"))
	pattern.fill_rect(Rect2i(0,330,1000,10),Color("ce1126"))
	pattern.fill_rect(Rect2i(0,340,1000,160),Color("1eb53a"))
	for y in range(20,141):
		for x in range(80,201):
			var pixel = Vector2(x+.5,y+.5)
			if pixel.distance_squared_to(Vector2(140,80))<=3600 and pixel.distance_squared_to(Vector2(166,80))>=2916:
				pattern.set_pixel(x,y,Color.WHITE)
	for row in range(3):
		for index in range(3+row):
			var center = Vector2i(368-index*48,32+48*row)
			var star = PackedVector2Array()
			for point in range(10):
				var angle = point*TAU/10.0-PI*.5
				var radius = 12.0 if point%2==0 else 4.58
				star.append(Vector2(center)+Vector2.from_angle(angle)*radius)
			for y in range(center.y-12,center.y+12):
				for x in range(center.x-12,center.x+12):
					if Geometry2D.is_point_in_polygon(Vector2(x+.5,y+.5),star):
						pattern.set_pixel(x,y,Color.WHITE)
	pattern.generate_mipmaps()
	return pattern
