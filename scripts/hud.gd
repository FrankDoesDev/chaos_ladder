extends Control
## What you see while fighting. Also knows which device you are holding.

const D := preload("res://scripts/data.gd")
const Events := preload("res://scripts/events.gd")
const Ui := preload("res://scripts/ui.gd")
const Stacks := preload("res://scripts/stacks.gd")

class SmallMap extends Control:
	var paint: Callable
	func _draw() -> void: paint.call(self)

const KEYS := {attack = "Left click", guard = "Right click", jump = "Space", dash = "Shift", sprint = "Ctrl", power_1 = "Q", power_2 = "E",
	flask = "R", interact = "F", interact_2 = "G", power_3 = "X", power_4 = "C", view = "V", map = "M", domain = "T", sheet = "Tab", move = "WASD", confirm = "Click", scrap = "Right click", back = "Esc"}
const XBOX := {attack = "RT", guard = "LT", jump = "A", dash = "B", sprint = "L3", power_1 = "LB", power_2 = "RB",
	flask = "Y", interact = "X", interact_2 = "D-pad up", power_3 = "D-pad left", power_4 = "D-pad right", view = "R3", map = "D-pad down", domain = "LT + Y", sheet = "Menu", move = "Left stick", confirm = "A", scrap = "X", back = "B"}
const PLAYSTATION := {attack = "R2", guard = "L2", jump = "Cross", dash = "Circle", sprint = "L3", power_1 = "L1", power_2 = "R1",
	flask = "Triangle", interact = "Square", interact_2 = "D-pad up", power_3 = "D-pad left", power_4 = "D-pad right", view = "R3", map = "D-pad down", domain = "L2 + Triangle", sheet = "Options", move = "Left stick", confirm = "Cross", scrap = "Square", back = "Circle"}

var game
var hurt := 0.0
var veil := Color(1, 1, 1, 0)   # the cloud at the top of a ladder
var lines := []      # {words, color, life}
var toasts := []     # {id, life}: relics just found
var title := []      # big, middle, small
var title_life := 0.0
var shown_hp := 1.0  # trails behind, so that losses are visible
var pad := false     # a controller was used last
var pad_device := 0
var names := KEYS
var small_map: SmallMap  # its own surface, as painting it is slow
var map_wait := 0.0

func _ready() -> void:
	Ui.setup()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	small_map = SmallMap.new()
	small_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	small_map.size = Vector2(154, 154)
	small_map.paint = func(c): if game.player != null: game.menus.draw_map(c, Rect2(Vector2.ZERO, small_map.size), 0.5)
	add_child(small_map)

func is_pad_event(event: InputEvent) -> bool:
	return (event is InputEventJoypadButton and event.pressed) or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5)

func _input(event: InputEvent) -> void:
	# Follow whichever device was touched last.
	var was := pad
	if is_pad_event(event):
		pad = true
		pad_device = event.device
		var joy := Input.get_joy_name(pad_device).to_lower()
		names = PLAYSTATION if ["ps3", "ps4", "ps5", "sony", "dualshock", "dualsense", "playstation"].any(func(n): return n in joy) else XBOX
	elif event is InputEventKey or event is InputEventMouseButton or (event is InputEventMouseMotion and event.relative.length() > 3.0):
		pad = false
		names = KEYS
		if was and get_viewport().gui_get_focus_owner() != null and not game.menus.on_ladder(): get_viewport().gui_release_focus()

func _process(dt: float) -> void:
	hurt = move_toward(hurt, 0.0, 2.2 * dt)
	if game.player == null or not game.player.ladder: veil.a = move_toward(veil.a, 0.0, 1.5 * dt)
	title_life -= dt
	for l in lines: l.life -= dt
	lines = lines.filter(func(l): return l.life > 0.0)
	if toasts:
		toasts[0].life -= dt * (2.0 if toasts.size() > 2 else 1.0)
		if toasts[0].life <= 0.0: toasts.pop_front()
	if game.player != null: shown_hp = maxf(game.player.hp / game.player.max_hp, move_toward(shown_hp, 0.0, 0.35 * dt))
	small_map.visible = game.player != null and game.mode == "play"
	small_map.position = Vector2(size.x - 186, 26)
	map_wait -= dt
	if map_wait <= 0.0 and small_map.visible:
		map_wait = 0.1
		small_map.queue_redraw()
	queue_redraw()

func say(words: String, color: Color) -> void:
	lines.append({words = words, color = color, life = 4.5})
	if lines.size() > 5: lines.pop_front()

func toast(id: String) -> void:
	toasts.append({id = id, life = 3.2})

func banner(big: String, middle: String, small: String) -> void:
	title = [big, middle, small]
	title_life = 3.5

