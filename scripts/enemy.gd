extends CharacterBody3D
## Every enemy, bosses included. Orange warnings can be parried, red cannot.

const D := preload("res://scripts/data.gd")
const Models := preload("res://scripts/models.gd")
const Fx := preload("res://scripts/fx.gd")
const Look := preload("res://scripts/look.gd")
const Doll := preload("res://scripts/doll.gd")
const ORANGE := Color(1, 0.55, 0.1)
const RED := Color(1, 0.08, 0.05)
const RANGES := {swipe = 1.9, lunge = 6.5, slam = 3.0, bolt = 17.0, burst = 1.8, ring = 30.0, volley = 30.0, call = 30.0, doom = 24.0, rain = 26.0, beam = 20.0, blink = 18.0, charge = 13.0,
	snipe = 26.0, pounce = 13.0, dive = 10.0, burrow = 18.0, flurry = 2.0, ward = 40.0, yank = 16.0, topple = 24.0}
const RAIL := 26.0     # how far the falling ladder reaches
const UNPARRYABLE := ["topple", "slam", "burst", "ring", "doom", "rain", "beam", "pounce", "burrow"]
const KEEP_AWAY := ["bolt", "doom", "snipe", "ward"]
const AIMED := ["beam", "snipe", "yank"]     # these show a line first
const DASH := {lunge = 15.0, charge = 17.0, dive = 19.0}
const GLINT := 0.34    # seconds before a blow lands in which its glint shows
const FLOATS := ["wright", "wisp", "hexer", "oracle", "stargazer", "crane", "chanter"]
const TWO_HANDS := ["wright", "mother", "weaver", "skitter", "brood", "pyre", "oracle", "digger", "toad", "crab", "stair", "crane", "jarling"]
const STATUS_TIME := 5.0

var game
var kind := ""         # what it behaves and looks like
var breed := ""        # its name in the table: the same, unless that says "like"
var info: Dictionary
var title := ""
var radius := 0.5
var height := 1.8
var hp := 1.0
var max_hp := 1.0
var damage := 1.0
var speed := 1.0
var haste := 1.0
var poise := 1.0
var elite := false
var boss := false
var mini := false       # a mini boss
var flees := false      # a thief: seconds until it is gone are in "leaving"
var leaving := 16.0
var ray_mark: MeshInstance3D  # where a beam is about to go
var dead := false
var state := "rise"  # rise, chase, windup, lunge, leap, under, fallen, rest, stagger, air, frozen
var timer := 0.7
var windup := 1.0
var attack := ""
var next_attack := 0
var element := ""       # its own: takes little from it, much from the opposite
var status := {}        # element: seconds left
var status_tick := 0.0
var react_wait := 0.0
var exposed_left := 0.0 # takes 40% more
var brittle_left := 0.0 # next heavy hit deals triple
var shield := false
var shield_mesh: Node3D
var hurt_time := 0.0    # keeps the health bar up
var lunge_hits := []
var home_y := 0.0
var knock := Vector3.ZERO
var goal_at := Vector3.ZERO     # where a leap ends
var goal_from := Vector3.ZERO
var mark: MeshInstance3D        # shows where, on the floor
var cuts_left := 0              # of a dance
var risen := false              # has used up its second life
var astray := 0   # seconds without a way to the player
var steady := 0.0   # bosses: how long they cannot be knocked off balance again
var braced := 0.0   # bosses: how much of its health it lost just now
var warded := 0.0               # seconds of protection by a chanter
var blind := 0.0
var path_way := Vector3.ZERO
var path_wait := 0.0
var tempo := 1.0                # below 1 it swings sooner
var keen := 0.0                 # see curve.gd
var lifted := 0.0               # how often it was thrown up lately
var air_cuts := 0               # hits taken on this flight
var firm := 0.0                 # seconds in which nothing throws it
var glinted := false            # has shown that now is the time to parry
var phase := 0                  # of the Ladderwright: 0, 1, 2
var rails := []                 # directions its ladders are about to fall in

var body: Node3D
var skin: StandardMaterial3D
var weapon_arm: Node3D
var left_arm: Node3D
var head: Node3D
var legs := []
var full := 1.0           # the model's scale
var step := randf() * 6.0  # where it is in its stride
var weapon_skin: StandardMaterial3D
var disc: MeshInstance3D
var flash := 0.0

