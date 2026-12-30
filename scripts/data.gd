extends RefCounted
## Every item, relic, power, rune and floor change. No game logic beyond rolling.
## "mods" are added together from all sources; player.gd reads the totals.

const STATS := {  # key: [label, shown as percent]
	damage = ["Damage", true], crit = ["Critical chance", true], crit_damage = ["Critical damage", true],
	speed = ["Attack speed", true], health = ["Health", false], health_pct = ["Health", true],
	armor = ["Armor", false], move = ["Move speed", true], leech = ["Life steal", true],
	mana = ["Mana", false], mana_regen = ["Mana recovery", true], spell = ["Power damage", true],
	summon = ["Summon damage", true], parry = ["Parry timing", true], luck = ["Luck", true],
	gold = ["Gold", true], cooldown = ["Cooldown reduction", true], area = ["Area size", true],
	regen = ["Health a second", false],
	thorns = ["Damage returned when hit", true], slayer = ["Damage to fierce foes and bosses", true],
	opener = ["Damage to unhurt enemies", true], flask = ["Flask healing", true], stagger = ["Stagger", true],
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

# What everyone starts a climb with. The first room offers three other weapons.
const START := {weapon = "longsword", power = "blade_wave", mods = {damage = 0.15, crit = 0.08, parry = 0.25}}
const RUN_VERSION := 1   # raise this when a saved climb from an older version would no longer load

const WEAPONS := {  # arc: half the swing's width in degrees. chain: the order of its cuts
	longsword = {name = "Longsword", damage = 15.0, time = 0.46, reach = 3.1, arc = 60.0, size = 1.0, chain = ["right", "left", "down"], text = "Balanced", mods = {}},
	katana = {name = "Katana", damage = 12.0, time = 0.37, reach = 3.1, arc = 62.0, size = 1.02, chain = ["right", "left", "thrust"], text = "+10% critical chance", mods = {crit = 0.1}},
	rapier = {name = "Rapier", damage = 10.0, time = 0.29, reach = 3.4, arc = 38.0, size = 0.95, chain = ["stab", "stab", "thrust"], text = "All thrusts, long and quick", mods = {crit_damage = 0.4}},
	greatsword = {name = "Greatsword", damage = 27.0, time = 0.72, reach = 3.9, arc = 75.0, size = 1.35, chain = ["right", "down"], text = "Slow and enormous", mods = {}},
	daggers = {name = "Daggers", damage = 7.0, time = 0.2, reach = 2.6, arc = 60.0, size = 0.6, chain = ["left", "right", "left", "spin"], twin = true, text = "Very fast. Chance effects love them", mods = {move = 0.08}},
	spear = {name = "Spear", damage = 14.0, time = 0.42, reach = 4.5, arc = 26.0, size = 1.7, chain = ["stab", "stab", "spin"], text = "Longest reach", mods = {}},
	axe = {name = "Battle Axe", damage = 22.0, time = 0.6, reach = 3.2, arc = 58.0, size = 1.05, chain = ["down", "right", "down"], text = "Breaks shields, bites deep", mods = {crit_damage = 0.3}},
	hammer = {name = "War Hammer", damage = 29.0, time = 0.8, reach = 3.3, arc = 62.0, size = 1.1, chain = ["down", "spin"], text = "Every blow is heavy", mods = {heavy = 1}},
	scythe = {name = "Scythe", damage = 18.0, time = 0.58, reach = 3.9, arc = 98.0, size = 1.5, chain = ["right", "left", "spin"], text = "Huge sweeps that drink blood", mods = {leech = 0.02}},
	runeblade = {name = "Runeblade", damage = 11.0, time = 0.44, reach = 3.0, arc = 60.0, size = 1.05, chain = ["right", "left", "down"], text = "Every last cut throws a blade wave", mods = {rune_wave = 1}},
	glaive = {name = "Glaive", damage = 17.0, time = 0.52, reach = 4.2, arc = 80.0, size = 1.6, chain = ["right", "left", "spin", "thrust"], text = "Sweeps wide from far away", mods = {area = 0.1}},
	claws = {name = "Claws", damage = 8.5, time = 0.24, reach = 2.4, arc = 70.0, size = 0.55, chain = ["right", "left", "right", "left", "down"], twin = true, text = "Opens wounds: cuts on unhurt enemies bite", mods = {opener = 0.5}},
	nodachi = {name = "Nodachi", damage = 21.0, time = 0.64, reach = 4.3, arc = 70.0, size = 1.45, chain = ["thrust", "right", "left"], text = "A sword as long as you are tall", mods = {crit = 0.06}},
	cleaver = {name = "Cleaver", damage = 20.0, time = 0.5, reach = 2.8, arc = 64.0, size = 0.95, chain = ["down", "down", "right"], text = "Made for large animals", mods = {slayer = 0.2}},
}

const SLOTS := ["weapon", "offhand", "helm", "chest", "gloves", "boots", "cape", "amulet", "ring", "ring2"]
const SLOT_NAMES := {weapon = "Weapon", offhand = "Off hand", helm = "Head", chest = "Body", gloves = "Hands", boots = "Feet", cape = "Back", amulet = "Neck", ring = "Ring", ring2 = "Ring"}
const STYLED := ["helm", "chest", "gloves", "boots", "cape"]  # these belong to sets and change your look

const SETS := {  # two pieces, then four pieces
	ember = {name = "Phoenix Court", main = Color(0.92, 0.2, 0.14), accent = Color(1.0, 0.75, 0.2), two = {spell = 0.25}, four = {r_foxfire = 8}, words = ["Your cuts nearly always burn"]},
	frost = {name = "Snow Maiden", main = Color(0.75, 0.92, 1.0), accent = Color(0.2, 0.5, 0.95), two = {armor = 18}, four = {r_icicle = 8}, words = ["Your cuts nearly always chill"]},
	storm = {name = "Thunder Oni", main = Color(0.32, 0.2, 0.72), accent = Color(1.0, 0.92, 0.25), two = {speed = 0.12}, four = {r_chain = 2}, words = ["Cuts release chain lightning"]},
	venom = {name = "Swamp Witch", main = Color(0.24, 0.5, 0.2), accent = Color(0.8, 0.35, 0.9), two = {area = 0.2}, four = {r_toad = 8}, words = ["Your cuts nearly always poison"]},
	shadow = {name = "Night Crow", main = Color(0.13, 0.12, 0.2), accent = Color(0.9, 0.15, 0.35), two = {crit = 0.1}, four = {r_kunai = 2, more_dash = 1}, words = ["Another dash, and dashes throw kunai"]},
	holy = {name = "Holy Knight", main = Color(0.96, 0.95, 0.9), accent = Color(0.95, 0.7, 0.2), two = {health = 45}, four = {r_halo = 2}, words = ["A halo blocks hits for you"]},
	beast = {name = "Beast King", main = Color(0.72, 0.42, 0.18), accent = Color(0.2, 0.75, 0.6), two = {summon = 0.35}, four = {r_wolf = 4}, words = ["Your kills call wolves"]},
	star = {name = "Star Sage", main = Color(0.16, 0.24, 0.62), accent = Color(1.0, 0.6, 0.85), two = {mana = 35, cooldown = 0.08}, four = {r_shadow = 3}, words = ["Powers often cast twice"]},
}

const ARMOR := {
	helm = {names = ["Headband", "Helm", "Crown"], armor = 5.0},
	chest = {names = ["Coat", "Armor", "Regalia"], armor = 12.0},
	gloves = {names = ["Gloves", "Bracers", "Gauntlets"], armor = 4.0},
	boots = {names = ["Sandals", "Boots", "Greaves"], armor = 5.0},
	cape = {names = ["Scarf", "Cape", "Mantle"], armor = 3.0},
	amulet = {names = ["Charm", "Amulet", "Talisman"], armor = 0.0},
	ring = {names = ["Band", "Ring", "Signet"], armor = 0.0},
}
const OFFHANDS := {
	shield = {name = "Buckler", mods = {armor = 14, parry = 0.12}}, dagger = {name = "Parrying Dagger", text = "Stabs after every cut of your weapon", mods = {speed = 0.08, crit = 0.05}},
	orb = {name = "Spirit Orb", mods = {spell = 0.15, mana = 20}}, lantern = {name = "Ghost Lantern", mods = {summon = 0.2, luck = 0.08}},
	fan = {name = "War Fan", mods = {move = 0.06, area = 0.12}}, grimoire = {name = "Grimoire", mods = {cooldown = 0.06, mana_regen = 0.25}},
	bell = {name = "Hand Bell", text = "Rings when you parry and staggers everyone near", mods = {parry = 0.1, stagger = 0.2, bell_ring = 1}},
	skull = {name = "Laughing Skull", text = "Laughs when something dies. It feeds you", mods = {crit_damage = 0.2, r_lantern = 1}},
	banner = {name = "War Banner", mods = {damage = 0.08, summon = 0.15}}, censer = {name = "Censer", mods = {regen = 1, health = 12}},
}

const AFFIXES := [  # stat, smallest, largest, word for the item's name
	["damage", 0.08, 0.16, "Savage"], ["crit", 0.04, 0.09, "Keen"], ["crit_damage", 0.15, 0.35, "Cruel"],
	["speed", 0.05, 0.12, "Swift"], ["health", 12, 28, "Hearty"], ["armor", 5, 12, "Warded"],
	["move", 0.04, 0.09, "Fleet"], ["leech", 0.01, 0.03, "Thirsting"], ["mana", 10, 25, "Deep"],
	["mana_regen", 0.12, 0.3, "Flowing"], ["spell", 0.1, 0.22, "Arcane"], ["summon", 0.12, 0.28, "Kindred"],
	["parry", 0.08, 0.2, "Patient"], ["luck", 0.08, 0.2, "Lucky"], ["cooldown", 0.04, 0.09, "Restless"],
	["area", 0.08, 0.18, "Vast"], ["regen", 1, 2, "Mending"], ["gold", 0.15, 0.3, "Gilded"],
	["thorns", 0.4, 1.0, "Bristling"], ["slayer", 0.1, 0.25, "Proud"], ["opener", 0.15, 0.4, "Sudden"], ["flask", 0.15, 0.4, "Bubbling"], ["stagger", 0.12, 0.3, "Stubborn"],
	["health_pct", 0.04, 0.09, "Stout"],
]
const CURSES := [  # what a cursed piece takes in return for being half again as strong
	["health_pct", -0.15], ["move", -0.08], ["armor", -14], ["mana_regen", -0.4], ["luck", -0.3], ["speed", -0.09], ["parry", -0.3], ["flask", -0.4], ["cooldown", -0.1], ["gold", -0.4],
]
const RELIC_AFFIXES := ["r_foxfire", "r_icicle", "r_bell", "r_toad", "r_talisman", "r_kunai", "r_gourd", "r_wolf", "r_mirror", "r_geta", "r_lantern", "r_bees", "r_snake", "r_fish", "r_metro", "r_umbrella"]

const UNIQUES := [  # legendary effects: key, item name, text
	["storm_third", "Stormcaller's", "Every third cut releases lightning"],
	["parry_nova", "Winterglass", "Parrying releases a frost nova"],
	["kill_blast", "Powderkeg", "Enemies you strike down explode"],
	["phoenix", "Phoenix", "Once per floor, survive a killing blow"],
	["echo_cut", "Twice-Forged", "Cuts strike a second time for 40%"],
	["wolf_crit", "Packleader's", "Critical cuts sometimes call a spirit wolf"],
	["all_wave", "Horizon", "Every cut throws a small blade wave"],
	["giant_blade", "Colossal", "Your weapon is far larger, and so is its reach"],
	["dash_blast", "Comet", "Dashing leaves an explosion behind"],
	["free_cast", "Bottomless", "One power in four costs nothing and recharges at once"],
	["glass_heart", "Reckless", "+60% damage, but you take 25% more"],
	["orbit_two", "Constellation", "Two blades circle you"],
	["gold_blade", "Midas", "+1% damage for every 20 gold you hold, up to 100%"],
	["air_king", "Skyborn", "Deal 50% more while you are in the air"],
	["rush", "Bloodrush", "Each kill gives 6% attack speed, up to 60%, until you are hit"],
	["skyfall", "Skyfall", "Every tenth cut calls down a meteor"],
	["rooted", "Mountain", "Deal 45% more while you stand still"],
	["gallop", "Galloping", "Deal 45% more out of a sprint or a dash"],
	["wrath", "Wrathful", "Being hit releases a burst of fire"],
	["drunk", "Drunkard's", "Drinking a flask also works as War Cry"],
	["flow", "Flowing", "Each cut that lands gives 3% damage, up to 75%, until you are hit"],
	["spender", "Spendthrift", "Cuts cost 2 gold each and deal 70% more while you can pay"],
	["graceful", "Graceful", "Dashing through an attack heals 6%, wounds too"],
	["answer", "Answering", "Parries make all powers ready"],
	["rainbow", "Rainbow", "Every cut carries a random element"],
	["ponderous", "Ponderous", "+110% damage, 30% slower"],
	["hundred", "Hundredfold", "Every hundredth cut deals thirty times its damage"],
	["blood_mage", "Bloodbound", "Powers cost health instead of mana, and deal 60% more"],
	["last_stand", "Last Stand", "Deal double damage while below a third of your health"],
	["shepherd", "Shepherd's", "Every fight begins with a wolf at your side"],
]

## Relics stack without limit. Every mod is multiplied by how many you hold.
## r_ keys are counted by the game: see "Relic effects" in game.gd.
const RELICS := {
	whetstone = {name = "Whetstone Charm", rarity = 0, text = "+10% damage", mods = {damage = 0.1}},
	feather = {name = "Swift Feather", rarity = 0, text = "+7% move speed", mods = {move = 0.07}},
	clover = {name = "Four-Leaf Clover", rarity = 0, text = "+5% critical chance", mods = {crit = 0.05}},
	heartfruit = {name = "Heartfruit", rarity = 0, text = "+20 health", mods = {health = 20}},
	scale = {name = "Dragon Scale", rarity = 0, text = "+9 armor", mods = {armor = 9}},
	drum = {name = "War Drum", rarity = 0, text = "+8% attack speed", mods = {speed = 0.08}},
	ink = {name = "Star Ink", rarity = 0, text = "+12% power damage, +8 mana", mods = {spell = 0.12, mana = 8}},
	cat = {name = "Lucky Cat", rarity = 0, text = "+15% gold, +7% luck", mods = {gold = 0.15, luck = 0.07}},
	riceball = {name = "Rice Ball", rarity = 0, text = "Heal 1 health a second. Wounds do not heal", mods = {regen = 1}},
	talisman = {name = "Paper Talisman", rarity = 0, text = "+8% chance on a cut to throw a homing talisman", mods = {r_talisman = 1}},
	foxfire = {name = "Fox Fire", rarity = 0, text = "+10% chance on a cut to burn", mods = {r_foxfire = 1}},
	icicle = {name = "Snow Globe", rarity = 0, text = "+10% chance on a cut to chill", mods = {r_icicle = 1}},
	bell = {name = "Thunder Bell", rarity = 0, text = "+10% chance on a cut to shock", mods = {r_bell = 1}},
	toad = {name = "Toad Vial", rarity = 0, text = "+10% chance on a cut to poison", mods = {r_toad = 1}},
	fang = {name = "Vampire Fang", rarity = 1, text = "+2% life steal", mods = {leech = 0.02}},
	cloud = {name = "Cloud in a Jar", rarity = 1, text = "+1 jump in the air", mods = {air_jump = 1}},
	clock = {name = "Pocket Hourglass", rarity = 1, text = "-7% cooldowns", mods = {cooldown = 0.07}},
	gourd = {name = "Powder Gourd", rarity = 1, text = "Enemies you strike down explode, harder with each gourd", mods = {r_gourd = 1}},
	mask = {name = "Oni Mask", rarity = 1, text = "+30% damage while below half health", mods = {r_mask = 1}},
	mirror = {name = "Hand Mirror", rarity = 1, text = "Parries throw 3 homing shards", mods = {r_mirror = 1}},
	whistle = {name = "Wolf Whistle", rarity = 1, text = "+6% chance on a kill to call a wolf", mods = {r_wolf = 1}},
	kunai = {name = "Kunai Fan", rarity = 1, text = "Dashing throws 3 kunai ahead", mods = {r_kunai = 1}},
	geta = {name = "Comet Geta", rarity = 1, text = "Landing hits everything near you", mods = {r_geta = 1}},
	lantern = {name = "Soul Lantern", rarity = 1, text = "Kills heal 2 health", mods = {r_lantern = 1}},
	lens = {name = "Wide Lens", rarity = 1, text = "+15% area size", mods = {area = 0.15}},
	storm_jar = {name = "Storm in a Jar", rarity = 2, text = "20% chance on a cut for chain lightning, +1 target", mods = {r_chain = 1}},
	moon = {name = "Twin Moon", rarity = 2, text = "+10% chance for a cut to strike twice", mods = {r_twin = 1}},
	orbit = {name = "Orbiting Blade", rarity = 2, text = "A blade circles you, cutting enemies", mods = {r_orbit = 1}},
	dice = {name = "Fate Dice", rarity = 2, text = "Critical cuts recharge powers by 0.4 seconds", mods = {r_dice = 1}},
	belt = {name = "Ogre Belt", rarity = 2, text = "+35% damage to staggered, frozen or airborne enemies", mods = {r_belt = 1}},
	prism = {name = "Prism", rarity = 2, text = "Elemental reactions are 50% stronger", mods = {r_prism = 1}},
	flicker = {name = "Flicker Bell", rarity = 2, text = "+1 dash", mods = {more_dash = 1}},
	dragon = {name = "Dragon Pearl", rarity = 3, text = "Every 8 seconds a meteor falls on an enemy", mods = {r_dragon = 1}},
	void_heart = {name = "Void Heart", rarity = 3, text = "+8% chance on a kill to open a crushing void", mods = {r_void = 1}},
	halo = {name = "Halo", rarity = 3, text = "Blocks a hit entirely every 15 seconds, sooner with more", mods = {r_halo = 1}},
	needle = {name = "Executioner's Needle", rarity = 3, text = "Cuts slay enemies below 6% health", mods = {r_needle = 1}},
	twin_shadow = {name = "Twin Shadow", rarity = 3, text = "+20% chance for a power to cast again", mods = {r_shadow = 1}},
	phoenix = {name = "Phoenix Feather", rarity = 4, text = "Rise from death once per floor", mods = {phoenix = 1}},
	world_seed = {name = "World Tree Seed", rarity = 4, text = "+12% to nearly everything", mods = {damage = 0.12, spell = 0.12, summon = 0.12, speed = 0.08, move = 0.05, health_pct = 0.12, area = 0.12, luck = 0.12}},
	star = {name = "Fallen Star", rarity = 4, text = "+0.2% damage for every kill this climb", mods = {r_star = 1}},
	knot = {name = "Infinity Knot", rarity = 4, text = "All chance effects happen twice as often", mods = {r_fate = 1}},
	acorn = {name = "Stubborn Acorn", rarity = 0, text = "+10 health, +5 armor", mods = {health = 10, armor = 5}},
	shell = {name = "Tide Shell", rarity = 0, text = "+10 mana, +15% mana recovery", mods = {mana = 10, mana_regen = 0.15}},
	pear = {name = "Golden Pear", rarity = 0, text = "Flasks heal 30% more", mods = {flask = 0.3}},
	cactus = {name = "Angry Cactus", rarity = 0, text = "Whoever hits you takes 60% of it back", mods = {thorns = 0.6}},
	coin = {name = "Two-Headed Coin", rarity = 0, text = "+10% gold, +4% critical chance", mods = {gold = 0.1, crit = 0.04}},
	candle = {name = "Birthday Candle", rarity = 0, text = "+20% damage to unhurt enemies", mods = {opener = 0.2}},
	compass = {name = "Crooked Compass", rarity = 0, text = "+11% luck", mods = {luck = 0.11}},
	bone = {name = "Good Bone", rarity = 0, text = "+18% summon damage", mods = {summon = 0.18}},
	sock = {name = "Lead Sock", rarity = 0, text = "+18% stagger", mods = {stagger = 0.18}},
	bees = {name = "Beehive", rarity = 1, text = "3 bees fly out when you are hit", mods = {r_bees = 1}},
	snake = {name = "Sleeping Snake", rarity = 1, text = "Every 5 seconds it bites the nearest enemy", mods = {r_snake = 1}},
	raven = {name = "Nosy Raven", rarity = 1, text = "+18% damage to fierce foes and bosses", mods = {slayer = 0.18}},
	anchor = {name = "Pocket Anchor", rarity = 1, text = "Ground pounds hit 40% harder", mods = {r_anchor = 1}},
	fish = {name = "Flying Fish", rarity = 1, text = "+25% damage while in the air", mods = {r_fish = 1}},
	metronome = {name = "Metronome", rarity = 1, text = "Every fifth cut deals 80% more", mods = {r_metro = 1}},
	cup = {name = "Dice Cup", rarity = 1, text = "Won rooms pay a random purse", mods = {r_cup = 1}},
	teapot = {name = "Travel Teapot", rarity = 1, text = "Won rooms heal 5% of your health, wounds too", mods = {r_tea = 1}},
	sandals = {name = "Burning Sandals", rarity = 1, text = "Sprinting sets enemies you pass alight", mods = {r_trail = 1}},
	umbrella = {name = "Paper Umbrella", rarity = 1, text = "+7% chance to take no damage from a hit", mods = {r_umbrella = 1}},
	hour = {name = "Borrowed Hour", rarity = 2, text = "Being hit freezes everyone near, every 20 seconds", mods = {r_hour = 1}},
	lost = {name = "Candle of the Lost", rarity = 2, text = "Fights begin with a flying blade by your side", mods = {r_lost = 1}},
	purse = {name = "Fat Purse", rarity = 2, text = "+1% damage for every 40 gold you hold, up to 50%", mods = {r_purse = 1}},
	book = {name = "Overdue Book", rarity = 2, text = "Each power you cast adds 3% power damage on this floor", mods = {r_book = 1}},
	scales = {name = "Merchant's Scales", rarity = 2, text = "Everything costs 15% less", mods = {r_cheap = 1}},
	trophy = {name = "Dusty Trophy", rarity = 2, text = "Every fierce foe you slay gives 2% damage for this climb", mods = {r_trophy = 1}},
	mushroom = {name = "Doubling Mushroom", rarity = 2, text = "8% chance that a relic you take comes twice", mods = {r_double = 1}},
	key = {name = "Crooked Key", rarity = 2, text = "You may open one more chest in treasure rooms", mods = {r_key = 1}},
	comet = {name = "Comet on a String", rarity = 3, text = "Every twelfth cut calls a meteor, sooner with more", mods = {r_comet = 1}},
	thunderhead = {name = "Thunderhead", rarity = 3, text = "Lightning strikes near you while you sprint", mods = {r_thunderhead = 1}},
	second_heart = {name = "Second Heart", rarity = 3, text = "+25% health, and wounds slowly close", mods = {health_pct = 0.25, r_second = 1}},
	egg = {name = "Strange Egg", rarity = 3, text = "It is warm. Something hatches after three floors", mods = {r_egg = 1}},
	nerve = {name = "Crown of Nerve", rarity = 3, text = "+12% damage for every full point of Nerve above 1", mods = {r_nerve = 1}},
	sun = {name = "Sun in a Box", rarity = 4, text = "Every 12 kills the sun comes out and burns everyone", mods = {r_sun = 1}},
	black_sun = {name = "Black Sun", rarity = 4, text = "+80% damage and power damage, but half your health", mods = {damage = 0.8, spell = 0.8, health_pct = -0.5}},
	wheel = {name = "Wheel of Everything", rarity = 4, text = "Gives you a random common relic on every new floor", mods = {r_wheel = 1}},
	thimble = {name = "Iron Thimble", rarity = 0, text = "The first hit of every fight hurts half as much", mods = {r_thimble = 1}},
	button = {name = "Spare Button", rarity = 0, text = "+4% move speed, +4% attack speed", mods = {move = 0.04, speed = 0.04}},
	spoon = {name = "Soup Spoon", rarity = 0, text = "Life orbs heal 50% more", mods = {r_spoon = 1}},
	marble = {name = "Cat's Eye Marble", rarity = 0, text = "+14% critical damage", mods = {crit_damage = 0.14}},
	snail = {name = "Unhurried Snail", rarity = 0, text = "+14 armor, 3% slower", mods = {armor = 14, move = -0.03}},
	match = {name = "Last Match", rarity = 0, text = "Burning hurts enemies 40% more", mods = {r_match = 1}},
	map = {name = "Crumpled Map", rarity = 0, text = "3 rooms of every new floor are already on your map", mods = {r_map = 1}},
	chalk = {name = "Scorekeeper's Chalk", rarity = 0, text = "+8% score", mods = {r_chalk = 1}},
	spring = {name = "Overwound Spring", rarity = 1, text = "+30% damage with charged cuts", mods = {r_spring = 1}},
	frog = {name = "Royal Frog", rarity = 1, text = "Jumping in the air strikes everyone below you", mods = {r_frog = 1}},
	ribbon = {name = "Dancer's Ribbon", rarity = 1, text = "Dodge a hit and your next cut deals 80% more", mods = {r_ribbon = 1}},
	squid = {name = "Shy Squid", rarity = 1, text = "Parries chill everyone near you", mods = {r_squid = 1}},
	pepper = {name = "Ghost Pepper", rarity = 1, text = "+12% damage for every element on an enemy", mods = {r_pepper = 1}},
	mitt = {name = "Catcher's Mitt", rarity = 1, text = "Bolts you send back hit 60% harder", mods = {r_mitt = 1}},
	bread = {name = "Warm Bread", rarity = 1, text = "Flasks also fill your mana and stamina, and heal 10% more", mods = {r_bread = 1, flask = 0.1}},
	magnet = {name = "Greedy Magnet", rarity = 1, text = "+12% gold. Life orbs fly to you from afar", mods = {gold = 0.12, r_magnet = 1}},
	knight = {name = "Runaway Knight", rarity = 1, text = "+35% damage with dash thrusts and sprint cuts", mods = {r_knight = 1}},
	doll = {name = "Straw Double", rarity = 2, text = "No single hit takes more than 45% of your health", mods = {r_doll = 1}},
	abacus = {name = "Reaper's Abacus", rarity = 2, text = "Every tenth kill pays 12 gold", mods = {r_abacus = 1}},
	yarn = {name = "Red Yarn", rarity = 2, text = "Cuts also hurt others of the same kind for 12%", mods = {r_yarn = 1}},
	gong = {name = "Temple Gong", rarity = 2, text = "Staggering an enemy shakes everyone around it", mods = {r_gong = 1}},
	fishhook = {name = "Big Fishhook", rarity = 2, text = "Charged cuts pull enemies to you first", mods = {r_hook = 1}},
	hermit = {name = "Hermit Crab", rarity = 2, text = "Hits hurt 30% less while you stand still", mods = {r_hermit = 1}},
	decoy = {name = "Paper Double", rarity = 3, text = "Dashing leaves a double behind that enemies fall for", mods = {r_decoy = 1}},
	third_eye = {name = "Third Eye", rarity = 3, text = "Dodging a hit freezes whoever swung at you", mods = {r_eye = 1}},
	kite = {name = "Storm Kite", rarity = 3, text = "35% chance for cuts in the air to call lightning", mods = {r_kite = 1}},
	page = {name = "The Last Page", rarity = 3, text = "The first power of every fight is free and twice as strong", mods = {r_page = 1}},
	tooth = {name = "The Tower's Tooth", rarity = 4, text = "+4% damage and +4 health for every floor you have reached", mods = {r_tooth = 1}},
	third_coin = {name = "The Third Coin", rarity = 4, text = "Once a floor, half your gold buys you back from death. It takes at least 150", mods = {r_ferry = 1}},
	# Pacts: strong, and they take something. Only vaults, bets and strangers have them
	hunger = {name = "Hungry Ring", rarity = 3, pact = true, text = "+50% damage. It eats 1% of your health a second in fights", mods = {damage = 0.5, r_hunger = 1}},
	broken_crown = {name = "Broken Crown", rarity = 3, pact = true, text = "+100% luck. All enemies have 20% more health", mods = {luck = 1.0, e_hp = 0.2}},
	glass_eye = {name = "Glass Eye", rarity = 3, pact = true, text = "+25% critical chance, +50% critical damage, -30% health", mods = {crit = 0.25, crit_damage = 0.5, health_pct = -0.3}},
	lead_heart = {name = "Heart of Lead", rarity = 3, pact = true, text = "+100 health, +35 armor, one dash less, 12% slower", mods = {health = 100, armor = 35, more_dash = -1, move = -0.12}},
	wild_soul = {name = "Wild Soul", rarity = 3, pact = true, text = "Cuts and powers take random elements. +50% power damage, -30 mana", mods = {rainbow = 1, r_wild = 1, spell = 0.5, mana = -30}},
	debt = {name = "Signed Paper", rarity = 3, pact = true, text = "+40% damage, +60% gold. Every hit you take costs a tenth of your gold", mods = {damage = 0.4, gold = 0.6, w_tax = 1}},
	shackle = {name = "Old Shackle", rarity = 3, pact = true, text = "+45% damage. You can no longer sprint", mods = {damage = 0.45, no_sprint = 1}},
	moth_lamp = {name = "Moth Lamp", rarity = 3, pact = true, text = "+35% attack speed. 30% more enemies come to every fight", mods = {speed = 0.35, e_count = 0.3}},
	# Made at a forge from two others
	silk_road = {name = "Silk Road", rarity = 4, fused = ["yarn", "ribbon"], text = "Cuts also hurt everyone near for 20%. The cut after a dodge deals 160% more", mods = {r_silk = 1, r_ribbon = 2}},
	royal_fork = {name = "Royal Fork", rarity = 4, fused = ["knight", "spring"], text = "+110% damage with charged cuts, dash thrusts and sprint cuts", mods = {r_fork = 1}},
	deep_sea = {name = "What Lives Below", rarity = 4, fused = ["squid", "fishhook"], text = "Charged cuts pull from twice as far. Parries freeze everyone near", mods = {r_hook = 2, r_abyss = 1}},
	thunder_kite = {name = "Thunder Kite", rarity = 4, fused = ["kite", "bell"], text = "Every cut in the air calls lightning, and lightning shocks", mods = {r_kite = 3, r_bell = 2}},
	twilight = {name = "Twilight Ember", rarity = 4, fused = ["foxfire", "icicle"], text = "Every cut burns or chills in turn", mods = {r_twilight = 1}},
	festival = {name = "Festival Bomb", rarity = 4, fused = ["gourd", "bell"], text = "Enemies you strike down launch 3 homing fireworks", mods = {r_firework = 1, r_gourd = 1}},
	nine_tails = {name = "Nine Tails", rarity = 4, fused = ["kunai", "feather"], text = "Dashing throws 9 homing foxfires. +1 dash", mods = {r_tails = 1, more_dash = 1}},
	moon_pack = {name = "Moonlit Pack", rarity = 4, fused = ["whistle", "fang"], text = "+70% summon damage, 4% life steal, wolves come often", mods = {summon = 0.7, leech = 0.04, r_wolf = 3}},
	sword_halo = {name = "Halo of Swords", rarity = 4, fused = ["orbit", "whetstone"], text = "Four blades circle you. +20% damage", mods = {r_orbit = 4, damage = 0.2}},
	heaven_mirror = {name = "Heaven's Mirror", rarity = 4, fused = ["mirror", "halo"], text = "Blocks hits far more often, parries throw 12 shards", mods = {r_halo = 3, r_mirror = 4}},
	endless = {name = "Endless Grimoire", rarity = 4, fused = ["clock", "ink"], text = "-20% cooldowns, +50% power damage, powers repeat", mods = {cooldown = 0.2, spell = 0.5, r_shadow = 1}},
	feast = {name = "Feast of Kings", rarity = 4, fused = ["heartfruit", "riceball"], text = "+100 health, heal 4 a second", mods = {health = 100, regen = 4}},
	jackpot = {name = "Jackpot", rarity = 4, fused = ["dice", "cat"], text = "+50% luck and gold, criticals recharge powers", mods = {luck = 0.5, gold = 0.5, r_dice = 2, crit = 0.1}},
	thunder_scroll = {name = "Thunder Scroll", rarity = 4, fused = ["talisman", "storm_jar"], text = "Talismans fly often and strike with lightning", mods = {r_talisman = 6, r_scroll = 1, r_chain = 1}},
}

const RUNES := {  # socketed into powers, two each
	twin = {name = "Twin Rune", text = "Casts twice at once, 65% strength each", color = Color(0.9, 0.5, 1)},
	echo = {name = "Echo Rune", text = "Casts again a second later at half strength", color = Color(0.5, 0.8, 1)},
	giant = {name = "Giant Rune", text = "Half again as large, 20% stronger", color = Color(1, 0.7, 0.3)},
	swift = {name = "Swift Rune", text = "35% shorter cooldown", color = Color(0.6, 1, 0.8)},
	thirst = {name = "Thirst Rune", text = "Heals 4% of your health on every cast", color = Color(1, 0.35, 0.45)},
	frugal = {name = "Frugal Rune", text = "Costs 60% less mana", color = Color(0.4, 0.6, 1)},
	fire = {name = "Ember Rune", text = "Turns the power to Fire, 15% stronger", element = "fire", color = Color(1, 0.42, 0.12)},
	frost = {name = "Rime Rune", text = "Turns the power to Frost, 15% stronger", element = "frost", color = Color(0.45, 0.8, 1)},
	storm = {name = "Volt Rune", text = "Turns the power to Storm, 15% stronger", element = "storm", color = Color(0.72, 0.6, 1)},
	venom = {name = "Toxin Rune", text = "Turns the power to Venom, 15% stronger", element = "venom", color = Color(0.5, 0.95, 0.3)},
	wild = {name = "Wild Rune", text = "A new random element with every cast, 30% stronger", color = Color(1, 0.6, 0.9)},
	heavy_rune = {name = "Heavy Rune", text = "Twice as strong, twice the cooldown", color = Color(0.75, 0.7, 0.65)},
	blood_rune = {name = "Blood Rune", text = "Costs a little health instead of mana, 25% stronger", color = Color(0.85, 0.1, 0.2)},
	lucky_rune = {name = "Lucky Rune", text = "One cast in four is ready again at once", color = Color(0.4, 0.9, 0.4)},
	wave_rune = {name = "Crescent Rune", text = "Every cast also throws a blade wave", color = Color(0.7, 0.95, 1)},
}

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
	ice_lance = {name = "Ice Lance", text = "A spear that pierces everything", element = "frost", cost = 18, cooldown = 1.4, color = Color(0.6, 0.9, 1)},
	venom_cloud = {name = "Venom Cloud", text = "A lingering poison mist where you look", element = "venom", cost = 30, cooldown = 6.0, color = Color(0.5, 0.95, 0.3)},
	thunder_drop = {name = "Thunder Drop", text = "Lightning strikes where you look", element = "storm", cost = 26, cooldown = 3.0, color = Color(1, 0.95, 0.4)},
	sword_rain = {name = "Rain of Swords", text = "Blades fall on an area for three seconds", cost = 45, cooldown = 9.0, color = Color(0.85, 0.9, 1)},
	void_orb = {name = "Void Orb", text = "A black star that pulls enemies in", cost = 48, cooldown = 11.0, color = Color(0.55, 0.2, 0.9)},
	gale = {name = "Gale Palm", text = "Throws everyone ahead of you into the air", cost = 24, cooldown = 5.0, color = Color(0.6, 1, 0.85)},
	petal_storm = {name = "Petal Storm", text = "Razor petals spin around you for six seconds", cost = 40, cooldown = 12.0, color = Color(1, 0.55, 0.75)},
	time_stop = {name = "Time Stop", text = "Freezes everyone for three seconds", cost = 60, cooldown = 22.0, color = Color(0.85, 0.8, 1)},
	light_beam = {name = "Beam of Judgement", text = "A ray of light through everything", cost = 38, cooldown = 6.0, color = Color(1, 0.95, 0.6)},
	dragon_breath = {name = "Dragon Breath", text = "A wide cone of flame", element = "fire", cost = 32, cooldown = 4.5, color = Color(1, 0.5, 0.15)},
	war_cry = {name = "War Cry", text = "+40% damage and speed for eight seconds", cost = 35, cooldown = 18.0, color = Color(1, 0.35, 0.3)},
	thousand_cuts = {name = "Thousand Cuts", text = "Slash everyone near you eight times", cost = 45, cooldown = 10.0, color = Color(0.95, 0.4, 0.7)},
	star_fall = {name = "Starfall", text = "Twelve small stars crash down around your aim", cost = 50, cooldown = 10.0, color = Color(1, 0.8, 0.95)},
	earth_spikes = {name = "Earth Spikes", text = "A line of stone erupts, launching enemies", cost = 30, cooldown = 5.0, color = Color(0.8, 0.6, 0.35)},
	stone_golem = {name = "Stone Golem", text = "Summon: draws enemies to itself, 25 seconds", cost = 55, cooldown = 24.0, color = Color(0.7, 0.65, 0.55)},
	comet_rush = {name = "Comet Rush", text = "Hurl yourself ahead and land like a meteor", element = "fire", cost = 34, cooldown = 6.0, color = Color(1, 0.55, 0.2)},
	soul_harvest = {name = "Soul Harvest", text = "Reaps everyone near. Heals 3% for each one hit", cost = 40, cooldown = 9.0, color = Color(0.7, 0.3, 0.6)},
	hailstorm = {name = "Hailstorm", text = "Ten shards of ice seek out enemies", element = "frost", cost = 40, cooldown = 7.0, color = Color(0.65, 0.9, 1)},
	thorn_ring = {name = "Ring of Thorns", text = "Thorns burst out all around you, throwing enemies up", element = "venom", cost = 32, cooldown = 6.0, color = Color(0.45, 0.8, 0.3)},
	collapse = {name = "Collapse", text = "Pulls everyone to you, then lets go", cost = 42, cooldown = 9.0, color = Color(0.45, 0.25, 0.8)},
	blood_rite = {name = "Blood Rite", text = "Costs a sixth of your health. War Cry for twice as long", cost = 0, cooldown = 20.0, color = Color(0.9, 0.1, 0.2)},
	storm_cage = {name = "Storm Cage", text = "Lightning strikes random enemies for four seconds", element = "storm", cost = 44, cooldown = 10.0, color = Color(0.75, 0.7, 1)},
	sky_hammer = {name = "Sky Hammer", text = "A single enormous blow from above. Breaks shields", cost = 46, cooldown = 8.0, color = Color(1, 0.85, 0.4)},
}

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
	haste = {name = "Quick March", text = "Everyone runs a third faster", mods = {move = 0.3, e_run = 0.3}},
	harvest = {name = "Harvest", text = "The slain often drop healing. They are tougher", mods = {w_orbs = 0.2, e_hp = 0.2}},
	ironskin = {name = "Iron Skin", text = "+40 armor, but you are slower", mods = {armor = 40, move = -0.12}},
	echoing = {name = "Echoing Halls", text = "Every power casts twice. Mana returns slowly", mods = {r_shadow = 5, mana_regen = -0.6}},
	wildhunt = {name = "Wild Hunt", text = "Summons hit twice as hard. More enemies", mods = {summon = 1.0, e_count = 0.25, w_raise = 0.12}},
	wispseason = {name = "Wisp Season", text = "Burning wisps join every fight", mods = {w_wisps = 1}},
	hail = {name = "Falling Stars", text = "Stars fall on everyone during fights", mods = {w_hail = 1}},
	proud = {name = "Proud Ones", text = "Many fierce foes, and they carry good things", mods = {e_fierce = 0.3, luck = 0.5}},
	elements = {name = "Bitter Elements", text = "Every enemy carries an element. So does your blade", mods = {w_elements = 1, rainbow = 1}},
	bounty = {name = "Bounty", text = "Kills pay three times the gold. They hit harder", mods = {w_bounty = 2, e_damage = 0.15}},
	# Perils: only bad. Dangerous ladders have them
	dry = {name = "Dry Throat", grim = true, text = "Your flasks do nothing", mods = {w_dry = 1}},
	thin = {name = "Thin Blood", grim = true, text = "All healing is halved", mods = {w_thin = 1}},
	hunted = {name = "Hunted", grim = true, text = "Something strong is looking for you", mods = {w_hunted = 1}},
	brutal = {name = "Cruelty", grim = true, text = "Enemies hit 35% harder", mods = {e_damage = 0.35}},
	hulking = {name = "Stone Flesh", grim = true, text = "Enemies have 45% more health", mods = {e_hp = 0.45}},
	nomap = {name = "Blindfold", grim = true, text = "No map, and doors do not say what is behind them", mods = {w_nomap = 1}},
	taxed = {name = "Loose Pockets", grim = true, text = "Every hit you take costs a tenth of your gold", mods = {w_tax = 1}},
	heavy = {name = "Heavy Air", grim = true, text = "No second jump and one dash less", mods = {air_jump = -1, more_dash = -1}},
	crowd = {name = "No Room to Breathe", grim = true, text = "Half again as many enemies", mods = {e_count = 0.5}},
	dull = {name = "Dull Edge", grim = true, text = "Your cuts deal 20% less", mods = {damage = -0.2}},
}

