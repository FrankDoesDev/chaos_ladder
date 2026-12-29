extends RefCounted
## Every class, item, relic, power, rune and floor change. No game logic beyond rolling.
## "mods" are added together from all sources; player.gd reads the totals.

const STATS := {  # key: [label, shown as percent]
	damage = ["Damage", true], crit = ["Critical chance", true], crit_damage = ["Critical damage", true],
	speed = ["Attack speed", true], health = ["Health", false], health_pct = ["Health", true],
	armor = ["Armor", false], move = ["Move speed", true], leech = ["Life steal", true],
	mana = ["Mana", false], mana_regen = ["Mana recovery", true], spell = ["Power damage", true],
	summon = ["Summon damage", true], parry = ["Parry timing", true], luck = ["Luck", true],
	gold = ["Gold", true], cooldown = ["Cooldown reduction", true], area = ["Area size", true],
	regen = ["Health a second", false],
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

const WEAPONS := {  # arc: half the swing's width in degrees. chain: the order of its cuts
	longsword = {name = "Longsword", damage = 15.0, time = 0.46, reach = 3.1, arc = 60.0, size = 1.0, chain = ["right", "left", "down"], text = "Balanced", mods = {}},
	katana = {name = "Katana", damage = 12.0, time = 0.37, reach = 3.1, arc = 62.0, size = 1.02, chain = ["right", "left", "thrust"], text = "+10% critical chance", mods = {crit = 0.1}},
	rapier = {name = "Rapier", damage = 10.0, time = 0.29, reach = 3.4, arc = 38.0, size = 0.95, chain = ["stab", "stab", "thrust"], text = "All thrusts, long and quick", mods = {crit_damage = 0.4}},
	greatsword = {name = "Greatsword", damage = 27.0, time = 0.72, reach = 3.9, arc = 75.0, size = 1.35, chain = ["right", "down"], text = "Slow and enormous", mods = {}},
	daggers = {name = "Daggers", damage = 7.0, time = 0.2, reach = 2.6, arc = 60.0, size = 0.6, chain = ["left", "right", "left", "spin"], text = "Very fast. Chance effects love them", mods = {move = 0.08}},
	spear = {name = "Spear", damage = 14.0, time = 0.42, reach = 4.5, arc = 26.0, size = 1.7, chain = ["stab", "stab", "spin"], text = "Longest reach", mods = {}},
	axe = {name = "Battle Axe", damage = 22.0, time = 0.6, reach = 3.2, arc = 58.0, size = 1.05, chain = ["down", "right", "down"], text = "Breaks shields, bites deep", mods = {crit_damage = 0.3}},
	hammer = {name = "War Hammer", damage = 29.0, time = 0.8, reach = 3.3, arc = 62.0, size = 1.1, chain = ["down", "spin"], text = "Every blow is heavy", mods = {heavy = 1}},
	scythe = {name = "Scythe", damage = 18.0, time = 0.58, reach = 3.9, arc = 98.0, size = 1.5, chain = ["right", "left", "spin"], text = "Huge sweeps that drink blood", mods = {leech = 0.02}},
	runeblade = {name = "Runeblade", damage = 11.0, time = 0.44, reach = 3.0, arc = 60.0, size = 1.05, chain = ["right", "left", "down"], text = "Every last cut throws a blade wave", mods = {rune_wave = 1}},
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
	shield = {name = "Buckler", mods = {armor = 14, parry = 0.12}}, dagger = {name = "Parrying Dagger", mods = {speed = 0.08, crit = 0.05}},
	orb = {name = "Spirit Orb", mods = {spell = 0.15, mana = 20}}, lantern = {name = "Ghost Lantern", mods = {summon = 0.2, luck = 0.08}},
	fan = {name = "War Fan", mods = {move = 0.06, area = 0.12}}, grimoire = {name = "Grimoire", mods = {cooldown = 0.06, mana_regen = 0.25}},
}

const AFFIXES := [  # stat, smallest, largest, word for the item's name
	["damage", 0.08, 0.16, "Savage"], ["crit", 0.04, 0.09, "Keen"], ["crit_damage", 0.15, 0.35, "Cruel"],
	["speed", 0.05, 0.12, "Swift"], ["health", 12, 28, "Hearty"], ["armor", 5, 12, "Warded"],
	["move", 0.04, 0.09, "Fleet"], ["leech", 0.01, 0.03, "Thirsting"], ["mana", 10, 25, "Deep"],
	["mana_regen", 0.12, 0.3, "Flowing"], ["spell", 0.1, 0.22, "Arcane"], ["summon", 0.12, 0.28, "Kindred"],
	["parry", 0.08, 0.2, "Patient"], ["luck", 0.08, 0.2, "Lucky"], ["cooldown", 0.04, 0.09, "Restless"],
	["area", 0.08, 0.18, "Vast"], ["regen", 1, 2, "Mending"], ["gold", 0.15, 0.3, "Gilded"],
]
const RELIC_AFFIXES := ["r_foxfire", "r_icicle", "r_bell", "r_toad", "r_talisman", "r_kunai", "r_gourd", "r_wolf", "r_mirror", "r_geta", "r_lantern"]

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
	# Made at a forge from two others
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
	keeper = {name = "The Rung Keeper", hp = 1500.0, damage = 22.0, speed = 4.6, poise = 24.0, radius = 1.1, height = 3.8, gold = 80,
		attacks = ["swipe", "slam", "ring", "swipe"], windup = 0.8, rest = 0.8, color = Color(0.35, 0.45, 0.95), boss = true},
	bellringer = {name = "The Bellringer", hp = 1400.0, damage = 20.0, speed = 4.2, poise = 22.0, radius = 1.0, height = 3.6, gold = 90,
		attacks = ["volley", "ring", "swipe", "volley"], windup = 0.8, rest = 0.8, color = Color(0.95, 0.7, 0.2), boss = true},
	mother = {name = "Mother of Blades", hp = 1400.0, damage = 21.0, speed = 5.8, poise = 22.0, radius = 0.95, height = 3.3, gold = 100,
		attacks = ["lunge", "swipe", "call", "lunge", "volley"], windup = 0.7, rest = 0.65, color = Color(0.95, 0.25, 0.55), boss = true},
}
const BOSSES := ["keeper", "bellringer", "mother"]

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
const FROM := {shop = 2, elite = 3, forge = 3, rune = 3, shrine = 4, fuse_gear = 5, fuse_relics = 8}
const TOP_RARITY := [1, 1, 2, 2, 2, 3, 3, 3, 4]   # best rarity on floors 1, 2, 3 ... Bosses go one higher
const RELIC_FROM := {riceball = 4, fang = 4, lantern = 4, orbit = 4, moon = 4, storm_jar = 5, gourd = 3}
const NEWS := {
	2: "Merchants have set up on some floors", 3: "Forges, runes, rare finds and fierce foes begin here",
	4: "Shrines stand on some floors. Healing relics can be found", 5: "Forges can now fuse three pieces of gear",
	6: "Epic finds begin here", 8: "Forges can now fuse relics", 9: "Legendary finds begin here"}