func _draw() -> void:
	var p = game.player
	if p == null or game.mode != "play":
		return
	var c := size / 2
	if veil.a > 0.0: draw_rect(Rect2(Vector2.ZERO, size), veil)
	if hurt > 0.0:
		for i in 6: draw_rect(Rect2(Vector2.ZERO, size).grow(-i * 14), Color(0.8, 0, 0, hurt * 0.28 * (1.0 - i / 6.0)), false, 28)
	enemy_bars(p)
	crosshair(p, c)
	vitals(p)
	powers(p)
	floor_corner(p)
	relic_strip(p)
	secrets(p)
	if game.menus.any_news():
		var at := Vector2(size.x - 42, size.y - 124)
		Ui.exclaim(self, at, 12)
		var wide := maxf(Ui.width_of(names.sheet, 14, Ui.bold) + 14, 24)
		Ui.keycap(self, at + Vector2(-26 - wide, 0), names.sheet)
		Ui.text(self, at + Vector2(-36 - wide, 6), "Something new", 16, Ui.BRIGHT, Ui.bold, 2)
	if game.boss != null:
		Ui.text(self, Vector2(c.x, 40), game.boss.title, 25, Ui.BRIGHT, Ui.cinzel, 1)
		Ui.gauge(self, Rect2(c.x - 270, 54, 540, 15), game.boss.hp / game.boss.max_hp, Color(0.8, 0.13, 0.17))
		for x in [-278, 278]: Ui.diamond(self, Vector2(c.x + x, 61.5), 11, Ui.GOLD)
		statuses(game.boss, Vector2(c.x, 92), 24)
	for i in lines.size():
		Ui.text(self, Vector2(size.x - 28, 268 + i * 25), lines[i].words, 17, Color(lines[i].color, minf(1.0, lines[i].life)), Ui.bold, 2, size.x * 0.44)
	if title_life > 0.0:
		var a := minf(1.0, title_life)
		for i in 2:
			var half := Vector2(420, 62)
			var mid := Vector2(c.x, c.y - 180)
			var side := 1 if i else -1
			draw_polygon(PackedVector2Array([mid - Vector2(0, half.y), mid + Vector2(side * half.x, -half.y), mid + Vector2(side * half.x, half.y), mid + Vector2(0, half.y)]), PackedColorArray([Color(0.05, 0.03, 0.09, 0.78 * a), Color(0.05, 0.03, 0.09, 0), Color(0.05, 0.03, 0.09, 0), Color(0.05, 0.03, 0.09, 0.78 * a)]))
		Ui.text(self, Vector2(c.x, c.y - 208), title[0], 46, Color(Ui.BRIGHT, a), Ui.cinzel, 1)
		if a > 0.6: Ui.divider(self, Vector2(c.x, c.y - 190), 240)
		Ui.text(self, Vector2(c.x, c.y - 158), title[1], 23, Color(Ui.PARCHMENT, a), Ui.cinzel, 1)
		Ui.text(self, Vector2(c.x, c.y - 132), title[2], 18, Color(Ui.DIM.lightened(0.3), a), null, 1)
	if game.save.runs <= 2 and game.known() == 1 and title_life <= 0.0: lesson()
	if game.focus != null: tooltip(game.focus)

func crosshair(p, c: Vector2) -> void:
	for a in 4:
		var way := Vector2.from_angle(a * PI / 2 + PI / 4)
		draw_line(c + way * 5, c + way * 10, Color(0, 0, 0, 0.6), 4)
		draw_line(c + way * 5, c + way * 10, Color(1, 1, 1, 0.85), 2)
	if p.act == "charge":
		var t: float = minf(1.0, p.act_time / p.CHARGE_TIME)
		draw_arc(c, 20, -PI / 2, -PI / 2 + TAU * t, 32, Ui.BRIGHT if t >= 1.0 else Color(1, 1, 1, 0.6), 4, true)
	if p.parry_left > 0.0: draw_arc(c, 28, 0, TAU, 40, Ui.BRIGHT, 3, true)
	if p.riposte_left > 0.0:   # the next cut is a strong one
		for a in 4: draw_arc(c, 17, a * PI / 2 + 0.25, a * PI / 2 + PI / 2 - 0.25, 10, Ui.BRIGHT, 4, true)
	tells(p)
	var pound := 1.0 - clampf(p.plunge_wait / p.PLUNGE_WAIT, 0, 1)  # an arrow: ground pound ready or not
	var drop := c + Vector2(0, 60)
	draw_colored_polygon(PackedVector2Array([drop + Vector2(-7, -4), drop + Vector2(7, -4), drop + Vector2(0, 5)]), Color(1, 0.75, 0.35, 0.9) if pound >= 1.0 else Color(0.35, 0.32, 0.36, 0.7))
	var full: int = int(p.max_dashes())
	for i in full:
		var at := c + Vector2((i - (full - 1) / 2.0) * 17, 44)
		var part := clampf(p.dashes - i, 0, 1)
		Ui.diamond(self, at, 5, Color(0.55, 0.85, 1) if part >= 1.0 else Color(0.2, 0.25, 0.32).lerp(Color(0.4, 0.55, 0.7), part))
	# Attacks about to land from outside the view
	for e in game.enemies:
		if e.state in ["windup", "lunge"]:
			var gap: Vector3 = p.to_local(e.position)
			var angle := atan2(gap.x, -gap.z)
			if absf(angle) > 0.75 and gap.length() < 14.0: threat(c, angle, Color(1, 0.15, 0.12) if e.attack in e.UNPARRYABLE else Color(1, 0.6, 0.15))
	for s in game.shots:
		if s.hostile:
			var gap: Vector3 = p.to_local(s.position)
			var angle := atan2(gap.x, -gap.z)
			if absf(angle) > 0.8 and gap.length() < 9.0: threat(c, angle, s.color)

