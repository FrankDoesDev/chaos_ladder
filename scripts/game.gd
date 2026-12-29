extends Node3D
## Runs the climb: floors, waves, loot, ladders, death, and what carries over.

const D := preload("res://scripts/data.gd")
const Fx := preload("res://scripts/fx.gd")
const Save := preload("res://scripts/save.gd")
const Player := preload("res://scripts/player.gd")
const Enemy := preload("res://scripts/enemy.gd")
const Summon := preload("res://scripts/summon.gd")
const Shot := preload("res://scripts/shot.gd")
const Shockwave := preload("res://scripts/shockwave.gd")
const Pickup := preload("res://scripts/pickup.gd")
const Arena := preload("res://scripts/arena.gd")
const Hud := preload("res://scripts/hud.gd")
const Menus := preload("res://scripts/menus.gd")

var mode := "hub"  # hub, play, boon, sheet, dead
var save
var fx
var hud
var menus
var sky: Environment
var sun: DirectionalLight3D
var hub_camera: Camera3D

var player = null
var world: Node3D = null
var arena
var enemies := []
var summons := []
var pickups := []
var shots := []
var boss = null
var focus = null

var floor_number := 0
var changes := []
var next_changes := []
var risky := false
var boon_offer := []
var waves := []
var wave_wait := 0.0
var cleared := false
var delayed := []  # {time, run}: stops while paused, unlike scene timers
var kills := 0
var parries := 0
var reflects := 0
var run_time := 0.0
var killed_by := ""
var earned := 0
var art_start := {}
var reactions_seen := {}
var slow_until := 0
var hub_turn := 0.0

func _ready() -> void:
	randomize()
	add_inputs()
	Engine.time_scale = 1.0
	save = Save.new()
	fx = Fx.new()
	add_child(fx)
	sky = Environment.new()
	sky.background_mode = Environment.BG_COLOR
	sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	sky.glow_enabled = true
	sky.glow_intensity = 0.7
	sky.fog_enabled = true
	var we := WorldEnvironment.new()
	we.environment = sky
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-72, 30, 0)
	sun.shadow_enabled = true
	add_child(sun)
	hub_camera = Camera3D.new()
	add_child(hub_camera)
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Hud.new()
	hud.game = self
	layer.add_child(hud)
	menus = Menus.new()
	menus.game = self
	layer.add_child(menus)
	go_to_hub()

func add_inputs() -> void:
	var keys := {left = KEY_A, right = KEY_D, forward = KEY_W, back = KEY_S, jump = KEY_SPACE, dash = KEY_SHIFT, slide = KEY_CTRL,
		power_1 = KEY_Q, power_2 = KEY_E, interact = KEY_F, interact_2 = KEY_G, flask = KEY_R, sheet = KEY_TAB, menu = KEY_ESCAPE}
	var mouse := {attack = MOUSE_BUTTON_LEFT, guard = MOUSE_BUTTON_RIGHT}
	var pad := {slide = JOY_BUTTON_LEFT_STICK, jump = JOY_BUTTON_A, dash = JOY_BUTTON_B, interact = JOY_BUTTON_X, flask = JOY_BUTTON_Y,
		power_1 = JOY_BUTTON_LEFT_SHOULDER, power_2 = JOY_BUTTON_RIGHT_SHOULDER, interact_2 = JOY_BUTTON_DPAD_UP,
		sheet = JOY_BUTTON_BACK, menu = JOY_BUTTON_START}
	var sticks := {left = [JOY_AXIS_LEFT_X, -1], right = [JOY_AXIS_LEFT_X, 1], forward = [JOY_AXIS_LEFT_Y, -1], back = [JOY_AXIS_LEFT_Y, 1],
		look_left = [JOY_AXIS_RIGHT_X, -1], look_right = [JOY_AXIS_RIGHT_X, 1], look_up = [JOY_AXIS_RIGHT_Y, -1], look_down = [JOY_AXIS_RIGHT_Y, 1],
		attack = [JOY_AXIS_TRIGGER_RIGHT, 1], guard = [JOY_AXIS_TRIGGER_LEFT, 1]}
	if InputMap.has_action("attack"):
		return
	for a in keys:
		var e := InputEventKey.new()
		e.physical_keycode = keys[a]
		bind(a, e)
	for a in mouse:
		var e := InputEventMouseButton.new()
		e.button_index = mouse[a]
		bind(a, e)
	for a in pad:
		var e := InputEventJoypadButton.new()
		e.button_index = pad[a]
		bind(a, e)
	for a in sticks:
		var e := InputEventJoypadMotion.new()
		e.axis = sticks[a][0]
		e.axis_value = sticks[a][1]
		bind(a, e)
	for a in ["attack", "guard"]:
		InputMap.action_set_deadzone(a, 0.35)
	# Godot's menus have no controller confirm button, and listen to pad 0 only.
	var confirm := InputEventJoypadButton.new()
	confirm.button_index = JOY_BUTTON_A
	bind("ui_accept", confirm)
	for a in ["ui_left", "ui_right", "ui_up", "ui_down"]:
		for e in InputMap.action_get_events(a):
			if e is InputEventJoypadButton or e is InputEventJoypadMotion: e.device = -1
	Input.joy_connection_changed.connect(_on_pad_changed)

