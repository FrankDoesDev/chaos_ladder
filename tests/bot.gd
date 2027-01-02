extends SceneTree
## Checks the rules, then a bot climbs until it dies.
## godot --headless --fixed-fps 60 --path . --script res://tests/bot.gd -- <seed> <first weapon> <art level> <rules|moves|loot|wild|kin|unlocks|saves|music|floors|still|pound|secrets|threats|holds|climb>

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
	Save.path = "user://test_%s.json" % "_".join(a)
	for f in Save.files(): DirAccess.remove_absolute(f)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	seed(int(a[0]))
	for art in game.save.arts: game.save.arts[art].level = int(a[2])
	if a[3] == "climb": await climb(a[1])
	else: await call(a[3])
	for f in Save.files(): DirAccess.remove_absolute(f)
	print("RESULT %s: %d passed, %d failed" % [" ".join(a), passes, fails])
	quit(1 if fails > 0 or passes == 0 else 0)

func begin(weapon := "longsword", plain := true) -> void:
	if plain: game.save.runs = 0  # the first climb has no omen
	else: game.save.runs = maxi(game.save.runs, 5)
	game.start_run()
	p = game.player
	if weapon != "longsword": p.equip(D.make_item(1, 0.0, "weapon", 1, weapon, 1))
	p.bot = true
	await physics_frame

func ticks(n: int) -> void:
	for i in n: await physics_frame

func quiet_floor() -> void:
	## An empty practice room.
	if game.arena.rooms.size() > 1:
		game.new_world(false, true)
		game.arena.blocks = []
	game.room = null
	for e in game.enemies.duplicate(): e.free()
	game.enemies = []
	for x in game.pickups: x.queue_free()
	game.pickups = []
	game.delayed = []
	p.cry_left = 0.0
	p.position = Vector3(0, 0.05, 0)
	p.rotation = Vector3.ZERO
	p.wounds = 0.0
	p.hp = p.max_hp
	p.hurt_safe = 0.0
	p.stamina = 100.0
	p.mana = p.max_mana
	p.safe_spot = Vector3.ZERO

func dummy(kind: String, at: Vector3):
	var e = game.spawn_enemy(kind, at)
	e.state = "rest"
	e.timer = 999.0
	return e

func rules() -> void:
	await begin()
	check(p.powers[0].id == D.START.power and p.gear.weapon.type == D.START.weapon, "you start with sword and power")
	game.go_to_hub()
	await physics_frame
	await begin()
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
		for i in 3: tough(Vector3(i - 1, 0, -4))  # they must live: some bonuses recharge powers on a kill
		await ticks(2)
		var total: float = game.enemies.reduce(func(s, x): return s + x.hp, 0.0)
		p.powers[0] = {id = id, level = 1, wait = 0.0, runes = []}
		p.mana = 999; p.hp = p.max_hp * 0.5
		if id in ["meteor", "star_fall", "thunder_drop", "sword_rain", "venom_cloud", "void_orb", "sky_hammer"]: p.head.rotation.x = -0.4
		check(p.cast(0), id + " casts")
		await ticks(150 if id != "storm_cage" else 260)
		p.head.rotation.x = 0
		if id == "mend": check(p.hp > p.max_hp * 0.7, "mend heals")
		elif id == "war_cry": check(p.cry_left > 0 and p.s("damage") >= 0.4, "war cry strengthens")
		elif id == "blood_rite": check(p.cry_left > 10, "a blood rite pays in strength")
		elif id == "time_stop": check(game.enemies.all(func(x): return x.state == "frozen"), "time stop freezes everyone")
		else: check(game.enemies.reduce(func(s, x): return s + x.hp, 0.0) < total, id + " deals damage")
		check(not p.cast(0) or D.POWERS[id].cooldown < 2.5, id + " has a cooldown")
		for s in game.summons.duplicate(): game.lose_summon(s)
	for c in D.CHANGES:
		game.changes = [c]
		game.floor_number = 4
		game.load_floor()
		await enter("fight")
		await ticks(90)
		check(game.enemies.size() > 0, c + " floor runs")
	var r: Dictionary = game.room
	game.changes = ["swarm"]; game.plan_waves(r)
	var many: int = r.waves.reduce(func(s, w): return s + w.size(), 0)
	game.changes = ["giants"]; game.plan_waves(r)
	check(many > r.waves.reduce(func(s, w): return s + w.size(), 0) * 2, "swarm brings far more than giants")
	game.changes = []; p.refresh()

func enter(kind: String) -> Dictionary:
	## Stands in the middle of a room of this kind.
	var list: Array = game.arena.rooms.filter(func(x): return x.kind == kind)
	if list.is_empty(): return {}
	for i in 60:  # clear of the doors
		p.position = game.arena.free_spot(0.0, list[0].center, list[0])
		if list[0].doors.all(func(d): return d.body.position.distance_to(p.position) > 4.5): break
	p.hurt_safe = 99.0
	await ticks(4)
	return list[0]

func finish() -> void:
	## Wins the current room.
	for i in 400:
		if game.room == null: return
		for e in game.enemies.duplicate(): game.kill_enemy(e, "none")
		await ticks(1)

func floors() -> void:
	await begin()
	var kinds := {}
	for i in 60:
		game.floor_number = 1 + i
		game.changes = []
		game.load_floor()
		await ticks(12)  # the paths are ready a few frames later
		var a = game.arena
		for m in a.rooms: kinds[m.kind] = true
		var lost: Array = a.rooms.filter(func(m): return not reachable(a.rooms[0], m))
		check(a.whole, "floor %d is whole" % (i + 1))
		var cut := 0
		for t in a.tiles: cut += int(a.tiles[t].get("cut", false))
		check(cut < 8, "few corners of floor %d are cut off: %d tiles" % [i + 1, cut])
		check(lost.is_empty(), "every room of floor %d can be walked to: %s" % [i + 1, lost.map(func(m): return [m.kind, m.shape, m.y])])
		check(a.braziers.size() > 0, "floor %d has braziers" % (i + 1))
		check(a.exit_room().kind == ("boss" if (i + 1) % 5 == 0 else "exit"), "floor %d has the right exit" % (i + 1))
		if (i + 1) % 5 != 0:
			var n: int = a.rooms.filter(func(m): return m.kind in ["treasure", "forge", "shop", "shrine"]).size()
			check(a.rooms.filter(func(m): return m.kind in a.FIGHTS).size() >= 3, "floor %d still has fights" % (i + 1))
			check(n <= 3 and a.rooms.filter(func(m): return m.kind == "treasure").size() <= 1, "floor %d does not drown you in gifts: %d rooms" % [i + 1, n])
		var bad: Array = game.pickups.filter(func(x): return a.room_at(x.position) == null or a.over_pit(x.position))
		check(bad.is_empty(), "nothing lies out of reach on floor %d" % (i + 1))
	print("INFO  floors rebuilt: %d of 60" % game.rebuilds)
	check(kinds.size() == 16, "all sixteen kinds of rooms appear: %s" % [kinds.keys()])
	game.floor_number = 3; game.load_floor()
	var stray = dummy("mimic", game.arena.rooms[0].center)
	var r: Dictionary = await enter("fight")
	check(game.arena.room_at(stray.position) == r, "a mimic left behind follows you into a fight")
	r.reward = "relic"
	check(game.room == r and r.doors.all(func(d): return d.locked), "a fight locks its doors")
	await ticks(60); check(game.enemies.size() > 0, "and enemies come")
	check(game.enemies.all(func(e): return game.arena.room_at(e.position) == r), "inside the room")
	await finish()
	check(game.room == null and r.state == "done" and not r.doors.any(func(d): return d.locked), "winning opens them")
	var gifts: Array = game.pickups.filter(func(x): return x.group == game.next_group)
	check(gifts.size() == 3 and gifts[0].kind == "relic", "with three relics to choose from")
	game.use(gifts[1], 0)
	check(p.relics.has(gifts[1].id) and not game.pickups.has(gifts[0]) and not game.pickups.has(gifts[2]), "taking one removes the others")
	var pits: Array = []
	for i in 12:
		pits = game.arena.tiles.keys().filter(func(t): return game.arena.tiles[t].pit)
		if pits: break
		game.load_floor()
	if check_that(not pits.is_empty(), "some rooms have chasms"):
		var m: Dictionary = game.arena.rooms[game.arena.tiles[pits[0]].room]
		m.state = "done"
		p.position = game.arena.free_spot(0.0, m.center, m); p.velocity = Vector3.ZERO; p.hp = p.max_hp; await ticks(40)
		var e = dummy("husk", game.arena.middle_of(pits[0], m.y + 1)); var n: int = game.kills
		await ticks(120); check(not is_instance_valid(e) or e.dead, "enemies fall to their death"); check(game.kills == n + 1, "which counts as yours")
		p.position = game.arena.middle_of(pits[0], m.y + 1); await ticks(150)
		check(game.arena.solid_ground(p.position, 0.2) and p.hp < p.max_hp and p.hp > 0, "you climb back out, a little hurt")
	for boss in [false, true]:
		game.floor_number = 5 if boss else 7; game.changes = []; game.load_floor()
		await enter("boss" if boss else "exit"); await ticks(50)
		check((game.boss != null) == boss, "the boss waits only on boss floors")
		await finish()
		var ladders: Array = game.pickups.filter(func(x): return x.kind == "ladder")
		check(ladders.size() >= 1 and ladders.size() <= 5 and game.cleared, "ladders come down after the last room")
		for l in ladders: check(game.arena.solid_ground(l.position, 0.8) and game.arena.room_at(l.position) == game.arena.exit_room(), "each stands on the floor")
		var l = ladders.filter(func(x): return not x.way.hidden and not x.way.guard)[0]
		p.gold = 999
		l.way.prize = "none"
		var had: int = total_relics()
		game.use(l, 0)
		if boss:
			check(game.mode == "boon", "after a boss the ladder leads to a gift")
			game.boon_offer[0] = "whetstone"; game.take_boon(0)   # the Wheel of Everything would bring a second one
		check(game.danger == l.way.danger and game.floor_number == (6 if boss else 8) and game.playing() and total_relics() == had + int(boss), "climbing goes up one floor: boss %s danger %s floor %d mode %s relics %d had %d %s" % [boss, game.danger, game.floor_number, game.mode, total_relics(), had, l.way])

func strays() -> void:
	## An enemy that ends up where it cannot walk to you comes back, and the others stay where they are.
	await begin()
	for shape in 4:
		game.floor_number = 7 + shape; game.changes = []; game.load_floor()
		await enter("fight"); await ticks(60)
		if game.room == null or game.enemies.size() < 2: check(false, "a fight began"); continue
		var e = game.enemies[0]; var calm = game.enemies[1]
		for x in game.enemies: x.state = "rest"; x.timer = 999.0
		p.position = game.arena.free_spot(0.0, game.room.center, game.room)
		e.position = game.arena.rooms[0].center + Vector3.UP * 0.2
		for i in 600: p.hurt_safe = 9.0; p.velocity = Vector3.ZERO; await physics_frame
		check(game.arena.room_at(e.position) == game.room, "a lost enemy comes back, %d" % shape)
		check(calm.dead or calm.astray == 0, "one that is not lost is left alone: %s" % calm.kind)

func check_that(ok: bool, what: String) -> bool:
	check(ok, what)
	return ok

func total_relics() -> int:
	return p.relics.values().reduce(func(a, b): return a + b, 0)

func reachable(from: Dictionary, to: Dictionary) -> bool:
	var goal: Vector3 = to.center + (Vector3(0, 0, -9.5) if to.kind == "exit" else Vector3.ZERO)
	var path := NavigationServer3D.map_get_path(game.get_world_3d().navigation_map, from.center, goal, true)
	return not path.is_empty() and Vector2(path[-1].x - goal.x, path[-1].z - goal.z).length() < 2.5

func loot() -> void:
	await begin()
	D.depth = 99  # everything open
	await gear_checks(); await made_checks()
	await relic_checks()
	await stack_checks()
	await rune_checks()
	await forge_checks()
	await shop_checks()
	quiet_floor()
	p.stats["phoenix"] = 1; p.phoenix_left = 1; p.hurt_safe = 0; p.stats.erase("r_halo")
	check(p.take_hit(99999, Vector3(0, 0, -1), false) == "hit" and p.hp > 0 and game.playing(), "phoenix saves you once")
	p.hurt_safe = 0; p.stats.erase("r_halo")
	var echoes: int = game.save.echoes
	game.train("blade", 500.0)
	p.take_hit(99999, Vector3.ZERO, false)
	check(game.mode == "dead" and game.save.echoes > echoes, "death pays echoes")
	var again = Save.new()
	check(again.arts.blade.level == game.save.arts.blade.level and again.arts.blade.level > 1, "arts survive on disk")
	check(again.relics_seen.size() == game.save.relics_seen.size() and again.styles.size() > 0, "so do finds")
	var tally := [0, 0, 0, 0, 0]
	for i in 5000: tally[D.roll_rarity(0.0)] += 1
	check(tally[0] > tally[1] and tally[1] > tally[2] and tally[2] > tally[3] and tally[3] > tally[4] and tally[4] > 0, "rarities fall off: %s" % [tally])

func kin() -> void:
	## All the pages, then the tricks of single enemies.
	await begin(); D.depth = 99
	await pages()
	for x in game.summons.duplicate(): game.lose_summon(x)
	bare(); game.changes = []; game.delayed = []; await ticks(300)  # whatever those relics threw has to land first
	await tricks()

func foes1() -> void: await foes(0)
func foes2() -> void: await foes(1)
func foes3() -> void: await foes(2)
func foes(part: int) -> void:
	## Every enemy alone against you: it attacks and can be slain. In three parts, side by side.
	await begin(); D.depth = 99
	bare(); game.changes = []
	for k in D.ENEMIES.keys().filter(func(x): return D.ENEMIES.keys().find(x) % 3 == part):
		await fresh(); p.hp = p.max_hp
		game.floor_number = 10
		var e = game.spawn_enemy(k, Vector3(0, 0.1, -6))
		var was := {}
		for i in 900:
			await ticks(1)
			if not is_instance_valid(e) or e.dead: break
			was[e.state] = true
			p.hurt_safe = 9.0; p.hp = p.max_hp
		if D.ENEMIES[k].get("flees", false): check(not is_instance_valid(e) or e.leaving < 6.0, "the thief runs and leaves")
		elif k not in ["wisp", "mimic"]: check(was.has("windup") or was.has("lunge"), "%s attacks: %s, dead %s, mode %s, speed %.2f" % [k, was.keys(), not is_instance_valid(e) or e.dead, game.mode, Engine.time_scale])
		if is_instance_valid(e) and not e.dead: game.kill_enemy(e, "blade")
		await ticks(3)

