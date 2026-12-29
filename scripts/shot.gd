extends Node3D
## Things that fly: wave (pierces), fire (explodes), hex (enemy bolt).

const Fx := preload("res://scripts/fx.gd")

var game
var owner_body
var kind := ""
var way := Vector3.FORWARD
var speed := 20.0
var power := 1.0
var life := 2.0
var hostile := false
var color := Color.WHITE
var hits := []

func setup(new_game, from_body, new_kind: String, direction: Vector3, new_power: float, new_color: Color) -> void:
	game = new_game
	owner_body = from_body
	kind = new_kind
	way = direction.normalized()
	power = new_power
	color = new_color
	hostile = kind == "hex"
	speed = {wave = 24.0, fire = 28.0, hex = 11.0 + 0.1 * game.floor_number}[kind]
	life = {wave = 0.9, fire = 2.0, hex = 4.0}[kind]
	if kind == "wave":
		var arc := TorusMesh.new()
		arc.inner_radius = 1.0
		arc.outer_radius = 1.15
		var m := Fx.mesh(arc, Fx.glow(color, 3.0, 0.7))
		m.scale = Vector3(1.0, 0.4, 0.35)
		add_child(m)
	else:
		add_child(Fx.mesh(Fx.ball(0.2), Fx.glow(color, 5.0)))
		var light := OmniLight3D.new()
		light.light_color = color
		light.omni_range = 5
		add_child(light)

func _physics_process(dt: float) -> void:
	if not game.playing():
		return
	life -= dt
	var from := position
	var to := from + way * speed * dt
	var wall: Dictionary = game.ray(from, to)
	if not wall.is_empty():
		to = wall.position
	position = to
	if hostile:
		for t in [game.player] + game.summons.duplicate():
			var near := Geometry3D.get_closest_point_to_segment(t.position + Vector3.UP * 0.95, from, to)
			var gap: Vector3 = near - (t.position + Vector3.UP * 0.95)
			if Vector2(gap.x, gap.z).length() < 0.55 and absf(gap.y) < 1.1:
				touch(t)
				return
	else:
		var wide := 1.1 if kind == "wave" else 0.35
		for e in game.enemies.duplicate():
			if e in hits:
				continue
			var near := Geometry3D.get_closest_point_to_segment(e.middle(), from, to)
			var gap: Vector3 = near - e.middle()
			if Vector2(gap.x, gap.z).length() < e.radius + wide and absf(gap.y) < e.height * 0.6 + 0.4:
				hits.append(e)
				if kind == "wave":
					game.hurt_enemy(e, power, "power", 2.0)
				else:
					end()
					return
	if not wall.is_empty() or life <= 0.0:
		end()

func touch(t) -> void:
	var from: Vector3 = position - way
	var result: String = t.take_hit(power, from, true)
	if result == "dodged" or result == "safe":
		return
	if result == "parried" and game.player.s("reflect") > 0:
		hostile = false
		kind = "fire"
		way = game.player.aim()
		speed = 30.0
		life = 2.0
		power = game.player.cut_power() * 2.0
		return
	game.fx.burst(position, color)
	queue_free()

func end() -> void:
	if is_queued_for_deletion():
		return
	if kind == "fire":
		game.fx.sphere(position, 3.0, color)
		game.fx.sound("boom", 1.4)
		game.blast(position, 3.0, power, "power", 2.0)
	else:
		game.fx.burst(position, color, 8)
	queue_free()
