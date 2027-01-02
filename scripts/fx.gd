extends Node3D
## Particles, damage numbers, flashes and sounds.

const Mix := preload("res://scripts/mix.gd")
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
static var PUFF: Shader = preload("res://shaders/puff.gdshader")
static var DISC: Shader = preload("res://shaders/disc.gdshader")
static var RAY: Shader = preload("res://shaders/ray.gdshader")
static var HOLE: Shader = preload("res://shaders/hole.gdshader")
static var FLAME: Shader = preload("res://shaders/flame.gdshader")
static var motes := 1.0   # see LOOK in data.gd
static var shared := {}   # soft materials by their looks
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

# --- Light and smoke: nothing here has a hard edge ---

static func see_through(shader: Shader, values: Dictionary, add := false) -> ShaderMaterial:
	## add: brightens what is behind instead of covering it.
	var m := ShaderMaterial.new()
	m.shader = shader
	if add and "blend_mix" in shader.code:
		if not shared.has(shader):
			var bright := Shader.new()
			bright.code = shader.code.replace("blend_mix", "blend_add").replace("\"noise", "\"res://shaders/noise")
			shared[shader] = bright
		m.shader = shared[shader]
	for k in values: m.set_shader_parameter(k, values[k])
	return m

static func puffs(color: Color, o := {}) -> CPUParticles3D:
	## A stream of soft motes, or of smoke with "ragged". Turn on "once" for a single puff.
	var p := CPUParticles3D.new()
	var size: float = o.get("size", 0.5)
	var ragged: float = o.get("ragged", 0.0)
	var add: bool = o.get("add", ragged < 0.5)
	var key := [color, ragged, add, o.get("energy", 1.0), o.get("hot", 0.5)]
	if not shared.has(key): shared[key] = see_through(PUFF, {color = color, ragged = ragged, energy = key[3], hot = key[4]}, add)
	if not shared.has(size):
		var q := QuadMesh.new()
		q.size = Vector2.ONE * size
		shared[size] = q
	p.mesh = shared[size]
	p.material_override = shared[key]
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.amount = maxi(1, roundi(o.get("amount", 10) * motes))
	p.lifetime = o.get("life", 0.8)
	p.one_shot = o.get("once", false)
	p.explosiveness = 0.95 if p.one_shot else 0.0
	p.local_coords = o.get("local", false)
	p.randomness = 0.4
	p.direction = o.get("toward", Vector3.UP)
	p.spread = o.get("spread", 180.0)
	p.gravity = o.get("fall", Vector3.ZERO)
	p.initial_velocity_max = o.get("speed", 1.0)
	p.initial_velocity_min = p.initial_velocity_max * 0.35
	p.damping_min = o.get("drag", 0.0)
	p.damping_max = p.damping_min
	p.radial_accel_min = -o.get("pull", 0.0)
	p.radial_accel_max = p.radial_accel_min
	p.tangential_accel_min = o.get("swirl", 0.0)
	p.tangential_accel_max = p.tangential_accel_min
	p.angle_max = 360.0 if ragged > 0.0 else 0.0
	p.scale_amount_min = 0.5
	if o.has("wide"):
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE if not o.get("skin", false) else CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE
		p.emission_sphere_radius = o.wide
	if o.has("area"):
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = o.area
	var grow: float = o.get("grow", 0.2)   # how large it ends, next to how large it starts
	if not shared.has([grow]):
		var c := Curve.new()
		c.max_value = maxf(1.0, grow)
		c.add_point(Vector2(0, 1.0 if grow < 1.0 else 0.45))
		c.add_point(Vector2(1, grow))
		shared[[grow]] = c
	p.scale_amount_curve = shared[[grow]]
	if not shared.has("fade"):
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 0)); g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.1, Color.WHITE); g.add_point(0.55, Color(1, 1, 1, 0.85))
		shared["fade"] = g
	p.color_ramp = shared["fade"]
	return p

static func disc(r: float, color: Color, o := {}) -> MeshInstance3D:
	## A soft circle on the floor.
	var flat := PlaneMesh.new()
	flat.size = Vector2(2, 2)
	var values := {color = color}
	values.merge(o)
	values.erase("add")
	var m := mesh(flat, see_through(DISC, values, o.get("add", false)))
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.scale = Vector3(r, 1, r)
	return m