func tricks() -> void:
	## What each of the newer enemies does that the others do not.
	game.floor_number = 6; D.depth = 6
	await fresh(); var e = game.spawn_enemy("scarecrow", Vector3(0, 0.1, -3)); e.element = ""; await ticks(50)
	game.hurt_enemy(e, 99999, "blade", 1.0); check(not e.dead and e.state == "fallen" and e.hp > 0, "a scarecrow gets up once")
	game.hurt_enemy(e, 99999, "blade", 1.0); check(e.dead, "but only once")
	e = game.spawn_enemy("scarecrow", Vector3(0, 0.1, -3)); e.element = ""; await ticks(50); game.hurt_enemy(e, 99999, "blade", 4.0); check(e.dead, "a heavy hit settles it")
	await fresh(); e = game.spawn_enemy("jar", Vector3(0, 0.1, -5)); await ticks(50); game.hurt_enemy(e, 99999, "blade", 1.0); await ticks(3)
	check(game.enemies.filter(func(x): return x.kind == "jarling").size() == 2, "two jarlings climb out of a jar")
	await fresh(); var c = game.spawn_enemy("chanter", Vector3(0, 0.1, -9)); e = game.spawn_enemy("husk", Vector3(3, 0.1, -9)); e.element = ""; await ticks(50)
	c.attack = "ward"; c.strike(p); check(e.warded > 5.0 and c.warded <= 0.0, "a chanter wards the others and not itself")
	e.max_hp = 9999.0; e.hp = 9999.0; game.hurt_enemy(e, 100, "echo", 0.0); check(9999.0 - e.hp < 45.0, "wards take most of a hit"); game.kill_enemy(c, "blade"); check(e.warded <= 0.0, "and end with the chanter")
	await fresh(); e = game.spawn_enemy("digger", Vector3(0, 0.1, -5)); await ticks(50); p.hp = p.max_hp; p.hurt_safe = 0.0; e.attack = "burrow"; e.strike(p); var hp: float = e.hp; game.hurt_enemy(e, 50, "blade", 1.0); check(e.hp == hp, "nothing reaches a mole under the floor")
	var worst := 0.0
	for i in 110: await ticks(1); if e.state == "under" and e.timer < 0.65: p.position = e.position + Vector3(0.5, 0, 0); worst = maxf(worst, e.velocity.length() if e.is_on_floor() else 0.0)
	check(e.state != "under" and e.collision_layer == 4 and absf(e.body.position.y) < 0.2, "and it comes up again"); check(worst < 1.0, "it stands still under the circle first: %.2f" % worst); check(p.hp < p.max_hp, "under your feet, if you stay: %.1f away, safe %.2f" % [e.flat_gap(p), p.hurt_safe])
	await fresh(); e = game.spawn_enemy("toad", Vector3(0, 0.1, -8)); await ticks(50); p.hp = p.max_hp; p.hurt_safe = 0.0; e.attack = "pounce"; e.begin_windup(); e.attack = "pounce"
	for i in 140: await ticks(1); if e.state == "leap": break
	var there: Vector3 = e.goal_at; await ticks(45); check(e.position.distance_to(there) < 1.5 and e.state != "leap" and not e.mark.visible, "a toad lands where the circle was")
	await fresh(); e = game.spawn_enemy("dancer", Vector3(0, 0.1, -2)); await ticks(50); e.attack = "flurry"; e.cuts_left = 1; e.state = "windup"; p.rotation.y = 0; p.hurt_safe = 0.0; p.parry_left = 1.0; e.position = Vector3(0, e.position.y, -1.8); e.rotation.y = PI; e.strike(p)
	check(e.state == "windup" and e.cuts_left == 0, "the first parry does not end the dance: " + e.state); p.hurt_safe = 0.0; p.parry_left = 1.0; e.strike(p); check(e.state == "stagger", "the second does: " + e.state)
	await fresh(); e = game.spawn_enemy("lancer", Vector3(0, 0.1, -4)); await ticks(50); e.max_hp = 9999.0; e.hp = 9999.0; e.element = ""; e.rotation.y = 0.0; game.hurt_enemy(e, 100, "blade", 1.0); var back: float = 9999.0 - e.hp; e.hp = 9999.0; e.rotation.y = PI; game.hurt_enemy(e, 100, "blade", 1.0); check(back < (9999.0 - e.hp) * 0.5, "the shell protects the Snail Knight's back")
	await fresh(); e = game.spawn_enemy("tailor", Vector3(0, 0.1, -10)); await ticks(50); p.hurt_safe = 0.0; p.hp = p.max_hp; e.look_at(Vector3(p.position.x, e.position.y, p.position.z)); e.attack = "yank"; var far: float = e.flat_gap(p); e.strike(p); await ticks(30); check(e.flat_gap(p) < far - 3.0, "the Tailor's thread pulls you in: %.1f to %.1f" % [far, e.flat_gap(p)])
	await fresh()
	# Who lives where
	var casts := {}
	for f in [1, 2, 4, 7, 12]:
		for i in 60:
			game.floor_number = f; game.choose_cast(); casts[f] = casts.get(f, {}); casts[f][str(game.cast)] = true
			if game.cast.filter(func(k): return k in D.FAR_OFF).size() > 2 or game.cast.size() > 6 or game.cast.any(func(k): return D.ENEMIES[k].from > f): check(false, "a fair cast: %s" % [game.cast])
	check(casts[7].size() > 40, "floors have their own people: %d different of 60" % casts[7].size())
	# Signs over doors and tomes are all the same size
	var Look = load("res://scripts/look.gd")
	for id in D.POWERS.keys().filter(func(x): return not D.POWERS[x].has("like")) + ["event", "trial", "vault", "miniboss", "rest", "library", "gamble", "hidden", "skull"]:
		var s = Look.sign(id, 1.4, Color.WHITE); if absf(s.texture.get_height() * s.pixel_size - 1.4) > 0.01: check(false, "sign size of " + id); s.free()
	# Flight
	await fresh(); game.floor_number = 5; e = game.spawn_enemy("brute", Vector3(0, 0.1, -5)); await ticks(50); e.max_hp = 9999.0; e.hp = 9999.0; p.powers[0] = {id = "comet_rush", level = 1, wait = 0.0, runes = []}; p.mana = 99.0; p.rotation.y = 0; p.head.rotation.x = 0; var from: Vector3 = p.position; p.cast(0); await ticks(25)
	check(not p.comet.is_empty() and p.position.distance_to(from) > 0.5, "Comet Rush is a flight, not a blink"); await ticks(50); check(p.comet.is_empty() and p.position.distance_to(from) > 2.5 and e.hp < 9999.0, "and it lands on them")

func footing() -> void:
	## Enemies that keep their feet, find them again, and give a parry its due.
	await begin(); await fresh(); game.floor_number = 1; var e = tough(Vector3(0, 0, -3)); var up := 0
	check(e.stands() == 0.0, "nobody resists on floor 1")
	for f in [3, 12, 30]: game.floor_number = f; check(e.stands() > 0.05 and e.stands() < 0.4, "on floor %d some do: %.2f" % [f, e.stands()])
	e = game.spawn_enemy("husk", Vector3(0, 0.1, -3)); await ticks(50); game.floor_number = 30; e.elite = false
	for i in 300: e.state = "rest"; e.lifted = 0.0; e.firm = 0.0; e.launch(8.0); up += int(e.state == "air")
	check(up > 150 and up < 240, "on floor 30 about a third stand firm: %d of 300 went up" % up)
	up = 0
	for i in 300: e.state = "rest"; e.lifted = 2.0; e.firm = 0.0; e.launch(8.0); up += int(e.state == "air")
	check(up < 120, "and the third throw in a row rarely works: %d of 300" % up)
	var caught := 0
	for i in 200:
		e.state = "air"; e.timer = 1.0; e.air_cuts = 0; e.firm = 0.0; e.lifted = 1.0
		for k in 8: if e.state == "air": e.cut_in_air()
		caught += int(e.state == "rest")
	check(caught > 100, "nobody is kept in the air for ever: %d of 200 came down" % caught)
	# The warning: it flashes when a parry pressed right away is on time
	await fresh(); game.floor_number = 7; e = game.spawn_enemy("husk", Vector3(0, 0.1, -1.7)); await ticks(50); e.position = Vector3(0, e.position.y, -1.7); p.hurt_safe = 0.0; p.parry_left = 0.0; p.parry_wait = 0.0
	e.attack = "swipe"; e.begin_windup(); e.glinted = false
	for i in 120:
		if e.glinted: break
		await ticks(1)
	check(e.glinted and e.strikes_in() > 0.1, "it flashes before it strikes, with %.2f s to go" % e.strikes_in()); await ticks(9)   # somebody's reaction, 0.15 s
	p.press_guard()
	for i in 40:
		if e.state == "stagger": break
		await ticks(1)
	check(e.state == "stagger", "and answering the flash parries: " + e.state)

func marks() -> void:
	## Glowing marks, the map, prices and the uses of a forge.
	await begin(); bare(); game.save.fresh = []; game.take_relic("fang" if D.RELICS.has("fang") else D.RELICS.keys()[0])
	check(game.menus.tab_has_news("relics") and not game.menus.tab_has_news("grimoire") and game.menus.any_news(), "a new relic puts a mark on its page")
	game.menus.tab.sheet = "relics"; game.set_mode("sheet"); await ticks(2)
	var new: Array = game.menus.page_items().filter(func(b): return b is Button and b.isnew and b.look == "slot"); check(new.size() == 1, "and on the relic itself")
	new[0].notice(); check(not game.menus.tab_has_news("relics"), "looking at it takes the mark away"); game.set_mode("play")
	await fresh(); game.add_pickup("item", D.make_item(2, 0.0, "weapon"), Vector3.ZERO); game.use(game.pickups[-1], 0); check(game.menus.tab_has_news("bag"), "so does gear")
	game.add_pickup("tome", "gale", Vector3.ZERO); game.use(game.pickups[-1], 0); check(game.menus.tab_has_news("grimoire"), "and a tome")
	game.save.mark("feat:x"); game.save.write(); var copy = load("res://scripts/save.gd").new(); check("feat:x" in copy.fresh, "marks are saved"); game.save.saw("feat:")
	game.floor_number = 4; game.load_floor(); await ticks(2)
	var room: Dictionary = game.arena.rooms.filter(func(r): return r.kind in game.arena.FIGHTS)[0]
	check(not game.menus.is_cleared(room, {}), "an unseen room is not cleared"); room.seen = true; check(not game.menus.is_cleared(room, {}), "nor one you only looked into")
	room.state = "done"; var there := game.add_pickup("flask", null, room.center) as Node3D; check(not game.menus.is_cleared(room, game.menus.rooms_with_things()), "nor one where something is left")
	game.pickups.erase(there); there.free(); for x in game.pickups.duplicate(): if game.arena.room_at(x.position) == room: game.pickups.erase(x)
	check(game.menus.is_cleared(room, game.menus.rooms_with_things()), "but a finished, empty one is")
	await fresh(); p.position = Vector3(0, 0.05, 2); var shrine = game.add_pickup("shrine", "chance", Vector3(0, 0, -2)); shrine.set_cost(80); await ticks(20)
	check(shrine.tags.size() == 1 and shrine.tags[0].visible and shrine.tags[0].text == "80 gold", "a shrine shows its price")
	var forge = game.add_pickup("forge", null, Vector3(3, 0, -2)); await ticks(20); check(forge.tags[0].text == "%d uses left" % game.WORKS, "a forge says how often: " + forge.tags[0].text)
	forge.heat = 1; await ticks(20); check(forge.tags.size() == 1 and forge.tags[0].text == "1 use left", "and counts down"); forge.heat = 0; await ticks(20); check(forge.tags[0].text == "Cold", "until it is cold")

func wild() -> void:
	## Omens, ladders, prizes, scars, events, special rooms, meetings and the score.
	await begin()
	var Wild = game.Wild
	var Events = game.Events
	game.floor_number = 6; D.depth = 6
	for id in D.CHANGES.keys() + D.POWERS.keys().filter(func(x): return not D.POWERS[x].has("like")) + D.RUNES.keys() + Wild.OMENS.keys() + Events.LIST.keys().map(func(x): return Events.LIST[x].art): check(ResourceLoader.exists("res://assets/icons/%s.svg" % id), "icon " + id)
	# Ladders: how they come down, floor by floor
	var seen := {}
	for f in [1, 2, 3, 4, 6, 8, 11, 13, 16, 22, 28]:
		game.floor_number = f; D.depth = f; game.changes = ["ice"] if f > 9 else []
		var counts := {}
		for i in 120:
			var ways: Array = game.roll_ladders()
			counts[ways.size()] = true
			for w in ways:
				seen[w.kind] = true; seen[w.prize] = true
				if w.scar != "": seen[w.scar] = true
				var l: Dictionary = Wild.LADDERS[w.kind]
				if l.from > f: check(false, "%s on floor %d" % [w.kind, f])
				if w.changes.any(func(c): return D.CHANGES[c].get("from", 1) > f): check(false, "%s on floor %d" % [w.changes, f])
				if w.kind == "plain" and w.changes: check(false, "a plain ladder changes nothing")
				if w.kind not in ["black", "familiar"] and w.changes.filter(func(c): return D.CHANGES[c].has("grim")).size() < l.danger: check(false, "%s has its curses" % w.kind)
		if f == 1: check(counts.keys() == [1], "one ladder at first")
		if f in [2, 3]: check(counts.keys() == [2] and seen.keys().all(func(k): return not Wild.LADDERS.has(k) or k in ["plain", "kind"]), "then two simple ones")
		if f >= 11: check(counts.size() >= 4, "later nobody knows how many: floor %d %s" % [f, counts.keys()])
	check(Wild.LADDERS.keys().all(func(x): return seen.has(x)), "every sort of ladder appears: %s" % [Wild.LADDERS.keys().filter(func(x): return not seen.has(x))])
	check(Wild.PRIZES.keys().all(func(x): return seen.has(x)) and Wild.SCARS.keys().all(func(x): return seen.has(x)), "and every prize and scar: %s" % [(Wild.PRIZES.keys() + Wild.SCARS.keys()).filter(func(x): return not seen.has(x))])
	game.changes = []; game.floor_number = 9; D.depth = 9
	quiet_floor(); p.gold = 0; game.hud.visible = false
	var toll = game.add_pickup("ladder", game.roll_way("toll"), Vector3(0, 0, -4)); toll.way.prize = "none"; var floor_now: int = game.floor_number
	game.use(toll, 0); check(game.floor_number == floor_now, "a toll ladder wants its gold first")
	p.gold = toll.cost + 5; game.use(toll, 0); check(p.gold == 5 and game.floor_number == floor_now + 1, "and takes it: %d left" % p.gold)
	quiet_floor(); game.floor_number = 9
	var kept = game.add_pickup("ladder", game.roll_way("guarded"), Vector3(0, 0, -6)); game.use(kept, 0); await ticks(70)
	check(game.floor_number == 9 and game.enemies.any(func(e): return e.mini), "touching a guarded ladder wakes its guard")
	game.use(kept, 0); check(game.floor_number == 9, "nobody climbs past the guard")
	for e in game.enemies.duplicate(): game.kill_enemy(e, "blade")
	await ticks(5); game.use(kept, 0); check(game.floor_number == 10, "but afterwards")
	quiet_floor(); game.floor_number = 9; p.refresh(); p.hp = p.max_hp
	var healthy: float = p.max_hp; game.use(game.add_pickup("ladder", game.roll_way("blood"), Vector3(0, 0, -4)), 0); check(p.max_hp < healthy * 0.95, "the thirsty ladder drinks: %.0f of %.0f" % [p.max_hp, healthy])
	game.gifts_of_run = {}; game.changes = []; p.refresh()
	for prize in Wild.PRIZES:
		var gold: int = p.gold; var flasks: int = p.flasks; p.hp = p.max_hp * 0.3; p.wounds = 0
		var f: int = game.floor_number
		game.next_ladder = {danger = clampi(Wild.PRIZES[prize].tier, 0, 3), hidden = false, scar = "", prize = prize, changes = []}
		var hp: float = p.hp
		game.climb(); await ticks(4)
		var here: Array = game.pickups.filter(func(x): return game.arena.room_at(x.position) != null and game.arena.room_at(x.position).id == 0)
		match prize:
			"none": check(here.is_empty(), "no prize, nothing there")
			"rest": check(p.hp > hp + p.max_hp * 0.45, "rest heals")
			"leap": check(game.floor_number == f + 2, "a leap climbs two floors")
			"coins", "purse": check(p.gold > gold, prize + " pays")
			"flask": check(p.flasks == flasks + 1, "a flask")
			"flasks": check(p.flasks == flasks + 2, "flasks")
			_: check(here.size() >= 1 and here.all(func(x): return game.arena.solid_ground(x.position, 0.3)), "%s waits where you arrive: %d" % [prize, here.size()])
		check(game.danger == clampi(Wild.PRIZES[prize].tier, 0, 3), "its danger counts")
	var calm: float = p.max_hp; var speed: float = p.s("move")
	game.scars = ["cracked", "limp"]; p.refresh(); check(p.max_hp < calm and p.s("move") < speed, "scars hurt"); game.scars = []; p.refresh()
	game.danger = 3; var hard: float = game.change("e_damage"); game.danger = 0; check(hard > game.change("e_damage") + 0.3, "danger makes enemies hit harder")
	# Score
	game.nerve = 1.0; game.score = 0.0; game.add_score(10); var one: float = game.score; game.nerve = 2.0; game.score = 0.0; game.add_score(10)
	check(is_equal_approx(game.score, one * 2), "nerve multiplies the score")
	game.save.scores = []
	for x in [50, 900, 300]: game.save.enter_score({score = x, floor = 2})
	check(game.save.enter_score({score = 500, floor = 3}) == 2 and game.save.best_score() == 900 and game.save.scores.map(func(x): return int(x.score)) == [900, 500, 300, 50], "scores are kept in order")
	game.beaten = false; game.score = 899.0; game.add_score(5); check(game.beaten, "passing the best is noticed")
	game.go_to_hub()