# Enemies grow every floor, but not evenly: easier after a boss, hardest right before the next.
const RHYTHM := [0.88, 0.96, 1.06, 1.15, 1.0]
static var depth := 99   # the floor you are on. 99 opens everything (tests and pictures)
static var bonus := 0    # 1 while a boss pays out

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
			item.base[k] = roundf(v * grow) if not STATS[k][1] else snappedf(v, 0.01)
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

static func base_name(item: Dictionary) -> String:
	if item.slot == "weapon": return WEAPONS[item.type].name
	if item.slot == "offhand": return OFFHANDS[item.type].name
	var plain: String = ARMOR[item.slot].names[mini(2, int(item.rarity / 2.0))]
	return (SETS[item.style].name.split(" ")[0] + " " if item.style != "" else "") + plain

static func roll_relic(luck: float, lowest := 0) -> String:
	var tier := roll_rarity(luck, lowest)
	return RELICS.keys().filter(func(id): return RELICS[id].rarity == tier and not RELICS[id].has("fused") and depth >= RELIC_FROM.get(id, 1)).pick_random()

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
		if RELICS[id].has("fused") or id in ["phoenix"]: continue
		var key: String = RELICS[id].mods.keys()[0]
		if key.begins_with("r_") and mods.has(key): out.append("Counts as %d %s" % [mods[key], RELICS[id].name])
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
