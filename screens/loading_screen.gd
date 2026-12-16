extends Control

## Shown between the menu and a run: loads the target scene on a background thread while
## LOADING, the four element sigils, a progress bar and a tip animate, then hands over.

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
var _done: bool = false
var _tip: String = ""


func _ready() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip = TIPS[randi() % TIPS.size()]
	create_tween().tween_property(self, "_alpha", 1.0, FADE_IN_SEC)
	if ResourceLoader.load_threaded_request(target_path, "PackedScene") != OK:
		_fallback()


func _process(delta: float) -> void:
	_t += delta
	if not _done:
		var prog: Array = []
		var status := ResourceLoader.load_threaded_get_status(target_path, prog)
		if not prog.is_empty():
			_progress = maxf(_progress, float(prog[0]))
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			_progress = 1.0
			if _t >= MIN_SHOW_SEC:
				_finish()
		elif status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_fallback()
	queue_redraw()


func _finish() -> void:
	_done = true
	var scene := ResourceLoader.load_threaded_get(target_path) as PackedScene
	var tw := create_tween()
	tw.tween_property(self, "_alpha", 0.0, FADE_OUT_SEC)
	await tw.finished
	if scene != null:
		get_tree().change_scene_to_packed(scene)
	else:
		get_tree().change_scene_to_file(target_path)


func _fallback() -> void:
	# Threaded load unavailable or failed: load the plain blocking way rather than hang here
	_done = true
	get_tree().change_scene_to_file.call_deferred(target_path)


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
