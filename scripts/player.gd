extends CharacterBody3D
## First-person swordsman: movement, cuts, guard, powers and gear.

const D := preload("res://scripts/data.gd")
const Fx := preload("res://scripts/fx.gd")
const Models := preload("res://scripts/models.gd")
const Look := preload("res://scripts/look.gd")
const Doll := preload("res://scripts/doll.gd")
const Holds := preload("res://scripts/holds.gd")
const Pickup := preload("res://scripts/pickup.gd")
const Limb := preload("res://scripts/limb.gd")

# --- Movement feel: change these first ---
const RUN := 8.4
const JUMP := 7.4
const GRAVITY := 20.0
const COYOTE := 0.12          # still jump this long after leaving the ground
const BUFFER := 0.14          # a press this early still counts
const DASH_SPEED := 24.0
const DASH_TIME := 0.17
const DASH_RECHARGE := 1.5
const SPRINT := 1.5           # times the running speed
const PLUNGE_WAIT := 4.0      # seconds between ground pounds
const WALL_KICK := 9.5        # once in the air, then not again until you land
const CEILING := 6.4          # feet never rise higher than this above the floor below, whatever lifts them

# --- Combat feel ---
const PARRY_TIME := 0.24
const CHARGE_TIME := 0.5      # hold attack this long for a charged cut
const STAMINA_BACK := 34.0
const IMBUE_TIME := 12.0
const BAG_SIZE := 30

# Every sword move. poise 3 or more counts as heavy: it breaks shields.
const MOVES := {
	right = {power = 1.0, reach = 1.0, arc = 1.0, poise = 1.0, time = 1.0, tilt = 0.3, back = true},
	left = {power = 1.0, reach = 1.0, arc = 1.0, poise = 1.0, time = 1.0, tilt = -0.3, back = false},
	down = {power = 1.5, reach = 1.0, arc = 1.0, poise = 3.0, time = 1.25, tilt = 1.45, back = true},
	charged = {power = 2.8, reach = 1.25, arc = 1.0, poise = 4.0, time = 1.25, tilt = 1.1, back = true},
	thrust = {power = 1.7, reach = 1.7, arc = 0.45, poise = 3.0, time = 1.0, tilt = 0.0, back = true},
	riser = {power = 1.3, reach = 1.15, arc = 0.8, poise = 3.0, time = 1.1, tilt = -1.35, back = false, launch = 8.5},
	stab = {power = 1.0, reach = 1.1, arc = 0.8, poise = 1.0, time = 1.0, tilt = 0.0, back = true},
	spin = {power = 1.35, reach = 1.05, arc = 9.0, poise = 3.0, time = 1.2, tilt = 0.1, back = true, turn = true},
}

var game
var held: Node3D          # the weapon, which can turn in the hand
var held_left: Node3D
var first_cast := true    # and for the Last Page
var ribbon := false       # you dodged, and the next cut is stronger
var ribbon_cut := false
var decoy_wait := 0.0
var limbs := [null, null]   # your right and left arm, seen from your own eyes
var ladder := {}          # while you climb: {node, from, side, time, high, last}
var comet := {}           # while you fly: {from, to, time, long, hits, land}
var rush_view := 0.0      # widens the view for a moment
var head: Node3D
var camera: Camera3D
var arm: Node3D
var grip: Node3D
var off_arm: Node3D       # what your left hand holds
var doll
var third := false        # seen from behind
var orbiters: Node3D
var blade_material: StandardMaterial3D
var blade_light: OmniLight3D

var stats := {}
var gear := {}        # slot: item, see D.SLOTS
var bag := []         # items carried but not worn
var relics := {}      # id: how many
var runes := []       # ids not yet in a power
var book := []        # powers you own that are on no button, in the same form as below
var set_count := {}
var powers := [null, null, null, null]  # {id, level, wait, runes}
var hp := 100.0
var max_hp := 100.0
var mana := 60.0
var max_mana := 60.0
var stamina := 100.0
var wounds := 0.0   # health that relics and life steal cannot bring back
var flasks := 2
var gold := 0

var blade_element := ""
var blade_time := 0.0

var act := "ready"    # ready, cut, charge, guard, plunge
var act_time := 0.0
var cut_length := 0.5
var move_name := "right"
var chain := 0
var chain_time := 0.0
var cut_hits := []
var off_cut := false  # the left hand makes this cut
var landed := false    # this cut has hit somebody
var stabbed := false  # an off-hand dagger has followed up
var step_left := 0.0  # until the next footstep
var cuts_landed := 0
var rush := 0.0       # kills since you were last hit, up to 10
var flow := 0.0       # cuts since you were last hit
var queued := 0.0     # an attack pressed a little early
var holding := false
var guarding := false
var parry_left := 0.0
var parry_wait := 0.0
var riposte_left := 0.0
var hurt_safe := 0.0
var phoenix_left := 0
var halo_wait := 0.0
var drain_left := 0.0     # how much life steal may still heal, refills each second
var cry_left := 0.0       # War Cry
var orbit_beat := 0.0
var safe_spot := Vector3.ZERO
var safe_wait := 0.0
var pose_from: Array = Holds.REST.sword

var dashes := 2.0     # fractions are recharge progress
var dash_left := 0.0
var dash_after := 0.0 # a cut in this window becomes a thrust
var dash_dir := Vector3.ZERO
var dodge_paid := false
var sprinting := false
var sprint_time := 0.0
var still_time := 0.0
var plunge_wait := 0.0
var plunge_from := 0.0
var air_jumps := 1
var air_time := 0.0
var jump_early := 0.0
var wall_kicked := false
var pull := Vector3.ZERO    # the small step toward an enemy while cutting
var bob := 0.0
var shake := 0.0
var kick := Vector2.ZERO
var dip := 0.0

var bot := false
var wish := Vector2.ZERO  # x right, y forward

func setup(new_game) -> void:
	game = new_game
	collision_layer = 2
	collision_mask = 1 | 4
	platform_floor_layers = 1
	wall_min_slide_angle = 0.0  # never stop dead against a wall  # never ride on other fighters
	floor_block_on_wall = false
	platform_wall_layers = 0
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.8
	shape.shape = cap
	shape.position.y = 0.9
	add_child(shape)
	head = Node3D.new()
	head.position.y = 1.62
	add_child(head)
	camera = Camera3D.new()
	camera.fov = 84
	camera.near = 0.03
	head.add_child(camera)
	var lamp := OmniLight3D.new()
	lamp.omni_range = 11
	lamp.light_energy = 0.7
	lamp.light_color = Color(1, 0.9, 0.75)
	head.add_child(lamp)
	Fx.add_ink(camera)
	grip = Node3D.new()  # where your hands are when seen from behind: lower than before the eyes
	grip.position = Vector3(0.0, -0.2, 0.14)
	head.add_child(grip)
	arm = Node3D.new()
	camera.add_child(arm)
	off_arm = Node3D.new()
	camera.add_child(off_arm)
	doll = Doll.new()
	doll.visible = false
	add_child(doll)
	orbiters = Node3D.new()
	orbiters.position.y = 1.0
	add_child(orbiters)
	blade_light = OmniLight3D.new()
	blade_light.omni_range = 6
	blade_light.light_energy = 0.0
	blade_light.position = Vector3(0.3, -0.1, -1.0)
	camera.add_child(blade_light)
	begin_again()
	arm.position = Holds.REST.sword[0]  # or the first picture is taken from inside the sword
	arm.rotation_degrees = Holds.REST.sword[1]
	pose_left(1.0, Vector3.ZERO)
	pose_hands()

func begin_again() -> void:
	## As everybody starts: a plain sword, one power, two flasks.
	gear = {weapon = D.make_item(1, 0.0, "weapon", 0, D.START.weapon, 0)}
	bag = []
	relics = {}
	runes = []
	book = []
	powers = [{id = D.START.power, level = 1, wait = 0.0, runes = []}, null, null, null]
	gold = 0
	wounds = 0.0
	refresh()
	hp = max_hp
	mana = max_mana
	flasks = 2 + int(s("flasks"))
	dashes = max_dashes()
	redress()

# --- Stats ---

func s(key: String) -> float:
	## What a stat is worth. High sums are worth less than they say, see D.SOFT.
	return D.soft(key, stats.get(key, 0.0))

func sources() -> Array:
	## Everything that gives you something, or takes it: [name, icon, mods]. The character page shows these.
	var out: Array = game.save.sources()
	out.append(["Where you come from", "swordsman", D.START.mods])
	set_count = {}
	for slot in gear:
		var it: Dictionary = gear[slot]
		var gives := {}
		for k in it.mods:  # tempering also raises what armor and jewels give
			gives[k] = it.mods[k] * (1.0 + 0.08 * it.plus if D.STATS.has(k) else 1.0) * (1.0 - 0.15 * it.get("rust", 0))
		out.append([it.name, D.item_icon(it), gives])
		if it.style != "": set_count[it.style] = set_count.get(it.style, 0) + 1
	if game.deep.broke("every_color"): for id in set_count: set_count[id] += 2
	for id in set_count:
		if set_count[id] >= 2: out.append([D.SETS[id].name + ", 2 pieces", "armor", D.SETS[id].two])
		if set_count[id] >= 4: out.append([D.SETS[id].name + ", 4 pieces", "armor", D.SETS[id].four])
	for id in relics: out.append([D.RELICS[id].name + (" x%d" % relics[id] if relics[id] > 1 else ""), "@relic/" + id, D.times(D.RELICS[id].mods, game.deep.count_of(id, relics[id], relics))])
	out += game.burden_sources()
	if out.any(func(x): return x[2].has("ponderous")): out.append(["Ponderous", "heavy_rune", {damage = D.UNIQUES.ponderous.more, speed = -D.UNIQUES.ponderous.slower}])
	if rush > 0 and out.any(func(x): return x[2].has("rush")): out.append(["Bloodrush, %d kills" % int(rush), "speed", {speed = D.UNIQUES.rush.each * rush}])
	if cry_left > 0.0: out.append(["War Cry", "war_cry", {damage = 0.4, speed = 0.4, move = 0.15}])
	return out

