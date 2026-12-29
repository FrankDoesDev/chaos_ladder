extends Node3D
## A boss's expanding ring. Jump it or dash through it.

const Fx := preload("res://scripts/fx.gd")
var game
var power := 1.0
var size := 1.0
var ring: MeshInstance3D
var done := false

func _ready() -> void:
	var t := TorusMesh.new()
	t.inner_radius = 0.95
	t.outer_radius = 1.0
	ring = Fx.mesh(t, Fx.glow(Color(1, 0.1, 0.05), 4.0), Vector3(0, 0.2, 0))
	add_child(ring)

func _physics_process(dt: float) -> void:
	if not game.playing():
		return
	size += 10.0 * dt
	ring.scale = Vector3(size, 5.0, size)
	var p = game.player
	var far := Vector2(p.position.x - position.x, p.position.z - position.z).length()
	if not done and absf(far - size) < 0.5 and p.position.y - position.y < 0.55:
		done = p.take_hit(power, position, false) != "safe"
	if size > game.arena.size * 2.0:
		queue_free()
