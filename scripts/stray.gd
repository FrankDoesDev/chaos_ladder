extends "res://scripts/summon.gd"
## The beast that follows you. What it can do depends on what you fed it, see secrets.gd.

var traits := []
var food := {}
var full := 1.0
var skill := {pounce = 2.0, breath = 3.0, tempest = 4.0, shelter = 0.0}
var leap := {}

func setup(new_game, _kind: String, _level: int) -> void:
	game = new_game
	kind = "stray"
	wall_min_slide_angle = 0.0
	floor_block_on_wall = false
	collision_layer = 0
	collision_mask = 1
	info = {color = game.deep.LIST.stray.color, speed = 8.0, reach = 1.7, every = 0.8}
	life = 9e9
	var shape := CollisionShape3D.new()
	var b := SphereShape3D.new()
	b.radius = 0.35
	shape.shape = b
	shape.position.y = 0.4
	add_child(shape)
	dress()
	hp = full

func dress() -> void:
	## Its body shows what it has become.
	var s: Dictionary = game.deep.state.stray
	var part := hp / full if body != null else 1.0
	traits = s.traits
	food = s
	full = game.player.max_hp * (0.8 + 0.05 * s.hide)
	hp = full * part
	if body != null: body.queue_free()
	var best := "pup"
	if traits: best = game.deep.TRAITS[traits[0]][2]
	var tint: Color = info.color if best == "pup" else game.deep.TASTES[best][3]
	body = Models.build("s_stray_" + best, {main = Models.paint(tint.lerp(Color(0.95, 0.95, 1), 0.25)), main2 = Models.paint(tint.darkened(0.45)), eye = Fx.glow(tint.lightened(0.5), 2.0)})
	body.scale = Vector3.ONE * (0.85 + 0.14 * traits.size())
	add_child(body)
	limbs = body.get_children().filter(func(c): return c.name.begins_with("leg_"))

func loyal() -> bool:
	return "loyal" in traits

func bite() -> float:
	## Grows slower and slower, like everything else.
	return game.player.magic_power() / (1.0 + game.player.s("spell") + game.player.s("damage") * 0.4) * (0.55 + 0.32 * log(1.0 + food.fang)) * (1.0 + game.player.s("summon"))

func shelter() -> bool:
	if skill.shelter > 0.0: return false
	skill.shelter = 25.0
	hp -= full * 0.35
	game.fx.beam(position + Vector3.UP * 0.6, game.player.body_middle(), info.color, 0.15)
	game.fx.number(position + Vector3.UP * 1.4, "SHELTER", info.color, true)
	return true

func take_hit(amount: float, _from: Vector3, _can_parry: bool, attacker = null) -> String:
	hp -= amount * 0.6
	if "bristles" in traits and attacker != null and is_instance_valid(attacker): game.hurt_enemy(attacker, bite() * 0.9, "summon", 2.5)
	return "hit"

func _physics_process(dt: float) -> void:
	if not game.playing(): return
	wait -= dt
	time += dt
	for k in skill: skill[k] -= dt
	if hp <= 0.0:
		game.deep.beast_down()
		game.lose_summon(self)
		return
	hp = minf(full, hp + full * (0.02 if game.room != null else 0.12) * dt)
	for i in limbs.size(): limbs[i].rotation.x = lerpf(limbs[i].rotation.x, sin(time * 13.0 + PI * (i % 2) + int(i / 2.0) * 1.4) * 0.65 * clampf(Vector2(velocity.x, velocity.z).length() / 3.0, 0.0, 1.0), minf(1.0, 14.0 * dt))
	if leap:
		leap.time += dt / 0.45
		position = leap.from.lerp(leap.to, minf(1.0, leap.time)) + Vector3.UP * sin(PI * minf(1.0, leap.time)) * 2.2
		if leap.time >= 1.0:
			leap = {}
			game.fx.sphere(position + Vector3.UP * 0.4, 2.2, info.color, 0.3)
			for e in game.enemies.duplicate(): if e.flat_gap(self) < 2.2 + e.radius: game.hurt_enemy(e, bite() * 1.6, "summon", 5.0)
		return
	var foe = null
	var near := 24.0
	var far_foe = null
	var far := 0.0
	for e in game.enemies:
		if e.dead or e.out_of_reach(): continue
		var d: float = position.distance_to(e.position) - e.radius
		if d < near:
			near = d
			foe = e
		if d > far and d < 16.0 and not e.flees:
			far = d
			far_foe = e
	if far_foe != null and far > 5.0 and "pounce" in traits and skill.pounce <= 0.0 and game.arena.solid_ground(far_foe.position, 0.5) and game.clear_path(position + Vector3.UP, far_foe.middle()):
		skill.pounce = 6.0
		leap = {from = position, to = game.ground(far_foe.position) + Vector3.UP * 0.1, time = 0.0}
		return
	if foe != null and "tempest" in traits and skill.tempest <= 0.0:
		skill.tempest = 4.0
		game.lightning(position + Vector3.UP * 1.2, bite() * (0.8 + 0.05 * food.spark), 3, "summon", null, "storm")
	if foe != null and near < 5.0 and "breath" in traits and skill.breath <= 0.0:
		skill.breath = 3.5
		var el: String = game.player.blade_element if game.player.blade_element != "" else "fire"
		var tint: Color = game.D.ELEMENTS[el].color
		var ahead: Vector3 = (foe.position - position).normalized()
		for i in 3: game.fx.burst(position + Vector3.UP * 0.7 + ahead * (1.0 + i * 1.4), tint, 10, 4.0)
		game.fx.sound("fire", 1.4, position)
		for e in game.enemies.duplicate():
			var gap: Vector3 = e.position - position
			if gap.length() < 6.0 + e.radius and ahead.angle_to(gap) < 0.6: game.hurt_enemy(e, bite() * (0.7 + 0.05 * food.spark), "summon", 0.5, el)
	var goal: Vector3 = foe.position if foe != null else game.player.position
	var gap := goal - position
	gap.y = 0
	var go := Vector3.ZERO
	if (foe != null and near > info.reach * 0.6) or (foe == null and gap.length() > 3.0): go = game.arena.way_to(position, goal, self) * info.speed
	elif foe != null and wait <= 0.0:
		wait = info.every * (0.5 if "frenzy" in traits else 1.0)
		body.position.z = -0.45
		game.hurt_enemy(foe, bite(), "summon", 0.8)
		if "devour" in traits and is_instance_valid(foe) and not foe.dead and not foe.boss and foe.hp < foe.max_hp * 0.15:
			game.fx.number(foe.middle(), "DEVOURED", info.color, true)
			game.kill_enemy(foe, "summon")
			game.player.heal(game.player.max_hp * 0.03)
	if gap.length() > 0.2: rotation.y = lerp_angle(rotation.y, atan2(-gap.x, -gap.z), minf(1.0, 12.0 * dt))
	velocity = Vector3(go.x, velocity.y - 17.0 * dt, go.z)
	move_and_slide()
	body.position = body.position.lerp(Vector3(0, absf(sin(time * 9.0)) * 0.05, 0), minf(1.0, 8.0 * dt))
	if game.player.position.distance_to(position) > 30.0 or position.y < game.arena.ground_y(position) - 6.0:
		position = game.player.safe_spot + Vector3.UP * 0.2
		velocity = Vector3.ZERO
