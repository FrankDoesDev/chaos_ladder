extends SceneTree
## Opens a window briefly and saves pictures of each part of the game.
## godot --path . --script res://tests/screenshots.gd -- <output folder>

const Save := preload("res://scripts/save.gd")
const D := preload("res://scripts/data.gd")
var game

func _initialize() -> void:
	create_timer(35.0, true, false, true).timeout.connect(quit.bind(1))  # never hang
	run()

func wait(s: float) -> void:
	await create_timer(s, true, false, true).timeout

func snap(label: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].path_join(label + ".png"))

func run() -> void:
	seed(4)
	Save.path = "user://test_shots.json"
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	seed(4)
	await wait(1.0)
	await snap("1_hub")
	game.save.echoes = 40
	for t in ["arts", "altar"]:
		game.menus.tab.hub = t; game.menus.show_page("hub", true); await wait(0.15); await snap("1_hub_" + t)
	game.menus.tab.hub = "climb"
	game.start_run("swordsman")
	var p = game.player
	p.bot = true
	game.waves = []
	game.cleared = true
	p.position = Vector3(0, 0.05, 3)
	for i in 4:
		var e = game.spawn_enemy(["husk", "bulwark", "hexer", "oracle"][i], Vector3(i * 2.0 - 3.2, 0.05, -1.5 if i != 1 else -3.0))
		e.state = "rest"; e.timer = 99.0
	await wait(1.0)
	await snap("2_fighters")
	p.imbue("fire"); game.enemies[0].apply_element("frost"); game.enemies[1].apply_element("venom")
	for e in game.enemies: e.hurt_time = 9.0; e.hp *= 0.6
	var husk = game.enemies[0]
	husk.position = Vector3(0, 0.05, 0.7)
	husk.state = "windup"; husk.attack = "swipe"; husk.windup = 0.6; husk.timer = 0.6
	await wait(0.35)
	await snap("3_warning")
	husk.state = "rest"; husk.timer = 99.0; p.hp = p.max_hp; p.hurt_safe = 9.0
	p.press_attack(); p.holding = false
	await wait(0.22)
	await snap("4_cut")
	await wait(0.6)
	p.powers[0] = {id = "firebolt", level = 1, wait = 0.0}
	p.cast(0); game.summon("wolf", 1, Vector3(1.5, 0, 1)); game.summon("blade", 1, Vector3(-1.5, 0, 1))
	await wait(0.3)
	await snap("5_powers")
	for e in game.enemies.duplicate(): game.kill_enemy(e, "none")
	for s in game.summons.duplicate(): game.lose_summon(s)
	game.cleared = false
	p.position = Vector3(0, 0.05, 2.6)
	await wait(0.6)
	game.hud.title_life = 0
	await snap("6_loot")
	p.position = game.arena.ladder_spot(1) + Vector3(-1.5, 0.05, 3.5)
	p.rotation.y = -0.2
	await wait(0.3)
	await snap("7_ladders")
	game.use(game.focus if game.focus != null else game.pickups[-1], 0)
	await wait(0.3)
	await snap("8_boons")
	game.floor_number = 14
	game.next_changes = ["blood", "giants"]
	game.climb()
	p.hurt_safe = 99.0
	p.position = Vector3(0, 0.05, 7)
	await wait(2.4)
	await snap("9_boss")
	for s in ["helm", "chest", "ring"]: p.equip(D.make_item(8, 3.0, s, 2))
	for i in 11: p.bag.append(D.make_item(9, 2.0))
	p.powers[1] = {id = "meteor", level = 2, wait = 0.0}
	for i in 5: p.boons.append(D.roll_boons(2.0)[0])
	for t in game.menus.RUN_TABS:
		game.menus.tab.sheet = t[0]; game.set_mode("sheet"); await wait(0.1)
		if t[0] == "bag":
			game.menus.page_items().filter(func(b): return b is Button and b.look == "slot")[7].grab_focus()
			await wait(0.25)
		await snap("a_sheet_" + t[0])
	game.set_mode("play"); p.phoenix_ready = false; p.hurt_safe = 0; p.take_hit(99999, Vector3.ZERO, false)
	await wait(1.0)
	await snap("b_dead")
	DirAccess.remove_absolute(Save.path)
	quit()
