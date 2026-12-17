extends Control

## Shown between the menu and a run: loads the target scene, plus the scenes the arena would otherwise load
## itself once it starts, one per frame while LOADING, the four element sigils, a progress bar and a tip animate.
## Then it builds the arena behind a dark cover, so its first-frame setup never shows as an empty screen.

const ARENA := "res://core/game_arena.tscn"
const MIN_SHOW_SEC: float = 1.0 # so it never just flashes past on fast machines
const FADE_IN_SEC: float = 0.25
const FADE_OUT_SEC: float = 0.35
const SIGIL_STEP_SEC: float = 0.55 # each element takes the spotlight this long
const BG := Color("#07060b")
const BONE := Color("#DFD8CA")
const MUTED := Color(0.62, 0.59, 0.66)
const ELEMENTS: Array = [
	["FIRE", Color("#ff7a3a")],
	["ICE", Color("#7fd8ff")],
	["WIND", Color("#7fffc0")],
	["LIGHTNING", Color("#ffe55a")],
]
const TIPS: Array[String] = [
	"A perfect parry restores Guard and staggers a lunging Rift Hound.",
	"Fully charged attacks share one cooldown, so pick your moment.",
	"Elites knit back together if you leave them alone. Commit to the kill.",
	"Weavers and elites always survive the first hit, however strong it is.",
	"Switching between left and right click takes a beat. Plan your openings.",
	"Every level grants a blessing. Gather the XP gems your foes leave behind.",
]

static var target_path: String = ARENA

var _t: float = 0.0
var _alpha: float = 0.0 # content fade; the dark backdrop always stays opaque
var _progress: float = 0.0
var _loaded_scene: PackedScene = null
var _load_started: bool = false
var _queue: Array[String] = [] # still to load, one per frame
var _queued_total: int = 1
var _held: Array[Resource] = [] # kept referenced so the arena's own load() calls hit the cache
var _done: bool = false
var _tip: String = ""


func _ready() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip = TIPS[randi() % TIPS.size()]
	create_tween().tween_property(self, "_alpha", 1.0, FADE_IN_SEC)


func _process(delta: float) -> void:
	_t += delta
	if not _done:
		# Load on the main thread once the screen has faded in so nested GDScript preloads
		# never hit Godot 4's worker-thread preload race (and Web single-threaded builds match Desktop).
		if not _load_started and _t >= FADE_IN_SEC:
			_load_started = true
			_loaded_scene = ResourceLoader.load(target_path) as PackedScene
			_queue = _scenes_loaded_at_start(target_path)
			_queued_total = _queue.size() + 1
		elif _load_started and not _queue.is_empty():
			var res: Resource = ResourceLoader.load(_queue.pop_front())
			if res != null:
				_held.append(res)
		var loaded: float = float(_queued_total - _queue.size()) / float(_queued_total) if _load_started else 0.0
		_progress = maxf(_progress, minf(loaded, clampf(_t / MIN_SHOW_SEC, 0.0, 1.0)))
		if _load_started and _queue.is_empty() and _t >= MIN_SHOW_SEC:
			_progress = 1.0
			_finish()
	queue_redraw()


## Scene paths the target's script loads by itself in _ready (its *_PATH string constants), so they load here
## instead of after the handover.
static func _scenes_loaded_at_start(path: String) -> Array[String]:
	var out: Array[String] = []
	var root_script: Script = load(path.get_basename() + ".gd") as Script if ResourceLoader.exists(path.get_basename() + ".gd") else null
	if root_script == null:
		return out
	var consts: Dictionary = root_script.get_script_constant_map()
	for key in consts:
		var value: Variant = consts[key]
		if String(key).ends_with("_PATH") and value is String and String(value).ends_with(".tscn") and ResourceLoader.exists(value):
			out.append(value)
	return out