func tells(p) -> void:
	## A ring closes around whoever is about to strike. Orange: parry as it shuts. Red: get away.
	var cam: Camera3D = p.camera
	for e in game.enemies:
		var left: float = e.strikes_in()
		if left < 0.0 or left > 1.6 or e.position.distance_to(p.position) > 14.0: continue
		var at: Vector3 = e.middle()
		if cam.is_position_behind(at) or not game.clear_path(p.eye(), at): continue
		tell(cam.unproject_position(at), left, e.attack in e.UNPARRYABLE, clampf(360.0 * e.radius / maxf(1.0, cam.global_position.distance_to(at)) * 1.6, 26.0, 90.0))
	for s in game.shots:
		if not s.hostile or cam.is_position_behind(s.position): continue
		var left: float = s.position.distance_to(p.body_middle()) / s.speed
		if left < 0.9 and s.way.dot((p.body_middle() - s.position).normalized()) > 0.8: tell(cam.unproject_position(s.position), left, not s.can_reflect(), 24.0)

func tell(at: Vector2, left: float, danger: bool, r: float) -> void:
	var now: bool = left <= 0.34 and not danger
	var color := Color(1, 0.2, 0.15) if danger else Color(1, 0.95, 0.7) if now else Color(1, 0.62, 0.18)
	var see := clampf((1.6 - left) * 2.0, 0.0, 1.0)
	draw_arc(at, r, 0, TAU, 40, Color(0, 0, 0, 0.45 * see), 6 if now else 4, true)
	draw_arc(at, r, 0, TAU, 40, Color(color, (1.0 if now else 0.55) * see), 4 if now else 2, true)
	draw_arc(at, r * (1.0 + left * 1.6), 0, TAU, 48, Color(color, 0.9 * see), 4, true)
	if danger:
		for s in [-1, 1]: draw_line(at + Vector2(-s, -1) * r * 0.32, at + Vector2(s, 1) * r * 0.32, Color(color, 0.9 * see), 5, true)
	elif now: Ui.diamond(self, at, r * 0.28, Ui.BRIGHT)

func threat(c: Vector2, angle: float, color: Color) -> void:
	var way := Vector2.from_angle(angle - PI / 2)
	var side := way.orthogonal()
	var tip := c + way * 150
	draw_colored_polygon(PackedVector2Array([tip + way * 20, tip + side * 19, tip + way * 6, tip - side * 19]), color)

func vitals(p) -> void:
	var y := size.y - 56
	var frame := Rect2(24, y - 40, 402, 82)
	Ui.fill(self, frame, 14, Color(0.09, 0.085, 0.125, 0.88), Color(0.05, 0.047, 0.07, 0.92))
	Ui.outline(self, frame, 14, Ui.GOLD, 2)
	Ui.medallion(self, Vector2(62, y), 32, "health", Color(1, 0.36, 0.34))
	var r := Rect2(110, y - 24, 296, 20)
	Ui.gauge(self, r, shown_hp, Color(0.95, 0.75, 0.6))
	var part: float = p.hp / p.max_hp
	if part > 0.01: Ui.fill(self, Rect2(r.position, Vector2(maxf(12, r.size.x * part), r.size.y)), 6, Color(0.9, 0.25, 0.22), Color(0.5, 0.06, 0.09))
	if p.wounds >= 1.0:  # the end of the bar that only deep healing brings back
		var wide: float = r.size.x * minf(1.0, p.wounds / p.max_hp)
		var bad := Rect2(r.end.x - wide, r.position.y, wide, r.size.y)
		Ui.fill(self, bad, 4, Color(0.3, 0.2, 0.34, 0.95), Color(0.16, 0.1, 0.2, 0.95))
		for i in int(wide / 9.0): draw_line(bad.position + Vector2(4 + i * 9, r.size.y - 4), bad.position + Vector2(9 + i * 9, 4), Color(0.62, 0.4, 0.62, 0.75), 2)
	Ui.text(self, r.position + Vector2(148, 16), "%d / %d" % [ceili(p.hp), ceili(p.max_hp)], 16, Ui.PARCHMENT, Ui.bold, 1)
	Ui.gauge(self, Rect2(110, y + 7, 296, 9), p.mana / p.max_mana, Color(0.25, 0.5, 1))
	Ui.gauge(self, Rect2(110, y + 26, 296, 5), p.stamina / 100.0, Color(0.9, 0.78, 0.3))
	if p.blade_element != "":
		var e: Dictionary = D.ELEMENTS[p.blade_element]
		var at := Vector2(470, y)
		Ui.medallion(self, at, 27, p.blade_element, e.color, Ui.INK)
		draw_arc(at, 30, -PI / 2, -PI / 2 + TAU * p.blade_time / p.IMBUE_TIME, 40, e.color, 5, true)
		Ui.text(self, at + Vector2(42, 6), e.name + " blade", 18, e.color, Ui.cinzel)

