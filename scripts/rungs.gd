extends Control
## The menu of the title and its pages: the ladder of the logo, one rung for each choice.
## The rung you are on breaks loose as the sword. Shapes and sizes are those of brand/source/logo.py.

const Ui := preload("res://scripts/ui.gd")

const GAP := 66.0            # between rungs
const K := GAP / 75.0        # logo units to pixels
const RAIL := 25.0 * K
const RUNG := 21.0 * K
const INNER := 100.0 * K
const LEAN := deg_to_rad(24.0)
const GOLD := Color("ffdb8c")
const BLADE := Color("e8383b")

var items := []              # the buttons, top to bottom
var top := 380.0             # height of the first one's rung
var loose := {}              # button: 0 a rung, 1 a sword

static func sword(at: Vector2, size: float, angle: float, long := 1.0, gap := 0.0) -> PackedVector2Array:
	var half := [Vector2(156 + gap * 2, 0), Vector2(116 + gap * 0.6, -13 - gap), Vector2(-6 + gap, -13 - gap), Vector2(-6 + gap, -32 - gap), Vector2(-26 - gap, -32 - gap),
		Vector2(-26 - gap, -9 - gap), Vector2(-100, -9 - gap), Vector2(-112, -19 - gap), Vector2(-131 - gap * 1.4, 0)]
	var out := PackedVector2Array()
	for p in half: out.append(at + (Vector2(p.x * long, p.y) * size).rotated(-angle))
	for i in range(half.size() - 2, 0, -1): out.append(at + (Vector2(half[i].x * long, -half[i].y) * size).rotated(-angle))
	return out

static func bar(x: float, y: float, w: float, h: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + h), Vector2(x, y + h)])

static func mark(ci: CanvasItem, at: Vector2, size: float, ladder: Color, blade: Color) -> void:
	## The logo's mark, 320 units high, centered on "at".
	var o := at - Vector2(120, 160) * size
	var parts := [PackedVector2Array([Vector2(45, 25), Vector2(70, 0), Vector2(70, 320), Vector2(45, 295)]), PackedVector2Array([Vector2(170, 0), Vector2(195, 25), Vector2(195, 295), Vector2(170, 320)]),
		bar(70, 37, 100, 21), bar(70, 187, 100, 21), bar(70, 262, 100, 21)]
	var cut := sword(Vector2(120, 134), 1.0, LEAN, 1.0, 9.0)
	var move := Transform2D(0.0, Vector2.ONE * size, 0.0, o)
	for p in parts:
		for piece in Geometry2D.clip_polygons(p, cut): ci.draw_colored_polygon(move * piece, ladder)
	ci.draw_colored_polygon(move * sword(Vector2(120, 134), 1.0, LEAN), blade)

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(dt: float) -> void:
	for b in items:
		var to := 1.0 if b.has_focus() else 0.0
		loose[b] = move_toward(loose.get(b, 0.0), to, dt * (5.0 if to > 0.0 else 8.0))
	queue_redraw()

func _draw() -> void:
	# Darkness for the words to stand on, over the whole height of any window.
	var tall := Vector2(-600, 1320)
	var x := [-1200.0, 120.0, 520.0, 1000.0]
	var dark := [0.93, 0.9, 0.66, 0.0]
	for i in 3:
		var a := Color(0.035, 0.03, 0.055, dark[i])
		var b := Color(0.035, 0.03, 0.055, dark[i + 1])
		draw_polygon(PackedVector2Array([Vector2(x[i], tall.x), Vector2(x[i + 1], tall.x), Vector2(x[i + 1], tall.y), Vector2(x[i], tall.y)]), PackedColorArray([a, b, b, a]))
	var left := 92.0
	var parts := [bar(left, tall.x, RAIL, tall.y - tall.x), bar(left + RAIL + INNER, tall.x, RAIL, tall.y - tall.x)]
	var cuts := []
	var blades := []
	for i in range(-16, 16):
		var y := top + i * GAP
		var t: float = loose.get(items[i], 0.0) if i >= 0 and i < items.size() else 0.0
		if t <= 0.0:
			parts.append(bar(left + RAIL, y - RUNG / 2, INNER, RUNG))
			continue
		var s := ease_out(t)
		var at := Vector2(left + RAIL + INNER / 2, y + 2)
		cuts.append(sword(at, K, LEAN * s, lerpf(0.45, 1.0, minf(1.0, t * 1.6)), 9.0))
		blades.append([sword(at, K, LEAN * s, lerpf(0.45, 1.0, minf(1.0, t * 1.6))), GOLD.lerp(BLADE, minf(1.0, t * 2.0))])
	for c in cuts:
		var next := []
		for p in parts: next.append_array(Geometry2D.clip_polygons(p, c))
		parts = next
	for p in parts: draw_colored_polygon(p, GOLD)
	for b in blades: draw_colored_polygon(b[0], b[1])

static func ease_out(t: float) -> float:
	## Overshoots a little, like something springing loose.
	var u := t - 1.0
	return 1.0 + 2.4 * u * u * u + 1.4 * u * u
