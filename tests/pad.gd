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
	for f in Save.files(): DirAccess.remove_absolute(f)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	seed(int(OS.get_environment("PAD_SEED")))
	await ticks(5)
	await tap(JOY_BUTTON_DPAD_DOWN); check(focused() == "Options", "D-pad moves on the title")
	await tap(JOY_BUTTON_A); check(game.mode == "setup" and focused() != "<null>", "A opens Options")
	for i in 6:
		if focused() == "Back": break
		await tap(JOY_BUTTON_DPAD_DOWN)
	check(focused() == "Back", "down leads to Back")
	await tap(JOY_BUTTON_B); check(game.mode == "title" and focused() == "Options", "B goes back")
	await tap(JOY_BUTTON_DPAD_UP); await tap(JOY_BUTTON_A)
	check(game.mode == "hub" and game.save.slot == 1 and focused() == "Climb", "A begins file I")
	await snap("pad_hub")
	await tap(JOY_BUTTON_B); check(game.mode == "title" and focused() == "Continue", "B leaves to the title, on Continue")
	await tap(JOY_BUTTON_DPAD_DOWN); await tap(JOY_BUTTON_A); check(game.mode == "files" and focused() == "I", "Save files opens on the last file")
	await tap(JOY_BUTTON_DPAD_RIGHT); check(focused() == "II", "right reaches the next file")
	await tap(JOY_BUTTON_DPAD_LEFT); await tap(JOY_BUTTON_DPAD_DOWN); check(focused() == "Delete", "down reaches Delete")
	await tap(JOY_BUTTON_A); check(focused() == "Keep", "which selects Keep first")
	await tap(JOY_BUTTON_B); check(game.menus.doomed == 0 and game.mode == "files" and game.Save.exists(1), "B keeps the file")
	await tap(JOY_BUTTON_A); check(game.mode == "hub", "A opens the file")
	game.save.echoes = game.save.hub_cost("satchel")
	for i in 6:
		if focused() == "Altar": break
		await tap(JOY_BUTTON_DPAD_DOWN)
	await tap(JOY_BUTTON_A); check(game.menus.tab.hub == "altar", "A opens the altar")
	await ticks(3)
	for b in game.menus.page_items():
		if b is Button and b.title.begins_with("Satchel"): b.grab_focus()
	await tap(JOY_BUTTON_A)
	check(game.save.hub.satchel == 1, "A buys an upgrade")
	game.save.hub.satchel = 0
	for i in game.menus.HUB_TABS.size(): await tap(JOY_BUTTON_RIGHT_SHOULDER)
	check(game.menus.tab.hub == "altar", "RB goes all the way around")
	await tap(JOY_BUTTON_B); check(game.menus.tab.hub == "climb" and focused() == "Altar", "B steps back to the ladder")
	for i in 6:
		if focused() == "Climb": break
		await tap(JOY_BUTTON_DPAD_UP)
	await tap(JOY_BUTTON_A)
	check(game.mode == "play", "A starts the climb")
	p = game.player
	practice()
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
	axis(JOY_AXIS_LEFT_Y, -1.0); await ticks(3); await tap(JOY_BUTTON_LEFT_STICK); check(p.sprinting, "L3 sprints"); axis(JOY_AXIS_LEFT_Y, 0.0)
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
	p.powers[1] = {id = "frost_nova", level = 1, wait = 0.0, runes = []}
	p.powers[2] = {id = "gale", level = 1, wait = 0.0, runes = []}; p.powers[3] = {id = "war_cry", level = 1, wait = 0.0, runes = []}
	p.mana = 500
	await tap(JOY_BUTTON_LEFT_SHOULDER); check(p.powers[0].wait > 0, "LB casts")
	await tap(JOY_BUTTON_RIGHT_SHOULDER); check(p.powers[1].wait > 0, "RB casts")
	p.mana = p.max_mana; await tap(JOY_BUTTON_DPAD_LEFT); p.mana = p.max_mana; await tap(JOY_BUTTON_DPAD_RIGHT); check(p.powers[2].wait > 0 and p.powers[3].wait > 0, "D-pad left and right cast")
	await tap(JOY_BUTTON_DPAD_DOWN); check(game.menus.tab.sheet == "map" and game.mode == "sheet", "D-pad down opens the map")
	await tap(JOY_BUTTON_START); game.menus.tab.sheet = "bag"
	await tap(JOY_BUTTON_RIGHT_STICK); check(p.third, "R3 shows you from behind"); await tap(JOY_BUTTON_RIGHT_STICK)
	p.hp = 30.0
	await tap(JOY_BUTTON_Y); check(p.flasks == 1, "Y drinks")
	p.position = Vector3(0, 0.05, 2); p.rotation = Vector3.ZERO; p.head.rotation = Vector3.ZERO; p.velocity = Vector3.ZERO
	game.add_pickup("tome", "meteor", Vector3.ZERO)
	await ticks(3)
	await snap("pad_tome")
	await tap(JOY_BUTTON_X); check(p.powers[2].id == "gale" and p.book.size() == 1 and p.book[0].id == "meteor", "a fifth tome goes into the grimoire")
	game.add_pickup("item", game.D.make_item(3, 0.0, "helm", 2), Vector3.ZERO)
	await ticks(2)
	await tap(JOY_BUTTON_X); check(p.gear.has("helm"), "X equips")
	check(game.hud.names.interact == "X", "prompts show controller buttons")
	await tap(JOY_BUTTON_START)
	check(game.mode == "sheet" and game.menus.tab.sheet == "bag", "Menu opens the inventory")
	await bag()
	await tap(JOY_BUTTON_START); check(game.mode == "play", "and closes it")
	await forge()
	await deep()
	await everywhere()
	await win()
	p.gold = 500
	game.floor_number = 5
	await tap(JOY_BUTTON_X); check(game.mode == "boon" and focused().begins_with(game.D.RELICS[game.boon_offer[0]].name), "X climbs, first relic is selected")
	await tap(JOY_BUTTON_DPAD_RIGHT); var gift: String = game.boon_offer[1]; var had: int = p.relics.get(gift, 0); await tap(JOY_BUTTON_A)
	check(not p.ladder.is_empty(), "then you climb")
	await ticks(330)
	check(game.floor_number == 6 and p.relics.get(gift, 0) == had + 1, "A takes a relic")
	p.phoenix_left = 0; p.stats.erase("r_halo")
	p.hurt_safe = 0; p.take_hit(99999, Vector3.ZERO, false)
	await tap(JOY_BUTTON_A)
	check(game.mode == "dead", "a stray press does not skip the death page")
	await ticks(60)
	await tap(JOY_BUTTON_A); check(game.mode == "hub", "A returns to the hub")
	await file_room()
	var k := InputEventKey.new()
	k.physical_keycode = KEY_W
	k.pressed = true
	send(k); await ticks(2)
	check(game.hud.names.interact == "F" and focused() != "<null>", "a key press switches back to keyboard prompts")
	for f in Save.files(): DirAccess.remove_absolute(f)
	print("RESULT pad: %d passed, %d failed" % [passes, fails])
	quit(1 if fails > 0 or passes < 110 else 0)

