extends CharacterBody3D
## First-person swordsman: movement, cuts, guard, powers and gear.

const D := preload("res://scripts/data.gd")
const Fx := preload("res://scripts/fx.gd")

# --- Feel: change these first ---
const WALK := 6.4
const JUMP := 6.2
const GRAVITY := 17.0
const DASH_SPEED := 19.0
const DASH_TIME := 0.2
const DASH_COST := 28.0
const PARRY_TIME := 0.2
const CHARGE_TIME := 0.55     # hold attack this long for a charged cut
const CHARGE_POWER := 2.8
const STAMINA_BACK := 34.0

# Sword poses: position, rotation in degrees. The blade points along -Z.
const REST := [Vector3(0.42, -0.4, -0.72), Vector3(58, 6, 0)]
const GUARD := [Vector3(0.28, -0.2, -0.6), Vector3(18, 72, 0)]
const CHARGE := [Vector3(0.4, -0.05, -0.4), Vector3(105, -25, 0)]
const CUTS := [  # start, end, trail tilt, trail reversed
	[[Vector3(0.45, -0.1, -0.45), Vector3(25, -85, 0)], [Vector3(-0.35, -0.35, -0.55), Vector3(-12, 80, 0)], 0.3, true],
	[[Vector3(-0.35, -0.12, -0.5), Vector3(25, 85, 0)], [Vector3(0.45, -0.35, -0.5), Vector3(-12, -80, 0)], -0.3, false],
	[[Vector3(0.12, 0.0, -0.4), Vector3(115, -8, 0)], [Vector3(0.0, -0.42, -0.65), Vector3(-48, 4, 0)], 1.45, true],
]

var game
var head: Node3D
var camera: Camera3D
var arm: Node3D
var blade_material: StandardMaterial3D

var class_id := ""
var stats := {}
var gear := {}        # slot: item
var boons := []
var powers := [null, null]  # {id, level, wait}
var hp := 100.0
var max_hp := 100.0
var mana := 60.0
var max_mana := 60.0
var stamina := 100.0
var flasks := 3
var gold := 0

var act := "ready"    # ready, cut, charge, guard, plunge
var act_time := 0.0
var cut_length := 0.5
var cut_index := 0
var chain_time := 0.0
var cut_heavy := false
var cut_hits := []
var cuts_landed := 0
var queued := false
var holding := false
var guarding := false  # button held
var parry_left := 0.0
var parry_wait := 0.0
var riposte_left := 0.0
var dash_left := 0.0
var dash_dir := Vector3.ZERO
var dodge_paid := false
var air_jumps := 0
var hurt_safe := 0.0
var phoenix_ready := true
var pose_from := REST
var bob := 0.0
var shake := 0.0
var kick := Vector2.ZERO

var bot := false
var wish := Vector2.ZERO  # x right, y forward

func setup(new_game, id: String) -> void:
	game = new_game
	class_id = id
	collision_layer = 2
	collision_mask = 1 | 4
	platform_floor_layers = 1  # never ride on other fighters
	platform_wall_layers = 0
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.8
	shape.shape = cap
	shape.position.y = 0.9
	add_child(shape)
	head = Node3D.new()
	head.position.y = 1.62
	add_child(head)
	camera = Camera3D.new()
	camera.fov = 82
	camera.near = 0.03
	head.add_child(camera)
	var lamp := OmniLight3D.new()
	lamp.omni_range = 11
	lamp.light_energy = 0.7
	lamp.light_color = Color(1, 0.9, 0.75)
	head.add_child(lamp)
	arm = Node3D.new()
	camera.add_child(arm)
	var c: Dictionary = D.CLASSES[id]
	gear.weapon = D.make_item(1, 0.0, "weapon", 0, c.weapon, 0)
	powers[0] = {id = c.power, level = 1, wait = 0.0}
	refresh()
	hp = max_hp
	mana = max_mana
	flasks = 3 + int(s("flasks"))
	build_sword()

# --- Stats ---

func s(key: String) -> float:
	return stats.get(key, 0.0)