func refresh() -> void:
	stats = {}
	for x in sources(): add_up(x[2])
	var part := hp / max_hp
	var hurt := wounds / max_hp
	max_hp = maxf(20.0, (100.0 + s("health") + 4.0 * game.known() * s("r_tooth")) * (1.0 + s("health_pct")) * (1.0 - s("health_cut")))
	hp = minf(max_hp, part * max_hp)
	wounds = hurt * max_hp
	max_mana = 60.0 + s("mana")
	mana = minf(mana, max_mana)
	arrange_orbit()

func add_up(mods: Dictionary) -> void:
	for k in mods: stats[k] = stats.get(k, 0.0) + mods[k]

func add_relic(id: String, count := 1) -> void:
	relics[id] = relics.get(id, 0) + count
	if relics[id] <= 0: relics.erase(id)
	refresh()
	if doll.visible: redress()

func drain(amount: float) -> void:
	## Life steal gives at most a twentieth of your health each second.
	amount = minf(amount, drain_left)
	drain_left -= amount
	heal(amount)

func area() -> float:
	return 1.0 + s("area")

func cut_reach() -> float:
	return weapon().reach * (1.0 + 0.3 * s("area") + D.UNIQUES.giant_blade.reach * s("giant_blade"))

func weapon() -> Dictionary:
	return D.WEAPONS[gear.weapon.type]

func weapon_damage() -> float:
	return gear.weapon.damage * (1.0 + 0.08 * gear.weapon.plus) * (1.0 - 0.15 * gear.weapon.get("rust", 0))

func cut_power() -> float:
	return weapon_damage() * (1.0 + s("damage") + might()) * (1.0 + D.UNIQUES.air_king.more if s("air_king") > 0 and air_time > 0.1 else 1.0)

func might() -> float:
	## Damage from relics and legends that depends on the moment.
	var extra: float = D.UNIQUES.glass_heart.more * s("glass_heart")
	if hp < max_hp * 0.5: extra += 0.3 * s("r_mask")
	if s("last_stand") > 0 and hp < max_hp * D.UNIQUES.last_stand.below: extra += D.UNIQUES.last_stand.more
	if s("rooted") > 0 and Vector2(velocity.x, velocity.z).length() < 1.0: extra += D.UNIQUES.rooted.more
	if s("gallop") > 0 and (sprint_time > 0.3 and (sprinting or move_name == "riser") or dash_after > 0.0 or move_name == "thrust"): extra += D.UNIQUES.gallop.more
	if s("flow") > 0: extra += minf(D.UNIQUES.flow.most, flow * D.UNIQUES.flow.each)
	if air_time > 0.1: extra += 0.25 * s("r_fish")
	extra += minf(0.5 * s("r_purse"), gold * 0.00025 * s("r_purse"))
	if s("gold_blade") > 0: extra += minf(D.UNIQUES.gold_blade.most, gold * 0.01 / D.UNIQUES.gold_blade.gold)
	extra += 0.04 * game.known() * s("r_tooth")
	if game.deep.broke("wages"): extra += wounds / max_hp
	return extra if extra <= 0.8 else 0.8 + 0.7 * log(1.0 + (extra - 0.8) / 0.7)

func magic_power() -> float:
	# Based on item level rather than weapon type, so slow swords gain no edge.
	return 14.0 * D.item_growth(gear.weapon.level) * D.RARITIES[gear.weapon.rarity].power * (1.0 + 0.08 * gear.weapon.plus) * (1.0 + s("spell") + (s("damage") + might()) * 0.4)

func slot_for(item: Dictionary) -> String:
	## Where an item would go. A second ring fills the free finger, or replaces the weaker one.
	if item.slot != "ring" or not gear.has("ring"): return item.slot
	if not gear.has("ring2"): return "ring2"
	return "ring" if D.item_worth(gear.ring) < D.item_worth(gear.ring2) else "ring2"

func rival(item: Dictionary) -> Variant:
	## What this item would replace, or null.
	if item in gear.values(): return item
	return gear.get(slot_for(item))

func equip(item: Dictionary) -> Variant:
	## Wears an item. Returns what was worn before.
	var slot := slot_for(item)
	var old = gear.get(slot)
	gear[slot] = item
	if item.style != "": game.save.found_style(item.style)
	refresh()
	redress()
	return old

func take_off(slot: String) -> bool:
	if slot == "weapon" or not gear.has(slot) or bag.size() >= BAG_SIZE: return false
	bag.append(gear[slot])
	gear.erase(slot)
	refresh()
	redress()
	return true

func equip_from_bag(i: int) -> void:
	var item: Dictionary = bag[i]
	bag.remove_at(i)
	var old = equip(item)
	if old != null: bag.insert(i, old)

func max_dashes() -> float:
	return maxf(1.0, 2.0 + s("more_dash"))

func redress() -> void:
	## Rebuilds everything you can see of yourself.
	for c in arm.get_children() + off_arm.get_children(): c.queue_free()
	blade_material = Look.blade_skin(gear.weapon)
	held = Look.weapon(gear.weapon, blade_material)
	held.scale = Vector3.ONE * (1.4 if s("giant_blade") > 0 else 1.0)
	held.position.z = Holds.SHIFT.get(D.form(gear.weapon.type), 0.0)
	arm.add_child(held)
	var look: Dictionary = game.save.look
	var g: Array = Doll.worn(gear, look, "gloves")
	for i in 2:
		if limbs[i] != null: limbs[i].queue_free()
		limbs[i] = null
		if third: continue  # seen from behind, the body has its own hands
		var colors := {skin = Models.paint(Doll.SKIN[look.skin])}
		if g: colors = {main = Models.paint(g[1]), main2 = Models.paint(g[1].darkened(0.3)), accent = Models.paint(g[2]), gem = Fx.glow(g[2].lightened(0.3), 1.2)}
		limbs[i] = Limb.new()
		camera.add_child(limbs[i])
		limbs[i].build(1.0 - 2.0 * i, not g.is_empty(), colors)
	held_left = null
	if Doll.twin(gear) or gear.has("offhand") and not Doll.full(gear):
		var left := Doll.left_hold(gear, blade_material)
		if "game" in left: left.game = game
		off_arm.add_child(left)
		if Doll.twin(gear): held_left = left
	for part in arm.find_children("*", "MeshInstance3D", true, false) + off_arm.find_children("*", "MeshInstance3D", true, false):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	doll.dress(gear, look, relics, true)
	pose_hands()  # or the new arms lie in front of your eyes for a moment

func two_handed() -> bool:
	return Doll.full(gear) and not Doll.twin(gear) or D.form(gear.weapon.type) in Holds.BOTH_IF_FREE and not gear.has("offhand")

func set_view(behind: bool) -> void:
	third = behind
	doll.visible = third
	for a in [arm, off_arm]: a.reparent(grip if third else camera, false)
	redress()

func arrange_orbit() -> void:
	var count := mini(12, int(s("r_orbit") + D.UNIQUES.orbit_two.blades * s("orbit_two")))
	if orbiters.get_child_count() == count: return
	for c in orbiters.get_children(): c.free()
	for i in count:
		var holder := Node3D.new()
		holder.rotation.y = TAU * i / count
		orbiters.add_child(holder)
		holder.add_child(Look.board(Look.pts([0, 0.5, 0.1, 0.1, 0.03, -0.2, -0.03, -0.2, -0.1, 0.1]), 0.05, Color(0.6, 0.95, 1), Vector3(0, 0, -2.0), Vector3(PI / 2, PI / 2, 0), 0.5))

# --- Input ---

func _unhandled_input(event: InputEvent) -> void:
	if bot or not game.playing():
		return
	if event is InputEventMouseMotion:
		var turn: Vector2 = event.relative * 0.0022 * game.settings.sensitivity
		rotation.y -= turn.x
		head.rotation.x = clampf(head.rotation.x - turn.y, -1.5, 1.5)

func _process(dt: float) -> void:
	# Right stick. Small tilts turn slowly, so fine aim is possible.
	if bot or not game.playing():
		return
	var stick := Input.get_vector("look_left", "look_right", "look_up", "look_down", 0.14)
	if stick == Vector2.ZERO:
		return
	stick = stick.normalized() * pow(stick.length(), 1.7) * game.settings.stick_speed * dt
	if aiming_at_enemy():
		stick *= 0.6
	rotation.y -= stick.x * 3.9
	head.rotation.x = clampf(head.rotation.x - stick.y * 2.6, -1.5, 1.5)

func aiming_at_enemy() -> bool:
	for e in game.enemies:
		var gap: Vector3 = e.middle() - eye()
		if gap.length() < 18.0 and aim().angle_to(gap) < atan2(e.radius + 0.3, gap.length()):
			return true
	return false

func read_buttons() -> void:
	wish = Input.get_vector("left", "right", "back", "forward")
	if Input.is_action_just_pressed("jump"): jump()
	if Input.is_action_just_pressed("dash"): dash()
	if Input.is_action_just_pressed("sprint"): sprint()
	if Input.is_action_just_pressed("attack"): press_attack()
	holding = Input.is_action_pressed("attack")
	guarding = Input.is_action_pressed("guard")
	if Input.is_action_just_pressed("guard"): press_guard()
	if Input.is_action_just_pressed("power_1"): cast(0)
	if Input.is_action_just_pressed("power_2"): cast(1)
	if Input.is_action_just_pressed("power_3"): cast(2)
	if Input.is_action_just_pressed("power_4"): cast(3)
	if Input.is_action_just_pressed("view"): set_view(not third)
	if game.deep.price() == "open_guard": guarding = false
	if Input.is_action_just_pressed("domain") or (guarding and Input.is_action_just_pressed("flask") and game.deep.ready_to_open()): game.deep.open_domain()
	elif Input.is_action_just_pressed("flask"): drink()

func aim() -> Vector3:
	var ahead := -camera.global_basis.z
	if not third: return ahead
	# From behind, aim at whatever is under the crosshair.
	var hit: Dictionary = game.ray(camera.global_position + ahead * 3.4, camera.global_position + ahead * 40.0)
	return ((hit.position if hit else camera.global_position + ahead * 40.0) - eye()).normalized()

