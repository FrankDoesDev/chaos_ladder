extends RefCounted
## What every item looks like. Models are simple shapes, but each has its own outline.
## Weapons point along -Z with the grip at the origin. Everything else stands on +Y.

const D := preload("res://scripts/data.gd")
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

# --- Weapons ---

static func weapon(item: Dictionary, blade: Material) -> Node3D:
	## "blade" is shared by all cutting parts, so that an element can color them.
	var root := Node3D.new()
	var trim: Color = D.RARITIES[item.rarity].color
	var dye := Color.from_hsv(item.hue, 0.65, 0.75)
	var metal: Color = [Color(0.45, 0.48, 0.6), Color(0.8, 0.82, 0.88), GOLD][mini(2, int(item.rarity / 1.5))]
	# Boards are drawn with X as length and Y as width, then turned to point forward.
	var edge := func(points: PackedVector2Array, thick: float, at := Vector3.ZERO) -> MeshInstance3D:
		var m := Fx.mesh(Fx.plate(points, thick), blade, at)
		m.rotation = Vector3(0, PI / 2, 0)
		root.add_child(m)
		return m
	var flat := func(points: PackedVector2Array, thick: float, color: Color, shine := 0.0) -> void:
		root.add_child(board(points, thick, color, Vector3.ZERO, Vector3(0, PI / 2, 0), shine))
	var grip := func(long: float, thick := 0.022, back := 0.0) -> void:
		part(root, "tube", Vector3(thick, long, thick), Vector3(0, 0, back), dye.darkened(0.25), Vector3(PI / 2, 0, 0))
		for i in int(long / 0.07): part(root, "ring", Vector3(thick * 0.7, 0, thick * 1.35), Vector3(0, 0, back - long / 2 + 0.05 + i * 0.07), dye.lightened(0.2), Vector3(PI / 2, 0, 0))
	var guard := func(tall: float) -> void:
		match int(item.shape):
			0: part(root, "box", Vector3(0.045, tall, 0.035), Vector3(0, 0, -0.1), metal)
			1: flat.call(crescent(tall * 0.6, 0.09, PI * 0.62, PI * 1.38) if tall > 0.2 else disc(tall * 0.4), 0.06, metal)
			2: flat.call(pts([0.04, -tall / 2, 0.13, -tall / 2, 0.17, 0, 0.13, tall / 2, 0.04, tall / 2]), 0.06, metal)
		part(root, "gem", Vector3(0.035, 0.1, 0), Vector3(0.03, 0, -0.1), trim, Vector3.ZERO, 0.6)
	match item.type:
		"longsword":
			grip.call(0.24, 0.022, 0.03)
			guard.call(0.28)
			edge.call(pts([0.1, -0.035, 1.05, -0.03, 1.2, 0, 1.05, 0.03, 0.1, 0.035]), 0.022)
			flat.call(pts([0.12, -0.009, 0.9, -0.005, 0.9, 0.005, 0.12, 0.009]), 0.03, trim, 0.4)
			part(root, "ball", Vector3.ONE * 0.036, Vector3(0, 0, 0.17), metal)
		"katana":
			grip.call(0.3, 0.02, 0.05)
			root.add_child(board(disc(0.07, 8), 0.02, metal, Vector3(0, 0, -0.1)))
			edge.call(pts([0.1, -0.022, 0.5, -0.012, 0.9, 0.018, 1.22, 0.07, 1.16, 0.085, 0.85, 0.058, 0.5, 0.028, 0.1, 0.02]), 0.016)
			flat.call(pts([0.1, -0.024, 0.5, -0.014, 0.9, 0.016, 1.1, 0.045, 0.9, 0.026, 0.5, -0.003, 0.1, -0.012]), 0.02, trim, 0.4)
			part(root, "box", Vector3(0.012, 0.16, 0.02), Vector3(0.02, -0.08, 0.19), RED, Vector3(0.4, 0, 0))
		"rapier":
			grip.call(0.2, 0.017, 0.03)
			part(root, "ball", Vector3(0.085, 0.085, 0.045), Vector3(0, 0, -0.09), metal)
			part(root, "ring", Vector3(0.075, 0, 0.09), Vector3(0, -0.05, 0), trim, Vector3(0, 0, PI / 2))
			edge.call(pts([0.1, -0.014, 1.3, 0, 0.1, 0.014]), 0.018)
			part(root, "gem", Vector3(0.03, 0.08, 0), Vector3(0, 0, 0.15), trim, Vector3(PI / 2, 0, 0), 0.6)
		"greatsword":
			grip.call(0.4, 0.028, 0.1)
			guard.call(0.44)
			edge.call(pts([0.1, -0.07, 0.3, -0.07, 0.34, -0.12, 1.35, -0.1, 1.62, 0.02, 1.3, 0.1, 0.34, 0.12, 0.3, 0.07, 0.1, 0.07]), 0.035)
			flat.call(pts([0.34, -0.03, 1.25, -0.025, 1.38, 0, 1.25, 0.025, 0.34, 0.03]), 0.045, dye, 0.15)
			for i in 3: flat.call(pts([0.5 + i * 0.25, -0.02, 0.56 + i * 0.25, 0, 0.5 + i * 0.25, 0.02, 0.44 + i * 0.25, 0]), 0.055, trim, 1.0)
		"daggers":
			grip.call(0.15, 0.02, 0.01)
			guard.call(0.17)
			edge.call(pts([0.08, -0.03, 0.3, -0.045, 0.58, 0.02, 0.3, 0.03, 0.08, 0.03]), 0.02)
			flat.call(pts([0.1, -0.006, 0.4, 0, 0.1, 0.01]), 0.028, trim, 0.5)
			part(root, "ring", Vector3(0.025, 0, 0.045), Vector3(0, 0, 0.12), metal, Vector3(0, 0, PI / 2))
		"spear":
			grip.call(1.5, 0.02, -0.35)
			edge.call(pts([1.1, 0, 1.18, -0.07, 1.6, 0, 1.18, 0.07]), 0.03)
			part(root, "tube", Vector3(0.035, 0.12, 0.03), Vector3(0, 0, -1.08), metal, Vector3(PI / 2, 0, 0))
			for i in 4: part(root, "tube", Vector3(0.0, 0.2, 0.03), Vector3(sin(i * 1.57) * 0.04, cos(i * 1.57) * 0.04 - 0.05, -1.0), dye.lightened(0.15), Vector3(0.6, 0, 0))
			flat.call(pts([1.2, 0, 1.24, -0.02, 1.45, 0, 1.24, 0.02]), 0.04, trim, 0.8)
		"axe":
			grip.call(1.0, 0.024, -0.25)
			edge.call(pts([0.6, 0.02, 0.5, 0.2, 0.42, 0.34, 0.7, 0.42, 0.98, 0.34, 0.86, 0.2, 0.78, 0.02]), 0.04)
			if item.shape != 0: edge.call(pts([0.62, -0.02, 0.54, -0.16, 0.7, -0.24, 0.86, -0.16, 0.76, -0.02]), 0.035)
			part(root, "box", Vector3(0.07, 0.1, 0.2), Vector3(0, 0.02, -0.69), metal)
			part(root, "gem", Vector3(0.045, 0.12, 0), Vector3(0.04, 0.02, -0.69), trim, Vector3.ZERO, 0.8)
		"hammer":
			grip.call(1.0, 0.026, -0.25)
			var head := Fx.mesh(Fx.box(Vector3(0.2, 0.46, 0.24)), blade, Vector3(0, 0, -0.82))
			root.add_child(head)
			for y in [-1, 1]: part(root, "box", Vector3(0.24, 0.07, 0.28), Vector3(0, y * 0.2, -0.82), metal)
			root.add_child(board(star(0.09, 0.04, 4), 0.23, trim, Vector3(0, 0, -0.82), Vector3(0, PI / 2, 0), 0.8))
			if item.shape == 2: part(root, "tube", Vector3(0.05, 0.2, 0.0), Vector3(0, 0, -1.03), metal, Vector3(-PI / 2, 0, 0))
		"scythe":
			grip.call(1.6, 0.022, -0.4)
			var b: MeshInstance3D = edge.call(crescent(0.75, 0.2, PI * 0.02, PI * 0.62), 0.025, Vector3(0, 0.42 - 0.95, -0.95))
			b.rotation = Vector3(-0.5, PI / 2, 0)
			part(root, "ball", Vector3.ONE * 0.06, Vector3(0, 0, -1.18), metal)
			part(root, "gem", Vector3(0.05, 0.14, 0), Vector3(0, -0.08, -1.18), trim, Vector3.ZERO, 0.9)
			part(root, "box", Vector3(0.01, 0.3, 0.07), Vector3(0, -0.15, -1.02), dye, Vector3(0.2, 0, 0))
		"runeblade":
			grip.call(0.24, 0.022, 0.03)
			guard.call(0.3)
			edge.call(pts([0.1, -0.05, 0.95, -0.06, 1.15, -0.02, 0.95, -0.012, 0.1, -0.014]), 0.024)
			edge.call(pts([0.1, 0.05, 0.95, 0.06, 1.15, 0.02, 0.95, 0.012, 0.1, 0.014]), 0.024)
			for i in 5: part(root, "gem", Vector3(0.02, 0.09, 0), Vector3(0, 0, -0.22 - i * 0.16), Color.from_hsv(item.hue, 0.6, 1), Vector3(PI / 2, 0, 0), 1.6)
	if item.rarity >= 3:  # the finest weapons carry rings of light
		for i in item.rarity - 2:
			part(root, "ring", Vector3(0.1 + i * 0.03, 0, 0.13 + i * 0.03), Vector3(0, 0, -0.32 - i * 0.22), trim, Vector3(PI / 2, 0, 0), 1.2)
	return root

