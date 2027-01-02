extends Control
## Every page outside the fight. Pages are laid out on a 1280 x 720 stage.

const LETTERING := preload("res://assets/brand/lettering.png")
const D := preload("res://scripts/data.gd")
const Ui := preload("res://scripts/ui.gd")
const Slab := preload("res://scripts/slab.gd")
const Plate := preload("res://scripts/plate.gd")
const Doll := preload("res://scripts/doll.gd")
const Fx := preload("res://scripts/fx.gd")
const Look := preload("res://scripts/look.gd")
const Rungs := preload("res://scripts/rungs.gd")
const Foot := preload("res://scripts/foot.gd")
const Save := preload("res://scripts/save.gd")

const Wild := preload("res://scripts/wild.gd")
const Events := preload("res://scripts/events.gd")
const Stacks := preload("res://scripts/stacks.gd")
const Pages := preload("res://scripts/pages.gd")
const Feats := preload("res://scripts/feats.gd")

const HUB_TABS := [["records", "Records", "score"], ["feats", "Feats", "prize"], ["relics", "Relics", "relics"], ["wardrobe", "Wardrobe", "wardrobe"], ["arts", "Arts", "blade"], ["altar", "Altar", "echoes"]]
const RUN_TABS := [["bag", "Gear", "backpack"], ["you", "Character", "swordsman"], ["relics", "Relics", "relics"], ["grimoire", "Grimoire", "tome"], ["map", "Map", "map"], ["wardrobe", "Wardrobe", "wardrobe"], ["arts", "Arts", "blade"], ["options", "Options", "settings"]]
const TECHNIQUE_ART := {whirl = "blade_spirits", riposte = "parry", triple_jump = "low_gravity", big_plunge = "meteor", split_return = "guard",
	more_dash = "move", overflow = "cooldown", wolf_pair = "spirit_wolf", sword_light = "blade_wave"}
const NUMERALS := ["", "I", "II", "III"]
const HUB_ART := {vitality = "health", edge = "temper", fortune = "fortune", focus = "focus", satchel = "satchel"}

var game
var page: Control = null
var stage: Control
var page_mode := ""
var page_ready := true   # false while a page ignores the controller
var tab := {hub = "climb", sheet = "bag"}  # "climb" is the ladder itself, without tabs
var doomed := 0          # the save file you were asked about before deleting it
var story := ""          # what your choice in an event led to
var event_list := []     # its choices, made once
var came_from := ""      # what a ladder page selects when you step back to it
var start_at = null      # what a controller selects first
var hot = null           # the slab under the pointer or selection
var dolls := []          # character previews
var rune_slot := 0       # grimoire: which power runes go into
var forge_item = null    # forge: the piece being worked on
var pop: Control = null  # the small menu over an item
var pop_from := 0        # which control it was opened from
var pop_shut := -9       # the physics frame it closed in: that press must not close the page too
var secret := ""         # which of the great secrets you look at
var part := "stats"      # which part of the character page you look at
var effect_page := 0
var moving := -1         # the bag slot you are moving something from

func _ready() -> void:
	Ui.setup()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(dt: float) -> void:
	for doll in dolls:
		doll.pose(dt, null)
		doll.rotation.y += dt * 0.45

# --- Navigation ---

func _input(event: InputEvent) -> void:
	if page == null:
		return
	if holds_back():
		var away: bool = event.is_action_pressed("dash") if event is InputEventJoypadButton else event.is_action_pressed("menu")
		if away or event.is_action_pressed("sheet"):
			game.fx.sound("tick")
			shut(true)
			get_viewport().set_input_as_handled()
			return
		if pop != null:
			if get_viewport().gui_get_focus_owner() == null and game.hud.is_pad_event(event): pop.get_meta("first").grab_focus()
			return
	if page_mode in tab and not on_ladder():
		var step := int(event.is_action_pressed("power_2")) - int(event.is_action_pressed("power_1"))
		if step != 0:
			var ids := tabs().map(func(t): return t[0])
			tab[page_mode] = ids[posmod(ids.find(tab[page_mode]) + step, ids.size())]
			game.fx.sound("tick")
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
			get_viewport().set_input_as_handled()  # or the same press would reach the menu it opens
			hot.alt.call()

func holds_back() -> bool:
	## True while something small is open over the page, and in the moment it closes.
	return pop != null or moving >= 0 or Engine.get_physics_frames() - pop_shut <= 1

func shut(redraw := false) -> void:
	var was := pop_from
	if pop != null: pop.queue_free()
	pop = null
	moving = -1
	pop_shut = Engine.get_physics_frames()
	if redraw:
		hot = null
		again()
		if game.hud.pad: focus_page(was)

func on_ladder() -> bool:
	## The title and the pages that look like it. Something is always selected there.
	return page_mode in ["title", "files", "setup"] or (page_mode == "hub" and tab.hub == "climb")

func back() -> void:
	match page_mode:
		"files":
			if doomed > 0:
				doomed = 0
				show_page("files", true)
			else: game.set_mode("title")
		"setup": game.set_mode("title")
		"hub":
			if tab.hub == "climb": game.leave_file()
			else: camp()

func camp() -> void:
	tab.hub = "climb"
	show_page("hub", true)

func tabs() -> Array:
	return HUB_TABS if page_mode == "hub" else tabs_of_run()

func tabs_of_run() -> Array:
	# The page of secrets is one itself until you have found the first.
	return RUN_TABS.slice(0, 4) + ([["secrets", "Secrets", "hidden"]] if game.deep.state.get("open", []) else []) + RUN_TABS.slice(4)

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
	if pop != null: pop_shut = Engine.get_physics_frames()
	pop = null
	if fresh or mode != page_mode: moving = -1
	page_mode = mode
	page_ready = mode != "dead"
	hot = null
	dolls = []
	start_at = null
	if page != null:
		remove_child(page)
		page.queue_free()
		page = null
	if mode == "play":
		return
	page = ColorRect.new()
	page.color = Color(0.02, 0.018, 0.035, 0.0 if on_ladder() else 0.82)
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
			if not on_ladder(): tab_bar()
			first = {climb = climb_page, records = records_page, arts = arts_page, altar = altar_page, relics = relics_page, map = map_page, wardrobe = wardrobe_page, bag = bag_page, grimoire = grimoire_page, secrets = func(): return Pages.secrets(self), you = func(): return Pages.character(self), feats = func(): return Pages.feats(self), options = options_page}[tab[mode]].call()
		"title": first = title_page()
		"files": first = files_page()
		"setup": first = setup_page()
		"boon": first = boon_page()
		"event": first = event_page()
		"forge": first = forge_page()
		"dead": first = dead_page()
	if mode == "dead":
		# A moment's wait, so that a panicked jump does not skip this page.
		var shown := page
		await get_tree().create_timer(0.7).timeout
		if page != shown: return
		page_ready = true
	start_at = first
	if not game.hud.pad and not on_ladder():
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
	p.set_meta("box", true)   # its words must stay on it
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
	b.mouse_entered.connect(func(): if not game.hud.pad: hot = b; b.notice())   # a page built under a resting pointer must not steal the selection
	b.focus_entered.connect(func(): hot = b; b.notice())
	if run.is_valid(): b.pressed.connect(run)
	stage.add_child(b)
	return b

func news(what: String) -> Dictionary:
	## For a slab about something you may not have looked at yet.
	return {isnew = game.save.any_new(what), seen = func(): game.save.saw(what)}

func tab_has_news(id: String) -> bool:
	match id:
		"bag": return game.player != null and game.player.bag.any(func(it): return it.has("fresh"))
		"grimoire": return game.save.any_new("power:") or game.save.any_new("rune:")
	return {relics = "relic:", feats = "feat:", secrets = "secret:", wardrobe = "style:", arts = "tech:"}.has(id) and game.save.any_new({relics = "relic:", feats = "feat:", secrets = "secret:", wardrobe = "style:", arts = "tech:"}[id])

func any_news() -> bool:
	return tabs_of_run().any(func(t): return tab_has_news(t[0]))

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
	var wide := 120.0 if list.size() > 8 else 136.0 if list.size() > 7 else 150.0 if list.size() > 5 else 176.0
	var x := 640 - (list.size() * (wide + 8) - 8) / 2
	var y := 100.0 if page_mode == "hub" else 28.0
	if page_mode == "hub":
		paint(Rect2(0, 0, 1280, 90), func(c): Ui.text(c, Vector2(640, 68), list.filter(func(t): return t[0] == tab.hub)[0][1], 44, Ui.BRIGHT, Ui.cinzel, 1))
		slab("button", Rect2(40, 32, 132, 44), {title = "Back"}, camp).focus_mode = Control.FOCUS_NONE
		hints([[game.hud.names.back, "Back to the ladder"]])
	paint(Rect2(0, y, 1280, 44), func(c):
		Ui.keycap(c, Vector2(x - 48, 22), game.hud.names.power_1)
		Ui.keycap(c, Vector2(1280 - x + 20, 22), game.hud.names.power_2))
	for i in list.size():
		var t: Array = list[i]
		var b := slab("tab", Rect2(x + i * (wide + 8), y, wide, 44), {title = t[1], art = t[2], picked = tab[page_mode] == t[0], watch = tab_has_news.bind(t[0])},
			func(): tab[page_mode] = t[0]; show_page(page_mode, true))
		b.focus_mode = Control.FOCUS_NONE  # controllers use the shoulder buttons

# --- The title and the foot of the ladder ---

func ladder(top: float, list: Array) -> Button:
	## list: [words, small words, what to do]. Returns the one to select first.
	var l := Rungs.new()
	l.top = top
	stage.add_child(l)
	stage.move_child(l, 0)  # its shade goes below all words
	var first: Button = null
	for i in list.size():
		var b := slab("rung", Rect2(312, top + i * Rungs.GAP - 30, 380, 60), {title = list[i][0], sub = list[i][1]}, func(): came_from = list[i][0]; game.fx.sound("click"); list[i][2].call())
		b.mouse_entered.connect(func(): if not game.hud.pad: b.grab_focus())
		if list[i].size() > 3: b.watch = tab_has_news.bind(list[i][3])
		l.items.append(b)
		if first == null or list[i][0] == came_from: first = b
	for i in list.size():  # all the way around
		l.items[i].focus_neighbor_top = l.items[i].get_path_to(l.items[i - 1])
		l.items[i].focus_neighbor_bottom = l.items[i].get_path_to(l.items[(i + 1) % list.size()])
	if first != null: l.loose[first] = 0.3
	return first

