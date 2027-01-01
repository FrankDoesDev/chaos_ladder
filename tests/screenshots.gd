extends SceneTree
## Opens a window briefly and saves pictures of each part of the game.
## godot --path . --script res://tests/screenshots.gd -- <output folder> <world|menus|items|wilds|foes|hands|hero>

const Save := preload("res://scripts/save.gd")
const D := preload("res://scripts/data.gd")
var game
var p
var what := ""

func _initialize() -> void:
	create_timer(50.0, true, false, true).timeout.connect(quit.bind(1))  # never hang
	run()

func wait(s: float) -> void:
	await create_timer(s, true, false, true).timeout

func snap(label: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].path_join(label + ".png"))

func run() -> void:
	what = OS.get_cmdline_user_args()[1]
	Save.path = "user://test_shots_%s.json" % what
	for f in Save.files(): DirAccess.remove_absolute(f)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	seed(11)
	game.save.runs = 5
	await call(what)
	for f in Save.files(): DirAccess.remove_absolute(f)
	quit()

func begin() -> void:
	game.start_run()
	p = game.player
	p.bot = true

func look_from(at: Vector3, to: Vector3) -> void:
	p.position = at
	p.velocity = Vector3.ZERO
	var gap: Vector3 = to - p.eye()
	p.rotation.y = atan2(-gap.x, -gap.z)
	p.head.rotation.x = clampf(atan2(gap.y, Vector2(gap.x, gap.z).length()), -1.2, 1.2)

func world() -> void:
	await wait(0.8)
	await snap("w0_title")
	game.open_file(1); await wait(1.4); await snap("w0_foot")
	begin()
	await wait(0.6)
	await snap("w1_start")
	for i in D.REGIONS.size():
		game.region = i - 1
		seed(20 + i)
		game.floor_number = 3 + i
		var before: Array = D.REGIONS
		game.changes = []
		game.new_world(false)
		while game.region != i: game.new_world(false)
		game.stock_rooms()
		var liked := game.arena.rooms.filter(func(x): return x.kind == ["exit", "treasure", "shop", "fight", "shrine", "forge", "fight", "exit"][i]) as Array
		var r: Dictionary = liked[0] if liked else game.arena.exit_room()  # not every floor has every room
		r.state = "done"
		game.hud.title_life = 0.0
		var corner: Vector3 = Vector3(r.box.position.x + 1.6, 0, r.box.position.y + r.box.size.y - 1.6) * 4.0
		if r.shape in ["cross", "bridge", "eight"]: corner = r.center + Vector3(0, 0, r.box.size.y * 1.65)
		corner.y = r.y + 0.1
		look_from(corner, r.center + Vector3(0, 1.6, 0))
		if r.kind in ["fight", "exit"]:
			var kinds := [["husk", "hexer", "brute"], [], [], ["bulwark", "skitter", "wisp"], [], [], ["oracle", "mimic", "hexer"], ["husk", "brute", "oracle"]][i] as Array
			for k in kinds.size():
				var e = game.spawn_enemy(kinds[k], r.center + Vector3((k - 1) * 2.4, 0.1, 1.5))
				e.state = "rest"; e.timer = 99.0
		p.hurt_safe = 99.0
		await wait(0.7)
		await snap("w2_%d_%s" % [i, D.REGIONS[i].name.replace(" ", "_")])
	# above
	p.visible = false
	var cam := Camera3D.new()
	game.world.add_child(cam)
	cam.position = game.arena.rooms[0].center + Vector3(20, 75, 40)
	cam.look_at(game.arena.rooms[0].center + Vector3(0, 0, -25))
	cam.current = true
	game.hud.visible = false
	await wait(0.3)
	await snap("w3_above")

func dress_up() -> void:
	for s in D.SLOTS: p.equip(D.make_item(8, 3.0, s.trim_suffix("2"), 2))
	for s in D.SETS: game.save.found_style(s)
	for i in 14: p.bag.append(D.make_item(9, 2.0))
	for i in 24: game.take_relic(D.roll_relic(1.5))
	game.hud.toasts = [game.hud.toasts[-1]]
	p.runes = ["twin", "fire", "giant", "twin"]
	p.powers = [{id = "blade_wave", level = 2, wait = 0.0, runes = ["twin", "fire"]}, {id = "meteor", level = 1, wait = 0.0, runes = ["echo"]}, {id = "sword_rain", level = 1, wait = 3.0, runes = []}, null]
	p.book = ["gale", "mend", "void_orb", "frost_nova", "time_stop"].map(func(id): return {id = id, level = 1 + id.length() % 3, wait = 0.0, runes = []})
	for x in ["power:gale", "rune:fire", "style:frost"]: game.save.mark(x)
	p.bag[2].fresh = true
	p.gold = 900