func square(at: Vector2, wide: float, art: String, color: Color, key: String, usable: bool, wait_part: float) -> void:
	var r := Rect2(at, Vector2.ONE * wide)
	Ui.fill(self, r, 9, Color(Ui.STONE_LOW, 0.94), Color(Ui.WELL, 0.94))
	Ui.outline(self, r, 9, Ui.INK, 6)
	Ui.outline(self, r.grow(-1), 9, Ui.BRIGHT if usable else Color(0.4, 0.37, 0.4), 2)
	if art != "": Ui.picture(self, art, r.grow(-wide * 0.17), color if usable else Color(color.get_luminance(), color.get_luminance(), color.get_luminance(), 0.45))
	if wait_part > 0.0: Ui.fill(self, Rect2(r.position + Vector2(3, 3), Vector2(wide - 6, (wide - 6) * minf(1.0, wait_part))), 2, Color(0, 0, 0, 0.62), Color(0, 0, 0, 0.62))
	var w := maxf(Ui.width_of(key, 14, Ui.bold) + 14, 24)
	Ui.keycap(self, Vector2(at.x + wide / 2 - w / 2, at.y + wide + 2), key)

func powers(p) -> void:
	var at := Vector2(size.x - 404, size.y - 102)
	for i in 4:
		var power = p.powers[i]
		var key: String = [names.power_1, names.power_2, names.power_3, names.power_4][i].replace("D-pad ", "Pad ")
		var spot := at + Vector2(i * 76, 0)
		if power == null:
			square(spot, 66, "", Color.WHITE, key, false, 0.0)
			continue
		var info: Dictionary = D.POWERS[power.id]
		square(spot, 66, power.id, info.color, key, power.wait <= 0.0 and p.mana >= p.power_cost(power), power.wait / p.power_wait(power))
		if power.wait > 0.0: Ui.text(self, spot + Vector2(33, 41), "%.0f" % ceilf(power.wait), 23, Ui.PARCHMENT, Ui.bold, 1)
		if power.level > 1: Ui.text(self, spot + Vector2(60, 17), str(power.level), 15, Ui.BRIGHT, Ui.bold, 2)
		for j in power.runes.size(): Ui.diamond(self, spot + Vector2(10 + j * 13, 57), 4.5, D.RUNES[power.runes[j]].color)
	square(at + Vector2(318, 6), 58, "flask", Color(1, 0.45, 0.45), names.flask, p.flasks > 0, 0.0)
	Ui.text(self, at + Vector2(370, 24), str(p.flasks), 18, Ui.PARCHMENT, Ui.bold, 2)

func relic_strip(p) -> void:
	## Everything you carry, along the top, in the order you found it.
	var ids: Array = p.relics.keys()
	var px := 40.0 if ids.size() <= 16 else 30.0
	var per := int((size.x - 700.0) / px)
	var top := 14.0 if game.boss == null else 112.0
	for i in ids.size():
		var row := int(i / float(per))
		var n := mini(per, ids.size() - row * per)
		var at := Vector2(size.x / 2 + ((i % per) - n / 2.0) * px, top + row * px)
		Ui.picture(self, "@relic/" + ids[i], Rect2(at + Vector2.ONE * px * 0.14, Vector2.ONE * px * 0.72))
		if p.relics[ids[i]] > 1: Ui.text(self, at + Vector2(px, px), str(p.relics[ids[i]]), int(px * 0.4), Ui.BRIGHT, Ui.bold, 2)
	if toasts:
		var t: Dictionary = toasts[0]
		var info: Dictionary = D.RELICS[t.id]
		var color: Color = D.RARITIES[info.rarity].color
		var many: int = p.relics.get(t.id, 1)
		var words: String = info.text if many < 2 else "Now: " + Stacks.lines(t.id, p)[0][1]
		var wide := minf(760.0, maxf(300.0, maxf(Ui.width_of(info.name, 22, Ui.cinzel) + 60, Ui.width_of(words, 17)) + 120))
		var slide := ease(clampf((3.2 - t.life) / 0.25, 0, 1), 0.3) * clampf(t.life / 0.2, 0, 1)
		var r := Rect2(size.x / 2 - wide / 2, size.y - 250 + (1.0 - slide) * 40, wide, 82)
		if slide < 0.05: return
		Ui.panel(self, r, color)
		Ui.picture(self, "@relic/" + t.id, Rect2(r.position + Vector2(22, 14), Vector2(54, 54)))
		Ui.text(self, r.position + Vector2(94, 36), info.name + ("  x%d" % many if many > 1 else ""), 22, color, Ui.cinzel)
		Ui.text(self, r.position + Vector2(94, 62), words, 17, Ui.PARCHMENT, null, 0, wide - 112)

