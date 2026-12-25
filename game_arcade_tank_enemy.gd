extends "res://game_tank_patrol.gd"
var stripe: MeshInstance3D
var team=1:
	set(value):
		team=value;set_meta("tank_team",value)
		if stripe!=null:stripe.material_override.albedo_color=Color("388bd1") if value==0 else Color("bb4c42")
func assemble_tank(index:int=0) -> void:
	set_meta("tank_team",team)
	super.assemble_tank(index)
	stripe=MeshInstance3D.new();var mesh=BoxMesh.new();mesh.size=Vector3(1.25,.065,.24);stripe.mesh=mesh;stripe.position=Vector3(0,1.38,2.57)
	var paint=StandardMaterial3D.new();paint.albedo_color=Color("388bd1") if team==0 else Color("bb4c42");stripe.material_override=paint;add_child(stripe)
# The physics box rides on its uphill edge. Seat the tracks on the slope
# while leaving horizontal turret control and gun elevation independent.
func conform_to_ground(delta:float) -> void:
	if not is_on_floor():return
	var normal=global_basis.inverse()*get_floor_normal()
	if normal.y<.78:return
	if normal.y>.99999 and shell_model.position.y==0:return
	var tilt=Quaternion(Vector3.UP,normal.normalized())
	var heading=turret.global_rotation.y
	var weight=minf(1.,delta*12.)
	shell_model.quaternion=shell_model.quaternion.slerp(tilt,weight)
	var drop=(absf(normal.x)*half_extent.x+absf(normal.z)*half_extent.y)/normal.y
	shell_model.position.y=lerpf(shell_model.position.y,-minf(drop,1.3),weight)
	if absf(shell_model.position.y)<.001 and normal.y>.99999:
		shell_model.position.y=0.
		shell_model.basis=Basis.IDENTITY
	turret.global_basis=Basis(Vector3.UP,heading)
	stripe.transform=shell_model.transform*Transform3D(Basis.IDENTITY,Vector3(0,1.38,2.57))

func _init() -> void:
	# Arena opponents have a readable, useful attack; career police retain their defaults.
	cannon_radius=5; cannon_windup=1.25
func receive_typed_hit(points: int,_direction: Vector3,kind: StringName) -> bool:
	if disabled or kind!=&"explosion":return false
	apply_car_damage(maxi(1,roundi(points*.5)));return true
