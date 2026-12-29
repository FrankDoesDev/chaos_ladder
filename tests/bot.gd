extends SceneTree
## Plays the real game from start to finish, then checks the rules.
## godot --headless --fixed-fps 60 --path . --script res://tests/bot.gd -- [seed]

const LIMIT := 60 * 60 * 15  # 15 game minutes
var main
var p
var fails := 0
var passes := 0

func check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if ok:
		passes += 1
	else:
		fails += 1

func _initialize() -> void:
	run()

func fresh() -> void:
	if main != null:
		main.queue_free()
		await process_frame
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await physics_frame
	main.screen = ""
	p = main.player
	p.bot = true

func go(to: Vector2) -> void:
	p.move_input = (to - p.position).normalized()

func run() -> void:
	await fresh()
	var args := OS.get_cmdline_user_args()
	seed(int(args[0]) if args.size() > 0 else 1)
	await rules()
	await fresh()
	await playthrough()
	print("RESULT: %d passed, %d failed" % [passes, fails])
	quit(1 if fails > 0 or passes < 15 else 0)

func rules() -> void:
	check(not main.walkable(Vector2(-50, 50), 16), "outside the map is blocked")
	check(main.walkable(Vector2(1100, 450), 16), "path to the field is open")
	check(not main.buy_potion(), "can't shop away from the smith")
	p.position = main.SMITH + Vector2(0, 40)
	p.col = 500
	check(main.buy_potion() and p.potions == 3, "buy a potion")
	var before: float = p.attack_power()
	check(main.sharpen() and p.attack_power() == before + 4, "sharpen the sword")

	for e in main.enemies.duplicate():
		main.enemies.erase(e)
		e.free()
	p.position = Vector2(1400, 500)
	var g = main.spawn("guard", Vector2(1450, 500), main.FIELD)
	var hp: float = p.hp
	p.try_parry()
	p.take_hit(10, g, true)
	check(p.hp == hp and g.state == "stagger", "parry blocks damage and staggers")
	var ghp: float = g.hp
	check(main.partner.try_switch() and g.hp < ghp, "switch hits the staggered enemy")
	check(g.hp <= 0 or g.pick_target() == main.partner, "partner draws the enemy after a switch")
	check(not main.partner.try_switch(), "only one switch per stagger")
	p.parry_time = 1.0
	p.take_hit(10, g, false)
	check(p.hp < hp, "red attacks go through a parry")
	hp = p.hp
	p.hurt_safe = 0.0
	p.stamina = 100
	p.try_dash()
	p.take_hit(10, g, true)
	check(p.hp == hp, "dash avoids damage")
	p.state = "free"
	p.start_charge()
	p.charge = p.CHARGE_READY + 0.05
	p.release_charge()
	check(main.stats.perfects == 1, "perfect skill timing")
	p.hurt_safe = 0.0
	p.parry_time = 0.0
	p.take_hit(9999, g, true)
	check(main.screen == "dead", "death ends the run")
	main.return_to_town()
	check(main.active() and p.hp == p.max_hp, "testing respawn works")

func playthrough() -> void:
	var frames := 0
	var boss_start := 0.0
	var shopped := false
	while frames < LIMIT and main.screen == "":
		frames += 1
		await physics_frame
		if main.boss != null and boss_start == 0.0:
			boss_start = main.stats.time
		p.move_input = Vector2.ZERO
		if p.state == "dead":
			break
		if p.hp < p.max_hp * 0.45 and p.potions > 0:
			p.try_drink()
		main.partner.try_switch()
		var foe = main.nearest_enemy(p.position, 420.0)
		if foe != null:
			fight(foe)
		elif p.level < main.BOSS_LEVEL:
			var prey = main.nearest_enemy(p.position, 9999.0)
			if p.position.x < 1210:
				go(Vector2(1260, 450) if absf(p.position.y - 450) < 40 else Vector2(900, 450))
			elif prey != null:
				go(prey.position)
				steer()
		elif not shopped:
			# Walking back is dull to simulate; shop as if we had walked.
			shopped = true
			p.position = main.SMITH + Vector2(0, 40)
			while main.sharpen(): pass
			while main.buy_potion(): pass
			print("shopped: attack %d, potions %d, at %ds" % [p.attack_power(), p.potions, main.stats.time])
			p.position = Vector2(3150, 450)
		else:
			go(Vector2(3700, 450))
	print("run: screen=%s level=%d stats=%s boss_fight=%ds" % [main.screen, p.level, main.stats, main.stats.time - boss_start])
	check(main.screen == "clear", "bot clears the floor from a fresh start")

var stuck_at := Vector2.ZERO
var detour := 0
func steer() -> void:
	if detour > 0:
		detour -= 1
		p.move_input = p.move_input.rotated(PI / 2)
	elif p.position.distance_to(stuck_at) < 0.5:
		detour = 40
	stuck_at = p.position

func fight(foe) -> void:
	var gap: Vector2 = foe.position - p.position
	p.facing = gap.normalized()
	for e in main.enemies:
		var d: float = e.position.distance_to(p.position)
		if e.state == "windup" and e.attack == "slam" and d < e.slam_radius() + 40:
			p.move_input = (p.position - e.position).normalized()
			if e.timer < 0.3: p.try_dash()
			return
		if e.state == "windup" and e.attack == "arc" and e.timer < 0.12 and d < e.reach() + 30:
			p.try_parry()
			return
		if e.state == "charge" and d < e.radius + 90:
			p.try_parry()
			return
	if p.state == "charge":
		if p.charge > p.CHARGE_READY + 0.05: p.release_charge()
	elif foe.state == "stagger" and foe.timer > 0.8 and p.stamina > 60 and gap.length() < 140:
		p.start_charge()
	elif gap.length() > foe.radius + 55:
		go(foe.position)
		steer()
	elif foe.state != "windup":
		p.try_attack()
