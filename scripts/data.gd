extends RefCounted
## Every class, item, power, boon and floor change. No game logic beyond rolling.
## "mods" are added together from all sources; player.gd reads the totals.

const STATS := {  # key: [label, shown as percent]
	damage = ["Damage", true], crit = ["Critical chance", true], crit_damage = ["Critical damage", true],
	speed = ["Attack speed", true], health = ["Health", false], health_pct = ["Health", true],
	armor = ["Armor", false], move = ["Move speed", true], leech = ["Life steal", true],
	mana = ["Mana", false], mana_regen = ["Mana recovery", true], spell = ["Power damage", true],
	summon = ["Summon damage", true], parry = ["Parry timing", true], luck = ["Luck", true],
	gold = ["Gold", true], cooldown = ["Cooldown reduction", true],
}

const ELEMENTS := {
	fire = {name = "Fire", color = Color(1, 0.42, 0.12), state = "Burning", against = "frost"},
	frost = {name = "Frost", color = Color(0.45, 0.8, 1), state = "Chilled", against = "fire"},
	storm = {name = "Storm", color = Color(0.72, 0.6, 1), state = "Shocked", against = "venom"},
	venom = {name = "Venom", color = Color(0.5, 0.95, 0.3), state = "Poisoned", against = "storm"},
}
const REACTIONS := {  # the two elements in alphabetical order
	"fire+frost": {name = "SHATTER", text = "A burst of damage that staggers", color = Color(1, 0.8, 0.7)},
	"fire+venom": {name = "COMBUSTION", text = "A wide explosion", color = Color(1, 0.6, 0.1)},
	"fire+storm": {name = "OVERLOAD", text = "A blast that throws enemies into the air", color = Color(1, 0.5, 0.8)},
	"frost+storm": {name = "SUNDER", text = "Takes 40% more damage for 6 seconds", color = Color(0.7, 0.85, 1)},
	"frost+venom": {name = "BRITTLE", text = "Frozen solid. The next heavy cut deals triple", color = Color(0.6, 1, 0.9)},
	"storm+venom": {name = "CONTAGION", text = "Both elements leap to everyone near", color = Color(0.8, 1, 0.4)},
}

const RARITIES := [
	{name = "Common", color = Color(0.8, 0.8, 0.8), weight = 60.0, affixes = 0, power = 1.0},
	{name = "Uncommon", color = Color(0.35, 0.9, 0.4), weight = 26.0, affixes = 1, power = 1.12},
	{name = "Rare", color = Color(0.3, 0.6, 1.0), weight = 10.0, affixes = 2, power = 1.25},
	{name = "Epic", color = Color(0.75, 0.35, 1.0), weight = 3.2, affixes = 3, power = 1.4},
	{name = "Legendary", color = Color(1.0, 0.65, 0.15), weight = 0.8, affixes = 3, power = 1.6},
]

const CLASSES := {
	swordsman = {name = "Swordsman", text = "Pure blade. Hits hard, parries easily.", weapon = "longsword", power = "blade_wave",
		mods = {damage = 0.15, crit = 0.08, parry = 0.25}},
	spellblade = {name = "Spellblade", text = "Cuts refill mana. Casting a power wreathes your blade in its element.", weapon = "katana", power = "firebolt",
		mods = {spell = 0.35, mana = 40, mana_regen = 0.4, cut_mana = 3, cast_imbue = 1}},
	caller = {name = "Caller", text = "Never fights alone. Starts with a spirit wolf.", weapon = "rapier", power = "spirit_wolf",
		mods = {summon = 0.5, mana = 20, cooldown = 0.15}},
	vanguard = {name = "Vanguard", text = "Slow, armored and very hard to kill.", weapon = "greatsword", power = "frost_nova",
		mods = {health = 50, armor = 25, move = -0.08}},
}

const WEAPONS := {  # arc: half the swing's width in degrees
	longsword = {name = "Longsword", damage = 15.0, time = 0.46, reach = 3.1, arc = 60.0, size = 1.0},
	katana = {name = "Katana", damage = 12.0, time = 0.37, reach = 3.0, arc = 62.0, size = 1.02},
	rapier = {name = "Rapier", damage = 9.5, time = 0.29, reach = 3.3, arc = 38.0, size = 0.95},
	greatsword = {name = "Greatsword", damage = 26.0, time = 0.72, reach = 3.8, arc = 75.0, size = 1.35},
}

