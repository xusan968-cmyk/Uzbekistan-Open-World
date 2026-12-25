extends AudioStreamPlayer
## One pre-rendered take at a time. Voices follow the two roles even when heroes swap.
const Session = preload("res://game_session.gd")
const ROOT = "res://assets/voices/ru/"

static func filename(actor: String, text: String, family) -> String:
	var who: String
	match actor.get_slice(" · ",0):
		"Игрок": who = family.active
		"Семья": who = family.other_id()
		"Рустам": who = "rustam"
		"Надира": who = "nadira"
		_: return ""
	return ROOT + who + "_" + text.sha256_text().left(16) + ".ogg"

func silence() -> void:
	stop()
	stream = null

func say(line: Array, family) -> float:
	silence()
	if Session.story_volume <= 0 or line[2] == "epilogue": return 0.0
	var path := filename(line[0],line[1],family)
	if path.is_empty() or not ResourceLoader.exists(path): return 0.0
	stream = load(path) as AudioStream
	if stream == null: return 0.0
	volume_db = linear_to_db(Session.story_volume / 100.0)
	play()
	return stream.get_length()
