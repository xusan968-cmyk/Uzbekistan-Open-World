extends RefCounted

const FINAL_LEVEL = 6
const UNLOCK_SECONDS = 18.0
const CONTACT_SECONDS = 4.0
const REQUIRED_INCIDENTS = 2

var time_at_five = 0.0
var contact_at_five = 0.0
var major_incidents = 0

func tick(level: int,delta: float,seen: bool) -> void:
	if level!=FINAL_LEVEL-1: return
	time_at_five += delta
	if seen:
		contact_at_five += delta

func report(level: int,major: bool) -> int:
	if level<FINAL_LEVEL-1: return level+1
	if level>=FINAL_LEVEL: return FINAL_LEVEL
	if major: major_incidents += 1
	if ready(): return FINAL_LEVEL
	return level

func ready() -> bool:
	return time_at_five>=UNLOCK_SECONDS and contact_at_five>=CONTACT_SECONDS and major_incidents>=REQUIRED_INCIDENTS

func reset() -> void:
	time_at_five = 0.0
	contact_at_five = 0.0
	major_incidents = 0

static func stars(level: int, searching: bool) -> String:
	if level==0: return "Розыска нет"
	return "★".repeat(level)+"☆".repeat(FINAL_LEVEL-level)+("  Поиск" if searching else ("  Тяжёлая техника" if level==FINAL_LEVEL else "  Погоня"))