func menus() -> void:
	begin()
	dress_up()
	await wait(1.6)
	await snap("m0_play")
	for t in game.menus.RUN_TABS:
		if t[0] == "map":
			for r in game.arena.rooms.slice(0, 5): r.seen = true
		game.menus.tab.sheet = t[0]; game.set_mode("sheet"); await wait(1.0)
		if t[0] in ["bag", "relics"]:
			var list: Array = game.menus.page_items().filter(func(b): return b is Button and b.look == "slot")
			list[11 if t[0] == "bag" else 7].grab_focus()
			await wait(0.3)
		await snap("m1_" + t[0])
	game.set_mode("forge"); await wait(0.7); await snap("m2_forge")
	game.next_ladder = {danger = 1, hidden = false, scar = "", prize = "relic", changes = ["giants", "ice"]}
	game.boon_offer = D.roll_relics(2.0); game.set_mode("boon"); await wait(0.7); await snap("m3_ascend")
	game.set_mode("play")
	p.set_view(true)
	p.head.rotation.x = -0.12
	game.hud.toasts = []
	await wait(0.4); await snap("m4_behind")
	p.rotation.y += 0.0
	p.press_attack(); p.holding = false; await wait(0.17); await snap("m5_behind_cut")
	p.set_view(false)
	p.phoenix_left = 0; p.stats.r_halo = 0; p.hurt_safe = 0; p.take_hit(99999, Vector3.ZERO, false)
	await wait(1.0); await snap("m6_dead")
	game.go_to_hub(); await wait(0.6); await snap("m7_hub")

func wilds() -> void:
	## Ladders, events, special rooms, records.
	for i in 7: game.save.enter_score({score = 21400 - i * 2650, floor = 14 - i, kills = 340 - i * 31, time = 2400 - i * 200, weapon = "Moonlit Katana of Thorns", omen = game.Wild.OMENS.keys()[i * 2]})
	begin(); p.hurt_safe = 9999.0; p.bot = true
	game.omen = "o_giants"; game.scars = ["limp", "marked"]; game.nerve = 2.75; game.score = 12840.0; p.refresh()
	game.floor_number = 7; game.changes = ["ice", "thin"]; game.load_floor(); await wait(0.6)
	p.position = game.arena.exit_room().center + Vector3(0, 0.1, 1.0); await wait(0.4)
	for e in game.enemies.duplicate(): game.kill_enemy(e, "none")
	if game.room != null: game.room.waves = []; await wait(0.2)
	for e in game.enemies.duplicate(): game.kill_enemy(e, "none")
	await wait(0.6)
	for x in game.pickups.filter(func(x): return x.kind == "ladder"): x.free()
	game.pickups = game.pickups.filter(func(x): return is_instance_valid(x))
	var ways := ["plain", "toll", "guarded", "mad"].map(func(k): return game.roll_way(k))
	for i in 4: game.add_pickup("ladder", ways[i], game.arena.ladder_spot(i, 4))
	game.hud.title_life = 0.0
	look_from(game.arena.exit_room().center + Vector3(0, 0.1, -1.0), game.arena.ladder_spot(1, 3) + Vector3(2, 2, 0)); await wait(0.5); await snap("x0_ladders")
	for i in 4: look_from(game.arena.ladder_spot(i, 4) + Vector3(0, 0.1, 2.2), game.arena.ladder_spot(i, 4) + Vector3(0, 1.6, 0)); await wait(0.35); await snap("x1_ladder_%d" % i)
	game.enemies = []; game.room = null
	for id in game.Events.LIST:
		game.new_world(false, true); game.arena.blocks = []; game.enemies = []; game.pickups = []
		p.position = Vector3(0, 0.05, 0); p.gold = 500
		var e = game.add_pickup("event", id, Vector3(0, 0, -4)); look_from(Vector3(0.6, 0.05, 0), Vector3(0, 1.2, -4)); await wait(0.4); await snap("x2_" + id)
		if id in ["well", "nest", "wheel", "stranger"]: game.use(e, 0); await wait(0.4); await snap("x3_" + id); game.menus.leave_event(false)
	for r in game.arena.rooms: r.seen = true
	game.floor_number = 8; game.load_floor(); await wait(0.5)
	for r in game.arena.rooms: r.seen = true
	game.menus.tab.sheet = "map"; game.set_mode("sheet"); await wait(0.5); await snap("x4_map"); game.set_mode("play")
	p.phoenix_left = 0; p.stats.r_halo = 0; p.hurt_safe = 0; p.take_hit(99999, Vector3.ZERO, false)
	await wait(1.0); await snap("x5_dead")
	game.go_to_hub(); game.menus.tab.hub = "records"; game.menus.show_page("hub", true); await wait(0.5); await snap("x6_records")

func curve() -> void:
	## v0.12.0: the character page, feats, the roof and the bigger rooms.
	begin(); p.hurt_safe = 9999.0; p.bot = true
	game.floor_number = 12; p.gold = 640; game.omen = "o_giants"; game.scars = ["limp"]; game.changes = ["ice", "brutal"]; game.danger = 1
	for id in D.RELICS.keys().slice(3, 32): p.relics[id] = 1 + randi() % 3
	for slot in D.SLOTS: p.equip(D.make_item(12, 3.0, slot.trim_suffix("2"), 3))
	game.gifts_of_run = {health_pct = 0.1}; p.refresh(); p.hp = p.max_hp * 0.7; p.wounds = 12.0
	game.menus.tab.sheet = "you"
	for part in ["stats", "effects", "now"]:
		game.menus.part = part; game.set_mode("sheet"); game.menus.show_page("sheet", true); await wait(0.6)
		var rows: Array = game.menus.page_items().filter(func(b): return b is Button and b.look == "line")
		if rows: game.hud.pad = true; rows[mini(14, rows.size() - 1)].grab_focus()
		await wait(0.5); await snap("y_" + part)
	game.menus.tab.sheet = "relics"; game.menus.show_page("sheet", true); await wait(0.6); await snap("y_relics")
	game.set_mode("play"); game.save.tally = {kills = 300, parries = 60}; game.save.feats = ["start", "steel"]; game.new_feats = ["steel"]
	p.phoenix_left = 0; p.stats.r_halo = 0; game.die(); await wait(1.2); await snap("y_dead")
	game.go_to_hub(); game.menus.tab.hub = "feats"; game.menus.show_page("hub", true); await wait(0.6); await snap("y_feats")
	game.menus.tab.hub = "climb"; game.menus.show_page("hub", true); await wait(0.6); await snap("y_camp")
	Save.new(3).write(); Save.new(2).write(); game.leave_file(); game.set_mode("files"); await wait(0.8); await snap("y_files")

