extends CharacterBody3D
## Every enemy, bosses included. Orange warnings can be parried, red cannot.

const D := preload("res://scripts/data.gd")
const Fx := preload("res://scripts/fx.gd")
const Look := preload("res://scripts/look.gd")
const ORANGE := Color(1, 0.55, 0.1)
const RED := Color(1, 0.08, 0.05)
const RANGES := {swipe = 1.9, lunge = 6.5, slam = 3.0, bolt = 17.0, burst = 1.8, ring = 30.0, volley = 30.0, call = 30.0, doom = 24.0, rain = 26.0, beam = 20.0, blink = 18.0, charge = 13.0}
const UNPARRYABLE := ["slam", "burst", "ring", "doom", "rain", "beam"]
const KEEP_AWAY := ["bolt", "doom"]
const STATUS_TIME := 5.0

var game
var kind := ""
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
var state := "rise"  # rise, chase, windup, lunge, rest, stagger, air, frozen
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
var path_way := Vector3.ZERO
var path_wait := 0.0

var body: Node3D
var skin: StandardMaterial3D
var weapon_arm: Node3D
var weapon_skin: StandardMaterial3D
var disc: MeshInstance3D
var flash := 0.0

func setup(new_game, new_kind: String, is_elite: bool) -> void:
	game = new_game
	kind = new_kind
	home_y = position.y
	info = D.ENEMIES[kind]
	elite = is_elite
	boss = info.get("boss", false)
	mini = info.get("mini", false)
	flees = info.get("flees", false)
	var f: int = game.floor_number
	var size: float = clampf(1.0 + game.change("e_size"), 0.5, 2.2) * (1.25 if elite else 1.0)
	radius = info.radius * size
	height = info.height * size
	var beat: float = D.RHYTHM[(f - 1) % 5]
	max_hp = info.hp * 1.2 * beat * pow(1.29, f - 1) * pow(1.1, maxf(0, f - 5)) * maxf(0.3, 1.0 + game.change("e_hp")) * (2.6 if elite else 1.0)
	hp = max_hp
	damage = info.damage * 1.1 * beat * pow(1.15, f - 1) * pow(1.08, maxf(0, f - 6)) * (1.0 + game.change("e_damage")) * (1.3 if elite else 1.0)
	haste = 1.0 + game.change("e_speed")
	speed = info.speed * haste * (1.0 + game.change("e_run")) * randf_range(0.9, 1.1)
	poise = info.poise * (2.0 if elite else 1.0)
	if kind in ["hexer", "oracle"] or elite or boss or mini or (f > 1 and randf() < 0.2) or game.change("w_elements") > 0:
		element = info.get("element", D.ELEMENTS.keys().pick_random())
	title = ("Fierce " if elite else "") + (D.ELEMENTS[element].name + " " if element != "" and not boss and not mini else "") + info.name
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
	body = Node3D.new()
	add_child(body)
	skin = Fx.stone(info.color if element == "" else info.color.lerp(D.ELEMENTS[element].color, 0.4))
	skin.emission_enabled = true
	skin.emission = Color.BLACK
	weapon_skin = Fx.stone(Color(0.5, 0.5, 0.55))
	weapon_skin.emission_enabled = true
	weapon_skin.emission = Color.BLACK
	var eye_skin := Fx.glow(Color(1, 0.75, 0.2) if elite else Color(1, 0.3, 0.2), 4.0)
	var r := radius
	var h := height
	if kind == "wisp":
		body.add_child(Fx.mesh(Fx.ball(r), Fx.glow(info.color, 2.5), Vector3(0, h * 0.75, 0)))
	elif kind == "mimic": pass
	elif kind == "skitter":
		body.add_child(Fx.mesh(Fx.box(Vector3(r * 1.7, h * 0.4, r * 2.6)), skin, Vector3(0, h * 0.5, 0)))
		for x in [-1, 1]:
			for z in [-1, 0, 1]:
				var leg := Fx.mesh(Fx.box(Vector3(0.07, h * 0.65, 0.07)), skin, Vector3(x * r * 1.15, h * 0.3, z * r))
				leg.rotation.z = x * 0.5
				body.add_child(leg)
	else:
		body.add_child(Fx.mesh(Fx.tube(r * 0.65, h * 0.55, r), skin, Vector3(0, h * 0.52, 0)))
		body.add_child(Fx.mesh(Fx.ball(r * 0.55), skin, Vector3(0, h * 0.9, 0)))
		for x in [-1, 1]:
			body.add_child(Fx.mesh(Fx.box(Vector3(r * 0.4, h * 0.3, r * 0.45)), skin, Vector3(x * r * 0.4, h * 0.15, 0)))
			body.add_child(Fx.mesh(Fx.ball(r * 0.35), skin, Vector3(x * r * 1.05, h * 0.74, 0)))
	var eye_y := h * (0.55 if kind == "skitter" else 0.92)
	var eye_z := -r * (1.3 if kind == "skitter" else 0.5)
	for x in [-1, 1]:
		body.add_child(Fx.mesh(Fx.ball(0.045 * size + 0.02), eye_skin, Vector3(x * r * 0.22, eye_y, eye_z)))
	weapon_arm = Node3D.new()
	weapon_arm.position = Vector3(r * 1.1, h * 0.7, 0)
	body.add_child(weapon_arm)
	if kind == "hexer":
		weapon_arm.add_child(Fx.mesh(Fx.tube(0.04, h * 0.9), weapon_skin, Vector3(0, -h * 0.1, -0.2)))
		weapon_arm.add_child(Fx.mesh(Fx.ball(0.14), weapon_skin, Vector3(0, h * 0.38, -0.2)))
	elif kind not in ["wisp", "skitter"]:
		weapon_arm.add_child(Fx.mesh(Fx.box(Vector3(0.1, 0.18, h * 0.62)), weapon_skin, Vector3(0, -h * 0.1, -h * 0.34)))
	if element != "" and kind != "wisp":
		var band := TorusMesh.new()
		band.inner_radius = r * 0.95
		band.outer_radius = r * 1.12
		body.add_child(Fx.mesh(band, Fx.glow(D.ELEMENTS[element].color, 1.1), Vector3(0, h * (0.5 if kind != "skitter" else 0.62), 0)))
	shield = info.get("shield", false)
	if shield:
		shield_mesh = Fx.mesh(Fx.box(Vector3(r * 2.3, h * 0.68, 0.12)), Fx.stone(Color(0.55, 0.58, 0.65)), Vector3(-r * 0.15, h * 0.47, -r * 1.25))
		shield_mesh.add_child(Fx.mesh(Fx.ball(0.16), Fx.glow(Color(0.9, 0.75, 0.4), 0.5), Vector3(0, 0.1, -0.06)))
		body.add_child(shield_mesh)
	adorn(r, h)
	disc = Fx.mesh(Fx.tube(1.0, 0.03), Fx.glow(RED, 1.5, 0.35), Vector3(0, 0.05, 0))
	disc.visible = false
	add_child(disc)
	if "beam" in info.attacks:
		ray_mark = Fx.mesh(Fx.box(Vector3(0.5, 0.04, 24.0)), Fx.glow(RED, 1.8, 0.4), Vector3(0, 0.1, -12.0))
		ray_mark.visible = false
		add_child(ray_mark)
	if boss:
		var crown := TorusMesh.new()
		crown.inner_radius = r * 0.55
		crown.outer_radius = r * 0.72
		body.add_child(Fx.mesh(crown, Fx.glow(Color(1, 0.8, 0.3), 3.0), Vector3(0, h * 1.03, 0)))