func bag() -> void:
	p.bag = [game.D.make_item(9, 0.0, "helm", 3), game.D.make_item(9, 0.0, "boots", 2)]
	game.menus.show_page("sheet", true); await ticks(3)
	var first = p.bag[0]
	await tap(JOY_BUTTON_A); check(p.gear.helm == first, "A wears the selected item")
	p.bag = [game.D.make_item(9, 0.0, "gloves", 0, "", 3), game.D.make_item(9, 0.0, "boots", 0, "", 3)]; game.menus.again(); await ticks(2)
	await tap(JOY_BUTTON_X); check(p.bag.size() == 2 and game.menus.pop != null and focused() == "Equip", "X opens a small menu on the selected item")
	await snap("pad_menu")
	await tap(JOY_BUTTON_B); check(game.menus.pop == null and game.mode == "sheet" and root.gui_get_focus_owner().info == p.bag[0], "B closes it and leaves you on the item")
	await tap(JOY_BUTTON_X); await tap(JOY_BUTTON_DPAD_UP); check(focused().begins_with("Salvage"), "up from the first is the last")
	await tap(JOY_BUTTON_A); check(p.bag.size() == 2 and focused() == "Keep it", "salvaging something rare asks first, with Keep selected")
	await snap("pad_ask")
	await tap(JOY_BUTTON_DPAD_DOWN); await tap(JOY_BUTTON_A); check(p.bag.size() == 1, "and does it on a yes")
	p.bag.append(game.D.make_item(9, 0.0, "boots", 0, "", 2)); var goes = p.bag[0]; game.menus.again(); await ticks(2)
	await tap(JOY_BUTTON_X); await tap(JOY_BUTTON_DPAD_DOWN); await tap(JOY_BUTTON_A); check(game.menus.moving == 0, "Move picks it up")
	await tap(JOY_BUTTON_DPAD_RIGHT); await tap(JOY_BUTTON_A); check(p.bag[1] == goes and game.menus.moving < 0, "A puts it down")
	await snap("pad_bag")
	await tap(JOY_BUTTON_RIGHT_SHOULDER); check(game.menus.tab.sheet == "you" and root.gui_get_focus_owner() != null, "RB reaches the character")
	await tap(JOY_BUTTON_RIGHT_SHOULDER)
	check(game.menus.tab.sheet == "relics" and root.gui_get_focus_owner() != null, "RB reaches the relics")
	await tap(JOY_BUTTON_RIGHT_SHOULDER); check(game.menus.tab.sheet == "grimoire", "and the Grimoire")
	p.runes = ["twin"]; game.menus.show_page("sheet", true); await ticks(3)
	await tap(JOY_BUTTON_DPAD_DOWN); await tap(JOY_BUTTON_A); check(game.menus.rune_slot == 1, "A selects a power")
	for i in 5:
		if root.gui_get_focus_owner().info == "rune:twin": break
		await tap(JOY_BUTTON_DPAD_RIGHT if i == 0 else JOY_BUTTON_DPAD_UP)
	await tap(JOY_BUTTON_A); check(p.powers[1].runes == ["twin"], "A places a rune")
	for i in game.menus.RUN_TABS.size():  # no page may trap the controller
		await tap(JOY_BUTTON_RIGHT_SHOULDER)
	check(game.menus.tab.sheet == "grimoire", "RB goes all the way around")
	while game.menus.tab.sheet != "bag": await tap(JOY_BUTTON_LEFT_SHOULDER)

