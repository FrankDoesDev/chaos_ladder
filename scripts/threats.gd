extends RefCounted
## What the tower does to those who climb far. One new kind of trouble after every fifth floor, and
## each takes something from you that you will miss. "state" is saved with the climb.

const D := preload("res://scripts/data.gd")
const Fx := preload("res://scripts/fx.gd")

const LIST := {
	magpie = {name = "The Magpie", from = 6, big = "SOMETHING LIKES YOUR RELICS", text = "The Magpie steals the relic you have most of. Kill it before it gets away, or meet it again further up"},
	rust = {name = "Rust", from = 11, big = "THE AIR TASTES OF IRON", text = "Rust mites eat what you wear. Four bites and it is gone. A forge, a campfire or a fallen boss cleans it"},
	dark = {name = "The dark below", from = 16, big = "THE DARK IS CLIMBING TOO", text = "It swallows this floor room by room, with everything that still lies there. Do not stand in it"},
	you = {name = "You", from = 21, big = "SOMEBODY WEARS YOUR FACE", text = "It takes a power with every hit. Kill it, or it leaves with them"},
	learned = {name = "The tower learns", from = 26, big = "THE TOWER HAS LEARNED FROM YOU", text = "What you kill with most works less and less. Surprise it, and it forgets"},
}
const WAYS := {blade = "cuts", power = "powers", summon = "summons", echo = "relics"}
const DARK_WAIT := 100.0
const DARK_STEP := 22.0
const HOLLOW_MOST := 0.6

var game
var state := {}
var bird := false        # the Magpie still has to come on this floor
var face := -1           # rooms to win until your double shows up
var mites := 0           # rooms with rust mites still to come
var tide := {}           # the dark: {time, order, eaten}
var in_dark := 0.0

static func fresh() -> Dictionary:
	return {nest = {}, taken = [], hollow = 0.0, dealt = {}, learned = {}, told = []}

func meets(id: String) -> bool:
	return game.floor_number >= LIST[id].from and not state.is_empty()

func arrive() -> void:
	bird = false
	face = -1
	mites = 0
	tide = {}
	in_dark = 0.0
	if state.is_empty(): return
	study()
	if game.is_boss_floor(): return
	var fresh_one := ""
	for id in LIST: if meets(id) and id not in state.told: fresh_one = id   # the newest you do not know
	if meets("magpie"): bird = fresh_one == "magpie" or not state.nest.is_empty() or randf() < 0.3
	if meets("rust"): mites = 2 if fresh_one == "rust" else int(randf() < 0.55) + int(randf() < 0.25)
	if meets("you") and (fresh_one == "you" or not state.taken.is_empty() or randf() < 0.35): face = randi_range(0, 2)
	if meets("dark") and (fresh_one == "dark" or randf() < 0.4): start_dark()
	if fresh_one != "":
		state.told.append(fresh_one)
		# The floor's own banner goes first.
		game.delayed.append({time = 3.6, run = func():
			game.hud.banner(LIST[fresh_one].big, LIST[fresh_one].name, LIST[fresh_one].text)
			game.fx.sound("omen", 0.8)})
	elif tide: game.delayed.append({time = 3.6, run = func(): game.say("The dark is climbing this floor. Be quick", Color(0.75, 0.55, 1))})

func plan(r: Dictionary) -> void:
	## Adds to a fight that is about to begin.
	if state.is_empty() or r.kind not in ["fight", "exit", "elite"] or r.waves.is_empty(): return
	if bird and (r.kind == "exit" or randf() < 0.6):
		bird = false
		r.waves[0].append("magpie")
	elif mites > 0 and r.kind != "elite":
		mites -= 1
		for i in 4 + int(game.floor_number / 12.0): r.waves[-1].append("mite")

func room_won() -> void:
	if face < 0: return
	face -= 1
	if face >= 0: return
	game.delayed.append({time = 1.6, run = func():
		var e = game.spawn_enemy("you", game.arena.free_spot(6.0, game.player.position))
		e.leaving = 40.0
		game.hud.banner("YOU", "Have you always looked like that?", "")
		game.fx.sound("omen", 0.6)})

func touched(e) -> void:
	## Something of this kind has just hit you.
	if e == null or not is_instance_valid(e) or not "kind" in e: return
	match e.kind:
		"magpie": steal(e)
		"mite": bite()
		"you": take_power(e)

# --- The Magpie ---

func steal(e) -> void:
	var p = game.player
	if e.flees or p.relics.is_empty(): return
	var ids: Array = p.relics.keys().filter(func(x): return not D.RELICS[x].get("pact", false))
	if ids.is_empty(): return
	var most: int = ids.map(func(x): return p.relics[x]).max()
	var id: String = ids.filter(func(x): return p.relics[x] == most).pick_random()
	var many := mini(3, most)
	p.add_relic(id, -many)
	state.nest[id] = state.nest.get(id, 0) + many
	e.flees = true
	e.leaving = 15.0
	e.speed *= 1.15
	e.state = "chase"
	e.hide_marks()
	game.hud.banner("STOLEN", "%s%s" % [D.RELICS[id].name, " x%d" % many if many > 1 else ""], "Catch it before it is gone")
	game.fx.sound("gold", 0.6)