static func flame(wide: float, tall: float, color: Color) -> MeshInstance3D:
	## Stands on its own position.
	if not shared.has("flame"):
		var q := QuadMesh.new()
		q.center_offset = Vector3(0, 0.5, 0)
		shared["flame"] = q
	if not shared.has(["flame", color]): shared[["flame", color]] = see_through(FLAME, {color = color})
	var m := mesh(shared["flame"], shared[["flame", color]])
	m.scale = Vector3(wide, tall, wide)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.extra_cull_margin = wide
	return m

static func shaft(r: float, tall: float, color: Color, o := {}) -> MeshInstance3D:
	## A column of light that fades toward its ends.
	var c := tube(r, tall)
	c.cap_top = false
	c.cap_bottom = false
	var values := {color = color, round_one = 1.0, foot = 1.0, head = 1.0, flow = 0.6, hot = 0.2}
	values.merge(o, true)
	var m := mesh(c, see_through(RAY, values))
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m

static func black_star(r: float, color: Color) -> Node3D:
	## A hole with an edge that comes apart, a whirl around it, and things falling in.
	var n := Node3D.new()
	n.add_child(mesh(ball(r), see_through(HOLE, {color = color})))
	var whirl := disc(r * 2.6, color, {spiral = 1.0, edge = 0.0, fill = 1.3, energy = 1.5, add = true})
	whirl.rotation = Vector3(0.35, 0, 0.2)
	n.add_child(whirl)
	n.add_child(puffs(color.darkened(0.72), {ragged = 1.0, amount = 12, life = 0.9, size = r * 1.9, wide = r * 1.5, speed = 0.3, pull = 2.5, swirl = 3.0, local = true, grow = 0.3, hot = 0.0}))
	n.add_child(puffs(color.lightened(0.25), {amount = 20, life = 0.8, size = r * 0.34, wide = r * 4.2, skin = true, speed = 0.1, pull = r * 14.0, swirl = r * 9.0, local = true, energy = 1.6}))
	return n

func once(at: Vector3, p: CPUParticles3D) -> void:
	p.one_shot = true
	add_child(p)
	p.global_position = at
	p.emitting = true
	get_tree().create_timer(p.lifetime * 1.5 + 0.1).timeout.connect(p.queue_free)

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
	v.volume_db = linear_to_db(maxf(Mix.SOUNDS.get(id, 1.0), 0.001))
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
	## Sparks, a few shards among them, and a wisp of smoke after the big ones.
	if quiet: return
	once(at, puffs(color, {size = 0.34, amount = amount, life = 0.5, speed = speed * 1.15, drag = speed * 0.9, fall = Vector3(0, -6, 0), energy = 1.7, grow = 0.1}))
	if amount >= 12: once(at, puffs(color.darkened(0.25), {ragged = 1.0, size = 1.0, amount = 5, life = 0.65, speed = speed * 0.28, drag = 1.0, grow = 1.5, wide = 0.25, hot = 0.25}))
	var p := CPUParticles3D.new()
	p.mesh = gem(0.045, 0.14)
	p.material_override = glow(color, 2.0)
	p.amount = maxi(2, amount / 4)
	p.lifetime = 0.5
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 180
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.scale_amount_min = 0.4
	once(at, p)

func sphere(at: Vector3, size: float, color: Color, seconds := 0.35) -> void:
	if quiet: return
	# A torn shell with a bright rim and a clear middle, so it never blinds you, and smoke along the floor.
	var skin := see_through(SHELL, {color = color})
	var m := mesh(ball(1.0), skin)
	add_child(m)
	m.global_position = at
	m.scale = Vector3.ONE * 0.2
	var t := create_tween()
	t.tween_property(m, "scale", Vector3.ONE * size, seconds).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUART)
	t.parallel().tween_method(func(v): skin.set_shader_parameter("strength", v), 1.0, 0.0, seconds)
	t.tween_callback(m.queue_free)
	if size < 1.5: return
	once(at, puffs(color, {ragged = 1.0, size = minf(2.2, size * 0.5), amount = clampi(int(size * 2.0), 5, 16), life = seconds + 0.3, speed = size * 1.9, drag = size * 2.2, grow = 1.3, wide = size * 0.2, hot = 0.35}))
	once(at, puffs(color, {size = 0.3, amount = clampi(int(size * 3.0), 6, 24), life = seconds + 0.35, speed = size * 2.6, drag = size * 2.4, energy = 1.7}))

