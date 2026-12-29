extends CharacterBody3D
## First-person swordsman: movement, cuts, guard, powers and gear.

const D := preload("res://scripts/data.gd")
const Fx := preload("res://scripts/fx.gd")

# --- Movement feel: change these first ---
const RUN := 8.4
const JUMP := 7.4
const GRAVITY := 20.0
const COYOTE := 0.12          # still jump this long after leaving the ground
const BUFFER := 0.14          # a press this early still counts
const DASH_SPEED := 24.0
const DASH_TIME := 0.17
const DASH_RECHARGE := 1.5
const SLIDE_SPEED := 15.0
const SLIDE_TIME := 0.85
const WALL_KICK := 9.5

# --- Combat feel ---
const PARRY_TIME := 0.2
const CHARGE_TIME := 0.5      # hold attack this long for a charged cut
const STAMINA_BACK := 34.0
const IMBUE_TIME := 12.0
const BAG_SIZE := 20

# Sword poses: position, rotation in degrees. The blade points along -Z.
const REST := [Vector3(0.42, -0.4, -0.72), Vector3(58, 6, 0)]
const GUARD := [Vector3(0.28, -0.2, -0.6), Vector3(18, 72, 0)]
const CHARGE := [Vector3(0.4, -0.05, -0.4), Vector3(105, -25, 0)]
const PLUNGE := [Vector3(0.05, -0.3, -0.5), Vector3(-80, 0, 0)]

# Every sword move. poise 3 or more counts as heavy: it breaks shields.
const MOVES := {
	right = {power = 1.0, reach = 1.0, arc = 1.0, poise = 1.0, time = 1.0, tilt = 0.3, back = true,
		from = [Vector3(0.45, -0.1, -0.45), Vector3(25, -85, 0)], to = [Vector3(-0.35, -0.35, -0.55), Vector3(-12, 80, 0)]},
	left = {power = 1.0, reach = 1.0, arc = 1.0, poise = 1.0, time = 1.0, tilt = -0.3, back = false,
		from = [Vector3(-0.35, -0.12, -0.5), Vector3(25, 85, 0)], to = [Vector3(0.45, -0.35, -0.5), Vector3(-12, -80, 0)]},
	down = {power = 1.5, reach = 1.0, arc = 1.0, poise = 3.0, time = 1.25, tilt = 1.45, back = true,
		from = [Vector3(0.12, 0.0, -0.4), Vector3(115, -8, 0)], to = [Vector3(0.0, -0.42, -0.65), Vector3(-48, 4, 0)]},
	charged = {power = 2.8, reach = 1.25, arc = 1.0, poise = 4.0, time = 1.25, tilt = 1.1, back = true,
		from = [Vector3(0.4, 0.05, -0.4), Vector3(115, -30, 0)], to = [Vector3(-0.2, -0.45, -0.65), Vector3(-48, 30, 0)]},
	thrust = {power = 1.7, reach = 1.7, arc = 0.45, poise = 3.0, time = 1.0, tilt = 0.0, back = true,
		from = [Vector3(0.3, -0.25, -0.2), Vector3(4, 4, 0)], to = [Vector3(0.05, -0.2, -1.15), Vector3(2, 2, 0)]},
	riser = {power = 1.3, reach = 1.15, arc = 0.8, poise = 3.0, time = 1.1, tilt = -1.35, back = false, launch = 8.5,
		from = [Vector3(0.1, -0.5, -0.5), Vector3(-55, -10, 0)], to = [Vector3(0.05, 0.05, -0.5), Vector3(105, 6, 0)]},
}
const CHAIN := ["right", "left", "down"]

var game
var head: Node3D
var camera: Camera3D
var arm: Node3D
var blade_material: StandardMaterial3D
var blade_light: OmniLight3D

var class_id := ""
var stats := {}
var gear := {}        # slot: item
var bag := []         # items carried but not worn
var boons := []
var powers := [null, null]  # {id, level, wait}
var hp := 100.0
var max_hp := 100.0
var mana := 60.0
var max_mana := 60.0
var stamina := 100.0
var flasks := 3
var gold := 0

