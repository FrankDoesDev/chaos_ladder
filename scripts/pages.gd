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
		var b: Button = m.slab("row", Rect2(56, 150 + i * 98, 268, 84), {title = info.name if known else "?", sub = "" if known else "Higher up", art = info.art if known else "hidden", tint = info.color if known else Ui.DIM, picked = id == m.secret}.merged(m.news("secret:" + id)),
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

# --- The character ---

const Stacks := preload("res://scripts/stacks.gd")
const Wild := preload("res://scripts/wild.gd")
const Feats := preload("res://scripts/feats.gd")
const PARTS := [["stats", "Stats"], ["effects", "Effects"], ["now", "This climb"]]

static func pc(v: float) -> String:
	return "%d%%" % roundi(v * 100.0)

static func stat_rows(game) -> Array:
	## [group, icon, name, value, what it means, the keys it is made of]
	var p = game.player
	var armor := maxf(0.0, p.s("armor"))
	var less: float = armor / (armor + 60.0 + 12.0 * game.floor_number)
	return [
		["Staying alive", "health", "Health", "%d of %d" % [ceilf(p.hp), roundi(p.max_hp)], "You fall when it is gone. %d of it is wounded: only flasks, life orbs, bosses and ladders bring that back." % roundi(p.wounds), ["health", "health_pct", "health_cut", "r_tooth"]],
		["Staying alive", "armor", "Armor", str(roundi(armor)), "Every hit takes %s less on this floor. Higher up you need more armor for the same." % pc(less), ["armor"]],
		["Staying alive", "flask", "Flasks", str(p.flasks), "One flask heals %d, wounds too." % roundi(p.max_hp * 0.4 * maxf(0.2, 1.0 + p.s("flask"))), ["flask", "flasks"]],
		["Staying alive", "mend", "Health a second", Stacks.num(p.s("regen")), "Comes back by itself, all the time. Not what is wounded.", ["regen"]],
		["Staying alive", "leech", "Life steal", "%s%%" % String.num(p.s("leech") * 100.0, 1), "This part of the damage of your cuts heals you.", ["leech"]],
		["Staying alive", "thorn_ring", "Damage returned", pc(p.s("thorns")), "Whoever hits you takes this much of one of your cuts.", ["thorns"]],
		["Staying alive", "parry", "Parry timing", "+" + pc(p.s("parry")) if p.s("parry") >= 0 else pc(p.s("parry")), "You have %s seconds to parry after you raise your guard." % String.num(p.PARRY_TIME * (1.0 + p.s("parry")), 2), ["parry"]],
		["Moving", "move", "Move speed", pc(maxf(0.4, 1.0 + p.s("move"))), "100% is an ordinary run.", ["move"]],
		["Moving", "footwork", "Dashes", str(int(p.max_dashes())), "How often you can dash before you have to wait. A dash through an attack avoids it.", ["more_dash"]],
		["Moving", "low_gravity", "Jumps", str(2 + int(p.s("triple_jump") + p.s("air_jump"))), "The first from the ground, the others in the air.", ["air_jump", "triple_jump"]],
		["Finding things", "golden", "Gold found", pc(1.0 + p.s("gold")), "You hold %d gold." % p.gold, ["gold"]],
		["Finding things", "luck", "Luck", pc(game.luck()), "Makes rarer things more likely. Every floor adds 3%, every skull of a ladder 18%.", ["luck"]],
		["Finding things", "nerve", "Score multiplier", "x%s" % String.num(game.nerve, 2), "Also called Nerve. Dangerous ladders raise it, and it multiplies everything you score.", []],
		["Cutting", "damage", "Damage of a cut", str(roundi(p.cut_power())), "Your %s alone does %d. Everything else adds %s." % [p.weapon().name.to_lower(), roundi(p.weapon_damage()), pc(p.s("damage") + p.might())], ["damage", "r_mask", "r_purse", "r_tooth", "r_fish", "gold_blade", "flow", "last_stand", "rooted", "gallop", "glass_heart", "air_king"]],
		["Cutting", "speed", "Attack speed", pc(1.0 + p.s("speed")), "100% is how fast this weapon swings by itself.", ["speed"]],
		["Cutting", "crit", "Critical hits", pc(0.05 + p.s("crit")), "How many of your hits are critical ones. Everybody begins with 5%.", ["crit"]],
		["Cutting", "crit_damage", "Critical damage", "x%s" % String.num(1.6 + p.s("crit_damage"), 2), "A critical hit does this many times the damage.", ["crit_damage"]],
		["Cutting", "guard", "Knocking off balance", pc(1.0 + p.s("stagger")), "How hard your hits shake enemies. Shaken enough they stagger, and take 35% more.", ["stagger"]],
		["Cutting", "proud", "To fierce foes and bosses", "+" + pc(p.s("slayer")), "More damage to the big ones.", ["slayer"]],
		["Cutting", "blade", "To unhurt enemies", "+" + pc(p.s("opener")), "More damage while an enemy is at full health.", ["opener"]],
		["Powers and friends", "spell", "Power damage", str(roundi(p.magic_power())), "What powers are measured by. It grows with the level of your weapon, and %s come on top." % pc(p.s("spell") + (p.s("damage") + p.might()) * 0.4), ["spell"]],
		["Powers and friends", "mana", "Mana", "%d of %d" % [p.mana, p.max_mana], "Powers cost mana.", ["mana"]],
		["Powers and friends", "focus", "Mana a second", String.num(4.0 * (1.0 + p.s("mana_regen")), 1), "How fast mana comes back.", ["mana_regen"]],
		["Powers and friends", "cooldown", "Powers ready sooner", pc(p.s("cooldown")), "The wait after a power is this much shorter.", ["cooldown"]],
		["Powers and friends", "area", "Size of effects", pc(1.0 + p.s("area")), "Explosions, powers and rings. Your cuts reach a little further too.", ["area"]],
		["Powers and friends", "summon", "Summon damage", pc(1.0 + p.s("summon")), "Wolves, golems, flying blades.", ["summon"]],
	]

static func amount(key: String, v: float) -> String:
	if D.STATS.has(key): return ("+" if v >= 0 else "") + (("%s%%" % String.num(v * 100.0, 1 if absf(v) < 0.0995 and absf(v * 100.0 - roundf(v * 100.0)) > 0.04 else 0)) if D.STATS[key][1] else Stacks.num(v))
	return ("-" + pc(v)) if key == "health_cut" else "%+d" % int(v) if key in ["more_dash", "air_jump", "triple_jump", "flasks"] else ""

static func effect_words(game, key: String) -> String:
	## What something that is not a plain number does, or "".
	var said: String = Stacks.effect(key, game.player.s(key))
	if said != "": return said.left(1).to_upper() + said.substr(1)
	if D.UNIQUES.has(key): return D.fill(D.UNIQUES[key])
	for t in D.TECHNIQUES: if t[4] == key: return t[3]
	return {heavy = "Every blow of your weapon is heavy", rune_wave = "The last cut of every row throws a blade wave", r_egg = "Something hatches soon"}.get(key, "")

static func now_rows(game) -> Array:
	## [icon, name, text, color]
	var out := []
	if game.omen != "o_clear": out.append([game.omen, "Omen: " + Wild.OMENS[game.omen].name, Wild.OMENS[game.omen].text + ". For the whole climb.", Ui.ECHO.lightened(0.2)])
	if game.danger > 0: out.append(["skull", "%d skull%s on this floor" % [game.danger, "" if game.danger == 1 else "s"], "Enemies hit %d%% harder and last %d%% longer. Loot is better." % [game.danger * 12, game.danger * 18], Color(1, 0.5, 0.45)])
	for id in game.changes: out.append([id, D.CHANGES[id].name, D.CHANGES[id].text + ". Only on this floor.", Color(1, 0.8, 0.55)])
	for id in game.pains: out.append([id, D.CHANGES[id].name + ", for good", D.CHANGES[id].text + ". The endless climb never takes it back.", Color(1, 0.45, 0.4)])
	for id in game.scars: out.append(["cursed", "Scar: " + Wild.SCARS[id].name, Wild.SCARS[id].text + ". For the whole climb.", Color(1, 0.5, 0.45)])
	if game.gifts_of_run: out.append(["boon", "Gifts and prices", ", ".join(D.describe(game.gifts_of_run)) + ". From strangers and ladders, for the whole climb.", Ui.BRIGHT])
	for id in S.ORDER: if game.deep.has(id): out.append([S.LIST[id].art, S.LIST[id].name, S.LIST[id].text, S.LIST[id].color])
	if game.endless: out.append(["skull", "The Endless Suffering", "Everybody here has 60% more health and hits 35% harder, on top of the floor. Every fifth floor adds a curse for good.", Color(1, 0.3, 0.3)])
	return out

static func character(m) -> Control:
	var game = m.game
	var p = game.player
	var from: Array = p.sources()
	m.panel(Rect2(40, 84, 800, 588), "")
	var first: Button = null
	for i in PARTS.size():
		var id: String = PARTS[i][0]
		var b: Button = m.slab("button", Rect2(58 + i * 258, 98, 248, 40), {title = PARTS[i][1], picked = m.part == id, tint = Ui.BRIGHT}, func(): m.part = id; m.effect_page = 0; game.fx.sound("page"); m.again())
		if m.part == id:
			first = b
			m.paint(Rect2(58 + i * 258, 98, 248, 46), func(c): c.draw_rect(Rect2(30, 42, 188, 3), Ui.BRIGHT))
	match m.part:
		"stats":
			var at := [150.0, 150.0]
			var was := ""
			for row in stat_rows(game):
				var side := int(row[0] in ["Cutting", "Powers and friends"])
				if row[0] != was:
					was = row[0]
					var y: float = at[side]
					m.paint(Rect2(60 + side * 390, y, 370, 34), func(c): Ui.text(c, Vector2(8, 24), row[0], 17, Ui.GOLD.lightened(0.25), Ui.cinzel); c.draw_line(Vector2(8, 31), Vector2(362, 31), Color(Ui.GOLD, 0.4), 1.0))
					at[side] += 36.0
				m.slab("line", Rect2(60 + side * 390, at[side], 370, 30), {art = row[1], title = row[2], level_text = row[3], tint = Ui.BRIGHT, info = {stat = row, from = from}})
				at[side] += 31.5
		"effects":
			var rows := []
			for key in p.stats:
				if D.STATS.has(key) or absf(p.stats[key]) < 0.001 or key.begins_with("e_") or key.begins_with("w_") or key in ["health_cut", "flasks"]: continue
				var words := effect_words(game, key)
				var who: Array = from.filter(func(x): return absf(x[2].get(key, 0.0)) > 0.0)
				if words != "" and who: rows.append([words, who, key])
			list(m, rows.size(), func(i, r): m.slab("line", r, {art = rows[i][1][0][1], title = rows[i][0], tint = Ui.BRIGHT, info = {effect = rows[i][0], from = rows[i][1], key = rows[i][2]}}),
				"Relics, legendary gear, sets and techniques show up here once you have some.")
		"now":
			var rows := now_rows(game)
			list(m, rows.size(), func(i, r): m.slab("line", r, {art = rows[i][0], title = rows[i][1], tint = rows[i][3], info = {now = rows[i]}}), "Nothing out of the ordinary is going on.")
	m.panel(Rect2(856, 84, 384, 588), "")
	m.paint(Rect2(856, 84, 384, 588), func(c): told(c, m.hot.info if is_instance_valid(m.hot) and m.hot != null else null, p))
	m.hints([[game.hud.names.confirm, "Choose a part"], [game.hud.names.sheet, "Back to the climb"]])
	return first

static func list(m, count: int, make: Callable, none: String) -> void:
	const ROWS := 13
	var pages := maxi(1, ceili(count / float(ROWS)))
	m.effect_page = posmod(m.effect_page, pages)
	if count == 0: m.paint(Rect2(60, 300, 760, 60), func(c): Ui.text(c, Vector2(380, 30), none, 18, Ui.DIM, null, 1, 720))
	for i in range(m.effect_page * ROWS, mini(count, (m.effect_page + 1) * ROWS)): make.call(i, Rect2(60, 154 + (i % ROWS) * 35, 760, 32))
	if pages > 1: m.slab("button", Rect2(310, 620, 260, 40), {title = "More, page %d of %d" % [m.effect_page + 1, pages]}, func(): m.effect_page += 1; m.game.fx.sound("page"); m.again())

static func told(c: CanvasItem, what, p) -> void:
	## Where a number comes from.
	const W := 384.0
	if not what is Dictionary:
		Ui.wrap(c, Vector2(34, 200), "Select a line to see what it means and where it comes from.", W - 68, 18, Ui.DIM, true)
		return
	var y := 0.0
	var rows := []   # [icon, name, amount]
	if what.has("stat"):
		var s: Array = what.stat
		Ui.medallion(c, Vector2(W / 2, 62), 32, s[1], Ui.BRIGHT)
		Ui.text(c, Vector2(W / 2, 126), s[2], 21, Ui.PARCHMENT, Ui.cinzel, 1, W - 40)
		Ui.text(c, Vector2(W / 2, 160), s[3], 28, Ui.BRIGHT, Ui.cinzel, 1)
		y = 176 + Ui.wrap(c, Vector2(26, 172), s[4], W - 52, 16, Ui.PARCHMENT, true)
		for x in what.from:
			var words := s[5].map(func(k): return "" if absf(x[2].get(k, 0.0)) < 0.0005 else amount(k, x[2][k]) if amount(k, x[2][k]) != "" else "sometimes").filter(func(w): return w != "") as Array
			if words: rows.append([x[1], x[0], ", ".join(words)])
		for k in s[5]:
			if D.SOFT.has(k) and p.stats.get(k, 0.0) - p.s(k) > 0.006 * (1.0 if D.STATS[k][1] else 100.0):
				y += Ui.wrap(c, Vector2(26, y + 4), "Together %s, counted as %s: a lot of one thing adds less." % [amount(k, p.stats[k]), amount(k, p.s(k))], W - 52, 15, Ui.DIM.lightened(0.2), true) + 4
				break
	elif what.has("effect"):
		Ui.text(c, Vector2(W / 2, 50), "Effect", 19, Ui.GOLD.lightened(0.2), Ui.cinzel, 1)
		y = 72 + Ui.wrap(c, Vector2(26, 68), what.effect, W - 52, 20, Ui.BRIGHT, true)
		for x in what.from: rows.append([x[1], x[0], ""])
	elif what.has("now"):
		var n: Array = what.now
		Ui.medallion(c, Vector2(W / 2, 70), 36, n[0], n[3])
		Ui.text(c, Vector2(W / 2, 140), n[1], 20, n[3], Ui.cinzel, 1, W - 40)
		Ui.wrap(c, Vector2(26, 160), n[2], W - 52, 18, Ui.PARCHMENT, true)
		return
	Ui.divider(c, Vector2(W / 2, y + 16), 150)
	Ui.text(c, Vector2(W / 2, y + 42), "Comes from" if rows else "Nothing you have changes it", 15, Ui.DIM, null, 1)
	y += 54
	var gap := clampf((572.0 - y) / maxf(1, rows.size()), 15.0, 30.0)
	for i in rows.size():
		if y + gap > 580: break
		var px := minf(24, gap - 1)
		Ui.picture(c, rows[i][0], Rect2(24, y, px, px), Color.WHITE if rows[i][0].begins_with("@") else Ui.BRIGHT)
		var room := Ui.width_of(rows[i][2], 15, Ui.bold)
		Ui.text(c, Vector2(56, y + px * 0.75), rows[i][1], 15 if gap > 18 else 12, Ui.PARCHMENT, null, 0, W - 90 - room)
		Ui.text(c, Vector2(W - 24, y + px * 0.75), rows[i][2], 15 if gap > 18 else 12, Color(1, 0.5, 0.45) if rows[i][2].begins_with("-") else Ui.GOOD, Ui.bold, 2)
		y += gap

# --- Feats ---

static func feats(m) -> Control:
	var save = m.game.save
	m.panel(Rect2(60, 158, 1160, 512), "")
	m.paint(Rect2(60, 158, 1160, 40), func(c): Ui.text(c, Vector2(580, 30), "Every deed puts something new into the tower, for all your climbs. %d of %d done" % [save.feats.size(), Feats.LIST.size()], 17, Ui.PARCHMENT, null, 1))
	var first: Button = null
	for i in Feats.LIST.size():
		var id: String = Feats.LIST.keys()[i]
		var f: Dictionary = Feats.LIST[id]
		var done: bool = id in save.feats
		var b: Button = m.slab("row", Rect2(78 + (i % 3) * 378, 204 + int(i / 3.0) * 77, 368, 70), {title = f.name, sub = f.text if not done else Feats.gift_words(id), art = Feats.gift_art(id), tint = Color.WHITE if done else Color(0.3, 0.27, 0.36),
			level_text = "Done" if done else "%d / %d" % [Feats.progress(id, save), f.need] if f.need > 1 else ""}.merged(m.news("feat:" + id)))
		if first == null: first = b
	return first