func events() -> void:
	## Every event with every choice, omens, special rooms and meetings.
	await begin()
	var Wild = game.Wild
	var Events = game.Events
	game.floor_number = 6; D.depth = 6
	# Events: every choice of every one, several times, as chance decides much.
	for id in Events.LIST:
		for turn in 3:
			await with({clover = 2, feather = 1}); p.gold = 5000; p.flasks = 3; game.owed = 0; game.floor_number = 7; game.mode = "play"
			var count: int = Events.choices(game, id).size()
			for i in count:
				quiet_floor(); p.gold = 5000; p.flasks = 3; p.relics = {clover = 2, feather = 1}; p.refresh()
				game.use(game.add_pickup("event", id, Vector3(0, 0, -3)), 0)
				if game.mode != "event": check(false, id + " opens"); break
				var o: Dictionary = game.menus.event_list[i]
				if not o.able: check(false, "%s: %s can be chosen" % [id, o.title]); game.menus.leave_event(false); continue
				game.menus.choose(o)
				if game.mode == "event": game.menus.leave_event()
				if o.title == "Go home":
					check(game.mode == "dead", "going home ends the climb"); game.mode = "play"; game.set_mode("play")
				check(game.mode == "play" and p.hp > 0, "%s: %s ends well" % [id, o.title]) if not (game.mode == "play" and p.hp > 0) else null
				await ticks(2)
				p = game.player
	check(game.mode == "play", "events run")
	# Omens
	for id in Wild.OMENS:
		game.save.runs = 9
		game.start_run(); p = game.player; p.bot = true
		game.omen = id; p.refresh(); game.load_floor(); await ticks(2)
		check(p.max_hp > 20 and game.playing(), id + " runs")
	await begin()
	# Rooms
	for kind in ["trial", "miniboss", "vault", "library", "rest", "gamble", "event"]:
		game.floor_number = 9; game.changes = []; game.omen = "o_clear"
		var r := {}
		for i in 60:
			game.load_floor()
			if game.arena.rooms.any(func(x): return x.kind == kind): break
		r = await enter(kind)
		if not check_that(not r.is_empty(), kind + " can be found"): continue
		match kind:
			"trial":
				check(game.room == r and r.trial != "", "a trial begins")
				await ticks(40)
				r.trial = "untouched"; r.clean = true; r.clock = 0.0
				await finish(); check(game.pickups.filter(func(x): return x.group == game.next_group and x.kind == "relic").size() == 3, "winning it pays three relics")
			"miniboss":
				await ticks(40); check(game.boss != null and game.boss.mini, "a mini boss waits")
				await finish(); check(game.room == null, "and can be beaten")
			"vault":
				check(game.room == null, "a vault leaves you in peace")
				var it: Array = game.pickups.filter(func(x): return x.trap)
				check(it.size() == 3, "with three treasures"); game.use(it[1], 0); await ticks(3)
				check(game.room == r, "until you take one"); await finish(); check(game.room == null, "then you must win")
			"library": check(game.pickups.filter(func(x): return x.kind in ["tome", "rune"] and game.arena.room_at(x.position) == r).size() == 3, "a library has three to choose from")
			_: check(game.pickups.any(func(x): return x.kind == "event" and game.arena.room_at(x.position) == r), kind + " has somebody or something")
	# Meetings
	game.floor_number = 8
	for what in ["pack", "hunter", "thief", "peddler", "star"]:
		game.load_floor(); await ticks(3)
		var things: int = game.pickups.size()
		game.meet(what); await ticks(110)
		check(not game.enemies.is_empty() or game.pickups.size() > things, what + " finds you")
		for e in game.enemies.duplicate(): game.kill_enemy(e, "blade")
		check(p.hp > 0, "and you live"); p.hp = p.max_hp; p.wounds = 0
	p.relics = {}; p.refresh(); await fresh(); game.falling_star(Vector3.ZERO, 5.0); await ticks(90); check(p.hp < p.max_hp, "a falling star hurts whoever stands there: %.1f of %.1f at %s safe %.1f dash %.1f mode %s relics %s regen %s" % [p.hp, p.max_hp, p.position, p.hurt_safe, p.dash_left, game.mode, p.relics, p.s("regen")])
	# An off-hand blade cuts too
	await fresh(); p.gear.offhand = D.make_item(3, 0.0, "offhand", 1, "dagger"); p.refresh(); p.redress()
	var foe = tough(Vector3(0, 0, -2)); await ticks(2); var hits := 0; var hp0: float = foe.hp
	p.press_attack(); p.holding = false
	for i in 60:
		await ticks(1)
		if foe.hp < hp0: hits += 1; hp0 = foe.hp
	check(hits >= 2, "with a dagger in the other hand both blades hit: %d" % hits)

func bare() -> void:
	## Nothing but a plain sword.
	for s in p.gear.keys(): if s != "weapon": p.gear.erase(s)
	p.gear.weapon = D.make_item(1, 0.0, "weapon", 0, "longsword", 0)
	p.relics = {}; p.runes = []; p.bag = []
	p.refresh(); p.hp = p.max_hp

func gear_checks() -> void:
	bare(); await fresh()
	for slot in D.SLOTS:
		var it: Dictionary = D.make_item(6, 1.0, slot.trim_suffix("2"), 2)
		p.equip(it)
		check(p.gear.get(slot) == it, slot + " can be worn")
	check(D.ARMOR.size() * D.SETS.size() > 0 and p.gear.size() == 10, "ten slots")
	for id in D.SETS:
		bare()
		var base: Dictionary = p.stats.duplicate()
		for i in 4:
			var it: Dictionary = D.make_item(6, 0.0, D.STYLED[i], 0)
			it.style = id; it.mods = {}
			p.equip(it)
			if i == 1: check(D.SETS[id].two.keys().all(func(k): return p.s(k) > base.get(k, 0.0) + 0.001), id + " two-piece bonus")
		check(D.SETS[id].four.keys().all(func(k): return p.s(k) > base.get(k, 0.0) + 0.001), id + " four-piece bonus")
	bare()
	for t in D.WEAPONS:
		p.equip(D.make_item(6, 0.0, "weapon", 1, t))
		await fresh()
		var e = dummy("brute", Vector3(0, 0, -2.2)); e.hp = 9999; e.max_hp = 9999; await ticks(2)
		var seen := {}
		for i in p.weapon().chain.size():
			await fresh_blow()
			seen[p.move_name] = true
			for j in 200:
				await ticks(1)
				if p.act == "ready": break
		check(e.hp < 9999, t + " hits")
		check(seen.size() == D.WEAPONS[t].chain.reduce(func(s, m): s[m] = true; return s, {}).size(), t + " uses its own moves: %s" % [seen.keys()])
	bare()

func with_more(table: Dictionary, id: String, what: Dictionary) -> Dictionary:
	var out := table.duplicate(true)
	out[id] = what
	return out

func made_checks() -> void:
	## Gear that somebody added to the tables, with the looks of what was there before.
	var powers: Dictionary = D.POWERS
	var made: Dictionary = powers.gale.duplicate(true)
	made.like = "gale"
	D.POWERS = with_more(powers, "t_power", made)
	game.add_pickup("tome", "t_power", Vector3.ZERO)
	check(game.pickups[-1].get_children().any(func(x): return x is Sprite3D and x.texture != null), "the tome of an added power has its sign")
	game.drop_pickup(game.pickups[-1])
	D.POWERS = powers
	var was := [D.WEAPONS, D.OFFHANDS, D.SETS, D.UNIQUES, D.RUNES, D.PIECES, D.depth]
	D.WEAPONS = with_more(D.WEAPONS, "t_claws", {name = "Test Claws", like = "claws", damage = 9.0, time = 0.3, reach = 2.5, arc = 60.0, size = 0.5, chain = ["right", "thrust"], twin = true, text = "", mods = {r_chain = 2}})
	D.OFFHANDS = with_more(D.OFFHANDS, "t_dagger", {name = "Test Dagger", like = "dagger", mods = {crit = 0.1}})
	D.SETS = with_more(D.SETS, "t_set", {name = "Test Court", like = "frost", main = Color.RED, accent = Color.BLUE, two = {armor = 9}, four = {r_halo = 1}, words = [""]})
	D.UNIQUES = with_more(D.UNIQUES, "t_legend", {name = "Tested", text = "Burns for {much%}", much = 0.5, mods = {r_foxfire = 4}})
	D.RUNES = with_more(D.RUNES, "t_rune", {name = "Test Rune", text = "", like = "twin", color = Color.RED, element = "fire", strength = 0.5, cost = -0.5, waves = 2})
	D.PIECES = {t_sword = {name = "Somebody's Sword", text = "", slot = "weapon", type = "t_claws", style = "", shape = 1, hue = 0.3, rarity = 4, mods = {damage = 0.2, r_wolf = 2}, legend = "t_legend", damage = 1.5, from = 5, weight = 100}}
	D.depth = 4
	check(range(60).all(func(_i): return not D.make_item(4, 0.0, "weapon", 0).has("piece")), "a handmade piece waits for its floor")
	D.depth = 9
	var it: Dictionary = D.make_item(1, 99.0, "weapon", 4)
	check(it.get("piece", "") == "t_sword" and it.name == "Somebody's Sword" and is_equal_approx(it.mods.damage, 0.2) and it.mods.r_chain == 2 and it.mods.r_foxfire == 4 and it.unique == "Burns for 50%", "and is found as it was made")
	check(is_equal_approx(it.damage, 9.0 * D.RARITIES[4].power * 1.5), "with its own damage")
	check(not D.make_item(1, 99.0, "helm", 4).has("piece") and not D.make_item(1, 0.0, "weapon", 0, "", 1).has("piece"), "only in its own place and rarity")
	bare(); await fresh()
	p.equip(it); p.redress()
	check(p.held_left != null, "claws made from claws come in pairs")
	p.equip(D.make_item(3, 0.0, "offhand", 0, "t_dagger"))
	for slot in D.STYLED: p.equip(D.make_item(3, 0.0, slot, 0, "t_set"))
	p.refresh(); p.redress()
	check(p.s("r_halo") > 0 and p.s("armor") > 9, "a set of their own works")
	var e = dummy("brute", Vector3(0, 0, -2.0)); e.hp = 9999; e.max_hp = 9999; await ticks(2)
	await fresh_blow(); await ticks(40); check(e.hp < 9999, "and it cuts")
	for x in [it, p.gear.offhand, p.gear.helm, p.gear.boots]: load("res://scripts/look.gd").item(x).free()
	p.powers[0] = {id = "firebolt", level = 1, wait = 0.0, runes = ["t_rune"]}
	check(is_equal_approx(p.power_cost(p.powers[0]), D.POWERS.firebolt.cost * 0.5) and p.power_element(p.powers[0]) == "fire" and is_equal_approx(p.rune_by(p.powers[0], "strength"), 1.5), "a rune of their own works")
	p.powers[0].runes = ["swift", "swift"]; check(is_equal_approx(p.rune_by(p.powers[0], "wait"), 0.65 * 0.65), "two swift runes as before")
	p.powers[0].runes = ["heavy_rune", "heavy_rune"]; check(is_equal_approx(p.rune_by(p.powers[0], "strength"), 3.0), "two heavy runes as before")
	D.roll_affixes(it); check(not it.has("piece") and it.name != "Somebody's Sword", "reforging makes it a piece like any other")
	check(not D.WEAPONS.keys().any(func(k): return D.draw({k = D.WEAPONS[k]}) == ""), "everything can be drawn")
	bare()
	D.WEAPONS = was[0]; D.OFFHANDS = was[1]; D.SETS = was[2]; D.UNIQUES = was[3]; D.RUNES = was[4]; D.PIECES = was[5]; D.depth = was[6]

func unlocks() -> void:
	await begin(); await fresh()
	p.hp = 100; p.max_hp = 100; p.stats = {}
	p.take_hit(50, Vector3(0, 0, -2), false); var after: float = p.hp
	p.heal(999); check(after < 60 and absf(p.hp - (100 - (100 - after) * p.WOUND)) < 0.5, "relics heal up to the wound and no further: %.0f" % p.hp)
	p.heal(20, true); check(absf(p.hp - (120 - (100 - after) * p.WOUND)) < 0.5, "deep healing closes wounds")
	p.hp = 100; p.wounds = 30; p.heal(1); check(p.hp == 100, "a wound never takes health by itself")
	p.wounds = 0
	D.wonder = 0.0  # no lucky breaks while the usual limits are checked
	for f in range(1, 13):
		D.depth = f
		var top := 0
		var early := false
		for i in 1500:
			var id: String = D.roll_relic(3.0, i % 4)
			top = maxi(top, D.RELICS[id].rarity)
			early = early or f < D.RELICS[id].get("from", 1)
			if i % 5 == 0: top = maxi(top, D.make_item(f, 3.0, "", i % 4).rarity)
		check(top == D.top_rarity() and not early, "floor %d gives nothing better than %s" % [f, D.RARITIES[top].name])
	D.wonder = 0.5; D.depth = 1
	check(range(400).any(func(_i): return D.RELICS[D.roll_relic(3.0)].rarity > D.top_rarity()), "luck can break the limits"); D.wonder = 0.03
	D.depth = 5; D.bonus = 1; check(D.top_rarity() == 3, "the first boss pays one better"); D.bonus = 0
	p.gold = 9999; p.relics = {kunai = 1, feather = 1}
	D.depth = 7; check(not game.fuse_relics("nine_tails"), "no fusing relics on floor 7")
	D.depth = 8; check(game.fuse_relics("nine_tails"), "but on floor 8")
	p.bag = []
	for i in 3: p.bag.append(D.make_item(1, 0.0, "ring", 0, "", 1))
	D.depth = 5; check(game.fuse_items(1) == null, "no fusing gear on floor 5")
	D.depth = 6; check(game.fuse_items(1) != null, "but on floor 6")
	var counts := {}
	var longest := 0
	for climb in 40:
		game.missed = {}; game.mood = ""
		var rich := false
		for f in range(1, 21):
			game.floor_number = f; D.depth = f; game.choose_gifts()
			for k in game.gifts:
				check(k == "treasure" or D.open(k), "%s on floor %d" % [k, f]) if k != "treasure" and not D.open(k) else null
			if game.mood == "rich": check(false, "two rich floors in a row") if rich else null
			rich = game.mood == "rich"
			var usual_gifts: int = game.gifts.filter(func(k): return k in ["treasure", "forge", "shop", "shrine"]).size()
			counts[usual_gifts] = counts.get(usual_gifts, 0) + 1
			longest = maxi(longest, game.missed.values().max())
	check(counts.size() == 3 and longest <= 8, "floors hold one, two or three gifts: %s, longest wait %d floors" % [counts, longest])

func fresh_blow() -> void:
	p.press_attack(); p.holding = false
	await ticks(2)

