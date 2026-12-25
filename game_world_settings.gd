extends ConfirmationDialog
const Session = preload("res://game_session.gd")
const Style = preload("res://game_settings.gd")
var career_id: String
var values: Dictionary

func open_for(id: String,caption: String) -> void:
	career_id = id; values = Session.world_options_for(id)
	name = "WorldSettings"; title = "Настройки мира · "+caption
	ok_button_text = "Сохранить"; cancel_button_text = "Отмена"; dialog_hide_on_ok = false
	var scroll = ScrollContainer.new(); scroll.custom_minimum_size = Vector2(480,430)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; add_child(scroll)
	var form = VBoxContainer.new(); form.add_theme_constant_override("separation",12)
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL; scroll.add_child(form)
	Style.title(form,"Правила выбранной карьеры",21,Style.ACCENT)
	check(form,"unlimited_money","Бесконечные деньги")
	check(form,"police","Полиция и розыск")
	check(form,"invincible_player","Бессмертие игрока")
	note(form,tr("Бесконечные деньги или бессмертие игрока приостанавливают достижения и их прогресс."))
	check(form,"invincible_car","Неуязвимость машины игрока")
	check(form,"infinite_fuel","Бесконечный бензин у игрока")
	note(form,"Неуязвимость не ремонтирует уже сломанную машину. Бесконечный бензин позволяет ехать даже с пустым баком; фактический запас не меняется.")
	number(form,"npc_limit","Максимум прохожих",0,64,1)
	number(form,"npc_range","Дальность активности NPC, м",0,180,10)
	number(form,"traffic_limit","Максимум машин трафика",0,80,1)
	note(form,"Дальность 0 — автоматически. Машины 0 — по профилю графики. Лимит прохожих не затрагивает сюжетных персонажей и футболистов.")
	Style.title(form,"Локальная сеть",21,Style.ACCENT)
	check(form,"lan_enabled","Разрешить игру по Wi-Fi")
	check(form,"public_room","Показывать комнату в локальном списке")
	number(form,"max_players","Игроков вместе с хостом",2,4,1)
	note(form,"В общей комнате действуют правила хоста. Скрытая комната доступна по IP. Изменения вступают в силу при следующем входе в мир.")
	var error = Style.title(form,"",14,Color("ffb3a2"))
	confirmed.connect(func():
		if Session.save_world_options(career_id,values)==OK: queue_free()
		else: error.text = "Не удалось сохранить настройки. Попробуйте ещё раз.")
	canceled.connect(queue_free)
	popup_centered(Vector2i(540,540))

func note(form: Control,caption: String) -> void:
	var label = Label.new(); label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 400
	label.add_theme_font_size_override("font_size",14); label.add_theme_color_override("font_color",Style.SOFT)
	label.text = caption; form.add_child(label)

func check(form: Control,key: String,caption: String) -> void:
	var widget = CheckButton.new(); widget.name = key; widget.text = caption
	widget.button_pressed = values[key]; widget.custom_minimum_size.y = 42
	form.add_child(widget); widget.toggled.connect(func(on): values[key] = on)

func number(form: Control,key: String,caption: String,minimum: int,maximum: int,step: int) -> void:
	var row = HBoxContainer.new(); form.add_child(row)
	var label = Style.title(row,caption,16,Style.INK); label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var widget = SpinBox.new(); widget.name = key; widget.min_value = minimum; widget.max_value = maximum
	widget.step = step; widget.value = values[key]; widget.custom_minimum_size = Vector2(110,42)
	row.add_child(widget); widget.value_changed.connect(func(value): values[key] = int(value))
