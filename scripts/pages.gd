extends RefCounted
## The page of secrets in the menu: one panel for each system that has opened to you.
## m is the menu itself (menus.gd), whose parts are used to build it.

const D := preload("res://scripts/data.gd")
const Ui := preload("res://scripts/ui.gd")
const S := preload("res://scripts/secrets.gd")

const X := 356.0      # the right panel
const WIDE := 884.0

static func secrets(m) -> Control:
	var deep = m.game.deep
	var open: Array = S.ORDER.filter(func(id): return deep.has(id))
	if m.secret not in open: m.secret = open[-1]
	m.panel(Rect2(40, 84, 300, 588), "Secrets")
	var first: Button = null
	for i in S.ORDER.size():
		var id: String = S.ORDER[i]
		var known: bool = id in open
		var info: Dictionary = S.LIST[id]
		var b: Button = m.slab("row", Rect2(56, 150 + i * 98, 268, 84), {title = info.name if known else "?", sub = "" if known else "Higher up", art = info.art if known else "hidden", tint = info.color if known else Ui.DIM, picked = id == m.secret},
			func(): m.secret = id; m.game.fx.sound("click"); m.again(), known)
		if id == m.secret:
			first = b
			m.paint(Rect2(56, 150 + i * 98, 268, 84), func(c): Ui.outline(c, Rect2(4, 4, 260, 76), 9, Ui.BRIGHT, 2))
	var now: Dictionary = S.LIST[m.secret]
	m.panel(Rect2(X, 84, WIDE, 588), "", now.color)
	m.paint(Rect2(X, 84, WIDE, 120), func(c):
		Ui.text(c, Vector2(WIDE / 2, 40), now.name, 27, now.color, Ui.cinzel, 1)
		Ui.wrap(c, Vector2(40, 52), now.text, WIDE - 80, 17, Ui.PARCHMENT, true))
	var n: Dictionary = m.game.hud.names
	match m.secret:
		"forms": forms(m)
		"stray": stray(m)
		"loom": loom(m)
		"domain": domain(m)
		"laws": laws(m)
	m.hints([[n.confirm, "Next" if m.secret in ["forms", "loom"] else "Select"], [n.scrap, "Previous" if m.secret in ["forms", "loom"] else "Take back"], [n.sheet, "Back to the climb"]] if m.secret not in ["laws", "domain"] else [[n.confirm, "Select"], [n.sheet, "Back to the climb"]])
	return first

static func cycle(list: Array, now, by: int):
	return list[posmod(list.find(now) + by, list.size())]

static func turner(m, r: Rect2, props: Dictionary, turn: Callable) -> Button:
	## A button that goes through a list, and back with the second button.
	var go := func(by: int) -> void:
		turn.call(by)
		m.game.fx.sound("page")
		m.game.player.refresh()
		m.again()
	var b: Button = m.slab("button", r, props, func(): go.call(1))
	b.alt = func(): go.call(-1)
	return b

static func forms(m) -> void:
	var state: Dictionary = m.game.deep.state
	var steps := S.STEPS.keys()
	for i in state.forms.size():
		var f: Dictionary = state.forms[i]
		var y: float = 172.0 + i * 116.0
		m.paint(Rect2(X + 20, y, WIDE - 40, 108), func(c):
			Ui.fill(c, Rect2(0, 0, WIDE - 40, 108), 10, Ui.WELL.lightened(0.05), Ui.WELL)
			Ui.outline(c, Rect2(1, 1, WIDE - 42, 106), 10, Color(Ui.GOLD, 0.6), 1.5)
			for j in 3:
				Ui.picture(c, S.STEPS[f.steps[j]][1], Rect2(82 + j * 166 - 13, 8, 26, 26), S.LIST.forms.color)
				if j < 2: Ui.text(c, Vector2(165 + j * 166, 62), ">", 20, Ui.GOLD, Ui.bold, 1)
			Ui.text(c, Vector2(504, 63), "=", 24, Ui.BRIGHT, Ui.bold, 1)
			Ui.picture(c, S.ENDS[f.end][1], Rect2(662 - 13, 8, 26, 26), Ui.BRIGHT)
			var worth := roundi(S.strength(f) * 100)
			Ui.text(c, Vector2(20, 97), S.end_words(f), 16)
			var rank := S.practice(f.uses)
			Ui.text(c, Vector2(WIDE - 60, 97), "Strength %d%%   %s" % [worth, "Mastered" if rank == S.PRACTICE.size() else "Practice %d of %d" % [f.uses, S.PRACTICE[rank]]], 15, Ui.DIM.lightened(0.2), null, 2))
		for j in 3:
			turner(m, Rect2(X + 26 + j * 166, y + 36, 150, 42), {title = S.STEPS[f.steps[j]][0]}, func(by):
				f.steps[j] = cycle(steps, f.steps[j], by)
				f.uses = 0)
		turner(m, Rect2(X + 548, y + 36, 280, 42), {title = S.ENDS[f.end][0]}, func(by): f.end = cycle(state.ends, f.end, by))
	m.paint(Rect2(X, 640, WIDE, 28), func(c): Ui.text(c, Vector2(WIDE / 2, 18), "Different deeds make it stronger. A changed step starts its practice again. The last deed of one form can begin the next", 15, Ui.DIM.lightened(0.15), null, 1))