func roof() -> void:
	begin(); p.hurt_safe = 9999.0; p.bot = true
	game.floor_number = 30; game.load_floor(); await wait(0.4); game.hud.title_life = 0.0
	look_from(game.arena.start_spot() + Vector3(0, 0.1, 1), game.arena.exit_room().center + Vector3(0, 4, 0)); await wait(0.5); await snap("z0_arrive")
	var c: Vector3 = game.arena.exit_room().center
	look_from(c + Vector3(3, 0.1, 15), c + Vector3(0, 2.5, 0)); await wait(2.2); await snap("z1_banner")
	var b = game.boss
	for i in 3:
		b.phase = i; b.attack = "topple"; b.state = "windup"; b.windup = 1.6; b.timer = 1.6; b.raise_rails(p); await wait(1.2); await snap("z2_topple_%d" % i); b.drop_rails()
	b.phase = 0; b.next_phase(); await wait(0.8); await snap("z3_phase")
	for e in game.enemies.duplicate(): if e != b: game.kill_enemy(e, "none")
	b.next_phase(); await wait(0.8); await snap("z4_phase")
	for e in game.enemies.duplicate(): game.kill_enemy(e, "none")
	await wait(1.0); await snap("z5_won"); await wait(5.5); look_from(c + Vector3(-1, 0.1, 0), c + Vector3(-2, 2, -10)); await wait(0.5); await snap("z6_portal")
	game.use(game.pickups.filter(func(x): return x.id == "suffering")[0], 0); await wait(0.5); await snap("z7_ask")
	game.menus.choose(game.menus.event_list[1]); await wait(1.5); await snap("z8_endless")

func rooms() -> void:
	## Rooms of a few floors from above and from inside.
	begin(); p.hurt_safe = 9999.0; p.bot = true; game.hud.visible = false; p.arm.visible = false; p.off_arm.visible = false
	var n := 0
	for f in [9, 13, 17, 23]:
		game.floor_number = f; game.changes = []; game.load_floor(); game.hud.title_life = 0.0
		var big: Array = game.arena.rooms.filter(func(r): return r.kind in ["fight", "elite", "exit", "trial"])
		big.sort_custom(func(a, b): return a.tiles.size() > b.tiles.size())
		for r in big.slice(0, 4):
			r.state = "done"
			look_from(r.center + Vector3(0, 0.05, r.d * 1.6), r.center + Vector3(0, 1.0, 0)); p.set_physics_process(false); await wait(0.25); await snap("v%02d_in_%s_%s" % [n, r.shape, r.layout])
			p.position = r.center + Vector3(0, 34, 14); p.head.rotation.x = -1.2; await wait(0.2); await snap("v%02d_up" % n)
			n += 1

func front_page() -> void:
	## The pictures of the README: fights, the ladders, the roof, the character page.
	game.hud.pad = false
	var n := 0
	for x in [[3, 0, "katana", ["husk", "skitter", "husk", "hexer"], false], [9, 1, "greatsword", ["crab", "husk", "crane", "skitter"], true], [13, 2, "longsword", ["brute", "toad", "dancer", "skitter"], false], [17, 3, "scythe", ["jar", "dancer", "bulwark", "wisp"], true], [12, 5, "glaive", ["crane", "scarecrow", "skitter", "husk"], true], [16, 6, "rapier", ["heron", "toad", "crab", "husk"], false]]:
		begin(); p.hurt_safe = 9999.0; game.save.met = D.ENEMIES.keys()
		game.floor_number = x[0]; game.changes = []; game.load_floor(); game.hud.title_life = 0.0
		p.equip(D.make_item(x[0], 2.0, "weapon", 3, x[2], 1)); var style: String = D.SETS.keys()[x[1] % D.SETS.size()]
		for slot in D.STYLED: var it = D.make_item(x[0], 1.0, slot, 2); it.style = style; p.equip(it)
		p.powers[1] = {id = "frost_nova", level = 2, wait = 0.0, runes = []}; p.powers[2] = {id = "gale", level = 1, wait = 0.0, runes = []}
		for id in ["whetstone", "fang", "drum", "clover"]: p.relics[id] = 2
		p.gold = 60 + 40 * x[0]; p.refresh(); p.hp = p.max_hp * 0.8; p.third = x[4]
		var r = game.arena.rooms.filter(func(a): return a.kind in ["fight", "exit"])[0]
		r.state = "done"; var c: Vector3 = r.center
		look_from(c + Vector3(0, 0.1, r.d * 0.9), c + Vector3(0, 1.2, 0)); p.set_process(true)
		for i in x[3].size():
			var e = game.spawn_enemy(x[3][i], c + Vector3((i - 1.5) * 2.1, 0.05, r.d * 0.9 - 3.6 - 1.3 * (i % 2)))
			e.hp = 1e6; e.max_hp = 1e6
		await wait(1.1)
		for k in 3:
			p.press_attack(); p.holding = false; await wait(0.13 + 0.05 * k); await snap("fp_%d_%d" % [n, k]); await wait(0.3)
		p.third = false; n += 1
	game.go_to_hub(); game.set_mode("title"); await wait(1.0); await snap("fp_title")

