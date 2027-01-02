extends Button
## Every clickable thing in the menus. "look" picks how it is painted:
## button, primary, tab, card, slot, row, node, and for the title: rung, file.

const Ui := preload("res://scripts/ui.gd")
const Rungs := preload("res://scripts/rungs.gd")

var look := "button"
var title := ""
var sub := ""
var art := ""            # icon id
var tint := Ui.PARCHMENT
var lines := []          # card: text rows, or [icon, text]
var rarity := -1
var cost := ""
var cost_art := ""
var picked := false
var better := false      # slot: shows an upgrade arrow
var empty := false
var level_text := ""
var alt := Callable()    # second action: right click, or X on a controller
var info = null          # what the details panel shows while this is hot
var warm := 0.0
var dark := false        # slot: something not found yet
var waiting := true     # its photo is not taken yet
var isnew := false       # carries a glowing mark until you have looked at it
var seen := Callable()   # what to do once you have
var watch := Callable()  # asks again and again whether it is new: tabs
var arrows := false      # button: left and right of it are the one before and the next
var settle := 4         # a brand-new photo can draw white at first: paint it a few times

func _ready() -> void:
	flat = true
	text = ""
	for s in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(s, StyleBoxEmpty.new())
	set_meta("box", true)
	focus_mode = Control.FOCUS_NONE if disabled else Control.FOCUS_ALL
	mouse_exited.connect(func(): if not seen.is_null() and looked: isnew = false; queue_redraw())
	focus_exited.connect(func(): if not seen.is_null() and looked: isnew = false; queue_redraw())

var looked := false
func notice() -> void:
	## You are looking at it now. The mark stays until you look away.
	if not isnew or seen.is_null() or looked: return
	looked = true
	seen.call()

func _process(dt: float) -> void:
	if not watch.is_null() and isnew != watch.call():
		isnew = not isnew
		queue_redraw()
	if isnew: queue_redraw()
	var goal := 1.0 if (is_hovered() or has_focus()) and not disabled else 0.0
	if warm != goal:
		warm = move_toward(warm, goal, dt * 7.0)
		queue_redraw()
	if waiting and art.begins_with("@"):
		if Ui.Thumbs.ready_made.has(art): settle -= 1
		waiting = settle > 0
		queue_redraw()

func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	if button_pressed or get_draw_mode() == DRAW_PRESSED: r = r.grow(-2)
	var off := 0.45 if disabled else 1.0
	var trim := Ui.GOLD.lerp(Ui.BRIGHT, warm)
	if disabled: trim = Color(0.32, 0.3, 0.33)
	match look:
		"button", "primary": paint_button(r, trim, off)
		"tab": paint_tab(r, trim)
		"card": paint_card(r, trim)
		"slot": paint_slot(r)
		"row": paint_row(r, trim, off)
		"node": paint_node(r)
		"line": paint_line(r)
		"rung": paint_rung(r)
		"file": paint_file(r)
	if has_focus() and look not in ["rung", "file"]:
		var g := r.grow(1 if look == "line" else 5)
		Ui.outline(self, g, 13, Ui.BRIGHT, 3)
		for at in [Vector2(g.position.x, g.get_center().y), Vector2(g.end.x, g.get_center().y)]:
			Ui.diamond(self, at, 6, Ui.BRIGHT)
	if isnew:
		match look:
			"rung": Ui.exclaim(self, Vector2(10.0 * warm + Ui.width_of(title, 32, Ui.cinzel) + 26, r.get_center().y - 6), 12)
			"line": Ui.exclaim(self, Vector2(r.position.x + 30, r.position.y + 8), 7)
			"tab": Ui.exclaim(self, r.position + Vector2(8, 6), 9)
			_: Ui.exclaim(self, r.position + Vector2(6, 6), 10)

