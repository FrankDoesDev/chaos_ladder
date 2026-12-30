extends RefCounted
## Deeds that stay done. Each one puts something new into the tower, for this and all later climbs:
## a relic, a kind of weapon, or stranger skies. None of them makes you stronger by itself.

const D := preload("res://scripts/data.gd")

# gives: "relic", "weapon" or "omens". need: how often, counted in save.tally over all climbs.
const LIST := {
	start = {name = "Finding Your Feet", text = "Reach floor 3", count = "floor", need = 3, gives = ["relic", "geta"]},
	stubborn = {name = "Stubborn", text = "End 3 climbs, however they end", count = "ended", need = 3, gives = ["weapon", "claws"]},
	keeper = {name = "Past the Keeper", text = "Beat the boss of floor 5", count = "bosses", need = 1, gives = ["weapon", "scythe"]},
	steel = {name = "Steel on Steel", text = "Parry 50 attacks", count = "parries", need = 50, gives = ["relic", "gong"]},
	elsewhere = {name = "Somewhere Else", text = "Dash through 40 attacks", count = "dodges", need = 40, gives = ["relic", "decoy"]},
	kitchen = {name = "Kitchen Chemistry", text = "Make two elements meet 60 times", count = "reactions", need = 60, gives = ["weapon", "runeblade"]},
	rich = {name = "Deep Pockets", text = "Hold 500 gold at once", count = "rich", need = 1, gives = ["relic", "wheel"]},
	pockets = {name = "Full Pockets", text = "Carry 12 different relics at once", count = "carried", need = 12, gives = ["relic", "yarn"]},
	promise = {name = "Kept Promise", text = "Win a trial", count = "trials", need = 1, gives = ["relic", "metronome"]},
	clean = {name = "Not a Scratch", text = "Beat a fierce foe without being hit", count = "clean", need = 1, gives = ["relic", "page"]},
	thread = {name = "By a Thread", text = "Win a fight with less than a tenth of your health", count = "thread", need = 1, gives = ["relic", "black_sun"]},
	smith = {name = "Two Become One", text = "Fuse two relics at a forge", count = "fused", need = 1, gives = ["relic", "fishhook"]},
	mad = {name = "Bad Idea", text = "Climb a ladder with three skulls or one you cannot see", count = "daring", need = 1, gives = ["omens", "o_glass", "o_doomed"]},
	hundreds = {name = "Six Hundred", text = "Slay 600 enemies", count = "kills", need = 600, gives = ["relic", "sun"]},
	halfway = {name = "Halfway", text = "Reach floor 15", count = "floor", need = 15, gives = ["weapon", "nodachi"]},
	roof = {name = "Nothing Above", text = "Beat what waits on the roof", count = "roofs", need = 1, gives = ["relic", "tooth"]},
	endless = {name = "It Goes On", text = "Reach floor 5 of the endless climb", count = "floor", need = 35, gives = ["omens", "o_quick", "o_storm"]},
}

static func gift_words(id: String) -> String:
	var g: Array = LIST[id].gives
	match g[0]:
		"relic": return "Relic: " + D.RELICS[g[1]].name
		"weapon": return "Weapon: " + D.WEAPONS[g[1]].name
	return "Two stranger skies to climb under"

static func gift_art(id: String) -> String:
	var g: Array = LIST[id].gives
	match g[0]:
		"relic": return "@relic/" + g[1]
		"weapon": return "@item/weapon/%s//2/0.600/1" % g[1]
	return g[1]

static func progress(id: String, save) -> int:
	return mini(LIST[id].need, int(save.tally.get(LIST[id].count, 0)))

static func locked(save) -> Dictionary:
	## Everything the tower does not hold yet: {id: feat}.
	var out := {}
	for id in LIST: if id not in save.feats: for x in LIST[id].gives.slice(1): out[x] = id
	return out

static func check(save) -> Array:
	## The feats that were just done.
	var out := LIST.keys().filter(func(id): return id not in save.feats and progress(id, save) >= LIST[id].need)
	save.feats += out
	return out

static func adopt(save) -> void:
	## A file from before there were feats keeps everything it could already find.
	for id in LIST:
		var g: Array = LIST[id].gives
		if g[0] == "relic" and g[1] in save.relics_seen or g[0] == "weapon" and save.best_floor > 5 or g[0] == "omens" and save.best_floor >= 5: save.feats.append(id)
