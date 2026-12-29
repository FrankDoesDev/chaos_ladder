extends Control
## Everything flat: bars, tooltips, and the menu pages.

const D := preload("res://scripts/data.gd")
const KEYS := {attack = "Left click", guard = "Right click", jump = "Space", dash = "Shift", power_1 = "Q", power_2 = "E",
	flask = "R", interact = "F", interact_2 = "G", sheet = "Tab", move = "WASD"}
const XBOX := {attack = "RT", guard = "LT", jump = "A", dash = "B", power_1 = "LB", power_2 = "RB",
	flask = "Y", interact = "X", interact_2 = "D-pad up", sheet = "Menu", move = "Left stick"}
const PLAYSTATION := {attack = "R2", guard = "L2", jump = "Cross", dash = "Circle", power_1 = "L1", power_2 = "R1",
	flask = "Triangle", interact = "Square", interact_2 = "D-pad up", sheet = "Options", move = "Left stick"}

var game
var hurt := 0.0
var lines := []      # {words, color, life}
var title := []      # big, middle, small
var title_life := 0.0
var page: Control = null
var picked := "swordsman"
var font := ThemeDB.fallback_font
var pad := false     # a controller was used last
var pad_device := 0
var names := KEYS
var page_mode := ""
var page_ready := true  # false while a page ignores the controller

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(dt: float) -> void:
	hurt = move_toward(hurt, 0.0, 2.2 * dt)
	title_life -= dt
	for l in lines: l.life -= dt
	lines = lines.filter(func(l): return l.life > 0.0)
	queue_redraw()

func _input(event: InputEvent) -> void:
	# Follow whichever device was touched last.
	var is_pad: bool = event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5)
	var is_desk: bool = event is InputEventKey or event is InputEventMouseButton or (event is InputEventMouseMotion and event.relative.length() > 3.0)
	if is_pad:
		pad_device = event.device
		var joy := Input.get_joy_name(pad_device).to_lower()
		names = PLAYSTATION if ["ps3", "ps4", "ps5", "sony", "dualshock", "dualsense", "playstation"].any(func(n): return n in joy) else XBOX
	if is_pad and page != null and page_ready and get_viewport().gui_get_focus_owner() == null:
		pad = true
		focus_page(0)
		get_viewport().set_input_as_handled()  # the first press only wakes the menu
	elif is_pad:
		pad = true
	elif is_desk and pad:
		pad = false
		names = KEYS
		if get_viewport().gui_get_focus_owner() != null:
			get_viewport().gui_release_focus()

func page_items() -> Array:
	return page.find_children("*", "Control", true, false).filter(func(c): return c is Button or c is Slider)

func focus_page(index: int) -> void:
	var items := page_items()
	# If that one is greyed out now, step back to one that works.
	for i in range(clampi(index, 0, items.size() - 1), -1, -1):
		if items[i].focus_mode == Control.FOCUS_ALL:
			items[i].grab_focus()
			return

func help() -> String:
	var n := names
	return "%s move   %s jump   %s dash   %s cut (keep holding to charge)   %s guard, tap just in time to parry\n%s / %s powers   %s flask   %s take / climb   %s character      ORANGE attacks can be parried. RED ones cannot." % [
		n.move, n.jump, n.dash, n.attack, n.guard, n.power_1, n.power_2, n.flask, n.interact, n.sheet]

func say(words: String, color: Color) -> void:
	lines.append({words = words, color = color, life = 5.0})
	if lines.size() > 6: lines.pop_front()

func banner(big: String, middle: String, small: String) -> void:
	title = [big, middle, small]
	title_life = 3.5

# --- Drawing during play ---

func write(at: Vector2, words: String, px := 16, color := Color.WHITE) -> void:
	draw_string_outline(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 6, Color(0, 0, 0, 0.75 * color.a))
	draw_string(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)