func setup(new_game, new_kind: String, is_elite: bool) -> void:
	game = new_game
	info = D.ENEMIES[new_kind]
	breed = new_kind
	kind = info.get("like", new_kind)
	home_y = position.y
	elite = is_elite
	boss = info.get("boss", false)
	mini = info.get("mini", false)
	flees = info.get("flees", false)
	var f: int = game.floor_number
	var size: float = clampf(1.0 + game.change("e_size"), 0.5, 2.2) * info.get("size", 1.0) * (1.25 if elite else 1.0)
	radius = info.radius * size
	height = info.height * size
	var beat: float = game.Pace.rhythm(f)
	var hard: Dictionary = game.Pace.HARD if game.endless else {health = 1.0, strength = 1.0}
	max_hp = info.hp * 1.2 * beat * game.Pace.health(f) * hard.health * maxf(0.3, 1.0 + game.change("e_hp")) * (2.6 if elite else 1.0)
	hp = max_hp
	damage = info.damage * 1.1 * beat * game.Pace.strength(f) * hard.strength * (1.0 + game.change("e_damage")) * (1.3 if elite else 1.0)
	haste = 1.0 + game.change("e_speed")
	speed = info.speed * game.Pace.DIALS.enemy_speed * haste * (1.0 + game.change("e_run")) * randf_range(0.9, 1.1)
	poise = info.poise * (2.0 if elite else 1.0)
	keen = game.Pace.keen(f)
	tempo = game.Pace.tempo(f) if not boss else lerpf(1.0, game.Pace.tempo(f), 0.5)
	if kind in ["hexer", "oracle"] or info.has("like") and info.has("element") or elite or boss or mini or (f > 1 and randf() < 0.2) or game.change("w_elements") > 0 and kind != "wright":
		element = info.get("element", D.ELEMENTS.keys().pick_random())
	if kind in ["magpie", "mite", "you"]: title = info.name
	else: title = ("Fierce " if elite else "") + (D.ELEMENTS[element].name + " " if element != "" and not boss and not mini else "") + info.name
	collision_layer = 4
	collision_mask = 1 | 2 | 4
	platform_floor_layers = 1
	wall_min_slide_angle = 0.0  # never stop dead against a wall  # never ride on other fighters
	floor_block_on_wall = false
	platform_wall_layers = 0
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = height
	shape.shape = cyl
	shape.position.y = height / 2
	add_child(shape)
	build(size)

func build(size: float) -> void:
	var color: Color = info.color if element == "" else info.color.lerp(D.ELEMENTS[element].color, 0.4)
	skin = Models.paint(color)
	var second := Models.paint(color.darkened(0.35))
	if kind == "wisp":
		skin = Fx.glow(color, 1.6)
		second = Fx.glow(color.lightened(0.25), 1.6)
	skin.emission_enabled = true
	skin.emission = Color.BLACK if kind != "wisp" else color
	weapon_skin = Models.paint(Color(0.72, 0.75, 0.84))
	weapon_skin.emission_enabled = true
	weapon_skin.emission = Color.BLACK
	var eye := Color(1, 0.8, 0.2) if elite else Color(1, 0.3, 0.12)
	if kind == "you": body = your_double()
	else: body = Models.build(kind, {main = skin, main2 = second, weapon = weapon_skin, eye = Fx.glow(eye, 3.0)})
	body.scale = Vector3.ONE * size
	add_child(body)
	full = size
	for c in body.get_children():
		if c.name.begins_with("leg_"): legs.append(c)
	if kind == "you":
		var d = body.get_child(0)
		legs = d.legs.duplicate()
	head = body.get_node_or_null("head") if kind != "you" else body.get_child(0).head
	left_arm = body.get_node_or_null("arm_l") if kind != "you" else body.get_child(0).left_arm
	weapon_arm = body.get_node_or_null("arm_r") if kind != "you" else body.get_child(0).right_arm
	if weapon_arm == null:
		weapon_arm = Node3D.new()
		body.add_child(weapon_arm)
	shield_mesh = body.get_node_or_null("shield")
	shield = info.get("shield", false)
	if element != "" and kind != "wisp":  # its element glows around its feet
		var band := TorusMesh.new()
		band.inner_radius = radius * 1.12
		band.outer_radius = radius * 1.25
		add_child(Fx.mesh(band, Fx.glow(D.ELEMENTS[element].color, 1.4), Vector3(0, 0.06, 0)))
	disc = Fx.disc(1.0, RED, {fill = 0.5, energy = 1.3})
	disc.position.y = 0.07
	disc.visible = false
	add_child(disc)
	if "pounce" in info.attacks or "burrow" in info.attacks or info.get("fixed", false):
		mark = Fx.disc(1.0, RED, {fill = 0.5, energy = 1.3})
		mark.top_level = true
		mark.visible = false
		add_child(mark)
	if info.attacks.any(func(a): return a in AIMED):
		var thin: bool = "beam" not in info.attacks
		ray_mark = Fx.mesh(Fx.box(Vector3(0.12 if thin else 0.5, 0.04, 24.0)), Fx.glow(ORANGE if thin else RED, 1.8, 0.55 if thin else 0.4), Vector3(0, 0.1, -12.0))
		ray_mark.visible = false
		add_child(ray_mark)

func your_double() -> Node3D:
	## You, down to the boots, seen through dark glass.
	var root := Node3D.new()
	var d := Doll.new()
	root.add_child(d)
	d.dress(game.player.gear, game.save.look)
	d.pose(0.0, null)
	skin = Fx.glow(Color(0.12, 0.03, 0.22), 0.3, 0.62)
	for m in d.find_children("*", "MeshInstance3D", true, false): m.material_overlay = skin
	return root

func learn(power: String) -> void:
	## It has taken one of your powers, and uses something like it.
	var new: Array = ["volley", "rain", "ring", "doom"].filter(func(a): return a not in info.attacks)
	if new.is_empty(): return
	info = info.duplicate()
	info.attacks = info.attacks + [new[0]]
	game.fx.burst(middle(), D.POWERS[power].color, 24, 6.0)

func middle() -> Vector3:
	return position + Vector3(0, height * 0.6, 0)

func target():
	## The player, or a golem standing closer.
	var best = game.player
	var near: float = position.distance_to(best.position)
	for t in game.summons:
		if (t.kind in ["golem", "double"] or t.kind == "stray" and t.loyal()) and position.distance_to(t.position) < near + 5.0:
			best = t
			near = position.distance_to(t.position) - 5.0
	return best

