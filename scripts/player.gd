extends "res://scripts/actor.gd"

# --- Tuning: change these first when combat feels wrong ---
const SPEED := 235.0
const DASH_SPEED := 720.0
const DASH_TIME := 0.18
const DASH_COST := 22.0
const SWING_TIME := 0.26
const SWING_REACH := 74.0
const PARRY_WINDOW := 0.2
const PARRY_COOLDOWN := 0.55
const CHARGE_READY := 0.5      # hold this long before a skill works
const PERFECT_WINDOW := 0.24   # then release within this time for a perfect
const SKILL_COST := 30.0
const SKILL_REACH := 120.0
const STAMINA_REGEN := 30.0
const DRINK_TIME := 0.7

var stamina := 100.0
var level := 1
var xp := 0
var col := 40
var potions := 2
var sword_bonus := 0

var state := "free"  # free, dash, swing, charge, recover, drink, dead
var timer := 0.0
var charge := 0.0
var combo := 0
var combo_timer := 0.0
var parry_time := 0.0
var parry_cd := 0.0
var hurt_safe := 0.0
var dash_dir := Vector2.RIGHT

var bot := false  # tests drive move_input/facing directly
var move_input := Vector2.ZERO

func attack_power() -> float:
	return 10.0 + (level - 1) * 3.0 + sword_bonus

func xp_needed() -> int:
	return level * 50

func _physics_process(dt: float) -> void:
	queue_redraw()
	if not main.active() or state == "dead":
		return
	if not bot:
		move_input = Input.get_vector("left", "right", "up", "down")
		if state in ["free", "charge"]:
			facing = (get_global_mouse_position() - position).normalized()
	flash -= dt
	parry_time -= dt
	parry_cd -= dt
	hurt_safe -= dt
	combo_timer -= dt
	timer -= dt
	if combo_timer <= 0.0:
		combo = 0
	if state in ["free", "drink"]:
		stamina = minf(100.0, stamina + STAMINA_REGEN * dt)

	match state:
		"free":
			move_by(move_input * SPEED * dt)
		"charge":
			charge += dt
			move_by(move_input * SPEED * 0.45 * dt)
		"dash":
			move_by(dash_dir * DASH_SPEED * dt)
			if timer <= 0.0:
				state = "free"
		"swing":
			move_by(facing * 70.0 * dt)
			if timer <= 0.0:
				state = "free"
		"drink":
			move_by(move_input * SPEED * 0.4 * dt)
			if timer <= 0.0:
				hp = minf(max_hp, hp + max_hp * 0.45)
				main.fx.text(position, "+HP", Color.LIGHT_GREEN)
				state = "free"
		"recover":
			if timer <= 0.0:
				state = "free"

	if not bot:
		read_buttons()

func read_buttons() -> void:
	if Input.is_action_just_pressed("dash"): try_dash()
	if Input.is_action_just_pressed("parry"): try_parry()
	if Input.is_action_pressed("attack"): try_attack()
	if Input.is_action_just_pressed("skill"): start_charge()
	if state == "charge" and not Input.is_action_pressed("skill"): release_charge()
	if Input.is_action_just_pressed("potion"): try_drink()
	if Input.is_action_just_pressed("switch"): main.partner.try_switch()

func try_dash() -> void:
	# Dashing cancels a swing or charge, but not skill recovery.
	if state not in ["free", "swing", "charge"] or stamina < DASH_COST:
		return
	stamina -= DASH_COST
	dash_dir = move_input.normalized() if move_input != Vector2.ZERO else -facing
	state = "dash"
	timer = DASH_TIME

func try_parry() -> void:
	if state not in ["free", "swing", "charge"] or parry_cd > 0.0:
		return
	state = "free"
	parry_time = PARRY_WINDOW
	parry_cd = PARRY_COOLDOWN

func try_attack() -> void:
	if state != "free":
		return
	combo += 1
	var finisher := combo == 3
	state = "swing"
	timer = SWING_TIME * (1.5 if finisher else 1.0)
	combo_timer = timer + 0.35
	main.fx.slash(position, facing, SWING_REACH, 1.1, Color(0.8, 0.9, 1))
	main.hit_enemies(position, facing, SWING_REACH, 1.1, attack_power() * (1.6 if finisher else 1.0), false)
	if finisher:
		combo = 0

func start_charge() -> void:
	if state == "free" and stamina >= SKILL_COST:
		state = "charge"
		charge = 0.0

func charge_is_perfect() -> bool:
	return charge >= CHARGE_READY and charge <= CHARGE_READY + PERFECT_WINDOW

func release_charge() -> void:
	if state != "charge":
		return
	if charge < CHARGE_READY:
		state = "free"
		main.fx.text(position, "too early", Color.GRAY)
		return
	var perfect := charge_is_perfect()
	stamina -= SKILL_COST
	state = "recover"
	timer = 0.15 if perfect else 0.6
	var from := position
	for i in 10:
		move_by(facing * 9.0)
	main.fx.slash(from, facing, SKILL_REACH + 60, 0.7, Color.CYAN if perfect else Color.STEEL_BLUE)
	if perfect:
		main.stats.perfects += 1
		main.fx.text(from, "PERFECT", Color.CYAN)
	main.hit_enemies(from, facing, SKILL_REACH + 60, 0.7, attack_power() * (3.5 if perfect else 2.0), perfect)

func try_drink() -> void:
	if state == "free" and potions > 0 and hp < max_hp:
		potions -= 1
		state = "drink"
		timer = DRINK_TIME

func take_hit(damage: float, from, parryable: bool) -> void:
	if state in ["dash", "dead"] or hurt_safe > 0.0:
		return
	if parry_time > 0.0 and parryable:
		parry_time = 0.0
		parry_cd = 0.0
		stamina = minf(100.0, stamina + 20.0)
		main.stats.parries += 1
		main.fx.text(position, "PARRY", Color.GOLD)
		main.impact(6.0, 0.08)
		from.lose_poise()
		return
	hp -= damage
	flash = 0.12
	hurt_safe = 0.5
	main.fx.text(position, str(int(damage)), Color.TOMATO)
	main.impact(9.0, 0.05)
	if state in ["charge", "drink"]:
		state = "free"
	if hp <= 0.0:
		hp = 0.0
		state = "dead"
		main.player_died(from.title)

func gain(new_xp: int, new_col: int) -> void:
	xp += new_xp
	col += new_col
	while xp >= xp_needed():
		xp -= xp_needed()
		level_up()

func level_up() -> void:
	level += 1
	max_hp += 20.0
	hp = max_hp
	main.fx.text(position, "LEVEL %d" % level, Color.YELLOW)
	main.crowd_reacts("level")

func _draw() -> void:
	draw_body(Color(0.25, 0.55, 0.95) if state != "dead" else Color.DIM_GRAY)
	if parry_time > 0.0:
		draw_arc(Vector2.ZERO, radius + 9, 0, TAU, 32, Color.GOLD, 4)
	if state == "dash":
		draw_circle(-dash_dir * 18, radius * 0.8, Color(0.4, 0.7, 1, 0.35))
	if state == "charge":
		var fill := minf(charge / CHARGE_READY, 1.0)
		var c := Color.STEEL_BLUE
		if charge_is_perfect():
			c = Color.CYAN
			draw_circle(Vector2.ZERO, radius + 14, Color(0, 1, 1, 0.3))
		draw_arc(Vector2.ZERO, radius + 14, -PI / 2, -PI / 2 + TAU * fill, 32, c, 5)
