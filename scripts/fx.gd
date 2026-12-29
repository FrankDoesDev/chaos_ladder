extends Node2D
## Short-lived visuals: slashes, rings, floating words.

var items := []

func text(at: Vector2, words: String, color: Color) -> void:
	items.append({type = "text", at = at + Vector2(0, -24), words = words, color = color, life = 0.8, full = 0.8})

func slash(at: Vector2, dir: Vector2, reach: float, half_angle: float, color: Color) -> void:
	items.append({type = "slash", at = at, dir = dir.angle(), reach = reach, half = half_angle, color = color, life = 0.16, full = 0.16})

func ring(at: Vector2, size: float, color: Color) -> void:
	items.append({type = "ring", at = at, reach = size, color = color, life = 0.25, full = 0.25})

func _process(dt: float) -> void:
	for i in items:
		i.life -= dt
	items = items.filter(func(i): return i.life > 0.0)
	queue_redraw()

func _draw() -> void:
	for i in items:
		var left: float = i.life / i.full
		var c: Color = i.color
		c.a = left
		match i.type:
			"text":
				draw_string(ThemeDB.fallback_font, i.at + Vector2(-80, -30 * (1.0 - left)), i.words, HORIZONTAL_ALIGNMENT_CENTER, 160, 18, c)
			"slash":
				draw_arc(i.at, i.reach * 0.8, i.dir - i.half, i.dir + i.half, 20, c, i.reach * 0.35)
			"ring":
				draw_arc(i.at, i.reach, 0, TAU, 48, c, 14)