func forge() -> void:
	var f = game.add_pickup("forge", null, p.position + Vector3(0, 0, -1.5)); p.rotation = Vector3.ZERO; await ticks(3)
	await tap(JOY_BUTTON_X); check(game.mode == "forge" and focused() != "<null>", "X opens the forge")
	p.gold = 5000; game.menus.show_page("forge", true); await ticks(3)
	for i in 8:
		if focused() == "Temper": break
		await tap(JOY_BUTTON_DPAD_RIGHT if i < 2 else JOY_BUTTON_DPAD_DOWN)
	var plus: int = p.gear.weapon.plus; await tap(JOY_BUTTON_A)
	check(p.gear.weapon.plus == plus + 1 and focused() == "Temper", "buying keeps your place")
	await tap(JOY_BUTTON_START); check(game.mode == "play", "Menu leaves the forge")
	game.drop_pickup(f)

var Ui = load("res://scripts/ui.gd")
func fits(where: String) -> void:
	## Do the words stay inside their boxes, and large enough to read?
	check(Ui.drawn > 0 and Ui.notes.is_empty(), "the words fit on %s: %s" % [where, Ui.notes]); Ui.notes = {}

func reach(where: String) -> void:
	## Can the D-pad get to everything on this page that can be selected?
	Ui.notes = {}; Ui.drawn = 0; Ui.watching = true
	await ticks(3)
	fits(where)
	var items: Array = game.menus.page_items().filter(func(b): return b.focus_mode == Control.FOCUS_ALL and b.is_visible_in_tree())
	if items.is_empty(): return
	var start = root.gui_get_focus_owner()
	if start == null: check(false, where + " has a selection"); return
	var been := {start: true}
	var todo := [start]
	while todo:
		var at: Control = todo.pop_back()
		for side in ([SIDE_TOP, SIDE_BOTTOM] if at is Slider else [SIDE_TOP, SIDE_BOTTOM, SIDE_LEFT, SIDE_RIGHT]):
			var next := at.find_valid_focus_neighbor(side)
			if next != null and not been.has(next): been[next] = true; todo.append(next)
	var lost: Array = items.filter(func(b): return not been.has(b)).map(func(b): return b.title if b is Button and b.title != "" else str(b.position))
	check(lost.is_empty(), "the D-pad reaches everything on %s: %d things, not %s" % [where, items.size(), lost])

