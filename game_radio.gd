extends AudioStreamPlayer

const TALK = 3
const STATIONS = ["Выключено","Берег FM","Ночной эфир","Ocean Talk"]
const FREQUENCIES = ["","92.4 FM","106.2 FM","98.7 FM"]
const MUSIC = ["","res://assets/audio/coast_fm.wav","res://assets/audio/night_fm.wav"]
const EPISODES = [
	["Tides and Currents","res://assets/audio/noaa_tides_currents.mp3"],
	["Coral Bleaching","res://assets/audio/noaa_coral_bleaching.mp3"],
]
var station = 0
var last_station = TALK
var tuned = false
var tracks: Dictionary = {}
var episode = 0
var episode_position = 0.0

func _ready() -> void:
	if AudioServer.get_bus_index(&"Music")>=0: bus = &"Music"
	volume_db = -18.0
	finished.connect(advance_episode)

func next_station() -> int:
	return station%(STATIONS.size()-1)+1

func power_station() -> int:
	return last_station if station==0 else 0

func tune(index: int) -> void:
	index = clampi(index,0,STATIONS.size()-1)
	if index==station:
		return
	if station==TALK and playing:
		episode_position = get_playback_position()
	stop()
	station = index
	if station!=0:
		last_station = station
	stream = null
	sync(tuned)

func sync(in_vehicle: bool) -> void:
	tuned = in_vehicle
	if not in_vehicle or station==0:
		stream_paused = true
		return
	if stream==null:
		stream = station_recording()
	if stream!=null:
		stream_paused = false
		if not playing:
			play(episode_position if station==TALK else 0.0)

func station_recording() -> AudioStream:
	var is_talk = station==TALK
	var path: String = EPISODES[episode][1] if is_talk else MUSIC[station]
	if not tracks.has(path):
		tracks[path] = AudioStreamMP3.load_from_file(ProjectSettings.globalize_path(path)) if is_talk else looping_wave(path)
	volume_db = -12.0 if is_talk else -18.0
	return tracks[path]

func advance_episode() -> void:
	if station!=TALK:
		return
	episode = (episode+1)%EPISODES.size()
	episode_position = 0.0
	stream = null
	sync(tuned)

func station_name() -> String:
	if station==0:
		return "Магнитола выключена"
	return "%s · %s" % [FREQUENCIES[station],STATIONS[station]]

func program_name() -> String:
	return "NOAA · "+EPISODES[episode][0] if station==TALK else ""

static func looping_wave(path: String) -> AudioStreamWAV:
	if not ResourceLoader.exists(path):
		return null
	var recording = load(path).duplicate() as AudioStreamWAV
	recording.loop_mode = AudioStreamWAV.LOOP_FORWARD
	recording.loop_begin = 0
	recording.loop_end = roundi(recording.get_length()*recording.mix_rate)
	return recording
