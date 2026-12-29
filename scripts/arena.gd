extends Node3D
## One round tower floor: ground, wall, a random layout, and the shaft above.

const D := preload("res://scripts/data.gd")
const Fx := preload("res://scripts/fx.gd")

var size := 18.0
var solids: StaticBody3D
var blocks := []  # {at, radius}: keeps spawns out of walls
var keep_clear := []
var braziers := []  # {at, element, wait, flame}: cut one to charge your blade

func build(floor_number: int, boss: bool, dark: bool) -> void:
	var region: Dictionary = D.REGIONS[int((floor_number - 1) / 5.0) % D.REGIONS.size()]
	size = 22.0 if boss else randf_range(16.0, 21.0)
	solids = StaticBody3D.new()
	solids.collision_layer = 1
	solids.collision_mask = 0
	add_child(solids)
	keep_clear = [[start_spot(), 3.5], [Vector3.ZERO, 3.5], [ladder_spot(0), 2.5], [ladder_spot(1), 2.5]]
	var stone := Fx.stone(region.stone)
	var darker := Fx.stone(region.stone.darkened(0.35))
	var trim := Fx.glow(region.light, 0.25 if dark else 1.6)

	var ground := CylinderShape3D.new()
	ground.radius = size + 2
	ground.height = 2.0
	add_solid(ground, Vector3(0, -1, 0), 0.0)
	add_child(Fx.mesh(Fx.tube(size + 2, 2.0), stone, Vector3(0, -1, 0)))
	# Paving lines, so that speed is readable.
	for r in range(4, int(size), 4):
		var ring := TorusMesh.new()
		ring.inner_radius = r - 0.06
		ring.outer_radius = r + 0.06
		ring.rings = 48
		var m := Fx.mesh(ring, darker)
		m.scale.y = 0.15
		add_child(m)
	for i in 12:
		var line := Fx.mesh(Fx.box(Vector3(0.1, 0.02, size - 4)), darker)
		line.position = Vector3(0, 0.0, -(size + 4) / 2).rotated(Vector3.UP, TAU * i / 12)
		line.rotation.y = TAU * i / 12
		add_child(line)

	var count := 24
	var width := TAU * (size + 0.5) / count + 0.4
	for i in count:
		var a := TAU * i / count
		var at := Vector3(sin(a), 0, cos(a)) * (size + 0.5)
		add_box(at + Vector3(0, 7, 0), Vector3(width, 16, 1.0), a, stone if i % 2 else darker)
		if i % 2 == 0:
			var slit := Fx.mesh(Fx.box(Vector3(0.35, 2.4, 0.1)), trim)
			slit.position = Vector3(sin(a), 0, cos(a)) * (size - 0.02) + Vector3(0, 4.6, 0)
			slit.rotation.y = a
			add_child(slit)
		if i % 6 == 3:
			var lamp := OmniLight3D.new()
			lamp.position = Vector3(sin(a), 0, cos(a)) * (size - 2.5) + Vector3(0, 4.5, 0)
			lamp.light_color = region.light
			lamp.omni_range = 15
			lamp.light_energy = 0.35 if dark else 2.2
			add_child(lamp)
	# Floors above, on and on.
	for i in 14:
		var ring := TorusMesh.new()
		ring.inner_radius = size - 0.4
		ring.outer_radius = size
		add_child(Fx.mesh(ring, trim, Vector3(0, 15 + i * 9, 0)))

	if boss:
		for i in 6:
			pillar(TAU * i / 6 + TAU / 12, size * 0.68, 1.0, darker)
	else:
		match randi() % 5:
			0:
				for i in 8: pillar(TAU * i / 8 + TAU / 16, size * 0.58, 0.9, darker)
			1:
				for i in 11: try_block(randf() * TAU, randf_range(5, size - 3), Vector3(randf_range(1.2, 3.0), randf_range(5, 9), randf_range(1.2, 3.0)), randf() * TAU, darker)
			2:
				for i in 4:
					var a := TAU * i / 4 + PI / 4
					try_block(a, size * 0.55, Vector3(1.0, 6, size * 0.4), a, darker)
			3:
				for i in 6:
					var a := TAU * i / 6 + PI / 6
					try_block(a, size * 0.5, Vector3(size * 0.28, 6, 0.9), a, darker)
			4:
				for x in [-0.36, 0.36]:
					for z in [-0.5, -0.17, 0.17, 0.5]:
						var at := Vector3(x * size, 0, z * size)
						pillar(atan2(at.x, at.z), at.length(), 0.8, darker)
	place_braziers(3)
	bake_paths()

