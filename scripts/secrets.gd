extends RefCounted
## The five great secrets of the tower. The first opens on floor 3, the others after the bosses of floors 5, 10, 15 and 20. Each is a system of
## its own that a build can be made around. "state" is saved with the climb.

const D := preload("res://scripts/data.gd")
const Fx := preload("res://scripts/fx.gd")
const Stray := preload("res://scripts/stray.gd")

const LIST := {
	forms = {name = "Forms", at = 3, art = "swordsman", color = Color(1, 0.72, 0.36), big = "THE BLADE REMEMBERS",
		text = "Write a form: three deeds in a row, then what the third one sets off. Harder deeds and practice make it stronger."},
	stray = {name = "The Stray", at = 5, art = "spirit_wolf", color = Color(0.45, 0.95, 0.75), big = "SOMETHING FOLLOWS YOU",
		text = "It is hungry, and it becomes what you feed it. Relics in its belly count twice, for as long as it stands."},
	loom = {name = "The Loom", at = 10, art = "twin", color = Color(0.86, 0.5, 1), big = "A LOOM WITHOUT A WEAVER",
		text = "Tie a power to a deed, and it casts itself. A thread costs you 8 of your mana for as long as it is tied."},
	domain = {name = "Your Domain", at = 15, art = "area", color = Color(1, 0.4, 0.5), big = "THE TOWER MAKES ROOM FOR YOU",
		text = "Fight until you are full, then open a place where your law counts. Every law has its price."},
	laws = {name = "Broken Laws", at = 20, art = "glass", color = Color(1, 0.92, 0.5), big = "THE RULES ARE ONLY WRITTEN DOWN",
		text = "Break one law of the world for the rest of this climb. After every boss you may break another."},
}
const ORDER := ["forms", "stray", "loom", "domain", "laws"]

# --- Forms ---
const STEPS := {cut = ["Cut", "blade"], dash = ["Dash", "move"], jump = ["Jump", "low_gravity"], parry = ["Parry", "parry"], pound = ["Ground pound", "sky_hammer"], power = ["Power", "spell"]}
const ENDS := {
	crescent = ["Crescent", "blade_wave", "Cuts everyone around you for %d%% of a cut", 150],
	undertow = ["Undertow", "collapse", "Drags everyone near to you. They take 40%% more for %d seconds", 4],
	veil = ["Veil", "hidden", "Nothing can hit you for %.1f seconds", 1.1],
	second_wind = ["Second wind", "swift", "Gives back a dash, all stamina and %d mana", 14],
	fall = ["Falling star", "meteor", "A meteor for %d%% of a cut lands on the nearest enemy", 210],
	uplift = ["Uplift", "gale", "Throws everyone near into the air for %d%% of a cut", 70],
	echo = ["Afterimage", "echo", "Your next 3 cuts land again for %d%%", 60],
	closure = ["Closure", "mend", "Closes wounds and heals %d%% of your health", 5],
	winter = ["Winter", "ice", "Freezes everyone near for %.1f seconds", 0.9],
	recall = ["Recall", "cooldown", "The power that waits longest is ready %d seconds sooner", 5],
	beckon = ["Beckon", "blade_spirits", "Calls %d flying blades to your side", 1],
}
const FORM_WAIT := 5.0
const PRACTICE := [15, 50, 120]     # uses until a form ranks up