func paint_button(r: Rect2, trim: Color, off: float) -> void:
	var top := Ui.STONE_TOP.lightened(0.06 + 0.12 * warm)
	var low := Ui.STONE_LOW.lightened(0.08 * warm)
	if look == "primary" and not disabled:
		top = Color(0.75, 0.2, 0.16).lightened(0.15 * warm)
		low = Color(0.36, 0.06, 0.08).lightened(0.1 * warm)
	Ui.fill(self, r.grow(3), 12, Ui.INK, Ui.INK)
	Ui.fill(self, r, 10, top, low)
	Ui.outline(self, r.grow(-1), 10, trim, 2)
	Ui.outline(self, r.grow(-5), 8, Color(trim, 0.3), 1)
	var px := int(clampf(r.size.y * 0.42, 14, 30))
	if arrows:
		for s in [-1, 1]:
			var a := Vector2(r.get_center().x + s * (r.size.x / 2 - 13), r.get_center().y)
			draw_colored_polygon(PackedVector2Array([a + Vector2(s * 5, 0), a + Vector2(-s * 4, -7), a + Vector2(-s * 4, 7)]), trim)
	Ui.text(self, Vector2(r.get_center().x, r.get_center().y + px * 0.36), title, px, Color(Ui.PARCHMENT.lerp(Ui.BRIGHT, warm), off), Ui.cinzel, 1, r.size.x - 28)

func paint_rung(r: Rect2) -> void:
	## Words beside a rung of the title's ladder. See rungs.gd.
	var x := 10.0 * warm
	var mid := r.get_center().y
	Ui.text(self, Vector2(x, mid + (11 if sub == "" else 5)), title, 32, Ui.PARCHMENT.lerp(Rungs.GOLD, warm), Ui.cinzel)
	if sub != "": Ui.text(self, Vector2(x + 1, mid + 26), sub, 17, Color(Ui.PARCHMENT, 0.75 + 0.25 * warm))

func paint_file(r: Rect2) -> void:
	## A save file as a card. "info" holds its Save, or null while it is empty.
	r = r.grow(-8)
	r.position.y -= 7.0 * warm
	Ui.fill(self, Rect2(r.position + Vector2(0, 8), r.size).grow(3), 18, Color(0, 0, 0, 0.45), Color(0, 0, 0, 0.45))
	var base := Color("15141f").lerp(Rungs.BLADE.darkened(0.12), warm)
	Ui.fill(self, r, 16, base.lightened(0.05), base.darkened(0.12))
	Ui.outline(self, r.grow(-1), 16, Ui.GOLD.lerp(Rungs.GOLD, warm), 3)
	Ui.outline(self, r.grow(-9), 12, Color(Ui.GOLD.lerp(Rungs.GOLD, warm), 0.7), 1.5)
	var c := r.get_center().x
	var ink := Rungs.GOLD.lerp(Ui.PARCHMENT, warm)
	if info == null:
		Rungs.mark(self, Vector2(c, r.position.y + 175), 0.62, Color(Ui.GOLD, 0.55).lerp(Rungs.GOLD, warm), Color(Ui.GOLD, 0.55).lerp(Ui.INK, warm))
		Ui.text(self, Vector2(c, r.end.y - 62), "New game", 26, ink, Ui.cinzel, 1)
		Ui.text(self, Vector2(c, r.end.y - 34), "File " + title, 17, Color(Ui.PARCHMENT, 0.8), null, 1)
		return
	Ui.text(self, Vector2(c, r.position.y + 44), "File " + title, 26, ink, Ui.cinzel, 1)
	var y := r.end.y - 74
	Ui.text(self, Vector2(c, y), sub, 21, ink, Ui.bold, 1)
	for i in lines.size(): Ui.text(self, Vector2(c, y + 26 + i * 23), lines[i], 17, Ui.PARCHMENT, null, 1)

