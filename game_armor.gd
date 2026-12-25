extends RefCounted
# Fictional game balance. Protection and penetration use the same point scale.
const MODELS = ["t90","abrams","ztq","leopard"]
const LABELS = ["Т-90М · СТ","M1A2 Abrams · СТ","ZTQ-15 · ЛТ","Leopard 2A6 · СТ"]
const SHORT = ["Т-90М","M1A2","ZTQ-15","Leo 2A6"]
const HEALTH = [395,490,325,405]
const POWER = [116,162,104,98]
const SECONDS = [3.45,5.4,1.,4.25]
const DISPERSION = [.005,.012,.0069,.004]
const MUZZLE = [4.15,3.30,3.85,4.91]
const SPEED = [13.,12.,20.,14.]
const VISION = [145.,135.,245.,190.]
const PUNCH = [115.,132.,122.,100.]
const SCOUT=2
const LEOPARD=3
const CLIP=5
const FULL_RELOAD=9.
const BOOST_RANGE=160.

static func penetration(model:int,metres:float)->int:
	if model!=LEOPARD:return int(PUNCH[model])
	return roundi(lerpf(PUNCH[model],164.,clampf(metres/BOOST_RANGE,0.,1.)))

static func damage_at(model:int,metres:float)->int:
	if model!=LEOPARD:return POWER[model]/2
	return roundi(lerpf(POWER[model]*.5,112.,clampf(metres/BOOST_RANGE,0.,1.)))

const RELOAD_LABEL = "%s  ·  %d ОЗ  ·  %s урон  ·  %s  ·  %d км/ч  ·  обзор %d м"
enum Zone { FRONT, LOWER, SIDE, REAR, TURRET, CHEEK, BUSTLE, ROOF, TRACK }
const PLATE = [
	[103,72,63,42,125,80,59,25,46],
	[121,85,76,49,145,94,61,27,52],
	[56,39,34,24,70,45,32,17,28],
	[97,70,58,40,128,76,52,25,43]
]
const ZONES = ["Лоб корпуса","Нижний лист","Борт","Корма","Лоб башни","Борт башни","Корма башни","Крыша","Ходовая"]

static func selected(tree: SceneTree) -> int:
	return clampi(int(tree.get_meta("ffc_armor",0)),0,MODELS.size()-1)

const SECONDARY=["Ракета","Пулемёт","Крюк","НУРС"]
const ABILITY=["Дым","Ремонт","Мины","Сбить гусеницы"]

static func picker(row: Control) -> OptionButton:
	var list=OptionButton.new()
	list.name="TankModel"
	list.fit_to_longest_item=false
	list.custom_minimum_size.x=162
	row.add_child(list)
	for i in MODELS.size():
		var title=str(TranslationServer.translate(LABELS[i]))
		var damage=str(damage_at(i,0.))
		if i==LEOPARD:damage+="–"+str(damage_at(i,BOOST_RANGE))
		var interval=TranslationServer.translate("%.1f с").replace("%.1f","%s") % str(SECONDS[i])
		if i==SCOUT:interval=TranslationServer.translate("%d × %d с / %d с") % [CLIP,SECONDS[i],FULL_RELOAD]
		var stats=TranslationServer.translate(RELOAD_LABEL) % [title,HEALTH[i],damage,interval,roundi(SPEED[i]*3.6),roundi(VISION[i])]
		stats+="   ·   "+str(TranslationServer.translate(SECONDARY[i]))+" + "+str(TranslationServer.translate(ABILITY[i]))
		list.add_item(stats)
		list.set_item_metadata(i,stats)
	var apply=func(i):
		row.get_tree().set_meta("ffc_armor",i)
		list.text=TranslationServer.translate(LABELS[i])
		list.tooltip_text=list.get_item_metadata(i)
	var id=selected(row.get_tree())
	list.select(id)
	apply.call(id)
	list.item_selected.connect(apply)
	return list

static func sizes(row:Control):
	var picker_size=OptionButton.new()
	row.add_child(picker_size)
	for n in [1,3,5]:picker_size.add_item("%d × %d"%[n,n],n)
	picker_size.select(picker_size.get_item_index(row.get_tree().get_meta("ffc_tank_team_size",3)))
	picker_size.item_selected.connect(func(i):row.get_tree().set_meta("ffc_tank_team_size",picker_size.get_item_id(i)))