const ARMOR := {
	helm = {names = ["Hood", "Helm", "Crown"], armor = 5.0},
	chest = {names = ["Coat", "Mail", "Plate"], armor = 12.0},
	boots = {names = ["Boots", "Greaves", "Striders"], armor = 5.0},
	ring = {names = ["Ring", "Band", "Signet"], armor = 0.0},
}

const AFFIXES := [  # stat, smallest, largest, word for the item's name
	["damage", 0.08, 0.16, "Savage"], ["crit", 0.04, 0.09, "Keen"], ["crit_damage", 0.15, 0.35, "Cruel"],
	["speed", 0.05, 0.12, "Swift"], ["health", 12, 28, "Hearty"], ["armor", 5, 12, "Warded"],
	["move", 0.04, 0.09, "Fleet"], ["leech", 0.01, 0.03, "Thirsting"], ["mana", 10, 25, "Deep"],
	["mana_regen", 0.12, 0.3, "Flowing"], ["spell", 0.1, 0.22, "Arcane"], ["summon", 0.12, 0.28, "Kindred"],
	["parry", 0.08, 0.2, "Patient"], ["luck", 0.08, 0.2, "Lucky"], ["cooldown", 0.04, 0.09, "Restless"],
]

const UNIQUES := [  # legendary effects: key, item name, text
	["storm_third", "Stormcaller's", "Every third cut releases lightning"],
	["parry_nova", "Winterglass", "Parrying releases a frost nova"],
	["kill_blast", "Powderkeg", "Slain enemies explode"],
	["phoenix", "Phoenix", "Once per floor, survive a killing blow"],
	["echo_cut", "Twice-Forged", "Cuts strike a second time for 40%"],
	["wolf_crit", "Packleader's", "Critical cuts sometimes call a spirit wolf"],
]

const POWERS := {
	blade_wave = {name = "Blade Wave", text = "A flying cut that carries your blade's element", cost = 20, cooldown = 2.0, color = Color(0.6, 0.9, 1)},
	firebolt = {name = "Firebolt", text = "Explodes on impact", element = "fire", cost = 22, cooldown = 1.1, color = Color(1, 0.45, 0.1)},
	frost_nova = {name = "Frost Nova", text = "Chills everything near you", element = "frost", cost = 30, cooldown = 6.0, color = Color(0.5, 0.8, 1)},
	chain_lightning = {name = "Chain Lightning", text = "Jumps between up to six enemies", element = "storm", cost = 28, cooldown = 4.0, color = Color(0.8, 0.8, 1)},
	blink_strike = {name = "Blink Strike", text = "Teleport forward, cutting all in your path", cost = 25, cooldown = 4.0, color = Color(0.7, 0.4, 1)},
	meteor = {name = "Meteor", text = "Falls where you are looking after a moment", element = "fire", cost = 50, cooldown = 9.0, color = Color(1, 0.3, 0.1)},
	mend = {name = "Mend", text = "Heal a quarter of your health", cost = 45, cooldown = 14.0, color = Color(0.4, 1, 0.5)},
	spirit_wolf = {name = "Spirit Wolf", text = "Summon: a fast hunter, 30 seconds", cost = 35, cooldown = 12.0, color = Color(0.4, 0.9, 0.9)},
	blade_spirits = {name = "Blade Spirits", text = "Summon: three flying swords, 20 seconds", cost = 45, cooldown = 17.0, color = Color(1, 0.85, 0.5)},
	stone_golem = {name = "Stone Golem", text = "Summon: draws enemies to itself, 25 seconds", cost = 55, cooldown = 24.0, color = Color(0.7, 0.65, 0.55)},
}

const BOONS := [  # name, mods at common strength (multiplied by rarity)
	["Heavier Hand", {damage = 0.12}], ["Quick Wrist", {speed = 0.08}], ["Killing Eye", {crit = 0.06}],
	["No Mercy", {crit_damage = 0.25}], ["Thick Blood", {health = 25}], ["Iron Skin", {armor = 12}],
	["Light Feet", {move = 0.06, parry = 0.05}], ["Red Thirst", {leech = 0.015}], ["Deep Well", {mana = 25, mana_regen = 0.15}],
	["Kindled Mind", {spell = 0.18}], ["Pack Bond", {summon = 0.22}], ["Calm Guard", {parry = 0.15, armor = 5}],
	["Restless Magic", {cooldown = 0.07}], ["Fortune", {luck = 0.2, gold = 0.2}],
]
const BOON_POWER := [1.0, 1.4, 1.9, 2.6, 3.5]