static func blade_skin(item: Dictionary) -> StandardMaterial3D:
	var tint := Color.from_hsv(item.hue, 0.14 + 0.06 * item.rarity, 0.98)
	var m := skin(tint, 0.04)
	m.emission = D.RARITIES[item.rarity].color
	return m

# --- Off hand ---

static func offhand(item: Dictionary) -> Node3D:
	var root := Node3D.new()
	var trim: Color = D.RARITIES[item.rarity].color
	var dye := Color.from_hsv(item.hue, 0.65, 0.85)
	match item.type:
		"shield":
			root.add_child(board([disc(0.3), pts([-0.26, 0.3, 0.26, 0.3, 0.26, -0.05, 0, -0.42, -0.26, -0.05]), star(0.38, 0.26, 6)][item.shape], 0.06, trim))
			root.add_child(board([disc(0.25), pts([-0.2, 0.24, 0.2, 0.24, 0.2, -0.04, 0, -0.33, -0.2, -0.04]), star(0.3, 0.2, 6)][item.shape], 0.09, dye))
			root.add_child(board(star(0.13, 0.055, 4), 0.13, WHITE))
		"dagger":
			part(root, "tube", Vector3(0.025, 0.18, 0.025), Vector3(0, -0.12, 0), dye)
			part(root, "box", Vector3(0.26, 0.05, 0.05), Vector3(0, 0, 0), trim)
			root.add_child(board(pts([-0.045, 0.02, 0.045, 0.02, 0.03, 0.4, 0, 0.55, -0.03, 0.4]), 0.025, STEEL))
		"orb":
			part(root, "ball", Vector3.ONE * 0.17, Vector3.ZERO, dye, Vector3.ZERO, 0.8)
			part(root, "ring", Vector3(0.22, 0, 0.25), Vector3.ZERO, trim, Vector3(0.5, 0, 0.3))
			part(root, "ring", Vector3(0.27, 0, 0.295), Vector3.ZERO, trim, Vector3(-0.6, 0, 0.9))
		"lantern":
			part(root, "tube", Vector3(0.15, 0.3, 0.15), Vector3.ZERO, dye.lightened(0.3), Vector3.ZERO, 1.0)
			part(root, "tube", Vector3(0.2, 0.1, 0.05), Vector3(0, 0.2, 0), DARK)
			part(root, "tube", Vector3(0.17, 0.06, 0.2), Vector3(0, -0.18, 0), DARK)
			part(root, "ring", Vector3(0.06, 0, 0.085), Vector3(0, 0.32, 0), trim, Vector3(PI / 2, 0, 0))
			for i in 4: part(root, "box", Vector3(0.03, 0.32, 0.03), Vector3(sin(i * 1.57 + 0.78) * 0.16, 0, cos(i * 1.57 + 0.78) * 0.16), trim)
		"fan":
			for i in 7:
				root.add_child(board(pts([-0.02, 0, 0.02, 0, 0.075, 0.42, 0, 0.47, -0.075, 0.42]), 0.02, dye if i % 2 else WHITE, Vector3(0, -0.2, i * 0.004), Vector3(0, 0, (i - 3) * 0.3)))
			part(root, "ball", Vector3.ONE * 0.05, Vector3(0, -0.2, 0.02), trim)
		"grimoire":
			part(root, "box", Vector3(0.36, 0.46, 0.12), Vector3.ZERO, dye.darkened(0.2))
			part(root, "box", Vector3(0.34, 0.42, 0.08), Vector3(0.025, 0, 0), WHITE)
			root.add_child(board(star(0.12, 0.05, 5), 0.15, trim, Vector3.ZERO, Vector3.ZERO, 0.5))
	return root