func refresh() -> void:
	stats = {}
	game.save.add_mods(stats)
	var sources: Array = [D.CLASSES[class_id].mods]
	for slot in gear: sources.append(gear[slot].mods)
	for b in boons: sources.append(b.mods)
	for c in game.changes: sources.append(D.CHANGES[c].mods)
	for mods in sources:
		for k in mods:
			stats[k] = stats.get(k, 0.0) + mods[k]
	var part := hp / max_hp
	max_hp = maxf(20.0, (100.0 + s("health")) * (1.0 + s("health_pct")))
	hp = minf(max_hp, part * max_hp)
	max_mana = 60.0 + s("mana")
	mana = minf(mana, max_mana)

func weapon() -> Dictionary:
	return D.WEAPONS[gear.weapon.type]

func weapon_damage() -> float:
	return gear.weapon.damage * (1.0 + 0.08 * gear.weapon.plus)

func cut_power() -> float:
	return weapon_damage() * (1.0 + s("damage"))

func magic_power() -> float:
	# Based on item level rather than weapon type, so slow swords gain no edge.
	return 14.0 * D.item_growth(gear.weapon.level) * D.RARITIES[gear.weapon.rarity].power * (1.0 + 0.08 * gear.weapon.plus) * (1.0 + s("spell") + s("damage") * 0.4)

func equip(item: Dictionary) -> Variant:
	var old = gear.get(item.slot)
	gear[item.slot] = item
	refresh()
	if item.slot == "weapon":
		build_sword()
	return old

func build_sword() -> void:
	for c in arm.get_children():
		c.queue_free()
	var w := weapon()
	var tint: Color = D.RARITIES[gear.weapon.rarity].color
	var long: float = 1.05 * w.size
	var wide: float = {rapier = 0.025, katana = 0.045, longsword = 0.06, greatsword = 0.11}[gear.weapon.type]
	blade_material = StandardMaterial3D.new()
	blade_material.albedo_color = Color(0.82, 0.86, 0.92)
	blade_material.metallic = 0.7
	blade_material.roughness = 0.25
	blade_material.emission_enabled = true
	blade_material.emission = tint
	blade_material.emission_energy_multiplier = 0.03 + 0.1 * gear.weapon.rarity
	var dark := Fx.stone(Color(0.2, 0.13, 0.1))
	var parts := [
		Fx.mesh(Fx.box(Vector3(0.018, wide, long)), blade_material, Vector3(0, 0, -long / 2 - 0.1)),
		Fx.mesh(Fx.box(Vector3(0.05, 0.24 * w.size, 0.045)), Fx.glow(tint.darkened(0.55), 0.25), Vector3(0, 0, -0.09)),
		Fx.mesh(Fx.box(Vector3(0.036, 0.042, 0.24)), dark, Vector3(0, 0, 0.05)),
	]
	var tip := PrismMesh.new()
	tip.size = Vector3(wide, wide * 2.2, 0.018)
	var tip_mesh := Fx.mesh(tip, blade_material, Vector3(0, 0, -long - 0.1 - wide * 1.1))
	tip_mesh.basis = Basis(Vector3.UP, Vector3.FORWARD, Vector3.LEFT)  # point forward
	parts.append(tip_mesh)
	for p in parts:
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		arm.add_child(p)

# --- Input ---

func _unhandled_input(event: InputEvent) -> void:
	if bot or not game.playing():
		return
	if event is InputEventMouseMotion:
		var turn: Vector2 = event.relative * 0.0022 * game.save.sensitivity
		rotation.y -= turn.x
		head.rotation.x = clampf(head.rotation.x - turn.y, -1.5, 1.5)

func _process(dt: float) -> void:
	# Right stick. Small tilts turn slowly, so fine aim is possible.
	if bot or not game.playing():
		return
	var stick := Input.get_vector("look_left", "look_right", "look_up", "look_down", 0.14)
	if stick == Vector2.ZERO:
		return
	stick = stick.normalized() * pow(stick.length(), 1.7) * game.save.stick_speed * dt
	if aiming_at_enemy():
		stick *= 0.6
	rotation.y -= stick.x * 3.9
	head.rotation.x = clampf(head.rotation.x - stick.y * 2.6, -1.5, 1.5)