static func stray(m) -> void:
	var deep = m.game.deep
	var p = m.game.player
	var s: Dictionary = deep.state.stray
	m.paint(Rect2(X + 20, 176, 400, 480), func(c):
		var i := 0
		for t in S.TASTES:
			var info: Array = S.TASTES[t]
			Ui.picture(c, info[1], Rect2(4, i * 34, 24, 24), info[3])
			Ui.text(c, Vector2(38, 18 + i * 34), "%s  %d" % [info[0], s[t]], 18, info[3], Ui.bold)
			Ui.text(c, Vector2(150, 18 + i * 34), info[2], 16)
			i += 1
		Ui.divider(c, Vector2(196, 110), 180)
		for j in S.GROWS.size():
			var y := 122 + j * 62
			if j < s.traits.size():
				var tr: Array = S.TRAITS[s.traits[j]]
				Ui.text(c, Vector2(4, y + 20), tr[0], 18, S.TASTES[tr[2]][3], Ui.cinzel)
				Ui.wrap(c, Vector2(4, y + 24), tr[1], 392, 15)
			else: Ui.text(c, Vector2(4, y + 20), "Grows after %d more" % (S.GROWS[j] - deep.meals()) if j == s.traits.size() else "Later", 17, Ui.DIM))
	m.paint(Rect2(X + 20, 548, 400, 30), func(c): Ui.text(c, Vector2(4, 20), "In its belly, counting twice", 16, Ui.BRIGHT, Ui.bold))
	for i in S.BELLY:
		var full: bool = i < s.belly.size()
		var id: String = s.belly[i] if full else ""
		var props := {art = "@relic/" + id, tint = D.RARITIES[D.RELICS[id].rarity].color, rarity = D.RELICS[id].rarity, info = id} if full else {empty = true, art = "relics"}
		var b: Button = m.slab("slot", Rect2(X + 26 + i * 78, 584, 68, 68), props, func(): if full: deep.give_back(i); m.game.fx.sound("pickup"); m.again(), full)
		if full: b.alt = func(): deep.give_back(i); m.game.fx.sound("pickup"); m.again()
	m.paint(Rect2(X + 190, 584, 240, 70), func(c):
		var what = m.hot.info if is_instance_valid(m.hot) and m.hot != null else null
		if what is String and D.RELICS.has(what):
			Ui.text(c, Vector2(0, 16), D.RELICS[what].name, 16, D.RARITIES[D.RELICS[what].rarity].color, Ui.bold)
			Ui.wrap(c, Vector2(0, 20), D.RELICS[what].text, 236, 14)
		elif what is Dictionary: 
			Ui.text(c, Vector2(0, 16), m.game.hud.item_name(what), 16, D.RARITIES[what.rarity].color, Ui.bold)
			Ui.wrap(c, Vector2(0, 20), "%s +%d" % [S.TASTES[S.taste_of(what)][0], 1 + what.rarity], 236, 15))
	m.paint(Rect2(X + 440, 176, 430, 30), func(c): Ui.text(c, Vector2(4, 18), "Feed it from your bag. It is gone for good" if p.bag else "Your bag is empty. It eats gear", 16, Ui.BRIGHT, Ui.bold))
	for i in p.bag.size():
		var it: Dictionary = p.bag[i]
		var b: Button = m.slab("slot", Rect2(X + 444 + (i % 8) * 52, 206 + int(i / 8.0) * 52, 47, 47), {art = D.item_icon(it), tint = D.RARITIES[it.rarity].color, rarity = it.rarity, info = it}, func(): pass)
		b.pressed.connect(func(): serve(m, b, i))
	var low := 206.0 + ceilf(p.BAG_SIZE / 8.0) * 52.0 + 8.0
	m.paint(Rect2(X + 440, low, 430, 30), func(c): Ui.text(c, Vector2(4, 18), "Or give it a relic to carry", 16, Ui.BRIGHT, Ui.bold))
	var ids: Array = p.relics.keys().filter(func(x): return x != "egg" and not D.RELICS[x].get("pact", false))
	ids.sort_custom(func(a, b): return D.RELICS[a].rarity > D.RELICS[b].rarity)
	var rows := int((652.0 - low - 30.0) / 52.0)
	for i in mini(ids.size(), rows * 8):
		var id: String = ids[i]
		m.slab("slot", Rect2(X + 444 + (i % 8) * 52, low + 30 + int(i / 8.0) * 52, 47, 47), {art = "@relic/" + id, tint = D.RARITIES[D.RELICS[id].rarity].color, rarity = D.RELICS[id].rarity, info = id, level_text = "x%d" % p.relics[id] if p.relics[id] > 1 else ""},
			func(): deep.swallow(id); m.game.fx.sound("v_mimic", 1.6); m.again(), deep.can_swallow(id))