func foes() -> void:
	## Every enemy up close, from the front and a little from the side.
	begin(); p.hurt_safe = 9999.0; game.hud.visible = false
	for k in D.ENEMIES:
		game.new_world(false, true); game.arena.blocks = []; game.enemies = []; game.pickups = []
		var e = game.spawn_enemy(k, Vector3(0, 0.05, -4)); e.state = "rest"; e.timer = 999.0
		var far: float = maxf(2.6, e.height * 1.35)
		await wait(0.05); e.position = Vector3(0, 0.05, 0); e.rotation.y = PI + 0.45
		look_from(Vector3(0, 0.05, far), Vector3(0, e.height * 0.5, 0)); p.arm.visible = false; p.off_arm.visible = false
		await wait(0.35); await snap("e_" + k)

func allies() -> void:
	## Those who fight for you.
	begin(); p.hurt_safe = 9999.0; game.hud.visible = false; game.region = 6
	game.new_world(false, true); game.arena.blocks = []; game.enemies = []; game.pickups = []
	look_from(Vector3(0, 0.05, 4.2), Vector3(0, 1.0, 0)); p.arm.visible = false; p.off_arm.visible = false
	for i in 4: game.summon(["wolf", "blade", "golem", "double"][i], 1, Vector3(-3.0 + i * 1.9, 0.05, 0))
	for x in game.summons: x.set_physics_process(false); x.rotation.y = PI + 0.6; if x.kind == "double": x.body.position.y = 0.85
	await wait(0.5); await snap("ally")

func items() -> void:
	## Every model on contact sheets, through the icon camera.
	begin()
	var keys := []
	for t in D.WEAPONS: for s in 3: keys.append("@item/weapon/%s//%d/%.2f/%d" % [t, s * 2, s * 0.33, s])
	for t in D.OFFHANDS: keys.append("@item/offhand/%s//2/0.6/1" % t)
	for s in D.SETS: for slot in D.STYLED: keys.append("@item/%s/%s/%s/2/0.5/1" % [slot, slot, s])
	for s in ["amulet", "ring"]: for i in 3: keys.append("@item/%s/%s//%d/%.2f/%d" % [s, s, i + 1, i * 0.3, i])
	for id in D.RELICS: keys.append("@relic/" + id)
	for id in D.RUNES: keys.append("@rune/" + id)
	var Thumbs = game.menus.Ui.Thumbs
	for k in keys: Thumbs.fetch(k)
	while Thumbs.ready_made.size() < keys.size(): await process_frame
	game.visible = false
	game.hud.visible = false
	var layer := CanvasLayer.new()
	layer.layer = 50
	root.add_child(layer)
	for page in ceili(keys.size() / 98.0):
		for c in layer.get_children(): c.free()
		var back := ColorRect.new()
		back.color = Color(0.2, 0.18, 0.28)
		back.size = Vector2(1920, 1080)
		layer.add_child(back)
		var part: Array = keys.slice(page * 98, page * 98 + 98)
		for i in part.size():
			var t := TextureRect.new()
			t.texture = Thumbs.ready_made[part[i]]
			t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			t.size = Vector2(108, 108)
			t.position = Vector2(4 + (i % 12) * 106, 2 + int(i / 12.0) * 102)
			layer.add_child(t)
		await wait(0.2)
		await snap("i%d_items" % page)

func hands() -> void:
	## Every weapon and off hand as you hold it.
	begin(); p.hurt_safe = 9999.0; game.hud.visible = false; game.region = 1
	game.new_world(false, true); game.arena.blocks = []; game.enemies = []; game.pickups = []
	look_from(Vector3(0, 0.05, 6), Vector3(0, 1.2, 0))
	var n := 0
	for t in D.WEAPONS:
		p.equip(D.make_item(5, 1.0, "weapon", 0, t, n % 4))
		if n % 2: p.equip(D.make_item(5, 1.0, "gloves", 1))
		p.equip(D.make_item(5, 1.0, "offhand", 0, D.OFFHANDS.keys()[n % 10], n % 4))
		p.redress()
		await wait(0.45); await snap("h_%02d_%s" % [n, t])
		n += 1
	for t in D.OFFHANDS:
		p.equip(D.make_item(5, 1.0, "weapon", 0, "longsword", 2)); p.equip(D.make_item(5, 1.0, "offhand", 0, t, 2)); p.redress()
		await wait(0.45); await snap("ho_" + t)