func relic_checks() -> void:
	bare()
	for id in D.RELICS:  # every relic does something you can measure
		var mods: Dictionary = D.RELICS[id].mods
		var before: Dictionary = p.stats.duplicate()
		p.add_relic(id); p.add_relic(id)
		check(not mods.is_empty() and mods.keys().all(func(k): return absf(p.stats.get(k, 0.0) - before.get(k, 0.0) - 2.0 * mods[k]) < 0.001 or k.begins_with("e_")), id + " stacks")
		p.relics = {}; p.refresh()
	await fresh()
	# Each trigger, with enough copies that chance plays no part.
	for pair in [["r_foxfire", "fire"], ["r_icicle", "frost"], ["r_bell", "storm"], ["r_toad", "venom"]]:
		game.gifts_of_run = {pair[0]: 99}; await with({})
		var e = tough(Vector3(0, 0, -2)); game.hurt_enemy(e, 10, "blade", 0.0)
		check(e.status.has(pair[1]), "%s applies %s: %s %s %s" % [pair[0], pair[1], e.status, e.dead, p.s(pair[0])])
	game.gifts_of_run = {}
	var weather := {}
	for i in 40:
		await with({icicle = 9})
		var e = tough(Vector3(0, 0, -2)); game.hurt_enemy(e, 10, "blade", 0.0); weather.merge(e.status)
	check(weather.size() == 4, "a weather globe has every weather: %s" % [weather.keys()])
	await with({talisman = 99})
	var far = tough(Vector3(0, 0, -9)); var near = tough(Vector3(0, 0, -2))
	await ticks(2); game.hurt_enemy(near, 10, "blade", 0.0); await ticks(150)
	check(near.hp < 9989 or far.hp < 9999, "talismans seek enemies")
	await with({storm_jar = 6})
	near = tough(Vector3(0, 0, -2)); far = tough(Vector3(2, 0, -4))
	for i in 40: game.hurt_enemy(near, 10, "blade", 0.0)
	check(far.hp < 9999, "a storm jar chains lightning")
	await with({gourd = 1})
	near = dummy("husk", Vector3(0, 0, -3)); far = tough(Vector3(1.5, 0, -3)); game.kill_enemy(near, "blade"); await ticks(12)
	check(far.hp < 9999, "a gourd makes the slain explode")
	await with({kunai = 1}); far = tough(Vector3(0, 0, -8)); p.wish = Vector2(0, 1); p.dash(); await ticks(30)
	check(far.hp < 9999, "dashing throws kunai")
	await with({geta = 1}); far = tough(Vector3(1.5, 0, 0)); p.position.y = 2.5; await ticks(60)
	check(far.hp < 9999, "geta shake the ground on landing")
	await with({fang = 1}); p.hp = 50; game.kill_enemy(dummy("husk", Vector3(0, 0, -3)), "blade")
	check(p.hp > 51.5, "a fang feeds on a kill")
	await with({mirror = 1}); far = tough(Vector3(0, 0, -5)); p.press_guard(); p.guarding = false
	p.take_hit(5, far.position, true, far); await ticks(60); check(far.hp < 9999, "a mirror answers parries")
	await with({halo = 1}); check(p.take_hit(30, Vector3(0, 0, -2), false) == "safe" and p.hp == p.max_hp, "a halo blocks a hit")
	p.hurt_safe = 0; check(p.take_hit(5, Vector3(0, 0, -2), false) == "hit", "and then must recover")
	await with({needle = 1}); near = tough(Vector3(0, 0, -2)); near.hp = 500; game.hurt_enemy(near, 10, "blade", 0.0)
	check(near.dead, "a needle executes the weak")
	await with({orbit = 2}); far = tough(Vector3(2, 0, 0)); await ticks(60); check(far.hp < 9999 and p.orbiters.get_child_count() >= 2, "orbiting blades cut")
	await with({dragon = 1}); far = tough(Vector3(0, 0, -7)); game.dragon_wait = 0.1; await ticks(80); check(far.hp < 9999, "a dragon pearl drops meteors")
	await with({void_heart = 13}); far = tough(Vector3(3, 0, -4))
	for i in 14: game.kill_enemy(dummy("husk", Vector3(0, 0, -4)), "blade")
	await ticks(150)
	check(far.hp < 9999, "a void heart opens voids")
	await with({whistle = 17}); for i in 14: game.kill_enemy(dummy("husk", Vector3(0, 0, -4)), "blade")
	check(game.summons.size() > 0, "a whistle calls wolves")
	for s in game.summons.duplicate(): game.lose_summon(s)
	await with({twin_shadow = 5}); near = tough(Vector3(0, 0, -4)); p.powers[0] = {id = "chain_lightning", level = 1, wait = 0.0, runes = []}; p.cast(0)
	var once: float = 9999 - near.hp
	for i in 8:
		await ticks(40)
		if 9999 - near.hp > once * 1.5: break
		p.powers[0].wait = 0.0; p.mana = p.max_mana; near.hp = 9999; p.cast(0); once = 9999 - near.hp
	check(9999 - near.hp > once * 1.5, "a twin shadow casts again")
	await with({dice = 3}); p.stats.crit = 99.0; near = tough(Vector3(0, 0, -2)); p.powers[0].wait = 5.0; game.hurt_enemy(near, 10, "blade", 0.0); check(p.powers[0].wait < 4.0, "fate dice recharge powers")
	await with({mask = 2}); var weak: float = p.cut_power(); p.hp = 10; check(p.cut_power() > weak * 1.4, "a mask rages at low health")
	await with({festival = 1}); far = tough(Vector3(3, 0, -5)); game.kill_enemy(dummy("husk", Vector3(-3, 0, -5)), "blade"); await ticks(120); check(far.hp < 9999, "festival bombs launch fireworks")
	# A build with everything, many times over, must stay stable.
	var all := {}
	for id in D.RELICS: all[id] = 5
	await with(all)
	for i in 14: tough(Vector3(sin(i) * 5, 0, cos(i) * 5)).hp = 900
	var t0 := Time.get_ticks_msec()
	for i in 240:
		if p.act == "ready": p.press_attack(); p.holding = false
		if i % 50 == 0: p.wish = Vector2(0, 1); p.dash()
		await ticks(1)
	var took := Time.get_ticks_msec() - t0
	check(took < 4500, "five of every relic runs smoothly: %d ms for 240 frames" % took)
	bare(); await fresh()

func tough(at: Vector3):
	var e = dummy("brute", at)
	e.max_hp = 9999.0; e.hp = 9999.0; e.element = ""
	return e

func with(owned: Dictionary) -> void:
	await fresh()
	for s in game.summons.duplicate(): game.lose_summon(s)
	p.relics = owned
	p.halo_wait = 0.0
	p.wounds = 0.0
	p.refresh()
	p.hp = p.max_hp
	await ticks(1)

func stack_checks() -> void:
	## Every relic can say what copies of it do.
	bare()
	var Stacks = load("res://scripts/stacks.gd")
	for id in D.RELICS:
		var said: Array = Stacks.lines(id, p)
		check(said.size() == 1 and said[0][1].length() > 3, "%s says what two of it do" % id)
		if D.RELICS[id].mods.keys().all(func(k): return Stacks.total(id, 1) == ""): check(false, "%s has words for its effect" % id)
	await with({talisman = 2}); check(Stacks.lines("talisman", p)[0][1].begins_with("16%") and Stacks.lines("talisman", p)[1][1].begins_with("24%"), "two talismans, then a third: %s" % str(Stacks.lines("talisman", p)))
	await with({whetstone = 12}); check(Stacks.fades("whetstone", p), "it admits when more adds less")
	bare()

func rune_checks() -> void:
	await with({})
	p.powers[0] = {id = "frost_nova", level = 1, wait = 0.0, runes = []}
	p.runes = ["swift", "fire", "giant"]
	var wait: float = p.power_wait(p.powers[0])
	check(p.socket(0, "swift") and p.socket(0, "fire") and not p.socket(0, "giant"), "two runes fit in a power")
	check(p.power_wait(p.powers[0]) < wait * 0.7 and p.power_element(p.powers[0]) == "fire", "they change it")
	var e = tough(Vector3(0, 0, -3)); p.mana = 99; p.cast(0); check(e.status.has("fire"), "a frost nova that burns")
	p.unsocket(0); check(p.runes.size() == 3, "runes come out again")
	for id in ["twin", "echo"]:
		await with({}); p.stats.crit = -1.0; p.powers[0] = {id = "frost_nova", level = 1, wait = 0.0, runes = []}; p.mana = 99
		e = tough(Vector3(0, 0, -3)); p.cast(0); await ticks(80); var once: float = 9999 - e.hp
		await with({}); p.stats.crit = -1.0; p.powers[0].wait = 0.0; p.powers[0].runes = [id]; p.mana = 99
		e = tough(Vector3(0, 0, -3)); p.cast(0); await ticks(80); check(9999 - e.hp > once * 1.15, id + " rune adds damage")
	p.powers[0].runes = []; p.runes = []
	for id in ["mend", "gale", "meteor"]: p.learn(id)
	check(p.powers.all(func(x): return x != null) and p.learn("blink_strike") == "book" and p.book.size() == 1, "four powers, and a fifth waits in the grimoire")
	check(p.learn("mend") == "level" and p.powers.filter(func(x): return x.id == "mend")[0].level == 2, "a second tome raises the level")
	check(p.learn("blink_strike") == "level" and p.book[0].level == 2, "also of one you put away")
	# Moving them around
	p.powers[1].runes = ["twin"]; var ids: Array = p.powers.map(func(x): return x.id); p.swap_powers(0, 1); check(p.powers[0].id == ids[1] and p.powers[1].id == ids[0] and p.powers[0].runes == ["twin"], "two powers change buttons, with their runes")
	for x in game.enemies.duplicate(): game.kill_enemy(x, "none")
	p.put_in(3, 0); check(p.powers[3].id == "blink_strike" and p.book.size() == 1 and p.book[0].id == ids[3] and p.powers[3].wait <= 0.0, "a tome goes on any button, and what was there is kept")
	p.put_away(0); check(p.powers[0] == null and p.book.size() == 2 and p.book[1].runes == ["twin"], "a power can be put away"); p.put_in(0, 1); check(p.powers[0].id == ids[1] and p.book.size() == 1, "and comes back to an empty button")
	tough(Vector3(0, 0, -3)); p.book[0].wait = 0.0; p.put_in(2, 0); check(p.powers[2].wait > 0.0, "in a fight it has to warm up first"); p.book = []

func forge_checks() -> void:
	bare(); await fresh()
	p.gold = 5000; game.anvil = null
	var cut: float = p.cut_power()
	check(game.temper(p.gear.weapon) and p.cut_power() > cut, "tempering raises damage")
	p.equip(D.make_item(6, 0.0, "chest", 3)); var armor: float = p.s("armor")
	game.temper(p.gear.chest); check(p.s("armor") > armor, "and armor")
	var mods: Dictionary = p.gear.chest.mods.duplicate(); game.reforge(p.gear.chest)
	check(p.gear.chest.mods != mods, "reforging changes the bonuses")
	p.bag = []
	for i in 3: p.bag.append(D.make_item(5, 0.0, "", 1, "", 1))
	var made = game.fuse_items(1)
	check(made != null and made.rarity == 2 and p.bag == [made], "three uncommon become one rare")
	check(game.fuse_items(1) == null and p.bag.size() == 1, "and not without three")
	for id in D.RELICS:
		if not D.RELICS[id].has("fused"): continue
		p.relics = {}
		for x in D.RELICS[id].fused: p.add_relic(x)
		check(game.fuse_relics(id) and p.relics == {id: 1}, id + " can be fused")
	p.relics = {}; p.refresh(); p.gold = 5000
	var forge = game.add_pickup("forge", null, Vector3(0, 0, -3)); game.use(forge, 0)
	check(game.mode == "forge" and game.temper(p.gear.weapon) and game.temper(p.gear.weapon) and not game.temper(p.gear.weapon), "a forge works twice, then goes cold")
	game.set_mode("play"); game.use(forge, 0); check(game.mode == "play", "and stays cold"); game.anvil = null

func shop_checks() -> void:
	bare(); await fresh()
	for rank in 3:
		p.gold = 1000
		var c = game.add_pickup("chest", rank, Vector3(0, 0, -3)); c.cost = 50 if rank else 0
		var n: int = game.pickups.size(); game.use(c, 0)
		check(game.pickups.size() >= n and p.gold == (950 if rank else 1000), "chest %d opens" % rank)
	quiet_floor(); p.gold = 1000
	for rank in 3: game.add_pickup("chest", rank, Vector3(rank, 0, -3)).group = 77
	game.use(game.pickups[2], 0); check(game.pickups.filter(func(x): return x.kind == "chest").is_empty(), "opening one chest shuts the others")
	quiet_floor()
	p.gold = 10
	var ware = game.add_pickup("relic", "clover", Vector3(0, 0, -2)); ware.set_cost(50)
	game.use(ware, 0); check(p.relics.is_empty() and game.pickups.has(ware), "no gold, no goods")
	p.gold = 60; game.use(ware, 0); check(p.relics == {clover = 1} and p.gold == 10, "buying takes the gold")
	var blood = game.add_pickup("shrine", "blood", Vector3(0, 0, -2)); p.hp = p.max_hp
	game.use(blood, 0); check(p.hp < p.max_hp * 0.7 and game.pickups.size() == 3, "blood buys a choice of relics")
	quiet_floor(); p.gold = 1000; p.relics = {}; p.add_relic("clover")
	for id in ["blood", "mirror"]: game.add_pickup("shrine", id, Vector3(0, 0, -2)).group = 78
	game.use(game.pickups[1], 0); check(game.pickups.filter(func(x): return x.kind == "shrine").size() == 1, "praying at one shrine closes the others")
	quiet_floor(); p.gold = 1000; p.relics = {clover = 1}; var mirror = game.add_pickup("shrine", "mirror", Vector3(0, 0, -2)); mirror.set_cost(90)
	game.use(mirror, 0); check(p.relics.clover == 2 and p.gold == 910, "mirrors copy a relic")
	var luck = game.add_pickup("shrine", "chance", Vector3(0, 0, -2)); luck.set_cost(1)
	var had := total_relics(); p.gold = 100000
	for i in 12: game.use(luck, 0)
	check(total_relics() > had and total_relics() < had + 12, "chance sometimes pays")
	p.relics = {}; p.refresh()

func saves() -> void:
	## Three files, an old save from before there were files, and climbs that go on later.
	var here: String = Save.path
	check(game.mode == "title" and not Save.exists(1), "a new player sees the title, and nothing is written yet")
	var old := {arts = {blade = {level = 9, xp = 3.5}}, echoes = 77, best_floor = 4, runs = 2, sensitivity = 1.7, styles = ["frost"], look = {hair_color = 2, helm = "frost"}}
	Save.put(here, old)
	Save.adopt()
	var s = Save.new(1)
	check(s.arts.blade.level == 9 and s.echoes == 77 and s.best_floor == 4 and s.look.hair_color == 2 and s.look.helm == "frost" and s.styles == ["frost"], "the old save becomes file I")
	check(is_equal_approx(game.Settings.new().sensitivity, 1.7), "its mouse speed becomes a setting")
	check(not FileAccess.file_exists(here) and FileAccess.file_exists(here + ".before_files"), "and a copy stays")
	DirAccess.remove_absolute(here + ".before_files")
	game.open_file(2)
	check(game.mode == "hub" and game.save.slot == 2 and game.save.echoes == 0 and Save.exists(2), "file II starts empty")
	game.save.stamp = 0
	check(Save.latest() in [1, 2], "one of them was played last")
	await begin()
	usual(7)
	for i in 5: p.bag.append(D.make_item(7, 1.0))
	p.runes = ["twin"]; p.powers[1] = {id = "gale", level = 2, wait = 0.0, runes = ["fire"]}
	game.floor_number = 7; game.changes = ["giants"]; p.refresh()  # as climbing does
	p.gold = 321; p.flasks = 1; p.hp = p.max_hp * 0.4; p.wounds = p.max_hp * 0.25
	game.kills = 40; game.run_time = 500.0; 
	game.load_floor()
	var note := floor_note()
	var kit := var_to_str([p.gear, p.bag, p.relics, p.runes, p.powers, p.gold, p.flasks])
	var hp: float = p.hp; var wounds: float = p.wounds; var most: float = p.max_hp
	await ticks(30)
	p.gold = 9999; p.bag.clear()  # what happens on the floor is not kept
	game.leave_file()
	await ticks(3)
	check(game.mode == "title" and game.player == null, "Save and leave goes to the title")
	game.open_file(1); check(game.save.echoes == 77 and game.save.run.is_empty(), "file I does not have that climb")
	game.open_file(2); game.resume_run(); p = game.player; p.bot = true
	check(floor_note() == note, "the same floor waits for you")
	check(var_to_str([p.gear, p.bag, p.relics, p.runes, p.powers, p.gold, p.flasks]) == kit, "with everything you carried")
	check(absf(p.hp - hp) < 0.5 and absf(p.wounds - wounds) < 0.5 and absf(p.max_hp - most) < 0.5, "as hurt as you were (%.1f, %.1f)" % [p.hp, hp])
	check(game.changes == ["giants"] and game.kills == 40 and int(game.run_time) == 500, "and with the floor's changes")
	await ticks(60)
	check(game.mode == "play" and p.position.y > -1.0, "and it plays")
	p.phoenix_left = 0; p.stats.erase("r_halo"); p.hurt_safe = 0; p.take_hit(99999, Vector3.ZERO, false)
	check(game.mode == "dead" and Save.new(2).run.is_empty() and Save.new(2).echoes > 0, "death ends the climb in the file too")
	var bad := Save.new(2); bad.run = {version = -1}; bad.write()
	check(Save.new(2).run.is_empty(), "a climb from another version is dropped, the rest stays")
	var f := FileAccess.open(Save.file_of(3), FileAccess.WRITE); f.store_string("{ broken"); f.close()
	check(Save.new(3).best_floor == 0 and FileAccess.file_exists(Save.file_of(3) + ".broken"), "a damaged file is copied aside")
	DirAccess.remove_absolute(Save.file_of(3) + ".broken")
	game.open_file(3); game.menus.forget(0)
	Save.erase(3); game.menus.forget(3)
	check(not Save.exists(3) and game.save.slot != 3 and Save.exists(1) and Save.exists(2), "deleting removes only that file")
	for n in [1, 2]: Save.erase(n); game.menus.forget(n)
	game.set_mode("title"); await ticks(2)
	check(game.menus.page_items().filter(func(b): return b.title == "New game").size() == 1 and Save.latest() == 0, "without files the title offers a new game")

