extends RefCounted
## What survives death: arts, echoes, hub upgrades, settings.

const D := preload("res://scripts/data.gd")
static var path := "user://chaos_ladder.json"  # tests point this elsewhere

var arts := {}       # id: {level, xp}
var hub := {}        # id: level
var echoes := 0
var best_floor := 0
var runs := 0
var sensitivity := 1.0
var stick_speed := 1.0
var relics_seen := []
var styles := []     # armor looks found, for the wardrobe
var look := {hair = 0, hair_color = 0, eyes = 0, skin = 0, main = 0, accent = 0, helm = "", chest = "", gloves = "", boots = "", cape = ""}

func _init() -> void:
	for a in D.ARTS: arts[a] = {level = 1, xp = 0.0}
	for h in D.HUB: hub[h] = 0
	if not FileAccess.file_exists(path):
		return
	var saved = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not saved is Dictionary:
		push_warning("Save file is unreadable. Keeping a copy and starting fresh.")
		DirAccess.copy_absolute(path, path + ".broken")
		return
	for a in arts:
		var old: Dictionary = saved.get("arts", {}).get(a, {})
		arts[a] = {level = int(old.get("level", 1)), xp = float(old.get("xp", 0.0))}
	for h in hub: hub[h] = int(saved.get("hub", {}).get(h, 0))
	echoes = int(saved.get("echoes", 0))
	best_floor = int(saved.get("best_floor", 0))
	runs = int(saved.get("runs", 0))
	sensitivity = float(saved.get("sensitivity", 1.0))
	stick_speed = float(saved.get("stick_speed", 1.0))
	relics_seen = saved.get("relics_seen", []).filter(func(x): return D.RELICS.has(x))
	styles = saved.get("styles", []).filter(func(x): return D.SETS.has(x))
	var old_look: Dictionary = saved.get("look", {})
	for k in look:
		if not old_look.has(k): continue
		if look[k] is int: look[k] = int(old_look[k])
		elif old_look[k] in ["", "hidden"] or D.SETS.has(old_look[k]): look[k] = old_look[k]

func found_style(id: String) -> void:
	if id not in styles: styles.append(id)

func write() -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("Could not save progress: %s" % error_string(FileAccess.get_open_error()))
		return
	f.store_string(JSON.stringify({arts = arts, hub = hub, echoes = echoes, best_floor = best_floor, runs = runs, sensitivity = sensitivity, stick_speed = stick_speed,
		relics_seen = relics_seen, styles = styles, look = look}, "\t"))

static func xp_needed(level: int) -> float:
	return 30.0 * pow(1.32, level - 1)

func train(art: String, amount: float) -> bool:
	## Returns true if the art gained a level.
	var a: Dictionary = arts[art]
	a.xp += amount
	var leveled := false
	while a.xp >= xp_needed(a.level):
		a.xp -= xp_needed(a.level)
		a.level += 1
		leveled = true
	return leveled

func techniques() -> Array:
	return D.TECHNIQUES.filter(func(t): return arts[t[0]].level >= t[1])

func hub_cost(id: String) -> int:
	return int(D.HUB[id].cost * pow(1.45, hub[id]))

func buy(id: String) -> bool:
	var cost := hub_cost(id)
	if echoes < cost:
		return false
	echoes -= cost
	hub[id] += 1
	write()
	return true

func add_mods(into: Dictionary) -> void:
	for a in arts:
		for k in D.ARTS[a].mods:
			into[k] = into.get(k, 0.0) + D.ARTS[a].mods[k] * (arts[a].level - 1)
	for h in hub:
		for k in D.HUB[h].mods:
			into[k] = into.get(k, 0.0) + D.HUB[h].mods[k] * hub[h]
	for t in techniques():
		into[t[4]] = 1