var blade_element := ""
var blade_time := 0.0

var act := "ready"    # ready, cut, charge, guard, plunge
var act_time := 0.0
var cut_length := 0.5
var move_name := "right"
var chain := 0
var chain_time := 0.0
var cut_hits := []
var cuts_landed := 0
var queued := 0.0     # an attack pressed a little early
var holding := false
var guarding := false
var parry_left := 0.0
var parry_wait := 0.0
var riposte_left := 0.0
var hurt_safe := 0.0
var phoenix_ready := true
var pose_from := REST

var dashes := 2.0     # fractions are recharge progress
var dash_left := 0.0
var dash_after := 0.0 # a cut in this window becomes a thrust
var dash_dir := Vector3.ZERO
var dodge_paid := false
var slide_left := 0.0
var slide_dir := Vector3.ZERO
var slide_held := false
var air_jumps := 1
var air_time := 0.0
var jump_early := 0.0
var last_wall := Vector3.ZERO
var pull := Vector3.ZERO    # the small step toward an enemy while cutting
var bob := 0.0
var shake := 0.0
var kick := Vector2.ZERO
var dip := 0.0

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
	camera.fov = 84
	camera.near = 0.03
	head.add_child(camera)
	var lamp := OmniLight3D.new()
	lamp.omni_range = 11
	lamp.light_energy = 0.7
	lamp.light_color = Color(1, 0.9, 0.75)
	head.add_child(lamp)
	arm = Node3D.new()
	camera.add_child(arm)
	blade_light = OmniLight3D.new()
	blade_light.omni_range = 6
	blade_light.light_energy = 0.0
	blade_light.position = Vector3(0.3, -0.1, -1.0)
	camera.add_child(blade_light)
	var c: Dictionary = D.CLASSES[id]
	gear.weapon = D.make_item(1, 0.0, "weapon", 0, c.weapon, 0)
	powers[0] = {id = c.power, level = 1, wait = 0.0}
	refresh()
	hp = max_hp
	mana = max_mana
	flasks = 3 + int(s("flasks"))
	dashes = max_dashes()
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
	## Wears an item. Returns what was worn before.
	var old = gear.get(item.slot)
	gear[item.slot] = item
	refresh()
	if item.slot == "weapon":
		build_sword()
	return old

func equip_from_bag(i: int) -> void:
	var old = equip(bag[i])
	if old == null: bag.remove_at(i)
	else: bag[i] = old

func max_dashes() -> float:
	return 2.0 + s("more_dash")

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
	if Input.is_action_just_pressed("jump"): jump()
	if Input.is_action_just_pressed("dash"): dash()
	if Input.is_action_just_pressed("slide"): slide()
	slide_held = Input.is_action_pressed("slide")
	if Input.is_action_just_pressed("attack"): press_attack()
	holding = Input.is_action_pressed("attack")
	guarding = Input.is_action_pressed("guard")
	if Input.is_action_just_pressed("guard"): press_guard()
	if Input.is_action_just_pressed("power_1"): cast(0)
	if Input.is_action_just_pressed("power_2"): cast(1)
	if Input.is_action_just_pressed("flask"): drink()

func aim() -> Vector3:
	return -camera.global_basis.z

func flat_aim() -> Vector3:
	return -global_basis.z

func eye() -> Vector3:
	return head.global_position

func body_middle() -> Vector3:
	return position + Vector3.UP * (0.45 if slide_left > 0.0 else 0.95)

func body_half() -> float:
	return 0.55 if slide_left > 0.0 else 1.05

func wish_dir() -> Vector3:
	return (global_basis.x * wish.x - global_basis.z * wish.y).limit_length(1.0)

func press_attack() -> void:
	holding = true
	if act in ["ready", "guard"]: start_cut()
	else: queued = 0.3