func secrets(p) -> void:
	## Your last deeds, the thread that waits, the stray and the domain. Only what has opened to you.
	var deep = game.deep
	if deep.has("forms") and deep.done and game.run_time - deep.last_deed < 1.7:
		var fade: float = 1.0 - (game.run_time - deep.last_deed) / 1.7
		var list: Array = deep.done.slice(-3)
		for i in list.size():
			var at := Vector2(size.x / 2 + (i - (list.size() - 1) / 2.0) * 34, size.y / 2 + 92)
			draw_circle(at, 14, Color(0.05, 0.04, 0.08, 0.6 * fade))
			Ui.picture(self, deep.STEPS[list[i]][1], Rect2(at - Vector2(10, 10), Vector2(20, 20)), Color(deep.LIST.forms.color, fade))
	var y := size.y - 118
	if deep.has("stray"):
		var alive: bool = deep.beast != null and is_instance_valid(deep.beast)
		Ui.picture(self, "spirit_wolf", Rect2(30, y - 14, 26, 26), deep.LIST.stray.color if alive else Color(0.5, 0.48, 0.52))
		if alive: Ui.gauge(self, Rect2(64, y - 5, 130, 9), clampf(deep.beast.hp / deep.beast.full, 0.0, 1.0), deep.LIST.stray.color)
		else: Ui.text(self, Vector2(64, y + 5), "Back in %d" % ceili(maxf(0.0, deep.beast_wait)), 15, Ui.DIM.lightened(0.2))
	if deep.has("domain"):
		var at := Vector2(size.x - 446, size.y - 66)
		var law: Array = deep.RULES[deep.state.rule]
		var full: float = deep.place.left / deep.place.long if deep.place else deep.state.charge / 100.0
		Ui.medallion(self, at, 27, law[1], law[3] if full >= 1.0 or deep.place else Color(0.45, 0.42, 0.48), Ui.INK)
		draw_arc(at, 31, -PI / 2, -PI / 2 + TAU * full, 40, law[3], 5, true)
		if deep.ready_to_open(): Ui.keycap(self, at + Vector2(-Ui.width_of(names.domain, 14, Ui.bold) / 2 - 7, 46), names.domain)
	if deep.place:
		var law: Array = deep.RULES[deep.place.rule]
		for i in 3: draw_rect(Rect2(Vector2.ZERO, size).grow(-i * 9), Color(law[3], 0.13 - i * 0.035), false, 18)

func floor_corner(p) -> void:
	var name: String = game.region_info().name
	var head: String = game.Pace.floor_name(game.known())
	var wide := maxf(200.0, Ui.width_of(name, 17) + 84)
	Ui.fill(self, Rect2(24, 20, wide, 60), 12, Color(0.09, 0.085, 0.125, 0.88), Color(0.05, 0.047, 0.07, 0.92))
	Ui.outline(self, Rect2(24, 20, wide, 60), 12, Ui.GOLD, 2)
	Ui.picture(self, "climb", Rect2(36, 32, 36, 36), Ui.BRIGHT)
	Ui.text(self, Vector2(82, 46), head, 21, Ui.BRIGHT, Ui.cinzel)
	Ui.text(self, Vector2(82, 68), name, 17)
	var said: Array = game.changes.map(func(x): return [x, D.CHANGES[x].name, D.CHANGES[x].text, Color(1, 0.55, 0.42) if D.CHANGES[x].has("grim") else Color(1, 0.85, 0.65)]) + game.dread.notes().map(func(n): return [n[0], n[1], "", n[2]])
	for i in said.size():
		Ui.picture(self, said[i][0], Rect2(34, 92 + i * 28, 23, 23), said[i][3])
		Ui.text(self, Vector2(66, 109 + i * 28), said[i][1], 16, said[i][3], Ui.bold)
		if title_life > -4.0: Ui.text(self, Vector2(74 + Ui.width_of(said[i][1], 16, Ui.bold), 109 + i * 28), said[i][2], 15, Color(Ui.PARCHMENT, clampf(title_life + 4.0, 0, 1)))
	var x := 34.0  # what hangs over the whole climb
	for id in ([game.omen] if game.omen != "o_clear" else []) + range(game.scars.size()).map(func(_i): return "cursed") + game.pains:
		Ui.picture(self, id, Rect2(x, 96 + said.size() * 28, 23, 23), Color(1, 0.45, 0.4) if id == "cursed" or id in game.pains else Ui.ECHO.lightened(0.15))
		x += 28
	# The score, and what multiplies it
	Ui.text(self, Vector2(24 + wide + 16, 46), Ui.commas(int(game.score)), 24, Ui.GOOD if game.beaten else Ui.BRIGHT, Ui.cinzel)
	Ui.picture(self, "nerve", Rect2(24 + wide + 15, 54, 18, 18), Color(1, 0.55, 0.4))
	Ui.text(self, Vector2(24 + wide + 38, 69), "x%s" % String.num(game.nerve, 2), 17, Color(1, 0.7, 0.55), Ui.bold)
	if game.room != null and game.room.get("clock", 0.0) > 0.0:
		Ui.text(self, Vector2(size.x / 2, 108 if p.relics.size() > 16 else 78), "%.0f" % ceilf(game.room.clock), 44, Color(1, 0.4, 0.3) if game.room.clock < 5.0 and game.room.trial == "swift" else Ui.BRIGHT, Ui.cinzel, 1)
	var map := Rect2(size.x - 194, 18, 170, 170)
	Ui.fill(self, map, 14, Color(0.09, 0.085, 0.125, 0.75), Color(0.05, 0.047, 0.07, 0.8))
	Ui.outline(self, map, 14, Ui.GOLD, 2)
	Ui.picture(self, "golden", Rect2(size.x - 54, 196, 26, 26), Ui.BRIGHT)
	Ui.text(self, Vector2(size.x - 64, 216), str(p.gold), 22, Ui.BRIGHT, Ui.bold, 2)
	if game.room != null and game.boss == null:
		var left: int = game.enemies.size()
		for w in game.room.waves: left += w.size()
		Ui.picture(self, "skull", Rect2(size.x - 54, 226, 26, 26), Color(1, 0.6, 0.55))
		Ui.text(self, Vector2(size.x - 64, 246), str(left), 22, Ui.PARCHMENT, Ui.bold, 2)

