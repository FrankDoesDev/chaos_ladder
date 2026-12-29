extends SceneTree
## Checks the rules, then a bot climbs until it dies.
## godot --headless --fixed-fps 60 --path . --script res://tests/bot.gd -- <seed> <class> <art level> <rules|climb>

const Save := preload("res://scripts/save.gd")
const D := preload("res://scripts/data.gd")
const MAX_FLOOR := 30
var game
var p
var passes := 0
var fails := 0
var started := Time.get_ticks_msec()

func _initialize() -> void:
	run()

func check(ok: bool, what: String) -> void:
	if ok: passes += 1
	else:
		fails += 1
		print("FAIL  " + what)

func run() -> void:
	var a := OS.get_cmdline_user_args()
	seed(int(a[0]))
	Save.path = "user://test_%s_%s_%s.json" % [a[0], a[1], a[2]]
	if FileAccess.file_exists(Save.path): DirAccess.remove_absolute(Save.path)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	seed(int(a[0]))
	for art in game.save.arts: game.save.arts[art].level = int(a[2])
	if a[3] == "rules": await rules()
	else: await climb(a[1])
	DirAccess.remove_absolute(Save.path)
	print("RESULT %s: %d passed, %d failed" % [" ".join(a), passes, fails])
	quit(1 if fails > 0 or passes == 0 else 0)

func begin(id: String) -> void:
	game.start_run(id)
	p = game.player
	p.bot = true
	await physics_frame

func ticks(n: int) -> void:
	for i in n: await physics_frame

func quiet_floor() -> void:
	game.waves = []
	for e in game.enemies.duplicate(): e.free()
	game.enemies = []
	game.cleared = true
	p.position = Vector3(0, 0.05, 0)
	p.rotation = Vector3.ZERO
	p.hp = p.max_hp
	p.hurt_safe = 0.0
	p.stamina = 100.0
	p.mana = p.max_mana

func dummy(kind: String, at: Vector3):
	var e = game.spawn_enemy(kind, at)
	e.state = "rest"
	e.timer = 999.0
	return e