## Stats change the player. e_ keys change enemies. w_ keys change the world.
const CHANGES := {
	low_gravity = {name = "Weightless", text = "Gravity barely holds you", mods = {w_gravity = -0.62}},
	giants = {name = "Giants", text = "Fewer, bigger, tougher enemies", mods = {e_size = 0.5, e_hp = 0.55, e_count = -0.35, e_speed = -0.1}},
	swarm = {name = "Swarm", text = "Many more enemies, small and weak", mods = {e_size = -0.3, e_hp = -0.5, e_count = 0.9}},
	glass = {name = "Glass", text = "You deal double damage. They hit 70% harder", mods = {damage = 1.0, e_damage = 0.7}},
	dark = {name = "Lights Out", text = "You can barely see. Better loot", mods = {w_dark = 1, luck = 0.6}},
	ice = {name = "Black Ice", text = "The floor is slippery, and you are fast", mods = {w_ice = 1, move = 0.25}},
	golden = {name = "Gilded", text = "Far more gold, tougher enemies", mods = {gold = 1.5, e_hp = 0.25}},
	frenzy = {name = "Frenzy", text = "Everyone attacks faster, you included", mods = {e_speed = 0.35, speed = 0.3}},
	blood = {name = "Blood Moon", text = "Your cuts heal you. Theirs hurt more", mods = {leech = 0.08, e_damage = 0.3}},
	mana_storm = {name = "Mana Storm", text = "Mana floods back, powers recharge fast", mods = {mana_regen = 3.0, cooldown = 0.4, e_speed = 0.12}},
	volatile = {name = "Volatile", text = "Enemies explode when they die", mods = {w_volatile = 1}},
	silence = {name = "Silence", text = "Powers cost double. Cuts deal 45% more", mods = {w_silence = 1, damage = 0.45}},
	bones = {name = "Restless Dead", text = "Some of the slain rise as your wolves", mods = {w_raise = 0.3, e_hp = 0.15}},
	cursed = {name = "Cursed", text = "A quarter less health, much better loot", mods = {health_pct = -0.25, luck = 1.2}},
}

const ENEMIES := {
	husk = {name = "Husk", hp = 55.0, damage = 15.0, speed = 4.6, poise = 3.0, radius = 0.45, height = 1.8, gold = 4,
		attacks = ["swipe"], windup = 0.62, rest = 0.9, color = Color(0.45, 0.42, 0.5), from = 1, weight = 10},
	skitter = {name = "Skitter", hp = 28.0, damage = 11.0, speed = 7.4, poise = 1.0, radius = 0.4, height = 1.0, gold = 3,
		attacks = ["lunge"], windup = 0.5, rest = 1.1, color = Color(0.6, 0.3, 0.3), from = 1, weight = 6},
	hexer = {name = "Hexer", hp = 38.0, damage = 14.0, speed = 4.0, poise = 2.0, radius = 0.4, height = 1.9, gold = 6,
		attacks = ["bolt"], windup = 0.75, rest = 1.6, color = Color(0.35, 0.3, 0.65), from = 2, weight = 5},
	wisp = {name = "Wisp", hp = 16.0, damage = 20.0, speed = 6.2, poise = 99.0, radius = 0.4, height = 1.4, gold = 4,
		attacks = ["burst"], windup = 0.8, rest = 1.0, color = Color(0.9, 0.5, 0.2), from = 3, weight = 4},
	brute = {name = "Brute", hp = 160.0, damage = 26.0, speed = 3.6, poise = 9.0, radius = 0.75, height = 2.6, gold = 12,
		attacks = ["swipe", "slam"], windup = 0.85, rest = 1.2, color = Color(0.5, 0.35, 0.25), from = 4, weight = 3},
	bulwark = {name = "Bulwark", hp = 80.0, damage = 17.0, speed = 3.6, poise = 5.0, radius = 0.55, height = 2.0, gold = 9,
		attacks = ["swipe"], windup = 0.7, rest = 1.0, color = Color(0.35, 0.42, 0.5), from = 3, weight = 4, shield = true},
	oracle = {name = "Oracle", hp = 55.0, damage = 22.0, speed = 3.4, poise = 3.0, radius = 0.45, height = 2.2, gold = 12,
		attacks = ["doom", "bolt", "bolt"], windup = 0.9, rest = 1.5, color = Color(0.45, 0.12, 0.2), from = 5, weight = 3},
	keeper = {name = "The Rung Keeper", hp = 1500.0, damage = 22.0, speed = 4.6, poise = 24.0, radius = 1.1, height = 3.8, gold = 80,
		attacks = ["swipe", "slam", "ring", "swipe"], windup = 0.8, rest = 0.8, color = Color(0.4, 0.4, 0.55), boss = true},
	bellringer = {name = "The Bellringer", hp = 1400.0, damage = 20.0, speed = 4.2, poise = 22.0, radius = 1.0, height = 3.6, gold = 90,
		attacks = ["volley", "ring", "swipe", "volley"], windup = 0.8, rest = 0.8, color = Color(0.6, 0.5, 0.25), boss = true},
	mother = {name = "Mother of Blades", hp = 1400.0, damage = 21.0, speed = 5.8, poise = 22.0, radius = 0.95, height = 3.3, gold = 100,
		attacks = ["lunge", "swipe", "call", "lunge", "volley"], windup = 0.7, rest = 0.65, color = Color(0.6, 0.25, 0.4), boss = true},
}
const BOSSES := ["keeper", "bellringer", "mother"]

