extends Node3D
## A vent in the floor. It glows, then erupts, and it does not care who stands on it.

const Fx := preload("res://scripts/fx.gd")
const SIZE := 1.9
const REST := 3.4
const WARN := 0.9

var game
var color := Color.ORANGE_RED
var clock := 0.0
var glow: MeshInstance3D
var burst := false

func _ready() -> void:
	clock = randf() * REST
	add_child(Fx.mesh(Fx.tube(SIZE, 0.08), Fx.stone(color.darkened(0.7)), Vector3(0, 0.0, 0)))
	for i in 3: add_child(turned(Fx.mesh(Fx.box(Vector3(SIZE * 1.7, 0.06, 0.16)), Fx.stone(color.darkened(0.45)), Vector3(0, 0.05, 0)), i * PI / 3))
	glow = Fx.disc(SIZE * 0.95, color, {fill = 0.8, energy = 1.4})
	glow.position.y = 0.11
	glow.visible = false
	add_child(glow)

func turned(m: MeshInstance3D, by: float) -> MeshInstance3D:
	m.rotation.y = by
	return m

func _physics_process(dt: float) -> void:
	if game == null or not game.playing() or game.player == null: return
	if position.distance_to(game.player.position) > 30.0: return
	clock += dt
	glow.visible = clock > REST
	if clock > REST: glow.scale = Vector3(1, 0, 1) * SIZE * 0.95 * lerpf(0.3, 1.0, (clock - REST) / WARN) + Vector3.UP
	if clock < REST + WARN: return
	clock = 0.0
	game.fx.sphere(position + Vector3.UP * 0.8, SIZE * 1.2, color)
	game.fx.burst(position + Vector3.UP, color, 18, 9.0)
	if not game.fx.quiet: game.fx.once(position, Fx.puffs(color, {ragged = 1.0, size = 1.5, amount = 14, life = 0.8, speed = 7.0, drag = 5.0, toward = Vector3.UP, spread = 14.0, wide = SIZE * 0.5, grow = 1.5}))
	game.fx.sound("fire", 1.1, position)
	game.blast(position, SIZE, game.player.magic_power() * 0.9, "echo", 2.0)
	var gap: Vector3 = game.player.position - position
	if Vector2(gap.x, gap.z).length() < SIZE and gap.y < 2.4: game.player.take_hit(13.0 * game.hardness(), position, false)