func _physics_process(dt: float) -> void:
	if not game.playing() or dead:
		return
	tick_status(dt)
	if dead:
		return
	var time: float = game.deep.pace(self)   # a domain or a broken law can slow it
	if time <= 0.0: return
	if kind == "you":
		leaving -= dt
		if leaving <= 0.0:
			slip_away()
			return
	var pace := dt * (0.45 if status.has("frost") else 1.0) * time
	timer -= pace
	var prey = target()
	var gap: Vector3 = prey.position - position
	gap.y = 0
	var far := gap.length()
	var go := Vector3.ZERO
	match state:
		"rise":
			body.position.y = -height * maxf(0.0, timer / 0.7)
			if timer <= 0.0:
				body.position.y = 0
				state = "chase"
		"chase":
			if flees:
				go = step_toward(away_from(prey.position), dt) * speed * (1.0 if far < 14.0 else 0.4)
				turn(go, 9.0 * pace)
				leaving -= dt
				if leaving <= 0.0:
					slip_away()
					return
				move_by(go, dt)
				return
			turn(gap, 9.0 * pace)
			attack = info.attacks[next_attack % info.attacks.size()]
			var reach: float = RANGES[attack] + radius
			if attack == "slam":
				reach = slam_size() * 0.8
			var sees: bool = game.clear_path(middle(), prey.position + Vector3.UP)
			if info.get("fixed", false):  # cannot walk, so it sinks and comes up elsewhere
				blind = 0.0 if sees else blind + dt
				if blind > 3.0:
					blind = 0.0
					dig(1.5)
					return
			if attack == "ward" and game.enemies.size() < 2: attack = "bolt"
			if far - 0.4 < reach and sees and prey.position.y - position.y < 3.0 + height and (boss or game.may_attack()):
				begin_windup()
			elif far > 2.0 + radius or not sees:
				go = step_toward(prey.position, dt) * speed
			else:
				# Wait for a turn by circling, not by crowding.
				go = gap.normalized().rotated(Vector3.UP, PI / 2 * (1 if get_instance_id() % 2 else -1)) * speed * 0.4
			if state == "chase" and attack in KEEP_AWAY and sees and far < 8.0:
				go = step_toward(position - gap.normalized() * 4.0, dt) * speed
		"windup":
			if timer > windup * (lerpf(0.3, 0.16, keen) if attack != "snipe" else 0.22):
				turn(gap, (7.0 if attack not in ["snipe", "yank"] else 12.0) * pace)
			if attack == "pounce" and mark.visible and timer > windup * 0.35: goal_at = landing(prey.position); mark.position = goal_at + Vector3.UP * 0.06
			if attack == "burst":
				go = gap.normalized() * speed * 0.5
			elif attack in ["swipe", "flurry"] and timer < 0.26 and far > radius + 1.1:
				go = -global_basis.z * 5.5 * keen * haste   # steps into the blow
			glint()
			if timer <= 0.0:
				strike(prey)
		"lunge":
			go = -global_basis.z * DASH[attack] * haste
			glint()
			for t in [game.player, prey]:
				if state == "lunge" and t not in lunge_hits and flat_gap(t) < radius + 0.9 and absf(t.position.y - position.y) < height + 0.4:
					lunge_hits.append(t)
					t.take_hit(damage, position, true, self)
			if state == "lunge" and timer <= 0.0:
				rest()
		"leap":
			var t := clampf(1.0 - timer / 0.6, 0.0, 1.0)
			position = goal_from.lerp(goal_at, t) + Vector3.UP * sin(PI * t) * 3.2
			velocity = Vector3.ZERO
			look(dt)
			if t >= 1.0: land()
			return
		"under":
			body.position.y = maxf(-height * 1.3, body.position.y - height * 5.0 * dt)
			if timer > 0.7:
				go = step_toward(prey.position, dt) * 10.0 if far > 0.6 else Vector3.ZERO
				if randf() < 0.3: game.fx.burst(position + Vector3.UP * 0.1, Color(0.6, 0.5, 0.45), 3, 2.5)
			mark.visible = true
			mark.position = position + Vector3.UP * 0.06
			mark.scale = Vector3(2.4, 1, 2.4) * (0.7 + 0.3 * float(timer < 0.7)) * maxf(1.0, radius)
			if timer <= 0.0: surface()
		"fallen":
			if timer <= 0.0:
				state = "chase"
				game.fx.sound("v_" + kind, 0.8, position)
		"rest":
			turn(gap, 3.0 * pace)
			if timer <= 0.0:
				state = "chase"
		"stagger":
			if timer <= 0.0:
				poise = info.poise * (2.0 if elite else 1.0)
				state = "chase"
		"air":
			if is_on_floor() and timer <= 0.0: rest()
		"frozen":
			if timer <= 0.0: state = "chase"
	if status.has("frost"):
		go *= 0.45
	go *= time
	if info.get("fixed", false) and state != "under": knock = Vector3.ZERO
	move_by(go, dt)