func bind(action: String, event: InputEvent) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.2)
	event.device = -1  # any keyboard, mouse or controller
	InputMap.action_add_event(action, event)

func _on_pad_changed(_device: int, connected: bool) -> void:
	if not connected and hud.pad and mode == "play":
		set_mode("sheet")

func rumble(weak: float, strong: float, seconds: float) -> void:
	if hud.pad:
		Input.start_joy_vibration(hud.pad_device, weak, strong, seconds)

func playing() -> bool:
	return mode == "play"

func set_mode(new_mode: String) -> void:
	mode = new_mode
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if mode == "play" else Input.MOUSE_MODE_VISIBLE
	hud.visible = mode == "play"
	menus.show_page(mode)

func _notification(what: int) -> void:
	# Alt-tabbing away pauses the fight.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and mode == "play" and player != null and not player.bot:
		set_mode("sheet")

# --- Hub and runs ---

func new_world(boss_floor: bool) -> void:
	if world != null:
		world.queue_free()
	enemies = []
	summons = []
	pickups = []
	shots = []
	delayed = []
	boss = null
	focus = null
	world = Node3D.new()
	add_child(world)
	arena = Arena.new()
	world.add_child(arena)
	arena.build(maxi(1, floor_number), boss_floor, change("w_dark") > 0)
	var region := region_info()
	var dark := change("w_dark") > 0
	sky.background_color = region.fog if not dark else Color.BLACK
	sky.fog_light_color = region.fog if not dark else Color.BLACK
	sky.fog_density = 0.13 if dark else 0.014
	sky.ambient_light_color = region.stone.lightened(0.4)
	sky.ambient_light_energy = 0.12 if dark else 0.55
	sun.light_energy = 0.05 if dark else 0.55
	sun.light_color = region.light.lightened(0.5)

func region_info() -> Dictionary:
	return D.REGIONS[int((maxi(1, floor_number) - 1) / 5.0) % D.REGIONS.size()]

func go_to_hub() -> void:
	if player != null:
		player.queue_free()
		player = null
	floor_number = 0
	changes = []
	new_world(true)
	add_pickup("ladder", [], Vector3.ZERO)
	hub_camera.make_current()
	set_mode("hub")

func start_run(class_id: String) -> void:
	kills = 0
	parries = 0
	reflects = 0
	run_time = 0.0
	earned = 0
	floor_number = 1
	changes = []
	risky = false
	save.runs += 1
	art_start = {}
	for a in save.arts: art_start[a] = save.arts[a].level
	player = Player.new()
	add_child(player)
	player.setup(self, class_id)
	player.camera.make_current()
	load_floor()