func press_guard() -> void:
	guarding = true
	if act == "charge":
		act = "ready"
	if parry_wait <= 0.0:
		parry_left = PARRY_TIME * (1.0 + s("parry"))
		parry_wait = 0.45

func drink() -> void:
	if flasks > 0 and hp < max_hp:
		flasks -= 1
		heal(max_hp * 0.4)
		game.fx.sound("pickup", 0.7)

func heal(amount: float) -> void:
	hp = minf(max_hp, hp + amount)

# --- Movement ---

func jump() -> void:
	jump_early = BUFFER
	try_jump()

func try_jump() -> void:
	if jump_early <= 0.0:
		return
	if is_on_floor() or air_time < COYOTE:
		velocity.y = JUMP
		if slide_left > 0.0:  # leaving a slide keeps its speed
			slide_left = 0.0
			velocity.y = JUMP * 0.92
		air_time = 1.0
	elif is_on_wall_only() and get_wall_normal().distance_to(last_wall) > 0.5:
		last_wall = get_wall_normal()
		velocity = last_wall * WALL_KICK + wish_dir() * 4.0
		velocity.y = JUMP * 1.05
		game.fx.sound("dash", 0.8)
	elif air_jumps > 0:
		air_jumps -= 1
		velocity.y = JUMP * 0.95
		var flat := Vector2(velocity.x, velocity.z).length()
		if wish != Vector2.ZERO:  # a second jump can change direction
			var way := wish_dir().normalized() * maxf(flat, RUN)
			velocity.x = way.x
			velocity.z = way.z
		game.fx.sound("dash", 1.4)
	else:
		return
	jump_early = 0.0

func dash() -> void:
	if dashes < 1.0 or dash_left > 0.0:
		return
	dashes -= 1.0
	dash_left = DASH_TIME
	dash_after = DASH_TIME + 0.15
	slide_left = 0.0
	dodge_paid = false
	dash_dir = wish_dir().normalized() if wish != Vector2.ZERO else flat_aim()
	if act in ["cut", "charge"]:
		act = "ready"
	game.fx.sound("dash")

func slide() -> void:
	## On the ground: slide. In the air: plunge.
	if not is_on_floor():
		if act != "plunge" and air_time > 0.1:
			act = "plunge"
			velocity = flat_aim() * 5.0 + Vector3.DOWN * 24.0
			game.fx.sound("heavy")
		return
	if slide_left <= 0.0:
		slide_left = SLIDE_TIME
		slide_dir = wish_dir().normalized() if wish != Vector2.ZERO else flat_aim()
		slide_held = true
		game.fx.sound("dash", 0.6)

func move(dt: float) -> void:
	var speed := RUN * maxf(0.4, 1.0 + s("move"))
	if act == "charge" or act == "guard":
		speed *= 0.65
	var target := wish_dir() * speed
	var flat := Vector3(velocity.x, 0, velocity.z)
	var grounded := is_on_floor()
	var grip := 13.0
	if s("w_ice") > 0 and grounded: grip = 2.0
	elif not grounded: grip = 1.2 if flat.length() > speed and flat.dot(target) > 0.0 else 4.5
	flat = flat.lerp(target, minf(1.0, grip * dt))
	if dash_left > 0.0:
		dash_left -= dt
		flat = dash_dir * DASH_SPEED
		velocity.y = maxf(velocity.y, 0.0)
		if dash_left <= 0.0: flat = dash_dir * speed * 1.25
	elif slide_left > 0.0:
		slide_left -= dt
		if not slide_held: slide_left = minf(slide_left, 0.1)
		slide_dir = slide_dir.slerp(flat_aim(), minf(1.0, 1.5 * dt)) if slide_dir.dot(flat_aim()) > 0.0 else slide_dir
		flat = slide_dir * lerpf(RUN * 0.9, SLIDE_SPEED, slide_left / SLIDE_TIME)
	velocity.x = flat.x + pull.x
	velocity.z = flat.z + pull.z
	if act == "plunge": velocity.y = -24.0
	else: velocity.y -= GRAVITY * maxf(0.15, 1.0 + s("w_gravity")) * (0.75 if velocity.y > 0.0 else 1.0) * dt
	var falling := velocity.y
	move_and_slide()
	velocity.x -= pull.x
	velocity.z -= pull.z
	pull = pull.lerp(Vector3.ZERO, minf(1.0, 12.0 * dt))
	if is_on_floor():
		if air_time > 0.2: dip = clampf(-falling * 0.012, 0.0, 0.25)
		air_time = 0.0
		last_wall = Vector3.ZERO
		air_jumps = 1 + int(s("triple_jump"))
		if act == "plunge": land_plunge()
		bob += Vector2(velocity.x, velocity.z).length() * dt * (0.0 if slide_left > 0.0 else 1.0)
	else:
		air_time += dt
	try_jump()
	if position.y < -10:
		position = Vector3(0, 1, 0)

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
	dash_after -= dt
	jump_early -= dt
	queued -= dt
	dashes = minf(max_dashes(), dashes + dt / DASH_RECHARGE)
	mana = minf(max_mana, mana + 4.0 * (1.0 + s("mana_regen")) * dt)
	if act != "charge" and not guarding:
		stamina = minf(100.0, stamina + STAMINA_BACK * dt)
	for p in powers:
		if p != null: p.wait -= dt
	if blade_element != "":
		blade_time -= dt
		if blade_time <= 0.0: blade_element = ""
	move(dt)
	fight(dt)
	pose_sword(dt)

