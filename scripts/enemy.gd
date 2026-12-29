extends "res://scripts/actor.gd"
## All enemies, boss included. Attacks: "arc" and "charge" can be parried
## (orange warning); "slam" cannot (red warning, get out).

const KINDS := {
	"boar": {title = "Tusk Boar", hp = 45, damage = 14, speed = 120, radius = 17, sight = 260,
		xp = 20, col = 12, poise = 1, windup = 0.65, rest = 1.0, attacks = ["charge"], color = Color(0.55, 0.4, 0.3)},
	"guard": {title = "Ruin Guard", hp = 75, damage = 18, speed = 105, radius = 18, sight = 290,
		xp = 35, col = 22, poise = 1, windup = 0.6, rest = 0.9, attacks = ["arc"], color = Color(0.45, 0.6, 0.4)},
	"boss": {title = "Hollow Warden", hp = 2200, damage = 26, speed = 125, radius = 42, sight = 2000,
		xp = 300, col = 500, poise = 2, windup = 0.75, rest = 0.8, attacks = ["arc", "arc", "slam", "charge"], color = Color(0.6, 0.25, 0.35)},
}
const STAGGER_TIME := 1.8
const CHARGE_SPEED := 520.0
const CHARGE_TIME := 0.5

var kind := "boar"
var info: Dictionary
var title := ""
var zone: Rect2
var home := Vector2.ZERO
var state := "idle"  # idle, chase, windup, charge, rest, stagger
var timer := 0.0
var attack := ""
var next_attack := 0
var poise := 1
var switched := false
var enraged := false
var charge_hits := []
var wander := Vector2.ZERO

func setup(new_kind: String, at: Vector2, new_zone: Rect2) -> void:
	kind = new_kind
	info = KINDS[kind]
	title = info.title
	hp = info.hp
	max_hp = hp
	radius = info.radius
	poise = info.poise
	position = at
	home = at
	zone = new_zone

func can_stand(p: Vector2) -> bool:
	return zone.grow(-radius).has_point(p) and main.walkable(p, radius)

func reach() -> float:
	return radius + 62.0

func slam_radius() -> float:
	return radius + 125.0

func pick_target():
	if main.partner.aggro > 0.0 and main.partner.can_be_hit() and zone.has_point(main.partner.position):
		return main.partner
	if main.player.state != "dead" and zone.has_point(main.player.position):
		return main.player
	return null

func _physics_process(dt: float) -> void:
	queue_redraw()
	if not main.active():
		return
	flash -= dt
	timer -= dt
	var target = pick_target()
	match state:
		"idle":
			if timer <= 0.0:
				timer = randf_range(1.0, 2.5)
				wander = Vector2.RIGHT.rotated(randf() * TAU) if position.distance_to(home) < 90 else (home - position).normalized()
			move_by(wander * 30.0 * dt)
			if target != null and position.distance_to(target.position) < info.sight:
				state = "chase"
		"chase":
			if target == null or (kind != "boss" and position.distance_to(target.position) > info.sight * 1.8):
				state = "idle"
				return
			var gap: Vector2 = target.position - position
			facing = gap.normalized()
			attack = info.attacks[next_attack % info.attacks.size()]
			var start_range := 210.0 if attack == "charge" else reach() - 8.0
			if gap.length() <= start_range + target.radius:
				state = "windup"
				timer = info.windup * (0.8 if enraged else 1.0)
			else:
				move_by(facing * info.speed * (1.25 if enraged else 1.0) * dt)
		"windup":
			# Aim follows the target until just before the hit.
			if target != null and timer > 0.25:
				facing = facing.slerp((target.position - position).normalized(), minf(1.0, 8.0 * dt)).normalized()
			if timer <= 0.0:
				strike()
		"charge":
			move_by(facing * CHARGE_SPEED * dt)
			for t in [main.player, main.partner]:
				if state == "charge" and t not in charge_hits and position.distance_to(t.position) < radius + t.radius + 6:
					charge_hits.append(t)
					t.take_hit(info.damage, self, true)
			if state == "charge" and timer <= 0.0:
				rest()
		"rest":
			if timer <= 0.0:
				state = "chase"
		"stagger":
			if timer <= 0.0:
				poise = info.poise
				switched = false
				state = "chase"

func strike() -> void:
	next_attack += 1
	if attack == "charge":
		state = "charge"
		timer = CHARGE_TIME
		charge_hits = []
		return
	rest()  # before the hits, so that a parry can override it with stagger
	if attack == "slam":
		main.fx.ring(position, slam_radius(), Color.RED)
		main.impact(8.0, 0.0)
	else:
		main.fx.slash(position, facing, reach(), 1.0, Color.ORANGE_RED)
	for t in [main.player, main.partner]:
		var gap: Vector2 = t.position - position
		if attack == "slam":
			if gap.length() < slam_radius() + t.radius * 0.5:
				t.take_hit(info.damage * 1.3, self, false)
		elif gap.length() < reach() + t.radius and absf(facing.angle_to(gap)) < 1.0:
			t.take_hit(info.damage, self, true)

func rest() -> void:
	state = "rest"
	timer = info.rest * (0.65 if enraged else 1.0)

func lose_poise() -> void:
	if state == "stagger":
		return
	poise -= 1
	if poise > 0:
		rest()
		return
	state = "stagger"
	timer = STAGGER_TIME
	switched = false

func take_damage(amount: float, breaks_poise: bool) -> void:
	if hp <= 0.0:
		return
	if state == "stagger":
		amount *= 1.3
	hp -= amount
	flash = 0.08
	main.fx.text(position + Vector2(randf_range(-14, 14), -radius), str(int(amount)), Color.WHITE)
	if hp <= 0.0:
		main.enemy_died(self)
		return
	if state == "idle":
		state = "chase"
	if breaks_poise:
		lose_poise()
	if kind == "boss" and not enraged and hp < max_hp * 0.45:
		enraged = true
		main.boss_enraged()

func _draw() -> void:
	if state == "windup":
		var t: float = 1.0 - clampf(timer / (info.windup * (0.8 if enraged else 1.0)), 0, 1)
		var warn := Color(1, 0.6, 0.1, 0.16 + 0.3 * t)
		if attack == "slam":
			warn = Color(1, 0.1, 0.1, 0.16 + 0.3 * t)
			draw_circle(Vector2.ZERO, slam_radius() * t, warn)
			draw_arc(Vector2.ZERO, slam_radius(), 0, TAU, 48, Color.RED, 3)
			draw_label("DODGE!", radius + 24, Color.WHITE)
		elif attack == "charge":
			var side := facing.orthogonal() * radius
			var far := facing * CHARGE_SPEED * CHARGE_TIME
			draw_colored_polygon(PackedVector2Array([side, side + far, far - side, -side]), warn)
		else:
			var pts := PackedVector2Array([Vector2.ZERO])
			for i in 13:
				pts.append(facing.rotated(lerpf(-1.0, 1.0, i / 12.0)) * reach())
			draw_colored_polygon(pts, warn)
	var body: Color = info.color
	draw_body(body.lightened(0.25) if enraged else body)
	if state == "stagger":
		draw_arc(Vector2.ZERO, radius + 8, 0, TAU, 32, Color.YELLOW, 4)
		draw_label("STAGGERED", radius + 24, Color.YELLOW)
	if kind != "boss":
		draw_bar(Color.INDIAN_RED)
		draw_label(title, -radius - 20)
