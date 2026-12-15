class_name BlessingIconRegistry
extends RefCounted

const ICON_DIR: String = "res://assets/ui/blessings/"
const ICON_SIZE: int = 64

# Matte-gold, gothic, and elemental palettes keyed by tree_id
const TREE_PALETTES: Dictionary = {
	"rapid_tempo": [Color("#1c1526"), Color("#f2c96b"), Color("#fff3c4")],
	"volley": [Color("#181a2b"), Color("#e8b84e"), Color("#a6e3ff")],
	"heavy_impact": [Color("#241418"), Color("#e86f38"), Color("#ffd07a")],
	"blade_reach": [Color("#1b1724"), Color("#d9d2e9"), Color("#ffe08a")],
	"projectile_fx": [Color("#16192c"), Color("#9a72ff"), Color("#7df2ff")],
	"swiftness": [Color("#132222"), Color("#56e8c8"), Color("#d6fff4")],
	"bulwark": [Color("#1d1822"), Color("#cfa85a"), Color("#fff0bd")],
	"orbitals": [Color("#1d162c"), Color("#c28cff"), Color("#ffe299")],
	"crit_exec": [Color("#261219"), Color("#f03e5a"), Color("#ffd95a")],
	"volatile_chain": [Color("#28131d"), Color("#ff5b73"), Color("#ffb35c")],
	"arcane_barrage": [Color("#171730"), Color("#8e9eff"), Color("#ffd98a")],
	"soul_harvest": [Color("#1a1326"), Color("#c95eff"), Color("#78f7ff")],
	"frey_fire": [Color("#2b1410"), Color("#ff6b2b"), Color("#ffe07d")],
	"frey_ice": [Color("#10202b"), Color("#5ce1ff"), Color("#e0faff")],
	"frey_wind": [Color("#10261e"), Color("#6effb8"), Color("#e2fff0")],
	"frey_lightning": [Color("#232010"), Color("#ffe853"), Color("#ffffff")],
	"kyle_rend": [Color("#101d2e"), Color("#38b6ff"), Color("#c7f0ff")],
	"kyle_bulwark": [Color("#161d29"), Color("#69b8ff"), Color("#ffd97d")],
	"kyle_breaker": [Color("#121a2e"), Color("#4f8cff"), Color("#a8f2ff")],
	"kyle_overdrive": [Color("#14192e"), Color("#5cd6ff"), Color("#ffe28a")],
	"shirou_acid": [Color("#122419"), Color("#6be85a"), Color("#d8ff8a")],
	"shirou_flare": [Color("#292112"), Color("#ffd24c"), Color("#fff7cc")],
	"shirou_shrapnel": [Color("#1e201a"), Color("#d4b46a"), Color("#ff9e66")],
	"shirou_ward": [Color("#132422"), Color("#4ce8b4"), Color("#f2d57e")],
	"synergy": [Color("#26142e"), Color("#ffd95a"), Color("#ff6be6")],
	"mastery": [Color("#221928"), Color("#ffd95a"), Color("#ffffff")],
}

static var _cache: Dictionary = {} # blessing_id -> Texture2D


static func clear_cache() -> void:
	_cache.clear()


static func get_icon(blessing_id: String, icon_path: String = "", tree_id: String = "", node_slot: String = "T1") -> Texture2D:
	var key: String = blessing_id if not blessing_id.is_empty() else icon_path
	if _cache.has(key):
		var cached := _cache[key] as Texture2D
		if cached != null:
			return cached

	var resolved_path: String = icon_path if not icon_path.is_empty() else (ICON_DIR + blessing_id + ".png")
	if not resolved_path.is_empty() and ResourceLoader.exists(resolved_path):
		var loaded: Resource = load(resolved_path)
		if loaded is Texture2D:
			_cache[key] = loaded
			return loaded as Texture2D

	var generated: Texture2D = _generate_emblem_texture(blessing_id, tree_id, node_slot)
	_cache[key] = generated
	return generated


static func get_icon_for_blessing(entry: Dictionary) -> Texture2D:
	return get_icon(
		String(entry.get("id", "")),
		String(entry.get("icon_path", "")),
		String(entry.get("tree_id", "")),
		String(entry.get("node_slot", "T1"))
	)


