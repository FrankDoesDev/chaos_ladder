extends Node3D
## Hangs what is inside it from a point, like a lantern from its ring. It stays upright when you
## look around, and swings when you run, stop, turn or jump.

const LONG := 0.55       # a longer rope swings slower
const WIDEST := 0.75     # radians

var weight := Vector3.ZERO   # where the hanging end is, in the world
var speed := Vector3.ZERO
var last := Vector3.INF
var game = null
var rattle := 0.0

func _physics_process(dt: float) -> void:
	if not is_inside_tree() or dt <= 0.0: return
	var at := global_position
	if last == Vector3.INF or at.distance_to(last) > 1.5:  # just appeared, or was moved to another floor
		weight = at + Vector3.DOWN * LONG
		speed = Vector3.ZERO
		last = at
	var carried := (at - last) / dt
	last = at
	speed += (Vector3.DOWN * 9.8 - speed * 0.22 - (speed - carried) * 1.7) * dt
	var next := weight + speed * dt
	var way := (next - at).normalized()
	var angle := way.angle_to(Vector3.DOWN)
	if angle > WIDEST: way = Vector3.DOWN.slerp(way, WIDEST / angle)
	next = at + way * LONG
	speed = (next - weight) / dt
	weight = next
	var front := get_parent_node_3d().global_basis.z.normalized()
	var side := (-way).cross(front).normalized()
	if side.length() > 0.5: global_basis = Basis(side, -way, side.cross(-way))
	rattle -= dt
	if game != null and angle > 0.42 and rattle <= 0.0:
		rattle = 0.7
		game.fx.sound("chain")
