extends SceneTree
## Opens a window briefly and saves pictures of each part of the game.
## godot --path . --script res://tests/screenshots.gd -- <output folder> <world|menus|items>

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
		var r: Dictionary = game.arena.rooms.filter(func(x): return x.kind == ["exit", "treasure", "shop", "fight", "shrine", "forge", "fight", "exit"][i])[0]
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
	game.next_changes = ["giants", "ice"]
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
	for page in 2:
		for c in layer.get_children(): c.free()
		var back := ColorRect.new()
		back.color = Color(0.2, 0.18, 0.28)
		back.size = Vector2(1920, 1080)
		layer.add_child(back)
		var part: Array = keys.slice(0, 82) if page == 0 else keys.slice(82)
		for i in part.size():
			var t := TextureRect.new()
			t.texture = Thumbs.ready_made[part[i]]
			t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			t.size = Vector2(108, 108)
			t.position = Vector2(4 + (i % 12) * 106, 2 + int(i / 12.0) * 102)
			layer.add_child(t)
		await wait(0.2)
		await snap("i%d_items" % page)
