extends RefCounted
## The look of the interface: colors, fonts, icons and painting helpers.
## Everything on screen is painted with these, so the style changes in one place.

const INK := Color(0.035, 0.032, 0.05)
const STONE_TOP := Color(0.165, 0.155, 0.21)
const STONE_LOW := Color(0.085, 0.08, 0.12)
const WELL := Color(0.05, 0.047, 0.072)       # sunken areas
const GOLD := Color(0.70, 0.54, 0.30)
const BRIGHT := Color(1.0, 0.86, 0.55)
const PARCHMENT := Color(0.94, 0.89, 0.79)
const DIM := Color(0.64, 0.60, 0.54)
const BLOOD := Color(0.70, 0.13, 0.15)
const ECHO := Color(0.78, 0.66, 1.0)
const GOOD := Color(0.5, 0.92, 0.5)

const Thumbs := preload("res://scripts/thumbs.gd")

static var cinzel: FontVariation
static var body: Font
static var bold: Font
static var icons := {}

static func setup() -> void:
	if cinzel != null:
		return
	cinzel = FontVariation.new()
	cinzel.base_font = load("res://assets/fonts/Cinzel.ttf")
	cinzel.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 700}
	body = load("res://assets/fonts/AlegreyaSans-Medium.ttf")
	bold = load("res://assets/fonts/AlegreyaSans-Bold.ttf")

static func drawn_as(id: String) -> String:
	## Things made from others share their picture.
	for t in [Thumbs.D.POWERS, Thumbs.D.RUNES, Thumbs.D.CHANGES]: if t.has(id): return t[id].get("like", id)
	return id

static func icon(id: String) -> Texture2D:
	if id.begins_with("@"): return Thumbs.fetch(id)
	if not icons.has(id):
		icons[id] = load("res://assets/icons/%s.svg" % drawn_as(id))
	return icons[id]

static func cut_corners(r: Rect2, c: float) -> PackedVector2Array:
	var a := r.position
	var b := r.end
	return PackedVector2Array([Vector2(a.x + c, a.y), Vector2(b.x - c, a.y), Vector2(b.x, a.y + c), Vector2(b.x, b.y - c),
		Vector2(b.x - c, b.y), Vector2(a.x + c, b.y), Vector2(a.x, b.y - c), Vector2(a.x, a.y + c)])

static func fill(ci: CanvasItem, r: Rect2, c: float, top: Color, low: Color) -> void:
	if r.size.x < 1.0 or r.size.y < 1.0:
		return
	var points := cut_corners(r, minf(c, minf(r.size.x, r.size.y) * 0.45))
	var colors := PackedColorArray()
	for p in points: colors.append(top.lerp(low, clampf((p.y - r.position.y) / maxf(1.0, r.size.y), 0, 1)))
	ci.draw_polygon(points, colors)

static func outline(ci: CanvasItem, r: Rect2, c: float, color: Color, width := 2.0) -> void:
	var points := cut_corners(r, c)
	points.append(points[0])
	points.append(points[1])
	ci.draw_polyline(points, color, width, true)

static func diamond(ci: CanvasItem, at: Vector2, r: float, color: Color, edge := INK) -> void:
	ci.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r - 2), at + Vector2(r + 2, 0), at + Vector2(0, r + 2), at + Vector2(-r - 2, 0)]), edge)
	ci.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, 0), at + Vector2(0, r), at + Vector2(-r, 0)]), color)

static func panel(ci: CanvasItem, r: Rect2, trim := GOLD) -> void:
	fill(ci, r.grow(5), 14, Color(0, 0, 0, 0.5), Color(0, 0, 0, 0.7))
	fill(ci, r, 12, STONE_TOP, STONE_LOW)
	outline(ci, r, 12, INK, 6)
	outline(ci, r.grow(-1), 12, trim, 2)
	outline(ci, r.grow(-7), 9, Color(trim, 0.28), 1)
	for x in [r.position.x + 5, r.end.x - 5]:
		for y in [r.position.y + 5, r.end.y - 5]:
			diamond(ci, Vector2(x, y), 5, trim)

static func divider(ci: CanvasItem, at: Vector2, half: float, color := GOLD) -> void:
	for side in [-1, 1]:
		ci.draw_polygon(PackedVector2Array([at + Vector2(side * 14, -1.5), at + Vector2(side * half, 0), at + Vector2(side * 14, 1.5)]), PackedColorArray([color, Color(color, 0), color]))
		diamond(ci, at + Vector2(side * 15, 0), 2.5, color)
	diamond(ci, at, 6, color)

static var notes := {}        # tests: what did not fit, and how small it had to become
static var watching := false
static var drawn := 0

static func text(ci: CanvasItem, at: Vector2, words: String, px: int, color := PARCHMENT, font: Font = null, align := 0, width := -1.0) -> void:
	## align: 0 left, 1 centered on at.x, 2 ends at at.x. "at" is the baseline.
	## Words on a plate or a button shrink before they would leave it.
	if font == null: font = body
	var w := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	if ci.has_meta("box"):
		var wide: float = ci.size.x
		var room: float = [wide - at.x, 2.0 * minf(at.x, wide - at.x), at.x][align] - 5.0
		if room > 12.0: width = room if width <= 0.0 else minf(width, room)
	var was := px
	while width > 0.0 and w > width and px > 9:
		px -= 1
		w = font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	if watching: drawn += 1
	if watching and px < was and (px < 12 or px < was * 0.75 or w > width): notes[words] = "%d to %d" % [was, px]
	at.x -= [0.0, w / 2, w][align]
	ci.draw_string_outline(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Color(0, 0, 0, 0.7 * color.a))
	ci.draw_string(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)