const REGIONS := [
	{name = "The Cellars", stone = Color(0.36, 0.36, 0.42), light = Color(1, 0.7, 0.4), fog = Color(0.05, 0.05, 0.08)},
	{name = "The Drowned Halls", stone = Color(0.25, 0.4, 0.42), light = Color(0.4, 0.95, 0.9), fog = Color(0.02, 0.09, 0.11)},
	{name = "The Ember Works", stone = Color(0.4, 0.28, 0.25), light = Color(1, 0.4, 0.15), fog = Color(0.12, 0.04, 0.02)},
	{name = "The Pale Garden", stone = Color(0.55, 0.55, 0.5), light = Color(0.8, 1, 0.7), fog = Color(0.12, 0.14, 0.11)},
	{name = "The Storm Rungs", stone = Color(0.3, 0.28, 0.45), light = Color(0.65, 0.55, 1), fog = Color(0.06, 0.04, 0.13)},
]
const WHISPERS := [
	"You again. Your grip is better.", "Nobody built this tower. It grew.", "The ones below still talk about you.",
	"Every rung was a sword once.", "It is not a prison. The door was always up.", "You have been here before. You turned left.",
	"The top is a rumor the tower started.", "Rest is for floors with a number.", "It changes because you are watching.",
	"Somebody carved a name here. It is yours.",
]

const ARTS := {  # permanent skills: bonus for each level
	blade = {name = "Blade", how = "cut enemies", mods = {damage = 0.04}},
	guard = {name = "Guard", how = "parry and block", mods = {armor = 2, parry = 0.02}},
	footwork = {name = "Footwork", how = "dodge through attacks", mods = {move = 0.012, crit = 0.004}},
	sorcery = {name = "Sorcery", how = "hit with powers", mods = {spell = 0.04, mana = 2}},
	calling = {name = "Calling", how = "let summons fight", mods = {summon = 0.05}},
}
const TECHNIQUES := [  # art, level, name, text, key
	["blade", 3, "Whirl", "The third cut hits all around you", "whirl"],
	["guard", 3, "Riposte", "After a parry, the next cut deals double", "riposte"],
	["footwork", 3, "Third Step", "Jump a third time in the air", "triple_jump"],
	["blade", 5, "Meteor Fall", "Plunging strikes hit twice as wide and harder", "big_plunge"],
	["guard", 6, "Mirror Guard", "Parried bolts split into three on the way back", "split_return"],
	["footwork", 6, "Flicker", "One more dash charge", "more_dash"],
	["sorcery", 5, "Overflow", "Killing with a power refunds its cooldown", "overflow"],
	["calling", 4, "Alpha", "Wolves come in pairs", "wolf_pair"],
	["blade", 8, "Sword Light", "Charged cuts release a blade wave", "sword_light"],
]
const HUB := {  # bought with Echoes, for each level
	vitality = {name = "Vitality", text = "+10 health", mods = {health = 10}, cost = 15},
	edge = {name = "Edge", text = "+5% damage", mods = {damage = 0.05}, cost = 20},
	fortune = {name = "Fortune", text = "+8% luck, +8% gold", mods = {luck = 0.08, gold = 0.08}, cost = 18},
	focus = {name = "Focus", text = "+8% mana recovery, +5% power damage", mods = {mana_regen = 0.08, spell = 0.05}, cost = 18},
	satchel = {name = "Satchel", text = "+1 healing flask", mods = {flasks = 1}, cost = 60},
}

