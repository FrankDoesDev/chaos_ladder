extends RefCounted
## One save file: what survives death (arts, echoes, upgrades, looks) and the climb you are on.

const D := preload("res://scripts/data.gd")
const SLOTS := 3
static var path := "user://chaos_ladder.json"  # tests point this elsewhere. Slots add _1, _2, _3

var slot := 1
var stamp := 0       # when it was last written, seconds since 1970
var played := 0.0    # seconds spent climbing
var run := {}        # the climb you are on, as it stood when you reached this floor. See game.gd

var arts := {}       # id: {level, xp}
var hub := {}        # id: level
var echoes := 0
var best_floor := 0
var runs := 0
var scores := []      # your best climbs, best first: {score, floor, kills, time, weapon, omen, day}
var relics_seen := []
var secrets := []     # the great secrets of the tower you have opened
var met := []         # enemies you have been told about
var styles := []     # armor looks found, for the wardrobe
var look := {hair = 0, hair_color = 0, eyes = 0, skin = 0, main = 0, accent = 0, helm = "", chest = "", gloves = "", boots = "", cape = ""}

# --- Files ---

static func file_of(n: int) -> String: return "%s_%d.json" % [path.get_basename(), n]
static func settings_file() -> String: return path.get_basename() + "_settings.json"
static func exists(n: int) -> bool: return FileAccess.file_exists(file_of(n))

static func files() -> Array:
	## Everything this game has written, slots and settings.
	return (range(1, SLOTS + 1).map(file_of) + [settings_file()]).filter(func(f): return FileAccess.file_exists(f))

static func read(file: String):
	return JSON.parse_string(FileAccess.get_file_as_string(file)) if FileAccess.file_exists(file) else null

static func put(file: String, what: Dictionary) -> void:
	## Written beside the old file first: a crash halfway never costs you a save.
	var f := FileAccess.open(file + ".new", FileAccess.WRITE)
	if f == null:
		push_error("Could not save: %s" % error_string(FileAccess.get_open_error()))
		return
	f.store_string(JSON.stringify(what, "\t"))
	f.close()
	DirAccess.rename_absolute(file + ".new", file)

static func latest() -> int:
	## The slot played last, or 0 without any.
	var best := 0
	var when := -1
	for n in range(1, SLOTS + 1):
		var saved = read(file_of(n))
		var at := int(saved.get("stamp", 0)) if saved is Dictionary else 0
		if exists(n) and at > when:
			best = n
			when = at
	return best

static func erase(n: int) -> void:
	if exists(n): DirAccess.remove_absolute(file_of(n))

static func adopt() -> void:
	## Before 0.7 there was a single save. It becomes the first file, and a copy of it stays.
	if not FileAccess.file_exists(path) or exists(1): return
	var old = read(path)
	if old is Dictionary and not FileAccess.file_exists(settings_file()):
		put(settings_file(), {sensitivity = old.get("sensitivity", 1.0), stick_speed = old.get("stick_speed", 1.0)})
	DirAccess.copy_absolute(path, file_of(1))
	DirAccess.rename_absolute(path, path + ".before_files")

func _init(n := 1) -> void:
	slot = n
	for a in D.ARTS: arts[a] = {level = 1, xp = 0.0}
	for h in D.HUB: hub[h] = 0
	if not exists(slot):
		return
	var saved = read(file_of(slot))
	if not saved is Dictionary:
		push_warning("Save file is unreadable. Keeping a copy and starting fresh.")
		DirAccess.copy_absolute(file_of(slot), file_of(slot) + ".broken")
		return
	for a in arts:
		var old: Dictionary = saved.get("arts", {}).get(a, {})
		arts[a] = {level = int(old.get("level", 1)), xp = float(old.get("xp", 0.0))}
	for h in hub: hub[h] = int(saved.get("hub", {}).get(h, 0))
	echoes = int(saved.get("echoes", 0))
	best_floor = int(saved.get("best_floor", 0))
	runs = int(saved.get("runs", 0))
	scores = saved.get("scores", []).filter(func(x): return x is Dictionary and x.has("score") and x.has("floor"))
	stamp = int(saved.get("stamp", 0))
	played = float(saved.get("played", 0.0))
	var text: String = saved.get("run", "")
	var kept = Marshalls.base64_to_variant(text) if text != "" else null
	if kept is Dictionary and kept.get("version") == D.RUN_VERSION: run = kept
	relics_seen = saved.get("relics_seen", []).filter(func(x): return D.RELICS.has(x))
	secrets = saved.get("secrets", []).filter(func(x): return x is String)
	met = saved.get("met", []).filter(func(x): return D.ENEMIES.has(x))
	styles = saved.get("styles", []).filter(func(x): return D.SETS.has(x))
	var old_look: Dictionary = saved.get("look", {})
	for k in look:
		if not old_look.has(k): continue
		if look[k] is int: look[k] = int(old_look[k])
		elif old_look[k] in ["", "hidden"] or D.SETS.has(old_look[k]): look[k] = old_look[k]

func found_style(id: String) -> void:
	if id not in styles: styles.append(id)

func write() -> void:
	stamp = int(Time.get_unix_time_from_system())
	put(file_of(slot), {stamp = stamp, played = played, run = Marshalls.variant_to_base64(run) if run else "", arts = arts, hub = hub, echoes = echoes,
		best_floor = best_floor, runs = runs, scores = scores, relics_seen = relics_seen, secrets = secrets, met = met, styles = styles, look = look})

func best_score() -> int:
	return int(scores[0].score) if scores else 0

func enter_score(one: Dictionary) -> int:
	## Returns its place among the ten best, from 1, or 0.
	var at := 0
	while at < scores.size() and scores[at].score >= one.score: at += 1
	if at >= 10 or one.score <= 0: return 0
	scores.insert(at, one)
	scores.resize(mini(10, scores.size()))
	return at + 1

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