# --- Things worn ---

static func helm(style: String, main: Color, accent: Color) -> Node3D:
	## Sits on a head of radius 0.27 at the origin.
	var root := Node3D.new()
	match style:
		"ember":
			part(root, "ring", Vector3(0.25, 0, 0.32), Vector3(0, 0.1, 0), accent)
			for i in 5: root.add_child(board(pts([-0.07, 0, 0.07, 0, 0.03, 0.2, 0, 0.34 - absf(i - 2) * 0.05, -0.05, 0.16]), 0.03, main, Vector3((i - 2) * 0.11, 0.12, -0.24 + absf(i - 2) * 0.05), Vector3(-0.15, 0, -(i - 2) * 0.22), 0.25))
		"frost":
			part(root, "ball", Vector3(0.31, 0.31, 0.3), Vector3(0, 0.08, 0.11), main)
			for x in [-1, 1]: part(root, "ball", Vector3.ONE * 0.1, Vector3(x * 0.29, 0.02, -0.05), WHITE)
			root.add_child(board(star(0.13, 0.04, 6), 0.03, accent, Vector3(0, 0.24, -0.27), Vector3(0.35, 0, 0)))
		"storm":
			part(root, "ring", Vector3(0.25, 0, 0.31), Vector3(0, 0.08, 0), main)
			for x in [-1, 1]:
				part(root, "tube", Vector3(0.075, 0.2, 0.05), Vector3(x * 0.17, 0.26, -0.13), accent, Vector3(-0.3, 0, -x * 0.35))
				part(root, "tube", Vector3(0.05, 0.22, 0.0), Vector3(x * 0.2, 0.43, -0.17), accent, Vector3(-0.1, 0, x * 0.1))
		"venom":
			part(root, "tube", Vector3(0.55, 0.05, 0.5), Vector3(0, 0.13, 0), main)
			part(root, "tube", Vector3(0.28, 0.35, 0.14), Vector3(0, 0.32, 0), main)
			part(root, "tube", Vector3(0.14, 0.3, 0.0), Vector3(0.07, 0.6, 0.05), main, Vector3(0.3, 0, -0.5))
			part(root, "tube", Vector3(0.29, 0.08, 0.26), Vector3(0, 0.2, 0), accent)
		"shadow":
			part(root, "ball", Vector3(0.31, 0.32, 0.3), Vector3(0, 0.07, 0.11), main)
			for x in [-1, 1]: root.add_child(board(pts([-0.08, 0, 0.08, 0, x * 0.04, 0.28]), 0.06, main, Vector3(x * 0.17, 0.24, 0)))
			part(root, "box", Vector3(0.42, 0.16, 0.1), Vector3(0, -0.12, -0.23), accent)
		"holy":
			part(root, "ball", Vector3(0.31, 0.31, 0.3), Vector3(0, 0.08, 0.11), main)
			part(root, "box", Vector3(0.06, 0.32, 0.5), Vector3(0, 0.25, 0.05), accent)
			for x in [-1, 1]: root.add_child(board(pts([0, -0.06, x * 0.12, 0, x * 0.34, 0.32, x * 0.2, 0.26, x * 0.12, 0.2, 0, 0.1]), 0.03, WHITE, Vector3(x * 0.27, 0.08, 0.02), Vector3(0, x * 0.5, 0)))
		"beast":
			part(root, "ring", Vector3(0.25, 0, 0.32), Vector3(0, 0.07, 0), main)
			for x in [-1, 1]:
				root.add_child(board(pts([-0.11, 0, 0.11, 0, x * 0.05, 0.3]), 0.09, main, Vector3(x * 0.17, 0.2, -0.02), Vector3(0, 0, -x * 0.2)))
				root.add_child(board(pts([-0.06, 0.02, 0.06, 0.02, x * 0.035, 0.2]), 0.11, accent, Vector3(x * 0.17, 0.2, -0.02), Vector3(0, 0, -x * 0.2)))
		"star":
			part(root, "tube", Vector3(0.3, 0.12, 0.26), Vector3(0, 0.18, 0), main)
			part(root, "ring", Vector3(0.3, 0, 0.34), Vector3(0, 0.46, 0.05), GOLD, Vector3(0.25, 0, 0), 0.9)
			root.add_child(board(star(0.13, 0.055, 5), 0.04, accent, Vector3(0, 0.22, -0.29), Vector3.ZERO, 0.6))
	return root

static func chest(style: String, main: Color, accent: Color) -> Node3D:
	## Around a body whose waist is the origin, shoulders at +0.45.
	var root := Node3D.new()
	part(root, "tube", Vector3(0.17, 0.46, 0.21), Vector3(0, 0.23, 0), main)
	part(root, "tube", Vector3(0.19, 0.08, 0.18), Vector3(0, 0.02, 0), accent)
	match style:
		"ember", "holy", "storm":  # plate with big shoulders
			for x in [-1, 1]:
				part(root, "ball", Vector3(0.13, 0.1, 0.14), Vector3(x * 0.27, 0.43, 0), accent if style != "holy" else main)
				if style == "storm": part(root, "tube", Vector3(0.05, 0.18, 0.0), Vector3(x * 0.33, 0.55, 0), accent, Vector3(0, 0, -x * 0.5))
			root.add_child(board(pts([-0.13, 0.4, 0.13, 0.4, 0.1, 0.2, 0, 0.12, -0.1, 0.2]), 0.05, accent, Vector3(0, 0, -0.2), Vector3(-0.08, 0, 0)))
			for i in 4: root.add_child(board(pts([-0.11, 0, 0.11, 0, 0.09, -0.26, -0.09, -0.26]), 0.03, main, Vector3(sin(i * TAU / 4) * 0.19, 0, cos(i * TAU / 4) * 0.19), Vector3(0, i * TAU / 4, 0)))
		"frost", "venom", "star":  # robe
			part(root, "tube", Vector3(0.36, 0.5, 0.18), Vector3(0, -0.24, 0), main)
			part(root, "tube", Vector3(0.375, 0.07, 0.36), Vector3(0, -0.47, 0), accent)
			for x in [-1, 1]: part(root, "box", Vector3(0.07, 0.46, 0.04), Vector3(x * 0.07, 0.26, -0.2), accent, Vector3(0, 0, x * 0.25))
			part(root, "ring", Vector3(0.1, 0, 0.19), Vector3(0, 0.45, 0), WHITE if style == "frost" else accent)
		"shadow":
			part(root, "tube", Vector3(0.25, 0.18, 0.17), Vector3(0, -0.07, 0), main)
			part(root, "ring", Vector3(0.1, 0, 0.23), Vector3(0, 0.46, 0), accent)
			part(root, "box", Vector3(0.05, 0.6, 0.03), Vector3(0, 0.23, -0.2), accent, Vector3(0, 0, 0.6))
		"beast":
			part(root, "tube", Vector3(0.27, 0.24, 0.17), Vector3(0, -0.1, 0), main)
			for i in 9: part(root, "ball", Vector3.ONE * 0.09, Vector3(sin(i * 0.7) * 0.2, 0.45, cos(i * 0.7) * 0.18), Color(0.95, 0.88, 0.75))
			part(root, "gem", Vector3(0.05, 0.13, 0), Vector3(0, 0.3, -0.21), accent, Vector3.ZERO, 0.4)
	return root

