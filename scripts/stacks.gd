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
		"r_talisman": return "%s chance for a talisman" % pc(0.08 * n)
		"r_foxfire": return "%s chance to burn" % pc(minf(1, 0.1 * n))
		"r_icicle": return "%s chance to chill" % pc(minf(1, 0.1 * n))
		"r_bell": return "%s chance to shock" % pc(minf(1, 0.1 * n))
		"r_toad": return "%s chance to poison" % pc(minf(1, 0.1 * n))
		"r_gourd": return "explosions deal %s of a cut" % pc(0.5 * n)
		"r_mask": return "+%s damage below half health" % pc(0.3 * n)
		"r_mirror": return "%s from each parry" % many(3 * n, "shard", "shards")
		"r_wolf": return "%s chance for a wolf" % pc(0.06 * n)
		"r_kunai": return "%s from each dash" % many(minf(15, 3 * n), "kunai", "kunai")
		"r_geta": return "landings deal %s of a cut" % pc(0.4 * n)
		"r_lantern": return "%s health from each kill" % num(2 * n)
		"r_chain": return "lightning jumps to %d enemies" % (2 + int(n))
		"r_twin": return "%s chance to strike twice" % pc(0.1 * n)
		"r_orbit": return "%s around you" % many(minf(12, n), "blade", "blades")
		"r_dice": return "criticals recharge %s seconds" % num(0.4 * n)
		"r_belt": return "+%s damage to helpless enemies" % pc(0.35 * n)
		"r_prism": return "reactions %s stronger" % pc(0.5 * n)
		"r_dragon": return "a meteor every %s seconds" % num(8.0 / (1.0 + 0.3 * (n - 1)))
		"r_void": return "%s chance for a void" % pc(0.08 * n)
		"r_halo": return "a block every %s seconds" % num(15.0 / (1.0 + 0.4 * (n - 1)))
		"r_needle": return "slays below %s health" % pc(minf(0.25, 0.06 * n))
		"r_shadow": return "%s chance to cast again" % pc(minf(1, 0.2 * n))
		"phoenix": return "rise %s a floor" % ("once" if n < 2 else "%d times" % int(n))
		"r_star": return "+%s%% damage for each kill" % String.num(0.2 * n, 2)
		"r_fate": return "chances happen %s times as often" % num(1 + n)
		"r_bees": return "%s when you are hit" % many(minf(12, 3 * n), "bee", "bees")
		"r_snake": return "a bite every %s seconds" % num(5.0 / (1.0 + 0.4 * (n - 1)))
		"r_anchor": return "ground pounds %s harder" % pc(0.4 * n)
		"r_fish": return "+%s damage in the air" % pc(0.25 * n)
		"r_metro": return "every fifth cut +%s" % pc(0.8 * n)
		"r_cup": return "up to %d gold for a room" % int(22 * n)
		"r_tea": return "%s health for each room" % pc(0.05 * n)
		"r_trail": return "burns within %s meters" % num(2.2 + 0.8 * n)
		"r_umbrella": return "%s of hits miss you" % pc(1.0 - pow(0.93, n))
		"r_hour": return "a freeze every %s seconds" % num(20.0 / (1.0 + 0.4 * (n - 1)))
		"r_lost": return "%s at the start of a fight" % many(minf(4, n), "blade", "blades")
		"r_purse": return "up to %s damage from gold" % pc(0.5 * n)
		"r_book": return "+%s for each power cast" % pc(0.03 * n)
		"r_cheap": return "prices %s lower" % pc(1.0 - pow(0.85, n))
		"r_trophy": return "+%s damage for each fierce foe" % pc(0.02 * n)
		"r_double": return "%s chance to come twice" % pc(0.08 * n)
		"r_key": return "%s more" % many(n, "chest", "chests")
		"r_comet": return "a meteor every %d cuts" % maxi(3, 13 - int(n))
		"r_thunderhead": return "a strike every %s seconds" % String.num(0.8 / (1.0 + 0.5 * (n - 1)), 2)
		"r_second": return "wounds close %s%% a second" % String.num(0.6 * n, 1)
		"r_egg": return "one hatches every three floors"
		"r_nerve": return "+%s damage for each full Nerve" % pc(0.12 * n)
		"r_sun": return "the sun hits for %d powers" % int(2 * n)
		"r_wheel": return "%s on every floor" % many(n, "relic", "relics")
		"r_thimble": return "the first hit hurts %s less" % pc(1.0 - pow(0.5, minf(3, n)))
		"r_spoon": return "orbs heal %s more" % pc(0.5 * n)
		"r_match": return "burning hurts %s more" % pc(0.4 * n)
		"r_map": return "%d rooms already known" % int(3 * n)
		"r_chalk": return "+%s score" % pc(0.08 * n)
		"r_spring": return "+%s with charged cuts" % pc(0.3 * n)
		"r_frog": return "air jumps deal %s of a cut" % pc(0.45 * n)
		"r_ribbon": return "the cut after a dodge +%s" % pc(0.8 * n)
		"r_squid": return "ink reaches %s meters" % num(4 + n)
		"r_pepper": return "+%s for each element" % pc(0.12 * n)
		"r_mitt": return "returned bolts %s harder" % pc(0.6 * n)
		"r_magnet": return "orbs fly from %d meters" % int(5 + 12 * n)
		"r_knight": return "+%s with thrusts and sprint cuts" % pc(0.35 * n)
		"r_doll": return "no hit above %s of your health" % pc(0.45 / (1.0 + 0.15 * (n - 1)))
		"r_abacus": return "%d gold for ten kills" % int(12 * n)
		"r_yarn": return "others take %s of a cut" % pc(0.12 * n)
		"r_gong": return "shakes %s times as hard" % num(n)
		"r_hook": return "pulls from %s meters" % num(4 + 3.5 * n)
		"r_hermit": return "hits hurt %s less standing still" % pc(1.0 - pow(0.7, minf(4, n)))
		"r_decoy": return "a double every %s seconds" % num(6.0 / (0.7 + 0.3 * n))
		"r_eye": return "freezes for %s seconds" % num(1 + 0.5 * n)
		"r_kite": return "%s chance for lightning in the air" % pc(minf(1, 0.35 * n))
		"r_page": return "the first power is %s times as strong" % num(1 + n)
		"r_tooth": return "+%s damage and +%s health for each floor" % [pc(0.04 * n), num(4 * n)]
		"r_ferry": return "bought back %s a floor" % ("once" if n < 2 else "%d times" % int(n))
		"r_hunger": return "it eats %s of your health a second" % pc(0.01 * n)
		"r_fork": return "+%s with charged cuts, thrusts and sprint cuts" % pc(1.1 * n)
		"r_silk": return "others take %s of a cut" % pc(0.2 * n)
		"r_firework": return "%s from each kill" % many(3 * n, "firework", "fireworks")
		"r_tails": return "foxfires deal %s of a cut" % pc(0.3 * n)
		"air_jump": return "%s in the air" % many(1 + n, "jump", "jumps")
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
