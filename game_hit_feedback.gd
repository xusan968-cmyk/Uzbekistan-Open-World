extends Node3D
## A few short-lived impact flecks; no persistent decals or per-person processing.
static var active=0
static var shared_mesh: QuadMesh
var life=.27
static func hit(actor: Node3D,direction: Vector3) -> void:
	if not actor.is_inside_tree() or active>=10:return
	var now=Time.get_ticks_msec()
	if now-int(actor.get_meta("hit_feedback_stamp",-1000))<85:return
	actor.set_meta("hit_feedback_stamp",now)
	var effect=load("res://game_hit_feedback.gd").new();actor.get_parent().add_child(effect)
	effect.global_position=actor.global_position+Vector3.UP*1.15;active+=1
	if shared_mesh==null:
		shared_mesh=QuadMesh.new();shared_mesh.size=Vector2(.022,.028)
		var material=StandardMaterial3D.new();material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;material.albedo_color=Color("a8282b");material.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED;material.cull_mode=BaseMaterial3D.CULL_DISABLED;shared_mesh.material=material
	var particles=GPUParticles3D.new();particles.amount=5 if OS.has_feature("android") else 7;particles.one_shot=true;particles.explosiveness=1;particles.lifetime=.22
	particles.draw_pass_1=shared_mesh;particles.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;particles.visibility_aabb=AABB(Vector3.ONE*-.6,Vector3.ONE*1.2)
	var process=ParticleProcessMaterial.new();process.direction=(-direction+Vector3.UP*.25).normalized();process.spread=35;process.initial_velocity_min=.6;process.initial_velocity_max=1.5;process.gravity=Vector3(0,-4,0);process.scale_min=.6;process.scale_max=1
	particles.process_material=process;effect.add_child(particles);particles.emitting=true
func _process(delta: float) -> void:
	life-=delta
	if life<=0:queue_free()
func _exit_tree() -> void:active=maxi(0,active-1)