func music() -> void:
	## The right song at every moment, and layers that fit on each other.
	var m = game.music
	for id in m.SONGS:
		var long: Array = m.SONGS[id].map(func(x): return load("res://assets/music/%s.ogg" % x).get_length())
		check(long[0] > 25.0 and long.all(func(x): return absf(x - long[0]) < 0.001), "%s: layers are equally long" % id)
	var hears := func(id: String, fierce: bool, why: String):
		m.choose(); check(m.song == id and m.fierce == fierce, "%s (%s, %s)" % [why, m.song, m.fierce])
	hears.call("title", true, "the title has the full anthem")
	game.set_mode("hub"); hears.call("title", false, "the foot of the ladder is calm")
	await begin(); hears.call("climb_1", false, "a climb starts calm")
	await enter("fight"); hears.call("climb_1", true, "a locked room brings the guitars")
	game.set_mode("sheet"); hears.call("climb_1", true, "a menu does not change the song"); game.set_mode("play")
	await finish(); hears.call("climb_1", false, "winning calms it down")
	game.floor_number = 2; game.load_floor(); hears.call("climb_2", false, "the next floor has the other song")
	game.floor_number = 5; game.load_floor(); await enter("boss"); hears.call("boss", true, "bosses have their own")
	await finish(); hears.call("climb_1", false, "until they fall")
	p.phoenix_left = 0; p.stats.erase("r_halo"); p.hurt_safe = 0; p.take_hit(99999, Vector3.ZERO, false)
	hears.call("fallen", false, "and death its lament")

func floor_note() -> String:
	## Everything that makes this floor what it is.
	return str(game.region, game.mood, game.gifts, game.arena.rooms.map(func(r): return [r.kind, r.slot, r.shape, r.box, r.reward]), game.pickups.map(func(x): return [x.kind, x.id, x.power, x.cost, x.position]))

# --- The climb ---

func usual(f: int) -> void:
	## As strong as a usual climb is by this floor.
	for i in f:
		D.depth = i + 1
		for j in (int(OS.get_environment("RELICS")) if OS.has_environment("RELICS") else 2):
			var three: Array = D.roll_relics(0.3 + i * 0.03)  # the best of three, as a player would
			three.sort_custom(func(a, b): return BEST.get(a, 2.5) > BEST.get(b, 2.5))
			p.add_relic(three[0])
		for j in 2:
			var it: Dictionary = D.make_item(i + 1, 0.4)
			if D.item_worth(it) > D.item_worth(p.rival(it)): p.equip(it)
		if i % 2: p.learn(D.POWERS.keys().pick_random())
	p.gear.weapon.plus = int(f / 2.0)
	p.refresh(); p.hp = p.max_hp
	game.floor_number = f; game.changes = game.roll_changes(game.Pace.conditions(f)); game.load_floor()

func still() -> void: await lazy("longsword", "still")
func pound() -> void: await lazy("longsword", "pound")
func lazy(id: String, way: String) -> void:
	## Neither standing still nor ground pounding alone may win rooms on floor 6.
	var won := 0
	var told := []
	for n in 6:
		await begin(id)
		usual(6)
		var r: Dictionary = game.arena.rooms.filter(func(x): return x.kind == "fight")[0]
		p.position = game.arena.free_spot(0, r.center, r) + Vector3.UP * 0.1
		var t: float = game.run_time
		var k: int = game.kills
		while game.mode == "play" and r.state != "done" and game.run_time - t < 45.0:
			await physics_frame
			p.wish = Vector2.ZERO
			if way == "pound" and game.room != null:
				var foe = null
				for e in game.enemies: if foe == null or e.flat_gap(p) < foe.flat_gap(p): foe = e
				if foe != null: face(foe.middle()); p.wish = Vector2(0, 1)
				if p.plunge_wait <= 0.0 or not p.is_on_floor():
					if p.is_on_floor() or (p.velocity.y < 0.5 and p.air_jumps > 0): p.jump()
					elif p.velocity.y < 0.5: p.sprint()
		var win: bool = r.state == "done"
		won += int(win)
		told.append("%s after %ds, %d kills" % ["won" if win else ("died" if game.mode == "dead" else "stuck"), game.run_time - t, game.kills - k])
	print("LAZY %s: %s" % [way, "; ".join(told)])
	check(won <= 2, "%s does not win rooms on floor 6 (%d of 6)" % [way, won])

func climb(id: String) -> void:
	await begin(id, false)
	game.hud.visible = false
	game.hud.set_process(false)  # nobody is watching
	if OS.has_environment("START"):  # as strong as a usual climb is by this floor
		usual(int(OS.get_environment("START")))
	var log_line := []
	var last := 0
	var low := 1.0
	var hurt := 0.0
	var was: float = p.hp
	var sample := {}
	var t0 := 0.0
	var fight_sum := 0.0
	var fights := 0
	var stuck := 0.0
	while Time.get_ticks_msec() - started < (int(OS.get_environment("SECS")) * 1000 if OS.has_environment("SECS") else 50000):
		await physics_frame
		low = minf(low, p.hp / p.max_hp)
		hurt += maxf(0.0, was - p.hp); was = p.hp
		for e in game.enemies: if e.kind == "husk" and not e.elite: sample = {hit = e.damage, hp = e.max_hp}
		if game.floor_number != last:
			if last > 0:
				log_line.append("F%d %ds low%d%% r%d, took %d of %d, husk hits %d has %d, cut %d, %.1f cuts to kill, fighting %ds, %.2fs a kill, gold %d" % [last, game.run_time - t0, low * 100, total_relics(), hurt, p.max_hp, sample.get("hit", 0), sample.get("hp", 0), p.cut_power(), sample.get("hp", 0) / p.cut_power(), fight_sum, fight_sum / maxf(1.0, game.kills - fights), p.gold])
				if last >= MAX_FLOOR: break
			fight_sum = 0.0; fights = game.kills
			low = 1.0; hurt = 0.0
			t0 = game.run_time
			last = game.floor_number
			stuck = game.run_time
		if not game.enemies.is_empty() and game.playing(): fight_sum += 1.0 / 60.0
		match game.mode:
			"dead": break
			"boon":
				var top := 0
				for i in 3: if BEST.get(game.boon_offer[i], 2.5) > BEST.get(game.boon_offer[top], 2.5): top = i
				game.take_boon(top)
			"event":  # tries whatever is offered
				if game.stranger.id == "wheel" and randf() < 0.5: game.menus.leave_event(false); given_up.append(game.pickups.filter(func(x): return x.id == "wheel")[0])
				else:
					var can: Array = game.menus.event_list.filter(func(o): return o.able)
					game.menus.choose(can.pick_random())
					if game.mode == "event": game.menus.leave_event()
			"play":
				if game.run_time - stuck > (150.0 if OS.has_environment("DIAG") and game.room != null and game.run_time - fight_time > 100.0 else 420.0):
					if OS.has_environment("DIAG"):
						var g = game.arena
						print("DIAG2 pos ", p.position, " vel ", p.velocity, " room ", game.room.kind if game.room else "-", " ", game.room.shape if game.room else "", " ", game.room.layout if game.room else "", " center ", game.room.center if game.room else "", " mine ", g.room_at(p.position) == game.room, " tile ", g.tiles.get(g.tile_of(p.position)), " act ", p.act, " wish ", p.wish, " raised ", g.on_raised(p.position), " goal ", goal.kind if goal != null else null)
						for e in game.enemies: print("DIAG2 foe ", e.kind, e.position, e.velocity, " room ", g.room_at(e.position) == game.room, " tile ", g.tiles.get(g.tile_of(e.position)), " path ", NavigationServer3D.map_get_path(game.get_world_3d().navigation_map, e.position, p.position, true))
						if game.room: for d in game.room.doors: print("DIAG2 door ", d.body.position, d.locked, d.open)
						print("DIAG2 my path ", NavigationServer3D.map_get_path(game.get_world_3d().navigation_map, p.position, game.arena.exit_room().center, true))
					check(false, "floor %d finishes within 7 minutes (%s, %s, %s)" % [last, game.enemies.map(func(e): return [e.kind, e.state, e.position]), game.room.kind if game.room != null else "walking", p.position])
					break
				play()
		if game.mode == "dead": break
	print("SCORE %d nerve %.2f omen %s scars %s danger %d" % [game.score, game.nerve, game.omen, game.scars, game.danger])
	print("%s: %s | ended %s on floor %d after %ds, kills %d parries %d" % [id, "\n   ".join(log_line), game.mode, game.floor_number, game.run_time, game.kills, game.parries])
	check(game.floor_number >= 2, "bot gets off the first floor")

func face(at: Vector3) -> void:
	var gap: Vector3 = at - p.eye()
	p.rotation.y = lerp_angle(p.rotation.y, atan2(-gap.x, -gap.z), 0.25)
	p.head.rotation.x = clampf(atan2(gap.y, Vector2(gap.x, gap.z).length()), -1.2, 1.2)

func walk(to: Vector3) -> void:
	var way: Vector3 = game.arena.way_to(p.position, to, p)
	p.wish = Vector2(p.global_basis.x.dot(way), -p.global_basis.z.dot(way))

func play() -> void:
	if OS.has_environment("WATCH") and Engine.get_physics_frames() % 20 == 0 and game.boss != null and is_instance_valid(game.boss): print("%.0fs boss %.0f of %.0f phase %d hits %.0f, me %.0f of %.0f, %d around %s %s %.1f" % [game.run_time, game.boss.hp, game.boss.max_hp, game.boss.phase, game.boss.damage, p.hp, p.max_hp, game.enemies.size(), game.boss.state, game.boss.attack, game.boss.timer])
	p.wish = Vector2.ZERO
	p.holding = false
	p.guarding = false
	if p.hp < p.max_hp * 0.4: p.drink()
	if game.room == null and not game.enemies.any(func(e): return e.position.distance_to(p.position) < 13.0 and (not e.flees or e.position.distance_to(p.position) < 4.0) and game.arena.room_at(e.position) == game.arena.room_at(p.position)):
		wander()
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
	var fight: int = game.room.id if game.room != null else -5
	if fight != fight_id or game.floor_number != fight_floor or game.kills != fight_kills:
		fight_id = fight; fight_floor = game.floor_number; fight_kills = game.kills; fight_time = game.run_time
	if game.room != null and OS.has_environment("TALK") and int((game.run_time - fight_time) * 60) % 1500 == 1499:
		print("LONG FIGHT %.0fs in %s %s %s at %s act %s" % [game.run_time - fight_time, game.room.kind, game.room.shape, game.room.center, p.position, p.act])
		for e in game.enemies: print("   %s %s hp %d/%d at %s vel %s gap %.1f clear %s way %s same room %s" % [e.kind, e.state, e.hp, e.max_hp, e.position, e.velocity, e.flat_gap(p), game.clear_path(p.eye(), e.middle()), NavigationServer3D.map_get_path(game.get_world_3d().navigation_map, p.position, e.position, true).slice(0, 3), game.arena.room_at(e.position) == game.room])
	if foe == null:
		return
	face(foe.middle())
	for i in 4:
		var power = p.powers[i]
		if power != null and power.wait <= 0.0 and p.mana >= p.power_cost(power) and near < 7.0 and (power.id != "mend" or p.hp < p.max_hp * 0.6): p.cast(i)
	if near > p.weapon().reach * 0.75 or not game.clear_path(p.eye(), foe.middle()): walk(foe.position)
	elif p.act == "ready": p.press_attack(); p.holding = false

# --- New movement, combat and pages ---

var fight_id := -1
var fight_floor := 0
var fight_kills := 0
var fight_time := 0.0
var goal = null       # a pickup or a room the bot is walking to
var goal_time := 0.0
var walked := 0.0
var mark := Vector3.ZERO   # where the bot was when it last got anywhere
var mark_time := 0.0
var given_up := []

const BEST := {phoenix = 9, halo = 8, world_seed = 8, teapot = 7, fang = 7, knot = 7, moon = 7, orbit = 6.5, storm_jar = 6.5, needle = 6.5, tooth = 7, dragon = 6,
	void_heart = 5.5, gourd = 5, belt = 5, drum = 5, whetstone = 5, heartfruit = 4.5, clover = 4, scale = 4, geta = 3.5, mask = 3, cat = 1.5, feather = 1, cloud = 1}

func value(it) -> float:
	## How much someone who plays to win wants a thing.
	match it.kind:
		"relic": return BEST.get(it.id, 2.5) + (3.0 if D.RELICS[it.id].has("fused") else 0.0)
		"item":
			var gain: float = D.item_worth(it.item) - D.item_worth(p.rival(it.item))
			return clampf(gain / D.item_worth(p.gear.weapon) * 12.0, 0, 9) if it.item.slot == "weapon" else clampf(gain * 14.0, 0, 7)
		"chest": return 1.0 + it.rank
		"tome": return 5.0 if p.powers.any(func(x): return x == null) else 3.0
		"rune": return 3.5
		"shrine": return 2.0
	return 1.0

func wants(it) -> bool:
	if it in given_up or it.cost > p.gold: return false
	if it.group > 0 and game.pickups.any(func(o): return o != it and o.group == it.group and o.cost <= p.gold and value(o) > value(it)): return false
	match it.kind:
		"item": return D.item_worth(it.item) > D.item_worth(p.rival(it.item)) * 1.02
		"relic", "chest": return true
		"flask", "ladder": return true
		"rune": return p.powers.any(func(x): return x != null and x.runes.size() < 2)
		"tome": return p.owns(it.power) or null in p.powers
		"event": return it.position.distance_to(p.position) < 60.0
		"forge": return p.gold >= 60 and it.heat > 0
		"shrine": return it.id == "blood" and p.hp > p.max_hp * 0.8
	return false

var rest_from := 0.0
var think := 0
func cap() -> float: return p.max_hp - (p.wounds if "wounds" in p else 0.0)

