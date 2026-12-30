extends RefCounted
## Says in plain words what several copies of a relic do together. The numbers follow the same
## rules as the fight itself (D.soft and the "Relic effects" in game.gd and player.gd).

const D := preload("res://scripts/data.gd")

static func pc(v: float) -> String:
	return "%d%%" % roundi(v * 100.0)

static func num(v: float) -> String:
	return String.num(v, 0 if absf(v - roundf(v)) < 0.05 else 1)

static func many(v: float, one: String, more: String) -> String:
	var n := int(v)
	return "%d %s" % [n, one if n == 1 else more]

static func effect(key: String, n: float) -> String:
	## What a relic effect does at this strength, or "" if a higher one changes nothing.
	match key:
		"r_talisman": return "%s chance on a cut to throw a paper talisman" % pc(0.08 * n)
		"r_foxfire": return "%s chance on a cut to burn" % pc(minf(1, 0.1 * n))
		"r_icicle": return "%s chance on a cut to chill" % pc(minf(1, 0.1 * n))
		"r_bell": return "%s chance on a cut to shock" % pc(minf(1, 0.1 * n))
		"r_toad": return "%s chance on a cut to poison" % pc(minf(1, 0.1 * n))
		"r_weather": return "%s chance on a cut for a random element" % pc(0.12 * n)
		"r_gourd": return "enemies you strike down explode for %s of a cut" % pc(0.5 * n)
		"r_mask": return "+%s damage below half health" % pc(0.3 * n)
		"r_mirror": return "parrying throws %s" % many(3 * n, "shard", "shards")
		"r_wolf": return "%s chance on a kill to call a wolf" % pc(0.06 * n)
		"r_kunai": return "dashing throws %s" % many(minf(15, 3 * n), "knife", "knives")
		"r_geta": return "landing hits everyone near for %s of a cut" % pc(0.4 * n)
		"r_lantern": return "every kill heals %s" % num(2 * n)
		"r_chain": return "20%% chance on a cut for lightning that jumps to %d enemies" % (2 + int(n))
		"r_twin": return "%s chance for a cut to strike twice" % pc(0.1 * n)
		"r_orbit": return "%s around you" % many(minf(12, n), "blade", "blades")
		"r_dice": return "critical hits make powers ready %s seconds sooner" % num(0.4 * n)
		"r_belt": return "+%s damage to enemies off balance, frozen or in the air" % pc(0.35 * n)
		"r_prism": return "elemental reactions are %s stronger" % pc(0.5 * n)
		"r_dragon": return "a meteor every %s seconds" % num(8.0 / (1.0 + 0.3 * (n - 1)))
		"r_void": return "%s chance on a kill to open a void" % pc(0.08 * n)
		"r_halo": return "blocks a hit every %s seconds" % num(15.0 / (1.0 + 0.4 * (n - 1)))
		"r_needle": return "cuts slay enemies below %s health" % pc(minf(0.25, 0.06 * n))
		"r_shadow": return "%s chance for a power to be cast twice" % pc(minf(1, 0.2 * n))
		"phoenix": return "rise from death %s a floor" % ("once" if n < 2 else "%d times" % int(n))
		"r_fate": return "chances happen %s times as often" % num(1 + n)
		"r_anchor": return "attacks from above hit %s harder" % pc(0.4 * n)
		"r_fish": return "+%s damage in the air" % pc(0.25 * n)
		"r_metro": return "every fifth cut deals %s more" % pc(0.8 * n)
		"r_tea": return "every won fight heals %s" % pc(0.05 * n)
		"r_trail": return "sprinting burns enemies within %s meters" % num(2.2 + 0.8 * n)
		"r_umbrella": return "%s chance that a hit does nothing" % pc(1.0 - pow(0.93, n))
		"r_purse": return "up to +%s damage from the gold you hold" % pc(0.5 * n)
		"r_cheap": return "prices %s lower" % pc(1.0 - pow(0.85, n))
		"r_key": return "%s more in treasure rooms" % many(n, "chest", "chests")
		"r_thunderhead": return "while you sprint, lightning every %s seconds" % String.num(0.8 / (1.0 + 0.5 * (n - 1)), 2)
		"r_second": return "wounds close %s%% a second" % String.num(0.6 * n, 1)
		"r_egg": return "one hatches every three floors"
		"r_sun": return "every 12 kills the sun burns everyone, %d times as hard as a power" % int(2 * n)
		"r_wheel": return "%s on every new floor" % many(n, "common relic", "common relics")
		"r_spoon": return "life orbs heal %s more" % pc(0.3 * n)
		"r_bread": return "flasks also refill mana"
		"r_map": return "%d rooms of every floor already on your map" % int(3 * n)
		"r_cup": return "won fights pay up to %d gold" % int(22 * n)
		"r_frog": return "jumping in the air strikes everyone below for %s of a cut" % pc(0.45 * n)
		"r_ribbon": return "after a dodge the next cut deals %s more" % pc(0.8 * n)
		"r_squid": return "parrying chills everyone within %s meters" % num(4 + n)
		"r_pepper": return "+%s damage for every element on an enemy" % pc(0.12 * n)
		"r_knight": return "+%s damage with charged, dash and sprint cuts" % pc(0.35 * n)
		"r_doll": return "no hit above %s of your health" % pc(0.45 / (1.0 + 0.15 * (n - 1)))
		"r_yarn": return "others of the same kind take %s of a cut" % pc(0.12 * n)
		"r_gong": return "enemies thrown off balance shake those near, %s times as hard" % num(n)
		"r_hook": return "charged cuts pull enemies from %s meters" % num(4 + 3.5 * n)
		"r_decoy": return "dashing leaves a double, every %s seconds" % num(6.0 / (0.7 + 0.3 * n))
		"r_eye": return "a dodged attacker freezes for %s seconds" % num(1 + 0.5 * n)
		"r_kite": return "%s chance for lightning in the air" % pc(minf(1, 0.35 * n))
		"r_page": return "the first power of a fight is free and %s times as strong" % num(1 + n)
		"r_tooth": return "+%s damage and +%s health for each floor" % [pc(0.04 * n), num(4 * n)]
		"r_hunger": return "it eats %s of your health a second" % pc(0.01 * n)
		"r_silk": return "everyone near takes %s of a cut" % pc(0.2 * n)
		"r_firework": return "%s from each kill" % many(3 * n, "firework", "fireworks")
		"r_tails": return "dashing throws 9 fires for %s of a cut each" % pc(0.3 * n)
		"r_wild": return "powers take a random element"
		"triple_jump": return "one more jump in the air"
		"flasks": return "%s more at the start of a climb" % many(n, "flask", "flasks")
		"air_jump": return "%s in the air" % many(1 + n, "jump", "jumps")
		"no_sprint": return "you cannot sprint"
		"bell_ring": return "parrying throws everyone near off balance"
		"more_dash": return "%+d dash%s" % [int(n), "" if absf(n) == 1 else "es"]
		"e_hp": return "enemies have %s more health" % pc(n)
		"e_count": return "%s more enemies" % pc(n)
	return ""