# --- The stray ---
const TASTES := {fang = ["Fang", "blade", "Weapons and gloves", Color(1, 0.45, 0.4)], hide = ["Hide", "armor", "Armor and off hands", Color(0.6, 0.8, 1)], spark = ["Spark", "spell", "Capes and jewels", Color(0.85, 0.6, 1)]}
const GROWS := [4, 12, 26, 46]
const TRAITS := {
	pounce = ["Pounce", "Leaps at the farthest enemy and staggers it", "fang"], frenzy = ["Frenzy", "Bites twice as fast", "fang"], devour = ["Devour", "Eats what is nearly dead, and you heal 3%", "fang"],
	loyal = ["Loyal", "Enemies go for it instead of you", "hide"], bristles = ["Bristles", "Whoever hits it is hurt and staggered", "hide"], shelter = ["Shelter", "Once every 25 seconds it takes a heavy hit for you", "hide"],
	breath = ["Breath", "Breathes the element of your blade", "spark"], tempest = ["Tempest", "Calls lightning every 4 seconds", "spark"], pack = ["Pack leader", "Everything else you summon hits 40% harder", "spark"],
}
const BELLY := 2

# --- The loom ---
const DEEDS := {parry = ["You parry", "parry"], dodge = ["You dodge a hit", "footwork"], hurt = ["You are hit", "blood"], pound = ["You ground pound", "sky_hammer"], charged = ["A charged cut lands", "focus"],
	kills = ["Every fifth kill", "skull"], form = ["You finish a form", "swordsman"], enter = ["A fight begins", "fight"], brink = ["You fall below a third of your health", "blood_rite"]}
const THREAD_COST := 8.0

# --- The domain ---
const REACH := 13.0
const RULES := {
	still = ["Still water", "frost", "Everyone but you moves at half speed", Color(0.5, 0.85, 1)],
	again = ["Echoing hall", "echo", "Every cut lands again for 40%", Color(1, 0.75, 0.4)],
	open_vein = ["Open vein", "leech", "Every cut closes wounds and heals 1% of your health", Color(1, 0.35, 0.4)],
	verdict = ["Verdict", "skull", "Whoever falls below a fifth of their health dies. Bosses do not", Color(0.8, 0.6, 1)],
	mirrors = ["Hall of mirrors", "twin", "Powers cast twice and cost half", Color(0.7, 0.75, 1)],
	rain = ["Iron rain", "sword_rain", "Swords fall for as long as it is open", Color(0.85, 0.9, 1)],
	weightless = ["Weightless", "low_gravity", "You may jump without end, and hit 50% harder in the air", Color(0.6, 1, 0.8)],
}
const PRICES := {
	eye = ["An eye for an eye", "crit", "You take 60% more damage", 12.0], toll = ["Toll", "blood", "Every cut costs 1.5% of your health", 13.0], mute = ["Silence", "silence", "You cannot cast", 10.0],
	rooted = ["No way out", "lock", "You cannot dash", 11.0], coin = ["Paid by the cut", "golden", "Every cut costs 4 gold. It closes when you run out", 10.0], open_guard = ["Open guard", "guard", "You can neither guard nor parry", 9.0],
}

# --- Broken laws ---
const LAWS := {
	one_many = ["One is many", "relics", "The relic you have most of counts twice", "Relics you have only one of count for nothing"],
	no_end = ["The sword has no end", "blade_wave", "Every cut also hits everyone else in the room, for 22%", "Your damage is 20% lower"],
	unfinished = ["Nothing is ever finished", "cooldown", "Your powers have no waiting time", "Each cast makes the next cost 60% more, until you rest for 6 seconds"],
	every_color = ["Every color at once", "wardrobe", "Each set you wear a piece of counts two pieces more", "20% less health"],
	the_dead = ["The dead owe you", "bones", "4 in 10 of those you slay rise and fight for you", "You and your powers do 15% less damage"],
	wages = ["Wounds are wages", "blood_rite", "You hit 1% harder for every 1% of your health that is wounded", "Wounds close half as fast"],
	quick = ["Time belongs to the quick", "time_stop", "Time stands still for everyone else while you dash, and a moment longer", "One dash less"],
	late = ["Pain arrives late", "cooldown", "Hits hurt you slowly, over 6 seconds. Every kill forgives a fifth of what is still to come", "All healing is a third weaker"],
}

