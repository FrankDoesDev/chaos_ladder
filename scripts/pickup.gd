extends Node3D
## Anything you can walk up to: loot, chests, shrines, the forge and the ladders.

const D := preload("res://scripts/data.gd")
const Fx := preload("res://scripts/fx.gd")
const Look := preload("res://scripts/look.gd")

var game
const TALL := 13.0        # of a ladder. Its top is hidden in a cloud
const RUNG := 0.6
const FIRST_RUNG := 0.4
const CLOUD := 11.6       # where the cloud hangs

var kind := ""          # item, relic, rune, tome, flask, orb, chest, shrine, forge, ladder
var item := {}          # kind "item"
var power := ""         # kind "tome"
var id := ""            # relic, rune or shrine
var heat := 2           # forge: works left
var rank := 0           # chest: 0 wooden, 1 silver, 2 golden
var changes := []       # kind "ladder"
var way := {}           # kind "ladder": {danger, hidden, scar, changes, prize}
var used := false       # an event that has happened
var trap := false       # taking it shuts the doors
var keys := 0           # chests: how many more of the group you may open
var cost := 0
var group := 0          # taking one of a group removes the others
var color := Color.WHITE
var spin: Node3D
var puffs: Node3D       # the cloud over a ladder
var storm: OmniLight3D
var signs := []         # the words and skulls on a ladder
var age := 0.0
var tags := []          # prices and counts, shown while you are in the same room
var tag_wait := 0.0
var fires: Node3D       # over a forge
var shown_heat := -1
var rise := 0.0

