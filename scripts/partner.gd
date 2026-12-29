extends "res://scripts/actor.gd"
## Wren, your partner. Follows, pokes at enemies, and takes over on a Switch.

const SPEED := 250.0
const SWITCH_RANGE := 260.0
const AGGRO_TIME := 4.0
const DOWN_TIME := 10.0

var attack_cd := 0.0
var aggro := 0.0
var down := 0.0

func can_be_hit() -> bool:
	return down <= 0.0

func switch_target():
	## The staggered enemy a Switch would hit, or null.
	if down > 0.0:
		return null
	var best = null
	for e in main.enemies:
		if e.state == "stagger" and not e.switched and e.position.distance_to(main.player.position) < SWITCH_RANGE:
			if best == null or e.position.distance_to(main.player.position) < best.position.distance_to(main.player.position):
				best = e
	return best

func try_switch() -> bool:
	var e = switch_target()
	if e == null or main.player.state == "dead":
		return false
	main.stats.switches += 1
	facing = (e.position - main.player.position).normalized()
	position = e.position - facing * (e.radius + radius + 4)
	aggro = AGGRO_TIME
	attack_cd = 0.6
	e.switched = true
	main.player.stamina = 100.0
	main.fx.text(position, "SWITCH!", Color.ORANGE)
	main.fx.slash(position, facing, 110, 1.4, Color.ORANGE)
	main.impact(12.0, 0.1)
	e.take_damage(main.player.attack_power() * 4.0, false)
	return true

func _physics_process(dt: float) -> void:
	queue_redraw()
	if not main.active():
		return
	flash -= dt
	attack_cd -= dt
	aggro -= dt
	if down > 0.0:
		down -= dt
		if down <= 0.0:
			hp = max_hp * 0.6
		return
	max_hp = main.player.max_hp * 1.2
	hp = minf(max_hp, hp + 2.0 * dt)
	var p = main.player
	if position.distance_to(p.position) > 700:
		position = p.position
	var foe = main.nearest_enemy(p.position, 280.0)
	if foe != null:
		var gap: Vector2 = foe.position - position
		facing = gap.normalized()
		if gap.length() > foe.radius + 50:
			move_by(facing * SPEED * dt)
		elif attack_cd <= 0.0:
			attack_cd = 1.4
			main.fx.slash(position, facing, 60, 0.9, Color(1, 0.75, 0.4))
			foe.take_damage(main.player.attack_power() * 0.4, false)
	elif position.distance_to(p.position) > 60:
		facing = (p.position - position).normalized()
		move_by(facing * SPEED * dt)

func take_hit(damage: float, _from, _parryable: bool) -> void:
	if down > 0.0:
		return
	hp -= damage * 0.6
	flash = 0.12
	if hp <= 0.0:
		hp = 0.0
		down = DOWN_TIME
		aggro = 0.0
		main.say("Wren", "I'm down! Hold on, ten seconds!")

func _draw() -> void:
	draw_body(Color(0.95, 0.55, 0.2) if down <= 0.0 else Color.DIM_GRAY)
	draw_bar(Color.ORANGE)
	draw_label("Wren" if down <= 0.0 else "Wren (down %d)" % ceili(down), -radius - 20)