func adorn(r: float, h: float) -> void:
	## One bold shape for each kind, so that you know it from across a room.
	var top := Node3D.new()
	top.position.y = h * 0.9
	body.add_child(top)
	var main: Color = info.color
	match kind:
		"husk":  # straw hat
			Look.part(top, "tube", Vector3(r * 1.5, r * 0.75, 0.0), Vector3(0, r * 0.6, 0), Color(0.95, 0.8, 0.45))
			Look.part(top, "ring", Vector3(r * 0.55, 0, r * 0.75), Vector3(0, r * 0.35, 0), Look.RED)
		"skitter":  # crab claws and a spiked shell
			for i in 3: Look.part(body, "tube", Vector3(r * 0.3, r * 0.8, 0.0), Vector3(0, h * 0.85, (i - 1) * r * 0.8), Look.WHITE)
			for x in [-1, 1]: body.add_child(Look.board(Look.crescent(r * 0.7, r * 0.4, -0.6, 2.2), 0.12, main.lightened(0.2), Vector3(x * r * 0.9, h * 0.5, -r * 1.6), Vector3(PI / 2, 0, 0)))
		"hexer":  # witch hat
			Look.part(top, "tube", Vector3(r * 1.5, 0.06, r * 1.4), Vector3(0, r * 0.35, 0), main.darkened(0.4))
			Look.part(top, "tube", Vector3(r * 0.75, r * 1.9, 0.0), Vector3(0, r * 1.2, 0), main.darkened(0.4), Vector3(0.2, 0, 0.15))
			Look.part(body, "tube", Vector3(r * 1.35, h * 0.35, r * 0.7), Vector3(0, h * 0.2, 0), main.darkened(0.2))
		"brute":  # horns and a club
			for x in [-1, 1]: Look.part(top, "tube", Vector3(r * 0.25, r * 1.1, 0.0), Vector3(x * r * 0.5, r * 0.6, 0), Look.WHITE, Vector3(0, 0, -x * 0.45))
			Look.part(weapon_arm, "tube", Vector3(r * 0.45, h * 0.4, r * 0.28), Vector3(0, -h * 0.1, -h * 0.55), Look.WOOD, Vector3(PI / 2, 0, 0))
			Look.part(body, "ring", Vector3(r * 0.7, 0, r * 1.05), Vector3(0, h * 0.35, 0), Look.GOLD)
		"bulwark":
			Look.part(top, "tube", Vector3(r * 0.65, r * 0.9, r * 0.55), Vector3(0, r * 0.1, 0), Look.STEEL)
			Look.part(top, "box", Vector3(r * 0.12, r * 0.9, r * 1.3), Vector3(0, r * 0.65, 0), Look.RED)
		"oracle":  # a great eye with rays
			for i in 7: Look.part(top, "tube", Vector3(r * 0.13, r * 0.9, 0.0), Vector3(sin((i - 3) * 0.5), cos((i - 3) * 0.5), 0) * r * 1.0, Look.GOLD, Vector3(0, 0, -(i - 3) * 0.5))
			Look.part(top, "ball", Vector3(r * 0.5, r * 0.32, r * 0.2), Vector3(0, 0, -r * 0.45), Look.WHITE)
			Look.part(top, "ball", Vector3.ONE * r * 0.2, Vector3(0, 0, -r * 0.6), Look.RED, Vector3.ZERO, 1.0)
			Look.part(body, "tube", Vector3(r * 1.4, h * 0.4, r * 0.7), Vector3(0, h * 0.22, 0), main)
		"wisp":  # a small ghost flame
			Look.part(body, "tube", Vector3(r * 0.9, r * 2.0, 0.0), Vector3(0, h * 0.75 + r * 1.1, 0), main.lightened(0.2), Vector3(0.3, 0, 0), 1.2)
		"keeper":  # ladder rungs on its back
			for i in 5: Look.part(body, "box", Vector3(r * 2.6, 0.16, 0.16), Vector3(0, h * 0.45 + i * r * 0.55, r * 0.95), Look.GOLD)
			for x in [-1, 1]: Look.part(body, "box", Vector3(0.18, h * 0.85, 0.18), Vector3(x * r * 1.1, h * 0.72, r * 0.95), Look.GOLD)
		"bellringer":
			Look.part(body, "tube", Vector3(r * 1.7, h * 0.5, r * 0.8), Vector3(0, h * 0.3, 0), Look.GOLD)
			for x in [-1, 1]: Look.part(body, "tube", Vector3(r * 0.5, r * 0.7, r * 0.25), Vector3(x * r * 1.3, h * 0.55, 0), Look.GOLD.darkened(0.2))
		"mother":
			for i in 8:
				var a := (i - 3.5) * 0.38
				body.add_child(Look.board(Look.pts([0, r * 2.2, r * 0.22, r * 0.5, 0, 0, -r * 0.22, r * 0.5]), 0.08, Look.STEEL, Vector3(sin(a) * r * 0.8, h * 0.6 + cos(a) * r * 0.5, r * 0.7), Vector3(0, 0, -a)))
		"mimic":
			var box := Look.box_chest(0, 0.7)
			box.scale = Vector3.ONE * 1.2
			box.rotation.y = 0.0
			body.add_child(box)
			for i in 6: Look.part(body, "tube", Vector3(0.09, 0.28, 0.0), Vector3(-0.5 + i * 0.2, 0.85, -0.45), Look.WHITE)
			Look.part(body, "box", Vector3(0.4, 0.06, 0.9), Vector3(0, 0.72, -0.8), Look.RED, Vector3(-0.3, 0, 0))