const ENEMIES := {
	husk = {name = "Husk", hp = 55.0, damage = 15.0, speed = 4.6, poise = 3.0, radius = 0.45, height = 1.8, gold = 4,
		attacks = ["swipe"], windup = 0.62, rest = 0.9, color = Color(0.55, 0.5, 0.75), from = 1, weight = 10},
	skitter = {name = "Skitter", hp = 28.0, damage = 11.0, speed = 7.4, poise = 1.0, radius = 0.4, height = 1.0, gold = 3,
		attacks = ["lunge"], windup = 0.5, rest = 1.1, color = Color(0.95, 0.35, 0.4), from = 1, weight = 6},
	hexer = {name = "Hexer", hp = 38.0, damage = 14.0, speed = 4.0, poise = 2.0, radius = 0.4, height = 1.9, gold = 6,
		attacks = ["bolt"], windup = 0.75, rest = 1.6, color = Color(0.45, 0.35, 0.9), from = 1, weight = 5},
	wisp = {name = "Wisp", hp = 16.0, damage = 20.0, speed = 6.2, poise = 99.0, radius = 0.4, height = 1.4, gold = 4,
		attacks = ["burst"], windup = 0.8, rest = 1.0, color = Color(1.0, 0.6, 0.2), from = 2, weight = 4},
	brute = {name = "Brute", hp = 160.0, damage = 26.0, speed = 3.6, poise = 9.0, radius = 0.75, height = 2.6, gold = 12,
		attacks = ["swipe", "slam"], windup = 0.85, rest = 1.2, color = Color(0.9, 0.35, 0.2), from = 3, weight = 3},
	bulwark = {name = "Bulwark", hp = 80.0, damage = 17.0, speed = 3.6, poise = 5.0, radius = 0.55, height = 2.0, gold = 9,
		attacks = ["swipe"], windup = 0.7, rest = 1.0, color = Color(0.25, 0.55, 0.8), from = 2, weight = 4, shield = true},
	oracle = {name = "Oracle", hp = 55.0, damage = 22.0, speed = 3.4, poise = 3.0, radius = 0.45, height = 2.2, gold = 12,
		attacks = ["doom", "bolt", "bolt"], windup = 0.9, rest = 1.5, color = Color(0.85, 0.15, 0.45), from = 4, weight = 3},
	mimic = {name = "Mimic", hp = 130.0, damage = 20.0, speed = 7.0, poise = 6.0, radius = 0.6, height = 1.2, gold = 40,
		attacks = ["lunge", "swipe"], windup = 0.45, rest = 0.7, color = Color(0.85, 0.5, 0.2), from = 1, weight = 0},
	crane = {name = "Unread Letter", hp = 26.0, damage = 12.0, speed = 6.4, poise = 1.5, radius = 0.45, height = 1.6, gold = 4,
		attacks = ["dive"], windup = 0.7, rest = 1.2, color = Color(0.94, 0.92, 0.98), from = 1, weight = 5, hint = "It climbs before it dives. Parry the dive"},
	scarecrow = {name = "Scarecrow", hp = 48.0, damage = 15.0, speed = 4.3, poise = 3.0, radius = 0.45, height = 2.0, gold = 6,
		attacks = ["swipe"], windup = 0.7, rest = 0.9, color = Color(0.36, 0.5, 0.42), from = 2, weight = 5, rises = true, hint = "It gets up once, unless a heavy hit or fire ends it"},
	toad = {name = "Shrine Toad", hp = 95.0, damage = 20.0, speed = 3.0, poise = 6.0, radius = 0.65, height = 1.4, gold = 9,
		attacks = ["pounce", "pounce", "swipe"], windup = 0.7, rest = 1.3, color = Color(0.35, 0.62, 0.42), from = 2, weight = 4, hint = "It lands on the red circle. Do not be there"},
	jar = {name = "Overfull Jar", hp = 70.0, damage = 15.0, speed = 4.0, poise = 4.0, radius = 0.5, height = 1.6, gold = 5,
		attacks = ["swipe", "slam"], windup = 0.75, rest = 1.0, color = Color(0.78, 0.46, 0.3), from = 2, weight = 4, hint = "Something small is inside. Two of them"},
	jarling = {name = "Jarling", hp = 18.0, damage = 8.0, speed = 6.8, poise = 1.0, radius = 0.3, height = 0.8, gold = 1,
		attacks = ["lunge"], windup = 0.55, rest = 1.2, color = Color(0.86, 0.56, 0.36), from = 1, weight = 0},
	heron = {name = "Patient Heron", hp = 42.0, damage = 21.0, speed = 4.4, poise = 2.0, radius = 0.4, height = 2.0, gold = 8,
		attacks = ["snipe"], windup = 1.0, rest = 1.7, color = Color(0.72, 0.78, 0.86), from = 3, weight = 3, hint = "Its line follows you, then stops. Step aside, or parry the bolt"},
	dancer = {name = "Fan Dancer", hp = 62.0, damage = 14.0, speed = 5.6, poise = 4.0, radius = 0.4, height = 1.9, gold = 9,
		attacks = ["flurry"], windup = 0.6, rest = 1.1, color = Color(0.86, 0.3, 0.44), from = 3, weight = 4, hint = "Always two cuts. Only the second parry breaks the dance"},
	crab = {name = "Anvil Crab", hp = 95.0, damage = 19.0, speed = 3.9, poise = 8.0, radius = 0.75, height = 1.3, gold = 11,
		attacks = ["swipe", "charge", "slam"], windup = 0.75, rest = 1.1, color = Color(0.82, 0.38, 0.26), from = 3, weight = 3, shield = true, hint = "Break its shield with a heavy hit, or get around it"},
	digger = {name = "Undermole", hp = 78.0, damage = 21.0, speed = 4.4, poise = 5.0, radius = 0.5, height = 1.5, gold = 10,
		attacks = ["burrow", "swipe"], windup = 0.65, rest = 1.4, color = Color(0.45, 0.36, 0.5), from = 4, weight = 3, hint = "It comes up where the red circle stops"},
	watchstone = {name = "Watchstone", hp = 120.0, damage = 18.0, speed = 0.0, poise = 14.0, radius = 0.6, height = 2.3, gold = 12,
		attacks = ["volley", "beam"], windup = 1.0, rest = 1.6, color = Color(0.5, 0.52, 0.72), from = 4, weight = 2, fixed = true, hint = "It cannot walk. Get close"},
	chanter = {name = "Chanter", hp = 60.0, damage = 13.0, speed = 3.8, poise = 3.0, radius = 0.45, height = 2.0, gold = 14,
		attacks = ["ward", "bolt"], windup = 0.9, rest = 1.6, color = Color(0.86, 0.72, 0.36), from = 5, weight = 2, hint = "Its golden wards protect the others. End the prayer first"},
	keeper = {name = "The Rung Keeper", hp = 1500.0, damage = 22.0, speed = 4.6, poise = 24.0, radius = 1.1, height = 3.8, gold = 80,
		attacks = ["swipe", "slam", "ring", "swipe"], windup = 0.8, rest = 0.8, color = Color(0.35, 0.45, 0.95), boss = true},
	bellringer = {name = "The Bellringer", hp = 1400.0, damage = 20.0, speed = 4.2, poise = 22.0, radius = 1.0, height = 3.6, gold = 90,
		attacks = ["volley", "ring", "swipe", "volley"], windup = 0.8, rest = 0.8, color = Color(0.95, 0.7, 0.2), boss = true},
	mother = {name = "Mother of Blades", hp = 1400.0, damage = 21.0, speed = 5.8, poise = 22.0, radius = 0.95, height = 3.3, gold = 100,
		attacks = ["lunge", "swipe", "call", "lunge", "volley"], windup = 0.7, rest = 0.65, color = Color(0.95, 0.25, 0.55), boss = true},
	weaver = {name = "The Lamp Eater", hp = 1350.0, damage = 21.0, speed = 4.4, poise = 21.0, radius = 1.0, height = 3.5, gold = 100,
		attacks = ["beam", "rain", "swipe", "volley", "ring"], windup = 0.85, rest = 0.8, color = Color(0.5, 0.2, 0.75), boss = true},
	usurper = {name = "The Last Climber", hp = 1250.0, damage = 21.0, speed = 6.4, poise = 20.0, radius = 0.6, height = 2.3, gold = 110,
		attacks = ["blink", "swipe", "lunge", "rain", "blink"], windup = 0.55, rest = 0.6, color = Color(0.85, 0.85, 0.95), boss = true},
	stair = {name = "The Crooked Stair", hp = 1400.0, damage = 21.0, speed = 4.8, poise = 23.0, radius = 1.1, height = 3.8, gold = 105,
		attacks = ["swipe", "burrow", "volley", "pounce", "ring"], windup = 0.8, rest = 0.8, color = Color(0.6, 0.42, 0.62), boss = true},
	# Mini bosses: one waits in some rooms, and some look for you
	butcher = {name = "The Butcher", hp = 480.0, damage = 23.0, speed = 4.6, poise = 14.0, radius = 0.85, height = 2.9, gold = 45,
		attacks = ["charge", "slam", "swipe"], windup = 0.7, rest = 0.9, color = Color(0.75, 0.25, 0.25), mini = true},
	duelist = {name = "The Polite Duelist", hp = 360.0, damage = 20.0, speed = 6.6, poise = 9.0, radius = 0.45, height = 2.1, gold = 45,
		attacks = ["blink", "swipe", "swipe", "lunge"], windup = 0.45, rest = 0.7, color = Color(0.2, 0.55, 0.6), mini = true},
	stargazer = {name = "The Stargazer", hp = 340.0, damage = 21.0, speed = 3.8, poise = 8.0, radius = 0.5, height = 2.5, gold = 45,
		attacks = ["rain", "volley", "beam"], windup = 0.8, rest = 1.1, color = Color(0.25, 0.3, 0.8), mini = true},
	gaoler = {name = "The Gaoler", hp = 420.0, damage = 21.0, speed = 3.9, poise = 12.0, radius = 0.75, height = 2.7, gold = 45,
		attacks = ["ring", "swipe", "slam"], windup = 0.75, rest = 1.0, color = Color(0.35, 0.4, 0.45), mini = true, shield = true},
	pyre = {name = "The Walking Pyre", hp = 440.0, damage = 22.0, speed = 4.0, poise = 11.0, radius = 0.7, height = 2.7, gold = 45,
		attacks = ["swipe", "rain", "ring"], windup = 0.75, rest = 0.9, color = Color(1, 0.4, 0.1), mini = true, element = "fire"},
	brood = {name = "The Brood Queen", hp = 400.0, damage = 19.0, speed = 6.4, poise = 11.0, radius = 0.85, height = 1.9, gold = 45,
		attacks = ["call", "lunge", "charge", "volley"], windup = 0.6, rest = 0.9, color = Color(0.6, 0.85, 0.2), mini = true},
	lancer = {name = "The Snail Knight", hp = 450.0, damage = 22.0, speed = 3.4, poise = 13.0, radius = 0.8, height = 2.4, gold = 45,
		attacks = ["charge", "charge", "ring", "swipe"], windup = 0.75, rest = 1.1, color = Color(0.4, 0.55, 0.85), mini = true, shell = true, hint = "The shell on its back turns blades. Meet it from the front"},
	tailor = {name = "The Tailor", hp = 370.0, damage = 19.0, speed = 5.2, poise = 10.0, radius = 0.5, height = 2.6, gold = 45,
		attacks = ["yank", "volley", "flurry", "blink"], windup = 0.65, rest = 0.9, color = Color(0.4, 0.26, 0.5), mini = true, hint = "Its thread pulls you in. Then come the shears"},
	thief = {name = "Loot Goblin", hp = 95.0, damage = 1.0, speed = 8.3, poise = 5.0, radius = 0.4, height = 1.4, gold = 60,
		attacks = ["swipe"], windup = 0.5, rest = 1.0, color = Color(0.95, 0.8, 0.25), from = 1, weight = 0, flees = true},
	magpie = {name = "The Magpie", hp = 150.0, damage = 9.0, speed = 6.6, poise = 5.0, radius = 0.45, height = 1.9, gold = 40, voice = "crane",
		attacks = ["lunge", "dive"], windup = 0.6, rest = 0.9, color = Color(0.3, 0.42, 0.75), from = 6, weight = 0, hint = "It wants your relics. Parry it, or dodge, and kill it before it runs"},
	mite = {name = "Rust Mite", hp = 13.0, damage = 5.0, speed = 6.4, poise = 0.6, radius = 0.3, height = 0.5, gold = 2, voice = "skitter",
		attacks = ["lunge"], windup = 0.6, rest = 1.4, color = Color(0.86, 0.42, 0.2), from = 11, weight = 0, hint = "Every bite rusts something you wear. Four bites and it is gone"},
	you = {name = "You", hp = 300.0, damage = 15.0, speed = 6.4, poise = 9.0, radius = 0.45, height = 1.8, gold = 60,
		attacks = ["lunge", "flurry", "blink"], windup = 0.6, rest = 0.8, color = Color(0.55, 0.3, 0.9), mini = true, hint = "It takes a power with every hit, and leaves with them if you let it live"},
}
const BOSSES := ["keeper", "bellringer", "mother", "weaver", "usurper", "stair"]
const MINIS := ["butcher", "duelist", "stargazer", "gaoler", "pyre", "brood", "lancer", "tailor"]
const FAR_OFF := ["hexer", "oracle", "heron", "watchstone", "chanter"]   # these fight from a distance: never more than two kinds on a floor

