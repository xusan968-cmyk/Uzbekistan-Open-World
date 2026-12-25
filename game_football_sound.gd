extends RefCounted
static var cache: Dictionary = {}
static func sample(whistle: bool) -> AudioStreamWAV:
	if cache.has(whistle): return cache[whistle]
	var rate = 22050
	var count = int(rate*(.38 if whistle else .13))
	var data = PackedByteArray(); data.resize(count*2)
	var random = RandomNumberGenerator.new(); random.seed = 99144
	for i in count:
		var t = float(i)/rate
		var envelope = sin(PI*float(i)/count)*exp(-t*(2.5 if whistle else 25))
		var signal_value = sin(TAU*(2450+45*sin(t*40))*t)*.35 if whistle else (sin(TAU*85*t)*.75+random.randf_range(-.25,.25))
		data.encode_s16(i*2,roundi(clampf(signal_value*envelope,-1,1)*24000))
	var stream = AudioStreamWAV.new(); stream.format = AudioStreamWAV.FORMAT_16_BITS; stream.mix_rate = rate; stream.data = data
	cache[whistle] = stream
	return stream
