extends CanvasLayer

const Data = preload("res://game_story_data.gd")
const Settings = preload("res://game_settings.gd")
var story: Node3D
var heading: Label
var objective: Label
var status: Label
var details: Label
var picker: OptionButton
var action: Button
var pause_button: Button
var retry_button: Button
var abandon_button: Button
var panel: PanelContainer
var last_progress = -1

func install(owner_story: Node3D) -> void:
	story = owner_story
	layer = 9
	var phone: Control = story.world.hud.phone
	phone.add_app(phone.find_child("App_map",true,false).get_parent(),"story","◇\nСюжет",Color("73572e"))
	var page: VBoxContainer = phone.add_page(phone.pages.home.get_parent(),"story")
	phone.label(page,Data.TITLE,24,Color("ffdfa0"))
	details = phone.label(page,"",16,Color("dce8ed"))
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	picker = OptionButton.new()
	picker.name = "StoryChapters"
	picker.custom_minimum_size.y = 38
	page.add_child(picker)
	for chapter in Data.CHAPTERS: picker.add_item(chapter.name)
	picker.item_selected.connect(func(_index): describe())
	action = phone.button(page,"Начать миссию",true)
	action.name = "StartStoryMission"
	action.pressed.connect(func(): story.start(picker.selected))
	retry_button = phone.button(page,"Повторить с контрольной точки")
	retry_button.name = "RetryStoryCheckpoint"
	retry_button.pressed.connect(story.retry)
	pause_button = phone.button(page,"Отложить миссию")
	pause_button.pressed.connect(story.pause_mission)
	abandon_button = phone.button(page,"Прервать миссию")
	abandon_button.pressed.connect(story.abandon)
	var note: Label = phone.label(page,"Прогресс общий для семьи и сохраняется в текущей карьере. Сюжетное оружие выдаётся на время.",13,Color("a6bfbd"))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var root = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	panel = PanelContainer.new()
	root.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	panel.offset_left = 405
	panel.offset_right = -248
	panel.offset_top = 22
	panel.offset_bottom = 105
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel",Settings.panel())
	var stack = VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(stack)
	heading = Settings.title(stack,"",17,Color("f6cf8c"))
	objective = Settings.title(stack,"",15,Color("edf2ef"))
	objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status = Settings.title(stack,"",14,Color("efb793"))
	panel.hide()
	refresh()

func describe() -> void:
	if picker.selected<0: return
	var chapter: Dictionary = Data.CHAPTERS[picker.selected]
	details.text = Data.text(chapter.summary,story.world.family.other_id())+"\nНаграда: "+story.format_money(int(chapter.reward)*story.reward_scale())
	if (story.paid_bits & (1<<picker.selected))!=0:
		details.text=tr(chapter.summary)+"\n"+tr("Награда уже получена")
	if story.chapter>=0: details.text += "\n"+story.journal_status()
	elif picker.selected==3 and story.outcome>=0:
		details.text+="\n\n"+tr("Итог расследования")+"\n"+tr(Data.OUTCOMES[story.outcome])

func refresh() -> void:
	if picker==null: return
	if last_progress!=story.completed:
		last_progress = story.completed
		for index in Data.CHAPTERS.size(): picker.set_item_disabled(index,index>story.completed)
		picker.select(mini(story.completed,Data.CHAPTERS.size()-1))
	if story.chapter>=0: picker.select(story.chapter)
	picker.disabled = story.chapter>=0
	action.text = "Продолжить" if story.chapter>=0 else ("Повторить миссию" if picker.selected<story.completed else "Начать миссию")
	action.disabled = not story.prepared or not story.enabled or not story.local_chapter()
	retry_button.visible = story.failed
	pause_button.visible = story.chapter>=0 and not story.suspended and not story.failed
	abandon_button.visible = story.chapter>=0
	describe()
	panel.visible = story.chapter>=0 and not story.suspended and not story.cinema.running
	if story.failed:
		panel.show()
		heading.text = "МИССИЯ ПРЕРВАНА"
		objective.text = story.failure_reason
		status.text = "F · повторить с контрольной точки / Телефон · Сюжет"
	elif story.chapter>=0:
		heading.text = tr(Data.CHAPTERS[story.chapter].name).to_upper()
		objective.text = story.objective_text()
		status.text = story.status_text()
