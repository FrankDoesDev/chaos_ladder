extends Node3D
## A boss's expanding ring. Jump it or dash through it.

const Fx := preload("res://scripts/fx.gd")
var game
var power := 1.0
var size := 1.0
var ring: MeshInstance3D
var done := false

func _ready() -> void:
	# A low wall of fire, as high as you have to jump, with a hard line at its foot.
	var t := Fx.tube(1.0, 0.6)
	t.cap_top = false
	t.cap_bottom = false
	t.radial_segments = 64
	ring = Fx.mesh(t, Fx.see_through(Fx.RAY, {color = Color(1, 0.16, 0.06), energy = 2.0, round_one = 0.0, head = 1.0, flow = -1.5, wall = 1.0}), Vector3(0, 0.3, 0))
	var line := TorusMesh.new()
	line.inner_radius = 0.985
	line.outer_radius = 1.0
	line.rings = 64
	ring.add_child(Fx.mesh(line, Fx.glow(Color(1, 0.25, 0.1), 3.0), Vector3(0, -0.24, 0)))
	add_child(ring)

func _physics_process(dt: float) -> void:
	if not game.playing():
		return
	size += 10.0 * dt
	ring.scale = Vector3(size, 1.0, size)
	var p = game.player
	var far := Vector2(p.position.x - position.x, p.position.z - position.z).length()
	if not done and absf(far - size) < 0.5 and p.position.y - position.y < 0.55:
		done = p.take_hit(power, position, false) != "safe"
	if size > 34.0:
		queue_free()