func centered(y: float, words: String, px: int, color := Color.WHITE, x := -1.0) -> void:
	var w := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	write(Vector2((size.x / 2 if x < 0 else x) - w / 2, y), words, px, color)

func bar(at: Vector2, dims: Vector2, part: float, color: Color) -> void:
	draw_rect(Rect2(at - Vector2(2, 2), dims + Vector2(4, 4)), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(at, Vector2(dims.x * clampf(part, 0, 1), dims.y)), color)

func _draw() -> void:
	var p = game.player
	if p == null or game.mode != "play":
		return
	var c := size / 2
	if hurt > 0.0:
		for i in 6:
			draw_rect(Rect2(Vector2.ZERO, size).grow(-i * 14), Color(0.8, 0, 0, hurt * 0.28 * (1.0 - i / 6.0)), false, 28)
	# Crosshair, charge and parry rings
	draw_circle(c, 2.5, Color(1, 1, 1, 0.85))
	if p.act == "charge":
		var t: float = minf(1.0, p.act_time / p.CHARGE_TIME)
		draw_arc(c, 18, -PI / 2, -PI / 2 + TAU * t, 32, Color.GOLD if t >= 1.0 else Color(1, 1, 1, 0.6), 3)
	if p.parry_left > 0.0:
		draw_arc(c, 26, 0, TAU, 40, Color.GOLD, 3)
	# Attacks about to land from outside the view
	for e in game.enemies:
		if e.state in ["windup", "lunge"]:
			var gap: Vector3 = p.to_local(e.position)
			var angle := atan2(gap.x, -gap.z)
			if absf(angle) > 0.75 and gap.length() < 14.0:
				var a := angle - PI / 2
				draw_arc(c, 120, a - 0.22, a + 0.22, 12, Color.RED if e.attack in e.UNPARRYABLE else Color.ORANGE, 7)

	var y := size.y - 44
	bar(Vector2(30, y), Vector2(300, 20), p.hp / p.max_hp, Color(0.85, 0.2, 0.2))
	write(Vector2(38, y + 16), "%d / %d" % [ceili(p.hp), int(p.max_hp)], 15)
	bar(Vector2(30, y - 18), Vector2(230, 9), p.mana / p.max_mana, Color(0.3, 0.55, 1))
	bar(Vector2(30, y - 32), Vector2(230, 6), p.stamina / 100.0, Color(0.95, 0.85, 0.35))
	write(Vector2(30, y - 44), "%s  Flasks %d        Gold %d" % [names.flask, p.flasks, p.gold], 16)
	for i in 2:
		var at := Vector2(size.x - 330 + i * 155, size.y - 74)
		var power = p.powers[i]
		draw_rect(Rect2(at, Vector2(145, 50)), Color(0, 0, 0, 0.55))
		if power == null:
			write(at + Vector2(10, 31), "%s  empty" % [names.power_1, names.power_2][i], 15, Color.GRAY)
			continue
		var info: Dictionary = D.POWERS[power.id]
		var usable: bool = power.wait <= 0.0 and p.mana >= p.power_cost(power)
		draw_rect(Rect2(at + Vector2(0, 46), Vector2(145 * clampf(1.0 - power.wait / info.cooldown, 0, 1), 4)), info.color)
		write(at + Vector2(10, 20), "%s  %s" % [[names.power_1, names.power_2][i], info.name], 14, info.color if usable else Color.GRAY)
		write(at + Vector2(10, 39), "%d mana   level %d" % [p.power_cost(power), power.level], 12, Color(0.8, 0.8, 0.8))

	write(Vector2(30, 38), "Floor %d   %s" % [game.floor_number, game.region_info().name], 20)
	for i in game.changes.size():
		var ch: Dictionary = D.CHANGES[game.changes[i]]
		write(Vector2(30, 86 + i * 21), "%s: %s" % [ch.name, ch.text], 14, Color(1, 0.8, 0.55))
	if not game.cleared and game.boss == null:
		var left: int = game.enemies.size()
		for w in game.waves: left += w.size()
		write(Vector2(size.x - 140, 38), "Enemies %d" % left, 17)
	if game.boss != null:
		centered(36, game.boss.title, 20)
		bar(Vector2(c.x - 280, 46), Vector2(560, 14), game.boss.hp / game.boss.max_hp, Color(0.8, 0.15, 0.25))
	for i in lines.size():
		write(Vector2(size.x - 330, 80 + i * 24), lines[i].words, 15, Color(lines[i].color, minf(1.0, lines[i].life)))
	if title_life > 0.0:
		var a := minf(1.0, title_life)
		centered(c.y - 230, title[0], 50, Color(1, 1, 1, a))
		centered(c.y - 192, title[1], 23, Color(1, 0.85, 0.55, a))
		centered(c.y - 166, title[2], 17, Color(0.8, 0.8, 0.85, a))
	if game.save.runs <= 2 and game.floor_number == 1:
		var rows := help().split("\n")
		for i in rows.size(): centered(size.y - 128 + i * 21, rows[i], 14, Color(0.9, 0.9, 0.9))
	if game.focus != null:
		tooltip(game.focus)