func flat_aim() -> Vector3:
	return -global_basis.z

func eye() -> Vector3:
	return head.global_position

func body_middle() -> Vector3:
	return position + Vector3.UP * 0.95

func body_half() -> float:
	return 1.05

func wish_dir() -> Vector3:
	return (global_basis.x * wish.x - global_basis.z * wish.y).limit_length(1.0)

func press_attack() -> void:
	holding = true
	if act in ["ready", "guard"]: start_cut()
	else: queued = 0.3

func press_guard() -> void:
	if game.deep.price() == "open_guard":
		game.fx.sound("deny")
		return
	guarding = true
	if act == "charge":
		act = "ready"
	if parry_wait <= 0.0:
		parry_left = PARRY_TIME * (1.0 + s("parry"))
		parry_wait = 0.45

func drink() -> void:
	if s("w_dry") > 0:
		game.fx.sound("deny")
		game.say("The flask is dry on this floor", Color.TOMATO)
		return
	if flasks > 0 and hp < max_hp:
		flasks -= 1
		heal(max_hp * 0.4 * maxf(0.2, 1.0 + s("flask")), true)
		if s("r_bread") > 0:
			mana = max_mana
			stamina = 100.0
		if s("drunk") > 0:
			cry_left = maxf(cry_left, 8.0)
			refresh()
		game.fx.sound("drink")

const WOUND := 0.6   # this part of every hit stays

func heal(amount: float, deep := false) -> void:
	## Relics, life steal and powers only heal up to your wounds. Flasks, orbs, bosses and
	## climbing are deep: they close wounds too.
	if s("w_thin") > 0: amount *= 0.5
	amount = game.deep.healing(amount, deep)
	if deep: wounds = maxf(0.0, wounds - amount)
	hp = maxf(hp, minf(max_hp - wounds, hp + amount))

# --- Movement ---

func jump() -> void:
	jump_early = BUFFER
	try_jump()

func try_jump() -> void:
	if jump_early <= 0.0:
		return
	if is_on_floor() or air_time < COYOTE:
		velocity.y = JUMP
		air_time = 1.0
		game.fx.sound("jump")
	elif is_on_wall_only() and not wall_kicked and position.y - game.arena.ground_y(position) < 3.6:
		wall_kicked = true
		velocity = get_wall_normal() * WALL_KICK + wish_dir() * 4.0
		velocity.y = JUMP * 0.85
		game.fx.sound("dash", 0.8)
	elif air_jumps > 0:
		air_jumps -= 1
		if s("r_frog") > 0:
			game.fx.sphere(position, 3.2 * area(), Color(0.45, 0.9, 0.4))
			game.blast(position, 3.2 * area(), cut_power() * 0.45 * s("r_frog"), "echo", 2.0)
		velocity.y = JUMP * 0.95
		var flat := Vector2(velocity.x, velocity.z).length()
		if wish != Vector2.ZERO:  # a second jump can change direction
			var way := wish_dir().normalized() * maxf(flat, RUN)
			velocity.x = way.x
			velocity.z = way.z
		game.fx.sound("dash", 1.4)
		game.fx.burst(position, Color.WHITE, 8, 3.0)
	else:
		return
	jump_early = 0.0
	game.deep.deed("jump")

func dash() -> void:
	if dashes < 1.0 or dash_left > 0.0:
		return
	if game.deep.price() == "rooted":
		game.fx.sound("deny")
		return
	dashes -= 1.0
	dash_left = DASH_TIME
	dash_after = DASH_TIME + 0.15
	dodge_paid = false
	dash_dir = wish_dir().normalized() if wish != Vector2.ZERO else flat_aim()
	if act in ["cut", "charge"]:
		act = "ready"
	game.fx.sound("dash")
	game.on_dash(dash_dir)
	game.deep.deed("dash")

func sprint() -> void:
	## On the ground: start or stop sprinting. In the air: ground pound.
	if not is_on_floor():
		if act == "plunge" or air_time <= 0.1: return
		if plunge_wait > 0.0:
			game.fx.sound("deny")
			return
		act = "plunge"
		plunge_from = position.y
		plunge_wait = PLUNGE_WAIT
		velocity = flat_aim() * 5.0 + Vector3.DOWN * 24.0
		game.fx.sound("heavy")
		return
	if s("no_sprint") > 0:
		game.fx.sound("deny")
		return
	sprinting = not sprinting
	sprint_time = 0.0
	still_time = 0.0
	if sprinting: game.fx.sound("dash", 0.7)

func keep_sprinting(dt: float) -> void:
	## Lasts until you stop, back away, guard or cut.
	if not sprinting: return
	sprint_time += dt
	still_time = 0.0 if wish.length() > 0.3 and wish.y > -0.3 else still_time + dt
	if still_time > 0.2 or act in ["guard", "charge"]: sprinting = false

const CLIMB_TIME := 2.5
const CLIMB_HIGH := 10.8

func take_ladder(node) -> void:
	## Hand over hand, slowly at first, then the ladder all but pulls you up.
	act = "ready"
	sprinting = false
	comet = {}
	velocity = Vector3.ZERO
	ladder = {node = node, from = position, look = head.rotation.x, turn = rotation.y, side = 1.0 if position.z >= node.position.z else -1.0, time = 0.0, high = 0.0, last = 0}
	for sign in node.signs: sign.visible = false

func leave_ladder() -> void:
	ladder = {}
	arm.visible = true
	off_arm.visible = true

func go_up_ladder(dt: float) -> void:
	var l := ladder
	l.time += dt * (3.0 if not bot and (Input.is_action_pressed("jump") or Input.is_action_pressed("attack")) else 1.0)  # in a hurry
	hurt_safe = 1.0
	var foot: Vector3 = l.node.position + Vector3(0, 0, 0.62 * l.side)
	var there := smoothstep(0.0, 0.35, l.time)
	var t: float = clampf((l.time - 0.3) / CLIMB_TIME, 0.0, 1.0)
	l.high = CLIMB_HIGH * (0.34 * t + 0.66 * t * t * t)
	position = l.from.lerp(foot, there) + Vector3.UP * l.high
	velocity = Vector3.ZERO
	rotation.y = lerp_angle(l.turn, 0.0 if l.side > 0 else PI, there)
	head.rotation.x = lerpf(l.look, 0.3, there)
	arm.visible = there < 0.6
	off_arm.visible = arm.visible
	rush_view = 0.7 * t * t
	var rung := int(l.high / Pickup.RUNG)
	if rung > l.last:
		l.last = rung
		dip = 0.05
		game.fx.sound("step", 1.1 + 0.03 * rung)
	var glow: Color = l.node.color
	game.hud.veil = Color(glow.lerp(Color.WHITE, 0.45 if not l.node.way.hidden else -0.5).clamp(), smoothstep(0.72, 0.97, t))
	if t >= 1.0: game.climb()

func ladder_hand(right: bool) -> Vector3:
	## Where a hand is in the world. Each takes every second rung, and the two take turns.
	var l := ladder
	var first := Pickup.FIRST_RUNG + (0.0 if right else Pickup.RUNG)
	var two := Pickup.RUNG * 2.0
	var low: float = l.high + 1.12
	var next := first + two * ceilf((low - first) / two)
	var part := 1.0 - (next - low) / two   # 0 as the hand lets go of the rung below
	var move := smoothstep(0.0, 0.4, part)
	return l.node.position + Vector3((0.2 if right else -0.2) * l.side, lerpf(next - two, next, move), (0.03 + 0.14 * sin(PI * move)) * l.side)

func take_off_as_comet(power: float, size: float, element: String, color: Color) -> void:
	## You really fly: up, ahead and down again, on fire. Nothing can hit you on the way.
	var to := position + flat_aim() * blink_way(11.0)
	to.y = game.arena.ground_y(to)
	comet = {from = position, to = to, time = 0.0, long = 0.34 + 0.018 * position.distance_to(to), hits = [], power = power, size = size, element = element, color = color, last = 0.0}
	act = "ready"
	sprinting = false
	dash_left = 0.0
	velocity = Vector3.ZERO
	game.fx.sound("fire", 0.8)
	game.fx.sphere(position + Vector3.UP * 0.6, 2.2, color)
	game.rumble(0.8, 0.4, 0.3)

func fly(dt: float) -> void:
	var c := comet
	c.time += dt
	hurt_safe = maxf(hurt_safe, 0.25)
	var t: float = minf(1.0, c.time / c.long)
	var was := position
	position = c.from.lerp(c.to, t * t * (1.6 - 0.6 * t))  # slow at first, then faster and faster
	position.y += sin(PI * pow(t, 0.8)) * 1.7
	velocity = (position - was) / maxf(dt, 0.001)
	air_time = 1.0
	rush_view = 1.0
	c.last -= dt
	if c.last <= 0.0:
		c.last = 0.02
		if not third:  # tongues of fire rush past you
			var side := randf() * TAU
			game.fx.ember(eye() + aim() * randf_range(2.0, 4.5) + global_basis.x * sin(side) * 1.5 + Vector3.UP * cos(side) * 1.1, c.color.lerp(Color(1, 0.9, 0.4), randf()), randf_range(0.12, 0.26), 0.3)
		for i in 2: game.fx.ember(was + Vector3(randf_range(-0.45, 0.45), randf_range(0.2, 1.5), randf_range(-0.45, 0.45)), c.color.lerp(Color(1, 0.95, 0.6), randf() * 0.6), randf_range(0.16, 0.34))
	for e in game.enemies.duplicate():
		if e in c.hits or e.dead or e.flat_gap(self) > 1.6 + e.radius: continue
		c.hits.append(e)
		game.hurt_enemy(e, c.power * 0.8, "power", 3.0, c.element)
	if t < 1.0: return
	comet = {}
	position = c.to + Vector3.UP * 0.05
	velocity = flat_aim() * 3.0
	hurt_safe = 0.3
	dip = 0.35
	add_shake(0.2)
	game.rumble(1.0, 1.0, 0.3)
	game.hit_stop(0.06)
	game.fx.sphere(position + Vector3.UP * 0.5, 4.0 * c.size, c.color)
	game.fx.scorch(position, 3.2 * c.size, c.color)
	game.fx.burst(position + Vector3.UP * 0.4, c.color.lightened(0.3), 40, 11.0)
	game.fx.sound("slam")
	game.fx.sound("boom")
	for e in game.blast(position, 4.0 * c.size, c.power * 1.9, "power", 4.0, c.element):
		if not e.dead: e.launch(7.0)