func next_phase() -> void:
	## At two thirds and at one third of its health the Ladderwright changes its mind about you.
	phase += 1
	info = info.duplicate()
	info.attacks = [["topple", "swipe", "rain", "volley", "ring", "call"], ["topple", "blink", "topple", "rain", "beam", "slam", "ring"]][phase - 1]
	next_attack = 0
	haste *= 1.12
	hide_marks()
	drop_rails()
	state = "rest"
	timer = 1.6
	status.clear()
	warded = 1.6
	game.fx.sphere(middle(), 9.0, Color(1, 0.85, 0.5))
	game.fx.sound("v_boss", 0.8, position)
	game.shockwave(position, damage * 0.8)
	game.hud.banner("THE LADDERWRIGHT", ["\"I let them down for guests, not for you\"", "\"Then nobody shall climb again\""][phase - 1], "")
	for i in 4 + phase * 2: game.spawn_enemy(["husk", "skitter", "bulwark"][i % 3] if game.D.ENEMIES.has("bulwark") else ["husk", "skitter"][i % 2], game.arena.free_spot(6.0, game.player.position))
	if phase == 2:
		game.sky_skin.set_shader_parameter("horizon", Color(1, 0.22, 0.25))
		game.sky.fog_light_color = Color(1, 0.35, 0.3)

func raise_rails(prey) -> void:
	## Ladders stand up around it and fall: one at you, later more of them.
	drop_rails()
	var gap: Vector3 = prey.position - position
	for i in 1 + phase * 2:
		var a := atan2(-gap.x, -gap.z) + (i - phase) * (0.55 if phase == 1 else 0.7)
		var root := Node3D.new()
		root.top_level = true
		add_child(root)
		root.global_position = Vector3(position.x, home_y, position.z)
		root.rotation.y = a
		var line := Fx.mesh(Fx.box(Vector3(2.6, 0.04, RAIL)), Fx.glow(RED, 1.6, 0.4), Vector3(0, 0.12, -RAIL / 2))
		root.add_child(line)
		var tip := Node3D.new()
		root.add_child(tip)
		var gold := Fx.glow(Color(1, 0.8, 0.4), 0.9)
		for x in [-1.0, 1.0]: tip.add_child(Fx.mesh(Fx.box(Vector3(0.24, RAIL, 0.24)), gold, Vector3(x, RAIL / 2, 0)))
		for k in int(RAIL / 1.4): tip.add_child(Fx.mesh(Fx.box(Vector3(2.0, 0.16, 0.16)), gold, Vector3(0, 0.7 + k * 1.4, 0)))
		tip.position.y = -RAIL
		tip.create_tween().tween_property(tip, "position:y", 0.0, windup * 0.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		rails.append({root = root, tip = tip, turn = a})

func drop_rails() -> void:
	for r in rails: if is_instance_valid(r.root): r.root.queue_free()
	rails = []

func fall_rails() -> void:
	var fallen := rails
	rails = []
	for r in fallen:
		var tip: Node3D = r.tip
		tip.create_tween().tween_property(tip, "rotation:x", -PI / 2, 0.26).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		var way := Vector3(-sin(r.turn), 0, -cos(r.turn))
		var from: Vector3 = r.root.global_position
		var hurt := damage * 1.35
		var g = game
		game.delayed.append({time = 0.26, run = func():
			g.fx.sound("slam", 0.8, from + way * 8.0)
			for k in 6: g.fx.burst(from + way * (3.0 + k * 4.0) + Vector3.UP * 0.3, Color(1, 0.85, 0.55), 10, 5.0)
			for t in [g.player] + g.summons.duplicate():
				var to: Vector3 = t.position - from
				var far := to.dot(way)
				if far > 0.0 and far < RAIL and absf(to.dot(way.cross(Vector3.UP))) < 1.6 and to.y < 1.3: t.take_hit(hurt, from, false, null)})
		game.delayed.append({time = 0.75, run = func(): if is_instance_valid(r.root): r.root.queue_free()})

func slip_away() -> void:
	game.say(game.dread.gone(self), Color.TOMATO if kind != "thief" else Color.LIGHT_GRAY)
	game.fx.sphere(middle(), 2.0, info.color)
	game.kill_enemy(self, "none")

func away_from(at: Vector3) -> Vector3:
	## The door or corner of this room farthest from a point.
	var r = game.arena.room_at(position)
	if r == null: return position + (position - at).normalized() * 6.0
	var spots: Array = r.doors.map(func(d): return d.body.position) + [r.center]
	for t in [r.tiles[0], r.tiles[-1]]: spots.append(game.arena.middle_of(t, r.y))
	spots.sort_custom(func(a, b): return a.distance_to(at) - a.distance_to(position) * 0.4 > b.distance_to(at) - b.distance_to(position) * 0.4)
	return spots[0]

func flat_gap_to(at: Vector3) -> float:
	return Vector2(at.x - position.x, at.z - position.z).length() - radius

func move_by(go: Vector3, dt: float) -> void:
	knock = knock.lerp(Vector3.ZERO, minf(1.0, 7.0 * dt))
	velocity = Vector3(go.x + knock.x, velocity.y - 17.0 * dt, go.z + knock.z)
	move_and_slide()
	if position.y < home_y - 9.0:  # thrown into a chasm
		if boss: position = game.arena.free_spot(6.0, game.player.position)
		else:
			game.say("%s falls out of the tower" % title, Color.GOLD)
			game.kill_enemy(self, "fall")
			return
	look(dt)

func flat_gap(t) -> float:
	return Vector2(t.position.x - position.x, t.position.z - position.z).length()

func turn(way: Vector3, amount: float) -> void:
	if way.length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(-way.x, -way.z), minf(1.0, amount))

