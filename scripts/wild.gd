extends RefCounted
## What makes no two climbs alike: omens over a whole climb, ladders with their perils
## and prizes, and scars that stay with you.

## The kinds of ladders. from: the first floor they come down on. danger: how many curses they bring.
## tier: what they pay, see PRIZES. Everything about when and how many is in curve.gd.
const D := preload("res://scripts/data.gd")
static var LADDERS := {
	plain = {name = "The plain ladder", sign = "Plain", from = 1, weight = 2, danger = 0, tier = -1, color = Color(0.85, 0.88, 0.95), text = "It goes up. That is all"},
	kind = {name = "The kind ladder", sign = "Kind", from = 2, weight = 3, danger = 0, tier = 0, color = Color(0.5, 0.85, 1), text = "It gives you something small, and asks for nothing"},
	trade = {name = "The trading ladder", sign = "Trade", from = 4, weight = 4, danger = 0, tier = 0, color = Color(0.45, 0.95, 0.6), text = "It changes the next floor: something better, something worse"},
	risky = {name = "The risky ladder", sign = "Risky", from = 6, weight = 3, danger = 1, tier = 1, color = Color(1, 0.75, 0.3), text = "One curse on the next floor, and a prize for it"},
	toll = {name = "The toll ladder", sign = "Toll", from = 7, weight = 2, danger = 0, tier = 1, color = Color(1, 0.9, 0.35), text = "It wants gold, and pays with something better"},
	guarded = {name = "The guarded ladder", sign = "Guarded", from = 8, weight = 2, danger = 0, tier = 2, color = Color(0.95, 0.55, 0.45), text = "Somebody strong sleeps above it. Touch it and they come down. Win, and it is yours"},
	blood = {name = "The thirsty ladder", sign = "Thirsty", from = 9, weight = 2, danger = 0, tier = 2, color = Color(0.85, 0.12, 0.25), text = "It drinks some of your health, for the rest of the climb"},
	dangerous = {name = "The dangerous ladder", sign = "Dangerous", from = 11, weight = 3, danger = 2, tier = 2, color = Color(1, 0.35, 0.2), text = "Two curses on the next floor, and a fine prize"},
	long = {name = "The long ladder", sign = "Long", from = 12, weight = 2, danger = 1, tier = -1, color = Color(0.6, 0.65, 1), text = "It climbs two floors at once. What you skip, you never see"},
	black = {name = "The black ladder", sign = "?", from = 13, weight = 2, danger = 0, tier = -1, color = Color(0.55, 0.5, 0.7), text = "It shows you nothing. It may ruin you, or make you"},
	familiar = {name = "The familiar ladder", sign = "Familiar", from = 14, weight = 2, danger = 0, tier = 1, color = Color(0.7, 1, 0.9), text = "Whatever holds on this floor follows you to the next"},
	mad = {name = "The mad ladder", sign = "Mad", from = 16, weight = 2, danger = 3, tier = 3, color = Color(0.95, 0.2, 0.75), text = "Three curses and a scar, for the best there is"},
}

const PRIZES := {  # what waits at the top. tier: how good it is
	none = {tier = -1, text = "Nothing waits up there"},
	rest = {tier = 0, text = "Heals a third of your health, wounds too"},
	coins = {tier = 0, text = "A few coins"},
	flask = {tier = 0, text = "One healing flask"},
	relic = {tier = 1, text = "One relic of three"},
	gear = {tier = 1, text = "One good piece of gear of three"},
	magic = {tier = 1, text = "New magic to choose from"},
	flasks = {tier = 1, text = "Two healing flasks"},
	purse = {tier = 1, text = "A heavy purse"},
	fine = {tier = 2, text = "One fine relic of three"},
	golden = {tier = 2, text = "A golden chest, already paid for"},
	double = {tier = 2, text = "Two relics, each one of three"},
	smith = {tier = 2, text = "A hot forge, and gold to use it"},
	wonder = {tier = 3, text = "One relic of three, better than the floor allows"},
	hoard = {tier = 3, text = "A golden chest, a fine relic and a purse"},
	triple = {tier = 3, text = "Three relics, each one of three"},
	leap = {tier = 9, text = "It climbs two floors at once"},
}

const SCARS := {  # these last for the whole climb
	limp = {name = "Limp", text = "8% slower", mods = {move = -0.08}},
	cracked = {name = "Cracked Rib", text = "12% less health", mods = {health_pct = -0.12}},
	marked = {name = "Marked", text = "Enemies hit 10% harder", mods = {e_damage = 0.1}},
	unlucky = {name = "Broken Luck", text = "-25% luck", mods = {luck = -0.25}},
	shaking = {name = "Shaking Hands", text = "8% slower attacks", mods = {speed = -0.08}},
	hollow = {name = "Hollow", text = "Flasks heal a third less", mods = {flask = -0.33}},
	noisy = {name = "Noisy", text = "More enemies notice you", mods = {e_count = 0.15}},
}

