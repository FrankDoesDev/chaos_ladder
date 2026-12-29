extends Node2D
## Shared by player, partner and enemies: health, movement, hit flash.

var main
var hp := 100.0
var max_hp := 100.0
var radius := 16.0
var facing := Vector2.RIGHT
var flash := 0.0

func move_by(v: Vector2) -> void:
	# Each axis separately, so actors slide along walls.
	if can_stand(position + Vector2(v.x, 0)):
		position.x += v.x
	if can_stand(position + Vector2(0, v.y)):
		position.y += v.y

func can_stand(p: Vector2) -> bool:
	return main.walkable(p, radius)

func draw_body(color: Color) -> void:
	draw_circle(Vector2.ZERO, radius, Color.WHITE if flash > 0.0 else color)
	draw_line(Vector2.ZERO, facing * (radius + 6), Color(0, 0, 0, 0.6), 4)

func draw_bar(color: Color) -> void:
	var w := radius * 2.4
	var at := Vector2(-w / 2, -radius - 14)
	draw_rect(Rect2(at, Vector2(w, 5)), Color(0, 0, 0, 0.7))
	draw_rect(Rect2(at, Vector2(w * clampf(hp / max_hp, 0, 1), 5)), color)

func draw_label(text: String, y: float, color := Color.WHITE) -> void:
	draw_string(ThemeDB.fallback_font, Vector2(-80, y), text, HORIZONTAL_ALIGNMENT_CENTER, 160, 13, color)