func big_words(words: String, y := 112.0) -> void:
	paint(Rect2(0, 0, 1280, 160), func(c): Ui.text(c, Vector2(308, y), words, 54, Rungs.GOLD, Ui.cinzel))

func title_page() -> Control:
	var last := Save.latest()
	paint(Rect2(0, 0, 1280, 720), func(c):
		c.draw_texture_rect(LETTERING, Rect2(304, 66, 440, 440.0 * LETTERING.get_height() / LETTERING.get_width()), false)
		Ui.text(c, Vector2(312, 286), "Every rung was a sword once.", 21, Ui.PARCHMENT, Ui.cinzel)
		Ui.text(c, Vector2(1256, 700), "Version " + str(ProjectSettings.get_setting("application/config/version")), 14, Color(Ui.PARCHMENT, 0.7), null, 2))
	var list := []
	if last > 0:
		var s = game.save if game.save.slot == last else Save.new(last)
		list.append(["Continue", "File %s, %s" % [NUMERALS[last], whereabouts(s)], func(): game.open_file(last)])
		list.append(["Save files", "", func(): game.set_mode("files")])
	else: list.append(["New game", "", func(): game.open_file(1)])
	list.append(["Options", "", func(): game.set_mode("setup")])
	list.append(["Quit", "", func(): get_tree().quit()])
	return ladder(368, list)

static func floor_of(run: Dictionary) -> int:
	return int(run.floor_number) + (D.Pace.TOP if run.get("endless", false) else 0)

static func whereabouts(save) -> String:
	if save.run: return "on " + D.Pace.floor_name(floor_of(save.run)).to_lower()
	return "best: " + D.Pace.floor_name(save.best_floor).to_lower() if save.best_floor > 0 else "not climbed yet"

static func clock(seconds: float) -> String:
	var m := int(seconds / 60.0)
	return "Under a minute" if m < 1 else "%d min" % m if m < 60 else "%d h %02d min" % [int(m / 60.0), m % 60]

func files_page() -> Control:
	big_words("Save files")
	var way := ladder(632, [["Back", "", back]])
	paint(Rect2(-1200, -600, 3680, 1920), func(c): c.draw_rect(Rect2(0, 0, 3680, 1920), Color(0.03, 0.025, 0.05, 0.55)))
	stage.move_child(stage.get_child(-1), 0)
	var chosen: Button = null
	var below := {}   # file: the button under it
	var last := Save.latest()
	for n in range(1, Save.SLOTS + 1):
		var r := Rect2(300 + (n - 1) * 304, 144, 288, 400)
		var used := Save.exists(n)
		var s = Save.new(n) if used else null
		var props := {title = NUMERALS[n], info = s}
		if used:
			props.sub = whereabouts(s)
			props.sub = props.sub[0].to_upper() + props.sub.substr(1)
			props.lines = ["%d climb%s, best: %s" % [s.runs, "" if s.runs == 1 else "s", D.Pace.floor_name(s.best_floor).to_lower()], clock(s.played) + " played"]
			if doomed == n:
				props.sub = "Delete this file?"
				props.lines = ["This cannot be undone"]
		var b := slab("file", r, props, func(): game.fx.sound("level"); game.open_file(n))
		b.mouse_entered.connect(func(): if not game.hud.pad: b.grab_focus())
		if n == maxi(1, last): chosen = b
		if not used: continue
		var look := Rect2(r.position.x + 46, r.position.y + 68, 196, 206)
		var gear: Dictionary = s.run.kit.gear if s.run else {weapon = D.make_item(1, 0.0, "weapon", 0, D.START.weapon, 0)}
		preview(look, gear, s.run.kit.relics if s.run else {}, s.look)
		paint(look, func(c): Ui.outline(c, Rect2(Vector2.ZERO, look.size), 0, Rungs.GOLD if b.has_focus() else Ui.GOLD, 2))
		if doomed == n:
			var gone := slab("primary", Rect2(r.position.x + 12, 552, 160, 42), {title = "Delete it"}, func(): Save.erase(n); forget(n))
			chosen = slab("button", Rect2(r.position.x + 182, 552, 94, 42), {title = "Keep"}, func(): doomed = 0; show_page("files", true))
			below[b] = chosen
			tie(gone, chosen, "right")
			gone.focus_neighbor_top = gone.get_path_to(b)
			gone.focus_neighbor_bottom = gone.get_path_to(way)
		else:
			var ask := func(): doomed = n; game.fx.sound("tick"); show_page("files", true)
			b.alt = ask
			below[b] = slab("button", Rect2(r.position.x + 84, 552, 120, 38), {title = "Delete"}, ask)
	# Every way with the D-pad is written down: a file, what is below it, and Back.
	var files := stage.get_children().filter(func(x): return x is Slab and x.look == "file")
	for i in files.size():
		if i > 0: tie(files[i - 1], files[i], "right")
		if below.has(files[i]):
			tie(files[i], below[files[i]], "bottom")
			below[files[i]].focus_neighbor_bottom = below[files[i]].get_path_to(way)
		else: files[i].focus_neighbor_bottom = files[i].get_path_to(way)
	var under: Array = files.filter(func(x): return below.has(x)).map(func(x): return below[x])
	if doomed == 0: for i in range(1, under.size()): tie(under[i - 1], under[i], "right")
	way.focus_neighbor_top = way.get_path_to(below.get(chosen, chosen))
	way.focus_neighbor_right = way.focus_neighbor_top
	var n_: Dictionary = game.hud.names
	hints([[n_.confirm, "Select"], [n_.back, "Keep it"]] if doomed > 0 else [[n_.confirm, "Open"], [n_.scrap, "Delete"], [n_.back, "Back"]])
	return chosen

func tie(a: Control, b: Control, side: String) -> void:
	## Pressing this side on a leads to b, and the other way around.
	a.set("focus_neighbor_" + side, a.get_path_to(b))
	b.set("focus_neighbor_" + {right = "left", bottom = "top"}[side], b.get_path_to(a))

func forget(n: int) -> void:
	## After deleting a file. The game must not write it back.
	doomed = 0
	if game.save.slot == n: game.save = Save.new(maxi(1, Save.latest()))
	game.fx.sound("deny")
	show_page("files", true)

func setup_page() -> Control:
	big_words("Options")
	ladder(632, [["Back", "", back]])
	return settings_rows(Vector2(312, 170), 80)

func settings_rows(at: Vector2, gap: float) -> Control:
	var first := speed_slider(at, "Mouse speed", "sensitivity")
	speed_slider(at + Vector2(0, gap), "Stick speed", "stick_speed")
	speed_slider(at + Vector2(0, gap * 2), "Music", "music", 0.0, 1.0)
	speed_slider(at + Vector2(0, gap * 3), "Sounds", "sound", 0.0, 1.0)
	slab("button", Rect2(at + Vector2(0, gap * 4 + 4), Vector2(320, 46)), {title = "Full screen: on" if game.settings.full_screen else "Full screen: off"},
		func(): game.settings.change("full_screen", not game.settings.full_screen); again())
	var ask: int = game.settings.ask_from
	slab("button", Rect2(at + Vector2(0, gap * 4 + 56), Vector2(320, 46)), {title = "Salvage asks: never" if ask > 4 else "Salvage asks from: " + D.RARITIES[ask].name},
		func(): game.settings.change("ask_from", 1 if ask > 4 else ask + 1); again())
	return first

func climb_page() -> Control:
	## Between climbs: your character at the foot of the ladder.
	var save = game.save
	game.foot.dress()
	big_words("File " + NUMERALS[save.slot], 104)
	paint(Rect2(308, 128, 900, 40), func(c):
		var x := 0.0
		for row in [["score", "Best score %s" % Ui.commas(save.best_score())], ["skull", "Best: " + D.Pace.floor_name(save.best_floor).to_lower()], ["climb", "%d climb%s" % [save.runs, "" if save.runs == 1 else "s"]], ["echoes", "%d echoes" % save.echoes]]:
			Ui.picture(c, row[0], Rect2(x, 2, 24, 24), Rungs.GOLD)
			Ui.text(c, Vector2(x + 32, 21), row[1], 18)
			x += 56 + Ui.width_of(row[1], 18))
	var list := [["Continue climb", D.Pace.floor_name(floor_of(save.run)), game.resume_run] if save.run else ["Climb", "", game.start_run]]
	for t in HUB_TABS: list.append([t[1], {relics = "%d of %d found" % [save.relics_seen.size(), D.RELICS.size()], feats = "%d of %d done" % [save.feats.size(), Feats.LIST.size()], altar = "Spend your echoes", records = "Your best climbs" if save.scores else "None yet"}.get(t[0], ""), func(): tab.hub = t[0]; show_page("hub", true), t[0]])
	list.append(["Title screen", "", game.leave_file])
	return ladder(216, list)