static func wrap(ci: CanvasItem, at: Vector2, words: String, width: float, px: int, color := PARCHMENT, center := false, tall := -1.0) -> float:
	## Draws wrapped text and returns its height. It shrinks to stay on its plate, or within "tall".
	var align := HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT
	if ci.has_meta("box"):
		var room: float = ci.size.y - at.y - 2.0
		if room > 12.0: tall = room if tall <= 0.0 else minf(tall, room)
	var high := body.get_multiline_string_size(words, align, width, px).y
	var was := px
	while tall > 0.0 and high > tall and px > 10:
		px -= 1
		high = body.get_multiline_string_size(words, align, width, px).y
	if watching and px < was and (px < 12 or high > tall): notes[words] = "%d to %d, wrapped" % [was, px]
	ci.draw_multiline_string(body, at + Vector2(0, body.get_ascent(px)), words, align, width, px, -1, color)
	return high

static func exclaim(ci: CanvasItem, at: Vector2, r := 11.0) -> void:
	## Something new is here: a glowing yellow exclamation mark.
	var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006)
	for i in 5: ci.draw_circle(at, r * (1.15 + i * 0.22 + beat * 0.25), Color(1, 0.82, 0.1, 0.13), true, -1, true)
	ci.draw_circle(at, r + 2, INK, true, -1, true)
	ci.draw_circle(at, r, Color(1, 0.8, 0.08).lerp(Color(1, 0.95, 0.45), beat), true, -1, true)
	ci.draw_colored_polygon(PackedVector2Array([at + Vector2(-0.22, -0.68) * r, at + Vector2(0.22, -0.68) * r, at + Vector2(0.11, 0.2) * r, at + Vector2(-0.11, 0.2) * r]), INK)
	ci.draw_circle(at + Vector2(0, 0.5) * r, 0.17 * r, INK, true, -1, true)

static func check(ci: CanvasItem, at: Vector2, r: float) -> void:
	## Done here: a green tick.
	ci.draw_circle(at, r + 1.5, INK, true, -1, true)
	ci.draw_circle(at, r, Color(0.16, 0.5, 0.25), true, -1, true)
	ci.draw_polyline(PackedVector2Array([at + Vector2(-0.5, 0.02) * r, at + Vector2(-0.12, 0.42) * r, at + Vector2(0.52, -0.4) * r]), Color(0.75, 1, 0.75), maxf(1.5, r * 0.28), true)

static func width_of(words: String, px: int, font: Font = null) -> float:
	return (font if font != null else body).get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x

static func picture(ci: CanvasItem, id: String, r: Rect2, color := PARCHMENT) -> void:
	if id.begins_with("@"):  # a photo of a model: keep its own colors
		if icon(id) == Thumbs.blank: return  # not taken yet
		ci.draw_texture_rect(icon(id), r.grow(r.size.x * 0.17), false, Color(color.v, color.v, color.v, color.a) if color.v < 0.35 else Color(1, 1, 1, color.a))
		return
	ci.draw_texture_rect(icon(id), Rect2(r.position + Vector2(0, 2), r.size), false, Color(0, 0, 0, 0.6 * color.a))
	ci.draw_texture_rect(icon(id), r, false, color)

static func medallion(ci: CanvasItem, at: Vector2, r: float, id: String, color: Color, trim := GOLD) -> void:
	ci.draw_circle(at, r + 4, INK, true, -1, true)
	ci.draw_circle(at, r + 2, trim, true, -1, true)
	ci.draw_circle(at, r - 1, WELL, true, -1, true)
	ci.draw_circle(at, r - 1, Color(color, 0.16), true, -1, true)
	picture(ci, id, Rect2(at - Vector2.ONE * r * 0.66, Vector2.ONE * r * 1.32), color)

static func keycap(ci: CanvasItem, at: Vector2, words: String, px := 14) -> float:
	## "at" is the left middle. Returns the width.
	var w := maxf(width_of(words, px, bold) + 14, px + 10)
	var r := Rect2(at + Vector2(0, -px * 0.75), Vector2(w, px * 1.5))
	fill(ci, r.grow(2), 5, INK, INK)
	fill(ci, r, 4, Color(0.95, 0.9, 0.8), Color(0.72, 0.66, 0.56))
	ci.draw_string(bold, at + Vector2((w - width_of(words, px, bold)) / 2, px * 0.34), words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, INK)
	return w

static func gauge(ci: CanvasItem, r: Rect2, part: float, color: Color, trim := GOLD) -> void:
	var c := minf(6.0, r.size.y * 0.4)
	fill(ci, r.grow(4), c + 2, INK, INK)
	outline(ci, r.grow(2), c + 1, trim, 2)
	fill(ci, r, c, WELL, WELL)
	part = clampf(part, 0, 1)
	if part > 0.005:
		var full := Rect2(r.position, Vector2(maxf(c * 2, r.size.x * part), r.size.y))
		fill(ci, full, c, color.lightened(0.25), color.darkened(0.25))
		ci.draw_line(full.position + Vector2(c, 2), full.position + Vector2(full.size.x - c, 2), Color(1, 1, 1, 0.35), 1.5)

static func gems(ci: CanvasItem, at: Vector2, rarity: int, color: Color) -> void:
	## One to five gems, centered: rarity never depends on color alone.
	for i in rarity + 1:
		diamond(ci, at + Vector2((i - rarity / 2.0) * 15, 0), 4.5, color)

static func commas(n: int) -> String:
	## 12345 as 12,345
	var s := str(n)
	var at := s.length() - 3
	while at > 0:
		s = s.insert(at, ",")
		at -= 3
	return s
