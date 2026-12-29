extends "res://scripts/actor.gd"
## A simulated "other player" strolling around town.

var title := ""
var color := Color.GRAY
var goal := Vector2.ZERO
var wait := 0.0

func _physics_process(dt: float) -> void:
	queue_redraw()
	if not main.active():
		return
	wait -= dt
	if wait > 0.0:
		return
	if goal == Vector2.ZERO or position.distance_to(goal) < 8:
		goal = Vector2(randf_range(60, 940), randf_range(60, 840))
		wait = randf_range(0.5, 4.0)
		return
	facing = (goal - position).normalized()
	var before := position
	move_by(facing * 75.0 * dt)
	if position.distance_to(before) < 0.2:
		goal = Vector2.ZERO  # blocked by a building

func _draw() -> void:
	draw_body(color)
	draw_label(title, -radius - 8, Color(0.8, 0.9, 0.8))