func records_page() -> Control:
	## The ten best climbs of this file.
	var save = game.save
	panel(Rect2(120, 166, 1040, 490), "")
	paint(Rect2(120, 166, 1040, 490), func(c):
		if save.scores.is_empty():
			Ui.picture(c, "score", Rect2(484, 130, 72, 72), Color(Ui.GOLD, 0.6))
			Ui.text(c, Vector2(520, 250), "No climb has ended yet", 26, Ui.PARCHMENT, Ui.cinzel, 1)
			Ui.wrap(c, Vector2(270, 266), "Slaying, clearing rooms and climbing all score. Dangerous ladders raise your Nerve, and Nerve multiplies everything.", 500, 18, Ui.DIM, true)
			return
		for h in [[96, "Score", 0], [330, "Floor", 1], [424, "Slain", 1], [520, "Time", 1], [580, "Weapon", 0], [820, "Omen", 0]]: Ui.text(c, Vector2(h[0], 38), h[1], 15, Ui.DIM, null, h[2])
		for i in save.scores.size():
			var s: Dictionary = save.scores[i]
			var y: int = 74 + i * 42
			var color: Color = Ui.BRIGHT if i == 0 else Ui.PARCHMENT
			if i % 2 == 0: Ui.fill(c, Rect2(18, y - 27, 1004, 39), 8, Color(Ui.WELL, 0.7), Color(Ui.WELL, 0.7))
			Ui.text(c, Vector2(56, y), str(i + 1), 22, color, Ui.cinzel, 1)
			Ui.text(c, Vector2(96, y), Ui.commas(s.score), 25, color, Ui.cinzel)
			Ui.text(c, Vector2(330, y), str(int(s.floor)) if s.floor <= D.Pace.TOP else "E %d" % (s.floor - D.Pace.TOP), 20, color, Ui.bold, 1)
			Ui.text(c, Vector2(424, y), str(int(s.get("kills", 0))), 18, Ui.PARCHMENT, null, 1)
			Ui.text(c, Vector2(520, y), "%d:%02d" % [int(s.get("time", 0)) / 60, int(s.get("time", 0)) % 60], 18, Ui.PARCHMENT, null, 1)
			Ui.text(c, Vector2(580, y), s.get("weapon", ""), 17, Ui.PARCHMENT, null, 0, 215)
			var omen: String = s.get("omen", "o_clear")
			if Wild.OMENS.has(omen):
				Ui.picture(c, omen, Rect2(818, y - 21, 26, 26), Color(1, 0.8, 0.55))
				Ui.text(c, Vector2(852, y), Wild.OMENS[omen].name, 17, Ui.PARCHMENT, null, 0, 165))
	return null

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
			var b := slab("node", Rect2(at, Vector2(56, 56)), {art = TECHNIQUE_ART[t[4]], picked = known, info = t}.merged(news("tech:" + t[4])))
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

func preview(r: Rect2, gear: Dictionary, relics := {}, look = null) -> void:
	## Your character, turning slowly, in what you wear.
	var box := SubViewportContainer.new()
	box.stretch = true
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.position = r.position
	box.size = r.size * 2.0  # drawn twice as large, for smooth outlines
	box.scale = Vector2.ONE * 0.5
	stage.add_child(box)
	var view := SubViewport.new()
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	box.add_child(view)
	var cam := Ui.Thumbs.add_studio(view, Vector3(0, 1.0, 4.4), 32)
	cam.environment.background_color = Color(0.13, 0.11, 0.2)
	Fx.add_ink(cam)
	Look.part(view.get_child(0), "tube", Vector3(1.0, 0.12, 0.9), Vector3(0, -1.06, -4.4), Color(0.4, 0.34, 0.58))
	var doll := Doll.new()
	view.add_child(doll)
	doll.dress(gear, game.save.look if look == null else look, relics)
	doll.rotation.y = PI + 0.4
	if gear.has("weapon"): Foot.hold(doll, gear.weapon)
	dolls.append(doll)

const POP_WIDE := 216.0

func open_pop(from: Control, what, words: String, small: String, rows: Array) -> void:
	## A small menu beside something. rows: [title, art, what to do, works, dangerous].
	if pop == null: pop_from = maxi(0, page_items().find(from))
	else: pop.queue_free()
	var home := stage
	var beside: Rect2 = Rect2(from.position, from.size) if from != null else pop.get_meta("beside")
	pop = Control.new()
	pop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	home.add_child(pop)
	pop.set_meta("beside", beside)
	stage = pop
	var veil := ColorRect.new()  # a click beside the menu closes it
	veil.color = Color(0.02, 0.018, 0.035, 0.45)
	veil.position = Vector2(-1200, -600)
	veil.size = Vector2(3680, 1920)
	veil.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed: shut(true))
	pop.add_child(veil)
	var wide := maxf(POP_WIDE, maxf(Ui.width_of(words, 17, Ui.cinzel), Ui.width_of(small, 15)) + 36)
	var top := 62.0 if small != "" else 44.0
	var tall := top + rows.size() * 46 + 12
	var at := Vector2(beside.end.x + 10, beside.position.y - 8)
	if at.x + wide > 1240: at.x = beside.position.x - wide - 10
	at.y = clampf(at.y, 20, 700 - tall)
	var tint: Color = D.RARITIES[what.rarity].color if what is Dictionary else Ui.GOLD
	paint(Rect2(at, Vector2(wide, tall)), func(c):
		Ui.panel(c, Rect2(0, 0, wide, tall), tint)
		Ui.text(c, Vector2(wide / 2, 30), words, 17, tint.lightened(0.15), Ui.cinzel, 1, wide - 20)
		if small != "": Ui.text(c, Vector2(wide / 2, 51), small, 15, Ui.PARCHMENT, null, 1, wide - 20))
	var list := []
	for i in rows.size():
		var row: Array = rows[i]
		var b := slab("primary" if row.size() > 4 and row[4] else "button", Rect2(at + Vector2(14, top + i * 46), Vector2(wide - 28, 40)), {title = row[0], info = what}, row[2], row[3])
		if row[3]: list.append(b)
	for i in list.size():
		var b: Button = list[i]
		b.focus_neighbor_top = b.get_path_to(list[i - 1])
		b.focus_neighbor_bottom = b.get_path_to(list[(i + 1) % list.size()])
		b.focus_neighbor_left = b.get_path_to(b)
		b.focus_neighbor_right = b.get_path_to(b)
		b.focus_next = b.focus_neighbor_bottom
		b.focus_previous = b.focus_neighbor_top
	stage = home
	pop.set_meta("first", list[0])
	hot = list[0]
	if game.hud.pad: list[0].grab_focus()
	game.fx.sound("tick")

func item_menu(from: Control, i: int) -> void:
	## What you can do with something in your bag.
	var p = game.player
	var it: Dictionary = p.bag[i]
	open_pop(from, it, game.hud.item_name(it), "", [
		["Equip", "", func(): p.equip_from_bag(i); game.fx.sound("pickup"); shut(true), true],
		["Move", "", func(): shut(); moving = i; again(); if game.hud.pad: focus_page(pop_from), true],
		["Drop", "", func(): game.drop_item(i); shut(true), true],
		["Salvage, %d gold" % D.scrap_value(it), "", func(): salvage(i), true]])

func worn_menu(from: Control, slot: String) -> void:
	var p = game.player
	var it: Dictionary = p.gear[slot]
	var free: bool = slot != "weapon" and p.bag.size() < p.BAG_SIZE
	if not free:
		game.fx.sound("deny")
		open_pop(from, it, game.hud.item_name(it), "You need a weapon in your hands" if slot == "weapon" else "Your bag is full", [["Keep it on", "", func(): shut(true), true]])
		return
	var off := func(): p.take_off(slot); return p.bag.size() - 1
	open_pop(from, it, game.hud.item_name(it), "", [
		["Take off", "", func(): off.call(); game.fx.sound("click"); shut(true), true],
		["Drop", "", func(): game.drop_item(off.call()); shut(true), true],
		["Salvage, %d gold" % D.scrap_value(it), "", func(): salvage(off.call()), true]])

func salvage(i: int) -> void:
	## Asks first when it is something good. See "ask_from" in settings.gd.
	var it: Dictionary = game.player.bag[i]
	if it.rarity < game.settings.ask_from:
		game.scrap(i)
		shut(true)
		return
	open_pop(null, it, "Destroy it for good?", "%s, for %d gold" % [D.RARITIES[it.rarity].name, D.scrap_value(it)], [
		["Keep it", "", func(): shut(true), true],
		["Salvage it", "", func(): game.scrap(i); shut(true), true, true]])

func salvage_weak(from: Control) -> void:
	var weak: Array = game.player.bag.filter(game.is_weak)
	if weak.is_empty():
		game.fx.sound("deny")
		return
	var sum := 0
	for it in weak: sum += D.scrap_value(it)
	if game.settings.ask_from > 4:
		game.scrap_weak()
		again()
		return
	open_pop(from, null, "Salvage %d weak piece%s?" % [weak.size(), "" if weak.size() == 1 else "s"], "For %d gold" % sum, [
		["Keep them", "", func(): shut(true), true],
		["Salvage them", "", func(): game.scrap_weak(); shut(true), true, true]])

func press_bag(i: int) -> void:
	## Wears what is there, or puts down what you are moving.
	var p = game.player
	if moving < 0:
		if i >= p.bag.size(): return
		p.equip_from_bag(i)
		game.fx.sound("pickup")
	else:
		var it: Dictionary = p.bag[moving]
		p.bag.remove_at(moving)
		p.bag.insert(mini(i, p.bag.size()), it)
		moving = -1
		game.fx.sound("click")
	again()

func press_worn(slot: String) -> void:
	var p = game.player
	if moving >= 0:  # put on what you are moving
		var it: Dictionary = p.bag[moving]
		if it.slot != slot.trim_suffix("2"):
			game.fx.sound("deny")
			return
		var i := moving
		moving = -1
		p.equip_from_bag(i)
		game.fx.sound("pickup")
	elif p.take_off(slot): game.fx.sound("click")
	else: game.fx.sound("deny")
	again()

