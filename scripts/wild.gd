extends RefCounted
## What makes no two climbs alike: omens over a whole climb, ladders with their perils
## and prizes, and scars that stay with you.

const DANGER := [  # of a ladder: name, color, what it means
	{name = "The calm ladder", color = Color(0.5, 0.85, 1), skulls = 0},
	{name = "The risky ladder", color = Color(1, 0.75, 0.3), skulls = 1},
	{name = "The dangerous ladder", color = Color(1, 0.35, 0.25), skulls = 2},
	{name = "The mad ladder", color = Color(0.95, 0.2, 0.75), skulls = 3},
]
const HIDDEN := {name = "The black ladder", color = Color(0.55, 0.5, 0.7)}

const PRIZES := {  # what waits at the top. tier: the danger that pays it
	none = {tier = 0, text = "Nothing waits up there"},
	rest = {tier = 0, text = "Heals a third of your health, wounds too"},
	coins = {tier = 0, text = "A few coins"},
	relic = {tier = 1, text = "One relic of three"},
	gear = {tier = 1, text = "One good piece of gear of three"},
	magic = {tier = 1, text = "New magic to choose from"},
	flasks = {tier = 1, text = "Two flasks"},
	purse = {tier = 1, text = "A heavy purse"},
	fine = {tier = 2, text = "One fine relic of three"},
	golden = {tier = 2, text = "A golden chest, already paid for"},
	double = {tier = 2, text = "Two relics, each one of three"},
	smith = {tier = 2, text = "A hot forge, and gold to use it"},
	wonder = {tier = 3, text = "One relic of three, better than the floor allows"},
	hoard = {tier = 3, text = "A golden chest, a fine relic and a purse"},
	leap = {tier = 3, text = "It climbs two floors at once"},
	triple = {tier = 3, text = "Three relics, each one of three"},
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

static func roll_omen() -> String:
	var bag := []
	for id in OMENS: for i in OMENS[id].get("weight", 1): bag.append(id)
	return bag.pick_random()

static func prize_for(danger: int, boss_next: bool) -> String:
	return PRIZES.keys().filter(func(id): return PRIZES[id].tier == danger and not (id == "leap" and boss_next)).pick_random()
