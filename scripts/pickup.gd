extends Node3D
## Anything on the ground: item, tome, ladder, orb.

const D := preload("res://scripts/data.gd")
const Fx := preload("res://scripts/fx.gd")

var game
var kind := ""
var item := {}          # kind "item"
var power := ""         # kind "tome"
var changes := []       # kind "ladder"
var color := Color.WHITE
var spin: Node3D
var age := 0.0

func setup(new_game, new_kind: String, content) -> void:
	game = new_game
	kind = new_kind
	spin = Node3D.new()
	add_child(spin)
	match kind:
		"item":
			item = content
			color = D.RARITIES[item.rarity].color
			spin.position.y = 0.8
			var steel := Fx.glow(color, 0.8)
			match item.slot:
				"weapon":
					var b := Fx.mesh(Fx.box(Vector3(0.05, 1.1, 0.02)), steel, Vector3(0, 0.1, 0))
					spin.add_child(b)
					spin.add_child(Fx.mesh(Fx.box(Vector3(0.3, 0.05, 0.05)), steel, Vector3(0, -0.25, 0)))
				"ring":
					var t := TorusMesh.new()
					t.inner_radius = 0.12
					t.outer_radius = 0.18
					spin.add_child(Fx.mesh(t, steel))
				"helm": spin.add_child(Fx.mesh(Fx.ball(0.25), steel))
				"chest": spin.add_child(Fx.mesh(Fx.box(Vector3(0.5, 0.6, 0.25)), steel))
				"boots":
					for x in [-0.13, 0.13]: spin.add_child(Fx.mesh(Fx.box(Vector3(0.15, 0.35, 0.3)), steel, Vector3(x, 0, 0)))
			beam(1.2 + item.rarity * 1.4)
		"tome":
			power = content
			color = D.POWERS[power].color
			spin.position.y = 0.9
			spin.add_child(Fx.mesh(Fx.box(Vector3(0.4, 0.5, 0.12)), Fx.glow(color, 1.2)))
			beam(3.0)
		"orb":
			color = Color(1, 0.25, 0.3)
			spin.position.y = 0.5
			spin.add_child(Fx.mesh(Fx.ball(0.16), Fx.glow(color, 3.0)))
		"ladder":
			changes = content
			color = Color(1, 0.35, 0.3) if changes.size() > game.base_changes() else Color(0.5, 0.85, 1)
			var wood := Fx.glow(color, 0.8)
			for x in [-0.45, 0.45]:
				add_child(Fx.mesh(Fx.box(Vector3(0.09, 30, 0.09)), wood, Vector3(x, 15, 0)))
			for i in 50:
				add_child(Fx.mesh(Fx.box(Vector3(0.9, 0.06, 0.06)), wood, Vector3(0, 0.4 + i * 0.6, 0)))
			var l := Label3D.new()
			l.font = load("res://assets/fonts/Cinzel.ttf")
			l.text = "\n".join(changes.map(func(c): return D.CHANGES[c].name)) if changes else "A quiet floor"
			l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			l.font_size = 64
			l.outline_size = 16
			l.modulate = color.lightened(0.4)
			l.position = Vector3(0, 2.9, 0)
			l.no_depth_test = true
			add_child(l)
	if kind != "orb":
		var light := OmniLight3D.new()
		light.light_color = color
		light.omni_range = 5.0
		light.light_energy = 1.2
		light.position.y = 1.2
		add_child(light)

func beam(tall: float) -> void:
	add_child(Fx.mesh(Fx.tube(0.05, tall), Fx.glow(color, 2.5, 0.35), Vector3(0, tall / 2, 0)))

func _physics_process(dt: float) -> void:
	if not game.playing():
		return
	age += dt
	if kind != "ladder":
		spin.rotation.y += 1.6 * dt
	if kind == "orb":
		var gap: Vector3 = game.player.position - position
		if gap.length() < 5.0:
			position += gap.normalized() * minf(gap.length(), 9.0 * dt)
		if gap.length() < 1.0:
			game.player.heal(game.player.max_hp * 0.1)
			game.fx.sound("pickup")
			queue_free()