static func total(id: String, copies: int, others := {}) -> String:
	## What this many copies give. "others": the raw sums you have from everything else.
	var plain := {}
	var out := []
	var mods: Dictionary = D.RELICS[id].mods
	for k in mods:
		var base: float = others.get(k, 0.0)
		if D.STATS.has(k): plain[k] = D.soft(k, base + mods[k] * copies) - D.soft(k, base)
		else:
			var said := effect(k, D.soft(k, base + mods[k] * copies))
			if said != "": out.append(said)
	return ", ".join(Array(D.describe(plain)) + out)

static func lines(id: String, player) -> Array:
	## [heading, words] rows about the copies you have and the next one.
	var have: int = player.relics.get(id, 0) if player != null else 0
	var others := {}
	if player != null:
		for k in D.RELICS[id].mods: others[k] = player.stats.get(k, 0.0) - D.RELICS[id].mods[k] * have
	var out := []
	var now := total(id, have, others) if have > 0 else ""
	var then := total(id, have + 1, others)
	if have > 0: out.append(["You have %d" % have, now if now != "" else D.RELICS[id].text])
	var ahead := have + 1 if have > 0 else 2
	if have == 0: then = total(id, 2, others)
	out.append(["With %d" % ahead, then if then != "" and then != now else "Nothing more. One is enough"])
	return out

static func fades(id: String, player) -> bool:
	## True when the next copy gives clearly less than the first did.
	for k in D.RELICS[id].mods:
		var one: float = D.RELICS[id].mods[k]
		var raw: float = player.stats.get(k, 0.0) if player != null else 0.0
		if one > 0.0 and D.soft(k, raw + one) - D.soft(k, raw) < one * 0.75: return true
	return false