func move(dt: float) -> void:
	if comet:
		fly(dt)
		return
	keep_sprinting(dt)
	var speed := RUN * maxf(0.4, 1.0 + s("move")) * (SPRINT if sprinting else 1.0)
	if act == "charge" or act == "guard":
		speed *= 0.65
	var target := wish_dir() * speed
	var flat := Vector3(velocity.x, 0, velocity.z)
	var grounded := is_on_floor()
	var grip := 13.0
	if s("w_ice") > 0 and grounded: grip = 2.0
	elif not grounded: grip = 1.2 if flat.length() > speed and flat.dot(target) > 0.0 else 4.5
	flat = flat.lerp(target, minf(1.0, grip * dt))
	if dash_left > 0.0:
		dash_left -= dt
		flat = dash_dir * DASH_SPEED
		velocity.y = maxf(velocity.y, 0.0)
		if dash_left <= 0.0: flat = dash_dir * speed * 1.25
	velocity.x = flat.x + pull.x
	velocity.z = flat.z + pull.z
	if act == "plunge": velocity.y = -24.0
	else: velocity.y -= GRAVITY * maxf(0.15, 1.0 + s("w_gravity")) * (0.75 if velocity.y > 0.0 else 1.0) * dt
	if position.y - game.arena.ground_y(position) > CEILING: velocity.y = minf(velocity.y, 0.0)
	var falling := velocity.y
	move_and_slide()
	velocity.x -= pull.x
	velocity.z -= pull.z
	pull = pull.lerp(Vector3.ZERO, minf(1.0, 12.0 * dt))
	if is_on_floor():
		if air_time > 0.2:
			if act != "plunge": game.fx.sound("land", 1.0 if falling < -9.0 else 1.2)
			dip = clampf(-falling * 0.012, 0.0, 0.25)
			if s("r_geta") > 0 and act != "plunge":
				game.fx.sphere(position, 3.0 * area(), Color(1, 0.7, 0.3))
				game.blast(position, 3.0 * area(), cut_power() * 0.4 * s("r_geta"), "echo", 2.0)
		air_time = 0.0
		wall_kicked = false
		air_jumps = 1 + int(s("triple_jump") + s("air_jump"))
		if act == "plunge": land_plunge()
		bob += Vector2(velocity.x, velocity.z).length() * dt
		step_left -= Vector2(velocity.x, velocity.z).length() * dt
		if step_left <= 0.0 and dash_left <= 0.0:
			step_left = 3.1 if not sprinting else 3.9
			game.fx.sound("step")
	else:
		air_time += dt
	try_jump()
	safe_wait -= dt
	if is_on_floor() and safe_wait <= 0.0 and game.arena.solid_ground(position, 1.0):
		safe_spot = position
		safe_wait = 0.3
	if position.y < game.arena.ground_y(safe_spot) - 9.0:  # fell into a chasm
		position = safe_spot + Vector3.UP * 0.5
		velocity = Vector3.ZERO
		act = "ready"
		hp = maxf(1.0, hp - max_hp * 0.12)
		hurt_safe = 1.0
		game.hud.hurt = 1.0
		game.fx.sound("hurt")

# --- Every tick ---

func _physics_process(dt: float) -> void:
	if not game.playing():
		return
	if not bot:
		read_buttons()
	parry_left -= dt
	parry_wait -= dt
	hurt_safe -= dt
	chain_time -= dt
	riposte_left -= dt
	plunge_wait -= dt
	dash_after -= dt
	jump_early -= dt
	queued -= dt
	dashes = minf(max_dashes(), dashes + dt / DASH_RECHARGE)
	mana = minf(max_mana, mana + 4.0 * (1.0 + s("mana_regen")) * dt)
	if act != "charge" and not guarding:
		stamina = minf(100.0, stamina + STAMINA_BACK * dt)
	for p in powers + book:
		if p != null: p.wait -= dt
	halo_wait -= dt
	if s("r_second") > 0: wounds = maxf(0.0, wounds - max_hp * 0.006 * s("r_second") * dt)
	if s("r_hunger") > 0 and game.room != null: hp = maxf(1.0, hp - max_hp * 0.01 * s("r_hunger") * dt)
	drain_left = minf(max_hp * 0.06, drain_left + max_hp * 0.05 * dt)
	if s("regen") > 0.0: heal(s("regen") * dt)
	if cry_left > 0.0:
		cry_left -= dt
		if cry_left <= 0.0: refresh()
	if orbiters.get_child_count() > 0:
		orbiters.rotation.y += dt * 4.5
		orbit_beat -= dt
		if orbit_beat <= 0.0:
			orbit_beat = 0.4
			game.blast(position, 2.7, cut_power() * 0.1 * orbiters.get_child_count(), "echo", 0.3)
	if blade_element != "":
		blade_time -= dt
		if blade_time <= 0.0: blade_element = ""
	if ladder: go_up_ladder(dt)
	else:
		move(dt)
		fight(dt)
	if ladder or game.playing(): pose_sword(dt)

# --- Sword ---

func fight(dt: float) -> void:
	act_time += dt
	match act:
		"ready":
			if queued > 0.0:
				queued = 0.0
				start_cut()
			elif guarding:
				act = "guard"
		"guard":
			if not guarding: act = "ready"
		"cut":
			var t := act_time / cut_length
			if t >= 0.2 and t <= 0.62: sweep()
			if t >= 0.6 and not stabbed and off_dagger(): off_stab()
			if t >= 1.0:
				act = "ready"
				chain_time = 0.45
				if holding and queued <= 0.0 and move_name != "charged":
					act = "charge"
					act_time = 0.0
		"charge":
			if not holding:
				if act_time >= CHARGE_TIME and stamina >= 15.0:
					stamina -= 15.0
					start_cut("charged")
				else:
					act = "ready"

func start_cut(forced := "") -> void:
	## What you were doing decides the move: dash = thrust, sprint = riser.
	if forced != "": move_name = forced
	elif dash_after > 0.0: move_name = "thrust"
	elif sprinting and sprint_time > 0.3 and is_on_floor(): move_name = "riser"
	else:
		var order: Array = weapon().chain
		chain = (chain + 1) % order.size() if chain_time > 0.0 else 0
		move_name = order[chain]
	var m: Dictionary = MOVES[move_name]
	sprinting = false
	if move_name == "riser":
		velocity.y = JUMP * 0.7
		air_time = 1.0
	cut_hits = []
	ribbon_cut = ribbon
	ribbon = false
	if move_name == "charged" and s("r_hook") > 0: reel_in()
	stabbed = false
	landed = false
	# Two blades take turns. Spins and charged cuts use both.
	off_cut = Doll.twin(gear) and move_name not in ["spin", "charged"] and not off_cut
	var hand := off_arm if off_cut else arm
	pose_from = [hand.position, hand.rotation_degrees]
	if off_cut: pose_from = mirror(pose_from)
	act = "cut"
	act_time = 0.0
	cut_length = weapon().time * m.time / (1.0 + maxf(-0.5, s("speed")))
	chain_time = cut_length + 0.45
	game.fx.sound("heavy" if m.poise >= 3.0 else "swing", 1.0 / weapon().size)
	step_in(m)
	var color := blade_color()
	var left := off_cut
	get_tree().create_timer(cut_length * 0.22, false).timeout.connect(func():
		if is_instance_valid(camera): game.fx.slash(head if third else camera, (m.tilt if D.form(gear.weapon.type) != "claws" or m.tilt == 0.0 else 0.95) * (-1 if left else 1), minf(PI, deg_to_rad(weapon().arc * m.arc)), cut_reach() * m.reach, color, m.back != left))
	if move_name == "charged" and s("sword_light") > 0:
		game.shoot(self, "wave", eye(), aim(), cut_power() * 1.5, blade_element)
	elif s("rune_wave") > 0 and chain == weapon().chain.size() - 1 and move_name == weapon().chain[-1]:
		game.shoot(self, "wave", eye(), aim(), cut_power() * 1.3, blade_element)
	elif s("all_wave") > 0:
		game.shoot(self, "wave", eye(), aim(), cut_power() * D.UNIQUES.all_wave.strength, blade_element)

func reel_in() -> void:
	## The fishhook: whoever stands ahead of you comes along.
	var far := 4.0 + 3.5 * s("r_hook")
	for e in game.enemies:
		var gap: Vector3 = e.position - position
		gap.y = 0
		if e.boss or e.out_of_reach() or gap.length() > far or gap.length() < 2.2 or flat_aim().angle_to(gap) > 1.0 or not game.clear_path(eye(), e.middle()): continue
		e.knock = -gap.normalized() * (gap.length() - 1.8) * 7.0 * (0.5 if e.mini else 1.0)
		game.fx.beam(eye() - Vector3.UP * 0.4, e.middle(), Color(0.8, 0.95, 1), 0.05)

func step_in(m: Dictionary) -> void:
	## Close a small gap to the enemy you are looking at.
	var best := 99.0
	for e in game.enemies:
		var gap: Vector3 = e.position - position
		gap.y = 0
		var far: float = gap.length() - e.radius
		if far > cut_reach() * m.reach * 0.7 and far < cut_reach() * m.reach + 2.5 and far < best and flat_aim().angle_to(gap) < 0.5 and game.clear_path(eye(), e.middle()):
			best = far
			pull = gap.normalized() * minf(12.0, (far - cut_reach() * m.reach * 0.6) * 12.0)

func in_reach(at: Vector3, size: float, reach: float, arc: float) -> bool:
	var gap := at - position
	gap.y = 0
	if gap.length() - size > reach: return false
	return gap.length() < size + 0.7 or rad_to_deg(flat_aim().angle_to(gap)) < arc