func bag_page() -> Control:
	var p = game.player
	panel(Rect2(40, 84, 440, 588), "")
	preview(Rect2(124, 102, 272, 400), p.gear)
	var first: Button = null
	if moving >= p.bag.size(): moving = -1
	for i in D.SLOTS.size():
		var name: String = D.SLOTS[i]
		var item = p.gear.get(name)
		var r := Rect2(58 if i < 5 else 402, 104 + (i % 5) * 80, 60, 60)
		if item == null: slab("slot", r, {art = "@item/%s/%s/%s/0/0.6/1" % [name.trim_suffix("2"), "shield" if name == "offhand" else name, "holy" if name in D.STYLED else ""], empty = true}, func(): if moving >= 0: press_worn(name))
		else:
			var b := slab("slot", r, slot_props(item, false), func(): press_worn(name))
			b.alt = func(): worn_menu(b, name)
		paint(Rect2(r.position + Vector2(-10, 60), Vector2(80, 18)), func(c): Ui.text(c, Vector2(40, 13), D.SLOT_NAMES[name], 12, Ui.DIM, null, 1))
	paint(Rect2(40, 508, 440, 160), func(c):
		var rows := [["damage", "Cut", p.cut_power()], ["spell", "Power", p.magic_power()], ["health", "Health", p.max_hp], ["armor", "Armor", p.s("armor")]]
		for i in 4:
			var at := Vector2(18 + i * 104, 0)
			Ui.picture(c, rows[i][0], Rect2(at, Vector2(24, 24)), Ui.BRIGHT)
			Ui.text(c, at + Vector2(30, 19), "%.0f" % rows[i][2], 18, Ui.PARCHMENT, Ui.bold)
		Ui.divider(c, Vector2(220, 38), 190)
		var y := 42.0
		var worn: Array = p.set_count.keys()
		worn.sort_custom(func(a, b): return p.set_count[a] > p.set_count[b])
		for id in worn.slice(0, 2):
			var info: Dictionary = D.SETS[id]
			var n: int = p.set_count[id]
			Ui.diamond(c, Vector2(26, y + 9), 7, info.main, info.accent)
			Ui.text(c, Vector2(42, y + 15), "%s  %d of 5" % [info.name, n], 17, info.accent.lightened(0.2), Ui.bold)
			Ui.text(c, Vector2(42, y + 32), "2: " + ", ".join(D.describe(info.two)), 14, Ui.PARCHMENT if n >= 2 else Color(Ui.DIM, 0.6), null, 0, 390)
			Ui.text(c, Vector2(42, y + 48), "4: " + info.words[0], 14, Ui.PARCHMENT if n >= 4 else Color(Ui.DIM, 0.6), null, 0, 390)
			y += 54
		if worn.is_empty(): Ui.text(c, Vector2(220, 90), "Wear 2 or 4 pieces of a set for a bonus", 15, Ui.DIM, null, 1))
	panel(Rect2(496, 84, 424, 588), "Bag   %d / %d" % [p.bag.size(), p.BAG_SIZE])
	for i in p.BAG_SIZE:
		var r := Rect2(514 + (i % 5) * 79, 142 + int(i / 5.0) * 72, 72, 66)
		r.size.x = 66
		r.position.x += 3
		var b: Button
		if i < p.bag.size():
			var props := slot_props(p.bag[i], true)
			props.picked = i == moving
			b = slab("slot", r, props, func(): press_bag(i))
			b.alt = func(): item_menu(b, i)
		else:
			b = slab("slot", r, {empty = true}, func(): press_bag(i))
		if first == null: first = b
	paint(Rect2(496, 578, 424, 90), func(c):
		Ui.picture(c, "golden", Rect2(26, 14, 28, 28), Ui.BRIGHT)
		Ui.text(c, Vector2(62, 37), "%d gold" % p.gold, 21, Ui.BRIGHT, Ui.bold)
		Ui.text(c, Vector2(212, 78), "Green arrow: likely stronger. All else up to %s is weak" % D.RARITIES[clampi(game.settings.ask_from - 1, 1, 3)].name.to_lower() if p.bag else "Loot you find lands here", 14, Ui.DIM, null, 1))
	var count: int = p.bag.filter(game.is_weak).size()
	var weak := slab("button", Rect2(690, 588, 212, 38), {title = "Salvage the weak: %d" % count if count else "Nothing weak here"}, Callable(), count > 0)
	weak.pressed.connect(func(): salvage_weak(weak))
	details(Rect2(936, 84, 304, 588), "Select something to see what it does.")
	var n: Dictionary = game.hud.names
	hints([[n.confirm, "Put it here"], [n.back, "Leave it"]] if moving >= 0 else [[n.confirm, "Wear or take off"], [n.scrap, "Equip, move, drop, salvage"], [n.sheet, "Back to the climb"]])
	return first

func details(r: Rect2, idle: String) -> void:
	## A panel about whatever is selected: gear, a relic or a rune.
	panel(r, "Details")
	paint(r, func(c):
		var what = hot.info if is_instance_valid(hot) and hot != null else null
		if what is Dictionary and what.has("slot"): gear_details(c, what, r.size.x)
		elif what is String and D.RELICS.has(what): relic_details(c, what, r.size.x)
		elif what is String and what.begins_with("power:"): power_details(c, what.substr(6), r.size.x)
		elif what is String and what.begins_with("rune:"):
			var ru: Dictionary = D.RUNES[what.substr(5)]
			Ui.medallion(c, Vector2(r.size.x / 2, 118), 40, what.substr(5), ru.color)
			Ui.text(c, Vector2(r.size.x / 2, 190), ru.name, 21, ru.color, Ui.cinzel, 1)
			Ui.wrap(c, Vector2(24, 206), D.fill(ru), r.size.x - 48, 17, Ui.PARCHMENT, true)
		else: Ui.wrap(c, Vector2(30, 200), idle, r.size.x - 60, 18, Ui.DIM, true))

func gear_details(c: CanvasItem, item: Dictionary, wide: float) -> void:
	var y := item_sheet(c, item, 58, wide)
	var worn = game.player.rival(item) if game.player != null else null
	if worn == null or worn == item: return
	Ui.divider(c, Vector2(wide / 2, y + 10), 120)
	Ui.text(c, Vector2(wide / 2, y + 36), "Compared with what you wear", 14, Ui.DIM, null, 1)
	y += 42
	for row in compare(item, worn):
		if y > 560: break
		Ui.text(c, Vector2(28, y + 18), row[0], 15)
		Ui.text(c, Vector2(wide - 28, y + 18), row[1], 16, Ui.GOOD if row[2] else Color(1, 0.45, 0.4), Ui.bold, 2)
		y += 20

func relic_details(c: CanvasItem, id: String, wide: float) -> void:
	var info: Dictionary = D.RELICS[id]
	var tier: Dictionary = D.RARITIES[info.rarity]
	var known: bool = id in game.save.relics_seen
	Ui.picture(c, "@relic/" + id, Rect2(wide / 2 - 56, 72, 112, 112), Ui.PARCHMENT if known else Color(0.13, 0.1, 0.18))
	Ui.text(c, Vector2(wide / 2, 232), info.name if known or D.locked.has(id) else "Not found yet", 21, tier.color, Ui.cinzel, 1, wide - 40)
	Ui.gems(c, Vector2(wide / 2, 250), info.rarity, tier.color)
	var y := 268.0
	if known: y += Ui.wrap(c, Vector2(24, y), info.text, wide - 48, 18, Ui.PARCHMENT, true) + 14
	if known:
		for row in Stacks.lines(id, game.player):
			Ui.text(c, Vector2(wide / 2, y + 14), row[0], 15, Ui.BRIGHT, Ui.bold, 1)
			y += 18 + Ui.wrap(c, Vector2(24, y + 18), row[1], wide - 48, 16, Ui.PARCHMENT, true) + 8
		if Stacks.fades(id, game.player): y += Ui.wrap(c, Vector2(24, y), "You have a lot of this, so more adds less", wide - 48, 14, Ui.DIM, true) + 8
	if D.locked.has(id):
		Ui.divider(c, Vector2(wide / 2, y + 6), 110)
		Ui.text(c, Vector2(wide / 2, y + 32), "Not in the tower yet", 16, Ui.DIM, null, 1)
		Ui.wrap(c, Vector2(24, y + 42), "Feat: " + Feats.LIST[D.locked[id]].text, wide - 48, 17, Ui.BRIGHT, true)
		return
	if info.has("fused"):
		Ui.divider(c, Vector2(wide / 2, y + 6), 110)
		Ui.text(c, Vector2(wide / 2, y + 32), "Made at a forge from", 15, Ui.DIM, null, 1)
		for i in 2: Ui.text(c, Vector2(wide / 2, y + 54 + i * 22), D.RELICS[info.fused[i]].name, 17, Ui.PARCHMENT, Ui.bold, 1)
	elif known:
		for f in D.RELICS:
			if id in D.RELICS[f].get("fused", []):
				var other: String = D.RELICS[f].fused[1 - D.RELICS[f].fused.find(id)]
				Ui.divider(c, Vector2(wide / 2, y + 6), 110)
				Ui.wrap(c, Vector2(24, y + 18), "Joins with %s at a forge into %s" % [D.RELICS[other].name, D.RELICS[f].name if f in game.save.relics_seen else "something new"], wide - 48, 16, D.RARITIES[4].color, true)
				break

func relics_page() -> Control:
	var top := 158.0 if page_mode == "hub" else 84.0
	var owned: Dictionary = game.player.relics if game.player != null and page_mode == "sheet" else {}
	var total := 0
	for id in owned: total += owned[id]
	var seen: int = game.save.relics_seen.size()
	panel(Rect2(40, top, 880, 508), "Relics   %d carried" % total if page_mode == "sheet" else "Relics   %d of %d found" % [seen, D.RELICS.size()])
	var ids: Array = D.RELICS.keys()
	var first: Button = null
	var best: Button = null
	for i in ids.size():
		var id: String = ids[i]
		var have: int = owned.get(id, 0)
		var known: bool = id in game.save.relics_seen
		var tint: Color = D.RARITIES[D.RELICS[id].rarity].color
		var lit := have > 0 or page_mode == "hub"
		var b := slab("slot", Rect2(62 + (i % 11) * 77, top + 62 + int(i / 11.0) * 62, 58, 58), {art = "@relic/" + id, tint = tint if lit and known else tint.darkened(0.6), dark = not known, info = id,
			rarity = D.RELICS[id].rarity, level_text = "x%d" % have if have > 0 else ""}.merged(news("relic:" + id)))
		if first == null: first = b
		if best == null and have > 0: best = b
	details(Rect2(936, top, 304, 508), "Select a relic to see what your copies do together, and what one more would do.")
	if page_mode == "sheet": hints([[game.hud.names.sheet, "Back to the climb"], ["Dark shapes", "Relics you have never found"]])
	return best if best != null else first

