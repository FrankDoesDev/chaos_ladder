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
	for f in Save.files(): DirAccess.remove_absolute(f)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await ticks(3)
	check(focused() == "New game", "the title has something selected")
	await tap(KEY_DOWN); check(focused() == "Options", "arrow keys move")
	await tap(KEY_W); check(focused() == "New game", "and so do W and S")
	await press("Options"); check(game.mode == "setup", "click Options")
	await tap(KEY_ESCAPE); check(game.mode == "title" and focused() == "Options", "Esc goes back to where you were")
	await press("New game"); check(game.mode == "hub" and Save.exists(1), "New game begins file I")
	await tap(KEY_ESCAPE); check(game.mode == "title" and focused() != "<null>", "Esc returns to the title")
	await press("Save files"); check(game.mode == "files", "click Save files")
	await press("II"); check(game.mode == "hub" and game.save.slot == 2, "click an empty file")
	await tap(KEY_ESCAPE); await press("Save files")
	var bins: Array = game.menus.page_items().filter(func(b): return b.title == "Delete")
	check(bins.size() == 2, "both files can be deleted")
	await click(bins[1], MOUSE_BUTTON_LEFT); await press("Keep"); check(Save.exists(2), "Keep keeps it")
	bins = game.menus.page_items().filter(func(b): return b.title == "Delete")
	await click(bins[1], MOUSE_BUTTON_LEFT); check(Save.exists(2), "one click is not enough")
	await press("Delete it"); check(not Save.exists(2) and Save.exists(1), "the second one deletes")
	await tap(KEY_ESCAPE); await press("Continue"); check(game.mode == "hub" and game.save.slot == 1, "Continue opens the last file")
	await press("Climb"); check(game.mode == "play", "click Climb")
	p = game.player
	practice()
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
	await tap(KEY_R); check(p.hp > 50 and p.flasks == 1, "R drinks")
	p.position = Vector3(0, 0.05, 2); p.rotation = Vector3.ZERO
	game.add_pickup("item", game.D.make_item(3, 0.0, "helm", 2), Vector3(0, 0, 0))
	await ticks(2)
	await tap(KEY_F); check(p.gear.has("helm"), "F wears an item when the slot is empty")
	await more()
	await tap(KEY_TAB); check(game.mode == "sheet", "Tab opens the character page")
	check(game.menus.tab.sheet == "bag", "on the inventory")
	await press("Options"); await press("Keep climbing"); check(game.mode == "play", "and its button goes back")
	await win()
	game.floor_number = 5; await tap(KEY_F); check(game.mode == "boon", "F on a ladder climbs")
	var gift: String = game.boon_offer[1]
	await press(game.D.RELICS[gift].name)
	check(not p.ladder.is_empty(), "then you climb")
	await ticks(330)
	check(game.floor_number == 6 and p.relics.get(gift, 0) == 1, "click a relic")
	p.phoenix_left = 0; p.stats.erase("r_halo")
	p.hurt_safe = 0; p.take_hit(99999, Vector3.ZERO, false)
	await press("Foot of the ladder"); check(game.mode == "hub", "back to the hub after death")
	game.save.echoes = 50
	game.menus.show_page("hub")
	await press("Altar"); check(game.menus.tab.hub == "altar", "the altar opens")
	await press("Vitality"); check(game.save.hub.vitality == 1, "spend Echoes")
	for f in Save.files(): DirAccess.remove_absolute(f)
	print("RESULT input: %d passed, %d failed" % [passes, fails])
	quit(1 if fails > 0 or passes < 50 else 0)

func focused() -> String:
	var f := root.gui_get_focus_owner()
	return f.title if f is Button else str(f)