func hero() -> void:
	## All haircuts and all armor, from the front, the side and behind.
	begin(); p.hurt_safe = 9999.0; game.hud.visible = false; game.region = 1
	game.new_world(false, true); game.arena.blocks = []; game.enemies = []; game.pickups = []
	look_from(Vector3(0, 0.05, 3.4), Vector3(0, 0.95, 0)); p.arm.visible = false; p.off_arm.visible = false
	var shown := []
	for page in 6:
		for d in shown: d.queue_free()
		shown = []
		for i in 5:
			var d = game.menus.Ui.Doll.new() if "Doll" in game.menus.Ui else load("res://scripts/doll.gd").new()
			game.add_child(d)
			var gear := {weapon = D.make_item(5, 1.0, "weapon", 0, D.WEAPONS.keys()[(page * 5 + i) % 14], 2)}
			var look: Dictionary = game.save.look.duplicate()
			look.hair = i; look.hair_color = (i * 2 + page) % 9; look.eyes = i; look.skin = i % 5
			if page >= 2:
				var style: String = D.SETS.keys()[(page - 2) * 2 + (0 if i < 2 else 1)] if i != 4 else D.SETS.keys()[(page - 2) * 2]
				for slot in D.STYLED:
					gear[slot] = D.make_item(5, 1.0, slot, 0); gear[slot].style = style
			d.dress(gear, look)
			d.position = Vector3((i - 2) * 1.15, 0.05, 0)
			d.rotation.y = PI + [0.0, 0.5, 0.0, -0.5, PI][i] if page % 2 == 0 or page >= 2 else [0.4, 0.2, 0.0, -0.2, -0.4][i]
			shown.append(d)
		await wait(0.35); await snap("d_%d" % page)

func ladders() -> void:
	## The four ladders and the black one, then a climb from both views.
	for view in 2:
		begin(); p.hurt_safe = 9999.0; game.hud.visible = false; game.watch_climb = true
		game.floor_number = 7; game.load_floor(); game.region = 2; game.new_world(false, true); game.arena.blocks = []; game.enemies = []; game.pickups = []
		var made := []
		for i in 5: made.append(game.add_pickup("ladder", {danger = mini(i, 3), hidden = i == 4, scar = "", changes = [], prize = "none"}, Vector3((i - 2) * 5.0, 0, -6)))
		p.set_view(false)
		look_from(Vector3(0, 0.05, 11), Vector3(0, 6.4, -6)); await wait(0.5); await snap("l_%d_all" % view)
		p.set_view(view == 1)
		look_from(Vector3(5.3, 0.05, -3.6), Vector3(5, 1.5, -6)); await wait(0.2)
		game.use(made[3], 0)
		for k in 9:
			await wait(0.27); await snap("l_%d_%d" % [view, k])
		await wait(1.0)

func faces() -> void:
	## Every haircut from the front and behind, then the face marks and the extras.
	begin(); p.hurt_safe = 9999.0; game.hud.visible = false; game.region = 1
	game.new_world(false, true); game.arena.blocks = []; game.enemies = []; game.pickups = []
	var Doll = load("res://scripts/doll.gd")
	var cam := Camera3D.new(); cam.fov = 30.0; game.add_child(cam); cam.make_current(); p.position = Vector3(0, 0.05, 30)
	var make := func(look: Dictionary, x: float, y: float, turned: float, helm := false):
		var d = Doll.new(); game.add_child(d)
		var gear := {weapon = D.make_item(5, 1.0, "weapon", 0, "longsword", 2)}
		if helm: gear.helm = D.make_item(5, 1.0, "helm", 1); gear.helm.style = "frost"
		d.dress(gear, look); d.position = Vector3(x, y, 0); d.rotation.y = turned; return d
	var shown := []
	for page in 6:
		for d in shown: d.queue_free()
		shown = []
		for i in 7:
			var look: Dictionary = game.save.look.duplicate()
			if page < 4:
				look.hair = i + 7 * (page % 2); look.hair_color = (i * 3 + page) % Doll.HAIR.size(); look.tips = (i * 5) % (Doll.HAIR.size() + 1) if i % 2 else 0; look.eyes = i; look.skin = i
			elif page == 4: look.mark = i + 1; look.mark_color = i; look.hair = 13; look.skin = i + 4; look.hair_color = 9 + i; look.eyes = 3 + i
			else: look.extra = i + 1 if i < 6 else 8; look.hair = [3, 5, 9, 1, 12, 7, 13][i]; look.hair_color = [2, 9, 12, 10, 1, 5, 15][i]
			shown.append(make.call(look, (i - 3) * 0.95, 0.05, PI + (0.35 if page < 2 or page >= 4 else 2.7)))
		await wait(0.3)
		cam.look_at_from_position(Vector3(0, 1.5, 7.0), Vector3(0, 1.35, 0)); await snap("face_%d" % page)
	for d in shown: d.queue_free()
	shown = []
	for i in 7:
		var look: Dictionary = game.save.look.duplicate(); look.hair = i + 7; look.extra = 7 if i == 6 else 0
		shown.append(make.call(look, (i - 3) * 0.95, 0.05, PI + 0.4, i < 6))
	await wait(0.3); await snap("face_6")