static func _generate_emblem_texture(blessing_id: String, tree_id: String, node_slot: String) -> ImageTexture:
	var img := Image.create(ICON_SIZE, ICON_SIZE, false, Image.FORMAT_RGBA8)
	var pal: Array = TREE_PALETTES.get(tree_id, TREE_PALETTES["mastery"])
	var bg_col: Color = pal[0] as Color
	var primary_col: Color = pal[1] as Color
	var accent_col: Color = pal[2] as Color

	var h: int = blessing_id.hash()
	var pattern_kind: int = abs(h) % 6
	var rot_steps: int = abs(h >> 4) % 4
	var center := Vector2(ICON_SIZE * 0.5, ICON_SIZE * 0.5)

	# Slot frame tier styling: T1 circle, T2A/T2B chamfered diamond, T3 double crown, SYNERGY star-burst, MASTERY octagonal halo
	for y in range(ICON_SIZE):
		for x in range(ICON_SIZE):
			var p := Vector2(float(x) + 0.5, float(y) + 0.5) - center
			var dist: float = p.length()
			var manhattan: float = absf(p.x) + absf(p.y)
			var cheb: float = maxf(absf(p.x), absf(p.y))

			# Outer gothic bevel tile mask
			var oct_dist: float = maxf(cheb, manhattan * 0.72)
			if oct_dist > 30.5:
				img.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
				continue

			# Subtle radial vignette background
			var bg_shade: float = clampf(1.0 - (dist / 34.0) * 0.45, 0.45, 1.0)
			var col: Color = Color(bg_col.r * bg_shade, bg_col.g * bg_shade, bg_col.b * bg_shade, 1.0)

			# Outer metallic border
			if oct_dist > 28.0:
				col = primary_col.lerp(accent_col, 0.35 if node_slot in ["T3", "SYNERGY", "MASTERY"] else 0.1)
			elif oct_dist > 26.2 and node_slot in ["T3", "SYNERGY", "MASTERY"]:
				col = bg_col.lerp(accent_col, 0.35)

			# Rotate local coordinate for deterministic per-blessing silhouette uniqueness
			var rp: Vector2 = p.rotated(float(rot_steps) * PI * 0.25)
			var r_ang: float = atan2(rp.y, rp.x)
			var glyph: float = 0.0

			match pattern_kind:
				0: # Starblade / multi-point emblem
					var spokes: float = 4.0 if node_slot == "T1" else (6.0 if node_slot in ["T2A", "T2B"] else 8.0)
					var star_r: float = 11.5 + 7.5 * cos(r_ang * spokes)
					if dist <= star_r:
						glyph = 1.0 if dist > 5.0 else 1.5
				1: # Crescent / sweeping arc
					var shifted_d: float = (rp - Vector2(5.5, 0.0)).length()
					if dist <= 18.0 and shifted_d >= 11.5:
						glyph = 1.0
					if dist <= 4.5:
						glyph = 1.5
				2: # Twin chevrons / volley arrows
					var ax: float = absf(rp.x)
					var band1: float = absf((rp.y + 5.0) + ax * 0.85)
					var band2: float = absf((rp.y - 6.0) + ax * 0.85)
					if ax <= 15.0 and (band1 <= 3.2 or band2 <= 3.2):
						glyph = 1.0
					if absf(rp.x) <= 2.4 and rp.y >= -15.0 and rp.y <= 15.0:
						glyph = 1.4
				3: # Concentric rune ring + diamond core
					if absf(dist - 15.5) <= 2.4:
						glyph = 1.0
					if manhattan <= 10.5:
						glyph = 1.4 if manhattan <= 5.5 else 1.0
				4: # Crossed halberd / radiant cross
					if (absf(rp.x) <= 3.2 and absf(rp.y) <= 18.0) or (absf(rp.y) <= 3.2 and absf(rp.x) <= 18.0):
						glyph = 1.0
					if absf(rp.x - rp.y) <= 2.4 and dist <= 15.0:
						glyph = 1.2
					if dist <= 5.5:
						glyph = 1.5
				_: # Prism hex / triad shards
					var tri_r: float = 13.0 + 5.5 * cos(r_ang * 3.0)
					if dist <= tri_r and dist >= 6.0:
						glyph = 1.0
					elif dist < 5.5:
						glyph = 1.5

			# Slot indicator pip at top/bottom so T1 / T2A / T2B / T3 / SYNERGY / MASTERY read distinctly
			if node_slot == "T2A" and (p - Vector2(-12, 16)).length() <= 3.2:
				glyph = 1.5
			elif node_slot == "T2B" and (p - Vector2(12, 16)).length() <= 3.2:
				glyph = 1.5
			elif node_slot == "T3" and absf(dist - 21.5) <= 1.5:
				glyph = maxf(glyph, 0.9)
			elif node_slot == "SYNERGY" and absf(manhattan - 22.0) <= 1.6:
				glyph = maxf(glyph, 1.3)
			elif node_slot == "MASTERY" and absf(dist - 20.0) <= 1.4:
				glyph = maxf(glyph, 1.4)

			if glyph >= 1.35:
				col = accent_col
			elif glyph >= 0.85:
				col = primary_col

			img.set_pixel(x, y, col)

	return ImageTexture.create_from_image(img)