const REGIONS := [  # floor and wall are painted with a pattern; accent marks trims and lights
	{name = "The Blossom Terraces", floor = Color(0.96, 0.86, 0.82), floor2 = Color(0.93, 0.72, 0.74), wall = Color(0.98, 0.95, 0.9), accent = Color(0.9, 0.2, 0.22), light = Color(1, 0.93, 0.85),
		sky = Color(0.2, 0.5, 0.95), horizon = Color(1, 0.8, 0.86), ink = Color(0.3, 0.1, 0.2), pattern = 0, stars = 0.0, prop = "cherry"},
	{name = "The Coral Cathedral", floor = Color(0.25, 0.62, 0.66), floor2 = Color(0.16, 0.48, 0.58), wall = Color(0.42, 0.82, 0.78), accent = Color(1, 0.42, 0.42), light = Color(0.75, 1, 0.98),
		sky = Color(0.02, 0.2, 0.42), horizon = Color(0.2, 0.88, 0.82), ink = Color(0.02, 0.12, 0.25), pattern = 4, stars = 0.15, prop = "coral"},
	{name = "The Ember Foundry", floor = Color(0.34, 0.24, 0.32), floor2 = Color(0.24, 0.17, 0.25), wall = Color(0.55, 0.24, 0.26), accent = Color(1, 0.55, 0.1), light = Color(1, 0.75, 0.55),
		sky = Color(0.18, 0.02, 0.1), horizon = Color(1, 0.42, 0.15), ink = Color(0.1, 0.02, 0.05), pattern = 1, stars = 0.1, prop = "furnace"},
	{name = "The Crystal Archive", floor = Color(0.42, 0.34, 0.72), floor2 = Color(0.32, 0.25, 0.6), wall = Color(0.6, 0.5, 0.9), accent = Color(0.35, 1, 1), light = Color(0.9, 0.85, 1),
		sky = Color(0.12, 0.05, 0.38), horizon = Color(0.75, 0.45, 1), ink = Color(0.1, 0.03, 0.25), pattern = 2, stars = 0.6, prop = "crystal"},
	{name = "The Gilded Bazaar", floor = Color(0.97, 0.82, 0.54), floor2 = Color(0.93, 0.68, 0.38), wall = Color(0.2, 0.5, 0.82), accent = Color(1, 0.8, 0.2), light = Color(1, 0.95, 0.8),
		sky = Color(0.08, 0.42, 0.85), horizon = Color(1, 0.9, 0.62), ink = Color(0.25, 0.1, 0.02), pattern = 5, stars = 0.0, prop = "stall"},
	{name = "The Moonlit Garden", floor = Color(0.2, 0.42, 0.4), floor2 = Color(0.15, 0.33, 0.36), wall = Color(0.28, 0.34, 0.64), accent = Color(0.5, 1, 0.6), light = Color(0.7, 0.82, 1),
		sky = Color(0.02, 0.03, 0.18), horizon = Color(0.25, 0.35, 0.72), ink = Color(0.01, 0.03, 0.12), pattern = 4, stars = 1.0, prop = "mushroom"},
	{name = "The Cloud Palace", floor = Color(0.8, 0.86, 0.96), floor2 = Color(0.6, 0.74, 0.94), wall = Color(0.74, 0.83, 0.97), accent = Color(1, 0.75, 0.25), light = Color(1, 0.98, 0.92),
		sky = Color(0.25, 0.58, 1), horizon = Color(0.95, 0.98, 1), ink = Color(0.15, 0.2, 0.45), pattern = 3, stars = 0.0, prop = "statue"},
	{name = "The Neon Shrine", floor = Color(0.17, 0.13, 0.3), floor2 = Color(0.12, 0.09, 0.22), wall = Color(0.26, 0.16, 0.42), accent = Color(1, 0.2, 0.7), light = Color(0.85, 0.8, 1),
		sky = Color(0.04, 0, 0.14), horizon = Color(0.75, 0.1, 0.65), ink = Color(0.9, 0.2, 0.75), pattern = 2, stars = 0.8, prop = "torii"},
]
const WHISPERS := [
	"You again. Your grip is better.", "Nobody built this tower. It grew.", "The ones below still talk about you.",
	"Every rung was a sword once.", "It is not a prison. The door was always up.", "You have been here before. You turned left.",
	"The top is a rumor the tower started.", "Rest is for floors with a number.", "It changes because you are watching.",
	"Somebody carved a name here. It is yours.",
]