static func roll_rarity(luck: float, lowest := 0) -> int:
	var total := 0.0
	var weights := []
	for i in RARITIES.size():
		var w: float = RARITIES[i].weight * pow(1.0 + maxf(luck, 0.0), i) if i >= lowest else 0.0
		weights.append(w)
		total += w
	var pick := randf() * total
	for i in weights.size():
		pick -= weights[i]
		if pick < 0.0 and weights[i] > 0.0:
			return i
	return RARITIES.size() - 1

static func item_growth(level: int) -> float:
	return pow(1.12, level - 1)

static func make_item(level: int, luck: float, slot := "", lowest := 0, type := "", fixed_rarity := -1) -> Dictionary:
	if slot == "":
		slot = ["weapon", "weapon", "helm", "chest", "boots", "ring"].pick_random()
	var rarity := fixed_rarity if fixed_rarity >= 0 else roll_rarity(luck, lowest)
	var tier: Dictionary = RARITIES[rarity]
	var item := {slot = slot, rarity = rarity, level = level, plus = 0, mods = {}, unique = ""}
	var base := ""
	if slot == "weapon":
		item.type = type if type != "" else WEAPONS.keys().pick_random()
		item.damage = WEAPONS[item.type].damage * item_growth(level) * tier.power
		base = WEAPONS[item.type].name
	else:
		base = ARMOR[slot].names[mini(2, int(rarity / 2.0))]
		if ARMOR[slot].armor > 0:
			item.mods.armor = roundf(ARMOR[slot].armor * (1.0 + 0.12 * (level - 1)) * tier.power)
	var pool := AFFIXES.duplicate()
	pool.shuffle()
	var count: int = tier.affixes + (1 if slot == "ring" else 0)
	var word := ""
	for i in count:
		var a: Array = pool[i]
		var amount: float = randf_range(a[1], a[2]) * tier.power * (1.0 + 0.03 * (level - 1))
		item.mods[a[0]] = item.mods.get(a[0], 0.0) + (roundf(amount) if a[2] > 1 else snappedf(amount, 0.01))
		word = a[3] + " "
	if rarity == 4:
		var u: Array = UNIQUES.pick_random()
		item.mods[u[0]] = 1
		item.unique = u[2]
		word = u[1] + " "
	item.name = word + base
	return item

static func roll_boons(luck: float, count := 3) -> Array:
	var pool := BOONS.duplicate()
	pool.shuffle()
	var out := []
	for i in count:
		var rarity := roll_rarity(luck + 0.3)
		var mods := {}
		for k in pool[i][1]:
			mods[k] = snappedf(pool[i][1][k] * BOON_POWER[rarity], 1.0 if not STATS[k][1] else 0.005)
		out.append({name = pool[i][0], rarity = rarity, mods = mods})
	return out

static func describe(mods: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	for k in mods:
		if STATS.has(k) and absf(mods[k]) > 0.001:
			var v: float = mods[k]
			var sign_text := "+" if v >= 0 else ""
			out.append("%s%s %s" % [sign_text, (String.num(v * 100, 1 if absf(v) < 0.0095 else 0) + "%") if STATS[k][1] else ("%.0f" % v), STATS[k][0]])
	return out

static func item_icon(item: Dictionary) -> String:
	return item.type if item.slot == "weapon" else item.slot

static func item_worth(item) -> float:
	## A rough score, only used for the "better" arrow and by the test bot.
	if item == null: return 0.0
	var extra := 0.0
	for k in item.mods:
		if k == "armor": extra += item.mods[k] * 0.01
		elif not STATS.has(k): extra += 0.4
		elif STATS[k][1]: extra += item.mods[k]
		else: extra += item.mods[k] * 0.006
	if item.slot == "weapon":
		return item.damage * (1.0 + 0.08 * item.plus) / WEAPONS[item.type].time * (1.0 + extra)
	return extra

static func scrap_value(item: Dictionary) -> int:
	return int((4 + 2 * item.level) * [1, 1.6, 2.8, 5, 9][item.rarity])

static func reaction_key(a: String, b: String) -> String:
	return a + "+" + b if a < b else b + "+" + a