var game
var state := {}
var done := []          # your last deeds
var last_deed := -9.0
var form_wait := {}
var thread_wait := {}
var echo_cuts := 0
var echo_power := 0.0
var fifth := 0
var place := {}         # the open domain: {left, long, at, law, price, shell}
var beast = null        # the stray in this world
var beast_wait := 0.0
var beast_hp := 1.0
var still := 0.0        # time stands still, for a broken law
var owed := 0.0         # pain that is still to come
var casts := 0.0        # for a broken law: how much dearer powers are now
var cast_rest := 0.0

static func fresh() -> Dictionary:
	return {open = [], forms = [], ends = [], stray = {fang = 0, hide = 0, spark = 0, traits = [], belly = []}, threads = [], rule = "again", price = "eye", charge = 0.0, broken = [], choices = []}

func has(id: String) -> bool:
	return id in state.get("open", [])

func info(id: String) -> Dictionary:
	return LIST[id]

func broke(id: String) -> bool:
	return id in state.get("broken", [])

func rule() -> String:
	return place.rule if place else ""

func price() -> String:
	return place.price if place else ""

# --- Opening ---

func arrive() -> void:
	## A new floor, or a saved climb that goes on.
	done = []
	form_wait = {}
	thread_wait = {}
	place = {}
	beast = null
	beast_wait = 0.4
	beast_hp = 1.0
	owed = 0.0
	still = 0.0
	casts = 0.0
	echo_cuts = 0
	for id in ORDER: if LIST[id].at < game.known() and not has(id): open(id)   # a leap can pass a boss by
	if has("forms"):
		var left := ENDS.keys().filter(func(x): return x not in state.ends)
		if left and state.get("learned_on", 0) != game.known():
			state.learned_on = game.known()
			state.ends.append(left.pick_random())
			game.say("You know a new ending: %s" % ENDS[state.ends[-1]][0], LIST.forms.color)
	fill_up()

func floor_won(boss: bool) -> String:
	## The way up is open. Returns the secret that opens here, or nothing.
	for id in ORDER:
		if LIST[id].at <= game.known() and not has(id):
			open(id)
			return id
	if boss and has("laws") and offer_laws(): return "laws"
	return ""

func open(id: String) -> void:
	state.open.append(id)
	if id not in game.save.secrets: game.save.secrets.append(id)
	game.save.mark("secret:" + id)
	match id:
		"forms":
			var ids := ENDS.keys()
			ids.shuffle()
			state.ends = ids.slice(0, 2)   # and one more on every floor
			state.learned_on = game.known()
		"stray": beast_wait = 1.0
		"laws": offer_laws()
	fill_up()

func fill_up() -> void:
	## New places for forms and threads as you climb. They start with something that works.
	var f: int = game.known()
	if has("forms"):
		var first := [["cut", "cut", "dash"], ["dash", "cut", "jump"], ["jump", "cut", "pound"], ["power", "dash", "cut"]]
		while state.forms.size() < clampi(1 + int(f / 5.0), 1, 4): state.forms.append({steps = first[state.forms.size()].duplicate(), end = state.ends[state.forms.size() % state.ends.size()], uses = 0})
	if has("loom"):
		while state.threads.size() < clampi(int(f / 5.0) - 1, 1, 4): state.threads.append({deed = ["dodge", "kills", "parry", "form"][state.threads.size()], slot = -1})
	if game.player != null: game.player.refresh()

func offer_laws() -> bool:
	var left := LAWS.keys().filter(func(x): return not broke(x))
	left.shuffle()
	state.choices = left.slice(0, 3)
	return not left.is_empty()

func break_law(id: String) -> void:
	if id not in state.choices: return
	state.broken.append(id)
	state.choices = []
	game.fx.sound("omen", 0.7)
	game.player.refresh()
	game.player.redress()

# --- What it gives you ---