func map_page() -> Control:
	var a = game.arena
	panel(Rect2(40, 84, 880, 588), "%s, %s" % [D.Pace.floor_name(game.known()), game.region_info().name])
	paint(Rect2(60, 144, 840, 472), func(c): draw_map(c, Rect2(4, 4, 832, 464), 1.0))
	paint(Rect2(60, 622, 840, 40), func(c):
		var x := 40.0
		for row in [["cleared", "Cleared"], ["left", "Seen, something is left"], ["unseen", "Not visited yet"], ["you", "You"]]:
			var at := Vector2(x, 18)
			match row[0]:
				"cleared":
					Ui.medallion(c, at, 11, "fight", Ui.DIM, Ui.DIM)
					Ui.check(c, at + Vector2(10, 8), 7)
				"left": Ui.medallion(c, at, 11, "chest_box", a.KIND.treasure[0], a.KIND.treasure[0])
				"unseen": unseen_mark(c, Rect2(at - Vector2(17, 12), Vector2(34, 24)), Ui.BRIGHT)
				"you": c.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -11), at + Vector2(8, 9), at + Vector2(-8, 9)]), Color.WHITE)
			Ui.text(c, Vector2(x + 28, 24), row[1], 17)
			x += 74 + Ui.width_of(row[1], 17))
	panel(Rect2(936, 84, 304, 588), "Doors")
	paint(Rect2(936, 84, 304, 588), func(c):
		var rows := [["fight", "Fight for a reward"], ["elite", "Fierce foe, fine relic"], ["miniboss", "Mini boss, big reward"], ["trial", "Trial with a condition"], ["vault", "Cursed treasure"], ["event", "Anything"], ["treasure", "Three chests, open one"], ["library", "Three tomes, take one"], ["forge", "Forge, two uses"], ["shop", "Shop"], ["shrine", "Shrines"], ["gamble", "The wheel"], ["rest", "A quiet fire"], ["boss" if game.is_boss_floor() else "exit", "Boss" if game.is_boss_floor() else "The way up"]]
		for i in rows.size():
			var k: Array = a.KIND[rows[i][0]]
			Ui.medallion(c, Vector2(40, 72 + i * 22), 9, k[1], k[0], k[0])
			Ui.text(c, Vector2(62, 77 + i * 22), rows[i][1], 15, Ui.PARCHMENT, null, 0, 226)
		var said := []
		if game.omen != "o_clear": said.append([game.omen, Wild.OMENS[game.omen].name, Wild.OMENS[game.omen].text, Ui.ECHO.lightened(0.2)])
		for id in game.changes: said.append([id, D.CHANGES[id].name, D.CHANGES[id].text, Color(1, 0.8, 0.55)])
		for id in game.pains: said.append([id, D.CHANGES[id].name, "For good. " + D.CHANGES[id].text, Color(1, 0.45, 0.4)])
		for id in game.scars: said.append(["cursed", Wild.SCARS[id].name, "Scar. " + Wild.SCARS[id].text, Color(1, 0.5, 0.45)])
		if said.is_empty(): return
		Ui.divider(c, Vector2(152, 380), 120)
		var gap := minf(38.0, 180.0 / said.size())
		for i in said.size():
			var y := 390 + i * gap
			Ui.picture(c, said[i][0], Rect2(18, y, minf(28, gap - 2), minf(28, gap - 2)), said[i][3])
			Ui.text(c, Vector2(52, y + 13), said[i][1], 15, said[i][3], Ui.bold, 0, 240)
			if gap > 29: Ui.text(c, Vector2(52, y + 27), said[i][2], 13, Ui.PARCHMENT.darkened(0.15), null, 0, 246))
	hints([[game.hud.names.map, "Open the map at any time"], [game.hud.names.sheet, "Back to the climb"]])
	return null

func unseen_mark(c: CanvasItem, r: Rect2, color: Color) -> void:
	## A place you have not been to: dark, with a broken outline.
	c.draw_rect(r, Color(0.04, 0.035, 0.07, 0.95))
	var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for i in 4: c.draw_dashed_line(corners[i], corners[(i + 1) % 4], Color(color, 0.9), 1.5 if r.size.x < 30 else 2.0, 5.0 if r.size.x < 60 else 8.0)

func rooms_with_things() -> Dictionary:
	## Rooms in which you could still take, open or use something.
	var out := {}
	for p in game.pickups:
		if not is_instance_valid(p) or p.kind == "orb" or p.kind == "forge" and p.heat <= 0 or p.used: continue
		var m = game.arena.room_at(p.position)
		if m != null: out[m.id] = true
	return out

func is_cleared(m: Dictionary, things: Dictionary) -> bool:
	return m.seen and not things.has(m.id) and (m.state == "done" or m.kind not in game.arena.FIGHTS)

func draw_map(c: CanvasItem, r: Rect2, zoom: float) -> void:
	## Rooms you have been in, and what lies behind their doors. Also the small map while playing.
	var a = game.arena
	var small := zoom < 1.0
	var low := Vector2(INF, INF)
	var high := -low
	for t in a.tiles:
		low = low.min(Vector2(t))
		high = high.max(Vector2(t) + Vector2.ONE)
	var px: float = minf(r.size.x / (high.x - low.x), r.size.y / (high.y - low.y)) if not small else 5.0
	var here: Vector2 = Vector2(game.player.position.x, game.player.position.z) / a.TILE
	var origin: Vector2 = r.get_center() - (here if small else (low + high) / 2) * px
	var near := {}
	for m in a.rooms:
		if m.seen:
			near[m.id] = true
			for l in m.links: near[l] = near.get(l, false)
	var things := rooms_with_things()
	for t in a.tiles:
		var info: Dictionary = a.tiles[t]
		var color := Color(0.62, 0.58, 0.75)
		if info.room >= 0:
			var m: Dictionary = a.rooms[info.room]
			if not m.seen: continue
			color = a.KIND[m.kind][0].lerp(Color(0.45, 0.42, 0.6), 0.4)
			if is_cleared(m, things): color = Color(0.33, 0.33, 0.43)
			if game.dread.eaten(m): color = Color(0.2, 0.07, 0.34)
		elif not (a.rooms[info.hall.a].seen or a.rooms[info.hall.b].seen): continue
		else: color = Color(0.36, 0.33, 0.48)
		if info.pit: color = Color(0.08, 0.06, 0.14)
		var cell := Rect2(origin + Vector2(t) * px, Vector2.ONE * (px + 0.6))
		if small and not r.encloses(cell): continue
		c.draw_rect(cell, color)
	for id in near:
		var m: Dictionary = a.rooms[id]
		var at: Vector2 = origin + (Vector2(m.box.position) + Vector2(m.box.size) / 2.0) * px
		if small and not r.grow(-9).has_point(at): continue
		var k: Array = a.KIND[m.kind]
		var done := is_cleared(m, things)
		if not m.seen:
			var box := Rect2(origin + Vector2(m.box.position) * px, Vector2(m.box.size) * px).grow(-1)
			if small: box = box.intersection(r)
			if box.size.x > 4 and box.size.y > 4: unseen_mark(c, box, k[0])
			if small: Ui.picture(c, k[1], Rect2(at - Vector2(8, 8), Vector2(16, 16)), k[0])
			else:
				Ui.medallion(c, at, 20, k[1], k[0], k[0])
				Ui.text(c, at + Vector2(0, 42), "Not visited", 14, Ui.BRIGHT, Ui.bold, 1)
		elif small:
			if done and m.kind != "start": Ui.check(c, at, 6)
			else: Ui.picture(c, k[1], Rect2(at - Vector2(8, 8), Vector2(16, 16)), k[0])
		else:
			Ui.medallion(c, at, 17, k[1], k[0] if not done else Ui.DIM, k[0] if not done else Ui.DIM)
			if done: Ui.check(c, at + Vector2(15, 12), 10)
	var way := Vector2(-sin(game.player.rotation.y), -cos(game.player.rotation.y))
	var me: Vector2 = origin + here * px
	var s := 6.0 if small else 11.0
	for g in [s + 2.5, s]: c.draw_colored_polygon(PackedVector2Array([me + way * g * 1.5, me + way.orthogonal() * g * 0.8 - way * g * 0.7, me - way.orthogonal() * g * 0.8 - way * g * 0.7]), Ui.INK if g > s else Color.WHITE)

func wardrobe_page() -> Control:
	var top := 158.0 if page_mode == "hub" else 84.0
	var look: Dictionary = game.save.look
	var gear: Dictionary = game.player.gear if game.player != null and page_mode == "sheet" else {}
	panel(Rect2(70, top, 380, 508), "")
	preview(Rect2(86, top + 16, 348, 476), gear)
	panel(Rect2(470, top, 740, 508), "Wardrobe")
	paint(Rect2(470, top, 740, 90), func(c): Ui.text(c, Vector2(370, 78), "Show any armor look you have ever worn. Your real gear keeps its strength.", 15, Ui.DIM, null, 1))
	var known := D.SETS.keys().filter(func(x): return x in game.save.styles)
	var looks := [""] + known + ["hidden"]
	var all := func(list): return range(list.size())
	var rows := [["build", "Build", all.call(Doll.BUILDS), Doll.BUILDS], ["face", "Face", all.call(Doll.FACES), Doll.FACES], ["hair", "Hair", Doll.HAIR_ORDER, Doll.HAIR_ORDER.map(func(i): return Doll.HAIR_STYLES[i])], ["hair_color", "Hair color", all.call(Doll.HAIR), Doll.HAIR], ["tips", "Hair tips", range(Doll.HAIR.size() + 1), ["As the hair"] + Doll.HAIR],
		["beard", "Beard", all.call(Doll.BEARDS), Doll.BEARDS], ["eyes", "Eyes", all.call(Doll.EYES), Doll.EYES], ["skin", "Skin", all.call(Doll.SKIN), Doll.SKIN], ["mark", "Face mark", all.call(Doll.MARKS), Doll.MARKS], ["mark_color", "Face paint", all.call(Doll.INKS), Doll.INKS], ["extra", "Extra", all.call(Doll.EXTRAS), Doll.EXTRAS],
		["main", "Main dye", all.call(Doll.DYES), Doll.DYES], ["accent", "Trim dye", all.call(Doll.DYES), Doll.DYES]]
	for slot in D.STYLED: rows.append([slot, D.SLOT_NAMES[slot], looks, looks.map(func(x): return {"": "As worn", "hidden": "Hidden"}.get(x, D.SETS[x].name if D.SETS.has(x) else ""))])
	var first: Button = null
	for i in rows.size():
		var row: Array = rows[i]
		var at := Vector2(486 + (0 if i < 9 else 360), top + 92 + (i % 9) * 45)
		var now: int = maxi(0, row[2].find(look[row[0]]))
		var step := func(by: int) -> void:
			look[row[0]] = row[2][posmod(now + by, row[2].size())]
			game.fx.sound("page")
			if game.player != null: game.player.redress()
			again()
		var b := slab("button", Rect2(at + Vector2(116, 0), Vector2(216, 40)), {title = row[3][now] if row[3][now] is String else "", arrows = true})
		b.pressed.connect(func(): step.call(-1 if not game.hud.pad and Rect2(0, 0, 50, 40).has_point(b.get_local_mouse_position()) and b.is_hovered() else 1))
		b.alt = func(): step.call(-1)
		if row[0] in D.STYLED:
			for k in news("style:"): b.set(k, news("style:")[k])
		if first == null: first = b
		paint(Rect2(at, Vector2(340, 42)), func(c):
			Ui.text(c, Vector2(104, 27), row[1], 17, Ui.PARCHMENT, null, 2)
			var v = row[3][now]
			if v is Color: Ui.fill(c, Rect2(146, 11, 156, 20), 6, v, v.darkened(0.15))
			elif v == null: Ui.text(c, Vector2(224, 27), "Own colors", 17, Ui.PARCHMENT, Ui.cinzel, 1))
	hints([[game.hud.names.confirm, "Next"], [game.hud.names.scrap, "Previous"]] + ([[game.hud.names.sheet, "Back to the climb"]] if page_mode == "sheet" else []))
	return first