func more() -> void:
	await ticks(70)
	key(KEY_W, true); await tap(KEY_CTRL)
	check(p.sprinting, "Ctrl sprints"); key(KEY_W, false)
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
	await click(slots()[10], MOUSE_BUTTON_LEFT)
	check(p.gear.helm == first, "clicking an item in the bag wears it")
	var gold: int = p.gold
	await click(slots()[10], MOUSE_BUTTON_RIGHT)
	check(p.bag.size() == 2 and p.gold == gold and game.menus.pop != null, "right click opens a small menu, and salvages nothing yet")
	await tap(KEY_ESCAPE); check(game.menus.pop == null and game.mode == "sheet", "Esc closes only the small menu")
	for it in p.bag: it.rarity = 3
	await click(slots()[10], MOUSE_BUTTON_RIGHT); await press("Salvage,")
	check(p.bag.size() == 2 and game.menus.pop != null, "something rare asks first")
	await press("Keep it"); check(p.bag.size() == 2 and game.menus.pop == null, "and can be kept")
	await click(slots()[10], MOUSE_BUTTON_RIGHT); await press("Salvage,"); await press("Salvage it")
	check(p.bag.size() == 1 and p.gold > gold, "or salvaged for gold")
	p.bag.append(game.D.make_item(9, 0.0, "boots", 0, "", 3)); game.settings.ask_from = 5; game.menus.again()
	await click(slots()[11], MOUSE_BUTTON_RIGHT); await press("Salvage,")
	check(p.bag.size() == 1 and game.menus.pop == null, "with the question turned off it goes at once"); game.settings.ask_from = 2
	var kept = p.bag[0]; p.bag.append(game.D.make_item(9, 0.0, "boots", 0, "", 3)); game.menus.again()
	await click(slots()[10], MOUSE_BUTTON_RIGHT); await press("Move"); await click(slots()[20], MOUSE_BUTTON_LEFT)
	check(p.bag.size() == 2 and p.bag[1] == kept, "Move puts it into another place")
	var lying: int = game.pickups.size(); await click(slots()[11], MOUSE_BUTTON_RIGHT); await press("Drop")
	check(p.bag.size() == 1 and game.pickups.size() == lying + 1, "Drop puts it on the floor"); game.drop_pickup(game.pickups[-1])
	for words in ["Relics", "Grimoire", "Map", "Wardrobe", "Arts", "Options"]:
		await press(words)
	check(game.menus.tab.sheet == "options", "tabs can be clicked")
	await tap(KEY_E); check(game.menus.tab.sheet == "bag", "Q and E turn the pages")
	await tap(KEY_TAB)
	await tap(KEY_M); check(game.mode == "sheet" and game.menus.tab.sheet == "map", "M opens the map")
	await tap(KEY_M); check(game.mode == "play", "and closes it")
	game.menus.tab.sheet = "bag"
	await tap(KEY_V); check(p.third, "V shows you from behind"); await tap(KEY_V); check(not p.third, "and back")
	p.powers[2] = {id = "gale", level = 1, wait = 0.0, runes = []}; p.powers[3] = {id = "war_cry", level = 1, wait = 0.0, runes = []}; p.mana = 500
	await tap(KEY_X); await tap(KEY_C); check(p.powers[2].wait > 0 and p.powers[3].wait > 0, "X and C cast")
	var f = game.add_pickup("forge", null, p.position + Vector3(0, 0, -1.5)); await ticks(2)
	await tap(KEY_F); check(game.mode == "forge", "F opens the forge")
	var plus: int = p.gear.weapon.plus; p.gold = 500; game.menus.show_page("forge")
	await press("Temper"); check(p.gear.weapon.plus == plus + 1, "Temper can be clicked")
	await tap(KEY_TAB); check(game.mode == "play", "Tab leaves the forge"); game.drop_pickup(f)

func practice() -> void:
	## An empty room, so that nothing interrupts.
	game.new_world(false, true)
	p.position = Vector3(0, 0.05, 3)

func win() -> void:
	## Ends the last room of a real floor.
	game.floor_number = 1
	game.load_floor(); await ticks(3)
	game.room = game.arena.exit_room()
	game.finish_room()
	p.position = game.pickups.filter(func(x): return x.kind == "ladder")[0].position + Vector3(0, 0.05, 2); p.rotation = Vector3.ZERO; p.velocity = Vector3.ZERO
	await ticks(3)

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