func mods() -> Array:
	var out := []
	if state.is_empty(): return out
	if has("stray") and is_instance_valid(beast) and beast != null:
		for id in state.stray.belly:
			for i in 2: out.append(D.RELICS[id].mods)
		if "pack" in state.stray.traits: out.append({summon = 0.4})
	if has("loom"):
		var tied: int = state.threads.filter(func(t): return t.slot >= 0).size()
		if tied: out.append({mana = -THREAD_COST * tied})
	if rule() == "again": out.append({echo_cut = 1})
	if rule() == "weightless": out.append({r_fish = 2, air_jump = 20})
	if broke("no_end"): out.append({damage = -0.2})
	if broke("every_color"): out.append({health_pct = -0.2})
	if broke("the_dead"): out.append({damage = -0.15, spell = -0.15})
	if broke("quick"): out.append({more_dash = -1})
	return out

func count_of(id: String, count: int, relics: Dictionary) -> int:
	## How much a relic counts, once "one is many" is broken.
	if not broke("one_many"): return count
	var most: int = relics.values().max()
	if count <= 1: return 0
	return count * 2 if id == relics.keys().filter(func(x): return relics[x] == most)[0] else count

# --- Deeds ---

func deed(what: String) -> void:
	if not has("forms"): return
	if game.run_time - last_deed > 1.7: done = []
	last_deed = game.run_time
	done.append(what)
	if done.size() > 5: done.pop_front()
	for i in state.forms.size():
		if form_wait.get(i, 0.0) <= 0.0 and done.size() >= 3 and done.slice(-3) == state.forms[i].steps:
			done = [what]   # the last deed may begin the next form
			form_wait[i] = FORM_WAIT
			finish(state.forms[i])
			return

static func steps_worth(steps: Array) -> float:
	var kinds := {}
	for s in steps: kinds[s] = true
	return [0.55, 0.85, 1.15][kinds.size() - 1] + 0.25 * steps.count("parry") + 0.1 * steps.count("pound")

static func practice(uses: int) -> int:
	return PRACTICE.filter(func(n): return uses >= n).size()

static func strength(form: Dictionary) -> float:
	return steps_worth(form.steps) * (1.0 + 0.15 * practice(form.uses))

static func end_words(form: Dictionary) -> String:
	var e: Array = ENDS[form.end]
	var v: float = e[3] * strength(form)
	if form.end == "beckon": v = 1 + int(strength(form) >= 1.2)
	return e[2] % v

func finish(form: Dictionary) -> void:
	var p = game.player
	var x := strength(form)
	var was := practice(form.uses)
	form.uses += 1
	if practice(form.uses) > was: game.say("%s has grown stronger with practice" % ENDS[form.end][0], LIST.forms.color)
	var tint: Color = LIST.forms.color
	var near := func(far: float) -> Array: return game.enemies.filter(func(e): return not e.dead and not e.out_of_reach() and e.flat_gap(p) < far + e.radius and absf(e.position.y - p.position.y) < 5.0)
	game.fx.number(p.eye() + p.aim() * 2.2 + Vector3.UP * 0.3, ENDS[form.end][0].to_upper(), tint, true)
	game.fx.sound("parry", 1.5)
	state.charge = minf(100.0, state.charge + 2.0)
	match form.end:
		"crescent":
			game.fx.slash(p.head, 0.0, PI, 5.0, tint, false)
			for e in near.call(4.6): game.hurt_enemy(e, p.cut_power() * 1.5 * x, "echo", 2.0, p.blade_element)
		"undertow":
			game.fx.sphere(p.position + Vector3.UP, 9.0, tint, 0.4)
			for e in near.call(9.0):
				var gap: Vector3 = p.position - e.position
				gap.y = 0
				if not e.boss: e.knock += gap.normalized() * maxf(0.0, gap.length() - 1.9) * 6.5
				e.exposed_left = maxf(e.exposed_left, 4.0 * x)
		"veil":
			p.hurt_safe = maxf(p.hurt_safe, 1.1 * x)
			game.fx.sphere(p.position + Vector3.UP, 1.6, tint, 0.5)
		"second_wind":
			p.dashes = minf(p.max_dashes(), p.dashes + 1.0)
			p.stamina = 100.0
			p.mana = minf(p.max_mana, p.mana + 14.0 * x)
		"fall":
			var list: Array = near.call(22.0)
			if list:
				list.sort_custom(func(a, b): return a.flat_gap(p) < b.flat_gap(p))
				game.meteor(game.ground(list[0].position), p.cut_power() * 2.1 * x, p.blade_element, 0.7, 0.5)
		"uplift":
			game.fx.sphere(p.position + Vector3.UP * 0.4, 5.0, tint, 0.4)
			for e in near.call(5.0):
				game.hurt_enemy(e, p.cut_power() * 0.7 * x, "echo", 1.0)
				if not e.dead: e.launch(7.0)
		"echo":
			echo_cuts = 3
			echo_power = 0.6 * x
		"closure": p.heal(p.max_hp * 0.05 * x, true)
		"winter":
			game.fx.sphere(p.position + Vector3.UP, 5.5, Color(0.7, 0.95, 1), 0.4)
			for e in near.call(5.5): e.freeze(0.9 * x)
		"recall":
			var waits: Array = p.powers.filter(func(a): return a != null)
			waits.sort_custom(func(a, b): return a.wait > b.wait)
			if waits: waits[0].wait -= 5.0 * x
		"beckon": if game.summons.filter(func(s): return s.kind == "blade").size() < 4: for i in 1 + int(x >= 1.2): game.summon("blade", 1)
	event("form")