func bird_down() -> void:
	## Everything it ever took falls out of its feathers.
	for id in state.nest: game.player.add_relic(id, state.nest[id])
	if state.nest: game.say("You have your relics back, all of them", Color.GOLD)
	state.nest = {}

# --- Rust ---

static func worn_down(item: Dictionary) -> float:
	return 1.0 - 0.15 * item.get("rust", 0)

func bite() -> void:
	var p = game.player
	var slots: Array = p.gear.keys().filter(func(x): return x != "weapon" or p.gear[x].get("rust", 0) < 3)
	if slots.is_empty(): return
	var slot: String = slots.pick_random()
	var it: Dictionary = p.gear[slot]
	it.rust = it.get("rust", 0) + 1
	if it.rust >= 4:
		p.gear.erase(slot)
		game.hud.banner("RUSTED THROUGH", game.hud.item_name(it), "There is nothing left of it")
		game.fx.sound("chest", 0.6)
		p.redress()
	else: game.say("%s is rusting (%d of 4)" % [it.name, it.rust], Color(1, 0.6, 0.35))
	p.refresh()

func clean(it: Dictionary) -> void:
	it.erase("rust")

func clean_all() -> void:
	var p = game.player
	if p.gear.values().any(func(x): return x.has("rust")): game.say("The rust comes off", Color(1, 0.85, 0.6))
	for it in p.gear.values() + p.bag: clean(it)
	p.refresh()

# --- The dark below ---

func start_dark() -> void:
	## Rooms go under one after another, the farthest from the ladder first. The way up stays.
	var last: Array = game.arena.rooms.filter(func(r): return r.kind in ["exit", "boss"])
	if last.is_empty(): return
	var far: Dictionary = game.arena.distances(last[0].id)
	var order: Array = game.arena.rooms.filter(func(r): return r != last[0]).map(func(r): return r.id)
	order.sort_custom(func(a, b): return far.get(a, 99) > far.get(b, 99) if far.get(a, 99) != far.get(b, 99) else a < b)
	tide = {time = DARK_WAIT, order = order, eaten = []}

func eaten(r) -> bool:
	return not tide.is_empty() and r != null and r.id in tide.eaten

func swallow_next() -> void:
	for id in tide.order:
		var r: Dictionary = game.arena.rooms[id]
		if game.room == r: continue   # not while you fight for it
		tide.order.erase(id)
		tide.eaten.append(id)
		cover(r)
		var lost := 0
		for x in game.pickups.duplicate():
			if game.arena.room_at(x.position) == r and x.kind not in ["ladder"]:
				if x.kind in ["item", "relic", "chest", "tome", "rune"]: lost += 1
				game.drop_pickup(x)
		if game.arena.room_at(game.player.position) == r: game.hud.banner("THE DARK IS HERE", "Get out", "Every second in it costs you health for the whole climb")
		elif r.seen: game.say("The dark has taken a room%s" % (", and what you left in it" if lost > 0 else ""), Color(0.75, 0.55, 1))
		game.fx.sound("v_boss", 0.55)
		return

func cover(r: Dictionary) -> void:
	var fog: StandardMaterial3D = Fx.glow(Color(0.05, 0.02, 0.1), 0.0, 0.8)
	var rim: StandardMaterial3D = Fx.glow(Color(0.55, 0.25, 0.95), 1.0, 0.5)
	for t in r.tiles:
		var at: Vector3 = game.arena.middle_of(t, r.y)
		for i in 2:
			var sheet: MeshInstance3D = Fx.mesh(Fx.box(Vector3(4.0, 0.04, 4.0)), fog, at - Vector3.UP * 0.5)
			game.world.add_child(sheet)
			sheet.create_tween().tween_property(sheet, "position:y", at.y + 0.25 + i * 0.45, 2.5)
		if randf() < 0.5:
			var wisp: MeshInstance3D = Fx.mesh(Fx.ball(randf_range(0.12, 0.3)), rim, at + Vector3(randf_range(-1.6, 1.6), 0.8, randf_range(-1.6, 1.6)))
			game.world.add_child(wisp)
			var t2 := wisp.create_tween().set_loops()
			t2.tween_property(wisp, "position:y", at.y + 1.7, randf_range(1.4, 2.6)).set_trans(Tween.TRANS_SINE)
			t2.tween_property(wisp, "position:y", at.y + 0.6, randf_range(1.4, 2.6)).set_trans(Tween.TRANS_SINE)

# --- Your double ---