func enemy_bars(p) -> void:
	for e in game.enemies:
		if e.boss or (e.hurt_time <= 0.0 and not e.elite and e.status.is_empty()): continue
		var top: Vector3 = e.position + Vector3.UP * (e.height + 0.4)
		if p.camera.is_position_behind(top) or top.distance_to(p.eye()) > 24.0: continue
		var at: Vector2 = p.camera.unproject_position(top)
		var wide := 78.0 if e.elite else 58.0
		var r := Rect2(at - Vector2(wide / 2, 4), Vector2(wide, 7))
		draw_rect(r.grow(2), Color(0, 0, 0, 0.75))
		draw_rect(Rect2(r.position, Vector2(wide * clampf(e.hp / e.max_hp, 0, 1), 7)), Ui.BRIGHT.lerp(Ui.BLOOD, 0.3) if e.elite else Color(0.85, 0.2, 0.2))
		if e.element != "": Ui.picture(self, e.element, Rect2(r.position - Vector2(23, 7), Vector2(20, 20)), D.ELEMENTS[e.element].color)
		if e.elite or e.mini: Ui.text(self, at - Vector2(0, 11), e.title, 15, Ui.BRIGHT, Ui.bold, 1)
		statuses(e, at - Vector2(0, 38 if e.elite else 22), 20)

func statuses(e, at: Vector2, px: float) -> void:
	var list: Array = e.status.keys()
	var words := "EXPOSED" if e.exposed_left > 0.0 else ("BRITTLE" if e.brittle_left > 0.0 else "")
	for i in list.size(): Ui.picture(self, list[i], Rect2(at + Vector2((i - list.size() / 2.0) * (px + 4), -px / 2), Vector2.ONE * px), D.ELEMENTS[list[i]].color)
	if words != "" and list.is_empty(): Ui.text(self, at + Vector2(0, 5), words, 14, Color(0.8, 1, 1), Ui.bold, 1)

func lesson() -> void:
	## Shown on the first floor of the first two climbs.
	var rows := [[names.attack, "Cut, hold to charge"], [names.guard, "Guard, tap to parry"], [names.dash, "Dash, cut to thrust"], [names.sprint, "Sprint, cut to launch"],
		[names.power_1, "Power"], [names.sheet, "Gear, relics, runes"]]
	var at := Vector2(24, size.y / 2 - 130)
	Ui.fill(self, Rect2(at, Vector2(296, 296)), 12, Color(0.09, 0.085, 0.125, 0.8), Color(0.05, 0.047, 0.07, 0.85))
	Ui.outline(self, Rect2(at, Vector2(296, 296)), 12, Color(Ui.GOLD, 0.7), 1)
	for i in rows.size():
		Ui.keycap(self, at + Vector2(16, 26 + i * 28), rows[i][0])
		Ui.text(self, at + Vector2(118, 31 + i * 28), rows[i][1], 17)
	Ui.text(self, at + Vector2(16, 204), "Orange: parry it", 16, Color(1, 0.65, 0.2), Ui.bold)
	Ui.text(self, at + Vector2(150, 204), "Red: get away", 16, Color(1, 0.35, 0.3), Ui.bold)
	Ui.wrap(self, at + Vector2(16, 212), "Parry as the ring closes. The next cut is stronger", 264, 15)
	Ui.wrap(self, at + Vector2(16, 250), "Striped health is a wound: only flasks, red orbs and climbing heal it", 264, 15)