func aiming_at_enemy() -> bool:
	for e in game.enemies:
		var gap: Vector3 = e.middle() - eye()
		if gap.length() < 18.0 and aim().angle_to(gap) < atan2(e.radius + 0.3, gap.length()):
			return true
	return false

func read_buttons() -> void:
	wish = Input.get_vector("left", "right", "back", "forward")
	if Input.is_action_just_pressed("attack"): press_attack()
	holding = Input.is_action_pressed("attack")
	guarding = Input.is_action_pressed("guard")
	if Input.is_action_just_pressed("guard"): press_guard()
	if Input.is_action_just_pressed("jump"): jump()
	if Input.is_action_just_pressed("dash"): dash()
	if Input.is_action_just_pressed("power_1"): cast(0)
	if Input.is_action_just_pressed("power_2"): cast(1)
	if Input.is_action_just_pressed("flask"): drink()

func aim() -> Vector3:
	return -camera.global_basis.z

func flat_aim() -> Vector3:
	return -global_basis.z

func eye() -> Vector3:
	return head.global_position

func press_attack() -> void:
	holding = true
	if s("plunge") > 0 and not is_on_floor() and act != "plunge" and position.y > 0.8:
		act = "plunge"
		velocity.y = -20.0
		game.fx.sound("heavy")
	elif act in ["ready", "guard"]:
		start_cut(false)
	else:
		queued = true

func press_guard() -> void:
	guarding = true
	if act == "charge":
		act = "ready"
	if parry_wait <= 0.0:
		parry_left = PARRY_TIME * (1.0 + s("parry"))
		parry_wait = 0.5

func jump() -> void:
	if is_on_floor():
		velocity.y = JUMP
	elif air_jumps > 0:
		air_jumps -= 1
		velocity.y = JUMP
		game.fx.sound("dash", 1.4)

func dash() -> void:
	var cost := DASH_COST * (0.5 if s("cheap_dash") > 0 else 1.0)
	if stamina < cost or dash_left > 0.0:
		return
	stamina -= cost
	dash_left = DASH_TIME
	dodge_paid = false
	var w := wish if wish != Vector2.ZERO else Vector2(0, -1)
	dash_dir = (global_basis.x * w.x - global_basis.z * w.y).normalized()
	game.fx.sound("dash")

func drink() -> void:
	if flasks > 0 and hp < max_hp:
		flasks -= 1
		heal(max_hp * 0.4)
		game.fx.sound("pickup", 0.7)

func heal(amount: float) -> void:
	hp = minf(max_hp, hp + amount)

# --- Every tick ---

func _physics_process(dt: float) -> void:
	if not game.playing():
		return
	if not bot:
		read_buttons()
	parry_left -= dt
	parry_wait -= dt
	hurt_safe -= dt
	chain_time -= dt
	riposte_left -= dt
	mana = minf(max_mana, mana + 4.0 * (1.0 + s("mana_regen")) * dt)
	if act != "charge" and not guarding:
		stamina = minf(100.0, stamina + STAMINA_BACK * dt)
	for p in powers:
		if p != null: p.wait -= dt
	move(dt)
	fight(dt)
	pose_sword(dt)

func move(dt: float) -> void:
	var speed := WALK * maxf(0.4, 1.0 + s("move"))
	if act == "charge" or guarding:
		speed *= 0.6
	var target := (global_basis.x * wish.x - global_basis.z * wish.y).limit_length(1.0) * speed
	var grip := 2.2 if s("w_ice") > 0 else (14.0 if is_on_floor() else 5.0)
	var flat := Vector3(velocity.x, 0, velocity.z).lerp(target, minf(1.0, grip * dt))
	if dash_left > 0.0:
		dash_left -= dt
		flat = dash_dir * DASH_SPEED
		if dash_left <= 0.0:
			flat = dash_dir * speed
	velocity.x = flat.x
	velocity.z = flat.z
	velocity.y -= GRAVITY * maxf(0.15, 1.0 + s("w_gravity")) * dt
	move_and_slide()
	if is_on_floor():
		air_jumps = 1 if s("double_jump") > 0 else 0
		if act == "plunge":
			land_plunge()
	if position.y < -10:
		position = Vector3(0, 1, 0)
	bob += Vector2(velocity.x, velocity.z).length() * dt * (1.0 if is_on_floor() else 0.0)