func event(what: String) -> void:
	## Something the loom can listen for.
	if not has("loom"): return
	var p = game.player
	for i in state.threads.size():
		var t: Dictionary = state.threads[i]
		if t.deed != what or t.slot < 0 or thread_wait.get(i, 0.0) > 0.0 or p.powers[t.slot] == null: continue
		var before: float = thread_wait.get(i, 0.0)
		thread_wait[i] = maxf(4.0, p.power_wait(p.powers[t.slot]) * 1.2)
		if not p.cast(t.slot, true): thread_wait[i] = before
		else: game.fx.number(p.eye() + p.aim() * 2.0 - Vector3.UP * 0.3, D.POWERS[p.powers[t.slot].id].name if p.powers[t.slot] != null else "", LIST.loom.color)

func cut_landed(e, power: float) -> void:
	## After the first enemy of a swing has been hit.
	var p = game.player
	if echo_cuts > 0:
		echo_cuts -= 1
		if not e.dead: game.hurt_enemy(e, power * echo_power, "echo", 0.0, p.blade_element)
	if broke("no_end"):
		var here = game.arena.room_at(p.position)
		for x in game.enemies.duplicate():
			if x == e or x.dead or x.position.distance_to(p.position) > 30.0 or game.arena.room_at(x.position) != here: continue
			game.hurt_enemy(x, power * 0.22, "echo", 0.0)
	if rule() == "open_vein": p.heal(p.max_hp * 0.01, true)
	match price():
		"toll": p.hp = maxf(1.0, p.hp - p.max_hp * 0.015)
		"coin":
			p.gold -= 4
			if p.gold <= 0:
				p.gold = 0
				close()

func hurt(e, kind: String) -> void:
	## An enemy has just been hurt and still lives.
	if place and place.rule == "verdict" and kind != "tick" and not e.boss and e.hp < e.max_hp * 0.2 and inside(e.position):
		game.fx.number(e.middle(), "GUILTY", RULES.verdict[3], true)
		game.kill_enemy(e, "echo")

func slain(e) -> void:
	if has("domain") and not place: state.charge = minf(100.0, state.charge + (18.0 if e.boss or e.mini else 8.0 if e.elite else 3.5))
	fifth += 1
	if fifth % 5 == 0: event("kills")
	if owed > 0.0: owed *= 0.8
	if broke("the_dead") and randf() < 0.4 and game.summons.size() < 6: game.summon("wolf", 1, e.position + Vector3.UP * 0.1)