func middle() -> Vector3:
	return position + Vector3(0, height * 0.6, 0)

func target():
	## The player, or a golem standing closer.
	var best = game.player
	var near: float = position.distance_to(best.position)
	for t in game.summons:
		if t.kind == "golem" and position.distance_to(t.position) < near + 5.0:
			best = t
			near = position.distance_to(t.position) - 5.0
	return best

func _physics_process(dt: float) -> void:
	if not game.playing() or dead:
		return
	tick_status(dt)
	if dead:
		return
	var pace := dt * (0.45 if status.has("frost") else 1.0)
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
					game.say("The loot goblin is gone", Color.LIGHT_GRAY)
					game.fx.sphere(middle(), 2.0, info.color)
					game.kill_enemy(self, "none")
					return
				move_by(go, dt)
				return
			turn(gap, 9.0 * pace)
			attack = info.attacks[next_attack % info.attacks.size()]
			var reach: float = RANGES[attack] + radius
			if attack == "slam":
				reach = slam_size() * 0.8
			var sees: bool = game.clear_path(middle(), prey.position + Vector3.UP)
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
			if timer > windup * 0.3:
				turn(gap, 7.0 * pace)
			if attack == "burst":
				go = gap.normalized() * speed * 0.5
			if timer <= 0.0:
				strike(prey)
		"lunge":
			go = -global_basis.z * (15.0 if attack != "charge" else 17.0) * haste
			for t in [game.player, prey]:
				if state == "lunge" and t not in lunge_hits and flat_gap(t) < radius + 0.9 and absf(t.position.y - position.y) < height + 0.4:
					lunge_hits.append(t)
					t.take_hit(damage, position, true, self)
			if state == "lunge" and timer <= 0.0:
				rest()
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
	move_by(go, dt)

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