func fight(dt: float) -> void:
	act_time += dt
	match act:
		"ready":
			if queued:
				queued = false
				start_cut(false)
			elif guarding:
				act = "guard"
		"guard":
			if not guarding:
				act = "ready"
		"cut":
			var t := act_time / cut_length
			if t >= 0.22 and t <= 0.6:
				sweep()
			if t >= 1.0:
				act = "ready"
				chain_time = 0.45
				if holding and not queued and not cut_heavy:
					act = "charge"
					act_time = 0.0
		"charge":
			if not holding:
				if act_time >= CHARGE_TIME and stamina >= 15.0:
					stamina -= 15.0
					start_cut(true)
				else:
					act = "ready"

func start_cut(heavy: bool) -> void:
	cut_index = 2 if heavy else ((cut_index + 1) % 3 if chain_time > 0.0 else 0)
	cut_heavy = heavy
	cut_hits = []
	pose_from = [arm.position, arm.rotation_degrees]
	act = "cut"
	act_time = 0.0
	cut_length = weapon().time * (1.25 if cut_index == 2 else 1.0) / (1.0 + maxf(-0.5, s("speed")))
	chain_time = cut_length + 0.45
	game.fx.sound("heavy" if heavy or cut_index == 2 else "swing", 1.0 / weapon().size)
	var c: Array = CUTS[cut_index]
	var color: Color = D.RARITIES[gear.weapon.rarity].color
	get_tree().create_timer(cut_length * 0.25, false).timeout.connect(func():
		if is_instance_valid(camera): game.fx.slash(camera, c[2], deg_to_rad(weapon().arc), weapon().reach * (1.2 if heavy else 1.0), color, c[3]))
	if heavy and s("sword_light") > 0:
		game.shoot(self, "wave", eye(), aim(), cut_power() * 1.5, Color(0.7, 0.95, 1))

func sweep() -> void:
	var w := weapon()
	var whirl: bool = cut_index == 2 and not cut_heavy and s("whirl") > 0
	for e in game.enemies.duplicate():
		if e in cut_hits or e.dead:
			continue
		var gap: Vector3 = e.position - position
		var up := gap.y
		gap.y = 0
		if gap.length() - e.radius > w.reach * (1.2 if cut_heavy else 1.0) or up > 2.6 or up + e.height < -0.6:
			continue
		var angle := rad_to_deg(flat_aim().angle_to(gap)) if gap.length() > 0.2 else 0.0
		if not whirl and angle > w.arc and gap.length() > e.radius + 0.7:
			continue
		if not game.clear_path(eye(), e.middle()):
			continue
		cut_hits.append(e)
		var power := cut_power() * (CHARGE_POWER if cut_heavy else (1.5 if cut_index == 2 else 1.0))
		if riposte_left > 0.0 and s("riposte") > 0:
			power *= 2.0
			riposte_left = 0.0
		cuts_landed += 1
		var strong: bool = cut_heavy or cut_index == 2
		mana = minf(max_mana, mana + 2.0 + s("cut_mana"))
		add_shake(0.05 if strong else 0.025)
		game.rumble(0.3, 0.5 if strong else 0.0, 0.12 if strong else 0.06)
		game.hit_stop(0.07 if strong else 0.035)
		game.hurt_enemy(e, power, "blade", 3.0 if strong else 1.0)
		if s("echo_cut") > 0 and not e.dead:
			game.hurt_enemy(e, power * 0.4, "echo", 0.0)
		if s("storm_third") > 0 and cuts_landed % 3 == 0:
			game.lightning(e.middle(), magic_power(), 4, "echo")