func sweep() -> void:
	var m: Dictionary = MOVES[move_name]
	var reach: float = cut_reach() * m.reach
	var arc: float = weapon().arc * m.arc
	if arc > 180.0 or (move_name == "down" and s("whirl") > 0): arc = 181.0
	for shot in game.shots.duplicate():
		if shot.hostile and shot.can_reflect() and shot not in cut_hits and in_reach(shot.position, 0.4, reach + 0.4, maxf(arc, 50.0)) and absf(shot.position.y - eye().y) < 1.8:
			cut_hits.append(shot)
			deflected(shot, false)
	for b in game.arena.braziers:
		if b.wait <= 0.0 and b not in cut_hits and in_reach(b.at, 0.5, reach, arc):
			cut_hits.append(b)
			b.wait = 6.0
			imbue(b.element)
			game.fx.burst(b.at + Vector3.UP * 1.3, D.ELEMENTS[b.element].color, 24, 6.0)
			game.blast(b.at, 3.5, magic_power() * 0.5, "echo", 0.0, b.element)
	for e in game.enemies.duplicate():
		if e in cut_hits or e.dead or not in_reach(e.position, e.radius, reach, arc):
			continue
		var up: float = e.position.y - position.y
		if up > 3.4 or up + e.height < -1.0 or not game.clear_path(eye(), e.middle()):
			continue
		cut_hits.append(e)
		var power: float = cut_power() * m.power
		if s("spender") > 0 and gold >= D.UNIQUES.spender.gold:
			gold -= D.UNIQUES.spender.gold
			power *= 1.0 + D.UNIQUES.spender.more
		if s("rainbow") > 0: blade_with(D.ELEMENTS.keys().pick_random())
		if riposte_left > 0.0:   # the cut after a parry, stronger still for those who learned it
			power *= 2.2 if s("riposte") > 0 else 1.5
			game.fx.number(e.middle() + Vector3.UP * 0.4, "RIPOSTE", Color(1, 0.85, 0.4))
			riposte_left = 0.0
		cuts_landed += 1
		flow += 1.0
		if s("r_metro") > 0 and cuts_landed % 5 == 0: power *= 1.0 + 0.8 * s("r_metro")
		if ribbon_cut: power *= 1.0 + 0.8 * s("r_ribbon")
		if move_name in ["charged", "thrust", "riser"]: power *= 1.0 + 0.35 * s("r_knight")
		if s("hundred") > 0 and cuts_landed % D.UNIQUES.hundred.every == 0:
			power *= D.UNIQUES.hundred.times
			game.fx.number(e.middle(), "HUNDRED", Color.GOLD, true)
		var strong: bool = m.poise >= 3.0 or s("heavy") > 0
		mana = minf(max_mana, mana + 2.0)
		add_shake(0.05 if strong else 0.025)
		game.rumble(0.3, 0.5 if strong else 0.0, 0.12 if strong else 0.06)
		game.hit_stop(0.07 if strong else 0.035)
		if not is_on_floor() and velocity.y < 2.0:
			velocity.y = 2.0  # cutting keeps you in the air
		if m.has("launch"): e.launch(m.launch)
		game.hurt_enemy(e, power, "blade", maxf(3.0, m.poise) if strong else m.poise, blade_element)
		if not landed:
			landed = true
			game.deep.deed("cut")
			if move_name == "charged": game.deep.event("charged")
			game.deep.cut_landed(e, power)
		if s("echo_cut") > 0 and not e.dead:
			game.hurt_enemy(e, power * D.UNIQUES.echo_cut.strength, "echo", 0.0, blade_element)
		if s("storm_third") > 0 and cuts_landed % D.UNIQUES.storm_third.every == 0:
			game.lightning(e.middle(), magic_power() * D.UNIQUES.storm_third.strength, 4, "echo")

func off_form() -> String:
	return D.OFFHANDS[gear.offhand.type].get("like", gear.offhand.type)

func off_dagger() -> bool:
	return gear.has("offhand") and off_form() == "dagger" and not Doll.twin(gear)

func off_stab() -> void:
	## The off-hand dagger follows every cut. It sets off nothing, like all echoes.
	stabbed = true
	game.fx.sound("swing", 1.5)
	for e in game.enemies.duplicate():
		if e.dead or not in_reach(e.position, e.radius, maxf(2.7, cut_reach() * 0.8), 45.0) or absf(e.position.y - position.y) > 3.0 or not game.clear_path(eye(), e.middle()): continue
		game.hurt_enemy(e, cut_power() * 0.25, "echo", 0.5, blade_element)
		game.fx.sound("hit", 1.3)
		return

func land_plunge() -> void:
	## An opener, not a finisher: hits harder from higher up, half as hard near the edge,
	## and sets off nothing that a cut would.
	act = "ready"
	var big := s("big_plunge") > 0
	var reach := (3.9 if big else 2.9) * minf(1.5, area())
	var power := cut_power() * clampf(0.35 + 0.2 * (plunge_from - position.y), 0.5, 1.2) * (1.25 if big else 1.0) * (1.0 + 0.4 * s("r_anchor"))
	add_shake(0.12)
	dip = 0.3
	game.fx.sound("slam")
	game.fx.sphere(position, reach, blade_color().lightened(0.3))
	for e in game.enemies.duplicate():
		var gap: float = e.flat_gap(self) - e.radius
		if e.dead or gap > reach: continue
		var close: bool = gap < reach * 0.45
		game.hurt_enemy(e, power * (1.0 if close else 0.5), "echo", 2.0 if close else 1.0, blade_element)
		if close and not e.dead: e.launch(4.0)
	game.deep.deed("pound")
	game.deep.event("pound")

func blade_with(element: String) -> void:
	## Without a word, for blades that change with every cut.
	blade_element = element
	blade_time = 1.0

func imbue(element: String) -> void:
	if element == "":
		return
	if blade_element != element:
		game.say("Your blade takes on %s" % D.ELEMENTS[element].name, D.ELEMENTS[element].color)
	blade_element = element
	blade_time = IMBUE_TIME
	game.fx.sound("cast", 0.8)

func blade_color() -> Color:
	return D.ELEMENTS[blade_element].color if blade_element != "" else D.RARITIES[gear.weapon.rarity].color

func deflected(shot, perfect: bool) -> void:
	## Sends an enemy bolt back, and catches its element on the blade.
	game.reflects += 1
	imbue(shot.element)
	shot.reflect(perfect)
	if perfect and s("split_return") > 0:
		for turn in [-0.25, 0.25]:
			game.shoot(self, "returned", shot.position, shot.way.rotated(Vector3.UP, turn), shot.power, shot.element)
	game.fx.sound("parry", 1.0 if perfect else 1.3)
	game.fx.number(shot.position, "PERFECT RETURN" if perfect else "DEFLECT", Color.GOLD if perfect else Color.WHITE, perfect)
	game.hit_stop(0.05)
	add_shake(0.04)
	game.rumble(0.7, 0.2, 0.1)
	game.train("guard", 6.0)

# --- Being hit ---

func take_hit(amount: float, from: Vector3, can_parry: bool, attacker = null) -> String:
	if hurt_safe > 0.0 or hp <= 0.0:
		return "safe"
	if dash_left > 0.0:
		if not dodge_paid:
			dodge_paid = true
			game.train("footwork", 8.0)
			game.fx.number(eye() + aim() * 2, "DODGE", Color.LIGHT_SKY_BLUE)
			if s("graceful") > 0: heal(max_hp * D.UNIQUES.graceful.heal, true)
			game.tally("dodges")
			game.deep.event("dodge")
			ribbon = s("r_ribbon") > 0
			if s("r_eye") > 0 and attacker != null and is_instance_valid(attacker) and attacker.has_method("freeze"):
				attacker.freeze(1.0 + 0.5 * s("r_eye"))
				game.fx.sound("ice", 1.3)
		return "dodged"
	var to := from - position
	to.y = 0
	var facing: bool = to.length() < 0.5 or flat_aim().angle_to(to) < deg_to_rad(75)
	if can_parry and facing and parry_left > 0.0:
		parry(attacker)
		return "parried"
	if s("r_halo") > 0 and halo_wait <= 0.0:
		halo_wait = 15.0 / (1.0 + 0.4 * (s("r_halo") - 1.0))
		hurt_safe = 0.5
		game.fx.sound("block", 1.5)
		game.fx.number(eye() + aim() * 2, "HALO", Color(1, 0.9, 0.5), true)
		game.fx.sphere(position + Vector3.UP, 7.0, Color(0.7, 0.9, 1))
		for e in game.enemies: if e.position.distance_to(position) < 7.0: e.freeze(1.5)
		return "safe"
	if s("r_umbrella") > 0 and randf() < 1.0 - pow(0.93, s("r_umbrella")):
		hurt_safe = 0.35
		game.fx.sound("block", 1.6)
		game.fx.number(eye() + aim() * 2, "UMBRELLA", Color(1, 0.8, 0.9))
		return "safe"
	stung(attacker)
	var armor := maxf(0.0, s("armor"))
	amount *= 1.0 + D.UNIQUES.glass_heart.hurt if s("glass_heart") > 0 else 1.0
	amount *= 1.0 - armor / (armor + 60.0 + 12.0 * game.floor_number)
	if game.deep.price() == "eye": amount *= 1.6
	if s("r_doll") > 0: amount = minf(amount, max_hp * 0.45 / (1.0 + 0.15 * (s("r_doll") - 1.0)))
	if can_parry and facing and guarding and stamina > 0.0:
		stamina = maxf(0.0, stamina - 25.0)
		amount *= 0.3
		game.fx.sound("block")
		game.train("guard", 1.5)
	else:
		game.fx.sound("hurt")
	if amount > max_hp * 0.2 and game.deep.shelters(): amount *= 0.3
	amount = game.deep.pain(amount)
	var was := hp
	hp -= amount
	wounds = minf(max_hp * 0.95, wounds + amount * WOUND)
	hurt_safe = 0.35
	add_shake(0.1)
	game.rumble(0.6, 0.9, 0.22)
	kick += Vector2(randf_range(-0.05, 0.05), 0.05)
	game.hud.hurt = 1.0
	if act == "charge":
		act = "ready"
	if hp <= 0.0: fall()
	elif was >= max_hp / 3.0 and hp < max_hp / 3.0: game.deep.event("brink")
	return "hit"

