extends AudioStreamPlayer

const Radio = preload("res://game_radio.gd")
const PATH = "res://assets/audio/police_%s.wav"
static var loops: Dictionary = {}

var previous_level = 0
var was_searching = false
var cooldown = 0.0
var pending = ""
var last_call = ""

func _ready() -> void:
	volume_db = -15.0

static func siren_loop(fast: bool) -> AudioStreamWAV:
	if not loops.has(fast):
		loops[fast] = Radio.looping_wave(PATH % ("yelp" if fast else "wail"))
	return loops[fast]

func update(level: int, unseen_for: float, delta: float) -> void:
	var searching = unseen_for>1.7
	if level==0 and previous_level>0:
		stop()
		pending = "clear"
		cooldown = .24
	elif level>0:
		if previous_level==0:
			if playing:
				stop()
			pending = "respond"
			cooldown = .08
		elif level>previous_level:
			pending = "backup"
		elif searching and not was_searching:
			pending = "search"
		elif not searching and was_searching:
			pending = "contact"
	previous_level = level
	was_searching = searching and level>0
	cooldown = maxf(0,cooldown-delta)
	if not pending.is_empty() and not playing and cooldown<=0:
		dispatch(pending)
		pending = ""

func dispatch(key: String) -> void:
	var path = PATH % key
	if not ResourceLoader.exists(path):
		return
	stream = load(path)
	last_call = key
	cooldown = 4.4
	play()