func take_power(e) -> void:
	var p = game.player
	var full: Array = range(4).filter(func(i): return p.powers[i] != null)
	if full.is_empty(): return
	var i: int = full.pick_random()
	var power: Dictionary = p.powers[i]
	p.powers[i] = null
	state.taken.append({slot = i, power = power})
	e.leaving += 6.0
	e.learn(power.id)
	game.hud.banner("IT KNOWS %s NOW" % D.POWERS[power.id].name.to_upper(), "And you do not", "")
	game.fx.sound("omen", 1.2)

func double_down() -> void:
	var p = game.player
	for t in state.taken:
		var at: int = t.slot if p.powers[t.slot] == null else p.powers.find(null)
		if at >= 0: p.powers[at] = t.power
		else: game.add_pickup("tome", t.power.id, game.front())
	if state.taken: game.say("Your powers come back to you", Color.GOLD)
	state.taken = []

# --- What the tower learns ---

func dealt(kind: String, amount: float) -> void:
	var what := "power" if kind == "tick" else kind
	if state and WAYS.has(what): state.dealt[what] = state.dealt.get(what, 0.0) + amount

func study() -> void:
	## Between floors the tower looks at how you fought.
	var sum := 0.0
	var top := ""
	for k in state.dealt:
		sum += state.dealt[k]
		if top == "" or state.dealt[k] > state.dealt[top]: top = k
	var enough: bool = top != "" and state.dealt[top] > sum * 0.45
	state.dealt = {}
	if not meets("learned"): return
	var old: Dictionary = state.learned
	if not enough: state.learned = {}
	elif old.get("what", "") == top: state.learned = {what = top, times = mini(3, old.times + 1)}
	else: state.learned = {what = top, times = 1}
	if state.learned: game.delayed.append({time = 5.0, run = func(): game.say("The tower knows your %s: %d%% weaker here" % [WAYS[top], roundi(100 * (1.0 - resists(top)))], Color(1, 0.6, 0.5))})
	elif old: game.say("The tower no longer knows what to expect", Color.LIGHT_GREEN)

func resists(kind: String) -> float:
	var what := "power" if kind == "tick" else kind
	if state.is_empty() or state.learned.get("what", "") != what: return 1.0
	return [0.7, 0.55, 0.45][state.learned.times - 1]

# --- All of it ---

func mods() -> Array:
	return [{health_cut = state.hollow}] if state.get("hollow", 0.0) > 0.0 else []

func boss_down() -> void:
	if state.is_empty(): return
	clean_all()
	if state.hollow > 0.0:
		state.hollow = maxf(0.0, state.hollow - 0.2)
		game.say("The hollow in you closes a little", Color.LIGHT_GREEN)
	game.player.refresh()

func slain(e) -> void:
	match e.kind:
		"magpie": bird_down()
		"you": double_down()

func gone(e) -> String:
	## What to say when something that runs has got away.
	match e.kind:
		"magpie": return "The Magpie is gone, with your relics. It will be back"
		"you": return "It walks off with your powers" if state.taken else "It has seen enough of you, for now"
	return "The loot goblin is gone"

func tick(dt: float) -> void:
	if tide.is_empty(): return
	var before: float = tide.time
	tide.time -= dt
	if before > 20.0 and tide.time <= 20.0 and tide.eaten.is_empty(): game.say("The dark is almost here", Color(0.75, 0.55, 1))
	if tide.time <= 0.0:
		tide.time = DARK_STEP
		swallow_next()
	var p = game.player
	if not p.ladder and eaten(game.arena.room_at(p.position)) and p.position.y - game.arena.ground_y(p.position) < 2.5:
		in_dark += dt
		game.hud.hurt = maxf(game.hud.hurt, 0.45)
		if in_dark > 0.5:
			in_dark -= 0.5
			state.hollow = minf(HOLLOW_MOST, state.hollow + 0.008)
			p.refresh()

func notes() -> Array:
	## For the corner of the screen: [icon, words, color].
	var out := []
	if state.is_empty(): return out
	for id in state.nest: out.append(["@relic/" + id, "Stolen: %s x%d" % [D.RELICS[id].name, state.nest[id]], Color(1, 0.7, 0.5)])
	for t in state.taken: out.append([t.power.id, "Taken: " + D.POWERS[t.power.id].name, Color(1, 0.7, 0.5)])
	if state.hollow > 0.0: out.append(["bones", "Hollow: %d%% less health" % roundi(state.hollow * 100), Color(0.8, 0.65, 1)])
	if tide: out.append(["dark", ("The dark comes in %d" if tide.eaten.is_empty() else "The next room goes in %d") % ceili(maxf(0.0, tide.time)) if tide.order else "Only the way up is left", Color(0.8, 0.65, 1)])
	if state.learned: out.append(["silence", "It knows your %s: -%d%%" % [WAYS[state.learned.what], roundi(100 * (1.0 - resists(state.learned.what)))], Color(1, 0.6, 0.5)])
	return out