const ARTS := {  # permanent skills: bonus for each level
	blade = {name = "Blade", how = "cut enemies", mods = {damage = 0.02}},
	guard = {name = "Guard", how = "parry and block", mods = {armor = 1, parry = 0.02}},
	footwork = {name = "Footwork", how = "dodge through attacks", mods = {move = 0.012, crit = 0.004}},
	sorcery = {name = "Sorcery", how = "hit with powers", mods = {spell = 0.02, mana = 1}},
	calling = {name = "Calling", how = "let summons fight", mods = {summon = 0.03}},
}
const TECHNIQUES := [  # art, level, name, text, key
	["blade", 3, "Whirl", "The third cut hits all around you", "whirl"],
	["guard", 3, "Riposte", "After a parry, the next cut deals double", "riposte"],
	["footwork", 3, "Third Step", "Jump a third time in the air", "triple_jump"],
	["blade", 5, "Meteor Fall", "Ground pounds hit wider and harder", "big_plunge"],
	["guard", 6, "Mirror Guard", "Parried bolts split into three on the way back", "split_return"],
	["footwork", 6, "Flicker", "One more dash charge", "more_dash"],
	["sorcery", 5, "Overflow", "Killing with a power refunds its cooldown", "overflow"],
	["calling", 4, "Alpha", "Wolves come in pairs", "wolf_pair"],
	["blade", 8, "Sword Light", "Charged cuts release a blade wave", "sword_light"],
]
# --- What a climb opens, floor by floor ---
const FROM := {event = 1, rest = 3, library = 3, trial = 2, gamble = 3, vault = 4, miniboss = 3, shop = 2, elite = 3, forge = 3, rune = 3, shrine = 4, fuse_gear = 5, fuse_relics = 8}
const TOP_RARITY := [1, 1, 2, 2, 2, 3, 3, 3, 4]   # best rarity on floors 1, 2, 3 ... Bosses go one higher
const RELIC_FROM := {riceball = 4, fang = 4, lantern = 4, orbit = 4, moon = 4, storm_jar = 5, gourd = 3, teapot = 4, second_heart = 6, lost = 4}
const NEWS := {
	2: "Merchants and trials can be found from here on", 3: "Forges, runes, rare finds, bets and mini bosses begin here",
	4: "Shrines and vaults stand on some floors. Healing relics can be found", 5: "Forges can now fuse three pieces of gear",
	6: "Epic finds begin here", 8: "Forges can now fuse relics", 9: "Legendary finds begin here"}
