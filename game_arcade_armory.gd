extends CanvasLayer
const S=preload("res://game_settings.gd")
const STOCK={1:0,2:400,3:650,4:900,5:1200,6:1800}
var world: Node3D
var panel: PanelContainer
var balance: Label
var items: Dictionary={}
var open_button: Button
var utility_buttons: Dictionary={}
func install(game: Node3D) -> void:
	world=game; layer=48
	var root=Control.new(); add_child(root); root.mouse_filter=Control.MOUSE_FILTER_IGNORE; root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	open_button=Button.new(); open_button.text="СНАРЯЖЕНИЕ" if world.touch_controls.mobile else "B · СНАРЯЖЕНИЕ"; root.add_child(open_button); open_button.position=Vector2(24,350); open_button.size=Vector2(195,42); open_button.pressed.connect(open)
	panel=PanelContainer.new(); root.add_child(panel); panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left=-300; panel.offset_right=300; panel.offset_top=-280; panel.offset_bottom=280; panel.add_theme_stylebox_override("panel",S.panel())
	var stack=VBoxContainer.new(); stack.add_theme_constant_override("separation",12); panel.add_child(stack)
	S.title(stack,"СНАРЯЖЕНИЕ",26,S.ACCENT); balance=S.title(stack,"",17,S.SOFT)
	var scroll=ScrollContainer.new();scroll.custom_minimum_size.y=340;stack.add_child(scroll);scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var stock=VBoxContainer.new();stock.size_flags_horizontal=Control.SIZE_EXPAND_FILL;stock.add_theme_constant_override("separation",8);scroll.add_child(stock)
	for slot in STOCK:
		var row=HBoxContainer.new(); stock.add_child(row)
		var title=S.title(row,world.weapons.ITEMS[slot].name,17,S.INK); title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var b=S.button(row,""); b.custom_minimum_size.x=175; b.pressed.connect(func(): world.buy_weapon(slot); refresh()); items[slot]=b
	for id in preload("res://game_arcade_utilities.gd").STOCK:
		var row=HBoxContainer.new();stock.add_child(row);var entry=preload("res://game_arcade_utilities.gd").STOCK[id]
		var label=S.title(row,entry.name,16,S.INK);label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var b=S.button(row,"$%d"%entry.price);b.custom_minimum_size.x=175;b.pressed.connect(func():world.buy_utility(id);refresh());utility_buttons[id]=b
	S.title(stack,"Покупайте снаряжение в начале раунда.\nНажмите на оружие, чтобы выбрать его." if world.touch_controls.mobile else "Покупайте снаряжение в начале раунда.\n1–6 — выбрать оружие · R — перезарядить",14,S.SOFT)
	S.button(stack,"В бой").pressed.connect(close); panel.hide()
func refresh() -> void:
	open_button.visible=world.player.health>0 and not world.finished
	if not panel.visible: return
	balance.text="Баланс: $%d    ·    Покупка: %d с"%[world.match_cash,ceili(world.buy_left)]
	for slot in items:
		var owned=slot in world.match_owned
		items[slot].text=("В руках" if world.weapons.selected==slot else "Выбрать") if owned else "$%d"%STOCK[slot]
		items[slot].disabled=(owned and world.weapons.selected==slot) or (not owned and (world.buy_left<=0 or world.match_cash<STOCK[slot]))
	if world.utilities!=null:
		for id in utility_buttons:
			utility_buttons[id].disabled=not world.utilities.can_buy(world.player,id)
			utility_buttons[id].text=("%d брони"%world.player.body_armor if id==100 else "×%d"%world.utilities.inventory(world.player)[id-101])+" · $%d"%preload("res://game_arcade_utilities.gd").STOCK[id].price
func open() -> void:
	if world.finished: return
	panel.show(); world.weapons.release_trigger(); world.fire_held=false; world.set_shooter_aim(false); world.touch_controls.clear(); refresh(); world.sync_mouse()
func close() -> void:
	panel.hide(); world.sync_mouse()