func wander() -> void:
	## Between fights: collect what is useful, see every room, then climb.
	var at := Vector3.ZERO
	think += 1
	if goal is Object and (not is_instance_valid(goal) or goal not in game.pickups or think % 15 == 0 and not wants(goal)): goal = null
	if goal is Dictionary and goal.state == "done": goal.visited = true  # a long fight is not a long walk
	if goal is Dictionary and goal.get("visited", false): goal = null
	if goal == null:
		if think % 5: return  # choosing is slow work
		goal_time = game.run_time
		var here = game.arena.room_at(p.position)
		var best := 1e9
		for it in game.pickups:
			var m = game.arena.room_at(it.position)
			if m != null and m.seen and it.kind != "ladder" and wants(it) and it.position.distance_to(p.position) < best:
				best = it.position.distance_to(p.position); goal = it
		if goal == null:
			var far: Dictionary = game.arena.distances(here.id if here != null else 0)
			for m in game.arena.rooms:
				var d: float = far[m.id] + (100.0 if m.kind in ["exit", "boss"] else 0.0)
				if not m.get("visited", false) and d < best: best = d; goal = m
		if goal == null:
			var ways: Array = game.pickups.filter(func(x): return x.kind == "ladder")
			ways.sort_custom(func(a, b): return a.way.danger < b.way.danger)
			if ways: goal = {"calm": ways[0], "mad": ways[-1]}.get(OS.get_environment("WAY"), ways.pick_random())
	if (goal is Dictionary or goal != null and goal.kind == "ladder") and p.hp < cap() * 0.95 and p.s("regen") > 0.0 and game.run_time - rest_from < 60.0:
		goal_time = game.run_time; mark_time = game.run_time
		return  # free healing: wait for it
	if p.hp >= cap() * 0.95 or p.s("regen") <= 0.0: rest_from = game.run_time
	if goal == null: return
	if goal_time == game.run_time and OS.has_environment("TALK"): print("%.0fs -> %s hp%d r%d" % [game.run_time, goal.kind, p.hp, total_relics()])
	at = goal.center if goal is Dictionary else goal.position
	face(Vector3(at.x, p.eye().y, at.z))
	walk(at)
	if p.position.distance_to(mark) > 1.5: mark = p.position; mark_time = game.run_time
	if OS.has_environment("TALK") and int((game.run_time - maxf(mark_time, goal_time)) * 60) == 240:
		var path := NavigationServer3D.map_get_path(game.get_world_3d().navigation_map, p.position, at, true)
		for m in game.arena.rooms: print("  ROOM ", [m.id, m.kind, m.shape, m.center, m.box, m.links], " path from here ", reachable({center = p.position}, m), " from start ", reachable(game.arena.rooms[0], m))
		for h in game.arena.halls: print("  HALL ", [h.a, h.b, h.shift, h.from, h.to])
		print("STUCK at %s going to %s, path %s" % [p.position, at, path.slice(0, 4)])
		for i in p.get_slide_collision_count(): print("   touching ", p.get_slide_collision(i).get_normal(), " ", p.get_slide_collision(i).get_collider(), " ", p.get_slide_collision(i).get_collider_shape().position, p.get_slide_collision(i).get_collider_shape().shape)
	if game.run_time - walked > 0.5: goal_time = game.run_time  # a fight on the way is not being lost
	walked = game.run_time
	if game.run_time - goal_time > 150.0:  # some walks are long
		if OS.has_environment("DIAG"):
			var g = game.arena
			print("DIAG f%d pos %s vel %s goal %s %s %s %sx%s center %s state %s here %s act %s floor %s wall %s" % [game.floor_number, p.position, p.velocity, goal.kind, goal.get("shape") if goal is Dictionary else "", goal.get("layout") if goal is Dictionary else "", goal.get("w") if goal is Dictionary else "", goal.get("d") if goal is Dictionary else "", at, goal.get("state") if goal is Dictionary else "", g.room_at(p.position).kind if g.room_at(p.position) != null else "none", p.act, p.is_on_floor(), p.is_on_wall()])
			if goal is Dictionary: for d in goal.doors: print("DIAG door ", d.body.position, " locked ", d.locked, " open ", d.open, " dist ", d.body.position.distance_to(p.position))
			print("DIAG path ", NavigationServer3D.map_get_path(game.get_world_3d().navigation_map, p.position, at, true), " stats move ", p.s("move"), " changes ", game.changes, " scars ", game.scars, " stun ", p.get("stunned"))
			for i in p.get_slide_collision_count(): print("DIAG hits ", p.get_slide_collision(i).get_normal(), p.get_slide_collision(i).get_position())
		if goal is Dictionary: check(false, "bot can reach the %s room (%s) from %s" % [goal.kind, goal.shape, p.position]); goal.visited = true
		else: given_up.append(goal)
		goal = null
		return
	var gap := Vector2(at.x - p.position.x, at.z - p.position.z).length()
	if goal is Dictionary:
		if gap < 5.0 or goal.state == "done": goal.visited = true
	elif gap < 2.4:
		var it = goal
		goal = null
		if it.kind == "forge":
			while p.gold >= game.temper_price(p.gear.weapon) and game.temper(p.gear.weapon): pass
			for id in D.fusions_for(p.relics): game.fuse_relics(id)
			for id in p.runes.duplicate():
				for i in 4: if p.socket(i, id): break
			for i in 4: while game.fuse_items(i) != null: pass
			given_up.append(it)
			return
		if it.kind == "tome" or it.kind != "item": game.use(it, 0)
		else: game.use(it, 1)
		game.scrap_weak()

func charms() -> void:
	## The relics of 0.10.0, one after another, and the limits on stacking.
	await begin(); bare(); game.floor_number = 5; D.depth = 5; game.changes = []; await fresh()
	var with := func(id: String, n := 1): bare(); p.relics = {id: n}; p.refresh(); p.hp = p.max_hp; p.wounds = 0.0; p.hurt_safe = 0.0
	var lost := func(amount: float) -> float: p.hurt_safe = 0.0; p.dash_left = 0.0; var was: float = p.hp; p.take_hit(amount, Vector3(0, 0, -3), false); var l: float = was - p.hp; p.hp = p.max_hp; p.wounds = 0.0; return l
	bare(); p.velocity = Vector3(6, 0, 0); var plain: float = lost.call(20.0)
	with.call("doll"); check(lost.call(9999.0) <= p.max_hp * 0.451, "the straw double caps a blow")
	var e = tough(Vector3(0, 0, -2)); e.element = ""; await ticks(50)
	with.call("ribbon"); p.dash_left = 0.2; p.dodge_paid = false; p.take_hit(5, e.position, true, e); check(e.state == "frozen", "dodging freezes the attacker: " + e.state); p.dash_left = 0.0; e.state = "rest"; e.timer = 99.0; e.brittle_left = 0.0
	var dealt := func(run: Callable) -> float: e.hp = e.max_hp; e.status.clear(); e.state = "rest"; e.timer = 99.0; e.poise = 999.0; run.call(); return e.max_hp - e.hp
	with.call("prism"); var one: float = 0.0; var two: float = 0.0
	for i in 60: one += dealt.call(func(): game.hurt_enemy(e, 100, "echo", 0.0)); two += dealt.call(func(): e.status = {fire = 5.0, frost = 5.0}; game.hurt_enemy(e, 100, "echo", 0.0))
	check(absf(two / one - 1.24) < 0.03, "prism: %.2f" % (two / one))
	with.call("ribbon"); p.dash_left = 0.2; p.dodge_paid = false; p.take_hit(5, e.position, true, e); p.dash_left = 0.0; check(p.ribbon, "a dodge ties the ribbon"); p.act = "ready"; p.start_cut(); check(p.ribbon_cut and not p.ribbon, "and one cut uses it"); await ticks(40)
	with.call("fishhook"); var h = tough(Vector3(0, 0, -7)); await ticks(50); h.state = "rest"; h.timer = 99.0; h.position = Vector3(0, h.position.y, p.position.z - 6.0); p.position = Vector3(0, p.position.y, p.position.z); p.rotation.y = 0; p.start_cut("charged"); await ticks(45); check(h.flat_gap(p) < 4.0, "the hook brings them in: %.1f" % h.flat_gap(p)); game.kill_enemy(h, "none")
	with.call("decoy"); p.decoy_wait = 0.0; game.on_dash(Vector3.FORWARD); check(game.summons.any(func(x): return x.kind == "double"), "a paper double stays behind"); await ticks(5); p.position.x += 9; await ticks(3); check(e.target() != p, "and they fall for it"); await ticks(200); check(not game.summons.any(func(x): return x.kind == "double"), "for a while"); p.position.x -= 9
	with.call("yarn"); var f = tough(Vector3(3, 0, -4)); f.element = ""; await ticks(50); f.hp = f.max_hp; game.hurt_enemy(e, 100, "blade", 0.0); check(f.hp < f.max_hp, "yarn ties the same kind together")
	with.call("gong"); f.poise = 3.0; f.state = "rest"; e.state = "rest"; f.position = e.position + Vector3(2, 0, 0); e.stagger(1.0); check(f.state == "stagger", "the gong shakes those near: " + f.state); game.kill_enemy(f, "none")
	with.call("mirror"); e.status.clear(); e.state = "rest"; e.position = p.position + Vector3(0, 0, -2); p.parry(null); check(e.status.has("frost"), "a hand mirror chills")
	with.call("shackle"); p.sprinting = false; p.sprint(); check(not p.sprinting, "a shackle ends sprinting"); check(p.s("damage") > 0.4, "and pays for it")
	with.call("moth_lamp"); check(game.change("e_count") > 0.29, "the moth lamp draws a crowd")
	with.call("page"); p.powers[0] = {id = "frost_nova", level = 1, wait = 0.0, runes = []}; p.mana = 0.0; p.first_cast = true; game.room = game.arena.rooms[0]; check(p.cast(0), "the last page is free"); p.powers[0].wait = 0.0; check(not p.cast(0), "but only once"); game.room = null
	with.call("pear"); p.hp = 10; p.wounds = 0.0; p.flasks = 1; p.mana = 0; p.drink(); check(p.mana == p.max_mana, "a pear fills mana")
	with.call("tooth"); check(p.max_hp > 119.0 and p.might() > 0.19, "the tooth grows with the tower")
	with.call("cloud"); e.hp = e.max_hp; e.state = "rest"; e.position = p.position + Vector3(0, 0, -1.5); p.position.y += 2.0; p.air_time = 1.0; p.air_jumps = 1; p.jump_early = 0.1; await ticks(1); p.try_jump(); check(e.hp < e.max_hp, "the frog stomps")
	# Stacking slows down
	for k in D.SOFT: check(is_equal_approx(D.soft(k, D.SOFT[k][0] * 0.9), D.SOFT[k][0] * 0.9) and D.soft(k, D.SOFT[k][0] * 6.0) < D.SOFT[k][0] * 3.6 and D.soft(k, D.SOFT[k][0] * 6.0) > D.soft(k, D.SOFT[k][0] * 5.0), "%s stacks slower and slower, but never stops" % k)
	check(D.STRIKERS.all(func(k): return k in D.RELIC_AFFIXES or D.RELICS.values().any(func(x): return x.mods.has(k))), "every limited effect exists")
	for id in D.RELICS: if not D.RELICS[id].has("fused") and not ResourceLoader.exists("res://assets/models/r_%s.glb" % D.RELICS[id].get("like", id)): check(false, "a model for " + id)

func fresh() -> void:
	quiet_floor()
	for s in game.shots.duplicate(): s.end()
	p.velocity = Vector3.ZERO; p.pull = Vector3.ZERO; p.wish = Vector2.ZERO; p.head.rotation = Vector3.ZERO
	p.act = "ready"; p.dashes = 2.0; p.dash_left = 0; p.dash_after = 0; p.sprinting = false; p.plunge_wait = 0; p.chain_time = 0; p.queued = 0
	p.blade_element = ""; p.parry_left = 0; p.parry_wait = 0; p.guarding = false; p.holding = false
	await ticks(3)

func swing(n := 40) -> void:
	p.press_attack(); p.holding = false
	await ticks(n)

func moves() -> void:
	await begin()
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
	var pace := func(): return Vector2(p.velocity.x, p.velocity.z).length()
	p.position.z = 9.0; p.wish = Vector2(0, 1); await ticks(25); var plain: float = pace.call()
	p.sprint(); await ticks(30); check(pace.call() > plain * 1.35 and p.sprinting, "sprinting is much faster than running")
	p.press_guard(); await ticks(3); check(not p.sprinting, "guarding ends a sprint"); p.guarding = false
	await fresh(); p.wish = Vector2(0, 1); p.sprint(); await ticks(5); p.wish = Vector2.ZERO; await ticks(20); check(not p.sprinting, "so does standing still")
	await fresh()
	var e = dummy("husk", Vector3(0, 0, -2.4)); await ticks(2)
	p.dash_after = 0.3; p.press_attack(); p.holding = false; check(p.move_name == "thrust", "a cut out of a dash thrusts")
	await ticks(50); await fresh()
	e = dummy("husk", Vector3(0, 0, -2.0)); e.hp = 999; await ticks(2)
	p.sprinting = true; p.sprint_time = 1.0
	p.press_attack(); p.holding = false; await ticks(22)
	check(p.move_name == "riser" and e.state == "air" and e.position.y > 0.2, "a cut out of a sprint throws enemies up")
	await ticks(120); check(e.state != "air" and e.position.y < 0.3, "and they land again")
	await fresh()
	e = dummy("husk", Vector3(1, 0, -1)); e.hp = 999; await ticks(2)
	p.position.y = 3.0; await ticks(8); p.sprint(); check(p.act == "plunge", "sprint in the air is a ground pound"); await ticks(20)
	check(e.hp < 999 and p.act == "ready", "which hurts what it lands near")
	p.position.y = 3.0; await ticks(8); p.sprint(); check(p.act != "plunge", "and then needs a rest"); await ticks(40)
	await fresh()
	for i in 6: e = dummy("husk", Vector3(sin(i) * 1.8, 0, cos(i) * 1.8)); e.hp = p.cut_power() * 1.6
	await ticks(2); p.position.y = 5.0; await ticks(8); p.sprint(); await ticks(25)
	check(game.enemies.size() == 6, "a ground pound does not clear a room by itself")
	await fresh()
	e = dummy("husk", Vector3(0, 0, -3.6)); e.hp = 999; await ticks(2)
	await swing(); check(e.hp < 999, "cuts step in to reach a close enemy")
	await fresh()  # wall kick against the arena's edge
	p.position = Vector3(2, 2.5, -15.3); p.air_time = 1.0; p.air_jumps = 0
	for i in 30:
		p.wish = Vector2(0, 1); await ticks(1)
		if p.is_on_wall_only(): break
	if p.is_on_wall_only():
		var out: Vector3 = p.get_wall_normal()  # the wall may be slanted, it depends on the room
		p.jump(); check(p.velocity.y > 6 and p.velocity.dot(out) > 3, "jumping off a wall kicks away from it")
	else: check(false, "bot reaches the wall")
	# Mashing jump in a corner must not get you up the walls, with or without extra jumps
	for extra in [0, 4]:
		await fresh(); p.stats.air_jump = extra
		p.position = Vector3(15.0, 0.05, -15.0)
		var top := 0.0
		for i in 600:
			p.wish = Vector2(sin(i * 0.11), 1.0).normalized(); p.rotation.y = -0.785 + sin(i * 0.05)
			if i % 4 == 0: p.jump()
			await ticks(1); top = maxf(top, p.position.y)
		check(top < (4.6 if extra == 0 else 6.9), "a corner is no staircase: %.1f m with %d extra jumps" % [top, extra])
		check(game.arena.room_at(p.position) != null, "and you stay in the room")
	p.stats.erase("air_jump")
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
	await elements()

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
	game.floor_number = 2; game.load_floor(); await ticks(3)
	var b: Dictionary = game.arena.braziers[0]
	var m: Dictionary = game.arena.room_at(b.at); m.state = "done"
	var side: Vector3 = (m.center - b.at) * Vector3(1, 0, 1)
	p.position = b.at + side.normalized() * 1.6 + Vector3.UP * 0.05; p.rotation.y = atan2(side.x, side.z); await ticks(2); await swing()
	check(p.blade_element == b.element and b.wait > 0, "cutting a brazier charges the blade")