# Enemies grow every floor, but not evenly: easier after a boss, hardest right before the next.
const RHYTHM := [0.88, 0.96, 1.06, 1.15, 1.0]
# Stacking slows down. Up to the first number everything counts in full, beyond it every bit more adds less.
# This, and not weaker relics, is what keeps a long climb dangerous. See tests/curve.sh.
const SOFT := {damage = [0.8, 0.7], spell = [0.8, 0.7], summon = [0.8, 0.7], speed = [0.4, 0.25], crit = [0.4, 0.2], crit_damage = [0.8, 0.5], area = [0.4, 0.25], leech = [0.05, 0.03],
	luck = [0.9, 0.5], gold = [1.0, 0.8], health_pct = [0.5, 0.4], armor = [70.0, 60.0], slayer = [0.6, 0.4], opener = [0.8, 0.5], thorns = [2.4, 2.0], stagger = [0.7, 0.5], regen = [5.0, 4.0]}
const SOFT_COUNT := [3.0, 3.0]   # relic effects that strike on their own
const STRIKERS := ["r_talisman", "r_chain", "r_twin", "r_orbit", "r_gourd", "r_kunai", "r_mirror", "r_wolf", "r_firework", "r_tails", "r_dragon", "r_void", "r_comet", "r_sun", "r_bees", "r_snake", "r_thunderhead", "r_geta",
	"r_lantern", "r_star", "r_belt", "r_metro", "r_fish", "r_mask", "r_anchor", "r_yarn", "r_kite", "r_pepper", "r_spring", "r_knight", "r_ribbon", "r_frog", "r_book", "r_nerve", "r_trophy", "r_trail", "r_needle", "r_shadow", "r_fate", "r_dice", "r_match", "r_mitt", "r_prism", "r_tooth"]