func rugged() -> void:
	## The short haircuts, the faces, the beards and the builds.
	begin(); p.hurt_safe = 9999.0; game.hud.visible = false; game.region = 1
	game.new_world(false, true); game.arena.blocks = []; game.enemies = []; game.pickups = []
	var Doll = load("res://scripts/doll.gd")
	var cam := Camera3D.new(); cam.fov = 30.0; game.add_child(cam); cam.make_current(); p.position = Vector3(0, 0.05, 30)
	var shown := []
	for page in 9:
		for d in shown: d.queue_free()
		shown = []
		for i in 6:
			var look: Dictionary = game.save.look.duplicate()
			look.hair_color = [8, 0, 2, 13, 11, 3][i]; look.skin = [0, 3, 5, 2, 1, 6][i]; look.eyes = i
			if page < 4: look.hair = 14 + mini(10, i + 6 * (page % 2)); look.face = [1, 2, 0][i % 3]; look.build = i % 3
			elif page < 6: look.beard = 1 + (i + 6 * (page - 4)) % 7; look.face = (i + page) % 4; look.hair = [14, 16, 17, 23, 19, 15][i]; look.build = 1
			elif page == 6: look.face = i % 4; look.hair = 19 if i < 4 else 0; look.build = 0; look.skin = 0; look.hair_color = 8
			elif page == 7: look.hair = 14 + i; look.face = 1; look.beard = i
			else: look.build = i % 3; look.face = 1; look.hair = [14, 16, 0][i % 3]; look.beard = 1 if i < 3 else 0
			var d = Doll.new(); game.add_child(d)
			var gear := {weapon = D.make_item(5, 1.0, "weapon", 0, "longsword", 2)}
			if page == 7: gear.helm = D.make_item(5, 1.0, "helm", 1); gear.helm.style = D.SETS.keys()[i]
			if page == 8 and i > 2: gear.chest = D.make_item(5, 1.0, "chest", 1); gear.chest.style = D.SETS.keys()[i]
			d.dress(gear, look); d.position = Vector3((i - 2.5) * 0.72, 0.05, 0); d.rotation.y = PI + (2.6 if page in [2, 3] else 0.45 if i % 2 else 0.1); shown.append(d)
		await wait(0.3)
		if page < 8: cam.look_at_from_position(Vector3(0, 1.66, 4.6), Vector3(0, 1.6, 0))
		else: cam.look_at_from_position(Vector3(0, 1.2, 6.0), Vector3(0, 0.95, 0))
		await snap("r_%d" % page)

func shrines() -> void:
	## Prices, the forge, chests, and the soft effects.
	begin(); p.hurt_safe = 9999.0; game.region = 7; game.floor_number = 8
	game.new_world(false, true); game.arena.blocks = []; game.enemies = []; game.pickups = []; game.hud.title_life = 0.0
	for i in 3: game.add_pickup("shrine", ["blood", "chance", "mirror"][i], Vector3(-3 + i * 3, 0, -3)).group = 9
	game.pickups[1].set_cost(80); game.pickups[2].set_cost(140)
	look_from(Vector3(0, 0.05, 2.5), Vector3(0, 1.6, -3)); await wait(1.6); await snap("s0_shrines")
	for x in game.pickups: x.queue_free()
	game.pickups = []
	var f = game.add_pickup("forge", null, Vector3(0, 0, -3)); await wait(0.5); await snap("s1_forge"); f.heat = 1; await wait(0.4); await snap("s2_forge_one")
	f.queue_free(); game.pickups = []
	for i in 3: game.add_pickup("chest", i, Vector3(-2 + i * 2, 0, -1)); game.pickups[i].rotation.y = 0.35
	look_from(Vector3(0, 0.05, 2.2), Vector3(0, 0.5, -1)); await wait(0.4); await snap("s3_chests"); game.pickups[1].opened(); game.pickups[2].opened(); await wait(0.5); await snap("s4_chests_open")
	for x in game.pickups: x.queue_free()
	game.pickups = []
	look_from(Vector3(0, 0.05, 5), Vector3(0, 1.2, -3))
	p.bot = true; p.stats.area = 0.0
	for z in [["void", 5.0, ""], ["cloud", 3.6, "venom"], ["petals", 3.4, ""], ["swords", 4.0, ""]]:
		game.zone(z[0], Vector3(0, 0, -3), z[1], 3.0, 1.0, z[2]); await wait(0.9); await snap("s5_" + z[0])
		for c in game.world.get_children(): if c.get_script() == load("res://scripts/zone.gd"): c.queue_free()
	game.fx.sphere(Vector3(0, 1, -3), 4.0, Color(1, 0.45, 0.1), 0.5); await wait(0.16); await snap("s6_blast"); await wait(0.5)
	game.fx.burst(Vector3(0, 1.2, -2), Color(1, 0.85, 0.4), 24, 7.0); await wait(0.1); await snap("s7_burst"); await wait(0.5)
	game.fx.scorch(Vector3(0, 0, -3), 3.0, Color(1, 0.5, 0.15)); await wait(0.18); await snap("s8_scorch"); await wait(0.6)
	game.fx.beam(Vector3(-3, 1, -3), Vector3(4, 1.6, -4), Color(1, 0.95, 0.6), 0.4); game.fx.bolt(Vector3(-3, 4, -4), Vector3(3, 0.5, -4), Color(0.8, 0.8, 1)); await wait(0.06); await snap("s9_beam_bolt"); await wait(0.5)
	game.meteor(Vector3(0, 0, -4), 1.0, "fire"); await wait(0.72); await snap("sa_meteor"); await wait(0.5)
	for i in 3: game.shoot(p, ["hex", "doom", "wave"][i], Vector3(-3 + i * 3, 1.4, -8), Vector3(0, 0, 1), 1.0, "storm" if i == 0 else "")
	await wait(0.2); await snap("sb_shots"); await wait(0.6)
	game.shockwave(Vector3(0, 0, -7), 1.0); await wait(0.35); await snap("sc_wave")