func slot_props(item: Dictionary, in_bag: bool) -> Dictionary:
	return {art = D.item_icon(item), tint = D.RARITIES[item.rarity].color, rarity = item.rarity, info = item, level_text = "Rust" if item.has("rust") else "+%d" % item.plus if item.plus > 0 else "",
		better = in_bag and D.item_worth(item) > D.item_worth(game.player.rival(item)) * D.BETTER, isnew = in_bag and item.has("fresh"), seen = func(): item.erase("fresh")}

func item_sheet(c: CanvasItem, item: Dictionary, y: float, wide: float) -> float:
	var tier: Dictionary = D.RARITIES[item.rarity]
	Ui.picture(c, D.item_icon(item), Rect2(wide / 2 - 38, y + 8, 76, 76))
	Ui.text(c, Vector2(wide / 2, y + 116), game.hud.item_name(item), 21, tier.color, Ui.cinzel, 1, wide - 40)
	Ui.gems(c, Vector2(wide / 2, y + 134), item.rarity, tier.color)
	Ui.text(c, Vector2(wide / 2, y + 156), "%s, %s, level %d" % [tier.name, D.WEAPONS[item.type].name.to_lower() if item.slot == "weapon" else D.SLOT_NAMES[item.slot].to_lower(), item.level], 15, Ui.DIM, null, 1)
	y += 166
	if item.has("rust"): y += Ui.wrap(c, Vector2(26, y), "Rusting, %d of 4: gives %d%% less" % [item.rust, item.rust * 15], wide - 52, 16, Color(1, 0.6, 0.35)) + 3
	for l in game.hud.item_lines(item):
		y += Ui.wrap(c, Vector2(26, y), l, wide - 52, 16, Ui.PARCHMENT if l != item.unique else Color(1, 0.75, 0.35)) + 3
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
	return out.slice(0, 9)

func keys_of_powers() -> Array:
	var n: Dictionary = game.hud.names
	return [n.power_1, n.power_2, n.power_3, n.power_4].map(func(k): return k.replace("D-pad ", "Pad "))

func level_words(level: int) -> String:
	return "I".repeat(level) if level < 4 else str(level)

func grimoire_page() -> Control:
	## Left: the powers on your four buttons. Middle: the tomes and runes you own. It works like the bag.
	var p = game.player
	var n: Dictionary = game.hud.names
	panel(Rect2(40, 84, 470, 588), "On your buttons")
	var first: Button = null
	for i in 4:
		var power = p.powers[i]
		var y := 146 + i * 130
		var props := {art = power.id if power != null else "tome", tint = D.POWERS[power.id].color if power != null else Ui.DIM, picked = i == rune_slot, info = "power:" + power.id if power != null else null}
		if power != null: props.merge(news("power:" + power.id))
		var b := slab("row", Rect2(58, y, 434, 118), props)
		b.pressed.connect(func():
			if rune_slot == i and power != null: power_menu(b, i)
			else:
				rune_slot = i
				game.fx.sound("click")
				again())
		if power != null: b.alt = func(): rune_slot = i; power_menu(b, i)
		if first == null or i == rune_slot: first = b
		paint(Rect2(58, y, 434, 118), func(c):
			if i == rune_slot: Ui.outline(c, Rect2(4, 4, 426, 110), 9, Ui.BRIGHT, 2)
			var key: String = keys_of_powers()[i]
			Ui.keycap(c, Vector2(418 - maxf(Ui.width_of(key, 15, Ui.bold) + 14, 25), 24), key, 15)
			if power == null:
				Ui.text(c, Vector2(112, 66), "Empty. Choose a tome for it" if p.book else "Empty. Find a tome", 17, Ui.DIM)
				return
			var info: Dictionary = D.POWERS[power.id]
			Ui.text(c, Vector2(108, 32), "%s   %s" % [info.name, level_words(power.level)], 18, info.color, Ui.cinzel, 0, 230)
			Ui.wrap(c, Vector2(108, 38), info.text, 226, 14, Ui.PARCHMENT, false, 42)
			Ui.text(c, Vector2(108, 104), "%.0f mana   %.1f seconds" % [p.power_cost(power), p.power_wait(power)], 14, Ui.DIM)
			for j in 2:
				var at := Vector2(360 + j * 42, 82)
				if j < power.runes.size(): Ui.medallion(c, at, 16, power.runes[j], D.RUNES[power.runes[j]].color)
				else: Ui.diamond(c, at, 13, Ui.WELL, Ui.GOLD))
	panel(Rect2(526, 84, 394, 306), "Your tomes   %d" % p.book.size())
	for i in maxi(28, p.book.size()):
		var r := Rect2(541 + (i % 7) * 53, 142 + int(i / 7.0) * 60, 48, 52)
		if i >= p.book.size():
			if i < 28: slab("slot", r, {empty = true}, Callable(), false)
			continue
		var power: Dictionary = p.book[i]
		var b := slab("slot", r, {art = power.id, tint = D.POWERS[power.id].color, info = "power:" + power.id, level_text = level_words(power.level) if power.level > 1 else ""}.merged(news("power:" + power.id)),
			func(): p.put_in(rune_slot, i); game.fx.sound("page"); again())
		b.alt = func(): tome_menu(b, i)
	panel(Rect2(526, 406, 394, 266), "Your runes   %d" % p.runes.size())
	var kinds := D.RUNES.keys()
	for i in kinds.size():
		var id: String = kinds[i]
		var have: int = p.runes.count(id)
		var tint: Color = D.RUNES[id].color
		var b := slab("slot", Rect2(541 + (i % 7) * 53, 464 + int(i / 7.0) * 64, 48, 56), {art = "@rune/" + id, tint = tint if have > 0 else tint.darkened(0.6), info = "rune:" + id, level_text = "x%d" % have if have > 0 else "", dark = have == 0}.merged(news("rune:" + id)))
		b.pressed.connect(func(): place_rune(b, id))
	var wide := Rect2(936, 84, 304, 588)
	if show_reactions: reactions_panel(wide)
	else: details(wide, "Select a button on the left, then a tome or a rune for it. Press a power again to move it, put it away or take its runes out.")
	slab("button", Rect2(976, 620, 224, 38), {title = "Details" if show_reactions else "Element reactions"}, func(): show_reactions = not show_reactions; game.fx.sound("page"); again())
	hints([[n.confirm, "Put it on %s" % keys_of_powers()[rune_slot]], [n.scrap, "Move, put away"], [n.sheet, "Back to the climb"]])
	return first

var show_reactions := false

func power_menu(from: Control, i: int) -> void:
	## What you can do with a power that is on a button.
	var p = game.player
	var power: Dictionary = p.powers[i]
	var keys := keys_of_powers()
	var rows := []
	for j in 4:
		if j == i: continue
		rows.append(["Move to %s" % keys[j] if p.powers[j] == null else "Swap with %s" % keys[j], "", func(): p.swap_powers(i, j); rune_slot = j; game.fx.sound("click"); shut(true), true])
	rows.append(["Put it away", "", func(): p.put_away(i); game.fx.sound("page"); shut(true), true])
	if power.runes: rows.append(["Take the runes out", "", func(): p.unsocket(i); game.fx.sound("click"); shut(true), true])
	open_pop(from, "power:" + power.id, D.POWERS[power.id].name, "On " + keys[i], rows)

func tome_menu(from: Control, i: int) -> void:
	var p = game.player
	var keys := keys_of_powers()
	var rows := []
	for j in 4:
		rows.append(["Put on %s" % keys[j] + (" (empty)" if p.powers[j] == null else ""), "", func(): p.put_in(j, i); rune_slot = j; game.fx.sound("page"); shut(true), true])
	open_pop(from, "power:" + p.book[i].id, D.POWERS[p.book[i].id].name, "Choose its button", rows)

func place_rune(from: Control, id: String) -> void:
	## Into the selected power. With both places taken you choose what comes out.
	var p = game.player
	var power = p.powers[rune_slot]
	if p.socket(rune_slot, id):
		game.fx.sound("level", 1.3)
		again()
	elif power != null and id in p.runes:
		open_pop(from, "rune:" + id, "Both places are taken", "", range(2).map(func(j): return ["Replace " + D.RUNES[power.runes[j]].name, "", func(): p.unsocket(rune_slot, j); p.socket(rune_slot, id); game.fx.sound("level", 1.3); shut(true), true])
			+ [["Leave it", "", func(): shut(true), true]])
	else: game.fx.sound("deny")