# --- The domain ---

func ready_to_open() -> bool:
	return has("domain") and state.charge >= 100.0 and not place

func open_domain() -> bool:
	if not ready_to_open() or game.enemies.is_empty():
		if has("domain") and not place:
			game.fx.sound("deny")
			game.say("Your domain is not ready" if state.charge < 100.0 else "There is nobody to show it to", Color.LIGHT_GRAY)
		return false
	var p = game.player
	state.charge = 0.0
	var r: Array = RULES[state.rule]
	var long: float = PRICES[state.price][3]
	place = {left = long, long = long, at = game.ground(p.position), rule = state.rule, price = state.price, shell = null}
	var shell := Node3D.new()
	var skin := Fx.see_through(Fx.SHELL, {color = r[3], strength = 0.55})
	var dome := Fx.mesh(Fx.ball(REACH), skin)
	dome.mesh.flip_faces = true   # seen from within
	shell.add_child(dome)
	shell.add_child(Fx.mesh(Fx.ball(REACH), skin))
	var ground: MeshInstance3D = Fx.disc(REACH, r[3], {fill = 0.28, edge = 1.0})
	ground.position.y = 0.08
	shell.add_child(ground)
	for i in 12:
		var a := i * TAU / 12
		var ray: MeshInstance3D = Fx.shaft(0.22, 2.4 + (i % 3) * 0.9, r[3], {energy = 1.3, head = 1.0, foot = 0.0})
		ray.position = Vector3(sin(a), 0, cos(a)) * (REACH - 0.3) + Vector3.UP * 1.3
		shell.add_child(ray)
	shell.add_child(Fx.puffs(r[3], {size = 0.22, amount = 40, life = 2.0, speed = 0.3, fall = Vector3(0, 0.7, 0), area = Vector3(REACH, 0.5, REACH) * 0.7, local = true, energy = 1.4}))
	shell.position = place.at
	shell.scale = Vector3.ONE * 0.05
	game.world.add_child(shell)
	shell.create_tween().tween_property(shell, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	place.shell = shell
	if state.rule == "rain": game.zone("swords", place.at, REACH * 0.85, long, p.magic_power() * 0.5, "")
	game.hud.banner(r[0].to_upper(), r[2], "%s: %s" % [PRICES[state.price][0], PRICES[state.price][2].to_lower()])
	game.fx.sound("omen", 1.3)
	game.fx.sound("slam", 0.7)
	game.rumble(1.0, 0.8, 0.4)
	p.refresh()
	return true

func inside(at: Vector3) -> bool:
	return not place.is_empty() and Vector2(at.x - place.at.x, at.z - place.at.z).length() < REACH

func close() -> void:
	if not place: return
	if is_instance_valid(place.shell): place.shell.queue_free()
	game.fx.sphere(game.player.position + Vector3.UP, 5.0, RULES[place.rule][3], 0.5)
	game.fx.sound("ice", 0.6)
	place = {}
	game.player.refresh()

func pace(e) -> float:
	## How fast time goes for an enemy.
	if still > 0.0: return 0.0
	return 0.5 if rule() == "still" and inside(e.position) else 1.0

# --- Broken laws ---

func dearer() -> float:
	return pow(1.6, casts) if broke("unfinished") else 1.0

func was_cast() -> void:
	if not broke("unfinished"): return
	casts += 1.0
	cast_rest = 6.0

func pain(amount: float) -> float:
	## How much of a hit hurts right now.
	if not broke("late"): return amount
	owed += amount
	return 0.0

func healing(amount: float, deeply: bool) -> float:
	if broke("late"): amount *= 0.67
	if broke("wages") and deeply: amount *= 0.5
	return amount

# --- The stray ---

static func taste_of(item: Dictionary) -> String:
	if item.slot in ["weapon", "gloves"]: return "fang"
	return "spark" if item.slot in ["cape", "amulet", "ring"] else "hide"

func meals() -> int:
	return state.stray.fang + state.stray.hide + state.stray.spark

func feed(i: int) -> void:
	## It eats something from your bag.
	var it: Dictionary = game.player.bag[i]
	game.player.bag.remove_at(i)
	var taste := taste_of(it)
	state.stray[taste] += 1 + it.rarity
	game.fx.sound("v_mimic", 1.6)
	while state.stray.traits.size() < GROWS.size() and meals() >= GROWS[state.stray.traits.size()]: grow()
	if is_instance_valid(beast) and beast != null: beast.dress()
	beast_wait = minf(beast_wait, 0.5)

func grow() -> void:
	## It learns something from the taste it has had most of.
	var s: Dictionary = state.stray
	var order := ["fang", "hide", "spark"]
	order.sort_custom(func(a, b): return s[a] > s[b])
	for taste in order:
		for t in TRAITS:
			if TRAITS[t][2] == taste and t not in s.traits:
				s.traits.append(t)
				game.say("The stray has grown: %s" % TRAITS[t][0], LIST.stray.color)
				game.fx.sound("level")
				game.player.refresh()
				return

func can_swallow(id: String) -> bool:
	return state.stray.belly.size() < BELLY and id != "egg" and not D.RELICS[id].get("pact", false) and game.player.relics.get(id, 0) > 0

func swallow(id: String) -> void:
	if not can_swallow(id): return
	state.stray.belly.append(id)
	game.player.add_relic(id, -1)

func give_back(i: int) -> void:
	var id: String = state.stray.belly[i]
	state.stray.belly.remove_at(i)
	game.player.add_relic(id)

func shelters() -> bool:
	## Takes a heavy hit for you.
	return is_instance_valid(beast) and beast != null and "shelter" in state.stray.traits and beast.shelter()

func beast_down() -> void:
	beast = null
	beast_wait = 40.0
	beast_hp = 0.6
	game.say("The stray is down. What it carries counts for nothing until it is back", Color.TOMATO)
	game.player.refresh()

# --- Every tick ---

func tick(dt: float) -> void:
	if state.is_empty(): return
	var p = game.player
	for i in form_wait: form_wait[i] -= dt
	for i in thread_wait: thread_wait[i] -= dt
	still -= dt
	if broke("quick") and p.dash_left > 0.0: still = 0.35
	if owed > 0.0:
		var part := minf(owed, (owed / 3.0 + p.max_hp * 0.01) * dt)
		owed -= part
		p.hp -= part
		p.wounds = minf(p.max_hp * 0.95, p.wounds + part * p.WOUND)
		if p.hp <= 0.0: p.fall()
	cast_rest -= dt
	if cast_rest <= 0.0: casts = 0.0
	if place:
		place.left -= dt
		if place.left <= 0.0 or not inside(p.position) or game.enemies.is_empty() and game.room == null: close()
	if has("stray") and (beast == null or not is_instance_valid(beast)):
		beast_wait -= dt
		if beast_wait <= 0.0:
			beast = Stray.new()
			game.world.add_child(beast)
			beast.setup(game, "stray", 1)
			beast.hp *= beast_hp
			beast.position = p.safe_spot + Vector3(0.6, 0.2, 0.6)
			game.summons.append(beast)
			game.fx.burst(beast.position + Vector3.UP * 0.5, LIST.stray.color)
			p.refresh()

func settle() -> void:
	## Choices for those who make none: the test climbers.
	if has("loom"):
		var full: Array = range(4).filter(func(i): return game.player.powers[i] != null)
		for i in state.threads.size(): if state.threads[i].slot < 0 and full: state.threads[i].slot = full[i % full.size()]
	if has("laws") and state.choices: break_law(state.choices[0])
	if has("stray"): while game.player.bag.size() > 6: feed(0)
	game.player.refresh()