func setup(new_game, new_kind: String, content) -> void:
	game = new_game
	kind = new_kind
	spin = Node3D.new()
	add_child(spin)
	match kind:
		"item":
			item = content
			color = D.RARITIES[item.rarity].color
			show_model(Look.item(item), 0.95)
			beam(1.4 + item.rarity * 1.3)
		"relic":
			id = content
			color = D.RARITIES[D.RELICS[id].rarity].color
			show_model(Look.relic(id), 1.0)
			beam(1.2 + D.RELICS[id].rarity * 1.3)
		"rune":
			id = content
			color = D.RUNES[id].color
			show_model(Look.rune(id), 0.75)
			beam(2.0)
		"tome":
			power = content
			color = D.POWERS[power].color
			show_model(Look.tome(color), 0.75)
			var sign := Look.sign(D.POWERS[power].get("like", power), 0.64, color.lightened(0.3))
			sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			sign.position.y = 1.95
			add_child(sign)
			beam(2.6)
		"flask":
			color = Color(1, 0.35, 0.4)
			var f := Node3D.new()
			Look.part(f, "ball", Vector3.ONE * 0.3, Vector3(0, -0.1, 0), color, Vector3.ZERO, 0.3)
			Look.part(f, "tube", Vector3(0.1, 0.35, 0.1), Vector3(0, 0.25, 0), Look.WHITE)
			Look.part(f, "tube", Vector3(0.12, 0.12, 0.14), Vector3(0, 0.45, 0), Look.WOOD)
			show_model(f, 0.8)
		"orb":
			color = Color(1, 0.25, 0.3)
			spin.position.y = 0.5
			spin.add_child(Fx.mesh(Fx.ball(0.1), Fx.glow(color.lightened(0.5), 1.8)))
			spin.add_child(Fx.puffs(color, {size = 0.8, amount = 3, life = 0.8, speed = 0.0, local = true, grow = 0.9, energy = 1.3}))
			spin.add_child(Fx.puffs(color, {size = 0.14, amount = 8, life = 0.9, speed = 0.4, wide = 0.2, energy = 1.6}))
		"chest":
			rank = content
			color = [Color(0.85, 0.6, 0.35), Color(0.45, 0.65, 1), Color(1, 0.75, 0.25)][rank]
			keys = int(game.player.s("r_key")) if game.player != null else 0
			spin.add_child(Look.box_chest(rank))
		"forge":
			color = Color(0.35, 0.7, 1)
			Look.part(spin, "tube", Vector3(0.7, 0.5, 0.5), Vector3(0, 0.25, 0), Color(0.35, 0.3, 0.45))
			Look.part(spin, "box", Vector3(1.7, 0.4, 0.7), Vector3(0, 0.75, 0), Color(0.5, 0.55, 0.7))
			Look.part(spin, "tube", Vector3(0.3, 0.6, 0.0), Vector3(1.1, 0.78, 0), Color(0.5, 0.55, 0.7), Vector3(0, 0, -PI / 2))
			Look.part(spin, "gem", Vector3(0.2, 0.6, 0), Vector3(-0.2, 1.6, 0), color, Vector3.ZERO, 1.5)
			for x in [-2.2, 2.2]:
				Look.part(spin, "box", Vector3(0.9, 1.2, 0.9), Vector3(x, 0.6, 1), Color(0.3, 0.26, 0.34))
				Look.part(spin, "box", Vector3(0.6, 0.5, 0.95), Vector3(x, 0.6, 1), Color(1, 0.55, 0.15), Vector3.ZERO, 2.0)
		"shrine":
			id = content
			color = {blood = Color(1, 0.2, 0.3), chance = Color(1, 0.8, 0.25), mirror = Color(0.6, 0.85, 1)}[id]
			Look.part(spin, "tube", Vector3(0.8, 0.35, 0.65), Vector3(0, 0.17, 0), Color(0.4, 0.36, 0.52))
			Look.part(spin, "tube", Vector3(0.35, 1.1, 0.25), Vector3(0, 0.85, 0), Color(0.55, 0.5, 0.7))
			match id:
				"blood": Look.part(spin, "gem", Vector3(0.3, 0.9, 0), Vector3(0, 1.95, 0), color, Vector3.ZERO, 0.9)
				"chance": Look.part(spin, "box", Vector3.ONE * 0.55, Vector3(0, 1.9, 0), color, Vector3(0.6, 0.6, 0), 0.5)
				"mirror": spin.add_child(Look.board(Look.disc(0.5), 0.1, color, Vector3(0, 1.95, 0), Vector3.ZERO, 0.6))
			if id == "blood": price("35% health", 2.95)
		"ladder":
			way = content
			changes = way.changes
			var kind_of: Dictionary = game.Wild.LADDERS[way.get("kind", "plain")]
			color = kind_of.color
			cost = way.get("gold", 0)
			var wood := Fx.glow(color, 0.5) if not way.hidden else Fx.stone(Color(0.05, 0.04, 0.07))
			for x in [-0.45, 0.45]: add_child(Fx.mesh(Fx.box(Vector3(0.12, TALL, 0.12)), wood, Vector3(x, TALL / 2, 0)))
			cloud(3 if way.hidden else way.danger)
			if way.get("kind", "plain") == "guarded": for i in 4: Look.part(self, "ring", Vector3(0.42, 0, 0.55), Vector3(0, 1.0 + i * 0.75, 0.12), Color(0.5, 0.48, 0.55), Vector3(PI / 2, 0, 0.5 if i % 2 else -0.5))
			if way.get("kind", "plain") == "long": for x in [-0.72, 0.72]: add_child(Fx.mesh(Fx.box(Vector3(0.07, TALL, 0.07)), wood, Vector3(x, TALL / 2, 0)))
			if way.get("kind", "plain") == "blood": for i in 7: Look.part(self, "gem", Vector3(0.05, 0.3 + 0.12 * (i % 3), 0), Vector3(-0.42 + i * 0.14, 1.9 + 0.6 * (i % 4), 0.1), Color(0.8, 0.02, 0.1), Vector3.ZERO, 0.6)
			for i in int((TALL - 0.4) / RUNG): add_child(Fx.mesh(Fx.box(Vector3(0.9, 0.08, 0.08)), wood, Vector3(0, FIRST_RUNG + i * RUNG, 0)))
			if way.hidden: label("?", 2.9, 150)
			else:
				for i in way.danger: skull(Vector3((i - (way.danger - 1) / 2.0) * 0.62, 3.2, 0.45))
				if way.danger == 0 and way.get("kind", "plain") != "plain":
					var mark := Look.sign({kind = "boon", trade = "gamble", toll = "golden", guarded = "miniboss", blood = "blood", familiar = "echo"}.get(way.get("kind", "plain"), "climb"), 0.61, color.lightened(0.3))
					mark.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
					mark.position = Vector3(0, 3.2, 0.45)
					signs.append(mark)
					add_child(mark)
				label(kind_of.sign, 2.55, 52)
				if cost > 0: label("%d gold" % cost, 2.1, 38)
		"secret":
			id = content
			var info: Dictionary = game.deep.info(id)
			color = info.color
			spin.position.y = 1.5
			spin.add_child(Fx.mesh(Fx.gem(0.42, 1.0), Fx.glow(color, 1.5)))
			for i in 3: Look.part(spin, "ring", Vector3(0.75 + i * 0.22, 0, 0.82 + i * 0.22), Vector3.ZERO, color, Vector3(0.5 * i, 0, 0.7 - 0.6 * i), 1.6)
			var mark := Look.sign(info.art, 0.9, color.lightened(0.45))
			mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			mark.position.y = 3.0
			add_child(mark)
			beam(9.0)
		"event":
			id = content
			color = {campfire = Color(1, 0.55, 0.2), suffering = Color(1, 0.12, 0.2), home = Color(1, 0.85, 0.55), wheel = Color(1, 0.8, 0.3)}.get(id, Color(0.75, 0.6, 1))
			spin.add_child(Look.scene(id))
			beam(3.5)
	if kind not in ["orb", "chest"]:
		var light := OmniLight3D.new()
		light.light_color = color
		light.omni_range = 4.0
		light.light_energy = 0.9
		light.position.y = 1.2
		add_child(light)