func place_braziers(count: int) -> void:
	var pool := D.ELEMENTS.keys()
	pool.shuffle()
	for attempt in 60:
		if braziers.size() >= count:
			return
		var a := randf() * TAU
		var at := Vector3(sin(a), 0, cos(a)) * randf_range(size * 0.35, size * 0.8)
		if not is_clear(at, 0.6) or blocks.any(func(b): return b.at.distance_to(at) < b.radius + 2.4):
			continue
		var element: String = pool[braziers.size()]
		var color: Color = D.ELEMENTS[element].color
		var c := CylinderShape3D.new()
		c.radius = 0.4
		c.height = 1.1
		add_solid(c, at + Vector3(0, 0.55, 0), 0)
		var iron := Fx.stone(Color(0.16, 0.15, 0.17))
		add_child(Fx.mesh(Fx.tube(0.14, 1.0, 0.1), iron, at + Vector3(0, 0.5, 0)))
		add_child(Fx.mesh(Fx.tube(0.22, 0.3, 0.48), iron, at + Vector3(0, 1.05, 0)))
		add_child(Fx.mesh(Fx.tube(0.4, 0.1), iron, at + Vector3(0, 0.05, 0)))
		var flame := Node3D.new()
		flame.position = at + Vector3(0, 1.2, 0)
		add_child(flame)
		flame.add_child(Fx.mesh(Fx.tube(0.32, 0.9, 0.0), Fx.glow(color, 3.0, 0.75), Vector3(0, 0.4, 0)))
		flame.add_child(Fx.mesh(Fx.tube(0.18, 0.55, 0.0), Fx.glow(color.lightened(0.6), 4.0), Vector3(0, 0.25, 0)))
		var light := OmniLight3D.new()
		light.light_color = color
		light.omni_range = 7
		light.light_energy = 1.8
		light.position.y = 0.6
		flame.add_child(light)
		braziers.append({at = at, element = element, wait = 0.0, flame = flame})
		blocks.append({at = at, radius = 0.5})

func _physics_process(dt: float) -> void:
	for b in braziers:
		b.wait -= dt
		b.flame.visible = b.wait <= 0.0
		var t: float = Time.get_ticks_msec() * 0.001 + b.at.x
		b.flame.scale = Vector3(1.0 + sin(t * 9.0) * 0.06, 1.0 + sin(t * 13.0) * 0.14, 1.0 + cos(t * 11.0) * 0.06)

func bake_paths() -> void:
	var nav := NavigationMesh.new()
	nav.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav.cell_size = 0.25
	nav.cell_height = 0.25
	nav.agent_radius = 0.75
	nav.agent_height = 1.75
	nav.agent_max_climb = 0.25
	var source := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nav, source, solids)
	NavigationServer3D.bake_from_source_geometry_data(nav, source)
	var region := NavigationRegion3D.new()
	region.navigation_mesh = nav
	add_child(region)

func way_to(from: Vector3, to: Vector3) -> Vector3:
	## Direction of the next step on the walkable path to a point.
	var path := NavigationServer3D.map_get_path(get_world_3d().navigation_map, from, to, true)
	for point in path:
		var step := Vector3(point.x - from.x, 0, point.z - from.z)
		if step.length() > 0.5:
			return step.normalized()
	return Vector3(to.x - from.x, 0, to.z - from.z).normalized()

func start_spot() -> Vector3:
	return Vector3(0, 0, size - 3)

func ladder_spot(i: int) -> Vector3:
	return Vector3(-3.0 if i == 0 else 3.0, 0, -size + 3.5)

func add_solid(shape: Shape3D, at: Vector3, turn: float) -> void:
	var c := CollisionShape3D.new()
	c.shape = shape
	c.position = at
	c.rotation.y = turn
	solids.add_child(c)

func add_box(at: Vector3, dims: Vector3, turn: float, material: Material) -> void:
	var b := BoxShape3D.new()
	b.size = dims
	add_solid(b, at, turn)
	var m := Fx.mesh(Fx.box(dims), material, at)
	m.rotation.y = turn
	add_child(m)

func is_clear(at: Vector3, radius: float) -> bool:
	for k in keep_clear:
		if at.distance_to(k[0]) < radius + k[1]:
			return false
	return true

func pillar(angle: float, far: float, radius: float, material: Material) -> void:
	var at := Vector3(sin(angle), 0, cos(angle)) * far
	if not is_clear(at, radius):
		return
	var c := CylinderShape3D.new()
	c.radius = radius
	c.height = 12
	add_solid(c, at + Vector3(0, 6, 0), 0)
	add_child(Fx.mesh(Fx.tube(radius, 12, radius * 0.85), material, at + Vector3(0, 6, 0)))
	add_child(Fx.mesh(Fx.tube(radius * 1.3, 0.5), material, at + Vector3(0, 0.25, 0)))
	blocks.append({at = at, radius = radius * 1.3})

func try_block(angle: float, far: float, dims: Vector3, turn: float, material: Material) -> void:
	var at := Vector3(sin(angle), 0, cos(angle)) * far
	var radius := Vector2(dims.x, dims.z).length() / 2
	if not is_clear(at, radius):
		return
	for b in blocks:  # leave room to walk between blocks
		if b.at.distance_to(at) < b.radius + radius + 1.8:
			return
	add_box(at + Vector3(0, dims.y / 2, 0), dims, turn, material)
	blocks.append({at = at, radius = radius})

func free_spot(away: float, from: Vector3) -> Vector3:
	var best := Vector3(0, 0.1, 0)
	for i in 40:
		var a := randf() * TAU
		var at := Vector3(sin(a), 0, cos(a)) * (sqrt(randf()) * (size - 2.5)) + Vector3(0, 0.1, 0)
		if blocks.any(func(b): return b.at.distance_to(at) < b.radius + 1.3):
			continue
		best = at
		if at.distance_to(from) >= away:
			break
	return best