static func soft(key: String, v: float) -> float:
	var at = SOFT.get(key, SOFT_COUNT if key in STRIKERS else null)
	if at == null or v <= at[0]: return v
	return at[0] + at[1] * log(1.0 + (v - at[0]) / at[1])

static var depth := 99   # the floor you are on. 99 opens everything (tests and pictures)
static var bonus := 0    # 1 while a boss pays out
static var wonder := 0.03   # how often something is better than its floor allows. The great climbs start here

static func open(what: String) -> bool:
	return depth >= FROM[what]

static func top_rarity() -> int:
	return mini(4, TOP_RARITY[clampi(depth, 1, TOP_RARITY.size()) - 1] + bonus)

const HUB := {  # bought with Echoes, for each level
	vitality = {name = "Vitality", text = "+10 health", mods = {health = 10}, cost = 15},
	edge = {name = "Edge", text = "+5% damage", mods = {damage = 0.05}, cost = 20},
	fortune = {name = "Fortune", text = "+8% luck, +8% gold", mods = {luck = 0.08, gold = 0.08}, cost = 18},
	focus = {name = "Focus", text = "+8% mana recovery, +5% power damage", mods = {mana_regen = 0.08, spell = 0.05}, cost = 18},
	satchel = {name = "Satchel", text = "+1 healing flask", mods = {flasks = 1}, cost = 60},
}