# --- Sword ---

func fight(dt: float) -> void:
	act_time += dt
	match act:
		"ready":
			if queued > 0.0:
				queued = 0.0
				start_cut()
			elif guarding:
				act = "guard"
		"guard":
			if not guarding: act = "ready"
		"cut":
			var t := act_time / cut_length
			if t >= 0.2 and t <= 0.62: sweep()
			if t >= 1.0:
				act = "ready"
				chain_time = 0.45
				if holding and queued <= 0.0 and move_name != "charged":
					act = "charge"
					act_time = 0.0
		"charge":
			if not holding:
				if act_time >= CHARGE_TIME and stamina >= 15.0:
					stamina -= 15.0
					start_cut("charged")
				else:
					act = "ready"

func start_cut(forced := "") -> void:
	## What you were doing decides the move: dash = thrust, slide = riser.
	if forced != "": move_name = forced
	elif dash_after > 0.0: move_name = "thrust"
	elif slide_left > 0.0: move_name = "riser"
	else:
		chain = (chain + 1) % 3 if chain_time > 0.0 else 0
		move_name = CHAIN[chain]
	var m: Dictionary = MOVES[move_name]
	if move_name == "riser":
		slide_left = 0.0
		velocity.y = JUMP * 0.7
		air_time = 1.0
	cut_hits = []
	pose_from = [arm.position, arm.rotation_degrees]
	act = "cut"
	act_time = 0.0
	cut_length = weapon().time * m.time / (1.0 + maxf(-0.5, s("speed")))
	chain_time = cut_length + 0.45
	game.fx.sound("heavy" if m.poise >= 3.0 else "swing", 1.0 / weapon().size)
	step_in(m)
	var color := blade_color()
	get_tree().create_timer(cut_length * 0.22, false).timeout.connect(func():
		if is_instance_valid(camera): game.fx.slash(camera, m.tilt, deg_to_rad(weapon().arc * m.arc), weapon().reach * m.reach, color, m.back))
	if move_name == "charged" and s("sword_light") > 0:
		game.shoot(self, "wave", eye(), aim(), cut_power() * 1.5, blade_element)

func step_in(m: Dictionary) -> void:
	## Close a small gap to the enemy you are looking at.
	var best := 99.0
	for e in game.enemies:
		var gap: Vector3 = e.position - position
		gap.y = 0
		var far: float = gap.length() - e.radius
		if far > weapon().reach * m.reach * 0.7 and far < weapon().reach * m.reach + 2.5 and far < best and flat_aim().angle_to(gap) < 0.5 and game.clear_path(eye(), e.middle()):
			best = far
			pull = gap.normalized() * minf(12.0, (far - weapon().reach * m.reach * 0.6) * 12.0)

