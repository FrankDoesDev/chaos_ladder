extends SceneTree
## Plays through every page and action with a simulated controller only.
## godot --headless --fixed-fps 60 --path . --script res://tests/pad.gd [-- <picture folder>]

const Save := preload("res://scripts/save.gd")
var game
var p
var passes := 0
var fails := 0

func _initialize() -> void:
	create_timer(40.0).timeout.connect(quit.bind(1))  # never hang
	run()

func check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if ok: passes += 1
	else: fails += 1

func ticks(n: int) -> void:
	for i in n: await physics_frame

func send(e: InputEvent) -> void:
	Input.parse_input_event(e)

func hold(button: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	e.pressed = down
	e.pressure = 1.0 if down else 0.0
	send(e)

func tap(button: JoyButton) -> void:
	hold(button, true)
	await ticks(2)
	hold(button, false)
	await ticks(2)

func axis(which: JoyAxis, value: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = which
	e.axis_value = value
	send(e)

func focused() -> String:
	var f := root.gui_get_focus_owner()
	return f.title if f is Button else str(f)

func snap(label: String) -> void:
	var a := OS.get_cmdline_user_args()
	if a.is_empty(): return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(a[0].path_join(label + ".png"))

func run() -> void:
	if DisplayServer.get_name() == "headless": root.size = Vector2i(1280, 720)
	Save.path = "user://test_pad_%s.json" % OS.get_environment("PAD_SEED") + ""
	if FileAccess.file_exists(Save.path): DirAccess.remove_absolute(Save.path)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	seed(int(OS.get_environment("PAD_SEED")))
	await ticks(5)
	await tap(JOY_BUTTON_A)
	check(focused().begins_with("Swordsman") and game.mode == "hub", "first press wakes the menu")
	await tap(JOY_BUTTON_DPAD_RIGHT)
	await tap(JOY_BUTTON_A)
	check(game.menus.picked == "spellblade" and focused().begins_with("Spellblade"), "D-pad and A pick a class")
	await snap("pad_hub")
	for start in 4:  # from every class, with every upgrade on sale
		game.save.echoes = 999
		game.menus.show_page("hub")
		await ticks(3)
		game.menus.page_items().filter(func(b): return b.look == "card")[start].grab_focus()
		for i in 6:
			if focused() == "Climb": break
			await tap(JOY_BUTTON_DPAD_DOWN)
		check(focused() == "Climb", "down leads to CLIMB from class %d" % (start + 1))
	game.save.echoes = game.save.hub_cost("satchel")
	await tap(JOY_BUTTON_RIGHT_SHOULDER); await tap(JOY_BUTTON_RIGHT_SHOULDER)
	check(game.menus.tab.hub == "altar", "RB turns the pages")
	await ticks(3)
	for b in game.menus.page_items():
		if b is Button and b.title.begins_with("Satchel"): b.grab_focus()
	await tap(JOY_BUTTON_A)
	check(game.save.hub.satchel == 1 and focused() != "Quit" and focused() != "<null>", "spending everything never lands on Quit")
	game.save.hub.satchel = 0
	await tap(JOY_BUTTON_LEFT_SHOULDER); await tap(JOY_BUTTON_LEFT_SHOULDER)
	check(game.menus.tab.hub == "climb", "LB leaves a page with nothing to select")
	for i in 6:
		if focused() == "Climb": break
		await tap(JOY_BUTTON_DPAD_DOWN)
	check(focused() == "Climb", "D-pad reaches CLIMB")
	await tap(JOY_BUTTON_A)
	check(game.mode == "play", "A starts the climb")
	p = game.player
	game.waves = []
	game.cleared = true
	await ticks(60)
	var z: float = p.position.z
	axis(JOY_AXIS_LEFT_Y, -1.0); await ticks(25); axis(JOY_AXIS_LEFT_Y, 0.0)
	check(p.position.z < z - 1.0, "left stick walks")
	var turn: float = p.rotation.y
	axis(JOY_AXIS_RIGHT_X, 1.0); await ticks(15); axis(JOY_AXIS_RIGHT_X, 0.0); await ticks(2)
	check(p.rotation.y < turn - 0.4, "right stick turns")
	turn = p.rotation.y
	axis(JOY_AXIS_RIGHT_X, 0.08); await ticks(15); axis(JOY_AXIS_RIGHT_X, 0.0); await ticks(2)
	check(is_equal_approx(p.rotation.y, turn), "a drifting stick is ignored")
	axis(JOY_AXIS_RIGHT_Y, -1.0); await ticks(10); axis(JOY_AXIS_RIGHT_Y, 0.0); await ticks(2)
	check(p.head.rotation.x > 0.15, "right stick looks up")
	hold(JOY_BUTTON_A, true); await ticks(2); hold(JOY_BUTTON_A, false)
	check(not p.is_on_floor(), "A jumps")
	await ticks(60)
	await tap(JOY_BUTTON_B); check(p.dash_left > 0, "B dashes")
	await ticks(30)
	await tap(JOY_BUTTON_LEFT_STICK); check(p.slide_left > 0, "L3 slides")
	await ticks(70)
	axis(JOY_AXIS_TRIGGER_RIGHT, 1.0); await ticks(2)
	check(p.act == "cut", "RT cuts")
	await ticks(75)
	check(p.act == "charge", "holding RT charges")
	axis(JOY_AXIS_TRIGGER_RIGHT, 0.0); await ticks(2)
	check(p.move_name == "charged", "releasing RT makes a charged cut")
	await ticks(60)
	axis(JOY_AXIS_TRIGGER_LEFT, 1.0); await ticks(2)
	check(p.parry_left > 0, "LT guards and parries")
	axis(JOY_AXIS_TRIGGER_LEFT, 0.0); await ticks(2)
	p.powers[1] = {id = "frost_nova", level = 1, wait = 0.0}
	p.mana = p.max_mana
	await tap(JOY_BUTTON_LEFT_SHOULDER); check(p.powers[0].wait > 0, "LB casts")
	await tap(JOY_BUTTON_RIGHT_SHOULDER); check(p.powers[1].wait > 0, "RB casts")
	p.hp = 30.0
	await tap(JOY_BUTTON_Y); check(p.flasks == 2, "Y drinks")
	p.position = Vector3(0, 0.05, 2); p.rotation = Vector3.ZERO; p.head.rotation = Vector3.ZERO; p.velocity = Vector3.ZERO
	game.add_pickup("tome", "meteor", Vector3.ZERO)
	await ticks(3)
	await snap("pad_tome")
	await tap(JOY_BUTTON_DPAD_UP); check(p.powers[1].id == "meteor", "D-pad up replaces the second power")
	game.add_pickup("item", game.D.make_item(3, 0.0, "helm", 2), Vector3.ZERO)
	await ticks(2)
	await tap(JOY_BUTTON_X); check(p.gear.has("helm"), "X equips")
	check(game.hud.names.interact == "X", "prompts show controller buttons")
	await tap(JOY_BUTTON_START)
	check(game.mode == "sheet" and game.menus.tab.sheet == "bag", "Menu opens the inventory")
	await bag()
	await tap(JOY_BUTTON_START); check(game.mode == "play", "and closes it")
	game.cleared = false; await ticks(3)
	p.gold = 500
	p.position = game.arena.ladder_spot(0) + Vector3(0, 0.05, 2); p.rotation = Vector3.ZERO
	await ticks(2)
	await tap(JOY_BUTTON_X); check(game.mode == "boon" and focused().begins_with(game.boon_offer[0].name), "X climbs, first boon is selected")
	await tap(JOY_BUTTON_DPAD_DOWN)
	var plus: int = p.gear.weapon.plus
	for i in 3:
		if focused().begins_with("Temper"): break
		await tap(JOY_BUTTON_DPAD_LEFT)
	await tap(JOY_BUTTON_A)
	check(p.gear.weapon.plus == plus + 1 and focused().begins_with("Temper"), "buying keeps your place")
	await tap(JOY_BUTTON_DPAD_UP); await tap(JOY_BUTTON_A)
	check(game.floor_number == 2, "A takes a boon")
	var saved_by_phoenix: bool = p.s("phoenix") > 0
	p.phoenix_ready = false
	p.hurt_safe = 0; p.take_hit(99999, Vector3.ZERO, false)
	print("INFO  phoenix helmet: ", saved_by_phoenix)
	await tap(JOY_BUTTON_A)
	check(game.mode == "dead", "a stray press does not skip the death page")
	await ticks(60)
	await tap(JOY_BUTTON_A); check(game.mode == "hub", "A returns to the hub")
	var k := InputEventKey.new()
	k.physical_keycode = KEY_W
	k.pressed = true
	send(k); await ticks(2)
	check(game.hud.names.interact == "F" and root.gui_get_focus_owner() == null, "a key press switches back to keyboard prompts")
	DirAccess.remove_absolute(Save.path)
	print("RESULT pad: %d passed, %d failed" % [passes, fails])
	quit(1 if fails > 0 or passes < 39 else 0)

func bag() -> void:
	p.bag = [game.D.make_item(9, 0.0, "helm", 3), game.D.make_item(9, 0.0, "boots", 2)]
	game.menus.show_page("sheet", true); await ticks(3)
	var first = p.bag[0]
	await tap(JOY_BUTTON_A); check(p.gear.helm == first, "A wears the selected item")
	await tap(JOY_BUTTON_X); check(p.bag.size() == 1, "X scraps the selected item")
	await snap("pad_bag")
	await tap(JOY_BUTTON_RIGHT_SHOULDER)
	check(game.menus.tab.sheet == "grimoire", "RB reaches the Grimoire")