static func serve(m, from: Control, i: int) -> void:
	## Asks before it eats something good, like salvaging does.
	var it: Dictionary = m.game.player.bag[i]
	var eat := func(): m.game.deep.feed(i); m.shut(true)
	if it.rarity < m.game.settings.ask_from: eat.call()
	else: m.open_pop(from, it, "Feed it for good?", m.game.hud.item_name(it), [["Keep it", "", func(): m.shut(true), true], ["Feed it", "", eat, true, true]])

static func loom(m) -> void:
	var state: Dictionary = m.game.deep.state
	var p = m.game.player
	for i in state.threads.size():
		var t: Dictionary = state.threads[i]
		var y: float = 172.0 + i * 116.0
		var power = p.powers[t.slot] if t.slot >= 0 else null
		m.paint(Rect2(X + 20, y, WIDE - 40, 108), func(c):
			Ui.fill(c, Rect2(0, 0, WIDE - 40, 108), 10, Ui.WELL.lightened(0.05), Ui.WELL)
			Ui.outline(c, Rect2(1, 1, WIDE - 42, 106), 10, Color(S.LIST.loom.color, 0.6), 1.5)
			Ui.picture(c, S.DEEDS[t.deed][1], Rect2(24, 20, 40, 40), S.LIST.loom.color)
			if power != null: Ui.picture(c, power.id, Rect2(498, 20, 40, 40), D.POWERS[power.id].color)
			for k in 14: Ui.diamond(c, Vector2(436 + k * 4, 40 + sin(k * 0.7) * 4), 1.6, S.LIST.loom.color if t.slot >= 0 else Ui.DIM)
			var words := "Not tied"
			if t.slot >= 0: words = "There is no power in this place" if power == null else "Casts by itself, at most every %.0f seconds, for %.0f mana" % [maxf(4.0, p.power_wait(power) * 1.2), p.power_cost(power)]
			Ui.text(c, Vector2(20, 97), words, 16, Ui.PARCHMENT if power != null else Ui.DIM))
		turner(m, Rect2(X + 96, y + 18, 352, 46), {title = S.DEEDS[t.deed][0]}, func(by): t.deed = cycle(S.DEEDS.keys(), t.deed, by))
		var title := "Nothing" if t.slot < 0 else "%d: %s" % [t.slot + 1, D.POWERS[power.id].name if power != null else "Empty"]
		turner(m, Rect2(X + 568, y + 18, 280, 46), {title = title}, func(by): t.slot = cycle([-1, 0, 1, 2, 3], t.slot, by))
	m.paint(Rect2(X, 640, WIDE, 28), func(c): Ui.text(c, Vector2(WIDE / 2, 18), "A thread has its own waiting time, so the button still works. A power it casts is a deed for your forms too", 15, Ui.DIM.lightened(0.15), null, 1))