# --- Things on the ground ---

func item_lines(item: Dictionary) -> Array:
	var out := []
	if item.slot == "weapon":
		var w: Dictionary = D.WEAPONS[item.type]
		out.append("%.0f damage, %.1f cuts a second" % [item.damage * (1.0 + 0.08 * item.plus), 1.0 / w.time])
	if item.slot == "offhand" and D.OFFHANDS[item.type].has("text"): out.append(D.OFFHANDS[item.type].text)
	out.append_array(Array(D.describe(item.mods)))
	if item.unique != "": out.append(item.unique)
	for k in item.mods: if D.UNIQUES.has(k) and D.fill(D.UNIQUES[k]) != item.unique: out.append(D.fill(D.UNIQUES[k]))
	return out

func item_name(item: Dictionary) -> String:
	return item.name + (" +%d" % item.plus if item.plus > 0 else "")

func tooltip(t) -> void:
	var p = game.player
	var verb := "Buy for %d" % t.cost if t.cost > 0 else "Take"
	match t.kind:
		"item":
			var worn = p.rival(t.item)
			var better: bool = D.item_worth(t.item) > D.item_worth(worn) * D.BETTER
			var keys := [[names.interact, verb], [names.interact_2, "and wear" if t.cost > 0 else "Wear now"]] if worn != null else [[names.interact, verb + " and wear" if t.cost > 0 else "Wear"]]
			var kind: String = D.WEAPONS[t.item.type].name.to_lower() if t.item.slot == "weapon" else D.SLOT_NAMES[t.item.slot].to_lower()
			var sub := "%s, %s" % [D.RARITIES[t.item.rarity].name, kind]
			if t.item.style != "": sub += ", %s set (%d worn)" % [D.SETS[t.item.style].name, p.set_count.get(t.item.style, 0)]
			card(D.item_icon(t.item), item_name(t.item), sub, item_lines(t.item) + (["Likely stronger than yours"] if better else []), t.color, keys)
		"relic":
			var info: Dictionary = D.RELICS[t.id]
			var rows := [info.text]
			for l in Stacks.lines(t.id, p): rows.append(["relics", "%s: %s" % l])
			for f in D.RELICS:
				if t.id in D.RELICS[f].get("fused", []) and p.relics.has(D.RELICS[f].fused[1 - D.RELICS[f].fused.find(t.id)]): rows.append("Can be fused with a relic you carry!")
			if t.id not in game.save.relics_seen: rows.append("You have never found this before")
			card("@relic/" + t.id, info.name, D.RARITIES[info.rarity].name + " relic" + (", choose one" if t.group > 0 else ""), rows, t.color, [[names.interact, verb]])
		"rune":
			var info: Dictionary = D.RUNES[t.id]
			card(t.id, info.name, "Rune for a power", [D.fill(info)], t.color, [[names.interact, verb]])
		"flask": card("flask", "Healing Flask", "You carry %d" % p.flasks, ["Heals %d%% of your health, wounds too" % roundi(40 * maxf(0.2, 1.0 + p.s("flask")))], t.color, [[names.interact, verb]])
		"chest": card("chest_box", ["Wooden Chest", "Silver Chest", "Golden Chest"][t.rank], ["Gear or a relic", "Rare gear or a finer relic", "Rare gear and a rare relic"][t.rank], ["You may open only one"] if t.group > 0 else [], t.color, [[names.interact, "Open for %d" % t.cost if t.cost > 0 else "Open"]])
		"forge": card("temper", "The Forge", "%d use%s left" % [t.heat, "" if t.heat == 1 else "s"] if t.heat > 0 else "Cold, no uses left", ["Temper or reforge a piece, join three, or fuse two matching relics"], t.color, [[names.interact, "Work"]])
		"shrine":
			var info: Array = {blood = ["Shrine of Blood", "Lose 35% of your health, choose a relic", "Bleed"], chance = ["Shrine of Chance", "A little over half the time it gives a relic", "Offer %d" % t.cost], mirror = ["Shrine of Mirrors", "Copies one of your relics at random", "Offer %d" % t.cost]}[t.id]
			card("shrine", info[0], "Shrine. You may pray at only one" if t.group > 0 else "Shrine", [info[1]], t.color, [[names.interact, info[2]]])
		"tome":
			var info: Dictionary = D.POWERS[t.power]
			var free: int = p.powers.find(null)
			var verb_2 := "Take" if t.cost == 0 else verb
			var rows := [info.text, "%d mana, %.0f seconds" % [info.cost, info.cooldown]]
			if p.owns(t.power): verb_2 = "Raise its level"
			elif free >= 0: verb_2 += ", ready on " + game.menus.keys_of_powers()[free]
			else: rows.append("It goes into your grimoire. You lose nothing")
			var keys := [[names.interact, verb_2]]
			card(t.power, info.name, "Power", rows, info.color, keys)
		"ladder":
			var way: Dictionary = t.way
			var Wild = game.Wild
			var up: String = game.Pace.floor_name(game.known() + (2 if way.prize == "leap" and not way.hidden else 1))
			var kind: Dictionary = Wild.LADDERS[way.kind]
			if way.hidden:
				card("hidden", up + ", perhaps", kind.name, ["It shows you nothing", "It may ruin this climb. It may be the best thing that ever happened to it"], Color(0.75, 0.7, 0.95), [[names.interact, "Climb anyway"]])
				return
			var rows: Array = [] if way.prize == "none" else [["prize" if Wild.PRIZES[way.prize].tier > 0 else "rest", Wild.PRIZES[way.prize].text]]
			if way.gold > 0: rows.append(["golden", "Costs %d gold" % way.gold])
			if way.blood > 0.0: rows.append(["blood", "Costs %d%% of your full health, for the rest of the climb" % roundi(way.blood * 100)])
			if way.guard: rows.append(["miniboss", "A mini boss comes down first" if not way.has("woken") else "You have woken what guards it"])
			for x in way.changes: rows.append([x, "%s: %s" % [D.CHANGES[x].name, D.CHANGES[x].text]])
			if way.danger > 0: rows.append(["skull", "Enemies hit %d%% harder and last %d%% longer" % [way.danger * 12, way.danger * 18]])
			if way.scar != "": rows.append(["cursed", "Scar for the whole climb: " + Wild.SCARS[way.scar].text.to_lower()])
			if way.danger > 0: rows.append(["nerve", "Your score multiplier grows by %s" % String.num(way.danger * 0.25, 2)])
			if rows.is_empty(): rows = [kind.text]
			card("climb", up, kind.name, rows, t.color, [[names.interact, "Climb" if not way.guard or way.has("woken") else "Wake it"]])
		"secret": card(game.deep.info(t.id).art, game.deep.info(t.id).name, "One of the great secrets of the tower", ["It is yours already. See what it can do"], t.color, [[names.interact, "Look"]])
		"event": card(Events.LIST[t.id].art, Events.LIST[t.id].name, "Who knows", [], t.color, [[names.interact, "Go closer"]])