func show_model(model: Node3D, size: float) -> void:
	spin.position.y = 1.0
	model.scale *= size
	spin.add_child(model)

func set_cost(gold: int) -> void:
	cost = gold
	if gold > 0: price("%d gold" % gold, {chest = 1.75, shrine = 2.95}.get(kind, 2.15))

func label(words: String, tall: float, px: int) -> void:
	var l := Label3D.new()
	l.font = load("res://assets/fonts/Cinzel.ttf")
	l.text = words
	l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	l.font_size = px
	l.outline_size = 16
	l.modulate = color.lightened(0.4)
	l.position = Vector3(0, tall, 0.45 if kind == "ladder" else 0.0)
	signs.append(l)
	add_child(l)

func price(words: String, tall: float) -> void:
	## Large, over everything that glows, and only in the room you are in. See _physics_process.
	label(words, tall, 76)
	var l: Label3D = signs[-1]
	l.font = load("res://assets/fonts/AlegreyaSans-Bold.ttf")
	l.outline_size = 22
	l.pixel_size = 0.0075
	l.outline_modulate = Color(0.03, 0.02, 0.06, 0.95)
	l.modulate = Color(1, 0.88, 0.45) if "gold" in words else Color(1, 0.55, 0.5) if "health" in words else Color(1, 0.8, 0.5)
	l.no_depth_test = true
	l.render_priority = 20
	l.outline_render_priority = 19
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.visible = false
	tags.append(l)

func show_heat() -> void:
	## One flame for everything the forge can still do, and a dead coal for what it has done.
	shown_heat = heat
	if fires != null: fires.queue_free()
	fires = Node3D.new()
	add_child(fires)
	var all := maxi(heat, game.WORKS)
	for i in all:
		var at := Vector3((i - (all - 1) / 2.0) * 0.62, 2.15, 0)
		fires.add_child(Fx.mesh(Fx.ball(0.17), Fx.glow(Color(1, 0.75, 0.3), 1.5) if i < heat else Fx.stone(Color(0.13, 0.12, 0.16)), at))
		if i < heat:
			var f := Fx.flame(0.6, 0.85, Color(1, 0.5, 0.12))
			f.position = at - Vector3.UP * 0.2
			fires.add_child(f)
	tags = tags.filter(func(l): return not l.has_meta("heat"))
	for l in signs.filter(func(x): return x.has_meta("heat")):
		signs.erase(l)
		l.queue_free()
	price("%d use%s left" % [heat, "" if heat == 1 else "s"] if heat > 0 else "Cold", 3.2)
	signs[-1].set_meta("heat", true)

func skull(at: Vector3) -> void:
	var s := Look.sign("skull", 0.61, color.lightened(0.3))
	s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	s.position = at
	signs.append(s)
	add_child(s)

