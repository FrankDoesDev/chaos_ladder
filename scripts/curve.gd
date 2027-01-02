extends RefCounted
## The complexity curve: what the tower keeps from you, and until when. A climb begins as simple as
## it can be, and every floor adds one or two things to what you already know.
## Floors count on in the endless climb: its first floor is TOP + 1, so there everything is open.

const TOP := 30   # the roof

# The whole tower at once. 1 leaves things as they are everywhere else in the code.
static var DIALS := {
	enemy_health = 1.0,
	enemy_health_climb = 1.0,      # multiplied in once more for every floor
	enemy_damage = 1.0,
	enemy_damage_climb = 1.0,
	enemy_speed = 1.0,
	enemy_warning = 1.0,           # how long a blow is announced
	enemy_rest = 1.0,              # how long they breathe between blows
	enemy_count = 1.0,
	gold = 1.0,
	prices = 1.0,
	drops = 1.0,                   # how often the fallen leave something
	luck = 0.0,                    # added to yours
}

# The first floor on which each thing can turn up.
const FROM := {shop = 2, forge = 3, elite = 4, event = 4, rune = 6, library = 6, fuse_gear = 6, trial = 7, rest = 7, shrine = 8, miniboss = 8, fuse_relics = 8, gamble = 9, vault = 9}
const PROWL_FROM := {peddler = 2, star = 3, thief = 4, pack = 5, hunter = 9}   # what finds you between fights
# The best rarity on floors 1, 2, 3 ... Bosses go one higher.
const TOP_RARITY := [1, 1, 2, 2, 2, 3, 3, 3, 4]
const RELIC_FROM := {fang = 4, orbit = 4, moon = 4, storm_jar = 5, gourd = 3, teapot = 4, second_heart = 6, mirror = 2, prism = 5, clock = 2}
# What a ladder can bring to the next floor. The plain ones come first, the strange ones later.
const CHANGE_FROM := {golden = 4, haste = 4, bounty = 4, harvest = 4, ironskin = 4, blood = 4, frenzy = 6, silence = 6, swarm = 6, giants = 6, mana_storm = 7,
	hail = 8, glass = 8, bones = 8, wispseason = 8, low_gravity = 9, ice = 9, dark = 10, volatile = 10, cursed = 10, proud = 10, elements = 11, echoing = 11, wildhunt = 11,
	brutal = 6, hulking = 6, taxed = 6, dull = 7, dry = 8, thin = 9, heavy = 10, crowd = 11, hunted = 12, nomap = 13}
const NEWS := {  # said on arrival
	1: "Win every room you like, then find the ladder", 2: "Merchants can be found from here on", 3: "Forges stand on some floors. Something waits for you at the ladder",
	4: "Strange encounters and fierce foes begin here", 6: "Runes can be found from here on, and epic finds", 7: "Trials and campfires can be found from here on",
	8: "Shrines and mini bosses begin here. Forges can fuse relics", 9: "Bets, vaults and legendary finds begin here", 10: "From here on most ladders change the next floor",
	17: "No ladder leaves a floor alone any more, except the plain one", 29: "You can hear the wind", 30: "There is nothing above this"}

# Enemies grow every floor, but not evenly: easier after a boss, hardest right before the next.
const RHYTHM := [0.88, 0.96, 1.06, 1.15, 1.0]

static func rhythm(f: int) -> float:
	return RHYTHM[(f - 1) % 5]

static func health(f: int) -> float:
	## How much more health enemies have than on the first floor. Steep while your loot is new, then
	## gentler, or nobody would ever see the roof. See tests/deep.sh.
	return DIALS.enemy_health * pow(DIALS.enemy_health_climb, f - 1) * pow(1.29, mini(f, 8) - 1) * pow(1.1, clampi(f - 5, 0, 3)) * pow(1.19, clampi(f - 8, 0, 12)) * pow(1.13, maxi(0, f - 20))

static func strength(f: int) -> float:
	## How much harder they hit.
	return DIALS.enemy_damage * pow(DIALS.enemy_damage_climb, f - 1) * pow(1.15, mini(f, 8) - 1) * pow(1.08, clampi(f - 6, 0, 2)) * pow(1.08, clampi(f - 8, 0, 12)) * pow(1.06, maxi(0, f - 20))

static func tempo(f: int) -> float:
	## How long enemies take to swing and to breathe. They learn to hurry on the way up.
	return lerpf(1.0, 0.78, keen(f))

static func keen(f: int) -> float:
	## How well they aim: following you while they swing, stepping into the blow, not flinching. 0 to 1 by floor 12.
	return clampf((f - 2) / 10.0, 0.0, 1.0)

static func sturdy(f: int) -> float:
	## The chance that somebody keeps both feet on the ground. Nobody does on the first two floors.
	return 0.0 if f < 3 else lerpf(0.06, 0.35, clampf((f - 3) / 27.0, 0.0, 1.0))

const HARD := {health = 1.6, strength = 1.35, fierce = 0.08, attackers = 1}   # the endless climb, from its first floor

# --- Ladders ---

static func ladder_count(f: int) -> int:
	## One to begin with. Later nobody knows.
	if f <= 1: return 1
	if f <= 3: return 2
	if f <= 5: return [2, 2, 3].pick_random()
	if f <= 9: return [1, 2, 2, 3, 3].pick_random()
	if f <= 19: return [1, 2, 3, 3, 4].pick_random()
	return [1, 2, 3, 4, 4, 5].pick_random()

static func conditions(f: int) -> int:
	## How many gifts-and-curses every ladder but the plain one brings, on top of its own.
	if f < 10: return 0
	if f < 17: return randi() % 2
	if f <= TOP: return 1 + int(f >= 24 and randf() < 0.5)
	return 2 + int(f >= TOP + 12)

static func rooms(f: int, boss: bool) -> int:
	if boss: return 6
	return 6 if f == 1 else 7 if f == 2 else 8 + mini(3, int(f / 5.0)) + randi() % 2

# --- Words ---

static func floor_name(k: int) -> String:
	return "Floor %d" % k if k <= TOP else "Endless %d" % (k - TOP)