func rules() -> void:
	for id in D.CLASSES:
		await begin(id)
		check(p.powers[0].id == D.CLASSES[id].power and p.gear.weapon.type == D.CLASSES[id].weapon, id + " starts with its kit")
		game.go_to_hub()
		await physics_frame
	await begin("swordsman")
	quiet_floor()
	var e = dummy("husk", Vector3(0, 0, -2))
	await ticks(2)
	var hp: float = e.hp
	p.press_attack(); p.holding = false
	await ticks(35)
	check(e.hp < hp, "a cut in front hits")
	e.position = Vector3(0, 0, 2.2); e.knock = Vector3.ZERO; hp = e.hp
	p.press_attack(); p.holding = false
	await ticks(35)
	check(e.hp == hp, "a cut does not hit behind you")
	p.hurt_safe = 0; p.guarding = false
	p.position = Vector3.ZERO
	e.position = Vector3(0, 0, -2)
	p.press_guard(); p.guarding = false
	check(p.take_hit(10, e.position, true, e) == "parried" and e.state == "stagger", "parry staggers")
	p.hurt_safe = 0; p.parry_wait = 0; hp = p.hp
	p.press_guard(); p.guarding = false
	check(p.take_hit(10, e.position, false, e) == "hit" and p.hp < hp, "red attacks go through a parry")
	p.hurt_safe = 0; p.parry_wait = 0
	p.press_guard(); p.guarding = false
	check(p.take_hit(10, Vector3(0, 0, 3), true, e) == "hit", "no parry from behind")
	p.hurt_safe = 0; p.stamina = 100
	p.dash()
	check(p.take_hit(10, e.position, false, e) == "dodged", "dash dodges red attacks")
	await ticks(30)
	for id in D.POWERS:
		quiet_floor()
		for i in 3: dummy("brute", Vector3(i - 1, 0, -4))
		await ticks(2)
		var total: float = game.enemies.reduce(func(s, x): return s + x.hp, 0.0)
		p.powers[0] = {id = id, level = 1, wait = 0.0}
		p.mana = 999; p.hp = p.max_hp * 0.5
		if id == "meteor": p.head.rotation.x = -0.4
		check(p.cast(0), id + " casts")
		await ticks(150)
		p.head.rotation.x = 0
		if id == "mend": check(p.hp > p.max_hp * 0.7, "mend heals")
		else: check(game.enemies.reduce(func(s, x): return s + x.hp, 0.0) < total, id + " deals damage")
		check(not p.cast(0) or D.POWERS[id].cooldown < 2.5, id + " has a cooldown")
		for s in game.summons.duplicate(): game.lose_summon(s)
	for c in D.CHANGES:
		game.changes = [c]
		game.floor_number = 4
		game.load_floor()
		await ticks(150)
		check(game.enemies.size() + game.waves.size() > 0 or game.cleared, c + " floor runs")
	game.changes = ["swarm"]; game.plan_waves()
	var many: int = game.waves.reduce(func(s, w): return s + w.size(), 0)
	game.changes = ["giants"]; game.plan_waves()
	check(many > game.waves.reduce(func(s, w): return s + w.size(), 0) * 2, "swarm brings far more than giants")
	game.changes = []; p.refresh()
	await moves()
	await elements()
	await pages()
	for u in D.UNIQUES: p.stats[u[0]] = 1.0
	quiet_floor()
	p.phoenix_ready = true
	check(p.take_hit(99999, Vector3(0, 0, -1), false) == "hit" and p.hp > 0 and game.playing(), "phoenix saves you once")
	var item: Dictionary = D.make_item(5, 0.0, "chest", 3)
	var before: float = p.s("armor")
	p.equip(item)
	check(p.s("armor") > before, "armor counts when worn")
	game.floor_number = 7; game.changes = []
	quiet_floor(); game.cleared = false
	await ticks(3)
	check(game.pickups.filter(func(x): return x.kind == "ladder").size() == 2, "two ladders after a clear")
	var ladders: Array = game.pickups.filter(func(x): return x.kind == "ladder")
	check(ladders[1].changes.size() == ladders[0].changes.size() + 1, "the risky ladder has one more change")
	game.use(ladders[1], 0)
	check(game.mode == "boon" and game.risky, "ladder leads to boons")
	p.gold = 1000
	var cut: float = p.cut_power()
	check(game.buy("temper") and p.cut_power() > cut, "tempering raises damage")
	game.take_boon(0)
	check(game.floor_number == 8 and game.playing() and p.boons.size() == 1, "climbing goes up one floor")
	p.hurt_safe = 0; p.phoenix_ready = false
	var echoes: int = game.save.echoes
	game.train("blade", 500.0)
	p.take_hit(99999, Vector3.ZERO, false)
	check(game.mode == "dead" and game.save.echoes > echoes, "death pays echoes")
	var again = Save.new()
	check(again.arts.blade.level == game.save.arts.blade.level and again.arts.blade.level > 1, "arts survive on disk")
	var tally := [0, 0, 0, 0, 0]
	for i in 5000: tally[D.roll_rarity(0.0)] += 1
	check(tally[0] > tally[1] and tally[1] > tally[2] and tally[2] > tally[3] and tally[3] > tally[4] and tally[4] > 0, "rarities fall off: %s" % [tally])

# --- The climb ---

func climb(id: String) -> void:
	await begin(id)
	var log_line := []
	var last := 0
	var t0 := 0.0
	var stuck := 0.0
	while Time.get_ticks_msec() - started < 40000:
		await physics_frame
		if game.floor_number != last:
			last = game.floor_number
			stuck = game.run_time
		match game.mode:
			"dead": break
			"boon":
				log_line.append("F%d %ds hp%d%%" % [game.floor_number, game.run_time - t0, 100 * p.hp / p.max_hp])
				t0 = game.run_time
				if game.floor_number >= MAX_FLOOR: break
				if p.hp < p.max_hp * 0.6: game.buy("heal")
				while game.buy("temper"): pass
				game.take_boon(0)
			"play":
				if game.run_time - stuck > 100.0:
					check(false, "floor %d finishes within 100 seconds (%s)" % [last, game.enemies.map(func(e): return [e.kind, e.state, e.position])])
					break
				play()
		if game.mode == "dead": break
	print("%s: %s | ended %s on floor %d after %ds, kills %d parries %d" % [id, ", ".join(log_line), game.mode, game.floor_number, game.run_time, game.kills, game.parries])
	check(game.floor_number >= 2, "bot gets off the first floor")

