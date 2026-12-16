extends Node

static var impact: AudioStreamWAV
var _hit: AudioStreamPlayer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("screen_audio")
	if impact == null:
		impact = _render_click()
	_hit = AudioStreamPlayer.new()
	_hit.bus = &"SFX"
	_hit.stream = impact
	add_child(_hit)


func cue() -> void:
	_hit.play()


static func _render_click() -> AudioStreamWAV:
	var rate := 16000
	var samples := 1440
	var pcm := PackedByteArray()
	pcm.resize(samples * 2)
	for i in range(samples):
		var t := float(i) / rate
		var note := sin(TAU * (210.0 - 580.0 * t) * t) * sin(PI * i / samples) * 0.15
		pcm.encode_s16(i * 2, roundi(note * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.data = pcm
	return stream