func step_toward(at: Vector3, dt: float) -> Vector3:
	path_wait -= dt
	if path_wait <= 0.0:
		path_wait = randf_range(0.12, 0.2)
		path_way = game.arena.way_to(position, at, self)
	return path_way

func landing(at: Vector3) -> Vector3:
	## Where a leap at this place comes down: always on solid ground in the same room.
	var spot: Vector3 = game.ground(at)
	return spot if game.arena.solid_ground(at, 0.6) and game.arena.room_at(at) == game.arena.room_at(position) else position

func land() -> void:
	position = goal_at + Vector3.UP * 0.05
	mark.visible = false
	rest()
	game.fx.sphere(position, slam_size(), RED)
	game.fx.burst(position, Color(0.8, 0.75, 0.65), 18, 6.0)
	game.fx.sound("slam", 1.0 if boss else 1.2, position)
	hit_around(slam_size(), 1.15)

func dig(seconds: float) -> void:
	state = "under"
	timer = seconds + 0.7
	disc.visible = false
	collision_layer = 0
	game.fx.burst(position + Vector3.UP * 0.2, Color(0.6, 0.5, 0.45), 22, 5.0)
	game.fx.sound("slam", 1.5, position)

func surface() -> void:
	mark.visible = false
	collision_layer = 4
	body.position.y = 0.0
	rest()
	game.fx.sphere(position, 2.4 * maxf(1.0, radius), RED)
	game.fx.burst(position + Vector3.UP * 0.3, Color(0.6, 0.5, 0.45), 26, 8.0)
	game.fx.sound("slam", 1.1, position)
	hit_around(2.4 * maxf(1.0, radius), 1.1)

func out_of_reach() -> bool:
	return state == "under"

func gets_up(poise_hit: float, el: String) -> bool:
	## Scarecrows stand up once more. A heavy hit, fire, or a death in the air settles it.
	if risen or not info.get("rises", false) or poise_hit >= 3.0 or el == "fire" or status.has("fire") or state == "air": return false
	risen = true
	hp = max_hp * 0.4
	state = "fallen"
	timer = 2.0
	disc.visible = false
	game.fx.number(middle(), "NOT DONE", Color(1, 0.7, 0.3), true)
	game.fx.burst(middle(), Color(0.9, 0.75, 0.35), 20, 5.0)
	return true

func slam_size() -> float:
	return 2.6 + radius * 1.6

func begin_windup() -> void:
	state = "windup"
	next_attack += 1
	windup = maxf(0.4, info.windup * tempo * game.Pace.DIALS.enemy_warning) / haste * (1.5 if attack == "beam" else 1.0)
	glinted = false
	if attack == "topple": windup *= 1.35; raise_rails(target())
	cuts_left = 1 if attack == "flurry" else 0
	timer = windup
	disc.visible = attack in ["slam", "burst"]
	if ray_mark != null: ray_mark.visible = attack in AIMED
	if mark != null and attack == "pounce":
		goal_at = landing(game.player.position)
		mark.visible = true
		mark.scale = Vector3(slam_size(), 1, slam_size())
		mark.position = goal_at + Vector3.UP * 0.06
	disc.scale = Vector3(slam_size(), 1, slam_size()) if attack == "slam" else Vector3(3.2, 1, 3.2)
	if flat_gap(game.player) < 14.0:
		game.fx.sound("warn", 0.6 if attack in UNPARRYABLE else 1.0, position)
		game.fx.sound("v_boss" if boss or mini else "v_" + info.get("voice", kind), 1.15 if boss else (0.8 if elite else 1.0), position)