func land_plunge() -> void:
	act = "ready"
	add_shake(0.12)
	game.fx.sound("boom")
	game.fx.sphere(position, 3.6, Color(0.8, 0.85, 1))
	game.blast(position, 3.6, cut_power() * 1.8, "blade", 4.0)

# --- Being hit ---

func take_hit(amount: float, from: Vector3, can_parry: bool, attacker = null) -> String:
	if hurt_safe > 0.0 or hp <= 0.0:
		return "safe"
	if dash_left > 0.0:
		if not dodge_paid:
			dodge_paid = true
			game.train("footwork", 8.0)
			game.fx.number(eye() + aim() * 2, "DODGE", Color.LIGHT_SKY_BLUE)
		return "dodged"
	var to := from - position
	to.y = 0
	var facing := to.length() < 0.5 or flat_aim().angle_to(to) < deg_to_rad(75)
	if can_parry and facing and parry_left > 0.0:
		parry(attacker)
		return "parried"
	var armor := maxf(0.0, s("armor"))
	amount *= 1.0 - armor / (armor + 60.0 + 12.0 * game.floor_number)
	if can_parry and facing and guarding and stamina > 0.0:
		stamina = maxf(0.0, stamina - 25.0)
		amount *= 0.3
		game.fx.sound("block")
		game.train("guard", 1.5)
	else:
		game.fx.sound("hurt")
	hp -= amount
	hurt_safe = 0.35
	add_shake(0.1)
	game.rumble(0.6, 0.9, 0.22)
	kick += Vector2(randf_range(-0.05, 0.05), 0.05)
	game.hud.hurt = 1.0
	if act == "charge":
		act = "ready"
	if hp <= 0.0:
		if s("phoenix") > 0 and phoenix_ready:
			phoenix_ready = false
			hp = max_hp * 0.4
			hurt_safe = 1.5
			game.say("The phoenix burns. You stand back up.", Color.ORANGE)
			game.fx.sphere(position + Vector3.UP, 6.0, Color.ORANGE)
			game.blast(position, 6.0, magic_power() * 3.0, "echo", 5.0)
		else:
			hp = 0.0
			game.die()
	return "hit"

func parry(attacker) -> void:
	parry_left = 0.0
	parry_wait = 0.0
	hurt_safe = 0.15
	stamina = minf(100.0, stamina + 25.0)
	mana = minf(max_mana, mana + 8.0)
	riposte_left = 2.0
	game.parries += 1
	game.fx.sound("parry")
	game.fx.burst(eye() + aim() * 0.9, Color(1, 0.85, 0.4), 22, 6.0)
	game.hit_stop(0.1)
	game.rumble(1.0, 0.4, 0.15)
	add_shake(0.06)
	game.train("guard", 10.0)
	if attacker != null and is_instance_valid(attacker):
		attacker.parried()
	if s("parry_nova") > 0:
		nova(magic_power() * 1.0, 5.0)

# --- Powers ---

func power_cost(p: Dictionary) -> float:
	return D.POWERS[p.id].cost * (2.0 if s("w_silence") > 0 else 1.0)

func cast(slot: int) -> bool:
	var p = powers[slot]
	if p == null or p.wait > 0.0 or mana < power_cost(p):
		game.fx.sound("deny")
		return false
	mana -= power_cost(p)
	p.wait = D.POWERS[p.id].cooldown * (1.0 - minf(0.7, s("cooldown")))
	var power: float = magic_power() * (1.0 + 0.35 * (p.level - 1))
	var color: Color = D.POWERS[p.id].color
	game.fx.sound("cast")
	match p.id:
		"blade_wave": game.shoot(self, "wave", eye(), aim(), power * 1.8, color)
		"firebolt": game.shoot(self, "fire", eye() + aim() * 0.5, aim(), power * 2.2, color)
		"frost_nova": nova(power * 1.3, 7.0)
		"chain_lightning":
			game.lightning(eye() - Vector3.UP * 0.3, power * 1.7, 6, "power", aim())
		"blink_strike": blink(power * 2.0)
		"meteor": game.meteor(aim_point(30.0), power * 5.0)
		"mend":
			heal(max_hp * (0.25 + 0.05 * (p.level - 1)))
			game.fx.sphere(position + Vector3.UP, 2.0, color)
		"spirit_wolf":
			for i in (2 if s("wolf_pair") > 0 else 1): game.summon("wolf", p.level)
		"blade_spirits":
			for i in 3: game.summon("blade", p.level)
		"stone_golem": game.summon("golem", p.level)
	return true