func fall() -> void:
	## Your health is gone. Something may still catch you.
	if hp <= 0.0:
		game.deep.owed = 0.0
		if phoenix_left > 0:
			phoenix_left -= 1
			hp = max_hp * D.UNIQUES.phoenix.heal
			wounds = minf(wounds, max_hp * 0.4)
			hurt_safe = 1.5
			game.say("The phoenix burns. You stand back up.", Color.ORANGE)
			game.fx.sphere(position + Vector3.UP, 6.0, Color.ORANGE)
			game.blast(position, 6.0, magic_power() * 3.0, "echo", 5.0)
		else:
			hp = 0.0
			game.die()

func stung(attacker) -> void:
	## What being hit sets off.
	game.dread.touched(attacker)
	game.deep.event("hurt")
	rush = 0.0
	flow = 0.0
	if s("rush") > 0: refresh()
	if game.room != null: game.room.clean = false
	if s("w_tax") > 0 and gold > 0:
		game.say("-%d gold" % ceili(gold * 0.1), Color.TOMATO)
		gold -= ceili(gold * 0.1)
	if s("thorns") > 0 and attacker != null and is_instance_valid(attacker): game.hurt_enemy(attacker, cut_power() * 0.8 * s("thorns"), "echo", 1.0)
	if s("wrath") > 0:
		game.fx.sphere(position + Vector3.UP, 5.0, Color(1, 0.4, 0.15))
		game.blast(position, 5.0, magic_power() * D.UNIQUES.wrath.strength, "echo", 4.0, "fire")

func parry(attacker) -> void:
	game.tally("parries")
	if s("answer") > 0: for p in powers: if p != null: p.wait = 0.0
	if s("bell_ring") > 0:
		game.fx.sound("parry", 0.5)
		game.fx.sphere(position + Vector3.UP, 6.0, Color(1, 0.85, 0.4))
		game.blast(position, 6.0, cut_power() * 0.3, "echo", 5.0)
	parry_left = 0.0
	parry_wait = 0.0
	hurt_safe = 0.15
	stamina = minf(100.0, stamina + 25.0)
	mana = minf(max_mana, mana + 8.0)
	riposte_left = 2.0
	game.parries += 1
	game.fx.number(eye() + aim() * 1.6, "PARRY", Color(1, 0.85, 0.4), true)
	game.fx.sound("parry")
	game.fx.burst(eye() + aim() * 0.9, Color(1, 0.85, 0.4), 22, 6.0)
	game.hit_stop(0.1)
	game.rumble(1.0, 0.4, 0.15)
	add_shake(0.06)
	game.train("guard", 10.0)
	game.deep.state.charge = minf(100.0, game.deep.state.get("charge", 0.0) + 5.0)
	game.deep.deed("parry")
	game.deep.event("parry")
	if attacker != null and is_instance_valid(attacker):
		attacker.parried()
	if s("r_squid") > 0:
		var ink := (4.0 + s("r_squid")) * area()
		game.fx.sphere(position + Vector3.UP, ink, Color(0.45, 0.4, 0.95))
		for e in game.enemies.duplicate(): if e.flat_gap(self) < ink + e.radius:
			e.apply_element("frost")
	if s("parry_nova") > 0:
		nova(magic_power() * D.UNIQUES.parry_nova.strength, 5.0 * area(), "frost")
	for i in int(3 * s("r_mirror")):
		game.shoot(self, "talisman", eye() + aim() * 0.6, aim().rotated(Vector3.UP, randf_range(-1.2, 1.2)), cut_power() * 0.6, "")

# --- Powers ---

func power_cost(p: Dictionary) -> float:
	return 0.0 if pays_blood(p) else D.POWERS[p.id].cost * (2.0 if s("w_silence") > 0 else 1.0) * rune_by(p, "cost") * (0.5 if game.deep.rule() == "mirrors" else 1.0) * game.deep.dearer()

func power_wait(p: Dictionary) -> float:
	var fast := maxf(-0.3, s("cooldown"))
	return D.POWERS[p.id].cooldown * (1.0 - fast / (0.6 + fast) * 0.85) * rune_by(p, "wait")

func rune_sum(p: Dictionary, key: String) -> float:
	## What all runes of a power give together.
	return p.runes.reduce(func(sum, r): return sum + D.RUNES[r].get(key, 0.0), 0.0)

func rune_by(p: Dictionary, key: String) -> float:
	## The same as something to multiply with. Two of a kind add up, unless they take away.
	var out := 1.0
	for i in p.runes.size():
		var v: float = D.RUNES[p.runes[i]].get(key, 0.0)
		var n: int = p.runes.count(p.runes[i])
		if v < 0.0: out *= 1.0 + v
		elif p.runes.find(p.runes[i]) == i: out *= 1.0 + v * n
	return out

func power_element(p: Dictionary) -> String:
	for id in p.runes:
		if D.RUNES[id].has("element"): return D.RUNES[id].element
	return D.POWERS[p.id].get("element", "")

func pays_blood(p: Dictionary) -> bool:
	return s("blood_mage") > 0 or p.runes.any(func(r): return D.RUNES[r].has("blood"))

func cast(slot: int, tied := false) -> bool:
	## tied: a thread of the loom casts it. It has its own waiting time then.
	var p = powers[slot]
	var free: bool = first_cast and s("r_page") > 0 and game.room != null
	if p == null or (p.wait > 0.0 and not tied) or (mana < power_cost(p) and not free) or game.deep.price() == "mute":
		if not tied: game.fx.sound("deny")
		return false
	if s("free_cast") > 0 and randf() < D.UNIQUES.free_cast.chance and not tied: p.wait = 0.2
	else:
		if not free: mana -= power_cost(p)
		if not tied: p.wait = power_wait(p) if not game.deep.broke("unfinished") else 0.25
	if pays_blood(p):
		hp = maxf(1.0, hp - max_hp * D.POWERS[p.id].cost * 0.0012)
		game.hud.hurt = maxf(game.hud.hurt, 0.3)
	game.tally("casts")
	if randf() < rune_sum(p, "ready"): p.wait = 0.2
	var element := power_element(p)
	var size: float = area() * (1.0 + rune_sum(p, "size"))
	var power: float = magic_power() * (1.0 + 0.35 * (p.level - 1)) * rune_by(p, "strength")
	if free:
		power *= 1.0 + s("r_page")
		game.fx.number(eye() + aim() * 2, "LAST PAGE", Color(0.75, 0.6, 1), true)
	first_cast = false
	power *= 1.0 + D.UNIQUES.blood_mage.more if s("blood_mage") > 0 else 1.0
	for i in int(rune_sum(p, "waves")): game.shoot(self, "wave", eye(), aim(), cut_power() * 1.0, blade_element)
	heal(max_hp * rune_sum(p, "heal"))
	var times: int = 1 + int(rune_sum(p, "casts"))
	for id in p.runes:
		if D.RUNES[id].has("share"):
			power *= D.RUNES[id].share
			break
	for i in times: later(i * 0.16, p, power, size, element)
	if game.deep.rule() == "mirrors": later(0.3, p, power, size, element)
	var echoes: Array = p.runes.filter(func(r): return D.RUNES[r].has("echo"))
	for i in echoes.size(): later(1.0 + i * 0.5, p, power * D.RUNES[echoes[i]].echo, size, element)
	var again: float = 0.2 * s("r_shadow") * (1.0 + s("r_fate"))
	for i in game.roll_times(again): later(0.35 + i * 0.2, p, power, size, element)
	game.deep.was_cast()
	game.deep.deed("power")
	return true

func later(seconds: float, p: Dictionary, power: float, size: float, element: String) -> void:
	if seconds <= 0.0: release(p, power, size, element)
	else: game.delayed.append({time = seconds, run = func(): release(p, power, size, element)})