func strike(prey) -> void:
	disc.visible = false
	if ray_mark != null: ray_mark.visible = false
	var ahead := -global_basis.z
	match attack:
		"lunge", "charge", "dive":
			state = "lunge"
			timer = {lunge = 0.42, charge = 0.85, dive = 0.5}[attack]
			lunge_hits = []
			return
		"pounce":
			state = "leap"
			timer = 0.6
			goal_from = position
			game.fx.sound("dash", 0.6, position)
			return
		"burrow":
			dig(0.9)
			return
		"yank":  # a thread that pulls you to the shears
			var caught := line_hits(prey, 16.0, 0.7, Color(1, 0.3, 0.35), 0.35, true)
			rest()
			if caught and prey == game.player:
				var to: Vector3 = position - prey.position
				to.y = 0
				prey.pull = to.normalized() * maxf(0.0, to.length() - 2.0 - radius) * 12.0
				attack = "flurry"
				glinted = false
				cuts_left = 1
				state = "windup"
				windup = 0.5
				timer = windup
			return
		"blink":  # behind you, and it cuts at once
			game.fx.sphere(middle(), 1.6, info.color)
			var behind: Vector3 = prey.position + prey.global_basis.z * (2.2 + radius)
			var r = game.arena.room_at(behind)
			if r != null and r == game.arena.room_at(prey.position) and game.arena.solid_ground(behind, 0.7) and game.clear_path(prey.position + Vector3.UP, behind + Vector3.UP): position = behind + Vector3.UP * 0.1
			game.fx.sphere(middle(), 1.6, info.color)
			game.fx.sound("dash", 0.7, position)
			var gap: Vector3 = prey.position - position
			rotation.y = atan2(-gap.x, -gap.z)
			attack = "swipe"
			glinted = false
			state = "windup"
			windup = maxf(0.36, info.windup * 0.8 * game.Pace.DIALS.enemy_warning / haste)
			timer = windup
			game.fx.sound("warn", 1.0, position)
			return
		"burst":
			game.fx.sphere(middle(), 3.2, info.color)
			game.fx.sound("boom")
			hit_around(3.2, 1.0)
			game.kill_enemy(self, "none")
			return
	rest()  # first, so that a parry can turn it into a stagger
	match attack:
		"snipe": line_hits(prey, 26.0, 0.55, ORANGE, 1.0, true)
		"ward":
			for e in game.enemies:
				if e == self or e.dead or e.position.distance_to(position) > 16.0: continue
				e.warded = 7.0
				game.fx.beam(middle(), e.middle(), Color(1, 0.85, 0.35), 0.08)
			game.fx.sound("omen", 1.4, position)
		"topple": fall_rails()
		"swipe", "flurry":
			for t in targets(prey):
				var gap: Vector3 = t.position - position
				var up := gap.y
				gap.y = 0
				if gap.length() < 2.5 + radius and up < height + 0.7 and (gap.length() < 0.3 or ahead.angle_to(gap) < 1.0):
					t.take_hit(damage, position, true, self)
		"slam":
			game.fx.sphere(position, slam_size(), RED)
			game.fx.sound("slam", 1.0, position)
			hit_around(slam_size(), 1.25)
		"bolt":
			shoot(prey, 0.0)
		"doom":
			shoot(prey, 0.0, "doom")
		"volley":
			for i in 5: shoot(prey, (i - 2) * 0.2)
		"ring":
			game.shockwave(position, damage)
		"rain":
			for i in 5:
				var spot: Vector3 = prey.position + (Vector3.ZERO if i == 0 else Vector3(randf_range(-6, 6), 0, randf_range(-6, 6)))
				if game.arena.solid_ground(spot, 0.5): game.falling_star(game.ground(spot), damage, false, 1.0 + i * 0.12)
		"beam":
			var from := middle()
			var hit: Dictionary = game.ray(from, from + ahead * 24.0)
			var end: Vector3 = hit.position if hit else from + ahead * 24.0
			game.fx.beam(from, end, RED, 0.6)
			game.fx.sound("zap", 0.6, position)
			for t in targets(prey):
				var mid: Vector3 = t.position + Vector3.UP
				var near := Geometry3D.get_closest_point_to_segment(mid, from, end)
				if Vector2(near.x - mid.x, near.z - mid.z).length() < 0.8 and t.position.y - position.y < height: t.take_hit(damage * 1.2, position, false, self)
		"call":
			for i in 2: game.spawn_enemy("skitter", game.arena.free_spot(0.0, position))
	if attack in ["flurry"] and cuts_left > 0 and state == "rest":  # and at once the other fan
		cuts_left -= 1
		glinted = false
		state = "windup"
		windup = 0.42 / haste
		timer = windup
		game.fx.sound("warn", 1.25, position)

func line_hits(prey, reach: float, wide: float, color: Color, strength: float, can_parry: bool) -> bool:
	## A straight shot along the line you saw. True if it hurt the one it was meant for.
	var from := middle()
	var ahead := -global_basis.z
	var way: Vector3 = prey.position + Vector3.UP - from
	way = Vector3(ahead.x, way.y / maxf(1.0, Vector2(way.x, way.z).length()), ahead.z).normalized()
	var hit: Dictionary = game.ray(from, from + way * reach)
	var end: Vector3 = hit.position if hit else from + way * reach
	game.fx.beam(from, end, color, 0.12)
	game.fx.sound("zap", 1.5, position)
	var got := false
	for t in targets(prey):
		var mid: Vector3 = t.position + Vector3.UP
		var near := Geometry3D.get_closest_point_to_segment(mid, from, end)
		if Vector2(near.x - mid.x, near.z - mid.z).length() < wide and absf(near.y - mid.y) < 1.1:
			if t.take_hit(damage * strength, position, can_parry, self) == "hit" and t == prey: got = true
	return got

func targets(prey) -> Array:
	return [prey] if prey == game.player else [prey, game.player]

func hit_around(size: float, power: float) -> void:
	for t in [game.player] + game.summons.duplicate():
		if flat_gap(t) < size and t.position.y - position.y < 1.6:
			t.take_hit(damage * power, position, false, self)

func shoot(prey, turn_by: float, shot := "hex") -> void:
	var from := middle() - global_basis.z * (radius + 0.2)
	var way: Vector3 = (prey.position + Vector3.UP * 1.1 - from).normalized().rotated(Vector3.UP, turn_by)
	game.shoot(self, shot, from, way, damage, element if shot == "hex" else "")

func rest() -> void:
	state = "rest"
	timer = info.rest * tempo * game.Pace.DIALS.enemy_rest / haste * randf_range(0.85, 1.2)

func parried() -> void:
	if cuts_left > 0 and attack == "flurry":  # the dance goes on
		game.fx.number(middle(), "AGAIN", Color.GOLD)
		return
	if boss:
		lose_poise(8.0, true)
	else:
		stagger(2.0 if not mini else 1.3)
	exposed_left = maxf(exposed_left, 3.0)

