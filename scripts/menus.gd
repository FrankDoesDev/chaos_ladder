extends Control
## Every page outside the fight. Pages are laid out on a 1280 x 720 stage.

const D := preload("res://scripts/data.gd")
const Ui := preload("res://scripts/ui.gd")
const Slab := preload("res://scripts/slab.gd")
const Plate := preload("res://scripts/plate.gd")

const HUB_TABS := [["climb", "Climb", "climb"], ["arts", "Arts", "blade"], ["altar", "Altar", "echoes"]]
const RUN_TABS := [["bag", "Inventory", "backpack"], ["grimoire", "Grimoire", "tome"], ["arts", "Arts", "blade"], ["options", "Options", "settings"]]
const TECHNIQUE_ART := {whirl = "blade_spirits", riposte = "parry", triple_jump = "low_gravity", big_plunge = "meteor", split_return = "guard",
	more_dash = "move", overflow = "cooldown", wolf_pair = "spirit_wolf", sword_light = "blade_wave"}
const CLASS_TINT := {swordsman = Color(0.95, 0.75, 0.45), spellblade = Color(0.6, 0.7, 1.0), caller = Color(0.45, 0.9, 0.8), vanguard = Color(0.95, 0.5, 0.4)}
const HUB_ART := {vitality = "health", edge = "temper", fortune = "fortune", focus = "focus", satchel = "satchel"}

var game
var page: Control = null
var stage: Control
var page_mode := ""
var page_ready := true   # false while a page ignores the controller
var tab := {hub = "climb", sheet = "bag"}
var picked := "swordsman"
var start_at = null      # what a controller selects first
var hot = null           # the slab under the pointer or selection

func _ready() -> void:
	Ui.setup()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

# --- Navigation ---

func _input(event: InputEvent) -> void:
	if page == null:
		return
	if page_mode in tab:
		var step := int(event.is_action_pressed("power_2")) - int(event.is_action_pressed("power_1"))
		if step != 0:
			var ids := tabs().map(func(t): return t[0])
			tab[page_mode] = ids[posmod(ids.find(tab[page_mode]) + step, ids.size())]
			game.fx.sound("swing", 1.8)
			show_page(page_mode, true)
			return
	# The first press only wakes the menu, unless nothing here can be selected.
	if game.hud.is_pad_event(event) and page_ready and get_viewport().gui_get_focus_owner() == null:
		focus_start()
		if get_viewport().gui_get_focus_owner() != null:
			get_viewport().set_input_as_handled()
			return
	if is_instance_valid(hot) and hot != null and hot.alt.is_valid():
		var right: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed and hot.is_hovered()
		if right or (event is InputEventJoypadButton and event.is_action_pressed("interact")):
			hot.alt.call()

func tabs() -> Array:
	return HUB_TABS if page_mode == "hub" else RUN_TABS

func page_items() -> Array:
	return page.find_children("*", "Control", true, false).filter(func(c): return c is Button or c is Slider)

func focus_page(index: int) -> void:
	var items := page_items()
	# If that one is greyed out now, step back to one that works, else forward.
	index = clampi(index, 0, items.size() - 1)
	for i in range(index, -1, -1) + range(index + 1, items.size()):
		if items[i].focus_mode == Control.FOCUS_ALL:
			items[i].grab_focus()
			return