static func glove(style: String, main: Color, accent: Color) -> Node3D:
	## Along Y, hand at the bottom.
	var root := Node3D.new()
	part(root, "tube", Vector3(0.065, 0.24, 0.085), Vector3(0, 0.1, 0), main)
	part(root, "ring", Vector3(0.06, 0, 0.105), Vector3(0, 0.2, 0), accent)
	part(root, "ball", Vector3(0.075, 0.08, 0.075), Vector3(0, -0.05, 0), accent if style in ["shadow", "beast"] else main.lightened(0.15))
	if style in ["ember", "storm", "holy"]: part(root, "tube", Vector3(0.05, 0.16, 0.0), Vector3(0.07, 0.18, 0), accent, Vector3(0, 0, -0.5))
	if style == "beast": for i in 3: part(root, "tube", Vector3(0.018, 0.1, 0.0), Vector3((i - 1) * 0.04, -0.14, -0.03), WHITE, Vector3(PI, 0, 0))
	return root

static func boot(style: String, main: Color, accent: Color) -> Node3D:
	## Knee at the top, sole at the origin.
	var root := Node3D.new()
	part(root, "tube", Vector3(0.09, 0.32, 0.1), Vector3(0, 0.22, 0), main)
	part(root, "box", Vector3(0.16, 0.11, 0.28), Vector3(0, 0.055, -0.05), main.darkened(0.15))
	part(root, "ring", Vector3(0.08, 0, 0.125), Vector3(0, 0.37, 0), accent)
	if style in ["holy", "star"]: for x in [-1, 1]: root.add_child(board(pts([0, 0, 0.18, 0.16, 0.1, 0.02, 0.02, -0.04]), 0.02, WHITE, Vector3(x * 0.09, 0.2, 0.05), Vector3(0, -PI / 2, 0)))
	if style in ["ember", "storm", "beast"]: part(root, "tube", Vector3(0.06, 0.15, 0.0), Vector3(0, 0.42, -0.07), accent, Vector3(-0.3, 0, 0))
	return root