func paint_tab(r: Rect2, trim: Color) -> void:
	Ui.fill(self, r, 9, Ui.STONE_TOP.lightened(0.12) if picked else Ui.INK.lerp(Ui.STONE_TOP, warm), Ui.STONE_LOW)
	Ui.outline(self, r.grow(-1), 9, Ui.BRIGHT if picked else Color(trim, 0.6), 2)
	var color := Ui.BRIGHT if picked else Ui.DIM.lerp(Ui.PARCHMENT, warm)
	Ui.picture(self, art, Rect2(r.position + Vector2(9, 9), Vector2.ONE * (r.size.y - 18)), color)
	Ui.text(self, Vector2(r.position.x + r.size.y - 4, r.get_center().y + 6), title, 16, color, Ui.cinzel, 0, r.size.x - r.size.y - 4)
	if picked: Ui.diamond(self, Vector2(r.get_center().x, r.end.y), 6, Ui.BRIGHT)

func paint_card(r: Rect2, trim: Color) -> void:
	r.position.y -= 5.0 * warm
	Ui.fill(self, r.grow(5), 16, Color(0, 0, 0, 0.6), Color(0, 0, 0, 0.6))
	Ui.fill(self, r, 14, Ui.STONE_TOP.lerp(tint, 0.13 + 0.09 * warm + (0.12 if picked else 0.0)), Ui.STONE_LOW)
	Ui.outline(self, r, 14, Ui.INK, 6)
	Ui.outline(self, r.grow(-1), 14, Ui.BRIGHT if picked else trim, 3 if picked else 2)
	Ui.outline(self, r.grow(-8), 11, Color(tint, 0.4), 1)
	var x := r.get_center().x
	var y := r.position.y + 68
	Ui.medallion(self, Vector2(x, y), 44, art, tint.lightened(0.15), Ui.BRIGHT if picked else trim)
	Ui.text(self, Vector2(x, y + 78), title, 23, Ui.PARCHMENT, Ui.cinzel, 1, r.size.x - 30)
	y += 98
	if rarity >= 0:
		Ui.gems(self, Vector2(x, y), rarity, tint)
		Ui.text(self, Vector2(x, y + 24), sub, 15, tint, Ui.bold, 1)
		y += 42
	else:
		Ui.divider(self, Vector2(x, y), r.size.x * 0.36, trim)
		y += 14
		y += Ui.wrap(self, Vector2(r.position.x + 20, y), sub, r.size.x - 40, 16, Ui.PARCHMENT, true) + 12
	var px := 18   # one size for all the words on a card, as large as fits
	while px > 12 and words_high(px, r.size.x - 36) > r.end.y - y - 12: px -= 1
	for l in lines:
		if l is Array:
			Ui.picture(self, l[0], Rect2(r.position.x + 24, y, 24, 24), tint.lightened(0.2))
			Ui.text(self, Vector2(r.position.x + 58, y + 18), l[1], 16)
			y += 32
		else:
			y += Ui.wrap(self, Vector2(r.position.x + 18, y), l, r.size.x - 36, px, Ui.PARCHMENT, true) + 5

func words_high(px: int, wide: float) -> float:
	var high := 0.0
	for l in lines: high += 32.0 if l is Array else Ui.body.get_multiline_string_size(l, HORIZONTAL_ALIGNMENT_CENTER, wide, px).y + 5.0
	return high

func paint_slot(r: Rect2) -> void:
	var edge := Color(0.34, 0.31, 0.36) if empty else tint
	Ui.fill(self, r, 7, Ui.WELL.lerp(edge, 0.0 if empty else 0.2), Ui.WELL)
	Ui.outline(self, r, 7, Ui.INK, 5)
	Ui.outline(self, r.grow(-1), 7, edge.lerp(Ui.BRIGHT, warm) if not picked else Ui.BRIGHT, 4 if picked else 2)
	if art != "":
		Ui.picture(self, art, r.grow(-r.size.x * 0.17), Color(1, 1, 1, 0.1) if empty else (Color(0.13, 0.1, 0.18) if dark else tint.lightened(0.25)))
	if empty:
		return
	if rarity > 0:
		for i in rarity: Ui.diamond(self, Vector2(r.position.x + 9 + i * 9, r.end.y - 8), 3, tint)
	if level_text != "":
		Ui.text(self, Vector2(r.end.x - 7, r.position.y + 17), level_text, 14, Ui.PARCHMENT, Ui.bold, 2)
	if better:
		var a := Vector2(r.end.x - 12, r.end.y - 12)
		draw_colored_polygon(PackedVector2Array([a + Vector2(0, -8), a + Vector2(8, 2), a + Vector2(3, 2), a + Vector2(3, 8), a + Vector2(-3, 8), a + Vector2(-3, 2), a + Vector2(-8, 2)]), Ui.GOOD)