func pages() -> void:
	## Every page builds, with nothing and with a lot to show.
	for full in [false, true]:
		if full:
			p.bag = []
			for i in p.BAG_SIZE: p.bag.append(D.make_item(12, 4.0))
			for id in D.RELICS: p.add_relic(id, 3)
			p.runes = ["twin", "fire"]
			for slot in D.SLOTS: p.equip(D.make_item(12, 4.0, slot.trim_suffix("2"), 4))
			p.powers[1] = {id = "meteor", level = 3, wait = 0.0, runes = ["giant"]}
			game.changes = ["ice", "blood", "giants"]
		for t in game.menus.RUN_TABS:
			game.menus.tab.sheet = t[0]; game.set_mode("sheet"); await ticks(3)
			check(game.menus.page != null and game.menus.page.get_child(0).get_child_count() > 6, "page " + t[0])
		for mode in ["forge", "boon"]:
			game.boon_offer = D.roll_relics(1.0); game.next_ladder = {danger = 1, hidden = false, scar = "", prize = "none", changes = ["ice"] if full else []}
			game.set_mode(mode); await ticks(3); check(game.menus.page.get_child(0).get_child_count() > 3, "page " + mode)
	var titles := []
	game.menus.tab.sheet = "wardrobe"; game.set_mode("sheet"); await ticks(2)
	for b in game.menus.page_items():
		if is_instance_valid(b) and b is Button and b.look == "button": titles.append(b.position)
	for at in titles:
		for b in game.menus.page_items(): if b is Button and b.look == "button" and b.position == at: b.pressed.emit(); break
		await ticks(1)
	check(game.save.look.hair != 0 and game.save.look.beard == 1 and game.save.look.helm != "", "the wardrobe changes your look")
	game.menus.tab.sheet = "bag"
	game.set_mode("play")
	p.set_view(true); await fresh(); var foe = tough(Vector3(0, 0, -2)); await ticks(2); await swing()
	check(p.third and p.doll.visible and (not is_instance_valid(foe) or foe.hp < 9999), "you can fight seen from behind"); p.set_view(false)
	var gold: int = p.gold
	game.scrap(0); check(p.bag.size() == p.BAG_SIZE - 1 and p.gold > gold, "scrapping pays")
	var item: Dictionary = p.bag[0]; p.equip_from_bag(0)
	check(item in p.gear.values() and p.bag.size() == p.BAG_SIZE - 1, "wearing swaps with the bag")
	p.bag.append(D.make_item(1, 0.0)); quiet_floor()
	game.add_pickup("item", D.make_item(2, 0.0, "helm"), Vector3.ZERO)
	var at: int = game.pickups.size(); game.use(game.pickups[-1], 0)
	check(game.pickups.size() == at and p.bag.size() == p.BAG_SIZE, "a full bag refuses loot")
	var asked: int = game.settings.ask_from
	for from in [0, 1, 2, 3, 4, 5]:   # whatever the question is set to, weak means the same as "no green arrow"
		game.settings.ask_from = from; p.bag = []
		for i in 24: p.bag.append(D.make_item(1 + i % 9, 0.0, "", 0, "", i % 5))
		for x in p.bag.slice(0, 4): x.rarity = 0
		var near: Dictionary = p.gear.weapon.duplicate(true); near.damage *= 1.01; near.rarity = 0; p.bag.append(near)
		var best: int = clampi(from - 1, 1, 3)
		var keep: Array = p.bag.filter(func(x): return x.rarity > best or D.item_worth(x) > D.item_worth(p.rival(x)) * D.BETTER)
		game.scrap_weak(); check(p.bag == keep and near not in p.bag, "salvaging the weak with the question set to %d leaves only what is better or finer" % from)
	game.settings.ask_from = asked
	bare(); game.changes = []; p.refresh()

# --- The great secrets and what the tower sends (v0.11.0) ---

func opened(floor_number: int) -> void:
	## A quiet room on this floor, with everything open that opens below it.
	await begin()
	game.floor_number = floor_number
	game.changes = []
	game.load_floor()
	quiet_floor()
	game.dread.tide = {}
	game.dread.face = -1
	p.relics = {}
	p.bag = []
	p.refresh()

func cast_count() -> int: return int(game.save.tally.get("casts", 0))

func deeds(list: Array) -> void:
	for d in list: game.deep.deed(d)

func secrets() -> void:
	const S := preload("res://scripts/secrets.gd")
	await begin()
	var deep = game.deep
	check(deep.state.open.is_empty() and not game.menus.tabs().any(func(t): return t[0] == "secrets"), "nothing gives the secrets away at first")
	for i in 5:  # the first on floor 3, the second on floor 5, then one every five floors
		game.floor_number = [3, 5, 10, 15, 20][i]
		deep.arrive()
		check(deep.state.open.size() == i, "secret %d waits for floor %d to be won" % [i + 1, game.floor_number])
		check(deep.floor_won(game.is_boss_floor()) == S.ORDER[i], "%s opens on floor %d" % [S.ORDER[i], game.floor_number])
	check(game.save.secrets.size() == 5 and game.menus.tabs().any(func(t): return t[0] == "secrets"), "the secrets page is there")
	# Forms
	await opened(4)
	deep = game.deep
	check(deep.has("forms") and not deep.has("stray") and deep.state.forms.size() == 1, "floor 4 has forms, and only forms")
	for id in S.ENDS:
		quiet_floor()
		p.hurt_safe = 0.0; p.dashes = 0.5; p.mana = 10.0; p.stamina = 10.0; p.wounds = 20.0; p.hp = p.max_hp - 40.0
		p.powers[1] = {id = "meteor", level = 1, wait = 9.0, runes = []}
		var foes := [tough(Vector3(0, 0, -2.5)), tough(Vector3(1.5, 0, -4))]
		await ticks(3)
		var before: float = foes[0].hp + foes[1].hp
		var far: float = foes[1].flat_gap(p)
		deep.state.forms = [{steps = ["dash", "cut", "jump"], end = id, uses = 0}]
		deep.form_wait = {}
		deeds(["dash", "cut", "jump"])
		match id:
			"veil": check(p.hurt_safe > 0.8, "veil hides you")
			"second_wind": check(p.dashes >= 1.4 and p.mana > 20.0 and p.stamina == 100.0, "second wind gives back")
			"recall": check(p.powers[1].wait < 5.0, "recall shortens a wait")
			"closure": check(p.wounds < 20.0 and p.hp > p.max_hp - 40.0, "closure closes wounds")
			"beckon": check(game.summons.any(func(s): return s.kind == "blade"), "beckon calls a blade")
			"winter": check(foes[0].state == "frozen", "winter freezes")
			"echo": check(deep.echo_cuts == 3, "afterimage waits for the next cuts")
			"undertow":
				check(foes[0].exposed_left > 3.0, "undertow exposes")
				await ticks(20)
				check(foes[1].flat_gap(p) < far - 0.5, "undertow pulls")
			_:
				await ticks(60)
				check(foes[0].hp + foes[1].hp < before, "%s hurts" % id)
		check(deep.state.forms[0].uses == 1 and deep.form_wait[0] > 3.0, "%s counts and rests" % id)
		for s in game.summons.duplicate(): game.lose_summon(s)
	deep.form_wait = {}
	deep.state.forms = [{steps = ["dash", "cut", "jump"], end = "veil", uses = 0}, {steps = ["jump", "power", "cut"], end = "veil", uses = 0}]
	deep.done = []
	deeds(["dash", "cut", "jump", "power", "cut"])
	check(deep.state.forms[1].uses == 1, "the end of one form begins the next")
	deep.form_wait = {}; deep.done = []
	deeds(["dash", "cut"]); deep.last_deed -= 3.0; deeds(["jump"])
	check(deep.state.forms[0].uses == 1, "too slow is no form")
	check(S.steps_worth(["cut", "cut", "cut"]) < S.steps_worth(["cut", "cut", "dash"]) and S.steps_worth(["cut", "jump", "dash"]) < S.steps_worth(["parry", "jump", "dash"]), "harder forms are stronger")
	check(S.strength({steps = ["cut", "dash", "jump"], uses = 200}) > S.strength({steps = ["cut", "dash", "jump"], uses = 0}) * 1.4, "practice pays")
	# By hand: a real cut, dash and jump
	quiet_floor()
	tough(Vector3(0, 0, -2))
	deep.state.forms = [{steps = ["cut", "dash", "jump"], end = "veil", uses = 0}]; deep.form_wait = {}; deep.done = []
	await ticks(3)
	p.dashes = 2.0
	p.press_attack(); p.holding = false
	await ticks(22)
	p.dash(); await ticks(14)
	p.jump(); await ticks(4)
	check(deep.state.forms[0].uses == 1, "a form done with real moves (%s)" % [deep.done])
	# The stray
	await opened(6)
	deep = game.deep
	await ticks(60)
	check(is_instance_valid(deep.beast) and deep.beast in game.summons, "the stray comes")
	for want in [["weapon", "fang"], ["helm", "hide"], ["ring", "spark"]]:
		p.bag = [D.make_item(5, 0.0, want[0], 0, "", 2)]
		var was: int = deep.state.stray[want[1]]
		deep.feed(0)
		check(deep.state.stray[want[1]] == was + 3 and p.bag.is_empty(), "%s feeds its %s" % [want[0], want[1]])
	check(deep.state.stray.traits.size() == 1, "it grows")
	for i in 40: p.bag = [D.make_item(5, 0.0, "weapon", 0, "", 2)]; deep.feed(0)
	check(deep.state.stray.traits.size() == 4 and deep.state.stray.traits.slice(0, 3).filter(func(t): return S.TRAITS[t][2] == "fang").size() >= 2, "fed with blades it learns to bite (%s)" % [deep.state.stray.traits])
	deep.state.stray.traits = S.TRAITS.keys().slice(0, 9)
	deep.beast.dress()
	var foe = tough(Vector3(0, 0, -7))
	p.imbue("frost")
	var hp: float = foe.hp
	await ticks(200)
	check(foe.hp < hp, "it fights")
	check(foe.target() == deep.beast or foe.position.distance_to(deep.beast.position) > foe.position.distance_to(p.position) + 5.0, "a loyal stray is hit instead of you")
	p.relics = {whetstone = 1}; p.refresh()
	for x in game.enemies.duplicate(): game.kill_enemy(x, "none")
	deep.beast.hp = deep.beast.full
	var damage: float = p.s("damage")
	deep.swallow("whetstone")
	check(not p.relics.has("whetstone") and p.s("damage") > damage + 0.09, "a relic in its belly counts twice")
	deep.beast.hp = -1.0
	await ticks(3)
	check(p.s("damage") < damage - 0.09 and deep.beast_wait > 30.0, "and not at all while it is down")
	deep.beast_wait = 0.0
	await ticks(3)
	check(is_instance_valid(deep.beast) and p.s("damage") > damage + 0.09, "until it is back")
	deep.give_back(0)
	check(p.relics.has("whetstone"), "it gives a relic back")
	# The loom
	await opened(11)
	deep = game.deep
	check(deep.state.threads.size() == 1 and not deep.has("domain"), "one thread on floor 11")
	p.powers[0] = {id = "firebolt", level = 1, wait = 0.0, runes = []}
	for t in deep.state.threads: t.slot = -1
	p.refresh()
	var mana: float = p.max_mana
	for id in S.DEEDS:
		quiet_floor()
		tough(Vector3(0, 0, -5))
		deep.state.threads[0] = {deed = id, slot = 0}
		deep.thread_wait = {}
		p.refresh()
		p.mana = p.max_mana
		var casts: int = cast_count()
		match id:
			"parry": p.parry(null)
			"dodge": p.dashes = 2.0; p.dash(); p.take_hit(5.0, Vector3(0, 0, -2), true)
			"hurt": p.hurt_safe = 0.0; p.dash_left = 0.0; p.take_hit(1.0, Vector3(0, 0, -2), false)
			"brink": p.hurt_safe = 0.0; p.dash_left = 0.0; p.hp = p.max_hp * 0.34; p.take_hit(p.max_hp * 0.06, Vector3(0, 0, -2), false)
			"pound": p.land_plunge()
			"kills": for i in 5: game.kill_enemy(dummy("husk", Vector3(i, 0, 5)), "blade")
			"form":
				deep.state.forms[0] = {steps = ["dash", "jump", "cut"], end = "veil", uses = 0}; deep.form_wait = {}; deep.done = []
				deeds(["dash", "jump", "cut"])
			_: deep.event(id)
		check(cast_count() == casts + 1 and p.powers[0].wait <= 0.0, "a thread casts when: %s" % id)
		deep.event(id)
		check(cast_count() == casts + 1, "and then rests (%s)" % id)
	check(is_equal_approx(p.max_mana, mana - S.THREAD_COST), "a thread costs mana")
	# The domain
	await opened(16)
	deep = game.deep
	for r in S.RULES: for c in S.PRICES:
		if r == "mirrors" and c == "mute": continue
		quiet_floor()
		for i in 2: tough(Vector3(i * 2 - 1, 0, -2.2))
		await ticks(2)
		p.gold = 100; p.act = "ready"; p.hurt_safe = 0.0; p.dash_left = 0.0; p.dashes = 2.0
		p.powers[0] = {id = "firebolt", level = 1, wait = 0.0, runes = []}
		deep.state.rule = r; deep.state.price = c; deep.state.charge = 100.0
		check(deep.open_domain() and deep.place.rule == r and deep.state.charge == 0.0, "the domain opens (%s, %s)" % [r, c])
		if c == "mute": check(not p.cast(0), "silence")
		if c == "rooted": p.dash(); check(p.dash_left <= 0.0, "no dashes")
		if c == "open_guard": p.press_guard(); check(p.parry_left <= 0.0, "no parries")
		if r == "still": check(deep.pace(game.enemies[0]) == 0.5, "still water slows")
		if r == "mirrors":
			var bolts: int = game.shots.size()
			p.cast(0); await ticks(25)
			check(game.delayed.size() + game.shots.size() >= bolts, "mirrors cast")
		var gold: int = p.gold
		p.hp = p.max_hp * 0.6; p.wounds = p.max_hp * 0.3
		p.press_attack(); p.holding = false
		await ticks(30)
		if c == "coin": check(p.gold < gold, "cuts cost gold")
		if r == "open_vein" and c != "toll": check(p.wounds < p.max_hp * 0.3, "cuts close wounds")
		if r == "verdict":
			var e = game.enemies[0]
			e.hp = e.max_hp * 0.21
			game.hurt_enemy(e, e.max_hp * 0.03, "blade", 0.0)
			check(e.dead, "a verdict")
		p.position = Vector3(40, 0, 0)
		deep.tick(0.01)
		check(deep.place.is_empty(), "it closes when you step out")
	check(not deep.open_domain(), "and must fill again")
	# Broken laws
	await opened(21)
	deep = game.deep
	check(deep.has("laws") and (deep.state.broken.size() == 1 or deep.state.choices.size() == 3), "a law to break")
	for id in S.LAWS:
		quiet_floor()
		deep.state.broken = []
		deep.state.choices = [id]
		p.gear = {weapon = D.make_item(5, 0.0, "weapon", 0, "longsword", 1)}
		p.relics = {whetstone = 3, feather = 1}
		p.powers[0] = {id = "firebolt", level = 1, wait = 0.0, runes = []}
		p.refresh()
		p.hp = p.max_hp; p.mana = p.max_mana; p.wounds = 0.0
		var had: float = p.s("damage")
		var move: float = p.s("move")
		deep.break_law(id)
		check(deep.broke(id) and deep.state.choices.is_empty(), "%s is broken" % id)
		match id:
			"one_many": check(p.s("damage") > had + 0.2 and p.s("move") < move, "one counts as many, singles do not count")
			"no_end":
				var a = tough(Vector3(0, 0, -2)); var b = tough(Vector3(6, 0, 6))
				await ticks(2)
				p.press_attack(); p.holding = false
				await ticks(35)
				check(a.hp < a.max_hp and b.hp < b.max_hp, "a cut hits everyone")
			"unfinished":
				var cost: float = p.power_cost(p.powers[0]); p.mana = 99.0
				p.cast(0); await ticks(20)
				check(p.powers[0].wait <= 0.0 and p.power_cost(p.powers[0]) > cost * 1.5, "no wait, but dearer (%s, %.1f to %.1f)" % [p.powers[0], cost, p.power_cost(p.powers[0])])
			"every_color":
				p.equip(D.make_item(5, 0.0, "helm", 0, "", 3))
				check(p.set_count.is_empty() or p.set_count.values()[0] >= 3, "a set counts two more")
			"the_dead":
				for s in game.summons.duplicate(): if s.kind != "stray": game.lose_summon(s)
				for i in 14: game.kill_enemy(dummy("husk", Vector3(i % 4, 0, 4)), "blade")
				check(game.summons.any(func(s): return s.kind == "wolf"), "the dead rise")
			"wages":
				var might: float = p.might()
				p.wounds = p.max_hp * 0.5
				check(p.might() > might + 0.4, "wounds are strength")
			"quick":
				var e = game.spawn_enemy("husk", Vector3(0, 0, -5))
				await ticks(60)
				p.dashes = 2.0; p.dash()
				await ticks(2)
				var at: Vector3 = e.position
				await ticks(12)
				check(e.position.distance_to(at) < 0.05, "time stands still while you dash")
			"late":
				p.hurt_safe = 0.0
				p.take_hit(p.max_hp * 0.3, Vector3(0, 0, -2), false)
				check(p.hp > p.max_hp * 0.95 and deep.owed > 0.0, "pain comes later")
				await ticks(240)
				check(p.hp < p.max_hp * 0.9, "but it comes")
	# Saved with the climb
	game.keep_run(77)
	game.save.write()
	var kept: Dictionary = game.save.run.duplicate(true)
	var again = Save.new(game.save.slot)
	check(again.secrets.size() == 5 and again.run.secret_state.broken == kept.secret_state.broken, "secrets are saved")
	game.secret_state = S.fresh()
	game.resume_run()
	p = game.player
	p.bot = true
	check(game.deep.has("laws") and game.deep.state.threads.size() == 3 and game.deep.state.forms.size() == 4, "and come back")
	for id in S.ORDER:  # every page opens
		game.menus.secret = id
		game.menus.tab.sheet = "secrets"
		game.set_mode("sheet")
		check(game.menus.page_items().size() > 5, "the page of %s" % id)
	game.set_mode("play")