func cloud(wild: int) -> void:
	## Where the ladder goes. It glows in the ladder's color: the more dangerous, the bigger, darker and more restless.
	puffs = Node3D.new()
	puffs.position.y = CLOUD
	add_child(puffs)
	var dice := RandomNumberGenerator.new()
	dice.seed = 7 + wild
	var pale := color.lerp(Color.WHITE, 0.62 - 0.14 * wild) if not way.hidden else Color(0.13, 0.1, 0.2)
	var top := Fx.stone(pale)
	top.emission_enabled = true
	top.emission = color
	top.emission_energy_multiplier = 0.22
	var heart := Fx.glow(color.lerp(Color.WHITE, 0.15), 1.5)
	var wide := 2.0 + 0.45 * wild
	for i in 12 + 3 * wild:
		var a := TAU * i / (12 + 3 * wild) * 2.0
		var far := wide * (0.35 if i % 2 else 0.95) * dice.randf_range(0.8, 1.15)
		var ball := Fx.mesh(Fx.ball(dice.randf_range(0.75, 1.2) * (1.25 if i % 2 else 0.9)), top, Vector3(cos(a) * far, dice.randf_range(0.1, 0.9) + (0.8 if i % 2 else 0.0), sin(a) * far * 0.8))
		ball.scale.y = 0.72
		puffs.add_child(ball)
	for i in 5:  # the glow shines out from under it
		var a := TAU * i / 5.0
		var ball := Fx.mesh(Fx.ball(0.85), heart, Vector3(cos(a) * wide * 0.45, -0.2, sin(a) * wide * 0.4))
		ball.scale.y = 0.5
		puffs.add_child(ball)
	puffs.add_child(Fx.puffs(pale.lerp(color, 0.25), {ragged = 1.0, size = 2.2, amount = 16, life = 3.0, speed = 0.4, grow = 1.3, area = Vector3(wide * 1.25, 0.6, wide), local = true, hot = 0.2}))
	for part in puffs.get_children(): part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	storm = OmniLight3D.new()
	storm.light_color = color
	storm.omni_range = 13.0
	storm.light_energy = 2.2 + 0.5 * wild
	storm.position.y = CLOUD - 1.8
	add_child(storm)

func beam(tall: float) -> void:
	var ray := Fx.shaft(0.16, tall, color, {energy = 1.2, foot = 0.0, hot = 0.4})
	ray.position.y = tall / 2
	add_child(ray)
	var motes := Fx.puffs(color.lightened(0.2), {size = 0.13, amount = 6, life = 1.6, speed = 0.15, fall = Vector3(0, 0.5, 0), area = Vector3(0.35, 0.1, 0.35), energy = 1.5})
	motes.position.y = 0.3
	motes.visibility_range_end = 30.0
	add_child(motes)

func opened() -> void:
	spin.get_child(0).get_node("Lid").create_tween().tween_property(spin.get_child(0).get_node("Lid"), "rotation:x", 1.9, 0.25)

func _physics_process(dt: float) -> void:
	if not game.playing():
		return
	age += dt
	if kind == "forge" and heat != shown_heat: show_heat()
	if tags:
		tag_wait -= dt
		if tag_wait <= 0.0:
			tag_wait = 0.15
			var near: bool = game.player.position.distance_to(position) < 16.0 and game.arena.room_at(game.player.position) == game.arena.room_at(position)
			for l in tags: if is_instance_valid(l): l.visible = near
	if puffs != null:
		puffs.rotation.y += dt * (0.05 + 0.07 * way.danger)
		puffs.position.y = CLOUD + sin(age * 0.9) * 0.12
		if way.danger >= 2 or way.hidden:  # sheet lightning
			storm.light_energy = move_toward(storm.light_energy, 2.6, 22.0 * dt)
			if randf() < dt * (0.35 + 0.35 * way.danger): storm.light_energy = 9.0
	if kind in ["item", "relic", "rune", "tome", "flask"]:
		spin.rotation.y += 1.4 * dt
		spin.position.y = 1.0 + sin(age * 2.2) * 0.08
		if rise > 0.0:  # popping out of a chest
			rise -= dt
			spin.position.y += sin(clampf(rise / 0.5, 0, 1) * PI) * 1.6
	if kind == "orb" or (kind == "relic" and group == 0 and cost == 0 and age > 0.7):
		var gap: Vector3 = game.player.position - position
		if gap.length() < (5.0 if kind == "orb" else 3.0):
			position += gap.normalized() * minf(gap.length(), (9.0 if gap.length() < 5.0 else 16.0) * dt)
		if gap.length() < 1.0:
			if kind == "orb":
				game.player.heal(game.player.max_hp * 0.06 * (1.0 + 0.3 * game.player.s("r_spoon")), true)
				game.fx.sound("pickup")
				queue_free()
			else: game.use(self, 0)