func face(at: Vector3) -> void:
	var gap: Vector3 = at - p.eye()
	p.rotation.y = lerp_angle(p.rotation.y, atan2(-gap.x, -gap.z), 0.25)
	p.head.rotation.x = clampf(atan2(gap.y, Vector2(gap.x, gap.z).length()), -1.2, 1.2)

func walk(to: Vector3) -> void:
	var way: Vector3 = game.arena.way_to(p.position, to)
	p.wish = Vector2(p.global_basis.x.dot(way), -p.global_basis.z.dot(way))

func play() -> void:
	p.wish = Vector2.ZERO
	p.holding = false
	p.guarding = false
	if p.hp < p.max_hp * 0.4: p.drink()
	if game.cleared:
		for it in game.pickups:
			if it.kind == "item":
				if D.item_worth(it.item) > D.item_worth(p.gear.get(it.item.slot)):
					game.use(it, 1)
					return
			elif it.kind == "tome" and p.powers[1] == null:
				game.use(it, 1)
				return
		game.use(game.pickups.filter(func(x): return x.kind == "ladder")[0], 0)
		return
	var foe = null
	var near := 99.0
	for e in game.enemies:
		var d: float = e.flat_gap(p) - e.radius
		if d < near:
			near = d
			foe = e
		var closing: bool = d < 2.8
		if e.state == "windup" and e.timer < 0.12 and closing:
			if e.attack in ["slam", "burst"]:
				if randf() > 0.12: continue
				p.wish = Vector2(0, -1)
				p.dash()
				return
			if e.attack == "swipe" and randf() < 0.08:  # human-like: misses about half
				face(e.middle()); p.press_guard()
				return
		if e.state == "lunge" and closing and randf() < 0.05:
			p.press_guard()
			return
	for c in game.world.get_children():
		if c.has_method("touch") and c.hostile and c.position.distance_to(p.eye()) < 2.2 and randf() < 0.05: p.press_guard()
		elif c.get("ring") != null and absf(c.position.distance_to(p.position) - c.size) < 1.6 and randf() < 0.12: p.jump()
	if foe == null:
		return
	face(foe.middle())
	for i in 2:
		var power = p.powers[i]
		if power != null and power.wait <= 0.0 and p.mana >= p.power_cost(power) and near < 7.0 and (power.id != "mend" or p.hp < p.max_hp * 0.6): p.cast(i)
	if near > p.weapon().reach * 0.75 or not game.clear_path(p.eye(), foe.middle()): walk(foe.position)
	elif p.act == "ready": p.press_attack(); p.holding = false

# --- New movement, combat and pages ---

func fresh() -> void:
	quiet_floor()
	for s in game.shots.duplicate(): s.end()
	p.velocity = Vector3.ZERO; p.pull = Vector3.ZERO; p.wish = Vector2.ZERO; p.head.rotation = Vector3.ZERO
	p.act = "ready"; p.dashes = 2.0; p.dash_left = 0; p.dash_after = 0; p.slide_left = 0; p.chain_time = 0; p.queued = 0
	p.blade_element = ""; p.parry_left = 0; p.parry_wait = 0; p.guarding = false; p.holding = false
	await ticks(3)

func swing(n := 40) -> void:
	p.press_attack(); p.holding = false
	await ticks(n)

