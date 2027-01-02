extends RefCounted
## What every item looks like. Models are simple shapes, but each has its own outline.
## Weapons point along -Z with the grip at the origin. Everything else stands on +Y.

const D := preload("res://scripts/data.gd")
const Models := preload("res://scripts/models.gd")
const Fx := preload("res://scripts/fx.gd")

const STEEL := Color(0.86, 0.9, 0.97)
const WOOD := Color(0.45, 0.26, 0.16)
const DARK := Color(0.16, 0.13, 0.2)
const GOLD := Color(1.0, 0.78, 0.25)
const WHITE := Color(1, 0.98, 0.94)
const RED := Color(0.9, 0.18, 0.2)

static func skin(color: Color, shine := 0.0) -> StandardMaterial3D:
	var m := Fx.stone(color)
	if shine > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = shine
	return m

static func part(root: Node3D, shape: String, dims: Vector3, at: Vector3, color: Color, turn := Vector3.ZERO, shine := 0.0) -> MeshInstance3D:
	## box: size. ball: radii. tube: bottom radius, height, top radius. ring: inner, -, outer. gem: radius, height.
	var mesh: Mesh
	match shape:
		"box": mesh = Fx.box(dims)
		"ball": mesh = Fx.ball(1.0)
		"tube": mesh = Fx.tube(dims.x, dims.y, dims.z)
		"gem": mesh = Fx.gem(dims.x, dims.y)
		"ring":
			var t := TorusMesh.new()
			t.inner_radius = dims.x
			t.outer_radius = dims.z
			t.rings = 24
			t.ring_segments = 8
			mesh = t
	var m := Fx.mesh(mesh, skin(color, shine), at)
	m.rotation = turn
	if shape == "ball": m.scale = dims
	root.add_child(m)
	return m

static func board(points: PackedVector2Array, thick: float, color: Color, at := Vector3.ZERO, turn := Vector3.ZERO, shine := 0.0) -> MeshInstance3D:
	var m := Fx.mesh(Fx.plate(points, thick), skin(color, shine), at)
	m.rotation = turn
	return m