const OMENS := {  # one for each climb. nerve: what it adds to your score from the start
	o_clear = {name = "A Clear Sky", text = "Nothing out of the ordinary", mods = {}, nerve = 0.0, weight = 3},
	o_gold = {name = "A Golden Year", text = "Twice the gold, but everything hits a little harder", mods = {gold = 1.0, e_damage = 0.1}, nerve = 0.1},
	o_iron = {name = "The Iron Tower", text = "Enemies are tougher. You begin with a rare relic", mods = {e_hp = 0.25}, nerve = 0.2, relics = [2]},
	o_glass = {name = "A Sky of Glass", text = "+50% damage, -30% health", mods = {damage = 0.5, health_pct = -0.3}, nerve = 0.3},
	o_crowd = {name = "The Gathering", text = "A third more enemies on every floor", mods = {e_count = 0.33}, nerve = 0.3},
	o_magic = {name = "Wild Magic", text = "Powers come back fast and take random elements. Cuts are weaker", mods = {cooldown = 0.35, mana_regen = 1.0, r_wild = 1, damage = -0.15}, nerve = 0.0},
	o_beast = {name = "Year of the Wolf", text = "The slain sometimes rise as your wolves", mods = {w_raise = 0.12, summon = 0.4, damage = -0.1}, nerve = 0.0},
	o_blessed = {name = "Blessed", text = "You begin with a relic you should not have", mods = {}, nerve = 0.0, relics = [4]},
	o_doomed = {name = "Doomed", text = "A third less health. Much better loot", mods = {health_pct = -0.33, luck = 0.8}, nerve = 0.6},
	o_twins = {name = "The Twins", text = "Many foes are fierce, and so is their loot", mods = {e_fierce = 0.15, luck = 0.35}, nerve = 0.3},
	o_hunger = {name = "The Hungry Year", text = "No flasks to begin with, but the slain drop healing", mods = {w_orbs = 0.08}, nerve = 0.3, flasks = -2},
	o_storm = {name = "Storm Season", text = "Lightning strikes from your blade. Stars fall on some floors", mods = {r_chain = 1, r_bell = 1}, nerve = 0.1, often = "hail"},
	o_giants = {name = "Footsteps", text = "Fewer enemies, and all of them are big", mods = {e_size = 0.35, e_hp = 0.55, e_count = -0.3, e_damage = 0.1}, nerve = 0.2},
	o_night = {name = "The Long Night", text = "Every third floor is dark. Better loot", mods = {luck = 0.3}, nerve = 0.2, often = "dark"},
	o_quick = {name = "Hurry", text = "Everyone moves and attacks faster", mods = {speed = 0.2, move = 0.15, e_speed = 0.25, e_run = 0.2}, nerve = 0.2},
	o_debt = {name = "In Debt", text = "You begin with two relics and owe for them: less gold, nothing is cheap", mods = {gold = -0.5}, nerve = 0.2, relics = [1, 1]},
}

static func _static_init() -> void: D.lock(LADDERS)

static func roll_omen() -> String:
	var bag := []
	for id in OMENS: if not D.locked.has(id): for i in OMENS[id].get("weight", 1): bag.append(id)
	return bag.pick_random()

static func prize_for(tier: int, not_these := []) -> String:
	if tier < 0: return "none"
	var free := PRIZES.keys().filter(func(id): return PRIZES[id].tier == tier and id not in not_these)
	return free.pick_random()

static func pick_kinds(f: int, count: int, grim: bool, changed: bool) -> Array:
	## Which ladders come down on floor f, calmest first. A kind shows itself on its first floor.
	## One of them can always be climbed, whatever you carry.
	if f == 1: return ["plain"]
	if f < 4: return ["kind", "kind"]
	var boss_next := (f + 1) % 5 == 0
	var bag := []
	for k in LADDERS:
		var l: Dictionary = LADDERS[k]
		if f < l.from or k == "long" and boss_next or k == "familiar" and not changed: continue
		if count == 1 and (l.danger > 1 or k in ["toll", "black"]): continue
		if grim and l.danger == 0 and k not in ["trade", "black"]: continue
		for i in l.weight: bag.append(k)
	bag.shuffle()
	var out := LADDERS.keys().filter(func(k): return LADDERS[k].from == f and k in bag)
	for k in bag: if k not in out and out.size() < count: out.append(k)
	if out.all(func(k): return k == "toll"): out.append("plain")
	out.sort_custom(func(a, b): return LADDERS.keys().find(a) < LADDERS.keys().find(b))
	return out
