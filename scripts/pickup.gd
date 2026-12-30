extends Node3D
## Anything you can walk up to: loot, chests, shrines, the forge and the ladders.

const D := preload("res://scripts/data.gd")
const Fx := preload("res://scripts/fx.gd")
const Look := preload("res://scripts/look.gd")

var game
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
var age := 0.0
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
			var sign := Sprite3D.new()
			sign.texture = load("res://assets/icons/%s.svg" % power)
			sign.pixel_size = 0.005
			sign.modulate = color.lightened(0.3)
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
			spin.add_child(Fx.mesh(Fx.ball(0.16), Fx.glow(color, 2.0)))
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
			beam(6.0)
		"shrine":
			id = content
			color = {blood = Color(1, 0.2, 0.3), chance = Color(1, 0.8, 0.25), mirror = Color(0.6, 0.85, 1)}[id]
			Look.part(spin, "tube", Vector3(0.8, 0.35, 0.65), Vector3(0, 0.17, 0), Color(0.4, 0.36, 0.52))
			Look.part(spin, "tube", Vector3(0.35, 1.1, 0.25), Vector3(0, 0.85, 0), Color(0.55, 0.5, 0.7))
			match id:
				"blood": Look.part(spin, "gem", Vector3(0.3, 0.9, 0), Vector3(0, 1.95, 0), color, Vector3.ZERO, 0.9)
				"chance": Look.part(spin, "box", Vector3.ONE * 0.55, Vector3(0, 1.9, 0), color, Vector3(0.6, 0.6, 0), 0.5)
				"mirror": spin.add_child(Look.board(Look.disc(0.5), 0.1, color, Vector3(0, 1.95, 0), Vector3.ZERO, 0.6))
			beam(4.0)
		"ladder":
			way = content
			changes = way.changes
			var kind_of: Dictionary = game.Wild.HIDDEN if way.hidden else game.Wild.DANGER[way.danger]
			color = kind_of.color
			var wood := Fx.glow(color, 0.5) if not way.hidden else Fx.stone(Color(0.05, 0.04, 0.07))
			for x in [-0.45, 0.45]: add_child(Fx.mesh(Fx.box(Vector3(0.12, 60, 0.12)), wood, Vector3(x, 30, 0)))
			for i in 70: add_child(Fx.mesh(Fx.box(Vector3(0.9, 0.08, 0.08)), wood, Vector3(0, 0.4 + i * 0.6, 0)))
			if way.hidden: label("?", 2.9, 150)
			else:
				for i in way.danger: skull(Vector3((i - (way.danger - 1) / 2.0) * 0.62, 3.2, 0.45))
				label(kind_of.name.trim_prefix("The ").capitalize(), 2.55, 52)
		"event":
			id = content
			color = {campfire = Color(1, 0.55, 0.2), wheel = Color(1, 0.8, 0.3)}.get(id, Color(0.75, 0.6, 1))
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
	if gold > 0: label("%d gold" % gold, 2.2 if kind != "chest" else 1.5, 44)

func label(words: String, tall: float, px: int) -> void:
	var l := Label3D.new()
	l.font = load("res://assets/fonts/Cinzel.ttf")
	l.text = words
	l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	l.font_size = px
	l.outline_size = 16
	l.modulate = color.lightened(0.4)
	l.position = Vector3(0, tall, 0.45 if kind == "ladder" else 0.0)
	add_child(l)

func skull(at: Vector3) -> void:
	var s := Sprite3D.new()
	s.texture = load("res://assets/icons/skull.svg")
	s.pixel_size = 0.0012 * 512.0 / maxf(1.0, s.texture.get_width())
	s.modulate = color.lightened(0.3)
	s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	s.position = at
	add_child(s)

func beam(tall: float) -> void:
	add_child(Fx.mesh(Fx.tube(0.07, tall, 0.0), Fx.glow(color, 1.8, 0.4), Vector3(0, tall / 2, 0)))

func opened() -> void:
	spin.get_child(0).get_node("Lid").create_tween().tween_property(spin.get_child(0).get_node("Lid"), "rotation:x", 1.9, 0.25)

func _physics_process(dt: float) -> void:
	if not game.playing():
		return
	age += dt
	if kind in ["item", "relic", "rune", "tome", "flask"]:
		spin.rotation.y += 1.4 * dt
		spin.position.y = 1.0 + sin(age * 2.2) * 0.08
		if rise > 0.0:  # popping out of a chest
			rise -= dt
			spin.position.y += sin(clampf(rise / 0.5, 0, 1) * PI) * 1.6
	if kind == "orb" or (kind == "relic" and group == 0 and cost == 0 and age > 0.7):
		var gap: Vector3 = game.player.position - position
		if gap.length() < (5.0 if kind == "orb" else 3.0):
			position += gap.normalized() * minf(gap.length(), 9.0 * dt)
		if gap.length() < 1.0:
			if kind == "orb":
				game.player.heal(game.player.max_hp * 0.06, true)
				game.fx.sound("pickup")
				queue_free()
			else: game.use(self, 0)
