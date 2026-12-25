extends CanvasLayer
const Skins=preload("res://game_hero_skins.gd")
var selections: Dictionary={}
var identity="bakhtiyor"
var viewport: SubViewport
var stage: Node3D
var avatar: Node3D
var buttons: VBoxContainer
var feedback: Label
var preview_speed=0.0
var preview_time=0.0
func install() -> void:
	layer=72;selections={"bakhtiyor":Skins.model_for(false),"mukhlisa":Skins.model_for(true)}
	var root=Control.new();add_child(root);root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);root.theme=preload("res://game_ui_theme.gd").theme()
	var shade=ColorRect.new();root.add_child(shade);shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);shade.color=Color(0,.02,.04,.88)
	var panel=PanelContainer.new();root.add_child(panel);panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER);panel.offset_left=-420;panel.offset_right=420;panel.offset_top=-290;panel.offset_bottom=290;panel.add_theme_stylebox_override("panel",preload("res://game_settings.gd").panel())
	var column=VBoxContainer.new();column.add_theme_constant_override("separation",14);panel.add_child(column)
	preload("res://game_settings.gd").title(column,"ПЕРСОНАЖИ",26,Color("d9b777"))
	var tabs=HBoxContainer.new();column.add_child(tabs)
	for id in ["bakhtiyor","mukhlisa"]:
		var name="Бахтиёр" if id=="bakhtiyor" else "Мухлиса";preload("res://game_settings.gd").button(tabs,name).pressed.connect(func():identity=id;refresh())
	var row=HBoxContainer.new();row.custom_minimum_size.y=350;column.add_child(row)
	var container=SubViewportContainer.new();container.stretch=true;container.custom_minimum_size=Vector2(370,350);row.add_child(container)
	viewport=SubViewport.new();viewport.own_world_3d=true;viewport.size=Vector2i(370,350);viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS;container.add_child(viewport)
	stage=Node3D.new();viewport.add_child(stage);var env=WorldEnvironment.new();env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color("101b29");env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color.WHITE;env.environment.ambient_light_energy=.7;stage.add_child(env)
	var light=DirectionalLight3D.new();light.rotation_degrees=Vector3(-40,-30,0);stage.add_child(light)
	var camera=Camera3D.new();camera.position=Vector3(0,1.1,3.3);stage.add_child(camera);camera.look_at(Vector3(0,.95,0));camera.fov=38;camera.current=true
	buttons=VBoxContainer.new();buttons.size_flags_horizontal=Control.SIZE_EXPAND_FILL;buttons.add_theme_constant_override("separation",12);row.add_child(buttons)
	feedback=preload("res://game_settings.gd").title(column,"Внешность героев сохраняется для всех городов и мини-игр.",15,Color("9daabc"))
	var footer=HBoxContainer.new();column.add_child(footer)
	preload("res://game_settings.gd").button(footer,"Сохранить").pressed.connect(func():
		if Skins.save(selections)==OK:queue_free()
		else:feedback.text="Не удалось сохранить выбор")
	preload("res://game_settings.gd").button(footer,"Отмена").pressed.connect(queue_free);refresh()
func refresh() -> void:
	for child in buttons.get_children():buttons.remove_child(child);child.queue_free()
	for model in Skins.CHOICES[identity]:
		var b=preload("res://game_settings.gd").button(buttons,Skins.CHOICES[identity][model]);b.custom_minimum_size.y=54;b.disabled=selections[identity]==model;b.pressed.connect(func():selections[identity]=model;refresh())
	var motion=OptionButton.new();buttons.add_child(motion)
	for title in ["Анимация · стоять","Анимация · ходьба","Анимация · бег"]:motion.add_item(title)
	motion.select(0 if preview_speed==0 else (1 if preview_speed<4 else 2))
	motion.item_selected.connect(func(index):preview_speed=[0.0,3.15,7.6][index];avatar.animate(.1,preview_speed);viewport.render_target_update_mode=SubViewport.UPDATE_ONCE;set_process(preview_speed>0))
	if is_instance_valid(avatar):avatar.free()
	avatar=preload("res://game_principal_avatar.gd").new();avatar.role_hint=selections[identity];avatar.build(Color.WHITE,Color.WHITE,Color.WHITE,false,identity=="mukhlisa");stage.add_child(avatar)
	avatar.dress([3,0,0,1,0] if identity=="mukhlisa" else [1,0,0,0,0]);avatar.set_character_identity(identity);avatar.animate(.1,preview_speed)
	viewport.render_target_update_mode=SubViewport.UPDATE_ONCE;set_process(preview_speed>0)

func _process(delta: float) -> void:
	if not is_instance_valid(avatar) or preview_speed<=0:return
	preview_time+=delta
	if preview_time<1.0/30:return
	avatar.animate(preview_time,preview_speed);preview_time=0;viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