func in_reach(at: Vector3, size: float, reach: float, arc: float) -> bool:
	var gap := at - position
	gap.y = 0
	if gap.length() - size > reach: return false
	return gap.length() < size + 0.7 or rad_to_deg(flat_aim().angle_to(gap)) < arc

func sweep() -> void:
	var m: Dictionary = MOVES[move_name]
	var reach: float = weapon().reach * m.reach
	var arc: float = weapon().arc * m.arc
	if move_name == "down" and s("whirl") > 0: arc = 181.0
	for shot in game.shots.duplicate():
		if shot.hostile and shot.can_reflect() and shot not in cut_hits and in_reach(shot.position, 0.4, reach + 0.4, maxf(arc, 50.0)) and absf(shot.position.y - eye().y) < 1.8:
			cut_hits.append(shot)
			deflected(shot, false)
	for b in game.arena.braziers:
		if b.wait <= 0.0 and b not in cut_hits and in_reach(b.at, 0.5, reach, arc):
			cut_hits.append(b)
			b.wait = 6.0
			imbue(b.element)
			game.fx.burst(b.at + Vector3.UP * 1.3, D.ELEMENTS[b.element].color, 24, 6.0)
			game.blast(b.at, 3.5, magic_power() * 0.5, "echo", 0.0, b.element)
	for e in game.enemies.duplicate():
		if e in cut_hits or e.dead or not in_reach(e.position, e.radius, reach, arc):
			continue
		var up: float = e.position.y - position.y
		if up > 3.4 or up + e.height < -1.0 or not game.clear_path(eye(), e.middle()):
			continue
		cut_hits.append(e)
		var power: float = cut_power() * m.power
		if riposte_left > 0.0 and s("riposte") > 0:
			power *= 2.0
			riposte_left = 0.0
		cuts_landed += 1
		var strong: bool = m.poise >= 3.0
		mana = minf(max_mana, mana + 2.0 + s("cut_mana"))
		add_shake(0.05 if strong else 0.025)
		game.rumble(0.3, 0.5 if strong else 0.0, 0.12 if strong else 0.06)
		game.hit_stop(0.07 if strong else 0.035)
		if not is_on_floor() and velocity.y < 2.0:
			velocity.y = 2.0  # cutting keeps you in the air
		if m.has("launch"): e.launch(m.launch)
		game.hurt_enemy(e, power, "blade", m.poise, blade_element)
		if s("echo_cut") > 0 and not e.dead:
			game.hurt_enemy(e, power * 0.4, "echo", 0.0, blade_element)
		if s("storm_third") > 0 and cuts_landed % 3 == 0:
			game.lightning(e.middle(), magic_power(), 4, "echo")

func land_plunge() -> void:
	act = "ready"
	var big := s("big_plunge") > 0
	var reach := 6.5 if big else 3.4
	add_shake(0.12)
	dip = 0.3
	game.fx.sound("boom")
	game.fx.sphere(position, reach, blade_color().lightened(0.3))
	for e in game.blast(position, reach, cut_power() * (2.2 if big else 1.4), "blade", 4.0, blade_element):
		if not e.dead: e.launch(5.0)

func imbue(element: String) -> void:
	if element == "":
		return
	if blade_element != element:
		game.say("Your blade takes on %s" % D.ELEMENTS[element].name, D.ELEMENTS[element].color)
	blade_element = element
	blade_time = IMBUE_TIME
	game.fx.sound("cast", 0.8)

func blade_color() -> Color:
	return D.ELEMENTS[blade_element].color if blade_element != "" else D.RARITIES[gear.weapon.rarity].color

