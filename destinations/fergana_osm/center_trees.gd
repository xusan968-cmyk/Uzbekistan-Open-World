extends RefCounted

const PLANE := 2
const POPLAR := 3
const PINE := 4
const WHITEWASH := Color("d9d8c9")

static func append_meshes(g: RefCounted) -> void:
	var foliage := SphereMesh.new()
	foliage.radial_segments = 11
	foliage.rings = 5
	var leaf_arrays := foliage.get_mesh_arrays()
	for kind in [PLANE,POPLAR,PINE]:
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		match kind:
			PLANE: plane(g,surface,leaf_arrays)
			POPLAR: poplar(g,surface,leaf_arrays)
			PINE: pine(g,surface,leaf_arrays)
		surface.generate_normals()
		surface.index()
		g.tree_meshes.append(surface.commit())

static func limb(g: RefCounted,st: SurfaceTool,base: Vector3,tip: Vector3,wide: float,narrow: float,color: Color) -> void:
	var up := (tip-base).normalized()
	var across := up.cross(Vector3.FORWARD).normalized()
	var depth := across.cross(up)
	for i in 7:
		var angle := float(i)*TAU/7.0
		var next := float(i+1)*TAU/7.0
		var a := across*cos(angle)+depth*sin(angle)
		var b := across*cos(next)+depth*sin(next)
		g.quad(st,base+a*wide,base+b*wide,tip+b*narrow,tip+a*narrow,color.darkened(.065*float(i%3)))

static func foliage_cluster(st: SurfaceTool,arrays: Array,at: Vector3,scale: Vector3,yaw: float,color: Color) -> void:
	var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var basis := Basis(Vector3.UP,yaw)
	st.set_smooth_group(0)
	for index in indices:
		var vertex := positions[index]
		var uneven := sin(vertex.x*27.0+vertex.y*11.0+yaw)*cos(vertex.z*23.0-vertex.y*7.0)
		var tint := color.lerp(Color("88935c"),clampf(.18+vertex.y*.36+uneven*.17,0,.52))
		st.set_color(tint.srgb_to_linear())
		st.add_vertex(at+basis*(vertex*scale*(1.0+uneven*.12)))

static func plane(g: RefCounted,st: SurfaceTool,leaves: Array) -> void:
	var bark := Color("776755")
	var fork := Vector3(.33,4.25,-.12)
	limb(g,st,Vector3.ZERO,Vector3(.08,1.13,-.03),.38,.30,WHITEWASH)
	limb(g,st,Vector3(.08,1.13,-.03),fork,.30,.18,bark)
	limb(g,st,fork,Vector3(.65,7.75,-.41),.18,.044,bark)
	var colors := [Color("61734a"),Color("657b49"),Color("748454"),Color("5f7546")]
	for i in 7:
		var angle := i*2.39996
		var breadth := 2.0+float(i%3)*.66
		var edge := Vector3(cos(angle)*breadth,5.7+float(i%4)*.52,sin(angle)*breadth)
		limb(g,st,fork-edge*.04,edge,.105,.035,bark)
		foliage_cluster(st,leaves,edge+Vector3.UP*.93,Vector3(3.85,3.15,3.55),angle,colors[i%4])
	foliage_cluster(st,leaves,Vector3(.56,8.47,-.48),Vector3(4.2,3.72,4.0),.51,colors[2])

static func poplar(g: RefCounted,st: SurfaceTool,leaves: Array) -> void:
	limb(g,st,Vector3.ZERO,Vector3(0,1.08,0),.235,.20,WHITEWASH)
	limb(g,st,Vector3(0,1.08,0),Vector3(.16,10.7,.06),.20,.049,Color("79634f"))
	for i in 6:
		var angle := float(i)*2.39996
		var level := 3.6+float(i)*1.31
		var size := 3.25-float(i)*.36
		foliage_cluster(st,leaves,Vector3(cos(angle)*.51,level,sin(angle)*.51),Vector3(size,3.6,size*.86),angle,Color("617c49").lightened(float(i)*.013))

static func pine(g: RefCounted,st: SurfaceTool,leaves: Array) -> void:
	var bark := Color("665244")
	limb(g,st,Vector3.ZERO,Vector3(0,1.05,0),.31,.27,WHITEWASH)
	limb(g,st,Vector3(0,1.05,0),Vector3(.16,10.45,-.10),.27,.055,bark)
	for tier in 5:
		var level := 4.22+float(tier)*1.25
		var reach := 2.72-float(tier)*.42
		for i in 3:
			var angle := float(i)*TAU/3.0+float(tier)*.86
			var edge := Vector3(cos(angle)*reach,level+.58,sin(angle)*reach)
			limb(g,st,Vector3(0,level-.30,0),edge,.082,.031,bark)
			foliage_cluster(st,leaves,edge,Vector3(3.1-tier*.36,1.7-tier*.08,2.63-tier*.24),angle,Color("415f46").lightened(float(tier)*.025))
	var tip := Vector3(.14,10.86,-.13)
	foliage_cluster(st,leaves,tip,Vector3(1.55,2.3,1.47),.2,Color("557350"))
