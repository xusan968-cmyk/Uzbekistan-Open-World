extends ColorRect
const UI=preload("res://game_settings.gd")
const TIERS=["Начальное","Среднее","Сложное","Секретное"]
const COLOURS=[Color("66d7b0"),Color("7bbeff"),Color("ffbe73"),Color("cba2ff")]
var slot:String
var awards
var list:VBoxContainer
var tabs=[]
var meter:ProgressBar
var summary:Label
var scroll:ScrollContainer

class Medal extends Control:
	var tint:Color
	var earned:bool
	func _init(col:Color,done:bool):
		tint=col
		earned=done
		custom_minimum_size=Vector2(46,46)
		mouse_filter=MOUSE_FILTER_IGNORE
	func _draw():
		var center=size*.5
		var fill=tint if earned else Color("63758d")
		draw_circle(center,20,Color(fill,.13))
		draw_arc(center,19,0,TAU,40,fill,1.5,true)
		if earned:
			var star=PackedVector2Array()
			for i in 10:star.append(center+Vector2.UP.rotated(i*PI/5.)*(13 if i%2==0 else 6))
			draw_colored_polygon(star,fill)
		else:
			draw_arc(center+Vector2.UP*2,5,PI,TAU,16,fill,2,true)
			draw_rect(Rect2(center-Vector2(8,2),Vector2(16,11)),fill)
			draw_circle(center+Vector2.DOWN*3,2,Color("192739"))

func open(id:String,arcade:bool):
	name="AchievementBook"
	slot=id
	awards=get_node("/root/FfcAwards")
	color=Color("040b16e8")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel=PanelContainer.new()
	panel.add_theme_stylebox_override("panel",UI.panel())
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.anchor_left=.12;panel.anchor_right=.88;panel.anchor_top=.052;panel.anchor_bottom=.948
	var box=VBoxContainer.new()
	panel.add_child(box)
	box.add_theme_constant_override("separation",10)
	var head=HBoxContainer.new()
	box.add_child(head)
	UI.title(head,tr("Достижения"),26,UI.INK).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	summary=UI.title(head,"",18,UI.ACCENT)
	head.add_theme_constant_override("separation",18)
	var close=UI.button(head,"×")
	close.name="CloseBook"
	close.custom_minimum_size.x=48
	close.size_flags_horizontal=Control.SIZE_SHRINK_END
	close.pressed.connect(queue_free)
	close.grab_focus()
	if not slot.is_empty() and awards.blocked(UI.Session.world_options_for(slot)):
		var warning=UI.title(box,tr("Достижения приостановлены. Отключите бесконечные деньги и бессмертие в настройках мира."),14,Color("ffbc88"))
		warning.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var row=HBoxContainer.new()
	box.add_child(row)
	for caption in ["Карьеры","Мини-игры"]:
		var b=UI.button(row,tr(caption))
		b.pressed.connect(select.bind(tabs.size()))
		tabs.append(b)
	meter=ProgressBar.new()
	meter.show_percentage=false
	var fill=StyleBoxFlat.new()
	fill.bg_color=UI.ACCENT
	fill.set_corner_radius_all(3)
	meter.add_theme_stylebox_override("fill",fill)
	meter.custom_minimum_size.y=5
	box.add_child(meter)
	scroll=ScrollContainer.new()
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	list=VBoxContainer.new()
	list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation",6)
	scroll.add_child(list)
	select(1 if arcade else 0)

func select(index:int):
	for i in 2:
		tabs[i].disabled=i==index
		tabs[i].add_theme_color_override("font_disabled_color",UI.ACCENT)
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	scroll.scroll_vertical=0
	var group="career" if index==0 else "arcade"
	var total=0
	var done=0
	for id in awards.BOOK:
		var data=awards.BOOK[id]
		if data.group!=group:continue
		var amount=awards.count(id,slot)
		total+=1
		if amount>=data.goal:done+=1
		card(id,data,amount)
	meter.max_value=maxi(total,1)
	meter.value=done
	summary.text="%d / %d"%[done,total]
	summary.text=UI.Session.nickname.left(18)+"   ·   "+summary.text

func card(id:String,data:Dictionary,amount:int):
	var earned=amount>=data.goal
	var secret=data.tier==3 and not earned
	var tint=COLOURS[data.tier]
	var panel=PanelContainer.new()
	panel.name=id
	var style=StyleBoxFlat.new()
	style.bg_color=Color("223748") if earned else Color("182637")
	style.set_content_margin_all(11)
	style.set_corner_radius_all(7)
	style.border_width_left=3
	style.border_color=tint if earned else Color("31465a")
	panel.add_theme_stylebox_override("panel",style)
	list.add_child(panel)
	var row=HBoxContainer.new()
	row.add_theme_constant_override("separation",14)
	panel.add_child(row)
	row.add_child(Medal.new(tint,earned))
	var body=VBoxContainer.new()
	body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.add_child(body)
	var title=UI.title(body,"???" if secret else tr(data.title),18,UI.INK)
	title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var task=UI.title(body,tr(data.clue if secret else data.task),15,Color("b1c4d4"))
	task.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var detail=tr(TIERS[data.tier])
	if data.goal>1:detail+="\n%d / %d"%[amount,data.goal]
	UI.title(row,detail,14,tint).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT

func _input(event):
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and event.keycode==KEY_BACK):
		get_viewport().set_input_as_handled()
		queue_free()