func is_boss_floor() -> bool:
	return floor_number % 5 == 0

func load_floor() -> void:
	new_world(is_boss_floor())
	player.refresh()
	player.position = arena.start_spot() + Vector3(0, 0.1, 0)
	player.velocity = Vector3.ZERO
	player.rotation = Vector3.ZERO
	player.head.rotation = Vector3.ZERO
	player.act = "ready"
	player.dash_left = 0.0
	player.slide_left = 0.0
	player.pull = Vector3.ZERO
	player.dashes = player.max_dashes()
	player.phoenix_ready = true
	cleared = false
	plan_waves()
	wave_wait = 1.6
	hud.banner("FLOOR %d" % floor_number, region_info().name, D.WHISPERS.pick_random())
	set_mode("play")

func plan_waves() -> void:
	waves = []
	if is_boss_floor():
		waves = [[D.BOSSES[int(floor_number / 5.0 - 1) % D.BOSSES.size()]]]
		return
	var total := maxi(2, int(minf(26.0, 5.0 + floor_number * 1.1) * (1.0 + change("e_count"))))
	var pool := []
	for k in D.ENEMIES:
		var e: Dictionary = D.ENEMIES[k]
		if not e.get("boss", false) and floor_number >= e.from:
			for i in e.weight: pool.append(k)
	var parts := 1 + int(total > 5) + int(total > 12)
	for i in parts: waves.append([])
	for i in total: waves[i % parts].append(pool.pick_random())

func change(key: String) -> float:
	var sum := 0.0
	for c in changes: sum += D.CHANGES[c].mods.get(key, 0.0)
	return sum

func base_changes() -> int:
	return mini(4, 1 + int(floor_number / 6.0))

func roll_changes(count: int) -> Array:
	var pool := D.CHANGES.keys()
	pool.shuffle()
	pool = pool.filter(func(c): return c not in changes)  # always something new
	var out := []
	for c in pool:
		if out.size() >= count:
			break
		if (c == "giants" and "swarm" in out) or (c == "swarm" and "giants" in out):
			continue
		out.append(c)
	return out

func luck() -> float:
	return player.s("luck") + 0.04 * floor_number + (0.6 if risky else 0.0)

func _process(dt: float) -> void:
	if Engine.time_scale < 1.0 and Time.get_ticks_msec() >= slow_until:
		Engine.time_scale = 1.0
	if mode == "hub":
		hub_turn += dt * 0.06
		hub_camera.position = Vector3(sin(hub_turn) * 9.0, 2.2, cos(hub_turn) * 9.0)
		hub_camera.look_at(Vector3(0, 7.0, 0))

func _physics_process(dt: float) -> void:
	if Input.is_action_just_pressed("sheet") or Input.is_action_just_pressed("menu"):
		if mode == "play": set_mode("sheet")
		elif mode == "sheet": set_mode("play")
	if not playing():
		return
	run_time += dt
	for d in delayed.duplicate():
		d.time -= dt
		if d.time <= 0.0:
			delayed.erase(d)
			d.run.call()
			if not playing():
				return
	if not cleared:
		wave_wait -= dt
		if waves.is_empty():
			if enemies.is_empty():
				clear_floor()
		elif enemies.size() <= 1 and wave_wait <= 0.0:
			wave_wait = 1.0
			for kind in waves.pop_front():
				var e = spawn_enemy(kind, arena.free_spot(8.0, player.position))
				if e.boss:
					e.position = Vector3(0, 0.1, -4)
					boss = e
	find_focus()
	if focus != null and not player.bot:
		if Input.is_action_just_pressed("interact"): use(focus, 0)
		elif Input.is_action_just_pressed("interact_2"): use(focus, 1)