func show_page(mode: String, fresh := false) -> void:
	# Buying something rebuilds the page: keep the controller's place in it.
	var keep := -1
	if page != null and mode == page_mode and not fresh:
		var now := get_viewport().gui_get_focus_owner()
		if now != null: keep = page_items().find(now)
	page_mode = mode
	page_ready = mode != "dead"
	hot = null
	start_at = null
	if page != null:
		remove_child(page)
		page.queue_free()
		page = null
	if mode == "play":
		return
	page = ColorRect.new()
	page.color = Color(0.02, 0.018, 0.035, 0.5 if mode == "hub" else 0.82)
	add_child(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage = Control.new()
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(stage)
	stage.set_anchors_preset(Control.PRESET_CENTER)
	stage.offset_left = -640
	stage.offset_right = 640
	stage.offset_top = -360
	stage.offset_bottom = 360
	var first: Control = null
	match mode:
		"hub", "sheet":
			tab_bar()
			first = {climb = climb_page, arts = arts_page, altar = altar_page, bag = bag_page, grimoire = grimoire_page, options = options_page}[tab[mode]].call()
		"boon": first = boon_page()
		"dead": first = dead_page()
	if mode == "dead":
		# A moment's wait, so that a panicked jump does not skip this page.
		var shown := page
		await get_tree().create_timer(0.7).timeout
		if page != shown: return
		page_ready = true
	start_at = first
	if not game.hud.pad:
		return
	if keep >= 0: focus_page(keep)
	else: focus_start()

func focus_start() -> void:
	if is_instance_valid(start_at) and start_at != null and start_at.focus_mode == Control.FOCUS_ALL: start_at.grab_focus()
	else: focus_page(0)

func again() -> void:
	show_page(page_mode)

# --- Parts ---

func paint(r: Rect2, how: Callable) -> void:
	var p := Plate.new()
	p.position = r.position
	p.size = r.size
	p.paint = how
	stage.add_child(p)

func panel(r: Rect2, heading := "", trim := Ui.GOLD) -> void:
	paint(r, func(c):
		Ui.panel(c, Rect2(Vector2.ZERO, r.size), trim)
		if heading != "":
			Ui.text(c, Vector2(r.size.x / 2, 34), heading, 19, Ui.BRIGHT, Ui.cinzel, 1)
			Ui.divider(c, Vector2(r.size.x / 2, 49), r.size.x * 0.4, trim))

func slab(look: String, r: Rect2, props: Dictionary, run := Callable(), enabled := true) -> Button:
	var b := Slab.new()
	b.look = look
	for k in props: b.set(k, props[k])
	b.disabled = not enabled
	b.position = r.position
	b.size = r.size
	b.mouse_entered.connect(func(): hot = b)
	b.focus_entered.connect(func(): hot = b)
	if run.is_valid(): b.pressed.connect(run)
	stage.add_child(b)
	return b

func heading(big: String, small: String) -> void:
	paint(Rect2(0, 0, 1280, 120), func(c):
		Ui.text(c, Vector2(640, 62), big, 44, Ui.BRIGHT, Ui.cinzel, 1)
		Ui.divider(c, Vector2(640, 82), 330)
		Ui.text(c, Vector2(640, 110), small, 18, Ui.PARCHMENT, null, 1))

func hints(list: Array) -> void:
	## A row of [button, meaning] along the bottom.
	paint(Rect2(0, 680, 1280, 34), func(c):
		var wide := 0.0
		for h in list: wide += maxf(Ui.width_of(h[0], 14, Ui.bold) + 14, 24) + Ui.width_of(h[1], 16) + 34
		var x := 640 - wide / 2
		for h in list:
			x += Ui.keycap(c, Vector2(x, 17), h[0]) + 8
			Ui.text(c, Vector2(x, 23), h[1], 16)
			x += Ui.width_of(h[1], 16) + 26)

func tab_bar() -> void:
	var list := tabs()
	var wide := 190.0
	var x := 640 - (list.size() * (wide + 12) - 12) / 2
	var y := 100.0 if page_mode == "hub" else 28.0
	if page_mode == "hub":
		paint(Rect2(0, 0, 1280, 90), func(c):
			Ui.text(c, Vector2(640, 64), "Chaos Ladder", 52, Ui.BRIGHT, Ui.cinzel, 1)
			Ui.divider(c, Vector2(640, 84), 330))
	paint(Rect2(0, y, 1280, 44), func(c):
		Ui.keycap(c, Vector2(x - 48, 22), game.hud.names.power_1)
		Ui.keycap(c, Vector2(1280 - x + 20, 22), game.hud.names.power_2))
	for i in list.size():
		var t: Array = list[i]
		var b := slab("tab", Rect2(x + i * (wide + 12), y, wide, 44), {title = t[1], art = t[2], picked = tab[page_mode] == t[0]},
			func(): tab[page_mode] = t[0]; show_page(page_mode, true))
		b.focus_mode = Control.FOCUS_NONE  # controllers use the shoulder buttons

# --- Foot of the ladder ---

func climb_page() -> Control:
	var cards := []
	var chosen: Button = null
	for i in D.CLASSES.size():
		var id: String = D.CLASSES.keys()[i]
		var c: Dictionary = D.CLASSES[id]
		var b := slab("card", Rect2(74 + i * 288, 166, 268, 330), {title = c.name, sub = c.text, art = id, tint = CLASS_TINT[id], picked = id == picked,
			lines = [[c.weapon, D.WEAPONS[c.weapon].name], [c.power, D.POWERS[c.power].name]]}, func(): picked = id; again())
		cards.append(b)
		if id == picked: chosen = b
	var save = game.save
	panel(Rect2(74, 528, 340, 118))
	paint(Rect2(74, 528, 340, 118), func(c):
		var rows := [["skull", "Highest floor", save.best_floor], ["climb", "Climbs", save.runs], ["echoes", "Echoes", save.echoes]]
		for i in 3:
			Ui.picture(c, rows[i][0], Rect2(24, 17 + i * 30, 24, 24), Ui.BRIGHT)
			Ui.text(c, Vector2(60, 36 + i * 30), rows[i][1], 18)
			Ui.text(c, Vector2(314, 36 + i * 30), str(rows[i][2]), 20, Ui.BRIGHT, Ui.bold, 2))
	var go := slab("primary", Rect2(470, 540, 340, 84), {title = "Climb"}, func(): game.start_run(picked))
	var leave := slab("button", Rect2(946, 556, 180, 54), {title = "Quit"}, func(): save.write(); get_tree().quit())
	for b in cards: b.focus_neighbor_bottom = b.get_path_to(go)  # never Quit
	go.focus_neighbor_right = go.get_path_to(leave)
	go.focus_neighbor_top = go.get_path_to(chosen)
	leave.focus_neighbor_left = leave.get_path_to(go)
	leave.focus_neighbor_top = leave.get_path_to(cards[3])
	return chosen

func altar_page() -> Control:
	var save = game.save
	panel(Rect2(120, 166, 1040, 490), "The Altar of Echoes", Ui.ECHO.darkened(0.2))
	paint(Rect2(120, 166, 1040, 90), func(c):
		Ui.text(c, Vector2(520, 76), "Every death leaves echoes. What you buy here is yours forever.", 17, Ui.PARCHMENT, null, 1)
		Ui.picture(c, "echoes", Rect2(900, 16, 32, 32), Ui.ECHO)
		Ui.text(c, Vector2(940, 41), str(save.echoes), 26, Ui.PARCHMENT, Ui.bold))
	var first: Button = null
	for i in D.HUB.size():
		var id: String = D.HUB.keys()[i]
		var h: Dictionary = D.HUB[id]
		var at := Vector2(150 + (i % 2) * 500, 266 + int(i / 2.0) * 122)
		if i == 4: at.x = 400
		var b := slab("row", Rect2(at, Vector2(480, 104)), {title = h.name, sub = h.text + " each", art = HUB_ART[id], tint = Ui.ECHO,
			level_text = "Level %d" % save.hub[id], cost = str(save.hub_cost(id)), cost_art = "echoes"},
			func(): save.buy(id); game.fx.sound("level"); again(), save.echoes >= save.hub_cost(id))
		if first == null and not b.disabled: first = b
	return first

func arts_page() -> Control:
	var top := 158.0 if page_mode == "hub" else 86.0
	var save = game.save
	var first: Button = null
	for i in D.ARTS.size():
		var id: String = D.ARTS.keys()[i]
		var a: Dictionary = D.ARTS[id]
		var r := Rect2(90, top + i * 91, 1100, 82)
		panel(r)
		paint(r, func(c):
			var mine: Dictionary = save.arts[id]
			Ui.medallion(c, Vector2(48, 41), 28, id, Ui.BRIGHT)
			Ui.text(c, Vector2(92, 36), a.name, 22, Ui.PARCHMENT, Ui.cinzel)
			Ui.text(c, Vector2(92, 60), "Grows when you " + a.how, 15, Ui.DIM)
			Ui.text(c, Vector2(388, 50), str(mine.level), 34, Ui.BRIGHT, Ui.cinzel, 1)
			Ui.gauge(c, Rect2(430, 24, 260, 12), mine.xp / save.xp_needed(mine.level), Color(0.85, 0.65, 0.25))
			Ui.text(c, Vector2(430, 62), "Each level: " + ", ".join(D.describe(a.mods)), 14, Ui.PARCHMENT, null, 0, 300)
			Ui.text(c, Vector2(388, 70), "Level", 13, Ui.DIM, null, 1))
		var owned := D.TECHNIQUES.filter(func(t): return t[0] == id)
		for j in owned.size():
			var t: Array = owned[j]
			var known: bool = save.arts[id].level >= t[1]
			var at := Vector2(850 + j * 112, r.position.y + 6)
			var b := slab("node", Rect2(at, Vector2(56, 56)), {art = TECHNIQUE_ART[t[4]], picked = known, info = t})
			paint(Rect2(at + Vector2(-26, 56), Vector2(108, 20)), func(c): Ui.text(c, Vector2(54, 13), "Unlocked" if known else "Level %d" % t[1], 13, Ui.BRIGHT if known else Ui.DIM, Ui.bold, 1))
			if first == null: first = b
	var bottom := top + 5 * 91 + 2
	panel(Rect2(90, bottom, 1100, 56))
	paint(Rect2(90, bottom, 1100, 56), func(c):
		if is_instance_valid(hot) and hot != null and hot.info is Array:
			Ui.text(c, Vector2(26, 35), hot.info[2], 20, Ui.BRIGHT, Ui.cinzel)
			Ui.text(c, Vector2(44 + Ui.width_of(hot.info[2], 20, Ui.cinzel), 35), hot.info[3], 18)
		else:
			Ui.text(c, Vector2(550, 35), "Techniques are new sword moves. Select one to read it.", 17, Ui.DIM, null, 1))
	if page_mode == "sheet": hints([[game.hud.names.sheet, "Back to the climb"]])
	return first

# --- During a climb ---

func bag_page() -> Control:
	var p = game.player
	panel(Rect2(60, 90, 330, 580), "Worn")
	var slots := ["weapon", "helm", "chest", "boots", "ring"]
	for i in slots.size():
		var item = p.gear.get(slots[i])
		var r := Rect2(84, 156 + i * 78, 68, 68)
		if item == null:
			slab("slot", r, {art = "longsword" if i == 0 else slots[i], empty = true})
		else:
			slab("slot", r, slot_props(item, false))
		paint(Rect2(164, r.position.y, 214, 68), func(c):
			if item == null:
				Ui.text(c, Vector2(0, 40), slots[i].capitalize() + ": empty", 16, Ui.DIM)
			else:
				Ui.text(c, Vector2(0, 30), game.hud.item_name(item), 18, D.RARITIES[item.rarity].color, Ui.bold, 0, 210)
				Ui.text(c, Vector2(0, 52), "%s %s" % [D.RARITIES[item.rarity].name, slots[i]], 14, Ui.DIM))
	paint(Rect2(60, 548, 330, 116), func(c):
		Ui.divider(c, Vector2(165, 8), 130)
		var rows := [["damage", "Cut", p.cut_power()], ["spell", "Power", p.magic_power()], ["health", "Health", p.max_hp], ["armor", "Armor", p.s("armor")]]
		for i in 4:
			var at := Vector2(26 + (i % 2) * 150, 26 + int(i / 2.0) * 42)
			Ui.picture(c, rows[i][0], Rect2(at, Vector2(28, 28)), Ui.BRIGHT)
			Ui.text(c, at + Vector2(36, 21), rows[i][1], 16, Ui.DIM)
			Ui.text(c, at + Vector2(128, 21), "%.0f" % rows[i][2], 19, Ui.PARCHMENT, Ui.bold, 2))
	panel(Rect2(410, 90, 460, 580), "Bag   %d / %d" % [p.bag.size(), p.BAG_SIZE])
	var first: Button = null
	for i in p.BAG_SIZE:
		var r := Rect2(434 + (i % 5) * 84, 160 + int(i / 5.0) * 84, 76, 76)
		var b: Button
		if i < p.bag.size():
			b = slab("slot", r, slot_props(p.bag[i], true), func(): p.equip_from_bag(i); game.fx.sound("pickup"); again())
			b.alt = func(): game.scrap(i); again()
		else:
			b = slab("slot", r, {empty = true})
		if first == null: first = b
	paint(Rect2(410, 500, 460, 160), func(c):
		Ui.divider(c, Vector2(230, 14), 190)
		Ui.picture(c, "golden", Rect2(150, 34, 34, 34), Ui.BRIGHT)
		Ui.text(c, Vector2(194, 60), "%d gold" % p.gold, 23, Ui.BRIGHT, Ui.bold)
		Ui.wrap(c, Vector2(40, 88), "A green arrow marks something likely stronger than what you wear." if p.bag else "Your bag is empty. Loot from chests and fallen enemies lands here.", 380, 16, Ui.DIM, true))
	panel(Rect2(890, 90, 330, 580), "Details")
	paint(Rect2(890, 90, 330, 580), func(c):
		var item = hot.info if is_instance_valid(hot) and hot != null else null
		if not item is Dictionary:
			Ui.wrap(c, Vector2(40, 250), "Select an item to see what it does.", 250, 18, Ui.DIM, true)
			return
		var y := item_sheet(c, item, 74, 330)
		var worn = p.gear.get(item.slot)
		if worn != null and worn != item:
			Ui.divider(c, Vector2(165, y + 12), 130)
			Ui.text(c, Vector2(165, y + 42), "Compared with what you wear", 15, Ui.DIM, null, 1)
			y += 52
			for row in compare(item, worn):
				Ui.text(c, Vector2(40, y + 18), row[0], 16)
				Ui.text(c, Vector2(290, y + 18), row[1], 17, Ui.GOOD if row[2] else Color(1, 0.45, 0.4), Ui.bold, 2)
				y += 22)
	var n: Dictionary = game.hud.names
	hints([[n.confirm, "Wear"], [n.scrap, "Scrap for gold"], [n.sheet, "Back to the climb"]])
	return first

func slot_props(item: Dictionary, in_bag: bool) -> Dictionary:
	return {art = D.item_icon(item), tint = D.RARITIES[item.rarity].color, rarity = item.rarity, info = item, level_text = "+%d" % item.plus if item.plus > 0 else "",
		better = in_bag and D.item_worth(item) > D.item_worth(game.player.gear.get(item.slot)) * 1.02}

func item_sheet(c: CanvasItem, item: Dictionary, y: float, wide: float) -> float:
	var tier: Dictionary = D.RARITIES[item.rarity]
	Ui.medallion(c, Vector2(wide / 2, y + 44), 40, D.item_icon(item), tier.color.lightened(0.15), tier.color)
	Ui.text(c, Vector2(wide / 2, y + 116), game.hud.item_name(item), 21, tier.color, Ui.cinzel, 1, wide - 40)
	Ui.gems(c, Vector2(wide / 2, y + 134), item.rarity, tier.color)
	Ui.text(c, Vector2(wide / 2, y + 160), "%s %s from floor %d" % [tier.name, D.WEAPONS[item.type].name.to_lower() if item.slot == "weapon" else item.slot, item.level], 15, Ui.DIM, null, 1)
	y += 176
	for l in game.hud.item_lines(item):
		y += Ui.wrap(c, Vector2(40, y), l, wide - 80, 17, Ui.PARCHMENT if l != item.unique else Color(1, 0.75, 0.35)) + 3
	return y

func compare(a: Dictionary, b: Dictionary) -> Array:
	var out := []
	if a.slot == "weapon":
		var dps := func(w): return w.damage * (1.0 + 0.08 * w.plus) / D.WEAPONS[w.type].time
		var d: float = dps.call(a) - dps.call(b)
		if absf(d) >= 0.5: out.append(["Damage a second", "%+.0f" % d, d > 0])
	for k in D.STATS:
		var d: float = a.mods.get(k, 0.0) - b.mods.get(k, 0.0)
		if absf(d) > 0.004: out.append([D.STATS[k][0], ("%+.0f%%" % (d * 100)) if D.STATS[k][1] else "%+.0f" % d, d > 0])
	return out.slice(0, 8)

func grimoire_page() -> Control:
	var p = game.player
	panel(Rect2(60, 90, 370, 580), "Powers")
	for i in 2:
		var power = p.powers[i]
		var r := Rect2(80, 156 + i * 128, 330, 116)
		paint(r, func(c):
			Ui.fill(c, Rect2(Vector2.ZERO, r.size), 9, Ui.WELL, Ui.WELL)
			if power == null:
				Ui.text(c, Vector2(165, 64), "Empty. Find a tome.", 17, Ui.DIM, null, 1)
				return
			var info: Dictionary = D.POWERS[power.id]
			Ui.medallion(c, Vector2(50, 58), 32, power.id, info.color)
			Ui.text(c, Vector2(98, 32), info.name, 18, info.color, Ui.cinzel, 0, 170)
			Ui.wrap(c, Vector2(98, 38), info.text, 220, 15)
			Ui.text(c, Vector2(98, 102), "Level %d   %d mana   %.0fs" % [power.level, info.cost, info.cooldown], 14, Ui.DIM)
			Ui.keycap(c, Vector2(292 - (12 if game.hud.pad else 0), 24), [game.hud.names.power_1, game.hud.names.power_2][i]))
	paint(Rect2(60, 420, 370, 250), func(c):
		Ui.text(c, Vector2(185, 22), "This floor", 19, Ui.BRIGHT, Ui.cinzel, 1)
		Ui.divider(c, Vector2(185, 36), 140)
		if game.changes.is_empty(): Ui.text(c, Vector2(185, 74), "The tower is quiet here.", 16, Ui.DIM, null, 1)
		for i in game.changes.size():
			var ch: Dictionary = D.CHANGES[game.changes[i]]
			Ui.picture(c, game.changes[i], Rect2(24, 52 + i * 46, 32, 32), Color(1, 0.8, 0.55))
			Ui.text(c, Vector2(68, 66 + i * 46), ch.name, 17, Ui.PARCHMENT, Ui.bold)
			Ui.text(c, Vector2(68, 84 + i * 46), ch.text, 14, Ui.DIM, null, 0, 280))
	panel(Rect2(450, 90, 330, 580), "Boons   %d" % p.boons.size())
	var seen := {}
	for b in p.boons:
		if not seen.has(b.name): seen[b.name] = {count = 0, best = 0, mods = {}, art = b.mods.keys()[0]}
		var e: Dictionary = seen[b.name]
		e.count += 1
		e.best = maxi(e.best, b.rarity)
		for k in b.mods: e.mods[k] = e.mods.get(k, 0.0) + b.mods[k]
	paint(Rect2(450, 90, 330, 580), func(c):
		if seen.is_empty(): Ui.wrap(c, Vector2(40, 250), "You choose a boon each time you ascend.", 250, 18, Ui.DIM, true)
		var i := 0
		for n in seen:
			var e: Dictionary = seen[n]
			var tint: Color = D.RARITIES[e.best].color
			Ui.picture(c, e.art, Rect2(22, 66 + i * 36, 26, 26), tint)
			Ui.text(c, Vector2(58, 78 + i * 36), n + (" x%d" % e.count if e.count > 1 else ""), 15, tint, Ui.bold)
			Ui.text(c, Vector2(58, 94 + i * 36), ", ".join(D.describe(e.mods)), 13, Ui.PARCHMENT, null, 0, 250)
			i += 1)
	panel(Rect2(800, 90, 420, 580), "Elements")
	paint(Rect2(800, 90, 420, 580), func(c):
		Ui.wrap(c, Vector2(30, 60), "Return a bolt or cut a brazier to charge your blade. Two different elements on one enemy react:", 360, 16, Ui.PARCHMENT, true)
		var i := 0
		for key in D.REACTIONS:
			var re: Dictionary = D.REACTIONS[key]
			var pair: PackedStringArray = key.split("+")
			var y := 128 + i * 72
			Ui.fill(c, Rect2(20, y, 380, 64), 8, Ui.WELL, Ui.WELL)
			for j in 2: Ui.picture(c, pair[j], Rect2(32 + j * 42, y + 16, 32, 32), D.ELEMENTS[pair[j]].color)
			Ui.text(c, Vector2(126, y + 27), re.name, 17, re.color, Ui.cinzel)
			Ui.text(c, Vector2(126, y + 49), re.text, 15, Ui.PARCHMENT, null, 0, 262)
			i += 1)
	hints([[game.hud.names.sheet, "Back to the climb"]])
	return null

func options_page() -> Control:
	var n: Dictionary = game.hud.names
	panel(Rect2(140, 90, 560, 580), "Controls")
	paint(Rect2(140, 90, 560, 580), func(c):
		var rows := [[n.attack, "Cut. Keep holding for a charged cut"], [n.guard, "Guard. Tap just in time to parry"], [n.jump, "Jump, jump again in the air, kick off walls"],
			[n.dash, "Dash. Cut during it to thrust"], [n.slide, "Slide. Cut during it to throw enemies up"], [n.slide, "In the air: plunge"],
			[n.power_1 + "  " + n.power_2, "Powers"], [n.flask, "Healing flask"], [n.interact, "Take, climb"], [n.interact_2, "Wear at once"]]
		for i in rows.size():
			Ui.keycap(c, Vector2(34, 84 + i * 46), rows[i][0], 16)
			Ui.text(c, Vector2(180, 90 + i * 46), rows[i][1], 18, Ui.PARCHMENT, null, 0, 350))
	panel(Rect2(740, 90, 400, 580), "Options")
	var first := speed_slider(Vector2(780, 170), "Mouse speed", "sensitivity")
	speed_slider(Vector2(780, 250), "Stick speed", "stick_speed")
	slab("primary", Rect2(790, 400, 300, 64), {title = "Keep climbing"}, func(): game.save.write(); game.set_mode("play"))
	slab("button", Rect2(790, 560, 300, 54), {title = "Give up this climb"}, func(): game.die())
	hints([[n.sheet, "Back to the climb"]])
	return first

func speed_slider(at: Vector2, words: String, setting: String) -> Control:
	var slider := HSlider.new()
	paint(Rect2(at, Vector2(320, 30)), func(c):
		Ui.text(c, Vector2(0, 20), words, 19)
		Ui.text(c, Vector2(320, 20), "%.1f" % slider.value, 19, Ui.BRIGHT, Ui.bold, 2)
		if slider.has_focus(): Ui.diamond(c, Vector2(-16, 14), 6, Ui.BRIGHT))
	slider.min_value = 0.2
	slider.max_value = 3.0
	slider.step = 0.1
	slider.position = at + Vector2(0, 34)
	slider.size = Vector2(320, 24)
	var groove := StyleBoxFlat.new()
	groove.bg_color = Ui.WELL
	groove.border_color = Ui.GOLD
	groove.set_border_width_all(2)
	groove.set_corner_radius_all(4)
	groove.content_margin_top = 6
	groove.content_margin_bottom = 6
	var full := groove.duplicate()
	full.bg_color = Color(0.75, 0.52, 0.22)
	slider.add_theme_stylebox_override("slider", groove)
	slider.add_theme_stylebox_override("grabber_area", full)
	slider.add_theme_stylebox_override("grabber_area_highlight", full)
	stage.add_child(slider)
	slider.value = game.save.get(setting)
	slider.value_changed.connect(func(v): game.save.set(setting, v))
	return slider

func boon_page() -> Control:
	var p = game.player
	heading("Ascend", "The tower offers one gift before floor %d" % (game.floor_number + 1))
	var first: Button = null
	for i in game.boon_offer.size():
		var b: Dictionary = game.boon_offer[i]
		var r: Dictionary = D.RARITIES[b.rarity]
		var card := slab("card", Rect2(225 + i * 288, 140, 254, 290), {title = b.name, sub = r.name, rarity = b.rarity, tint = r.color, art = b.mods.keys()[0], lines = Array(D.describe(b.mods))}, func(): game.take_boon(i))
		if first == null: first = card
	paint(Rect2(0, 440, 1280, 60), func(c):
		if game.next_changes.is_empty(): return
		var wide := 0.0
		for id in game.next_changes: wide += Ui.width_of(D.CHANGES[id].name, 17, Ui.bold) + 60
		var x := 640 - wide / 2
		for id in game.next_changes:
			Ui.picture(c, id, Rect2(x, 14, 28, 28), Color(1, 0.8, 0.55))
			Ui.text(c, Vector2(x + 36, 34), D.CHANGES[id].name, 17, Color(1, 0.8, 0.55), Ui.bold)
			x += Ui.width_of(D.CHANGES[id].name, 17, Ui.bold) + 60)
	panel(Rect2(60, 500, 1160, 170), "The Forge")
	paint(Rect2(60, 500, 1160, 60), func(c):
		Ui.picture(c, "golden", Rect2(1010, 16, 28, 28), Ui.BRIGHT)
		Ui.text(c, Vector2(1046, 38), str(p.gold), 23, Ui.BRIGHT, Ui.bold))
	var w: Dictionary = p.gear.weapon
	var next: float = p.cut_power() * (1.0 + 0.08 * (w.plus + 1)) / (1.0 + 0.08 * w.plus)
	var wares := [["temper", "Temper weapon", "Cut damage %.0f to %.0f" % [p.cut_power(), next], "temper", true],
		["flask", "Healing flask", "You carry %d" % p.flasks, "flask", true],
		["heal", "Rest", "Health %d of %d" % [ceili(p.hp), p.max_hp], "health", p.hp < p.max_hp]]
	for i in 3:
		var g: Array = wares[i]
		slab("row", Rect2(84 + i * 376, 566, 360, 84), {title = g[1], sub = g[2], art = g[3], tint = Ui.BRIGHT, cost = str(game.price(g[0])), cost_art = "golden"},
			func(): game.buy(g[0]); again(), g[4] and p.gold >= game.price(g[0]))
	return first

func dead_page() -> Control:
	var save = game.save
	panel(Rect2(340, 60, 600, 600), "", Ui.BLOOD.lightened(0.15))
	paint(Rect2(340, 60, 600, 600), func(c):
		Ui.medallion(c, Vector2(300, 74), 46, "skull", Color(1, 0.5, 0.45), Ui.BLOOD.lightened(0.2))
		Ui.text(c, Vector2(300, 172), "You fell", 42, Color(1, 0.5, 0.42), Ui.cinzel, 1)
		Ui.text(c, Vector2(300, 202), "on floor %d, after %d:%02d" % [game.floor_number, int(game.run_time / 60), int(game.run_time) % 60], 19, Ui.PARCHMENT, null, 1)
		Ui.divider(c, Vector2(300, 222), 230, Ui.BLOOD.lightened(0.2))
		var facts := [["Slain", game.kills], ["Parried", game.parries], ["Returned", game.reflects], ["Echoes", "+%d" % game.earned]]
		for i in 4:
			Ui.text(c, Vector2(96 + i * 136, 268), str(facts[i][1]), 30, Ui.ECHO if i == 3 else Ui.BRIGHT, Ui.cinzel, 1)
			Ui.text(c, Vector2(96 + i * 136, 290), facts[i][0], 15, Ui.DIM, null, 1)
		Ui.text(c, Vector2(300, 334), "What you learned stays with you", 17, Ui.PARCHMENT, null, 1)
		for i in D.ARTS.size():
			var id: String = D.ARTS.keys()[i]
			var a: Dictionary = save.arts[id]
			var up: int = a.level - game.art_start[id]
			var y := 352 + i * 31
			Ui.picture(c, id, Rect2(80, y, 24, 24), Ui.BRIGHT)
			Ui.text(c, Vector2(114, y + 19), D.ARTS[id].name, 17)
			Ui.gauge(c, Rect2(230, y + 8, 200, 9), a.xp / save.xp_needed(a.level), Color(0.85, 0.65, 0.25))
			Ui.text(c, Vector2(452, y + 19), "%d" % a.level, 19, Ui.PARCHMENT, Ui.bold)
			if up > 0: Ui.text(c, Vector2(490, y + 19), "+%d" % up, 18, Ui.GOOD, Ui.bold))
	return slab("primary", Rect2(450, 584, 380, 58), {title = "Foot of the ladder"}, func(): tab.hub = "climb"; game.go_to_hub())