func tells() -> void:
	## Somebody swings: the ring closes, orange and red.
	begin(); p.hurt_safe = 9999.0; game.region = 1; game.floor_number = 2
	game.new_world(false, true); game.arena.blocks = []; game.enemies = []; game.pickups = []; game.hud.title_life = 0.0
	look_from(Vector3(0, 0.05, 1.5), Vector3(0, 1.2, -3))
	var a = game.spawn_enemy("husk", Vector3(-1.3, 0.1, -2.2)); var b = game.spawn_enemy("brute", Vector3(1.9, 0.1, -3)); await wait(1.0)
	a.position = Vector3(-1.3, 0.1, -2.2); b.position = Vector3(1.9, 0.1, -3)
	a.attack = "swipe"; a.begin_windup(); b.attack = "slam"; b.begin_windup()
	for i in 4: await wait(0.13); await snap("t_%d" % i)

func capes() -> void:
	## Every cape while you stand, run, sprint, jump and cut, from the side and behind.
	begin(); p.hurt_safe = 9999.0; game.hud.visible = false; game.region = 1
	game.new_world(false, true); game.arena.blocks = []; game.enemies = []; game.pickups = []
	p.set_view(true)
	var cam := Camera3D.new(); cam.fov = 40.0; game.add_child(cam)
	for style in D.SETS:
		for slot in D.STYLED:
			p.gear[slot] = D.make_item(5, 1.0, slot, 0); p.gear[slot].style = style
		p.redress()
		look_from(Vector3(0, 0.05, 9), Vector3(0, 1.4, 0))
		for k in 5:
			p.wish = Vector2.ZERO if k in [0, 4] else Vector2(0, -1)
			p.sprinting = k == 2
			if k == 3: p.velocity.y = 9.0
			if k == 4: p.start_cut("right")
			await wait(0.3 if k < 4 else 0.12)
			cam.look_at_from_position(p.position + Vector3(2.7, 1.5, 1.5), p.position + Vector3(0, 0.95, 0)); cam.make_current()
			await snap("cape_%s_%d" % [style, k])

func swing1() -> void: await swings(["longsword", "katana", "claws", "rapier"])
func swing2() -> void: await swings(["greatsword", "spear", "axe", "daggers"])
func swing3() -> void: await swings(["glaive", "scythe", "hammer", "cleaver"])
func swings(list: Array) -> void:
	## Film strips of whole combos, from both views: s_<weapon>_<view>_<cut>_<moment>.
	begin(); p.hurt_safe = 9999.0; game.hud.visible = false; game.region = 1
	game.new_world(false, true); game.arena.blocks = []; game.enemies = []; game.pickups = []
	p.gear.erase("offhand")
	var side := Camera3D.new()  # the second strip is seen from in front of you, a little to the side
	side.fov = 42.0
	game.add_child(side)
	for behind in [false, true]:
		p.set_view(behind)
		if behind:
			look_from(Vector3(0, 0.05, 6), Vector3(0, 1.4, 0))
			side.look_at_from_position(p.position + Vector3(1.5, 1.5, -2.9), p.position + Vector3(0, 1.05, 0))
			side.make_current()
		for t in list:
			look_from(Vector3(0, 0.05, 6), Vector3(0, 1.4, 0))
			p.equip(D.make_item(5, 1.0, "weapon", 0, t, 2)); p.gear.weapon.hue = 0.5; p.redress(); p.act = "ready"; p.chain_time = 0.0; p.off_cut = false
			await wait(0.35); await snap("s_%s_%d_0" % [t, int(behind)])
			var i := 0
			for m in D.WEAPONS[t].chain.slice(0, 3):
				i += 1
				p.start_cut(m)
				for f in [0.18, 0.32, 0.5]:
					while p.act == "cut" and p.act_time / p.cut_length < f: await process_frame
					await snap("s_%s_%d_%d_%d" % [t, int(behind), i, f * 100])
				while p.act == "cut": await process_frame

func motion() -> void:
	## Film strips of long weapons, from both views, and of the comet.
	begin(); p.hurt_safe = 9999.0; game.hud.visible = false; game.region = 1
	game.new_world(false, true); game.arena.blocks = []; game.enemies = []; game.pickups = []
	look_from(Vector3(0, 0.05, 6), Vector3(0, 1.2, 0))
	for behind in [false, true]:
		p.set_view(behind)
		for t in ["scythe", "glaive", "spear"]:
			p.equip(D.make_item(5, 1.0, "weapon", 0, t, 2)); p.gear.weapon.hue = 0.5; p.gear.erase("offhand"); p.redress(); p.act = "ready"
			await wait(0.3); await snap("v_%s_%d_a" % [t, int(behind)])
			for m in D.WEAPONS[t].chain.slice(0, 3):
				p.start_cut(m)
				for f in [0.18, 0.3, 0.42, 0.55]:
					while p.act == "cut" and p.act_time / p.cut_length < f: await process_frame
					await snap("v_%s_%d_%s_%d" % [t, int(behind), m, f * 100])
				while p.act == "cut": await process_frame
		p.powers[0] = {id = "comet_rush", level = 1, wait = 0.0, runes = []}
		look_from(Vector3(0, 0.05, 6), Vector3(0, 1.2, 0)); p.mana = 99.0; p.head.rotation.x = -0.1; await wait(0.3); p.cast(0)
		for i in 7: await wait(0.07); await snap("vc_%d_%d" % [int(behind), i])