func roof() -> void:
	## The top of the tower, the way out, the way on, and what stays with the save.
	var Pace = game.Pace; var Feats = preload("res://scripts/feats.gd")
	await begin()
	check(D.RELICS.size() < 80 and D.MERGED.values().all(func(x): return D.RELICS.has(x)) and not D.MERGED.keys().any(func(x): return D.RELICS.has(x)), "merged relics lead to one that exists")
	var old := {kit = {relics = {spoon = 2, bread = 1, whetstone = 3}}, threat_state = {nest = {bell = 2}}}
	Save.modern(old)
	check(old.kit.relics == {pear = 3, whetstone = 3} and old.threat_state.nest == {icicle = 2}, "an old climb keeps its relics: %s" % [old])
	# The character page tells the truth
	p.relics = {whetstone = 3, drum = 1, fang = 2}; p.gear = {weapon = p.gear.weapon, helm = D.make_item(5, 1.0, "helm", 3)}; p.refresh()
	for k in ["damage", "speed", "armor", "health", "crit"]:
		var sum := 0.0
		for x in p.sources(): sum += x[2].get(k, 0.0)
		check(is_equal_approx(sum, p.s(k)), "the sources of %s add up" % k)
	# Bosses brace, and do not stay down
	quiet_floor(); game.floor_number = 20
	var b = game.spawn_enemy("keeper", Vector3(0, 0, -4)); game.boss = b
	for n in 40: game.hurt_enemy(b, b.max_hp, "echo", 0.0)
	check(not b.dead and b.hp > b.max_hp * 0.3, "no blow ends a boss at once: %.2f left" % (b.hp / b.max_hp))
	b.state = "chase"; b.lose_poise(999.0); check(b.state == "stagger", "a boss can be knocked down")
	b.state = "chase"; b.poise = 1.0; b.lose_poise(5.0); check(b.state == "chase", "but not again at once")
	b.lose_poise(5.0, true); check(b.state == "stagger", "except with a parry")
	# The roof
	game.floor_number = Pace.TOP; game.load_floor(); await ticks(5)
	check(game.arena.rooms.size() == 4 and game.arena.is_roof, "the roof is a place of its own")
	p.position = game.arena.exit_room().center + Vector3(0, 0.1, 8); await ticks(90)
	check(game.boss != null and game.boss.kind == "wright", "the Ladderwright waits there")
	for n in 2:
		for i in 400:
			p.hurt_safe = 9.0; game.boss.braced = 0.0; game.boss.warded = 0.0
			game.hurt_enemy(game.boss, game.boss.max_hp * 0.1, "blade", 0.0); await physics_frame
			if game.boss.phase > n: break
		check(game.boss.phase == n + 1 and game.enemies.size() > 1, "it changes its mind, %d" % (n + 1))
	game.boss.attack = "topple"; game.boss.windup = 0.5; game.boss.raise_rails(p); check(game.boss.rails.size() == 5, "five ladders in the end")
	game.boss.position = game.arena.exit_room().center; p.position = game.boss.position + Vector3(0, 0, 9); game.boss.raise_rails(p)
	for e in game.enemies: if e != game.boss: e.state = "rest"; e.timer = 99.0
	p.hurt_safe = 0.0; p.dash_left = 0.0; p.relics = {}; p.refresh(); p.hp = p.max_hp
	game.boss.damage = 10.0; game.boss.state = "rest"; game.boss.timer = 99.0; game.boss.fall_rails(); await ticks(25)
	check(p.hp < p.max_hp, "a falling ladder hurts")
	game.kill_enemy(game.boss, "blade"); await ticks(500)
	check(game.enemies.is_empty() and game.save.wins == 1 and game.mode == "play", "winning ends the fight: %s wins %d %s hp %d room %s" % [game.enemies.map(func(e): return [e.kind, e.state, e.dead]), game.save.wins, game.mode, p.hp, game.room != null])
	var ids: Array = game.pickups.map(func(x): return x.id)
	check("home" in ids and "suffering" in ids and not game.pickups.any(func(x): return x.kind == "ladder"), "two ways to go, and no ladder")
	# The Endless Suffering
	p.relics = {whetstone = 2}; p.runes = ["twin"]; p.gold = 77; p.powers[1] = {id = "gale", level = 3, wait = 0.0, runes = []}
	p.equip(D.make_item(20, 1.0, "helm", 3)); p.refresh()
	game.use(game.pickups.filter(func(x): return x.id == "suffering")[0], 0)
	check(game.mode == "event", "it asks first")
	game.menus.choose(game.menus.event_list[1]); await ticks(40)
	check(game.endless and game.playing() and game.floor_number == 1, "through the portal")
	check(p.relics.is_empty() and p.runes.is_empty() and p.gold == 0 and p.powers[1] == null and not p.gear.has("helm") and p.hp == p.max_hp, "everything you carried is gone")
	check(game.known() == Pace.TOP + 1 and game.secret_state.open.size() == 5, "but nothing you learned")
	var soft: float = game.spawn_enemy("husk", Vector3(0, 0, -4)).max_hp; game.endless = false
	check(game.spawn_enemy("husk", Vector3(2, 0, -4)).max_hp < soft * 0.7, "everybody is stronger there"); game.endless = true
	game.floor_number = Pace.TOP; game.changes = []; game.load_floor(); check(not game.arena.is_roof, "and there is no roof")
	game.floor_number = 5; game.changes = []; game.load_floor(); game.resume_run(); p = game.player; p.bot = true; await ticks(5)
	check(game.endless and game.floor_number == 5, "it is there again after a break")
	p.phoenix_left = 0; p.stats.erase("r_halo"); game.die()
	check(game.mode == "dead" and game.save.scores[0].floor == Pace.TOP + 5, "falling there counts from the roof on")
	# Feats
	var fresh = Save.new(3); fresh.feats = []; fresh.tally = {}
	check(Feats.locked(fresh).size() >= 15, "a new save has things to earn: %d" % Feats.locked(fresh).size())
	D.locked = Feats.locked(fresh); D.depth = 30
	for i in 300:
		for id in D.roll_relics(5.0): if D.locked.has(id): check(false, "%s is locked" % id)
	for id in Feats.LIST:
		var f: Dictionary = Feats.LIST[id]; fresh.feats.erase(id); fresh.tally = {f.count: f.need - 1}
		check(id not in Feats.check(fresh), "%s waits" % id)
		fresh.tally[f.count] = f.need
		Feats.check(fresh); check(id in fresh.feats and not Feats.locked(fresh).has(f.gives[1]), "%s is earned" % id)
	D.locked = Feats.locked(game.save)
	game.go_to_hub()

func threats() -> void:
	const T := preload("res://scripts/threats.gd")
	for id in T.LIST:
		await begin()
		check(not game.dread.meets(id), "%s is not there yet" % id)
	# The Magpie
	await opened(8)
	var dread = game.dread
	check("magpie" in dread.state.told, "the Magpie comes on floor 8")
	p.relics = {whetstone = 4, feather = 1}; p.refresh()
	var e = game.spawn_enemy("magpie", Vector3(0, 0, -5))
	p.hurt_safe = 0.0
	p.take_hit(1.0, e.position, true, e)
	check(p.relics.whetstone == 1 and dread.state.nest == {whetstone = 3} and e.flees, "it steals what you have most of, and runs")
	e.state = "chase"; e.leaving = 0.01
	await ticks(3)
	check(game.enemies.is_empty() and dread.state.nest == {whetstone = 3}, "it gets away with it")
	game.floor_number = 9
	game.load_floor()
	check(dread.bird or game.is_boss_floor(), "and is back on the next floor")
	game.arena.rooms.filter(func(r): return r.kind == "exit").map(func(r): game.enter_room(r))
	check(game.room.waves[0].has("magpie"), "in the fight for the way up at the latest")
	quiet_floor()
	e = game.spawn_enemy("magpie", Vector3(0, 0, -5))
	game.kill_enemy(e, "blade")
	check(p.relics.whetstone == 4 and dread.state.nest.is_empty(), "its death gives everything back")
	# Rust
	await opened(13)
	dread = game.dread
	p.gear = {weapon = D.make_item(5, 0.0, "weapon", 0, "longsword", 1), helm = D.make_item(5, 0.0, "helm", 0, "", 2)}
	p.refresh()
	var mite = game.spawn_enemy("mite", Vector3(0, 0, -3))
	var sharp: float = p.weapon_damage()
	for i in 12: p.hurt_safe = 0.0; p.hp = p.max_hp; p.take_hit(0.5, mite.position, true, mite)
	check(not p.gear.has("helm") and p.gear.has("weapon") and p.gear.weapon.rust == 3, "rust eats armor, never the weapon in your hand")
	check(p.weapon_damage() < sharp * 0.6, "a rusty blade cuts badly")
	p.gold = 9999
	game.anvil = null
	dread.clean(p.gear.weapon); p.refresh()
	check(is_equal_approx(p.weapon_damage(), sharp), "clean, it is as good as new")
	p.gear.weapon.rust = 2; dread.boss_down()
	check(not p.gear.weapon.has("rust"), "a fallen boss takes the rust along")
	# The dark
	await begin()
	game.floor_number = 16
	game.load_floor()
	dread = game.dread
	check(not dread.tide.is_empty(), "the dark climbs floor 16")
	p.hurt_safe = 9999.0
	var exit: Dictionary = game.arena.rooms.filter(func(r): return r.kind == "exit")[0]
	check(exit.id not in dread.tide.order, "the way up stays")
	var health: float = p.max_hp
	var here = game.arena.room_at(p.position)
	dread.tide.order.erase(here.id); dread.tide.order.push_front(here.id)
	game.add_pickup("relic", "whetstone", p.position + Vector3(1, 0, 0))
	dread.tide.time = 0.01
	await ticks(150)
	check(dread.eaten(here) and p.max_hp < health * 0.99, "standing in the dark hollows you out")
	check(not game.pickups.any(func(x): return x.kind == "relic" and game.arena.room_at(x.position) == here), "it takes what lies there")
	var hollow: float = dread.state.hollow
	for i in 60: dread.swallow_next()
	check(dread.tide.order.is_empty() and not dread.eaten(exit), "everything goes but the way up")
	dread.boss_down()
	check(dread.state.hollow < hollow, "a boss closes the hollow")
	# Your double
	await opened(21)
	dread = game.dread
	p.powers = [{id = "firebolt", level = 2, wait = 0.0, runes = ["giant"]}, {id = "mend", level = 1, wait = 0.0, runes = []}, null, null]
	e = game.spawn_enemy("you", Vector3(0, 0, -4))
	e.leaving = 40.0
	await ticks(60)
	for i in 2: p.hurt_safe = 0.0; p.dash_left = 0.0; p.hp = p.max_hp; p.take_hit(1.0, e.position, false, e)
	check(p.powers == [null, null, null, null] and dread.state.taken.size() == 2 and e.info.attacks.size() == 5, "it takes your powers and uses them")
	check(D.ENEMIES.you.attacks.size() == 3, "the next one starts anew")
	game.kill_enemy(e, "blade")
	check(p.powers[0].id == "firebolt" and p.powers[0].runes == ["giant"] and p.powers[1].id == "mend", "you get them back as they were")
	e = game.spawn_enemy("you", Vector3(0, 0, -4))
	p.hurt_safe = 0.0; p.take_hit(1.0, e.position, false, e)
	e.leaving = 0.01
	await ticks(3)
	check(game.enemies.is_empty() and dread.state.taken.size() == 1, "it leaves with one")
	game.floor_number = 22
	game.load_floor()
	check(dread.face >= 0, "and is back on the next floor")
	# What the tower learns
	await opened(26)
	dread = game.dread
	var weak := []
	for i in 4:
		dread.state.dealt = {blade = 900.0, power = 100.0}
		dread.study()
		weak.append(dread.resists("blade"))
	check(weak == [0.7, 0.55, 0.45, 0.45] and dread.resists("power") == 1.0, "it learns your cuts, up to a point %s" % [weak])
	dread.state.dealt = {blade = 100.0, power = 900.0}
	dread.study()
	check(dread.resists("blade") == 1.0 and dread.resists("tick") == 0.7, "it forgets when you change")
	dread.state.dealt = {blade = 100.0, power = 100.0, summon = 100.0}
	dread.study()
	check(dread.state.learned.is_empty(), "it cannot learn somebody who does everything")
	check(dread.notes() is Array, "notes")

func holds() -> void:
	## Capes stay behind you, and no hand or forearm goes through the body, whatever you do.
	await begin()
	p.third = true
	var bad := {}
	for w in D.WEAPONS:
		p.gear = {weapon = D.make_item(3, 0.0, "weapon", 0, w, 1), cape = D.make_item(3, 0.0, "cape", 0, "", 1)}
		p.refresh(); p.redress()
		quiet_floor()
		await ticks(3)
		for move in ["rest", "guard", "cut", "walk"]:
			p.guarding = move == "guard"
			p.wish = Vector2(0, 1) if move == "walk" else Vector2.ZERO
			if move == "guard": p.press_guard()
			if move == "cut": p.press_attack(); p.holding = false
			for i in 24:
				await physics_frame
				p.doll.pose(1.0 / 60.0, p)
				if p.doll.cape != null and p.doll.cape.rotation.x > -0.05: bad["%s cape while %s" % [w, move]] = true
				var into: Transform3D = p.doll.torso.global_transform.affine_inverse()
				for hand in p.doll.fists:
					if hand == null: continue
					var at: Vector3 = into * hand.global_position
					# the chest as an oval post
					if at.y > 0.05 and at.y < 0.5 and pow(at.x / 0.13, 2) + pow(at.z / 0.085, 2) < 1.0: bad["%s hand while %s at %s" % [w, move, at.snapped(Vector3.ONE * 0.01)]] = true
			p.guarding = false
			p.wish = Vector2.ZERO
			await ticks(10)
	check(bad.is_empty(), "nothing goes through you: %s" % [bad.keys().slice(0, 12)])
	# The ladder, rung by rung
	quiet_floor()
	game.watch_climb = true
	var was: int = game.floor_number
	game.next_ladder = {danger = 1, hidden = false, scar = "", changes = [], prize = "none"}
	var l = game.add_pickup("ladder", game.next_ladder, Vector3(0, 0, -2))
	game.ladder_used = l
	game.go_up()
	check(not p.ladder.is_empty() and game.floor_number == was, "you take hold of the ladder")
	for i in 400:
		await physics_frame
		if game.floor_number > was: break
	check(game.floor_number == was + 1 and p.ladder.is_empty(), "and climb to the next floor")