static func roll_rarity(luck: float, lowest := 0) -> int:
	if depth < 99 and wonder > 0.0 and randf() < wonder * (1.0 + maxf(luck, 0.0) * 0.5): return mini(4, top_rarity() + (2 if randf() < 0.2 else 1))
	lowest = mini(lowest, top_rarity())
	var total := 0.0
	var weights := []
	for i in RARITIES.size():
		var w: float = RARITIES[i].weight * pow(1.0 + maxf(luck, 0.0), i) if i >= lowest and i <= top_rarity() else 0.0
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
		slot = ["weapon", "weapon", "weapon", "offhand", "helm", "chest", "gloves", "boots", "cape", "amulet", "ring", "ring"].pick_random()
	var rarity := fixed_rarity if fixed_rarity >= 0 else roll_rarity(luck, lowest)
	var item := {slot = slot, type = "", style = "", rarity = rarity, level = level, plus = 0, hue = snappedf(randf(), 0.125), shape = randi() % 3, base = {}, mods = {}, unique = ""}
	var tier: Dictionary = RARITIES[rarity]
	var grow := 1.0 + 0.12 * (level - 1)
	if slot == "weapon":
		item.type = type if type != "" else WEAPONS.keys().pick_random()
		item.damage = WEAPONS[item.type].damage * item_growth(level) * tier.power
		item.base = WEAPONS[item.type].mods.duplicate()
	elif slot == "offhand":
		item.type = type if type != "" else OFFHANDS.keys().pick_random()
		for k in OFFHANDS[item.type].mods:
			var v: float = OFFHANDS[item.type].mods[k] * tier.power
			if not STATS.has(k): item.base[k] = OFFHANDS[item.type].mods[k]
			else: item.base[k] = roundf(v * grow) if not STATS[k][1] else snappedf(v, 0.01)
	else:
		if slot in STYLED: item.style = type if type != "" else SETS.keys().pick_random()
		if ARMOR[slot].armor > 0: item.base.armor = roundf(ARMOR[slot].armor * grow * tier.power)
	roll_affixes(item)
	return item