func item_lines(item: Dictionary) -> Array:
	var out := []
	if item.slot == "weapon":
		var w: Dictionary = D.WEAPONS[item.type]
		out.append("%.0f damage, %.1f cuts a second" % [item.damage * (1.0 + 0.08 * item.plus), 1.0 / w.time])
	out.append_array(Array(D.describe(item.mods)))
	if item.unique != "": out.append(item.unique)
	return out

func item_name(item: Dictionary) -> String:
	return item.name + (" +%d" % item.plus if item.plus > 0 else "")

func tooltip(p) -> void:
	var at := Vector2(size.x / 2 + 60, size.y / 2 - 30)
	match p.kind:
		"item":
			card(at, item_name(p.item), "%s %s, floor %d" % [D.RARITIES[p.item.rarity].name, p.item.slot, p.item.level], item_lines(p.item), p.color, names.interact + "  equip")
			var mine = game.player.gear.get(p.item.slot)
			if mine != null:
				card(Vector2(size.x / 2 - 340, at.y), item_name(mine), "Wearing now", item_lines(mine), D.RARITIES[mine.rarity].color, "")
		"tome":
			var info: Dictionary = D.POWERS[p.power]
			var hint: String = names.interact + "  learn"
			var has: Array = game.player.powers
			if has.any(func(x): return x != null and x.id == p.power): hint = names.interact + "  raise its level"
			elif has[1] != null: hint = "%s  replace %s      %s  replace %s" % [names.interact, names.power_1, names.interact_2, names.power_2]
			card(at, info.name, "Power", [info.text, "%d mana, %.0fs cooldown" % [info.cost, info.cooldown]], info.color, hint)
		"ladder":
			var rows: Array = p.changes.map(func(x): return "%s: %s" % [D.CHANGES[x].name, D.CHANGES[x].text])
			var harder: bool = p.changes.size() > game.base_changes()
			if harder: rows.append("Harder climb, better loot")
			card(at, "Floor %d" % (game.floor_number + 1), "The risky ladder" if harder else "The steady ladder", rows, p.color, names.interact + "  climb")

func card(at: Vector2, head: String, sub: String, rows: Array, color: Color, hint: String) -> void:
	var wide := 270.0
	for r in rows + [head, hint]:
		wide = maxf(wide, font.get_string_size(r, HORIZONTAL_ALIGNMENT_LEFT, -1, 18 if r == head else 14).x + 28)
	var tall := 62.0 + rows.size() * 20 + (26 if hint != "" else 0)
	if at.x < size.x / 2: at.x = size.x / 2 - 60 - wide
	draw_rect(Rect2(at, Vector2(wide, tall)), Color(0.04, 0.04, 0.07, 0.88))
	draw_rect(Rect2(at, Vector2(wide, 3)), color)
	write(at + Vector2(14, 26), head, 18, color)
	write(at + Vector2(14, 45), sub, 13, Color.GRAY)
	for i in rows.size(): write(at + Vector2(14, 67 + i * 20), rows[i], 14)
	if hint != "": write(at + Vector2(14, 72 + rows.size() * 20), hint, 16, Color.GOLD)