func clear_floor() -> void:
	cleared = true
	fx.sound("clear")
	player.heal(player.max_hp * 0.12)
	hud.banner("FLOOR CLEARED", "Two ladders come down", "")
	var boss_floor := is_boss_floor()
	var loot := []
	for i in (3 if boss_floor else 2):
		loot.append(["item", D.make_item(floor_number, luck(), "weapon" if i == 0 and floor_number == 1 else "", 2 if boss_floor and i == 0 else 0)])
	if floor_number % 2 == 1 or boss_floor:
		loot.append(["tome", D.POWERS.keys().pick_random()])
	if boss_floor:
		player.flasks += 1
	for i in loot.size():
		var at := Vector3((i - (loot.size() - 1) / 2.0) * 1.7, 0.05, 0)
		add_pickup(loot[i][0], loot[i][1], at)
	fx.sphere(Vector3(0, 1, 0), 3.0, Color(1, 0.9, 0.6))
	# base_changes() still counts for this floor, as the ladder colors need it.
	add_pickup("ladder", roll_changes(base_changes()), arena.ladder_spot(0))
	add_pickup("ladder", roll_changes(base_changes() + 1), arena.ladder_spot(1))

func add_pickup(kind: String, content, at: Vector3):
	var p = Pickup.new()
	world.add_child(p)
	p.setup(self, kind, content)
	p.position = at
	if kind != "orb":
		pickups.append(p)
	return p

func find_focus() -> void:
	focus = null
	var best := 3.0
	for p in pickups:
		var gap: Vector3 = p.position - player.position
		gap.y = 0
		if gap.length() < best and (gap.length() < 0.8 or player.flat_aim().angle_to(gap) < 0.7):
			best = gap.length()
			focus = p

func use(p, slot: int) -> void:
	## slot 1 is the second button: wear now, or replace the second power.
	match p.kind:
		"item":
			var bare: bool = not player.gear.has(p.item.slot)
			if slot == 0 and not bare:
				if player.bag.size() >= player.BAG_SIZE:
					fx.sound("deny")
					say("Your bag is full. Open it to scrap something.", Color.TOMATO)
					return
				player.bag.append(p.item)
				say("%s goes in your bag" % p.item.name, p.color)
			else:
				var old = player.equip(p.item)
				if old != null:
					if player.bag.size() < player.BAG_SIZE: player.bag.append(old)
					else: add_pickup("item", old, p.position)
				say("You wear %s" % p.item.name, p.color)
			fx.sound("pickup")
		"tome":
			player.learn(p.power, 1 if player.powers[1] == null else slot)
			fx.sound("pickup", 1.3)
		"ladder":
			next_changes = p.changes
			risky = p.changes.size() > base_changes()
			boon_offer = D.roll_boons(luck())
			fx.sound("level", 0.8)
			save.write()
			set_mode("boon")
			return
	pickups.erase(p)
	p.queue_free()
	focus = null

func scrap(i: int) -> void:
	player.gold += D.scrap_value(player.bag[i])
	player.bag.remove_at(i)
	fx.sound("block")

func take_boon(i: int) -> void:
	player.boons.append(boon_offer[i])
	player.refresh()
	climb()

func climb() -> void:
	floor_number += 1
	changes = next_changes
	save.best_floor = maxi(save.best_floor, floor_number)
	load_floor()

func temper_cost() -> int:
	return int(35 * pow(1.45, player.gear.weapon.plus))

func price(what: String) -> int:
	return {temper = temper_cost(), flask = 40 + 5 * floor_number, heal = 20 + 4 * floor_number}[what]

func buy(what: String) -> bool:
	var cost := price(what)
	if player.gold < cost or (what == "heal" and player.hp >= player.max_hp):
		fx.sound("deny")
		return false
	player.gold -= cost
	match what:
		"temper": player.gear.weapon.plus += 1
		"flask": player.flasks += 1
		"heal": player.hp = player.max_hp
	fx.sound("pickup")
	return true

