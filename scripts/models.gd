extends RefCounted
## Loads the models built by art/pipeline and gives them the game's cel shaded materials.
## A material's name says what it is: a role ("main", "blade", ...) that the caller colors,
## c_rrggbb for a fixed color, or g_rrggbb for one that glows.

const Fx := preload("res://scripts/fx.gd")

static var scenes := {}
static var fixed := {}

static func has(id: String) -> bool:
	return ResourceLoader.exists("res://assets/models/%s.glb" % id)

static func paint(color: Color, shine := 0.0) -> StandardMaterial3D:
	var m := Fx.stone(color)
	m.vertex_color_use_as_albedo = true
	if shine > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = shine
	return m

static func skin(name: String, roles: Dictionary) -> Material:
	if roles.has(name): return roles[name]
	if not fixed.has(name):
		var color := Color(name.substr(2)) if name.length() == 8 else Color.MAGENTA
		fixed[name] = paint(color) if name.begins_with("c_") else Fx.glow(color, 1.3)
	return fixed[name]

static func build(id: String, roles := {}) -> Node3D:
	## roles: {material name: Material}
	if not scenes.has(id): scenes[id] = load("res://assets/models/%s.glb" % id)
	var root: Node3D = scenes[id].instantiate()
	for m in root.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count(): m.set_surface_override_material(i, skin(m.mesh.surface_get_material(i).resource_name, roles))
	return root