func release(p: Dictionary, power: float, size: float, element: String) -> void:
	## What each power does. Runes and relics have already set its strength, size and element.
	if s("r_wild") > 0 or p.runes.any(func(r): return D.RUNES[r].has("wild")): element = D.ELEMENTS.keys().pick_random()
	var color: Color = D.ELEMENTS[element].color if element != "" else D.POWERS[p.id].color
	var hand := eye() + aim() * 0.6 - Vector3.UP * 0.2
	game.fx.sound("cast")
	power *= D.POWERS[p.id].get("strength", 1.0)
	match D.POWERS[p.id].get("like", p.id):
		"blade_wave": game.shoot(self, "wave", eye(), aim(), power * 1.8, element if element != "" else blade_element, size)
		"firebolt": game.shoot(self, "fire", hand, aim(), power * 2.2, element, size)
		"ice_lance": game.shoot(self, "lance", hand, aim(), power * 2.1, element, size)
		"frost_nova": nova(power * 1.3, 7.0 * size, element)
		"chain_lightning": game.lightning(hand, power * 1.7, int(6 * size), "power", aim(), element)
		"blink_strike": blink(power * 2.0, element)
		"meteor": game.meteor(aim_point(30.0), power * 5.0, element, size)
		"star_fall":
			var at := aim_point(26.0)
			for i in 12: game.delayed.append({time = i * 0.11, run = func(): game.meteor(at + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4)) * size, power * 0.9, element, 0.42 * size, 0.45)})
		"mend":
			heal(max_hp * (0.25 + 0.05 * (p.level - 1)))
			game.fx.sphere(position + Vector3.UP, 2.0, color)
		"venom_cloud": game.zone("cloud", aim_point(18.0), 3.6 * size, 6.0, power * 0.45, element)
		"thunder_drop":
			var at := aim_point(24.0)
			game.fx.bolt(at + Vector3.UP * 14, at, color)
			game.fx.sphere(at, 2.8 * size, color)
			game.fx.sound("zap", 0.7)
			game.blast(at, 2.8 * size, power * 2.7, "power", 3.0, element)
		"sword_rain": game.zone("swords", aim_point(20.0), 4.0 * size, 3.0, power * 0.75, element)
		"void_orb": game.zone("void", aim_point(16.0), 6.0 * size, 2.6, power * 0.5, element)
		"petal_storm": game.zone("petals", position, 3.4 * size, 6.0, power * 0.55, element)
		"gale":
			game.fx.sphere(eye() + aim() * 3, 3.5 * size, color)
			for e in cone(9.0 * size, 0.85):
				game.hurt_enemy(e, power * 1.1, "power", 3.0, element)
				if not e.dead: e.launch(9.0)
		"dragon_breath":
			for i in 5: game.delayed.append({time = i * 0.12, run = func():
				for j in 3: game.fx.burst(eye() + aim() * (2.0 + j * 2.0), color, 10, 5.0)
				for e in cone(8.5 * size, 0.6): game.hurt_enemy(e, power * 0.6, "power", 0.6, element)})
		"light_beam":
			var hit: Dictionary = game.ray(eye(), eye() + aim() * 40.0)
			var end: Vector3 = hit.position if hit else eye() + aim() * 40.0
			game.fx.beam(hand, end, color, 0.4 * size)
			for e in game.enemies.duplicate():
				var near := Geometry3D.get_closest_point_to_segment(e.middle(), eye(), end)
				if near.distance_to(e.middle()) < e.radius + 0.9 * size: game.hurt_enemy(e, power * 3.2, "power", 3.0, element)
		"thousand_cuts":
			for i in 8: game.delayed.append({time = i * 0.09, run = func():
				game.fx.slash(head, randf() * PI, PI, 5.0 * size, color, i % 2 == 0)
				game.fx.sound("swing", 1.4)
				game.blast(position, 5.5 * size, power * 0.55, "power", 0.5, element if element != "" else blade_element)})
		"earth_spikes":
			var way := flat_aim()
			var from := position
			for i in 7: game.delayed.append({time = i * 0.07, run = func():
				var at: Vector3 = from + way * (2.0 + i * 1.8)
				at.y = game.arena.ground_y(at)
				game.fx.spike(at, color, size)
				game.fx.sound("block", 0.7)
				for e in game.blast(at, 1.6 * size, power * 0.9, "power", 3.0, element):
					if not e.dead: e.launch(7.0)})
		"time_stop":
			game.fx.sphere(position + Vector3.UP, 14.0, color, 0.8)
			game.fx.sound("ice", 0.5)
			for e in game.enemies: e.freeze((1.2 if e.boss else 3.0) * size)
		"comet_rush":
			if comet: game.delayed.append({time = 0.25, run = func(): release(p, power, size, element)})  # one flight at a time
			else: take_off_as_comet(power, size, element, color)
		"soul_harvest":
			game.fx.slash(head, 0.0, PI, 6.0 * size, color, false)
			game.fx.sphere(position + Vector3.UP, 6.0 * size, color)
			heal(max_hp * 0.03 * mini(8, game.blast(position, 6.0 * size, power * 1.7, "power", 1.5, element).size()))
		"hailstorm":
			for i in 10: game.delayed.append({time = i * 0.09, run = func():
				if not game.enemies.is_empty(): game.meteor(game.ground(game.enemies.pick_random().position), power * 0.75, element, 0.36 * size, 0.4)})
		"thorn_ring":
			for i in 12:
				var at := position + Vector3(sin(i * TAU / 12), 0, cos(i * TAU / 12)) * (2.6 + (i % 2) * 1.6) * size
				at.y = game.arena.ground_y(at)
				game.fx.spike(at, color, 0.8 * size)
			game.fx.sound("block", 0.7)
			for e in game.blast(position, 5.4 * size, power * 1.5, "power", 3.0, element):
				if not e.dead: e.launch(7.5)
		"collapse":
			game.fx.sphere(position + Vector3.UP, 11.0 * size, color, 0.6)
			for e in game.enemies:
				var gap: Vector3 = position - e.position
				gap.y = 0
				if gap.length() < 11.0 * size and not e.boss: e.knock += gap * 5.5
			game.delayed.append({time = 0.55, run = func():
				game.fx.sphere(position + Vector3.UP, 4.5 * size, color)
				game.fx.sound("boom")
				game.blast(position, 4.5 * size, power * 2.4, "power", 5.0, element)})
		"blood_rite":
			hp = maxf(1.0, hp - max_hp / 6.0)
			cry_left = 16.0 * size
			game.fx.sphere(position + Vector3.UP, 4.0, color)
			refresh()
		"storm_cage":
			for i in 9: game.delayed.append({time = i * 0.45, run = func():
				if game.enemies.is_empty(): return
				var at: Vector3 = game.ground(game.enemies.pick_random().position)
				game.fx.bolt(at + Vector3.UP * 14, at, color)
				game.fx.sound("thunder", 1.2, at)
				game.blast(at, 2.0 * size, power * 0.95, "power", 1.5, element)})
		"sky_hammer":
			var at := aim_point(16.0)
			game.fx.beam(at + Vector3.UP * 16, at, color, 1.6 * size)
			game.fx.sphere(at, 4.2 * size, color)
			game.fx.sound("slam", 0.7)
			add_shake(0.2)
			for e in game.enemies: if e.shield and e.flat_gap_to(at) < 4.2 * size: e.break_shield()
			game.blast(at, 4.2 * size, power * 4.2, "power", 7.0, element)
		"war_cry":
			cry_left = 8.0 * size
			game.fx.sphere(position + Vector3.UP, 4.0, color)
			refresh()
		"spirit_wolf":
			for i in (2 if s("wolf_pair") > 0 else 1): game.summon("wolf", p.level)
		"blade_spirits":
			for i in 3: game.summon("blade", p.level)
		"stone_golem": game.summon("golem", p.level)

func cone(reach: float, half: float) -> Array:
	return game.enemies.filter(func(e):
		var gap: Vector3 = e.middle() - eye()
		return gap.length() < reach + e.radius and aim().angle_to(gap) < half and game.clear_path(eye(), e.middle()))

func aim_point(reach: float) -> Vector3:
	var hit: Dictionary = game.ray(eye(), eye() + aim() * reach)
	var at: Vector3 = hit.position if hit else eye() + aim() * reach
	at -= aim() * 0.3
	return Vector3(at.x, game.arena.ground_y(at), at.z)

func nova(power: float, reach: float, element: String) -> void:
	game.fx.sound("ice")
	game.fx.sphere(position + Vector3.UP, reach, D.ELEMENTS[element].color if element != "" else Color.WHITE, 0.5)
	game.blast(position, reach, power, "power", 2.0, element)

func blink_way(reach: float) -> float:
	## How far ahead you can go in one leap.
	var way := flat_aim()
	var hit: Dictionary = game.ray(eye(), eye() + way * reach)
	var far: float = maxf(0.0, (eye().distance_to(hit.position) if hit else reach) - 0.7)
	while far > 0.5 and game.arena.over_pit(position + way * far): far -= 0.5
	return far

func blink(power: float, element: String) -> void:
	var from := position
	var way := flat_aim()
	var far := blink_way(9.5)
	rush_view = 0.8
	for i in 7: game.fx.ember(from + way * far * i / 7.0 + Vector3.UP * randf_range(0.4, 1.5), Color(0.7, 0.4, 1), 0.22, 0.3)
	position += way * far
	hurt_safe = 0.3
	game.fx.bolt(from + Vector3.UP, position + Vector3.UP, Color(0.7, 0.4, 1))
	for e in game.enemies.duplicate():
		var near := Geometry3D.get_closest_point_to_segment(e.position, from, position)
		if near.distance_to(e.position) < 1.8 + e.radius:
			game.hurt_enemy(e, power, "power", 3.0, element if element != "" else blade_element)

func learn(id: String) -> String:
	## A tome. Returns what came of it: "level", "ready" (it went on a free button) or "book".
	for p in powers + book:
		if p != null and p.id == id:
			p.level += 1
			return "level"
	var new := {id = id, level = 1, wait = 0.0, runes = []}
	var slot := powers.find(null)
	if slot < 0:
		book.append(new)
		return "book"
	powers[slot] = new
	return "ready"

func owns(id: String) -> bool:
	return (powers + book).any(func(x): return x != null and x.id == id)

func put_in(slot: int, page: int) -> void:
	## From the grimoire onto a button. What was there goes into the grimoire, runes and all.
	var old = powers[slot]
	powers[slot] = book[page]
	if old == null: book.remove_at(page)
	else: book[page] = old
	# In a fight it has to warm up first, or a full grimoire would be a way around waiting.
	if not game.enemies.is_empty(): powers[slot].wait = maxf(powers[slot].wait, power_wait(powers[slot]))

func put_away(slot: int) -> void:
	if powers[slot] == null: return
	book.append(powers[slot])
	powers[slot] = null

func swap_powers(a: int, b: int) -> void:
	var was = powers[a]
	powers[a] = powers[b]
	powers[b] = was

func socket(slot: int, rune: String) -> bool:
	var p = powers[slot]
	if p == null or p.runes.size() >= 2 or rune not in runes: return false
	runes.erase(rune)
	p.runes.append(rune)
	return true

func unsocket(slot: int, which := -1) -> void:
	## All of its runes, or one.
	if powers[slot] == null: return
	for i in range(powers[slot].runes.size() - 1, -1, -1):
		if which < 0 or which == i: runes.append(powers[slot].runes.pop_at(i))

# --- View ---

func add_shake(amount: float) -> void:
	shake = maxf(shake, amount)