func moves() -> void:
	game.changes = []; game.floor_number = 1; game.load_floor(); p.refresh()
	await fresh()
	p.jump(); await ticks(12)
	var y: float = p.velocity.y
	p.jump(); check(p.velocity.y > y and p.air_jumps == 0, "a second jump works in the air")
	p.jump(); await ticks(2); check(p.air_jumps == 0 and p.velocity.y < p.JUMP, "but not a third")
	await ticks(90); await fresh()
	p.dash(); await ticks(20); p.dash(); await ticks(20); p.dash()
	check(p.dash_left <= 0.0 and p.dashes < 1.0, "two dashes, then a wait")
	await ticks(110); check(p.dashes >= 1.0, "dashes come back")
	await fresh()
	p.wish = Vector2(0, 1); p.slide(); await ticks(10)
	check(Vector2(p.velocity.x, p.velocity.z).length() > p.RUN * 1.3 and p.body_half() < 0.7, "sliding is fast and low")
	await fresh()
	var e = dummy("husk", Vector3(0, 0, -2.4)); await ticks(2)
	p.dash_after = 0.3; p.press_attack(); p.holding = false; check(p.move_name == "thrust", "a cut out of a dash thrusts")
	await ticks(50); await fresh()
	e = dummy("husk", Vector3(0, 0, -2.0)); e.hp = 999; await ticks(2)
	p.slide_left = 0.3; p.slide_held = true; p.slide_dir = Vector3.FORWARD * 0.01
	p.press_attack(); p.holding = false; await ticks(22)
	check(p.move_name == "riser" and e.state == "air" and e.position.y > 0.2, "a cut out of a slide throws enemies up")
	await ticks(120); check(e.state != "air" and e.position.y < 0.3, "and they land again")
	await fresh()
	e = dummy("husk", Vector3(1, 0, -1)); e.hp = 999; await ticks(2)
	p.position.y = 3.0; await ticks(8); p.slide(); check(p.act == "plunge", "slide in the air plunges"); await ticks(20)
	check(e.hp < 999 and p.act == "ready", "plunging hurts what it lands near")
	await fresh()
	e = dummy("husk", Vector3(0, 0, -3.6)); e.hp = 999; await ticks(2)
	await swing(); check(e.hp < 999, "cuts step in to reach a close enemy")
	await fresh()  # wall kick against the arena's edge
	p.position = Vector3(0, 2.5, -game.arena.size + 0.5); p.air_time = 1.0; p.air_jumps = 0
	for i in 30:
		p.wish = Vector2(0, 1); await ticks(1)
		if p.is_on_wall_only(): break
	if p.is_on_wall_only():
		p.jump(); check(p.velocity.y > 6 and p.velocity.z > 3, "jumping off a wall kicks away from it")
	else: check(false, "bot reaches the wall")
	# deflecting
	await fresh()
	e = dummy("hexer", Vector3(0, 0, -9)); e.element = "fire"; e.hp = 999; await ticks(2)
	game.shoot(e, "hex", Vector3(0, 1.4, -4.5), Vector3(0, 0, 1), 10, "fire")
	await ticks(4); await swing(50)
	check(game.reflects > 0 and p.hp == p.max_hp, "a cut sends a bolt back")
	check(p.blade_element == "fire", "and the blade takes its element")
	check(e.hp < 999, "and it hits where you look")
	await fresh()
	var spot := Vector3.ZERO  # somewhere no pillar is in the way
	for i in 40:
		spot = Vector3(sin(i * 0.4), 0, -cos(i * 0.4)) * 6.0
		if absf(spot.x) > 2.0 and game.clear_path(Vector3(0, 1.4, -1), spot + Vector3.UP): break
	e = dummy("hexer", spot); e.hp = 999; await ticks(2)
	game.shoot(e, "hex", Vector3(0, 1.4, -2), Vector3(0, 0, 1), 10, "storm")
	p.press_guard(); await ticks(40)
	check(e.hp < 999 and p.hp == p.max_hp, "a parried bolt seeks its sender")
	await fresh()
	e = dummy("oracle", Vector3(0, 0, -9)); var n: int = game.reflects; await ticks(2)
	game.shoot(e, "doom", Vector3(0, 1.4, -2.5), Vector3(0, 0, 1), 10, "")
	await swing(45); check(game.reflects == n and p.hp < p.max_hp, "crimson orbs cannot be returned")
	await fresh()  # shields
	e = dummy("bulwark", Vector3(0, 0, -2)); e.look_at(Vector3(0, 0, 0)); e.position.y = 0; await ticks(2)
	var hp: float = e.hp
	game.hurt_enemy(e, 20, "blade", 1.0); check(hp - e.hp < 6, "a shield stops light cuts")
	game.hurt_enemy(e, 20, "blade", 3.0); check(not e.shield and e.state == "stagger", "a heavy cut breaks it")
	await fresh()