func die() -> void:
	earned = floor_number * 6 + int(kills / 2.0) + int((floor_number - 1) / 5.0) * 25
	save.echoes += earned
	save.best_floor = maxi(save.best_floor, floor_number)
	save.write()
	set_mode("dead")

func train(art: String, amount: float) -> void:
	var known: int = save.techniques().size()
	if not save.train(art, amount):
		return
	fx.sound("level")
	say("%s is now level %d" % [D.ARTS[art].name, save.arts[art].level], Color.GOLD)
	if save.techniques().size() > known:
		for t in D.TECHNIQUES:
			if t[0] == art and player.s(t[4]) == 0 and save.arts[art].level >= t[1]:
				hud.banner("NEW TECHNIQUE", t[2], t[3])
	player.refresh()

func say(words: String, color := Color.WHITE) -> void:
	hud.say(words, color)

# --- Combat services ---

func ray(from: Vector3, to: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))

func clear_path(from: Vector3, to: Vector3) -> bool:
	return ray(from, to).is_empty()

func may_attack() -> bool:
	## Only a few enemies attack at once, so that crowds stay readable.
	var busy := 0
	for e in enemies:
		if e.state in ["windup", "lunge"] and e.attack not in e.KEEP_AWAY: busy += 1
	return busy < 2 + int(floor_number / 5.0)

func spawn_enemy(kind: String, at: Vector3):
	var e = Enemy.new()
	e.position = at
	world.add_child(e)
	var chance := 0.0 if floor_number < 3 else minf(0.35, 0.04 + 0.012 * floor_number)
	e.setup(self, kind, randf() < chance and not D.ENEMIES[kind].get("boss", false) and kind != "wisp")
	enemies.append(e)
	fx.burst(at + Vector3.UP * 0.3, Color(0.5, 0.4, 0.7), 10, 3.0)
	return e

func hurt_enemy(e, power: float, kind: String, poise: float, element := "") -> void:
	## kind: blade, power, summon, echo (bonus damage that triggers nothing), tick.
	if e.dead or player == null:
		return
	e.hurt_time = 4.0
	var hot := kind in ["blade", "power"]
	if hot and e.shielded_from(player.position):
		if poise >= 3.0:
			e.break_shield()
			power *= 0.5
		else:
			power *= 0.1
			poise = 0.0
			element = ""
			fx.sound("block", 1.3)
			fx.burst(e.middle(), Color(0.8, 0.85, 1), 6)
	var crit: bool = hot and randf() < 0.05 + player.s("crit")
	if crit: power *= 1.6 + player.s("crit_damage")
	if element != "" and e.element != "":
		if e.element == element: power *= 0.5
		elif D.ELEMENTS[element].against == e.element: power *= 1.5
	if e.exposed_left > 0.0: power *= 1.4
	if e.state in ["stagger", "air"] and kind != "tick": power *= 1.35
	if e.brittle_left > 0.0 and poise >= 3.0:
		power *= 3.0
		e.brittle_left = 0.0
		if e.state == "frozen": e.timer = 0.0
		fx.sound("ice", 0.7)
		fx.burst(e.middle(), Color(0.7, 1, 0.95), 24, 7.0)
	power *= randf_range(0.92, 1.08)
	e.hp -= power
	if kind != "tick": e.flash = 0.07
	if e.state == "air" and kind == "blade":
		e.velocity.y = maxf(e.velocity.y, 3.2)
		e.timer = maxf(e.timer, 0.35)
	var away: Vector3 = e.position - player.position
	away.y = 0
	if kind not in ["summon", "tick"] and e.state != "air":
		e.knock += away.normalized() * poise * (0.4 if e.boss else 1.8)
	var color := Color(1, 0.8, 0.2) if crit else (Color(0.6, 1, 0.8) if kind == "summon" else Color.WHITE)
	if element != "" and not crit: color = D.ELEMENTS[element].color.lightened(0.25)
	fx.number(e.position + Vector3(0, e.height, 0), str(maxi(1, roundi(power))), color, crit)
	match kind:
		"blade":
			fx.sound("crit" if crit else "hit")
			fx.burst(e.middle(), Color(1, 0.35, 0.25) if element == "" else color, 12 if crit else 7)
			player.heal(minf(power, e.max_hp) * player.s("leech"))
			train("blade", 1.5)
			if e.status.has("storm"): arc_from(e, power * 0.35)
			if crit and player.s("wolf_crit") > 0 and randf() < 0.2:
				summon("wolf", 1)
		"power": train("sorcery", 2.0)
		"summon": train("calling", 1.0)
	if e.hp <= 0.0:
		kill_enemy(e, kind)
		return
	if poise > 0.0: e.lose_poise(poise)
	if kind != "tick": e.apply_element(element)

