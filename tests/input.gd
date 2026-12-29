extends SceneTree
## Real key and mouse events through the real menus.
## godot --headless --fixed-fps 60 --path . --script res://tests/input.gd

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

func key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)

func tap(code: Key) -> void:
	key(code, true)
	await ticks(2)
	key(code, false)
	await ticks(1)

func mouse(button: MouseButton, down: bool, at := Vector2.ZERO) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = down
	e.position = at
	e.global_position = at
	Input.parse_input_event(e)

func press(words: String) -> bool:
	## Clicks the visible button whose text starts with these words.
	await ticks(3)
	for b in game.menus.page.find_children("*", "Button", true, false):
		if b.title.begins_with(words) and not b.disabled:
			var at: Vector2 = b.get_global_rect().get_center()
			var m := InputEventMouseMotion.new()
			m.position = at
			m.global_position = at
			root.push_input(m, true)
			await ticks(1)
			for down in [true, false]:
				var c := InputEventMouseButton.new()
				c.button_index = MOUSE_BUTTON_LEFT
				c.pressed = down
				c.position = at
				c.global_position = at
				root.push_input(c, true)
				await ticks(1)
			await ticks(2)
			return true
	return false

func run() -> void:
	root.size = Vector2i(1280, 720)  # headless windows start at 64x64
	Save.path = "user://test_input.json"
	if FileAccess.file_exists(Save.path): DirAccess.remove_absolute(Save.path)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await press("Spellblade")
	check(game.menus.picked == "spellblade", "click a class")
	for b in game.menus.page.find_children("*", "Button", true, false):
		if b.look == "primary": b.title = "Go"  # the tab is called Climb too
	await press("Go")
	check(game.mode == "play" and game.player.class_id == "spellblade", "click CLIMB")
	p = game.player
	game.waves = []
	game.cleared = true
	var z: float = p.position.z
	key(KEY_W, true); await ticks(25); key(KEY_W, false)
	check(p.position.z < z - 1.0, "W walks forward")
	var turn: float = p.rotation.y
	var m := InputEventMouseMotion.new()
	m.relative = Vector2(200, 0)
	root.push_input(m, true); await ticks(2)
	check(p.rotation.y < turn - 0.2, "mouse looks around")
	await tap(KEY_SPACE); check(not p.is_on_floor(), "Space jumps")
	await ticks(60)
	await tap(KEY_SHIFT); check(p.dash_left > 0, "Shift dashes")
	await ticks(30)
	mouse(MOUSE_BUTTON_LEFT, true); await ticks(2)
	check(p.act == "cut", "left click cuts")
	await ticks(75)
	check(p.act == "charge" and p.act_time > p.CHARGE_TIME, "holding charges")
	mouse(MOUSE_BUTTON_LEFT, false); await ticks(2)
	check(p.move_name == "charged" and p.act == "cut", "releasing makes a charged cut")
	await ticks(60)
	mouse(MOUSE_BUTTON_RIGHT, true); await ticks(2)
	check(p.parry_left > 0 and p.act == "guard", "right click guards")
	mouse(MOUSE_BUTTON_RIGHT, false); await ticks(2)
	await tap(KEY_Q); check(p.powers[0].wait > 0, "Q casts")
	p.hp = 30.0
	await tap(KEY_R); check(p.hp > 50 and p.flasks == 2, "R drinks")
	p.position = Vector3(0, 0.05, 2); p.rotation = Vector3.ZERO
	game.add_pickup("item", game.D.make_item(3, 0.0, "helm", 2), Vector3(0, 0, 0))
	await ticks(2)
	await tap(KEY_F); check(p.gear.has("helm"), "F wears an item when the slot is empty")
	await more()
	await tap(KEY_TAB); check(game.mode == "sheet", "Tab opens the character page")
	check(game.menus.tab.sheet == "bag", "on the inventory")
	await press("Options"); await press("Keep climbing"); check(game.mode == "play", "and its button goes back")
	game.cleared = false; await ticks(3)
	p.position = game.arena.ladder_spot(0) + Vector3(0, 0.05, 2); p.rotation = Vector3.ZERO
	await ticks(2)
	await tap(KEY_F); check(game.mode == "boon", "F on a ladder climbs")
	await press(game.boon_offer[1].name); check(game.floor_number == 2 and p.boons.size() == 1, "click a boon")
	p.phoenix_ready = false
	p.hurt_safe = 0; p.take_hit(99999, Vector3.ZERO, false)
	await press("Foot of the ladder"); check(game.mode == "hub", "back to the hub after death")
	game.save.echoes = 50
	game.menus.show_page("hub")
	await press("Altar")
	await press("Vitality"); check(game.save.hub.vitality == 1, "spend Echoes")
	DirAccess.remove_absolute(Save.path)
	print("RESULT input: %d passed, %d failed" % [passes, fails])
	quit(1 if fails > 0 or passes < 28 else 0)

func more() -> void:
	await ticks(70)
	key(KEY_W, true); await tap(KEY_CTRL)
	check(p.slide_left > 0, "Ctrl slides"); key(KEY_W, false)
	await ticks(60)
	await tap(KEY_SPACE); await ticks(12); await tap(KEY_CTRL)
	check(p.act == "plunge", "Ctrl in the air plunges")
	await ticks(60)
	p.position = Vector3(0, 0.05, 2); p.rotation = Vector3.ZERO; p.velocity = Vector3.ZERO
	game.add_pickup("item", game.D.make_item(9, 0.0, "helm", 3), Vector3.ZERO); await ticks(2)
	var worn = p.gear.helm
	await tap(KEY_F); check(p.bag.size() == 1 and p.gear.helm == worn, "F puts loot in the bag")
	game.add_pickup("item", game.D.make_item(9, 0.0, "helm", 3), Vector3.ZERO); await ticks(2)
	await tap(KEY_G); check(p.bag.size() == 2 and p.gear.helm != worn, "G wears it at once")
	await tap(KEY_TAB)
	var first = p.bag[0]
	await click(slots()[p.gear.size() + empty_worn()], MOUSE_BUTTON_LEFT)
	check(p.gear.helm == first, "clicking an item in the bag wears it")
	var gold: int = p.gold
	await click(slots()[p.gear.size() + empty_worn()], MOUSE_BUTTON_RIGHT)
	check(p.bag.size() == 1 and p.gold > gold, "right click scraps it for gold")
	for words in ["Grimoire", "Arts", "Options"]:
		await press(words)
	check(game.menus.tab.sheet == "options", "tabs can be clicked")
	await tap(KEY_E); check(game.menus.tab.sheet == "bag", "Q and E turn the pages")
	await tap(KEY_TAB)

func empty_worn() -> int:
	return 5 - p.gear.size()

func slots() -> Array:
	return game.menus.page.find_children("*", "Button", true, false).filter(func(b): return b.look == "slot")

func click(b, button: MouseButton) -> void:
	var at: Vector2 = b.get_global_rect().get_center()
	var m := InputEventMouseMotion.new()
	m.position = at; m.global_position = at
	root.push_input(m, true); await ticks(2)
	for down in [true, false]:
		var c := InputEventMouseButton.new()
		c.button_index = button; c.pressed = down; c.position = at; c.global_position = at
		root.push_input(c, true); await ticks(2)