static func domain(m) -> void:
	var state: Dictionary = m.game.deep.state
	for half in 2:
		var table: Dictionary = S.RULES if half == 0 else S.PRICES
		var now: String = state.rule if half == 0 else state.price
		var x := X + 20 + half * 428
		m.paint(Rect2(x, 158, 416, 30), func(c): Ui.text(c, Vector2(208, 20), "Your law" if half == 0 else "Its price, and how long it stays open", 17, Ui.BRIGHT, Ui.cinzel, 1))
		var i := 0
		for id in table:
			var r: Array = table[id]
			var y := 192.0 + i * 64.0
			var tint: Color = r[3] if half == 0 else Color(1, 0.62, 0.5)
			var clash: bool = half == 1 and id == "mute" and state.rule == "mirrors" or half == 0 and id == "mirrors" and state.price == "mute"
			m.slab("button", Rect2(x, y, 416, 58), {}, func():
				if half == 0: state.rule = id
				else: state.price = id
				m.game.fx.sound("click")
				m.again(), not clash)
			m.paint(Rect2(x, y, 416, 58), func(c):
				if id == now: Ui.outline(c, Rect2(4, 4, 408, 50), 8, Ui.BRIGHT, 2)
				Ui.picture(c, r[1], Rect2(12, 14, 30, 30), tint if not clash else Ui.DIM)
				Ui.text(c, Vector2(52, 25), r[0], 17, tint if not clash else Ui.DIM, Ui.cinzel)
				if half == 1: Ui.text(c, Vector2(402, 25), "%d seconds" % r[3], 15, Ui.BRIGHT, Ui.bold, 2)
				Ui.text(c, Vector2(52, 46), r[2], 14, Ui.PARCHMENT if not clash else Ui.DIM, null, 0, 356))
			i += 1
	m.paint(Rect2(X, 642, WIDE, 28), func(c): Ui.text(c, Vector2(WIDE / 2, 17), "Kills and parries fill it. Open it with %s. It closes when you step out" % m.game.hud.names.domain, 15, Ui.DIM.lightened(0.15), null, 1))

static func laws(m) -> void:
	var deep = m.game.deep
	var choices: Array = deep.state.choices
	var tint: Color = S.LIST.laws.color
	for i in choices.size():
		var id: String = choices[i]
		var l: Array = S.LAWS[id]
		m.slab("card", Rect2(X + 26 + i * 282, 170, 266, 330), {title = l[0], sub = l[2], art = l[1], tint = tint, lines = ["But: " + l[3].to_lower()]}, func(): deep.break_law(id); m.again())
	var broken: Array = deep.state.broken
	var top := 520.0 if choices else 190.0
	m.paint(Rect2(X + 26, top, WIDE - 52, 666 - top), func(c):
		if broken.is_empty(): Ui.text(c, Vector2(416, 40), "You have broken none yet. Choose one, and it stays broken", 17, Ui.DIM.lightened(0.15), null, 1)
		var gap := 72.0 if choices.is_empty() else minf(46.0, 140.0 / maxf(1.0, broken.size()))
		for i in broken.size():
			var l: Array = S.LAWS[broken[i]]
			Ui.picture(c, l[1], Rect2(4, i * gap + 2, 28, 28), tint)
			if choices.is_empty():
				Ui.text(c, Vector2(46, i * gap + 20), l[0], 19, tint, Ui.cinzel)
				Ui.text(c, Vector2(46, i * gap + 42), "%s. %s" % [l[2], l[3]], 15, Ui.PARCHMENT, null, 0, 780)
			else: Ui.text(c, Vector2(46, i * gap + 22), l[0], 18, tint, Ui.cinzel)
		if choices.is_empty(): Ui.text(c, Vector2(416, 460), "You may break another after the next boss", 15, Ui.DIM, null, 1))