func paint_row(r: Rect2, trim: Color, off: float) -> void:
	Ui.fill(self, r.grow(3), 11, Ui.INK, Ui.INK)
	Ui.fill(self, r, 10, Ui.STONE_TOP.lightened(0.1 * warm), Ui.STONE_LOW.lightened(0.05 * warm))
	Ui.outline(self, r.grow(-1), 10, trim, 2)
	var mid := r.get_center().y
	var m := minf(r.size.y * 0.36, 34)
	Ui.medallion(self, Vector2(r.position.x + m + 16, mid), m, art, Color(tint, off), trim)
	var x := r.position.x + m * 2 + 32
	var room := r.size.x - (x - r.position.x) - (96 if cost != "" or level_text != "" else 14)
	Ui.text(self, Vector2(x, mid - 6), title, 19, Color(Ui.PARCHMENT, maxf(off, 0.7)), Ui.cinzel, 0, room)
	Ui.text(self, Vector2(x, mid + 17), sub, 15, Color(Ui.DIM if disabled else Ui.PARCHMENT, 0.9), null, 0, room)
	if level_text != "":
		Ui.text(self, Vector2(r.end.x - 16, mid - 10), level_text, 15, Ui.BRIGHT, Ui.bold, 2)
	if cost != "":
		var y := mid + (14 if level_text != "" else 6)
		Ui.text(self, Vector2(r.end.x - 16, y), cost, 20, Ui.PARCHMENT if not disabled else Ui.BLOOD.lightened(0.3), Ui.bold, 2)
		Ui.picture(self, cost_art, Rect2(r.end.x - 42 - Ui.width_of(cost, 20, Ui.bold), y - 18, 22, 22), Ui.ECHO if cost_art == "echoes" else Ui.BRIGHT)

func paint_line(r: Rect2) -> void:
	## One row of a list: a small picture, words, and a value on the right.
	if warm > 0.0 or picked: Ui.fill(self, r, 6, Color(Ui.GOLD, 0.25 * maxf(warm, 0.6 * int(picked))), Color(Ui.GOLD, 0.12))
	var mid := r.get_center().y
	Ui.picture(self, art, Rect2(r.position.x + 8, mid - 11, 22, 22), tint if not art.begins_with("@") else Color.WHITE)
	var room := Ui.width_of(level_text, 17, Ui.bold) + 12 if level_text != "" else 0.0
	Ui.text(self, Vector2(r.position.x + 40, mid + 6), title, 16, Ui.PARCHMENT, null, 0, r.size.x - 50 - room)
	if level_text != "": Ui.text(self, Vector2(r.end.x - 10, mid + 6), level_text, 17, Ui.BRIGHT, Ui.bold, 2)

func paint_node(r: Rect2) -> void:
	## A technique on an art's track. picked means unlocked.
	var c := r.get_center()
	var edge := Ui.BRIGHT if picked else Color(0.4, 0.37, 0.42).lerp(Ui.PARCHMENT, warm)
	Ui.diamond(self, c, r.size.x * 0.5, edge)
	Ui.diamond(self, c, r.size.x * 0.5 - 4, Ui.WELL if not picked else Color(0.3, 0.22, 0.1), edge)
	Ui.picture(self, art, Rect2(c - Vector2.ONE * r.size.x * 0.24, Vector2.ONE * r.size.x * 0.48), Ui.BRIGHT if picked else Color(0.55, 0.52, 0.55))
	if not picked:
		Ui.picture(self, "lock", Rect2(r.end - Vector2(24, 24), Vector2(20, 20)), Ui.PARCHMENT)