func close() -> void:
	## Your character from near, standing, running and fighting.
	begin(); p.hurt_safe = 9999.0; game.hud.visible = false; game.region = 6
	game.new_world(false, true); game.arena.blocks = []; game.enemies = []; game.pickups = []
	look_from(Vector3(0, 0.05, 2.15), Vector3(0, 1.05, 0)); p.arm.visible = false; p.off_arm.visible = false
	for i in 5:
		var d = load("res://scripts/doll.gd").new()
		game.add_child(d)
		var look: Dictionary = game.save.look.duplicate(); look.hair = i; look.hair_color = [0, 2, 5, 6, 8][i]; look.eyes = i; look.skin = i
		var gear := {weapon = D.make_item(5, 1.0, "weapon", 0, ["longsword", "katana", "axe", "spear", "rapier"][i], 2)}
		if i > 2: for slot in D.STYLED: gear[slot] = D.make_item(5, 1.0, slot, 0); gear[slot].style = ["ember", "storm"][i - 3]
		d.dress(gear, look); load("res://scripts/foot.gd").hold(d, gear.weapon)
		for k in 40: d.pose(0.05, null)
		for n in 3:
			d.rotation.y = PI + [0.35, -1.2, PI + 0.4][n]; await wait(0.12); await snap("k_%d_%d" % [i, n])
		d.rotation.y = PI + 0.25; p.position = Vector3(0, 0.05, 1.0); look_from(Vector3(0, 0.05, 0.95), Vector3(0, 1.58, 0)); await wait(0.12); await snap("kf_%d" % i)
		look_from(Vector3(0, 0.05, 2.15), Vector3(0, 1.05, 0)); d.queue_free()

func deep() -> void:
	## The pages of the great secrets, a domain, the stray, the dark and your double.
	begin(); p.hurt_safe = 9999.0; p.bot = true
	game.floor_number = 26; game.changes = []; game.load_floor(); game.dread.tide = {}
	p.bot = true
	for i in 4: p.powers[i] = {id = ["meteor", "gale", "firebolt", "mend"][i], level = 1, wait = 0.0, runes = []}
	p.relics = {whetstone = 4, fang = 2, orbit = 1, phoenix = 1, feather = 2, clover = 3}
	p.bag = []
	for i in 14: p.bag.append(D.make_item(8, 0.5, "", 0))
	var deep = game.deep
	deep.settle()
	deep.state.choices = ["quick", "wages", "one_many"]
	for i in 3: deep.feed(0)
	deep.swallow("fang")
	for id in deep.ORDER:
		game.menus.secret = id; game.menus.tab.sheet = "secrets"; game.set_mode("sheet")
		await wait(1.6); await snap("p_" + id)
	deep.break_law("wages"); deep.break_law("no_end"); game.menus.secret = "laws"; game.set_mode("sheet")
	await wait(0.4); await snap("p_laws2")
	game.set_mode("play")

func deep2() -> void:
	begin(); p.hurt_safe = 9999.0; p.bot = true
	game.floor_number = 26; game.changes = []; game.load_floor(); game.dread.tide = {}
	game.hud.title_life = 0.0; game.delayed = []
	var deep = game.deep
	game.region = 2; game.new_world(false, true); game.arena.blocks = []; game.enemies = []; game.pickups = []
	look_from(Vector3(0, 0.05, 5), Vector3(0, 1.0, 0))
	deep.beast_wait = 0.0
	p.safe_spot = p.position
	await wait(0.4)
	while not is_instance_valid(deep.beast) or deep.beast == null: await physics_frame
	deep.beast.set_physics_process(false)
	for i in 4:
		deep.state.stray.traits = [[], ["pounce", "frenzy"], ["loyal", "bristles", "shelter"], ["breath", "tempest", "pack", "devour"]][i]
		deep.beast.dress()
		p.set_view(false); look_from(Vector3(0, 0.05, 2.6), Vector3(0, 0.6, 0)); deep.beast.position = Vector3(0, 0.05, 0); deep.beast.rotation.y = PI + 0.7
		await process_frame; await process_frame; deep.beast.position = Vector3(0, 0.05, 0); deep.beast.rotation.y = PI + 0.7; await process_frame; await snap("d_stray%d" % i)
	look_from(Vector3(0, 0.05, 6), Vector3(0, 1.0, 0))
	for i in 3: var e = game.spawn_enemy(["husk", "you", "magpie"][i], Vector3(i * 2.2 - 2.2, 0.05, 0)); e.state = "rest"; e.timer = 99.0; e.rotation.y = PI
	deep.state.charge = 100.0; deep.state.rule = "weightless"
	await wait(0.6); deep.open_domain(); await wait(0.5); await snap("d_domain0"); game.hud.title_life = 0.0; await wait(1.0); await snap("d_domain1")
	p.set_view(true); await wait(0.5); await snap("d_domain2"); deep.close()

func deep3() -> void:
	begin(); p.hurt_safe = 9999.0; p.bot = true
	game.floor_number = 16; game.changes = []; game.load_floor(); game.hud.title_life = 0.0
	var here = game.arena.room_at(p.position)
	game.add_pickup("secret", "loom", p.position + Vector3(0.8, 0, -4))
	await wait(0.6); await snap("d_secret")
	game.pickups[-1].position = p.position + Vector3(0, 0, -2.4)
	await wait(0.4); await snap("d_secret2")
	game.dread.tide.order.erase(here.id); game.dread.tide.order.push_front(here.id); game.dread.state.nest = {whetstone = 3}; game.dread.state.hollow = 0.12
	game.dread.swallow_next()
	await wait(3.2); game.hud.title_life = 0.0; await wait(0.1); await snap("d_dark")