func strikes_in() -> float:
	## Seconds until the blow it is swinging reaches you, or -1. Bolts tell for themselves.
	if state not in ["windup", "lunge"] or attack in ["bolt", "doom", "volley", "ward", "call"]: return -1.0
	var left := timer / (0.45 if status.has("frost") else 1.0) if state == "windup" else 0.0
	if attack in DASH: left += maxf(0.0, flat_gap(game.player) - radius - 0.9) / (DASH[attack] * haste)
	return maxf(0.0, left)

func glint() -> void:
	## A flash on its weapon: a parry pressed now is on time.
	if glinted or attack in UNPARRYABLE: return
	var left := strikes_in()
	if left < 0.0 or left > GLINT: return
	glinted = true
	if flat_gap(game.player) > 12.0: return
	game.fx.sound("glint", 1.0, position)
	if not game.fx.quiet: game.fx.once(middle() - global_basis.z * (radius + 0.3), Fx.puffs(Color(1, 0.85, 0.45), {size = 1.3, amount = 2, life = 0.25, speed = 0.0, energy = 2.2, hot = 1.0}))

func lose_poise(amount: float, parried := false) -> void:
	if state in ["stagger", "air", "frozen", "leap", "under", "fallen"]:
		return
	if steady > 0.0 and not parried: return   # a boss that was just down stands firm. Only a parry still shakes it
	poise -= amount * (1.0 - 0.5 * keen if state == "windup" and not parried else 1.0)   # committed to its blow
	if poise <= 0.0:
		stagger(2.4 if boss else 1.2)

func hide_marks() -> void:
	drop_rails()
	disc.visible = false
	for m in [ray_mark, mark]: if m != null: m.visible = false

func stagger(seconds: float) -> void:
	state = "stagger"
	timer = seconds
	if boss: steady = seconds + 7.0
	hide_marks()
	game.on_stagger(self)
	game.fx.burst(middle(), Color.YELLOW, 10)

# --- Elements ---

func apply_element(el: String) -> void:
	if dead or el == "" or el == element:
		return
	for other in status:
		if other != el and react_wait <= 0.0:
			status.clear()
			react_wait = 0.6
			game.react(self, other, el)
			return
	status[el] = STATUS_TIME

func tick_status(dt: float) -> void:
	braced *= exp(-dt)
	steady -= dt
	firm -= dt
	lifted = maxf(0.0, lifted - dt / 6.0)
	react_wait -= dt
	exposed_left -= dt
	brittle_left -= dt
	hurt_time -= dt
	warded -= dt
	for el in status.keys():
		status[el] -= dt
		if status[el] <= 0.0: status.erase(el)
	status_tick -= dt
	if status_tick <= 0.0:
		status_tick = 0.5
		for el in ["fire", "venom"]:
			if status.has(el) and not dead:
				game.hurt_enemy(self, game.player.magic_power() * (0.16 if el == "fire" else 0.1), "tick", 0.0, el)

func status_glow() -> Color:
	if state == "frozen": return Color(0.35, 0.7, 0.8)
	if warded > 0.0: return Color(0.75, 0.55, 0.1) * (0.8 + 0.3 * sin(Time.get_ticks_msec() * 0.012))
	for el in status: return D.ELEMENTS[el].color * 0.4
	return Color(0.35, 0.2, 0.0) if elite else Color.BLACK

func stands() -> float:
	## The chance that it does not let itself be thrown.
	return minf(0.85, game.Pace.sturdy(game.floor_number) + (0.2 if elite and game.floor_number > 2 else 0.0) + 0.22 * lifted)

func weight() -> float:
	return 0.75 + info.poise * (2.0 if elite else 1.0) / 12.0

func shoved(way: Vector3, hard: float) -> void:
	knock += way * hard * 1.8 / weight() * (0.25 if firm > 0.0 or randf() < stands() else 1.0) * (0.5 if state == "windup" else 1.0)

func launch(up: float) -> void:
	if dead or boss or mini or shield or info.poise >= 9.0 or state in ["frozen", "leap", "under"]:
		return
	if firm > 0.0 or randf() < stands():
		game.fx.number(middle() + Vector3.UP * 0.5, "STANDS FIRM", Color(0.75, 0.85, 1))
		game.fx.burst(position + Vector3.UP * 0.2, Color(0.7, 0.72, 0.85), 8, 3.5)
		game.fx.sound("block", 0.7, position)
		return
	lifted += 1.0
	air_cuts = 0
	state = "air"
	timer = 0.6
	velocity.y = up
	hide_marks()

func cut_in_air() -> void:
	## A blade keeps it up there, until it finds its feet.
	air_cuts += 1
	if randf() < minf(0.6, stands() * 0.15 * air_cuts):
		game.fx.number(middle() + Vector3.UP * 0.5, "RECOVERS", Color(0.75, 0.85, 1))
		firm = 3.0
		state = "rest"
		timer = 0.35
		velocity.y = -9.0
		return
	velocity.y = maxf(velocity.y, 3.2)
	timer = maxf(timer, 0.35)

func freeze(seconds: float) -> void:
	if boss:
		if steady > 0.0: return
		steady = seconds + 7.0
	if state in ["leap", "under"]: return
	brittle_left = seconds
	if not boss:
		state = "frozen"
		timer = seconds
		hide_marks()