func pose_sword(dt: float) -> void:
	var type: String = D.form(gear.weapon.type)
	var goal: Array = Holds.of(Holds.REST, type)
	var quick := 14.0
	match act:
		"cut":
			if not off_cut:
				goal = cut_pose()
				quick = 1000.0
		"charge": goal = Holds.of(Holds.CHARGE, type)
		"guard": goal = Holds.of(Holds.GUARD, type)
		"plunge": goal = Holds.PLUNGE
	if comet: goal = [Vector3(0.34, -0.2, -0.85), Vector3(12, 14, 40)]
	turn_edge(dt)
	var w := minf(1.0, quick * dt)
	var sway := Vector3(sin(bob * 0.7) * 0.014, absf(cos(bob * 0.7)) * 0.016 - clampf(velocity.y, -10, 10) * 0.004, 0) * (2.2 if sprinting else 1.0)
	if third and goal[0].z < -0.8: goal = [Vector3(goal[0].x, goal[0].y, -0.8), goal[1]]
	arm.position = arm.position.lerp(goal[0] + sway, w)
	arm.rotation_degrees = arm.rotation_degrees.lerp(goal[1], w)
	pose_left(dt, sway)
	if third:
		var round := 0.0  # a spin turns the whole body
		if act == "cut" and move_name == "spin": round = TAU * smoothstep(0.15, 0.62, act_time / cut_length)
		doll.rotation.y = round
		grip.rotation.y = round
		doll.pose(dt, self)
	pose_hands()
	var shine: float = 0.03 + 0.05 * gear.weapon.rarity
	if blade_element != "": shine = 0.7 if blade_time > 2.0 or fmod(blade_time, 0.4) > 0.2 else 0.5
	if act == "charge" and act_time >= CHARGE_TIME: shine += 2.5
	blade_material.emission = blade_color()
	blade_material.albedo_color = blade_material.albedo_color.lerp(blade_color().lightened(0.35) if blade_element != "" else Color.from_hsv(gear.weapon.hue, 0.14 + 0.06 * gear.weapon.rarity, 0.98), minf(1.0, 8.0 * dt))
	blade_material.emission_energy_multiplier = shine
	blade_light.light_color = blade_color()
	blade_light.light_energy = 1.4 if blade_element != "" else 0.0
	rush_view = move_toward(rush_view, 0.0, 4.0 * dt)
	shake = move_toward(shake, 0.0, 0.35 * dt)
	dip = lerpf(dip, 0.0, minf(1.0, 9.0 * dt))
	kick = kick.lerp(Vector2.ZERO, minf(1.0, 9.0 * dt))
	head.position.y = lerpf(head.position.y, 1.62, minf(1.0, 14.0 * dt))
	camera.position = Vector3(0, -dip, 0)
	if third:  # over the shoulder, closer when a wall is behind you
		var back := head.global_basis * Vector3(0.75, 0.45, 3.6)
		var hit: Dictionary = game.ray(eye(), eye() + back)
		var room: float = 1.0 if hit.is_empty() else maxf(0.1, eye().distance_to(hit.position) / back.length() - 0.08)
		camera.position = Vector3(0.75, 0.45 - dip, 3.6) * room
	var lean := -wish.x * 0.018
	camera.rotation = Vector3(kick.y + randf_range(-shake, shake) * 0.3, kick.x + randf_range(-shake, shake) * 0.3, lerpf(camera.rotation.z, lean, minf(1.0, 10.0 * dt)))
	var fast := Vector2(velocity.x, velocity.z).length()
	camera.fov = lerpf(camera.fov, 84.0 + clampf(fast - RUN, 0.0, 16.0) * 0.8 * float(comet.is_empty()) + 24.0 * rush_view, minf(1.0, 11.0 * dt))

func turn_edge(dt: float) -> void:
	## Turns the weapon in the hand, so that it cuts with its edge and not with its flat.
	var type: String = D.form(gear.weapon.type)
	var goal := Holds.roll(type, "")
	if act == "cut" and act_time < cut_length * 0.75: goal = Holds.roll(type, move_name)
	elif act == "charge": goal = Holds.roll(type, "charged")
	elif act == "guard": goal = Holds.roll(type, "right")
	for h in [held, held_left]:
		if h == null or not is_instance_valid(h): continue
		var mine: bool = act != "cut" or not Doll.twin(gear) or move_name in ["spin", "charged"] or (h == held_left) == off_cut
		var to: float = goal if mine else Holds.roll(type, "")
		h.rotation.z = lerp_angle(h.rotation.z, deg_to_rad(to if h == held else -to), minf(1.0, 22.0 * dt))

func swing_part() -> float:
	## 0 while a weapon is carried, 1 as it hits: how far the hands have slid along the shaft.
	if act == "charge": return 0.15
	if act == "plunge": return 0.6
	if act != "cut": return 0.0
	var t := act_time / cut_length
	return smoothstep(0.12, 0.48, t) * (1.0 - smoothstep(0.62, 1.0, t))

func cut_pose() -> Array:
	var m := Holds.path(D.form(gear.weapon.type), move_name)
	var t := act_time / cut_length
	if t < 0.2: return mix(pose_from, m[0], ease(t / 0.2, 0.4))
	if t < 0.52: return mix(m[0], m[1], ease((t - 0.2) / 0.32, 0.35))
	return mix(m[1], Holds.of(Holds.REST, D.form(gear.weapon.type)), smoothstep(0.6, 1.0, t))

static func mirror(pose: Array) -> Array:
	return [pose[0] * Vector3(-1, 1, 1), pose[1] * Vector3(1, -1, -1)]

# How the left hand carries things: where, and which way the thumb points. "open" lies on the palm.
const CARRY := {
	shield = [Vector3(-0.33, -0.31, -0.58), Vector3.UP], dagger = [Vector3(-0.32, -0.32, -0.55), Vector3.FORWARD], fan = [Vector3(-0.36, -0.36, -0.62), Vector3.UP], banner = [Vector3(-0.4, -0.38, -0.62), Vector3.UP],
	lantern = [Vector3(-0.36, -0.16, -0.62), Vector3.RIGHT], censer = [Vector3(-0.36, -0.14, -0.62), Vector3.RIGHT], bell = [Vector3(-0.38, -0.2, -0.62), Vector3.RIGHT],
	orb = [Vector3(-0.36, -0.38, -0.62), Vector3.ZERO], grimoire = [Vector3(-0.36, -0.38, -0.6), Vector3.ZERO], skull = [Vector3(-0.36, -0.4, -0.62), Vector3.ZERO]}

func pose_left(dt: float, sway: Vector3) -> void:
	var type: String = D.form(gear.weapon.type)
	if two_handed():  # the other hand follows along the shaft
		off_arm.transform = arm.transform * Transform3D(Basis.IDENTITY, Vector3(0, 0, -Holds.along(Holds.LEFT, type, swing_part())))
		return
	var twin := Doll.twin(gear)
	var goal := [CARRY.get(off_form() if gear.has("offhand") else "fan", CARRY.fan)[0], Vector3(8, 18, 6)]
	var quick := 12.0
	if twin or off_dagger():
		var rest: Array = Holds.of(Holds.REST, type if twin else "daggers")
		goal = mirror(rest)
		var t := act_time / cut_length
		if act == "cut" and twin and (off_cut or move_name in ["spin", "charged"]):
			goal = mirror(cut_pose())
			quick = 1000.0
		elif act == "cut" and stabbed:
			goal = mirror(mix(Holds.PATHS.any.stab[1], rest, smoothstep(0.75, 1.0, t)))
			quick = 30.0
		elif act == "charge" and twin: goal = mirror(Holds.of(Holds.CHARGE, type))
		elif act == "plunge" and twin: goal = mirror(Holds.PLUNGE)
	if act == "guard": goal = mirror(Holds.of(Holds.GUARD, type)) if twin or off_dagger() else [Vector3(-0.14, -0.24, -0.6), Vector3(8, 18, 6)]
	var w := minf(1.0, quick * dt)
	off_arm.position = off_arm.position.lerp(goal[0] + sway * Vector3(-1, 1, 1), w)
	off_arm.rotation_degrees = off_arm.rotation_degrees.lerp(goal[1], w)

func pose_hands() -> void:
	## Puts your hands where the weapon is, and arms behind them.
	var claws: bool = D.form(gear.weapon.type) == "claws"
	var by := arm.basis.orthonormalized()
	var at := arm.transform * Vector3(0, 0, -Holds.along(Holds.RIGHT, D.form(gear.weapon.type), swing_part()))
	var hands := [[at, -by.x if claws else -by.z, by.z if claws else Vector3.ZERO, false]]
	by = off_arm.basis.orthonormalized()
	if two_handed() or not Doll.twin(gear) and off_dagger(): hands.append([off_arm.position, -by.z, Vector3.ZERO, false])
	elif Doll.twin(gear): hands.append([off_arm.position, by.x if claws else -by.z, by.z if claws else Vector3.ZERO, false])
	else:
		var thumb: Vector3 = CARRY.get(off_form() if gear.has("offhand") else "fan", CARRY.fan)[1]
		hands.append([off_arm.position, by * thumb, Vector3.ZERO, thumb == Vector3.ZERO])
	if ladder and ladder.time > 0.2:
		for i in 2:
			var spot := ladder_hand(i == 0)
			var thumb := global_basis.x * (-1.0 if i == 0 else 1.0)
			if third: doll.take(i == 0, spot, thumb)
			elif limbs[i] != null and is_instance_valid(limbs[i]):
				limbs[i].visible = true
				var into := camera.global_transform.affine_inverse()
				limbs[i].hold(Vector3(0.21 - 0.42 * i, -0.33, 0.08), into * spot, into.basis * thumb, false, into.basis * Vector3(0, -1, 0.35 * ladder.side))
		return
	for i in 2:
		var h: Array = hands[i]
		if third: doll.take(i == 0, grip.global_transform * h[0], grip.global_basis.orthonormalized() * h[1], grip.global_basis.orthonormalized() * h[2])
		elif limbs[i] != null and is_instance_valid(limbs[i]):
			limbs[i].visible = (arm if i == 0 else off_arm).visible and (i == 0 or uses_left())
			limbs[i].hold(Vector3(0.21 - 0.42 * i, -0.33, 0.08), h[0], h[1], h[3], h[2])

func uses_left() -> bool:
	return Doll.twin(gear) or gear.has("offhand") or two_handed()

func mix(a: Array, b: Array, t: float) -> Array:
	return [a[0].lerp(b[0], t), a[1].lerp(b[1], t)]