func card(art: String, head: String, sub: String, rows: Array, color: Color, keys: Array) -> void:
	var most := minf(520.0, size.x / 2 - 104)
	var wide := maxf(300.0, maxf(Ui.width_of(head, 21, Ui.cinzel), Ui.width_of(sub, 16)) + 116)
	for r in rows: wide = maxf(wide, Ui.width_of(r if r is String else r[1], 17) + (52 if r is String else 86))
	var foot := 0.0
	for k in keys: foot += Ui.width_of(k[0], 14, Ui.bold) + Ui.width_of(k[1], 17, Ui.bold) + 46
	wide = minf(most, maxf(wide, foot + 24))
	var highs := rows.map(func(r): return maxf(27.0, Ui.body.get_multiline_string_size(r if r is String else r[1], HORIZONTAL_ALIGNMENT_LEFT, wide - (48 if r is String else 82), 17).y + 6))
	var tall := 134.0
	for h in highs: tall += h
	var at := Vector2(minf(size.x / 2 + 80, size.x - wide - 24), clampf(size.y / 2 - tall / 2, 90, maxf(90, size.y - tall - 120)))
	Ui.panel(self, Rect2(at, Vector2(wide, tall)), color.lerp(Ui.GOLD, 0.35))
	Ui.medallion(self, at + Vector2(48, 45), 26, art, color.lightened(0.15), color)
	Ui.text(self, at + Vector2(90, 40), head, 21, color.lightened(0.15), Ui.cinzel, 0, wide - 110)
	Ui.text(self, at + Vector2(90, 62), sub, 16, Ui.DIM.lightened(0.15), null, 0, wide - 110)
	var y := at.y + 82
	for i in rows.size():
		if rows[i] is Array:
			Ui.picture(self, rows[i][0], Rect2(at.x + 24, y, 24, 24), Color(1, 0.8, 0.55))
			Ui.wrap(self, Vector2(at.x + 58, y), rows[i][1], wide - 82, 17)
		else: Ui.wrap(self, Vector2(at.x + 24, y), rows[i], wide - 48, 17)
		y += highs[i]
	var x := at.x + 24
	for k in keys:
		x += Ui.keycap(self, Vector2(x, at.y + tall - 26), k[0]) + 8
		Ui.text(self, Vector2(x, at.y + tall - 20), k[1], 17, Ui.BRIGHT, Ui.bold, 0, at.x + wide - x - 10)
		x += Ui.width_of(k[1], 17, Ui.bold) + 20