func everywhere() -> void:
	## Every page, full of things.
	var was: Dictionary = p.relics.duplicate(); var bag_was: Array = p.bag.duplicate(); var gold_was: int = p.gold; var floor_was: int = game.floor_number
	game.floor_number = 26; p.gold = 9999
	for id in game.D.RELICS: p.relics[id] = 2
	for i in 14: p.bag.append(game.D.make_item(9, 1.0))
	p.bag = p.bag.slice(0, p.BAG_SIZE); p.runes = ["twin", "fire", "giant"]; p.book = game.D.POWERS.keys().slice(4, 20).map(func(id): return {id = id, level = 3, wait = 0.0, runes = []}); game.changes = ["ice", "brutal"]; game.scars = ["limp"]; game.pains = ["dry"]
	p.refresh(); game.deep.arrive(); game.deep.settle()
	for t in game.menus.tabs_of_run():
		game.menus.tab.sheet = t[0]; game.set_mode("sheet"); game.menus.show_page("sheet", true)
		if t[0] == "secrets": for id in game.deep.ORDER: game.menus.secret = id; game.menus.show_page("sheet", true); await reach("secrets, " + id)
		elif t[0] == "you": for part in ["stats", "effects", "now"]: game.menus.part = part; game.menus.show_page("sheet", true); await reach("character, " + part)
		else: await reach(t[0])
	game.boon_offer = game.D.roll_relics(1.0); game.next_ladder = {danger = 1, hidden = false, scar = "", prize = "none", changes = ["ice"]}
	for mode in ["boon", "forge"]: game.set_mode(mode); await reach(mode)
	var had: Dictionary = p.relics.duplicate(); var all: Array = game.D.RELICS.keys()
	for id in all: p.relics[id] = 2
	p.refresh(); Ui.notes = {}; Ui.drawn = 0; Ui.watching = true
	for i in range(0, all.size(), 3): game.boon_offer = all.slice(i, i + 3); game.set_mode("boon"); game.menus.show_page("boon", true); await ticks(2)
	fits("every relic's card"); p.relics = had; p.refresh()
	for id in ["campfire", "wheel", "home", "suffering"]:
		game.set_mode("play"); game.use(game.add_pickup("event", id, p.position + Vector3(0, 0, -2)), 0); await reach(id); game.menus.leave_event(false)
	game.set_mode("play"); p.relics = was; p.bag = bag_was; p.gold = gold_was; game.changes = []; game.scars = []; game.pains = []; game.floor_number = floor_was; p.runes = []; p.book = []; p.refresh()