static func roll_affixes(item: Dictionary) -> void:
	## Also what the forge uses to reforge something.
	var tier: Dictionary = RARITIES[item.rarity]
	item.mods = item.base.duplicate()
	item.unique = ""
	var pool := AFFIXES.filter(func(a): return depth >= 4 or a[0] not in ["leech", "regen"])
	pool.shuffle()
	var word := ""
	for i in tier.affixes + (1 if item.slot in ["ring", "amulet"] else 0):
		var a: Array = pool[i]
		var amount: float = randf_range(a[1], a[2]) * tier.power * (1.0 + 0.03 * (item.level - 1))
		item.mods[a[0]] = item.mods.get(a[0], 0.0) + (roundf(amount) if a[2] > 1 else snappedf(amount, 0.01))
		word = a[3] + " "
	if item.rarity >= 2 and randf() < 0.3 + 0.15 * item.rarity:  # carries the power of a relic
		var r: String = RELIC_AFFIXES.pick_random()
		item.mods[r] = item.mods.get(r, 0) + item.rarity - 1
	if item.rarity == 4:
		var u: Array = UNIQUES.pick_random()
		item.mods[u[0]] = 1
		item.unique = u[2]
		word = u[1] + " "
	item.name = word + base_name(item)
	if item.get("curse", []): lay_curse(item, item.curse)

static func lay_curse(item: Dictionary, curse := []) -> Dictionary:
	## Half again as strong, and it takes something from you.
	item.curse = curse if curse else CURSES.pick_random()
	for k in item.mods: item.mods[k] = roundf(item.mods[k] * 1.5) if not STATS.has(k) or not STATS[k][1] else snappedf(item.mods[k] * 1.5, 0.01)
	if item.slot == "weapon" and curse.is_empty(): item.damage *= 1.3
	item.mods[item.curse[0]] = item.mods.get(item.curse[0], 0.0) + item.curse[1]
	item.name = "Cursed " + item.name
	return item

static func base_name(item: Dictionary) -> String:
	if item.slot == "weapon": return WEAPONS[item.type].name
	if item.slot == "offhand": return OFFHANDS[item.type].name
	var plain: String = ARMOR[item.slot].names[mini(2, int(item.rarity / 2.0))]
	return (SETS[item.style].name.split(" ")[0] + " " if item.style != "" else "") + plain

static func roll_relic(luck: float, lowest := 0) -> String:
	var tier := roll_rarity(luck, lowest)
	return RELICS.keys().filter(func(id): return RELICS[id].rarity == tier and not RELICS[id].has("fused") and not RELICS[id].has("pact") and depth >= RELIC_FROM.get(id, 1)).pick_random()

static func roll_relics(luck: float, count := 3, lowest := 0) -> Array:
	var out := []
	while out.size() < count:
		var id := roll_relic(luck, lowest)
		if id not in out: out.append(id)
	return out

static func describe(mods: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	for k in mods:
		if STATS.has(k) and absf(mods[k]) > 0.001:
			var v: float = mods[k]
			var sign_text := "+" if v >= 0 else ""
			out.append("%s%s %s" % [sign_text, (String.num(v * 100, 1 if absf(v) < 0.0095 else 0) + "%") if STATS[k][1] else ("%.0f" % v), STATS[k][0]])
	for id in RELICS:  # relic effects carried by gear
		if RELICS[id].has("fused") or RELICS[id].has("pact") or id in ["phoenix"]: continue
		var key: String = RELICS[id].mods.keys()[0]
		if key.begins_with("r_") and RELICS[id].mods.size() == 1 and mods.has(key): out.append("Counts as %d %s" % [mods[key], RELICS[id].name])
	return out

static func item_icon(item: Dictionary) -> String:
	## "@" icons are pictures taken of the item's own model: see thumbs.gd.
	return "@item/%s/%s/%s/%d/%.3f/%d" % [item.slot, item.type, item.style, item.rarity, item.hue, item.shape]

static func item_worth(item) -> float:
	## A rough score, only used for the "better" arrow and by the test bot.
	if item == null: return 0.0
	var extra := 0.0
	for k in item.mods:
		if k == "armor": extra += item.mods[k] * 0.01
		elif k in ["regen"]: extra += item.mods[k] * 0.04
		elif k.begins_with("r_"): extra += item.mods[k] * 0.1
		elif not STATS.has(k): extra += 0.3
		elif STATS[k][1]: extra += item.mods[k]
		else: extra += item.mods[k] * 0.006
	if item.slot == "weapon":
		return item.damage * (1.0 + 0.08 * item.plus) / WEAPONS[item.type].time * (1.0 + extra)
	return extra * (1.0 + 0.08 * item.plus)

static func scrap_value(item: Dictionary) -> int:
	return int((4 + 2 * item.level) * [1, 1.6, 2.8, 5, 9][item.rarity])

static func reaction_key(a: String, b: String) -> String:
	return a + "+" + b if a < b else b + "+" + a

static func fusions_for(relics: Dictionary) -> Array:
	return RELICS.keys().filter(func(id): return RELICS[id].has("fused") and RELICS[id].fused.all(func(x): return relics.get(x, 0) > 0))