static func star(outer: float, inner: float, tips: int, spin := 0.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in tips * 2:
		var a := PI * i / tips + PI / 2 + spin
		out.append(Vector2(cos(a), sin(a)) * (outer if i % 2 == 0 else inner))
	return out

static func crescent(r: float, thick: float, from: float, to: float, steps := 12) -> PackedVector2Array:
	## A curved blade: thin at both ends.
	var out := PackedVector2Array()
	for i in steps + 1:
		out.append(Vector2.from_angle(lerpf(from, to, float(i) / steps)) * r)
	for i in range(steps - 1, 0, -1):
		var f := float(i) / steps
		out.append(Vector2.from_angle(lerpf(from, to, f)) * (r - thick * sin(f * PI)))
	return out

static func disc(r: float, sides := 20) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in sides: out.append(Vector2.from_angle(TAU * i / sides) * r)
	return out

static func pts(list: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(0, list.size(), 2): out.append(Vector2(list[i], list[i + 1]))
	return out

static func sign(icon: String, tall: float, color: Color) -> Sprite3D:
	## An icon standing in the world, as tall as asked whatever size its picture has.
	var s := Sprite3D.new()
	s.texture = load("res://assets/icons/%s.svg" % icon)
	s.pixel_size = tall / s.texture.get_height()
	s.modulate = color
	return s

# --- Weapons ---

static func tints(rarity: int, hue: float, soft := 0.75) -> Dictionary:
	## The colors of a piece of gear: metal and trim show its rarity, dye and gems its own hue.
	var trim: Color = D.RARITIES[rarity].color
	var metal: Color = [Color(0.45, 0.48, 0.6), Color(0.8, 0.82, 0.88), GOLD][mini(2, int(rarity / 1.5))]
	return {trim = Models.paint(trim, 0.25), metal = Models.paint(metal), dye = Models.paint(Color.from_hsv(hue, 0.65, soft)), gem = Fx.glow(trim if soft < 0.8 else Color.from_hsv(hue, 0.5, 1.0), 1.2), rune = Fx.glow(Color.from_hsv(hue, 0.6, 1), 1.8)}

static func weapon(item: Dictionary, blade: Material) -> Node3D:
	## "blade" is shared by all cutting parts, so that an element can color them.
	var roles := tints(item.rarity, item.hue)
	roles.blade = blade
	var root := Models.build("w_%s_%d" % [D.form(item.type), item.shape], roles)
	if item.rarity >= 3:  # the finest weapons carry rings of light
		for i in item.rarity - 2:
			part(root, "ring", Vector3(0.1 + i * 0.03, 0, 0.115 + i * 0.03), Vector3(0, 0, -0.32 - i * 0.22), D.RARITIES[item.rarity].color, Vector3(PI / 2, 0, 0), 1.2)
	return root

static func blade_skin(item: Dictionary) -> StandardMaterial3D:
	var tint := Color.from_hsv(item.hue, 0.14 + 0.06 * item.rarity, 0.98)
	var m := Models.paint(tint, 0.04)
	m.emission = D.RARITIES[item.rarity].color
	return m

# --- Off hand ---

static func offhand(item: Dictionary) -> Node3D:
	var type: String = D.OFFHANDS[item.type].get("like", item.type)
	return Models.build("o_shield_%d" % item.shape if type == "shield" else "o_" + type, tints(item.rarity, item.hue, 0.85))

# --- Things worn ---

static func armor(piece: String, style: String, main: Color, accent: Color) -> Node3D:
	return Models.build("a_%s_%s" % [piece, D.SETS[style].get("like", style)], {main = Models.paint(main), main2 = Models.paint(main.darkened(0.3)), accent = Models.paint(accent), gem = Fx.glow(accent.lightened(0.3), 1.2)})

static func helm(style: String, main: Color, accent: Color) -> Node3D:
	## Sits on a head of radius 0.27 at the origin.
	return armor("helm", style, main, accent)

static func chest(style: String, main: Color, accent: Color) -> Node3D:
	## Around a body whose waist is the origin, shoulders at +0.45.
	return armor("chest", style, main, accent)

static func glove(style: String, main: Color, accent: Color) -> Node3D:
	## Along Y, hand at the bottom.
	return armor("glove", style, main, accent)

static func boot(style: String, main: Color, accent: Color) -> Node3D:
	## Knee at the top, sole at the origin.
	return armor("boot", style, main, accent)

static func cape(style: String, main: Color, accent: Color) -> Node3D:
	## Hangs down from the origin.
	return armor("cape", style, main, accent)

static func jewel(item: Dictionary) -> Node3D:
	var root := Node3D.new()
	var trim: Color = D.RARITIES[item.rarity].color
	var stone := Color.from_hsv(item.hue, 0.75, 1.0)
	if item.slot == "amulet":
		part(root, "ring", Vector3(0.26, 0, 0.29), Vector3(0, 0.16, 0), GOLD, Vector3(PI / 2, 0, 0))
		match int(item.shape):
			0: part(root, "gem", Vector3(0.15, 0.36, 0), Vector3(0, -0.24, 0), stone, Vector3.ZERO, 0.4)
			1: root.add_child(board(crescent(0.2, 0.15, PI * 0.7, PI * 2.3), 0.08, stone, Vector3(0, -0.26, 0), Vector3.ZERO, 0.3))
			2: root.add_child(board(star(0.21, 0.09, 5), 0.08, stone, Vector3(0, -0.26, 0), Vector3.ZERO, 0.3))
		part(root, "ball", Vector3.ONE * 0.05, Vector3(0, -0.06, 0), trim)
	else:
		part(root, "ring", Vector3(0.2, 0, 0.28), Vector3.ZERO, trim if item.shape == 1 else GOLD, Vector3(PI / 2 - 0.35, 0, 0))
		match int(item.shape):
			0: part(root, "gem", Vector3(0.13, 0.26, 0), Vector3(0, 0.3, 0), stone, Vector3.ZERO, 0.5)
			1: for i in 3: part(root, "ball", Vector3.ONE * 0.075, Vector3((i - 1) * 0.13, 0.27 - absf(i - 1) * 0.04, 0.02), stone, Vector3.ZERO, 0.5)
			2: part(root, "box", Vector3(0.24, 0.16, 0.16), Vector3(0, 0.28, 0), stone, Vector3(0, 0.4, 0), 0.4)
	return root

static func item(it: Dictionary) -> Node3D:
	## Any piece of equipment, on its own, about one unit tall.
	var root := Node3D.new()
	var body: Node3D
	var up := Vector3.ZERO
	var size := 1.0
	var type: String = D.form(it.type) if it.slot == "weapon" else D.OFFHANDS[it.type].get("like", it.type) if it.slot == "offhand" else ""
	match it.slot:
		"weapon":
			body = weapon(it, blade_skin(it))
			var upright := Basis(Vector3.UP, PI / 2) * Basis(Vector3.RIGHT, PI / 2)  # point up, flat side to the front
			body.basis = upright
			var long: float = {longsword = 1.35, katana = 1.42, rapier = 1.45, greatsword = 1.95, daggers = 0.72, spear = 2.0, axe = 1.45, hammer = 1.45, scythe = 2.1, runeblade = 1.35, glaive = 1.95, claws = 0.75, nodachi = 1.95, cleaver = 1.1}[type]
			size = 1.25 / long
			up = Vector3(0, -0.42, 0)
			if type in ["daggers", "claws"]:
				body.basis = Basis(Vector3.BACK, 0.35) * upright
				var second := weapon(it, blade_skin(it))
				second.basis = Basis(Vector3.BACK, -0.35) * upright
				second.scale = Vector3.ONE * size * 0.85
				second.position = Vector3(0.2, -0.36, 0.08)
				body.scale = Vector3.ONE * 0.85
				up = Vector3(-0.2, -0.36, 0)
				root.add_child(second)
				size *= 0.85
				root.scale = Vector3.ONE * 0.85
			if type in ["spear", "scythe", "axe", "hammer", "glaive"]: up.y = {glaive = -0.27, spear = -0.27, scythe = -0.22, axe = -0.24, hammer = -0.22}[type]
		"offhand":
			body = offhand(it)
			if type in ["skull", "banner"]: body.rotation.y = PI
		"amulet", "ring":
			body = jewel(it)
			size = 1.3
		_:
			var set_info: Dictionary = D.SETS[it.style]
			match it.slot:
				"helm":
					body = helm(it.style, set_info.main, set_info.accent)
					size = 1.15
					up = Vector3(0, -0.22, 0)
				"chest":
					body = chest(it.style, set_info.main, set_info.accent)
					up = Vector3(0, -0.05, 0)
				"gloves", "boots":
					body = Node3D.new()
					for x in [-1, 1]:
						var one := glove(it.style, set_info.main, set_info.accent) if it.slot == "gloves" else boot(it.style, set_info.main, set_info.accent)
						one.position = Vector3(x * 0.13, 0, x * 0.05)
						one.rotation = Vector3(0, 0.5, x * -0.12)
						body.add_child(one)
					size = 1.9
					up = Vector3(0, -0.14 if it.slot == "gloves" else -0.4, 0)
				"cape":
					body = cape(it.style, set_info.main, set_info.accent)
					up = Vector3(0, 0.45, 0)
	if it.slot in ["helm", "chest", "gloves", "boots"]: body.rotation.y = PI
	body.scale = Vector3.ONE * size
	body.position = up
	root.add_child(body)
	return root

# --- Relics ---

static func relic(id: String) -> Node3D:
	var r := Node3D.new()
	var info: Dictionary = D.RELICS[id]
	if info.has("fused"):  # both of its parts, joined by a golden ring
		for i in 2:
			var half := relic(info.fused[i])
			half.scale = Vector3.ONE * 0.62
			half.position = Vector3(-0.19 + i * 0.38, 0.14 - i * 0.28, 0.0)
			r.add_child(half)
		part(r, "ring", Vector3(0.43, 0, 0.49), Vector3.ZERO, GOLD, Vector3(PI / 2, 0, 0), 0.5)
		return r
	return Models.build("r_" + info.get("like", id))

static func rune(id: String) -> Node3D:
	var r := Node3D.new()
	var c: Color = D.RUNES[id].color
	r.add_child(board(pts([-0.26, -0.4, 0.26, -0.4, 0.36, 0, 0.26, 0.4, -0.26, 0.4, -0.36, 0]), 0.14, Color(0.3, 0.28, 0.4)))
	r.add_child(board(star(0.28, 0.1, 3 + D.RUNES.keys().find(id) % 5), 0.19, c, Vector3.ZERO, Vector3.ZERO, 1.2))
	return r

static func tome(color: Color) -> Node3D:
	var r := Node3D.new()
	part(r, "box", Vector3(0.62, 0.8, 0.2), Vector3.ZERO, color.darkened(0.3))
	part(r, "box", Vector3(0.58, 0.74, 0.14), Vector3(0.04, 0, 0), WHITE)
	part(r, "ring", Vector3(0.15, 0, 0.21), Vector3(-0.02, 0, 0.1), GOLD, Vector3(PI / 2, 0, 0))
	part(r, "gem", Vector3(0.11, 0.26, 0), Vector3(-0.02, 0, 0.1), color, Vector3.ZERO, 1.0)
	return r

static func box_chest(rank: int, lid_open := 0.0) -> Node3D:
	## 0 wooden, 1 silver, 2 golden.
	var r := Models.build("chest_%d" % rank)
	r.get_node("Lid").rotation.x = lid_open
	return r

static func scene(id: String) -> Node3D:
	## What stands in the room of an event.
	var n := Node3D.new()
	n.rotation.y = PI  # faces the door most people come from
	if Models.has(id):
		n.add_child(Models.build(id))
		return n
	var stone := Color(0.5, 0.47, 0.6)
	match id:
		"suffering":  # a door that is not there, with rungs all the way around it
			n.add_child(Fx.mesh(Fx.tube(1.75, 0.05), Fx.glow(Color(0.09, 0.0, 0.03), 0.4), Vector3(0, 2.4, 0)))
			n.get_child(-1).rotation.x = PI / 2
			for i in 4: n.add_child(Fx.mesh(Fx.tube(1.5 - i * 0.36, 0.05), Fx.glow([Color(0.35, 0.0, 0.08), Color(0.65, 0.02, 0.1), Color(0.95, 0.12, 0.12), Color(1, 0.7, 0.5)][i], 0.8 + i * 0.4), Vector3(0.05 * i, 2.4 + 0.05 * i, -0.05 - 0.03 * i)))
			for i in 4: n.get_child(-1 - i).rotation.x = PI / 2
			for i in 18:
				var a := i * TAU / 18
				part(n, "box", Vector3(0.12, 0.75 + 0.3 * (i % 2), 0.12), Vector3(sin(a) * 2.0, 2.4 + cos(a) * 2.0, 0), Color(0.12, 0.05, 0.12) if i % 3 else Color(0.8, 0.12, 0.16), Vector3(0, 0, -a), 0.0 if i % 3 else 1.2)
			for r in [1.82, 2.2]: part(n, "ring", Vector3(r, 0, r + 0.09), Vector3(0, 2.4, 0), Color(0.12, 0.05, 0.12), Vector3(PI / 2, 0, 0))
			for s in [-1, 1]: part(n, "box", Vector3(0.7, 0.5, 0.9), Vector3(s * 1.2, 0.2, 0), Color(0.2, 0.1, 0.2), Vector3(0, s * 0.3, 0))
		"home":
			part(n, "box", Vector3(2.4, 3.2, 0.5), Vector3(0, 1.6, 0.3), Color(0.86, 0.74, 0.6))
			part(n, "box", Vector3(2.8, 0.35, 0.9), Vector3(0, 3.25, 0.2), Color(0.75, 0.3, 0.26))
			part(n, "box", Vector3(1.3, 2.3, 0.12), Vector3(0, 1.15, 0.02), Color(1, 0.82, 0.5), Vector3.ZERO, 1.1)
			part(n, "box", Vector3(1.3, 2.3, 0.1), Vector3(-0.98, 1.15, -0.5), Color(0.45, 0.6, 0.45), Vector3(0, 1.1, 0))
			for i in 3: part(n, "box", Vector3(1.5 + i * 0.3, 0.12, 0.4), Vector3(0, 0.06, -0.3 - i * 0.4), Color(0.7, 0.62, 0.6))
			part(n, "ball", Vector3.ONE * 0.16, Vector3(0.95, 2.2, -0.05), Color(1, 0.85, 0.5), Vector3.ZERO, 1.8)
		"campfire":
			for i in 7: part(n, "box", Vector3(0.3, 0.24, 0.24), Vector3(sin(i * TAU / 7) * 0.75, 0.1, cos(i * TAU / 7) * 0.75), stone.darkened(0.2 + 0.05 * (i % 3)), Vector3(0, i, 0))
			for i in 3: part(n, "tube", Vector3(0.04, 0.95, 0.04), Vector3(0, 0.25, 0), Color(0.35, 0.2, 0.13), Vector3(1.1, i * TAU / 3, 0))
			n.add_child(Fx.flame(1.5, 2.0, Color(1, 0.45, 0.12)))
			n.add_child(Fx.puffs(Color(1, 0.7, 0.3), {size = 0.12, amount = 10, life = 1.6, speed = 0.6, fall = Vector3(0, 1.8, 0), wide = 0.3, energy = 1.7}))
			part(n, "box", Vector3(1.5, 0.3, 0.4), Vector3(0, 0.15, 1.7), Color(0.4, 0.26, 0.17))
		"wheel":
			for s in [-1, 1]: part(n, "box", Vector3(0.16, 2.0, 0.16), Vector3(s * 0.2, 0.9, 0.35), Color(0.4, 0.26, 0.17), Vector3(0, 0, s * 0.25))
			for i in 8:
				var a := i * TAU / 8
				var wedge := PackedVector2Array([Vector2.ZERO, Vector2(sin(a), cos(a)) * 1.1, Vector2(sin(a + TAU / 16), cos(a + TAU / 16)) * 1.14, Vector2(sin(a + TAU / 8), cos(a + TAU / 8)) * 1.1])
				n.add_child(board(wedge, 0.12, Color(0.1, 0.08, 0.14) if i == 0 else [Color(0.9, 0.3, 0.3), Color(0.95, 0.75, 0.25), Color(0.3, 0.7, 0.75)][i % 3], Vector3(0, 1.6, 0)))
			part(n, "ball", Vector3(0.16, 0.16, 0.16), Vector3(0, 1.6, -0.08), Color(1, 0.85, 0.4), Vector3.ZERO, 0.6)
			part(n, "box", Vector3(0.14, 0.3, 0.14), Vector3(0, 2.85, -0.05), Color(1, 0.9, 0.7), Vector3(0, 0, 0.785))
		"well", "fountain":
			for i in 10: part(n, "box", Vector3(0.62, 0.8, 0.3), Vector3(sin(i * TAU / 10) * 0.95, 0.4, cos(i * TAU / 10) * 0.95), stone.lightened(0.06 * (i % 3)), Vector3(0, i * TAU / 10, 0))
			n.add_child(Fx.mesh(Fx.tube(0.85, 0.06), Fx.glow(Color(0.25, 0.75, 1), 1.0), Vector3(0, 0.6, 0)))
			if id == "well":
				for s in [-1, 1]: part(n, "box", Vector3(0.14, 1.7, 0.14), Vector3(s * 0.95, 1.4, 0), Color(0.4, 0.26, 0.17))
				for s in [-1, 1]: part(n, "box", Vector3(1.4, 0.1, 1.5), Vector3(s * 0.55, 2.35, 0), Color(0.65, 0.25, 0.3), Vector3(0, 0, -s * 0.6))
			else: part(n, "tube", Vector3(0.2, 1.5, 0.2), Vector3(0, 1.0, 0), stone.lightened(0.15))
		"clock":
			part(n, "box", Vector3(0.8, 2.3, 0.6), Vector3(0, 1.15, 0), Color(0.42, 0.24, 0.17))
			part(n, "box", Vector3(1.0, 0.2, 0.8), Vector3(0, 2.4, 0), Color(0.55, 0.33, 0.2))
			n.add_child(board(disc(0.32), 0.08, Color(0.95, 0.9, 0.75), Vector3(0, 1.85, -0.32)))
			part(n, "box", Vector3(0.05, 0.28, 0.04), Vector3(0, 1.95, -0.4), Color(0.1, 0.08, 0.12))
			part(n, "ball", Vector3(0.13, 0.13, 0.05), Vector3(0, 0.95, -0.34), Color(1, 0.8, 0.35), Vector3.ZERO, 0.6)
		"tea", "cards":
			part(n, "tube", Vector3(0.8, 0.1, 0.8), Vector3(0, 0.7, 0), Color(0.5, 0.3, 0.2))
			part(n, "tube", Vector3(0.12, 0.7, 0.12), Vector3(0, 0.35, 0), Color(0.36, 0.22, 0.16))
			if id == "cards":
				for i in 3: part(n, "box", Vector3(0.3, 0.02, 0.46), Vector3((i - 1) * 0.42, 0.77, 0), Color(0.75, 0.2, 0.3), Vector3(0, (i - 1) * -0.2, 0))
			else:
				part(n, "ball", Vector3(0.25, 0.21, 0.25), Vector3(0, 0.95, 0), Color(0.5, 0.8, 0.75), Vector3.ZERO, 0.4)
				part(n, "ball", Vector3(0.05, 0.05, 0.05), Vector3(0, 1.2, 0), Color(1, 0.8, 0.4))
				for i in 5: part(n, "tube", Vector3(0.09, 0.14, 0.09), Vector3(sin(i * TAU / 5) * 0.58, 0.82, cos(i * TAU / 5) * 0.58), Color(0.95, 0.93, 0.85))
		"nest":
			for i in 12: part(n, "box", Vector3(0.75, 0.16, 0.16), Vector3(sin(i * TAU / 12) * 0.7, 0.12 + 0.12 * (i % 3), cos(i * TAU / 12) * 0.7), Color(0.5, 0.36, 0.2).lightened(0.05 * (i % 4)), Vector3(0, i * TAU / 12 + 0.3, 0.15))
			part(n, "ball", Vector3(0.35, 0.475, 0.35), Vector3(0, 0.6, 0), Color(0.55, 0.9, 0.8))
			for i in 4: part(n, "ball", Vector3(0.075, 0.075, 0.04), Vector3(0.2 * (i % 2) - 0.1, 0.45 + 0.16 * i, -0.33), Color(0.3, 0.6, 0.65))
		"mirror":
			part(n, "box", Vector3(1.3, 2.3, 0.14), Vector3(0, 1.3, 0), Color(0.85, 0.7, 0.4), Vector3.ZERO, 0.5)
			n.add_child(Fx.mesh(Fx.box(Vector3(1.05, 2.05, 0.08)), Fx.glow(Color(0.6, 0.75, 1), 0.5), Vector3(0, 1.3, -0.06)))
			for i in 4: part(n, "box", Vector3(0.03, 0.75, 0.03), Vector3(0.1, 1.5, -0.12), Color(0.08, 0.06, 0.12), Vector3(0, 0, i * 0.85 + 0.2))
		"bleeding":
			part(n, "box", Vector3(1.6, 2.6, 0.3), Vector3(0, 1.3, 0.2), Color(0.35, 0.12, 0.17))
			for s in [-1, 1]: part(n, "box", Vector3(0.26, 2.8, 0.5), Vector3(s * 0.9, 1.4, 0.2), stone)
			part(n, "box", Vector3(2.1, 0.3, 0.5), Vector3(0, 2.9, 0.2), stone)
			part(n, "tube", Vector3(0.35, 0.2, 0.35), Vector3(0, 0.75, -0.5), stone.lightened(0.2))
			part(n, "tube", Vector3(0.12, 0.7, 0.12), Vector3(0, 0.35, -0.5), stone)
		"knives":
			part(n, "box", Vector3(1.5, 0.85, 0.9), Vector3(0, 0.42, 0), stone)
			for i in 6: part(n, "box", Vector3(0.09, 0.7, 0.03), Vector3((i - 2.5) * 0.23, 1.1, 0.1 * (i % 2)), Color(0.85, 0.88, 0.95), Vector3(0, 0, (i - 2.5) * 0.12), 0.7)
		"voice":
			part(n, "box", Vector3(2.0, 2.4, 0.5), Vector3(0, 1.2, 0), stone.darkened(0.2))
			part(n, "ball", Vector3(0.5, 0.25, 0.15), Vector3(0, 0.95, -0.2), Color(0.06, 0.04, 0.09))
			for s in [-1, 1]: n.add_child(Fx.mesh(Fx.ball(0.13), Fx.glow(Color(1, 0.4, 0.3), 1.6), Vector3(s * 0.4, 1.75, -0.24)))
		"bridge":
			for i in 7: part(n, "box", Vector3(0.7, 0.07, 0.12), Vector3(0, 0.5 + i * 0.6, 0), Color(0.55, 0.38, 0.24))
			for s in [-1, 1]: part(n, "box", Vector3(0.05, 4.6, 0.05), Vector3(s * 0.32, 2.4, 0), Color(0.8, 0.68, 0.45))
		"smith":
			part(n, "box", Vector3(1.0, 0.3, 0.45), Vector3(0, 0.85, 0), Color(0.25, 0.25, 0.32), Vector3.ZERO, 0.4)
			part(n, "box", Vector3(0.45, 0.7, 0.4), Vector3(0, 0.4, 0), Color(0.25, 0.25, 0.32))
			part(n, "box", Vector3(0.3, 0.2, 0.2), Vector3(0.2, 1.1, 0), Color(0.6, 0.6, 0.68), Vector3(0, 0.4, 0), 0.4)
			part(n, "tube", Vector3(0.025, 0.8, 0.025), Vector3(0.45, 1.15, 0.15), Color(0.45, 0.28, 0.18), Vector3(0, 0, 1.3))
			for i in 3: part(n, "tube", Vector3(0.2, 0.55, 0.2), Vector3(-1.0 + i * 0.15, 0.28 + (0.55 if i == 2 else 0.0), 0.7 - (i % 2) * 0.5), Color(0.5, 0.32, 0.2))
	return n