func slam_size() -> float:
	return 2.6 + radius * 1.6

func begin_windup() -> void:
	state = "windup"
	next_attack += 1
	windup = info.windup / haste * (1.5 if attack == "beam" else 1.0)
	timer = windup
	disc.visible = attack in ["slam", "burst"]
	if ray_mark != null: ray_mark.visible = attack == "beam"
	disc.scale = Vector3(slam_size(), 1, slam_size()) if attack == "slam" else Vector3(3.2, 1, 3.2)
	if flat_gap(game.player) < 14.0:
		game.fx.sound("warn", 0.6 if attack in UNPARRYABLE else 1.0, position)
		game.fx.sound("v_boss" if boss or mini else "v_" + kind, 1.15 if boss else (0.8 if elite else 1.0), position)

func strike(prey) -> void:
	disc.visible = false
	if ray_mark != null: ray_mark.visible = false
	var ahead := -global_basis.z
	match attack:
		"lunge", "charge":
			state = "lunge"
			timer = 0.42 if attack == "lunge" else 0.85
			lunge_hits = []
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
			state = "windup"
			windup = maxf(0.36, info.windup * 0.8 / haste)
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
		"swipe":
			for t in targets(prey):
				var gap: Vector3 = t.position - position
				var up := gap.y
				gap.y = 0
				if gap.length() < 2.5 + radius and up < height and (gap.length() < 0.3 or ahead.angle_to(gap) < 1.0):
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
	timer = info.rest / haste * randf_range(0.85, 1.2)