func elements() -> void:
	for key in D.REACTIONS:
		await fresh()
		var pair: PackedStringArray = key.split("+")
		var e = dummy("brute", Vector3(0, 0, -2)); var o = dummy("husk", Vector3(2.4, 0, -2))
		for x in [e, o]: x.hp = 9999; x.element = ""
		await ticks(2)
		game.hurt_enemy(e, 5, "blade", 0.0, pair[1]); check(e.status.has(pair[1]), pair[1] + " sticks")
		game.hurt_enemy(e, 5, "blade", 0.0, pair[0])
		check(game.reactions_seen.has(key) and e.status.is_empty(), key + " reacts")
		match key:
			"fire+storm": check(o.state == "air", "overload launches")
			"frost+storm": check(e.exposed_left > 0, "sunder exposes")
			"storm+venom": check(o.status.size() == 2, "contagion spreads both")
			"fire+venom": check(o.hp < 9999, "combustion reaches others")
			"frost+venom":
				check(e.state == "frozen", "brittle freezes")
				var hp: float = e.hp
				game.hurt_enemy(e, 100, "blade", 3.0); check(hp - e.hp > 250, "and shatters for triple")
	await fresh()
	var e = dummy("hexer", Vector3(0, 0, -2)); e.element = "fire"; e.hp = 9999
	game.hurt_enemy(e, 100, "echo", 0.0, "fire"); var own: float = 9999 - e.hp
	e.hp = 9999; game.hurt_enemy(e, 100, "echo", 0.0, "frost")
	check(9999 - e.hp > own * 2, "the opposite element hits much harder")
	await fresh()
	game.load_floor(); await fresh()
	check(game.arena.braziers.size() >= 2, "floors have braziers")
	var b: Dictionary = game.arena.braziers[0]
	p.position = b.at + Vector3(0, 0.05, 1.5); await ticks(2); await swing()
	check(p.blade_element == b.element and b.wait > 0, "cutting a brazier charges the blade")

func pages() -> void:
	## Every page builds, with nothing and with a lot to show.
	for full in [false, true]:
		if full:
			p.bag = []
			for i in p.BAG_SIZE: p.bag.append(D.make_item(12, 4.0))
			for i in 14: p.boons.append(D.roll_boons(3.0)[0])
			for slot in ["helm", "chest", "boots", "ring"]: p.equip(D.make_item(12, 4.0, slot, 4))
			p.powers[1] = {id = "meteor", level = 3, wait = 0.0}
			game.changes = ["ice", "blood", "giants"]
		for t in game.menus.RUN_TABS:
			game.menus.tab.sheet = t[0]; game.set_mode("sheet"); await ticks(3)
			check(game.menus.page != null and game.menus.page.get_child(0).get_child_count() > 6, "page " + t[0])
	game.menus.tab.sheet = "bag"
	game.set_mode("play")
	var gold: int = p.gold
	game.scrap(0); check(p.bag.size() == p.BAG_SIZE - 1 and p.gold > gold, "scrapping pays")
	var item: Dictionary = p.bag[0]; p.equip_from_bag(0)
	check(p.gear[item.slot] == item and p.bag.size() == p.BAG_SIZE - 1, "wearing swaps with the bag")
	p.bag.append(D.make_item(1, 0.0)); quiet_floor()
	game.add_pickup("item", D.make_item(2, 0.0, "helm"), Vector3.ZERO)
	var at: int = game.pickups.size(); game.use(game.pickups[-1], 0)
	check(game.pickups.size() == at and p.bag.size() == p.BAG_SIZE, "a full bag refuses loot")
	p.bag = []; p.boons = []; p.gear.erase("chest"); game.changes = []; p.refresh()
