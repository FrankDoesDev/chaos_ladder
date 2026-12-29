extends Node3D
## An area that acts again and again: poison mist, voids, petals, falling swords.

const D := preload("res://scripts/data.gd")
const Fx := preload("res://scripts/fx.gd")
const Look := preload("res://scripts/look.gd")

var game
var kind := ""      # cloud, void, petals, swords
var radius := 3.0
var life := 3.0
var power := 1.0
var element := ""
var beat := 0.0
var spin: Node3D

func setup(new_game, new_kind: String, at: Vector3, size: float, seconds: float, new_power: float, new_element: String) -> void:
	game = new_game
	kind = new_kind
	position = at
	radius = size
	life = seconds
	power = new_power
	element = new_element
	spin = Node3D.new()
	add_child(spin)
	var color: Color = D.ELEMENTS[element].color if element != "" else {"cloud": Color.WHITE, "void": Color(0.6, 0.2, 1), "petals": Color(1, 0.55, 0.75), "swords": Color(0.8, 0.9, 1)}[kind]
	match kind:
		"cloud":
			for i in 7: spin.add_child(Fx.mesh(Fx.ball(radius * 0.4), Fx.glow(color, 0.5, 0.35), Vector3(sin(i * 0.9), 0.35, cos(i * 0.9)) * radius * 0.55 + Vector3.UP * 0.4))
		"void":
			spin.position.y = 1.4
			spin.add_child(Fx.mesh(Fx.ball(0.6), Fx.stone(Color(0.03, 0, 0.06))))
			for i in 3: Look.part(spin, "ring", Vector3(0.8 + i * 0.35, 0, 0.9 + i * 0.35), Vector3.ZERO, color, Vector3(0.3 * i, 0, 0.25 * i), 1.6)
		"petals":
			for i in 14: spin.add_child(Look.board(Look.pts([0, 0.2, 0.09, 0, 0, -0.14, -0.09, 0]), 0.03, color.lerp(Color.WHITE, (i % 3) * 0.2), Vector3(sin(i * 0.9), 0, cos(i * 0.9)) * radius * (0.6 + (i % 3) * 0.17) + Vector3.UP * (0.5 + (i % 4) * 0.4), Vector3(i, i * 2, 0), 0.4))
		"swords":
			Look.part(self, "ring", Vector3(radius * 0.96, 0, radius), Vector3.UP * 0.06, color, Vector3.ZERO, 0.8)

func _physics_process(dt: float) -> void:
	if not game.playing():
		return
	life -= dt
	beat -= dt
	spin.rotation.y += dt * (5.0 if kind != "cloud" else 0.5)
	if kind == "petals": position = game.player.position
	if kind == "void":
		for e in game.enemies:
			var gap: Vector3 = position - e.position
			gap.y = 0
			if gap.length() < radius and not e.boss: e.knock += gap.normalized() * 32.0 * dt
	if beat <= 0.0:
		beat = 0.18 if kind == "swords" else 0.5
		match kind:
			"swords":
				var at := position + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * radius * 0.75
				if not game.fx.quiet:
					var s := Look.board(Look.pts([-0.09, 1.5, 0.09, 1.5, 0.12, 0.3, 0, 0, -0.12, 0.3]), 0.05, Color(0.85, 0.92, 1), at + Vector3.UP * 9, Vector3(0, randf() * 3, 0), 0.4)
					game.world.add_child(s)
					var t := s.create_tween()
					t.tween_property(s, "position:y", at.y, 0.12)
					t.tween_interval(0.35)
					t.tween_callback(s.queue_free)
				game.fx.sound("hit", 1.5)
				game.blast(at, 1.7, power, "power", 1.0, element)
			_: game.blast(position, radius, power, "power", 0.0 if kind == "cloud" else 0.6, element)
	if life <= 0.0:
		if kind == "void":
			game.fx.sphere(position + Vector3.UP, radius, Color(0.6, 0.2, 1))
			game.fx.sound("boom")
			game.blast(position, radius, power * 4.0, "power", 4.0, element)
		queue_free()