func parried() -> void:
	if boss:
		lose_poise(8.0)
	else:
		stagger(2.0 if not mini else 1.3)

func lose_poise(amount: float) -> void:
	if state in ["stagger", "air", "frozen"]:
		return
	poise -= amount
	if poise <= 0.0:
		stagger(2.4 if boss else 1.2)

func stagger(seconds: float) -> void:
	state = "stagger"
	timer = seconds
	disc.visible = false
	if ray_mark != null: ray_mark.visible = false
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
	react_wait -= dt
	exposed_left -= dt
	brittle_left -= dt
	hurt_time -= dt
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
	for el in status: return D.ELEMENTS[el].color * 0.4
	return Color(0.35, 0.2, 0.0) if elite else Color.BLACK

func launch(up: float) -> void:
	if dead or boss or mini or shield or info.poise >= 9.0 or state == "frozen":
		return
	state = "air"
	timer = 0.6
	velocity.y = up
	disc.visible = false

func freeze(seconds: float) -> void:
	brittle_left = seconds
	if not boss:
		state = "frozen"
		timer = seconds
		disc.visible = false

func shielded_from(at: Vector3) -> bool:
	if not shield or state in ["stagger", "air", "frozen"]:
		return false
	var gap := at - position
	gap.y = 0
	return (-global_basis.z).angle_to(gap) < 1.15

func break_shield() -> void:
	shield = false
	shield_mesh.visible = false
	game.fx.burst(middle(), Color(0.7, 0.75, 0.85), 26, 7.0)
	game.fx.number(middle(), "SHIELD BROKEN", Color.GOLD, true)
	game.fx.sound("parry", 0.6)
	stagger(1.6)

func look(dt: float) -> void:
	flash -= dt
	skin.emission = Color.WHITE if flash > 0.0 else status_glow()
	var raise := 0.0
	var warn := Color.BLACK
	if state == "windup":
		var t := 1.0 - clampf(timer / windup, 0, 1)
		raise = t * 2.2
		warn = (RED if attack in UNPARRYABLE else ORANGE) * (1.0 + t * 3.0)
		if kind in ["wisp", "skitter"]:
			skin.emission = warn * 0.5
			body.scale = Vector3.ONE * (1.0 + t * (0.7 if kind == "wisp" else 0.1))
	elif kind == "skitter":
		body.scale = Vector3.ONE
	if state == "rest":
		raise = -0.6
	if kind == "hexer":
		raise *= 0.25
	weapon_skin.emission = warn
	weapon_arm.rotation.x = lerpf(weapon_arm.rotation.x, raise, minf(1.0, (26.0 if state == "rest" else 12.0) * dt))
	body.rotation.x = lerpf(body.rotation.x, 0.35 if state == "stagger" else 0.8 if state == "air" else (-0.15 if state == "lunge" else 0.0), minf(1.0, 10.0 * dt))
