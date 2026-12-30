extends Node3D
## Things that fly. hex: enemy bolt, can be sent back. doom: crimson orb that
## follows you and cannot. The rest are yours: talismans home in, lances and waves pierce.

const D := preload("res://scripts/data.gd")
const Fx := preload("res://scripts/fx.gd")
const Look := preload("res://scripts/look.gd")
const CRIMSON := Color(1, 0.05, 0.12)

var game
var owner_body
var kind := ""
var way := Vector3.FORWARD
var speed := 20.0
var power := 1.0
var age := 0.0
var life := 2.0
var hostile := false
var element := ""
var color := Color.WHITE
var hits := []
var look: Node3D
var size := 1.0
var dealt := "power"  # "echo" for relics, so that they never set each other off

func setup(new_game, from_body, new_kind: String, direction: Vector3, new_power: float, new_element: String) -> void:
	game = new_game
	owner_body = from_body
	way = direction.normalized()
	power = new_power
	element = new_element
	become(new_kind)

func become(new_kind: String) -> void:
	kind = new_kind
	hostile = kind in ["hex", "doom"]
	if kind in ["talisman", "kunai", "foxfire"]: dealt = "echo"
	speed = {talisman = 17.0, foxfire = 17.0, kunai = 34.0, lance = 38.0, wave = 26.0, fire = 30.0, returned = 34.0, hex = 14.0 + 0.12 * game.floor_number, doom = 7.0}[kind]
	life = {talisman = 2.6, foxfire = 2.6, kunai = 0.8, lance = 1.2, wave = 0.9, fire = 2.0, returned = 2.0, hex = 4.0, doom = 6.0}[kind]
	color = CRIMSON if kind == "doom" else (D.ELEMENTS[element].color if element != "" else Color(0.75, 0.92, 1))
	if look != null:
		look.queue_free()
	look = Node3D.new()
	add_child(look)
	look.scale = Vector3.ONE * size
	if kind in ["talisman", "foxfire", "kunai", "lance"]:
		match kind:
			"talisman": Look.part(look, "box", Vector3(0.26, 0.03, 0.5), Vector3.ZERO, Color(1, 0.92, 0.6), Vector3.ZERO, 0.5)
			"foxfire": look.add_child(Fx.mesh(Fx.gem(0.2, 0.6), Fx.glow(Color(0.35, 0.7, 1), 1.8)))
			"kunai": look.add_child(Look.board(Look.pts([0, 0.4, 0.08, 0.1, 0, -0.25, -0.08, 0.1]), 0.05, Look.STEEL, Vector3.ZERO, Vector3(-PI / 2, 0, 0), 0.4))
			"lance": look.add_child(Look.board(Look.pts([0, 1.0, 0.16, 0.3, 0.05, -0.8, -0.05, -0.8, -0.16, 0.3]), 0.12, color, Vector3.ZERO, Vector3(-PI / 2, 0, 0), 1.0))
		aim_look()
		return
	if kind == "wave":
		var arc := TorusMesh.new()
		arc.inner_radius = 1.0
		arc.outer_radius = 1.15
		var m := Fx.mesh(arc, Fx.glow(color, 3.0, 0.7))
		m.scale = Vector3(1.0, 0.4, 0.35)
		look.add_child(m)
		return
	if kind == "doom":
		look.add_child(Fx.mesh(Fx.ball(0.3), Fx.stone(Color(0.05, 0, 0.02))))
		for i in 3:
			var ring := TorusMesh.new()
			ring.inner_radius = 0.42
			ring.outer_radius = 0.5
			var m := Fx.mesh(ring, Fx.glow(CRIMSON, 5.0))
			m.rotation = Vector3(i * 1.05, i * 0.7, 0)
			look.add_child(m)
	else:
		look.add_child(Fx.mesh(Fx.ball(0.2), Fx.glow(color, 5.0)))
		look.add_child(Fx.mesh(Fx.ball(0.1), Fx.glow(Color.WHITE, 4.0)))
	var light := OmniLight3D.new()
	light.light_color = color
	light.omni_range = 5
	look.add_child(light)

func aim_look() -> void:
	if absf(way.y) < 0.98: look.basis = Basis.looking_at(way).scaled(Vector3.ONE * size)

func can_reflect() -> bool:
	return kind == "hex"

func reflect(perfect: bool) -> void:
	## A perfect parry seeks the sender. A plain cut goes where you look.
	way = game.player.aim()
	if perfect and is_instance_valid(owner_body) and not owner_body.dead:
		way = (owner_body.middle() - position).normalized()
	power = maxf(power, game.player.cut_power()) * (3.0 if perfect else 1.6)
	hits = []
	become("returned")

func _physics_process(dt: float) -> void:
	if not game.playing():
		return
	if hostile and game.deep.still > 0.0: return
	life -= dt
	age += dt
	look.rotation += Vector3(2.0, 3.0, 0) * dt if kind == "doom" else Vector3.ZERO
	if kind == "doom":
		var goal: Vector3 = (game.player.body_middle() - position).normalized()
		way = way.lerp(goal, minf(1.0, 1.9 * dt)).normalized()
	if kind in ["talisman", "foxfire"]:
		var best = null
		var near := 18.0
		for e in game.enemies:
			var d: float = e.middle().distance_to(position)
			if d < near and e not in hits:
				near = d
				best = e
		if best != null: way = way.lerp((best.middle() - position).normalized(), minf(1.0, (7.0 + 22.0 * age) * dt)).normalized()
		aim_look()
	var from := position
	var to := from + way * speed * dt
	var wall: Dictionary = game.ray(from, to)
	if not wall.is_empty():
		to = wall.position
	position = to
	if hostile:
		for t in [game.player] + game.summons.duplicate():
			var mid: Vector3 = t.body_middle() if t == game.player else t.position + Vector3.UP * 0.95
			var half: float = t.body_half() if t == game.player else 1.05
			var gap: Vector3 = Geometry3D.get_closest_point_to_segment(mid, from, to) - mid
			if Vector2(gap.x, gap.z).length() < 0.55 and absf(gap.y) < half:
				if touch(t): return
	else:
		var wide := (1.1 if kind == "wave" else 0.4) * size
		for e in game.enemies.duplicate():
			if e in hits:
				continue
			var gap: Vector3 = Geometry3D.get_closest_point_to_segment(e.middle(), from, to) - e.middle()
			if Vector2(gap.x, gap.z).length() < e.radius + wide and absf(gap.y) < e.height * 0.6 + 0.4:
				hits.append(e)
				if kind == "fire":
					end()
					return
				game.hurt_enemy(e, power, dealt, 3.0 if kind == "returned" else (0.5 if dealt == "echo" else 2.0), element)
				if kind == "talisman" and game.player.s("r_scroll") > 0:
					game.lightning(position, power * 0.6, 3, "echo", null, "storm")
				if kind in ["returned", "talisman", "foxfire"]:
					end()
					return
	if not wall.is_empty() or life <= 0.0:
		end()

func touch(t) -> bool:
	## Returns true if the shot is done moving for this tick.
	var result: String = t.take_hit(power, position - way, kind == "hex")
	if result == "dodged" or result == "safe":
		return false
	if result == "parried":
		t.deflected(self, true)
		return true
	end()
	return true

func end() -> void:
	if is_queued_for_deletion():
		return
	if kind == "fire":
		game.fx.sphere(position, 3.0 * size, color)
		game.fx.sound("boom", 1.4)
		game.blast(position, 3.0 * size, power, "power", 2.0, element)
	else:
		game.fx.burst(position, color, 16 if kind == "returned" else 8)
	game.shots.erase(self)
	queue_free()
