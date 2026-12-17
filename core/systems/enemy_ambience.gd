extends Node

## Occasional creature sounds from live mobs so the dark feels inhabited: one random nearby enemy voices itself
## every few seconds, positioned in the world so distant mobs sound quieter, kept well under music and combat.

const MIN_GAP_SEC: float = 2.4
const MAX_GAP_SEC: float = 5.5
const MAX_VOICES: int = 2 # never more than two creature sounds overlapping
const HEAR_RADIUS: float = 950.0
const MIN_RADIUS: float = 90.0 # skip mobs already on top of the player: combat sounds own that space
const BASE_DB: float = -15.0
const LIB := "res://assets/audio/"
# Per mob: sound files and a pitch range. Human grunts pitched far down read as snarls and growls.
const VOICES: Dictionary = {
	"thrall": [["Environment/gurgling.wav", "Combat and Gore/squelching_2.wav", "Combat and Gore/squelching_4.wav"], Vector2(0.6, 0.8)],
	"rift_hound": [["Human/man_2.wav", "Human/man_5.wav", "Human/man_8.wav"], Vector2(0.45, 0.58)],
	"acolyte": [["Other/ghost_long.wav"], Vector2(0.8, 1.0)],
	"weaver": [["Other/ghost_long.wav", "Environment/gurgling.wav"], Vector2(0.5, 0.66)],
}

static var _shared_streams: Dictionary = {} # mob id -> Array[AudioStream]
var _streams: Dictionary = {} # mob id -> Array[AudioStream]
var _voices: Array[AudioStreamPlayer2D] = []
var _timer: float = 3.0


func _ready() -> void:
	if _shared_streams.is_empty():
		for mob_id in VOICES:
			var list: Array = []
			for rel in VOICES[mob_id][0]:
				if ResourceLoader.exists(LIB + rel):
					var s := load(LIB + rel) as AudioStream
					if s != null:
						list.append(s)
			_shared_streams[mob_id] = list
	_streams = _shared_streams
	for i in range(MAX_VOICES):
		var v := AudioStreamPlayer2D.new()
		v.bus = &"SFX"
		v.max_distance = HEAR_RADIUS * 1.15
		v.attenuation = 1.6
		add_child(v)
		_voices.append(v)


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = randf_range(MIN_GAP_SEC, MAX_GAP_SEC)
	var voice: AudioStreamPlayer2D = null
	for v in _voices:
		if not v.playing:
			voice = v
			break
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if voice == null or player == null or player.get("is_dead") == true:
		return
	# Reservoir-pick one random mob within earshot
	var picked: EnemyBase = null
	var seen: int = 0
	for node in get_tree().get_nodes_in_group("enemies"):
		var e := node as EnemyBase
		if e == null or e.is_boss or e._is_dead or not _streams.has(e.visual_id) or (_streams[e.visual_id] as Array).is_empty():
			continue
		var d: float = e.global_position.distance_to(player.global_position)
		if d < MIN_RADIUS or d > HEAR_RADIUS:
			continue
		seen += 1
		if randi() % seen == 0:
			picked = e
	if picked == null:
		return
	var list: Array = _streams[picked.visual_id]
	var pitch: Vector2 = VOICES[picked.visual_id][1]
	voice.stream = list[randi() % list.size()]
	voice.pitch_scale = randf_range(pitch.x, pitch.y)
	voice.volume_db = BASE_DB + randf_range(-2.5, 1.0)
	voice.global_position = picked.global_position
	voice.play()