func arc_from(e, power: float) -> void:
	## Shocked enemies pass part of each cut to the nearest other one.
	var best = null
	var near := 7.0
	for o in enemies:
		var d: float = o.position.distance_to(e.position)
		if o != e and not o.dead and d < near:
			near = d
			best = o
	if best != null:
		fx.bolt(e.middle(), best.middle(), D.ELEMENTS.storm.color)
		hurt_enemy(best, power, "echo", 0.0)

func react(e, a: String, b: String) -> void:
	## Two elements meeting on one enemy.
	var key := D.reaction_key(a, b)
	var info: Dictionary = D.REACTIONS[key]
	var at: Vector3 = e.position
	var power: float = player.magic_power()
	fx.number(e.middle() + Vector3.UP * 0.8, info.name, info.color, true)
	fx.burst(e.middle(), info.color, 24, 8.0)
	reactions_seen[key] = true
	train("sorcery", 5.0)
	match key:
		"fire+frost":
			fx.sound("ice", 0.8)
			hurt_enemy(e, power * 2.4, "echo", 6.0)
		"fire+venom":
			fx.sphere(at + Vector3.UP, 4.5, info.color)
			fx.sound("boom")
			blast(at, 4.5, power * 1.6, "echo", 2.0)
		"fire+storm":
			fx.sphere(at + Vector3.UP, 3.5, info.color)
			fx.sound("boom", 1.3)
			for o in blast(at, 3.5, power * 1.0, "echo", 2.0):
				o.launch(9.0)
		"frost+storm":
			fx.sound("zap", 0.7)
			e.exposed_left = 6.0
			hurt_enemy(e, power * 0.8, "echo", 1.0)
		"frost+venom":
			fx.sound("ice")
			e.freeze(2.6)
		"storm+venom":
			fx.sound("zap")
			for o in enemies.duplicate():
				if o != e and not o.dead and o.position.distance_to(at) < 7.5:
					fx.bolt(e.middle(), o.middle(), info.color)
					for el in [a, b]:
						if el != o.element: o.status[el] = o.STATUS_TIME
					hurt_enemy(o, power * 0.7, "echo", 1.0)

func kill_enemy(e, by: String) -> void:
	if e.dead:
		return
	e.dead = true
	enemies.erase(e)
	e.collision_layer = 0
	e.queue_free()
	fx.sound("die")
	fx.burst(e.middle(), e.info.color.lightened(0.4), 26, 7.0)
	if e == boss:
		boss = null
		hit_stop(0.35)
		say("%s falls." % e.title, Color.GOLD)
	if by == "none":
		return
	kills += 1
	player.gold += int(ceil(e.info.gold * (1.0 + 0.1 * floor_number) * (2.0 if e.elite else 1.0) * (1.0 + player.s("gold"))))
	if by == "power" and player.s("overflow") > 0:
		for p in player.powers:
			if p != null: p.wait = minf(p.wait, 0.4)
	var at: Vector3 = Vector3(e.position.x, 0.05, e.position.z)
	if e.elite or randf() < 0.07 * (1.0 + player.s("luck") * 0.5):
		add_pickup("item", D.make_item(floor_number, luck(), "", 1 if e.elite else 0), at)
	elif randf() < 0.14:
		add_pickup("orb", null, at)
	if player.s("kill_blast") > 0:
		fx.sphere(e.middle(), 3.0, Color.ORANGE)
		blast(at, 3.0, player.magic_power(), "echo", 1.0)
	if change("w_raise") > 0 and randf() < change("w_raise") and summons.size() < 8:
		summon("wolf", 1, at)
	if change("w_volatile") > 0:
		var hurt: float = e.damage * 1.2
		fx.sphere(at + Vector3.UP * 0.2, 1.2, Color.RED, 0.6)
		delayed.append({time = 0.6, run = func():
			fx.sphere(at, 3.0, Color(1, 0.4, 0.1))
			fx.sound("boom")
			blast(at, 3.0, player.magic_power(), "echo", 1.0)
			if player.position.distance_to(at) < 3.0: player.take_hit(hurt, at, false)})