func shielded_from(at: Vector3) -> bool:
	if not shield or state in ["stagger", "air", "frozen"]:
		return false
	var gap := at - position
	gap.y = 0
	return (-global_basis.z).angle_to(gap) < 1.15

func turns_blades(at: Vector3) -> bool:
	## A shell protects the back.
	if not info.get("shell", false): return false
	var gap := at - position
	gap.y = 0
	return (-global_basis.z).angle_to(gap) > 1.9

func break_shield() -> void:
	shield = false
	shield_mesh.visible = false
	game.fx.burst(middle(), Color(0.7, 0.75, 0.85), 26, 7.0)
	game.fx.number(middle(), "SHIELD BROKEN", Color.GOLD, true)
	game.fx.sound("parry", 0.6)
	stagger(1.6)

func look(dt: float) -> void:
	flash -= dt
	skin.emission = Color.WHITE if flash > 0.0 else status_glow() if kind != "wisp" else info.color
	var raise := 0.0
	var warn := Color.BLACK
	if state == "windup":
		var t := 1.0 - clampf(timer / windup, 0, 1)
		raise = t * 2.2
		warn = (RED if attack in UNPARRYABLE else ORANGE) * (1.0 + t * 3.0)
		if kind == "you": skin.emission = warn * 0.4
		if kind in ["wisp", "skitter"]:
			skin.emission = warn * 0.5
			body.scale = Vector3.ONE * full * (1.0 + t * (0.7 if kind == "wisp" else 0.1))
	elif kind in ["skitter", "wisp"]:
		body.scale = Vector3.ONE * full
	if state == "rest":
		raise = -0.6
	if kind in ["hexer", "oracle", "stargazer", "thief", "chanter", "toad", "crab", "lancer"]:
		raise *= 0.35
	if kind == "heron" or attack in ["yank", "volley"] and kind == "tailor": raise = 0.0 if state != "rest" else 0.25 * clampf(timer / info.rest, 0.0, 1.0)
	if kind == "crane": raise = sin(Time.get_ticks_msec() * 0.012 + step) * 0.2
	if attack == "flurry" and cuts_left == 0 and state == "windup": raise = -0.6  # now it is the other hand
	weapon_skin.emission = warn
	weapon_arm.rotation.x = lerpf(weapon_arm.rotation.x, raise, minf(1.0, (26.0 if state == "rest" else 12.0) * dt))
	body.rotation.x = lerpf(body.rotation.x, 1.45 if state == "fallen" else 0.35 if state == "stagger" else 0.8 if state == "air" else (-0.15 if state == "lunge" else 0.0), minf(1.0, 10.0 * dt))
	stride(dt)

func stride(dt: float) -> void:
	## Legs that walk, an arm that swings and a head that looks at you.
	var fast := Vector2(velocity.x, velocity.z).length()
	var pace := clampf(fast / 4.0, 0.0, 1.0) if state not in ["frozen", "air"] else 0.0
	step += dt * (3.0 + fast * 2.2 / maxf(0.6, height * 0.45)) * (1.0 if pace > 0.05 else 0.0)
	var many := legs.size() > 2
	for i in legs.size():
		var side := 1.0 if (i % 2 == 0) != (many and i >= legs.size() / 2.0) else -1.0
		var goal := sin(step + (0.0 if side > 0 else PI)) * pace * (0.65 if not many else 0.35)
		if state == "lunge" and not many: goal = 0.7 * side
		if many: legs[i].rotation.y = lerpf(legs[i].rotation.y, goal, minf(1.0, 16.0 * dt))
		else: legs[i].rotation.x = lerpf(legs[i].rotation.x, goal, minf(1.0, 16.0 * dt))
	if left_arm != null:
		var up := weapon_arm.rotation.x * 0.8 if kind in TWO_HANDS else sin(step) * pace * 0.45
		if attack == "flurry" and state == "windup": up = 2.2 * (1.0 - clampf(timer / windup, 0, 1)) if cuts_left == 0 else 0.3
		if kind == "crane":  # wings
			weapon_arm.rotation.z = sin(Time.get_ticks_msec() * 0.009 + step) * 0.45 - (0.5 if state == "lunge" else 0.0)
			left_arm.rotation.z = -weapon_arm.rotation.z
		left_arm.rotation.x = lerpf(left_arm.rotation.x, up, minf(1.0, 14.0 * dt))
	if state == "under": pass
	elif attack == "dive" and state in ["windup", "lunge"]:
		body.position.y = lerpf(body.position.y, 1.7 if state == "windup" else -0.35, minf(1.0, (5.0 if state == "windup" else 9.0) * dt))
	elif kind in FLOATS: body.position.y = maxf(body.position.y, 0.0) if state == "rise" else (0.35 if kind == "crane" else 0.06) + sin(step * 0.3 + Time.get_ticks_msec() * 0.003) * 0.06
	elif pace > 0.0 and state != "rise": body.position.y = absf(sin(step)) * 0.05 * full
	if kind == "mimic" and head != null: head.rotation.x = lerpf(head.rotation.x, 0.5 if state == "windup" else -0.25 + absf(sin(step * 1.5)) * 0.4 * pace, minf(1.0, 14.0 * dt))
	elif head != null: head.rotation.x = lerpf(head.rotation.x, -0.25 if state == "windup" else 0.35 if state == "stagger" else 0.0, minf(1.0, 8.0 * dt))