func ember(at: Vector3, color: Color, size: float, seconds := 0.4) -> void:
	## A wisp of light that drifts up and comes apart: trails are made of them.
	if quiet: return
	once(at, puffs(color, {ragged = 1.0, size = size * 4.0, amount = 2, life = seconds * 1.2, speed = 0.5, fall = Vector3(0, 2.5, 0), grow = 1.3, wide = size * 0.6}))
	once(at, puffs(color.lightened(0.2), {size = size * 1.4, amount = 2, life = seconds, speed = 1.2, wide = size, energy = 1.6}))

func scorch(at: Vector3, size: float, color: Color) -> void:
	## A glowing ring burned into the floor, and shards thrown up around it.
	if quiet: return
	var m := disc(size, color, {energy = 1.3})
	add_child(m)
	m.global_position = at + Vector3.UP * 0.06
	var t := create_tween()
	t.tween_property(m, "scale", Vector3(size, 1, size) * 1.15, 0.7).set_ease(Tween.EASE_OUT)
	t.parallel().tween_method(func(v): m.material_override.set_shader_parameter("fade", v), 1.0, 0.0, 0.7)
	t.tween_callback(m.queue_free)
	once(at + Vector3.UP * 0.3, puffs(color.darkened(0.2), {ragged = 1.0, size = 1.3, amount = 12, life = 0.8, speed = 2.2, drag = 2.0, grow = 1.6, area = Vector3(size, 0.1, size) * 0.65, toward = Vector3.UP, spread = 40.0}))
	for i in 5: spike(at + Vector3(sin(i * TAU / 5), 0, cos(i * TAU / 5)) * size * 0.72, color.darkened(0.25 * (i % 2)), 0.45 + 0.15 * (i % 3))

func strip(from: Vector3, to: Vector3, color: Color, wide: float, seconds: float, flow := 3.0) -> void:
	## Two crossed sheets of light between two places.
	var way := to - from
	var q := QuadMesh.new()
	q.size = Vector2(wide, way.length())
	var skin := see_through(RAY, {color = color, energy = 1.5, flow = flow})
	var n := Node3D.new()
	for i in 2:
		var m := mesh(q, skin)
		m.rotation.y = i * PI / 2
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(m)
	add_child(n)
	n.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, way.normalized())) if way.normalized().y > -0.999 else Basis(Vector3.RIGHT, PI), (from + to) / 2)
	var t := create_tween()
	t.tween_method(func(v): skin.set_shader_parameter("fade", v), 1.3, 0.0, seconds)
	t.parallel().tween_property(n, "scale", Vector3(0.35, 1, 0.35), seconds)
	t.tween_callback(n.queue_free)

func bolt(from: Vector3, to: Vector3, color: Color) -> void:
	if quiet or from.distance_to(to) < 0.1:
		return
	var at := from
	for i in 5:
		var next := from.lerp(to, (i + 1) / 5.0)
		if i < 4:
			next += Vector3(randf_range(-0.4, 0.4), randf_range(-0.4, 0.4), randf_range(-0.4, 0.4))
		strip(at, next, color, 0.34, 0.26, 9.0)
		at = next

func beam(from: Vector3, to: Vector3, color: Color, wide: float) -> void:
	if quiet or from.distance_to(to) < 0.1: return
	strip(from, to, color, wide * 2.6, 0.4, 6.0)
	strip(from, to, color.lightened(0.6), wide * 1.0, 0.3, 6.0)
	for i in 4: once(from.lerp(to, (i + 0.5) / 4.0), puffs(color, {size = 0.4, amount = 6, life = 0.6, speed = 1.5, wide = from.distance_to(to) / 8.0, energy = 1.5}))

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
