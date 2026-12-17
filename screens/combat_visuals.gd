extends RefCounted

const ROOT := "res://assets/ui/combat/"
const BRASS := Color("#a98d5c")
const GOLD := Color("#d8be84")
const READY_GOLD := Color("#e8c872")
const IRON := Color("#161b26")
const PANEL := Color("#0e121a")
const CRIMSON := Color("#a84349")

const ICON_FILES := {
	"fire": "fluffy-flame.svg", "ice": "snowflake-1.svg",
	"wind": "tornado-discs.svg", "lightning": "focused-lightning.svg",
	"rend": "flame-claws.svg", "bulwark": "energy-shield.svg",
	"breaker": "hammer-drop.svg", "overdrive": "lightning-shadow.svg",
	"acid": "acid-blob.svg", "flare": "fire-bomb.svg",
	"shrapnel": "fragmented-sword.svg", "ward": "magic-shield.svg",
	"dash": "sprint.svg", "parry": "spinning-sword.svg",
	"frey_tactical": "comet-spark.svg", "frey_ultimate": "star-swirl.svg",
	"kyle_tactical": "black-hole-bolas.svg", "kyle_ultimate": "explosion-rays.svg",
	"shirou_tactical": "cauldron.svg", "shirou_ultimate": "spark-spirit.svg",
}

static var _icons: Dictionary = {}


static func icon(id: String) -> Texture2D:
	if not ICON_FILES.has(id):
		return null
	if not _icons.has(id):
		var path: String = ROOT + String(ICON_FILES[id])
		_icons[id] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _icons[id] as Texture2D


static func skill_icon(character: String, index: int) -> Texture2D:
	if index == 0:
		return icon("dash")
	if index == 1:
		return icon("parry")
	return icon(character + ("_tactical" if index == 2 else "_ultimate"))


static func bevel(rect: Rect2, cut: float) -> PackedVector2Array:
	var a := rect.position
	var b := rect.end
	return PackedVector2Array([a + Vector2(cut, 0), Vector2(b.x - cut, a.y),
		Vector2(b.x, a.y + cut), Vector2(b.x, b.y - cut),
		Vector2(b.x - cut, b.y), Vector2(a.x + cut, b.y),
		Vector2(a.x, b.y - cut), Vector2(a.x, a.y + cut)])


static func draw_square(canvas: Control, rect: Rect2, active: bool, accent: Color) -> void:
	var outer := bevel(rect, minf(rect.size.x, rect.size.y) * 0.15)
	var inner := bevel(rect.grow(-2.5), minf(rect.size.x, rect.size.y) * 0.10)
	canvas.draw_colored_polygon(outer, Color("#29251f"))
	canvas.draw_polyline(outer + PackedVector2Array([outer[0]]), GOLD if active else BRASS, 1.6 if active else 1.2, true)
	canvas.draw_colored_polygon(inner, IRON if active else PANEL)
	canvas.draw_polyline(inner + PackedVector2Array([inner[0]]), BRASS.darkened(0.48), 1.0, true)
	if active:
		canvas.draw_rect(Rect2(rect.position + Vector2(8, 3), Vector2(rect.size.x - 16, 1)), Color(accent, 0.62))


static func draw_round(canvas: Control, center: Vector2, radius: float, active: bool,
		pressed: bool = false, ultimate: bool = false) -> void:
	var r := radius * (0.95 if pressed else 1.0)
	canvas.draw_circle(center, r, Color("#29251f"))
	canvas.draw_circle(center, r - 3.0, IRON if active else PANEL)
	canvas.draw_circle(center - Vector2(0.0, r * 0.15), r * 0.44,
		Color(GOLD.r, GOLD.g, GOLD.b, 0.12 if active or pressed else 0.04))
	var rim := READY_GOLD if pressed or (ultimate and active) else (GOLD if active else BRASS)
	canvas.draw_arc(center, r, 0.0, TAU, 40, rim, 2.2 if active else 1.7, true)
	canvas.draw_arc(center, r - 3.5, 0.0, TAU, 40, BRASS.darkened(0.48), 1.2, true)
	canvas.draw_arc(center, r - 6.0, PI * 1.08, PI * 1.92, 16,
		Color(GOLD.r, GOLD.g, GOLD.b, 0.48 if active else 0.23), 1.0, true)
	if ultimate:
		canvas.draw_arc(center, r - 7.5, PI * 0.10, PI * 0.90, 18,
			READY_GOLD if active else CRIMSON, 1.4, true)


static func draw_icon(canvas: Control, texture: Texture2D, rect: Rect2, tint: Color) -> void:
	if texture != null:
		canvas.draw_texture_rect(texture, rect, false, tint)