func blast(at: Vector3, reach: float, power: float, kind: String, poise: float, element := "") -> Array:
	var hits := []
	for e in enemies.duplicate():
		if not e.dead and Vector2(e.position.x - at.x, e.position.z - at.z).length() < reach + e.radius:
			hits.append(e)
			hurt_enemy(e, power, kind, poise, element)
	return hits

func lightning(from: Vector3, power: float, count: int, kind: String, aim = null, element := "") -> void:
	fx.sound("zap")
	var done := []
	var at := from
	for i in count:
		var best = null
		var score := 14.0 if i == 0 else 8.0
		for e in enemies:
			if e in done or e.dead:
				continue
			var d: float = at.distance_to(e.middle())
			if i == 0 and aim != null:
				var angle: float = aim.angle_to(e.middle() - at)
				if angle > 0.7 or not clear_path(at, e.middle()):
					continue
				d *= 0.4 + angle
			if d < score:
				score = d
				best = e
		if best == null:
			break
		done.append(best)
		fx.bolt(at, best.middle(), Color(0.75, 0.8, 1))
		at = best.middle()
	for e in done: hurt_enemy(e, power, kind, 1.5, element)

func shoot(from_body, kind: String, at: Vector3, way: Vector3, power: float, element: String) -> void:
	var shot = Shot.new()
	world.add_child(shot)
	shot.position = at
	shot.setup(self, from_body, kind, way, power, element)
	shots.append(shot)

func meteor(at: Vector3, power: float) -> void:
	var rock := Fx.mesh(Fx.ball(0.9), Fx.glow(Color(1, 0.35, 0.1), 4.0), at + Vector3(4, 26, 0))
	world.add_child(rock)
	rock.create_tween().tween_property(rock, "position", at, 0.9).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	delayed.append({time = 0.9, run = func():
		rock.queue_free()
		fx.sphere(at, 5.0, Color(1, 0.4, 0.1), 0.5)
		fx.sound("boom", 0.8)
		player.add_shake(0.14)
		blast(at, 5.0, power, "power", 5.0, "fire")})

func shockwave(at: Vector3, power: float) -> void:
	var w = Shockwave.new()
	w.game = self
	w.power = power
	world.add_child(w)
	w.position = Vector3(at.x, 0, at.z)
	fx.sound("boom", 0.8)

func summon(kind: String, level: int, at = null) -> void:
	if summons.size() >= 10:
		lose_summon(summons[0])
	var s = Summon.new()
	world.add_child(s)
	s.setup(self, kind, level)
	s.position = at if at != null else player.position + Vector3(randf_range(-1, 1), 0.2, randf_range(-1, 1))
	summons.append(s)
	fx.burst(s.position + Vector3.UP, s.info.color)

func lose_summon(s) -> void:
	summons.erase(s)
	fx.burst(s.position + Vector3.UP, s.info.color)
	s.queue_free()

func hit_stop(seconds: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	Engine.time_scale = 0.05
	slow_until = maxi(slow_until, Time.get_ticks_msec() + int(seconds * 1000))