# --- Pages ---

func show_page(mode: String) -> void:
	# Buying something rebuilds the page: keep the controller's place in it.
	var keep := 0
	if page != null and mode == page_mode:
		var owner_now := get_viewport().gui_get_focus_owner()
		if owner_now != null: keep = maxi(0, page_items().find(owner_now))
	page_mode = mode
	page_ready = mode != "dead"
	if page != null:
		remove_child(page)
		page.queue_free()
		page = null
	if mode == "play":
		return
	page = ColorRect.new()
	page.color = Color(0.02, 0.02, 0.04, 0.55 if mode == "hub" else 0.8)
	add_child(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	page.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	center.add_child(box)
	match mode:
		"hub": hub_page(box)
		"boon": boon_page(box)
		"sheet": sheet_page(box)
		"dead": dead_page(box)
	if mode == "dead":
		# A moment's wait, so that a panicked jump does not skip this page.
		var shown := page
		await get_tree().create_timer(0.7).timeout
		if page != shown: return
		page_ready = true
	if not pad:
		return
	if mode == "hub" and keep == 0:
		keep = D.CLASSES.keys().find(picked)
	if mode == "sheet":
		keep = page_items().find_custom(func(c): return c is Button)
	focus_page(keep)

func label(into: Node, words: String, px := 16, color := Color.WHITE, center := true) -> Label:
	var l := Label.new()
	l.text = words
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	if center: l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	into.add_child(l)
	return l

func button(into: Node, words: String, run: Callable, dims := Vector2(220, 44), color := Color.WHITE, enabled := true) -> Button:
	var b := Button.new()
	b.text = words
	b.custom_minimum_size = dims
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.disabled = not enabled
	b.focus_mode = Control.FOCUS_ALL if enabled else Control.FOCUS_NONE
	b.add_theme_color_override("font_color", color)
	b.add_theme_color_override("font_hover_color", color.lightened(0.4))
	for state in ["normal", "hover", "pressed", "disabled"]:
		var st := StyleBoxFlat.new()
		st.bg_color = {normal = Color(0.1, 0.1, 0.15, 0.95), hover = Color(0.18, 0.18, 0.27), pressed = Color(0.25, 0.25, 0.35), disabled = Color(0.07, 0.07, 0.09, 0.9)}[state]
		st.border_color = color.darkened(0.3 if state != "disabled" else 0.7)
		st.set_border_width_all(2)
		st.set_corner_radius_all(5)
		st.set_content_margin_all(9)
		b.add_theme_stylebox_override(state, st)
	var ring := StyleBoxFlat.new()
	ring.draw_center = false
	ring.border_color = Color.WHITE
	ring.set_border_width_all(3)
	ring.set_corner_radius_all(7)
	ring.set_expand_margin_all(4)
	b.add_theme_stylebox_override("focus", ring)
	b.pressed.connect(run)
	into.add_child(b)
	return b

func row(into: Node, gap := 14) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", gap)
	into.add_child(h)
	return h

func column(into: Node, wide: float) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = wide
	into.add_child(v)
	return v

func hub_page(box: Node) -> void:
	var save = game.save
	label(box, "CHAOS LADDER", 54, Color(1, 0.85, 0.5))
	label(box, "The foot of the ladder.   Best floor %d   Climbs %d" % [save.best_floor, save.runs], 16, Color(0.8, 0.8, 0.85))
	var classes := row(box)
	for id in D.CLASSES:
		var c: Dictionary = D.CLASSES[id]
		button(classes, "%s\n\n%s\n\n%s, %s" % [c.name, c.text, D.WEAPONS[c.weapon].name, D.POWERS[c.power].name],
			func(): picked = id; show_page("hub"), Vector2(230, 150), Color.GOLD if id == picked else Color(0.75, 0.75, 0.8))
	var both := row(box, 50)
	var arts := column(both, 400)
	label(arts, "ARTS (yours forever)", 17, Color(0.6, 0.9, 1), false)
	for a in save.arts:
		label(arts, "%s %d   grows when you %s" % [D.ARTS[a].name, save.arts[a].level, D.ARTS[a].how], 15, Color.WHITE, false)
	var next := D.TECHNIQUES.filter(func(t): return save.arts[t[0]].level < t[1])
	next.sort_custom(func(x, y): return x[1] - save.arts[x[0]].level < y[1] - save.arts[y[0]].level)
	if next: label(arts, "Next technique: %s at %s %d" % [next[0][2], D.ARTS[next[0][0]].name, next[0][1]], 14, Color.GOLD, false)
	var shop := column(both, 460)
	label(shop, "ECHOES: %d" % save.echoes, 17, Color(0.8, 0.65, 1), false)
	var grid := GridContainer.new()
	grid.columns = 2
	shop.add_child(grid)
	for h in D.HUB:
		var b := button(grid, "%s %d   (%d)\n%s" % [D.HUB[h].name, save.hub[h], save.hub_cost(h), D.HUB[h].text],
			func(): save.buy(h); show_page("hub"), Vector2(226, 56), Color(0.8, 0.65, 1), save.echoes >= save.hub_cost(h))
		b.add_theme_font_size_override("font_size", 13)
	var go := row(box)
	var climb := button(go, "CLIMB", func(): game.start_run(picked), Vector2(260, 58), Color(0.6, 1, 0.7))
	climb.add_theme_font_size_override("font_size", 24)
	var leave := button(go, "Quit", func(): save.write(); get_tree().quit(), Vector2(110, 58), Color.GRAY)

	guide_down.call_deferred(climb, leave)

func guide_down(climb: Button, leave: Button) -> void:
	# On a controller, "down" must lead to CLIMB. Quit is one step to its right.
	await get_tree().process_frame
	if not is_instance_valid(climb) or not climb.is_inside_tree():
		return
	for b in page_items():
		if b != climb and b.find_valid_focus_neighbor(SIDE_BOTTOM) == leave:
			b.focus_neighbor_bottom = b.get_path_to(climb)

func boon_page(box: Node) -> void:
	label(box, "Choose what the tower gives you", 30, Color(1, 0.85, 0.5))
	var cards := row(box, 20)
	for i in game.boon_offer.size():
		var b: Dictionary = game.boon_offer[i]
		var r: Dictionary = D.RARITIES[b.rarity]
		var card_button := button(cards, "%s\n%s\n\n%s" % [b.name, r.name, "\n".join(D.describe(b.mods))], func(): game.take_boon(i), Vector2(260, 190), r.color)
		card_button.add_theme_font_size_override("font_size", 18)
	label(box, "Gold %d" % game.player.gold, 18, Color.GOLD)
	var shop := row(box)
	var f: int = game.floor_number
	var gold: int = game.player.gold
	button(shop, "Temper weapon to +%d  (%d)" % [game.player.gear.weapon.plus + 1, game.temper_cost()], func(): game.buy("temper"); show_page("boon"), Vector2(270, 48), Color.WHITE, gold >= game.temper_cost())
	button(shop, "Buy a flask  (%d)" % (40 + 5 * f), func(): game.buy("flask"); show_page("boon"), Vector2(200, 48), Color.WHITE, gold >= 40 + 5 * f)
	button(shop, "Heal fully  (%d)" % (20 + 4 * f), func(): game.buy("heal"); show_page("boon"), Vector2(200, 48), Color.WHITE, gold >= 20 + 4 * f and game.player.hp < game.player.max_hp)

func sheet_page(box: Node) -> void:
	var p = game.player
	label(box, "%s, floor %d" % [D.CLASSES[p.class_id].name, game.floor_number], 28, Color(1, 0.85, 0.5))
	var three := row(box, 40)
	var gear := column(three, 310)
	label(gear, "GEAR", 17, Color(0.6, 0.9, 1), false)
	for slot in ["weapon", "helm", "chest", "boots", "ring"]:
		var item = p.gear.get(slot)
		if item == null:
			label(gear, "%s: nothing" % slot.capitalize(), 14, Color.GRAY, false)
		else:
			label(gear, item_name(item), 15, D.RARITIES[item.rarity].color, false)
			label(gear, "   " + "\n   ".join(item_lines(item)), 12, Color(0.8, 0.8, 0.8), false)
	var totals := column(three, 230)
	label(totals, "TOTALS", 17, Color(0.6, 0.9, 1), false)
	label(totals, "Cut damage %.0f\nPower damage %.0f" % [p.cut_power(), p.magic_power()], 14, Color.WHITE, false)
	label(totals, "\n".join(D.describe(p.stats)), 13, Color(0.85, 0.85, 0.85), false)
	var more := column(three, 330)
	label(more, "BOONS", 17, Color(0.6, 0.9, 1), false)
	var counts := {}
	for b in p.boons: counts[b.name] = counts.get(b.name, 0) + 1
	label(more, ", ".join(counts.keys().map(func(n): return n + (" x%d" % counts[n] if counts[n] > 1 else ""))) if counts else "None yet", 13, Color.WHITE, false).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label(more, "TECHNIQUES", 17, Color(0.6, 0.9, 1), false)
	for t in game.save.techniques(): label(more, "%s: %s" % [t[2], t[3]], 13, Color.WHITE, false)
	if game.save.techniques().is_empty(): label(more, "None yet. Arts unlock them.", 13, Color.GRAY, false)
	speed_slider(more, "MOUSE SPEED", "sensitivity")
	speed_slider(more, "STICK SPEED", "stick_speed")
	label(box, help(), 13, Color(0.75, 0.75, 0.75))
	var go := row(box)
	button(go, "Keep climbing", func(): game.save.write(); game.set_mode("play"), Vector2(200, 46), Color(0.6, 1, 0.7))
	button(go, "Give up this climb", func(): game.killed_by = ""; game.die(), Vector2(200, 46), Color(1, 0.5, 0.45))

func speed_slider(into: Node, words: String, setting: String) -> void:
	label(into, words, 17, Color(0.6, 0.9, 1), false)
	var slider := HSlider.new()
	slider.min_value = 0.2
	slider.max_value = 3.0
	slider.step = 0.1
	slider.value = game.save.get(setting)
	slider.value_changed.connect(func(v): game.save.set(setting, v))
	into.add_child(slider)

func dead_page(box: Node) -> void:
	label(box, "YOU FELL ON FLOOR %d" % game.floor_number, 44, Color(1, 0.4, 0.35))
	label(box, "%d:%02d    %d kills    %d parries" % [int(game.run_time / 60), int(game.run_time) % 60, game.kills, game.parries], 18)
	label(box, "The tower keeps your gear. You keep what you learned.", 17, Color(0.8, 0.8, 0.85))
	for a in game.save.arts:
		var now: int = game.save.arts[a].level
		if now > game.art_start[a]:
			label(box, "%s  %d  to  %d" % [D.ARTS[a].name, game.art_start[a], now], 19, Color.GOLD)
	label(box, "+%d Echoes" % game.earned, 22, Color(0.8, 0.65, 1))
	button(row(box), "Back to the foot of the ladder", func(): game.go_to_hub(), Vector2(320, 54), Color(0.6, 1, 0.7))