func reactions_panel(r: Rect2) -> void:
	panel(r, "Reactions")
	paint(r, func(c):
		Ui.wrap(c, Vector2(20, 56), "Two different elements on one enemy react.", 264, 15, Ui.PARCHMENT, true)
		var i := 0
		for key in D.REACTIONS:
			var re: Dictionary = D.REACTIONS[key]
			var pair: PackedStringArray = key.split("+")
			var y := 100 + i * 71
			Ui.fill(c, Rect2(14, y, 276, 66), 8, Ui.WELL, Ui.WELL)
			for j in 2: Ui.picture(c, pair[j], Rect2(22 + j * 30, y + 6, 24, 24), D.ELEMENTS[pair[j]].color)
			Ui.text(c, Vector2(88, y + 25), re.name, 17, re.color, Ui.cinzel)
			Ui.wrap(c, Vector2(22, y + 32), re.text, 262, 13, Ui.PARCHMENT, false, 32)
			i += 1)

func power_details(c: CanvasItem, id: String, wide: float) -> void:
	var p = game.player
	var info: Dictionary = D.POWERS[id]
	var own = null
	for x in p.powers + p.book: if x != null and x.id == id: own = x
	Ui.medallion(c, Vector2(wide / 2, 112), 42, id, info.color)
	Ui.text(c, Vector2(wide / 2, 186), info.name, 22, info.color, Ui.cinzel, 1, wide - 40)
	var y := 204.0
	y += Ui.wrap(c, Vector2(24, y), info.text, wide - 48, 18, Ui.PARCHMENT, true) + 14
	if own == null: return
	var element: String = p.power_element(own)
	for row in [["Level", "%d%s" % [own.level, "" if own.level < 2 else ", %d%% stronger" % ((own.level - 1) * 35)]], ["Mana", "%.0f" % p.power_cost(own)], ["Ready again after", "%.1f seconds" % p.power_wait(own)], ["Element", D.ELEMENTS[element].name if element != "" else "None"]]:
		Ui.text(c, Vector2(28, y + 18), row[0], 16, Ui.DIM.lightened(0.15))
		Ui.text(c, Vector2(wide - 28, y + 18), row[1], 17, Ui.PARCHMENT, Ui.bold, 2)
		y += 27
	for ru in own.runes:
		y += 10
		Ui.picture(c, ru, Rect2(26, y, 28, 28), D.RUNES[ru].color)
		Ui.text(c, Vector2(64, y + 14), D.RUNES[ru].name, 16, D.RUNES[ru].color, Ui.bold)
		y += 18 + Ui.wrap(c, Vector2(64, y + 18), D.fill(D.RUNES[ru]), wide - 90, 14)
	Ui.wrap(c, Vector2(24, 486), "Finding the same tome again raises its level", wide - 48, 15, Ui.DIM, true)

func options_page() -> Control:
	var n: Dictionary = game.hud.names
	panel(Rect2(140, 90, 560, 580), "Controls")
	paint(Rect2(140, 90, 560, 580), func(c):
		var rows := [[n.attack, "Cut. Keep holding for a charged cut"], [n.guard, "Guard. Tap just in time to parry"], [n.jump, "Jump, again in the air, and once off a wall"],
			[n.dash, "Dash. Cut during it to thrust"], [n.sprint, "Sprint. Cut out of it to throw enemies up"], [n.sprint, "In the air: ground pound, every 4 seconds"],
			[n.power_1 + "  " + n.power_2 + "  " + n.power_3.replace("D-pad ", "") + "  " + n.power_4.replace("D-pad ", ""), "Powers"], [n.flask, "Healing flask"], [n.interact, "Take, open, climb"], [n.interact_2, "Wear at once"], [n.map, "Map"], [n.view, "See yourself from behind, or not"]] + ([[n.domain, "Open your domain"]] if game.deep.has("domain") else [])
		for i in rows.size():
			Ui.keycap(c, Vector2(34, 80 + i * 37.5), rows[i][0], 15)
			Ui.text(c, Vector2(190, 86 + i * 37.5), rows[i][1], 18, Ui.PARCHMENT, null, 0, 350))
	panel(Rect2(740, 90, 400, 580), "Options")
	var first := settings_rows(Vector2(780, 142), 57)
	slab("primary", Rect2(790, 482, 300, 52), {title = "Keep climbing"}, func(): game.set_mode("play"))
	slab("button", Rect2(790, 544, 300, 44), {title = "Save and leave"}, func(): came_from = ""; game.leave_file())
	slab("button", Rect2(790, 595, 300, 44), {title = "Give up this climb"}, func(): game.die())
	paint(Rect2(740, 638, 400, 24), func(c): Ui.text(c, Vector2(200, 16), "Leaving saves the start of this floor", 14, Ui.DIM, null, 1))
	hints([[n.sheet, "Back to the climb"]])
	return first

func speed_slider(at: Vector2, words: String, setting: String, low := 0.2, high := 3.0) -> Control:
	var slider := HSlider.new()
	paint(Rect2(at, Vector2(320, 30)), func(c):
		Ui.text(c, Vector2(0, 20), words, 19)
		Ui.text(c, Vector2(320, 20), ("%d%%" % roundi(slider.value * 100) if high == 1.0 else "%.1f" % slider.value), 19, Ui.BRIGHT, Ui.bold, 2)
		if slider.has_focus(): Ui.diamond(c, Vector2(-16, 14), 6, Ui.BRIGHT))
	slider.min_value = low
	slider.max_value = high
	slider.step = 0.1 if high > 1.0 else 0.05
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
	slider.value = game.settings.get(setting)
	slider.value_changed.connect(func(v): game.settings.change(setting, v))
	return slider

func boon_page() -> Control:
	var p = game.player
	heading("Ascend", "The tower offers a relic before " + D.Pace.floor_name(game.known() + 1).to_lower())
	var first: Button = null
	for i in game.boon_offer.size():
		var id: String = game.boon_offer[i]
		var info: Dictionary = D.RELICS[id]
		var tier: Dictionary = D.RARITIES[info.rarity]
		var rows := [info.text]
		for l in Stacks.lines(id, p): rows.append("%s: %s" % l)
		var b := slab("card", Rect2(225 + i * 288, 134, 254, 370), {title = info.name, sub = tier.name, rarity = info.rarity, tint = tier.color, art = "@relic/" + id, lines = rows, info = id}, func(): game.take_boon(i))
		if first == null: first = b
	paint(Rect2(0, 506, 1280, 150), func(c):
		var way: Dictionary = game.next_ladder
		if way.hidden:
			Ui.text(c, Vector2(640, 40), "Nobody knows what the next floor holds", 19, Ui.DIM, null, 1)
			return
		if way.changes.is_empty():
			Ui.text(c, Vector2(640, 40), "The next floor is quiet", 19, Ui.DIM, null, 1)
			return
		Ui.text(c, Vector2(640, 24), "On the next floor", 19, Ui.DIM, null, 1)
		var gap := minf(36.0, 144.0 / way.changes.size())
		for i in way.changes.size():
			var ch: Dictionary = D.CHANGES[way.changes[i]]
			Ui.picture(c, way.changes[i], Rect2(380, 38 + i * gap, 24, 24), Color(1, 0.8, 0.55))
			Ui.text(c, Vector2(420, 57 + i * gap), ch.name, 18, Color(1, 0.8, 0.55), Ui.bold)
			Ui.text(c, Vector2(600, 57 + i * gap), ch.text, 17))
	return first

func event_page() -> Control:
	## Somebody strange, and what you can do about it. After a choice: what came of it.
	var id: String = game.stranger.id
	var info: Dictionary = Events.LIST[id]
	if story == "" and event_list.is_empty(): event_list = Events.choices(game, id)
	var rows: Array = event_list if story == "" else []
	var tall := 236.0 + (rows.size() * 86.0 if rows else 96.0)
	var r := Rect2(300, 360 - tall / 2, 680, tall)
	var tint: Color = game.stranger.color
	panel(r, "", tint)
	paint(r, func(c):
		Ui.medallion(c, Vector2(340, 58), 40, info.art, tint.lightened(0.25), tint)
		Ui.text(c, Vector2(340, 134), info.name, 30, Ui.BRIGHT, Ui.cinzel, 1)
		Ui.divider(c, Vector2(340, 150), 200, tint)
		Ui.wrap(c, Vector2(50, 160), story if story != "" else info.text, 580, 19, Ui.PARCHMENT, true)
		Ui.text(c, Vector2(652, 34), "%d gold" % game.player.gold, 17, Ui.BRIGHT, Ui.bold, 2))
	if rows.is_empty():
		var onward := slab("primary", Rect2(490, r.end.y - 82, 300, 54), {title = "Go on"}, func(): leave_event())
		if id == "wheel":
			onward.position.x = 650
			return slab("button", Rect2(330, r.end.y - 82, 300, 54), {title = "Back to the wheel"}, func(): story = ""; event_list = []; again())
		return onward
	var first: Button = null
	for i in rows.size():
		var o: Dictionary = rows[i]
		var b := slab("row", Rect2(326, r.position.y + 222 + i * 86, 628, 78), {title = o.title, sub = o.sub, art = o.art, tint = tint.lightened(0.2)}, func(): choose(o), o.able)
		if first == null and o.able: first = b
	return first

func choose(o: Dictionary) -> void:
	game.fx.sound("click")
	var at = game.stranger
	var said: String = o.run.call()
	event_list = []
	if game.mode != "event": return  # it led somewhere else
	if said == "":
		leave_event(false)
		return
	story = said
	if at.id != "wheel": at.used = true
	again()

func leave_event(spent := true) -> void:
	var at = game.stranger
	event_list = []
	if spent and at != null and is_instance_valid(at) and at.used: game.drop_pickup(at)
	story = ""
	game.stranger = null
	game.set_mode("play")

func locked_words(rarity: int) -> String:
	## On which floor this fusion opens.
	var at: int = D.FROM.fuse_gear
	while at < D.TOP_RARITY.size() and D.TOP_RARITY[at - 1] <= rarity: at += 1
	return "From floor %d" % at

const FUSE_ROWS := 8
var fuse_page := 0