func _finish() -> void:
	_done = true
	var tw := create_tween()
	tw.tween_property(self, "_alpha", 0.0, FADE_OUT_SEC)
	await tw.finished
	if _loaded_scene == null:
		get_tree().change_scene_to_file(target_path)
		return
	# A plain scene change leaves one frame with no scene at all. Instead the arena is built right here, under a
	# backdrop-coloured cover that outlives this screen and fades once the arena has drawn its first frames.
	var tree: SceneTree = get_tree()
	var cover := CanvasLayer.new()
	cover.layer = 128
	cover.process_mode = Node.PROCESS_MODE_ALWAYS # still fades if the run opens paused
	var shade := ColorRect.new()
	shade.color = BG
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	cover.add_child(shade)
	tree.root.add_child(cover)
	var scene: Node = _loaded_scene.instantiate()
	tree.root.add_child(scene) # the arena's _ready runs now, behind the cover
	tree.current_scene = scene
	var reveal := cover.create_tween()
	reveal.tween_interval(0.12) # its first frames compile shaders; let those land under the cover
	reveal.tween_property(shade, "modulate:a", 0.0, FADE_OUT_SEC)
	reveal.tween_callback(cover.queue_free)
	queue_free()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BG)
	var font: Font = get_theme_font("font", "Label")
	var c := size * 0.5
	var a := _alpha

	var dots := ".".repeat(int(_t * 2.5) % 4)
	draw_string(font, Vector2(0.0, c.y - 64.0), "LOADING" + dots, HORIZONTAL_ALIGNMENT_CENTER, size.x, 34, Color(BONE, a))

	# Four sigils in a row; the spotlight walks along them, each glowing up then easing back
	var step := _t / SIGIL_STEP_SEC
	var active := int(step) % ELEMENTS.size()
	for i in range(ELEMENTS.size()):
		var col: Color = ELEMENTS[i][1]
		var phase := fposmod(step - float(i), float(ELEMENTS.size()))
		var glow := 0.0
		if phase < 1.0:
			glow = sin(phase * PI)
		var p := Vector2(c.x + (float(i) - 1.5) * 96.0, c.y + 8.0)
		draw_circle(p, 30.0 + 6.0 * glow, Color(col, 0.10 * glow * a))
		draw_arc(p, 24.0, 0.0, TAU, 40, Color(col, (0.25 + 0.75 * glow) * a), 2.0, true)
		_draw_sigil(i, p, Color(col.lerp(Color.WHITE, 0.35 * glow), (0.35 + 0.65 * glow) * a))
		draw_string(font, Vector2(p.x - 60.0, p.y + 46.0), String(ELEMENTS[i][0]), HORIZONTAL_ALIGNMENT_CENTER, 120.0, 11, Color(col, (0.2 + 0.8 * glow) * a))

	# Progress bar tinted by whichever element is lit
	var bar := Rect2(c.x - 170.0, c.y + 82.0, 340.0, 4.0)
	draw_rect(bar, Color(1, 1, 1, 0.08 * a))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * _progress, bar.size.y)), Color(ELEMENTS[active][1], 0.9 * a))

	draw_string(font, Vector2(0.0, c.y + 124.0), _tip, HORIZONTAL_ALIGNMENT_CENTER, size.x, 15, Color(MUTED, a))


func _draw_sigil(idx: int, p: Vector2, col: Color) -> void:
	match idx:
		0: # fire: a flame teardrop
			draw_colored_polygon(PackedVector2Array([
				p + Vector2(0, -15), p + Vector2(7, -3), p + Vector2(8, 6), p + Vector2(0, 13),
				p + Vector2(-8, 6), p + Vector2(-7, -3),
			]), col)
		1: # ice: a six-armed crystal
			for k in range(3):
				var d := Vector2.from_angle(PI / 3.0 * float(k) + PI / 2.0) * 13.0
				draw_line(p - d, p + d, col, 2.0, true)
			draw_circle(p, 3.0, col)
		2: # wind: three nested gusts
			for k in range(3):
				var r := 5.0 + 4.5 * float(k)
				draw_arc(p + Vector2(-2.0 + 1.5 * float(k), 0.0), r, -PI * 0.85, PI * 0.15, 14, col, 2.0, true)
		3: # lightning: a bolt
			draw_polyline(PackedVector2Array([
				p + Vector2(-4, -14), p + Vector2(4, -3), p + Vector2(-3, -1), p + Vector2(5, 14),
			]), col, 3.0, true)
