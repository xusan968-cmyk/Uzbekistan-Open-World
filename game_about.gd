extends CanvasLayer

signal contact_requested(url: String)
const Settings=preload("res://game_settings.gd")
const CONTACTS={"telegram":{"label":"Telegram","value":"@Xusan5588","url":"https://t.me/Xusan5588"}}
var panel: PanelContainer
var feedback: Label
var previous_focus: Control

func install() -> void:
	name="AboutGame";layer=74
	previous_focus=get_viewport().gui_get_focus_owner()
	contact_requested.connect(open_external)
	var screen=Control.new();add_child(screen);screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.theme=preload("res://game_ui_theme.gd").theme()
	var shade=ColorRect.new();screen.add_child(shade);shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);shade.color=Color(.015,.025,.045,.94)
	panel=PanelContainer.new();panel.name="AboutPanel";screen.add_child(panel);panel.add_theme_stylebox_override("panel",Settings.panel())
	var column=VBoxContainer.new();column.add_theme_constant_override("separation",16);panel.add_child(column)
	var header=HBoxContainer.new();header.add_theme_constant_override("separation",18);column.add_child(header)
	var logo=TextureRect.new();logo.texture=preload("res://assets/ffc_icon.png");logo.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;logo.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;logo.custom_minimum_size=Vector2(78,78);header.add_child(logo)
	var brand=VBoxContainer.new();brand.size_flags_horizontal=Control.SIZE_EXPAND_FILL;header.add_child(brand)
	Settings.title(brand,"FFC",36,Settings.ACCENT)
	Settings.title(brand,"Fergana Free City",19,Settings.INK)
	var version=Settings.title(header,"ВЕРСИЯ\n"+str(ProjectSettings.get_setting("application/config/version","1.51.0")),14,Settings.SOFT);version.name="GameVersion";version.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;version.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	column.add_child(HSeparator.new())
	var scroll=ScrollContainer.new();scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL;scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;column.add_child(scroll)
	var content=VBoxContainer.new();content.size_flags_horizontal=Control.SIZE_EXPAND_FILL;content.add_theme_constant_override("separation",8);scroll.add_child(content)
	Settings.title(content,"ОБ ИГРЕ",12,Settings.ACCENT)
	Settings.title(content,"Три города. Своя история.",25,Settings.INK)
	var places=Settings.title(content,"Фергана  /  Москва  /  Шанхай",16,Settings.SOFT);places.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	add_credits(content)
	Settings.title(content,"Автор и обратная связь",21,Settings.INK)
	for id in CONTACTS:
		var data: Dictionary=CONTACTS[id]
		var row=HBoxContainer.new();row.add_theme_constant_override("separation",8);content.add_child(row)
		var link=Settings.button(row,data.label+"\n"+data.value+"  ↗");link.name="Contact_"+id;link.custom_minimum_size.y=66;link.alignment=HORIZONTAL_ALIGNMENT_LEFT;link.tooltip_text=data.url
		link.pressed.connect(func():contact_requested.emit(data.url))
		var copy=Settings.button(row,"Копировать");copy.name="Copy_"+id;copy.size_flags_horizontal=Control.SIZE_SHRINK_END;copy.custom_minimum_size=Vector2(112,66)
		copy.pressed.connect(func():DisplayServer.clipboard_set(data.value);feedback.text="Контакт скопирован")
	feedback=Settings.title(column,"Ссылки открываются в Telegram или почтовом приложении.",13,Settings.SOFT);feedback.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var close=Settings.button(column,"Назад в меню");close.name="CloseAbout";close.pressed.connect(close_about);close.grab_focus()
	screen.resized.connect(fit_panel);fit_panel()

func add_credits(content: VBoxContainer) -> void:
	var author = Settings.title(content, "Автор проекта и геймдизайн · @xusan5588", 17, Settings.ACCENT)
	author.name = "ProjectCreator"
	author.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	var support = Settings.title(content, "ChatGPT (Codex) помогал писать код, искать ошибки и проводить тесты.", 15, Settings.SOFT)
	support.name = "DevelopmentSupport"
	support.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func fit_panel() -> void:
	var bounds=get_viewport().get_visible_rect().size
	var extent=Vector2(minf(700,bounds.x-36),minf(610,bounds.y-36))
	panel.position=(bounds-extent)*.5;panel.size=extent

func open_external(url: String) -> void:
	if OS.shell_open(url)!=OK:feedback.text="Не удалось открыть приложение. Нажмите «Копировать»."

func close_about() -> void:
	if is_instance_valid(previous_focus):previous_focus.grab_focus()
	queue_free()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_ESCAPE:
		get_viewport().set_input_as_handled();close_about()