func deflected(shot, perfect: bool) -> void:
	## Sends an enemy bolt back, and catches its element on the blade.
	game.reflects += 1
	imbue(shot.element)
	shot.reflect(perfect)
	if perfect and s("split_return") > 0:
		for turn in [-0.25, 0.25]:
			game.shoot(self, "returned", shot.position, shot.way.rotated(Vector3.UP, turn), shot.power, shot.element)
	game.fx.sound("parry", 1.0 if perfect else 1.3)
	game.fx.number(shot.position, "PERFECT RETURN" if perfect else "DEFLECT", Color.GOLD if perfect else Color.WHITE, perfect)
	game.hit_stop(0.05)
	add_shake(0.04)
	game.rumble(0.7, 0.2, 0.1)
	game.train("guard", 6.0)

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
	var facing: bool = to.length() < 0.5 or flat_aim().angle_to(to) < deg_to_rad(75)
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
	var element: String = D.POWERS[p.id].get("element", "")
	if s("cast_imbue") > 0: imbue(element)
	match p.id:
		"blade_wave": game.shoot(self, "wave", eye(), aim(), power * 1.8, blade_element)
		"firebolt": game.shoot(self, "fire", eye() + aim() * 0.5, aim(), power * 2.2, "fire")
		"frost_nova": nova(power * 1.3, 7.0)
		"chain_lightning":
			game.lightning(eye() - Vector3.UP * 0.3, power * 1.7, 6, "power", aim(), "storm")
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
	game.blast(position, reach, power, "power", 2.0, "frost")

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
			game.hurt_enemy(e, power, "power", 3.0, blade_element)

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
	match act:
		"cut":
			var m: Dictionary = MOVES[move_name]
			var t := act_time / cut_length
			if t < 0.2: goal = mix(pose_from, m.from, ease(t / 0.2, 0.4))
			elif t < 0.52: goal = mix(m.from, m.to, ease((t - 0.2) / 0.32, 0.35))
			else: goal = mix(m.to, REST, smoothstep(0.6, 1.0, t))
			quick = 1000.0
		"charge": goal = CHARGE
		"guard": goal = GUARD
		"plunge": goal = PLUNGE
	var w := minf(1.0, quick * dt)
	var sway := Vector3(sin(bob * 0.7) * 0.014, absf(cos(bob * 0.7)) * 0.016 - clampf(velocity.y, -10, 10) * 0.004, 0)
	arm.position = arm.position.lerp(goal[0] + sway, w)
	arm.rotation_degrees = arm.rotation_degrees.lerp(goal[1], w)
	var shine: float = 0.03 + 0.1 * gear.weapon.rarity
	if blade_element != "": shine = 1.6 if blade_time > 2.0 or fmod(blade_time, 0.4) > 0.2 else 0.5
	if act == "charge" and act_time >= CHARGE_TIME: shine += 2.5
	blade_material.emission = blade_color()
	blade_material.emission_energy_multiplier = shine
	blade_light.light_color = blade_color()
	blade_light.light_energy = 1.4 if blade_element != "" else 0.0
	shake = move_toward(shake, 0.0, 0.35 * dt)
	dip = lerpf(dip, 0.0, minf(1.0, 9.0 * dt))
	kick = kick.lerp(Vector2.ZERO, minf(1.0, 9.0 * dt))
	head.position.y = lerpf(head.position.y, 0.85 if slide_left > 0.0 else 1.62, minf(1.0, 14.0 * dt))
	camera.position.y = -dip
	var lean := -wish.x * 0.018 + (0.06 if slide_left > 0.0 else 0.0)
	camera.rotation = Vector3(kick.y + randf_range(-shake, shake) * 0.3, kick.x + randf_range(-shake, shake) * 0.3, lerpf(camera.rotation.z, lean, minf(1.0, 10.0 * dt)))
	var fast := Vector2(velocity.x, velocity.z).length()
	camera.fov = lerpf(camera.fov, 84.0 + clampf(fast - RUN, 0.0, 16.0) * 0.8, minf(1.0, 11.0 * dt))

func mix(a: Array, b: Array, t: float) -> Array:
	return [a[0].lerp(b[0], t), a[1].lerp(b[1], t)]
