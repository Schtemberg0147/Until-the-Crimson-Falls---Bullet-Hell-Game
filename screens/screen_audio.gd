extends Node

static var ambience: AudioStreamWAV
static var impact: AudioStreamWAV
var _hit: AudioStreamPlayer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("screen_audio")
	if ambience == null:
		ambience = _render(true)
		impact = _render(false)
	var music := AudioStreamPlayer.new()
	music.bus = &"Music"
	music.stream = ambience
	add_child(music)
	music.play()
	_hit = AudioStreamPlayer.new()
	_hit.bus = &"SFX"
	_hit.stream = impact
	add_child(_hit)


func cue() -> void:
	_hit.play()


static func _render(loop: bool) -> AudioStreamWAV:
	var rate := 16000
	var samples := rate * 8 if loop else 1440
	var pcm := PackedByteArray()
	pcm.resize(samples * 2)
	for i in range(samples):
		var t := float(i) / rate
		var note := 0.0
		if loop:
			# A quiet minor drone with a slow fifth, all on exact loop periods.
			var breath := 0.55 - 0.45 * cos(TAU * t / 8.0)
			note = breath * (sin(TAU * 73.375 * t) + 0.34 * sin(TAU * 110.0 * t) + 0.17 * sin(TAU * 174.625 * t)) * 0.042
		else:
			note = sin(TAU * (210.0 - 580.0 * t) * t) * sin(PI * i / samples) * 0.15
		pcm.encode_s16(i * 2, roundi(note * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.data = pcm
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = samples
	return stream