static func cape(style: String, main: Color, accent: Color) -> Node3D:
	## Hangs down from the origin.
	var root := Node3D.new()
	var cut: PackedVector2Array = {
		ember = pts([-0.2, 0, 0.2, 0, 0.36, -0.9, 0.2, -0.75, 0.1, -1.0, 0, -0.78, -0.1, -1.0, -0.2, -0.75, -0.36, -0.9]),
		frost = pts([-0.24, 0, 0.24, 0, 0.32, -0.62, -0.32, -0.62]), storm = pts([-0.2, 0, 0.2, 0, 0.3, -0.5, 0.14, -0.5, 0.34, -1.0, -0.06, -0.62, -0.32, -1.0]),
		venom = pts([-0.2, 0, 0.2, 0, 0.4, -0.95, 0.22, -0.85, 0, -1.0, -0.22, -0.85, -0.4, -0.95]), shadow = pts([-0.1, 0, 0.1, 0, 0.26, -0.95, 0.08, -0.6, -0.12, -1.05, -0.16, -0.5]),
		holy = pts([-0.22, 0, 0.22, 0, 0.36, -1.0, -0.36, -1.0]), beast = pts([-0.25, 0, 0.25, 0, 0.3, -0.6, 0.18, -0.52, 0.1, -0.72, 0, -0.56, -0.1, -0.72, -0.18, -0.52, -0.3, -0.6]),
		star = pts([-0.2, 0, 0.2, 0, 0.42, -0.98, 0, -0.8, -0.42, -0.98])}[style]
	root.add_child(board(cut, 0.035, main))
	var small := PackedVector2Array()
	for p in cut: small.append(p * 0.62 + Vector2(0, -0.1))
	root.add_child(board(small, 0.05, accent if style in ["ember", "shadow", "storm"] else main.lightened(0.12)))
	root.add_child(board(star(0.1, 0.045, {ember = 5, frost = 6, storm = 3, venom = 7, shadow = 4, holy = 4, beast = 3, star = 5}[style]), 0.07, accent if style not in ["ember", "shadow", "storm"] else WHITE, Vector3(0, -0.32, 0)))
	return root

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
	match it.slot:
		"weapon":
			body = weapon(it, blade_skin(it))
			var upright := Basis(Vector3.UP, PI / 2) * Basis(Vector3.RIGHT, PI / 2)  # point up, flat side to the front
			body.basis = upright
			var long: float = {longsword = 1.35, katana = 1.42, rapier = 1.45, greatsword = 1.95, daggers = 0.72, spear = 2.0, axe = 1.25, hammer = 1.3, scythe = 1.8, runeblade = 1.35, glaive = 1.95, claws = 0.62, nodachi = 1.95, cleaver = 1.1}[it.type]
			size = 1.25 / long
			up = Vector3(0, -0.42, 0)
			if it.type in ["daggers", "claws"]:
				body.basis = Basis(Vector3.BACK, 0.35) * upright
				var second := weapon(it, blade_skin(it))
				second.basis = Basis(Vector3.BACK, -0.35) * upright
				second.scale = Vector3.ONE * size * 0.85
				second.position = Vector3(0.2, -0.36, 0.08)
				body.scale = Vector3.ONE * 0.85
				up = Vector3(-0.2, -0.36, 0)
				root.add_child(second)
				size *= 0.85
			if it.type in ["spear", "scythe", "axe", "hammer", "glaive"]: up.y = {glaive = -0.27, spear = -0.27, scythe = -0.22, axe = -0.24, hammer = -0.22}[it.type]
		"offhand": body = offhand(it)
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
	match id:
		"whetstone":
			part(r, "box", Vector3(0.7, 0.24, 0.3), Vector3(0, -0.1, 0), Color(0.5, 0.6, 0.72), Vector3(0, 0.4, 0.2))
			part(r, "box", Vector3(0.5, 0.05, 0.12), Vector3(0.05, 0.16, 0), STEEL, Vector3(0, 0.4, 0.5), 0.3)
		"feather":
			r.add_child(board(pts([0, -0.5, 0.14, -0.2, 0.24, 0.12, 0.16, 0.34, 0, 0.5, -0.12, 0.3, -0.16, 0.02, -0.08, -0.2]), 0.04, Color(0.45, 0.85, 1), Vector3.ZERO, Vector3(0, 0, -0.4)))
			part(r, "tube", Vector3(0.025, 0.95, 0.01), Vector3(0, -0.04, 0), WHITE, Vector3(0, 0, -0.4))
		"clover":
			for i in 4: part(r, "ball", Vector3(0.2, 0.2, 0.08), Vector3(cos(i * PI / 2 + 0.78) * 0.21, sin(i * PI / 2 + 0.78) * 0.21 + 0.1, 0), Color(0.25, 0.85, 0.35))
			part(r, "tube", Vector3(0.03, 0.45, 0.03), Vector3(0.05, -0.28, 0), Color(0.15, 0.6, 0.25), Vector3(0, 0, 0.2))
		"heartfruit":
			for x in [-1, 1]: part(r, "ball", Vector3(0.23, 0.23, 0.2), Vector3(x * 0.16, 0.08, 0), Color(1, 0.25, 0.4))
			part(r, "tube", Vector3(0.0, 0.42, 0.33), Vector3(0, -0.2, 0), Color(1, 0.25, 0.4))
			r.add_child(board(pts([0, 0, 0.25, 0.12, 0.3, 0.3, 0.08, 0.2]), 0.04, Color(0.3, 0.85, 0.35), Vector3(0, 0.25, 0)))
		"scale":
			for i in 3: r.add_child(board(pts([-0.24, 0.2, 0.24, 0.2, 0.26, -0.05, 0, -0.34, -0.26, -0.05]), 0.08, [Color(0.15, 0.55, 0.45), Color(0.2, 0.75, 0.6), Color(0.4, 0.95, 0.75)][i], Vector3(0, 0.24 - i * 0.2, i * 0.06)))
		"drum":
			part(r, "tube", Vector3(0.34, 0.4, 0.34), Vector3.ZERO, RED, Vector3(1.1, 0, 0.2))
			part(r, "tube", Vector3(0.37, 0.44, 0.37), Vector3.ZERO, WHITE, Vector3(1.1, 0, 0.2)).scale = Vector3(0.9, 1.04, 0.9)
			for x in [-1, 1]: part(r, "tube", Vector3(0.03, 0.7, 0.045), Vector3(x * 0.2, 0.25, 0.32), WOOD, Vector3(0.3, 0, x * 0.7))
		"ink":
			part(r, "tube", Vector3(0.3, 0.4, 0.24), Vector3(0, -0.15, 0), Color(0.2, 0.15, 0.55))
			part(r, "tube", Vector3(0.12, 0.16, 0.14), Vector3(0, 0.13, 0), GOLD)
			r.add_child(board(star(0.17, 0.07, 5), 0.05, Color(1, 0.9, 0.4), Vector3(0, -0.14, 0.28), Vector3.ZERO, 0.8))
			part(r, "tube", Vector3(0.02, 0.6, 0.035), Vector3(0.14, 0.35, 0), WHITE, Vector3(0, 0, -0.4))
		"cat":
			part(r, "ball", Vector3(0.28, 0.3, 0.24), Vector3(0, -0.2, 0), WHITE)
			part(r, "ball", Vector3(0.26, 0.22, 0.22), Vector3(0, 0.18, 0), WHITE)
			for x in [-1, 1]:
				r.add_child(board(pts([-0.09, 0, 0.09, 0, x * 0.03, 0.17]), 0.06, RED, Vector3(x * 0.16, 0.33, 0)))
				part(r, "ball", Vector3.ONE * 0.035, Vector3(x * 0.1, 0.2, 0.21), DARK)
			part(r, "tube", Vector3(0.07, 0.35, 0.08), Vector3(0.27, 0.12, 0.05), WHITE, Vector3(0, 0, -0.2))
			part(r, "ball", Vector3(0.1, 0.13, 0.04), Vector3(0, -0.2, 0.24), GOLD)
		"riceball":
			r.add_child(board(pts([-0.4, -0.3, 0.4, -0.3, 0.42, -0.2, 0.1, 0.36, -0.1, 0.36, -0.42, -0.2]), 0.28, WHITE))
			part(r, "box", Vector3(0.28, 0.3, 0.32), Vector3(0, -0.18, 0), Color(0.12, 0.3, 0.2))
		"talisman":
			part(r, "box", Vector3(0.38, 0.85, 0.03), Vector3.ZERO, Color(1, 0.9, 0.55), Vector3(0, 0, 0.15))
			r.add_child(board(star(0.13, 0.05, 4), 0.06, RED, Vector3(-0.03, 0.18, 0), Vector3.ZERO))
			for i in 3: part(r, "box", Vector3(0.22, 0.05, 0.05), Vector3(0.02 + i * 0.015, -0.08 - i * 0.11, 0), RED, Vector3(0, 0, 0.15))
		"foxfire":
			part(r, "ball", Vector3(0.24, 0.24, 0.2), Vector3(0, -0.15, 0), Color(0.35, 0.65, 1), Vector3.ZERO, 0.8)
			r.add_child(board(pts([-0.24, -0.15, 0.24, -0.15, 0.16, 0.12, 0.1, 0.02, 0, 0.5, -0.1, 0.1, -0.18, 0.22]), 0.2, Color(1, 0.5, 0.15), Vector3.ZERO, Vector3.ZERO, 0.7))
			for x in [-1, 1]: part(r, "ball", Vector3(0.03, 0.05, 0.03), Vector3(x * 0.09, -0.12, 0.2), DARK)
		"icicle":
			part(r, "ball", Vector3.ONE * 0.32, Vector3(0, 0.08, 0), Color(0.65, 0.88, 1))
			part(r, "tube", Vector3(0.3, 0.2, 0.24), Vector3(0, -0.3, 0), WOOD)
			r.add_child(board(star(0.22, 0.07, 6), 0.05, WHITE, Vector3(0, 0.1, 0.3), Vector3.ZERO, 0.4))
		"bell":
			part(r, "tube", Vector3(0.33, 0.45, 0.17), Vector3(0, 0.02, 0), GOLD)
			part(r, "ball", Vector3.ONE * 0.1, Vector3(0, -0.24, 0), DARK)
			part(r, "ring", Vector3(0.06, 0, 0.11), Vector3(0, 0.32, 0), RED, Vector3(PI / 2, 0, 0))
			r.add_child(board(pts([0.06, 0.2, -0.12, -0.03, -0.01, -0.03, -0.07, -0.22, 0.12, 0.04, 0.01, 0.04]), 0.04, Color(0.6, 0.45, 1), Vector3(0, 0, 0.3), Vector3(0.1, 0, 0), 0.6))
		"toad":
			part(r, "tube", Vector3(0.22, 0.6, 0.22), Vector3(0, -0.05, 0), Color(0.45, 0.9, 0.3), Vector3(0, 0, 0.2), 0.3)
			part(r, "tube", Vector3(0.12, 0.16, 0.15), Vector3(-0.08, 0.34, 0), WOOD, Vector3(0, 0, 0.2))
			for x in [-1, 1]:
				part(r, "ball", Vector3.ONE * 0.09, Vector3(x * 0.11, 0.05, 0.2), WHITE)
				part(r, "ball", Vector3.ONE * 0.045, Vector3(x * 0.11, 0.05, 0.28), DARK)
		"fang":
			r.add_child(board(crescent(0.55, 0.3, -0.5, 1.0), 0.16, WHITE, Vector3(-0.4, -0.1, 0)))
			part(r, "ring", Vector3(0.09, 0, 0.17), Vector3(-0.08, 0.34, 0), RED, Vector3(0, 0, 0.9))
		"cloud":
			part(r, "tube", Vector3(0.3, 0.5, 0.3), Vector3(0, -0.08, 0), Color(0.55, 0.85, 1))
			for i in 4: part(r, "ball", Vector3.ONE * 0.16, Vector3(-0.2 + i * 0.13, -0.05 + (i % 2) * 0.12, 0.22), WHITE)
			part(r, "tube", Vector3(0.24, 0.13, 0.24), Vector3(0, 0.24, 0), WOOD)
		"clock":
			for y in [-1, 1]:
				part(r, "tube", Vector3(0.28, 0.08, 0.28), Vector3(0, y * 0.4, 0), GOLD)
				part(r, "tube", Vector3(0.23 if y < 0 else 0.03, 0.34, 0.03 if y < 0 else 0.23), Vector3(0, y * 0.18, 0), Color(0.5, 0.85, 1) if y > 0 else Color(1, 0.85, 0.5))
			for x in [-1, 1]: part(r, "tube", Vector3(0.03, 0.8, 0.03), Vector3(x * 0.25, 0, 0), WOOD)
		"gourd":
			part(r, "ball", Vector3(0.29, 0.27, 0.29), Vector3(0, -0.2, 0), Color(0.95, 0.5, 0.15))
			part(r, "ball", Vector3(0.18, 0.18, 0.18), Vector3(0, 0.12, 0), Color(0.95, 0.5, 0.15))
			part(r, "ring", Vector3(0.12, 0, 0.2), Vector3(0, 0, 0), RED)
			part(r, "tube", Vector3(0.02, 0.22, 0.02), Vector3(0.05, 0.36, 0), DARK, Vector3(0, 0, -0.4))
			r.add_child(board(star(0.12, 0.05, 6), 0.05, Color(1, 0.9, 0.3), Vector3(0.1, 0.46, 0), Vector3.ZERO, 1.5))
		"mask":
			part(r, "ball", Vector3(0.34, 0.38, 0.16), Vector3.ZERO, RED)
			for x in [-1, 1]:
				part(r, "tube", Vector3(0.07, 0.3, 0.0), Vector3(x * 0.2, 0.42, 0), GOLD, Vector3(0, 0, -x * 0.25))
				part(r, "ball", Vector3(0.08, 0.05, 0.05), Vector3(x * 0.13, 0.07, 0.15), Color(1, 0.95, 0.4), Vector3(0, 0, x * 0.4), 1.0)
				part(r, "tube", Vector3(0.03, 0.12, 0.0), Vector3(x * 0.1, -0.13, 0.17), WHITE)
			part(r, "box", Vector3(0.26, 0.06, 0.06), Vector3(0, -0.2, 0.13), DARK)
		"mirror":
			r.add_child(board(disc(0.32), 0.08, GOLD, Vector3(0, 0.14, 0)))
			r.add_child(board(disc(0.25), 0.11, Color(0.75, 0.95, 1), Vector3(0, 0.14, 0), Vector3.ZERO, 0.3))
			part(r, "tube", Vector3(0.05, 0.4, 0.04), Vector3(0, -0.36, 0), Color(0.85, 0.3, 0.5))
		"whistle":
			part(r, "tube", Vector3(0.14, 0.55, 0.14), Vector3(-0.05, 0, 0), WHITE, Vector3(0, 0, PI / 2 + 0.2))
			part(r, "ball", Vector3(0.2, 0.18, 0.18), Vector3(0.22, 0.04, 0), Color(0.4, 0.6, 0.7))
			for z in [-1, 1]: r.add_child(board(pts([-0.07, 0, 0.07, 0, 0.0, 0.18]), 0.05, Color(0.4, 0.6, 0.7), Vector3(0.22, 0.17, z * 0.1)))
			part(r, "ball", Vector3.ONE * 0.035, Vector3(0.36, 0.09, 0.09), DARK)
		"kunai":
			for i in 3:
				var a := (i - 1) * 0.55
				r.add_child(board(pts([0, 0.55, 0.09, 0.22, 0.02, 0.05, -0.02, 0.05, -0.09, 0.22]), 0.05, STEEL, Vector3(0, -0.2, i * 0.03), Vector3(0, 0, a)))
				part(r, "ring", Vector3(0.03, 0, 0.065), Vector3(sin(a) * 0.12, -0.2 - cos(a) * 0.12, i * 0.03), RED, Vector3(PI / 2, 0, 0))
				part(r, "tube", Vector3(0.025, 0.22, 0.025), Vector3(-sin(a) * -0.02, -0.18, i * 0.03), DARK, Vector3(0, 0, a))
		"geta":
			part(r, "box", Vector3(0.34, 0.08, 0.8), Vector3(0, 0.05, 0), WOOD.lightened(0.25), Vector3(0.5, 0.5, 0))
			for z in [-1, 1]: part(r, "box", Vector3(0.32, 0.2, 0.08), Vector3(z * 0.11, -0.08 - z * 0.11, z * 0.2), WOOD, Vector3(0.5, 0.5, 0))
			for x in [-1, 1]: part(r, "tube", Vector3(0.03, 0.34, 0.03), Vector3(x * 0.07, 0.16, -0.04), RED, Vector3(1.2, 0, x * 0.6))
		"lantern":
			part(r, "ball", Vector3(0.27, 0.32, 0.27), Vector3.ZERO, Color(0.45, 1, 0.85), Vector3.ZERO, 0.6)
			for y in [-1, 1]: part(r, "tube", Vector3(0.17, 0.1, 0.17), Vector3(0, y * 0.33, 0), DARK)
			part(r, "tube", Vector3(0.02, 0.25, 0.05), Vector3(0, -0.48, 0), RED)
			for x in [-1, 1]: part(r, "ball", Vector3(0.05, 0.07, 0.03), Vector3(x * 0.1, 0.03, 0.25), DARK)
		"lens":
			part(r, "ring", Vector3(0.26, 0, 0.35), Vector3(-0.08, 0.1, 0), GOLD, Vector3(PI / 2, 0, 0))
			r.add_child(board(disc(0.27), 0.05, Color(0.6, 0.9, 1), Vector3(-0.08, 0.1, 0), Vector3.ZERO, 0.3))
			part(r, "tube", Vector3(0.05, 0.4, 0.05), Vector3(0.27, -0.27, 0), Color(0.5, 0.2, 0.5), Vector3(0, 0, 0.75))
		"storm_jar":
			part(r, "tube", Vector3(0.28, 0.55, 0.28), Vector3(0, -0.06, 0), Color(0.35, 0.28, 0.75))
			part(r, "tube", Vector3(0.2, 0.14, 0.24), Vector3(0, 0.28, 0), GOLD)
			r.add_child(board(pts([0.1, 0.32, -0.2, -0.04, -0.02, -0.04, -0.1, -0.34, 0.2, 0.06, 0.02, 0.06]), 0.06, Color(1, 0.95, 0.3), Vector3(0, -0.05, 0.28), Vector3.ZERO, 1.2))
		"moon":
			r.add_child(board(crescent(0.4, 0.34, PI * 0.55, PI * 1.75), 0.12, Color(1, 0.93, 0.55), Vector3(0.05, 0.05, 0), Vector3.ZERO, 0.4))
			r.add_child(board(crescent(0.26, 0.22, -PI * 0.45, PI * 0.75), 0.1, Color(0.7, 0.8, 1), Vector3(0.08, 0.02, 0.05), Vector3.ZERO, 0.4))
		"orbit":
			part(r, "ball", Vector3.ONE * 0.13, Vector3.ZERO, Color(0.5, 0.9, 1), Vector3.ZERO, 0.8)
			part(r, "ring", Vector3(0.38, 0, 0.42), Vector3.ZERO, GOLD, Vector3(0.4, 0, 0.3))
			for i in 2: r.add_child(board(pts([0, 0.24, 0.07, 0, 0, -0.12, -0.07, 0]), 0.04, STEEL, Vector3(-0.36 + i * 0.72, 0.1 - i * 0.2, 0), Vector3(0, 0, PI * i)))
		"dice":
			for i in 2:
				var at := Vector3(-0.17 + i * 0.34, -0.1 + i * 0.22, 0)
				var turn := Vector3(0.5, 0.6 + i, 0.3)
				part(r, "box", Vector3.ONE * 0.34, at, [WHITE, Color(0.75, 0.2, 0.85)][i], turn)
				for k in 3: part(r, "ball", Vector3.ONE * 0.04, at + Basis.from_euler(turn) * Vector3((k - 1) * 0.09, (k - 1) * 0.09, 0.17), [RED, WHITE][i])
		"belt":
			part(r, "ring", Vector3(0.3, 0, 0.44), Vector3.ZERO, WOOD, Vector3(0.45, 0, 0))
			r.add_child(board(disc(0.2, 8), 0.1, GOLD, Vector3(0, -0.12, 0.36), Vector3(-0.2, 0, 0)))
			part(r, "ball", Vector3(0.1, 0.1, 0.08), Vector3(0, -0.12, 0.42), RED)
		"prism":
			part(r, "tube", Vector3(0.36, 0.6, 0.0), Vector3(0, 0.05, 0), Color(0.85, 0.95, 1)).mesh.radial_segments = 4
			for i in 4: part(r, "box", Vector3(0.5, 0.05, 0.05), Vector3(0.32, -0.05 - i * 0.07, 0.1), D.ELEMENTS.values()[i].color, Vector3(0, 0, -0.25 - i * 0.12), 0.8)
		"flicker":
			part(r, "ball", Vector3.ONE * 0.27, Vector3(0, -0.06, 0), Color(1, 0.55, 0.8))
			part(r, "box", Vector3(0.36, 0.05, 0.56), Vector3(0, -0.12, 0), DARK)
			for i in 3: part(r, "box", Vector3(0.3 - i * 0.07, 0.05, 0.05), Vector3(-0.42, 0.12 - i * 0.14, 0), Color(0.6, 0.95, 1), Vector3.ZERO, 1.0)
			part(r, "ring", Vector3(0.05, 0, 0.1), Vector3(0, 0.27, 0), GOLD, Vector3(PI / 2, 0, 0))
		"dragon":
			part(r, "ball", Vector3.ONE * 0.24, Vector3.ZERO, Color(1, 0.4, 0.25), Vector3.ZERO, 0.7)
			for i in 9:
				var a := i * 0.55
				part(r, "ball", Vector3.ONE * (0.12 - i * 0.008), Vector3(cos(a) * 0.36, sin(a) * 0.36, sin(a * 2) * 0.1), Color(0.2, 0.75, 0.5))
			for x in [-1, 1]: part(r, "tube", Vector3(0.03, 0.18, 0.0), Vector3(0.38 + x * 0.06, 0.14, 0), GOLD, Vector3(0, 0, -x * 0.4))
		"void_heart":
			part(r, "ball", Vector3.ONE * 0.25, Vector3.ZERO, Color(0.06, 0.02, 0.12))
			for i in 3: part(r, "ring", Vector3(0.3 + i * 0.05, 0, 0.335 + i * 0.05), Vector3.ZERO, Color(0.65, 0.2, 1), Vector3(0.5 + i * 0.7, 0, i * 0.8), 1.2)
		"halo":
			part(r, "ring", Vector3(0.32, 0, 0.42), Vector3(0, 0.12, 0), Color(1, 0.9, 0.45), Vector3(0.45, 0, 0), 1.0)
			for x in [-1, 1]: r.add_child(board(pts([0, 0, x * 0.3, 0.22, x * 0.42, 0.02, x * 0.3, -0.16, x * 0.1, -0.2]), 0.05, WHITE, Vector3(x * 0.04, -0.18, 0)))
		"needle":
			part(r, "tube", Vector3(0.0, 1.0, 0.05), Vector3.ZERO, STEEL, Vector3(0, 0, -0.6))
			part(r, "ball", Vector3.ONE * 0.09, Vector3(0.28, 0.41, 0), RED)
			part(r, "ball", Vector3(0.2, 0.18, 0.16), Vector3(-0.12, 0.08, 0.1), WHITE)
			for x in [-1, 1]: part(r, "ball", Vector3(0.045, 0.055, 0.03), Vector3(-0.12 + x * 0.075, 0.08, 0.25), DARK)
		"twin_shadow":
			for i in 2:
				var c: Color = [Color(0.15, 0.1, 0.3), Color(0.75, 0.55, 1)][i]
				part(r, "tube", Vector3(0.22, 0.5, 0.05), Vector3(-0.15 + i * 0.3, -0.18, i * 0.12), c)
				part(r, "ball", Vector3.ONE * 0.16, Vector3(-0.15 + i * 0.3, 0.2, i * 0.12), c)
				for x in [-1, 1]: part(r, "ball", Vector3.ONE * 0.028, Vector3(-0.15 + i * 0.3 + x * 0.06, 0.22, i * 0.12 + 0.15), Color(1, 0.4, 0.5), Vector3.ZERO, 1.5)
		"phoenix":
			for i in 3: r.add_child(board(pts([0, -0.45, 0.12, -0.1, 0.2, 0.2, 0.06, 0.55, -0.1, 0.2, -0.08, -0.1]), 0.05, [Color(1, 0.25, 0.1), Color(1, 0.55, 0.1), Color(1, 0.85, 0.3)][i], Vector3(0, 0, i * 0.05), Vector3(0, 0, (1 - i) * 0.5), 0.6))
			part(r, "ball", Vector3.ONE * 0.09, Vector3(0, -0.4, 0.1), GOLD)
		"world_seed":
			part(r, "ball", Vector3(0.22, 0.26, 0.22), Vector3(0, -0.2, 0), WOOD.lightened(0.1))
			part(r, "tube", Vector3(0.05, 0.35, 0.03), Vector3(0, 0.12, 0), Color(0.4, 0.8, 0.35))
			for i in 5: part(r, "ball", Vector3.ONE * 0.15, Vector3(sin(i * 1.26) * 0.18, 0.36, cos(i * 1.26) * 0.18), Color(0.45, 1, 0.5), Vector3.ZERO, 0.3)
			part(r, "ring", Vector3(0.34, 0, 0.38), Vector3(0, -0.02, 0), GOLD, Vector3(0.3, 0, 0.2), 0.6)
		"star":
			r.add_child(board(star(0.45, 0.2, 5), 0.18, Color(1, 0.88, 0.3), Vector3.ZERO, Vector3.ZERO, 0.6))
			for x in [-1, 1]: part(r, "ball", Vector3(0.035, 0.06, 0.03), Vector3(x * 0.08, 0.02, 0.1), DARK)
		"knot":
			for x in [-1, 1]: part(r, "ring", Vector3(0.15, 0, 0.26), Vector3(x * 0.2, 0, 0), [Color(1, 0.4, 0.7), Color(0.4, 0.8, 1)][int(x > 0)], Vector3(PI / 2, 0, x * 0.35), 0.5)
			part(r, "gem", Vector3(0.09, 0.24, 0), Vector3(0, 0, 0.05), GOLD, Vector3.ZERO, 0.8)
	return r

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
	var r := Node3D.new()
	var body: Color = [WOOD.lightened(0.12), Color(0.35, 0.45, 0.75), Color(0.75, 0.15, 0.25)][rank]
	var trim: Color = [Color(0.6, 0.6, 0.68), STEEL, GOLD][rank]
	part(r, "box", Vector3(1.2, 0.6, 0.8), Vector3(0, 0.3, 0), body)
	for x in [-1, 1]: part(r, "box", Vector3(0.12, 0.64, 0.86), Vector3(x * 0.5, 0.31, 0), trim)
	var lid := Node3D.new()
	lid.name = "Lid"
	lid.position = Vector3(0, 0.6, 0.4)
	lid.rotation.x = lid_open
	r.add_child(lid)
	part(lid, "tube", Vector3(0.4, 1.2, 0.4), Vector3(0, 0, -0.4), body, Vector3(0, 0, PI / 2)).scale = Vector3(0.8, 1, 1)
	for x in [-1, 1]: part(lid, "tube", Vector3(0.43, 0.12, 0.43), Vector3(x * 0.5, 0, -0.4), trim, Vector3(0, 0, PI / 2)).scale = Vector3(0.8, 1, 1)
	part(lid, "gem", Vector3(0.13, 0.32, 0), Vector3(0, -0.05, -0.82), [GOLD, Color(0.4, 0.9, 1), Color(1, 0.4, 0.8)][rank], Vector3.ZERO, 0.8)
	return r