func file_room() -> void:
	## Three files, and the one in the middle goes, with nothing but the controller.
	for n in 3: game.Save.new(n + 1).write()
	game.set_mode("files"); await reach("save files")
	for i in 3: await tap(JOY_BUTTON_DPAD_LEFT)
	check(focused() == "I", "left leads to the first file: " + focused())
	await tap(JOY_BUTTON_DPAD_RIGHT); await tap(JOY_BUTTON_DPAD_DOWN); check(focused() == "Delete", "down from file II")
	await tap(JOY_BUTTON_DPAD_DOWN); check(focused() == "Back", "then Back"); await tap(JOY_BUTTON_DPAD_UP); check(focused() == "Delete", "and up again")
	await tap(JOY_BUTTON_DPAD_RIGHT); check(focused() == "Delete", "from one Delete to the next")
	await tap(JOY_BUTTON_DPAD_UP); check(focused() == "II", "file II")
	await tap(JOY_BUTTON_X); check(game.menus.doomed == 2 and focused() == "Keep", "X asks about the file you are on"); await reach("the question")
	await tap(JOY_BUTTON_DPAD_LEFT); check(focused() == "Delete it", "left of Keep"); await tap(JOY_BUTTON_A)
	check(not game.Save.exists(2) and game.Save.exists(1) and game.Save.exists(3), "and only that one is gone"); await reach("two files")
	for t in game.menus.HUB_TABS + [["climb"]]: game.menus.tab.hub = t[0]; game.set_mode("hub"); game.menus.show_page("hub", true); await reach("camp, " + t[0])
	game.set_mode("setup"); await reach("options"); game.set_mode("title"); await reach("title")

func deep() -> void:
	## The secrets page and the domain, with nothing but the controller.
	var floor_was: int = game.floor_number
	game.floor_number = 26; game.deep.arrive(); game.deep.settle()
	game.deep.state.choices = ["quick", "wages", "late"]; game.deep.state.broken = []
	p.bag = [game.D.make_item(9, 0.0, "weapon", 0, "", 1)]
	game.menus.tab.sheet = "secrets"; game.menus.secret = "forms"; game.set_mode("sheet"); await ticks(3)
	check(focused() != "<null>", "the secrets page has a selection")
	for id in game.deep.ORDER:
		game.menus.secret = id; game.menus.show_page("sheet", true); await ticks(3)
		await tap(JOY_BUTTON_DPAD_RIGHT)
		check(root.gui_get_focus_owner() != null and root.gui_get_focus_owner().global_position.x > 350.0, "right goes into the page of %s" % id)
		await snap("pad_" + id)
	await tap(JOY_BUTTON_A); check(game.deep.state.broken.size() == 1, "A breaks a law")
	game.menus.secret = "forms"; game.set_mode("sheet"); await ticks(3)
	await tap(JOY_BUTTON_DPAD_RIGHT)
	var before := JSON.stringify(game.deep.state.forms); await tap(JOY_BUTTON_A)
	check(JSON.stringify(game.deep.state.forms) != before, "A changes a step")
	await tap(JOY_BUTTON_X); check(JSON.stringify(game.deep.state.forms) == before, "X changes it back")
	await tap(JOY_BUTTON_START); check(game.mode == "play", "and Menu closes it")
	game.deep.state.charge = 100.0; game.deep.state.price = "eye"; p.act = "ready"
	var foe = game.spawn_enemy("husk", p.position + Vector3(0, 0, -6)); foe.state = "rest"; foe.timer = 99.0
	var flasks: int = p.flasks
	await axis(JOY_AXIS_TRIGGER_LEFT, 1.0); await ticks(3); await tap(JOY_BUTTON_Y); await axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	check(not game.deep.place.is_empty() and p.flasks == flasks, "LT and Y open the domain, and drink nothing")
	game.kill_enemy(foe, "none")
	game.deep.close(); game.floor_number = floor_was
	game.secret_state = preload("res://scripts/secrets.gd").fresh(); game.menus.tab.sheet = "bag"
	p.refresh()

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