func aim_point(reach: float) -> Vector3:
	var hit: Dictionary = game.ray(eye(), eye() + aim() * reach)
	var at: Vector3 = hit.position if hit else eye() + aim() * reach
	return Vector3(at.x, 0, at.z)

func nova(power: float, reach: float) -> void:
	game.fx.sound("ice")
	game.fx.sphere(position + Vector3.UP, reach, Color(0.5, 0.8, 1), 0.5)
	for e in game.blast(position, reach, power, "power", 2.0):
		e.slow_left = 3.5

func blink(power: float) -> void:
	var from := position
	var way := flat_aim()
	var hit: Dictionary = game.ray(eye(), eye() + way * 9.5)
	var far: float = maxf(0.0, (eye().distance_to(hit.position) if hit else 9.5) - 0.7)
	position += way * far
	hurt_safe = 0.3
	game.fx.bolt(from + Vector3.UP, position + Vector3.UP, Color(0.7, 0.4, 1))
	for e in game.enemies.duplicate():
		var near := Geometry3D.get_closest_point_to_segment(e.position, from, position)
		if near.distance_to(e.position) < 1.8 + e.radius:
			game.hurt_enemy(e, power, "power", 3.0)

func learn(id: String, slot: int) -> void:
	for p in powers:
		if p != null and p.id == id:
			p.level += 1
			return
	powers[slot] = {id = id, level = 1, wait = 0.0}

# --- View ---

func add_shake(amount: float) -> void:
	shake = maxf(shake, amount)

func pose_sword(dt: float) -> void:
	var goal: Array = REST
	var quick := 14.0
	if act == "cut":
		var c: Array = CUTS[cut_index]
		var t := act_time / cut_length
		if t < 0.22:
			goal = mix(pose_from, c[0], ease(t / 0.22, 0.4))
		elif t < 0.55:
			goal = mix(c[0], c[1], ease((t - 0.22) / 0.33, 0.35))
		else:
			goal = mix(c[1], REST, smoothstep(0.6, 1.0, t))
		quick = 1000.0
	elif act == "charge":
		goal = CHARGE
	elif act == "guard":
		goal = GUARD
	elif act == "plunge":
		goal = [Vector3(0.05, -0.3, -0.5), Vector3(-80, 0, 0)]
	var w := minf(1.0, quick * dt)
	var sway := Vector3(sin(bob * 0.9) * 0.012, absf(cos(bob * 0.9)) * 0.014, 0)
	arm.position = arm.position.lerp(goal[0] + sway, w)
	arm.rotation_degrees = arm.rotation_degrees.lerp(goal[1], w)
	var ready_glow := 2.5 if act == "charge" and act_time >= CHARGE_TIME else 0.0
	blade_material.emission_energy_multiplier = 0.03 + 0.1 * gear.weapon.rarity + ready_glow
	shake = move_toward(shake, 0.0, 0.35 * dt)
	kick = kick.lerp(Vector2.ZERO, minf(1.0, 9.0 * dt))
	camera.rotation = Vector3(kick.y + randf_range(-shake, shake) * 0.3, kick.x + randf_range(-shake, shake) * 0.3, -wish.x * 0.012)
	camera.fov = lerpf(camera.fov, 94.0 if dash_left > 0.0 else 82.0, minf(1.0, 12.0 * dt))

func mix(a: Array, b: Array, t: float) -> Array:
	return [a[0].lerp(b[0], t), a[1].lerp(b[1], t)]
