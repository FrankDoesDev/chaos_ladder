extends Node3D
## Particles, damage numbers, flashes and sounds.

var sounds := {}
var voices: Array[AudioStreamPlayer] = []
var places: Array[AudioStreamPlayer3D] = []
var next_voice := 0
var last_take := {}
var last_played := {}
var quiet := DisplayServer.get_name() == "headless"

static var SHELL: Shader = preload("res://shaders/shell.gdshader")
static var INK: Shader = preload("res://shaders/ink.gdshader")
static var WORLD: Shader = preload("res://shaders/world.gdshader")
static var ink_skin: ShaderMaterial  # shared by every camera, colored by region

static func glow(color: Color, energy := 2.0, alpha := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color, alpha)
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

static func stone(color: Color) -> StandardMaterial3D:
	## Flat cel shading: one hard step from light to shadow.
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.roughness = 0.08
	m.rim_enabled = true
	m.rim = 0.35
	m.rim_tint = 0.6
	return m

static func pattern(base: Color, alt: Color, line: Color, kind: int, scale := 1.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = WORLD
	m.set_shader_parameter("base", base)
	m.set_shader_parameter("alt", alt)
	m.set_shader_parameter("line", line)
	m.set_shader_parameter("pattern", kind)
	m.set_shader_parameter("scale", scale)
	return m

static func add_ink(camera: Camera3D) -> void:
	## Draws outlines over everything this camera sees.
	if ink_skin == null:
		ink_skin = ShaderMaterial.new()
		ink_skin.shader = INK
		ink_skin.render_priority = -100  # below glows and other see-through things
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	var m := mesh(q, ink_skin, Vector3(0, 0, -1))
	m.extra_cull_margin = 16000
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	camera.add_child(m)

static func plate(points: PackedVector2Array, thick: float) -> ArrayMesh:
	## A flat shape cut out of a board, lying in the X-Y plane.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if Geometry2D.is_polygon_clockwise(points): points.reverse()
	var tris := Geometry2D.triangulate_polygon(points)
	for side in [1, -1]:
		st.set_normal(Vector3(0, 0, side))
		for i in range(0, tris.size(), 3):
			for k in ([0, 2, 1] if side > 0 else [0, 1, 2]):
				var p := points[tris[i + k]]
				st.add_vertex(Vector3(p.x, p.y, side * thick / 2))
	for i in points.size():
		var a := points[i]
		var b := points[(i + 1) % points.size()]
		var n := (b - a).orthogonal().normalized()
		st.set_normal(Vector3(-n.x, -n.y, 0))
		var q := [Vector3(a.x, a.y, thick / 2), Vector3(b.x, b.y, thick / 2), Vector3(b.x, b.y, -thick / 2), Vector3(a.x, a.y, -thick / 2)]
		for k in [0, 2, 1, 0, 3, 2]: st.add_vertex(q[k])
	return st.commit()

static func gem(r: float, tall: float) -> SphereMesh:
	var g := SphereMesh.new()
	g.radius = r
	g.height = tall
	g.radial_segments = 6
	g.rings = 1
	return g

static func mesh(shape: Mesh, material: Material, at := Vector3.ZERO) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = shape
	n.material_override = material
	n.position = at
	return n

static func box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b

static func ball(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2
	s.radial_segments = 16
	s.rings = 8
	return s

static func tube(r: float, h: float, top := -1.0) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.bottom_radius = r
	c.top_radius = r if top < 0 else top
	c.height = h
	return c

func _ready() -> void:
	if quiet:
		return
	for i in 16:
		var v := AudioStreamPlayer.new()
		v.bus = "Effects"
		add_child(v)
		voices.append(v)
	for i in 12:
		var v := AudioStreamPlayer3D.new()
		v.bus = "Effects"
		v.unit_size = 9.0
		v.max_distance = 45.0
		v.attenuation_filter_cutoff_hz = 9000.0
		add_child(v)
		places.append(v)
	for f in ResourceLoader.list_directory("res://assets/sounds"):  # name_0.ogg, name_1.ogg ... See sounds/build.py
		if not f.ends_with(".ogg"): continue
		var id := f.get_basename().rsplit("_", true, 1)[0]
		if not sounds.has(id): sounds[id] = []
		sounds[id].append(load("res://assets/sounds/" + f))

func sound(id: String, pitch := 1.0, at = null) -> void:
	## With a place, it is heard from there.
	if quiet or not sounds.has(id): return
	var now := Time.get_ticks_msec()
	if now - last_played.get(id, -99) < 35: return  # ten at once are only louder, not better
	last_played[id] = now
	var takes: Array = sounds[id]
	var pick := randi() % takes.size()
	if takes.size() > 1 and pick == last_take.get(id, -1): pick = (pick + 1) % takes.size()
	last_take[id] = pick
	var v = voices[next_voice % voices.size()] if at == null else places[next_voice % places.size()]
	next_voice += 1
	v.stream = takes[pick]
	v.pitch_scale = pitch * randf_range(0.95, 1.05)
	if at != null: v.global_position = at
	v.play()

func number(at: Vector3, words: String, color: Color, big := false) -> void:
	if quiet:
		return
	var l := Label3D.new()
	l.text = words
	l.font = preload("res://assets/fonts/AlegreyaSans-Bold.ttf")
	l.modulate = color
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.font_size = 72 if big else 46
	l.outline_size = 14
	# Keep the words a readable size at any distance.
	var cam := get_viewport().get_camera_3d()
	var far := 6.0 if cam == null else cam.global_position.distance_to(at)
	l.pixel_size = 0.006 * clampf(far / 6.0, 0.35, 1.5)
	add_child(l)
	l.global_position = at + Vector3(randf_range(-0.3, 0.3), 0.2, randf_range(-0.3, 0.3))
	var t := create_tween()
	t.tween_property(l, "position:y", l.position.y + 1.1, 0.7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	t.parallel().tween_property(l, "modulate:a", 0.0, 0.35).set_delay(0.35)
	t.tween_callback(l.queue_free)

func burst(at: Vector3, color: Color, amount := 14, speed := 5.0) -> void:
	if quiet:
		return
	var p := CPUParticles3D.new()
	p.mesh = gem(0.05, 0.16)
	p.material_override = glow(color, 3.0)
	p.amount = amount
	p.lifetime = 0.5
	p.one_shot = true
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 180
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.scale_amount_min = 0.4
	add_child(p)
	p.global_position = at
	p.emitting = true
	get_tree().create_timer(0.8).timeout.connect(p.queue_free)

func sphere(at: Vector3, size: float, color: Color, seconds := 0.35) -> void:
	if quiet:
		return
	# A shell with a bright rim and a clear middle, so it never blinds you.
	var m := mesh(ball(1.0), null)
	var skin := ShaderMaterial.new()
	skin.shader = SHELL
	skin.set_shader_parameter("color", color)
	m.material_override = skin
	add_child(m)
	m.global_position = at
	m.scale = Vector3.ONE * 0.2
	var t := create_tween()
	t.tween_property(m, "scale", Vector3.ONE * size, seconds).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUART)
	t.parallel().tween_method(func(v): skin.set_shader_parameter("strength", v), 1.0, 0.0, seconds)
	t.tween_callback(m.queue_free)

func ember(at: Vector3, color: Color, size: float, seconds := 0.4) -> void:
	## A lump of light that shrinks away: trails are made of them.
	if quiet: return
	var m := mesh(gem(size, size * 2.0), glow(color, 1.8, 0.85), Vector3.ZERO)
	m.rotation = Vector3(randf() * 3, randf() * 3, 0)
	add_child(m)
	m.global_position = at
	var t := create_tween()
	t.tween_property(m, "scale", Vector3.ONE * 0.05, seconds)
	t.parallel().tween_property(m, "position:y", m.position.y + 0.5, seconds)
	t.tween_callback(m.queue_free)

func scorch(at: Vector3, size: float, color: Color) -> void:
	## A glowing ring burned into the floor, and shards thrown up around it.
	if quiet: return
	var m := mesh(tube(size, 0.03), glow(color, 1.2, 0.55), Vector3.ZERO)
	add_child(m)
	m.global_position = at + Vector3.UP * 0.05
	var t := create_tween()
	t.tween_property(m, "scale", Vector3(1.15, 1, 1.15), 0.7).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(m.material_override, "albedo_color:a", 0.0, 0.7)
	t.tween_callback(m.queue_free)
	for i in 9: spike(at + Vector3(sin(i * TAU / 9), 0, cos(i * TAU / 9)) * size * 0.72, color.darkened(0.25 * (i % 2)), 0.45 + 0.15 * (i % 3))

func bolt(from: Vector3, to: Vector3, color: Color) -> void:
	if quiet or from.distance_to(to) < 0.1:
		return
	var at := from
	for i in 5:
		var next := from.lerp(to, (i + 1) / 5.0)
		if i < 4:
			next += Vector3(randf_range(-0.4, 0.4), randf_range(-0.4, 0.4), randf_range(-0.4, 0.4))
		var m := mesh(box(Vector3(0.06, 0.06, at.distance_to(next))), glow(color, 6.0))
		add_child(m)
		var way := (next - at).normalized()
		m.look_at_from_position((at + next) / 2, next, Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT)
		var t := create_tween()
		t.tween_property(m, "scale", Vector3(0.01, 0.01, 1), 0.25)
		t.tween_callback(m.queue_free)
		at = next

func beam(from: Vector3, to: Vector3, color: Color, wide: float) -> void:
	if quiet or from.distance_to(to) < 0.1:
		return
	for i in 2:
		var m := mesh(box(Vector3(wide / (1 + i), wide / (1 + i), from.distance_to(to))), glow(color.lightened(i * 0.7), 2.5))
		add_child(m)
		var way := (to - from).normalized()
		m.look_at_from_position((from + to) / 2, to, Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT)
		var t := create_tween()
		t.tween_property(m, "scale", Vector3(0.01, 0.01, 1), 0.35)
		t.tween_callback(m.queue_free)

func spike(at: Vector3, color: Color, size: float) -> void:
	if quiet:
		return
	var m := mesh(tube(0.55 * size, 2.4 * size, 0.0), stone(color), at - Vector3.UP * 1.5)
	m.rotation = Vector3(randf_range(-0.3, 0.3), randf() * 3, randf_range(-0.3, 0.3))
	add_child(m)
	var t := create_tween()
	t.tween_property(m, "position:y", at.y + 0.9 * size, 0.08)
	t.tween_interval(0.5)
	t.tween_property(m, "position:y", at.y - 2.0, 0.2)
	t.tween_callback(m.queue_free)

func slash(camera: Node3D, tilt: float, half: float, reach: float, color: Color, reverse: bool) -> void:
	## A fading crescent in front of the camera.
	if quiet:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 18
	for i in steps:
		var quad := []
		for j in [i, i + 1]:
			var f := float(j) / steps
			var a := lerpf(-half, half, f)
			var thick := sin(f * PI) * 0.32 * reach
			var alpha := (1.0 - f if reverse else f)
			var out := Vector3(sin(a), 0, -cos(a))
			quad.append([out * (reach * 0.8), alpha])
			quad.append([out * (reach * 0.8 - thick), 0.0])
		for k in [0, 1, 2, 1, 3, 2]:
			st.set_color(Color(1, 1, 1, quad[k][1]))
			st.add_vertex(quad[k][0])
	var mat := glow(color, 1.4, 0.95)
	mat.vertex_color_use_as_albedo = true
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var m := mesh(st.commit(), mat, Vector3(0, -0.25, 0))
	m.rotation.z = tilt
	camera.add_child(m)
	var t := m.create_tween()
	t.tween_property(mat, "albedo_color:a", 0.0, 0.18)
	t.tween_callback(m.queue_free)