func forge_page() -> Control:
	var p = game.player
	var hot: bool = game.hot()
	var left: int = game.anvil.heat if game.anvil != null and is_instance_valid(game.anvil) else game.WORKS
	heading("The Forge", "")
	paint(Rect2(380, 86, 520, 36), func(c):   # how often it can still be used: one fire each
		var all := maxi(left, game.WORKS)
		var words := "%d of %d uses left" % [left, all] if hot else "Cold. It has no uses left"
		var x := 260.0 - (Ui.width_of(words, 22, Ui.bold) + all * 40 + 10) / 2
		for i in all:
			Ui.medallion(c, Vector2(x + 16 + i * 40, 18), 13, "fire", Color(1, 0.6, 0.15) if i < left else Color(0.3, 0.28, 0.32), Ui.BRIGHT if i < left else Color(0.3, 0.28, 0.32))
			if i < left: c.draw_arc(Vector2(x + 16 + i * 40, 18), 17.5, 0, TAU, 32, Color(1, 0.6, 0.15, 0.4 + 0.3 * sin(Time.get_ticks_msec() * 0.005)), 3, true)
		Ui.text(c, Vector2(x + all * 40 + 10, 26), words, 22, Ui.BRIGHT if hot else Color(1, 0.5, 0.45), Ui.bold))
	paint(Rect2(1010, 40, 220, 40), func(c):
		Ui.picture(c, "golden", Rect2(0, 4, 28, 28), Ui.BRIGHT)
		Ui.text(c, Vector2(38, 27), "%d gold" % p.gold, 23, Ui.BRIGHT, Ui.bold))
	if forge_item == null or not (forge_item in p.gear.values() or forge_item in p.bag): forge_item = p.gear.weapon
	panel(Rect2(40, 126, 250, 546), "What you wear")
	var first: Button = null
	var worn := D.SLOTS.filter(func(x): return p.gear.has(x))
	for i in worn.size():
		var it: Dictionary = p.gear[worn[i]]
		var props := slot_props(it, false)
		props.picked = it == forge_item
		var b := slab("slot", Rect2(66 + (i % 2) * 104, 188 + int(i / 2.0) * 94, 86, 86), props, func(): forge_item = it; game.fx.sound("click"); again())
		if first == null or it == forge_item: first = b
	panel(Rect2(306, 126, 330, 546), "Work on", D.RARITIES[forge_item.rarity].color)
	paint(Rect2(306, 126, 330, 390), func(c): item_sheet(c, forge_item, 54, 330))
	var temper: int = game.temper_price(forge_item)
	var reforge: int = game.reforge_price(forge_item)
	slab("row", Rect2(322, 506, 298, 72), {title = "Temper", sub = "+8% to all it gives", art = "temper", tint = Ui.BRIGHT, cost = str(temper), cost_art = "golden"},
		func(): game.temper(forge_item); again(), hot and p.gold >= temper)
	slab("row", Rect2(322, 588, 298, 72), {title = "Reforge", sub = "Roll its bonuses anew", art = "scrap", tint = Ui.BRIGHT, cost = str(reforge), cost_art = "golden"},
		func(): game.reforge(forge_item); again(), hot and p.gold >= reforge and forge_item.rarity > 0)
	panel(Rect2(652, 126, 280, 546), "Fuse gear")
	paint(Rect2(652, 126, 280, 100), func(c): Ui.wrap(c, Vector2(20, 58), "Three of a kind of rarity from your bag become one of the next. The weakest go first.", 240, 15, Ui.DIM, true))
	for i in 4:
		var tier: Dictionary = D.RARITIES[i]
		var have: int = p.bag.filter(func(it): return it.rarity == i).size()
		slab("row", Rect2(668, 256 + i * 100, 248, 86), {title = D.RARITIES[i + 1].name, sub = "%d of 3 %s" % [mini(have, 3), tier.name.to_lower()] if game.can_fuse(i) else locked_words(i), art = "fuse", tint = D.RARITIES[i + 1].color},
			func():
				var made = game.fuse_items(i)
				if made != null: forge_item = made
				again(), hot and have >= 3 and game.can_fuse(i))
	panel(Rect2(948, 126, 292, 546), "Fuse relics, %d gold" % game.fusion_price() if D.open("fuse_relics") else "Fuse relics: floor %d" % D.FROM.fuse_relics)
	var all := D.RELICS.keys().filter(func(id): return D.RELICS[id].has("fused"))
	# What you can make comes first, then what you have half of
	var parts_of := func(id: String) -> int: return D.RELICS[id].fused.filter(func(x): return p.relics.get(x, 0) > 0).size()
	var order := all.duplicate()
	order.sort_custom(func(a, b): return parts_of.call(a) * 100 - all.find(a) > parts_of.call(b) * 100 - all.find(b))
	var last := int((order.size() - 1) / float(FUSE_ROWS))
	fuse_page = clampi(fuse_page, 0, last)
	paint(Rect2(948, 608, 292, 50), func(c): Ui.text(c, Vector2(146, 30), "%d of %d" % [fuse_page + 1, last + 1], 17, Ui.PARCHMENT, Ui.bold, 1))
	for way in [-1, 1]:
		slab("button", Rect2(966 if way < 0 else 1138, 612, 84, 40), {title = "Back" if way < 0 else "More"}, func(): fuse_page += way; game.fx.sound("page"); again(), fuse_page + way >= 0 and fuse_page + way <= last)
	all = order.slice(fuse_page * FUSE_ROWS, fuse_page * FUSE_ROWS + FUSE_ROWS)
	for i in all.size():
		var id: String = all[i]
		var can: bool = hot and D.open("fuse_relics") and p.gold >= game.fusion_price() and id in D.fusions_for(p.relics)
		var parts: Array = D.RELICS[id].fused
		var y := 184 + i * 52
		var b := slab("button", Rect2(962, y, 264, 42), {}, func(): game.fuse_relics(id); again(), can)
		b.info = id
		paint(Rect2(962, y, 264, 42), func(c):
			for j in 2: Ui.picture(c, "@relic/" + parts[j], Rect2(12 + j * 38, 8, 26, 26), Color(1, 1, 1, 1.0 if p.relics.get(parts[j], 0) > 0 else 0.25))
			Ui.text(c, Vector2(94, 27), D.RELICS[id].name if can or id in game.save.relics_seen else "Unknown", 16, D.RARITIES[4].color if can else Ui.DIM, Ui.bold, 0, 160))
	hints([[game.hud.names.confirm, "Select"], [game.hud.names.sheet, "Back to the climb"]])
	return first

func dead_page() -> Control:
	var save = game.save
	panel(Rect2(340, 60, 600, 600), "", Ui.BLOOD.lightened(0.15))
	paint(Rect2(340, 60, 600, 600), func(c):
		Ui.medallion(c, Vector2(300, 74), 46, "skull", Color(1, 0.5, 0.45), Ui.BLOOD.lightened(0.2))
		Ui.text(c, Vector2(300, 176), "You climbed the tower" if game.won else "You fell", 38, Ui.BRIGHT if game.won else Color(1, 0.5, 0.42), Ui.cinzel, 1)
		Ui.text(c, Vector2(300, 202), "%s, after %d:%02d" % [D.Pace.floor_name(game.known()), int(game.run_time / 60), int(game.run_time) % 60], 18, Ui.PARCHMENT, null, 1)
		Ui.divider(c, Vector2(300, 222), 230, Ui.BLOOD.lightened(0.2))
		var facts := [["Slain", game.kills], ["Parried", game.parries], ["Returned", game.reflects], ["Echoes", "+%d" % game.earned]]
		for i in 4:
			Ui.text(c, Vector2(96 + i * 136, 268), str(facts[i][1]), 30, Ui.ECHO if i == 3 else Ui.BRIGHT, Ui.cinzel, 1)
			Ui.text(c, Vector2(96 + i * 136, 290), facts[i][0], 15, Ui.DIM, null, 1)
		var best: bool = game.rank == 1
		Ui.text(c, Vector2(300, 336), Ui.commas(int(game.score)), 40, Ui.BRIGHT if game.rank > 0 else Ui.PARCHMENT, Ui.cinzel, 1)
		Ui.text(c, Vector2(300, 360), "Your best climb ever!" if best else ("Number %d of your climbs" % game.rank if game.rank > 0 else "Your best is %s" % Ui.commas(save.best_score())), 17, Ui.GOOD if best else Ui.PARCHMENT, Ui.bold if best else null, 1)
		for i in D.ARTS.size():
			var id: String = D.ARTS.keys()[i]
			var a: Dictionary = save.arts[id]
			var up: int = a.level - game.art_start[id]
			var y := 374 + i * 29
			Ui.picture(c, id, Rect2(80, y, 24, 24), Ui.BRIGHT)
			Ui.text(c, Vector2(114, y + 19), D.ARTS[id].name, 17)
			Ui.gauge(c, Rect2(230, y + 8, 200, 9), a.xp / save.xp_needed(a.level), Color(0.85, 0.65, 0.25))
			Ui.text(c, Vector2(452, y + 19), "%d" % a.level, 19, Ui.PARCHMENT, Ui.bold)
			if up > 0: Ui.text(c, Vector2(490, y + 19), "+%d" % up, 18, Ui.GOOD, Ui.bold))
	# What changed for good, or what is nearly done.
	var news: Array = game.new_feats.slice(-3)
	var close: Array = Feats.LIST.keys().filter(func(id): return id not in save.feats)
	close.sort_custom(func(a, b): return Feats.progress(a, save) / float(Feats.LIST[a].need) > Feats.progress(b, save) / float(Feats.LIST[b].need))
	var show_these: Array = news if news else close.slice(0, 2)
	if show_these:
		panel(Rect2(956, 60, 290, 600), "New in the tower" if news else "Nearly done")
		for i in show_these.size():
			var id: String = show_these[i]
			paint(Rect2(956, 120 + i * 176, 290, 170), func(c):
				Ui.picture(c, Feats.gift_art(id), Rect2(109, 0, 72, 72), Ui.BRIGHT)
				Ui.text(c, Vector2(145, 92), Feats.LIST[id].name, 18, Ui.BRIGHT, Ui.cinzel, 1, 260)
				var tall := Ui.wrap(c, Vector2(16, 98), Feats.LIST[id].text, 258, 15, Ui.PARCHMENT, true)
				Ui.wrap(c, Vector2(16, 100 + tall), Feats.gift_words(id) if news else "%d of %d" % [Feats.progress(id, save), Feats.LIST[id].need], 258, 15, Ui.GOOD if news else Ui.DIM, true))
	return slab("primary", Rect2(450, 584, 380, 58), {title = "Foot of the ladder"}, func(): tab.hub = "climb"; game.go_to_hub())
