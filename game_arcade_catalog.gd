extends RefCounted

const MODES = {
	"race":{"title":"Кольцевые гонки","subtitle":"4 машины · 3 круга","accent":"ffbb54","background":"192336","hint":"W / S — газ и тормоз · A / D — руль · Пробел — дрифт · R — на трассу","path":"res://arcade/race.tscn"},
	"football":{"title":"Футбол","subtitle":"11 на 11 · выбор команды и позиции","accent":"75ddaa","background":"102c29","hint":"WASD — движение · ЛКМ — удар · ПКМ — пас · Q — просить пас · Пробел — подкат","path":"res://arcade/football.tscn"},
	"tank":{"title":"Танковый бой","subtitle":"Дуэль 1×1 · Команды 3×3 и 5×5","accent":"e8c88b","background":"2c2920","hint":"WASD — гусеницы · мышь — башня · ЛКМ — огонь · ПКМ — оптика · Shift — точное наведение","path":"res://arcade/tank.tscn"},
	"air":{"title":"Воздушный бой","subtitle":"Истребители · пулемёт и управляемые ракеты","accent":"8dcaff","background":"132a43","hint":"Мышь — направление полёта · W/S — тяга · ЛКМ — пулемёт · ПКМ — ракеты после захвата","path":"res://arcade/air.tscn"},
	"shooter":{"title":"Командная перестрелка","subtitle":"3 на 3 · до 5 побед · старт с пистолетом","accent":"f4a995","background":"30232b","hint":"WASD — движение · мышь — обзор · ЛКМ — огонь · ПКМ — прицел · R — перезарядка · V — вид","path":"res://arcade/shooter.tscn"}
}
const MOBILE_HINTS={
	"race":"Стик — руль · ↑ газ · ↓ тормоз · D дрифт · ↻ на трассу",
	"football":"Левый стик — движение · мяч — удар и пас · рука — просить пас · бутса — подкат",
	"tank":"Стик — ход · свайп — башня · снаряд — огонь · прицел — оптика",
	"air":"Левый стик — тяга и поворот · стрелки — вверх/вниз · круг — пулемёт · ракета — после захвата",
	"shooter":"Стик — движение · справа проведите пальцем — обзор · круг — огонь · прицел — наведение · стрелка — перезарядка"
}

static func from_path(path: String) -> String:
	for mode in MODES:
		if MODES[mode].path==path: return mode
	return ""

static func start(tree: SceneTree,mode: String) -> Error:
	if not MODES.has(mode): return ERR_INVALID_PARAMETER
	var lan=tree.root.get_node_or_null("FfcLan")
	if lan!=null: lan.close()
	return tree.root.get_node("FfcLoading").open(MODES[mode].path)