static func scene(id: String) -> Node3D:
	## What stands in the room of an event.
	var n := Node3D.new()
	var stone := Color(0.5, 0.47, 0.6)
	match id:
		"campfire":
			for i in 7: part(n, "box", Vector3(0.3, 0.24, 0.24), Vector3(sin(i * TAU / 7) * 0.75, 0.1, cos(i * TAU / 7) * 0.75), stone.darkened(0.2 + 0.05 * (i % 3)), Vector3(0, i, 0))
			for i in 3: part(n, "tube", Vector3(0.04, 0.95, 0.04), Vector3(0, 0.25, 0), Color(0.35, 0.2, 0.13), Vector3(1.1, i * TAU / 3, 0))
			for i in 3:
				var f := Fx.mesh(Fx.gem(0.34 - i * 0.09, 0.9 + i * 0.3), Fx.glow([Color(1, 0.3, 0.1), Color(1, 0.6, 0.15), Color(1, 0.9, 0.5)][i], 2.0), Vector3(0.05 * i, 0.6 + i * 0.1, 0))
				n.add_child(f)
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
		_: # somebody sitting or standing there
			var cloth: Color = {stranger = Color(0.35, 0.22, 0.5), climber = Color(0.3, 0.5, 0.65), skeleton = Color(0.9, 0.87, 0.78), statue = stone.lightened(0.15)}.get(id, stone)
			if id == "statue": part(n, "box", Vector3(1.3, 0.5, 1.3), Vector3(0, 0.25, 0), stone.darkened(0.15))
			var y := 0.5 if id == "statue" else 0.0
			var cone := Fx.mesh(Fx.tube(0.55, 1.4, 0.2), skin(cloth), Vector3(0, 0.7 + y, 0))
			n.add_child(cone)
			part(n, "ball", Vector3(0.26, 0.26, 0.26), Vector3(0, 1.45 + y, 0), cloth.lightened(0.1))
			if id != "statue":
				part(n, "ball", Vector3(0.2, 0.2, 0.15), Vector3(0, 1.42, -0.14), Color(0.05, 0.03, 0.08))
				for s in [-1, 1]: n.add_child(Fx.mesh(Fx.ball(0.045), Fx.glow(Color(1, 0.9, 0.5), 2.0), Vector3(s * 0.09, 1.46, -0.29)))
			for s in [-1, 1]: part(n, "ball", Vector3(0.09, 0.09, 0.09), Vector3(s * 0.42, 0.95 + y, -0.32), cloth.lightened(0.2))
	return n
